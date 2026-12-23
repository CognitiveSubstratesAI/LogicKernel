# WAM3 plan: the uncoded functions of src/pl-wam.c (swipl-devel 18168e629eab)

Method (2026-12-11, edit-only): every function definition of `git show 18168e629eab:src/pl-wam.c` (90 names; the file holds
no PRED_IMPL), minus the names carrying a `# PORT: pl-wam.c <name>` marker (also `<name> as <julia name>`) in src/, test/ or
tools/ on main (3a4072dfe) and on wip/wam1, wip/stacka, wip/gcplan1, wip/thra3, wip/trace2, wip/d387, wip/ar1-pin,
wip/surge-s10, wip/lane-thrk1, wip/threads-j1, wip/compplan1, wip/next1 (`git grep` per ref). 73 names carry a marker on at
least one ref; 17 are left. Each was read at the pin and its dependencies looked up on wip/wam1.

## Codable now (5): coded by WAM3 on wip/wam1
| name | pin lines | dependencies on wip/wam1 | caller upstream |
|---|---|---|---|
| `do_undo` | 1644-1649 | `Undo!` (src/pl-inline.jl, the body of `__do_undo`) | the `Undo()` macro outside pl-wam.c (pl-incl.h:2242) |
| `PL_query_arguments` | 3268-3277 | `QueryFromQid`, `argFrameP`, `QID_MAGIC` | foreign code (SWI-Prolog.h:466) |
| `findStartChoice` | 2028-2044 | `choice.base/frame/parent/type`, `P_FOREIGN` | pl-vmi.c:399, 5120, 5127, 7170 (the debugger arms) |
| `PL_open_signal_foreign_frame` | 372-404 | `hasLocalSpace`, `growLocalSpace`, `pushFliFrame!`, `Mark` | pl-setup.c:544 `dispatch_signal` |
| `dbg_except_unwind_ltop` | 2792-2819 | `argFrameP`, `SIZEOF_CHOICE`, `setLTop!`, `fli_context` | pl-vmi.c:5188 (b_throw's debug arm) |

## Waiting on another step (7)
| name | waits for |
|---|---|
| `raiseSignal` | `IS_VALID_SIGNAL` (pl-setup.c), which lives on wip/stacka, wip/trace2, wip/next1 and wip/d387 (with `pendingSignal` on wip/stacka); main and wip/wam1 get it when one of them lands. `raiseGcSignal!` (src/pl-gc.jl) holds its body inline today. |
| `dbgRedoFrame` | `REDO_PORT`, defined on wip/d387 (src/pl-trace.jl); the rest (`SYSTEM_MODE`, `isDebugFrame`, `HIDE_CHILDS`, `FR_INBOX`) is on wip/wam1. Code it after D387 lands. |
| `dbg_except_start_tracer` | `trace_if_space` (pl-trace.c:2179), whose `tracemode` lives on the trace lanes; and b_throw's debug arm, which prints the ball with `printMessage`. |
| `debug_yield` | the debug-yield fields: `LD->trace.yield.port`, `queryFrame.yield.wstate/term`, `YIELD_TERM_DEBUG` (wip/d387 src/pl-incl.jl:2198 lists `YIELD_TERM_DEBUG` with the debugger's work): a struct change. |
| `is_yieled_exception` | as `debug_yield` (reads `LD->trace.yield.port` and the query's yield wakeup state). |
| `put_vm_call` | the break hook: it decodes the VM instruction at a breakpoint into a goal, for pl-break.c and D_BREAK in the run loop (the breakpoint step). WAM1 coded its leaf helpers (protect_var, unify_gl, put_call_goal). |
| `callBreakHook` | as `put_vm_call` (calls `prolog:break_hook/7` from D_BREAK). |

## Reasoned excluded (5)
| name | reason |
|---|---|
| `loffset` | built under `O_DEBUG`/`SECURE_GC`/`O_MAINTENANCE` only (pl-wam.c:129); src/pl-trace.jl:272 records the DEBUG traces as outside the port. |
| `chp_chars` | as `loffset` (pl-wam.c:2615). |
| `DbgPrintInstruction` | `O_DEBUG` only (pl-wam.c:143); an empty macro in the release build (:180). |
| `__do_undo` | coded as the body of `Undo!` (src/pl-inline.jl, marker `pl-incl.h Undo`, whose DIVERGES names `__do_undo`). |
| `setContextModule__` | the body of the macro `setContextModule` (pl-wam.c:1760-1770), coded as `setContextModule!` (src/pl-wam.jl, whose comment cites `setContextModule__`). |

Remaining pool after WAM3: the 7 waiting names above.
