// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// The screen: reads App, draws it, and turns clicks and keys into Actions.
// It never changes App or calls EasyEffects; it only owns Ui, the state of the dropdown.

import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

PAD       :: 28
ROW_H     :: 40
LIST_Y    :: 136
SELECT_H  :: 40
PRIMARY_W :: 180 // fits "Iniciar EasyEffects"
FOOTER_H  :: 48
EFFECTS_Y :: LIST_Y + SELECT_H + 14
CHAIN_GAP :: 22 // between two effect chips, room for the arrow
CHAIN_LINES :: 3 // effect chips wrap up to this many lines, then "+N"

Ui :: struct {
	open:          bool, // preset dropdown is showing
	scroll:        f32,
	kind:          Kind, // to notice a tab switch
	last_selected: int, // to notice a selection change
	name:          Text_Field, // the name dialog's field
	name_dialog:   Name_Dialog, // to notice the dialog opening and fill the field
	screen:        Screen, // to notice the editor opening and fill its name field
	editor_name:   Text_Field,
	editor_in_list: bool, // the keyboard acts on the effect list, not the name field
	effect_focus:  int, // the effect row the keyboard acts on
	editor_scroll: f32,
	picker_open:   bool, // the editor's "Add effect" list
	picker_scroll: f32,
	picker_focus:  int, // highlighted row of the open "Add effect" list
	settings_for:  int, // index of the effect whose settings dialog is open, or -1
	settings_scroll: f32,
	param_focus:   int, // the settings dialog's row the keyboard acts on
	param_edit:    int, // row whose value is being typed, or -1
	param_field:   Text_Field,
	rule_picker:   int, // autoload row whose preset list is open, or -1
	rule_focus:    int, // the autoload row the keyboard acts on
	rule_pick_focus: int, // highlighted row of the open preset list
	autoload_scroll: f32, // the preset list
	rules_scroll:  f32, // the autoload rows
	recommended_focus:  int, // the Recommended screen's row (or button) the keyboard acts on
	recommended_scroll: f32,
	focus:         Main_Focus, // the main screen's control the keyboard is on
	chip_focus:    int, // with focus on .Chips: which Most used chip (Left/Right move it)
	scroll_to_focus: bool, // the settings list should bring its focused row into view
	eq_drag_band:  int, // the equalizer band a drag on the chart started on; -1 when none
	eq_drag_y:     f32, // where that drag started
	eq_drag_gain:  f64, // the band's gain when it started
	eq_drag_moved: bool, // moved far enough to change the gain (a plain click only picks the band)
	editor_button: int, // Tab past the effect list: 1 Add effect, 2 Cancel, 3 Save; 0 none
	settings_button: int, // Tab past the settings: 1 Defaults, 2 Done, 3 Apply and listen; 0 none
	keyboard_nav:  bool, // Tab was used since the last click: show the focus ring
	help_open:     bool, // F1: the help over any screen
	help_scroll:   f32,
}

SIDE_H   :: CHIP_H + 4 // the small buttons under Activate
AUTOLOAD_W :: 170 // the footer's Autoload button; fits "Carga automática..."
SIDE_GAP :: 6

Actions :: [dynamic]Action

// The main screen's controls in Tab order. Up/Down and type-ahead always move the preset selection.
Main_Focus :: enum {
	Select, // first, so it is where Up/Down and Enter act before any Tab
	Kind,
	Primary,
	Edit,
	New,
	Duplicate,
	Delete,
	Chips,
	Autoload,
	Recommended,
	Effects,
	Help,
	Language,
}

// Tab follows the screen top to bottom, left to right.
MAIN_TAB_ORDER := [?]Main_Focus{.Effects, .Kind, .Autoload, .Select, .Primary, .Edit, .New, .Duplicate, .Delete, .Chips, .Recommended, .Help, .Language}

// Whether the main screen's `f` should draw a focus ring this frame.
has_focus :: proc(ui: Ui, f: Main_Focus) -> bool {
	return ui.keyboard_nav && ui.focus == f
}

