// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// Presetray's recommended presets: the files in presets/, embedded in the binary, and how they're
// added to EasyEffects' folders without ever replacing a preset the user has. RECOMMENDED_LIST must
// name exactly the files in presets/ (a test checks it); tools/gen_recommended_presets.py makes them.

import "base:runtime"
import "core:os"
import "core:strings"

Recommended :: struct {
	name:  string,
	about: Msg, // one line on what it's for
}

// In the order the Recommended screen lists them.
RECOMMENDED_LIST := [Kind][]Recommended {
	.Output = {
		{"Neutral", .About_Neutral},
		{"Bass Boost", .About_Bass_Boost},
		{"Electronic Bass", .About_Electronic_Bass},
		{"Gentle V", .About_Gentle_V},
		{"Warm", .About_Warm},
		{"Bright", .About_Bright},
		{"Low Volume", .About_Low_Volume},
		{"Movie Night", .About_Movie_Night},
		{"Spoken Word", .About_Spoken_Word},
		{"Gaming", .About_Gaming},
		{"Headphone Crossfeed", .About_Headphone_Crossfeed},
		{"Laptop Speakers", .About_Laptop_Speakers},
	},
	.Input = {
		{"Clear Call", .About_Clear_Call},
		{"Podcast Voice", .About_Podcast_Voice},
		{"Stream Chat", .About_Stream_Chat},
		{"Noisy Room", .About_Noisy_Room},
	},
}

RECOMMENDED_FILES := [Kind][]runtime.Load_Directory_File {
	.Output = #load_directory("presets/output"),
	.Input  = #load_directory("presets/input"),
}

// The embedded file of a recommended preset, as EasyEffects reads it.
recommended_data :: proc(kind: Kind, name: string) -> ([]byte, bool) {
	for f in RECOMMENDED_FILES[kind] do if strings.trim_suffix(f.name, ".json") == name do return f.data, true
	return nil, false
}

// The recommended presets of a kind that `existing` doesn't have, case ignored, in list order.
missing_recommended :: proc(kind: Kind, existing: []string, allocator := context.temp_allocator) -> []string {
	missing := make([dynamic]string, allocator)
	for r in RECOMMENDED_LIST[kind] do if !contains_fold(existing, r.name) do append(&missing, r.name)
	return missing[:]
}

// Writes each named preset not in `existing` (case ignored) to dir. A file that turns up on disk
// anyway is left alone; any other error stops and comes back with how many were written.
add_recommended_to :: proc(dir: string, kind: Kind, names: []string, existing: []string) -> (added: int, err: os.Error) {
	for name in names {
		if contains_fold(existing, name) do continue
		data, ok := recommended_data(kind, name)
		if !ok do continue
		switch write_err := write_new_file(dir, name, data); write_err {
		case nil:     added += 1
		case .Exist:
		case:         return added, write_err
		}
	}
	return added, nil
}

add_recommended :: proc(kind: Kind, names: []string, existing: []string) -> (int, os.Error) {
	dir, err := preset_dir(kind)
	if err != nil do return 0, err
	return add_recommended_to(dir, kind, names, existing)
}

// Whether the "Add the recommended presets?" question was asked, answered either way. Kept in
// Presetray's config folder, next to the language.
recommended_asked_in :: proc(dir: string) -> bool {
	return os.exists(strings.concatenate({dir, "/recommended"}, context.temp_allocator))
}

mark_recommended_asked_in :: proc(dir: string) -> os.Error {
	if err := os.make_directory_all(dir); err != nil && err != .Exist do return err
	return os.write_entire_file(strings.concatenate({dir, "/recommended"}, context.temp_allocator), "asked\n")
}

recommended_asked :: proc() -> bool {
	dir, err := presetray_config_dir()
	return err == nil && recommended_asked_in(dir)
}

mark_recommended_asked :: proc() -> os.Error {
	dir := presetray_config_dir() or_return
	return mark_recommended_asked_in(dir)
}

@(private = "file")
presetray_config_dir :: proc() -> (dir: string, err: os.Error) {
	config := os.user_config_dir(context.temp_allocator) or_return
	return strings.concatenate({config, "/presetray"}, context.temp_allocator), nil
}

@(private = "file")
contains_fold :: proc(list: []string, s: string) -> bool {
	for x in list do if strings.equal_fold(x, s) do return true
	return false
}
