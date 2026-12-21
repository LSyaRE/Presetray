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
ACTIVE_Y    :: EFFECTS_Y + CHIP_H + 16
MOST_USED_Y :: ACTIVE_Y + 36

Ui :: struct {
	open:          bool, // preset dropdown is showing
	scroll:        f32,
	kind:          Kind, // to notice a tab switch
	last_selected: int, // to notice a selection change
	name:          Text_Field, // the name dialog's field
	name_dialog:   Name_Dialog, // to notice the dialog opening and fill the field
	screen:        Screen, // to notice the editor opening and fill its name field
	editor_name:   Text_Field,
	editor_scroll: f32,
	picker_open:   bool, // the editor's "Add effect" list
	picker_scroll: f32,
	settings_for:  int, // index of the effect whose settings dialog is open, or -1
	settings_scroll: f32,
	rule_picker:   int, // autoload row whose preset list is open, or -1
	autoload_scroll: f32, // the preset list
	rules_scroll:  f32, // the autoload rows
}

SIDE_H   :: CHIP_H + 4 // the small buttons under Activate
AUTOLOAD_W :: 170 // the footer's Autoload button; fits "Carga automática..."
SIDE_GAP :: 6

Actions :: [dynamic]Action

read_keys :: proc(app: App, ui: ^Ui, out: ^Actions) {
	if app.screen != ui.screen {
		ui.screen = app.screen
		if app.screen == .Editor {
			field_set(&ui.editor_name, app.editor.name)
			ui.settings_for = -1
			ui.editor_scroll = 0
		}
		ui.rule_picker, ui.autoload_scroll, ui.rules_scroll = -1, 0, 0
	}
	switch app.screen {
	case .Main:
	case .Editor:
		editor_keys(app, ui, out)
		return
	case .Autoload:
		autoload_keys(app, ui, out)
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
	switch app.screen {
	case .Main:
	case .Editor:
		draw_editor(app, ui, fonts, out)
		return
	case .Autoload:
		draw_autoload(app, ui, fonts, out)
		return
	}
	if app.kind != ui.kind {
		ui.kind, ui.open, ui.scroll = app.kind, false, 0
	}
	if app.selected != ui.last_selected {
		ui.last_selected = app.selected
		scroll_into_view(app, ui)
	}

	modal := app.confirm_delete || app.name_dialog != .None
	if modal do ui.open = false
	input_blocked = modal
	draw_header(app, fonts, out)
	if len(app.presets[app.kind]) == 0 {
		ui.open = false
		text(fonts.body, fmt.tprintf(tr(.No_Presets), tr(KIND_LOWER_MSG[app.kind])), {PAD, LIST_Y + 24}, TEXT)
		text(fonts.small, tr(.No_Presets_Hint), {PAD, LIST_Y + 52}, MUTED)
		if button(fonts.small, {PAD, LIST_Y + 84, PRIMARY_W, SIDE_H}, tr(.New_Button)) do append(out, Ask_Name{.New})
	} else {
		draw_select(app, ui, fonts)
		draw_primary(app, ui^, fonts, out)
		draw_effects(app, fonts)
		draw_side_buttons(app, ui^, fonts, out)
		draw_active_line(app, fonts)
		draw_most_used(app, ui^, fonts, out)
		if ui.open do draw_dropdown(app, ui, fonts, out) // last, so it covers the line above
	}
	draw_footer(app, fonts, reserve = AUTOLOAD_W + 8)
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	if button(fonts.small, {w - PAD - AUTOLOAD_W, h - FOOTER_H + 10, AUTOLOAD_W, SIDE_H}, tr(.Autoload_Button), enabled = !ui.open) do append(out, Open_Autoload{})
	input_blocked = false
	if app.confirm_delete do draw_delete_dialog(app, fonts, out)
	if app.name_dialog != .None do draw_name_dialog(app, ui, fonts, out)
}

// Edit, New, Duplicate and Delete under Activate, quieter than it: they're occasional and shouldn't
// compete with activating. Delete last, away from the button above.
@(private = "file")
draw_side_buttons :: proc(app: App, ui: Ui, fonts: Fonts, out: ^Actions) {
	r := rl.Rectangle{f32(rl.GetScreenWidth()) - PAD - PRIMARY_W, EFFECTS_Y - 2, PRIMARY_W, SIDE_H}
	if button(fonts.small, r, tr(.Edit_Button), enabled = !ui.open) do append(out, Open_Editor{})
	r.y += SIDE_H + SIDE_GAP
	if button(fonts.small, r, tr(.New_Button), enabled = !ui.open) do append(out, Ask_Name{.New})
	r.y += SIDE_H + SIDE_GAP
	if button(fonts.small, r, tr(.Duplicate_Button), enabled = !ui.open) do append(out, Ask_Name{.Duplicate})
	r.y += SIDE_H + SIDE_GAP
	if button(fonts.small, r, tr(.Delete_Button), enabled = !ui.open) do append(out, Ask_Delete{})
}

// Dims the screen and draws an empty dialog box of the given content height, centred; returns the box.
dialog_box :: proc(content_h: f32) -> rl.Rectangle {
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	rl.DrawRectangleRec({0, 0, w, h}, rl.Color{0, 0, 0, 160})
	box_w := min(460, w - 2 * PAD)
	box_h := 24 + content_h + 20 + 36 + 24 // padding, content, gap, buttons, padding
	box := rl.Rectangle{(w - box_w) / 2, (h - box_h) / 2, box_w, box_h}
	rl.DrawRectangleRounded(box, 8 / box_h, 6, FIELD)
	rl.DrawRectangleRoundedLinesEx(box, 8 / box_h, 6, 1, LINE)
	return box
}

// The two buttons at a dialog's bottom right: Cancel and the action.
dialog_buttons :: proc(box: rl.Rectangle, fonts: Fonts, action: string, enabled := true, danger := false, cancel_label := "") -> (cancel, ok: bool) {
	cancel_text := cancel_label if cancel_label != "" else tr(.Cancel)
	bw := max(150, measure(fonts.body, action) + 40)
	cw := max(110, measure(fonts.body, cancel_text) + 40)
	ok_r := rl.Rectangle{box.x + box.width - 24 - bw, box.y + box.height - 24 - 36, bw, 36}
	cancel_r := rl.Rectangle{ok_r.x - 8 - cw, ok_r.y, cw, 36}
	cancel = button(fonts.body, cancel_r, cancel_text)
	ok = button(fonts.body, ok_r, action, enabled = enabled, primary = !danger, danger = danger)
	return
}

// A dialog with a scrolling list to pick one item from; `muted` items (if given) are drawn dimmer.
// Returns the index clicked, or -1, and whether Cancel was pressed.
list_picker :: proc(scroll: ^f32, fonts: Fonts, title: string, items: []string, muted: []bool = nil) -> (picked: int, cancel: bool) {
	PICK_ROW_H :: 34
	picked = -1
	h := f32(rl.GetScreenHeight())
	title_h := f32(fonts.body.baseSize) + 14
	list_h := clamp(h - 2 * PAD - 24 - title_h - 20 - 36 - 24, PICK_ROW_H * 2, PICK_ROW_H * 8)
	list_h = min(list_h, f32(len(items) * PICK_ROW_H))
	box := dialog_box(title_h + list_h)
	text(fonts.body, fit(fonts.body, title, box.width - 48), {box.x + 24, box.y + 24}, TEXT)

	list := rl.Rectangle{box.x + 24, box.y + 24 + title_h, box.width - 48, list_h}
	content_h := f32(len(items) * PICK_ROW_H)
	m := rl.GetMousePosition()
	in_list := rl.CheckCollisionPointRec(m, list)
	if in_list do scroll^ -= rl.GetMouseWheelMove() * PICK_ROW_H
	scroll^ = clamp(scroll^, 0, max(content_h - list_h, 0))

	rl.DrawRectangleRec(list, BG)
	rl.BeginScissorMode(i32(list.x), i32(list.y), i32(list.width), i32(list.height))
	for item, i in items {
		row := rl.Rectangle{list.x, list.y + f32(i * PICK_ROW_H) - scroll^, list.width - 10, PICK_ROW_H}
		if row.y + row.height < list.y || row.y > list.y + list.height do continue
		hovered := in_list && rl.CheckCollisionPointRec(m, row)
		if hovered do rl.DrawRectangleRec(row, ROW_HOVER)
		dim := muted != nil && muted[i]
		text(fonts.body, fit(fonts.body, item, row.width - 24), {row.x + 12, row.y + (PICK_ROW_H - f32(fonts.body.baseSize)) / 2}, dim ? MUTED : TEXT)
		if hovered && rl.IsMouseButtonReleased(.LEFT) do picked = i
	}
	rl.EndScissorMode()
	if content_h > list_h {
		thumb_h := max(list_h * list_h / content_h, 24)
		thumb_y := list.y + (list_h - thumb_h) * scroll^ / (content_h - list_h)
		rl.DrawRectangleRounded({list.x + list.width - 6, thumb_y + 2, 4, thumb_h - 4}, 1, 4, MUTED)
	}
	rl.DrawRectangleLinesEx(list, 1, LINE)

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

	cancel, ok := dialog_buttons(box, fonts, tr(.Move_To_Trash), danger = true)
	if cancel do append(out, Cancel_Delete{})
	if ok do append(out, Confirm_Delete{})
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

// One click on a frequent preset activates it. Hidden when EasyEffects has no most-used list yet.
@(private = "file")
draw_most_used :: proc(app: App, ui: Ui, fonts: Fonts, out: ^Actions) {
	names := app.most_used[app.kind]
	if len(names) == 0 do return
	y := f32(MOST_USED_Y)
	x, right := f32(PAD), PAD + select_rect().width // covered by the open dropdown, like the rows above
	text(fonts.small, tr(.Most_Used), {x, y + (CHIP_H - f32(fonts.small.baseSize)) / 2}, MUTED)
	x += measure(fonts.small, tr(.Most_Used)) + 10
	enabled := app.running && app.job == nil && !ui.open
	for name in names {
		label := fit(fonts.small, name, 140)
		if x + chip_width(fonts.small, label) > right do break
		w, clicked := chip_button(fonts.small, label, {x, y}, current = name == app.active[app.kind], enabled = enabled)
		if clicked {
			append(out, Select{index_of(app.presets[app.kind], name)})
			append(out, Activate{})
		}
		x += w + 8
	}
}

// What EasyEffects has loaded right now.
@(private = "file")
draw_active_line :: proc(app: App, fonts: Fonts) {
	y := f32(ACTIVE_Y)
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

// Last action result, or the keyboard hint. `reserve` leaves room on the right for a button.
draw_footer :: proc(app: App, fonts: Fonts, reserve: f32 = 0) {
	w, h := f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())
	rl.DrawLineV({PAD, h - FOOTER_H}, {w - PAD, h - FOOTER_H}, DIVIDER)
	hint: string
	switch app.screen {
	case .Main:     hint = tr(.Keys_Hint)
	case .Editor:   hint = tr(.Editor_Keys_Hint)
	case .Autoload: hint = tr(.Autoload_Keys_Hint)
	}
	footer := app.status if app.status != "" else hint
	text(fonts.small, fit(fonts.small, footer, w - 2 * PAD - reserve), {PAD, h - FOOTER_H + 16}, app.status_error ? ERROR : MUTED)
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
