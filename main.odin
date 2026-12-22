// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// Layers, each in its own file; data flows one way through the frame:
//   tick (background results, timers) -> input -> view -> update
// app.odin: App and update, the only code that changes App or asks EasyEffects for something.
// view*.odin: draw App and turn clicks and keys into Actions. ui.odin: colours, fonts, widgets.
// easyeffects.odin: EasyEffects commands and files. audio_devices.odin: the sound server's devices.
// worker.odin: background threads. tray.odin + dbus.odin: the system tray icon and menu.
// i18n.odin: strings and the language setting.

import "core:slice"
import "core:os"
import "core:strings"
import rl "vendor:raylib"
import "vendor:raylib/rlgl"

main :: proc() {
	migrate_from_effects_arch()
	tray := tray_start() // nil without a tray host: closing the window then quits
	// --tray (used by the login entry): start hidden in the tray, if there is one.
	hidden := tray != nil && slice.contains(os.args[1:], "--tray")
	flags: rl.ConfigFlags = {.WINDOW_RESIZABLE, .MSAA_4X_HINT, .VSYNC_HINT}
	if hidden do flags += {.WINDOW_HIDDEN}
	rl.SetConfigFlags(flags)
	rl.InitWindow(760, 600, "Presetray") // room for the equalizer's full-size chart and a few of its rows
	defer rl.CloseWindow()
	set_window_icon()
	rl.SetWindowMinSize(560, 400)
	rl.SetTargetFPS(60)
	rl.SetExitKey(.KEY_NULL) // Esc closes the preset dropdown, not the app.

	set_language(load_language())
	app: App
	app_init(&app, poller_start())
	fonts := load_fonts(app.presets)
	ui: Ui
	autostart := autostart_enabled()
	if tray == nil do set_status(&app, false, tr(.No_Tray))

	shots_dir := arg_after("--screenshots") // the README's screenshots: see screenshot_step
	frame := 0
	// Quit was asked with unsaved edits: the discard dialog is up, and the app ends once the editor closes.
	quit_pending := false

	main_loop: for {
		defer free_all(context.temp_allocator)
		if quit_pending {
			if app.screen != .Editor do break // discarded (or saved)
			if !app.editor.confirm_discard do quit_pending = false // "Keep editing"
		}
		// With a tray icon, closing the window hides it; Quit in the tray's menu ends the app.
		if rl.WindowShouldClose() {
			glfwSetWindowShouldClose(rl.GetWindowHandle(), 0) // raylib never clears it
			if tray == nil {
				if !ask_before_quit(&app) do break
				quit_pending = true
				continue
			}
			rl.SetWindowState({.WINDOW_HIDDEN})
			hidden = true
		}
		tick(&app, rl.GetTime())

		actions := make(Actions, context.temp_allocator)
		if tray != nil {
			tray_sync(tray, app, autostart)
			for cmd in tray_take(tray) {
				switch cmd.kind {
				case .Show_Window:
					rl.ClearWindowState({.WINDOW_HIDDEN})
					rl.SetWindowFocused()
					hidden = false
				case .Quit:
					if !ask_before_quit(&app) do break main_loop
					rl.ClearWindowState({.WINDOW_HIDDEN})
					rl.SetWindowFocused()
					hidden, quit_pending = false, true
				case .Activate_Preset:
					append(&actions, Activate_Named{cmd.preset_kind, cmd.name})
				case .Set_Effects:
					append(&actions, Set_Effects{cmd.on})
				case .Start:
					append(&actions, Start{})
				case .Set_Autostart:
					if set_autostart(cmd.on) do autostart = cmd.on
					else do set_status(&app, true, tr(.Autostart_Failed))
				}
			}
		}

		if hidden {
			// Nothing to draw; keep the loop (background results, tray clicks) at a low rate.
			rl.PollInputEvents()
			rl.WaitTime(0.05)
		} else {
			read_keys(app, &ui, &actions)
			rl.BeginDrawing()
			rl.ClearBackground(BG)
			draw(app, &ui, fonts, &actions)
			if shots_dir != "" {
				if !screenshot_step(&app, &actions, shots_dir, frame) do break main_loop
				frame += 1
			}
			rl.EndDrawing()
		}

		for action in actions do update(&app, action)
	}
	abandon_editor(&app) // quitting mid-edit after "Apply and listen": the file goes back as it was
}

