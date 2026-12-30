# Initial System Design

**Status:** architecture proposal for discussion. It describes boundaries and a first vertical slice; it does not define implementation APIs yet.

## Design Goals

- Keep screen behavior and navigation usable on a desktop and on the Pi 3B OLED.
- Keep the basic radio useful with two knobs, local media, and Bluetooth.
- Make optional features depend on detected hardware capabilities and a selected board profile.
- Keep configuration declarative and validated; keep executable behavior in reviewed code.

## Runtime Boundaries

```mermaid
flowchart LR
  Hardware[GPIO knobs] --> Input[Input adapter]
  Sim[Desktop controls] --> Input
  Input --> Interaction[Interaction controller]
  Interaction --> App[Application state and commands]
  Audio[Bluetooth and local audio adapters] <--> App
  App --> Presenter[Screen presenter]
  Presenter --> Renderer[Shared pixel renderer]
  Renderer --> OLED[SSD1309 SPI display]
  Renderer --> Preview[Desktop preview window]
```

The application core owns navigation, playback state, preferences, and commands. Adapters translate platform details into typed application events. The renderer consumes screen models and draws to a small display interface; the real adapter targets Luma/OLED and the desktop adapter presents the same logical frame at an integer scale.

Proposed Python package boundaries are `core/` for state, events, navigation, and commands; `ui/` for screen models and renderers; `ports/` for display, input, playback, clock, and storage contracts; and `adapters/` for GPIO, OLED, desktop, Bluetooth, and local playback integrations. Keep modules small and introduce a boundary when a second adapter or test double needs it.

## Navigation and Screen Data

Use versioned JSON for screen parameters, navigation, and themes. Validate each file against a schema at startup and report the file and field on failure. A screen registry maps stable IDs such as `home`, `player`, and `good_morning` to approved renderer types. Navigation data describes menu groups, leaves, destinations, and transitions. A startup transition can show `good_morning` for 3000 ms before opening `home`.

JSON may select known renderer and action IDs, pass text or layout values, and name approved data bindings. It must not import Python modules, evaluate expressions, or execute arbitrary commands. The menu tree stays separate from the screen registry and the navigation stack, so a screen can be reached from multiple places and return to its caller. Information screens update on state changes or a declared cadence.

The input adapter emits rotation deltas and short/long presses. The interaction controller applies context policy: menus move selection on rotation, short press activates or enters, and long press returns. A screen may opt into page changes or volume control through a shared policy. The desktop simulator emits the same events as the GPIO adapter.

## Hardware and Media Profiles

Start with the observed Pi 3B, 32-bit OS, and the historical SSD1309 128 × 64 SPI display profile. Record actual wiring and display orientation when the panel is visually verified. Profiles describe available capabilities such as SPI OLED, GPIO encoders, Bluetooth, local audio, HDMI, or gamepad input. Combine the board model with runtime detection; a Pi 5 does not imply that every expansion is connected.

Represent playback through source adapters that expose common metadata, transport commands, and capabilities. Bluetooth control and local-file playback share a presentation model while retaining their backend-specific limits. Phone calls stay outside the radio scope. Seek and media format support are exposed only when the active backend supports them.

## Development and First Vertical Slice

Keep the current SSH deploy, logs, and debug workflow as the hardware validation path. Local preview uses mock clock, network, and player state. Deploy resource data and application code through the same reviewable workflow; later add versioned manifests and rollback after the first runtime exists.

First implement a vertical slice with a schema-validated `good_morning` screen, a three-second transition to a clock/home screen, one menu, and simulated rotation and short/long clicks. Render the same frame through the desktop and OLED adapters. Add unit tests for navigation and input policy, preview tests for screen output, then perform a Pi hardware check. This demonstrates the architecture before audio, resource updates, games, or Pi 5 expansion are added.

## Decisions to Resolve During the Slice

- Confirm the physical OLED wiring, orientation, and visible output after SPI enablement.
- Choose the GPIO event library and whether a shared control policy assigns volume by context or by a dedicated knob.
- Select and validate local playback and Bluetooth control backends on the Pi 3B.
- Define the initial JSON schemas only after the first screen and transition requirements are implemented in the preview.
