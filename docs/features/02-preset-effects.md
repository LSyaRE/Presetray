# 02 · Effects in the selected preset

Screen: [Main](https://claude.ai/artifact/2Ep1P4EEiqfBx2G3F6qYri#artboard-Main), the "Effects in
Bass" chips under the select.

## Goal

See what a preset does before activating it: the effects it contains, in order.

## What EasyEffects offers

The preset file itself: `{"output": {"plugins_order": ["bass_enhancer#0", "equalizer#0", ...]}}`.
The id before `#` names the effect; the number is the instance. Each effect object has
`"bypass": true` when it's disabled inside the preset.

## What to build

| Layer | Change |
|---|---|
| `easyeffects.odin` | `preset_effects(kind, name) -> ([]Effect, os.Error)` reading the JSON with `core:encoding/json`. `Effect :: struct {id: string, enabled: bool}`. |
| `app.odin` | Cache per preset in `App` (`map[string][]Effect` per kind), filled on demand and cleared on `Refresh`. Reading is a small local file (<50 KB), fine on the UI thread. |
| `view.odin` | New `draw_effects` row under the select: label, then one chip per effect; disabled ones in `MUTED` with a strike-through or "(off)". Chips wrap; if more than fit, end with "+N". |
| `ui.odin` | `chip(font, text, pos, muted) -> width` widget. |
| `i18n.odin` | `Effects_In` ("Effects in %s" / "Efectos en %s"), `No_Effects`, `Effects_Unreadable`, and a display name for each known effect id. |

## Effect names

A table `EFFECT_NAMES` from id to label: `bass_enhancer` → "Bass Enhancer", `equalizer` → "Equalizer",
`compressor`, `limiter`, `reverb`, `autogain`, `deesser`, `gate`, `exciter`, `crystalizer`,
`stereo_tools`, … Unknown ids show the raw id, so a new EasyEffects effect never breaks the row.
Take the list from EasyEffects' own effect ids when implementing.

## Layout impact

The row pushes the "Active preset" line down by ~30 px and the dropdown covers it like the line.
Check the 560×400 minimum: the row must wrap or truncate, never overlap.

## Edge cases

- Invalid or unreadable JSON: show "Couldn't read this preset" in the row, never crash.
- Empty `plugins_order`: "No effects".
- File changed outside the app: the cache clears on Refresh/F5.

## Tests

- Parsing a fixture JSON (copy of a real preset in a test folder) gives ids and enabled flags in order.
- Unknown id → raw id; malformed JSON → error, not a panic.

## Done when

Moving through presets with Up/Down updates the chips instantly, for output and input presets.

## Status

Built on 2026-12-21: `preset_effects`/`parse_preset_effects` in `easyeffects.odin` (`core:encoding/json`);
a per-kind cache in `App`, filled after each `update` for the selected preset and cleared on Refresh;
`draw_effects` in `view.odin` shows one line of chips with "+N" for the rest (no wrapping, so the
layout keeps its height); `chip` widget in `ui.odin`; `effect_label` in `i18n.odin` with English and
Spanish names for EasyEffects 8's effect ids, unknown ids shown as written. Tests cover parsing
(order, disabled effects, wrong kind, malformed JSON) and labels. Checked in the app on 2026-12-21.
