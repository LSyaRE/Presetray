// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"
import "core:testing"
import "core:time"

@(test)
test_preset_name :: proc(t: ^testing.T) {
	name, ok := preset_name("Rock.json")
	testing.expect(t, ok && name == "Rock")
	name, ok = preset_name("Mic Clarity.json")
	testing.expect(t, ok && name == "Mic Clarity")
	_, ok = preset_name(".json")
	testing.expect(t, !ok)
	_, ok = preset_name("notes.txt")
	testing.expect(t, !ok)
}

@(test)
test_lang_from_locale :: proc(t: ^testing.T) {
	testing.expect(t, lang_from_locale("es_EC.UTF-8") == .Spanish)
	testing.expect(t, lang_from_locale("es") == .Spanish)
	testing.expect(t, lang_from_locale("es:en") == .Spanish)
	testing.expect(t, lang_from_locale("en_US.UTF-8") == .English)
	testing.expect(t, lang_from_locale("fr_FR.UTF-8") == .English)
	testing.expect(t, lang_from_locale("C") == .English)
	testing.expect(t, lang_from_locale("en:es") == .English)
	testing.expect(t, lang_from_locale("fr:es") == .Spanish)
}

@(test)
test_next_match :: proc(t: ^testing.T) {
	list := []string{"Bass", "bright", "Classical", "Electronic", "Música"}
	testing.expect_value(t, next_match(list, 0, 'b'), 1) // next "b", case-insensitive
	testing.expect_value(t, next_match(list, 1, 'B'), 0) // wraps around
	testing.expect_value(t, next_match(list, 0, 'e'), 3)
	testing.expect_value(t, next_match(list, 0, 'm'), 4) // non-ASCII name
	testing.expect_value(t, next_match(list, 2, 'z'), -1)
}

@(test)
test_update_switch_kind :: proc(t: ^testing.T) {
	app: App
	defer { clear_effects(&app); for &m in app.effects do delete(m) }
	app.presets = {.Output = {"Bass", "Rock"}, .Input = {"Mic", "Voice"}}
	app.active = {.Output = "Rock", .Input = "Voice"}
	set_status(&app, true, "old error")

	update(&app, Switch_Kind{.Input})
	testing.expect_value(t, app.kind, Kind.Input)
	testing.expect_value(t, app.selected, 1) // starts on the active preset
	testing.expect_value(t, app.status, "") // the other tab's message is gone

	set_status(&app, true, "kept")
	update(&app, Switch_Kind{.Input}) // same tab: nothing changes
	testing.expect_value(t, app.status, "kept")
}

@(test)
test_update_select_and_activate_guards :: proc(t: ^testing.T) {
	app: App
	defer { clear_effects(&app); for &m in app.effects do delete(m) }
	app.presets[.Output] = {"Bass", "Rock"}
	app.active[.Output] = "Rock"

	update(&app, Select{1})
	testing.expect_value(t, app.selected, 1)
	update(&app, Select{5}) // out of range: ignored
	testing.expect_value(t, app.selected, 1)

	// None of these may start a load: no thread, no job.
	update(&app, Activate{}) // EasyEffects not running
	testing.expect(t, app.job == nil)
	app.running = true
	update(&app, Activate{}) // the selection is already the active preset
	testing.expect(t, app.job == nil)
}

@(test)
test_parse_bypass :: proc(t: ^testing.T) {
	on, ok := parse_bypass("2")
	testing.expect(t, ok && on)
	on, ok = parse_bypass("1")
	testing.expect(t, ok && !on)
	_, ok = parse_bypass("")
	testing.expect(t, !ok)
	_, ok = parse_bypass("garbage")
	testing.expect(t, !ok)
}

@(test)
test_update_set_effects_guards :: proc(t: ^testing.T) {
	app: App
	defer { clear_effects(&app); for &m in app.effects do delete(m) }
	app.effects_on = true
	update(&app, Set_Effects{false}) // EasyEffects not running
	testing.expect(t, app.job == nil && app.effects_on)

	app.running = true
	update(&app, Set_Effects{true}) // already on
	testing.expect(t, app.job == nil)

	busy: Job
	app.job = &busy
	update(&app, Set_Effects{false}) // another command in progress
	testing.expect(t, app.job == &busy && app.effects_on)
}

@(test)
test_parse_preset_effects :: proc(t: ^testing.T) {
	fixture := `{"output": {"blocklist": [], "plugins_order": ["bass_enhancer#0", "equalizer#0", "limiter#1"],
		"bass_enhancer#0": {"bypass": false, "amount": 6.0}, "equalizer#0": {"bypass": true}, "limiter#1": {}}}`
	effects, ok := parse_preset_effects(transmute([]byte)fixture, .Output)
	defer effects_destroy(effects)
	testing.expect(t, ok)
	testing.expect_value(t, len(effects), 3)
	testing.expect(t, effects[0].key == "bass_enhancer#0" && effects[0].id == "bass_enhancer" && effects[0].enabled)
	testing.expect_value(t, effects[1].enabled, false) // "bypass": true inside the preset
	testing.expect(t, effects[2].id == "limiter" && effects[2].enabled) // instance number dropped, no settings = on

	_, ok = parse_preset_effects(transmute([]byte)fixture, .Input) // wrong kind
	testing.expect(t, !ok)
	_, ok = parse_preset_effects(transmute([]byte)string(`{"output": `), .Output) // malformed
	testing.expect(t, !ok)
}

