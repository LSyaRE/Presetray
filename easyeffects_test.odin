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
