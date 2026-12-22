// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

package main

// Background threads that talk to EasyEffects, so the window never waits on it:
// the poller re-reads its state every POLL_INTERVAL, and each command that changes EasyEffects
// (load a preset, switch effects on or off) runs as a Job on its own thread.

import "core:strings"
import "core:sync"
import "core:thread"
import "core:time"

Engine_State :: struct {
	running:    bool,
	effects_on: bool, // false while EasyEffects' global bypass is on
	active:     [Kind]string, // heap allocated; the receiver takes ownership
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

// Blocks for ~500 ms while EasyEffects runs: call it off the UI thread, except once at startup.
read_engine_state :: proc() -> (state: Engine_State) {
	state.running = easyeffects_running()
	state.effects_on = true // unknown while stopped; shown as on
	if state.running do state.effects_on, _ = effects_enabled()
	for kind in Kind {
		name := ""
		if state.running do name, _ = active_preset(kind)
		state.active[kind] = strings.clone(name)
	}
	return
}

Job_Kind :: enum {
	Load, // load preset `name`
	Set_Effects, // switch every effect on or off (`effects_on`)
}

Job_Result :: enum {
	Done,
	Not_Running,
	Failed,
}

// One command on its own thread, so the window keeps drawing while EasyEffects works.
Job :: struct {
	kind:       Job_Kind,
	name:       string, // owned; Load only
	effects_on: bool, // Set_Effects only
	result:     Job_Result,
	state:      Engine_State, // read right after the command; the receiver takes ownership
	done:       bool, // written last; read with sync.atomic_load
}

// Starts the job on its own thread; poll job.done with sync.atomic_load, then job_destroy it.
job_start :: proc(job: Job) -> ^Job {
	j := new_clone(job)
	j.name = strings.clone(job.name)
	thread.create_and_start_with_data(j, proc(j: rawptr) { job_run((^Job)(j)) }, self_cleanup = true)
	return j
}

job_destroy :: proc(job: ^Job) {
	delete(job.name)
	free(job)
}

@(private = "file")
job_run :: proc(job: ^Job) {
	// Without a running instance any `easyeffects` command would start one, so check first.
	if !easyeffects_running() {
		job.result = .Not_Running
	} else {
		ok := load_preset(job.name) if job.kind == .Load else set_effects_enabled(job.effects_on)
		if !ok do job.result = .Failed
	}
	job.state = read_engine_state()
	// Exit codes aren't enough (`easyeffects -l` exits 0 even for a name it doesn't know),
	// so confirm the change took.
	if job.result == .Done {
		switch job.kind {
		case .Load:
			if job.state.active[.Output] != job.name && job.state.active[.Input] != job.name do job.result = .Failed
		case .Set_Effects:
			if job.state.effects_on != job.effects_on do job.result = .Failed
		}
	}
	free_all(context.temp_allocator)
	sync.atomic_store(&job.done, true)
}

engine_state_destroy :: proc(s: Engine_State) {
	for name in s.active do delete(name)
}