@(test)
test_effect_label :: proc(t: ^testing.T) {
	set_language(.English)
	testing.expect_value(t, effect_label("bass_enhancer"), "Bass Enhancer")
	testing.expect_value(t, effect_label("new_effect"), "new effect") // unknown: shown as written
	set_language(.Spanish)
	testing.expect_value(t, effect_label("equalizer"), "Ecualizador")
	for id in EFFECT_IDS do testing.expectf(t, effect_description(id) != "", "no Spanish description for %s", id)
	set_language(.English)
	for id in EFFECT_IDS do testing.expectf(t, effect_description(id) != "", "no description for %s", id)
}

@(test)
test_valid_preset_name :: proc(t: ^testing.T) {
	testing.expect(t, valid_preset_name("Bass"))
	testing.expect(t, valid_preset_name("Rock 2 (live)"))
	testing.expect(t, !valid_preset_name(""))
	testing.expect(t, !valid_preset_name("../Bass"))
	testing.expect(t, !valid_preset_name("a/b"))
	testing.expect(t, !valid_preset_name(".hidden"))
	testing.expect(t, !valid_preset_name(".."))
}

@(test)
test_update_delete_guards :: proc(t: ^testing.T) {
	app: App
	defer { clear_effects(&app); for &m in app.effects do delete(m) }
	update(&app, Ask_Delete{}) // no presets: nothing to delete
	testing.expect(t, !app.confirm_delete)

	presets := []string{"Bass"}
	app.presets[.Output] = presets
	defer app.presets[.Output] = nil
	update(&app, Confirm_Delete{}) // without the dialog open, nothing happens
	testing.expect(t, app.status == "")

	update(&app, Ask_Delete{})
	testing.expect(t, app.confirm_delete)
	update(&app, Cancel_Delete{})
	testing.expect(t, !app.confirm_delete)
}

@(test)
test_name_problem_and_unique_name :: proc(t: ^testing.T) {
	existing := []string{"Bass", "Bass copy", "Rock"}
	testing.expect_value(t, name_problem("Jazz", existing), nil)
	testing.expect_value(t, name_problem("  Jazz  ", existing), nil) // trimmed
	testing.expect_value(t, name_problem("   ", existing), Msg.Name_Empty)
	testing.expect_value(t, name_problem("a/b", existing), Msg.Name_Invalid)
	testing.expect_value(t, name_problem("bass", existing), Msg.Name_Taken) // ignoring case
	testing.expect_value(t, unique_name("Rock copy", existing), "Rock copy")
	testing.expect_value(t, unique_name("Bass copy", existing), "Bass copy 2")
}

@(test)
test_text_field_editing :: proc(t: ^testing.T) {
	f: Text_Field
	field_set(&f, "Rck")
	field_left(&f)
	field_left(&f)
	field_insert(&f, 'o')
	testing.expect_value(t, field_text(&f), "Rock")
	field_set(&f, "Año")
	field_left(&f) // over "o"
	field_backspace(&f) // removes the 2-byte "ñ" whole
	testing.expect_value(t, field_text(&f), "Ao")
	field_left(&f)
	field_delete(&f)
	testing.expect_value(t, field_text(&f), "o")
	field_backspace(&f) // at the start: nothing
	testing.expect_value(t, field_text(&f), "o")
	big: Text_Field
	for _ in 0 ..< 200 do field_insert(&big, 'x')
	testing.expect_value(t, big.len, len(big.buf)) // stops when full
}

@(test)
test_write_new_file :: proc(t: ^testing.T) {
	base, _ := os.temp_directory(context.temp_allocator)
	dir, err := os.make_directory_temp(base, "presetray_test_*", context.temp_allocator)
	testing.expect_value(t, err, nil)
	defer os.remove_all(dir)

	testing.expect_value(t, write_new_file(dir, "Test", transmute([]byte)string("first")), nil)
	testing.expect_value(t, write_new_file(dir, "Test", transmute([]byte)string("second")), os.Error(.Exist)) // never overwrites
	testing.expect_value(t, write_new_file(dir, "../Test", transmute([]byte)string("x")), os.Error(.Invalid_Path))
	data, _ := os.read_entire_file(strings.concatenate({dir, "/Test.json"}, context.temp_allocator), context.temp_allocator)
	testing.expect_value(t, string(data), "first")
	infos, _ := os.read_directory_by_path(dir, -1, context.temp_allocator)
	testing.expect_value(t, len(infos), 1) // no temporary file left behind
}

@(test)
test_most_used :: proc(t: ^testing.T) {
	ini := `[Presets]
x=1

[StreamInputs]
mostUsedPresets=Mic Clarity

[StreamOutputs]
mostUsedPresets=Bass, Classical,"Old One",Rock,Electronic,Pop
usedPresets=Bass:16
`
	out := parse_most_used(ini, .Output)
	testing.expect_value(t, len(out), 6)
	testing.expect_value(t, out[1], "Classical") // trimmed
	testing.expect_value(t, out[2], "Old One") // quotes removed
	testing.expect_value(t, parse_most_used(ini, .Input)[0], "Mic Clarity") // section scoping
	testing.expect_value(t, len(parse_most_used("[StreamOutputs]\nother=1\n", .Output)), 0)

	presets := []string{"Bass", "Classical", "Electronic", "Pop", "Rock"}
	kept := existing_most_used(out, presets)
	defer { for s in kept do delete(s); delete(kept) }
	testing.expect_value(t, len(kept), MOST_USED_MAX) // "Old One" no longer exists; capped at 5
	testing.expect_value(t, kept[2], "Rock")
}

