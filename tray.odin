// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// Adapter to the desktop panel: an icon in the system tray with a menu to switch presets, switch the
// effects and open or quit the app. It speaks two D-Bus protocols the panel understands:
// StatusNotifierItem for the icon (https://www.freedesktop.org/wiki/Specifications/StatusNotifierItem/)
// and com.canonical.dbusmenu for the menu, which the panel draws itself, so it looks native.
//
// All D-Bus work runs on the tray's own thread. The main thread hands it a new menu with tray_sync
// and collects clicks with tray_take; both go through the mutex.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:os"
import "core:strings"
import "core:sync"
import "core:thread"

TRAY_MAX_PRESETS :: 10 // more than this and the menu ends with "More presets..."
SNI_PATH :: "/StatusNotifierItem"
MENU_PATH :: "/MenuBar"

Tray_Command_Kind :: enum {
	Show_Window,
	Quit,
	Activate_Preset,
	Set_Effects,
	Start,
	Set_Autostart,
}

// What a menu item does when clicked.
Tray_Command :: struct {
	kind:        Tray_Command_Kind,
	preset_kind: Kind, // Activate_Preset
	name:        string, // Activate_Preset
	on:          bool, // Set_Effects, Set_Autostart
}

Tray_Item_Type :: enum {
	Normal,
	Separator,
	Radio,
	Check,
	Submenu,
	Label, // a section title: shown, not clickable
}

Tray_Item :: struct {
	id, parent: i32, // the root is 0
	type:       Tray_Item_Type,
	label:      string,
	checked:    bool, // Radio and Check
	enabled:    bool,
	command:    Tray_Command,
}

Tray :: struct {
	mutex:       sync.Mutex,
	items:       [dynamic]Tray_Item, // owned labels and names
	revision:    u32, // bumped on every new menu; the panel asks again when it changes
	dirty:       bool, // the thread still has to tell the panel
	commands:    [dynamic]Tray_Command, // clicks not yet taken; owned names
	conn:        ^DBus_Connection, // used only on the tray thread once it runs
	service:     string,
	fingerprint: string, // main thread only: the last menu sent, to skip unchanged ones
}

// The menu for the current state (temp allocated). Pure, so it can be tested.
tray_menu :: proc(app: App, autostart: bool) -> []Tray_Item {
	items := make([dynamic]Tray_Item, context.temp_allocator)
	next: i32 = 1
	add :: proc(items: ^[dynamic]Tray_Item, next: ^i32, item: Tray_Item) -> i32 {
		item := item
		item.id = next^
		next^ += 1
		append(items, item)
		return item.id
	}
	usable := app.running && app.job == nil

	if !app.running {
		add(&items, &next, {type = .Normal, label = tr(app.starting ? .Starting_Short : .Start), enabled = !app.starting, command = {kind = .Start}})
		add(&items, &next, {type = .Separator, enabled = true})
	}
	add(&items, &next, {type = .Label, label = tr(KIND_MSG[.Output])})
	// The first TRAY_MAX_PRESETS presets, plus the active one if it comes later (so it's never missing),
	// then "More presets..." when some are left out.
	for name, i in app.presets[.Output] {
		if i >= TRAY_MAX_PRESETS && name != app.active[.Output] do continue
		add(&items, &next, {type = .Radio, label = name, checked = name == app.active[.Output], enabled = usable, command = {kind = .Activate_Preset, preset_kind = .Output, name = name}})
	}
	if len(app.presets[.Output]) > TRAY_MAX_PRESETS do add(&items, &next, {type = .Normal, label = tr(.Tray_More), enabled = true, command = {kind = .Show_Window}})
	if len(app.presets[.Input]) > 0 {
		sub := add(&items, &next, {type = .Submenu, label = tr(KIND_MSG[.Input]), enabled = true})
		for name, i in app.presets[.Input] {
			if i >= TRAY_MAX_PRESETS && name != app.active[.Input] do continue
			add(&items, &next, {parent = sub, type = .Radio, label = name, checked = name == app.active[.Input], enabled = usable, command = {kind = .Activate_Preset, preset_kind = .Input, name = name}})
		}
		if len(app.presets[.Input]) > TRAY_MAX_PRESETS do add(&items, &next, {parent = sub, type = .Normal, label = tr(.Tray_More), enabled = true, command = {kind = .Show_Window}})
	}
	add(&items, &next, {type = .Separator, enabled = true})
	add(&items, &next, {type = .Check, label = tr(.Effects_On), checked = app.effects_on, enabled = usable, command = {kind = .Set_Effects, on = !app.effects_on}})
	add(&items, &next, {type = .Separator, enabled = true})
	add(&items, &next, {type = .Check, label = tr(.Tray_Autostart), checked = autostart, enabled = true, command = {kind = .Set_Autostart, on = !autostart}})
	add(&items, &next, {type = .Normal, label = tr(.Tray_Open), enabled = true, command = {kind = .Show_Window}})
	add(&items, &next, {type = .Normal, label = tr(.Tray_Quit), enabled = true, command = {kind = .Quit}})
	return items[:]
}

