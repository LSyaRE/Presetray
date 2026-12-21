package main

import "core:fmt"
import "core:os"
import "core:strings"
import "core:sync"
import "core:thread"
import "core:unicode"
import "core:unicode/utf8"
import rl "vendor:raylib"

BG            :: rl.Color{22, 24, 29, 255}
FIELD         :: rl.Color{31, 34, 41, 255} // controls and the open dropdown, a step above BG
ROW_HOVER     :: rl.Color{39, 43, 52, 255}
ROW_SELECTED  :: rl.Color{46, 51, 62, 255} // neutral: green is only for "loaded in EasyEffects"
LINE          :: rl.Color{96, 103, 118, 255} // control borders, 3.1:1 on BG
DIVIDER       :: rl.Color{48, 53, 64, 255} // decorative rule, no contrast need
TEXT          :: rl.Color{230, 232, 238, 255}
MUTED         :: rl.Color{154, 161, 173, 255}
ACCENT        :: rl.Color{92, 200, 168, 255}
ERROR         :: rl.Color{240, 122, 106, 255}

PAD     :: 28
ROW_H   :: 40
LIST_Y  :: 136
SELECT_H :: 40
PRIMARY_W :: 180 // fits "Iniciar EasyEffects"
START_TIMEOUT :: 15 // seconds
STATUS_SECONDS :: 4
FOOTER_H :: 48

Fonts :: struct {
	title, body, small: rl.Font,
}

App :: struct {
	kind:         Kind,
	presets:      [Kind][]string,
	active:       [Kind]string,
	running:      bool,
	selected:     int,
	open:         bool, // preset dropdown is showing
	scroll:       f32,
	status_buf:   [256]u8,
	status:       string,
	status_error: bool,
	status_time:  f64, // success messages clear after STATUS_SECONDS
	poller:       ^Poller,
	starting:     bool, // Start was clicked and EasyEffects isn't up yet
	start_time:   f64,
	start_proc:   os.Process,
	job:          ^Activation, // preset load in progress
	activated_at: f64, // when the last load succeeded, to highlight the result
}

set_status :: proc(app: ^App, is_error: bool, format: string, args: ..any) {
	app.status = fmt.bprintf(app.status_buf[:], format, ..args)
	app.status_error = is_error
	app.status_time = rl.GetTime()
}

// Re-reads the preset files now; EasyEffects' state comes from the poller, which is asked to poll right away.
refresh :: proc(app: ^App) {
	if app.poller != nil do poller_refresh(app.poller)
	for kind in Kind {
		for s in app.presets[kind] do delete(s)
		delete(app.presets[kind])

		list, err := list_presets(kind)
		app.presets[kind] = list
		if err != nil do set_status(app, true, tr(.Read_Error), tr(KIND_LOWER_MSG[kind]), err)
	}
	app.selected = clamp(app.selected, 0, max(len(app.presets[app.kind]) - 1, 0))
}

// Switch Output/Input and start the select on that kind's active preset.
switch_kind :: proc(app: ^App, kind: Kind) {
	if kind != app.kind do app.status = "" // a message about the other tab would be misleading here
	app.kind, app.open, app.scroll = kind, false, 0
	app.selected = max(index_of(app.presets[kind], app.active[kind]), 0)
}

// Type-ahead: the next name after `from` (wrapping) that starts with c, ignoring case; -1 if none.
next_match :: proc(list: []string, from: int, c: rune) -> int {
	target := unicode.to_lower(c)
	for step in 1 ..= len(list) {
		i := (from + step) %% len(list)
		first, _ := utf8.decode_rune_in_string(list[i])
		if unicode.to_lower(first) == target do return i
	}
	return -1
}

index_of :: proc(list: []string, s: string) -> int {
	for item, i in list do if item == s do return i
	return -1
}