// Before quitting: unsaved edits in the editor open the "Discard changes?" dialog instead, and the
// caller waits for the answer. Returns whether it did.
ask_before_quit :: proc(app: ^App) -> bool {
	if app.screen != .Editor || !editor_dirty(app.editor) do return false
	update(app, Close_Editor{}) // dirty, so this opens the dialog
	return true
}

// GLFW ships inside raylib's library; raylib has no call to undo a close request.
foreign import raylib_glfw {"vendor:raylib/linux/libraylib.a", "system:dl", "system:pthread", "system:m"}

@(default_calling_convention = "c")
foreign raylib_glfw {
	glfwSetWindowShouldClose :: proc(window: rawptr, value: i32) ---
}

// The app was called effects_arch. Move its config (language, "Apply and listen" backups) and its
// login entry to the new name, so an update loses neither the language nor a preset to recover.
migrate_from_effects_arch :: proc() {
	config, err := os.user_config_dir(context.temp_allocator)
	if err != nil do return
	migrate_config_dir(config)
	// The old entry starts the old binary: write the new one first, drop the old only once that worked.
	old_entry := strings.concatenate({config, "/autostart/effects_arch.desktop"}, context.temp_allocator)
	if os.exists(old_entry) && set_autostart(true) do os.remove(old_entry)
}

// Never over an existing presetray folder: that one is newer.
migrate_config_dir :: proc(config: string) {
	old_dir := strings.concatenate({config, "/effects_arch"}, context.temp_allocator)
	new_dir := strings.concatenate({config, "/presetray"}, context.temp_allocator)
	if os.exists(old_dir) && !os.exists(new_dir) do os.rename(old_dir, new_dir)
}

// The logo as the window icon (taskbar, window switcher). Wayland ignores it: there the desktop
// takes the icon from an installed .desktop file instead.
set_window_icon :: proc() {
	SIZE :: 64
	pixels := make([]rl.Color, SIZE * SIZE, context.temp_allocator)
	for c, i in logo_coverage(SIZE, context.temp_allocator) do pixels[i] = {ACCENT.r, ACCENT.g, ACCENT.b, u8(c * 255 + 0.5)}
	rl.SetWindowIcon({data = raw_data(pixels), width = SIZE, height = SIZE, mipmaps = 1, format = .UNCOMPRESSED_R8G8B8A8})
}

// The value after flag in the command line, or "".
arg_after :: proc(flag: string) -> string {
	args := os.args[1:]
	for a, i in args do if a == flag && i + 1 < len(args) do return args[i + 1]
	return ""
}

// --screenshots DIR: walks the screens the README shows, saving one PNG each into DIR, then quits.
// tools/screenshots.sh runs it with throwaway data and config folders. Called between draw and
// EndDrawing, while the frame is still in the back buffer.
screenshot_step :: proc(app: ^App, actions: ^Actions, dir: string, frame: int) -> (keep_going: bool) {
	STEP :: 90 // frames between shots: time for EasyEffects' state and the fonts to settle
	save :: proc(dir, name: string) {
		rlgl.DrawRenderBatchActive() // raylib draws in batches; the last one is still pending
		img := rl.LoadImageFromScreen()
		defer rl.UnloadImage(img)
		rl.ExportImage(img, cstr(strings.concatenate({dir, "/", name}, context.temp_allocator)))
	}
	if frame % STEP != STEP - 1 do return true
	switch frame / STEP {
	case 0:
		if app.ask_recommended do save(dir, "ask.png")
		append(actions, Answer_Recommended{false})
	case 1:
		save(dir, "main.png")
		append(actions, Open_Editor{})
	case 2:
		save(dir, "editor.png")
		append(actions, Close_Editor{}, Open_Recommended{})
	case 3:
		save(dir, "recommended.png")
	case:
		return false
	}
	return true
}
