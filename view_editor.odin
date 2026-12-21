package main

// The preset editor screen: rename a preset, reorder its effects and switch each one on or off.
// Like the main screen it only reads App and emits Actions.

import "core:fmt"
import "core:math"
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
		if rl.IsKeyPressed(.ESCAPE) || rl.IsKeyPressed(.ENTER) do ui.settings_for = -1
		for rl.GetCharPressed() != 0 {}
		return
	}
	if ui.picker_open {
		if rl.IsKeyPressed(.ESCAPE) do ui.picker_open = false
		for rl.GetCharPressed() != 0 {}
		return
	}
	if app.editor.confirm_discard {
		if rl.IsKeyPressed(.ESCAPE) do append(out, Cancel_Discard{})
		for rl.GetCharPressed() != 0 {}
		return
	}
	if rl.IsKeyPressed(.ESCAPE) do append(out, Close_Editor{})
	before := fmt.tprint(field_text(&ui.editor_name))
	field_input(&ui.editor_name)
	if field_text(&ui.editor_name) != before do append(out, Set_Editor_Name{field_text(&ui.editor_name)})
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) do append(out, Save_Editor{})
}

draw_editor :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	e := app.editor
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	input_blocked = e.confirm_discard || ui.picker_open || ui.settings_for >= 0

	text(fonts.title, tr(.Editor_Title), {PAD, PAD}, TEXT)
	kind := tr(KIND_MSG[e.kind])
	text(fonts.small, kind, {w - PAD - measure(fonts.small, kind), PAD + 7}, MUTED)

	text(fonts.small, tr(.Name_Label), {PAD, 84}, MUTED)
	text_field(fonts.body, {PAD, 104, w - 2 * PAD, 40}, &ui.editor_name, tr(.Name_Placeholder))
	problem, has_problem := editor_name_problem(app).?
	if has_problem do text(fonts.small, fit(fonts.small, tr(problem), w - 2 * PAD), {PAD, 152}, ERROR)

	text(fonts.small, tr(.Effects_Order), {PAD, 180}, MUTED)
	draw_effect_list(app, ui, fonts, out)

	// Cancel / Save above the footer, Save on the right as in the dialogs.
	y := h - FOOTER_H - 16 - 36
	save_r := rl.Rectangle{w - PAD - 150, y, 150, 36}
	cancel_r := rl.Rectangle{save_r.x - 8 - 110, y, 110, 36}
	add_r := rl.Rectangle{PAD, y, max(150, measure(fonts.body, tr(.Add_Effect_Button)) + 40), 36}
	if button(fonts.body, add_r, tr(.Add_Effect_Button)) {
		ui.picker_open = true
		ui.picker_scroll = 0
	}
	if button(fonts.body, cancel_r, tr(.Cancel)) do append(out, Close_Editor{})
	if button(fonts.body, save_r, tr(.Save), enabled = !has_problem, primary = true) do append(out, Save_Editor{})
	draw_footer(app, fonts)

	input_blocked = false
	if ui.picker_open do draw_effect_picker(ui, fonts, out)
	if ui.settings_for >= 0 && ui.settings_for < len(e.effects) do draw_settings_dialog(app, ui, fonts, out)
	if e.confirm_discard {
		inner := min(460, w - 2 * PAD) - 48
		body := fmt.tprintf(tr(.Discard_Body), e.name)
		box := dialog_box(f32(fonts.body.baseSize) + 14 + text_wrapped(fonts.small, body, {}, inner, MUTED, draw = false))
		text(fonts.body, tr(.Discard_Title), {box.x + 24, box.y + 24}, TEXT)
		text_wrapped(fonts.small, body, {box.x + 24, box.y + 24 + f32(fonts.body.baseSize) + 14}, inner, MUTED)
		keep, discard := dialog_buttons(box, fonts, tr(.Discard), danger = true, cancel_label = tr(.Keep_Editing))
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
	on_w := TOGGLE_W + 10 + max(measure(fonts.small, tr(.On)), measure(fonts.small, tr(.Off)))
	for effect, i in effects {
		row := rl.Rectangle{list.x, list.y + f32(i * EDIT_ROW_H) - ui.editor_scroll, rows_w, EDIT_ROW_H - 4}
		if row.y + row.height < list.y || row.y > list.y + list.height do continue
		// Rows half out of view stay visible but don't take clicks outside the list.
		visible := row.y >= list.y - 1 && row.y + row.height <= list.y + list.height + 1
		saved := input_blocked
		if !visible do input_blocked = true
		defer input_blocked = saved

		rl.DrawRectangleRounded(row, 8 / row.height, 6, FIELD)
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
		if toggle(fonts.small, toggle_r, tr(effect.enabled ? .On : .Off), effect.enabled) do append(out, Toggle_Effect{i})
		if cross_button(remove_r) do append(out, Remove_Effect{i})
		has_settings := len(effect_params(effect.id)) > 0
		if button(fonts.small, settings_r, tr(.Settings_Button), enabled = has_settings) {
			ui.settings_for = i
			ui.settings_scroll = 0
			slider_drag = -1
		}
	}
}

