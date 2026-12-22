// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// Drawing toolkit: colours, fonts and the small immediate-mode widgets the view is built from.

import "core:fmt"
import "core:os"
import "core:strings"
import "core:unicode/utf8"
import rl "vendor:raylib"

BG            :: rl.Color{22, 24, 29, 255}
FIELD         :: rl.Color{31, 34, 41, 255} // controls and the open dropdown, a step above BG
ROW_HOVER     :: rl.Color{39, 43, 52, 255}
ROW_SELECTED  :: rl.Color{46, 51, 62, 255} // neutral: selection and focus are never green
LINE          :: rl.Color{96, 103, 118, 255} // control borders, 3.1:1 on BG
DIVIDER       :: rl.Color{48, 53, 64, 255} // decorative rule, no contrast need
TEXT          :: rl.Color{230, 232, 238, 255}
MUTED         :: rl.Color{154, 161, 173, 255}
CLIP_COLOR    :: rl.Color{224, 176, 96, 255} // an equalizer band past the chart's view: not white, which is the focus
ACCENT        :: rl.Color{92, 200, 168, 255} // what is live: loaded in EasyEffects, switched on; and the primary action
ERROR         :: rl.Color{240, 122, 106, 255}

Fonts :: struct {
	title, body, small: rl.Font,
}

