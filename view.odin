package main

// The screen: reads App, draws it, and turns clicks and keys into Actions.
// It never changes App or calls EasyEffects; it only owns Ui, the state of the dropdown.

import "core:fmt"
import rl "vendor:raylib"

PAD       :: 28
ROW_H     :: 40
LIST_Y    :: 136
SELECT_H  :: 40
PRIMARY_W :: 180 // fits "Iniciar EasyEffects"
FOOTER_H  :: 48
EFFECTS_Y :: LIST_Y + SELECT_H + 14

Ui :: struct {
	open:          bool, // preset dropdown is showing
	scroll:        f32,
	kind:          Kind, // to notice a tab switch
	last_selected: int, // to notice a selection change
}

Actions :: [dynamic]Action

read_keys :: proc(app: App, ui: ^Ui, out: ^Actions) {
	// The dialog takes the keyboard. Enter doesn't confirm: a stray Enter must not delete.
	if app.confirm_delete {
		if rl.IsKeyPressed(.ESCAPE) do append(out, Cancel_Delete{})
		for rl.GetCharPressed() != 0 {} // drop typed characters, or they'd select a preset afterwards
		return
	}
	if rl.IsKeyPressed(.TAB) || rl.IsKeyPressed(.LEFT) || rl.IsKeyPressed(.RIGHT) {
		append(out, Switch_Kind{app.kind == .Output ? .Input : .Output})
	}
	if rl.IsKeyPressed(.F5) do append(out, Refresh{})
	if rl.IsKeyPressed(.ESCAPE) do ui.open = false

	n := len(app.presets[app.kind])
	if n == 0 do return
	if rl.IsKeyPressed(.DELETE) && !ui.open do append(out, Ask_Delete{})
	if rl.IsKeyPressed(.DOWN) || rl.IsKeyPressedRepeat(.DOWN) do append(out, Select{min(app.selected + 1, n - 1)})
	if rl.IsKeyPressed(.UP) || rl.IsKeyPressedRepeat(.UP) do append(out, Select{max(app.selected - 1, 0)})
	// In the open list Enter only picks, like a click; on the closed select it activates.
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) {
		if ui.open do ui.open = false
		else do append(out, Activate{})
	}
	for c := rl.GetCharPressed(); c != 0; c = rl.GetCharPressed() {
		if i := next_match(app.presets[app.kind], app.selected, c); i >= 0 do append(out, Select{i})
	}
}

draw :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions) {
	if app.kind != ui.kind {
		ui.kind, ui.open, ui.scroll = app.kind, false, 0
	}
	if app.selected != ui.last_selected {
		ui.last_selected = app.selected
		scroll_into_view(app, ui)
	}

	if app.confirm_delete do ui.open = false
	input_blocked = app.confirm_delete
	draw_header(app, fonts, out)
	if len(app.presets[app.kind]) == 0 {
		ui.open = false
		text(fonts.body, fmt.tprintf(tr(.No_Presets), tr(KIND_LOWER_MSG[app.kind])), {PAD, LIST_Y + 24}, TEXT)
		text(fonts.small, tr(.No_Presets_Hint), {PAD, LIST_Y + 52}, MUTED)
	} else {
		draw_select(app, ui, fonts)
		draw_primary(app, ui^, fonts, out)
		draw_effects(app, fonts)
		draw_delete_button(app, ui^, fonts, out)
		draw_active_line(app, fonts)
		if ui.open do draw_dropdown(app, ui, fonts, out) // last, so it covers the line above
	}
	draw_footer(app, fonts)
	input_blocked = false
	if app.confirm_delete do draw_delete_dialog(app, fonts, out)
}

// Under Activate, quieter than it: deleting is rare and shouldn't compete with activating.
@(private = "file")
draw_delete_button :: proc(app: App, ui: Ui, fonts: Fonts, out: ^Actions) {
	r := rl.Rectangle{f32(rl.GetScreenWidth()) - PAD - PRIMARY_W, EFFECTS_Y - 2, PRIMARY_W, CHIP_H + 4}
	if button(fonts.small, r, tr(.Delete_Button), enabled = !ui.open) do append(out, Ask_Delete{})
}