@(test)
test_edit_preset_json :: proc(t: ^testing.T) {
	fixture := `{"output": {"blocklist": ["app"], "plugins_order": ["bass_enhancer#0", "limiter#0"],
		"bass_enhancer#0": {"bypass": false, "amount": 6.0, "num": 32, "nested": {"a": [1, 2.5]}},
		"limiter#0": {"bypass": false}}, "extra": "kept"}`
	effects := []Effect{{key = "limiter#0", enabled = true}, {key = "bass_enhancer#0", enabled = false}}
	out, ok := edit_preset_json(transmute([]byte)fixture, .Output, effects)
	testing.expect(t, ok)

	root, err := json.parse(out, parse_integers = true, allocator = context.temp_allocator)
	testing.expect_value(t, err, nil)
	top := root.(json.Object)
	preset := top["output"].(json.Object)
	order := preset["plugins_order"].(json.Array)
	testing.expect_value(t, order[0].(json.String), "limiter#0") // new order
	bass := preset["bass_enhancer#0"].(json.Object)
	testing.expect_value(t, bass["bypass"].(json.Boolean), true) // switched off
	testing.expect_value(t, bass["amount"].(json.Float), 6.0) // the rest kept, types included
	testing.expect_value(t, bass["num"].(json.Integer), 32)
	testing.expect_value(t, bass["nested"].(json.Object)["a"].(json.Array)[1].(json.Float), 2.5)
	testing.expect_value(t, preset["blocklist"].(json.Array)[0].(json.String), "app")
	testing.expect_value(t, top["extra"].(json.String), "kept")

	_, ok = edit_preset_json(transmute([]byte)fixture, .Input, effects) // wrong kind
	testing.expect(t, !ok)
}

@(test)
test_editor_actions :: proc(t: ^testing.T) {
	app: App
	defer { clear_effects(&app); for &m in app.effects do delete(m) }
	update(&app, Toggle_Effect{0}) // not editing: ignored
	testing.expect(t, app.screen == .Main)

	original := make([]Effect, 2)
	original[0] = {key = strings.clone("bass_enhancer#0"), enabled = true}
	original[1] = {key = strings.clone("limiter#0"), enabled = true}
	app.screen = .Editor
	app.editor = {name = strings.clone("Bass"), new_name = strings.clone("Bass"), original = original}
	for e in original do append(&app.editor.effects, Effect{key = strings.clone(e.key), enabled = e.enabled})
	testing.expect(t, !editor_dirty(app.editor))

	update(&app, Move_Effect{0, -1}) // already first
	update(&app, Move_Effect{1, +1}) // already last
	testing.expect(t, !editor_dirty(app.editor))
	update(&app, Move_Effect{0, +1})
	testing.expect_value(t, app.editor.effects[0].key, "limiter#0")
	update(&app, Move_Effect{1, -1}) // back: same as opened
	testing.expect(t, !editor_dirty(app.editor))

	update(&app, Toggle_Effect{1})
	testing.expect(t, editor_dirty(app.editor) && !app.editor.effects[1].enabled)
	update(&app, Close_Editor{}) // unsaved changes: asks first
	testing.expect(t, app.screen == .Editor && app.editor.confirm_discard)
	update(&app, Cancel_Discard{})
	update(&app, Toggle_Effect{1})
	update(&app, Set_Editor_Name{"  Bass  "}) // trimmed: still the same name
	testing.expect(t, !editor_dirty(app.editor))
	update(&app, Close_Editor{}) // nothing changed: closes at once
	testing.expect(t, app.screen == .Main)
}

@(test)
test_add_remove_effects :: proc(t: ^testing.T) {
	fixture := `{"output": {"plugins_order": ["bass_enhancer#0", "limiter#0"],
		"bass_enhancer#0": {"bypass": false, "amount": 6.0}, "limiter#0": {"bypass": false}}}`
	// limiter removed, compressor added switched on
	effects := []Effect{{key = "bass_enhancer#0", enabled = true}, {key = "compressor#0", enabled = true}}
	out, ok := edit_preset_json(transmute([]byte)fixture, .Output, effects)
	testing.expect(t, ok)
	root, _ := json.parse(out, parse_integers = true, allocator = context.temp_allocator)
	preset := root.(json.Object)["output"].(json.Object)
	_, has_limiter := preset["limiter#0"]
	testing.expect(t, !has_limiter) // removed effect loses its settings
	comp := preset["compressor#0"].(json.Object)
	testing.expect_value(t, len(comp), 1)
	testing.expect_value(t, comp["bypass"].(json.Boolean), false) // EasyEffects fills the rest with defaults
	testing.expect_value(t, preset["bass_enhancer#0"].(json.Object)["amount"].(json.Float), 6.0)

	app: App
	defer { clear_effects(&app); for &m in app.effects do delete(m) }
	original := make([]Effect, 1)
	original[0] = {key = strings.clone("compressor#0"), enabled = true}
	app.screen = .Editor
	app.editor = {name = strings.clone("X"), new_name = strings.clone("X"), original = original}
	testing.expect_value(t, new_effect_key(app.editor, "compressor"), "compressor#1") // #0 was removed: not reused
	update(&app, Add_Effect{"limiter"})
	update(&app, Add_Effect{"limiter"})
	testing.expect_value(t, app.editor.effects[1].key, "limiter#1")
	testing.expect_value(t, app.editor.effects[1].id, "limiter")
	testing.expect(t, editor_dirty(app.editor))
	update(&app, Remove_Effect{0})
	update(&app, Remove_Effect{5}) // out of range: ignored
	testing.expect_value(t, len(app.editor.effects), 1)
	update(&app, Close_Editor{discard = true})
}

