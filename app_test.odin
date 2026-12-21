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
