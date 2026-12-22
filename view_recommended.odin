// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// The Recommended screen: Presetray's own presets, each added with one click (never over a preset
// the user has), and the one-time question shown on the main screen. Reads App, emits Actions.

import "core:strings"
import rl "vendor:raylib"

RECOMMENDED_LIST_Y :: 172
RECOMMENDED_ROW_H  :: 56

// Keyboard focus: 0..n-1 the rows, n "Add all", n+1 Back.
recommended_keys :: proc(app: App, ui: ^Ui, out: ^Actions) {
	for rl.GetCharPressed() != 0 {}
	if rl.IsKeyPressed(.ESCAPE) do append(out, Close_Recommended{})
	kind := app.recommended_kind
	if ctrl_down() && rl.IsKeyPressed(.TAB) {
		append(out, Switch_Recommended_Kind{kind == .Output ? .Input : .Output})
		return
	}
	n := len(RECOMMENDED_LIST[kind])
	key :: proc(k: rl.KeyboardKey) -> bool {return rl.IsKeyPressed(k) || rl.IsKeyPressedRepeat(k)}
	if rl.IsKeyPressed(.TAB) {
		ui.recommended_focus = ui.recommended_focus < n ? n : (ui.recommended_focus == n ? n + 1 : 0)
		return
	}
	if key(.DOWN) do ui.recommended_focus = min(ui.recommended_focus + 1, n - 1)
	if key(.UP) do ui.recommended_focus = max(min(ui.recommended_focus, n) - 1, 0)
	ui.recommended_focus = clamp(ui.recommended_focus, 0, n + 1)
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) || rl.IsKeyPressed(.SPACE) {
		switch f := ui.recommended_focus; {
		case f < n:
			name := RECOMMENDED_LIST[kind][f].name
			if !is_added(app, kind, name) do append(out, Add_Recommended{kind, name})
		case f == n:
			if len(missing_recommended(kind, app.presets[kind])) > 0 do append(out, Add_Recommended{kind, ""})
		case:
			append(out, Close_Recommended{})
		}
	}
}

draw_recommended :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	kind := app.recommended_kind
	text(fonts.title, tr(.Recommended_Title), {PAD, PAD}, TEXT)
	for k, i in Kind {
		on := k == kind
		if button(fonts.body, {PAD + f32(i) * 110, 84, 110, 32}, tr(KIND_MSG[k]), selected = on, quiet = !on) do append(out, Switch_Recommended_Kind{k})
	}
	text(fonts.small, fit(fonts.small, tr(.Recommended_Hint), w - 2 * PAD), {PAD, 136}, MUTED)

	bottom := h - FOOTER_H - 16 - 36 - 12
	list := rl.Rectangle{PAD, RECOMMENDED_LIST_Y, w - 2 * PAD, max(bottom - RECOMMENDED_LIST_Y, RECOMMENDED_ROW_H)}
	draw_recommended_rows(app, ui, fonts, list, out)

	n := len(RECOMMENDED_LIST[kind])
	back_r := rl.Rectangle{w - PAD - 110, h - FOOTER_H - 16 - 36, 110, 36}
	all_w := max(150, measure(fonts.body, tr(.Recommended_Add_All)) + 40)
	all_r := rl.Rectangle{back_r.x - 8 - all_w, back_r.y, all_w, 36}
	any_missing := len(missing_recommended(kind, app.presets[kind])) > 0
	if button(fonts.body, all_r, tr(.Recommended_Add_All), enabled = any_missing, primary = any_missing, focused = ui.recommended_focus == n) do append(out, Add_Recommended{kind, ""})
	if button(fonts.body, back_r, tr(.Back), focused = ui.recommended_focus == n + 1) do append(out, Close_Recommended{})
	draw_footer(app, fonts)
}