@(test)
test_effect_params_table :: proc(t: ^testing.T) {
	amount, ok := param_info("bass_enhancer", "amount")
	testing.expect(t, ok)
	testing.expect_value(t, amount, Effect_Param{"bass_enhancer", "amount", .Float, -100, 36, 0, "dB"}) // EasyEffects' kcfg
	testing.expect(t, len(effect_params("limiter")) > 0)
	testing.expect_value(t, len(effect_params("no_such_effect")), 0)
	set_language(.English)
	defer set_language(.English)
	for p in EFFECT_PARAMS {
		testing.expectf(t, p.min < p.max && p.default >= p.min && p.default <= p.max, "%s.%s range", p.effect, p.key)
		testing.expectf(t, param_label(p.key) != p.key, "%s has no label", p.key) // every key has a name
	}
}

@(test)
test_param_values_and_saving :: proc(t: ^testing.T) {
	fixture := `{"output": {"plugins_order": ["bass_enhancer#0", "deesser#0", "equalizer#0"],
		"bass_enhancer#0": {"bypass": false, "amount": 6.0, "floor-active": true},
		"deesser#0": {"bypass": false, "laxity": 32},
		"equalizer#0": {"bypass": false, "num-bands": 32}}}`
	values, ok := parse_param_values(transmute([]byte)fixture, .Output)
	defer { for k in values do delete(k); delete(values) }
	testing.expect(t, ok)
	testing.expect_value(t, values["bass_enhancer#0/amount"], 6.0)
	testing.expect_value(t, values["bass_enhancer#0/floor-active"], 1.0)
	testing.expect_value(t, values["deesser#0/laxity"], 32.0)

	changed := make(map[string]f64)
	defer delete(changed)
	changed["bass_enhancer#0/harmonics"] = 3.25
	changed["deesser#0/laxity"] = 16
	changed["bass_enhancer#0/floor-active"] = 0
	changed["gone#0/x"] = 1
	effects := []Effect{{key = "bass_enhancer#0", id = "bass_enhancer", enabled = true}, {key = "deesser#0", id = "deesser", enabled = true}, {key = "equalizer#0", id = "equalizer", enabled = true}}
	out, edited := edit_preset_json(transmute([]byte)fixture, .Output, effects, changed)
	testing.expect(t, edited)
	root, _ := json.parse(out, parse_integers = true, allocator = context.temp_allocator)
	preset := root.(json.Object)["output"].(json.Object)
	bass := preset["bass_enhancer#0"].(json.Object)
	eq := preset["equalizer#0"].(json.Object)
	deesser := preset["deesser#0"].(json.Object)
	testing.expect_value(t, bass["harmonics"].(json.Float), 3.25) // added
	testing.expect_value(t, bass["amount"].(json.Float), 6.0) // untouched
	testing.expect_value(t, deesser["laxity"].(json.Integer), 16) // Int stays an integer
	testing.expect_value(t, bass["floor-active"].(json.Boolean), false) // Bool as a boolean
	testing.expect_value(t, eq["num-bands"].(json.Integer), 32) // hidden settings are kept
	_, has_gone := preset["gone#0"]
	testing.expect(t, !has_gone) // settings of effects not in the list are ignored
}

@(test)
test_param_input_and_key_step :: proc(t: ^testing.T) {
	for c in ([]struct{s: string, v: f64, ok: bool}{{"6.5", 6.5, true}, {" 6,5 dB", 6.5, true}, {"-12", -12, true}, {"+3", 3, true}, {"abc", 0, false}, {"", 0, false}}) {
		v, ok := parse_param_input(c.s)
		testing.expectf(t, ok == c.ok && (!ok || v == c.v), "%q -> %v %v", c.s, v, ok)
	}
	amount, _ := param_info("bass_enhancer", "amount") // -100..36 dB
	testing.expect_value(t, key_step(amount), 1)
	harmonics, _ := param_info("bass_enhancer", "harmonics") // 0.1..10
	testing.expect_value(t, key_step(harmonics), 0.1)
	laxity, _ := param_info("deesser", "laxity") // Int 1..100
	testing.expect_value(t, key_step(laxity), 1)
	band, _ := param_info("equalizer", "band0-gain") // -36..36 dB
	testing.expect_value(t, key_step(band), 1) // a round step, not 0.7
	// What is shown is what is saved: a typed 6.5 on a whole-dB grid shows as 6.5, not 6. (Read with a
	// point either way: other tests switch the language, and Spanish shows a comma.)
	shown :: proc(p: Effect_Param, v: f64) -> string {
		out, _ := strings.replace_all(format_param(p, v), ",", ".", context.temp_allocator)
		return out
	}
	testing.expect_value(t, shown(amount, 6.5), "6.5")
	testing.expect_value(t, shown(amount, 6), "6")
	testing.expect_value(t, shown(harmonics, 8.5), "8.50")
	testing.expect_value(t, shown(laxity, 15), "15")
}

