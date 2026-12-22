// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// The model and its update: the only place that changes App or asks EasyEffects to do something.
// It reads the clock from App.now, set by the main loop, so it can be tested without a window.

import "core:fmt"
import "core:math"
import "core:os"
import "core:slice"
import "core:strings"
import "core:sync"
import "core:time"
import "core:unicode"
import "core:unicode/utf8"

START_TIMEOUT  :: 15 // seconds
STATUS_SECONDS :: 4

App :: struct {
	kind:         Kind,
	presets:      [Kind][]string,
	active:       [Kind]string,
	running:      bool,
	effects_on:   bool, // EasyEffects' global bypass is off
	selected:     int,
	now:          f64, // seconds, from the main loop
	status_buf:   [256]u8,
	status:       string,
	status_error: bool,
	status_time:  f64, // success messages clear after STATUS_SECONDS
	poller:       ^Poller,
	starting:     bool, // Start was clicked and EasyEffects isn't up yet
	start_time:   f64,
	start_proc:   os.Process,
	job:          ^Job, // EasyEffects command in progress
	activated_at: f64, // when the last load succeeded, to highlight the result
	effects:      [Kind]map[string]Preset_Effects, // read on demand from the preset files; cleared on Refresh
	confirm_delete: bool, // the "Delete preset?" dialog is open for the selected preset
	name_dialog:    Name_Dialog, // the dialog asking a new preset's name
	most_used:      [Kind][]string, // EasyEffects' most-used presets that still exist, up to MOST_USED_MAX
	screen:         Screen,
	editor:         Editor, // valid while screen == .Editor
	autoload:       [dynamic]Autoload_Row, // for app.kind, while screen == .Autoload
	ask_recommended:  bool, // the one-time "Add the recommended presets?" dialog is open
	recommended_kind: Kind, // the Recommended screen's Output/Input tab
}

Screen :: enum {
	Main,
	Editor,
	Autoload,
	Recommended,
}

// One line of the autoload screen: a device's port and the preset EasyEffects loads for it.
Autoload_Row :: struct {
	device, description, route: string, // owned
	preset:                     string, // owned; "" when there's no rule
	connected:                  bool, // false: a rule for a device that isn't plugged in now
}

// A preset being edited: a working copy of its name and effects, saved only on Save.
Editor :: struct {
	kind:            Kind,
	name:            string, // owned; the file being edited
	new_name:        string, // owned; as typed
	effects:         [dynamic]Effect, // working copy; keys owned
	original:        []Effect, // as opened, for the unsaved-changes check
	mtime:           time.Time, // the file's, when opened
	confirm_discard: bool, // the "Discard changes?" dialog is open
	conflict:        bool, // Save found the file changed on disk: the "Save as a copy / Reload" dialog is open
	values:          map[string]f64, // settings in the file, "<effect key>/<setting>"; keys owned
	changed:         map[string]f64, // settings changed here, same keys; keys owned
	history:         [dynamic]Editor_Snapshot, // the effects and settings before each change, for Undo
	last_change:     string, // owned; what the last snapshot was for, so a slider drag is one step
	settings_mark:   int, // len(history) when the settings dialog opened
	backup:          []byte, // owned; the file as opened, to undo "Apply and listen" on Cancel
	open_effect:     string, // owned; the effect whose settings the view opens on arrival ("" for none)
	open_picker:     bool, // a new, empty preset: the view opens "Add effect" on arrival
	created:         bool, // made by New just now: closed still empty, it goes to the trash
	listened:        bool, // "Apply and listen" wrote the file and loaded it
	changes:         int, // counts every change, so "what's playing" can tell it is behind
	heard_changes:   int, // `changes` when the file was last written for listening
	changed_at:      f64, // app.now at the last change: playback follows once changes pause
	prev_active:     string, // owned; what EasyEffects had loaded before the first listen, loaded again on Cancel
}

// The editable part of an Editor, as it was before one change.
Editor_Snapshot :: struct {
	effects: []Effect, // keys owned
	changed: map[string]f64, // keys owned
}

MOST_USED_MAX :: 5

Name_Dialog :: enum {
	None,
	New, // an empty preset
	Duplicate, // a copy of the selected preset
}

Preset_Effects :: struct {
	list: []Effect,
	ok:   bool, // false: the file couldn't be read or parsed
	eq:   []Eq_Band, // owned; the first equalizer's bands, for the main screen's curve; nil without one
	eq_on: bool, // that equalizer is switched on in the preset
}

// What the user asked for this frame. The view and the keyboard produce these; update applies them.
Action :: union {
	Keep_Settings,
	Switch_Kind,
	Select,
	Refresh,
	Cycle_Language,
	Activate,
	Start,
	Set_Effects,
	Ask_Delete,
	Cancel_Delete,
	Confirm_Delete,
	Ask_Name,
	Cancel_Name,
	Create_Preset,
	Open_Editor,
	Set_Editor_Name,
	Toggle_Effect,
	Reset_Effect,
	Undo_Editor,
	Save_Copy,
	Reload_Editor,
	Mark_Settings,
	Cancel_Settings,
	Show_Note,
	Move_Effect,
	Add_Effect,
	Remove_Effect,
	Set_Param,
	Save_Editor,
	Close_Editor,
	Cancel_Discard,
	Open_Autoload,
	Close_Autoload,
	Set_Rule,
	Activate_Named,
	Open_Recommended,
	Close_Recommended,
	Switch_Recommended_Kind,
	Add_Recommended,
	Answer_Recommended,
}