// Where the open dropdown's options go: under the select, down to the footer.
dropdown_rect :: proc(app: ^App) -> rl.Rectangle {
	y := f32(LIST_Y + SELECT_H + 4)
	max_h := f32(rl.GetScreenHeight() - FOOTER_H - 8) - y
	return {PAD, y, select_width(), min(f32(len(app.presets[app.kind]) * ROW_H), max_h)}
}

select_width :: proc() -> f32 {
	return f32(rl.GetScreenWidth()) - 2 * PAD - PRIMARY_W - 8
}

activate :: proc(app: ^App, name: string) {
	if app.job != nil do return
	app.job = new(Activation)
	app.job.name = strings.clone(name)
	poller_bump(app.poller) // a poll from before the load would show the old preset
	thread.create_and_start_with_data(app.job, proc(job: rawptr) { activation_run((^Activation)(job)) }, self_cleanup = true)
}

check_activation :: proc(app: ^App) {
	job := app.job
	if job == nil || !sync.atomic_load(&job.done) do return
	poller_bump(app.poller) // polls that started during the load may predate it
	apply_engine(app, job.state)
	switch job.result {
	case .Loaded:
		app.activated_at = rl.GetTime()
		app.status = ""
	case .Not_Running:
		set_status(app, true, tr(.Not_Running_Retry))
	case .Failed:
		set_status(app, true, tr(.Load_Failed), job.name)
	}
	delete(job.name)
	free(job)
	app.job = nil
}

// Takes a background poll result: keeps the engine indicator and active preset current.
apply_engine :: proc(app: ^App, state: Engine_State) {
	app.running = state.running
	for kind in Kind {
		delete(app.active[kind])
		app.active[kind] = state.active[kind]
	}
}

start :: proc(app: ^App) {
	p, err := start_easyeffects()
	if err != nil {
		set_status(app, true, tr(.Start_Failed), err)
		return
	}
	app.start_proc, app.starting, app.start_time = p, true, rl.GetTime()
	app.status = ""
}

// While starting: done once the poller sees it running; fails if it exits with an error or takes too long.
check_start :: proc(app: ^App) {
	if !app.starting do return
	if app.running {
		app.starting = false
		set_status(app, false, tr(.Started))
		return
	}
	// A clean exit can mean it handed off to another instance, so only an error code counts as failure.
	if state, err := os.process_wait(app.start_proc, 0); err == nil && state.exited && state.exit_code != 0 {
		app.starting = false
		set_status(app, true, tr(.Start_Exited), state.exit_code)
		return
	}
	if rl.GetTime() - app.start_time > START_TIMEOUT {
		app.starting = false
		set_status(app, true, tr(.Start_Timeout))
	}
}

main :: proc() {
	rl.SetConfigFlags({.WINDOW_RESIZABLE, .MSAA_4X_HINT, .VSYNC_HINT})
	rl.InitWindow(760, 560, "effects_arch")
	defer rl.CloseWindow()
	rl.SetWindowMinSize(560, 400)
	rl.SetTargetFPS(60)
	rl.SetExitKey(.KEY_NULL) // Esc closes the preset dropdown, not the app.

	set_language(load_language())
	poller := new(Poller)
	app := App{poller = poller, activated_at = -100}
	refresh(&app)
	fonts := load_fonts(app.presets)
	apply_engine(&app, read_engine_state()) // once, so the first frame is already right
	switch_kind(&app, .Output)
	thread.create_and_start_with_data(poller, proc(p: rawptr) { poller_run((^Poller)(p)) })

	for !rl.WindowShouldClose() {
		defer free_all(context.temp_allocator)
		if state, ok := poller_take(poller); ok do apply_engine(&app, state)
		check_start(&app)
		check_activation(&app)
		if app.status != "" && !app.status_error && rl.GetTime() - app.status_time > STATUS_SECONDS do app.status = ""
		handle_keys(&app)

		rl.BeginDrawing()
		rl.ClearBackground(BG)
		draw(&app, fonts)
		rl.EndDrawing()
	}
}