@(test)
test_set_param :: proc(t: ^testing.T) {
	app: App
	defer { clear_effects(&app); for &m in app.effects do delete(m) }
	app.screen = .Editor
	app.editor = {name = strings.clone("X"), new_name = strings.clone("X")}
	app.editor.values[strings.clone("bass_enhancer#0/amount")] = 6
	append(&app.editor.effects, Effect{key = strings.clone("bass_enhancer#0"), id = "", enabled = true})
	app.editor.original = make([]Effect, 1)
	app.editor.original[0] = {key = strings.clone("bass_enhancer#0"), enabled = true}
	for &e in app.editor.effects do e.id = "bass_enhancer"
	amount, _ := param_info("bass_enhancer", "amount")

	update(&app, Set_Param{"bass_enhancer#0", "amount", 500}) // clamped to the range
	testing.expect_value(t, param_value(app.editor, "bass_enhancer#0", amount), 36.0)
	testing.expect(t, editor_dirty(app.editor))
	update(&app, Set_Param{"bass_enhancer#0", "amount", 6}) // back to the file's value: no change left
	testing.expect_value(t, len(app.editor.changed), 0)
	testing.expect(t, !editor_dirty(app.editor))
	update(&app, Set_Param{"bass_enhancer#0", "no-such-setting", 1}) // unknown: ignored
	testing.expect_value(t, len(app.editor.changed), 0)
	harmonics, _ := param_info("bass_enhancer", "harmonics")
	testing.expect_value(t, param_value(app.editor, "bass_enhancer#0", harmonics), 8.5) // not in the file: default

	// Undo: a drag on one setting is one step; a removal is another; Reset_Effect is one step too.
	update(&app, Set_Param{"bass_enhancer#0", "amount", 10})
	update(&app, Set_Param{"bass_enhancer#0", "amount", 12})
	update(&app, Remove_Effect{0})
	testing.expect_value(t, len(app.editor.effects), 0)
	update(&app, Undo_Editor{})
	testing.expect_value(t, len(app.editor.effects), 1)
	testing.expect_value(t, param_value(app.editor, "bass_enhancer#0", amount), 12.0)
	update(&app, Undo_Editor{})
	testing.expect_value(t, param_value(app.editor, "bass_enhancer#0", amount), 6.0)
	update(&app, Reset_Effect{"bass_enhancer#0"})
	testing.expect_value(t, param_value(app.editor, "bass_enhancer#0", amount), 0.0) // EasyEffects' default
	update(&app, Undo_Editor{})
	testing.expect_value(t, param_value(app.editor, "bass_enhancer#0", amount), 6.0)

	// After listening, every later change counts, even one merged into the same undo step (a drag), so
	// the editor can tell that what plays is behind.
	app.editor.listened = true
	app.editor.heard_changes = app.editor.changes
	testing.expect(t, !listen_behind(app.editor))
	update(&app, Set_Param{"bass_enhancer#0", "amount", 7})
	testing.expect(t, listen_behind(app.editor))
	app.editor.heard_changes = app.editor.changes
	update(&app, Set_Param{"bass_enhancer#0", "amount", 8}) // same setting: no new undo step
	testing.expect(t, listen_behind(app.editor))
	app.editor.listened = false

	// Cancel in the settings dialog takes back only what changed in it, even on a setting changed
	// just before it opened (that drag must not merge with the one in the dialog).
	update(&app, Set_Param{"bass_enhancer#0", "amount", 20})
	update(&app, Mark_Settings{})
	update(&app, Set_Param{"bass_enhancer#0", "amount", 25})
	update(&app, Set_Param{"bass_enhancer#0", "harmonics", 3})
	update(&app, Cancel_Settings{})
	testing.expect_value(t, param_value(app.editor, "bass_enhancer#0", amount), 20.0)
	testing.expect_value(t, param_value(app.editor, "bass_enhancer#0", harmonics), 8.5)
	update(&app, Close_Editor{discard = true})
}

@(test)
test_autoload :: proc(t: ^testing.T) {
	pactl := `[{"name": "alsa_output.analog", "description": "Built-in Audio", "ports": [{"name": "a", "description": "Line Out"}, {"name": "b", "description": "Headphones"}]},
		{"name": "easyeffects_sink", "description": "Easy Effects Sink", "ports": []},
		{"name": "alsa_output.analog.monitor", "description": "Monitor", "ports": []},
		{"name": "bt_headset", "description": "Headset", "ports": []}]`
	devices, ok := parse_pactl_devices(transmute([]byte)pactl)
	testing.expect(t, ok)
	testing.expect_value(t, len(devices), 2) // EasyEffects' own sink and monitors left out
	testing.expect_value(t, devices[0].routes[1], "Headphones")

	rule, parsed := parse_autoload_rule(transmute([]byte)string(`{"device": "alsa_output.analog", "device-description": "Built-in Audio", "device-profile": "Headphones", "preset-name": "Bass"}`))
	testing.expect(t, parsed)
	old := Autoload_Rule{"usb_dac", "USB DAC", "Analog Output", "Rock"}
	rows := autoload_rows(devices, []Autoload_Rule{rule, old})
	testing.expect_value(t, len(rows), 4) // two ports, a device without ports, the unplugged DAC
	testing.expect(t, rows[0].preset == "" && rows[1].preset == "Bass" && rows[1].connected)
	testing.expect(t, rows[2].route == "" && rows[2].device == "bt_headset")
	testing.expect(t, rows[3].preset == "Rock" && !rows[3].connected)

	testing.expect_value(t, autoload_file_name("alsa_output.hdmi", "HDMI / DisplayPort"), "alsa_output.hdmi:HDMI _ DisplayPort") // as EasyEffects names it
}

