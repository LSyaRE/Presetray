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

effects_arch creates, edits and deletes EasyEffects presets (sound effects). It succeeds when the user can switch between or adjust their sounds quickly, without depending on the EasyEffects interface.

## Positioning

A small, focused manager just for presets. EasyEffects is still the audio engine, and effects_arch only manages its preset files.

## Operating Context

- EasyEffects 8.x installed (seen: 8.3.3).
- Presets are JSON files in `~/.local/share/easyeffects/output/` (output) and `~/.local/share/easyeffects/input/` (input/microphone). Per-device autoload rules live in `~/.local/share/easyeffects/autoload/{input,output}`.
- Developer's real presets found: `Bass.json`, `Musica.json`, `Voz.json` (output).

## Capabilities and Constraints

- Confirmed: create, edit and delete presets.
- The app edits files that belong to EasyEffects: it must never corrupt or silently lose a user's preset.
- Built: the preset list (output and input) with activation through `easyeffects -l <name>`; the active preset comes from `easyeffects -a <output|input>`. Activation requires EasyEffects to be running.
- Undecided: editing autoload rules.

## Evidence on Hand

No screenshots, users or testimonials yet. Don't invent any.

## Product Principles

1. Simpler than EasyEffects: managing presets has to be faster than opening the original app.
2. The user's data is sacred: preset files must never be corrupted or lost.
3. EasyEffects is the source of truth: use its file format and folders, with no parallel format of our own.