// Connects to the panel. Returns nil when there's no tray host (a desktop without
// StatusNotifierWatcher, such as plain GNOME): the app then keeps its window behaviour.
tray_start :: proc() -> ^Tray {
	dbus_threads_init_default()
	err: DBus_Error
	dbus_error_init(&err)
	defer dbus_error_free(&err)
	conn := dbus_bus_get(DBUS_BUS_SESSION, &err)
	if conn == nil do return nil
	if dbus_bus_name_has_owner(conn, "org.kde.StatusNotifierWatcher", &err) == 0 do return nil

	t := new(Tray)
	t.conn = conn
	t.service = fmt.aprintf("org.kde.StatusNotifierItem-%d-1", os.get_pid())
	if dbus_bus_request_name(conn, cstr(t.service), DBUS_NAME_FLAG_DO_NOT_QUEUE, &err) != 1 {
		free(t)
		return nil
	}
	@(static) sni_vtable := DBus_Object_Path_VTable{message_function = sni_handler}
	@(static) menu_vtable := DBus_Object_Path_VTable{message_function = menu_handler}
	dbus_connection_try_register_object_path(conn, SNI_PATH, &sni_vtable, t, &err)
	dbus_connection_try_register_object_path(conn, MENU_PATH, &menu_vtable, t, &err)
	thread.create_and_start_with_data(t, tray_run, self_cleanup = true)
	return t
}

// Hands the thread a new menu when the state behind it changed. Cheap enough to call every frame.
tray_sync :: proc(t: ^Tray, app: App, autostart: bool) {
	items := tray_menu(app, autostart)
	b := strings.builder_make(context.temp_allocator)
	for it in items do fmt.sbprintf(&b, "%d|%d|%v|%s|%v|%v;", it.id, it.parent, it.type, it.label, it.checked, it.enabled)
	fp := strings.to_string(b)
	if fp == t.fingerprint do return
	delete(t.fingerprint)
	t.fingerprint = strings.clone(fp)

	sync.lock(&t.mutex)
	defer sync.unlock(&t.mutex)
	for it in t.items {
		delete(it.label)
		delete(it.command.name)
	}
	clear(&t.items)
	for it in items {
		it := it
		it.label = strings.clone(it.label)
		it.command.name = strings.clone(it.command.name)
		append(&t.items, it)
	}
	t.revision += 1
	t.dirty = true
}

// The clicks since the last call (temp allocated).
tray_take :: proc(t: ^Tray) -> []Tray_Command {
	sync.lock(&t.mutex)
	defer sync.unlock(&t.mutex)
	out := make([]Tray_Command, len(t.commands), context.temp_allocator)
	for cmd, i in t.commands {
		out[i] = cmd
		out[i].name = strings.clone(cmd.name, context.temp_allocator)
		delete(cmd.name)
	}
	clear(&t.commands)
	return out
}

