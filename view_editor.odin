// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// The preset editor screen: rename a preset, reorder its effects and switch each one on or off.
// Like the main screen it only reads App and emits Actions.

import "core:fmt"
import "core:math"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

EDITOR_LIST_Y :: 204
EDIT_ROW_H    :: 44

@(private = "file")
editor_list_rect :: proc() -> rl.Rectangle {
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	bottom := h - FOOTER_H - 16 - 36 - 16 // above Cancel / Save
	return {PAD, EDITOR_LIST_Y, w - 2 * PAD, max(bottom - EDITOR_LIST_Y, EDIT_ROW_H)}
}

editor_keys :: proc(app: App, ui: ^Ui, out: ^Actions) {
	if ui.settings_for >= len(app.editor.effects) do ui.settings_for = -1 // its effect was removed
	if ui.settings_for >= 0 {
		settings_keys(app, ui, out)
		return
	}
	if ui.picker_open {
		if rl.IsKeyPressed(.ESCAPE) do ui.picker_open = false
		ids, labels := sorted_effects()
		if i := picker_keys(&ui.picker_focus, labels); i >= 0 {
			append(out, Add_Effect{ids[i]})
			ui.picker_open = false
		}
		return
	}
	if app.editor.conflict {
		// Focus starts on "Save as a copy", the choice that loses nothing; Esc goes back to editing.
		if rl.IsKeyPressed(.ESCAPE) do append(out, Cancel_Discard{})
		for rl.GetCharPressed() != 0 {}
		switch dialog_keys() {
		case .Cancel: append(out, Save_Copy{})
		case .Ok:     append(out, Reload_Editor{})
		case .None:
		}
		return
	}
	if app.editor.confirm_discard {
		if rl.IsKeyPressed(.ESCAPE) do append(out, Cancel_Discard{})
		for rl.GetCharPressed() != 0 {}
		switch dialog_keys() {
		case .Cancel: append(out, Cancel_Discard{})
		case .Ok:     append(out, Close_Editor{discard = true})
		case .None:
		}
		return
	}
	dialog_ok_focused = false
	if rl.IsKeyPressed(.ESCAPE) do append(out, Close_Editor{})
	ctrl := ctrl_down()
	// Ctrl+S, not Enter, saves: Enter in the name field shouldn't write the whole preset.
	if ctrl && rl.IsKeyPressed(.S) && editor_name_problem(app) == nil do append(out, Save_Editor{})
	if ctrl && rl.IsKeyPressed(.Z) do append(out, Undo_Editor{})
	if rl.IsKeyPressed(.INSERT) {
		ui.picker_open = true
		ui.picker_scroll, ui.picker_focus = 0, 0
		for rl.GetCharPressed() != 0 {}
		return
	}
	if ctrl && (rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER)) && can_listen(app) do append(out, Save_Editor{listen = true})
	effects := app.editor.effects[:]
	if len(effects) == 0 do ui.editor_in_list = false
	ui.effect_focus = clamp(ui.effect_focus, 0, max(len(effects) - 1, 0))
	key :: proc(k: rl.KeyboardKey) -> bool {return rl.IsKeyPressed(k) || rl.IsKeyPressedRepeat(k)}
	// Tab: name, effect list, Add effect, Undo, Cancel, Save, and round again (Shift+Tab goes back).
	// The stops as editor_button values; -1 is the name and 0 the list.
	STOPS :: [?]int{-1, 0, 1, 4, 2, 3}
	if rl.IsMouseButtonPressed(.LEFT) do ui.editor_button = 0
	if rl.IsKeyPressed(.TAB) {
		stops := STOPS
		here := ui.editor_button > 0 ? ui.editor_button : (ui.editor_in_list ? 0 : -1)
		at := 0
		for s, i in stops do if s == here do at = i
		back := rl.IsKeyDown(.LEFT_SHIFT) || rl.IsKeyDown(.RIGHT_SHIFT)
		for {
			at = (at + (back ? len(stops) - 1 : 1)) % len(stops)
			if stops[at] == 0 && len(effects) == 0 do continue
			if stops[at] == 4 && len(app.editor.history) == 0 do continue
			break
		}
		ui.editor_in_list = stops[at] == 0
		ui.editor_button = max(stops[at], 0)
	}
	if ui.editor_button > 0 {
		for rl.GetCharPressed() != 0 {}
		if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) || rl.IsKeyPressed(.SPACE) {
			switch ui.editor_button {
			case 1:
				ui.picker_open = true
				ui.picker_scroll, ui.picker_focus = 0, 0
			case 2: append(out, Close_Editor{})
			case 3: if editor_name_problem(app) == nil do append(out, Save_Editor{})
			case 4: append(out, Undo_Editor{})
			}
		}
		return
	}

	if !ui.editor_in_list {
		if ctrl {
			for rl.GetCharPressed() != 0 {}
			return
		}
		before := fmt.tprint(field_text(&ui.editor_name))
		field_input(&ui.editor_name)
		if field_text(&ui.editor_name) != before do append(out, Set_Editor_Name{field_text(&ui.editor_name)})
		if key(.DOWN) && len(effects) > 0 do ui.editor_in_list = true
		return
	}
	for rl.GetCharPressed() != 0 {}
	i := ui.effect_focus
	alt := rl.IsKeyDown(.LEFT_ALT) || rl.IsKeyDown(.RIGHT_ALT)
	switch {
	case key(.UP) && alt && i > 0:
		append(out, Move_Effect{i, -1})
		ui.effect_focus -= 1
	case key(.DOWN) && alt && i < len(effects) - 1:
		append(out, Move_Effect{i, +1})
		ui.effect_focus += 1
	case key(.UP) && !alt:
		if i == 0 do ui.editor_in_list = false // back up to the name
		else do ui.effect_focus -= 1
	case key(.DOWN) && !alt:
		ui.effect_focus = min(i + 1, len(effects) - 1)
	case rl.IsKeyPressed(.SPACE):
		append(out, Toggle_Effect{i})
	case rl.IsKeyPressed(.DELETE):
		append(out, Remove_Effect{i})
	case (rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER)) && len(effect_params(effects[i].id)) > 0:
		open_settings(ui, i, out)
	}
}