@(test)
test_tray_menu :: proc(t: ^testing.T) {
	set_language(.English)
	app: App
	out := []string{"Bass", "Rock"}
	inp := []string{"Mic"}
	app.presets[.Output], app.presets[.Input] = out, inp
	app.active[.Output] = "Rock"
	app.running, app.effects_on = true, true
	items := tray_menu(app, false)
	find :: proc(items: []Tray_Item, label: string) -> (Tray_Item, bool) {
		for it in items do if it.label == label do return it, true
		return {}, false
	}
	rock, has_rock := find(items, "Rock")
	testing.expect(t, has_rock && rock.type == .Radio && rock.checked && rock.enabled)
	testing.expect_value(t, rock.command, Tray_Command{kind = .Activate_Preset, preset_kind = .Output, name = "Rock"})
	input, _ := find(items, "Input")
	mic, _ := find(items, "Mic")
	testing.expect(t, input.type == .Submenu && mic.parent == input.id) // input presets in a submenu
	effects, _ := find(items, "Effects on")
	testing.expect(t, effects.checked && effects.command == Tray_Command{kind = .Set_Effects, on = false})
	_, has_start := find(items, "Start EasyEffects")
	testing.expect(t, !has_start)
	testing.expect_value(t, items[len(items) - 1].command.kind, Tray_Command_Kind.Quit)

	app.running = false
	items = tray_menu(app, false)
	testing.expect_value(t, items[0].command.kind, Tray_Command_Kind.Start) // first when EasyEffects is down
	rock, _ = find(items, "Rock")
	testing.expect(t, !rock.enabled)

	many := make([]string, 15, context.temp_allocator)
	for &s, i in many do s = fmt.tprintf("P%d", i)
	app.presets[.Output] = many
	app.running = true
	items = tray_menu(app, false)
	more, has_more := find(items, "More presets...")
	testing.expect(t, has_more && more.command.kind == .Show_Window) // capped at TRAY_MAX_PRESETS
	_, has_last := find(items, "P14")
	testing.expect(t, !has_last)
	app.active[.Output] = "P12"
	items = tray_menu(app, false)
	late, has_late := find(items, "P12")
	testing.expect(t, has_late && late.checked) // the active preset is listed even past the cap

	login, _ := find(tray_menu(app, true), "Start at login")
	testing.expect(t, login.checked && login.command == Tray_Command{kind = .Set_Autostart, on = false})

	icon := tray_icon(22, context.temp_allocator)
	testing.expect_value(t, len(icon), 22 * 22 * 4)
	testing.expect_value(t, icon[(11 * 22 + 6) * 4], 255) // inside the P's stem, ARGB: alpha first
	testing.expect_value(t, icon[0], 0) // transparent corner
}

@(test)
test_recover_listen_backups :: proc(t: ^testing.T) {
	base, _ := os.temp_directory(context.temp_allocator)
	root, err := os.make_directory_temp(base, "presetray_test_*", context.temp_allocator)
	testing.expect_value(t, err, nil)
	defer os.remove_all(root)
	presets := strings.concatenate({root, "/presets"}, context.temp_allocator)
	backups := strings.concatenate({root, "/backups"}, context.temp_allocator)
	bytes :: proc(s: string) -> []byte {return transmute([]byte)s}
	read :: proc(dir, name: string) -> string {
		data, _ := os.read_entire_file(strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator), context.temp_allocator)
		return string(data)
	}

	// Listened and left: the preset was written, then its backup. The original comes back.
	write_new_file(presets, "Heard", bytes("listened"))
	write_new_file(backups, "Heard", bytes("original"))
	// Changed after the listen (the preset is newer than its backup): left alone.
	write_new_file(backups, "Changed", bytes("original"))
	time.sleep(20 * time.Millisecond)
	write_new_file(presets, "Changed", bytes("edited in EasyEffects"))

	restored := recover_backups_in(backups, presets)
	testing.expect_value(t, len(restored), 1)
	testing.expect_value(t, read(presets, "Heard"), "original")
	testing.expect_value(t, read(presets, "Changed"), "edited in EasyEffects")
	left, _ := os.read_directory_by_path(backups, -1, context.temp_allocator)
	testing.expect_value(t, len(left), 0) // every backup is used up
}