// "Delete "X"?" over a dimmed screen. Moves the file to the trash, so it can be restored.
@(private = "file")
draw_delete_dialog :: proc(app: App, fonts: Fonts, out: ^Actions) {
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	rl.DrawRectangleRec({0, 0, w, h}, rl.Color{0, 0, 0, 160})

	name := app.presets[app.kind][app.selected]
	box_w := min(460, w - 2 * PAD)
	inner := box_w - 48
	// Height first, so the box can be centred: title, body, optional warning, buttons.
	body := tr(.Delete_Body)
	warn := name == app.active[app.kind]
	measure_h :: proc(font: rl.Font, s: string, width: f32) -> f32 {
		return text_wrapped(font, s, {}, width, TEXT, draw = false)
	}
	title := fit(fonts.body, fmt.tprintf(tr(.Delete_Title), name), inner)
	content_h := f32(fonts.body.baseSize) + 14 + measure_h(fonts.small, body, inner)
	if warn do content_h += 8 + measure_h(fonts.small, tr(.Delete_Active_Warning), inner)
	box_h := 24 + content_h + 20 + 36 + 24
	box := rl.Rectangle{(w - box_w) / 2, (h - box_h) / 2, box_w, box_h}

	rl.DrawRectangleRounded(box, 8 / box_h, 6, FIELD)
	rl.DrawRectangleRoundedLinesEx(box, 8 / box_h, 6, 1, LINE)
	x, y := box.x + 24, box.y + 24
	text(fonts.body, title, {x, y}, TEXT)
	y += f32(fonts.body.baseSize) + 14
	y += text_wrapped(fonts.small, body, {x, y}, inner, MUTED)
	if warn {
		y += 8
		text_wrapped(fonts.small, tr(.Delete_Active_Warning), {x, y}, inner, ERROR)
	}

	bw := f32(150)
	trash := rl.Rectangle{box.x + box_w - 24 - bw, box.y + box_h - 24 - 36, bw, 36}
	cancel := rl.Rectangle{trash.x - 8 - 110, trash.y, 110, 36}
	if button(fonts.body, cancel, tr(.Cancel)) do append(out, Cancel_Delete{})
	if button(fonts.body, trash, tr(.Move_To_Trash), danger = true) do append(out, Confirm_Delete{})
}

// Title, engine indicator, Output/Input switch, language and Refresh.
@(private = "file")
draw_header :: proc(app: App, fonts: Fonts, out: ^Actions) {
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
	if toggle(fonts.small, r, label, app.effects_on, enabled = app.running && app.job == nil) {
		append(out, Set_Effects{!app.effects_on})
	}

	for kind, i in Kind {
		if button(fonts.body, {PAD + f32(i) * 110, 84, 110, 32}, tr(KIND_MSG[kind]), selected = kind == app.kind) {
			append(out, Switch_Kind{kind})
		}
	}
	if button(fonts.body, {w - PAD - 110, 84, 110, 32}, tr(.Refresh)) do append(out, Refresh{})
	lang_label := fmt.tprintf("%s: %s", tr(.Language), language_label(language))
	if button(fonts.body, {w - PAD - 110 - 8 - 160, 84, 160, 32}, lang_label) do append(out, Cycle_Language{})
}

// Closed select: the chosen preset, an "Active" tag if it's the one loaded, and a chevron.
@(private = "file")
draw_select :: proc(app: App, ui: ^Ui, fonts: Fonts) {
	mouse := mouse()
	box := select_rect()
	name, active := app.presets[app.kind][app.selected], app.active[app.kind]

	box_hover := !ui.open && rl.CheckCollisionPointRec(mouse, box)
	rl.DrawRectangleRounded(box, 0.2, 6, box_hover ? ROW_HOVER : FIELD)
	rl.DrawRectangleRoundedLinesEx(box, 0.2, 6, 1, ui.open || box_hover ? ACCENT : LINE)
	name_w := box.width - 14 - 36 - (name == active ? tag_width(fonts) : 8)
	text(fonts.body, fit(fonts.body, name, name_w), {box.x + 14, box.y + (SELECT_H - f32(fonts.body.baseSize)) / 2}, TEXT)
	cx, cy := box.x + box.width - 20, box.y + SELECT_H / 2
	if ui.open do rl.DrawTriangle({cx - 5, cy + 3}, {cx + 5, cy + 3}, {cx, cy - 3}, MUTED)
	else do rl.DrawTriangle({cx - 5, cy - 3}, {cx, cy + 3}, {cx + 5, cy - 3}, MUTED)
	if name == active do active_tag(fonts.small, box.x + box.width - 36, box.y, SELECT_H)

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
		button(fonts.body, r, tr(.Active), enabled = false)
	case:
		if button(fonts.body, r, tr(.Activate), enabled = !ui.open, primary = true) do append(out, Activate{})
	}
}