read_keys :: proc(app: App, ui: ^Ui, out: ^Actions) {
	if rl.IsKeyPressed(.F1) do ui.help_open, ui.help_scroll = !ui.help_open, 0
	if ui.help_open {
		if rl.IsKeyPressed(.ESCAPE) do ui.help_open = false
		// Scrolled from the keyboard too; draw_help keeps it in range.
		key :: proc(k: rl.KeyboardKey) -> bool {return rl.IsKeyPressed(k) || rl.IsKeyPressedRepeat(k)}
		if key(.DOWN) do ui.help_scroll += 40
		if key(.UP) do ui.help_scroll -= 40
		if key(.PAGE_DOWN) || key(.SPACE) do ui.help_scroll += 240
		if key(.PAGE_UP) do ui.help_scroll -= 240
		if rl.IsKeyPressed(.HOME) do ui.help_scroll = 0
		if rl.IsKeyPressed(.END) do ui.help_scroll = 1e6
		for rl.GetCharPressed() != 0 {}
		return
	}
	if app.screen != ui.screen {
		ui.screen = app.screen
		if app.screen == .Editor {
			field_set(&ui.editor_name, app.editor.name)
			ui.settings_for = -1
			ui.editor_scroll = 0
			ui.editor_in_list, ui.effect_focus = false, 0
			if app.editor.open_picker {
				ui.picker_open = true
				ui.picker_scroll, ui.picker_focus = 0, 0
			}
			for e, i in app.editor.effects do if e.key == app.editor.open_effect && len(editor_params(app.editor, e.key)) > 0 {
				open_settings(ui, i, out)
				break
			}
		}
		ui.rule_picker, ui.autoload_scroll, ui.rules_scroll, ui.rule_focus = -1, 0, 0, 0
		ui.recommended_focus, ui.recommended_scroll = 0, 0
	}
	switch app.screen {
	case .Main:
	case .Editor:
		editor_keys(app, ui, out)
		return
	case .Autoload:
		autoload_keys(app, ui, out)
		return
	case .Recommended:
		recommended_keys(app, ui, out)
		return
	}
	if app.ask_recommended {
		ask_recommended_keys(out)
		return
	}
	// Fill the field when the name dialog opens, before this frame's typing reaches it.
	if app.name_dialog != ui.name_dialog {
		ui.name_dialog = app.name_dialog
		presets := app.presets[app.kind]
		switch app.name_dialog {
		case .None:
		case .New:
			field_set(&ui.name, "")
		case .Duplicate:
			field_set(&ui.name, unique_name(fmt.tprintf("%s%s", presets[app.selected], tr(.Copy_Suffix)), presets))
		}
	}
	if app.name_dialog != .None {
		if rl.IsKeyPressed(.ESCAPE) do append(out, Cancel_Name{})
		field_input(&ui.name)
		// Enter creates: unlike deleting, nothing is lost if it's pressed by mistake.
		if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) {
			if name_problem(field_text(&ui.name), app.presets[app.kind]) == nil do append(out, Create_Preset{field_text(&ui.name)})
		}
		return
	}
	// The dialog takes the keyboard. Focus starts on Cancel, so a stray Enter doesn't delete; Tab
	// moves it to "Move to trash".
	if app.confirm_delete {
		if rl.IsKeyPressed(.ESCAPE) do append(out, Cancel_Delete{})
		for rl.GetCharPressed() != 0 {} // drop typed characters, or they'd select a preset afterwards
		switch dialog_keys() {
		case .Cancel: append(out, Cancel_Delete{})
		case .Ok:     append(out, Confirm_Delete{})
		case .None:
		}
		return
	}
	dialog_ok_focused = false
	ctrl := ctrl_down()
	shift := rl.IsKeyDown(.LEFT_SHIFT) || rl.IsKeyDown(.RIGHT_SHIFT)
	// Output/Input: Ctrl+Tab (or Enter on the focused switch). Tab alone moves the focus, as in the
	// editor and dialogs; bare arrows don't flip the tab, it was too easy to do by accident.
	if ctrl && rl.IsKeyPressed(.TAB) {
		append(out, Switch_Kind{app.kind == .Output ? .Input : .Output})
	} else if rl.IsKeyPressed(.TAB) {
		at := 0
		for f, i in MAIN_TAB_ORDER do if f == ui.focus do at = i
		count := len(MAIN_TAB_ORDER)
		// The first Tab lands on the select, where Up/Down already act.
		if !ui.keyboard_nav do at = (at + count - (shift ? -1 : 1)) % count
		for {
			at = (at + (shift ? count - 1 : 1)) % count
			if MAIN_TAB_ORDER[at] != .Chips || len(app.most_used[app.kind]) > 0 do break
		}
		ui.focus = MAIN_TAB_ORDER[at]
		ui.chip_focus = 0
		ui.keyboard_nav = true
		ui.open = false
	}
	if rl.IsMouseButtonPressed(.LEFT) do ui.keyboard_nav = false
	if rl.IsKeyPressed(.F5) do append(out, Refresh{})
	if rl.IsKeyPressed(.ESCAPE) do ui.open = false
	if ctrl && rl.IsKeyPressed(.N) do append(out, Ask_Name{.New})
	if ctrl && rl.IsKeyPressed(.L) do append(out, Open_Autoload{})
	if ctrl && rl.IsKeyPressed(.B) && app.running && app.job == nil do append(out, Set_Effects{!app.effects_on})
	// Alt+1..5: the Most used chips, one key each.
	if rl.IsKeyDown(.LEFT_ALT) || rl.IsKeyDown(.RIGHT_ALT) {
		for name, i in app.most_used[app.kind] {
			if rl.IsKeyPressed(rl.KeyboardKey(int(rl.KeyboardKey.ONE) + i)) do append(out, Activate_Named{app.kind, name})
		}
		for rl.GetCharPressed() != 0 {}
		return
	}

	if ui.keyboard_nav && ui.focus == .Chips {
		if rl.IsKeyPressed(.RIGHT) do ui.chip_focus = min(ui.chip_focus + 1, max(len(app.most_used[app.kind]) - 1, 0))
		if rl.IsKeyPressed(.LEFT) do ui.chip_focus = max(ui.chip_focus - 1, 0)
	}
	press := rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) || (rl.IsKeyPressed(.SPACE) && ui.focus != .Select)
	n := len(app.presets[app.kind])
	// Enter or Space on a focused button presses it.
	if press && ui.focus != .Select && !ctrl {
		switch ui.focus {
		case .Select:
		case .Kind:      append(out, Switch_Kind{app.kind == .Output ? .Input : .Output})
		case .Primary:
			if !app.running do append(out, Start{})
			else do append(out, Activate{})
		case .Edit:      if n > 0 do append(out, Open_Editor{})
		case .New:       append(out, Ask_Name{.New})
		case .Duplicate: if n > 0 do append(out, Ask_Name{.Duplicate})
		case .Delete:    if n > 0 do append(out, Ask_Delete{})
		case .Chips:
			names := app.most_used[app.kind]
			if len(names) > 0 do append(out, Activate_Named{app.kind, names[clamp(ui.chip_focus, 0, len(names) - 1)]})
		case .Autoload:  append(out, Open_Autoload{})
		case .Recommended: append(out, Open_Recommended{})
		case .Effects:   if app.running && app.job == nil do append(out, Set_Effects{!app.effects_on})
		case .Help:      ui.help_open, ui.help_scroll = true, 0
		case .Language:  append(out, Cycle_Language{})
		}
		for rl.GetCharPressed() != 0 {}
		return
	}

	if n == 0 do return
	if ctrl && rl.IsKeyPressed(.E) do append(out, Open_Editor{})
	if ctrl && rl.IsKeyPressed(.D) do append(out, Ask_Name{.Duplicate})
	if ctrl {
		for rl.GetCharPressed() != 0 {} // Ctrl+letter isn't type-ahead
		return
	}
	if rl.IsKeyPressed(.DELETE) && !ui.open do append(out, Ask_Delete{})
	if rl.IsKeyPressed(.DOWN) || rl.IsKeyPressedRepeat(.DOWN) do append(out, Select{min(app.selected + 1, n - 1)})
	if rl.IsKeyPressed(.UP) || rl.IsKeyPressedRepeat(.UP) do append(out, Select{max(app.selected - 1, 0)})
	if rl.IsKeyPressed(.SPACE) && ui.focus == .Select do ui.open = !ui.open
	// In the open list Enter only picks, like a click; on the closed select it does what the primary
	// button says.
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) {
		if ui.open do ui.open = false
		else if !app.running do append(out, Start{})
		else do append(out, Activate{})
	}
	for c := rl.GetCharPressed(); c != 0; c = rl.GetCharPressed() {
		if c == ' ' do continue
		if i := next_match(app.presets[app.kind], app.selected, c); i >= 0 do append(out, Select{i})
	}
}

