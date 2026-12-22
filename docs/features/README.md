# Planned features

One file per feature, each with what it needs to be built. The screens are on the design canvas:
https://claude.ai/artifact/2Ep1P4EEiqfBx2G3F6qYri

| # | Feature | Screen | Effort | Needs first |
|---|---|---|---|---|
| 01 | [Global effects switch](01-global-bypass.md) | Main | Small | — |
| 02 | [Effects in the selected preset](02-preset-effects.md) | Main | Small | — |
| 03 | [Most used presets](03-most-used.md) | Main | Small | — |
| 04 | [Delete to trash](04-delete-to-trash.md) | Delete | Small | — |
| 05 | [New and duplicate preset](05-new-and-duplicate.md) | Main | Small–medium | 04 (shared file-writing rules) |
| 06 | [Preset editor](06-preset-editor.md) | Editor | Large | 02, 05 |
| 07 | [Autoload per device](07-autoload.md) | Autoload | Medium | — |
| 08 | [System tray menu](08-tray-menu.md) | Tray | Medium–large | 01 |
| 09 | [Recommended presets](09-recommended-presets.md) | Recommended | Medium | 05 (file writing) |

Suggested order: 01 → 02 → 04 → 05 → 03 → 06 → 07 → 08. The small ones first; the editor once
reading and writing preset files is proven by 02, 04 and 05.

## Rules every feature follows

- **Layers** (see `main.odin`): EasyEffects commands and files go in `easyeffects.odin`; anything that
  can block goes on a thread in `worker.odin`; state changes only in `update` (`app.odin`), reached
  through a new `Action`; `view.odin` draws and emits actions; strings in `i18n.odin`, English and
  Spanish (a missing translation fails to compile).
- **The user's data is sacred** (PRODUCT.md): never overwrite or delete a preset file in place. Write
  to a temporary file in the same folder, then rename it over the old one; deleting means moving to
  the trash.
- **EasyEffects is the source of truth**: its own files and folders, no format of our own. Any
  `easyeffects` command runs through the existing helper, which already has a timeout.
- **Each feature updates** `PRODUCT.md` ("Built"), adds tests for its `update` logic and is checked in
  the running app before it's ticked.

## Facts checked on this machine (EasyEffects 8.3.3)

- Presets: `~/.local/share/easyeffects/{output,input}/<Name>.json`. Top level is `{"output": {...}}`
  (or `"input"`), holding `"plugins_order": ["bass_enhancer#0", "equalizer#0", "limiter#0"]`, a
  `"blocklist"` and one object per effect keyed by the same id (`"bass_enhancer#0": {"bypass": false,
  "amount": 6.0, "harmonics": 8.5, "scope": 100.0, ...}`).
- Global bypass: `easyeffects -b 1` (effects off), `-b 2` (effects on), `-b 3` prints the state
  (`2` = effects on), `--bypass-toggle`.
- `~/.config/easyeffects/db/easyeffectsrc` has `[StreamOutputs] mostUsedPresets=Bass,Classical,...`
  and `usedPresets=Bass:16,...`. EasyEffects writes this file lazily (not on every load).
- `gio trash <file>` is available (GLib).
- `autoload/output` and `autoload/input` exist but are empty here: their file format still has to
  be confirmed (see 07).