Switch_Kind :: struct {
	kind: Kind,
}
Select :: struct {
	index: int,
}
Refresh :: struct {}
Cycle_Language :: struct {} // System -> English -> Spanish, saved
Activate :: struct {} // load the selected preset
Start :: struct {} // start EasyEffects
Set_Effects :: struct {
	on: bool, // switch every effect on or off (EasyEffects' global bypass)
}
Ask_Delete :: struct {} // open the confirmation for the selected preset
Cancel_Delete :: struct {}
Confirm_Delete :: struct {} // move the selected preset to the trash
Ask_Name :: struct {
	dialog: Name_Dialog, // New or Duplicate
}
Cancel_Name :: struct {}
Create_Preset :: struct {
	name: string, // as typed; trimmed and checked here
}
Open_Editor :: struct {
	effect: string, // optional: open straight into this effect's settings (a click on its chip or curve)
}
Set_Editor_Name :: struct {
	name: string,
}
Toggle_Effect :: struct {
	index: int,
}
Move_Effect :: struct {
	index, by: int, // by -1: earlier in the chain, +1: later
}
Add_Effect :: struct {
	id: string, // one of EFFECT_IDS; added last, switched on
}
Remove_Effect :: struct {
	index: int,
}
Reset_Effect :: struct {
	effect_key: string, // every setting of this effect back to EasyEffects' default, as one undo step
}
Undo_Editor :: struct {} // takes back the last change to the effects or their settings
Mark_Settings :: struct {} // the settings dialog opened: Cancel_Settings goes back to here
Cancel_Settings :: struct {} // takes back every change since Mark_Settings
Save_Copy :: struct {} // after a conflict: the edit goes to a new preset, the changed file stays as it is
Reload_Editor :: struct {} // after a conflict: drop the edit and open the file as it is now
Keep_Settings :: struct {} // the settings dialog closed with Keep

Show_Note :: struct {
	text:  string, // a message from the view, such as why a typed value wasn't taken
	error: bool,
}
Set_Param :: struct {
	effect_key, param: string, // "bass_enhancer#0", "amount"
	value:             f64, // booleans as 0 or 1; clamped to the setting's range here
}
Save_Editor :: struct {
	listen: bool, // also load it in EasyEffects and keep the editor open, to hear the change
}
Close_Editor :: struct {
	discard: bool, // false: asks first if there are unsaved changes
}
Cancel_Discard :: struct {}
Open_Autoload :: struct {}
Close_Autoload :: struct {}
Open_Recommended :: struct {}
Close_Recommended :: struct {}
Switch_Recommended_Kind :: struct {
	kind: Kind,
}
Add_Recommended :: struct {
	kind: Kind,
	name: string, // "": every recommended preset of kind that's missing
}
Answer_Recommended :: struct {
	add: bool, // the one-time question: Add, or Not now
}
Activate_Named :: struct {
	kind: Kind,
	name: string, // load this preset (the tray's menu)
}
Set_Rule :: struct {
	device, route: string, // the row, by what it is: rows can be re-read while the picker is open
	preset:        string, // "" removes the rule
}

app_init :: proc(app: ^App, poller: ^Poller) {
	app.poller, app.activated_at = poller, -100
	recovered: [Kind][]string
	for kind in Kind {
		recovered[kind] = recover_listen_backups(kind)
		for name in recovered[kind] do set_status(app, false, tr(.Listen_Recovered), name)
	}
	reload_presets(app)
	start_recommended(app)
	apply_engine(app, read_engine_state()) // once, so the first frame is already right
	// EasyEffects may still play what was heard: load the put-back file again.
	for kind in Kind do for name in recovered[kind] {
		if app.running && app.job == nil && app.active[kind] == name do app.job = job_start({kind = .Load, name = strings.clone(name, context.temp_allocator)})
	}
	app.selected = max(index_of(app.presets[app.kind], app.active[app.kind]), 0)
	load_selected_effects(app)
}

