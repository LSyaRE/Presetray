// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// The autoload screen: for each device port, the preset EasyEffects loads when it plays through it.
// The rules are EasyEffects' own files; this screen only reads App and emits Actions.

import "core:fmt"
import rl "vendor:raylib"

AUTOLOAD_LIST_Y :: 172
RULE_ROW_H      :: 56

autoload_keys :: proc(app: App, ui: ^Ui, out: ^Actions) {
	if ui.rule_picker >= len(app.autoload) do ui.rule_picker = -1
	if ui.rule_picker >= 0 {
		if rl.IsKeyPressed(.ESCAPE) do ui.rule_picker = -1
		items, _ := rule_items(app)
		if i := picker_keys(&ui.rule_pick_focus, items); i >= 0 do pick_rule(app, ui, i, out)
		return
	}
	for rl.GetCharPressed() != 0 {}
	if rl.IsKeyPressed(.ESCAPE) do append(out, Close_Autoload{})
	// Output/Input as on the main screen: Ctrl+Tab. Tab moves between the rows and Back.
	if ctrl_down() && rl.IsKeyPressed(.TAB) {
		append(out, Switch_Kind{app.kind == .Output ? .Input : .Output})
		return
	}
	if rl.IsKeyPressed(.F5) do append(out, Refresh{})
	n := len(app.autoload)
	key :: proc(k: rl.KeyboardKey) -> bool {return rl.IsKeyPressed(k) || rl.IsKeyPressedRepeat(k)}
	if rl.IsKeyPressed(.TAB) {
		ui.rule_focus = ui.rule_focus < n ? n : 0 // n: the Back button
		return
	}
	if n > 0 && key(.DOWN) do ui.rule_focus = min(ui.rule_focus + 1, n - 1)
	if n > 0 && key(.UP) do ui.rule_focus = max(min(ui.rule_focus, n) - 1, 0)
	ui.rule_focus = clamp(ui.rule_focus, 0, n)
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) || rl.IsKeyPressed(.SPACE) {
		if ui.rule_focus == n do append(out, Close_Autoload{})
		else do open_rule_picker(app, ui, ui.rule_focus)
	}
}

// The rule picker's items: "No rule", then this kind's presets; only "No rule" is muted (temp allocated).
@(private = "file")
rule_items :: proc(app: App) -> (items: []string, muted: []bool) {
	presets := app.presets[app.kind]
	items = make([]string, len(presets) + 1, context.temp_allocator)
	muted = make([]bool, len(items), context.temp_allocator)
	items[0], muted[0] = tr(.No_Rule), true
	copy(items[1:], presets)
	return
}

// Opens the preset list for row i, with its current choice highlighted.
@(private = "file")
open_rule_picker :: proc(app: App, ui: ^Ui, i: int) {
	ui.rule_picker, ui.rule_focus = i, i
	ui.autoload_scroll = 0
	ui.rule_pick_focus = index_of(app.presets[app.kind], app.autoload[i].preset) + 1 // "No rule" when none
	picker_moved = true
}

@(private = "file")
pick_rule :: proc(app: App, ui: ^Ui, picked: int, out: ^Actions) {
	row := app.autoload[ui.rule_picker]
	append(out, Set_Rule{row.device, row.route, picked == 0 ? "" : app.presets[app.kind][picked - 1]})
	ui.rule_picker = -1
}

draw_autoload :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	if ui.rule_picker >= len(app.autoload) do ui.rule_picker = -1
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	input_blocked = ui.rule_picker >= 0

	text(fonts.title, tr(.Autoload_Title), {PAD, PAD}, TEXT)
	kind_switch(app, fonts, out)
	// Devices are re-read with each poll, like the preset list: no Refresh button (F5 still works).
	text(fonts.small, fit(fonts.small, tr(.Autoload_Hint), w - 2 * PAD), {PAD, 136}, MUTED)

	bottom := h - FOOTER_H - 16 - 36 - 12
	list := rl.Rectangle{PAD, AUTOLOAD_LIST_Y, w - 2 * PAD, max(bottom - AUTOLOAD_LIST_Y, RULE_ROW_H)}
	if len(app.autoload) == 0 {
		text(fonts.body, tr(.No_Devices), {PAD, list.y + 8}, MUTED)
	} else {
		draw_rule_rows(app, ui, fonts, list)
	}

	// Each pick is written right away (the footer confirms it), so this only goes back: no Save look.
	back_r := rl.Rectangle{w - PAD - 110, h - FOOTER_H - 16 - 36, 110, 36}
	if button(fonts.body, back_r, tr(.Back), focused = ui.rule_focus == len(app.autoload)) do append(out, Close_Autoload{})
	draw_footer(app, fonts)

	input_blocked = false
	if ui.rule_picker >= 0 {
		row := app.autoload[ui.rule_picker]
		items, muted := rule_items(app)
		place := port_title(row)
		if row.route != "" && row.description != "" do place = fmt.tprintf("%s · %s", row.route, row.description)
		tags := make([]string, len(items), context.temp_allocator)
		tags[index_of(app.presets[app.kind], row.preset) + 1] = tr(.Current_Tag) // "No rule" when there's none
		picked, cancel := list_picker(&ui.autoload_scroll, ui.rule_pick_focus, fonts, fmt.tprintf(tr(.Rule_Picker_Title), place), items, muted, tags)
		if picked >= 0 do pick_rule(app, ui, picked, out)
		if cancel do ui.rule_picker = -1
	}
}

