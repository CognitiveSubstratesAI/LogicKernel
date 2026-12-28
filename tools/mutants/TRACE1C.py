# ORIGINAL: TRACE1C's mutant list: the tracer's action switch (pl-trace.c traceAction :724-885, process_trace_action :1514, traceInterception :1604,
# tracePort :482, target af9e2e7e; src/pl-trace.jl: traceAction, process_trace_action, traceInterception, tracePort and the helpers _cmd_at,
# _trace_strtol, _trace_feedback, _trace_warn, _trace_atom_is) and the field `debugstatus_retryFrame` (src/pl-global.jl, resetTracer).
# Format: tools/mutate_drive.py's (as TRACE1B.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Verdicts: written by the battery, not yet run. Each `old` was counted in its source at wip/lb7-s13 (a text count with python3 -I, each 1);
# RE-FIT any that `tools/warm.sh fmt` rewraps. The comment above each row names the test row that kills it. TARGETS (audit D-0238): the TRACE1C
# test file, which has a row for each mutant; the callers of these functions in the VM are TRACE1D's and no other test file runs this code.
# No row is declared EQUIVALENT.
# NOT mutated, because no row of the test file reaches the mutated code ("no row reaches it"):
#   * traceAction: the keys `b`, `e`, the EOF key (0x04), `L`, `S`; the answers of `d`, `w`, `p`, `+`, `-`; the blanks before and after a count;
#     a count that starts with a minus sign and `_trace_strtol`'s sign and saturation branches; a command with a NUL; the `/` branch's
#     clearing of FR_SKIPPED and its echo of the slash (a search with its text always has a count-like second byte, so the echo is a newline);
#     the keys space, newline and carriage return of the creep branch; the `r` branch's EXCEPTION_PORT, REDO_PORT and FAIL_PORT members of its port
#     set and its `interactive` test; the `s` branch's REDO_PORT; `PL_BT_USER` of `g` (a backtrace with the safe flag writes the same lines);
#     the `|| c == Int('h')` and `c == Int('?')` members (the unknown-option text and the help text are both non-empty: the row reads only that);
#     the non-interactive form of `_trace_warn` (the row set is interactive for every warning).
#   * process_trace_action: the end-the-goal atom branch (it ends the engine's goal; no row gives it), the `skip(Frame)` branch, a good frame in
#     `retry(Frame)` (the rows give `none` only), the warning texts, `if !ok`.
#   * traceInterception: the `!gd.bootsession` test and the query below it (the row's clause does not unify with the arguments, so the query fails and
#     the answer is -1 as in the boot session); `put_frame_port`, `PL_open_query`, the exception classes.
#   * tracePort: the EXCEPTION_PORT branch, the skip level equal to the level with REDO_PORT, CUT_PORT or UNIFY_PORT, the HIDE_CHILDS test, the SPY_ME
#     and the CUT_PORT or REDO_PORT members of the not-tracing test (the rows have SPY_ME clear), `saveWakeup`, the leashed branch's
#     `skiplevel = SKIP_VERY_DEEP` and `tracing = true` (the row sets both before the call), the tty branch (`getSingleChar`), the EOF branch, the
#     `continue` for AGAIN, the tails for the end-the-goal and halt answers, `clear_skip` at the end (no row reads FR_SKIPPED of a shown port).
TARGETS = ["test/core_lang/test_trace1c.jl"]
MUTANTS = [
    # kills: testset 'retryFrame', first @test (a new engine: 0)
    dict(id='TRACE1C-1 a new engine has retryFrame 1', file='src/pl-global.jl', targets=['test/core_lang/test_trace1c.jl'], old='        0,                                      # _debugstatus.retryFrame: no frame to retry', new='        1,                                      # _debugstatus.retryFrame: no frame to retry'),
    # kills: testset 'retryFrame', second @test (after resetTracer: 0)
    dict(id='TRACE1C-2 resetTracer leaves retryFrame as it was', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    ld.debugstatus_retryFrame = 0               # debugstatus.retryFrame   = 0\n', new='    nothing\n'),
    # kills: testset 'goals g': lines("g") == l5
    dict(id='TRACE1C-3 traceAction g: the default depth is 1', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='PL_backtrace(ld, def_arg ? 5 : Int(num_arg % Int32), PL_BT_USER)', new='PL_backtrace(ld, def_arg ? 1 : Int(num_arg % Int32), PL_BT_USER)'),
    # kills: testset 'goals g': lines("g") == l5
    dict(id='TRACE1C-4 traceAction g: the default depth is the count (0)', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='PL_backtrace(ld, def_arg ? 5 : Int(num_arg % Int32), PL_BT_USER)', new='PL_backtrace(ld, def_arg ? num_arg : Int(num_arg % Int32), PL_BT_USER)'),
    # kills: testset 'goals g': lines("1g") == 2
    dict(id='TRACE1C-5 traceAction g: the count is one too many', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='PL_backtrace(ld, def_arg ? 5 : Int(num_arg % Int32), PL_BT_USER)', new='PL_backtrace(ld, def_arg ? 5 : Int(num_arg % Int32) + 1, PL_BT_USER)'),
    # kills: testset 'goals g': first @test (AGAIN)
    dict(id='TRACE1C-6 traceAction g: answers CONTINUE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='PL_backtrace(ld, def_arg ? 5 : Int(num_arg % Int32), PL_BT_USER)\n        return PL_TRACE_ACTION_AGAIN\n', new='PL_backtrace(ld, def_arg ? 5 : Int(num_arg % Int32), PL_BT_USER)\n        return PL_TRACE_ACTION_CONTINUE\n'),
    # kills: testset 'print options': wr("d") == ("10", ..)
    dict(id='TRACE1C-7 traceAction d: the default depth is 9', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='setPrintOptions(ld, def_arg ? 10 : num_arg)', new='setPrintOptions(ld, def_arg ? 9 : num_arg)'),
    # kills: testset 'print options': wr("7d") == ("7", ..)
    dict(id='TRACE1C-8 traceAction d: the count is not used', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='setPrintOptions(ld, def_arg ? 10 : num_arg)', new='setPrintOptions(ld, def_arg ? 10 : 10)'),
    # kills: testset 'print options': wr("w")
    dict(id='TRACE1C-9 traceAction w: sets the print style', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='setPrintOptions(ld, :write)', new='setPrintOptions(ld, :print)'),
    # kills: testset 'print options': wr("p")
    dict(id='TRACE1C-10 traceAction p: sets the write style', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='setPrintOptions(ld, :print)', new='setPrintOptions(ld, :write)'),
    # kills: testset 'print options': the second C ("No show context\n", !showContext)
    dict(id='TRACE1C-11 traceAction C: always switches the context on', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='ld.debugstatus_showContext = !ld.debugstatus_showContext', new='ld.debugstatus_showContext = true'),
    # kills: testset 'print options': the first C ("Show context\n")
    dict(id='TRACE1C-12 traceAction C: the two messages are swapped', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='        if ld.debugstatus_showContext\n            _trace_feedback(out, interactive, multi, "Show context\\n")', new='        if !ld.debugstatus_showContext\n            _trace_feedback(out, interactive, multi, "Show context\\n")'),
    # kills: testset 'print options': l row (!tracing)
    dict(id='TRACE1C-13 traceAction l: tracing is not switched off', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="        tracemode(ld, false, nothing)\n        return PL_TRACE_ACTION_CONTINUE\n    elseif c == Int('n')", new="        return PL_TRACE_ACTION_CONTINUE\n    elseif c == Int('n')"),
    # kills: testset 'print options': n row (!debugging)
    dict(id='TRACE1C-14 traceAction n: debugging is not switched off', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="        debugmode(ld, false, nothing, UInt32(0))\n        return PL_TRACE_ACTION_CONTINUE\n    elseif c == Int('g')", new="        return PL_TRACE_ACTION_CONTINUE\n    elseif c == Int('g')"),
    # kills: testset 'print options': + row (SPY_ME set)
    dict(id='TRACE1C-15 traceAction +: clears the spy flag', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='def = ld.frames[frame].predicate::Definition{T}\n        set(def, SPY_ME)', new='def = ld.frames[frame].predicate::Definition{T}\n        clear(def, SPY_ME)                            # set(frame->predicate, SPY_ME)'),
    # kills: testset 'print options': - row (SPY_ME cleared)
    dict(id='TRACE1C-16 traceAction -: sets the spy flag', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='def = ld.frames[frame].predicate::Definition{T}\n        clear(def, SPY_ME)', new='def = ld.frames[frame].predicate::Definition{T}\n        set(def, SPY_ME)                             # clear(frame->predicate, SPY_ME)'),
    # kills: testset 'print options': m row ("Exception details\nNo exception\n")
    dict(id='TRACE1C-17 traceAction m: details are shown at every port but the exception port', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='        if (port & EXCEPTION_PORT) != 0\n            exceptionDetails(ld)', new='        if (port & EXCEPTION_PORT) == 0\n            exceptionDetails(ld)'),
    # kills: testset 'print options': A row (AGAIN)
    dict(id='TRACE1C-18 traceAction A: answers CONTINUE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='        alternatives(ld, bfr)\n        return PL_TRACE_ACTION_AGAIN', new='        alternatives(ld, bfr)\n        return PL_TRACE_ACTION_CONTINUE'),
    # kills: testset 'keys': the h and ? rows (!isempty(t))
    dict(id='TRACE1C-19 traceAction h: writes no help', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='        helpTrace(ld)\n        return PL_TRACE_ACTION_AGAIN', new='        return PL_TRACE_ACTION_AGAIN'),
    # kills: testset 'keys': the z row (the text)
    dict(id='TRACE1C-20 traceAction: the unknown-option text', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='_trace_warn(ld, out, interactive, "Unknown option (h for help)\\n")', new='_trace_warn(ld, out, interactive, "Unknown option\\n")'),
    # kills: testset 'keys': the z and D rows (AGAIN)
    dict(id='TRACE1C-21 traceAction: an unknown option answers CONTINUE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='"Unknown option (h for help)\\n")\n    return PL_TRACE_ACTION_AGAIN\nend', new='"Unknown option (h for help)\\n")\n    return PL_TRACE_ACTION_CONTINUE\nend'),
    # kills: testset 'keys': the loop row for the key a
    dict(id='TRACE1C-22 traceAction: the end-the-goal key is B', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="        if c == Int('a')\n", new="        if c == Int('B')\n"),
    # kills: testset 'keys': the f row
    dict(id='TRACE1C-23 traceAction f: answers IGNORE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='        _trace_feedback(out, interactive, multi, "fail\\n")\n        return PL_TRACE_ACTION_FAIL', new='        _trace_feedback(out, interactive, multi, "fail\\n")\n        return PL_TRACE_ACTION_IGNORE'),
    # kills: testset 'keys': the i rows at CALL and EXIT
    dict(id='TRACE1C-24 traceAction i: the port test is inverted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='(port & (CALL_PORT | REDO_PORT | FAIL_PORT)) != 0\n            _trace_feedback(out, interactive, multi, "ignore\\n")', new='(port & (CALL_PORT | REDO_PORT | FAIL_PORT)) == 0\n            _trace_feedback(out, interactive, multi, "ignore\\n")'),
    # kills: testset 'keys': i at CALL_PORT
    dict(id='TRACE1C-25 traceAction i: the call port is left out', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='(port & (CALL_PORT | REDO_PORT | FAIL_PORT)) != 0\n            _trace_feedback(out, interactive, multi, "ignore\\n")', new='(port & (REDO_PORT | FAIL_PORT)) != 0\n            _trace_feedback(out, interactive, multi, "ignore\\n")'),
    # kills: testset 'keys': i at REDO_PORT
    dict(id='TRACE1C-26 traceAction i: the redo port is left out', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='(port & (CALL_PORT | REDO_PORT | FAIL_PORT)) != 0\n            _trace_feedback(out, interactive, multi, "ignore\\n")', new='(port & (CALL_PORT | FAIL_PORT)) != 0\n            _trace_feedback(out, interactive, multi, "ignore\\n")'),
    # kills: testset 'keys': i at FAIL_PORT
    dict(id='TRACE1C-27 traceAction i: the fail port is left out', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='(port & (CALL_PORT | REDO_PORT | FAIL_PORT)) != 0\n            _trace_feedback(out, interactive, multi, "ignore\\n")', new='(port & (CALL_PORT | REDO_PORT)) != 0\n            _trace_feedback(out, interactive, multi, "ignore\\n")'),
    # kills: testset 'keys': i at EXIT_PORT (CONTINUE)
    dict(id='TRACE1C-28 traceAction i: a refused ignore answers AGAIN', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='"Can\'t ignore goal at this port\\n")\n        end\n        return PL_TRACE_ACTION_CONTINUE', new='"Can\'t ignore goal at this port\\n")\n        end\n        return PL_TRACE_ACTION_AGAIN'),
    # kills: testset 'skip, up, retry': "1r" at CALL_PORT
    dict(id='TRACE1C-29 traceAction r: a count does not allow a retry at any port', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='if !def_arg || (port & (REDO_PORT', new='if def_arg || (port & (REDO_PORT'),
    # kills: testset 'skip, up, retry': "r" at EXIT_PORT
    dict(id='TRACE1C-30 traceAction r: the exit port is left out', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='(port & (REDO_PORT | FAIL_PORT | EXIT_PORT | EXCEPTION_PORT)) != 0', new='(port & (REDO_PORT | FAIL_PORT | EXCEPTION_PORT)) != 0'),
    # kills: testset 'skip, up, retry': "r" at EXIT_PORT (frame fr2)
    dict(id='TRACE1C-31 traceAction r: the default level is 1', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='frameAtLevel(ld, frame, def_arg ? 0 : num_arg, interactive)', new='frameAtLevel(ld, frame, def_arg ? 1 : num_arg, interactive)'),
    # kills: testset 'skip, up, retry': "1r" (retryFrame == fr1)
    dict(id='TRACE1C-32 traceAction r: the count is not used', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='frameAtLevel(ld, frame, def_arg ? 0 : num_arg, interactive)', new='frameAtLevel(ld, frame, def_arg ? 0 : 0, interactive)'),
    # kills: testset 'skip, up, retry': "1r" ("at level 1")
    dict(id='TRACE1C-33 traceAction r: the retry text names no level of the frame found', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='" at level ", Int(levelFrame(f)), "\\n"', new='" at level ", Int(levelFrame(ld.frames[frame])), "\\n"'),
    # kills: testset 'skip, up, retry': the r texts
    dict(id='TRACE1C-34 traceAction r: the retry text has no first line', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="\"retry\\nretry \",\n                            _autoload_predicate_name(gd, f.predicate::Definition{T}),", new="\"retry \",\n                            _autoload_predicate_name(gd, f.predicate::Definition{T}),"),
    # kills: testset 'skip, up, retry': retryFrame == fr2
    dict(id='TRACE1C-35 traceAction r: the frame to retry is not recorded', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='                ld.debugstatus_retryFrame = fr          # debugstatus.retryFrame = consTermRef(fr)\n                return PL_TRACE_ACTION_RETRY\n            else', new='                return PL_TRACE_ACTION_RETRY\n            else'),
    # kills: testset 'skip, up, retry': "r" at EXIT_PORT
    dict(id='TRACE1C-36 traceAction r: a frame found is taken for none', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            if fr != 0\n                if interactive', new='            if fr == 0\n                if interactive'),
    # kills: testset 'skip, up, retry': "5r" (CONTINUE)
    dict(id='TRACE1C-37 traceAction r: no frame at the level answers AGAIN', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            else\n                return PL_TRACE_ACTION_CONTINUE\n            end\n        else\n            _trace_warn(ld, out, interactive, "Can\'t retry', new='            else\n                return PL_TRACE_ACTION_AGAIN\n            end\n        else\n            _trace_warn(ld, out, interactive, "Can\'t retry'),
    # kills: testset 'skip, up, retry': "r" at CALL_PORT (CONTINUE)
    dict(id='TRACE1C-38 traceAction r: a refused retry answers AGAIN', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='"Can\'t retry at this port\\n")\n        end\n        return PL_TRACE_ACTION_CONTINUE', new='"Can\'t retry at this port\\n")\n        end\n        return PL_TRACE_ACTION_AGAIN'),
    # kills: testset 'skip, up, retry': s at CALL_PORT and EXIT_PORT
    dict(id='TRACE1C-39 traceAction s: the skip is taken at the other ports', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='if (port & (CALL_PORT | REDO_PORT)) != 0\n            _trace_feedback(out, interactive, multi, "skip\\n")', new='if (port & (CALL_PORT | REDO_PORT)) == 0\n            _trace_feedback(out, interactive, multi, "skip\\n")'),
    # kills: testset 'skip, up, retry': s at CALL_PORT
    dict(id='TRACE1C-40 traceAction s: the call port is left out', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='if (port & (CALL_PORT | REDO_PORT)) != 0\n            _trace_feedback(out, interactive, multi, "skip\\n")', new='if (port & REDO_PORT) != 0\n            _trace_feedback(out, interactive, multi, "skip\\n")'),
    # kills: testset 'skip, up, retry': s at CALL_PORT (FR_SKIPPED)
    dict(id='TRACE1C-41 traceAction s: the frame is not marked skipped', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            ld.frames[frame].flags |= FR_SKIPPED        # set(frame, FR_SKIPPED)\n            ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame]))\n        else', new='            ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame]))\n        else'),
    # kills: testset 'skip, up, retry': s at CALL_PORT (skiplevel == 1)
    dict(id='TRACE1C-42 traceAction s: the skip level is one too deep', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame]))\n        else', new='            ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame])) + UInt(1)\n        else'),
    # kills: testset 'skip, up, retry': u at EXIT_PORT of fr2 (skiplevel == 1)
    dict(id="TRACE1C-43 traceAction u: the skip level is the frame's own", file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='\n        ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame])) - UInt(1)\n', new='\n        ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame])) - UInt(0)\n'),
    # kills: testset 'keys': c at CALL_PORT (FR_SKIPPED == 0)
    dict(id='TRACE1C-44 traceAction c: the skipped mark is not cleared', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='        if (port & EXIT_PORT) == 0\n            ld.frames[frame].flags &= ~FR_SKIPPED       # clear(frame, FR_SKIPPED)\n        end\n', new='        if (port & EXIT_PORT) == 0\n            nothing\n        end\n'),
    # kills: testset 'keys': c at EXIT_PORT keeps FR_SKIPPED
    dict(id='TRACE1C-45 traceAction c: the skipped mark is cleared at the exit port only', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='        if (port & EXIT_PORT) == 0\n            ld.frames[frame].flags &= ~FR_SKIPPED', new='        if (port & EXIT_PORT) != 0\n            ld.frames[frame].flags &= ~FR_SKIPPED'),
    # kills: testset 'keys': c
    dict(id='TRACE1C-46 traceAction: the key c is no creep', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="c == Int('\\r') || c == Int('c')", new="c == Int('\\r')"),
    # kills: testset 'keys': the empty command
    dict(id='TRACE1C-47 traceAction: an empty command is no creep', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="elseif c == 0 || c == Int(' ')", new="elseif c == Int(' ')"),
    # kills: testset 'keys': "2f" ("\n")
    dict(id='TRACE1C-48 FeedBack: a command with a count echoes its text', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='PutString(multi ? "\\n" : msg, out)', new='PutString(msg, out)'),
    # kills: testset 'keys': f with interactive = false ("")
    dict(id='TRACE1C-49 FeedBack: not interactive still echoes', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    if interactive\n        PutString(multi ? "\\n" : msg, out)', new='    if true\n        PutString(multi ? "\\n" : msg, out)'),
    # kills: testset 'keys': the z row (the text)
    dict(id='TRACE1C-50 Warn: the message is not written', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='        PutString(msg, out)\n    else\n        warning(', new='        nothing\n    else\n        warning('),
    # kills: testset 'keys': the f row ("fail\n")
    dict(id='TRACE1C-51 traceAction: a one-key command counts as several', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='multi = _cmd_at(bytes, 2) != 0', new='multi = _cmd_at(bytes, 2) == 0'),
    # kills: testset 'print options': "7d"
    dict(id='TRACE1C-52 traceAction: a digit starts no count', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="if isDigit(c0) || (c0 == Int('-') && c1 != 0 && isDigit(c1))", new="if (c0 == Int('-') && c1 != 0 && isDigit(c1))"),
    # kills: testset 'print options': "7d" (the 7, not 10)
    dict(id='TRACE1C-53 traceAction: a count leaves the argument as the default', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            def_arg = false\n', new='            def_arg = true\n'),
    # kills: testset 'print options': "7d"
    dict(id='TRACE1C-54 strtol: a digit is subtracted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='v = v * 10 + d', new='v = v * 10 - d'),
    # kills: testset 'print options': "7d"
    dict(id='TRACE1C-55 strtol: a value reads one more than its digit', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="d = Int(bytes[s] - UInt8('0'))", new="d = Int(bytes[s] - UInt8('0')) + 1"),
    # kills: testset 'print options': "7d"
    dict(id='TRACE1C-56 strtol: the first digit saturates', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='if v > (typemax(Int) - d) ÷ 10', new='if v < (typemax(Int) - d) ÷ 10'),
    # kills: testset 'print options': "7d"
    dict(id='TRACE1C-57 strtol: the value is negated', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='return (neg ? -v : v, s)', new='return (neg ? v : -v, s)'),
    # kills: testset 'the search': the second '.' ("repeat search\n")
    dict(id='TRACE1C-58 traceAction .: a search that was made is no previous search', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='find !== nothing && find.type != TRACE_FIND_NONE', new='find !== nothing && find.type == TRACE_FIND_NONE'),
    # kills: testset 'the search': trace_find.searching after '.'
    dict(id='TRACE1C-59 traceAction .: the search is not restarted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            find.searching = true\n            ld.frames[frame].flags &= ~FR_SKIPPED       # clear(frame, FR_SKIPPED)\n', new='            ld.frames[frame].flags &= ~FR_SKIPPED       # clear(frame, FR_SKIPPED)\n'),
    # kills: testset 'the search': FR_SKIPPED == 0 after '.'
    dict(id='TRACE1C-60 traceAction .: the skipped mark stays', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            find.searching = true\n            ld.frames[frame].flags &= ~FR_SKIPPED       # clear(frame, FR_SKIPPED)\n', new='            find.searching = true\n'),
    # kills: testset 'the search': the first '.' (AGAIN)
    dict(id='TRACE1C-61 traceAction .: an empty search answers CONTINUE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='"No previous search\\n")\n        end\n        return PL_TRACE_ACTION_AGAIN', new='"No previous search\\n")\n        end\n        return PL_TRACE_ACTION_CONTINUE'),
    # kills: testset 'the search': "/c _" (CONTINUE) and "/x" (AGAIN)
    dict(id='TRACE1C-62 traceAction /: the search that was set is taken for a failure', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='if setupFind(ld, String(bytes[(s + 1):end]))', new='if !setupFind(ld, String(bytes[(s + 1):end]))'),
    # kills: testset 'the search': "/c _" (a search with port CALL_PORT)
    dict(id='TRACE1C-63 traceAction /: the search text starts at the slash', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='String(bytes[(s + 1):end])', new='String(bytes[s:end])'),
    # kills: testset 'the search': "/x" (AGAIN)
    dict(id='TRACE1C-64 traceAction /: a search that cannot start answers CONTINUE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="        end\n        return PL_TRACE_ACTION_AGAIN\n    elseif c == Int('.')", new="        end\n        return PL_TRACE_ACTION_CONTINUE\n    elseif c == Int('.')"),
    # kills: testset 'the search': "/c _" (CONTINUE)
    dict(id='TRACE1C-65 traceAction /: a search that starts answers AGAIN', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old="            return PL_TRACE_ACTION_CONTINUE\n        end\n        return PL_TRACE_ACTION_AGAIN\n    elseif c == Int('.')", new="            return PL_TRACE_ACTION_AGAIN\n        end\n        return PL_TRACE_ACTION_AGAIN\n    elseif c == Int('.')"),
    # kills: testset 'process_trace_action': pta(:creep) && tracing
    dict(id='TRACE1C-66 process_trace_action creep: tracing is not switched on', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            ld.debugstatus_tracing = true\n            return PL_TRACE_ACTION_CONTINUE\n        elseif _trace_atom_is(ld, a, :nodebug)', new='            return PL_TRACE_ACTION_CONTINUE\n        elseif _trace_atom_is(ld, a, :nodebug)'),
    # kills: testset 'process_trace_action': pta(:continue)
    dict(id='TRACE1C-67 process_trace_action: continue is unknown', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='if _trace_atom_is(ld, a, :continue) || _trace_atom_is(ld, a, :creep)', new='if _trace_atom_is(ld, a, :creep)'),
    # kills: testset 'process_trace_action': pta(:creep)
    dict(id='TRACE1C-68 process_trace_action: creep is unknown', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='if _trace_atom_is(ld, a, :continue) || _trace_atom_is(ld, a, :creep)', new='if _trace_atom_is(ld, a, :continue)'),
    # kills: testset 'process_trace_action': pta(:nodebug) (true)
    dict(id='TRACE1C-69 process_trace_action nodebug: the flag is not set', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            nodebugp[] = true\n            return PL_TRACE_ACTION_CONTINUE\n        elseif _trace_atom_is(ld, a, :leap)', new='            return PL_TRACE_ACTION_CONTINUE\n        elseif _trace_atom_is(ld, a, :leap)'),
    # kills: testset 'process_trace_action': pta(:leap) && !tracing
    dict(id='TRACE1C-70 process_trace_action leap: tracing is not switched off', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            tracemode(ld, false, nothing)\n            return PL_TRACE_ACTION_CONTINUE\n        elseif _trace_atom_is(ld, a, :fail)', new='            return PL_TRACE_ACTION_CONTINUE\n        elseif _trace_atom_is(ld, a, :fail)'),
    # kills: testset 'process_trace_action': pta(:fail)
    dict(id='TRACE1C-71 process_trace_action fail: answers IGNORE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='elseif _trace_atom_is(ld, a, :fail)\n            return PL_TRACE_ACTION_FAIL', new='elseif _trace_atom_is(ld, a, :fail)\n            return PL_TRACE_ACTION_IGNORE'),
    # kills: testset 'process_trace_action': pta(:ignore)
    dict(id='TRACE1C-72 process_trace_action ignore: answers FAIL', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='elseif _trace_atom_is(ld, a, :ignore)\n            return PL_TRACE_ACTION_IGNORE', new='elseif _trace_atom_is(ld, a, :ignore)\n            return PL_TRACE_ACTION_FAIL'),
    # kills: testset 'process_trace_action': pta(:halt)
    dict(id='TRACE1C-73 process_trace_action halt: answers FAIL', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='elseif _trace_atom_is(ld, a, :halt)\n            return PL_TRACE_ACTION_HALT', new='elseif _trace_atom_is(ld, a, :halt)\n            return PL_TRACE_ACTION_FAIL'),
    # kills: testset 'process_trace_action': pta(:skip) at CALL_PORT and at EXIT_PORT
    dict(id='TRACE1C-74 process_trace_action skip: taken at the other ports', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            if (port & (CALL_PORT | REDO_PORT)) != 0\n                ld.debugstatus_skiplevel', new='            if (port & (CALL_PORT | REDO_PORT)) == 0\n                ld.debugstatus_skiplevel'),
    # kills: testset 'process_trace_action': pta(:skip) (skiplevel == 2)
    dict(id='TRACE1C-75 process_trace_action skip: the skip level is not set', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='                ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame]))\n                ld.frames[frame].flags |= FR_SKIPPED', new='                ld.frames[frame].flags |= FR_SKIPPED'),
    # kills: testset 'process_trace_action': pta(:skip) (FR_SKIPPED)
    dict(id='TRACE1C-76 process_trace_action skip: the frame is not marked skipped', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='                ld.frames[frame].flags |= FR_SKIPPED            # set(frame, FR_SKIPPED)\n', new='                nothing\n'),
    # kills: testset 'process_trace_action': pta(:up) (skiplevel == 1)
    dict(id="TRACE1C-77 process_trace_action up: the skip level is the frame's own", file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame])) - UInt(1)\n            parent', new='            ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame])) - UInt(0)\n            parent'),
    # kills: testset 'process_trace_action': pta(:up) (the parent's FR_SKIPPED)
    dict(id='TRACE1C-78 process_trace_action up: the parent is not marked skipped', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='                ld.frames[parent].flags |= FR_SKIPPED           # set(frame->parent, FR_SKIPPED)\n', new='                nothing\n'),
    # kills: testset 'process_trace_action': pta(:up) (the parent's FR_SKIPPED)
    dict(id='TRACE1C-79 process_trace_action up: a parent is taken for none', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            parent = ld.frames[frame].parent\n            if parent != 0\n', new='            parent = ld.frames[frame].parent\n            if parent == 0\n'),
    # kills: testset 'process_trace_action': pta(:retry) (retryFrame == fr2)
    dict(id='TRACE1C-80 process_trace_action retry: the frame is not recorded', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            ld.debugstatus_retryFrame = frame                   # debugstatus.retryFrame = consTermRef(frame)\n', new='            nothing\n'),
    # kills: testset 'process_trace_action': pta(:retry) (RETRY)
    dict(id='TRACE1C-81 process_trace_action retry: answers CONTINUE', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='return PL_TRACE_ACTION_RETRY\n        elseif _trace_atom_is(ld, a, :ignore)', new='return PL_TRACE_ACTION_CONTINUE\n        elseif _trace_atom_is(ld, a, :ignore)'),
    # kills: testset 'process_trace_action': pta(:bogus) (CONTINUE)
    dict(id='S13JT2-TR1 process_trace_action: skip(Frame) is unknown', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='_trace_atom_is(ld, name, :skip)', new='false'),
    dict(id='TRACE1C-82 process_trace_action: an unknown atom answers FAIL', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='_message_text(a)))\n            return PL_TRACE_ACTION_CONTINUE', new='_message_text(a)))\n            return PL_TRACE_ACTION_FAIL'),
    # kills: testset 'process_trace_action': retry(none)
    dict(id='TRACE1C-83 process_trace_action: a term of arity 2 is an action', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='na[2] == 1', new='na[2] == 2'),
    # kills: testset 'process_trace_action': retry(none) (retryFrame == fr1)
    dict(id='TRACE1C-84 process_trace_action: the frame none is a good frame', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='ok = ok && fr1 != 0', new='ok = ok'),
    # kills: testset 'process_trace_action': retry(none) (retryFrame == fr1)
    dict(id='TRACE1C-85 process_trace_action: a bad frame is frame 0', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            fr = frame\n        end\n\n        if _trace_atom_is(ld, name, :retry)', new='            fr = 0\n        end\n\n        if _trace_atom_is(ld, name, :retry)'),
    # kills: testset 'process_trace_action': retry(none) (RETRY)
    dict(id='TRACE1C-86 process_trace_action: retry(Frame) is read as skip(Frame)', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='        if _trace_atom_is(ld, name, :retry)\n            ld.debugstatus_retryFrame = fr', new='        if _trace_atom_is(ld, name, :skip)\n            ld.debugstatus_retryFrame = fr'),
    # kills: testset 'process_trace_action': retry(none) (retryFrame == fr1)
    dict(id='TRACE1C-87 process_trace_action: retry(Frame) does not record the frame', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            ld.debugstatus_retryFrame = fr                      # debugstatus.retryFrame = consTermRef(fr)\n', new='            nothing\n'),
    # kills: testset 'traceInterception': the first @test (-1)
    dict(id='TRACE1C-88 traceInterception: no predicate answers 0', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='_impl_any_defined(getProcDefinition(gd, ld, proc)) || return -1', new='_impl_any_defined(getProcDefinition(gd, ld, proc)) || return 0'),
    # kills: testset 'traceInterception': the second @test (defined, boot session: -1)
    dict(id='TRACE1C-89 traceInterception: the built-in tracer answers 0', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    rval = -1                                           # Use built-in C debugger', new='    rval = 0                                            # Use built-in C debugger'),
    # kills: testset 'tracePort': the goal line (suspendTrace == 0)
    dict(id='TRACE1C-90 tracePort: a suspended tracer is not suspended', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    if ld.debugstatus_suspendTrace != 0\n', new='    if ld.debugstatus_suspendTrace == 0\n'),
    # kills: testset 'tracePort': the goal line
    dict(id='TRACE1C-91 tracePort: every frame is no debug frame', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    if !isDebugFrame(ld, frame, port) && !SYSTEM_MODE(ld)\n', new='    if true\n'),
    # kills: testset 'tracePort': the first row (not tracing: "")
    dict(id='TRACE1C-92 tracePort: a tracer that is not tracing traces', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    if !ld.debugstatus_tracing &&\n', new='    if ld.debugstatus_tracing &&\n'),
    # kills: testset 'tracePort': the first row (no spy point: "")
    dict(id='TRACE1C-93 tracePort: a goal with no spy point is a spy point', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='((def.flags & SPY_ME) == 0 ||', new='((def.flags & SPY_ME) != 0 ||'),
    # kills: testset 'tracePort': the skiplevel 0 row ("")
    dict(id='TRACE1C-94 tracePort: a level below the skip level is shown', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    if ld.debugstatus_skiplevel < level\n', new='    if ld.debugstatus_skiplevel > level\n'),
    # kills: testset 'tracePort': the goal line
    dict(id='TRACE1C-95 tracePort: a predicate that is not traced is traced', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    if (def.flags & TRACE_ME) == 0\n', new='    if (def.flags & TRACE_ME) != 0\n'),
    # kills: testset 'tracePort': the visible == EXIT_PORT row ("")
    dict(id='TRACE1C-96 tracePort: a port that is not visible is shown', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    if (ld.debugstatus_visible & port) == 0\n', new='    if (ld.debugstatus_visible & port) != 0\n'),
    # kills: testset 'tracePort': the goal line (no search)
    dict(id='TRACE1C-97 tracePort: a search that goes on does not stop the tracer', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    if keep_searching(ld, port, frame)\n', new='    if !keep_searching(ld, port, frame)\n'),
    # kills: testset 'tracePort': the goal line
    dict(id='TRACE1C-98 tracePort: the built-in tracer is not run for -1', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='    if action < 0\n', new='    if action > 0\n'),
    # kills: testset 'tracePort': the goal line row (CONTINUE)
    dict(id='TRACE1C-99 tracePort: the built-in tracer starts with FAIL', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            action = PL_TRACE_ACTION_CONTINUE\n            writeFrameGoal(', new='            action = PL_TRACE_ACTION_FAIL\n            writeFrameGoal('),
    # kills: testset 'tracePort': the goal line row ("(1) thra9p")
    dict(id='TRACE1C-100 tracePort: the goal is not written', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            writeFrameGoal(ld, out, frame, bfr, PC, port | WFG_TRACING)\n', new='            nothing\n'),
    # kills: testset 'tracePort': the leashed rows (FAIL, IGNORE)
    dict(id='TRACE1C-101 tracePort: no port is leashed', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            if (ld.debugstatus_leashing & port) != 0\n', new='            if false\n'),
    # kills: testset 'tracePort': the leashed rows (occursin(" ? "))
    dict(id='TRACE1C-102 tracePort: the prompt text', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='PutString(" ? ", out)', new='PutString(" > ", out)'),
    # kills: testset 'tracePort': the leashed rows (FAIL, IGNORE)
    dict(id='TRACE1C-103 tracePort: the command read is always c', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='traceAction(ld, String(copy(buf)), port, frame, bfr, tty)', new='traceAction(ld, "c", port, frame, bfr, tty)'),
    # kills: testset 'tracePort': the goal line row (endswith "\n")
    dict(id='TRACE1C-104 tracePort: an unleashed port writes no newline', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1c.jl'], old='            else\n                PutString("\\n", out)\n            end\n            break', new='            else\n                nothing\n            end\n            break'),
]
