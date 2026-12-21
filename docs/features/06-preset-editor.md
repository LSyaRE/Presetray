# 06 · Preset editor

Screen: [Editor](https://claude.ai/artifact/2Ep1P4EEiqfBx2G3F6qYri#artboard-Editor).

## Goal

Change a preset without opening EasyEffects: rename it, reorder, turn effects on or off, add or
remove effects, and adjust each effect's main settings.

## Build it in steps

1. **Rename + enable/disable effects + reorder.** Only touches `plugins_order`, each effect's
   `"bypass"` and the file name. Small and safe.
2. **Add / remove effects.** Needs a default object per effect type (take it from a preset that has
   it, or from EasyEffects' defaults).
3. **Effect settings.** Sliders for each effect's main parameters. Large: every effect type has its
   own keys, ranges and units.

## What EasyEffects offers

- The preset JSON (see `README.md`). Unknown keys must be kept as they are: the editor changes only
  what it shows and writes everything else back untouched.
- Live preview: loading the edited file with `easyeffects -l` after saving makes the change audible.
  True live editing (hearing a slider move) would need EasyEffects' own settings backend, which is
  out of scope for a first version.

## What to build

| Layer | Change |
|---|---|
| `easyeffects.odin` | Load the preset as `json.Value` (keeps unknown keys); helpers to get/set `plugins_order` and per-effect fields; save through `write_preset_file` (05). Rename = write the new name, then trash the old file (04). |
| `app.odin` | A `Screen` enum (`Main`, `Editor`) in `App`; an `Editor_State` (preset name, working copy, selected effect, dirty flag). Actions: `Open_Editor`, `Close_Editor`, `Rename`, `Toggle_Effect{i}`, `Move_Effect{from, to}`, `Set_Param{effect, key, value}`, `Save`. |
| `view.odin` | `draw_editor` (new file `view_editor.odin` if it grows past ~200 lines): name field, effect list with drag handles and toggles, settings panel, footer with Delete… / Cancel / Save. Leaving with unsaved changes asks first. |
| `ui.odin` | Slider widget (drag, arrow keys, value label), drag-to-reorder list, toggle (01), text input (05). |
| `i18n.odin` | Labels for the screen, each parameter's name and unit, `Unsaved_Changes`, `Saved`, `Save_Failed`. |
| `worker.odin` | Nothing for step 1; a save + reload could run on a thread if it's noticeably slow. |

## Edge cases

- Editing the active preset: after Save, reload it in EasyEffects so the change is heard.
- The file changed on disk while editing (EasyEffects saved it): detect by modification time before
  saving and ask.
- Values out of a parameter's range: clamp in the slider, never write NaN.

## Tests

- Round trip: load → change one effect's `bypass` → save → the only difference in the JSON is that
  field (compare with a fixture).
- Reorder and rename update `plugins_order` and the file name only.

## Done when (step 1)

Renaming, reordering and turning effects on or off are saved, EasyEffects loads the result and the
rest of the file is unchanged.

## Status

Step 1 built on 2026-12-21:

- `easyeffects.odin`: `Effect` now keeps its full key (`bass_enhancer#0`); `edit_preset_json` rewrites
  `plugins_order` and each effect's `bypass` through `core:encoding/json` (`parse_integers` keeps
  integers as integers; keys come out sorted, values and types unchanged, checked on real presets);
  `save_preset_edit` replaces the file with one rename, or for a rename writes the new file first and
  then trashes the old one (`Old_Kept` if that last step fails); `preset_mtime`.
- `app.odin`: `Screen` (`Main`, `Editor`) and `Editor` (working copy, original for the unsaved-changes
  check, mtime); actions `Open_Editor`, `Set_Editor_Name`, `Toggle_Effect`, `Move_Effect`,
  `Save_Editor`, `Close_Editor{discard}`, `Cancel_Discard`. Save refuses when the file changed on disk,
  reloads the preset in EasyEffects when it was the active one, and closes without writing when
  nothing changed.
- `view_editor.odin` (new): name field, effect rows (position, name, up/down buttons, on/off switch)
  with wheel scrolling and a scrollbar, Cancel/Save, and a "Discard changes?" dialog. "Edit..." heads
  the buttons under Activate.

Differences from the design: up/down buttons instead of drag handles (simpler, works without precise
dragging); Delete stays on the main screen; renaming only to a different name ignoring case (a
case-only rename like "bass" -> "Bass" is refused as taken).

Checked against the real EasyEffects with a copy of Bass: a save after the file changed on disk was
refused; toggling, reordering and renaming saved, the old file went to the trash, everything else in
the JSON is identical, and EasyEffects loaded the result (the active preset was restored and the test
preset trashed). Checked in the app on 2026-12-21.

Step 2 built on 2026-12-21:

- What EasyEffects does on load (read in its source, `presets_macros.hpp` and `presets_manager.cpp`):
  each setting is read with `value(key, default)`, so an effect object holding only `"bypass"` loads
  with defaults for everything else (enum-like settings such as a compressor's `mode` keep their
  current value instead). An entry in `plugins_order` without a settings object makes the load stop
  with an error, so the editor always writes one.
- `EFFECT_IDS` in `easyeffects.odin`: the 33 effects EasyEffects 8.3.3 can load (checked against the
  strings in its binary; `multiband_limiter` is newer, `output_level` and `spectrum` are internal).
  `edit_preset_json` removes the settings of removed effects and writes `{"bypass": ...}` for added ones.
- `Add_Effect{id}` / `Remove_Effect{index}`; `new_effect_key` picks the lowest free instance number not
  used when the preset was opened either, so a re-added effect starts from defaults.
- Editor: "+ Add effect" opens a list of every effect sorted by its name in the current language; each
  row has an x button to remove it.

Checked against the real EasyEffects with a copy of Bass: the limiter's settings went away with it, the
compressor was written as `{"bypass": false}`, and EasyEffects loaded the preset. Checked in the app
on 2026-12-21.

Step 3 built on 2026-12-21:

- `effect_params.odin` is generated by `tools/gen_effect_params.py` from EasyEffects 8.3.3's sources:
  for each effect, `src/<id>_preset.cpp` says which JSON key maps to which setting and
  `src/contents/kcfg/easyeffects_db_<id>.kcfg` gives its type, range and default. 345 settings for the
  33 effects (292 numbers with a range, 53 booleans). Enum-like settings (modes) and sub-sections
  (sidechain, equalizer bands) are left out and kept untouched in the file. To regenerate for another
  EasyEffects version, download its sources and run the script (see its header).
- `param_label` in `i18n.odin`: English and Spanish names for the 191 setting keys (a test checks every
  key in the table has one).
- `parse_param_values` reads the values in the file; the editor keeps changes in `Editor.changed` (a
  change set back to the file's value disappears, so it doesn't count as unsaved); `edit_preset_json`
  writes them with their type (Int as an integer, Bool as a boolean).
- "Settings..." on each effect row opens a dialog with a slider per number (value rounded to about a
  thousandth of the range) and a switch per boolean, "Defaults" to reset that effect, and "Done".

Not done: units (dB, ms, Hz) aren't shown, since EasyEffects' config definitions don't carry them;
there's no live preview (changes are heard after Save, which reloads the preset if it's active); no
keyboard control of sliders.

Checked against the real EasyEffects with a copy of Bass: amount, harmonics and floor-active were saved
with the right types, everything else in the file is identical, and EasyEffects loaded it. Checked in
the app on 2026-12-21.
