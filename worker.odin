package main

// Background threads that talk to EasyEffects, so the window never waits on it:
// the poller re-reads its state every POLL_INTERVAL, and each preset load runs on its own thread.

import "core:strings"
import "core:sync"
import "core:thread"
import "core:time"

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

// Starts the poller thread. It runs for the app's lifetime and ends with the process.
poller_start :: proc() -> ^Poller {
	p := new(Poller)
	thread.create_and_start_with_data(p, proc(p: rawptr) { poller_run((^Poller)(p)) })
	return p
}

@(private = "file")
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

// Starts loading `name` (copied); poll job.done with sync.atomic_load, then free the job.
activation_start :: proc(name: string) -> ^Activation {
	job := new(Activation)
	job.name = strings.clone(name)
	thread.create_and_start_with_data(job, proc(job: rawptr) { activation_run((^Activation)(job)) }, self_cleanup = true)
	return job
}

@(private = "file")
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