draw :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	rl.SetMouseCursor(.DEFAULT) // a clickable chip or chart sets the hand below
	help_blocking = ui.help_open
	defer if ui.help_open {
		help_blocking = false
		draw_help(app, ui, fonts)
	}
	switch app.screen {
	case .Main:
	case .Editor:
		draw_editor(app, ui, fonts, out)
		return
	case .Autoload:
		draw_autoload(app, ui, fonts, out)
		return
	case .Recommended:
		draw_recommended(app, ui, fonts, out)
		return
	}
	if app.kind != ui.kind {
		ui.kind, ui.open, ui.scroll = app.kind, false, 0
	}
	if app.selected != ui.last_selected {
		ui.last_selected = app.selected
		scroll_into_view(app, ui)
	}

	modal := app.confirm_delete || app.name_dialog != .None || app.ask_recommended
	if modal do ui.open = false
	input_blocked = modal
	draw_header(app, ui^, fonts, out)
	if len(app.presets[app.kind]) == 0 {
		ui.open = false
		text(fonts.body, fmt.tprintf(tr(.No_Presets), tr(KIND_LOWER_MSG[app.kind])), {PAD, LIST_Y + 24}, TEXT)
		text(fonts.small, tr(.No_Presets_Hint), {PAD, LIST_Y + 52}, MUTED)
		if button(fonts.small, {PAD, LIST_Y + 84, PRIMARY_W, SIDE_H}, tr(.New_Button)) do append(out, Ask_Name{.New})
	} else {
		draw_select(app, ui, fonts)
		draw_primary(app, ui^, fonts, out)
		y := draw_effects(app, ui^, fonts, out)
		draw_side_buttons(app, ui^, fonts, out)
		y = draw_active_line(app, fonts, y)
		if len(app.most_used[app.kind]) > 0 do y += CHIP_H + 20
		draw_most_used(app, ui^, fonts, out, y - CHIP_H - 20)
		draw_preset_curve(app, ui^, fonts, out, y)
		if ui.open do draw_dropdown(app, ui, fonts, out) // last, so it covers the line above
	}
	// Language is set once and rarely touched again, and Help is there when needed: quiet footer buttons.
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	lang_label := fmt.tprintf("%s: %s", tr(.Language), language_label(language))
	lang_w := measure(fonts.small, lang_label) + 28
	help_w := measure(fonts.small, tr(.Help_Button)) + measure(fonts.small, "F1") + 40
	rec_w := measure(fonts.small, tr(.Recommended_Button)) + 28
	// A status explains what just happened (often why it failed): it keeps its room, and the
	// occasional Recommended button steps aside until it clears.
	status_w := measure(fonts.small, app.status) + 16 if app.status != "" else 0
	show_rec := footer_has_room(w - 2 * PAD - lang_w - help_w - 16, status_w, rec_w)
	draw_footer(app, fonts, reserve = lang_w + help_w + 16 + (rec_w + 8 if show_rec else 0))
	if button(fonts.small, {w - PAD - lang_w, h - FOOTER_H + 10, lang_w, SIDE_H}, lang_label, enabled = !ui.open, focused = has_focus(ui^, .Language)) do append(out, Cycle_Language{})
	if button(fonts.small, {w - PAD - lang_w - 8 - help_w, h - FOOTER_H + 10, help_w, SIDE_H}, tr(.Help_Button), enabled = !ui.open, shortcut = "F1", focused = has_focus(ui^, .Help)) {
		ui.help_open, ui.help_scroll = true, 0
	}
	// Recommended presets are an occasional errand too: a quiet footer button, the header has no room at 560 px.
	if show_rec && button(fonts.small, {w - PAD - lang_w - 8 - help_w - 8 - rec_w, h - FOOTER_H + 10, rec_w, SIDE_H}, tr(.Recommended_Button), enabled = !ui.open, focused = has_focus(ui^, .Recommended)) do append(out, Open_Recommended{})
	input_blocked = false
	if app.confirm_delete do draw_delete_dialog(app, fonts, out)
	if app.name_dialog != .None do draw_name_dialog(app, ui, fonts, out)
	if app.ask_recommended do draw_ask_recommended_dialog(app, fonts, out)
}

// Edit, New, Duplicate and Delete under Activate, quieter than it: they're occasional and shouldn't
// compete with activating. Delete last, away from the button above.
@(private = "file")
draw_side_buttons :: proc(app: App, ui: Ui, fonts: Fonts, out: ^Actions) {
	r := rl.Rectangle{f32(rl.GetScreenWidth()) - PAD - PRIMARY_W, EFFECTS_Y - 2, PRIMARY_W, SIDE_H}
	if button(fonts.small, r, tr(.Edit_Button), enabled = !ui.open, shortcut = "Ctrl+E", focused = has_focus(ui, .Edit)) do append(out, Open_Editor{})
	r.y += SIDE_H + SIDE_GAP
	if button(fonts.small, r, tr(.New_Button), enabled = !ui.open, shortcut = "Ctrl+N", focused = has_focus(ui, .New)) do append(out, Ask_Name{.New})
	r.y += SIDE_H + SIDE_GAP
	if button(fonts.small, r, tr(.Duplicate_Button), enabled = !ui.open, shortcut = "Ctrl+D", focused = has_focus(ui, .Duplicate)) do append(out, Ask_Name{.Duplicate})
	r.y += SIDE_H + SIDE_GAP
	if button(fonts.small, r, tr(.Delete_Button), enabled = !ui.open, shortcut = tr(.Delete_Key), focused = has_focus(ui, .Delete)) do append(out, Ask_Delete{})
}

// Dims the screen and draws an empty dialog box of the given content height, centred; returns the box.
dialog_box :: proc(content_h: f32, width: f32 = 460) -> rl.Rectangle {
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	rl.DrawRectangleRec({0, 0, w, h}, rl.Color{0, 0, 0, 160})
	box_w := min(width, w - 2 * PAD)
	box_h := 24 + content_h + 20 + 36 + 24 // padding, content, gap, buttons, padding
	box := rl.Rectangle{(w - box_w) / 2, (h - box_h) / 2, box_w, box_h}
	rl.DrawRectangleRounded(box, 8 / box_h, 6, FIELD)
	rl.DrawRectangleRoundedLinesEx(box, 8 / box_h, 6, 1, LINE)
	return box
}

// Which of a confirmation dialog's two buttons has the keyboard: Cancel unless Tab moved it.
dialog_ok_focused: bool

Dialog_Key :: enum {
	None,
	Cancel,
	Ok,
}

// Keys for a confirmation dialog: Tab or Left/Right move between its buttons, Enter or Space press the
// focused one. Esc is the caller's.
dialog_keys :: proc() -> Dialog_Key {
	if rl.IsKeyPressed(.TAB) || rl.IsKeyPressed(.LEFT) || rl.IsKeyPressed(.RIGHT) do dialog_ok_focused = !dialog_ok_focused
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) || rl.IsKeyPressed(.SPACE) {
		return dialog_ok_focused ? .Ok : .Cancel
	}
	return .None
}

ctrl_down :: proc() -> bool {
	return rl.IsKeyDown(.LEFT_CONTROL) || rl.IsKeyDown(.RIGHT_CONTROL)
}