draw_editor :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	e := app.editor
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	input_blocked = e.confirm_discard || e.conflict || ui.picker_open || ui.settings_for >= 0

	text(fonts.title, tr(.Editor_Title), {PAD, PAD}, TEXT)
	kind := tr(KIND_MSG[e.kind])
	text(fonts.small, kind, {w - PAD - measure(fonts.small, kind), PAD + 7}, MUTED)

	text(fonts.small, tr(.Name_Label), {PAD, 84}, MUTED)
	name_r := rl.Rectangle{PAD, 104, w - 2 * PAD, 40}
	text_field(fonts.body, name_r, &ui.editor_name, tr(.Name_Placeholder), focused = !ui.editor_in_list && ui.editor_button == 0 && !input_blocked)
	if rl.IsMouseButtonPressed(.LEFT) && rl.CheckCollisionPointRec(mouse(), name_r) do ui.editor_in_list = false
	problem, has_problem := editor_name_problem(app).?
	if has_problem do text(fonts.small, fit(fonts.small, tr(problem), w - 2 * PAD), {PAD, 152}, ERROR)

	text(fonts.small, tr(.Effects_Order), {PAD, 180}, MUTED)
	draw_effect_list(app, ui, fonts, out)

	// Cancel / Save above the footer, Save on the right as in the dialogs.
	y := h - FOOTER_H - 16 - 36
	save_r := rl.Rectangle{w - PAD - 150, y, 150, 36}
	cancel_r := rl.Rectangle{save_r.x - 8 - 110, y, 110, 36}
	wide := w >= 700 // room for the keys on the buttons
	add_r := rl.Rectangle{PAD, y, measure(fonts.body, tr(.Add_Effect_Button)) + (wide ? 80 : 32), 36}
	if button(fonts.body, add_r, tr(.Add_Effect_Button), focused = ui.editor_button == 1, shortcut = wide ? "Ins" : "") {
		ui.picker_open = true
		ui.picker_scroll, ui.picker_focus = 0, 0
	}
	// Undo where a mouse user can see it, not only as Ctrl+Z.
	undo_r := rl.Rectangle{add_r.x + add_r.width + 8, y, measure(fonts.small, tr(.Undo_Button)) + (wide ? 76 : 28), 36}
	if button(fonts.small, undo_r, tr(.Undo_Button), enabled = len(e.history) > 0, shortcut = wide ? "Ctrl+Z" : "", focused = ui.editor_button == 4) do append(out, Undo_Editor{})
	if button(fonts.body, cancel_r, tr(.Cancel), focused = ui.editor_button == 2) do append(out, Close_Editor{})
	// Unsaved changes, and whether they are already playing (Apply and listen) and how to take them back.
	if editor_dirty(e) || e.listened {
		label, color := tr(.Unsaved), MUTED
		if e.listened do label, color = tr(.Listening_Short), ACCENT
		if listen_behind(e) do label, color = tr(.Listen_Pending_Short), MUTED // not green: what plays is behind
		room := cancel_r.x - 16 - (undo_r.x + undo_r.width + 24)
		label = fit(fonts.small, label, max(room, 0))
		lx := cancel_r.x - 16 - measure(fonts.small, label)
		rl.DrawCircleV({lx - 10, y + 18}, 3, color)
		text(fonts.small, label, {lx, y + (36 - f32(fonts.small.baseSize)) / 2}, color)
	}
	if button(fonts.body, save_r, tr(.Save), enabled = !has_problem, primary = true, focused = ui.editor_button == 3) do append(out, Save_Editor{})
	draw_footer(app, fonts, hide_status = ui.settings_for >= 0) // the dialog shows it, not twice

	input_blocked = false
	if ui.picker_open do draw_effect_picker(app, ui, fonts, out)
	if ui.settings_for >= 0 && ui.settings_for < len(e.effects) do draw_settings_dialog(app, ui, fonts, out)
	if e.conflict {
		// Save found the file changed on disk: keep this edit as a new preset, or reload and drop it.
		inner := min(460, w - 2 * PAD) - 48
		title := fit(fonts.body, fmt.tprintf(tr(.Conflict_Title), e.name), inner)
		body := fmt.tprintf(tr(.Changed_On_Disk), e.name)
		box := dialog_box(f32(fonts.body.baseSize) + 14 + text_wrapped(fonts.small, body, {}, inner, MUTED, draw = false))
		text(fonts.body, title, {box.x + 24, box.y + 24}, TEXT)
		text_wrapped(fonts.small, body, {box.x + 24, box.y + 24 + f32(fonts.body.baseSize) + 14}, inner, MUTED)
		reload, save_copy := dialog_buttons(box, fonts, tr(.Save_As_Copy), cancel_label = tr(.Reload_Discard), keyboard = true, safe_is_ok = true, cancel_danger = true)
		if reload do append(out, Reload_Editor{})
		if save_copy do append(out, Save_Copy{})
	}
	if e.confirm_discard {
		inner := min(460, w - 2 * PAD) - 48
		body := fmt.tprintf(tr(e.listened ? .Discard_Listened_Body : .Discard_Body), e.name)
		box := dialog_box(f32(fonts.body.baseSize) + 14 + text_wrapped(fonts.small, body, {}, inner, MUTED, draw = false))
		text(fonts.body, tr(.Discard_Title), {box.x + 24, box.y + 24}, TEXT)
		text_wrapped(fonts.small, body, {box.x + 24, box.y + 24 + f32(fonts.body.baseSize) + 14}, inner, MUTED)
		keep, discard := dialog_buttons(box, fonts, tr(.Discard), danger = true, cancel_label = tr(.Keep_Editing), keyboard = true)
		if keep do append(out, Cancel_Discard{})
		if discard do append(out, Close_Editor{discard = true})
	}
}

