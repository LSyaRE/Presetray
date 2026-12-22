# Recommended Presets Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Presetray ships 16 recommended EasyEffects presets, installs them on a first start with no presets, asks once otherwise, and offers a screen to add them later.

**Architecture:** The presets are JSON files in `presets/{output,input}/`, embedded with `#load_directory`. A new `recommended.odin` holds the embedded data, the curated list with descriptions, the file writing and the "asked" flag; `app.odin` gets the screen, actions and first-start decision; `view_recommended.odin` draws the screen and the one-time dialog.

**Tech Stack:** Odin (dev-2026-12 nightly), `vendor:raylib`, `core:testing`; Python 3 for the generator.

**Spec:** `docs/features/09-recommended-presets.md`

## Global Constraints

- Layers as in `docs/features/README.md`: state changes only in `update` through an `Action`; views draw and emit actions; strings in `i18n.odin`, English and Spanish (a missing translation fails to compile).
- Never overwrite a preset: every write goes through `write_new_file(dir, name, data)` (no `replace`). A name that exists, case ignored (`strings.equal_fold`), is skipped.
- The embedded files are written byte for byte; Presetray never edits them.
- The flag file is `<user config dir>/presetray/recommended`, content `asked\n`, next to `language`.
- Auto-install only when the flag is not set.
- All code, comments, UI text and docs in English (Spanish only as the `.Spanish` translations).
- Each commit ends with the line `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

- **EasyEffects never run yet** (no `~/.local/share/easyeffects/output/`): adding must create the folder. Test in Task 2.
- **Same name, other case** (`warm.json` already there): skipped, the user's file untouched. Test in Task 2.
- **Unwritable preset folder:** adding stops with an error status, no crash, nothing half-written listed (temp files start with `.`). Test in Task 2.
- **Unwritable config folder:** the flag can't be saved; the dialog shows again next start, and an error status says why. Test in Task 2 (`mark_recommended_asked_in` returns the error).
- **Narrow window (560 px, the minimum):** the new header button must not overlap the Output/Input switch or Autoload. Checked by hand in Task 5 at 560×400.

---

### Task 1: Preset files and their generator

**Files:**
- Create: `tools/gen_recommended_presets.py` (from `/tmp/claude-1000/s/677834147061/scratchpad/make_presets.py`, v2 values, which the user approved by ear)
- Create: `presets/output/*.json` (12), `presets/input/*.json` (4), generated

**Interfaces:**
- Produces: `presets/output/{Neutral,Bass Boost,Gentle V,Electronic Bass,Warm,Bright,Low Volume,Movie Night,Spoken Word,Laptop Speakers,Gaming,Headphone Crossfeed}.json`, `presets/input/{Clear Call,Podcast Voice,Stream Chat,Noisy Room}.json`.

- [ ] **Step 1:** Copy the scratch script to `tools/gen_recommended_presets.py`, add the SPDX/copyright header used by `tools/gen_effect_params.py`, and change its CLI to `tools/gen_recommended_presets.py <out-dir> [--check <easyeffects-source-dir>]`: it writes `<out-dir>/{output,input}/<name>.json` (replacing files there: they are generated), `json.dump(..., indent=4, sort_keys=True)` plus a trailing newline. Drop `--replace`/`--dry-run` and the never-overwrite logic (that belongs to the app). `--check` runs the key/enum validation from `/tmp/claude-1000/s/677834147061/scratchpad/validate.py` (unescape kcfg labels with `html.unescape`) and exits 1 on any problem.
- [ ] **Step 2:** Run `python3 -I tools/gen_recommended_presets.py presets --check /tmp/claude-1000/s/677834147061/scratchpad/ee/src`. Expected: `problems: 0`, 16 files.
- [ ] **Step 3:** Check they match what the user tested: `for f in presets/output/*.json; do python3 -c "import json,sys; a=json.load(open(sys.argv[1])); b=json.load(open(sys.argv[2])); sys.exit(a!=b)" "$f" ~/.local/share/easyeffects/output/"$(basename "$f")" || echo DIFF "$f"; done` (same for input). Expected: no `DIFF`.
- [ ] **Step 4: Commit** `git add tools/gen_recommended_presets.py presets && git commit -m "Add the recommended presets and their generator"`

### Task 2: Embedded data, adding and the asked flag

**Files:**
- Create: `recommended.odin`
- Test: `app_test.odin`

**Interfaces:**
- Consumes: `write_new_file(dir, name: string, data: []byte, replace := false) -> os.Error`, `preset_dir(kind) -> (string, os.Error)` (easyeffects.odin), `Msg` (i18n.odin).
- Produces:
  - `Recommended :: struct { name: string, about: Msg }`
  - `RECOMMENDED_LIST := [Kind][]Recommended{...}` — curated display order: Output: Neutral, Bass Boost, Electronic Bass, Gentle V, Warm, Bright, Low Volume, Movie Night, Spoken Word, Gaming, Headphone Crossfeed, Laptop Speakers; Input: Clear Call, Podcast Voice, Stream Chat, Noisy Room. `about` is `.About_<Name>` (Task 4 adds the Msgs; in this task add them to the `Msg` enum and both tables with the copy from Task 4 so it compiles).
  - `RECOMMENDED_FILES := [Kind][]runtime.Load_Directory_File{.Output = #load_directory("presets/output"), .Input = #load_directory("presets/input")}` (names include `.json`).
  - `recommended_data :: proc(kind: Kind, name: string) -> ([]byte, bool)`
  - `missing_recommended :: proc(kind: Kind, existing: []string, allocator := context.temp_allocator) -> []string` — names of `RECOMMENDED_LIST[kind]` in list order with no `equal_fold` match in `existing`.
  - `add_recommended_to :: proc(dir: string, kind: Kind, names: []string, existing: []string) -> (added: int, err: os.Error)` — for each name not in `existing` (`equal_fold`), `write_new_file(dir, name, data)`; an `.Exist` from the write counts as skipped, any other error stops and is returned with the count so far.
  - `add_recommended :: proc(kind: Kind, names: []string, existing: []string) -> (int, os.Error)` — `preset_dir` + `add_recommended_to`.
  - `recommended_asked_in :: proc(dir: string) -> bool`, `mark_recommended_asked_in :: proc(dir: string) -> os.Error` (makes `dir`, writes `recommended`), and `recommended_asked() -> bool` / `mark_recommended_asked() -> os.Error` on `<user config dir>/presetray`.

- [ ] **Step 1: Write the failing tests** in `app_test.odin`:
  - `test_recommended_list_matches_files`: for each kind, the set `{f.name}` of `RECOMMENDED_FILES[kind]` equals `{r.name + ".json"}` of `RECOMMENDED_LIST[kind]`; each file parses with `json.parse` and its root object has exactly one key, `KIND_NAME[kind]`.
  - `test_add_recommended`: temp dir `dir/output` that does not exist yet; `existing = {"WARM"}`; a file `dir/output/Neutral.json` with content `mine`; `add_recommended_to(dir/output, .Output, {"Neutral", "Warm", "Bass Boost"}, existing)` → `added == 1`, err nil; `Bass Boost.json` bytes equal `recommended_data(.Output, "Bass Boost")`; `Neutral.json` still `mine`; no `Warm.json`.
  - `test_add_recommended_unwritable`: dir is a regular file path → err != nil, added == 0.
  - `test_missing_recommended`: `missing_recommended(.Input, {"clear call", "Other"})` == `{"Podcast Voice", "Stream Chat", "Noisy Room"}`.
  - `test_recommended_flag`: temp config dir → `recommended_asked_in` false; `mark_recommended_asked_in` nil, then true; `mark_recommended_asked_in(<a file path>)` returns an error.
- [ ] **Step 2:** `odin test .` — Expected: compile errors for the undefined names.
- [ ] **Step 3:** Implement `recommended.odin` with the interfaces above (header comment: what the file holds and that the list must match `presets/`, which a test checks).
- [ ] **Step 4:** `odin test .` — Expected: all tests pass.
- [ ] **Step 5: Commit** `git add recommended.odin app_test.odin i18n.odin && git commit -m "Embed the recommended presets and add them without overwriting"`

### Task 3: App state, actions and the first-start decision

**Files:**
- Modify: `app.odin` (App struct, `Screen`, `Action` union and structs, `app_init`, `update`)
- Test: `app_test.odin`

**Interfaces:**
- Consumes: Task 2's `missing_recommended`, `add_recommended`, `recommended_asked`, `mark_recommended_asked`.
- Produces:
  - `Screen.Recommended`; `App.ask_recommended: bool` (the one-time dialog is open); `App.recommended_kind: Kind` (the screen's Output/Input tab, starts at `app.kind`).
  - Actions: `Open_Recommended :: struct {}`, `Close_Recommended :: struct {}`, `Switch_Recommended_Kind :: struct { kind: Kind }`, `Add_Recommended :: struct { kind: Kind, name: string }` (`name == ""`: all missing of `kind`), `Answer_Recommended :: struct { add: bool }`.
  - `recommended_start :: proc(presets: [Kind][]string, asked: bool) -> (install: [Kind]bool, ask: bool)` — pure: if `asked`, nothing. Otherwise `install[k]` = `len(presets[k]) == 0`; `ask` = some kind has presets and `len(missing_recommended(k, presets[k])) > 0`.

- [ ] **Step 1: Write the failing tests:**
  - `test_recommended_start`: both empty, not asked → `install = {true, true}`, `ask = false`; output `{"Bass"}`, input empty → `install = {false, true}`, `ask = true`; asked → all false; output holding every recommended output name and input empty → `install = {false, true}`, `ask = false`.
  - `test_answer_recommended_not_now`: `app.ask_recommended = true`, `update(&app, Answer_Recommended{false})` → `ask_recommended == false`. (The flag write is not asserted here: it uses the real config dir. Keep `update` thin so the logic sits in Task 2's tested procs.)
  - `test_recommended_screen`: `update(Open_Recommended{})` from `.Main` → `screen == .Recommended`, `recommended_kind == app.kind`; `Switch_Recommended_Kind{.Input}` → `.Input`; `Close_Recommended{}` → `.Main`; `Open_Recommended` from `.Editor` → unchanged.
- [ ] **Step 2:** `odin test .` — Expected: compile errors.
- [ ] **Step 3:** Implement. In `app_init`, after `reload_presets(app)` and before `apply_engine`: `install, ask := recommended_start(app.presets, recommended_asked())`; for each kind with `install[k]`, `add_recommended(k, missing_recommended(k, nil), nil)`; if anything was installed `reload_presets(app)` and set the status `.Recommended_Installed`; if `!ask` and not asked, `mark_recommended_asked()` (error → status `.Recommended_Flag_Error`); `app.ask_recommended = ask`. In `update`: `Answer_Recommended` closes the dialog, marks the flag (error → status), and with `add` adds the missing ones of both kinds, then `reload_presets`; `Add_Recommended` adds one or all of `kind` against `app.presets[kind]`, then `reload_presets` and status `.Recommended_Added` with the count (or `.Recommended_Add_Error` with `os.error_string(err)`). `Ask_Delete`, `Ask_Name` and the main-screen actions do nothing while `ask_recommended` (same guard style as `confirm_delete`).
- [ ] **Step 4:** `odin test .` — Expected: all pass.
- [ ] **Step 5: Commit** `git add app.odin app_test.odin && git commit -m "Install recommended presets on first start and add the actions"`

### Task 4: Strings

**Files:**
- Modify: `i18n.odin`

**Interfaces:**
- Produces Msgs (English / Spanish), exact copy:
  - `Recommended_Button` "Recommended..." / "Recomendados..."
  - `Recommended_Title` "Recommended presets" / "Presets recomendados"
  - `Recommended_Hint` "Presets tuned by Presetray. Adding one never replaces a preset you already have." / "Presets ajustados por Presetray. Añadir uno nunca reemplaza un preset que ya tengas."
  - `Recommended_Add` "Add" / "Añadir"; `Recommended_Added_Tag` "Added" / "Añadido"; `Recommended_Add_All` "Add all" / "Añadir todos"
  - `Recommended_Keys_Hint` "Up/Down: choose · Enter: add · Ctrl+Tab: Output/Input · Esc: back" / "Arriba/Abajo: elegir · Intro: añadir · Ctrl+Tab: Salida/Entrada · Esc: volver"
  - `Ask_Recommended_Title` "Add the recommended presets?" / "¿Añadir los presets recomendados?"
  - `Ask_Recommended_Body` "Presetray comes with presets for music, films, games and your microphone. They are added next to yours; none of yours is changed. You can also add them later from Recommended." / "Presetray trae presets para música, películas, juegos y tu micrófono. Se añaden junto a los tuyos; ninguno de los tuyos cambia. También puedes añadirlos más tarde desde Recomendados."
  - `Not_Now` "Not now" / "Ahora no"
  - `Recommended_Installed` "Added Presetray's recommended presets" / "Se añadieron los presets recomendados de Presetray"
  - `Recommended_Added` "Added %d presets" / "Se añadieron %d presets"
  - `Recommended_Add_Error` "Couldn't add the presets: %v" / "No se pudieron añadir los presets: %v"
  - `Recommended_Flag_Error` "Couldn't save your answer: %v" / "No se pudo guardar tu respuesta: %v"
  - About lines (EN / ES):
    - `About_Neutral` "No colour: only protection against distortion" / "Sin color: solo protección contra la distorsión"
    - `About_Bass_Boost` "Strong, deep bass" / "Graves fuertes y profundos"
    - `About_Electronic_Bass` "Sub-bass and sparkle for electronic music" / "Subgraves y brillo para música electrónica"
    - `About_Gentle_V` "Fuller bass and treble for rock and pop" / "Graves y agudos más llenos para rock y pop"
    - `About_Warm` "Warm and smooth, for jazz and acoustic music" / "Cálido y suave, para jazz y música acústica"
    - `About_Bright` "More clarity and detail" / "Más claridad y detalle"
    - `About_Low_Volume` "Keeps bass and treble at low volume" / "Mantiene graves y agudos a volumen bajo"
    - `About_Movie_Night` "Clear dialogue, tamer explosions" / "Diálogos claros, explosiones más suaves"
    - `About_Spoken_Word` "Podcasts and videos: clear, even voices" / "Podcasts y vídeos: voces claras y parejas"
    - `About_Gaming` "Footsteps and details stand out" / "Pasos y detalles se oyen mejor"
    - `About_Headphone_Crossfeed` "Music on headphones sounds less inside your head" / "La música con auriculares suena menos dentro de la cabeza"
    - `About_Laptop_Speakers` "Fuller sound from laptop speakers" / "Sonido más lleno en altavoces de portátil"
    - `About_Clear_Call` "Calls and meetings" / "Llamadas y reuniones"
    - `About_Podcast_Voice` "Recording your voice, softer \"s\" sounds" / "Grabar tu voz, eses más suaves"
    - `About_Stream_Chat` "Streaming and game voice chat" / "Streaming y chat de voz en juegos"
    - `About_Noisy_Room` "Strong noise removal for loud rooms" / "Quita mucho ruido en cuartos ruidosos"
  - `Help_Text` (both): add after the Autoload sentence: "Recommended: add Presetray's own presets; yours are never replaced." / "Recomendados: añade los presets de Presetray; los tuyos nunca se reemplazan."

- [ ] **Step 1:** Add the Msgs above (the About ones may already be there from Task 2) to the enum and both tables. Run `odin test .` — Expected: compiles, all pass.
- [ ] **Step 2: Commit** `git add i18n.odin && git commit -m "Add the recommended presets' strings"`

### Task 5: The screen, the dialog and the header button

**Files:**
- Create: `view_recommended.odin`
- Modify: `view.odin` (`Main_Focus`, `MAIN_TAB_ORDER`, key handling and draw `switch app.screen`, `draw_header`, the modal flag, the dialog draw call, `ui.screen` change reset)
- Modify: `ui.odin` only if `Ui` needs `recommended_scroll`, `recommended_focus` (it does: add them next to `autoload_scroll`/`rule_focus`)

**Interfaces:**
- Consumes: Task 3 actions and fields; Task 4 Msgs; `RECOMMENDED_LIST`; widgets `button`, `text`, `text_wrapped`, `dialog_box`, `dialog_buttons`, `draw_footer`, `fit`, `measure` as `view_autoload.odin` uses them.
- Produces: `recommended_keys :: proc(app: App, ui: ^Ui, out: ^Actions)`, `draw_recommended :: proc(app: App, ui: ^Ui, fonts: Fonts, out: ^Actions)`, `draw_ask_recommended_dialog :: proc(app: App, fonts: Fonts, out: ^Actions)`.

- [ ] **Step 1:** `view_recommended.odin`, modelled on `view_autoload.odin`: title, hint, Output/Input buttons (as `kind_switch`, but emitting `Switch_Recommended_Kind`), a scrolling list of `RECOMMENDED_LIST[app.recommended_kind]` rows — name (body font), about (small, `MUTED`), right side an `Add` button (emits `Add_Recommended{kind, name}`) or an `Added` tag (`ACCENT`) when the name is in `app.presets[kind]` (`equal_fold`); below the list `Add all` (disabled when `missing_recommended` is empty, emits `Add_Recommended{kind, ""}`); a Back button and the keys hint in the footer. Keys: Up/Down move `ui.recommended_focus`, Enter adds the focused one if missing, Ctrl+Tab switches kind, Esc → `Close_Recommended`.
- [ ] **Step 2:** `view.odin`: add `.Recommended` to `Main_Focus` and to `MAIN_TAB_ORDER` before `.Autoload`; in `draw_header`, a `Recommended...` button left of Autoload (same y and height, width `measure(label) + 32`, 12 px gap), emitting `Open_Recommended`; route `.Recommended` in both `switch app.screen`; `modal` includes `app.ask_recommended`; draw `draw_ask_recommended_dialog` last (title, wrapped body, `dialog_buttons(box, fonts, tr(.Recommended_Add_All), cancel_label = tr(.Not_Now), keyboard = true)`: cancel → `Answer_Recommended{false}`, ok → `{true}`).
- [ ] **Step 3:** `odin test .` and `odin build . -o:speed -out:presetray` — Expected: pass, builds.
- [ ] **Step 4: Check in the running app** (user's desktop):
  - with a copy of the flag removed (`mv ~/.config/presetray/recommended{,.bak}` if present): start → dialog shows; Not now → gone, flag file exists; restart → no dialog.
  - Recommended screen: rows show Added for the 16 already installed (never move the user's presets away to test).
  - First start on a clean machine, without touching the user's data: `XDG_DATA_HOME=$(mktemp -d) XDG_CONFIG_HOME=$(mktemp -d) ./presetray` → no dialog, status says the presets were added, both kinds list the 16; on the Recommended screen every row says Added and Add all is disabled.
  - resize to 560×400: header buttons don't overlap; Tab reaches Recommended; F1 shows the new sentence.
- [ ] **Step 5: Commit** `git add view_recommended.odin view.odin ui.odin && git commit -m "Add the Recommended presets screen and the one-time question"`

### Task 6: Docs

**Files:**
- Modify: `PRODUCT.md` ("Capabilities and Constraints": a "Built:" line for recommended presets), `README.md` (Features bullet), `docs/features/README.md` (row 09), `docs/features/09-recommended-presets.md` (the "no list in code" line: the curated list lives in `recommended.odin`, a test keeps it equal to `presets/`).

- [ ] **Step 1:** Write the lines; run `odin test .` once more. Expected: pass.
- [ ] **Step 2: Commit** `git add PRODUCT.md README.md docs/features && git commit -m "Document the recommended presets"`
