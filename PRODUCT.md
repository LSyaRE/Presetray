# Product

<!-- impeccable:product-schema 1 -->

## Platform

linux-desktop

<!-- Not one of web/ios/android/adaptive: a native Linux desktop app. -->

## Stack

delegated: Odin + `vendor:raylib` (ships with the Odin compiler, so there are no extra dependencies and the app builds to a single native binary). Controls are drawn with plain raylib: Odin doesn't ship `raygui` for Linux, and using it would mean installing a system library.

## Users

Anyone who uses EasyEffects on Linux and wants to manage their sound effect presets easily, without keeping the EasyEffects window open or learning its full interface.

## Product Purpose

Presetray creates, edits and deletes EasyEffects presets (sound effects). It succeeds when the user can switch between or adjust their sounds quickly, without depending on the EasyEffects interface.

## Positioning

A small, focused manager just for presets. EasyEffects is still the audio engine, and Presetray only manages its preset files.

## Operating Context

- EasyEffects 8.x installed (seen: 8.3.3).
- Presets are JSON files in `~/.local/share/easyeffects/output/` (output) and `~/.local/share/easyeffects/input/` (input/microphone). Per-device autoload rules live in `~/.local/share/easyeffects/autoload/{input,output}`.
- Developer's real presets found: `Bass`, `Classical`, `Electronic`, `Flat`, `Jazz`, `Musica`, `Podcast`, `Pop`, `Rock`, `Voz` (output) and `Mic Clarity` (input).
- EasyEffects quirks the app works around: `easyeffects -l` exits 0 even for an unknown preset name; any `easyeffects` command run while no instance is up starts a new one and doesn't return; `lastLoaded*Preset` in `~/.config/easyeffects/db/easyeffectsrc` isn't written when a preset loads, so `easyeffects -a` is the only reliable source for the active preset. `--gapplication-service` is deprecated in 8.x in favour of `--service-mode`.

## Capabilities and Constraints

- Confirmed: create, edit and delete presets.
- The app edits files that belong to EasyEffects: it must never corrupt or silently lose a user's preset.
- Built: one select per kind (output and input); picking a preset in it shows its effects, and Activate (or Enter) loads it through `easyeffects -l <name>` on a background thread; the active preset comes from `easyeffects -a <output|input>`, polled every 2 s. When EasyEffects isn't running, the app says the active preset is unknown and offers Start EasyEffects (`easyeffects --service-mode --hide-window`). Under the select, chips list the selected preset's effects in order (read from its JSON file; effects switched off inside the preset are struck through). A "Most used" row shows up to 5 chips from EasyEffects' own `mostUsedPresets` list (in `easyeffectsrc`, written lazily by EasyEffects); one click activates that preset. A header switch turns every effect on or off (EasyEffects' global bypass, `easyeffects -b`). Delete... (or the Delete key) asks for confirmation, then moves the preset file to the desktop trash with `gio trash`, so it can be restored from the file manager. New preset... writes an empty preset and Duplicate... a byte-for-byte copy of the selected one, after asking for a name (unique, ignoring case); files are written to a temporary file and renamed, never over an existing preset. Edit... opens an editor screen to rename the preset, add, remove and reorder its effects switch each one on or off and adjust its settings with sliders and switches (ranges, defaults and units taken from EasyEffects' own config definitions and pages; values can be typed exactly or nudged with the keyboard, and "Apply and listen" saves and loads the preset without leaving the editor, after which later changes are written and loaded again a moment after each pause, and the editor says when what plays is behind; an added effect is written as `{"bypass": false}` and EasyEffects fills its other settings with defaults); Save rewrites the JSON keeping every other key and value (keys come out sorted), if the file changed on disk since it was opened offers to save the edit as a copy or reload the file, writes a renamed preset before trashing the old file, and reloads the preset in EasyEffects if it was the active one. The preset list and the autoload devices re-read themselves with each poll, so there is no Refresh button (F5 still works); every screen can be used from the keyboard (Tab moves the focus, Ctrl+Tab switches Output/Input, F1 opens help for the current screen). Quitting with unsaved edits asks first. UI in English and Spanish, chosen in the app's footer and saved to `~/.config/presetray/language`.
- The main screen shows the selected preset's equalizer as a small read-only curve under Most used (dimmer when that equalizer is off in the preset), when the window has room; the window opens at 760x600.
- Equalizer bands: the equalizer's settings show its bands as a chart of bars around 0 dB (±12 dB in view, with a scale and a readout of the band looked at), then its other settings, then one compact gain row per band ("Band 4 · 1.1 kHz", typed or nudged up to ±36 dB). A click on the chart picks a band; a vertical drag moves that band's gain from where it was. On the chart Left/Right pick a band and Up/Down change it by 0.5 dB (Shift: 3). A band's gain is written to both channels; with split channels (as the file was opened) the bands are shown but only editable in EasyEffects, so the right channel's curve can't be lost. Band frequencies, widths, types and the band count are kept as they are.
- Not built yet: enum-like settings (modes), band frequencies and types, and the mid-side equalizer's bands; they're kept untouched.
- Built: recommended presets (feature 09). 16 presets (12 output, 4 input) live in `presets/`, embedded with `#load_directory` and made by `tools/gen_recommended_presets.py`. On the first start, a kind with no presets gets them; with presets already there, a dialog asks once ("Add all" / "Not now"), remembered in `~/.config/presetray/recommended`. The Recommended screen (quiet footer button) lists them with a one-line description and Add / Added, plus Add all. A name that exists (case ignored) is never written over.
- Built: an Autoload screen (button in the footer) lists every port of every playback or recording device (`pactl -f json`) and the preset EasyEffects loads for it; picking a preset writes EasyEffects' own rule file (`autoload/<kind>/<device>:<route>.json`), "No rule" moves it to the trash. Rules for unplugged devices stay listed. The fallback preset for unmatched devices lives in EasyEffects' own config and is left to EasyEffects.
- Built: a system tray icon (StatusNotifierItem + dbusmenu over libdbus, `tray.odin`/`dbus.odin`) when the desktop has a tray host such as KDE Plasma: its menu lists output presets (radio, up to 10, then "More presets..."), input presets in a submenu, "Effects on", "Start at login" (an XDG autostart entry that starts hidden in the tray with `--tray`), "Open Presetray" and "Quit"; left click opens the window. The icon is the Presetray logo (a P with a rising sound line, `docs/presetray.svg`), distinct from EasyEffects' tray icon; the window uses it too. With the icon, closing the window hides it and Quit ends the app; without a tray host the window closes the app as before.

## Evidence on Hand

No screenshots, users or testimonials yet. Don't invent any.

## Product Principles

1. Simpler than EasyEffects: managing presets has to be faster than opening the original app.
2. The user's data is sacred: preset files must never be corrupted or lost.
3. EasyEffects is the source of truth: use its file format and folders, with no parallel format of our own.

## License

Copyright (C) 2026 LSyaRE. Presetray is free software, released under the GNU General Public License, version 3 or (at your option) any later version (`GPL-3.0-or-later`). See [LICENSE](LICENSE) for the full text. The program comes with no warranty.