// One row per effect in processing order: position, name, move up/down, on/off. Scrolls with the wheel.
@(private = "file")
draw_effect_list :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	effects := app.editor.effects[:]
	list := editor_list_rect()
	if len(effects) == 0 {
		text_wrapped(fonts.body, tr(.Editor_No_Effects), {list.x, list.y + 8}, list.width, MUTED)
		return
	}
	content_h := f32(len(effects) * EDIT_ROW_H)
	if rl.CheckCollisionPointRec(mouse(), list) do ui.editor_scroll -= rl.GetMouseWheelMove() * EDIT_ROW_H
	if ui.editor_in_list {
		// Keep the keyboard's row in view.
		top := f32(ui.effect_focus * EDIT_ROW_H)
		if top < ui.editor_scroll do ui.editor_scroll = top
		if top + EDIT_ROW_H > ui.editor_scroll + list.height do ui.editor_scroll = top + EDIT_ROW_H - list.height
	}
	ui.editor_scroll = clamp(ui.editor_scroll, 0, max(content_h - list.height, 0))

	// Scrollbar thumb when some rows are out of view, so it's clear there's more.
	overflow := content_h > list.height
	if overflow {
		thumb_h := max(list.height * list.height / content_h, 24)
		thumb_y := list.y + (list.height - thumb_h) * ui.editor_scroll / (content_h - list.height)
		rl.DrawRectangleRounded({list.x + list.width - 4, thumb_y, 4, thumb_h}, 1, 4, MUTED)
	}
	rows_w := list.width - (overflow ? 14 : 0)

	rl.BeginScissorMode(i32(list.x), i32(list.y), i32(list.width), i32(list.height))
	defer rl.EndScissorMode()
	on_w := f32(TOGGLE_W) // the switch alone: its position says on or off, and the name dims when off
	for effect, i in effects {
		row := rl.Rectangle{list.x, list.y + f32(i * EDIT_ROW_H) - ui.editor_scroll, rows_w, EDIT_ROW_H - 4}
		if row.y + row.height < list.y || row.y > list.y + list.height do continue
		// Rows half out of view stay visible but don't take clicks outside the list.
		visible := row.y >= list.y - 1 && row.y + row.height <= list.y + list.height + 1
		saved := input_blocked
		if !visible do input_blocked = true
		defer input_blocked = saved

		focused := ui.editor_in_list && ui.editor_button == 0 && i == ui.effect_focus
		if rl.IsMouseButtonPressed(.LEFT) && rl.CheckCollisionPointRec(mouse(), row) do ui.editor_in_list, ui.effect_focus = true, i
		rl.DrawRectangleRounded(row, 8 / row.height, 6, focused ? ROW_SELECTED : FIELD)
		if focused do rl.DrawRectangleRec({row.x, row.y + 6, 3, row.height - 12}, TEXT)
		cy := row.y + (row.height - f32(fonts.body.baseSize)) / 2
		text(fonts.small, fmt.tprintf("%d", i + 1), {row.x + 14, row.y + (row.height - f32(fonts.small.baseSize)) / 2}, MUTED)

		label := effect_label(effect.id)
		if _, instance, _ := partition_instance(effect.key); instance != "" && instance != "0" do label = fmt.tprintf("%s %s", label, instance)
		right := row.x + row.width - 12
		toggle_r := rl.Rectangle{right - on_w, row.y + 8, on_w, row.height - 16}
		remove_r := rl.Rectangle{right - 30, row.y + 6, 30, row.height - 12}
		toggle_r.x = remove_r.x - 16 - on_w
		settings_w := max(90, measure(fonts.small, tr(.Settings_Button)) + 24)
		settings_r := rl.Rectangle{toggle_r.x - 16 - settings_w, row.y + 6, settings_w, row.height - 12}
		down_r := rl.Rectangle{settings_r.x - 12 - 34, row.y + 6, 34, row.height - 12}
		up_r := rl.Rectangle{down_r.x - 6 - 34, down_r.y, 34, down_r.height}
		name_w := up_r.x - 12 - (row.x + 44)
		text(fonts.body, fit(fonts.body, label, name_w), {row.x + 44, cy}, effect.enabled ? TEXT : MUTED)

		if arrow_button(up_r, true, i > 0) do append(out, Move_Effect{i, -1})
		if arrow_button(down_r, false, i < len(effects) - 1) do append(out, Move_Effect{i, +1})
		if toggle(fonts.small, toggle_r, "", effect.enabled) do append(out, Toggle_Effect{i})
		if cross_button(remove_r) do append(out, Remove_Effect{i})
		// No button at all for an effect with nothing to adjust here, rather than a disabled one.
		if len(effect_params(effect.id)) > 0 && button(fonts.small, settings_r, tr(.Settings_Button)) do open_settings(ui, i, out)
	}
}

// Opens effect i's settings; the model notes where the history stands, so Cancel can go back to it.
open_settings :: proc(ui: ^Ui, i: int, out: ^Actions) {
	ui.settings_for, ui.settings_button = i, EQ_CHART // the chart, on an equalizer; settings_keys falls back to the rows
	ui.settings_scroll = 0
	ui.eq_drag_band = -1
	ui.param_focus, ui.param_edit = 0, -1
	slider_drag = -1
	append(out, Mark_Settings{})
}

// Closes the settings dialog: keeping its changes, or (cancel) taking them all back.
@(private = "file")
close_settings :: proc(ui: ^Ui, out: ^Actions, cancel: bool) {
	if cancel do append(out, Cancel_Settings{})
	ui.settings_for, ui.settings_button = -1, 0
	slider_drag = -1
}

// "bass_enhancer#1" -> ("bass_enhancer", "1").
@(private = "file")
partition_instance :: proc(key: string) -> (id, instance: string, ok: bool) {
	for c, i in key do if c == '#' do return key[:i], key[i + 1:], true
	return key, "", false
}