@(private = "file")
draw_recommended_rows :: proc(app: App, ui: ^Ui, fonts: Fonts, list: rl.Rectangle, out: ^Actions) {
	kind := app.recommended_kind
	rows := RECOMMENDED_LIST[kind]
	content_h := f32(len(rows) * RECOMMENDED_ROW_H)
	scroll := &ui.recommended_scroll
	if rl.CheckCollisionPointRec(mouse(), list) do scroll^ -= rl.GetMouseWheelMove() * RECOMMENDED_ROW_H
	if rl.IsKeyPressed(.UP) || rl.IsKeyPressed(.DOWN) || rl.IsKeyPressedRepeat(.UP) || rl.IsKeyPressedRepeat(.DOWN) {
		top := f32(min(ui.recommended_focus, len(rows) - 1) * RECOMMENDED_ROW_H)
		if top < scroll^ do scroll^ = top
		if top + RECOMMENDED_ROW_H > scroll^ + list.height do scroll^ = top + RECOMMENDED_ROW_H - list.height
	}
	scroll^ = clamp(scroll^, 0, max(content_h - list.height, 0))
	overflow := content_h > list.height
	if overflow {
		thumb_h := max(list.height * list.height / content_h, 24)
		thumb_y := list.y + (list.height - thumb_h) * scroll^ / (content_h - list.height)
		rl.DrawRectangleRounded({list.x + list.width - 4, thumb_y, 4, thumb_h}, 1, 4, MUTED)
	}
	rows_w := list.width - (overflow ? 14 : 0)
	btn_w := max(110, measure(fonts.small, tr(.Recommended_Add)) + 40)

	rl.BeginScissorMode(i32(list.x), i32(list.y), i32(list.width), i32(list.height))
	defer rl.EndScissorMode()
	for row, i in rows {
		r := rl.Rectangle{list.x, list.y + f32(i * RECOMMENDED_ROW_H) - scroll^, rows_w, RECOMMENDED_ROW_H - 6}
		if r.y + r.height < list.y || r.y > list.y + list.height do continue
		saved := input_blocked
		if r.y < list.y - 1 || r.y + r.height > list.y + list.height + 1 do input_blocked = true
		defer input_blocked = saved

		focused := i == ui.recommended_focus
		rl.DrawRectangleRounded(r, 8 / r.height, 6, focused ? ROW_SELECTED : FIELD)
		if focused do rl.DrawRectangleRec({r.x, r.y + 6, 3, r.height - 12}, TEXT)
		text_w := r.width - btn_w - 40
		text(fonts.body, fit(fonts.body, row.name, text_w), {r.x + 14, r.y + 7}, TEXT)
		text(fonts.small, fit(fonts.small, tr(row.about), text_w), {r.x + 14, r.y + 29}, MUTED)

		b := rl.Rectangle{r.x + r.width - 12 - btn_w, r.y + 8, btn_w, r.height - 16}
		if is_added(app, kind, row.name) {
			// Already there: a quiet tag where the button would be, nothing to press.
			tag := tr(.Recommended_Added_Tag)
			text(fonts.small, tag, {b.x + (b.width - measure(fonts.small, tag)) / 2, b.y + (b.height - f32(fonts.small.baseSize)) / 2}, ACCENT)
		} else if button(fonts.small, b, tr(.Recommended_Add)) {
			append(out, Add_Recommended{kind, row.name})
		}
	}
}

// The one-time question, over the main screen.
draw_ask_recommended_dialog :: proc(app: App, fonts: Fonts, out: ^Actions) {
	inner := min(460, f32(rl.GetScreenWidth()) - 2 * PAD) - 48
	body := tr(.Ask_Recommended_Body)
	content_h := f32(fonts.body.baseSize) + 14 + text_wrapped(fonts.small, body, {}, inner, TEXT, draw = false)
	box := dialog_box(content_h)
	x, y := box.x + 24, box.y + 24
	text(fonts.body, fit(fonts.body, tr(.Ask_Recommended_Title), inner), {x, y}, TEXT)
	text_wrapped(fonts.small, body, {x, y + f32(fonts.body.baseSize) + 14}, inner, MUTED)
	// Adding is the safe choice (nothing of the user's changes), so the keyboard starts on it.
	not_now, add := dialog_buttons(box, fonts, tr(.Recommended_Add_All), cancel_label = tr(.Not_Now), keyboard = true, safe_is_ok = true)
	if not_now do append(out, Answer_Recommended{false})
	if add do append(out, Answer_Recommended{true})
}

// Keys for the question: Esc is Not now; Enter presses the focused button (Add first).
ask_recommended_keys :: proc(out: ^Actions) {
	if rl.IsKeyPressed(.ESCAPE) do append(out, Answer_Recommended{false})
	for rl.GetCharPressed() != 0 {}
	switch dialog_keys() { // safe_is_ok: "Cancel" is the focused safe action, Add
	case .Cancel: append(out, Answer_Recommended{true})
	case .Ok:     append(out, Answer_Recommended{false})
	case .None:
	}
}

@(private = "file")
is_added :: proc(app: App, kind: Kind, name: string) -> bool {
	for p in app.presets[kind] do if strings.equal_fold(p, name) do return true
	return false
}