// The selected preset's effects, in order, as chips: one line, then "+N" for the rest.
@(private = "file")
draw_effects :: proc(app: App, fonts: Fonts) {
	y := f32(EFFECTS_Y)
	x, right := f32(PAD), PAD + select_rect().width // the select's width, so the open dropdown covers it
	text(fonts.small, tr(.Effects_Label), {x, y + (CHIP_H - f32(fonts.small.baseSize)) / 2}, MUTED)
	x += measure(fonts.small, tr(.Effects_Label)) + 10

	info, known := selected_effects(app)
	switch {
	case !known:
		return
	case !info.ok:
		text(fonts.small, tr(.Effects_Unreadable), {x, y + (CHIP_H - f32(fonts.small.baseSize)) / 2}, ERROR)
		return
	case len(info.list) == 0:
		text(fonts.small, tr(.No_Effects), {x, y + (CHIP_H - f32(fonts.small.baseSize)) / 2}, MUTED)
		return
	}
	for e, i in info.list {
		label := effect_label(e.id)
		w := chip_width(fonts.small, label)
		// Keep room for a "+N" chip unless this is the last effect.
		rest := len(info.list) - i - 1
		reserve := rest > 0 ? 8 + chip_width(fonts.small, fmt.tprintf("+%d", rest)) : 0
		if x + w + reserve > right {
			chip(fonts.small, fmt.tprintf("+%d", len(info.list) - i), {x, y}, muted = true)
			return
		}
		x += chip(fonts.small, label, {x, y}, muted = !e.enabled, struck = !e.enabled) + 8
	}
}

// What EasyEffects has loaded right now.
@(private = "file")
draw_active_line :: proc(app: App, fonts: Fonts) {
	y := f32(EFFECTS_Y + CHIP_H + 16)
	dot := rl.Vector2{PAD + 4, y + f32(fonts.body.baseSize) / 2}
	active := app.active[app.kind]
	switch {
	case app.starting:
		rl.DrawCircleV(dot, 4, MUTED)
		text(fonts.body, tr(.Starting), {PAD + 16, y}, MUTED)
	case !app.running:
		rl.DrawCircleV(dot, 4, ERROR)
		text(fonts.body, tr(.Unknown_Active), {PAD + 16, y}, MUTED)
	case active != "":
		rl.DrawCircleV(dot, 4, ACCENT)
		// Accent for a moment after a load, so the result shows where the user is looking.
		just := app.now - app.activated_at < 2.5
		// Kept to the select's width, so the open dropdown fully covers it.
		line := fmt.tprintf(tr(.Active_Preset), active)
		// Says so when effects are off, so silence isn't mistaken for a broken preset.
		if !app.effects_on do line = fmt.tprintf("%s · %s", line, tr(.Effects_Off_Note))
		line = fit(fonts.body, line, select_rect().width - 16)
		text(fonts.body, line, {PAD + 16, y}, just ? ACCENT : TEXT)
	case:
		text(fonts.body, tr(.No_Active), {PAD, y}, MUTED)
	}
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

// Last action result, or the keyboard hint.
@(private = "file")
draw_footer :: proc(app: App, fonts: Fonts) {
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	rl.DrawLineV({PAD, h - FOOTER_H}, {w - PAD, h - FOOTER_H}, DIVIDER)
	footer := app.status if app.status != "" else tr(.Keys_Hint)
	text(fonts.small, fit(fonts.small, footer, w - 2 * PAD), {PAD, h - FOOTER_H + 16}, app.status_error ? ERROR : MUTED)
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
