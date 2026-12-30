# Initial Considerations — Vintage Radio

## Project vision

Vintage Radio began as a radio for a classic VW: a period-looking front panel with two knobs and a small display, without major changes to the dashboard. The goal is to grow that idea into a modular system that gives owners more freedom to choose features while preserving the simplicity of a radio.

The digital display should combine useful information with the nostalgia of old games, using pixel art as its visual language. The basic configuration should still look and work like a radio. More demanding features, such as HDMI, emulation, and external controllers, can form an expanded configuration for vehicles with more room or motorhomes.

## Requirements and ideas already established

### Remote development and validation

- Deploying code to the Raspberry Pi over the network is essential.
- It must be possible to start the application, inspect logs, debug, and validate behavior on the Pi remotely.
- The ideal workflow lets contributors experiment locally, approve the result, and send the same version to the Pi for real hardware testing.
- Deployment should report whether the application started and allow recovery to a previous version if the new one fails. The network should help development, but basic radio functions must not depend on internet access.

### Screens, menus, and simulator

- Screens should be previewable on a desktop before they are used on the hardware.
- The local preview should reproduce the physical display's dimensions, style, and behavior, and use the drawing and update capabilities available through Luma Core.
- It should be possible to create simple screens such as “GOOD MORNING, BEAUTIFUL!”, as well as player, menu, and information screens.
- A screen should declare what it displays and where its data comes from. An information screen should refresh when its data changes or at a defined interval.
- A menu should behave consistently: rotation moves up or down; a short click confirms or enters; a long click can go back or open a secondary action.
- The simulator should accept virtual rotation and short/long click events to validate the full interaction, not just a static image.
- The same screen and interaction logic should power both the preview and the physical display. This reduces differences between what was approved on the desktop and what appears in the car.

### Knobs and interaction

- The knobs can have predefined primary roles; for example, one dedicated to volume and another to navigation/playback.
- Gestures can change with context as long as their rules remain predictable and reusable across screens.
- Menus, information screens, and the player should respond coherently. Users should not have to relearn the controls in each section.
- The interface must work with two physical controls and must not depend on a keyboard, mouse, or touchscreen.

### Audio and sources

- Control Bluetooth playback associated with the radio: volume, next/previous track, pause/resume, and, when supported, seeking/fast-forward within a track.
- Handling phone calls is out of scope.
- Play local audio files with broad format coverage and show metadata, path/file name, elapsed time, and duration, like a modern player, rendered in pixel art.
- Clearly indicate the active source: local, Bluetooth, or network.
- Supported formats should be defined and validated with the selected audio backend. “Every format in existence” is not a realistic promise without limits because formats, codecs, and damaged files vary.
- Network sources can be considered, but local playback and Bluetooth should remain useful without an internet connection.

### State, connectivity, and presentation

- The basic interface should include a clock, playback source, and network status.
- The device should preserve useful state, such as volume, last source, and playback state, with clear rules for resuming after shutdown.
- It should connect automatically when the car starts and shut down cleanly when the car is turned off.
- Support for multiple Bluetooth devices is desirable but optional. The interface should make it clear which device is connected and how to switch or prioritize devices.

### Games and expansion

- Include small pixel-art games, with ideas such as Lunar Lander, Asteroids, and Pong.
- Games and other visually engaging experiences should be treated as parked-only modes so they do not compete with information and controls needed while driving.
- A more powerful configuration, such as a Raspberry Pi 5, could enable HDMI, USB/Bluetooth controllers, emulators, and use with a motorhome TV.
- The simpler configuration, potentially based on a Pi Zero, should stay focused on radio, music, and connectivity.

## Physical constraints and product decisions

The front panel must respect the original opening, available depth behind the dashboard, knob clearance, cable routing, and ventilation. The screen must be readable in daylight and at night, with adjustable brightness, and should not require prolonged attention while the vehicle is moving. The knobs' mechanical feel—including position, detents, and ease of finding each by touch—is part of the product.

The Raspberry Pi also needs a vehicle-appropriate power solution that accounts for electrical noise, heat, startup, shutdown, and recovery after power loss. Installation can vary between classic car models. Therefore, board size alone should not define the modules; profiles must also describe capabilities, connections, and power requirements.

A useful conceptual division is:

1. **Common front panel:** display, knobs, and visual identity.
2. **Radio base:** audio, Bluetooth, storage, controls, and state.
3. **Hardware profile:** available features based on the board and installed peripherals.
4. **Expansion features:** HDMI, gamepads, emulators, and parked-use applications.

The Pi Zero and Pi 5 can share the user experience and software concepts without promising the same features. The interface can hide options unsupported by the installed profile.

## Review of the current repository

