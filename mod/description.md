# Fabriklicht

Fabriklicht connects Factorio 2.1 to the RGB lighting of a Logitech G513 keyboard on macOS. A small Factorio mod reports game events to a native menu bar app, which controls the keyboard directly over USB.

## Features

- **Factory lighting:** The keyboard glows orange while Factorio is in the foreground. The effect covers the main keys and the numeric keypad.
- **Research complete:** `T` blinks green when a technology finishes researching.
- **Shield and health:** `F1` through `F12` show the shield first and then health once the shield is depleted. Partial segments are dimmed to show the remaining amount.
- **Alerts:** `M` blinks red while Factorio has an active alert for an attack, a destroyed entity, or a newly built enemy expansion base.
- **Damage feedback:** A brief red flash signals a drop in health or shield.
- **Loading animation:** A smooth orange bar moves across the keyboard during startup. Screen Recording permission lets the app track the visible Factorio loading bar; without it, progress is estimated from the game log.

## Requirements

- Factorio 2.1
- Factorio 2.1.10 or later, launched with `--enable-lua-udp 0`
- A Logitech G513 connected to the Mac over USB
- macOS and the Fabriklicht companion app

The companion app needs **Input Monitoring** permission to send lighting reports to the keyboard. It does not read keystrokes. **Screen Recording** permission is optional and is used only to follow the loading bar more closely.

## Installation

1. Add `--enable-lua-udp 0` to Factorio's launch options and restart the game.
2. Install and enable the Fabriklicht mod in Factorio.
3. Install and open `Fabriklicht.app` on the Mac that runs Factorio.
4. Grant Input Monitoring permission when macOS asks for it. Grant Screen Recording permission if you want the loading animation to follow the on-screen bar.
5. Connect the G513 over USB and bring Factorio to the foreground.

The mod sends small telemetry datagrams to `127.0.0.1:43821`. It does not create telemetry files. Factorio's `--enable-lua-udp` option is disabled by default; without it, the app cannot receive game state. In Steam, open Factorio → Properties → General and enter `--enable-lua-udp 0` in Launch Options. Restart Factorio after changing this option.

In multiplayer, Factorio requires the same gameplay mod on every participating player. The companion app only needs to run on the Mac whose keyboard should display the effects.

## Logitech G HUB

Fabriklicht writes lighting data to the G513 directly over USB. G HUB can also try to control the keyboard lighting, so its game lighting may compete with Fabriklicht. Close G HUB or disable its lighting control while using Fabriklicht if the colors do not update as expected.

Fabriklicht only changes keyboard lighting. It does not add items, entities, recipes, technologies, or gameplay changes to Factorio.
