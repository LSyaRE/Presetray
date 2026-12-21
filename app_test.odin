package main

import "core:testing"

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
	testing.expect_value(t, effects[0], Effect{"bass_enhancer", true})
	testing.expect_value(t, effects[1].enabled, false) // "bypass": true inside the preset
	testing.expect_value(t, effects[2], Effect{"limiter", true}) // instance number dropped, no settings = on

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
	set_language(.English)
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