// The two buttons at a dialog's bottom right: Cancel and the action. With `keyboard`, the one that
// dialog_keys would press gets a focus ring.
// With `safe_is_ok`, the action is the safe choice, so focus starts there instead of on Cancel.
// cancel_danger: the left button is the one that loses work (the conflict dialog's "Reload from disk").
dialog_buttons :: proc(box: rl.Rectangle, fonts: Fonts, action: string, enabled := true, danger := false, cancel_label := "", keyboard := false, safe_is_ok := false, cancel_danger := false) -> (cancel, ok: bool) {
	cancel_text := cancel_label if cancel_label != "" else tr(.Cancel)
	bw := max(150, measure(fonts.body, action) + 40)
	cw := max(110, measure(fonts.body, cancel_text) + 40)
	ok_r := rl.Rectangle{box.x + box.width - 24 - bw, box.y + box.height - 24 - 36, bw, 36}
	cancel_r := rl.Rectangle{ok_r.x - 8 - cw, ok_r.y, cw, 36}
	cancel = button(fonts.body, cancel_r, cancel_text, danger = cancel_danger)
	ok = button(fonts.body, ok_r, action, enabled = enabled, primary = !danger, danger = danger)
	if keyboard do focus_ring(dialog_ok_focused != safe_is_ok ? ok_r : cancel_r)
	return
}

// Set by picker_keys when the highlight moved, so list_picker scrolls it into view (only then: the
// wheel must still be free to scroll away from it).
picker_moved: bool

// Keys for a list_picker: Up/Down move the highlight, a letter jumps to the next item starting with
// it, Enter picks. Returns the index picked, or -1. Esc is the caller's.
picker_keys :: proc(focus: ^int, items: []string) -> int {
	if len(items) == 0 do return -1
	key :: proc(k: rl.KeyboardKey) -> bool {return rl.IsKeyPressed(k) || rl.IsKeyPressedRepeat(k)}
	before := focus^
	if key(.DOWN) do focus^ += 1
	if key(.UP) do focus^ -= 1
	for c := rl.GetCharPressed(); c != 0; c = rl.GetCharPressed() {
		if i := next_match(items, focus^, c); i >= 0 do focus^ = i
	}
	focus^ = clamp(focus^, 0, len(items) - 1)
	if focus^ != before do picker_moved = true
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) do return focus^
	return -1
}

// A dialog with a scrolling list to pick one item from; `muted` items (if given) are drawn dimmer;
// `focus` is the keyboard's highlight (see picker_keys). Optional per item: `tags`, a small note on the
// right ("current"), and `details`, a line about the highlighted (or hovered) item under the list.
// Returns the index clicked, or -1, and whether Cancel was pressed.
list_picker :: proc(scroll: ^f32, focus: int, fonts: Fonts, title: string, items: []string, muted: []bool = nil, tags: []string = nil, details: []string = nil) -> (picked: int, cancel: bool) {
	PICK_ROW_H :: 34
	picked = -1
	h := f32(rl.GetScreenHeight())
	line_h := f32(fonts.small.baseSize) * 1.4
	title_h := f32(fonts.body.baseSize) + 14
	below_h := 10 + line_h + (details != nil ? 2 * line_h + 4 : 0) // key hint, and room for two lines of details
	list_h := clamp(h - 2 * PAD - 24 - title_h - below_h - 20 - 36 - 24, PICK_ROW_H * 2, PICK_ROW_H * 8)
	list_h = min(list_h, f32(len(items) * PICK_ROW_H))
	box := dialog_box(title_h + list_h + below_h, details != nil ? 540 : 460)
	text(fonts.body, fit(fonts.body, title, box.width - 48), {box.x + 24, box.y + 24}, TEXT)

	list := rl.Rectangle{box.x + 24, box.y + 24 + title_h, box.width - 48, list_h}
	content_h := f32(len(items) * PICK_ROW_H)
	m := rl.GetMousePosition()
	in_list := rl.CheckCollisionPointRec(m, list)
	if in_list do scroll^ -= rl.GetMouseWheelMove() * PICK_ROW_H
	if picker_moved {
		picker_moved = false
		top := f32(focus * PICK_ROW_H)
		if top < scroll^ do scroll^ = top
		if top + PICK_ROW_H > scroll^ + list_h do scroll^ = top + PICK_ROW_H - list_h
	}
	scroll^ = clamp(scroll^, 0, max(content_h - list_h, 0))

	rl.DrawRectangleRec(list, BG)
	shown := focus // whose details show: the hovered item, else the highlighted one
	rl.BeginScissorMode(i32(list.x), i32(list.y), i32(list.width), i32(list.height))
	for item, i in items {
		row := rl.Rectangle{list.x, list.y + f32(i * PICK_ROW_H) - scroll^, list.width - 10, PICK_ROW_H}
		if row.y + row.height < list.y || row.y > list.y + list.height do continue
		hovered := in_list && rl.CheckCollisionPointRec(m, row)
		if hovered do shown = i
		if i == focus {
			rl.DrawRectangleRec(row, ROW_SELECTED)
			rl.DrawRectangleRec({row.x, row.y, 3, row.height}, TEXT)
		} else if hovered {
			rl.DrawRectangleRec(row, ROW_HOVER)
		}
		dim := muted != nil && muted[i]
		tag := tags[i] if tags != nil else ""
		tag_w := tag != "" ? measure(fonts.small, tag) + 16 : 0
		if tag != "" do text(fonts.small, tag, {row.x + row.width - 12 - measure(fonts.small, tag), row.y + (PICK_ROW_H - f32(fonts.small.baseSize)) / 2}, MUTED)
		text(fonts.body, fit(fonts.body, item, row.width - 24 - tag_w), {row.x + 12, row.y + (PICK_ROW_H - f32(fonts.body.baseSize)) / 2}, dim ? MUTED : TEXT)
		// A muted first item ("No rule") is a choice of a different kind: a rule under it sets it apart.
		if dim && i == 0 do rl.DrawLineV({row.x + 12, row.y + PICK_ROW_H - 0.5}, {row.x + row.width - 12, row.y + PICK_ROW_H - 0.5}, DIVIDER)
		if hovered && rl.IsMouseButtonReleased(.LEFT) do picked = i
	}
	rl.EndScissorMode()
	if content_h > list_h {
		thumb_h := max(list_h * list_h / content_h, 24)
		thumb_y := list.y + (list_h - thumb_h) * scroll^ / (content_h - list_h)
		rl.DrawRectangleRounded({list.x + list.width - 6, thumb_y + 2, 4, thumb_h - 4}, 1, 4, MUTED)
	}
	rl.DrawRectangleLinesEx(list, 1, LINE)
	y := list.y + list_h + 10
	if details != nil {
		if shown >= 0 && shown < len(details) do text_wrapped(fonts.small, details[shown], {list.x, y}, list.width, TEXT)
		y += 2 * line_h + 4
	}
	text(fonts.small, fit(fonts.small, tr(.Picker_Keys_Hint), list.width), {list.x, y}, MUTED)

	cancel_r := rl.Rectangle{box.x + box.width - 24 - 110, box.y + box.height - 24 - 36, 110, 36}
	cancel = button(fonts.body, cancel_r, tr(.Cancel))
	return
}