handle_keys :: proc(app: ^App) {
	if rl.IsKeyPressed(.TAB) || rl.IsKeyPressed(.LEFT) || rl.IsKeyPressed(.RIGHT) {
		switch_kind(app, app.kind == .Output ? .Input : .Output)
	}
	if rl.IsKeyPressed(.F5) do refresh(app)
	if rl.IsKeyPressed(.ESCAPE) do app.open = false

	n := len(app.presets[app.kind])
	if n == 0 do return
	if rl.IsKeyPressed(.DOWN) || rl.IsKeyPressedRepeat(.DOWN) do app.selected = min(app.selected + 1, n - 1)
	if rl.IsKeyPressed(.UP) || rl.IsKeyPressedRepeat(.UP) do app.selected = max(app.selected - 1, 0)
	// In the open list Enter only picks, like a click; on the closed select it activates.
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.KP_ENTER) {
		name := app.presets[app.kind][app.selected]
		if app.open do app.open = false
		else if app.running && name != app.active[app.kind] do activate(app, name)
	}
	moved := false
	for c := rl.GetCharPressed(); c != 0; c = rl.GetCharPressed() {
		if i := next_match(app.presets[app.kind], app.selected, c); i >= 0 {
			app.selected, moved = i, true
		}
	}

	// Keep the keyboard selection visible in the open dropdown.
	if moved || rl.IsKeyPressed(.DOWN) || rl.IsKeyPressed(.UP) || rl.IsKeyPressedRepeat(.DOWN) || rl.IsKeyPressedRepeat(.UP) {
		view_h := dropdown_rect(app).height
		top := f32(app.selected * ROW_H)
		if top < app.scroll do app.scroll = top
		if top + ROW_H > app.scroll + view_h do app.scroll = top + ROW_H - view_h
	}
}