// "bass_enhancer#1" -> ("bass_enhancer", "1").
@(private = "file")
partition_instance :: proc(key: string) -> (id, instance: string, ok: bool) {
	for c, i in key do if c == '#' do return key[:i], key[i + 1:], true
	return key, "", false
}

// One effect's settings: a slider per number, a switch per yes/no setting, as in EasyEffects.
// Changes are kept in the editor and written on Save.
@(private = "file")
draw_settings_dialog :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	SLIDER_ROW_H :: 54
	BOOL_ROW_H :: 38
	effect := app.editor.effects[ui.settings_for]
	params := effect_params(effect.id)
	h := f32(rl.GetScreenHeight())
	title_h := f32(fonts.body.baseSize) + 8
	hint_h := f32(fonts.small.baseSize) * 1.4 + 10
	content_h: f32
	for p in params do content_h += p.type == .Bool ? BOOL_ROW_H : SLIDER_ROW_H
	list_h := clamp(h - 2 * PAD - 24 - title_h - hint_h - 20 - 36 - 24, 60, min(content_h, 420))
	box := dialog_box(title_h + hint_h + list_h)
	x := box.x + 24
	text(fonts.body, fit(fonts.body, fmt.tprintf(tr(.Settings_Title), effect_label(effect.id)), box.width - 48), {x, box.y + 24}, TEXT)
	text(fonts.small, fit(fonts.small, tr(.Settings_Hint), box.width - 48), {x, box.y + 24 + title_h}, MUTED)

	list := rl.Rectangle{x, box.y + 24 + title_h + hint_h, box.width - 48, list_h}
	if rl.CheckCollisionPointRec(rl.GetMousePosition(), list) do ui.settings_scroll -= rl.GetMouseWheelMove() * SLIDER_ROW_H
	ui.settings_scroll = clamp(ui.settings_scroll, 0, max(content_h - list_h, 0))
	overflow := content_h > list_h
	row_w := list.width - (overflow ? 16 : 0)

	rl.BeginScissorMode(i32(list.x - 10), i32(list.y), i32(list.width + 20), i32(list.height))
	y := list.y - ui.settings_scroll
	for p, i in params {
		row_h := f32(p.type == .Bool ? BOOL_ROW_H : SLIDER_ROW_H)
		defer y += row_h
		if y + row_h < list.y || y > list.y + list.height do continue
		// Only rows fully in view take the mouse.
		saved := input_blocked
		if y < list.y - 1 || y + row_h > list.y + list.height + 1 do input_blocked = true
		defer input_blocked = saved

		value := param_value(app.editor, effect.key, p)
		label := fit(fonts.small, param_label(p.key), row_w - 110)
		if p.type == .Bool {
			text(fonts.small, label, {x, y + (row_h - f32(fonts.small.baseSize)) / 2}, TEXT)
			on_w := TOGGLE_W + 10 + max(measure(fonts.small, tr(.On)), measure(fonts.small, tr(.Off)))
			r := rl.Rectangle{x + row_w - on_w, y + 6, on_w, row_h - 12}
			if toggle(fonts.small, r, tr(value != 0 ? .On : .Off), value != 0) do append(out, Set_Param{effect.key, p.key, value != 0 ? 0 : 1})
			continue
		}
		shown := format_param(p, value)
		text(fonts.small, label, {x, y + 6}, TEXT)
		text(fonts.small, shown, {x + row_w - measure(fonts.small, shown), y + 6}, MUTED)
		if v, changed := slider(i, {x + 8, y + 32, row_w - 16, 12}, value, p.min, p.max); changed {
			append(out, Set_Param{effect.key, p.key, snap_param(p, v)})
		}
	}
	rl.EndScissorMode()
	if overflow {
		thumb_h := max(list_h * list_h / content_h, 24)
		thumb_y := list.y + (list_h - thumb_h) * ui.settings_scroll / (content_h - list_h)
		rl.DrawRectangleRounded({list.x + list.width - 4, thumb_y, 4, thumb_h}, 1, 4, MUTED)
	}

	// Defaults on the left (resets this effect), Done on the right.
	by := box.y + box.height - 24 - 36
	defaults_w := max(130, measure(fonts.body, tr(.Defaults)) + 40)
	if button(fonts.body, {x, by, defaults_w, 36}, tr(.Defaults)) {
		for p in params do append(out, Set_Param{effect.key, p.key, p.default})
	}
	if button(fonts.body, {box.x + box.width - 24 - 110, by, 110, 36}, tr(.Done), primary = true) {
		ui.settings_for = -1
		slider_drag = -1
	}
}

