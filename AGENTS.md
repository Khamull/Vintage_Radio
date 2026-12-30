# Repository Guidelines

## Purpose and Structure

This repository is preparing a new Raspberry Pi vintage-radio application. The earlier experiments, UI prototypes, controller scripts, bundled fonts, and hardware photos are preserved under `history/legacy/` as reference material; they are not the active application and may not run on the current OS. Start new runtime code in a clearly named source package and keep hardware-independent behavior separate from Pi adapters.

## Development Environment

Use the remote workflow in `docs/development-environment/remote-debugging.md` for deploy, run, logs, tmux sessions, Python attach debugging, and SSH tunnels. `docs/development-environment/hardware-inventory.md` records the Pi hardware snapshot and what could not be verified remotely. The proposed new runtime boundaries are in `docs/architecture/initial-system-design.md`; project direction is in `initial_considerations.md`. The PowerShell helper is `tools/pi-dev.ps1`; deploys skip local secrets and generated files.

## Coding and Configuration

Use Python 3, four spaces, descriptive `snake_case` names for functions and variables, and `PascalCase` for classes. Keep configuration explicit and avoid hard-coded user paths, credentials, or assumptions that a GPIO peripheral is physically attached. Keep the archived legacy tree out of import paths and deployments.

## Testing

No application test suite exists yet. For new hardware-independent behavior, add focused automated tests with the implementation. For hardware adapters, test with a mock locally, then use the remote Pi workflow for physical checks. Record the board, connected peripheral, command, and observed result when a test depends on hardware.

## Commits and Changes

Use concise imperative commit subjects. Keep documentation in English. Pull requests or commits that change hardware behavior should identify required wiring, OS interfaces, and manual validation. Do not commit `.env` files, keys, `novasinfos*`, virtual environments, caches, or runtime logs.
