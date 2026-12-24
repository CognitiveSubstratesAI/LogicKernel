# ORIGINAL: PLAT20's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PLAT20.py - the mutation battery of the Windows names of pl-main.c (src/pl-main-win.jl): consoleHandlerRoutine,
# claim_control_c, wmain and what they own (the state `console_ctrl_state`, the handler callable `console_ctrl_handler`, the two SDK
# constants).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. KILL names the testsets of test/core_lang/test_plat20.jl EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): the three functions and the callable are reached by no other file (src/pl-main-win.jl has no caller in the
# kernel: the Windows entry is not used on Linux), so test_plat20.jl is the one test that exercises the mutated code.
# NOT MUTATED: the loop conditions (this file has no loop); `PL_winitialise!`'s conversion (src/pl-init.jl, the neighbour's rows), the
# `if !ok` branch of wmain (a mutant that skips the halt of a refused command line goes on to run a toplevel on a database that did
# not start: no verdict is gained that a row could read), and the check `_main_ended(gd)` after the initialisation (the same).
T = ["test/core_lang/test_plat20.jl"]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
W = "src/pl-main-win.jl"


def m(i, old, new, equivalent=None):
    d = dict(id=i, file=W, targets=T, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


# the sites
CH_IF = "    if id == W32_CTRL_C_EVENT\n"
CH_RAISE = "        w.w32thread_raise(st.main_thread_id, W32_SIGINT)\n        return true\n    end\n\n    return false\n"
CC_TID = "    st.main_thread_id = UInt32(w.get_current_thread_id())\n"
CC_HANDLER = "    handler = console_ctrl_handler(w, st)\n"
CC_CALLS = (
    "    w.set_console_ctrl_handler_routine(handler, false)\n"
    "    w.set_console_ctrl_handler_routine(handler, true)\n    return nothing\n"
)
WM_O = "    o_ctrlc = !epilog                           # `#if O_CTRLC` is `!SWIPL_EPILOG`\n"
WM_C1 = "    if o_ctrlc\n        claim_control_c(w, st)                  # also handle ^C during startup\n"
WM_C2 = "    if o_ctrlc\n        claim_control_c(w, st)                  # ... and take it back from the CRT\n"
WM_FLAG = '    if epilog\n        PL_set_prolog_flag(gd, ld, "epilog", true)\n'
WM_INIT = "    ok = PL_winitialise!(gd, ld, wargv)         # `#define PL_initialise PL_winitialise`\n"
WM_HALT1 = "        PL_halt(gd, ld, 1) || return 1          # the halt went through where upstream's `exit` does not return\n"
WM_TOP = "    status = PL_toplevel(gd, ld) ? 0 : 1\n    _main_ended(gd) && return gd.halt_exited[1]\n    PL_halt(gd, ld, status)\n\n    return status\n"
WM_MALLOC = "    _PL_tc_malloc_base = force_malloc_dependency()  # upstream's file static of that name\n"

MUTANTS = [
    # ── the constants and the state ────────────────────────────────────────────────────────────────────────────────────
    m("PLAT20-ctrl-c-event-is-1 (KILL the SDK values; consoleHandlerRoutine: CTRL_C_EVENT)",
      "const W32_CTRL_C_EVENT = 0\n", "const W32_CTRL_C_EVENT = 1\n"),
    m("PLAT20-sigint-is-3 (KILL the SDK values; consoleHandlerRoutine: the signal raised)",
      "const W32_SIGINT = 2\n", "const W32_SIGINT = 3\n"),
    m("PLAT20-state-starts-at-1 (KILL the state: main_thread_id is 0 as a static)",
      "console_ctrl_state() = console_ctrl_state(UInt32(0))\n", "console_ctrl_state() = console_ctrl_state(UInt32(1))\n"),
    m("PLAT20-handler-uses-fresh-state (KILL claim_control_c: the registered handler is over this state; the wmain handler row)",
      "(h::console_ctrl_handler)(id::Integer)::Bool = consoleHandlerRoutine(h.w, h.st, id)\n",
      "(h::console_ctrl_handler)(id::Integer)::Bool = consoleHandlerRoutine(h.w, console_ctrl_state(), id)\n"),
    m("PLAT20-handler-answers-true (KILL claim_control_c: the handler of a non-CTRL_C event answers false)",
      "(h::console_ctrl_handler)(id::Integer)::Bool = consoleHandlerRoutine(h.w, h.st, id)\n",
      "(h::console_ctrl_handler)(id::Integer)::Bool = (consoleHandlerRoutine(h.w, h.st, id); true)\n"),
    # ── consoleHandlerRoutine (pl-main.c:89-98) ────────────────────────────────────────────────────────────────────────
    m("PLAT20-handler-event-inverted (KILL consoleHandlerRoutine: CTRL_C raises, others do not)",
      CH_IF, "    if id != W32_CTRL_C_EVENT\n"),
    m("PLAT20-handler-every-event (KILL consoleHandlerRoutine: only CTRL_C_EVENT is handled)",
      CH_IF, "    if true\n"),
    m("PLAT20-handler-no-event (KILL consoleHandlerRoutine: CTRL_C_EVENT is handled)",
      CH_IF, "    if false\n"),
    m("PLAT20-handler-event-1 (KILL consoleHandlerRoutine: CTRL_C_EVENT is 0, CTRL_BREAK_EVENT does not raise)",
      CH_IF, "    if id == 1\n"),
    m("PLAT20-handler-no-raise (KILL consoleHandlerRoutine: the raise on the recorded thread)",
      CH_RAISE, "        return true\n    end\n\n    return false\n"),
    m("PLAT20-handler-raise-other-signal (KILL consoleHandlerRoutine: SIGINT is the signal)",
      CH_RAISE, "        w.w32thread_raise(st.main_thread_id, W32_SIGINT + 1)\n        return true\n    end\n\n    return false\n"),
    m("PLAT20-handler-raise-thread-0 (KILL consoleHandlerRoutine: the recorded thread id is the target)",
      CH_RAISE, "        w.w32thread_raise(UInt32(0), W32_SIGINT)\n        return true\n    end\n\n    return false\n"),
    m("PLAT20-handler-raise-swapped (KILL consoleHandlerRoutine: the arguments are (thread, signal))",
      CH_RAISE, "        w.w32thread_raise(W32_SIGINT, st.main_thread_id)\n        return true\n    end\n\n    return false\n"),
    m("PLAT20-handler-ctrl-c-answers-false (KILL consoleHandlerRoutine: the handled event answers true)",
      CH_RAISE, "        w.w32thread_raise(st.main_thread_id, W32_SIGINT)\n        return false\n    end\n\n    return false\n"),
    m("PLAT20-handler-others-answer-true (KILL consoleHandlerRoutine: another event answers false)",
      CH_RAISE, "        w.w32thread_raise(st.main_thread_id, W32_SIGINT)\n        return true\n    end\n\n    return true\n"),
    # ── claim_control_c (pl-main.c:110-115) ────────────────────────────────────────────────────────────────────────────
    m("PLAT20-claim-no-thread-id (KILL claim_control_c: the thread id is recorded)",
      CC_TID, "    w.get_current_thread_id()\n"),
    m("PLAT20-claim-thread-id-0 (KILL claim_control_c: the recorded id is the calling thread's)",
      CC_TID, "    w.get_current_thread_id()\n    st.main_thread_id = UInt32(0)\n"),
    m("PLAT20-claim-thread-id-not-asked (KILL claim_control_c: GetCurrentThreadId is called)",
      CC_TID, "    st.main_thread_id = UInt32(1)\n"),
    m("PLAT20-claim-other-state (KILL claim_control_c: the handler is over the caller's state)",
      CC_HANDLER, "    handler = console_ctrl_handler(w, console_ctrl_state())\n"),
    m("PLAT20-claim-swap-remove-add (KILL claim_control_c: the handler is removed first, then added)",
      CC_CALLS,
      "    w.set_console_ctrl_handler_routine(handler, true)\n"
      "    w.set_console_ctrl_handler_routine(handler, false)\n    return nothing\n"),
    m("PLAT20-claim-no-remove (KILL claim_control_c: the remove call of 113)",
      CC_CALLS, "    w.set_console_ctrl_handler_routine(handler, true)\n    return nothing\n"),
    m("PLAT20-claim-no-add (KILL claim_control_c: the add call of 114)",
      CC_CALLS, "    w.set_console_ctrl_handler_routine(handler, false)\n    return nothing\n"),
    m("PLAT20-claim-remove-twice (KILL claim_control_c: the second call adds)",
      CC_CALLS,
      "    w.set_console_ctrl_handler_routine(handler, false)\n"
      "    w.set_console_ctrl_handler_routine(handler, false)\n    return nothing\n"),
    m("PLAT20-claim-add-twice (KILL claim_control_c: the first call removes)",
      CC_CALLS,
      "    w.set_console_ctrl_handler_routine(handler, true)\n"
      "    w.set_console_ctrl_handler_routine(handler, true)\n    return nothing\n"),
    m("PLAT20-claim-returns-state (KILL claim_control_c: void, `=== nothing`, and the ::Nothing return type)",
      CC_CALLS,
      "    w.set_console_ctrl_handler_routine(handler, false)\n"
      "    w.set_console_ctrl_handler_routine(handler, true)\n    return st\n"),
    m("PLAT20-claim-new-handler-per-call (KILL claim_control_c: one handler is removed and added)",
      CC_CALLS,
      "    w.set_console_ctrl_handler_routine(handler, false)\n"
      "    w.set_console_ctrl_handler_routine(console_ctrl_handler(w, console_ctrl_state()), true)\n    return nothing\n"),
    # ── wmain (pl-main.c:141-169) ──────────────────────────────────────────────────────────────────────────────────────
    m("PLAT20-wmain-claims-in-epilog (KILL wmain: an epilog build makes no claim)",
      WM_O, "    o_ctrlc = true\n"),
    m("PLAT20-wmain-claims-only-in-epilog (KILL wmain: a non-epilog build claims)",
      WM_O, "    o_ctrlc = epilog\n"),
    m("PLAT20-wmain-no-first-claim (KILL wmain: the claim before the initialisation, 149-151)",
      WM_C1, "    if false\n        claim_control_c(w, st)                  # also handle ^C during startup\n"),
    m("PLAT20-wmain-no-second-claim (KILL wmain: the claim after the initialisation, 161-163)",
      WM_C2, "    if false\n        claim_control_c(w, st)                  # ... and take it back from the CRT\n"),
    m("PLAT20-wmain-second-claim-only-in-epilog (KILL wmain: the second claim follows the first)",
      WM_C2, "    if !o_ctrlc\n        claim_control_c(w, st)                  # ... and take it back from the CRT\n"),
    m("PLAT20-wmain-no-epilog-flag (KILL wmain: the epilog flag, 155-157)",
      WM_FLAG, '    if false\n        PL_set_prolog_flag(gd, ld, "epilog", true)\n'),
    m("PLAT20-wmain-epilog-flag-inverted (KILL wmain: the flag is set in an epilog build only)",
      WM_FLAG, '    if !epilog\n        PL_set_prolog_flag(gd, ld, "epilog", true)\n'),
    m("PLAT20-wmain-epilog-flag-false (KILL wmain: the flag's value is true)",
      WM_FLAG, '    if epilog\n        PL_set_prolog_flag(gd, ld, "epilog", false)\n'),
    m("PLAT20-wmain-epilog-default-true (KILL wmain: the default build is no epilog build)",
      "wargv::AbstractVector{<:AbstractVector{<:Integer}}; epilog::Bool=false\n",
      "wargv::AbstractVector{<:AbstractVector{<:Integer}}; epilog::Bool= true\n"),
    m("PLAT20-wmain-init-truncates-wide-chars (KILL wmain: the wide argument is read as characters, 143-144)",
      WM_INIT,
      "    ok = PL_initialise!(gd, ld, String[String(map(c -> UInt8(c & 0xff), a)) for a in wargv])\n"),
    m("PLAT20-wmain-ended-after-init-answers-0 (KILL wmain: the status recorded by the halt inside the initialisation)",
      WM_INIT + "    _main_ended(gd) && return gd.halt_exited[1]\n",
      WM_INIT + "    _main_ended(gd) && return 0\n"),
    m("PLAT20-wmain-refused-line-halts-with-2 (KILL wmain: PL_halt(1) of 158-159)",
      WM_HALT1,
      "        PL_halt(gd, ld, 2) || return 1          # the halt went through where upstream's `exit` does not return\n"),
    m("PLAT20-wmain-refused-line-answers-0 (KILL wmain: the answer is 1)",
      WM_HALT1,
      "        PL_halt(gd, ld, 1) || return 0          # the halt went through where upstream's `exit` does not return\n"),
    m("PLAT20-wmain-toplevel-status-inverted (KILL wmain: PL_toplevel() ? 0 : 1, 165)",
      WM_TOP, WM_TOP.replace("PL_toplevel(gd, ld) ? 0 : 1", "PL_toplevel(gd, ld) ? 1 : 0")),
    m("PLAT20-wmain-ended-after-toplevel-answers-0 (KILL wmain: the status recorded by a halt inside the toplevel)",
      WM_TOP, WM_TOP.replace("return gd.halt_exited[1]", "return 0")),
    m("PLAT20-wmain-answers-0 (KILL wmain: the status is returned, 168)",
      WM_TOP, WM_TOP.replace("    return status\n", "    return 0\n")),
    m("PLAT20-wmain-halts-with-0 (KILL wmain: PL_halt(status), 166)",
      WM_TOP, WM_TOP.replace("PL_halt(gd, ld, status)", "PL_halt(gd, ld, 0)")),
    m("PLAT20-wmain-malloc-anchor-dropped (EQUIVALENT: the pointer is never read)",
      WM_MALLOC, "    _PL_tc_malloc_base = C_NULL                 # upstream's file static of that name\n",
      equivalent="src/pl-main-win.jl:wmain (the `_PL_tc_malloc_base` local): the C call (pl-main.c:153) exists for the link-time dependency on malloc "
                 "and its pointer is never read; no row can tell a leaked malloc(1) from none"),
]