@(test)
test_eq_bands :: proc(t: ^testing.T) {
	// Band gains read from the left channel; a preset with 3 bands gets 3 band settings.
	fixture := `{"output": {"plugins_order": ["equalizer#0", "equalizer#1"],
		"equalizer#0": {"bypass": false, "num-bands": 3, "split-channels": false,
			"left": {"band0": {"gain": 1.5, "frequency": 100.0, "q": 2.0}, "band1": {"gain": 0.0}, "band2": {"gain": -4}},
			"right": {"band0": {"gain": 1.5, "frequency": 100.0, "q": 2.0}, "band1": {"gain": 0.0}, "band2": {"gain": -4}}},
		"equalizer#1": {"bypass": false}}}`
	values, ok := parse_param_values(transmute([]byte)fixture, .Output)
	defer { for k in values do delete(k); delete(values) }
	testing.expect(t, ok)
	testing.expect_value(t, values["equalizer#0/band0-gain"], 1.5)
	testing.expect_value(t, values["equalizer#0/band2-gain"], -4.0)
	testing.expect_value(t, values["equalizer#0/band0-frequency"], 100.0)

	e := Editor{values = values}
	testing.expect_value(t, len(editor_params(e, "equalizer#0")), len(effect_params("equalizer")) + 3)
	testing.expect_value(t, len(editor_params(e, "equalizer#1")), len(effect_params("equalizer")) + EQ_MAX_BANDS) // EasyEffects' default count
	testing.expect_value(t, eq_band_frequency(e, "equalizer#0", 0), 100.0)
	curve := eq_curve(values, "equalizer#0", context.temp_allocator) // the main screen's curve
	testing.expect_value(t, len(curve), 3)
	testing.expect_value(t, curve[0], Eq_Band{100, 1.5})
	testing.expect_value(t, curve[1].frequency, EQ_BAND_FREQUENCIES[1]) // not in the file: default
	testing.expect_value(t, len(eq_curve(values, "equalizer#1", context.temp_allocator)), EQ_MAX_BANDS)
	testing.expect_value(t, editor_params(e, "equalizer#0")[len(effect_params("equalizer"))].key, "band0-gain") // after its own settings
	// Split channels: no band rows, so one gain can't overwrite the right channel's curve.
	values["equalizer#0/split-channels"] = 1
	testing.expect_value(t, len(editor_params(e, "equalizer#0")), len(effect_params("equalizer")))
	testing.expect_value(t, eq_band_count(e, "equalizer#0"), 3) // the chart still shows them
	e.changed = make(map[string]f64, context.temp_allocator)
	e.changed["equalizer#0/split-channels"] = 0 // switched off in this edit: still locked until reopened
	testing.expect_value(t, len(editor_params(e, "equalizer#0")), len(effect_params("equalizer")))
	values["equalizer#0/split-channels"] = 0
	testing.expect_value(t, eq_band_frequency(e, "equalizer#1", 0), EQ_BAND_FREQUENCIES[0]) // not in the file: default
	_, unknown := param_info("equalizer", "band32-gain")
	testing.expect(t, !unknown)
	_, other := param_info("bass_enhancer", "band0-gain")
	testing.expect(t, !other)

	// Saving writes both channels and keeps each band's other fields. An equalizer without channels
	// gets every band up to the count, since EasyEffects stops at a missing one.
	changed := make(map[string]f64)
	defer delete(changed)
	changed["equalizer#0/band2-gain"] = 6
	changed["equalizer#1/band1-gain"] = -3
	effects := []Effect{{key = "equalizer#0", id = "equalizer", enabled = true}, {key = "equalizer#1", id = "equalizer", enabled = true}}
	out, edited := edit_preset_json(transmute([]byte)fixture, .Output, effects, changed)
	testing.expect(t, edited)
	root, _ := json.parse(out, parse_integers = true, allocator = context.temp_allocator)
	preset := root.(json.Object)["output"].(json.Object)
	eq0 := preset["equalizer#0"].(json.Object)
	for channel in ([]string{"left", "right"}) {
		bands := eq0[channel].(json.Object)
		testing.expect_value(t, bands["band2"].(json.Object)["gain"].(json.Float), 6.0)
		testing.expect_value(t, bands["band0"].(json.Object)["q"].(json.Float), 2.0) // untouched
		testing.expect_value(t, len(bands), 3)
	}
	_, top_level := eq0["band2-gain"]
	testing.expect(t, !top_level) // not written as a plain setting
	eq1 := preset["equalizer#1"].(json.Object)
	right := eq1["right"].(json.Object)
	testing.expect_value(t, len(right), EQ_MAX_BANDS)
	testing.expect_value(t, right["band1"].(json.Object)["gain"].(json.Float), -3.0)
}

@(test)
test_migrate_config_dir :: proc(t: ^testing.T) {
	base, _ := os.temp_directory(context.temp_allocator)
	config, err := os.make_directory_temp(base, "presetray_test_*", context.temp_allocator)
	testing.expect_value(t, err, nil)
	defer os.remove_all(config)
	path :: proc(config, rel: string) -> string { return strings.concatenate({config, rel}, context.temp_allocator) }

	migrate_config_dir(config) // nothing to move: no error, nothing made
	testing.expect(t, !os.exists(path(config, "/presetray")))

	_ = os.make_directory_all(path(config, "/effects_arch/listening/output"))
	_ = os.write_entire_file(path(config, "/effects_arch/language"), "es")
	migrate_config_dir(config)
	testing.expect(t, !os.exists(path(config, "/effects_arch")))
	testing.expect(t, os.exists(path(config, "/presetray/listening/output")))
	data, _ := os.read_entire_file(path(config, "/presetray/language"), context.temp_allocator)
	testing.expect_value(t, string(data), "es")

	_ = os.make_directory_all(path(config, "/effects_arch"))
	_ = os.write_entire_file(path(config, "/effects_arch/language"), "en")
	migrate_config_dir(config) // presetray already there: left alone
	data, _ = os.read_entire_file(path(config, "/presetray/language"), context.temp_allocator)
	testing.expect_value(t, string(data), "es")
}

@(test)
test_recommended_list_matches_files :: proc(t: ^testing.T) {
	for kind in Kind {
		files := make(map[string]bool, context.temp_allocator)
		for f in RECOMMENDED_FILES[kind] {
			files[f.name] = true
			root, err := json.parse(f.data, allocator = context.temp_allocator)
			testing.expectf(t, err == nil, "%s doesn't parse", f.name)
			obj, ok := root.(json.Object)
			testing.expect(t, ok && len(obj) == 1 && KIND_NAME[kind] in obj, f.name)
		}
		testing.expect_value(t, len(RECOMMENDED_LIST[kind]), len(files))
		for r in RECOMMENDED_LIST[kind] {
			testing.expectf(t, strings.concatenate({r.name, ".json"}, context.temp_allocator) in files, "no file for %s", r.name)
		}
	}
}

@(test)
test_add_recommended :: proc(t: ^testing.T) {
	base, _ := os.temp_directory(context.temp_allocator)
	root, err := os.make_directory_temp(base, "presetray_test_*", context.temp_allocator)
	testing.expect_value(t, err, nil)
	defer os.remove_all(root)
	dir := strings.concatenate({root, "/output"}, context.temp_allocator) // not made yet, as before EasyEffects' first run

	// Neutral.json appears on disk though it isn't in the list the app knows: a write never replaces it.
	testing.expect_value(t, write_new_file(dir, "Neutral", transmute([]byte)string("mine")), nil)
	added, add_err := add_recommended_to(dir, .Output, {"Neutral", "Warm", "Bass Boost"}, {"WARM"})
	testing.expect_value(t, add_err, nil)
	testing.expect_value(t, added, 1)
	want, _ := recommended_data(.Output, "Bass Boost")
	got, _ := os.read_entire_file(strings.concatenate({dir, "/Bass Boost.json"}, context.temp_allocator), context.temp_allocator)
	testing.expect(t, slice.equal(got, want)) // byte for byte
	mine, _ := os.read_entire_file(strings.concatenate({dir, "/Neutral.json"}, context.temp_allocator), context.temp_allocator)
	testing.expect_value(t, string(mine), "mine")
	testing.expect(t, !os.exists(strings.concatenate({dir, "/Warm.json"}, context.temp_allocator))) // "WARM" exists, case ignored
}

