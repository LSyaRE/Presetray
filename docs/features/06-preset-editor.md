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
