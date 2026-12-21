package main

// The preset editor screen: rename a preset, reorder its effects and switch each one on or off.
// Like the main screen it only reads App and emits Actions.

import "core:fmt"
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
	input_blocked = e.confirm_discard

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
	if button(fonts.body, cancel_r, tr(.Cancel)) do append(out, Close_Editor{})
	if button(fonts.body, save_r, tr(.Save), enabled = !has_problem, primary = true) do append(out, Save_Editor{})
	draw_footer(app, fonts)

	input_blocked = false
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
		down_r := rl.Rectangle{toggle_r.x - 20 - 34, row.y + 6, 34, row.height - 12}
		up_r := rl.Rectangle{down_r.x - 6 - 34, down_r.y, 34, down_r.height}
		name_w := up_r.x - 12 - (row.x + 44)
		text(fonts.body, fit(fonts.body, label, name_w), {row.x + 44, cy}, effect.enabled ? TEXT : MUTED)

		if arrow_button(up_r, true, i > 0) do append(out, Move_Effect{i, -1})
		if arrow_button(down_r, false, i < len(effects) - 1) do append(out, Move_Effect{i, +1})
		if toggle(fonts.small, toggle_r, tr(effect.enabled ? .On : .Off), effect.enabled) do append(out, Toggle_Effect{i})
	}
}

// "bass_enhancer#1" -> ("bass_enhancer", "1").
@(private = "file")
partition_instance :: proc(key: string) -> (id, instance: string, ok: bool) {
	for c, i in key do if c == '#' do return key[:i], key[i + 1:], true
	return key, "", false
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
