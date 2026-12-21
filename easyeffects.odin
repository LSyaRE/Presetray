package main

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"

Kind :: enum {
	Output,
	Input,
}

KIND_NAME := [Kind]string {
	.Output = "output",
	.Input  = "input",
}

// "Rock.json" -> "Rock"; anything else is not a preset.
preset_name :: proc(filename: string) -> (string, bool) {
	name := strings.trim_suffix(filename, ".json")
	return name, len(name) > 0 && len(name) < len(filename)
}

// Presets are the *.json files EasyEffects keeps in $XDG_DATA_HOME/easyeffects/{output,input}.
list_presets :: proc(kind: Kind, allocator := context.allocator) -> (names: []string, err: os.Error) {
	dir := preset_dir(kind) or_return

	infos, read_err := os.read_directory_by_path(dir, -1, context.temp_allocator)
	if read_err == .Not_Exist do return nil, nil
	if read_err != nil do return nil, read_err

	list := make([dynamic]string, allocator)
	for info in infos {
		if info.type != .Regular do continue
		if name, ok := preset_name(info.name); ok do append(&list, strings.clone(name, allocator))
	}
	slice.sort(list[:])
	return list[:], nil
}

// $XDG_DATA_HOME/easyeffects/<output|input> (temp allocated).
preset_dir :: proc(kind: Kind) -> (dir: string, err: os.Error) {
	data := os.user_data_dir(context.temp_allocator) or_return
	return strings.concatenate({data, "/easyeffects/", KIND_NAME[kind]}, context.temp_allocator), nil
}

// A preset name that stays inside its folder: not empty, no "/", not starting with ".".
valid_preset_name :: proc(name: string) -> bool {
	return name != "" && !strings.contains(name, "/") && !strings.has_prefix(name, ".")
}

// EasyEffects' own most-used order for a kind, from ~/.config/easyeffects/db/easyeffectsrc (temp
// allocated). EasyEffects writes that file lazily, so the order can lag behind the last few loads.
most_used :: proc(kind: Kind) -> []string {
	config, err := os.user_config_dir(context.temp_allocator)
	if err != nil do return nil
	data, read_err := os.read_entire_file(strings.concatenate({config, "/easyeffects/db/easyeffectsrc"}, context.temp_allocator), context.temp_allocator)
	if read_err != nil do return nil
	return parse_most_used(string(data), kind)
}

// The "mostUsedPresets=" line of [StreamOutputs] or [StreamInputs] in a Qt-style INI file.
parse_most_used :: proc(ini: string, kind: Kind) -> []string {
	want := kind == .Output ? "[StreamOutputs]" : "[StreamInputs]"
	in_section := false
	rest := ini
	for raw in strings.split_lines_iterator(&rest) {
		line := strings.trim_space(raw)
		if strings.has_prefix(line, "[") {
			in_section = line == want
			continue
		}
		if !in_section || !strings.has_prefix(line, "mostUsedPresets=") do continue
		value := line[len("mostUsedPresets="):]
		names := make([dynamic]string, context.temp_allocator)
		for item in strings.split_iterator(&value, ",") {
			name := strings.trim(strings.trim_space(item), "\"")
			if name != "" do append(&names, name)
		}
		return names[:]
	}
	return nil
}

// Writes a new preset file atomically: a temporary file in the same folder, then a rename, so
// EasyEffects never sees half a file. Refuses to replace an existing preset.
write_new_preset :: proc(kind: Kind, name: string, data: []byte) -> os.Error {
	dir := preset_dir(kind) or_return
	return write_new_file(dir, name, data)
}

// write_new_preset for any folder, so tests can use a temporary one.
write_new_file :: proc(dir, name: string, data: []byte) -> os.Error {
	if !valid_preset_name(name) do return .Invalid_Path
	if err := os.make_directory_all(dir); err != nil && err != .Exist do return err
	path := strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator)
	// shortcut: exists-then-rename has a tiny window where a file made in between is replaced; fine for a single user.
	if os.exists(path) do return .Exist
	tmp := strings.concatenate({dir, "/.", name, ".json.tmp"}, context.temp_allocator) // not listed: no .json suffix
	if err := os.write_entire_file(tmp, data); err != nil {
		os.remove(tmp)
		return err
	}
	if err := os.rename(tmp, path); err != nil {
		os.remove(tmp)
		return err
	}
	return nil
}

// An empty preset: no effects. EasyEffects fills in its defaults when effects are added.
new_preset :: proc(kind: Kind, name: string) -> os.Error {
	data := fmt.tprintf(`{{"%s": {{"blocklist": [], "plugins_order": []}}}}`, KIND_NAME[kind])
	return write_new_preset(kind, name, transmute([]byte)data)
}

