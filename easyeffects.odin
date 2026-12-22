// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

import "core:encoding/json"
import "core:fmt"
import "core:math"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"
import "core:time"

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
	// Case-insensitive, as file managers sort: "calbo" between "Bass" and "Classical", not after "Voz".
	slice.sort_by(list[:], proc(a, b: string) -> bool {
		la, lb := strings.to_lower(a, context.temp_allocator), strings.to_lower(b, context.temp_allocator)
		return la < lb || (la == lb && a < b)
	})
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

// write_new_preset for any folder, so tests can use a temporary one. With replace, an existing file
// is swapped for the new one in a single rename (used to save an edit).
write_new_file :: proc(dir, name: string, data: []byte, replace := false) -> os.Error {
	if !valid_preset_name(name) do return .Invalid_Path
	if err := os.make_directory_all(dir); err != nil && err != .Exist do return err
	path := strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator)
	// shortcut: exists-then-rename has a tiny window where a file made in between is replaced; fine for a single user.
	if !replace && os.exists(path) do return .Exist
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

// A preset file's bytes, as they are on disk (kept by the editor to undo "Apply and listen").
read_preset_file :: proc(kind: Kind, name: string, allocator := context.allocator) -> ([]byte, bool) {
	dir, err := preset_dir(kind)
	if err != nil do return nil, false
	data, read_err := os.read_entire_file(strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator), allocator)
	return data, read_err == nil
}

// Puts a preset file back to `data`, in one rename like any save.
restore_preset_file :: proc(kind: Kind, name: string, data: []byte) -> os.Error {
	dir := preset_dir(kind) or_return
	return write_new_file(dir, name, data, replace = true)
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

// The settings stored in a preset file; see parse_param_values.
preset_param_values :: proc(kind: Kind, name: string) -> (map[string]f64, bool) {
	dir, err := preset_dir(kind)
	if err != nil do return nil, false
	data, read_err := os.read_entire_file(strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator), context.temp_allocator)
	if read_err != nil do return nil, false
	return parse_param_values(data, kind)
}

// One autoload rule: when this device plays through this route, EasyEffects loads the preset.
// Stored by EasyEffects as autoload/<kind>/<device>:<route>.json (see presets_autoload_manager.cpp).
Autoload_Rule :: struct {
	device:      string, // device name, as in Audio_Device
	description: string,
	route:       string, // "device-profile" in the file: the port description
	preset:      string,
}

autoload_dir :: proc(kind: Kind) -> (dir: string, err: os.Error) {
	data := os.user_data_dir(context.temp_allocator) or_return
	return strings.concatenate({data, "/easyeffects/autoload/", KIND_NAME[kind]}, context.temp_allocator), nil
}

// The file name EasyEffects uses for a rule, without ".json". PipeWire can put "/" in a route.
autoload_file_name :: proc(device, route: string) -> string {
	safe, _ := strings.replace_all(route, "/", "_", context.temp_allocator)
	return strings.concatenate({device, ":", safe}, context.temp_allocator)
}

// Every rule of a kind (temp allocated); files that aren't valid rules are skipped.
list_autoload_rules :: proc(kind: Kind) -> []Autoload_Rule {
	dir, err := autoload_dir(kind)
	if err != nil do return nil
	infos, read_err := os.read_directory_by_path(dir, -1, context.temp_allocator)
	if read_err != nil do return nil
	rules := make([dynamic]Autoload_Rule, context.temp_allocator)
	for info in infos {
		if info.type != .Regular || !strings.has_suffix(info.name, ".json") do continue
		data, file_err := os.read_entire_file(strings.concatenate({dir, "/", info.name}, context.temp_allocator), context.temp_allocator)
		if file_err != nil do continue
		if rule, ok := parse_autoload_rule(data); ok do append(&rules, rule)
	}
	return rules[:]
}

