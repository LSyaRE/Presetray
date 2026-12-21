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

## Status

Built on 2026-12-21 with option 1, no new runtime dependency:

- `dbus.odin`: bindings to the libdbus-1 calls used, plus small writers (`dbus_put_*`, `dbus_open`,
  `dbus_put_entry`) so messages read top-down.
- `tray.odin`: `tray_menu` builds the menu from `App` (pure, tested); `tray_start` connects to the
  session bus, returns nil when `org.kde.StatusNotifierWatcher` has no owner, takes the name
  `org.kde.StatusNotifierItem-<pid>-1`, exports `/StatusNotifierItem` (icon `audio-card`, tooltip,
  `ItemIsMenu` false so left click calls `Activate`) and `/MenuBar` (`GetLayout`,
  `GetGroupProperties`, `Event`, `EventGroup`, `AboutToShow`, properties), then runs its own thread
  that registers with the watcher and dispatches. `tray_sync` sends a new menu only when it changed
  and the thread emits `LayoutUpdated`; `tray_take` hands clicks to the main loop.
- `main.odin`: tray commands become actions (`Activate_Named`, new in `app.odin`; `Set_Effects`;
  `Start`) or window changes (show, quit). Closing the window hides it while the tray is up; while
  hidden the loop doesn't draw and polls at 20 Hz.

Also built, from the plan's edge cases:
- Its own icon, `tray_icon` (four equalizer bars in the accent colour, sent as `IconPixmap` at 22 and
  44 px), so it isn't confused with EasyEffects' own tray icon, which also lists presets.
- "Start at login" (a checkbox in the tray menu): writes `~/.config/autostart/effects_arch.desktop`,
  which runs this binary with `--tray`; unchecking moves the file to the trash. `--tray` starts with
  the window hidden when there is a tray host.
- Re-registers with the watcher when the panel restarts (a `NameOwnerChanged` filter).
- Without a tray host the footer says so once at start: "No system tray found: closing the window
  quits the app."
- Every menu item always carries `enabled` and `visible`, even at their defaults: KDE's importer only
  updates the properties a new layout sends, so presets disabled while one loaded stayed disabled
  after the first click (found by watching the panel's D-Bus calls).
- Closing the window resets GLFW's close flag (raylib has no call for it), otherwise the window would
  hide again right after "Open effects_arch".

Checked on KDE Plasma through D-Bus: the watcher lists the item, `GetLayout` returns the menu with the
active preset checked, the input submenu and the effects checkbox, and an `Event` "clicked" on a preset
activated it in EasyEffects and moved the check (the original preset was restored). Waiting on a manual
check in the panel, including hiding and showing the window.
