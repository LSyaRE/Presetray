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

# All screens: design issues

From the design critique of every screen (2026-12-21, score 26/40, "Acceptable"). Main screen, editor, effect settings, autoload, dialogs.

## 1. [P1] Effect settings are edited blind

- [x] Values had no units. Units now come from EasyEffects' own QML pages (`tools/gen_effect_params.py` reads them; `Effect_Param.unit`).
- [x] No keyboard and no exact values. Up/Down pick a setting, Left/Right nudge it by ~1/100 of its range (Shift: 10 times), Enter or a click on the value types an exact number (decimal comma accepted).
- [x] Hearing a change took Done, Save, Edit, Settings. "Apply and listen" saves and loads the preset in EasyEffects and keeps the editor and the dialog open.

## 2. [P1] The main screen said "Active" three times and wasted space

- [x] The closed select no longer has an "Active" tag (the button says it), and the "Active preset" line only shows when it adds something: a different preset is loaded, effects are off, or EasyEffects is down.
- [x] Language moved to the footer; Refresh is gone (the preset folders are re-read with each poll, F5 still works); Autoload moved up next to Output/Input.
- [x] The effects are drawn as a chain, chips joined by arrows in processing order, wrapping up to three lines.
- [x] Default window height 560 -> 480.

## 3. [P2] Green meant two things again

- [x] `button(selected = true)` (Output/Input) and pressed buttons are neutral now; hover borders are grey. Green is only "loaded" (and the primary action).

## 4. [P2] Two save models without saying so

- [x] Autoload's green "Done" is a plain "Back": each pick is written at once and the footer confirms it.
- [x] Enter no longer saves the whole preset from the name field; Ctrl+S does.

## 5. [P2] Autoload rows were hard to tell apart

- [x] The port ("Headphones") is the title and the device the subtitle; the picker's title names both.
- [x] Rules are set by device and port, not row index, so devices re-read with each poll can't shift a pick to the wrong row.

## Also done

- [x] Keyboard everywhere: Ctrl+E/N/D and Del on the main screen (shown on the buttons); in the editor Tab switches between the name and the effect list, Up/Down, Alt+Up/Down move, Space on/off, Del remove, Enter settings; in Autoload Up/Down and Enter; list pickers have Up/Down, type-ahead and Enter.
- [x] Presets sort ignoring case.
- [x] Disabled move arrows are visible; "Settings..." is hidden for effects with nothing to adjust; "No rule" is set apart by a rule in the picker.

## Later rounds (independent reviews: 28, 28, 29, 31, 30, 29 out of 40)

