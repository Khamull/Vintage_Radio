[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('deploy', 'shell', 'run', 'start', 'attach', 'sessions', 'stop', 'logs', 'tunnel', 'setup-python', 'python-debug', 'vscode-config')]
    [string]$Action,

    [string]$Project = 'vintage-radio',
    [string]$SourcePath = (Get-Location).Path,
    [string]$Command,
    [string]$EntryPoint,
    [string[]]$Arguments = @(),
    [string]$Session,
    [int]$Lines = 100,
    [int]$Port = 5678,
    [switch]$Follow
)

$ErrorActionPreference = 'Stop'
$PiHost = 'vintage-radio'
$RemoteRoot = '/home/radio/dev'

if ($Project -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,62}$') {
    throw 'Project must contain only letters, numbers, dot, underscore, or hyphen.'
}
if ($Port -lt 1 -or $Port -gt 65535) { throw 'Port must be between 1 and 65535.' }
if ($Lines -lt 1) { throw 'Lines must be greater than zero.' }

$RemoteProject = "$RemoteRoot/workspaces/$Project"
$RemoteLogs = "$RemoteRoot/logs/$Project"

function ConvertTo-BashLiteral([string]$Value) {
    $escaped = $Value.Replace("'", "'\''")
    return "'" + $escaped + "'"
}

function Invoke-PiScript([string]$Script, [switch]$Interactive) {
    $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Script))
    $remoteCommand = "printf %s $encoded | base64 -d | bash"
    $sshArgs = @('-o', 'ServerAliveInterval=30', '-o', 'ServerAliveCountMax=3')
    if ($Interactive) { $sshArgs += '-tt' } else { $sshArgs += '-T' }
    $sshArgs += @($PiHost, $remoteCommand)
    & ssh @sshArgs
    $script:PiExitCode = $LASTEXITCODE
}

function Get-RunScript([string]$CommandText) {
    $qProject = ConvertTo-BashLiteral $RemoteProject
    $qLogs = ConvertTo-BashLiteral $RemoteLogs
    $qCommand = ConvertTo-BashLiteral $CommandText
    $template = @'
set -o pipefail
work=__WORK__
logdir=__LOGS__
mkdir -p "$logdir"
log="$logdir/$(date -u +%Y%m%dT%H%M%SZ)-$$.log"
printf '[%s] cwd=%s command=%s\n' "$(date -u +%FT%TZ)" "$work" __COMMAND__ | tee -a "$log"
cd "$work"
bash -lc __COMMAND__ 2>&1 | tee -a "$log"
status=${PIPESTATUS[0]}
printf '[%s] exit=%s\n' "$(date -u +%FT%TZ)" "$status" | tee -a "$log"
exit "$status"
'@
    return $template.Replace('__WORK__', $qProject).Replace('__LOGS__', $qLogs).Replace('__COMMAND__', $qCommand)
}

