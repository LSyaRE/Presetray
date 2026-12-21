# Preset screen: design issues

From the design critique of the preset screen (2026-12-21, score 26/40, "Acceptable").
Work through them one at a time, top to bottom. Tick an item only once it has been checked in the running app.

Severity: **P1** causes real difficulty or confusion · **P2** an annoyance with a workaround · **P3** polish.

## 1. [P1] The "EasyEffects not running" state is misleading and offers no way out

- [x] When EasyEffects isn't running, the line under the select says "No preset is active.", which isn't true: the app just can't know. Say that the active preset is unknown because EasyEffects isn't running.
- [x] Activate stays enabled and only fails after the click. While EasyEffects is stopped, replace it with a **Start EasyEffects** button that starts it in the background (`easyeffects --service-mode --hide-window`; `--gapplication-service` is deprecated in 8.x), and show a "Starting…" state until it's up, or an error if it doesn't start.
- [x] The engine indicator and the active preset are only re-read on Refresh, F5 or Activate, so they go stale when EasyEffects is quit or a preset is loaded from EasyEffects itself. Check again every ~2 s.

Notes: `easyeffects -a <type>` takes about 160 ms and `pgrep` about 7 ms, so the polling runs on a background thread. If EasyEffects quits between the running check and an `easyeffects` command, the command starts a new instance and hangs; every command now runs under `timeout` (3 s) for that reason. EasyEffects' own config file (`lastLoadedOutputPreset`) is not a usable source: it isn't written when a preset loads.

Status: built and checked with a test driver against the real EasyEffects (start in 0.5 s, quit detected, race case recovers in 3 s with nothing left behind). Clicked and confirmed in the app on 2026-12-21.

## 2. [P1] Activate doesn't look like the primary action and ignores state

- [x] It looks the same as Refresh and Language. Give it the accent fill.
- [x] It's 32 px tall next to a 40 px select. Match the select's height.
- [x] When the selected preset is already active, show it as "Active" and disable it, instead of reloading the same preset.
- [x] Show "Activating…" while `easyeffects -l` runs (the call blocks the window today).
- [x] While the dropdown is open the button is disabled but looks enabled. Draw a real disabled state.
- [x] Success is only confirmed in the small footer text. Make it visible where the user is looking.

Notes: the load now runs on its own thread, and the button reads Activate (accent) → Activating... → Active (disabled). On success the "Active preset" line turns accent for 2.5 s and the footer "Loaded" message is gone. Refresh/F5 no longer block either: they re-read the preset files and ask the poller to check EasyEffects right away. `easyeffects -l` exits 0 even for an unknown name, so a load counts as done only if `-a` then reports that preset.

Status: built and checked with a test driver against the real EasyEffects (load ~0.5 s with the window still at 60 fps, no flick back to the old preset on later polls, unknown name shows the error). Checked in the app on 2026-12-21.

## 3. [P2] Green means two different things

- [x] In the open list, the selected row gets a green tint (`ROW_ACTIVE`) and the preset loaded in EasyEffects gets the green "Active" tag. Keep green for "loaded" only; mark the selection with a neutral highlight and a left bar.

## 4. [P2] Control boundaries are barely visible

- [x] The 1 px `LINE` borders measure 1.45:1 against the background (non-text minimum is 3:1).
- [x] The open dropdown has the same background as the window, so it doesn't separate from what's behind it. Give it a lighter fill.

## 5. [P2] Long preset names and hidden list overflow

- [x] Preset names are never truncated. At the minimum width, a name over ~44 characters runs under the "Active" tag and then over the Activate button; it also overflows the "Active preset" line and the footer messages. Truncate with "…".
- [x] When the list has more items than fit, nothing shows it. Add a scrollbar thumb.
- [x] Fonts only include ASCII + Latin-1, so names in Cyrillic, Greek, CJK or with emoji render as missing glyphs.

Notes on 3-5: selection is a neutral fill with a grey left bar, green is left to "loaded"; control borders are now 3.1:1 (`LINE`), the footer rule keeps the old subtle colour (`DIVIDER`) since it's decorative; the dropdown has the control fill (`FIELD`). Names are cut with "..." (the fonts have no "…" glyph) in the select, the list, the "Active preset" line (kept to the select's width so the open list covers it) and the footer. The list shows a scrollbar thumb when it overflows. Fonts now also load the characters the preset names use; a new name with new characters needs a restart (`shortcut:` comment in `load_fonts`). CJK still depends on the system sans font having the glyphs.

Status for 3-5: built and checked in rendered screenshots (long and Cyrillic names, minimum width, Spanish). Checked in the app on 2026-12-21.

## Minor (P3)

- [x] Status messages never expire, and the keyboard hint never comes back after the first one. Clear success messages after ~4 s.
- [x] Enter in the open list activates, but a click only selects.
- [x] Spanish UIs usually call the key "Intro", not "Enter".
- [x] The "Active" tag is 36 px from the edge in the select but 16 px in list rows; Refresh is 100 px wide and the other buttons 110 px.
- [x] The success message says "Loaded" while the button says "Activate": use one verb.
- [x] An old error stays on screen after switching between Output and Input.
- [x] No type-ahead in the list (jump to a preset by typing its first letter).

Notes on the minor items: success messages clear after 4 s (errors stay until the next action), and switching Output/Input clears any message. Enter in the open list only picks and closes it, like a click; on the closed select it activates. Typing a letter jumps to the next preset that starts with it (case-insensitive, wraps; tested in `test_next_match`). The Spanish hint says "Intro". List tags share the select's right edge (36 px); Refresh is 110 px like the other buttons, and the language button went from 170 to 160 px so the header still fits at 560 px. "Loaded" was already gone with item 2.

Status for the minor items: built, unit-tested and checked in rendered screenshots. Checked in the app on 2026-12-21.

## Open questions

- Should choosing a preset in the list activate it right away, keeping the button for the keyboard?
- Would a tray icon serve "faster than opening EasyEffects" better than a window?