The legacy archive contains useful experiments with GPIO, rotary encoders, display, and playback. `history/legacy/module/Controll.py` brings together many control actions; `history/legacy/module/AudioPlayer.py` separates some audio operations; `history/legacy/module/MainDisplay.py` points toward multiple screens; and `history/legacy/module/RotaryDigest.py` suggests a layer for translating physical gestures into more abstract events.

The main limitation is that these elements do not yet form a cohesive product. Global state in `history/legacy/module/config.py`, callbacks that mix input with audio actions, numeric source/mode values, and old experiments mixed with the main path make changes risky. The valuable direction to preserve is separating knob events, application state, player logic, and rendering. The desktop preview should use the same screen model as the hardware instead of a separate visual implementation.

## Screens and navigation declared in JSON

Describing navigation in JSON is a valid approach and fits the goal of editing the experience without spreading menu rules throughout the code. A navigation tree is natural: menu nodes (branches) group options or submenus, while leaves open a screen or request an action. This resembles the GoF Composite pattern: both simple items and containers can be treated as navigation items, while containers also have children.

Navigation, however, is more than a tree. A three-second startup screen is a timed transition; a player screen may be opened from several routes; settings may need to return to the caller. This is closer to a screen flow/state machine with a menu tree inside it. Model these concerns separately:

- **Screen registry:** stable IDs and the renderer type that draws each screen (`home`, `player`, `splash`, `settings`).
- **Layout and visual data:** parameters, text, regions, and fonts accepted by each screen type.
- **Navigation tree:** groups, item order, destination screen, and final action.
- **Transitions:** startup, timer, click, return, and system events.
- **Actions:** known IDs such as `play_pause`, `select_source`, or `open_screen`, resolved by application code.

Conceptual navigation example (not a final schema):

```json
{
  "start": {"screen": "good_morning", "duration_ms": 3000, "then": "main"},
  "menus": {
    "main": [
      {"label": "Local player", "action": "select_source", "value": "local"},
      {"label": "Bluetooth", "action": "select_source", "value": "bluetooth"},
      {"label": "Settings", "children": "settings"}
    ],
    "settings": [
      {"label": "Brightness", "screen": "brightness"},
      {"label": "Back", "action": "back"}
    ]
  }
}
```

The `good_morning` screen and its appearance should be defined in the screen registry/layout, not embedded in the menu tree. To add a simple declarative screen, register an ID, choose an existing renderer (for example, a text screen), pass its content, and point a route or transition to it. A screen with new visual behavior may need a new Python renderer; JSON configures that renderer rather than replacing all drawing logic.

Avoid putting Python code, arbitrary module names, or executable expressions in JSON. The file should contain data and references to allowed IDs; the application validates those IDs and maps each action to a known implementation. This makes configuration safer, easier to validate, and less coupled to internal names. It also allows the app to report a missing screen, unknown action, empty menu, or route without a destination before deployment.

Navigation gestures should be interpreted by the active context. In a menu, rotation moves the cursor and a click opens a leaf, executes an action, or enters a submenu. On an information screen, rotation can change pages or do nothing, while the current screen refreshes according to its policy. A long click can go back. JSON can declare these policies, but basic gestures should come from a small, consistent set of behaviors so each menu does not become a different control scheme.

### Preview principle

The preview should not be a separate visual copy. The application should render through an abstract display interface, with a real Luma backend for the OLED and a virtual backend for desktop. The virtual backend can show an enlarged image, receive simulated knob events, control the clock and mock data, and log selected actions. This validates both appearance and navigation. Remote deployment then becomes hardware validation, not the first time the screen and flow can be seen.

## Current reference hardware: Raspberry Pi 3B and green OLED

The first reference platform is a Raspberry Pi 3B with the green OLED shown in the project images. Existing display code uses Luma.OLED with an SSD1309 controller, SPI interface, and 128 × 64 pixel coordinates (`history/legacy/Display_Control/DisplayTemplate.py` and `history/legacy/DevTests/SSD1309TestI.py`). The Pi now exposes SPI device nodes, but the physical OLED still needs a display probe and visual confirmation. This should be recorded as the known prototype configuration, not as a requirement for every future radio: similar OLED modules can use a different controller, interface, or orientation. See `docs/development-environment/hardware-inventory.md` for the latest observed hardware state.

For the first UI experience, optimize for the 128 × 64 monochrome display: contrast, readability, bitmap/pixel fonts, icon composition, and simple transitions. The content is small enough to redraw complete frames; however, information screens do not need to redraw without a reason. Each screen should declare an update cadence or policy, such as `on_change`, once per second, or a temporary animation. The desktop preview should use the same logical dimensions and enlarge the image by integer multiples to preserve the pixels.