- [x] A typed value, the slider and the saved file agree: a typed 6.5 shows as 6.5. A value out of range is set to the limit and the note says so; text that isn't a number says so too.
- [x] The value typed in a settings box is kept when a button or another row is clicked.
- [x] Quitting after "Apply and listen" puts the file back as it was. Quitting with unsaved edits, from the window or the tray, opens "Discard changes?" first.
- [x] Save after "Apply and listen", with every value put back, restores the file instead of leaving the listened values on disk.
- [x] A file changed on disk no longer forces the edit to be thrown away: the dialog offers "Save as a copy" (focused) or "Reload".
- [x] Delete, Discard and the conflict dialog can be answered from the keyboard (Tab/arrows, Enter), with a visible focus ring.
- [x] Undo in the editor (Ctrl+Z); a slider drag is one step. Ctrl+Enter applies and listens. Ctrl+R puts the whole effect back to its defaults.
- [x] One meaning for Tab on every screen: it moves the focus, shown by a white ring (main screen) or a white bar (rows). Output/Input is Ctrl+Tab or Left/Right.
- [x] Picking a preset in the list only selects it (so Edit, Duplicate and Delete don't play it first); Activate or Enter loads it. Most used chips and the tray stay one click. Alt+1 to Alt+5 activate the chips.
- [x] Tab also walks the editor (name, effects, Add effect, Cancel, Save) and the settings dialog (settings, Defaults, Done, Apply and listen).
- [x] Removing an effect, resetting it or undoing says so in the footer, with Ctrl+Z as the way back.
- [x] Effects whose bands, modes or files the dialog can't show say they are kept as they are (the generator lists them).
- [x] The conflict dialog's discard choice says so ("Reload, drop mine"), and Esc goes back to editing.
- [x] Insert (or Ctrl+N) opens "Add effect" in the editor.
- [x] F1 opens help over any screen, starting with the part about that screen.
- [x] Results in the footer are bright with a green or red dot, not muted like a hint. When the key hint doesn't fit, the footer points to F1 instead of cutting it mid-word.
- [x] Most used shows "+N" for chips that don't fit. The on half of Output/Input is underlined, not only lighter. "No rule" in Autoload reads as a value, not a disabled button.
- [x] Settings show units and a default tick under each slider; each effect has a one-line description.

- [x] "Apply and listen" also keeps the original on disk (`~/.config/effects_arch/listening/`); if the app dies before Save or Cancel, the next start puts the preset back, unless it was changed since.
- [x] "Number of bands" is no longer a slider: it changed bands the editor can't show.
- [x] The settings dialog has Cancel (and Esc), which takes back what changed in it; Done keeps it. Backspace resets the focused setting.
- [x] An Undo button next to "+ Add effect". Insert alone opens Add effect (Ctrl+N stays "New preset").
- [x] Main-screen Tab follows the screen (Effects, Output/Input, Autoload, select, ...); bare Left/Right no longer flip Output/Input.

- [x] Ctrl+Z in the settings dialog stops at what changed in it; the dialog clears older status messages; F1 help scrolls with the arrows, Page Up/Down, Home and End.
- [x] An autoload rule whose preset is gone gets a red dot instead of a greyed label.
- [x] The tray always lists the active preset, even past the first 10, and the Input submenu also ends in "More presets...".

- [x] Equalizer bands can be edited: bars to drag in the settings dialog, plus one gain row per band with its frequency.
- [x] Band editor, after review 7 (30/40): band rows come right under the chart; a click only picks a band and a drag moves its gain relative to where it was, on that band only (no more jumps to the pointer, no -20 dB pulled to -12); the chart is a Tab stop with Left/Right for the band and Up/Down for 0.5 dB; a dB scale, a readout ("Band 3 · 125 Hz · +9.0 dB") and amber arrows for bands past ±12 dB; with split channels the bands are read-only; keyboard steps are round (1 dB, not 0.7); help explains it; the status isn't drawn twice behind the dialog.

- [x] After review 8 (31/40): the window opens at 760x600, so the equalizer gets its full chart and four rows; the main screen shows the selected preset's equalizer curve in what was empty space; the read-only chart (split channels) is dimmed, says "Read-only" and explains itself on click; the settings key hint is short enough to show; "Done" is "Keep" (kept in the editor, not saved); "Reload from disk" replaces the slangy label; Tab reaches the Most used chips (Left/Right, Enter) and the editor's Undo.

- [x] After review 9 (29/40): after Apply and listen, later changes play too (written and loaded 0.4 s after changes pause), and the editor says "Updating what plays..." instead of a green "Playing" that was no longer true; switching Split channels off in the dialog no longer unlocks the bands (the file's value decides), so the right channel can't be overwritten; the equalizer's own gains come first and the bands are compact rows (the chart is their slider); Spanish shows decimal commas everywhere; Latin Extended, Greek, Cyrillic and punctuation glyphs are always loaded; the main-screen curve says its scale (±12 dB).

- [x] After review 10 (31/40): a click on an effect chip or the main equalizer curve opens the editor on that effect's settings; New preset goes straight to the editor with Add effect open; switching Split channels in the dialog says the bands keep their linking until saved and reopened; Ctrl+B shows beside the effects switch and Ctrl+Enter in the settings hint. "Keep" stays, by the user's choice.

- [x] After review 11 (29/40): "Save as a copy" after Apply and listen no longer puts the opening version back over the outside change it keeps; Keep says the change is only in this edit and Ctrl+S writes it; a hand cursor and a Help sentence show the effect chips and curve open settings; "Reload from disk" is red, as it loses the edit; a New preset closed still empty goes to the trash; the main curve marks bands past ±12 dB; the Ctrl+B hint has readable contrast.

## Still open

- A three-button conflict dialog (Back to editing / Reload / Save as a copy).
- Per-setting descriptions (only effects have one).
- Search in "Add effect".
- The visual identity is a generic dark tool: nothing in it says sound.

Status: built, unit-tested and checked in rendered screenshots (760x480 and 560x400, English and Spanish). Not yet clicked through in the running app.