draw :: proc(app: ^App, fonts: Fonts) {
	w := f32(rl.GetScreenWidth())
	h := f32(rl.GetScreenHeight())

	// Header
	text(fonts.title, tr(.Title), {PAD, PAD}, TEXT)
	engine := tr(app.running ? .Engine_Running : .Engine_Stopped)
	engine_w := rl.MeasureTextEx(fonts.small, cstr(engine), f32(fonts.small.baseSize), 0).x
	dot := app.running ? ACCENT : ERROR
	rl.DrawCircleV({w - PAD - engine_w - 12, PAD + 15}, 4, dot)
	text(fonts.small, engine, {w - PAD - engine_w, PAD + 7}, MUTED)

	// Output / Input switch and refresh
	for kind, i in Kind {
		label := tr(KIND_MSG[kind])
		if button(fonts.body, {PAD + f32(i) * 110, 84, 110, 32}, label, selected = kind == app.kind) && kind != app.kind {
			switch_kind(app, kind)
		}
	}
	if button(fonts.body, {w - PAD - 110, 84, 110, 32}, tr(.Refresh)) {
		refresh(app)
		set_status(app, false, tr(.Refreshed))
	}
	// Cycles System -> English -> Spanish and remembers the choice.
	lang_label := fmt.tprintf("%s: %s", tr(.Language), language_label(language))
	if button(fonts.body, {w - PAD - 110 - 8 - 160, 84, 160, 32}, lang_label) {
		next := Language_Setting((int(language) + 1) % len(Language_Setting))
		set_language(next)
		if err := save_language(next); err != nil do set_status(app, true, tr(.Language_Save_Failed), err)
		else do set_status(app, false, tr(.Language_Saved))
	}

	// Preset select, Activate button and the active preset.
	presets := app.presets[app.kind]
	active := app.active[app.kind]

	if len(presets) == 0 {
		app.open = false
		text(fonts.body, fmt.tprintf(tr(.No_Presets), tr(KIND_LOWER_MSG[app.kind])), {PAD, LIST_Y + 24}, TEXT)
		text(fonts.small, tr(.No_Presets_Hint), {PAD, LIST_Y + 52}, MUTED)
	} else {
		mouse := rl.GetMousePosition()
		box := rl.Rectangle{PAD, LIST_Y, select_width(), SELECT_H}
		list := dropdown_rect(app)
		name := presets[app.selected]

		// Closed select: the chosen preset, an "Active" tag if it's the one loaded, and a chevron.
		box_hover := !app.open && rl.CheckCollisionPointRec(mouse, box)
		rl.DrawRectangleRounded(box, 0.2, 6, box_hover ? ROW_HOVER : FIELD)
		rl.DrawRectangleRoundedLinesEx(box, 0.2, 6, 1, app.open || box_hover ? ACCENT : LINE)
		tag_w := measure(fonts.small, tr(.Active)) + 24 // dot + gap before the name
		name_w := box.width - 14 - 36 - (name == active ? tag_w : 8)
		text(fonts.body, fit(fonts.body, name, name_w), {box.x + 14, box.y + (SELECT_H - f32(fonts.body.baseSize)) / 2}, TEXT)
		cx, cy := box.x + box.width - 20, box.y + SELECT_H / 2
		if app.open do rl.DrawTriangle({cx - 5, cy + 3}, {cx + 5, cy + 3}, {cx, cy - 3}, MUTED)
		else do rl.DrawTriangle({cx - 5, cy - 3}, {cx, cy + 3}, {cx + 5, cy - 3}, MUTED)
		if name == active do active_tag(fonts.small, box.x + box.width - 36, box.y, SELECT_H)

		// Toggle on release over the box, like the buttons; a press elsewhere closes it.
		if rl.IsMouseButtonReleased(.LEFT) && rl.CheckCollisionPointRec(mouse, box) {
			app.open = !app.open
			if app.open do app.scroll = clamp(f32(app.selected * ROW_H) - list.height / 2, 0, max(f32(len(presets) * ROW_H) - list.height, 0))
		} else if app.open && rl.IsMouseButtonPressed(.LEFT) && !rl.CheckCollisionPointRec(mouse, box) && !rl.CheckCollisionPointRec(mouse, list) {
			app.open = false
		}

		// Activate, or Start while EasyEffects is down. Disabled while the dropdown is open,
		// so a click meant for an option can't hit it.
		// Accent-filled only when there's something to do; "Active" when the selection is already loaded.
		primary := rl.Rectangle{w - PAD - PRIMARY_W, LIST_Y, PRIMARY_W, SELECT_H}
		switch {
		case app.job != nil:
			button(fonts.body, primary, tr(.Activating), enabled = false)
		case app.starting:
			button(fonts.body, primary, tr(.Starting_Short), enabled = false)
		case !app.running:
			if button(fonts.body, primary, tr(.Start), enabled = !app.open, primary = true) do start(app)
		case name == active:
			button(fonts.body, primary, tr(.Active), enabled = false)
		case:
			if button(fonts.body, primary, tr(.Activate), enabled = !app.open, primary = true) do activate(app, name)
		}

		// What EasyEffects has loaded right now.
		status_y := f32(LIST_Y + SELECT_H + 20)
		dot_center := rl.Vector2{PAD + 4, status_y + f32(fonts.body.baseSize) / 2}
		if app.starting {
			rl.DrawCircleV(dot_center, 4, MUTED)
			text(fonts.body, tr(.Starting), {PAD + 16, status_y}, MUTED)
		} else if !app.running {
			rl.DrawCircleV(dot_center, 4, ERROR)
			text(fonts.body, tr(.Unknown_Active), {PAD + 16, status_y}, MUTED)
		} else if active != "" {
			rl.DrawCircleV({PAD + 4, status_y + f32(fonts.body.baseSize) / 2}, 4, ACCENT)
			// Accent for a moment after a load, so the result shows where the user is looking.
			just := rl.GetTime() - app.activated_at < 2.5
			// Kept to the select's width, so the open dropdown fully covers it.
			line := fit(fonts.body, fmt.tprintf(tr(.Active_Preset), active), box.width - 16)
			text(fonts.body, line, {PAD + 16, status_y}, just ? ACCENT : TEXT)
		} else {
			text(fonts.body, tr(.No_Active), {PAD, status_y}, MUTED)
		}

		// Open dropdown, drawn last so it covers the line above.
		if app.open {
			in_list := rl.CheckCollisionPointRec(mouse, list)
			if in_list do app.scroll -= rl.GetMouseWheelMove() * ROW_H
			app.scroll = clamp(app.scroll, 0, max(f32(len(presets) * ROW_H) - list.height, 0))

			rl.DrawRectangleRec(list, FIELD)
			rl.BeginScissorMode(i32(list.x), i32(list.y), i32(list.width), i32(list.height))
			for item, i in presets {
				row := rl.Rectangle{list.x, list.y + f32(i * ROW_H) - app.scroll, list.width, ROW_H}
				if row.y + row.height < list.y || row.y > list.y + list.height do continue
				hovered := in_list && rl.CheckCollisionPointRec(mouse, row)

				if i == app.selected {
					rl.DrawRectangleRec(row, ROW_SELECTED)
					rl.DrawRectangleRec({row.x, row.y, 3, row.height}, MUTED)
				} else if hovered {
					rl.DrawRectangleRec(row, ROW_HOVER)
				}
				item_w := row.width - 14 - 36 - (item == active ? tag_w : 8)
				text(fonts.body, fit(fonts.body, item, item_w), {row.x + 14, row.y + (ROW_H - f32(fonts.body.baseSize)) / 2}, TEXT)
				// Same right edge as the tag in the select, so the two line up.
				if item == active do active_tag(fonts.small, row.x + row.width - 36, row.y, ROW_H)

				if hovered && rl.IsMouseButtonReleased(.LEFT) {
					app.selected = i
					app.open = false
				}
			}
			rl.EndScissorMode()

			// Scrollbar thumb, only when some options are out of view.
			content_h := f32(len(presets) * ROW_H)
			if content_h > list.height {
				thumb_h := max(list.height * list.height / content_h, 24)
				thumb_y := list.y + (list.height - thumb_h) * app.scroll / (content_h - list.height)
				rl.DrawRectangleRounded({list.x + list.width - 7, thumb_y + 3, 4, thumb_h - 6}, 1, 4, MUTED)
			}
			rl.DrawRectangleLinesEx(list, 1, LINE)
		}
	}

	// Footer: last action result, or the keyboard hint.
	rl.DrawLineV({PAD, h - FOOTER_H}, {w - PAD, h - FOOTER_H}, DIVIDER)
	footer := app.status if app.status != "" else tr(.Keys_Hint)
	text(fonts.small, fit(fonts.small, footer, w - 2 * PAD), {PAD, h - FOOTER_H + 16}, app.status_error ? ERROR : MUTED)
}

