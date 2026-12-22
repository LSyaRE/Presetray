# 09 · Recommended presets

Screen: new "Recommended presets" screen, opened from a quiet button in the main screen's footer, next to
Help (the header has no room for it at the 560 px minimum width).

## Goal

Ship Presetray's 16 recommended presets (12 output, 4 input) inside the app, so anyone who installs
it gets presets that sound good instead of genre curves. They come from the research in
`reports/EasyEffects preset profiles.md`, made stronger after listening tests (the research's gentle
starting points were too subtle to notice).

- First start, a kind with no presets at all: install that kind's recommended presets, no question.
- First start, presets already there: ask once, "Add the recommended presets?" (Add / Not now).
- Declined, then changed their mind: the Recommended presets screen adds them, one by one or all.

## Non-goals

- Updating presets already installed when the recommended ones change: once added, they're the
  user's.
- Any preset format of our own: the files are EasyEffects 8.3.3 preset JSON, written as they are.

## Approaches

| Approach | Trade-off | Picked |
|---|---|---|
| JSON files in the repo (`presets/output/`, `presets/input/`), embedded with `#load_directory` | Change a preset by changing its file; still one binary. The display order and descriptions live in `RECOMMENDED_LIST` (`recommended.odin`), and a test keeps it equal to `presets/` | **Yes** |
| Build each preset in Odin code | Hundreds of lines of nested literals, hard to tune | No |
| Install the JSON as separate files next to the binary | Breaks "a single native binary" (PRODUCT.md) and needs an install step | No |

## What to build

| Layer | Change |
|---|---|
| `presets/output/*.json`, `presets/input/*.json` | The 16 presets, as EasyEffects 8.3.3 JSON. |
| `tools/gen_recommended_presets.py` | Generates them (moved from the scratch script that made the tested versions); checks every key and enum against an EasyEffects source checkout. |
| `easyeffects.odin` | `RECOMMENDED: [Kind][]runtime.Load_Directory_File` from `#load_directory`; `add_recommended(kind, name)` writes one with `write_new_file` (never over an existing file). |
| `app.odin` | `Screen.Recommended`; actions to open it, add one, add all; the first-start logic (auto-install or ask); the ask dialog's state; the "asked" flag. |
| `view_recommended.odin` (new) | The screen: Output/Input switch, one row per preset (name, one-line description, Add button or "Added" tag), "Add all" at the bottom; keyboard like the other screens. The ask dialog on the main screen. |
| `i18n.odin` | Screen and dialog strings, each preset's one-line description, help text (F1), English and Spanish. |
| `~/.config/presetray/recommended` | Remembers that the question was asked (answered either way), next to `language`. |
| Docs | `PRODUCT.md` "Built", README features. |

## Rules

- A name that already exists (case ignored, as New preset does) is skipped, never overwritten.
- Auto-install only happens when the question was never asked: someone who later deletes every
  preset on purpose doesn't get them back on the next start. (Builder's call.)
- "Presets exist" is judged per kind, from the preset list the app already reads.
- Folders EasyEffects hasn't made yet are created.

## Tests

- Adding skips names that exist (any case) and writes the rest byte for byte.
- First start: empty kind → installed and flag set; presets present → dialog open; flag set →
  nothing happens.
- Not now and Add both set the flag; Add writes only the missing presets.
