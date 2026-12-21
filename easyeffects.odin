package main

import "core:os"
import "core:slice"
import "core:strings"
import "core:sync"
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

// Starts EasyEffects in the background with its window hidden. The caller owns the handle.
start_easyeffects :: proc() -> (os.Process, os.Error) {
	return os.process_start({command = {"easyeffects", "--service-mode", "--hide-window"}})
}

Engine_State :: struct {
	running: bool,
	active:  [Kind]string, // heap allocated; the receiver takes ownership
}

// Re-reads EasyEffects' state off the UI thread: `easyeffects -a` takes ~160 ms.
Poller :: struct {
	mutex:      sync.Mutex,
	generation: int, // bumped by the UI when it reads the state itself; older results are dropped
	result:     Engine_State,
	result_gen: int,
	fresh:      bool,
	wake:       sync.Sema, // posted to poll now instead of at the next interval
}

POLL_INTERVAL :: 2 * time.Second

// Runs for the app's lifetime; the thread ends with the process.
poller_run :: proc(p: ^Poller) {
	for {
		sync.lock(&p.mutex)
		gen := p.generation
		sync.unlock(&p.mutex)

		state := read_engine_state()
		free_all(context.temp_allocator)

		sync.lock(&p.mutex)
		if p.fresh do engine_state_destroy(p.result)
		p.result, p.result_gen, p.fresh = state, gen, true
		sync.unlock(&p.mutex)

		_ = sync.sema_wait_with_timeout(&p.wake, POLL_INTERVAL)
	}
}

// Drops any poll already in flight and asks for a new one now.
poller_refresh :: proc(p: ^Poller) {
	poller_bump(p)
	sync.sema_post(&p.wake)
}

// Returns the newest result if one arrived and is not older than the UI's own read.
poller_take :: proc(p: ^Poller) -> (state: Engine_State, ok: bool) {
	sync.lock(&p.mutex)
	defer sync.unlock(&p.mutex)
	if !p.fresh do return
	p.fresh = false
	if p.result_gen != p.generation {
		engine_state_destroy(p.result)
		return
	}
	return p.result, true
}

poller_bump :: proc(p: ^Poller) {
	sync.lock(&p.mutex)
	p.generation += 1
	sync.unlock(&p.mutex)
}

// Blocks for ~330 ms while EasyEffects runs: call it off the UI thread, except once at startup.
read_engine_state :: proc() -> (state: Engine_State) {
	state.running = easyeffects_running()
	for kind in Kind {
		name := ""
		if state.running do name, _ = active_preset(kind)
		state.active[kind] = strings.clone(name)
	}
	return
}

Load_Result :: enum {
	Loaded,
	Not_Running,
	Failed,
}

// One preset load on its own thread, so the window keeps drawing while EasyEffects works.
Activation :: struct {
	name:   string, // owned
	result: Load_Result,
	state:  Engine_State, // read right after the load; the receiver takes ownership
	done:   bool, // written last; read with sync.atomic_load
}

activation_run :: proc(job: ^Activation) {
	// Without a running instance `easyeffects -l` would start one, so check first.
	if !easyeffects_running() do job.result = .Not_Running
	else if !load_preset(job.name) do job.result = .Failed
	job.state = read_engine_state()
	// `easyeffects -l` exits 0 even for a name it doesn't know, so confirm the load took.
	if job.result == .Loaded && job.state.active[.Output] != job.name && job.state.active[.Input] != job.name {
		job.result = .Failed
	}
	free_all(context.temp_allocator)
	sync.atomic_store(&job.done, true)
}

engine_state_destroy :: proc(s: Engine_State) {
	for name in s.active do delete(name)
}