update :: proc(app: ^App, action: Action) {
	defer load_selected_effects(app) // the selection or the files may have changed
	if app.screen == .Editor do remember_change(app, action)
	if app.ask_recommended {
		// The question is answered before the main screen opens anything else.
		#partial switch _ in action {
		case Ask_Delete, Ask_Name, Open_Editor, Open_Autoload, Open_Recommended: return
		}
	}
	switch a in action {
	case Switch_Kind:
		if a.kind == app.kind do return
		app.status = "" // a message about the other tab would be misleading here
		app.kind = a.kind
		app.selected = max(index_of(app.presets[a.kind], app.active[a.kind]), 0)
		if app.screen == .Autoload do load_autoload(app)
	case Select:
		if a.index >= 0 && a.index < len(app.presets[app.kind]) do app.selected = a.index
	case Refresh:
		reload_presets(app)
		if app.poller != nil do poller_refresh(app.poller) // EasyEffects' state comes from the poller
		set_status(app, false, tr(.Refreshed))
		if app.screen == .Autoload do load_autoload(app)
	case Cycle_Language:
		next := Language_Setting((int(language) + 1) % len(Language_Setting))
		set_language(next)
		if err := save_language(next); err != nil do set_status(app, true, tr(.Language_Save_Failed), os.error_string(err))
		else do set_status(app, false, tr(.Language_Saved))
	case Activate:
		presets := app.presets[app.kind]
		if len(presets) == 0 || !app.running || app.job != nil do return
		name := presets[app.selected]
		if name == app.active[app.kind] do return
		app.job = job_start({kind = .Load, name = name})
		poller_bump(app.poller) // a poll from before the load would show the old preset
	case Activate_Named:
		if !app.running || app.job != nil || index_of(app.presets[a.kind], a.name) < 0 do return
		if a.name == app.active[a.kind] do return
		if a.kind == app.kind do app.selected = index_of(app.presets[a.kind], a.name)
		app.job = job_start({kind = .Load, name = a.name})
		poller_bump(app.poller)
	case Set_Effects:
		if !app.running || app.job != nil || a.on == app.effects_on do return
		app.effects_on = a.on // show it at once; the job's read puts it back if the command fails
		app.job = job_start({kind = .Set_Effects, effects_on = a.on})
		poller_bump(app.poller)
	case Ask_Delete:
		if len(app.presets[app.kind]) > 0 do app.confirm_delete = true
	case Cancel_Delete:
		app.confirm_delete = false
	case Confirm_Delete:
		if !app.confirm_delete do return
		app.confirm_delete = false
		name := app.presets[app.kind][app.selected]
		if !trash_preset(app.kind, name) {
			set_status(app, true, tr(.Delete_Failed), name)
			return
		}
		set_status(app, false, tr(.Deleted), name) // before the reload frees name
		reload_presets(app) // the selection stays at the same index: the next preset
	case Ask_Name:
		if a.dialog == .Duplicate && len(app.presets[app.kind]) == 0 do return
		app.name_dialog = a.dialog
	case Cancel_Name:
		app.name_dialog = .None
	case Create_Preset:
		if app.name_dialog == .None do return
		name := strings.trim_space(a.name)
		if name_problem(name, app.presets[app.kind]) != nil do return
		err: os.Error
		if app.name_dialog == .New do err = new_preset(app.kind, name)
		else do err = duplicate_preset(app.kind, app.presets[app.kind][app.selected], name)
		new := app.name_dialog == .New
		app.name_dialog = .None
		if err != nil {
			set_status(app, true, tr(.Create_Failed), name, os.error_string(err))
			return
		}
		set_status(app, false, tr(.Created), name)
		reload_presets(app)
		if i := index_of(app.presets[app.kind], name); i >= 0 do app.selected = i
		// A new preset is empty: go straight on to adding its effects.
		if new && app.selected < len(app.presets[app.kind]) && app.presets[app.kind][app.selected] == name {
			update(app, Open_Editor{})
			if app.screen == .Editor do app.editor.open_picker, app.editor.created = true, true
		}
	case Open_Editor:
		presets := app.presets[app.kind]
		if len(presets) == 0 || app.screen == .Editor do return
		name := presets[app.selected]
		effects, ok := preset_effects(app.kind, name)
		mtime, has_mtime := preset_mtime(app.kind, name)
		values, has_values := preset_param_values(app.kind, name)
		backup, has_backup := read_preset_file(app.kind, name)
		if !ok || !has_mtime || !has_values || !has_backup {
			delete(backup)
			effects_destroy(effects)
			for k in values do delete(k)
			delete(values)
			set_status(app, true, tr(.Open_Failed), name)
			return
		}
		app.editor = {kind = app.kind, name = strings.clone(name), new_name = strings.clone(name), original = effects, mtime = mtime, values = values, backup = backup}
		for e in effects do append(&app.editor.effects, Effect{strings.clone(e.key), "", e.enabled})
		for &e in app.editor.effects do e.id, _, _ = strings.partition(e.key, "#")
		app.editor.open_effect = strings.clone(a.effect)
		app.screen = .Editor
		app.status = ""
	case Set_Editor_Name:
		if app.screen != .Editor do return
		delete(app.editor.new_name)
		app.editor.new_name = strings.clone(a.name)
	case Toggle_Effect:
		if app.screen != .Editor || a.index < 0 || a.index >= len(app.editor.effects) do return
		app.editor.effects[a.index].enabled = !app.editor.effects[a.index].enabled
	case Move_Effect:
		effects := app.editor.effects[:]
		to := a.index + a.by
		if app.screen != .Editor || a.index < 0 || a.index >= len(effects) || to < 0 || to >= len(effects) do return
		effects[a.index], effects[to] = effects[to], effects[a.index]
	case Add_Effect:
		if app.screen != .Editor do return
		key := strings.clone(new_effect_key(app.editor, a.id))
		id, _, _ := strings.partition(key, "#")
		append(&app.editor.effects, Effect{key, id, true})
	case Remove_Effect:
		if app.screen != .Editor || a.index < 0 || a.index >= len(app.editor.effects) do return
		// Said with the way back: the row just vanishes otherwise.
		set_status(app, false, tr(.Removed_Undo), effect_label(app.editor.effects[a.index].id))
		delete(app.editor.effects[a.index].key)
		ordered_remove(&app.editor.effects, a.index)
	case Reset_Effect:
		if app.screen != .Editor do return
		id, _, _ := strings.partition(a.effect_key, "#")
		for p in editor_params(app.editor, a.effect_key) do set_param(app, a.effect_key, p.key, p.default)
		set_status(app, false, tr(.Reset_Undo), effect_label(id))
	case Mark_Settings:
		e := &app.editor
		delete(e.last_change) // a drag in the dialog is a new step, even on a setting changed before
		e.last_change = ""
		e.settings_mark = len(e.history)
		app.status = "" // a message about the editor would read as one about this effect
	case Keep_Settings:
		// Closing the dialog keeps its changes in this edit only: say what writes them.
		if app.screen == .Editor && len(app.editor.history) > app.editor.settings_mark do set_status(app, false, tr(.Kept_Note))
	case Cancel_Settings:
		e := &app.editor
		if app.screen != .Editor do return
		for len(e.history) > e.settings_mark do update(app, Undo_Editor{})
		app.status = ""
	case Show_Note:
		set_status(app, a.error, "%s", a.text)
	case Save_Copy:
		e := &app.editor
		if app.screen != .Editor || !e.conflict do return
		e.conflict = false
		base := strings.trim_space(e.new_name)
		if base == e.name do base = fmt.tprintf("%s%s", base, tr(.Copy_Suffix))
		copy_name := strings.clone(unique_name(base, app.presets[e.kind]), context.temp_allocator)
		// Reads the file as it is now and applies this edit to it, under a new name; the original stays.
		if result, err := save_preset_edit(e.kind, e.name, copy_name, e.effects[:], e.changed, keep_old = true); result == .Failed {
			set_status(app, true, tr(.Save_Failed), copy_name, os.error_string(err))
			return
		}
		kind := e.kind
		// The file on disk now holds the outside change the copy was made to keep: don't put the
		// opening version back over it, only stop listening.
		if e.listened do undo_listen(app, restore = false)
		close_editor(app)
		app.kind = kind
		reload_presets(app)
		if i := index_of(app.presets[kind], copy_name); i >= 0 do app.selected = i
		set_status(app, false, tr(.Saved_As_Copy), copy_name)
	case Reload_Editor:
		if app.screen != .Editor || !app.editor.conflict do return
		close_editor(app)
		update(app, Open_Editor{})
	case Undo_Editor:
		e := &app.editor
		if app.screen != .Editor || len(e.history) == 0 do return
		set_status(app, false, "%s", tr(.Undone))
		snap := pop(&e.history)
		for effect in e.effects do delete(effect.key)
		clear(&e.effects)
		for effect in snap.effects do append(&e.effects, effect)
		delete(snap.effects)
		for k in e.changed do delete(k)
		delete(e.changed)
		e.changed = snap.changed
		delete(e.last_change)
		e.last_change = ""
	case Set_Param:
		if app.screen != .Editor do return
		set_param(app, a.effect_key, a.param, a.value)
	case Save_Editor:
		if app.screen != .Editor do return
		save_editor(app, a.listen)
	case Close_Editor:
		if app.screen != .Editor do return
		if !a.discard && editor_dirty(app.editor) {
			app.editor.confirm_discard = true
			return
		}
		if app.editor.listened do undo_listen(app)
		// New, then nothing added: no empty preset left behind.
		if e := app.editor; e.created && len(e.original) == 0 {
			kind, name := e.kind, strings.clone(e.name, context.temp_allocator)
			close_editor(app)
			if trash_preset(kind, name) {
				reload_presets(app)
				set_status(app, false, tr(.Empty_Removed), name)
			}
			return
		}
		close_editor(app)
	case Cancel_Discard:
		app.editor.confirm_discard = false
		app.editor.conflict = false
	case Open_Recommended:
		if app.screen != .Main do return
		app.screen = .Recommended
		app.recommended_kind = app.kind
		app.status = ""
	case Close_Recommended:
		if app.screen == .Recommended do app.screen = .Main
	case Switch_Recommended_Kind:
		app.recommended_kind = a.kind
	case Add_Recommended:
		names := missing_recommended(a.kind, app.presets[a.kind]) if a.name == "" else []string{a.name}
		report_added(app, add_recommended(a.kind, names, app.presets[a.kind]))
	case Answer_Recommended:
		if !app.ask_recommended do return
		app.ask_recommended = false
		if a.add {
			dirs: [Kind]string
			for kind in Kind {
				dir, err := preset_dir(kind)
				if err != nil {
					report_added(app, 0, err)
					break
				}
				dirs[kind] = dir
			}
			if dirs[.Output] != "" && dirs[.Input] != "" do add_missing_recommended(app, dirs)
		}
		if err := mark_recommended_asked(); err != nil do set_status(app, true, tr(.Recommended_Flag_Error), os.error_string(err))
	case Open_Autoload:
		if app.screen != .Main do return
		app.screen = .Autoload
		app.status = ""
		load_autoload(app)
	case Close_Autoload:
		if app.screen != .Autoload do return
		free_autoload(app)
		app.screen = .Main
	case Set_Rule:
		if app.screen != .Autoload do return
		found := -1
		for r, i in app.autoload do if r.device == a.device && r.route == a.route do found = i
		if found < 0 do return
		row := app.autoload[found]
		if a.preset == row.preset do return
		label := row.route if row.route != "" else row.description
		if a.preset == "" {
			if !trash_autoload_rule(app.kind, row.device, row.route) {
				set_status(app, true, tr(.Rule_Failed), label)
				return
			}
			set_status(app, false, tr(.Rule_Removed), label)
		} else {
			err := write_autoload_rule(app.kind, {row.device, row.description, row.route, a.preset})
			if err != nil {
				set_status(app, true, tr(.Rule_Failed), label)
				return
			}
			set_status(app, false, tr(.Rule_Saved), label, a.preset)
		}
		load_autoload(app)
	case Start:
		if app.running || app.starting do return
		p, err := start_easyeffects()
		if err != nil {
			set_status(app, true, tr(.Start_Failed), os.error_string(err))
			return
		}
		app.start_proc, app.starting, app.start_time = p, true, app.now
		app.status = ""
	}
}