@(private = "file")
tray_run :: proc(data: rawptr) {
	t := (^Tray)(data)
	register_item(t)
	// The panel forgets the icon when it restarts: register again when the watcher comes back.
	err: DBus_Error
	dbus_error_init(&err)
	dbus_bus_add_match(t.conn, "type='signal',sender='org.freedesktop.DBus',member='NameOwnerChanged',arg0='org.kde.StatusNotifierWatcher'", &err)
	dbus_error_free(&err)
	dbus_connection_add_filter(t.conn, watcher_filter, t, nil)
	it: DBus_Message_Iter

	for dbus_connection_read_write_dispatch(t.conn, 100) != 0 {
		sync.lock(&t.mutex)
		dirty, revision := t.dirty, t.revision
		t.dirty = false
		sync.unlock(&t.mutex)
		if dirty {
			sig := dbus_message_new_signal(MENU_PATH, "com.canonical.dbusmenu", "LayoutUpdated")
			dbus_message_iter_init_append(sig, &it)
			dbus_put_u32(&it, revision)
			dbus_put_i32(&it, 0)
			dbus_connection_send(t.conn, sig, nil)
			dbus_message_unref(sig)
		}
		free_all(context.temp_allocator)
	}
}

// Asks the panel to show the icon. Not a blocking call: the panel calls back at once to read the
// icon's properties, and this thread must be free to answer.
@(private = "file")
register_item :: proc(t: ^Tray) {
	msg := dbus_message_new_method_call("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher", "RegisterStatusNotifierItem")
	it: DBus_Message_Iter
	dbus_message_iter_init_append(msg, &it)
	dbus_put_string(&it, t.service)
	dbus_connection_send(t.conn, msg, nil)
	dbus_message_unref(msg)
}

@(private = "file")
watcher_filter :: proc "c" (conn: ^DBus_Connection, msg: ^DBus_Message, data: rawptr) -> DBus_Handler_Result {
	context = runtime.default_context()
	if string(dbus_message_get_member(msg)) == "NameOwnerChanged" {
		args: DBus_Message_Iter
		dbus_message_iter_init(msg, &args)
		name, _ := dbus_get_string(&args)
		_, _ = dbus_get_string(&args) // old owner
		new_owner, _ := dbus_get_string(&args)
		if name == "org.kde.StatusNotifierWatcher" && new_owner != "" do register_item((^Tray)(data))
	}
	return .Not_Yet_Handled
}

@(private = "file")
push_command :: proc(t: ^Tray, cmd: Tray_Command) {
	cmd := cmd
	cmd.name = strings.clone(cmd.name)
	append(&t.commands, cmd)
}

@(private = "file")
is_call :: proc(msg: ^DBus_Message, iface, member: string) -> bool {
	return dbus_message_get_type(msg) == DBUS_MESSAGE_TYPE_METHOD_CALL && string(dbus_message_get_interface(msg)) == iface && string(dbus_message_get_member(msg)) == member
}

@(private = "file")
reply_and_free :: proc(conn: ^DBus_Connection, reply: ^DBus_Message) -> DBus_Handler_Result {
	dbus_connection_send(conn, reply, nil)
	dbus_message_unref(reply)
	return .Handled
}

// --- The icon: org.kde.StatusNotifierItem ---

SNI_IFACE :: "org.kde.StatusNotifierItem"
SNI_PROPERTIES :: [?]string{"Category", "Id", "Title", "Status", "IconName", "IconPixmap", "IconThemePath", "ToolTip", "ItemIsMenu", "Menu", "WindowId"}
TRAY_ICON_SIZES :: [?]int{22, 44}

// The app's logo (docs/presetray.svg): a P with a rising sound line, in a 64-unit square.
// Each stroke is a segment with its half width; round caps and joins come from the distance.
@(private = "file")
LOGO_STROKES :: [?]struct{a, b: [2]f32, half: f32}{
	{{18.5, 14.5}, {18.5, 49.5}, 4.5}, // stem
	{{23, 14.5}, {34, 14.5}, 4.5}, // top of the bowl
	{{23, 37.5}, {34, 37.5}, 4.5}, // bottom of the bowl
	{{38, 52}, {44, 44}, 2.5}, // sound line
	{{44, 44}, {50, 49}, 2.5},
	{{50, 49}, {56, 40}, 2.5},
}
@(private = "file") LOGO_ARC_CENTER :: [2]f32{34, 26} // the bowl's right half: radius 11.5, half width 4.5