// Green dot + "Active", right-aligned to right_x and centered in a row of height row_h.
active_tag :: proc(font: rl.Font, right_x, y, row_h: f32) {
	label_w := measure(font, tr(.Active))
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
// shortcut: glyphs outside the ranges below come from the preset names at startup; a new name in another script (CJK, ...) needs a restart, reload fonts on refresh if that matters.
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
	// Latin Extended-A/B, Greek, Cyrillic and common punctuation (– — ‘ ’ “ ” … € −): names and device
	// descriptions in most European languages, typed after startup too.
	for c in rune(0x100) ..< 0x250 do append(&codepoints, c)
	for c in rune(0x370) ..< 0x500 do append(&codepoints, c)
	for c in rune(0x2010) ..< 0x2028 do append(&codepoints, c)
	append(&codepoints, 0x20AC, 0x2212)
	seen := make(map[rune]bool, context.temp_allocator)
	for list in presets do for name in list do for c in name {
		loaded := c < 0x250 || (c >= 0x370 && c < 0x500) || (c >= 0x2010 && c < 0x2028) || c == 0x20AC || c == 0x2212
		if !loaded && !seen[c] {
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

// Set while a dialog is open, so nothing behind it reacts to the mouse.
input_blocked: bool

// Set while the help is open over a screen, which sets input_blocked for its own dialogs.
help_blocking: bool

// The mouse position widgets react to: far off screen while input is blocked.
mouse :: proc() -> rl.Vector2 {
	return input_blocked || help_blocking ? {-1e6, -1e6} : rl.GetMousePosition()
}

// Draws s word-wrapped to `width`; returns the height used. With draw = false it only measures.
text_wrapped :: proc(font: rl.Font, s: string, pos: rl.Vector2, width: f32, color: rl.Color, draw := true) -> f32 {
	line_h := f32(font.baseSize) * 1.4
	y := pos.y
	line := ""
	rest := s
	for word in strings.split_iterator(&rest, " ") {
		try := word if line == "" else fmt.tprintf("%s %s", line, word)
		if line != "" && measure(font, try) > width {
			if draw do text(font, line, {pos.x, y}, color)
			y += line_h
			line = word
		} else {
			line = try
		}
	}
	if line != "" {
		if draw do text(font, line, {pos.x, y}, color)
		y += line_h
	}
	return y - pos.y
}

// One line of editable text. The caret is a byte offset, always on a rune boundary.
Text_Field :: struct {
	buf:   [128]u8,
	len:   int,
	caret: int,
}

field_text :: proc(f: ^Text_Field) -> string {
	return string(f.buf[:f.len])
}

field_set :: proc(f: ^Text_Field, s: string) {
	f.len, f.caret = 0, 0
	for r in s do field_insert(f, r)
}

field_insert :: proc(f: ^Text_Field, r: rune) {
	bytes, size := utf8.encode_rune(r)
	if f.len + size > len(f.buf) do return
	copy(f.buf[f.caret + size:f.len + size], f.buf[f.caret:f.len])
	copy(f.buf[f.caret:], bytes[:size])
	f.len += size
	f.caret += size
}

field_backspace :: proc(f: ^Text_Field) {
	if f.caret == 0 do return
	_, size := utf8.decode_last_rune(f.buf[:f.caret])
	copy(f.buf[f.caret - size:], f.buf[f.caret:f.len])
	f.caret -= size
	f.len -= size
}

field_delete :: proc(f: ^Text_Field) {
	if f.caret == f.len do return
	_, size := utf8.decode_rune(f.buf[f.caret:f.len])
	copy(f.buf[f.caret:], f.buf[f.caret + size:f.len])
	f.len -= size
}

field_left :: proc(f: ^Text_Field) {
	if f.caret == 0 do return
	_, size := utf8.decode_last_rune(f.buf[:f.caret])
	f.caret -= size
}

field_right :: proc(f: ^Text_Field) {
	if f.caret == f.len do return
	_, size := utf8.decode_rune(f.buf[f.caret:f.len])
	f.caret += size
}

// Typed characters, Backspace/Delete, Left/Right, Home/End, with key repeat.
field_input :: proc(f: ^Text_Field) {
	for c := rl.GetCharPressed(); c != 0; c = rl.GetCharPressed() do field_insert(f, c)
	key :: proc(k: rl.KeyboardKey) -> bool {return rl.IsKeyPressed(k) || rl.IsKeyPressedRepeat(k)}
	if key(.BACKSPACE) do field_backspace(f)
	if key(.DELETE) do field_delete(f)
	if key(.LEFT) do field_left(f)
	if key(.RIGHT) do field_right(f)
	if rl.IsKeyPressed(.HOME) do f.caret = 0
	if rl.IsKeyPressed(.END) do f.caret = f.len
}

// Draws the field, scrolled so the caret stays visible; the caret and accent border only while focused.
// shortcut: no mouse caret placement or selection; add them when a screen has several fields (06).
text_field :: proc(font: rl.Font, r: rl.Rectangle, f: ^Text_Field, placeholder: string, focused := true) {
	rl.DrawRectangleRounded(r, 8 / r.height, 6, BG)
	rl.DrawRectangleRoundedLinesEx(r, 8 / r.height, 6, 1, focused ? TEXT : LINE)
	s := field_text(f)
	y := r.y + (r.height - f32(font.baseSize)) / 2
	inner := r.width - 24
	caret_x := measure(font, s[:f.caret])
	offset := max(caret_x - inner, 0)
	rl.BeginScissorMode(i32(r.x + 10), i32(r.y), i32(inner + 4), i32(r.height))
	if f.len == 0 do text(font, placeholder, {r.x + 12, y}, MUTED)
	else do text(font, s, {r.x + 12 - offset, y}, TEXT)
	if focused && int(rl.GetTime() * 2) % 2 == 0 do rl.DrawRectangleRec({r.x + 12 + caret_x - offset, y, 2, f32(font.baseSize)}, TEXT)
	rl.EndScissorMode()
}

// Which slider the mouse is dragging (an id the caller picks), or -1.
slider_drag := -1

// A horizontal slider: a press on it starts a drag that follows the mouse until release, even
// outside. Returns the value under the mouse while dragging.
slider :: proc(id: int, r: rl.Rectangle, value, lo, hi: f64) -> (new_value: f64, changed: bool) {
	m := mouse()
	if rl.IsMouseButtonPressed(.LEFT) && rl.CheckCollisionPointRec(m, {r.x - 8, r.y - 10, r.width + 16, r.height + 20}) do slider_drag = id
	if slider_drag == id && !rl.IsMouseButtonDown(.LEFT) do slider_drag = -1
	dragging := slider_drag == id && !input_blocked

	t := f32(clamp((value - lo) / (hi - lo), 0, 1))
	cy := r.y + r.height / 2
	rl.DrawRectangleRounded({r.x, cy - 2, r.width, 4}, 1, 4, DIVIDER)
	rl.DrawRectangleRounded({r.x, cy - 2, r.width * t, 4}, 1, 4, ACCENT)
	rl.DrawCircleV({r.x + r.width * t, cy}, dragging ? 9 : 7, dragging ? rl.Color{120, 214, 186, 255} : ACCENT)
	if !dragging do return value, false
	nt := f64(clamp((m.x - r.x) / r.width, 0, 1))
	new_value = lo + nt * (hi - lo)
	return new_value, new_value != value
}

TOGGLE_W :: 36
CHIP_H   :: 24

chip_width :: proc(font: rl.Font, label: string) -> f32 {
	return measure(font, label) + 20
}

// A small label in a rounded box; muted for something switched off, struck through to say so
// without relying on colour. Returns its width.
chip :: proc(font: rl.Font, label: string, pos: rl.Vector2, muted := false, struck := false) -> f32 {
	w := chip_width(font, label)
	r := rl.Rectangle{pos.x, pos.y, w, CHIP_H}
	rl.DrawRectangleRounded(r, 8 / CHIP_H, 6, muted ? FIELD : ROW_HOVER)
	color := muted ? MUTED : TEXT
	text(font, label, {pos.x + 10, pos.y + (CHIP_H - f32(font.baseSize)) / 2}, color)
	if struck do rl.DrawLineEx({pos.x + 8, pos.y + CHIP_H / 2}, {pos.x + w - 8, pos.y + CHIP_H / 2}, 1, MUTED)
	return w
}

// A clickable chip; `current` marks the one in use with an accent border. Returns its width and
// whether it was clicked (released over it) this frame.
chip_button :: proc(font: rl.Font, label: string, pos: rl.Vector2, current := false, enabled := true) -> (w: f32, clicked: bool) {
	w = chip_width(font, label)
	r := rl.Rectangle{pos.x, pos.y, w, CHIP_H}
	hover := enabled && rl.CheckCollisionPointRec(mouse(), r)
	rl.DrawRectangleRounded(r, 8 / CHIP_H, 6, hover ? ROW_SELECTED : FIELD)
	border := LINE
	if current do border = ACCENT
	else if hover do border = MUTED
	rl.DrawRectangleRoundedLinesEx(r, 8 / CHIP_H, 6, 1, border)
	text(font, label, {pos.x + 10, pos.y + (CHIP_H - f32(font.baseSize)) / 2}, enabled ? TEXT : MUTED)
	// Not by colour alone: the one in use also gets a dot.
	if current do rl.DrawCircleV({pos.x + w - 5, pos.y + 5}, 2.5, ACCENT)
	return w, hover && rl.IsMouseButtonReleased(.LEFT)
}

// Switch track + label inside r, vertically centred; returns true on the frame the click is released over it.
toggle :: proc(font: rl.Font, r: rl.Rectangle, label: string, on: bool, enabled := true) -> bool {
	hover := enabled && rl.CheckCollisionPointRec(mouse(), r)
	track := rl.Rectangle{r.x, r.y + (r.height - 20) / 2, TOGGLE_W, 20}
	knob_x := on ? track.x + TOGGLE_W - 10 : track.x + 10
	switch {
	case !enabled:
		rl.DrawRectangleRounded(track, 1, 8, DIVIDER)
		rl.DrawCircleV({knob_x, track.y + 10}, 7, MUTED)
	case on:
		rl.DrawRectangleRounded(track, 1, 8, hover ? rl.Color{120, 214, 186, 255} : ACCENT)
		rl.DrawCircleV({knob_x, track.y + 10}, 7, BG)
	case:
		rl.DrawRectangleRounded(track, 1, 8, FIELD)
		rl.DrawRectangleRoundedLinesEx(track, 1, 8, 1, hover ? ACCENT : LINE)
		rl.DrawCircleV({knob_x, track.y + 10}, 7, MUTED)
	}
	text(font, label, {r.x + TOGGLE_W + 10, r.y + (r.height - f32(font.baseSize)) / 2}, enabled ? TEXT : MUTED)
	return hover && rl.IsMouseButtonReleased(.LEFT)
}

// Immediate-mode button: returns true on the frame the click is released over it.
// `selected` is the on segment of a switch (Output/Input): neutral, since green means "loaded".
// `shortcut` puts the label on the left and the key on the right; `quiet` greys the label ("No rule").
button :: proc(font: rl.Font, r: rl.Rectangle, label: string, selected := false, enabled := true, primary := false, danger := false, shortcut := "", quiet := false, focused := false) -> bool {
	if focused do focus_ring(r)
	hover := enabled && rl.CheckCollisionPointRec(mouse(), r)
	pressed := hover && rl.IsMouseButtonDown(.LEFT)
	label_color := enabled && !quiet ? TEXT : MUTED
	roundness := 8 / min(r.width, r.height) // 4px corners at any size

	if primary && enabled {
		bg := ACCENT
		if hover do bg = rl.Color{120, 214, 186, 255}
		if pressed do bg = rl.Color{74, 170, 142, 255}
		rl.DrawRectangleRounded(r, roundness, 6, bg)
		label_color = BG
	} else if danger && enabled {
		bg := ERROR
		if hover do bg = rl.Color{246, 150, 136, 255}
		if pressed do bg = rl.Color{214, 100, 86, 255}
		rl.DrawRectangleRounded(r, roundness, 6, bg)
		label_color = BG
	} else {
		bg := FIELD
		if hover do bg = ROW_HOVER
		if pressed do bg = ROW_SELECTED
		if selected do bg = rl.Color{60, 66, 80, 255} // filled, so it isn't mistaken for the white focus ring
		rl.DrawRectangleRounded(r, roundness, 6, bg)
		border := LINE
		if hover do border = MUTED
		rl.DrawRectangleRoundedLinesEx(r, roundness, 6, 1, border)
	}

	// The on segment also gets a bar under its label: not told apart by a shade alone.
	if selected do rl.DrawRectangleRec({r.x + 16, r.y + r.height - 5, r.width - 32, 2}, TEXT)
	size := rl.MeasureTextEx(font, cstr(label), f32(font.baseSize), 0)
	if shortcut != "" {
		key_w := measure(font, shortcut)
		text(font, label, {r.x + 12, r.y + (r.height - size.y) / 2}, label_color)
		text(font, shortcut, {r.x + r.width - 12 - key_w, r.y + (r.height - size.y) / 2}, enabled ? MUTED : LINE)
	} else {
		text(font, label, {r.x + (r.width - size.x) / 2, r.y + (r.height - size.y) / 2}, label_color)
	}
	return hover && rl.IsMouseButtonReleased(.LEFT)
}

// The keyboard's focus on a control: a bright ring just outside it (white, not green: green is "live").
focus_ring :: proc(r: rl.Rectangle) {
	ring := rl.Rectangle{r.x - 3, r.y - 3, r.width + 6, r.height + 6}
	rl.DrawRectangleRoundedLinesEx(ring, 10 / min(ring.width, ring.height), 6, 2, TEXT)
}