// "New preset" or "Duplicate "X"": a name field, the reason a name can't be used, Cancel / Create.
@(private = "file")
draw_name_dialog :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	presets := app.presets[app.kind]
	inner := min(460, f32(rl.GetScreenWidth()) - 2 * PAD) - 48
	title := tr(.New_Title)
	hint := tr(.New_Hint)
	if app.name_dialog == .Duplicate {
		title = fmt.tprintf(tr(.Duplicate_Title), presets[app.selected])
		hint = tr(.Duplicate_Hint)
	}
	title = fit(fonts.body, title, inner)
	hint_h := text_wrapped(fonts.small, hint, {}, inner, MUTED, draw = false)
	line := f32(fonts.small.baseSize) * 1.4
	box := dialog_box(f32(fonts.body.baseSize) + 14 + hint_h + 12 + 40 + 8 + line)

	x, y := box.x + 24, box.y + 24
	text(fonts.body, title, {x, y}, TEXT)
	y += f32(fonts.body.baseSize) + 14
	y += text_wrapped(fonts.small, hint, {x, y}, inner, MUTED) + 12
	text_field(fonts.body, {x, y, inner, 40}, &ui.name, tr(.Name_Placeholder))
	y += 40 + 8
	problem, has_problem := name_problem(field_text(&ui.name), presets).?
	// An empty field just disables Create; saying so in red before typing would scold.
	if has_problem && problem != .Name_Empty do text(fonts.small, fit(fonts.small, tr(problem), inner), {x, y}, ERROR)

	cancel, ok := dialog_buttons(box, fonts, tr(.Create), enabled = !has_problem)
	if cancel do append(out, Cancel_Name{})
	if ok do append(out, Create_Preset{field_text(&ui.name)})
}

// "Delete "X"?" over a dimmed screen. Moves the file to the trash, so it can be restored.
@(private = "file")
draw_delete_dialog :: proc(app: App, fonts: Fonts, out: ^Actions) {
	name := app.presets[app.kind][app.selected]
	inner := min(460, f32(rl.GetScreenWidth()) - 2 * PAD) - 48
	// Height first, so the box can be centred: title, body, optional warning, buttons.
	body := tr(.Delete_Body)
	warn := name == app.active[app.kind]
	measure_h :: proc(font: rl.Font, s: string, width: f32) -> f32 {
		return text_wrapped(font, s, {}, width, TEXT, draw = false)
	}
	title := fit(fonts.body, fmt.tprintf(tr(.Delete_Title), name), inner)
	content_h := f32(fonts.body.baseSize) + 14 + measure_h(fonts.small, body, inner)
	if warn do content_h += 8 + measure_h(fonts.small, tr(.Delete_Active_Warning), inner)
	box := dialog_box(content_h)
	x, y := box.x + 24, box.y + 24
	text(fonts.body, title, {x, y}, TEXT)
	y += f32(fonts.body.baseSize) + 14
	y += text_wrapped(fonts.small, body, {x, y}, inner, MUTED)
	if warn {
		y += 8
		text_wrapped(fonts.small, tr(.Delete_Active_Warning), {x, y}, inner, ERROR)
	}

	cancel, ok := dialog_buttons(box, fonts, tr(.Move_To_Trash), danger = true, keyboard = true)
	if cancel do append(out, Cancel_Delete{})
	if ok do append(out, Confirm_Delete{})
}

// Title, engine indicator, Output/Input switch, language and Refresh.
@(private = "file")
draw_header :: proc(app: App, ui: Ui, fonts: Fonts, out: ^Actions) {
	w := f32(rl.GetScreenWidth())
	text(fonts.title, tr(.Title), {PAD, PAD}, TEXT)
	engine := tr(app.running ? .Engine_Running : .Engine_Stopped)
	engine_w := measure(fonts.small, engine)
	dot_x := w - PAD - engine_w - 12
	rl.DrawCircleV({dot_x, PAD + 15}, 4, app.running ? ACCENT : ERROR)
	text(fonts.small, engine, {w - PAD - engine_w, PAD + 7}, MUTED)

	// Every effect on or off. Greyed out with the last known state while EasyEffects is down or busy.
	label := tr(app.effects_on ? .Effects_On : .Effects_Off)
	// Room for the longer label, so the switch doesn't shift when its label changes.
	toggle_w := TOGGLE_W + 10 + max(measure(fonts.small, tr(.Effects_On)), measure(fonts.small, tr(.Effects_Off)))
	r := rl.Rectangle{dot_x - 24 - toggle_w, PAD + 3, toggle_w, 24}
	if has_focus(ui, .Effects) do focus_ring(r)
	// Its key, like the buttons show theirs, when the header has room beside the title.
	key_x := r.x - 12 - measure(fonts.small, "Ctrl+B")
	if key_x > PAD + measure(fonts.title, tr(.Title)) + 24 do text(fonts.small, "Ctrl+B", {key_x, PAD + 7}, MUTED)
	if toggle(fonts.small, r, label, app.effects_on, enabled = app.running && app.job == nil) {
		append(out, Set_Effects{!app.effects_on})
	}

	if has_focus(ui, .Kind) do focus_ring({PAD, 84, 220, 32})
	kind_switch(app, fonts, out)
	// The preset list re-reads itself with each poll, so Refresh is only F5 now.
	autoload_w := max(AUTOLOAD_W, measure(fonts.body, tr(.Autoload_Button)) + measure(fonts.small, "Ctrl+L") + 56)
	if button(fonts.body, {w - PAD - autoload_w, 84, autoload_w, 32}, tr(.Autoload_Button), shortcut = "Ctrl+L", focused = has_focus(ui, .Autoload)) do append(out, Open_Autoload{})
}

// Output / Input: the on segment is lighter with a bright border, the other one's label greyed.
kind_switch :: proc(app: App, fonts: Fonts, out: ^Actions) {
	for kind, i in Kind {
		on := kind == app.kind
		if button(fonts.body, {PAD + f32(i) * 110, 84, 110, 32}, tr(KIND_MSG[kind]), selected = on, quiet = !on) do append(out, Switch_Kind{kind})
	}
}

// Closed select: the chosen preset, an "Active" tag if it's the one loaded, and a chevron.
@(private = "file")
draw_select :: proc(app: App, ui: ^Ui, fonts: Fonts) {
	mouse := mouse()
	box := select_rect()
	name, active := app.presets[app.kind][app.selected], app.active[app.kind]

	box_hover := !ui.open && rl.CheckCollisionPointRec(mouse, box)
	rl.DrawRectangleRounded(box, 0.2, 6, box_hover ? ROW_HOVER : FIELD)
	rl.DrawRectangleRoundedLinesEx(box, 0.2, 6, 1, ui.open ? TEXT : box_hover ? MUTED : LINE)
	if has_focus(ui^, .Select) do focus_ring(box)
	// No "Active" tag here: the button next to it already says so.
	_ = active
	text(fonts.body, fit(fonts.body, name, box.width - 14 - 44), {box.x + 14, box.y + (SELECT_H - f32(fonts.body.baseSize)) / 2}, TEXT)
	cx, cy := box.x + box.width - 20, box.y + SELECT_H / 2
	if ui.open do rl.DrawTriangle({cx - 5, cy + 3}, {cx + 5, cy + 3}, {cx, cy - 3}, MUTED)
	else do rl.DrawTriangle({cx - 5, cy - 3}, {cx, cy + 3}, {cx + 5, cy - 3}, MUTED)

	// Toggle on release over the box, like the buttons; a press elsewhere closes it.
	if rl.IsMouseButtonReleased(.LEFT) && rl.CheckCollisionPointRec(mouse, box) {
		ui.open = !ui.open
		if ui.open {
			list := dropdown_rect(app)
			ui.scroll = clamp(f32(app.selected * ROW_H) - list.height / 2, 0, max_scroll(app, list))
		}
	} else if ui.open && rl.IsMouseButtonPressed(.LEFT) && !rl.CheckCollisionPointRec(mouse, box) && !rl.CheckCollisionPointRec(mouse, dropdown_rect(app)) {
		ui.open = false
	}
}

