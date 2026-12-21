package main

// The autoload screen: for each device port, the preset EasyEffects loads when it plays through it.
// The rules are EasyEffects' own files; this screen only reads App and emits Actions.

import "core:fmt"
import rl "vendor:raylib"

AUTOLOAD_LIST_Y :: 172
RULE_ROW_H      :: 56

autoload_keys :: proc(app: App, ui: ^Ui, out: ^Actions) {
	if ui.rule_picker >= 0 {
		if rl.IsKeyPressed(.ESCAPE) do ui.rule_picker = -1
		return
	}
	if rl.IsKeyPressed(.ESCAPE) do append(out, Close_Autoload{})
	if rl.IsKeyPressed(.TAB) || rl.IsKeyPressed(.LEFT) || rl.IsKeyPressed(.RIGHT) {
		append(out, Switch_Kind{app.kind == .Output ? .Input : .Output})
	}
	if rl.IsKeyPressed(.F5) do append(out, Refresh{})
}

draw_autoload :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	if ui.rule_picker >= len(app.autoload) do ui.rule_picker = -1
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	input_blocked = ui.rule_picker >= 0

	text(fonts.title, tr(.Autoload_Title), {PAD, PAD}, TEXT)
	for kind, i in Kind {
		if button(fonts.body, {PAD + f32(i) * 110, 84, 110, 32}, tr(KIND_MSG[kind]), selected = kind == app.kind) do append(out, Switch_Kind{kind})
	}
	if button(fonts.body, {w - PAD - 110, 84, 110, 32}, tr(.Refresh)) do append(out, Refresh{})
	text(fonts.small, fit(fonts.small, tr(.Autoload_Hint), w - 2 * PAD), {PAD, 136}, MUTED)

	bottom := h - FOOTER_H - 16 - 36 - 12
	list := rl.Rectangle{PAD, AUTOLOAD_LIST_Y, w - 2 * PAD, max(bottom - AUTOLOAD_LIST_Y, RULE_ROW_H)}
	if len(app.autoload) == 0 {
		text(fonts.body, tr(.No_Devices), {PAD, list.y + 8}, MUTED)
	} else {
		draw_rule_rows(app, ui, fonts, list)
	}

	done_r := rl.Rectangle{w - PAD - 110, h - FOOTER_H - 16 - 36, 110, 36}
	if button(fonts.body, done_r, tr(.Done), primary = true) do append(out, Close_Autoload{})
	draw_footer(app, fonts)

	input_blocked = false
	if ui.rule_picker >= 0 {
		row := app.autoload[ui.rule_picker]
		presets := app.presets[app.kind]
		items := make([]string, len(presets) + 1, context.temp_allocator)
		muted := make([]bool, len(items), context.temp_allocator)
		items[0], muted[0] = tr(.No_Rule), true
		copy(items[1:], presets)
		place := row.route if row.route != "" else row.description
		picked, cancel := list_picker(&ui.autoload_scroll, fonts, fmt.tprintf(tr(.Rule_Picker_Title), place), items, muted)
		if picked >= 0 {
			append(out, Set_Rule{ui.rule_picker, picked == 0 ? "" : presets[picked - 1]})
			ui.rule_picker = -1
		}
		if cancel do ui.rule_picker = -1
	}
}

@(private = "file")
draw_rule_rows :: proc(app: App, ui: ^Ui, fonts: Fonts, list: rl.Rectangle) {
	content_h := f32(len(app.autoload) * RULE_ROW_H)
	scroll := &ui.rules_scroll
	if rl.CheckCollisionPointRec(mouse(), list) do scroll^ -= rl.GetMouseWheelMove() * RULE_ROW_H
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

		rl.DrawRectangleRounded(r, 8 / r.height, 6, FIELD)
		text_w := r.width - btn_w - 40
		name := row.description if row.description != "" else row.device
		text(fonts.body, fit(fonts.body, name, text_w), {r.x + 14, r.y + 7}, row.connected ? TEXT : MUTED)
		sub := row.route if row.route != "" else tr(.No_Port)
		if !row.connected do sub = fmt.tprintf("%s · %s", sub, tr(.Not_Connected))
		text(fonts.small, fit(fonts.small, sub, text_w), {r.x + 14, r.y + 29}, MUTED)

		label := row.preset if row.preset != "" else tr(.No_Rule)
		missing := row.preset != "" && index_of(app.presets[app.kind], row.preset) < 0
		if missing do label = fmt.tprintf(tr(.Preset_Missing), row.preset)
		b := rl.Rectangle{r.x + r.width - 12 - btn_w, r.y + 8, btn_w, r.height - 16}
		if button(fonts.small, b, fit(fonts.small, label, btn_w - 20), selected = row.preset != "" && !missing) {
			ui.rule_picker = i
			ui.autoload_scroll = 0
		}
	}
}