// How much of each pixel of a size×size square the logo covers, 0 to 1, row by row from the top.
logo_coverage :: proc(size: int, allocator := context.allocator) -> []f32 {
	cover := make([]f32, size * size, allocator)
	unit := 64 / f32(size)
	for y in 0 ..< size do for x in 0 ..< size {
		p := [2]f32{(f32(x) + 0.5) * unit, (f32(y) + 0.5) * unit}
		d := max(f32)
		for s in LOGO_STROKES {
			ab, ap := s.b - s.a, p - s.a
			t := clamp((ap.x * ab.x + ap.y * ab.y) / (ab.x * ab.x + ab.y * ab.y), 0, 1)
			q := p - (s.a + t * ab)
			d = min(d, math.sqrt(q.x * q.x + q.y * q.y) - s.half)
		}
		if p.x >= LOGO_ARC_CENTER.x {
			c := p - LOGO_ARC_CENTER
			d = min(d, abs(math.sqrt(c.x * c.x + c.y * c.y) - 11.5) - 4.5)
		}
		cover[y * size + x] = clamp(0.5 - d / unit, 0, 1) // a one-pixel soft edge
	}
	return cover
}

// The tray icon: the logo in the app's accent colour, ARGB32 in network byte order as
// StatusNotifierItem wants. Its own look tells it apart from EasyEffects' icon in the same tray.
tray_icon :: proc(size: int, allocator := context.allocator) -> []u8 {
	pixels := make([]u8, size * size * 4, allocator)
	for c, i in logo_coverage(size, context.temp_allocator) {
		p := pixels[i * 4:]
		p[0], p[1], p[2], p[3] = u8(c * 255 + 0.5), ACCENT.r, ACCENT.g, ACCENT.b
	}
	return pixels
}

@(private = "file")
put_pixmaps :: proc(it: ^DBus_Message_Iter) {
	pixmaps := dbus_open(it, DBUS_TYPE_ARRAY, "(iiay)")
	for size in TRAY_ICON_SIZES {
		s := dbus_open(&pixmaps, DBUS_TYPE_STRUCT)
		dbus_put_i32(&s, i32(size))
		dbus_put_i32(&s, i32(size))
		data := tray_icon(size, context.temp_allocator)
		bytes := dbus_open(&s, DBUS_TYPE_ARRAY, "y")
		ptr := raw_data(data)
		dbus_message_iter_append_fixed_array(&bytes, 'y', &ptr, i32(len(data)))
		dbus_close(&s, &bytes)
		dbus_close(&pixmaps, &s)
	}
	dbus_close(it, &pixmaps)
}

@(private = "file")
sni_handler :: proc "c" (conn: ^DBus_Connection, msg: ^DBus_Message, data: rawptr) -> DBus_Handler_Result {
	context = runtime.default_context()
	t := (^Tray)(data)
	switch {
	case is_call(msg, SNI_IFACE, "Activate"), is_call(msg, SNI_IFACE, "SecondaryActivate"):
		sync.lock(&t.mutex)
		push_command(t, {kind = .Show_Window})
		sync.unlock(&t.mutex)
		return reply_and_free(conn, dbus_message_new_method_return(msg))
	case is_call(msg, SNI_IFACE, "ContextMenu"), is_call(msg, SNI_IFACE, "Scroll"):
		return reply_and_free(conn, dbus_message_new_method_return(msg)) // the panel shows the menu itself
	case is_call(msg, "org.freedesktop.DBus.Properties", "GetAll"):
		reply := dbus_message_new_method_return(msg)
		it: DBus_Message_Iter
		dbus_message_iter_init_append(reply, &it)
		dict := dbus_open(&it, DBUS_TYPE_ARRAY, "{sv}")
		for name in SNI_PROPERTIES {
			entry := dbus_open(&dict, DBUS_TYPE_DICT_ENTRY)
			dbus_put_string(&entry, name)
			sni_put_property(&entry, name)
			dbus_close(&dict, &entry)
		}
		dbus_close(&it, &dict)
		return reply_and_free(conn, reply)
	case is_call(msg, "org.freedesktop.DBus.Properties", "Get"):
		args: DBus_Message_Iter
		dbus_message_iter_init(msg, &args)
		_, _ = dbus_get_string(&args) // interface
		name, _ := dbus_get_string(&args)
		reply := dbus_message_new_method_return(msg)
		it: DBus_Message_Iter
		dbus_message_iter_init_append(reply, &it)
		if !sni_put_property(&it, name) {
			dbus_message_unref(reply)
			return reply_and_free(conn, dbus_message_new_error(msg, "org.freedesktop.DBus.Error.UnknownProperty", cstr(name)))
		}
		return reply_and_free(conn, reply)
	}
	return .Not_Yet_Handled
}