The Pi 3B is a good starting platform for validating the radio, display, network, and deployment workflow. HDMI, games, and audio capabilities should be measured on the real hardware before promising a complete experience; the current prototype does not automatically validate that full scope. SPI settings, pins, orientation, rotation, and controller should live in a hardware profile separate from layouts and menus.

## Pixel fonts, themes, and resource packages

Creating and installing pixel fonts should be a system capability, not a dependency on Font Awesome. The repository already contains several font files, including `.bdf`, `.ttf`, and icon fonts. This shows that local fonts are viable, but there is not yet a consistent way to catalog, preview, update, or select them as the default.

A font should be treated as a resource with an ID and metadata such as name, file, supported sizes, character set, and attribution/license. The UI can request a role without binding a screen to a particular file: primary, small, title, or icon font. For truly pixelated fonts, integer sizes and alignment to the pixel grid should be preserved. The preview should show sample characters and real system strings, since accents, symbols, and missing glyphs can affect a Portuguese interface.

Themes should configure standard layouts without duplicating every screen. A theme can select fonts by role, sizes, spacing, frames, icons, alignment, animations, and contrast levels. Since the current OLED is monochrome green, a theme should not assume an RGB palette; it can control values such as lit/unlit pixels, inverted highlights, and brightness, within the display's capabilities. A selected theme can be saved as the system default, with a preview before applying it and an option to return to the previous theme.

Fonts, themes, icons, and configurable layouts can be distributed as small resource packages over the same remote deployment infrastructure, but with an update lifecycle independent of the main code. Each package should have a manifest with an ID, version, files, and dependencies; the application validates resources before activating them. Updates should be atomic: if a file is missing, a font is invalid, or a layout references a missing ID, the system keeps the previous version. A user should be able to install a font or theme, preview it on desktop, select it for testing on the Pi, and only then set it as the default.

This suggests separating three kinds of extensions:

- **Visual content:** images, icons, and fonts.
- **Presentation data:** themes, declarative layouts, and navigation configuration.
- **Behavior:** renderers and actions implemented and versioned in code.

The boundary matters: updating a font or theme can be a lightweight data package. A screen with genuinely new behavior may still require a code update unless it is composed from existing renderers and actions. This means “add a screen remotely” can be simple when it uses known components, without promising that arbitrary behavior can be created with JSON alone.

## Initial roadmap

### 1. Define the basic radio

Set the minimum behavior: startup, status indication, playback source, volume/track/pause controls, preference persistence, and safe shutdown. Define each knob's role and short/long click gestures.

### 2. Establish the remote development workflow

Use the established network deployment, remote logs, and debugger workflow while designing application health reporting and rollback. Validate each new version on the Raspberry Pi and keep a known-good version available. See `docs/development-environment/remote-debugging.md` for the current workflow.

### 3. Separate events, screens, and data

Define common rotation/click events, explicit application state, and contracts for audio sources. Organize screens as components that receive data and declare how they draw and update. Menus and information screens can share visual foundations without sharing the same behavior.

### 4. Build the interactive preview

Run the real screen renderer on desktop with a virtual display. Add simulated knob controls, short/long clicks, and source switching. The goal is to draw, navigate, and review locally before sending to the Pi.

### 5. Consolidate audio and persistence

Validate Bluetooth, the local player, metadata, timing, sources, and supported formats. Define resume, reconnection, device selection, and offline behavior. Also verify power, startup, and safe shutdown on real hardware.

### 6. Add themes and visual resource updates

Create a font catalog and typographic roles, preview fonts and themes with real text, define themes as data, and support installing, validating, testing, and rolling back small resource packages. Allow a tested theme to become the system default.

### 7. Add hardware profiles and entertainment

Once the radio experience is stable, add small games for parked use. Then explore the expanded profile with HDMI, external controllers, and emulation, especially for motorhomes.

## Open questions

- What display resolution and aspect ratio should be the primary target?
- Should the radio receive Bluetooth audio from a phone, control media players on other devices, or both? Available controls can vary by Bluetooth profile and device.
- Does “advance music” mean switching tracks, seeking within a track, or both gestures?
- How should multiple devices be selected: most recently connected, configured priority, or manual selection?
- Which local formats and codecs will be officially supported?
- How will the system detect ignition-off, and how long should it wait before shutting down?
- Will games be controlled only with the knobs in the basic version, or require a gamepad in the expanded profile?
- Will the Pi 5 profile be installed inside the radio or can it be a separate unit connected to the same front panel?
- Which screen layouts should be configurable from data alone, and which require new renderer code?
- Should the font/theme preview include a simple desktop editor, or start with config files and a live preview only?
