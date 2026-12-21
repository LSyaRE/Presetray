# 01 · Global effects switch

Screen: [Main](https://claude.ai/artifact/2Ep1P4EEiqfBx2G3F6qYri#artboard-Main), the "Effects on"
switch in the header.

## Goal

Turn every effect off and on again with one click, to compare the processed sound with the original
or to silence the effects quickly, without changing the active preset.

## What EasyEffects offers

- `easyeffects -b 3` prints the current state: `1` = bypass on (effects off), `2` = bypass off
  (effects on). Checked: prints `2` here.
- `easyeffects -b 1` / `-b 2` set it. `--bypass-toggle` flips it, but setting an explicit value is
  safer: a double click can't end up in the wrong state.

## What to build

| Layer | Change |
|---|---|
| `easyeffects.odin` | `bypass_state() -> (on: bool, ok: bool)` parsing `-b 3`; `set_bypass(on: bool) -> bool`. |
| `worker.odin` | Add `bypass: bool` to `Engine_State` and read it in `read_engine_state` (one more ~160 ms call, already off the UI thread). Setting it runs on a short-lived thread like `Activation`, or reuses that job with a `kind` field. |
| `app.odin` | `App.bypass`; action `Set_Effects{on: bool}`; guard: only while `running` and no job in progress. Optimistic update with rollback if the command fails, plus an error status. |
| `view.odin` | `draw_header`: a switch (new widget) left of the engine indicator, disabled while EasyEffects is stopped. |
| `ui.odin` | `toggle(r, on, enabled) -> bool` widget: 36×20 track, accent when on, `LINE` border when off. |
| `i18n.odin` | `Effects_On` ("Effects on" / "Efectos activos"), `Effects_Off`, `Bypass_Failed`. |

## Edge cases

- EasyEffects stopped: switch disabled, shows the last known state greyed out.
- Changed from EasyEffects itself or from the tray (08): the poller picks it up within 2 s.
- The active-preset line could say "(effects off)" so a silent result isn't mistaken for a broken preset.

## Tests

- `update(Set_Effects{...})` does nothing while `!running` or while a job runs.
- Parsing of `-b 3` output (`"1"`, `"2"`, garbage) as a pure function.

## Done when

The switch reflects EasyEffects' real state within 2 s, a click changes the sound immediately, and
the state survives a restart of effects_arch.

## Status

Built on 2026-12-21: `effects_enabled`/`set_effects_enabled`/`parse_bypass` in `easyeffects.odin`; the
load job became a generic `Job` (`Load` or `Set_Effects`) in `worker.odin`; `Set_Effects` action in
`app.odin`; `toggle` widget in `ui.odin`; the active-preset line adds "· effects off". Checked against
the real EasyEffects with a test driver: the switch shows the change at once, EasyEffects confirms it
in ~0.7 s, later polls don't flip it back, and a change made outside the app shows up in ~2.5 s
(poll interval plus the read). Checked in the app on 2026-12-21.