// Writes one property as a variant; false if it isn't one of ours.
@(private = "file")
sni_put_property :: proc(it: ^DBus_Message_Iter, name: string) -> bool {
	switch name {
	case "Category":      dbus_put_variant(it, "ApplicationStatus")
	case "Id":            dbus_put_variant(it, "presetray")
	case "Title":         dbus_put_variant(it, "Presetray")
	case "Status":        dbus_put_variant(it, "Active")
	case "IconName":      dbus_put_variant(it, "") // empty, so the panel uses IconPixmap
	case "IconPixmap":
		v := dbus_open(it, DBUS_TYPE_VARIANT, "a(iiay)")
		put_pixmaps(&v)
		dbus_close(it, &v)
	case "IconThemePath": dbus_put_variant(it, "")
	case "ItemIsMenu":    dbus_put_variant(it, false) // left click opens the window, right click the menu
	case "Menu":          dbus_put_variant(it, Object_Path{MENU_PATH})
	case "WindowId":      dbus_put_variant(it, i32(0))
	case "ToolTip":
		// (icon name, icon pixmaps a(iiay), title, description)
		v := dbus_open(it, DBUS_TYPE_VARIANT, "(sa(iiay)ss)")
		s := dbus_open(&v, DBUS_TYPE_STRUCT)
		dbus_put_string(&s, "")
		put_pixmaps(&s)
		dbus_put_string(&s, "Presetray")
		dbus_put_string(&s, "")
		dbus_close(&v, &s)
		dbus_close(it, &v)
	case:
		return false
	}
	return true
}

// --- The menu: com.canonical.dbusmenu ---

MENU_IFACE :: "com.canonical.dbusmenu"

