# Raspberry Pi Hardware Inventory

Checked remotely on 2026-12-30 after the reported overnight power interruptions.

## Confirmed by the Running System

- Board: Raspberry Pi 3 Model B Rev 1.2; Raspberry Pi OS/Raspbian 13 (Trixie), 32-bit ARM (`armv7l`), Python 3.13.5.
- Ethernet `eth0` is up. Wi-Fi `wlan0` exists but is down.
- USB enumeration detects a TP-Link UB500 Bluetooth adapter. BlueZ lists two controllers: the Pi's built-in Bluetooth controller and the USB adapter; the built-in controller is currently the default.
- ALSA exposes the Pi headphone output and HDMI audio. HDMI video reports disconnected. No separate USB audio device was enumerated.
- GPIO controller devices exist. `vcgencmd get_throttled` returned `0x0`, and the current boot had no kernel error entries at inspection time.

## Not Confirmed or Not Currently Exposed

- Linux does not enumerate rotary encoders as devices. The archived configuration expects left encoder BCM GPIO 22/27/17 and right encoder BCM GPIO 26/6/13. These are historical software assignments, not verified wiring.
- The archived display adapter identifies the OLED as SSD1309 over SPI (`spi(device=0, port=0)`). SPI was disabled in the initial inspection; it has since been enabled as described below. The presence of SPI device nodes does not prove that the OLED is physically wired.
- There is no `/dev/i2c-*` node. I2C is not needed by the archived SSD1309 SPI configuration.
- GPIO enumeration cannot establish whether the two knobs, OLED, amplifier, or other passive peripherals are physically connected.

## SPI Enablement Follow-Up

SPI was enabled with `dtparam=spi=on` in `/boot/firmware/config.txt`, followed by a clean reboot. The Pi now exposes `/dev/spidev0.0` and `/dev/spidev0.1`. This confirms the SPI controller is available; SPI does not enumerate a connected OLED, so a display probe or visual check is still needed to confirm panel wiring and operation.

## Power and Reboot Context

The Pi reported a boot time of `2026-12-30 13:48:01` after SPI was enabled. The `0x0` throttle result only describes firmware flags for the current boot; it cannot rule out power loss before that boot. No persistent power-event history was available in the inspected current-boot kernel log.

To validate the OLED, run a minimal SSD1309 display probe and confirm visible output. Confirm the physical wiring before treating the archived GPIO mappings as authoritative.