parse_autoload_rule :: proc(data: []byte) -> (rule: Autoload_Rule, ok: bool) {
	root, err := json.parse(data, allocator = context.temp_allocator)
	if err != nil do return {}, false
	obj := root.(json.Object) or_return
	rule.device = obj["device"].(json.String) or_return
	rule.preset = obj["preset-name"].(json.String) or_return
	rule.route, _ = obj["device-profile"].(json.String)
	rule.description, _ = obj["device-description"].(json.String)
	return rule, true
}

// Writes (or replaces) a rule in EasyEffects' format. EasyEffects reads the file when the device
// connects or changes route, so the rule takes effect without restarting it.
write_autoload_rule :: proc(kind: Kind, rule: Autoload_Rule) -> os.Error {
	dir := autoload_dir(kind) or_return
	obj := make(json.Object, allocator = context.temp_allocator)
	obj["device"] = json.String(rule.device)
	obj["device-description"] = json.String(rule.description)
	obj["device-profile"] = json.String(rule.route)
	obj["preset-name"] = json.String(rule.preset)
	data, err := json.marshal(json.Value(obj), {pretty = true, use_spaces = true, spaces = 4, sort_maps_by_key = true}, context.temp_allocator)
	if err != nil do return .Invalid_File
	return write_new_file(dir, autoload_file_name(rule.device, rule.route), data, replace = true)
}

// Moves a rule's file to the trash, like a deleted preset.
trash_autoload_rule :: proc(kind: Kind, device, route: string) -> bool {
	dir, err := autoload_dir(kind)
	if err != nil do return false
	path := strings.concatenate({dir, "/", autoload_file_name(device, route), ".json"}, context.temp_allocator)
	state, _, _, exec_err := os.process_exec({command = {"gio", "trash", "--", path}}, context.temp_allocator)
	return exec_err == nil && state.exit_code == 0
}

// When the preset file last changed, to notice edits made elsewhere while the editor is open.
// "Apply and listen" writes the edit over the real preset. A copy of the original also goes to disk,
// so a crash, kill or logout before Save or Cancel can't leave the preset changed for good.
listen_backup_dir :: proc(kind: Kind) -> (dir: string, err: os.Error) {
	config := os.user_config_dir(context.temp_allocator) or_return
	return strings.concatenate({config, "/effects_arch/listening/", KIND_NAME[kind]}, context.temp_allocator), nil
}

save_listen_backup :: proc(kind: Kind, name: string, data: []byte) -> os.Error {
	dir := listen_backup_dir(kind) or_return
	return write_new_file(dir, name, data, replace = true)
}

drop_listen_backup :: proc(kind: Kind, name: string) {
	dir, err := listen_backup_dir(kind)
	if err == nil do os.remove(strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator))
}

// At startup: puts back presets left changed by a listen the app never finished. The backup is written
// after each listen, so a preset newer than its backup was changed since (by EasyEffects, say) and is
// left alone. Returns the presets put back (temp allocated).
recover_listen_backups :: proc(kind: Kind) -> []string {
	backups, err := listen_backup_dir(kind)
	if err != nil do return nil
	presets, perr := preset_dir(kind)
	if perr != nil do return nil
	return recover_backups_in(backups, presets)
}

recover_backups_in :: proc(backups, presets: string) -> []string {
	restored := make([dynamic]string, context.temp_allocator)
	entries, read_err := os.read_all_directory_by_path(backups, context.temp_allocator)
	if read_err != nil do return nil
	for entry in entries {
		name := preset_name(entry.name) or_continue
		data, rerr := os.read_entire_file(entry.fullpath, context.temp_allocator)
		preset, serr := os.stat(strings.concatenate({presets, "/", name, ".json"}, context.temp_allocator), context.temp_allocator)
		if rerr == nil && (serr != nil || time.diff(preset.modification_time, entry.modification_time) >= 0) {
			if write_new_file(presets, name, data, replace = true) != nil do continue // keep the backup for next time
			append(&restored, name)
		}
		os.remove(entry.fullpath)
	}
	return restored[:]
}

