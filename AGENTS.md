# Repository Guidelines

## Project Structure & Module Organization

This is a Raspberry Pi vintage-radio controller written in Python. `module/` contains the main application components for audio playback, display updates, rotary controls, and device handling. Feature experiments and earlier implementations live in `Bluetooth_Media_Control/`, `Volume_Control/`, `Display_Control/`, and `Misc/`. `DevTests/` contains standalone hardware and library experiments, not a centralized test suite. `Bluetooth_Pairing/` holds setup scripts, `mediafiles/` holds project images, and `fontawesome5/` contains bundled font assets. Keep changes in the feature directory that owns the behavior and avoid committing generated `__pycache__/` files.

## Build, Test, and Development Commands

There is no build configuration, dependency manifest, or automated test command in this repository. The root `run` file is currently a stub, not an application launcher. For remote development, see `docs/remote-development.md` and use `tools/pi-dev.ps1` to deploy any source directory, run commands with captured logs, open an SSH shell, or forward a debugger port. Run a specific Python module or experiment directly on a Raspberry Pi, for example:

```sh
python3 module/initial.py
python3 DevTests/DisplayTemplate.py
```

These scripts may require Raspberry Pi GPIO, OLED, Bluetooth, audio, or system packages and connected hardware. Check a script’s imports and configuration before running it; validate hardware behavior on the target device.

## Coding Style & Naming Conventions

Use Python 3 and four spaces for indentation. Follow the surrounding file’s conventions: this repository has legacy spellings and mixed module naming, so avoid unrelated renames. Use descriptive `PascalCase` for classes and `snake_case` for functions and variables in new code. Keep hardware configuration and device-specific values near the modules that use them, and avoid embedding machine-specific paths or credentials.

## Testing Guidelines

No test framework or coverage requirement is configured. Treat `DevTests/` files as manual experiments rather than automatically discovered tests. For changes to control or display behavior, run the relevant script on the Raspberry Pi with the corresponding device attached and record the expected interaction in the change description. For hardware-independent edits, at minimum run `python3 -m py_compile path/to/changed_file.py`.

## Commit & Pull Request Guidelines

Recent commits use short, informal descriptions and do not follow a consistent prefix convention. Write a concise imperative subject that states the change (for example, `Add rotary handling for source selection`). Pull requests should summarize the behavior changed, list hardware or manual checks performed, mention any setup/configuration needs, and include a photo or screenshot when a display or physical interaction changes.

## Security & Configuration Tips

Bluetooth pairing and device-control scripts can change system state. Review shell commands before running them, and keep personal device identifiers, credentials, and machine-specific settings out of commits.