// Rounds a dragged value to a step that suits the range: whole numbers for Int, about 1/1000 of the
// range otherwise, so values stay readable ("6.5", not "6.4983").
@(private = "file")
snap_param :: proc(p: Effect_Param, v: f64) -> f64 {
	if p.type != .Float do return math.round(v)
	step := param_step(p)
	return math.round(v / step) * step
}

@(private = "file")
param_step :: proc(p: Effect_Param) -> f64 {
	return math.pow(10, math.floor(math.log10(p.max - p.min)) - 2)
}

@(private = "file")
format_param :: proc(p: Effect_Param, v: f64) -> string {
	if p.type != .Float do return fmt.tprintf("%d", int(math.round(v)))
	decimals := clamp(-int(math.log10(param_step(p))), 0, 3)
	return fmt.tprintf("%.*f", decimals, v)
}

// The editor's "Add effect" list: every effect EasyEffects can load, by display name. A click adds it.
@(private = "file")
draw_effect_picker :: proc(ui: ^Ui, fonts: Fonts, out: ^Actions) {
	PICK_ROW_H :: 34
	h := f32(rl.GetScreenHeight())
	title_h := f32(fonts.body.baseSize) + 14
	list_h := clamp(h - 2 * PAD - 24 - title_h - 20 - 36 - 24, PICK_ROW_H * 2, PICK_ROW_H * 8)
	box := dialog_box(title_h + list_h)
	text(fonts.body, tr(.Add_Effect_Title), {box.x + 24, box.y + 24}, TEXT)

	// Sorted by the name shown, which depends on the language.
	ids := make([]string, len(EFFECT_IDS), context.temp_allocator)
	copy(ids, EFFECT_IDS[:])
	for i in 1 ..< len(ids) {
		for j := i; j > 0 && effect_label(ids[j]) < effect_label(ids[j - 1]); j -= 1 do ids[j], ids[j - 1] = ids[j - 1], ids[j]
	}

	list := rl.Rectangle{box.x + 24, box.y + 24 + title_h, box.width - 48, list_h}
	content_h := f32(len(ids) * PICK_ROW_H)
	m := rl.GetMousePosition()
	in_list := rl.CheckCollisionPointRec(m, list)
	if in_list do ui.picker_scroll -= rl.GetMouseWheelMove() * PICK_ROW_H
	ui.picker_scroll = clamp(ui.picker_scroll, 0, max(content_h - list_h, 0))

	rl.DrawRectangleRec(list, BG)
	rl.BeginScissorMode(i32(list.x), i32(list.y), i32(list.width), i32(list.height))
	for id, i in ids {
		row := rl.Rectangle{list.x, list.y + f32(i * PICK_ROW_H) - ui.picker_scroll, list.width - 10, PICK_ROW_H}
		if row.y + row.height < list.y || row.y > list.y + list.height do continue
		hovered := in_list && rl.CheckCollisionPointRec(m, row)
		if hovered do rl.DrawRectangleRec(row, ROW_HOVER)
		text(fonts.body, effect_label(id), {row.x + 12, row.y + (PICK_ROW_H - f32(fonts.body.baseSize)) / 2}, TEXT)
		if hovered && rl.IsMouseButtonReleased(.LEFT) {
			append(out, Add_Effect{id})
			ui.picker_open = false
		}
	}
	rl.EndScissorMode()
	thumb_h := max(list_h * list_h / content_h, 24)
	thumb_y := list.y + (list_h - thumb_h) * ui.picker_scroll / max(content_h - list_h, 1)
	rl.DrawRectangleRounded({list.x + list.width - 6, thumb_y + 2, 4, thumb_h - 4}, 1, 4, MUTED)
	rl.DrawRectangleLinesEx(list, 1, LINE)

	cancel_r := rl.Rectangle{box.x + box.width - 24 - 110, box.y + box.height - 24 - 36, 110, 36}
	if button(fonts.body, cancel_r, tr(.Cancel)) do ui.picker_open = false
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
	color := enabled ? TEXT : DIVIDER
	if up do rl.DrawTriangle({cx, cy - 4}, {cx - 6, cy + 3}, {cx + 6, cy + 3}, color)
	else do rl.DrawTriangle({cx - 6, cy - 3}, {cx, cy + 4}, {cx + 6, cy - 3}, color)
	return clicked
}