@(private = "file")
menu_handler :: proc "c" (conn: ^DBus_Connection, msg: ^DBus_Message, data: rawptr) -> DBus_Handler_Result {
	context = runtime.default_context()
	t := (^Tray)(data)
	sync.lock(&t.mutex)
	defer sync.unlock(&t.mutex)

	switch {
	case is_call(msg, MENU_IFACE, "GetLayout"):
		args: DBus_Message_Iter
		dbus_message_iter_init(msg, &args)
		parent, _ := dbus_get_i32(&args)
		depth, _ := dbus_get_i32(&args)
		reply := dbus_message_new_method_return(msg)
		it: DBus_Message_Iter
		dbus_message_iter_init_append(reply, &it)
		dbus_put_u32(&it, t.revision)
		put_layout(&it, t, parent, depth)
		return reply_and_free(conn, reply)
	case is_call(msg, MENU_IFACE, "GetGroupProperties"):
		// ids (ai), property names (as): every requested item with all its properties.
		args, ids: DBus_Message_Iter
		dbus_message_iter_init(msg, &args)
		dbus_message_iter_recurse(&args, &ids)
		wanted := make([dynamic]i32, context.temp_allocator)
		for id, ok := dbus_get_i32(&ids); ok; id, ok = dbus_get_i32(&ids) do append(&wanted, id)
		reply := dbus_message_new_method_return(msg)
		it: DBus_Message_Iter
		dbus_message_iter_init_append(reply, &it)
		list := dbus_open(&it, DBUS_TYPE_ARRAY, "(ia{sv})")
		for item in t.items {
			if len(wanted) > 0 && !slice_contains(wanted[:], item.id) do continue
			s := dbus_open(&list, DBUS_TYPE_STRUCT)
			dbus_put_i32(&s, item.id)
			put_item_properties(&s, item)
			dbus_close(&list, &s)
		}
		dbus_close(&it, &list)
		return reply_and_free(conn, reply)
	case is_call(msg, MENU_IFACE, "Event"):
		args: DBus_Message_Iter
		dbus_message_iter_init(msg, &args)
		id, _ := dbus_get_i32(&args)
		event, _ := dbus_get_string(&args)
		menu_event(t, id, event)
		return reply_and_free(conn, dbus_message_new_method_return(msg))
	case is_call(msg, MENU_IFACE, "EventGroup"):
		// a(isvu): id, event, data, timestamp; replies with the ids it couldn't find (none).
		args, events: DBus_Message_Iter
		dbus_message_iter_init(msg, &args)
		dbus_message_iter_recurse(&args, &events)
		for dbus_message_iter_get_arg_type(&events) == DBUS_TYPE_STRUCT {
			e: DBus_Message_Iter
			dbus_message_iter_recurse(&events, &e)
			id, _ := dbus_get_i32(&e)
			event, _ := dbus_get_string(&e)
			menu_event(t, id, event)
			dbus_message_iter_next(&events)
		}
		reply := dbus_message_new_method_return(msg)
		it: DBus_Message_Iter
		dbus_message_iter_init_append(reply, &it)
		errors := dbus_open(&it, DBUS_TYPE_ARRAY, "i")
		dbus_close(&it, &errors)
		return reply_and_free(conn, reply)
	case is_call(msg, MENU_IFACE, "AboutToShow"):
		reply := dbus_message_new_method_return(msg)
		it: DBus_Message_Iter
		dbus_message_iter_init_append(reply, &it)
		dbus_put_bool(&it, false) // the menu is always current
		return reply_and_free(conn, reply)
	case is_call(msg, MENU_IFACE, "AboutToShowGroup"):
		reply := dbus_message_new_method_return(msg)
		it: DBus_Message_Iter
		dbus_message_iter_init_append(reply, &it)
		for _ in 0 ..< 2 { // updatesNeeded, idErrors: both empty
			a := dbus_open(&it, DBUS_TYPE_ARRAY, "i")
			dbus_close(&it, &a)
		}
		return reply_and_free(conn, reply)
	case is_call(msg, "org.freedesktop.DBus.Properties", "Get"), is_call(msg, "org.freedesktop.DBus.Properties", "GetAll"):
		get_all := string(dbus_message_get_member(msg)) == "GetAll"
		name := ""
		if !get_all {
			args: DBus_Message_Iter
			dbus_message_iter_init(msg, &args)
			_, _ = dbus_get_string(&args)
			name, _ = dbus_get_string(&args)
		}
		reply := dbus_message_new_method_return(msg)
		it: DBus_Message_Iter
		dbus_message_iter_init_append(reply, &it)
		props := [?]string{"Version", "TextDirection", "Status"}
		if get_all {
			dict := dbus_open(&it, DBUS_TYPE_ARRAY, "{sv}")
			for p in props {
				entry := dbus_open(&dict, DBUS_TYPE_DICT_ENTRY)
				dbus_put_string(&entry, p)
				menu_put_property(&entry, p)
				dbus_close(&dict, &entry)
			}
			dbus_close(&it, &dict)
		} else if !menu_put_property(&it, name) {
			dbus_message_unref(reply)
			return reply_and_free(conn, dbus_message_new_error(msg, "org.freedesktop.DBus.Error.UnknownProperty", cstr(name)))
		}
		return reply_and_free(conn, reply)
	}
	return .Not_Yet_Handled
}

@(private = "file")
menu_put_property :: proc(it: ^DBus_Message_Iter, name: string) -> bool {
	switch name {
	case "Version":       dbus_put_variant(it, u32(3))
	case "TextDirection": dbus_put_variant(it, "ltr")
	case "Status":        dbus_put_variant(it, "normal")
	case:                 return false
	}
	return true
}

@(private = "file")
menu_event :: proc(t: ^Tray, id: i32, event: string) {
	if event != "clicked" do return
	for item in t.items {
		if item.id != id || !item.enabled do continue
		#partial switch item.type {
		case .Normal, .Radio, .Check: push_command(t, item.command)
		}
	}
}