// Green dot + "Active", right-aligned to right_x and centered in a row of height row_h.
active_tag :: proc(font: rl.Font, right_x, y, row_h: f32) {
	label_w := rl.MeasureTextEx(font, cstr(tr(.Active)), f32(font.baseSize), 0).x
	rl.DrawCircleV({right_x - label_w - 12, y + row_h / 2}, 4, ACCENT)
	text(font, tr(.Active), {right_x - label_w, y + (row_h - f32(font.baseSize)) / 2}, ACCENT)
}

cstr :: proc(s: string) -> cstring {
	return strings.clone_to_cstring(s, context.temp_allocator)
}

measure :: proc(font: rl.Font, s: string) -> f32 {
	return rl.MeasureTextEx(font, cstr(s), f32(font.baseSize), 0).x
}

// s, or as much of it as fits in max_w followed by "..." (the fonts have no "…" glyph).
fit :: proc(font: rl.Font, s: string, max_w: f32) -> string {
	if measure(font, s) <= max_w do return s
	for end := len(s); end > 0; {
		_, size := utf8.decode_last_rune_in_string(s[:end])
		end -= size
		short := fmt.tprintf("%s...", s[:end])
		if measure(font, short) <= max_w do return short
	}
	return "..."
}

text :: proc(font: rl.Font, s: string, pos: rl.Vector2, color: rl.Color) {
	rl.DrawTextEx(font, cstr(s), pos, f32(font.baseSize), 0, color)
}