// A byte-for-byte copy under a new name (a preset file doesn't contain its own name).
duplicate_preset :: proc(kind: Kind, from, to: string) -> os.Error {
	dir := preset_dir(kind) or_return
	data := os.read_entire_file(strings.concatenate({dir, "/", from, ".json"}, context.temp_allocator), context.temp_allocator) or_return
	return write_new_preset(kind, to, data)
}

// Moves a preset file to the desktop trash (freedesktop spec, via GLib's `gio trash`), so the file
// manager can restore it. Never deletes in place.
trash_preset :: proc(kind: Kind, name: string) -> bool {
	if !valid_preset_name(name) do return false
	dir, err := preset_dir(kind)
	if err != nil do return false
	path := strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator)
	info, stat_err := os.stat(path, context.temp_allocator)
	if stat_err != nil || info.type != .Regular do return false
	state, _, _, exec_err := os.process_exec({command = {"gio", "trash", "--", path}}, context.temp_allocator)
	return exec_err == nil && state.exit_code == 0
}

// One entry of a preset's "plugins_order": "bass_enhancer#0" -> id "bass_enhancer".
Effect :: struct {
	id:      string,
	enabled: bool, // false when the effect's own "bypass" is true
}

// The effects a preset file contains, in order. `ok` is false if it can't be read or parsed.
preset_effects :: proc(kind: Kind, name: string, allocator := context.allocator) -> (effects: []Effect, ok: bool) {
	dir, err := preset_dir(kind)
	if err != nil do return nil, false
	data, read_err := os.read_entire_file(strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator), context.temp_allocator)
	if read_err != nil do return nil, false
	return parse_preset_effects(data, kind, allocator)
}

// {"output": {"plugins_order": ["bass_enhancer#0", ...], "bass_enhancer#0": {"bypass": false, ...}}}
parse_preset_effects :: proc(data: []byte, kind: Kind, allocator := context.allocator) -> (effects: []Effect, ok: bool) {
	root, err := json.parse(data, allocator = context.temp_allocator)
	if err != nil do return nil, false
	top := root.(json.Object) or_return
	preset := top[KIND_NAME[kind]].(json.Object) or_return
	order := preset["plugins_order"].(json.Array) or_return

	list := make([dynamic]Effect, 0, len(order), allocator)
	for entry in order {
		key := entry.(json.String) or_continue
		id, _, _ := strings.partition(key, "#")
		enabled := true
		if settings, is_obj := preset[key].(json.Object); is_obj {
			if bypass, is_bool := settings["bypass"].(json.Boolean); is_bool do enabled = !bypass
		}
		append(&list, Effect{strings.clone(id, allocator), enabled})
	}
	return list[:], true
}

effects_destroy :: proc(effects: []Effect) {
	for e in effects do delete(e.id)
	delete(effects)
}

// Runs `easyeffects <args>` and returns its trimmed stdout (temp allocated).
// If EasyEffects quits between the running check and this call, the command starts a new
// instance and never returns; `timeout` kills it so nothing hangs or is left behind.
@(private = "file")
easyeffects :: proc(args: ..string) -> (out: string, ok: bool) {
	cmd := slice.concatenate([][]string{{"timeout", "-k", "1", "3", "easyeffects"}, args}, context.temp_allocator)
	state, stdout, _, err := os.process_exec({command = cmd}, context.temp_allocator)
	if err != nil || !state.success || state.exit_code != 0 do return "", false
	return strings.trim_space(string(stdout)), true
}

// Without a running instance `easyeffects -l` would start the full app and block the UI.
easyeffects_running :: proc() -> bool {
	state, _, _, err := os.process_exec({command = {"pgrep", "-x", "easyeffects"}}, context.temp_allocator)
	return err == nil && state.exit_code == 0
}

active_preset :: proc(kind: Kind) -> (string, bool) {
	return easyeffects("-a", KIND_NAME[kind])
}

load_preset :: proc(name: string) -> bool {
	_, ok := easyeffects("-l", name)
	return ok
}

// `easyeffects -b 3` prints 1 when the global bypass is on (effects off) and 2 when it's off.
parse_bypass :: proc(out: string) -> (effects_on: bool, ok: bool) {
	switch out {
	case "1": return false, true
	case "2": return true, true
	}
	return false, false
}

effects_enabled :: proc() -> (effects_on: bool, ok: bool) {
	out := easyeffects("-b", "3") or_return
	return parse_bypass(out)
}

// An explicit value rather than --bypass-toggle, so a double click can't land in the wrong state.
set_effects_enabled :: proc(on: bool) -> bool {
	_, ok := easyeffects("-b", on ? "2" : "1")
	return ok
}

// Starts EasyEffects in the background with its window hidden. The caller owns the handle.
start_easyeffects :: proc() -> (os.Process, os.Error) {
	return os.process_start({command = {"easyeffects", "--service-mode", "--hide-window"}})
}