preset_mtime :: proc(kind: Kind, name: string) -> (time.Time, bool) {
	dir, err := preset_dir(kind)
	if err != nil do return {}, false
	info, stat_err := os.stat(strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator), context.temp_allocator)
	if stat_err != nil do return {}, false
	return info.modification_time, true
}

// Effects EasyEffects 8.3 can load from a preset, by JSON id. Checked against the strings in its
// binary; output_level and spectrum are internal and can't be added.
EFFECT_IDS := [?]string {
	"autogain", "autotune", "bass_enhancer", "bass_loudness", "compressor", "convolver", "crossfeed",
	"crosstalk_canceller", "crusher", "crystalizer", "deepfilternet", "deesser", "delay", "echo_canceller",
	"equalizer", "exciter", "expander", "filter", "gate", "harmonizer", "level_meter", "limiter", "loudness",
	"maximizer", "midside_equalizer", "multiband_compressor", "multiband_gate", "pitch", "reverb",
	"rnnoise", "speex", "stereo_tools", "voice_suppressor",
}

Param_Type :: enum {
	Float,
	Int,
	Bool, // 0 or 1
}

// One setting an effect reads from a preset, with EasyEffects' own range and default. The table,
// EFFECT_PARAMS, is generated from EasyEffects' sources by tools/gen_effect_params.py.
Effect_Param :: struct {
	effect:            string, // effect id: "bass_enhancer"
	key:               string, // JSON key: "amount"
	type:              Param_Type,
	min, max, default: f64,
	unit:              string, // as EasyEffects shows it after the value: "dB", "Hz", "ms"; "" for none
}

// The settings of one effect id, in EasyEffects' order (rows are grouped by effect).
effect_params :: proc(id: string) -> []Effect_Param {
	start := -1
	for p, i in EFFECT_PARAMS {
		if p.effect == id && start < 0 do start = i
		if p.effect != id && start >= 0 do return EFFECT_PARAMS[start:i]
	}
	return EFFECT_PARAMS[start:] if start >= 0 else nil
}

param_info :: proc(id, key: string) -> (Effect_Param, bool) {
	for p in effect_params(id) do if p.key == key do return p, true
	if _, ok := eq_band(id, key); ok do return {id, key, .Float, EQ_GAIN_MIN, EQ_GAIN_MAX, 0, "dB"}, true
	return {}, false
}

// The equalizer's bands, edited by gain. Each band's gain is a setting like any other, keyed
// "band<n>-gain", so the editor's undo, keys and saving work on it unchanged. In the file it lives in
// "left" and "right" -> "band<n>" -> "gain"; the frequency ("band<n>-frequency" in the values) is shown,
// not edited.
EQ_GAIN_MIN :: -36
EQ_GAIN_MAX :: 36
EQ_MAX_BANDS :: 32

Eq_Band :: struct {
	frequency, gain: f64,
}

// An equalizer's bands (frequency and gain, left channel) from a preset's values, with EasyEffects'
// defaults for anything the file leaves out.
eq_curve :: proc(values: map[string]f64, effect_key: string, allocator := context.allocator) -> []Eq_Band {
	count := EQ_MAX_BANDS
	if v, ok := values[fmt.tprintf("%s/num-bands", effect_key)]; ok do count = clamp(int(v), 1, EQ_MAX_BANDS)
	bands := make([]Eq_Band, count, allocator)
	for &b, n in bands {
		b.frequency = values[fmt.tprintf("%s/band%d-frequency", effect_key, n)] or_else EQ_BAND_FREQUENCIES[n]
		b.gain = values[fmt.tprintf("%s/band%d-gain", effect_key, n)] or_else 0
	}
	return bands
}

