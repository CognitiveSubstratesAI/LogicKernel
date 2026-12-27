# ORIGINAL: S13CTIME's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CTIME.py — library(time) (packages/clib/time.c: time.jl; the three pl_error ids of error.jl; the
# signal token of src/pl-setup.jl). Format: tools/mutate_drive.py's. NOT RUN when written (edit-only).
T = ["test/library/test_s13ctime_swipl.jl"]
TARGETS = T
C = "packages/clib/time.jl"
E = "packages/clib/error.jl"
O = "src/os/pl-os.jl"
I = "src/pl-init.jl"

MUTANTS = [
    dict(id="CT-I1 a later event is linked first", file=C, targets=T,
         old="        if ev.at < e.at                                 # new must be before e\n",
         new="        if ev.at > e.at\n"),
    dict(id="CT-I2 a linked event is linked again", file=C, targets=T,
         old="        e === ev && return CLIB_TIME_PERMISSION         # already scheduled\n",
         new="\n"),
    dict(id="CT-U1 unlinkEvent keeps the head", file=C, targets=T,
         old="    elseif sched.first === ev\n        sched.first = ev.next\n",
         new="    elseif sched.first === ev\n        sched.first = ev\n"),
    dict(id="CT-F1 freeEvent does not mark the event removed", file=C, targets=T,
         old="    ev.flags |= EV_REMOVED\n", new="\n"),
    dict(id="CT-N1 nextEvent answers a handled event", file=C, targets=T,
         old="        (ev.flags & (EV_DONE | EV_FIRED)) != 0 || return ev\n", new="        return ev\n"),
    dict(id="CT-A1 on_alarm does not mark the event done", file=C, targets=T,
         old="                    ev.flags |= EV_DONE\n                    m = gd.modules[ev.module_]\n",
         new="                    m = gd.modules[ev.module_]\n"),
    dict(id="CT-A2 remove(true) is not honoured", file=C, targets=T,
         old="                    (ev.flags & EV_REMOVE) != 0 && freeEvent(ld, sched, ev)\n", new="\n"),
    dict(id="CT-O1 install(false) installs", file=C, targets=T,
         old="        values[2] === false && (flags |= EV_NOINSTALL)\n", new="\n"),
    dict(id="CT-R1 a relative time is taken as absolute", file=C, targets=T,
         old="    ev.at = _time_now_us() + _time_us(t)\n", new="    ev.at = _time_us(t)\n"),
    dict(id="CT-S1 a removed event answers the permission error", file=C, targets=T,
         old="            return CLIB_TIME_EXISTENCE\n", new="            return CLIB_TIME_PERMISSION\n"),
    dict(id="CT-C1 current_alarms says scheduled for a done alarm", file=C, targets=T,
         old="if (ev.flags & EV_DONE) != 0\n", new="if (ev.flags & EV_REMOVE) != 0\n"),
    dict(id="CT-E1 the context of the argument error is lost", file=C, targets=T,
         old="t, \"alarm\"; pred=\"get_timer\", arity=1)", new="t, \"alarm\")"),
    dict(id="CT-E2 the permission error has no message", file=E, targets=T,
         old="        _err_atom(ld, mk_sym(T, Symbol(op))), _err_atom(ld, mk_sym(T, Symbol(objtype))),\n        object\n    )\n    return _clib_raise(ld, fid, except, formal, swi, \"\", 0, msg)\n",
         new="        _err_atom(ld, mk_sym(T, Symbol(op))), _err_atom(ld, mk_sym(T, Symbol(objtype))),\n        object\n    )\n    return _clib_raise(ld, fid, except, formal, swi, \"\", 0, \"\")\n"),
    dict(id="CT-P1 a signal does not end the sleep", file=O, targets=T,
         old="            ld.thread_alert_type = ALERT_LOCK_CV\n            PL_UNLOCK(gd, L_ALERT)\n",
         new="            ld.thread_alert_type = 0\n            PL_UNLOCK(gd, L_ALERT)\n"),
    dict(id="CT-P2 the rest of the time is not slept after a signal", file=O, targets=T,
         old="            PL_handle_signals(ld) < 0 && return false   # EINTR\n",
         new="            PL_handle_signals(ld) < 0 && return false\n            return true\n"),
    dict(id="CT-P3 the signals are not handled in the sleep", file=O, targets=T,
         old="            PL_handle_signals(ld) < 0 && return false   # EINTR\n",
         new="            nothing\n"),
    dict(id="CT-G1 on_alarm stops after one goal", file=C, targets=T,
         old="        PL_call_predicate(gd, ld, m, UInt32(PL_Q_PASS_EXCEPTION), call1, goal)\n",
         new="        PL_call_predicate(gd, ld, m, UInt32(PL_Q_PASS_EXCEPTION), call1, goal)\n        break\n"),
    dict(id="CT-H1 halt does not run cleanup", file=I, targets=T,
         old="    cleanup(gd, ld)                                 # packages/clib/time.c: its `PL_on_halt(cleanup, NULL)`\n",
         new="\n"),
]
