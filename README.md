# Vintage Radio

A Raspberry Pi project exploring a vintage-style car radio with modern media controls, a small pixel-oriented display, and two rotary controls. The original experiments are archived for reference; the new application architecture has not been started yet.

## Start Here

- [Project direction and initial considerations](initial_considerations.md)
- [Initial system design proposal](docs/architecture/initial-system-design.md)
- [Current Raspberry Pi hardware inventory](docs/development-environment/hardware-inventory.md)
- [Remote deploy and debug workflow](docs/development-environment/remote-debugging.md)
- [Archived legacy project](history/README.md)

## Remote Development

The desktop helper `tools/pi-dev.ps1` can deploy any source folder to the Raspberry Pi, run arbitrary commands with timestamped logs, manage persistent tmux sessions, and forward debugger ports over SSH. See the remote development guide before deploying code.