// One node of the layout, (ia{sv}av), with its children down to `depth` levels (-1: all).
@(private = "file")
put_layout :: proc(it: ^DBus_Message_Iter, t: ^Tray, id: i32, depth: i32) {
	s := dbus_open(it, DBUS_TYPE_STRUCT)
	dbus_put_i32(&s, id)
	if id == 0 {
		props := dbus_open(&s, DBUS_TYPE_ARRAY, "{sv}")
		dbus_put_entry(&props, "children-display", "submenu")
		dbus_close(&s, &props)
	} else {
		for item in t.items do if item.id == id do put_item_properties(&s, item)
	}
	children := dbus_open(&s, DBUS_TYPE_ARRAY, "v")
	if depth != 0 {
		for item in t.items {
			if item.parent != id do continue
			v := dbus_open(&children, DBUS_TYPE_VARIANT, "(ia{sv}av)")
			put_layout(&v, t, item.id, depth - 1)
			dbus_close(&children, &v)
		}
	}
	dbus_close(&s, &children)
	dbus_close(it, &s)
}

@(private = "file")
put_item_properties :: proc(it: ^DBus_Message_Iter, item: Tray_Item) {
	props := dbus_open(it, DBUS_TYPE_ARRAY, "{sv}")
	defer dbus_close(it, &props)
	if item.type == .Separator {
		dbus_put_entry(&props, "type", "separator")
		dbus_put_entry(&props, "visible", true)
		return
	}
	dbus_put_entry(&props, "type", "standard")
	// dbusmenu reads "_" as an access-key marker; "__" shows one underscore.
	label, _ := strings.replace_all(item.label, "_", "__", context.temp_allocator)
	dbus_put_entry(&props, "label", label)
	// Always sent, even at their default: KDE's importer only updates the properties it receives, so an
	// item disabled while a preset loads would stay disabled after the next layout.
	dbus_put_entry(&props, "enabled", item.enabled && item.type != .Label)
	dbus_put_entry(&props, "visible", true)
	#partial switch item.type {
	case .Radio:
		dbus_put_entry(&props, "toggle-type", "radio")
		dbus_put_entry(&props, "toggle-state", i32(item.checked ? 1 : 0))
	case .Check:
		dbus_put_entry(&props, "toggle-type", "checkmark")
		dbus_put_entry(&props, "toggle-state", i32(item.checked ? 1 : 0))
	case .Submenu:
		dbus_put_entry(&props, "children-display", "submenu")
	}
}

@(private = "file")
slice_contains :: proc(s: []i32, v: i32) -> bool {
	for x in s do if x == v do return true
	return false
}


// --- Start at login: a desktop entry in ~/.config/autostart (the XDG autostart spec) ---

@(private = "file")
autostart_path :: proc() -> (dir, path: string, ok: bool) {
	config, err := os.user_config_dir(context.temp_allocator)
	if err != nil do return
	dir = strings.concatenate({config, "/autostart"}, context.temp_allocator)
	return dir, strings.concatenate({dir, "/presetray.desktop"}, context.temp_allocator), true
}

autostart_enabled :: proc() -> bool {
	_, path, ok := autostart_path()
	return ok && os.exists(path)
}

// On: writes the entry, starting this binary hidden in the tray. Off: moves it to the trash.
set_autostart :: proc(on: bool) -> bool {
	dir, path, ok := autostart_path()
	if !ok do return false
	if !on {
		state, _, _, err := os.process_exec({command = {"gio", "trash", "--", path}}, context.temp_allocator)
		return err == nil && state.exit_code == 0
	}
	exe, err := os.read_link("/proc/self/exe", context.temp_allocator)
	if err != nil do return false
	if mk := os.make_directory_all(dir); mk != nil && mk != .Exist do return false
	entry := fmt.tprintf("[Desktop Entry]\nType=Application\nName=Presetray\nComment=EasyEffects presets in the system tray\nExec=\"%s\" --tray\nIcon=audio-card\nTerminal=false\nX-GNOME-Autostart-enabled=true\n", exe)
	return os.write_entire_file(path, transmute([]byte)entry) == nil
}