// Once per frame: takes background results and runs the timers.
tick :: proc(app: ^App, now: f64) {
	app.now = now
	if state, ok := poller_take(app.poller); ok {
		apply_engine(app, state)
		if app.screen == .Main do sync_presets(app)
		// Devices come and go (headphones, HDMI); pactl takes ~10 ms, fine every couple of seconds.
		if app.screen == .Autoload do load_autoload(app)
	}
	check_start(app)
	check_activation(app)
	// Once a change has been heard, later ones follow it: written and loaded again a moment after the
	// last change, so tweaking a band can be heard without pressing Apply and listen each time.
	if e := &app.editor; app.screen == .Editor && e.listened && listen_behind(e^) && app.now - e.changed_at > LISTEN_FOLLOW_SECONDS {
		if app.running && app.job == nil && !e.conflict && !e.confirm_discard do listen_editor(app)
	}
	if app.status != "" && !app.status_error && app.now - app.status_time > STATUS_SECONDS do app.status = ""
}

LISTEN_FOLLOW_SECONDS :: 0.4

// Whether the edit has changed since it was last written for listening: what plays is behind.
listen_behind :: proc(e: Editor) -> bool {
	return e.listened && e.changes != e.heard_changes
}

// The first start's part of the recommended presets: a kind with no presets gets them; with presets
// already there, the question opens once. Never again after it was asked.
recommended_start :: proc(presets: [Kind][]string, asked: bool) -> (install: [Kind]bool, ask: bool) {
	if asked do return
	for kind in Kind {
		if len(presets[kind]) == 0 do install[kind] = true
		else if len(missing_recommended(kind, presets[kind])) > 0 do ask = true
	}
	return
}

