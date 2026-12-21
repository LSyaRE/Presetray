# 05 · New and duplicate preset

Screen: [Main](https://claude.ai/artifact/2Ep1P4EEiqfBx2G3F6qYri#artboard-Main), the "New preset" and
"Duplicate" buttons.

## Goal

Start a preset from scratch or from a copy of one that's close to what's wanted, then tweak it (in
the editor, 06, or in EasyEffects).

## What to build

| Layer | Change |
|---|---|
| `easyeffects.odin` | `write_preset_file(kind, name, data) -> os.Error` that writes `<name>.json.tmp` and renames it to `<name>.json` (atomic, never a half-written file). `duplicate_preset(kind, from, to)` copies the bytes; `new_preset(kind, name)` writes `{"<kind>": {"blocklist": [], "plugins_order": []}}`. Both refuse to overwrite an existing file. |
| `app.odin` | Actions `New_Preset{name}`, `Duplicate_Preset{name}`; on success reload the list and select the new one. |
| `view.odin` | A small name dialog (text field + Create/Cancel), prefilled with "Bass copy" for a duplicate. |
| `ui.odin` | **Text input widget**: raylib has no text field, so build one with `GetCharPressed`, Backspace, Left/Right, a blinking caret and selection-free editing. Reused by the editor (06). This is the bulk of the work. |
| `i18n.odin` | `New_Preset`, `Duplicate`, `Name`, `Create`, `Copy_Suffix` (" copy" / " copia"), `Name_Taken`, `Name_Invalid`, `Created`. |

## Name rules

- Not empty, no `/`, no leading `.`, no `..`; trimmed.
- Unique within its kind (output and input are separate folders).
- Create disabled while invalid, with the reason under the field.

## Edge cases

- Text input conflicts with type-ahead and Enter/Esc in `read_keys`: while a dialog with a field is
  open, the keyboard goes to the field only.
- Glyphs: a name with characters the font wasn't loaded with shows as missing until restart (the
  `shortcut:` in `load_fonts`). Reloading fonts after creating a preset fixes it.

## Tests

- Name validation table.
- `write_preset_file` never leaves a `.tmp` behind and never overwrites (use a temp folder).

## Done when

A new or duplicated preset appears in the list, EasyEffects can load it (`easyeffects -l`), and the
original is byte-for-byte unchanged.

## Status

Built on 2026-12-21: `write_new_preset`/`write_new_file` (temporary file + rename, refuses to
overwrite), `new_preset` and `duplicate_preset` in `easyeffects.odin`; `Ask_Name`/`Cancel_Name`/
`Create_Preset`, `name_problem` and `unique_name` in `app.odin`; "New preset..." and "Duplicate..."
above "Delete..." under Activate (and "New preset..." on the empty screen), and a name dialog sharing
`dialog_box`/`dialog_buttons` with the delete dialog in `view.odin`; `Text_Field` with UTF-8 aware
editing (typing, Backspace, Delete, Left/Right, Home/End) in `ui.odin`. Enter creates, Esc cancels.

Differences from the plan: names are compared ignoring case, so "bass" can't sit next to "Bass"; fonts
aren't reloaded after creating (the name was typed with glyphs the font already shows, apart from
characters outside Latin-1, which still need a restart: the existing `shortcut:` in `load_fonts`).

Checked with test presets: an empty preset and a copy of Flat were created and selected, the copy is
byte-for-byte identical, a name taken ignoring case is refused, no temporary file is left, and
EasyEffects loaded the empty preset (the active preset was restored afterwards and the test presets
moved to the trash). Checked in the app on 2026-12-21.
