# 08 · System tray menu

Screen: [Tray](https://claude.ai/artifact/2Ep1P4EEiqfBx2G3F6qYri#artboard-Tray).

## Goal

Switch presets from an icon in the panel, without opening any window: the fastest path to
"simpler than EasyEffects" (PRODUCT.md, principle 1).

## The hard part: raylib has no tray

raylib draws a window; it has no system tray or native menus. Options, simplest first:

1. **StatusNotifierItem over D-Bus** (what KDE Plasma and most panels use; GNOME needs the
   AppIndicator extension). Talk to D-Bus through `libdbus-1` with Odin's `foreign import` (the library
   is on every desktop Linux). The panel draws the menu from a `com.canonical.dbusmenu` description we
   publish, so the menu looks native. Most work, no new runtime dependency.
2. **A helper process** that owns the icon (e.g. a tiny Python + `pystray`/GTK script) and talks to
   effects_arch over stdin/stdout. Faster to build, but adds a runtime dependency and breaks the
   single-binary promise in PRODUCT.md.
3. **`yad --notification`**: an external tool with a menu from the command line. Quickest, but an extra
   package the user must install.

Recommended: option 1, as a separate adapter (`tray.odin`) running its own event loop on a thread.

## What to build

| Layer | Change |
|---|---|
| `tray.odin` (new adapter) | Register the SNI item and dbusmenu, update the menu when presets, the active preset or bypass change, and turn menu clicks into `Action`s pushed to a thread-safe queue. |
| `app.odin` | Drain the tray's queue each `tick`; the same `update` handles `Select`+`Activate`, `Set_Effects` (01), `Show_Window`, `Quit`. |
| `main.odin` | Window hide/show (`rl.SetWindowState(.WINDOW_HIDDEN)` / `ClearWindowState`) and a "start in tray" mode: closing the window hides it instead of quitting while the tray is on. Keep drawing paused while hidden to save CPU. |
| `ui.odin` | A tray icon image (simple bars glyph, 22/24 px, light and dark variants). |
| `i18n.odin` | Menu labels. |

## Menu contents (from the design)

Output presets (✓ on the active, up to ~8 then "More presets…" opens the window), Input submenu,
"Effects on" checkbox (01), "Open effects_arch", "Quit".

## Edge cases

- No tray host (plain GNOME): detect that the SNI watcher is missing and keep the window behaviour,
  with a one-line note in the footer.
- EasyEffects stopped: the menu shows "Start EasyEffects" as its first item.
- Autostart at login: a `.desktop` file in `~/.config/autostart/`, as an opt-in setting.

## Tests

- Menu model built from `App` (pure function: presets + active + bypass → menu items) is unit-tested;
  the D-Bus part is checked by hand on KDE.

## Done when

On KDE Plasma, the icon appears, the menu lists the presets with the active one checked, a click
activates a preset, and the window opens and hides from the menu.