switch ($Action) {
    'deploy' {
        $resolvedSource = (Resolve-Path -LiteralPath $SourcePath).Path
        if (-not (Test-Path -LiteralPath $resolvedSource -PathType Container)) {
            throw "SourcePath is not a directory: $SourcePath"
        }
        $archiveName = "pi-deploy-$Project-$([guid]::NewGuid().ToString('N')).tar.gz"
        $archivePath = Join-Path ([IO.Path]::GetTempPath()) $archiveName
        try {
            $tarArgs = @(
                '-czf', $archivePath,
                '--exclude=.git', '--exclude=.venv', '--exclude=venv',
                '--exclude=__pycache__', '--exclude=.pytest_cache', '--exclude=.mypy_cache',
                '--exclude=.vscode', '--exclude=node_modules', '--exclude=.env', '--exclude=.env.*',
                '--exclude=*.pyc', '--exclude=novasinfos*'
            )
            $repositoryRoot = (Resolve-Path -LiteralPath (Split-Path -Parent $PSScriptRoot)).Path
            if ([string]::Equals($resolvedSource.TrimEnd('\'), $repositoryRoot.TrimEnd('\'), [StringComparison]::OrdinalIgnoreCase)) {
                $tarArgs += '--exclude=history'
            }
            $tarArgs += @('-C', $resolvedSource, '.')
            & tar @tarArgs
            if ($LASTEXITCODE -ne 0) { throw "tar failed with exit code $LASTEXITCODE" }

            $remoteArchive = "$RemoteRoot/incoming/$archiveName"
            & ssh -o BatchMode=yes $PiHost "mkdir -p $RemoteRoot/incoming $RemoteRoot/workspaces"
            if ($LASTEXITCODE -ne 0) { throw 'Could not prepare the remote workspace.' }
            & scp -q $archivePath "${PiHost}:$remoteArchive"
            if ($LASTEXITCODE -ne 0) { throw 'Could not copy the deployment archive to the Pi.' }

            $qArchive = ConvertTo-BashLiteral $remoteArchive
            $qProject = ConvertTo-BashLiteral $RemoteProject
            $script = "set -e`nmkdir -p $qProject`ntar -xzf $qArchive -C $qProject`nrm -f $qArchive`nprintf 'Deployed to %s\n' $qProject"
            Invoke-PiScript $script
            $exitCode = $script:PiExitCode
            if ($exitCode -ne 0) { throw "Remote extraction failed with exit code $exitCode" }
        }
        finally {
            Remove-Item -LiteralPath $archivePath -Force -ErrorAction SilentlyContinue
        }
    }
    'shell' {
        $qProject = ConvertTo-BashLiteral $RemoteProject
        $script = "mkdir -p $qProject`ncd $qProject`nexec bash -l"
        Invoke-PiScript $script -Interactive
        $exitCode = $script:PiExitCode
        if ($exitCode -ne 0) { exit $exitCode }
    }
    'run' {
        if ([string]::IsNullOrWhiteSpace($Command)) { throw '-Command is required for run.' }
        Invoke-PiScript (Get-RunScript $Command) -Interactive
        $exitCode = $script:PiExitCode
        if ($exitCode -ne 0) { exit $exitCode }
    }
    'start' {
        if ([string]::IsNullOrWhiteSpace($Command)) { throw '-Command is required for start.' }
        $stamp = Get-Date -Format 'yyyyMMddHHmmss'
        $sessionName = "$Project-$stamp"
        $inner = Get-RunScript $Command
        $innerEncoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($inner))
        $qProject = ConvertTo-BashLiteral $RemoteProject
        $qRunDir = ConvertTo-BashLiteral "$RemoteRoot/runs"
        $qSession = ConvertTo-BashLiteral $sessionName
        $script = @"
set -e
mkdir -p $qProject $qRunDir
printf %s '$innerEncoded' | base64 -d > $qRunDir/$sessionName.sh
tmux new-session -d -s $qSession -c $qProject "bash $qRunDir/$sessionName.sh"
printf 'session=%s\n' $qSession
printf 'logs=%s\n' $(ConvertTo-BashLiteral $RemoteLogs)
"@
        Invoke-PiScript $script
        $exitCode = $script:PiExitCode
        if ($exitCode -ne 0) { throw "Could not start remote session (exit $exitCode)." }
    }
    'attach' {
        if ([string]::IsNullOrWhiteSpace($Session)) { throw '-Session is required for attach.' }
        if ($Session -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,100}$') { throw 'Invalid session name.' }
        $qSession = ConvertTo-BashLiteral $Session
        $script = "tmux attach-session -t $qSession"
        Invoke-PiScript $script -Interactive
        $exitCode = $script:PiExitCode
        if ($exitCode -ne 0) { exit $exitCode }
    }
    'sessions' {
        $script = "tmux list-sessions 2>/dev/null || true"
        Invoke-PiScript $script
        $exitCode = $script:PiExitCode
        if ($exitCode -ne 0) { exit $exitCode }
    }
    'stop' {
        if ([string]::IsNullOrWhiteSpace($Session)) { throw '-Session is required for stop.' }
        if ($Session -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,100}$') { throw 'Invalid session name.' }
        $qSession = ConvertTo-BashLiteral $Session
        Invoke-PiScript "tmux kill-session -t $qSession"
        $exitCode = $script:PiExitCode
        if ($exitCode -ne 0) { exit $exitCode }
    }
    'logs' {
        $qLogs = ConvertTo-BashLiteral $RemoteLogs
        $tailMode = if ($Follow) { '-f' } else { '' }
        $script = @"
set -e
logdir=$qLogs
latest=`$(find `"`$logdir`" -maxdepth 1 -type f -name '*.log' -printf '%T@ %p\n' | sort -nr | head -n 1 | cut -d' ' -f2-)
if [ -z `"`$latest`" ]; then echo 'No remote logs yet.'; exit 0; fi
tail $tailMode -n $Lines `"`$latest`"
"@
        Invoke-PiScript $script -Interactive:$Follow
        $exitCode = $script:PiExitCode
        if ($exitCode -ne 0) { exit $exitCode }
    }
    'tunnel' {
        $sshArgs = @('-N', '-o', 'ExitOnForwardFailure=yes', '-o', 'ServerAliveInterval=30', '-o', 'ServerAliveCountMax=3', '-L', "$Port`:127.0.0.1:$Port", $PiHost)
        & ssh @sshArgs
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
    'setup-python' {
        $qProject = ConvertTo-BashLiteral $RemoteProject
        $script = @"
set -e
cd $qProject
python3 -m venv .venv
.venv/bin/python -m pip install --upgrade pip
if [ -f requirements.txt ]; then .venv/bin/python -m pip install -r requirements.txt; fi
.venv/bin/python -m pip install debugpy
printf 'Python environment ready at %s/.venv\n' $qProject
"@
        Invoke-PiScript $script
        $exitCode = $script:PiExitCode
        if ($exitCode -ne 0) { exit $exitCode }
    }
    'python-debug' {
        if ([string]::IsNullOrWhiteSpace($EntryPoint)) { throw '-EntryPoint is required for python-debug.' }
        $qProject = ConvertTo-BashLiteral $RemoteProject
        $qEntry = ConvertTo-BashLiteral $EntryPoint
        $qArgs = @($Arguments | ForEach-Object { ConvertTo-BashLiteral $_ }) -join ' '
        $debugArgs = if ([string]::IsNullOrWhiteSpace($qArgs)) { '' } else { " $qArgs" }
        $script = @"
set -o pipefail
work=$qProject
cd `"`$work`"
if [ ! -x .venv/bin/python ]; then python3 -m venv .venv; fi
if ! .venv/bin/python -c 'import debugpy' >/dev/null 2>&1; then .venv/bin/python -m pip install debugpy; fi
mkdir -p $RemoteLogs
log=$RemoteLogs/`$(date -u +%Y%m%dT%H%M%SZ)-debug-`$`$.log
printf 'Waiting for debugger on 127.0.0.1:%s; log=%s\n' '$Port' `"`$log`"
.venv/bin/python -Xfrozen_modules=off -m debugpy --listen 127.0.0.1:$Port --wait-for-client $qEntry$debugArgs 2>&1 | tee -a `"`$log`"
exit `"`${PIPESTATUS[0]}`"
"@
        Invoke-PiScript $script -Interactive
        $exitCode = $script:PiExitCode
        if ($exitCode -ne 0) { exit $exitCode }
    }
    'vscode-config' {
        $resolvedSource = (Resolve-Path -LiteralPath $SourcePath).Path
        if (-not (Test-Path -LiteralPath $resolvedSource -PathType Container)) {
            throw "SourcePath is not a directory: $SourcePath"
        }
        $vscodeDir = Join-Path $resolvedSource '.vscode'
        $launchPath = Join-Path $vscodeDir 'launch.json'
        if (Test-Path -LiteralPath $launchPath) {
            throw "Refusing to overwrite existing VS Code config: $launchPath"
        }
        New-Item -ItemType Directory -Path $vscodeDir -Force | Out-Null
        $launch = @'
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Attach to Raspberry Pi",
      "type": "debugpy",
      "request": "attach",
      "connect": { "host": "127.0.0.1", "port": __PORT__ },
      "pathMappings": [
        {
          "localRoot": "${workspaceFolder}",
          "remoteRoot": "__REMOTE__"
        }
      ]
    }
  ]
}
'@
        $launch = $launch.Replace('__PORT__', [string]$Port).Replace('__REMOTE__', $RemoteProject)
        [IO.File]::WriteAllText($launchPath, $launch, [Text.UTF8Encoding]::new($false))
        Write-Output "Created $launchPath"
    }
}