// Activate, or Start while EasyEffects is down. Accent-filled only when there's something to do;
// disabled while the dropdown is open, so a click meant for an option can't hit it.
@(private = "file")
draw_primary :: proc(app: App, ui: Ui, fonts: Fonts, out: ^Actions) {
	r := rl.Rectangle{f32(rl.GetScreenWidth()) - PAD - PRIMARY_W, LIST_Y, PRIMARY_W, SELECT_H}
	if has_focus(ui, .Primary) do focus_ring(r)
	switch {
	case app.job != nil && app.job.kind == .Load:
		button(fonts.body, r, tr(.Activating), enabled = false)
	case app.job != nil: // switching effects: nothing to activate until it's done
		button(fonts.body, r, tr(.Activate), enabled = false)
	case app.starting:
		button(fonts.body, r, tr(.Starting_Short), enabled = false)
	case !app.running:
		if button(fonts.body, r, tr(.Start), enabled = !ui.open, primary = true) do append(out, Start{})
	case app.presets[app.kind][app.selected] == app.active[app.kind]:
		// A state, not a disabled button: the dot and word the list uses for the loaded preset.
		rl.DrawRectangleRounded(r, 8 / r.height, 6, FIELD)
		label_w := measure(fonts.body, tr(.Active))
		x := r.x + (r.width - label_w - 14) / 2
		rl.DrawCircleV({x + 4, r.y + r.height / 2}, 4, ACCENT)
		text(fonts.body, tr(.Active), {x + 14, r.y + (r.height - f32(fonts.body.baseSize)) / 2}, TEXT)
	case:
		if button(fonts.body, r, tr(.Activate), enabled = !ui.open, primary = true) do append(out, Activate{})
	}
}

// The selected preset's effects as a chain, in processing order: chips joined by arrows, wrapping
// up to CHAIN_LINES lines, then "+N" for the rest. Returns the y below it.
@(private = "file")
// The selected preset's equalizer as bars around 0 dB (±12 in view), read-only: presets differ by how
// they sound, and this shows it at a glance. Fills the room left above the footer; nothing without an
// equalizer or without room.
draw_preset_curve :: proc(app: App, ui: Ui, fonts: Fonts, out: ^Actions, y: f32) {
	VIEW_DB :: 12
	presets := app.presets[app.kind]
	if len(presets) == 0 do return
	entry, has := app.effects[app.kind][presets[app.selected]]
	if !has || len(entry.eq) == 0 do return
	label_h := f32(fonts.small.baseSize) + 8
	bottom := f32(rl.GetScreenHeight()) - FOOTER_H - 16 - f32(fonts.small.baseSize) - 4
	height := min(bottom - y - label_h, 110)
	if height < 48 do return
	title := fmt.tprintf("%s · ±12 dB", tr(.Equalizer_Curve) if entry.eq_on else tr(.Equalizer_Curve_Off)) // the scale of the bars
	defer {
		// A click opens the editor on this equalizer's bands.
		chart := rl.Rectangle{PAD, y + label_h, select_rect().width, height}
		if !ui.open && rl.CheckCollisionPointRec(mouse(), chart) {
			rl.DrawRectangleRoundedLinesEx(chart, 6 / chart.height, 6, 1, MUTED)
			rl.SetMouseCursor(.POINTING_HAND)
			if rl.IsMouseButtonReleased(.LEFT) do for e in entry.list do if e.id == "equalizer" {
				append(out, Open_Editor{effect = e.key})
				break
			}
		}
	}
	text(fonts.small, title, {PAD, y}, MUTED)
	r := rl.Rectangle{PAD, y + label_h, select_rect().width, height}
	rl.DrawRectangleRounded(r, 6 / r.height, 6, FIELD)
	mid, half := r.y + r.height / 2, r.height / 2 - 6
	rl.DrawLineV({r.x + 6, mid}, {r.x + r.width - 6, mid}, LINE)
	col := (r.width - 12) / f32(len(entry.eq))
	color := entry.eq_on ? MUTED : LINE // a switched-off equalizer isn't heard: dimmer
	for b, n in entry.eq {
		bh := half * f32(clamp(b.gain, -VIEW_DB, VIEW_DB) / VIEW_DB)
		bar := rl.Rectangle{r.x + 6 + f32(n) * col + col * 0.2, bh >= 0 ? mid - bh : mid, max(col * 0.6, 2), max(abs(bh), 2)}
		rl.DrawRectangleRec(bar, color)
		if abs(b.gain) > VIEW_DB { // past the view: an amber tick at the edge, as in the editor's chart
			cx := bar.x + bar.width / 2
			if b.gain > 0 do rl.DrawTriangle({cx, r.y + 1}, {cx - 4, r.y + 6}, {cx + 4, r.y + 6}, CLIP_COLOR)
			else do rl.DrawTriangle({cx, r.y + r.height - 1}, {cx + 4, r.y + r.height - 6}, {cx - 4, r.y + r.height - 6}, CLIP_COLOR)
		}
	}
	low, high := format_frequency(entry.eq[0].frequency), format_frequency(entry.eq[len(entry.eq) - 1].frequency)
	text(fonts.small, low, {r.x, r.y + r.height + 4}, MUTED)
	text(fonts.small, high, {r.x + r.width - measure(fonts.small, high), r.y + r.height + 4}, MUTED)
}

