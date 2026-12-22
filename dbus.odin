// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// The few libdbus-1 calls the tray needs. libdbus is on every desktop Linux; see
// https://dbus.freedesktop.org/doc/api/html/ for what each call does.

import "core:c"

foreign import libdbus "system:dbus-1"

DBus_Connection :: struct {}
DBus_Message :: struct {}
dbus_bool :: u32

DBus_Error :: struct {
	name, message: cstring,
	dummy:         c.uint, // five 1-bit fields in C
	padding1:      rawptr,
}

// Opaque in C; same size and alignment as the C struct on 64-bit Linux (72 bytes).
DBus_Message_Iter :: struct #align (8) {
	_: [72]u8,
}

DBus_Handler_Result :: enum c.int {
	Handled,
	Not_Yet_Handled,
	Need_Memory,
}

DBus_Object_Path_VTable :: struct {
	unregister_function: proc "c" (conn: ^DBus_Connection, data: rawptr),
	message_function:    proc "c" (conn: ^DBus_Connection, msg: ^DBus_Message, data: rawptr) -> DBus_Handler_Result,
	pad:                 [4]rawptr,
}

DBUS_BUS_SESSION :: 0
DBUS_NAME_FLAG_DO_NOT_QUEUE :: 4

// Argument type codes, as in the D-Bus signature syntax.
DBUS_TYPE_INT32 :: 'i'
DBUS_TYPE_UINT32 :: 'u'
DBUS_TYPE_BOOLEAN :: 'b'
DBUS_TYPE_STRING :: 's'
DBUS_TYPE_OBJECT_PATH :: 'o'
DBUS_TYPE_ARRAY :: 'a'
DBUS_TYPE_VARIANT :: 'v'
DBUS_TYPE_STRUCT :: 'r'
DBUS_TYPE_DICT_ENTRY :: 'e'

@(default_calling_convention = "c")
foreign libdbus {
	dbus_threads_init_default :: proc() -> dbus_bool ---
	dbus_error_init :: proc(err: ^DBus_Error) ---
	dbus_error_free :: proc(err: ^DBus_Error) ---
	dbus_error_is_set :: proc(err: ^DBus_Error) -> dbus_bool ---
	dbus_bus_get :: proc(type: c.int, err: ^DBus_Error) -> ^DBus_Connection ---
	dbus_bus_request_name :: proc(conn: ^DBus_Connection, name: cstring, flags: c.uint, err: ^DBus_Error) -> c.int ---
	dbus_bus_name_has_owner :: proc(conn: ^DBus_Connection, name: cstring, err: ^DBus_Error) -> dbus_bool ---
	dbus_connection_try_register_object_path :: proc(conn: ^DBus_Connection, path: cstring, vtable: ^DBus_Object_Path_VTable, data: rawptr, err: ^DBus_Error) -> dbus_bool ---
	dbus_connection_read_write_dispatch :: proc(conn: ^DBus_Connection, timeout_ms: c.int) -> dbus_bool ---
	dbus_connection_send :: proc(conn: ^DBus_Connection, msg: ^DBus_Message, serial: ^u32) -> dbus_bool ---
	dbus_connection_send_with_reply_and_block :: proc(conn: ^DBus_Connection, msg: ^DBus_Message, timeout_ms: c.int, err: ^DBus_Error) -> ^DBus_Message ---
	dbus_connection_flush :: proc(conn: ^DBus_Connection) ---
	dbus_message_new_method_call :: proc(dest, path, iface, method: cstring) -> ^DBus_Message ---
	dbus_message_new_method_return :: proc(call: ^DBus_Message) -> ^DBus_Message ---
	dbus_message_new_signal :: proc(path, iface, name: cstring) -> ^DBus_Message ---
	dbus_message_new_error :: proc(reply_to: ^DBus_Message, name, message: cstring) -> ^DBus_Message ---
	dbus_message_unref :: proc(msg: ^DBus_Message) ---
	dbus_message_get_interface :: proc(msg: ^DBus_Message) -> cstring ---
	dbus_message_get_member :: proc(msg: ^DBus_Message) -> cstring ---
	dbus_message_get_type :: proc(msg: ^DBus_Message) -> c.int ---
	dbus_message_iter_init :: proc(msg: ^DBus_Message, iter: ^DBus_Message_Iter) -> dbus_bool ---
	dbus_message_iter_init_append :: proc(msg: ^DBus_Message, iter: ^DBus_Message_Iter) ---
	dbus_bus_add_match :: proc(conn: ^DBus_Connection, rule: cstring, err: ^DBus_Error) ---
	dbus_connection_add_filter :: proc(conn: ^DBus_Connection, filter: proc "c" (conn: ^DBus_Connection, msg: ^DBus_Message, data: rawptr) -> DBus_Handler_Result, data: rawptr, free_data: rawptr) -> dbus_bool ---
	dbus_message_iter_append_fixed_array :: proc(iter: ^DBus_Message_Iter, element_type: c.int, value: rawptr, n_elements: c.int) -> dbus_bool ---
	dbus_message_iter_append_basic :: proc(iter: ^DBus_Message_Iter, type: c.int, value: rawptr) -> dbus_bool ---
	dbus_message_iter_open_container :: proc(iter: ^DBus_Message_Iter, type: c.int, signature: cstring, sub: ^DBus_Message_Iter) -> dbus_bool ---
	dbus_message_iter_close_container :: proc(iter: ^DBus_Message_Iter, sub: ^DBus_Message_Iter) -> dbus_bool ---
	dbus_message_iter_get_arg_type :: proc(iter: ^DBus_Message_Iter) -> c.int ---
	dbus_message_iter_get_basic :: proc(iter: ^DBus_Message_Iter, value: rawptr) ---
	dbus_message_iter_next :: proc(iter: ^DBus_Message_Iter) -> dbus_bool ---
	dbus_message_iter_recurse :: proc(iter: ^DBus_Message_Iter, sub: ^DBus_Message_Iter) ---
}