// shortcut: fonts are rasterized at 1x pixel sizes, so HiDPI screens get them scaled; load at GetWindowScaleDPI() when that matters.
// shortcut: glyphs come from the preset names at startup; a new preset with new characters needs a restart, reload fonts on refresh if that matters.
load_fonts :: proc(presets: [Kind][]string) -> Fonts {
	// Use the desktop's own sans-serif face; fall back to raylib's built-in font.
	state, stdout, _, err := os.process_exec({command = {"fc-match", "-f", "%{file}", "sans-serif"}}, context.temp_allocator)
	path := string(stdout)
	if err != nil || state.exit_code != 0 || !os.exists(path) {
		d := rl.GetFontDefault()
		return {d, d, d}
	}

	// Printable ASCII + Latin-1 (skipping the C1 control range), plus whatever the preset names use
	// (Cyrillic, Greek, ...), when the font has those glyphs.
	codepoints := make([dynamic]rune, context.temp_allocator)
	for c in rune(32) ..< 127 do append(&codepoints, c)
	for c in rune(160) ..< 256 do append(&codepoints, c)
	seen := make(map[rune]bool, context.temp_allocator)
	for list in presets do for name in list do for c in name {
		if c >= 256 && !seen[c] {
			seen[c] = true
			append(&codepoints, c)
		}
	}

	load :: proc(path: string, size: i32, cps: []rune) -> rl.Font {
		f := rl.LoadFontEx(cstr(path), size, raw_data(cps), i32(len(cps)))
		rl.SetTextureFilter(f.texture, .BILINEAR)
		return f
	}
	return {load(path, 30, codepoints[:]), load(path, 18, codepoints[:]), load(path, 15, codepoints[:])}
}

// Immediate-mode button: returns true on the frame the click is released over it.
button :: proc(font: rl.Font, r: rl.Rectangle, label: string, selected := false, enabled := true, primary := false) -> bool {
	hover := enabled && rl.CheckCollisionPointRec(rl.GetMousePosition(), r)
	pressed := hover && rl.IsMouseButtonDown(.LEFT)
	label_color := enabled ? TEXT : MUTED
	roundness := 8 / min(r.width, r.height) // 4px corners at any size

	if primary && enabled {
		bg := ACCENT
		if hover do bg = rl.Color{120, 214, 186, 255}
		if pressed do bg = rl.Color{74, 170, 142, 255}
		rl.DrawRectangleRounded(r, roundness, 6, bg)
		label_color = BG
	} else {
		bg := rl.Color{31, 34, 41, 255}
		if hover do bg = rl.Color{39, 43, 52, 255}
		if selected || pressed do bg = rl.Color{36, 70, 62, 255}
		rl.DrawRectangleRounded(r, roundness, 6, bg)
		rl.DrawRectangleRoundedLinesEx(r, roundness, 6, 1, hover || selected ? ACCENT : LINE)
	}

	size := rl.MeasureTextEx(font, cstr(label), f32(font.baseSize), 0)
	text(font, label, {r.x + (r.width - size.x) / 2, r.y + (r.height - size.y) / 2}, label_color)
	return hover && rl.IsMouseButtonReleased(.LEFT)
}