// The effect chain; a click on an effect (one with settings) opens the editor on its settings.
draw_effects :: proc(app: App, ui: Ui, fonts: Fonts, out: ^Actions) -> f32 {
	y := f32(EFFECTS_Y)
	x, right := f32(PAD), PAD + select_rect().width // the select's width, so the open dropdown covers it
	text(fonts.small, tr(.Effects_Label), {x, y + (CHIP_H - f32(fonts.small.baseSize)) / 2}, MUTED)
	x += measure(fonts.small, tr(.Effects_Label)) + 10
	left := x
	bottom := y + CHIP_H + 16

	info, known := selected_effects(app)
	switch {
	case !known:
		return bottom
	case !info.ok:
		text(fonts.small, tr(.Effects_Unreadable), {x, y + (CHIP_H - f32(fonts.small.baseSize)) / 2}, ERROR)
		return bottom
	case len(info.list) == 0:
		text(fonts.small, tr(.No_Effects), {x, y + (CHIP_H - f32(fonts.small.baseSize)) / 2}, MUTED)
		return bottom
	}
	line := 1
	for e, i in info.list {
		label := fit(fonts.small, effect_label(e.id), right - left - 40)
		w := chip_width(fonts.small, label)
		lead := i > 0 ? f32(CHAIN_GAP) : 0
		// On the last line, keep room for a "+N" chip unless this is the last effect.
		rest := len(info.list) - i - 1
		reserve := rest > 0 && line == CHAIN_LINES ? CHAIN_GAP + chip_width(fonts.small, fmt.tprintf("+%d", rest)) : 0
		if x + lead + w + reserve > right {
			if line == CHAIN_LINES {
				chain_arrow({x + 4, y + CHIP_H / 2})
				chip(fonts.small, fmt.tprintf("+%d", len(info.list) - i), {x + CHAIN_GAP, y}, muted = true)
				break
			}
			line += 1
			x, y = left, y + CHIP_H + 8
		}
		// Arrows only between chips on one line; a wrapped line just continues the chain.
		if i > 0 && x != left {
			chain_arrow({x + 4, y + CHIP_H / 2})
			x += CHAIN_GAP
		}
		w = chip(fonts.small, label, {x, y}, muted = !e.enabled, struck = !e.enabled)
		r := rl.Rectangle{x, y, w, CHIP_H}
		if !ui.open && len(effect_params(e.id)) > 0 && rl.CheckCollisionPointRec(mouse(), r) {
			rl.DrawRectangleRoundedLinesEx(r, 4 / CHIP_H, 4, 1, MUTED) // clickable: outlined on hover
			rl.SetMouseCursor(.POINTING_HAND)
			if rl.IsMouseButtonReleased(.LEFT) do append(out, Open_Editor{effect = e.key})
		}
		x += w
	}
	return y + CHIP_H + 16
}

// The small arrow between two effects of the chain, pointing the way the sound flows.
@(private = "file")
chain_arrow :: proc(at: rl.Vector2) {
	rl.DrawLineEx({at.x, at.y}, {at.x + 11, at.y}, 1.5, LINE)
	rl.DrawTriangle({at.x + 14, at.y}, {at.x + 9, at.y - 3.5}, {at.x + 9, at.y + 3.5}, LINE)
}

// One click on a frequent preset activates it. Hidden when EasyEffects has no most-used list yet.
@(private = "file")
draw_most_used :: proc(app: App, ui: Ui, fonts: Fonts, out: ^Actions, y: f32) {
	names := app.most_used[app.kind]
	if len(names) == 0 do return
	x, right := f32(PAD), PAD + select_rect().width // covered by the open dropdown, like the rows above
	text(fonts.small, tr(.Most_Used), {x, y + (CHIP_H - f32(fonts.small.baseSize)) / 2}, MUTED)
	x += measure(fonts.small, tr(.Most_Used)) + 10
	enabled := app.running && app.job == nil && !ui.open
	for name, i in names {
		label := fit(fonts.small, name, 140)
		rest := len(names) - i - 1
		reserve := rest > 0 ? 8 + chip_width(fonts.small, fmt.tprintf("+%d", rest)) : 0
		if x + chip_width(fonts.small, label) + reserve > right {
			chip(fonts.small, fmt.tprintf("+%d", len(names) - i), {x, y}, muted = true) // not dropped silently
			break
		}
		w, clicked := chip_button(fonts.small, label, {x, y}, current = name == app.active[app.kind], enabled = enabled)
		if has_focus(ui, .Chips) && i == ui.chip_focus do focus_ring({x, y, w, CHIP_H})
		if clicked {
			append(out, Select{index_of(app.presets[app.kind], name)})
			append(out, Activate{})
		}
		x += w + 8
	}
}

// What EasyEffects has loaded right now, when the screen doesn't already say it: hidden while the
// selected preset is the loaded one (the button reads "Active"), unless effects are off. Returns the y below.
@(private = "file")
draw_active_line :: proc(app: App, fonts: Fonts, y: f32) -> f32 {
	dot := rl.Vector2{PAD + 4, y + f32(fonts.body.baseSize) / 2}
	active := app.active[app.kind]
	selected := app.presets[app.kind][app.selected]
	switch {
	case app.starting:
		rl.DrawCircleV(dot, 4, MUTED)
		text(fonts.body, tr(.Starting), {PAD + 16, y}, MUTED)
	case !app.running:
		rl.DrawCircleV(dot, 4, ERROR)
		text(fonts.body, tr(.Unknown_Active), {PAD + 16, y}, MUTED)
	case active == selected && app.effects_on:
		return y + 36 // keep the line's room, so Most used doesn't jump when the selection changes
	case active != "":
		rl.DrawCircleV(dot, 4, ACCENT)
		// Accent for a moment after a load, so the result shows where the user is looking.
		just := app.now - app.activated_at < 2.5
		line := fmt.tprintf(tr(.Active_Preset), active)
		// Says so when effects are off, so silence isn't mistaken for a broken preset.
		if !app.effects_on do line = fmt.tprintf("%s · %s", line, tr(.Effects_Off_Note))
		// Kept to the select's width, so the open dropdown fully covers it.
		line = fit(fonts.body, line, select_rect().width - 16)
		text(fonts.body, line, {PAD + 16, y}, just ? ACCENT : TEXT)
	case:
		text(fonts.body, tr(.No_Active), {PAD, y}, MUTED)
	}
	return y + 36
}