@(test)
test_add_recommended_unwritable :: proc(t: ^testing.T) {
	base, _ := os.temp_directory(context.temp_allocator)
	root, _ := os.make_directory_temp(base, "presetray_test_*", context.temp_allocator)
	defer os.remove_all(root)
	file := strings.concatenate({root, "/not-a-folder"}, context.temp_allocator)
	_ = os.write_entire_file(file, "x")
	added, err := add_recommended_to(file, .Output, {"Warm"}, nil)
	testing.expect(t, err != nil)
	testing.expect_value(t, added, 0)
}

@(test)
test_missing_recommended :: proc(t: ^testing.T) {
	missing := missing_recommended(.Input, {"clear call", "Other"})
	testing.expect(t, slice.equal(missing, []string{"Podcast Voice", "Stream Chat", "Noisy Room"}))
}

@(test)
test_recommended_flag :: proc(t: ^testing.T) {
	base, _ := os.temp_directory(context.temp_allocator)
	root, _ := os.make_directory_temp(base, "presetray_test_*", context.temp_allocator)
	defer os.remove_all(root)
	dir := strings.concatenate({root, "/presetray"}, context.temp_allocator)
	testing.expect(t, !recommended_asked_in(dir))
	testing.expect_value(t, mark_recommended_asked_in(dir), nil)
	testing.expect(t, recommended_asked_in(dir))
	file := strings.concatenate({root, "/a-file"}, context.temp_allocator)
	_ = os.write_entire_file(file, "x")
	testing.expect(t, mark_recommended_asked_in(file) != nil) // can't be a folder: the error comes back
}

@(test)
test_recommended_start :: proc(t: ^testing.T) {
	empty: [Kind][]string
	install, ask := recommended_start(empty, false)
	testing.expect(t, install == [Kind]bool{.Output = true, .Input = true} && !ask) // a first start with nothing: install, no question

	some := #partial [Kind][]string{.Output = {"Bass"}}
	install, ask = recommended_start(some, false)
	testing.expect(t, install == [Kind]bool{.Output = false, .Input = true} && ask)

	install, ask = recommended_start(some, true) // asked before: nothing, even for the empty kind
	testing.expect(t, install == [Kind]bool{} && !ask)

	all: [dynamic]string
	defer delete(all)
	for r in RECOMMENDED_LIST[.Output] do append(&all, r.name)
	install, ask = recommended_start(#partial [Kind][]string{.Output = all[:]}, false)
	testing.expect(t, install == [Kind]bool{.Output = false, .Input = true} && !ask) // nothing left to offer
}

@(test)
test_recommended_screen :: proc(t: ^testing.T) {
	app: App
	app.kind = .Output
	update(&app, Open_Recommended{})
	testing.expect_value(t, app.screen, Screen.Recommended)
	testing.expect_value(t, app.recommended_kind, Kind.Output)
	update(&app, Switch_Recommended_Kind{.Input})
	testing.expect_value(t, app.recommended_kind, Kind.Input)
	update(&app, Close_Recommended{})
	testing.expect_value(t, app.screen, Screen.Main)

	app.screen = .Editor
	update(&app, Open_Recommended{})
	testing.expect_value(t, app.screen, Screen.Editor) // only from the main screen
}

@(test)
test_recommended_dialog_blocks_main_actions :: proc(t: ^testing.T) {
	app: App
	app.presets[.Output] = {"Bass"}
	app.ask_recommended = true
	update(&app, Ask_Delete{})
	testing.expect(t, !app.confirm_delete) // the question is answered first
	update(&app, Ask_Name{.New})
	testing.expect_value(t, app.name_dialog, Name_Dialog.None)
}

@(test)
test_footer_has_room :: proc(t: ^testing.T) {
	testing.expect(t, footer_has_room(310, 0, 107)) // no status: the button shows
	testing.expect(t, !footer_has_room(300, 211, 107)) // a status that wouldn't fit beside it wins
	testing.expect(t, footer_has_room(500, 211, 107)) // a wide window has room for both
}

@(test)
test_add_missing_recommended_reports :: proc(t: ^testing.T) {
	base, _ := os.temp_directory(context.temp_allocator)
	root, _ := os.make_directory_temp(base, "presetray_test_*", context.temp_allocator)
	defer os.remove_all(root)
	dirs := [Kind]string{.Output = strings.concatenate({root, "/output"}, context.temp_allocator), .Input = strings.concatenate({root, "/input"}, context.temp_allocator)}
	app: App
	defer for kind in Kind do delete(app.presets[kind])
	set_status(&app, false, "Added Presetray's recommended presets") // what the first start said a moment ago
	add_missing_recommended(&app, dirs)
	want := len(RECOMMENDED_LIST[.Output]) + len(RECOMMENDED_LIST[.Input])
	// A fresh report with the count, not the old line (checked without the words: other tests switch the language).
	testing.expect(t, app.status != "Added Presetray's recommended presets" && strings.contains(app.status, fmt.tprint(want)))
	testing.expect(t, !app.status_error)
}