// The band number in an equalizer band key such as "band3-gain".
eq_band :: proc(id, key: string) -> (n: int, ok: bool) {
	if id != "equalizer" || !strings.has_prefix(key, "band") || !strings.has_suffix(key, "-gain") do return
	n = strconv.parse_int(key[4:len(key) - 5], 10) or_return
	return n, n >= 0 && n < EQ_MAX_BANDS
}

// The band gain settings of an equalizer with `count` bands (temp allocated).
eq_band_params :: proc(count: int) -> []Effect_Param {
	out := make([]Effect_Param, clamp(count, 0, EQ_MAX_BANDS), context.temp_allocator)
	for &p, n in out do p = {"equalizer", fmt.tprintf("band%d-gain", n), .Float, EQ_GAIN_MIN, EQ_GAIN_MAX, 0, "dB"}
	return out
}

// Every number and boolean set in a preset's effect objects, keyed "<effect key>/<setting>"
// ("bass_enhancer#0/amount"), booleans as 0 or 1. Keys are allocated with `allocator`.
parse_param_values :: proc(data: []byte, kind: Kind, allocator := context.allocator) -> (values: map[string]f64, ok: bool) {
	root, err := json.parse(data, parse_integers = true, allocator = context.temp_allocator)
	if err != nil do return nil, false
	top := root.(json.Object) or_return
	preset := top[KIND_NAME[kind]].(json.Object) or_return
	values = make(map[string]f64, allocator = allocator)
	number :: proc(value: json.Value) -> (f64, bool) {
		#partial switch x in value {
		case json.Float:   return x, true
		case json.Integer: return f64(x), true
		case json.Boolean: return x ? 1 : 0, true
		}
		return 0, false
	}
	for effect_key, v in preset {
		settings := v.(json.Object) or_continue
		for param, value in settings {
			n := number(value) or_continue
			values[strings.concatenate({effect_key, "/", param}, allocator)] = n
		}
		// Equalizer bands, from the left channel (the right one is the same unless channels are split).
		left := settings["left"].(json.Object) or_continue
		for band, bv in left {
			fields := bv.(json.Object) or_continue
			if g, ok := number(fields["gain"]); ok do values[strings.concatenate({effect_key, "/", band, "-gain"}, allocator)] = g
			if f, ok := number(fields["frequency"]); ok do values[strings.concatenate({effect_key, "/", band, "-frequency"}, allocator)] = f
		}
	}
	return values, true
}

// A preset file with a new effect list, order and on/off states (temp allocated). Every other key and
// value is kept, number types included; only the order of keys changes (they come out sorted), which
// EasyEffects doesn't mind. Removed effects lose their settings object; added ones get only
// {"bypass": ...}, and EasyEffects fills every other setting with its default when it loads them.
// `params` holds changed settings, keyed like parse_param_values; each is written with its type
// from EFFECT_PARAMS, and those of removed effects are ignored.
// Writes a band's gain into both channels, so it is heard the same on each. EasyEffects reads every band
// below "num-bands" and stops at a missing one, so those are added (empty: it fills in defaults).
@(private = "file")
set_eq_band_gain :: proc(settings: ^json.Object, n: int, gain: f64) {
	count := EQ_MAX_BANDS
	#partial switch c in settings["num-bands"] {
	case json.Integer: count = int(c)
	case json.Float:   count = int(c)
	}
	count = clamp(max(count, n + 1), 1, EQ_MAX_BANDS)
	for channel in ([]string{"left", "right"}) {
		bands, is_obj := settings[channel].(json.Object)
		if !is_obj do bands = make(json.Object)
		for i in 0 ..< count {
			name := fmt.tprintf("band%d", i)
			if _, has := bands[name].(json.Object); !has do bands[name] = make(json.Object)
		}
		name := fmt.tprintf("band%d", n)
		band := bands[name].(json.Object)
		band["gain"] = json.Float(gain)
		bands[name] = band // maps can move when they grow: store the copies back
		settings[channel] = bands
	}
}