@(private = "file")
draw_dropdown :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	presets, active := app.presets[app.kind], app.active[app.kind]
	mouse := mouse()
	list := dropdown_rect(app)
	in_list := rl.CheckCollisionPointRec(mouse, list)
	if in_list do ui.scroll -= rl.GetMouseWheelMove() * ROW_H
	ui.scroll = clamp(ui.scroll, 0, max_scroll(app, list))

	rl.DrawRectangleRec(list, FIELD)
	rl.BeginScissorMode(i32(list.x), i32(list.y), i32(list.width), i32(list.height))
	for item, i in presets {
		row := rl.Rectangle{list.x, list.y + f32(i * ROW_H) - ui.scroll, list.width, ROW_H}
		if row.y + row.height < list.y || row.y > list.y + list.height do continue
		hovered := in_list && rl.CheckCollisionPointRec(mouse, row)

		if i == app.selected {
			rl.DrawRectangleRec(row, ROW_SELECTED)
			rl.DrawRectangleRec({row.x, row.y, 3, row.height}, MUTED)
		} else if hovered {
			rl.DrawRectangleRec(row, ROW_HOVER)
		}
		item_w := row.width - 14 - 36 - (item == active ? tag_width(fonts) : 8)
		text(fonts.body, fit(fonts.body, item, item_w), {row.x + 14, row.y + (ROW_H - f32(fonts.body.baseSize)) / 2}, TEXT)
		// Same right edge as the tag in the select, so the two line up.
		if item == active do active_tag(fonts.small, row.x + row.width - 36, row.y, ROW_H)

		if hovered && rl.IsMouseButtonReleased(.LEFT) {
			// Only selects: Edit, Duplicate and Delete act on the selection without playing it first.
			// Activate (or Enter) plays it; the Most used chips and the tray are the one-click paths.
			append(out, Select{i})
			ui.open = false
		}
	}
	rl.EndScissorMode()

	// Scrollbar thumb, only when some options are out of view.
	content_h := f32(len(presets) * ROW_H)
	if content_h > list.height {
		thumb_h := max(list.height * list.height / content_h, 24)
		thumb_y := list.y + (list.height - thumb_h) * ui.scroll / (content_h - list.height)
		rl.DrawRectangleRounded({list.x + list.width - 7, thumb_y + 3, 4, thumb_h - 6}, 1, 4, MUTED)
	}
	rl.DrawRectangleLinesEx(list, 1, LINE)
}

// Last action result, or the keyboard hint. `reserve` leaves room on the right for a button.
// Whether a footer button of button_w fits beside a status of status_w (0: no status) in free_w.
footer_has_room :: proc(free_w, status_w, button_w: f32) -> bool {
	return status_w + 8 + button_w <= free_w
}

draw_footer :: proc(app: App, fonts: Fonts, reserve: f32 = 0, hide_status := false) {
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	rl.DrawLineV({PAD, h - FOOTER_H}, {w - PAD, h - FOOTER_H}, DIVIDER)
	hint: string
	switch app.screen {
	case .Main:     hint = tr(.Keys_Hint)
	case .Editor:   hint = tr(.Editor_Keys_Hint)
	case .Autoload: hint = tr(.Autoload_Keys_Hint)
	case .Recommended: hint = tr(.Recommended_Keys_Hint)
	}
	room := w - 2 * PAD - reserve
	if app.status != "" && !hide_status {
		// A result is news: bright, with a dot (green for done, red for a problem), not a muted hint.
		rl.DrawCircleV({PAD + 4, h - FOOTER_H + 16 + f32(fonts.small.baseSize) / 2}, 4, app.status_error ? ERROR : ACCENT)
		text(fonts.small, fit(fonts.small, app.status, room - 16), {PAD + 16, h - FOOTER_H + 16}, app.status_error ? ERROR : TEXT)
		return
	}
	// A hint cut mid-word helps nobody: when the window is too narrow, point to the full list in F1.
	if measure(fonts.small, hint) > room do hint = tr(.Keys_More)
	text(fonts.small, fit(fonts.small, hint, room), {PAD, h - FOOTER_H + 16}, MUTED)
}

// Keeps the selection visible in the open dropdown after the keyboard moves it.
@(private = "file")
scroll_into_view :: proc(app: App, ui: ^Ui) {
	view_h := dropdown_rect(app).height
	top := f32(app.selected * ROW_H)
	if top < ui.scroll do ui.scroll = top
	if top + ROW_H > ui.scroll + view_h do ui.scroll = top + ROW_H - view_h
}

@(private = "file")
select_rect :: proc() -> rl.Rectangle {
	return {PAD, LIST_Y, f32(rl.GetScreenWidth()) - 2 * PAD - PRIMARY_W - 8, SELECT_H}
}

// Where the open dropdown's options go: under the select, down to the footer.
@(private = "file")
dropdown_rect :: proc(app: App) -> rl.Rectangle {
	y := f32(LIST_Y + SELECT_H + 4)
	max_h := f32(rl.GetScreenHeight() - FOOTER_H - 8) - y
	return {PAD, y, select_rect().width, min(f32(len(app.presets[app.kind]) * ROW_H), max_h)}
}

@(private = "file")
max_scroll :: proc(app: App, list: rl.Rectangle) -> f32 {
	return max(f32(len(app.presets[app.kind]) * ROW_H) - list.height, 0)
}

// Room the "● Active" tag takes, including the gap before the name.
@(private = "file")
tag_width :: proc(fonts: Fonts) -> f32 {
	return measure(fonts.small, tr(.Active)) + 24
}

// The help: what each screen does and its keys, one paragraph per line of Help_Text; scrolls with the
// wheel when the window is short. F1 or Esc closes it.
@(private = "file")
draw_help :: proc(app: App, ui: ^Ui, fonts: Fonts) {
	h := f32(rl.GetScreenHeight())
	box_w := min(560, f32(rl.GetScreenWidth()) - 2 * PAD)
	inner := box_w - 48
	content_h: f32
	// The paragraph about the screen it was opened from comes first, so the help is about here.
	paras := strings.split_lines(tr(.Help_Text), context.temp_allocator)
	first := 0
	switch app.screen {
	case .Main:     first = 0
	case .Editor:   first = 1 if ui.settings_for < 0 else 2
	case .Autoload: first = 3
	case .Recommended: first = 4
	}
	if first < len(paras) do paras[0], paras[first] = paras[first], paras[0]
	for para in paras do content_h += text_wrapped(fonts.small, para, {}, inner, TEXT, draw = false) + 8
	title_h := f32(fonts.body.baseSize) + 14
	view_h := min(content_h, h - 2 * PAD - 24 - title_h - 20 - 36 - 24)
	box := dialog_box(title_h + view_h, box_w)
	x := box.x + 24
	text(fonts.body, tr(.Help_Title), {x, box.y + 24}, TEXT)
	area := rl.Rectangle{x, box.y + 24 + title_h, inner, view_h}
	if rl.CheckCollisionPointRec(rl.GetMousePosition(), area) do ui.help_scroll -= rl.GetMouseWheelMove() * 40
	ui.help_scroll = clamp(ui.help_scroll, 0, max(content_h - view_h, 0))
	rl.BeginScissorMode(i32(area.x), i32(area.y), i32(area.width + 8), i32(area.height))
	y := area.y - ui.help_scroll
	for para, i in paras do y += text_wrapped(fonts.small, para, {x, y}, inner, i == 0 ? TEXT : MUTED) + 8
	rl.EndScissorMode()
	if content_h > view_h {
		thumb_h := max(view_h * view_h / content_h, 24)
		thumb_y := area.y + (view_h - thumb_h) * ui.help_scroll / (content_h - view_h)
		rl.DrawRectangleRounded({area.x + area.width + 10, thumb_y, 4, thumb_h}, 1, 4, MUTED)
	}
	close_r := rl.Rectangle{box.x + box.width - 24 - 110, box.y + box.height - 24 - 36, 110, 36}
	if button(fonts.body, close_r, tr(.Done)) do ui.help_open = false
}
