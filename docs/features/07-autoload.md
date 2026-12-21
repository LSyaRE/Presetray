# 07 · Autoload per device

Screen: [Autoload](https://claude.ai/artifact/2Ep1P4EEiqfBx2G3F6qYri#artboard-Autoload).

## Goal

Load a preset automatically when a device connects: speakers → Musica, Bluetooth headphones → Bass.
EasyEffects already does this; effects_arch only edits its rules.

## What EasyEffects offers

- Rule files in `~/.local/share/easyeffects/autoload/output/` and `.../input/` (both exist, empty here).
- **To confirm before writing code:** the exact file name and JSON keys. Create one rule in
  EasyEffects' own interface, then read the file it writes; expected something like
  `{"device": "...", "device-description": "...", "device-profile": "...", "preset-name": "..."}`.
- **To confirm:** whether EasyEffects 8 has a "fallback preset" for unmatched devices (the design's
  "When no rule matches" row). If it doesn't, drop that row.

## What the system offers

- Device list: `pactl -f json list sinks` / `list sources` (PipeWire's PulseAudio layer) gives each
  device's name, description and active port/profile. Check `pactl` is installed; `pw-dump` is the
  alternative.

## What to build

| Layer | Change |
|---|---|
| `easyeffects.odin` | `list_autoload_rules(kind)`, `write_autoload_rule`, `delete_autoload_rule` (trash, as 04), in EasyEffects' exact format. |
| `devices.odin` (new adapter) | `list_devices(kind)` from `pactl -f json`, marking which are connected. |
| `worker.odin` | Device listing on a thread (spawning `pactl`). |
| `app.odin` | `Screen.Autoload`; `App.rules`, `App.devices`; actions `Set_Rule{device, preset}`, `Toggle_Rule`, `Remove_Rule`. Rules for devices that aren't connected stay listed. |
| `view.odin` | `draw_autoload`: Output/Input tabs, one row per device (name, port, preset select, on/off), "+ Choose preset" for devices without a rule. Needs a small dropdown per row: generalise the current select into a reusable widget. |
| `ui.odin` | Generic dropdown widget (extracted from `draw_select`/`draw_dropdown`), toggle (01). |
| `i18n.odin` | Screen strings. |

## Edge cases

- Device names are technical (`alsa_output.pci-0000_11_00.6.analog-stereo`): show the description,
  keep the name for matching.
- A rule pointing at a deleted preset: show it in red with "preset missing".
- Same device with several profiles (headphones vs speakers port): one rule per profile if
  EasyEffects distinguishes them.

## Tests

- Rule file round trip against a fixture written by EasyEffects itself.
- `pactl` JSON parsing from a captured fixture.

## Done when

A rule made in effects_arch shows up in EasyEffects' own autoload screen, and plugging the device in
loads the preset.