// The settings dialog's keys: Up/Down pick a row, Left/Right adjust it (Shift: 10 times as much),
// Enter types an exact value, Esc closes.
@(private = "file")
settings_keys :: proc(app: App, ui: ^Ui, out: ^Actions) {
	effect := app.editor.effects[ui.settings_for]
	params := editor_params(app.editor, effect.key)
	if ui.param_edit >= 0 {
		field_input(&ui.param_field)
		if rl.IsKeyPressed(.ESCAPE) do ui.param_edit = -1
		if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) {
			listen := ctrl_down() && can_listen(app)
			commit_param_edit(app, ui, out)
			if listen do append(out, Save_Editor{listen = true})
		}
		return
	}
	for rl.GetCharPressed() != 0 {}
	// Esc cancels, as in every other dialog: the settings go back to how they were when it opened.
	if rl.IsKeyPressed(.ESCAPE) {
		close_settings(ui, out, cancel = true)
		return
	}
	// Tab: an equalizer's chart, the settings, then Defaults, Cancel, Done and Apply and listen.
	bands := eq_editable_bands(app.editor, effect)
	if ui.settings_button == EQ_CHART && bands == 0 do ui.settings_button = 0
	if rl.IsMouseButtonPressed(.LEFT) do ui.settings_button = 0
	if rl.IsKeyPressed(.TAB) {
		back := rl.IsKeyDown(.LEFT_SHIFT) || rl.IsKeyDown(.RIGHT_SHIFT)
		order := bands > 0 ? []int{EQ_CHART, 0, 1, 2, 3, 4} : []int{0, 1, 2, 3, 4}
		at := 0
		for b, i in order do if b == ui.settings_button do at = i
		ui.settings_button = order[(at + (back ? len(order) - 1 : 1)) % len(order)]
		if ui.settings_button == 0 && len(params) == 0 do ui.settings_button = back ? 4 : 1
	}
	// On the chart: Left/Right pick a band, Up/Down raise or lower it, as the bars stand.
	if ui.settings_button == EQ_CHART && !ctrl_down() {
		key :: proc(k: rl.KeyboardKey) -> bool {return rl.IsKeyPressed(k) || rl.IsKeyPressedRepeat(k)}
		first := len(params) - bands // band rows follow the effect's own settings
		ui.param_focus = clamp(ui.param_focus, first, first + bands - 1)
		if key(.RIGHT) do ui.param_focus = min(ui.param_focus + 1, first + bands - 1)
		if key(.LEFT) do ui.param_focus = max(ui.param_focus - 1, first)
		if key(.RIGHT) || key(.LEFT) do ui.scroll_to_focus = true // its row comes into view
		p := params[ui.param_focus]
		value := param_value(app.editor, effect.key, p)
		step := rl.IsKeyDown(.LEFT_SHIFT) || rl.IsKeyDown(.RIGHT_SHIFT) ? EQ_BIG_STEP : EQ_STEP
		if key(.UP) do append(out, Set_Param{effect.key, p.key, snap_param(p, value + step)})
		if key(.DOWN) do append(out, Set_Param{effect.key, p.key, snap_param(p, value - step)})
		if rl.IsKeyPressed(.BACKSPACE) do append(out, Set_Param{effect.key, p.key, p.default})
		if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) {
			ui.param_edit = ui.param_focus
			field_set(&ui.param_field, format_param(p, value))
		}
		return
	}
	if ui.settings_button > 0 && ui.settings_button != EQ_CHART && !ctrl_down() {
		if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) || rl.IsKeyPressed(.SPACE) {
			switch ui.settings_button {
			case 1: append(out, Reset_Effect{effect.key})
			case 2: close_settings(ui, out, cancel = true)
			case 3:
				close_settings(ui, out, cancel = false)
				append(out, Keep_Settings{})
			case 4: if can_listen(app) do append(out, Save_Editor{listen = true})
			}
		}
		return
	}
	if ctrl_down() {
		// Only what changed in this dialog: older steps could bring back an effect and shift the list.
		if rl.IsKeyPressed(.Z) && len(app.editor.history) > app.editor.settings_mark do append(out, Undo_Editor{})
		if rl.IsKeyPressed(.R) do append(out, Reset_Effect{effect.key})
		if (rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER)) && can_listen(app) do append(out, Save_Editor{listen = true})
		return
	}
	if len(params) == 0 do return
	key :: proc(k: rl.KeyboardKey) -> bool {return rl.IsKeyPressed(k) || rl.IsKeyPressedRepeat(k)}
	if key(.DOWN) do ui.param_focus = min(ui.param_focus + 1, len(params) - 1)
	if key(.UP) do ui.param_focus = max(ui.param_focus - 1, 0)
	ui.param_focus = clamp(ui.param_focus, 0, len(params) - 1)
	p := params[ui.param_focus]
	value := param_value(app.editor, effect.key, p)
	dir: f64 = key(.RIGHT) ? 1 : key(.LEFT) ? -1 : 0
	enter := rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER)
	// Backspace puts the focused setting back to its default, like a right-click on it.
	if rl.IsKeyPressed(.BACKSPACE) {
		append(out, Set_Param{effect.key, p.key, p.default})
		return
	}
	if p.type == .Bool {
		if dir != 0 do append(out, Set_Param{effect.key, p.key, dir > 0 ? 1 : 0})
		if rl.IsKeyPressed(.SPACE) || enter do append(out, Set_Param{effect.key, p.key, value != 0 ? 0 : 1})
		return
	}
	if dir != 0 {
		step := key_step(p)
		if rl.IsKeyDown(.LEFT_SHIFT) || rl.IsKeyDown(.RIGHT_SHIFT) do step *= 10
		append(out, Set_Param{effect.key, p.key, snap_param(p, value + dir * step)})
	}
	if enter {
		ui.param_edit = ui.param_focus
		field_set(&ui.param_field, format_param(p, value))
	}
}

// A typed value: "6.5", "6,5" (decimal comma) or "-12"; surrounding spaces and a unit are ignored.
parse_param_input :: proc(s: string) -> (f64, bool) {
	t := strings.trim_space(s)
	end := 0
	for c, i in t {
		if (c >= '0' && c <= '9') || c == '.' || c == ',' || (i == 0 && (c == '-' || c == '+')) do end = i + 1
		else do break
	}
	num, _ := strings.replace_all(t[:end], ",", ".", context.temp_allocator)
	return strconv.parse_f64(num)
}

// How far one Left/Right press moves a setting: about 1/100 of its range, on the slider's grid.
// About a hundredth of the range, rounded to 1, 2 or 5 times a power of ten (0.5 dB, not 0.72).
key_step :: proc(p: Effect_Param) -> f64 {
	if p.type != .Float do return max(math.round((p.max - p.min) / 100), 1)
	raw := (p.max - p.min) / 100
	power := math.pow(10, math.floor(math.log10(raw)))
	best := power
	for m in ([]f64{2, 5, 10}) do if math.abs(math.log10(raw / (m * power))) < math.abs(math.log10(raw / best)) do best = m * power
	return max(best, param_step(p))
}