DBUS_MESSAGE_TYPE_METHOD_CALL :: 1

// Small writers over an append iterator, so message building reads top-down.

dbus_put_string :: proc(it: ^DBus_Message_Iter, s: string) {
	cs := cstr(s)
	dbus_message_iter_append_basic(it, DBUS_TYPE_STRING, &cs)
}

dbus_put_path :: proc(it: ^DBus_Message_Iter, s: string) {
	cs := cstr(s)
	dbus_message_iter_append_basic(it, DBUS_TYPE_OBJECT_PATH, &cs)
}

dbus_put_i32 :: proc(it: ^DBus_Message_Iter, v: i32) {
	v := v
	dbus_message_iter_append_basic(it, DBUS_TYPE_INT32, &v)
}

dbus_put_u32 :: proc(it: ^DBus_Message_Iter, v: u32) {
	v := v
	dbus_message_iter_append_basic(it, DBUS_TYPE_UINT32, &v)
}

dbus_put_bool :: proc(it: ^DBus_Message_Iter, v: bool) {
	b: dbus_bool = v ? 1 : 0
	dbus_message_iter_append_basic(it, DBUS_TYPE_BOOLEAN, &b)
}

dbus_open :: proc(it: ^DBus_Message_Iter, type: rune, signature: cstring = nil) -> (sub: DBus_Message_Iter) {
	dbus_message_iter_open_container(it, c.int(type), signature, &sub)
	return
}

dbus_close :: proc(it, sub: ^DBus_Message_Iter) {
	dbus_message_iter_close_container(it, sub)
}

// A value wrapped in a variant: v(s), v(b), v(i), v(u), v(o).
dbus_put_variant :: proc(it: ^DBus_Message_Iter, value: union {
		string,
		bool,
		i32,
		u32,
		Object_Path,
	}) {
	switch v in value {
	case string:
		sub := dbus_open(it, DBUS_TYPE_VARIANT, "s")
		dbus_put_string(&sub, v)
		dbus_close(it, &sub)
	case bool:
		sub := dbus_open(it, DBUS_TYPE_VARIANT, "b")
		dbus_put_bool(&sub, v)
		dbus_close(it, &sub)
	case i32:
		sub := dbus_open(it, DBUS_TYPE_VARIANT, "i")
		dbus_put_i32(&sub, v)
		dbus_close(it, &sub)
	case u32:
		sub := dbus_open(it, DBUS_TYPE_VARIANT, "u")
		dbus_put_u32(&sub, v)
		dbus_close(it, &sub)
	case Object_Path:
		sub := dbus_open(it, DBUS_TYPE_VARIANT, "o")
		dbus_put_path(&sub, v.path)
		dbus_close(it, &sub)
	}
}

Object_Path :: struct {
	path: string, // a struct, not a distinct string, so plain strings never convert to it by mistake
}

// One {sv} entry of a property dictionary.
dbus_put_entry :: proc(it: ^DBus_Message_Iter, key: string, value: union {
		string,
		bool,
		i32,
		u32,
		Object_Path,
	}) {
	entry := dbus_open(it, DBUS_TYPE_DICT_ENTRY)
	dbus_put_string(&entry, key)
	dbus_put_variant(&entry, value)
	dbus_close(it, &entry)
}

// Reads the next basic argument of a message; ok is false if the type differs.
dbus_get_string :: proc(it: ^DBus_Message_Iter) -> (s: string, ok: bool) {
	if dbus_message_iter_get_arg_type(it) != DBUS_TYPE_STRING do return "", false
	cs: cstring
	dbus_message_iter_get_basic(it, &cs)
	dbus_message_iter_next(it)
	return string(cs), true
}

dbus_get_i32 :: proc(it: ^DBus_Message_Iter) -> (v: i32, ok: bool) {
	if dbus_message_iter_get_arg_type(it) != DBUS_TYPE_INT32 do return 0, false
	dbus_message_iter_get_basic(it, &v)
	dbus_message_iter_next(it)
	return v, true
}