edit_preset_json :: proc(data: []byte, kind: Kind, effects: []Effect, params: map[string]f64 = nil) -> (out: []byte, ok: bool) {
	context.allocator = context.temp_allocator
	root, err := json.parse(data, parse_integers = true)
	if err != nil do return nil, false
	top := root.(json.Object) or_return
	preset := top[KIND_NAME[kind]].(json.Object) or_return
	if old, has_order := preset["plugins_order"].(json.Array); has_order {
		for entry in old {
			key := entry.(json.String) or_continue
			kept := false
			for e in effects do if e.key == key do kept = true
			if !kept do delete_key(&preset, key)
		}
	}
	order := make(json.Array, 0, len(effects))
	for e in effects {
		append(&order, json.String(e.key))
		settings, is_obj := preset[e.key].(json.Object)
		if !is_obj do settings = make(json.Object) // EasyEffects stops loading at an effect without one
		settings["bypass"] = json.Boolean(!e.enabled)
		for full_key, value in params {
			effect_key, _, param := strings.partition(full_key, "/")
			if effect_key != e.key do continue
			info := param_info(e.id, param) or_continue
			if n, is_band := eq_band(e.id, param); is_band {
				set_eq_band_gain(&settings, n, value)
				continue
			}
			switch info.type {
			case .Float: settings[param] = json.Float(value)
			case .Int:   settings[param] = json.Integer(i64(math.round(value)))
			case .Bool:  settings[param] = json.Boolean(value != 0)
			}
		}
		preset[e.key] = settings // maps can move when they grow: store the copy back
	}
	preset["plugins_order"] = order
	top[KIND_NAME[kind]] = preset
	bytes, marshal_err := json.marshal(json.Value(top), {pretty = true, use_spaces = true, spaces = 4, sort_maps_by_key = true})
	if marshal_err != nil do return nil, false
	return bytes, true
}

Save_Result :: enum {
	Saved,
	Failed,
	Old_Kept, // renamed: the new file is saved but the old one couldn't go to the trash
}

// Saves an edited preset, renamed if new_name differs. A rename writes the new file first and only
// then moves the old one to the trash, so a failure never loses the preset.
// With keep_old, a new name is a copy: the old file isn't trashed.
save_preset_edit :: proc(kind: Kind, name, new_name: string, effects: []Effect, params: map[string]f64 = nil, keep_old := false) -> (Save_Result, os.Error) {
	dir, err := preset_dir(kind)
	if err != nil do return .Failed, err
	data, read_err := os.read_entire_file(strings.concatenate({dir, "/", name, ".json"}, context.temp_allocator), context.temp_allocator)
	if read_err != nil do return .Failed, read_err
	out, ok := edit_preset_json(data, kind, effects, params)
	if !ok do return .Failed, .Invalid_File
	if new_name == name {
		if write_err := write_new_file(dir, name, out, replace = true); write_err != nil do return .Failed, write_err
		return .Saved, nil
	}
	if write_err := write_new_file(dir, new_name, out); write_err != nil do return .Failed, write_err
	if keep_old do return .Saved, nil
	if !trash_preset(kind, name) do return .Old_Kept, nil
	return .Saved, nil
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

// One entry of a preset's "plugins_order".
Effect :: struct {
	key:     string, // owned: "bass_enhancer#0", also the key of the effect's settings
	id:      string, // part of key: "bass_enhancer"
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
		enabled := true
		if settings, is_obj := preset[key].(json.Object); is_obj {
			if bypass, is_bool := settings["bypass"].(json.Boolean); is_bool do enabled = !bypass
		}
		owned := strings.clone(key, allocator)
		id, _, _ := strings.partition(owned, "#")
		append(&list, Effect{owned, id, enabled})
	}
	return list[:], true
}

effects_destroy :: proc(effects: []Effect) {
	for e in effects do delete(e.key)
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