@(private = "file")
draw_rule_rows :: proc(app: App, ui: ^Ui, fonts: Fonts, list: rl.Rectangle) {
	content_h := f32(len(app.autoload) * RULE_ROW_H)
	scroll := &ui.rules_scroll
	if rl.CheckCollisionPointRec(mouse(), list) do scroll^ -= rl.GetMouseWheelMove() * RULE_ROW_H
	if ui.rule_picker < 0 && (rl.IsKeyPressed(.UP) || rl.IsKeyPressed(.DOWN) || rl.IsKeyPressedRepeat(.UP) || rl.IsKeyPressedRepeat(.DOWN)) {
		top := f32(ui.rule_focus * RULE_ROW_H)
		if top < scroll^ do scroll^ = top
		if top + RULE_ROW_H > scroll^ + list.height do scroll^ = top + RULE_ROW_H - list.height
	}
	scroll^ = clamp(scroll^, 0, max(content_h - list.height, 0))
	overflow := content_h > list.height
	if overflow {
		thumb_h := max(list.height * list.height / content_h, 24)
		thumb_y := list.y + (list.height - thumb_h) * scroll^ / (content_h - list.height)
		rl.DrawRectangleRounded({list.x + list.width - 4, thumb_y, 4, thumb_h}, 1, 4, MUTED)
	}
	rows_w := list.width - (overflow ? 14 : 0)
	btn_w := min(220, rows_w * 0.42)

	rl.BeginScissorMode(i32(list.x), i32(list.y), i32(list.width), i32(list.height))
	defer rl.EndScissorMode()
	for row, i in app.autoload {
		r := rl.Rectangle{list.x, list.y + f32(i * RULE_ROW_H) - scroll^, rows_w, RULE_ROW_H - 6}
		if r.y + r.height < list.y || r.y > list.y + list.height do continue
		saved := input_blocked
		if r.y < list.y - 1 || r.y + r.height > list.y + list.height + 1 do input_blocked = true
		defer input_blocked = saved

		focused := i == ui.rule_focus
		rl.DrawRectangleRounded(r, 8 / r.height, 6, focused ? ROW_SELECTED : FIELD)
		if focused do rl.DrawRectangleRec({r.x, r.y + 6, 3, r.height - 12}, TEXT) // keyboard focus: bright, unlike the grey bar of a mere selection
		// The port ("Headphones") is what people recognise; the device's long name goes underneath.
		text_w := r.width - btn_w - 40
		text(fonts.body, fit(fonts.body, port_title(row), text_w), {r.x + 14, r.y + 7}, row.connected ? TEXT : MUTED)
		sub := row.description if row.description != "" else row.device
		if row.route == "" do sub = fmt.tprintf("%s · %s", sub, tr(.No_Port))
		if !row.connected do sub = fmt.tprintf("%s · %s", sub, tr(.Not_Connected))
		text(fonts.small, fit(fonts.small, sub, text_w), {r.x + 14, r.y + 29}, MUTED)

		label := row.preset if row.preset != "" else tr(.No_Rule)
		missing := row.preset != "" && index_of(app.presets[app.kind], row.preset) < 0
		if missing do label = fmt.tprintf(tr(.Preset_Missing), row.preset)
		b := rl.Rectangle{r.x + r.width - 12 - btn_w, r.y + 8, btn_w, r.height - 16}
		// A rule whose preset is gone needs attention: a red dot, not a greyed label.
		if missing do rl.DrawCircleV({b.x - 12, b.y + b.height / 2}, 4, ERROR)
		if button(fonts.small, b, fit(fonts.small, label, btn_w - 20)) do open_rule_picker(app, ui, i)
	}
}

// A row's title: its port, or the device when it has none.
@(private = "file")
port_title :: proc(row: Autoload_Row) -> string {
	if row.route != "" do return row.route
	return row.description if row.description != "" else row.device
}
