package main

// Layers, each in its own file; data flows one way through the frame:
//   tick (background results, timers) -> input -> view -> update
// app.odin: App and update, the only code that changes App or asks EasyEffects for something.
// view.odin: draws App and turns clicks and keys into Actions. ui.odin: colours, fonts, widgets.
// easyeffects.odin: EasyEffects commands and preset files. worker.odin: background threads.
// i18n.odin: strings and the language setting.

import rl "vendor:raylib"

main :: proc() {
	rl.SetConfigFlags({.WINDOW_RESIZABLE, .MSAA_4X_HINT, .VSYNC_HINT})
	rl.InitWindow(760, 560, "effects_arch")
	defer rl.CloseWindow()
	rl.SetWindowMinSize(560, 400)
	rl.SetTargetFPS(60)
	rl.SetExitKey(.KEY_NULL) // Esc closes the preset dropdown, not the app.

	set_language(load_language())
	app: App
	app_init(&app, poller_start())
	fonts := load_fonts(app.presets)
	ui: Ui

	for !rl.WindowShouldClose() {
		defer free_all(context.temp_allocator)
		tick(&app, rl.GetTime())

		actions := make(Actions, context.temp_allocator)
		read_keys(app, &ui, &actions)
		rl.BeginDrawing()
		rl.ClearBackground(BG)
		draw(app, &ui, fonts, &actions)
		rl.EndDrawing()

		for action in actions do update(&app, action)
	}
}