@(private = "file")
start_recommended :: proc(app: ^App) {
	asked := recommended_asked()
	install, ask := recommended_start(app.presets, asked)
	total := 0
	for kind in Kind do if install[kind] {
		n, err := add_recommended(kind, missing_recommended(kind, nil), nil)
		total += n
		if err != nil do set_status(app, true, tr(.Recommended_Add_Error), os.error_string(err))
	}
	if total > 0 {
		reload_presets(app)
		if !app.status_error do set_status(app, false, tr(.Recommended_Installed))
	}
	app.ask_recommended = ask
	if !asked && !ask {
		if err := mark_recommended_asked(); err != nil do set_status(app, true, tr(.Recommended_Flag_Error), os.error_string(err))
	}
}

// Adds every recommended preset each kind is missing, into dirs (the preset folders; tests pass
// temporary ones), and reports the result.
add_missing_recommended :: proc(app: ^App, dirs: [Kind]string) {
	total := 0
	err: os.Error
	for kind in Kind {
		n: int
		n, err = add_recommended_to(dirs[kind], kind, missing_recommended(kind, app.presets[kind]), app.presets[kind])
		total += n
		if err != nil do break
	}
	if total > 0 || err != nil do report_added(app, total, err) // always a fresh line: an older status would mislead
}

// After adding recommended presets: the new files show at once, and the status says how many.
@(private = "file")
report_added :: proc(app: ^App, added: int, err: os.Error) {
	if added > 0 do reload_presets(app)
	if err != nil do set_status(app, true, tr(.Recommended_Add_Error), os.error_string(err))
	else do set_status(app, false, tr(.Recommended_Added), added)
}

set_status :: proc(app: ^App, is_error: bool, format: string, args: ..any) {
	app.status = fmt.bprintf(app.status_buf[:], format, ..args)
	app.status_error = is_error
	app.status_time = app.now
}

// Effects of the selected preset, from the cache or its file (a small local read, fine on the UI thread).
selected_effects :: proc(app: App) -> (Preset_Effects, bool) {
	presets := app.presets[app.kind]
	if len(presets) == 0 do return {}, false
	return app.effects[app.kind][presets[app.selected]]
}

@(private = "file")
load_selected_effects :: proc(app: ^App) {
	presets := app.presets[app.kind]
	if len(presets) == 0 do return
	name := presets[app.selected]
	if name in app.effects[app.kind] do return
	list, ok := preset_effects(app.kind, name)
	entry := Preset_Effects{list = list, ok = ok}
	// The first equalizer's curve, so a preset can be told by its sound's shape, not only its name.
	for e in list do if e.id == "equalizer" {
		if values, has := preset_param_values(app.kind, name); has {
			entry.eq, entry.eq_on = eq_curve(values, e.key), e.enabled
			for k in values do delete(k)
			delete(values)
		}
		break
	}
	app.effects[app.kind][strings.clone(name)] = entry
}

// Frees the effects cache; it fills again on demand.
clear_effects :: proc(app: ^App) {
	for kind in Kind {
		for name, e in app.effects[kind] {
			delete(name)
			effects_destroy(e.list)
			delete(e.eq)
		}
		clear(&app.effects[kind])
	}
}

@(private = "file")
reload_presets :: proc(app: ^App) {
	clear_effects(app)
	for kind in Kind {
		for s in app.most_used[kind] do delete(s)
		delete(app.most_used[kind])
		app.most_used[kind] = nil

		for s in app.presets[kind] do delete(s)
		delete(app.presets[kind])

		list, err := list_presets(kind)
		app.presets[kind] = list
		if err != nil do set_status(app, true, tr(.Read_Error), tr(KIND_LOWER_MSG[kind]), os.error_string(err))
		app.most_used[kind] = existing_most_used(most_used(kind), list)
	}
	app.selected = clamp(app.selected, 0, max(len(app.presets[app.kind]) - 1, 0))
}

