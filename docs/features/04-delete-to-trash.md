# 04 · Delete to trash

Screen: [Delete](https://claude.ai/artifact/2Ep1P4EEiqfBx2G3F6qYri#artboard-Delete), a confirmation
dialog.

## Goal

Remove a preset without the risk of losing it for good: it goes to the desktop trash and can be
restored from the file manager.

## What the system offers

- `gio trash <path>` (GLib, present here) moves a file to the freedesktop trash and records where it
  came from, so the file manager's "Restore" works.
- Fallback if `gio` is missing: implement the freedesktop trash spec by hand
  (`~/.local/share/Trash/files/` + an `.trashinfo` file). Only if needed.

## What to build

| Layer | Change |
|---|---|
| `easyeffects.odin` | `trash_preset(kind, name) -> os.Error`: build the path from `list_presets`' folder, check it's a regular file inside that folder (no `..` in the name), run `gio trash`. |
| `app.odin` | Actions `Ask_Delete`, `Confirm_Delete`, `Cancel_Delete`; `App.confirm_delete: bool`. On success: reload presets, keep the selection on the neighbouring preset, status "Moved "X" to the trash". |
| `view.odin` | `draw_confirm_dialog` drawn last, over a dimmed screen; while it's open, no other control reacts (the view checks one flag). Esc and Cancel close it; Enter does **not** confirm (an accidental Enter must not delete). |
| `ui.odin` | Dialog box and a `danger` button style (`ERROR` fill, dark text). |
| `i18n.odin` | `Delete_Title` ("Delete "%s"?"), `Delete_Body`, `Delete_Active_Warning`, `Move_To_Trash`, `Cancel`, `Deleted`, `Delete_Failed`. |

## Where the button lives

In the editor's footer (06), and before the editor exists, a small "Delete…" button next to
Activate or under the select.

## Edge cases

- Deleting the active preset: allowed, with the warning that EasyEffects keeps playing it until
  another one is picked.
- An autoload rule (07) that points at it: warn in the dialog ("used by 1 autoload rule").
- `gio` missing or fails: error status, file untouched.

## Tests

- Path validation rejects names with `/` or `..`.
- `update` keeps a valid selection after the list shrinks (last item deleted, only item deleted).

## Done when

A deleted preset disappears from the list, shows up in the trash and comes back after "Restore"
plus Refresh.