// One effect's settings: a slider per number, a switch per yes/no setting, as in EasyEffects.
// Changes are kept in the editor; "Apply and listen" saves and loads the preset without leaving.
@(private = "file")
draw_settings_dialog :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	SLIDER_ROW_H :: 54
	BOOL_ROW_H :: 38
	effect := app.editor.effects[ui.settings_for]
	params := editor_params(app.editor, effect.key)
	h := f32(rl.GetScreenHeight())
	title_h := f32(fonts.body.baseSize) + 8
	box_w := min(540, f32(rl.GetScreenWidth()) - 2 * PAD)
	about := effect_description(effect.id)
	// Bands, modes and files aren't shown here: say they are kept, or the dialog looks incomplete.
	is_eq := effect.id == "equalizer"
	bands := eq_editable_bands(app.editor, effect) // rows before the effect's own settings
	hidden := tr(.Hidden_Settings)
	if is_eq do hidden = tr(bands > 0 ? .Hidden_Eq_Settings : .Eq_Split_Note)
	for id in EFFECTS_WITH_HIDDEN do if id == effect.id do about = fmt.tprintf("%s %s", about, hidden)
	// Split channels switched here: the bands keep the file's linking until it is saved and reopened.
	if is_eq {
		split, _ := param_info("equalizer", "split-channels")
		if (param_value(app.editor, effect.key, split) != 0) != (bands == 0) do about = fmt.tprintf("%s %s", about, tr(.Eq_Split_Pending))
	}
	// A taller chart when the window has room: it is the equalizer's main control.
	curve_h: f32 = h >= 600 ? 110 : 72
	chart_h: f32 = is_eq ? curve_h + f32(fonts.small.baseSize) + 12 : 0
	hint_h := text_wrapped(fonts.small, about, {}, box_w - 48, MUTED, draw = false) + 10
	keys_h := f32(fonts.small.baseSize) * 1.4 + 10
	content_h: f32
	// A band is a compact row (name and value): the chart above is its slider.
	row_height :: proc(p: Effect_Param) -> f32 {
		if _, is_band := eq_band(p.effect, p.key); is_band do return 34
		return p.type == .Bool ? BOOL_ROW_H : SLIDER_ROW_H
	}
	for p in params do content_h += row_height(p)
	list_h := clamp(h - 2 * PAD - 24 - title_h - hint_h - chart_h - keys_h - 20 - 36 - 24, 60, min(content_h, 420))
	box := dialog_box(title_h + hint_h + chart_h + list_h + keys_h, box_w)
	x := box.x + 24
	text(fonts.body, fit(fonts.body, fmt.tprintf(tr(.Settings_Title), effect_label(effect.id)), box.width - 48), {x, box.y + 24}, TEXT)
	text_wrapped(fonts.small, about, {x, box.y + 24 + title_h}, box.width - 48, MUTED)
	if is_eq {
		chart := rl.Rectangle{x, box.y + 24 + title_h + hint_h, box.width - 48, curve_h}
		if n, ok := draw_eq_curve(app, ui, fonts, chart, effect.key, bands > 0, out); ok {
			if ui.param_edit != n do commit_param_edit(app, ui, out)
			ui.param_focus = len(params) - bands + n // the band's row follows the chart
			ui.settings_button = EQ_CHART
			ui.scroll_to_focus = true
		}
	}

	list := rl.Rectangle{x, box.y + 24 + title_h + hint_h + chart_h, box.width - 48, list_h}
	if rl.CheckCollisionPointRec(rl.GetMousePosition(), list) do ui.settings_scroll -= rl.GetMouseWheelMove() * SLIDER_ROW_H
	// Keep the keyboard's row in view.
	focus_y: f32
	for p, i in params {
		if i == ui.param_focus do break
		focus_y += row_height(p)
	}
	if len(params) > 0 && (ui.scroll_to_focus || rl.IsKeyPressed(.UP) || rl.IsKeyPressed(.DOWN) || rl.IsKeyPressedRepeat(.UP) || rl.IsKeyPressedRepeat(.DOWN)) {
		ui.scroll_to_focus = false
		focus_h := row_height(params[min(ui.param_focus, len(params) - 1)])
		if focus_y < ui.settings_scroll do ui.settings_scroll = focus_y
		if focus_y + focus_h > ui.settings_scroll + list_h do ui.settings_scroll = focus_y + focus_h - list_h
	}
	ui.settings_scroll = clamp(ui.settings_scroll, 0, max(content_h - list_h, 0))
	overflow := content_h > list_h
	row_w := list.width - (overflow ? 16 : 0)

	edit_r: Maybe(rl.Rectangle) // drawn after the rows: text_field sets its own scissor
	rl.BeginScissorMode(i32(list.x - 10), i32(list.y), i32(list.width + 20), i32(list.height))
	y := list.y - ui.settings_scroll
	for p, i in params {
		row_h := row_height(p)
		defer y += row_h
		if y + row_h < list.y || y > list.y + list.height do continue
		// Only rows fully in view take the mouse.
		saved := input_blocked
		if y < list.y - 1 || y + row_h > list.y + list.height + 1 do input_blocked = true
		defer input_blocked = saved
		row := rl.Rectangle{x - 10, y, row_w + 20, row_h}
		if rl.IsMouseButtonPressed(.LEFT) && rl.CheckCollisionPointRec(mouse(), row) && ui.param_edit != i {
			commit_param_edit(app, ui, out)
			ui.param_focus = i
		}
		// Right-click puts one setting back to EasyEffects' default.
		if rl.IsMouseButtonReleased(.RIGHT) && rl.CheckCollisionPointRec(mouse(), row) do append(out, Set_Param{effect.key, p.key, p.default})
		// The keyboard's row: the neutral selection of the preset list, so green stays "loaded".
		if i == ui.param_focus && ui.settings_button == 0 {
			rl.DrawRectangleRec(row, ROW_SELECTED)
			rl.DrawRectangleRec({row.x, row.y, 3, row.height}, TEXT)
		}

		value := param_value(app.editor, effect.key, p)
		label := fit(fonts.small, setting_label(app.editor, effect.key, p), row_w - 130)
		if p.type == .Bool {
			text(fonts.small, label, {x, y + (row_h - f32(fonts.small.baseSize)) / 2}, TEXT)
			on_w := TOGGLE_W + 10 + max(measure(fonts.small, tr(.On)), measure(fonts.small, tr(.Off)))
			r := rl.Rectangle{x + row_w - on_w, y + 6, on_w, row_h - 12}
			if toggle(fonts.small, r, tr(value != 0 ? .On : .Off), value != 0) do append(out, Set_Param{effect.key, p.key, value != 0 ? 0 : 1})
			continue
		}
		text(fonts.small, label, {x, y + 8}, TEXT)
		// The value, with its unit, is a small field: click (or Enter) to type an exact number.
		shown := format_param(p, value)
		if p.unit != "" do shown = fmt.tprintf("%s %s", shown, p.unit)
		box_w := max(measure(fonts.small, shown) + 20, 72)
		vr := rl.Rectangle{x + row_w - box_w, y + 3, box_w, 24}
		if ui.param_edit == i {
			if vr.y >= list.y && vr.y + vr.height <= list.y + list.height do edit_r = vr
		} else {
			hover := rl.CheckCollisionPointRec(mouse(), vr)
			rl.DrawRectangleRounded(vr, 8 / vr.height, 6, hover ? ROW_HOVER : FIELD)
			rl.DrawRectangleRoundedLinesEx(vr, 8 / vr.height, 6, 1, hover ? MUTED : DIVIDER)
			text(fonts.small, shown, {vr.x + vr.width - 10 - measure(fonts.small, shown), vr.y + (vr.height - f32(fonts.small.baseSize)) / 2}, TEXT)
			if hover && rl.IsMouseButtonReleased(.LEFT) {
				ui.param_focus, ui.param_edit = i, i
				field_set(&ui.param_field, format_param(p, value))
			}
		}
		if _, is_band := eq_band(p.effect, p.key); is_band do continue // the chart is its slider
		// A tick under the track marks EasyEffects' default, so the way back is visible.
		track := rl.Rectangle{x + 8, y + 36, row_w - 16, 12}
		dx := track.x + track.width * f32(clamp((p.default - p.min) / (p.max - p.min), 0, 1))
		rl.DrawRectangleRec({dx - 1.5, track.y + 9, 3, 8}, MUTED)
		if v, changed := slider(i, track, value, p.min, p.max); changed {
			append(out, Set_Param{effect.key, p.key, snap_param(p, v)})
		}
	}
	rl.EndScissorMode()
	if r, ok := edit_r.?; ok do text_field(fonts.small, r, &ui.param_field, "")
	if overflow {
		thumb_h := max(list_h * list_h / content_h, 24)
		thumb_y := list.y + (list_h - thumb_h) * ui.settings_scroll / (content_h - list_h)
		rl.DrawRectangleRounded({list.x + list.width - 4, thumb_y, 4, thumb_h}, 1, 4, MUTED)
	}
	// The bottom line says what matters most right now: an error, that the changes are playing, that
	// listening needs EasyEffects, or else the keys.
	hint := tr(ui.settings_button == EQ_CHART ? .Eq_Keys_Hint : .Settings_Keys_Hint)
	note, note_color := hint, MUTED
	switch {
	case app.status != "":       note, note_color = app.status, app.status_error ? ERROR : TEXT
	case listen_behind(app.editor):
		note = tr(app.running ? .Listen_Pending : .Listen_Needs_Engine) // honest: the last change isn't playing yet
	case app.editor.listened:    note, note_color = tr(.Listening_Note), ACCENT
	case !app.running:                         note = tr(.Listen_Needs_Engine)
	}
	if note == hint && measure(fonts.small, note) > box.width - 48 do note = tr(.Keys_More)
	text(fonts.small, fit(fonts.small, note, box.width - 48), {x, list.y + list_h + 10}, note_color)

	// Defaults on the left (resets this effect); Cancel, Done, then Apply and listen (the action that
	// makes the change live, so the green one) on the right.
	by := box.y + box.height - 24 - 36
	defaults_w := measure(fonts.small, tr(.Defaults)) + 28
	if button(fonts.small, {x, by, defaults_w, 36}, tr(.Defaults), focused = ui.settings_button == 1) {
		commit_param_edit(app, ui, out)
		append(out, Reset_Effect{effect.key})
	}
	listen_w := measure(fonts.body, tr(.Apply_Listen)) + 32
	listen_r := rl.Rectangle{box.x + box.width - 24 - listen_w, by, listen_w, 36}
	if button(fonts.body, listen_r, tr(.Apply_Listen), enabled = can_listen(app), primary = true, focused = ui.settings_button == 4) {
		commit_param_edit(app, ui, out)
		append(out, Save_Editor{listen = true})
	}
	close_w := max(84, measure(fonts.body, tr(.Settings_Done)) + 28)
	close_r := rl.Rectangle{listen_r.x - 8 - close_w, by, close_w, 36}
	if button(fonts.body, close_r, tr(.Settings_Done), focused = ui.settings_button == 3) {
		commit_param_edit(app, ui, out)
		close_settings(ui, out, cancel = false)
		append(out, Keep_Settings{})
	}
	cancel_w := max(84, measure(fonts.body, tr(.Cancel)) + 28)
	if button(fonts.body, {close_r.x - 8 - cancel_w, by, cancel_w, 36}, tr(.Cancel), focused = ui.settings_button == 2) {
		ui.param_edit = -1 // a half-typed value goes too
		close_settings(ui, out, cancel = true)
	}
}