// Re-reads the preset folders with each poll, so presets made, renamed or removed elsewhere (in
// EasyEffects, a file manager) show up without Refresh. The selection follows its name.
@(private = "file")
sync_presets :: proc(app: ^App) {
	changed := false
	for kind in Kind {
		list, err := list_presets(kind, context.temp_allocator)
		if err == nil && !slice.equal(list, app.presets[kind]) do changed = true
	}
	if !changed do return
	presets := app.presets[app.kind]
	name := strings.clone(presets[app.selected] if app.selected < len(presets) else "", context.temp_allocator)
	reload_presets(app)
	if i := index_of(app.presets[app.kind], name); i >= 0 do app.selected = i
}

// Takes EasyEffects' state from a poll or a finished load: keeps the engine indicator and active preset current.
@(private = "file")
apply_engine :: proc(app: ^App, state: Engine_State) {
	app.running = state.running
	app.effects_on = state.effects_on
	for kind in Kind {
		delete(app.active[kind])
		app.active[kind] = state.active[kind]
	}
}

@(private = "file")
check_activation :: proc(app: ^App) {
	job := app.job
	if job == nil || !sync.atomic_load(&job.done) do return
	poller_bump(app.poller) // polls that started during the load may predate it
	apply_engine(app, job.state)
	switch job.result {
	case .Done:
		if job.kind == .Load do app.activated_at = app.now
		app.status = ""
	case .Not_Running:
		set_status(app, true, tr(.Not_Running_Retry))
	case .Failed:
		if job.kind == .Load do set_status(app, true, tr(.Load_Failed), job.name)
		else do set_status(app, true, tr(.Effects_Failed))
	}
	job_destroy(job)
	app.job = nil
}

// While starting: done once the poller sees it running; fails if it exits with an error or takes too long.
@(private = "file")
check_start :: proc(app: ^App) {
	if !app.starting do return
	if app.running {
		app.starting = false
		set_status(app, false, tr(.Started))
		return
	}
	// A clean exit can mean it handed off to another instance, so only an error code counts as failure.
	if state, err := os.process_wait(app.start_proc, 0); err == nil && state.exited && state.exit_code != 0 {
		app.starting = false
		set_status(app, true, tr(.Start_Exited), state.exit_code)
		return
	}
	if app.now - app.start_time > START_TIMEOUT {
		app.starting = false
		set_status(app, true, tr(.Start_Timeout))
	}
}

// Type-ahead: the next name after `from` (wrapping) that starts with c, ignoring case; -1 if none.
next_match :: proc(list: []string, from: int, c: rune) -> int {
	target := unicode.to_lower(c)
	for step in 1 ..= len(list) {
		i := (from + step) %% len(list)
		first, _ := utf8.decode_rune_in_string(list[i])
		if unicode.to_lower(first) == target do return i
	}
	return -1
}

// Why the editor can't save under the typed name, or nil. Keeping the current name is always fine.
editor_name_problem :: proc(app: App) -> Maybe(Msg) {
	name := strings.trim_space(app.editor.new_name)
	if name == app.editor.name do return nil
	return name_problem(name, app.presets[app.editor.kind])
}

// The autoload screen's rows: every port of every connected device, with its rule if there is one,
// then the rules for devices that aren't connected (temp allocated).
autoload_rows :: proc(devices: []Audio_Device, rules: []Autoload_Rule) -> []Autoload_Row {
	rows := make([dynamic]Autoload_Row, context.temp_allocator)
	used := make([]bool, len(rules), context.temp_allocator)
	for d in devices {
		routes := d.routes if len(d.routes) > 0 else []string{""}
		for route in routes {
			preset := ""
			for r, i in rules do if r.device == d.name && r.route == route {
				preset, used[i] = r.preset, true
			}
			append(&rows, Autoload_Row{d.name, d.description, route, preset, true})
		}
	}
	for r, i in rules do if !used[i] {
		append(&rows, Autoload_Row{r.device, r.description, r.route, r.preset, false})
	}
	return rows[:]
}

@(private = "file")
load_autoload :: proc(app: ^App) {
	free_autoload(app)
	devices, ok := list_audio_devices(app.kind)
	if !ok do set_status(app, true, tr(.Devices_Failed))
	for row in autoload_rows(devices, list_autoload_rules(app.kind)) {
		append(&app.autoload, Autoload_Row{strings.clone(row.device), strings.clone(row.description), strings.clone(row.route), strings.clone(row.preset), row.connected})
	}
}

@(private = "file")
free_autoload :: proc(app: ^App) {
	for row in app.autoload {
		delete(row.device)
		delete(row.description)
		delete(row.route)
		delete(row.preset)
	}
	clear(&app.autoload)
}

// The value shown for a setting: changed here, else in the file, else EasyEffects' default.
// The settings the editor offers for an effect: its own, then for an equalizer one gain per band, as
// many as the preset has (temp allocated). The chart above the list edits the bands directly, so the
// equalizer's own gains come first and aren't pushed down by ten band rows. With split
// channels the bands aren't offered: the chart shows the left channel only, and writing one gain to
// both would lose the right channel's curve.
editor_params :: proc(e: Editor, effect_key: string) -> []Effect_Param {
	id, _, _ := strings.partition(effect_key, "#")
	own := effect_params(id)
	if id != "equalizer" || !eq_bands_editable(e, effect_key) do return own
	bands := eq_band_params(eq_band_count(e, effect_key))
	out := make([]Effect_Param, len(own) + len(bands), context.temp_allocator)
	copy(out, own)
	copy(out[len(own):], bands)
	return out
}

