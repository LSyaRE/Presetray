package main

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
	data := os.user_data_dir(context.temp_allocator) or_return
	dir := strings.concatenate({data, "/easyeffects/", KIND_NAME[kind]}, context.temp_allocator)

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
