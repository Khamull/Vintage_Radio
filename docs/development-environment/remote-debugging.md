# Remote Development on the Raspberry Pi

The Raspberry Pi is available as the SSH host `vintage-radio` (`radio@192.168.1.155`). The local SSH config uses the already loaded SSH agent key. Remote development files live under `/home/radio/dev`: deployed workspaces, run logs, temporary uploads, and tmux run sessions. No application service is enabled by this setup.

## Deploy and Run Any Project

Use the PowerShell helper from the repository root or another working directory:

```powershell
.\tools\pi-dev.ps1 deploy -SourcePath . -Project radio-ui
.\tools\pi-dev.ps1 run -Project radio-ui -Command "python3 -u app.py"
.\tools\pi-dev.ps1 logs -Project radio-ui -Follow
```

`deploy` packages the selected directory and copies it to `/home/radio/dev/workspaces/<project>`. It skips Git metadata, virtual environments, caches, editor settings, `node_modules`, `.env*`, and `novasinfos*`. When deploying this repository root, it also skips `history/`. Existing remote files are overlaid and are not deleted. `run` executes any shell command in the remote project, streams output to the desktop, and writes a timestamped log under `/home/radio/dev/logs/<project>`.

For a process that should survive a disconnected SSH window, use `start`, then inspect or reconnect:

```powershell
.\tools\pi-dev.ps1 start -Project radio-ui -Command "python3 -u app.py"
.\tools\pi-dev.ps1 sessions
.\tools\pi-dev.ps1 attach -Session radio-ui-20261229153000
.\tools\pi-dev.ps1 stop -Session radio-ui-20261229153000
```

The session name printed by `start` is the value for `attach` and `stop`. Use `shell` for an interactive shell in the deployed workspace.

## Python Debugging from the Desktop

Deploy the source first. Start a tunnel in one PowerShell window:

```powershell
.\tools\pi-dev.ps1 tunnel -Port 5678
```

In a second window, start the remote debug adapter:

```powershell
.\tools\pi-dev.ps1 setup-python -Project radio-ui
.\tools\pi-dev.ps1 python-debug -Project radio-ui -EntryPoint app.py
```

`setup-python` creates a project `.venv`, installs `requirements.txt` when present, and adds `debugpy`. `python-debug` waits for the desktop debugger. Generate an attach config in the local source folder with `.\tools\pi-dev.ps1 vscode-config -SourcePath . -Project radio-ui`; the helper refuses to overwrite an existing VS Code config. Select **Attach to Raspberry Pi** in VS Code and press F5. The tunnel binds locally and forwards only through SSH. Other languages can use the same `tunnel` action with the port expected by their remote debugger.

## Hardware and Limits

Commands run as user `radio`; no root service, auto-start behavior, or application dependencies are assumed. GPIO, I2C, SPI, Bluetooth, audio, and display access still depend on the target code and connected hardware. Keep a foreground `run` attached while checking early errors, then use `logs -Follow` for ongoing output. The Pi 3B has limited memory, so deploy source and build on the Pi only when the target runtime requires it.