@(private = "file")
can_listen :: proc(app: App) -> bool {
	return app.running && app.job == nil && editor_name_problem(app) == nil
}

// Takes a value being typed in the settings dialog, if any, before anything else happens: a click
// on a button or another row must not throw it away.
// A setting's name; an equalizer band is named by its number and frequency ("Band 4 · 1.1 kHz").
setting_label :: proc(e: Editor, effect_key: string, p: Effect_Param) -> string {
	n, is_band := eq_band(p.effect, p.key)
	if !is_band do return param_label(p.key)
	return fmt.tprintf(tr(.Band_Label), n + 1, format_frequency(eq_band_frequency(e, effect_key, n)))
}

format_frequency :: proc(hz: f64) -> string {
	if hz >= 1000 do return localize_decimal(fmt.tprintf("%.1f kHz", hz / 1000))
	return fmt.tprintf("%.0f Hz", hz)
}

// Spanish writes a decimal comma ("6,5"); parse_param_input takes either back.
localize_decimal :: proc(s: string) -> string {
	if language != .Spanish do return s
	out, _ := strings.replace_all(s, ".", ",", context.temp_allocator)
	return out
}

// Settings_button's value for the equalizer chart, and its keyboard steps in dB.
EQ_CHART :: 5
EQ_STEP :: 0.5
EQ_BIG_STEP :: 3

