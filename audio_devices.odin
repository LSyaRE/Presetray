// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// Adapter to the sound server: which playback and recording devices exist and their ports, through
// PipeWire's PulseAudio layer (`pactl -f json`). Used by the autoload screen.

import "core:encoding/json"
import "core:os"
import "core:strings"

Audio_Device :: struct {
	name:        string, // "alsa_output.pci-0000_11_00.6.analog-stereo", what EasyEffects matches on
	description: string, // "Built-in Audio Analog Stereo"
	routes:      []string, // port descriptions, the "route" EasyEffects matches on: "Headphones"
}

// Devices of a kind, without EasyEffects' own virtual devices and monitors (temp allocated).
// shortcut: runs pactl on the UI thread (~20 ms, only when the autoload screen opens or refreshes);
// move it to a worker thread if it ever shows as a hitch.
list_audio_devices :: proc(kind: Kind) -> (devices: []Audio_Device, ok: bool) {
	what := kind == .Output ? "sinks" : "sources"
	state, stdout, _, err := os.process_exec({command = {"pactl", "-f", "json", "list", what}}, context.temp_allocator)
	if err != nil || state.exit_code != 0 do return nil, false
	return parse_pactl_devices(stdout)
}

parse_pactl_devices :: proc(data: []byte) -> (devices: []Audio_Device, ok: bool) {
	context.allocator = context.temp_allocator
	root, err := json.parse(data)
	if err != nil do return nil, false
	list := root.(json.Array) or_return
	out := make([dynamic]Audio_Device)
	for item in list {
		dev := item.(json.Object) or_continue
		name := dev["name"].(json.String) or_continue
		if strings.has_prefix(name, "easyeffects_") || strings.has_suffix(name, ".monitor") do continue
		description, _ := dev["description"].(json.String)
		routes := make([dynamic]string)
		if ports, has_ports := dev["ports"].(json.Array); has_ports {
			for p in ports {
				port := p.(json.Object) or_continue
				if d, has_d := port["description"].(json.String); has_d do append(&routes, d)
			}
		}
		append(&out, Audio_Device{name, description, routes[:]})
	}
	return out[:], true
}
