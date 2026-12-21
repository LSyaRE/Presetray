# 03 · Most used presets

Screen: [Main](https://claude.ai/artifact/2Ep1P4EEiqfBx2G3F6qYri#artboard-Main), the "Most used"
chip row.

## Goal

Switch to a frequent preset with one click, without opening the dropdown.

## What EasyEffects offers

`~/.config/easyeffects/db/easyeffectsrc`:

```
[StreamOutputs]
mostUsedPresets=Bass,Classical,Podcast,Rock,Electronic
usedPresets=Bass:16,Classical:12,Electronic:10,...
```

`[StreamInputs]` should hold the same for input presets (to confirm; none here yet). EasyEffects
writes the file lazily, so the order may lag behind the last few loads.

## What to build

| Layer | Change |
|---|---|
| `easyeffects.odin` | `most_used(kind) -> []string`: read the INI section by hand (it's `key=value` lines, no library needed) and keep only names that still exist as preset files. |
| `app.odin` | `App.most_used: [Kind][]string`, loaded at start and on `Refresh`. Clicking a chip emits `Select{i}` then `Activate{}`: one click activates, matching the purpose of the row. |
| `view.odin` | `draw_most_used` row above the select, up to 5 chips; the active preset's chip gets the accent border. Hidden when the list is empty. |
| `ui.odin` | Reuses `chip` from 02, clickable variant (`chip_button`). |
| `i18n.odin` | `Most_Used` ("Most used" / "Más usados"). |

## Decision to make

Should a chip activate right away (one click, as designed) or only select? The design assumes it
activates, since the row exists for speed. This is the same open question as "activate on pick" in
`docs/design-issues.md`.

## Edge cases

- Fewer than 5 presets used: show what there is; none: hide the row (no empty label).
- A name in the list whose file was deleted: skipped.
- File missing or unreadable: hide the row silently.

## Tests

- INI parsing from a fixture string: section scoping (`[StreamOutputs]` vs `[StreamInputs]`), names
  with spaces, missing key.

## Done when

The row shows EasyEffects' own most-used order for the current tab and a chip click activates that
preset.