eq_band_count :: proc(e: Editor, effect_key: string) -> int {
	if v, ok := e.values[fmt.tprintf("%s/num-bands", effect_key)]; ok do return clamp(int(v), 1, EQ_MAX_BANDS)
	return EQ_MAX_BANDS // EasyEffects' default
}

// From the file as opened, not the working copy: switching Split channels off here must not unlock the
// bands, or one gain would overwrite the right channel's own curve.
eq_bands_editable :: proc(e: Editor, effect_key: string) -> bool {
	return e.values[fmt.tprintf("%s/split-channels", effect_key)] == 0
}

// A band's frequency in Hz: from the preset, or EasyEffects' default for that band.
eq_band_frequency :: proc(e: Editor, effect_key: string, n: int) -> f64 {
	if v, ok := e.values[fmt.tprintf("%s/band%d-frequency", effect_key, n)]; ok do return v
	return EQ_BAND_FREQUENCIES[n] if n < len(EQ_BAND_FREQUENCIES) else 0
}

param_value :: proc(e: Editor, effect_key: string, info: Effect_Param) -> f64 {
	key := fmt.tprintf("%s/%s", effect_key, info.key)
	if v, ok := e.changed[key]; ok do return v
	if v, ok := e.values[key]; ok do return v
	return info.default
}

@(private = "file")
delete_key_entry :: proc(m: ^map[string]f64, key: string) -> (old_key: string, value: f64, found: bool) {
	if key not_in m do return
	old_key, value = delete_key(m, key)
	return old_key, value, true
}

// "compressor#N" with the lowest N used neither now nor when the preset was opened, so a re-added
// effect starts from defaults instead of picking up the settings of the one removed (temp allocated).
new_effect_key :: proc(e: Editor, id: string) -> string {
	for n := 0; ; n += 1 {
		key := fmt.tprintf("%s#%d", id, n)
		used := false
		for effect in e.effects do if effect.key == key do used = true
		for effect in e.original do if effect.key == key do used = true
		if !used do return key
	}
}

editor_dirty :: proc(e: Editor) -> bool {
	if strings.trim_space(e.new_name) != e.name || len(e.effects) != len(e.original) || len(e.changed) > 0 do return true
	for effect, i in e.effects {
		if effect.key != e.original[i].key || effect.enabled != e.original[i].enabled do return true
	}
	return false
}

@(private = "file")
close_editor :: proc(app: ^App) {
	e := &app.editor
	delete(e.open_effect)
	delete(e.name)
	delete(e.new_name)
	for effect in e.effects do delete(effect.key)
	delete(e.effects)
	effects_destroy(e.original)
	for k in e.values do delete(k)
	delete(e.values)
	for k in e.changed do delete(k)
	delete(e.changed)
	delete(e.backup)
	delete(e.prev_active)
	for snap in e.history {
		for effect in snap.effects do delete(effect.key)
		delete(snap.effects)
		for k in snap.changed do delete(k)
		delete(snap.changed)
	}
	delete(e.history)
	delete(e.last_change)
	app.editor = {}
	app.screen = .Main
}

@(private = "file")
save_editor :: proc(app: ^App, listen := false) {
	e := &app.editor
	if listen {
		listen_editor(app)
		return
	}
	if !editor_dirty(e^) {
		// Changes heard and then all taken back: the file must match what's shown, which is the original.
		if e.listened && restore_preset_file(e.kind, e.name, e.backup) == nil do drop_listen_backup(e.kind, e.name)
		close_editor(app)
		return
	}
	new_name := strings.clone(strings.trim_space(e.new_name), context.temp_allocator)
	if problem, bad := editor_name_problem(app^).?; bad {
		set_status(app, true, tr(problem))
		return
	}
	// EasyEffects may have saved the file since it was opened; writing now would undo that. The user
	// chooses: save this edit as a copy, or reload the file and drop it.
	if mtime, ok := preset_mtime(e.kind, e.name); !ok || mtime != e.mtime {
		e.conflict = true
		return
	}
	result, err := save_preset_edit(e.kind, e.name, new_name, e.effects[:], e.changed)
	switch result {
	case .Failed:
		set_status(app, true, tr(.Save_Failed), e.name, os.error_string(err))
		return
	case .Old_Kept:
		set_status(app, true, tr(.Saved_Old_Kept), new_name, e.name)
	case .Saved:
		set_status(app, false, tr(.Saved), new_name)
	}
	if e.listened do drop_listen_backup(e.kind, e.name) // saved: what was heard is now meant
	kind, was_active := e.kind, app.running && app.active[e.kind] == e.name
	close_editor(app)
	app.kind = kind
	reload_presets(app)
	if i := index_of(app.presets[kind], new_name); i >= 0 do app.selected = i
	// Load it again so the change is heard (and EasyEffects follows a rename).
	if was_active && app.running && app.job == nil {
		app.job = job_start({kind = .Load, name = new_name})
		poller_bump(app.poller)
	}
}

