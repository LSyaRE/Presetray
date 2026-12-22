<p align="center"><img src="docs/presetray.svg" width="128" height="128" alt=""></p>

# Presetray

<p align="center">
<a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--or--later-blue" alt="License: GPL-3.0-or-later"></a>
<a href="https://github.com/LSyaRE/Presetray/releases"><img src="https://img.shields.io/github/v/release/LSyaRE/Presetray" alt="Latest release"></a>
<img src="https://img.shields.io/badge/platform-Linux-informational" alt="Platform: Linux">
<img src="https://img.shields.io/badge/EasyEffects-8.x-success" alt="EasyEffects 8.x">
</p>

**A preset manager and system tray switcher for EasyEffects on Linux, with 16 tuned presets for music, films, games and microphones.**

Presetray is a small, fast Linux app for managing your [EasyEffects](https://github.com/wwmm/easyeffects) presets. Switch between sounds from the system tray, see what each preset does at a glance, and create, edit or delete presets without opening EasyEffects. It works directly with EasyEffects' own files, so nothing gets out of sync, and deleted presets go to the trash where you can get them back.

EasyEffects stays the audio engine: Presetray only manages its presets.

<p align="center"><img src="docs/screenshots/main.png" width="640" alt="Presetray's main screen: the active output preset, its effects and its equalizer curve"></p>

## Features

- **Switch presets** for output (speakers, headphones) and input (microphone), and see which one is active.
- **See what a preset does**: its effects in order, and a small curve of its equalizer.
- **Most used presets**, one click away.
- **Turn all effects on or off** at once.
- **New, duplicate and delete** presets. Deleted presets go to the desktop trash, so you can restore them.
- **Preset editor**: rename a preset; add, remove, reorder and switch its effects on or off; adjust their settings with sliders and switches, using the ranges and defaults EasyEffects itself uses; edit the equalizer's band gains on a chart. "Apply and listen" lets you hear your changes while you edit.
- **Autoload**: choose which preset EasyEffects loads for each playback or recording device.
- **Recommended presets** for music, films, games and your microphone, tuned by Presetray. They are added on the first start if EasyEffects has none; otherwise Presetray asks once, and the Recommended screen adds them any time. Your own presets are never replaced.
- **System tray icon** (on desktops with a tray, such as KDE Plasma) to switch presets, turn effects on or off and start at login.
- Works from the keyboard (F1 shows help for the current screen).
- English and Spanish interface.

Your presets are never overwritten in place: files are written to a temporary file and then renamed, and if a preset changed on disk while you were editing it, the app asks before saving.

## Screenshots

| | |
|---|---|
| <img src="docs/screenshots/recommended.png" alt="The Recommended presets screen, with Add and Added for each preset"> | <img src="docs/screenshots/editor.png" alt="The preset editor: effects in processing order, with settings, on/off and reorder"> |
| Recommended presets: add any of them, or all at once | The preset editor |
| <img src="docs/screenshots/ask.png" alt="The one-time question: add the recommended presets?"> | |
| Asked once, on the first start, if you already have presets | |

## Recommended presets

Most EasyEffects preset packs are genre curves ("Rock", "Jazz") that sound alike or barely change anything. Presetray's presets are organised by what you are doing instead, and were tuned by listening until the difference is clear. Each one ends in a limiter, so none of them clip.

| Output preset | What it's for |
|---|---|
| Neutral | No colour: only protection against distortion |
| Bass Boost | Strong, deep bass |
| Electronic Bass | Sub-bass and sparkle for electronic music |
| Gentle V | Fuller bass and treble for rock and pop |
| Warm | Warm and smooth, for jazz and acoustic music |
| Bright | More clarity and detail |
| Low Volume | Keeps bass and treble at low volume |
| Movie Night | Clear dialogue, tamer explosions |
| Spoken Word | Podcasts and videos: clear, even voices |
| Gaming | Footsteps and details stand out |
| Headphone Crossfeed | Music on headphones sounds less inside your head |
| Laptop Speakers | Fuller sound from laptop speakers |

| Input (microphone) preset | What it's for |
|---|---|
| Clear Call | Calls and meetings |
| Podcast Voice | Recording your voice, softer "s" sounds |
| Stream Chat | Streaming and game voice chat |
| Noisy Room | Strong noise removal for loud rooms |

They are plain EasyEffects preset files in [`presets/`](presets/): you can also copy them into `~/.local/share/easyeffects/output/` and `input/` by hand, without Presetray.

## Install

**Any distribution:** download `presetray-linux-x86_64.tar.gz` from the [latest release](https://github.com/LSyaRE/Presetray/releases/latest), unpack it and run `./presetray`. It needs glibc 2.35 or newer (Ubuntu 22.04+, Debian 12+, Fedora, Arch…).

**Arch Linux, CachyOS, EndeavourOS, Manjaro:** build the package from this repository, which also adds Presetray to your application menu:

```sh
git clone https://github.com/LSyaRE/Presetray
cd Presetray/packaging/aur/presetray-bin
makepkg -si
```

Remove it with `sudo pacman -R presetray-bin`. (It isn't in the AUR yet.)

**From source:** see [Build and run](#build-and-run).

## Requirements

- Linux with [EasyEffects](https://github.com/wwmm/easyeffects) 8.x (tested with 8.3.3)
- `pactl` (PipeWire or PulseAudio) for the Autoload screen
- `gio` (GLib) to move deleted presets to the trash
- `fc-match` (fontconfig) and `libdbus-1`, which almost every desktop Linux system has

To build it you only need the [Odin](https://odin-lang.org/) compiler. raylib ships with Odin, so there is nothing else to install.

## Build and run

```sh
odin build . -o:speed -out:presetray
./presetray
```

Start it hidden in the tray (this is what "Start at login" uses):

```sh
./presetray --tray
```

Remake the screenshots in `docs/screenshots/` (uses throwaway folders, never your presets):

```sh
tools/screenshots.sh
```

Run the tests:

```sh
odin test .
```

## Where your data lives

Presetray has no data format of its own. It uses EasyEffects' files:

| What | Where |
|---|---|
| Output presets | `~/.local/share/easyeffects/output/` |
| Input presets | `~/.local/share/easyeffects/input/` |
| Autoload rules | `~/.local/share/easyeffects/autoload/{output,input}/` |

Its only files of its own are in `~/.config/presetray/`: your language choice (`language`) and whether it has asked about the recommended presets (`recommended`).

## Project layout

| File | What it does |
|---|---|
| `main.odin` | The main loop |
| `app.odin` | App state and the code that changes it |
| `view.odin`, `view_editor.odin`, `view_autoload.odin` | The screens |
| `ui.odin` | Colors, fonts and widgets |
| `easyeffects.odin` | EasyEffects commands and preset files |
| `recommended.odin`, `view_recommended.odin`, `presets/` | The recommended presets and their screen; the JSON files are made by `tools/gen_recommended_presets.py` |
| `audio_devices.odin` | Playback and recording devices |
| `worker.odin` | Background threads |
| `tray.odin`, `dbus.odin` | Tray icon and menu |
| `i18n.odin` | Translations |
| `effect_params.odin` | Effect settings, generated by `tools/gen_effect_params.py` from EasyEffects' sources |

`PRODUCT.md` describes the product in detail, and `docs/features/` has one design note per feature.

## FAQ

**Is Presetray a replacement for EasyEffects?** No. EasyEffects does the audio processing; Presetray is a lighter front end for its presets: switching them from the tray, seeing what each does, editing them and choosing which loads per device.

**Where can I find good EasyEffects presets?** Presetray ships 16 (see [Recommended presets](#recommended-presets)). They work in EasyEffects with or without Presetray.

**How do I switch EasyEffects presets from the system tray?** Run Presetray (or `presetray --tray`) and pick a preset from its tray menu. "Start at login" in the menu keeps it there.

**Does it work on GNOME?** The window works on any desktop. The tray icon needs a desktop with a system tray (KDE Plasma, Cinnamon, XFCE…); on GNOME that means the AppIndicator extension.

**Will it change or delete my presets?** Only when you ask: edits are saved safely (temporary file, then rename), deleted presets go to the trash, and the recommended presets never replace a preset with the same name.

## License

Copyright (C) 2026 LSyaRE

Presetray is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. It is distributed WITHOUT ANY WARRANTY. See [LICENSE](LICENSE) for the full text.