// The equalizer bands the dialog edits: 0 for other effects and with split channels.
eq_editable_bands :: proc(e: Editor, effect: Effect) -> int {
	if effect.id != "equalizer" || !eq_bands_editable(e, effect.key) do return 0
	return eq_band_count(e, effect.key)
}

// The equalizer's bands as bars around 0 dB, low to high, with a dB scale. A click picks a band; a
// vertical drag then moves its gain from where it was, so a click never changes a value and a band
// past the view isn't pulled into it. The drag stays on the band it started on. Returns the band
// picked or being dragged. Neutral colours, as the rows: green would read as "playing".
@(private = "file")
draw_eq_curve :: proc(app: App, ui: ^Ui, fonts: Fonts, r: rl.Rectangle, effect_key: string, editable: bool, out: ^Actions) -> (picked: int, ok: bool) {
	VIEW_DB :: 12 // the bars show ±12 dB, where real presets live; rows and typing reach ±36
	count := eq_band_count(app.editor, effect_key)
	bands := eq_band_params(count)
	focused_chart := ui.settings_button == EQ_CHART
	if focused_chart do focus_ring(r)
	rl.DrawRectangleRounded(r, 6 / r.height, 6, BG)
	rl.DrawRectangleRoundedLinesEx(r, 6 / r.height, 6, 1, DIVIDER)
	scale_w := measure(fonts.small, "-12") + 12
	area := rl.Rectangle{r.x + scale_w, r.y + 6, r.width - scale_w - 6, r.height - 12}
	mid := area.y + area.height / 2
	half := area.height / 2
	for db in ([]f32{VIEW_DB, 0, -VIEW_DB}) {
		ly := mid - half * db / VIEW_DB
		rl.DrawLineV({area.x, ly}, {area.x + area.width, ly}, db == 0 ? LINE : DIVIDER)
		label := db == 0 ? "0" : fmt.tprintf("%+.0f", db)
		text(fonts.small, label, {r.x + scale_w - 6 - measure(fonts.small, label), clamp(ly - f32(fonts.small.baseSize) / 2, r.y + 1, r.y + r.height - f32(fonts.small.baseSize) - 1)}, MUTED)
	}
	col := area.width / f32(count)
	band_at :: proc(x, left, col: f32, count: int) -> int {return clamp(int((x - left) / col), 0, count - 1)}

	// The band the readout describes: the one dragged, else under the pointer, else the keyboard's.
	m := mouse()
	shown := -1
	hovered := rl.CheckCollisionPointRec(m, r)
	if hovered do shown = band_at(m.x, area.x, col, count)
	first := len(editor_params(app.editor, effect_key)) - count // band rows follow the effect's own settings
	if editable && ui.param_focus >= first && !hovered do shown = clamp(ui.param_focus - first, 0, count - 1)
	if ui.eq_drag_band >= 0 do shown = ui.eq_drag_band

	for p, n in bands {
		gain := param_value(app.editor, effect_key, p)
		bx := area.x + f32(n) * col
		bh := half * f32(clamp(gain, -VIEW_DB, VIEW_DB) / VIEW_DB)
		bar := rl.Rectangle{bx + col * 0.2, bh >= 0 ? mid - bh : mid, max(col * 0.6, 2), max(abs(bh), 2)}
		color := n == shown ? TEXT : MUTED
		if !editable do color = LINE // read-only: dimmer, so it doesn't look like it takes a drag
		rl.DrawRectangleRec(bar, color)
		if abs(gain) > VIEW_DB {
			// A small arrow at the edge: this band goes further than the view.
			cx, tip := bar.x + bar.width / 2, gain > 0 ? area.y - 4 : area.y + area.height + 4
			base := gain > 0 ? area.y + 2 : area.y + area.height - 2
			if gain > 0 do rl.DrawTriangle({cx, tip}, {cx - 4, base}, {cx + 4, base}, CLIP_COLOR)
			else do rl.DrawTriangle({cx, tip}, {cx + 4, base}, {cx - 4, base}, CLIP_COLOR)
		}
	}

	// Under the chart: the lowest and highest frequency, and in the middle the band being looked at
	// ("Band 3 · 125 Hz · +9.0 dB"), or the middle frequency.
	ly := r.y + r.height + 4
	low := format_frequency(eq_band_frequency(app.editor, effect_key, 0))
	high := format_frequency(eq_band_frequency(app.editor, effect_key, count - 1))
	text(fonts.small, low, {area.x, ly}, MUTED)
	text(fonts.small, high, {area.x + area.width - measure(fonts.small, high), ly}, MUTED)
	middle, middle_color := format_frequency(eq_band_frequency(app.editor, effect_key, count / 2)), MUTED
	if shown >= 0 {
		middle = fmt.tprintf("%s · %s dB", setting_label(app.editor, effect_key, bands[shown]), localize_decimal(fmt.tprintf("%+.1f", param_value(app.editor, effect_key, bands[shown]))))
		middle_color = TEXT
	}
	text(fonts.small, middle, {area.x + (area.width - measure(fonts.small, middle)) / 2, ly}, middle_color)

	if !editable {
		lock := tr(.Read_Only)
		text(fonts.small, lock, {r.x + r.width - 8 - measure(fonts.small, lock), r.y + 4}, MUTED)
		if rl.IsMouseButtonPressed(.LEFT) && rl.CheckCollisionPointRec(m, r) do append(out, Show_Note{tr(.Eq_Split_Note), false})
		return
	}
	if rl.IsMouseButtonPressed(.LEFT) && rl.CheckCollisionPointRec(m, r) {
		n := band_at(m.x, area.x, col, count)
		ui.eq_drag_band, ui.eq_drag_y, ui.eq_drag_moved = n, m.y, false
		ui.eq_drag_gain = param_value(app.editor, effect_key, bands[n])
		return n, true
	}
	if ui.eq_drag_band < 0 do return
	if !rl.IsMouseButtonDown(.LEFT) {
		ui.eq_drag_band = -1
		return
	}
	dy := ui.eq_drag_y - m.y
	if abs(dy) >= 3 do ui.eq_drag_moved = true // a click that wobbles a pixel isn't a drag
	if ui.eq_drag_moved {
		p := bands[ui.eq_drag_band]
		gain := clamp(ui.eq_drag_gain + f64(dy / (half / VIEW_DB)), EQ_GAIN_MIN, EQ_GAIN_MAX)
		append(out, Set_Param{effect_key, p.key, snap_param(p, gain)})
	}
	return ui.eq_drag_band, true
}
@(private = "file")
commit_param_edit :: proc(app: App, ui: ^Ui, out: ^Actions) {
	if ui.param_edit < 0 || ui.settings_for < 0 do return
	effect := app.editor.effects[ui.settings_for]
	params := editor_params(app.editor, effect.key)
	if ui.param_edit < len(params) {
		p := params[ui.param_edit]
		v, ok := parse_param_input(field_text(&ui.param_field))
		switch {
		case !ok:
			append(out, Show_Note{tr(.Value_Invalid), true})
		case v < p.min || v > p.max:
			// Kept within the range, and said so: a silent clamp would look like the typing was ignored.
			limit := p.min if v < p.min else p.max
			shown := format_param(p, limit)
			if p.unit != "" do shown = fmt.tprintf("%s %s", shown, p.unit)
			append(out, Set_Param{effect.key, p.key, limit})
			append(out, Show_Note{fmt.tprintf(tr(.Value_Clamped), shown, setting_label(app.editor, effect.key, p)), false})
		case:
			append(out, Set_Param{effect.key, p.key, math.round(v * 1000) / 1000}) // what format_param can show
		}
	}
	ui.param_edit = -1
}