// "Apply and listen": writes the working copy under the file's current name (a rename waits for
// Save) and loads it, keeping the editor open. The editor's baseline stays as opened, so the changes
// still count as unsaved and Cancel can undo them (undo_listen).
@(private = "file")
listen_editor :: proc(app: ^App) {
	e := &app.editor
	if !app.running || app.job != nil do return
	if mtime, ok := preset_mtime(e.kind, e.name); !ok || mtime != e.mtime {
		e.conflict = true
		return
	}
	// The original goes to disk first: without it, a crash after the write below loses it.
	if err := save_listen_backup(e.kind, e.name, e.backup); err != nil {
		set_status(app, true, tr(.Save_Failed), e.name, os.error_string(err))
		return
	}
	if result, err := save_preset_edit(e.kind, e.name, e.name, e.effects[:], e.changed); result == .Failed {
		set_status(app, true, tr(.Save_Failed), e.name, os.error_string(err))
		return
	}
	e.mtime, _ = preset_mtime(e.kind, e.name)
	save_listen_backup(e.kind, e.name, e.backup) // again, so it is newer than the preset (see recover_listen_backups)
	e.heard_changes = e.changes
	if !e.listened {
		e.listened = true
		e.prev_active = strings.clone(app.active[e.kind])
	}
	app.job = job_start({kind = .Load, name = e.name})
	poller_bump(app.poller)
	set_status(app, false, tr(.Listening), e.name)
}

// Cancel after "Apply and listen": the file goes back to how it was opened and EasyEffects loads
// again what it had before.
@(private = "file")
undo_listen :: proc(app: ^App, restore := true) {
	e := &app.editor
	if err := restore_preset_file(e.kind, e.name, e.backup) if restore else nil; err != nil {
		set_status(app, true, tr(.Restore_Failed), e.name, os.error_string(err))
		return
	}
	drop_listen_backup(e.kind, e.name)
	back := e.prev_active if e.prev_active != "" else e.name
	if app.running && app.job == nil {
		app.job = job_start({kind = .Load, name = strings.clone(back, context.temp_allocator)})
		poller_bump(app.poller)
	}
	set_status(app, false, tr(.Listen_Undone), e.name)
}

// Why a new preset can't be called `name`, or nil. Compared ignoring case, so "bass" and "Bass" can't
// sit side by side and be confused.
name_problem :: proc(typed: string, existing: []string) -> Maybe(Msg) {
	name := strings.trim_space(typed)
	if name == "" do return .Name_Empty
	if !valid_preset_name(name) do return .Name_Invalid
	for p in existing do if strings.equal_fold(p, name) do return .Name_Taken
	return nil
}

// base, or "base 2", "base 3"... whichever is free (temp allocated).
unique_name :: proc(base: string, existing: []string) -> string {
	if name_problem(base, existing) == nil do return base
	for n in 2 ..< 1000 {
		s := fmt.tprintf("%s %d", base, n)
		if name_problem(s, existing) == nil do return s
	}
	return base
}

// The names in `used` that are still presets, in order, up to MOST_USED_MAX (heap copies).
existing_most_used :: proc(used, presets: []string) -> []string {
	out := make([dynamic]string, 0, MOST_USED_MAX)
	for name in used {
		if len(out) == MOST_USED_MAX do break
		if index_of(presets, name) >= 0 && index_of(out[:], name) < 0 do append(&out, strings.clone(name))
	}
	return out[:]
}

index_of :: proc(list: []string, s: string) -> int {
	for item, i in list do if item == s do return i
	return -1
}

// Sets one setting in the editor's working copy, clamped to its range; a value back at the file's
// is no longer a change.
@(private = "file")
set_param :: proc(app: ^App, effect_key, param: string, value_in: f64) {
	id, _, _ := strings.partition(effect_key, "#")
	info, known := param_info(id, param)
	if !known do return
	value := clamp(value_in, info.min, info.max)
	if info.type != .Float do value = math.round(value)
	key := fmt.tprintf("%s/%s", effect_key, param)
	original, in_file := app.editor.values[key]
	if !in_file do original = info.default
	if value == original {
		// Back to what the file has: no longer a change.
		if old, _, found := delete_key_entry(&app.editor.changed, key); found do delete(old)
	} else if key in app.editor.changed {
		app.editor.changed[key] = value
	} else {
		app.editor.changed[strings.clone(key)] = value
	}
}

// Before a change in the editor, keeps a copy of the effects and settings for Undo. A run of changes to
// one setting (a slider drag, arrow presses) is one step.
@(private = "file")
remember_change :: proc(app: ^App, action: Action) {
	sig: string
	#partial switch a in action {
	case Undo_Editor:
		app.editor.changes += 1
		app.editor.changed_at = app.now
		return
	case Toggle_Effect, Move_Effect, Add_Effect, Remove_Effect, Reset_Effect:
		sig = "" // always a step of its own
	case Set_Param:
		sig = fmt.tprintf("%s/%s", a.effect_key, a.param)
	case:
		return
	}
	e := &app.editor
	e.changes += 1
	e.changed_at = app.now
	if sig != "" && sig == e.last_change do return
	delete(e.last_change)
	e.last_change = strings.clone(sig)
	snap := Editor_Snapshot{effects = make([]Effect, len(e.effects))}
	for effect, i in e.effects {
		key := strings.clone(effect.key)
		id, _, _ := strings.partition(key, "#")
		snap.effects[i] = {key, id, effect.enabled}
	}
	for k, v in e.changed do snap.changed[strings.clone(k)] = v
	append(&e.history, snap)
}

// Quitting with "Apply and listen" changes still unsaved: put the file back and reload what was
// playing before, now (the app is about to exit, so not on a background job).
abandon_editor :: proc(app: ^App) {
	e := &app.editor
	if app.screen != .Editor || !e.listened do return
	if restore_preset_file(e.kind, e.name, e.backup) != nil do return
	drop_listen_backup(e.kind, e.name)
	if app.running do load_preset(e.prev_active if e.prev_active != "" else e.name)
}