// Rounds a dragged value to a step that suits the range: whole numbers for Int, about 1/1000 of the
// range otherwise, so values stay readable ("6.5", not "6.4983").
@(private = "file")
snap_param :: proc(p: Effect_Param, v: f64) -> f64 {
	if p.type != .Float do return math.round(v)
	step := param_step(p)
	return math.round(v / step) * step
}

param_step :: proc(p: Effect_Param) -> f64 {
	return math.pow(10, math.floor(math.log10(p.max - p.min)) - 2)
}

// The slider's grid sets the fewest decimals shown; a typed value with more (6.5 on a whole-number grid)
// shows them too, up to 3, so what is shown is what gets saved.
format_param :: proc(p: Effect_Param, v: f64) -> string {
	if p.type != .Float do return fmt.tprintf("%d", int(math.round(v)))
	decimals := clamp(-int(math.log10(param_step(p))), 0, 3)
	for decimals < 3 && math.abs(v * math.pow(10, f64(decimals)) - math.round(v * math.pow(10, f64(decimals)))) > 1e-6 do decimals += 1
	return localize_decimal(fmt.tprintf("%.*f", decimals, v))
}

// Every effect EasyEffects can load, sorted by the name shown, with those names (temp allocated).
@(private = "file")
sorted_effects :: proc() -> (ids, labels: []string) {
	ids = make([]string, len(EFFECT_IDS), context.temp_allocator)
	copy(ids, EFFECT_IDS[:])
	for i in 1 ..< len(ids) {
		for j := i; j > 0 && effect_label(ids[j]) < effect_label(ids[j - 1]); j -= 1 do ids[j], ids[j - 1] = ids[j - 1], ids[j]
	}
	labels = make([]string, len(ids), context.temp_allocator)
	for id, i in ids do labels[i] = effect_label(id)
	return
}

// The editor's "Add effect" list.
@(private = "file")
draw_effect_picker :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	ids, labels := sorted_effects()
	tags := make([]string, len(ids), context.temp_allocator)
	details := make([]string, len(ids), context.temp_allocator)
	for id, i in ids {
		details[i] = effect_description(id)
		for e in app.editor.effects do if e.id == id do tags[i] = tr(.In_Preset_Tag)
	}
	picked, cancel := list_picker(&ui.picker_scroll, ui.picker_focus, fonts, tr(.Add_Effect_Title), labels, tags = tags, details = details)
	if picked >= 0 {
		append(out, Add_Effect{ids[picked]})
		ui.picker_open = false
	}
	if cancel do ui.picker_open = false
}

// A small button with an x, drawn with lines.
@(private = "file")
cross_button :: proc(r: rl.Rectangle) -> bool {
	clicked := button({}, r, "")
	cx, cy := r.x + r.width / 2, r.y + r.height / 2
	rl.DrawLineEx({cx - 5, cy - 5}, {cx + 5, cy + 5}, 2, MUTED)
	rl.DrawLineEx({cx - 5, cy + 5}, {cx + 5, cy - 5}, 2, MUTED)
	return clicked
}

// A small button with a triangle, since the fonts have no arrow glyphs.
@(private = "file")
arrow_button :: proc(r: rl.Rectangle, up: bool, enabled: bool) -> bool {
	clicked := button({}, r, "", enabled = enabled)
	cx, cy := r.x + r.width / 2, r.y + r.height / 2
	color := enabled ? TEXT : LINE
	if up do rl.DrawTriangle({cx, cy - 4}, {cx - 6, cy + 3}, {cx + 6, cy + 3}, color)
	else do rl.DrawTriangle({cx - 6, cy - 3}, {cx, cy + 4}, {cx + 6, cy - 3}, color)
	return clicked
}
