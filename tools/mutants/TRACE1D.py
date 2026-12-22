# ORIGINAL: TRACE1D's mutant list: the tracer's interrupt handler (pl-trace.c restoreStandardStreams :1951, interruptHandler :1990-2110, PL_interrupt, prolog_interrupt,
# `LD->trace.find->searching = false` in tracemode :2199, target af9e2e7e; src/pl-trace.jl: restoreStandardStreams, _tty_or_nothing, interruptHandler, PL_interrupt,
# pl_prolog_interrupt0_va and the tracemode line; src/os/pl-os.jl: ResetStdin, ResetTty).
# Format: tools/mutate_drive.py's (as TRACE1C.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Verdicts: written by the battery, not yet run. Each `old` was counted in its source at wip/lb7-s13 (a text count with python3 -I, each 1);
# RE-FIT any that `tools/warm.sh fmt` rewraps. The comment above each row names the test row that kills it. TARGETS (audit D-0238): the TRACE1D test file,
# which has a row for each mutant; no other test file runs the interrupt handler or the two terminal resets (the VM callers of tracePort are TRACE1C's, not these).
# One row is declared EQUIVALENT (the signal number 3 of pl_prolog_interrupt0_va, with the code reason at its row).
# NOT mutated, because no row of the test file reaches the mutated code ("no row reaches it"), or because the mutant would read for ever from a spent stream:
#   * interruptHandler: the safe form of the key b (`pl_break`: it opens a toplevel); the key 0x04 member (`c == 4`); the functor names of the thread-exit term
#     (the exit-request rows read no message); the failure branches of the two `printMessage` calls and the one of the key t (`PL_clear_exception`: the collecting
#     fallback of a bare database succeeds); the level `:debug`; the third argument `false` of `getSingleChar`; `PL_BT_USER`; the name "INT" of the saved backtrace;
#     the `return nothing` after `pl_trace(ld)` (the key line after t is consumed without a trace of it in any row); the `restoreStandardStreams(ld)` call
#     (the flag epilog is off in every handler row).
#   * LOOPING mutants, left out on purpose: the EOF member of the exit branch dropped; the `continue` for the exit answer other than the unwind; `action_a` not set
#     after the unwind answer of `exitFromDebugger`; `if !action_a`: each reads the exhausted key stream for ever (the exit answer of a second thread is always the unwind).
#   * _tty_or_nothing: its `s !== nothing` test and the terminal case (no handler row has a terminal as user_input; the reset of such a stream is read by the
#     ResetStdin and ResetTty rows).
#   * ResetStdin: its `s !== nothing` test (the slot is always a stream in the rows); the position of `bufp` after the reset (the rows read bufp == limitp only).
TARGETS = ["test/core_lang/test_trace1d.jl"]
MUTANTS = [
    # kills: testset 'tracemode clears the search': !find.searching
    dict(id='TRACE1D-1 tracemode: the search is switched on, not off', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='find === nothing || (find.searching = false)', new='find === nothing || (find.searching = true)'),
    # kills: testset 'tracemode clears the search': !find.searching
    dict(id='TRACE1D-2 tracemode: the search is not touched', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='        find === nothing || (find.searching = false)        #   LD->trace.find->searching = false\n', new='        nothing\n'),
    # kills: testset 'tracemode clears the search': skiplevel == SKIP_VERY_DEEP
    dict(id='TRACE1D-3 tracemode: the skip level is 0 at a second call', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='ld.debugstatus_skiplevel = SKIP_VERY_DEEP\n        find = ld.trace_find', new='ld.debugstatus_skiplevel = UInt(0)\n        find = ld.trace_find'),
    # kills: testset 'tracemode clears the search': off and off again (find.searching)
    dict(id='TRACE1D-4 tracemode: the search is cleared when the tracer goes off', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='    if doit                                                 # make sure trace works inside skip', new='    if !doit                                                # make sure trace works inside skip'),
    # kills: testset 'tracemode clears the search': on from off (find.searching stays)
    dict(id='TRACE1D-5 tracemode: the search is cleared also when the mode differs', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='        ld.debugstatus_tracing = doit\n        return printMessage(', new='        ld.debugstatus_tracing = doit\n        ld.trace_find === nothing || (ld.trace_find.searching = false)\n        return printMessage('),
    # kills: testset 'restoreStandardStreams': the second-thread row and the main-thread row
    dict(id='TRACE1D-6 restoreStandardStreams: the main thread test is inverted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='if PL_thread_self(ld) == 1 && truePrologFlag(ld, PLFLAG_EPILOG)', new='if PL_thread_self(ld) != 1 && truePrologFlag(ld, PLFLAG_EPILOG)'),
    # kills: testset 'restoreStandardStreams': the first row (flag off, slots as they were)
    dict(id='TRACE1D-7 restoreStandardStreams: the flag test is inverted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='if PL_thread_self(ld) == 1 && truePrologFlag(ld, PLFLAG_EPILOG)', new='if PL_thread_self(ld) == 1 && !truePrologFlag(ld, PLFLAG_EPILOG)'),
    # kills: testset 'restoreStandardStreams': the second-thread row (flag on)
    dict(id='TRACE1D-8 restoreStandardStreams: the flag or the main thread is enough', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='if PL_thread_self(ld) == 1 && truePrologFlag(ld, PLFLAG_EPILOG)', new='if PL_thread_self(ld) == 1 || truePrologFlag(ld, PLFLAG_EPILOG)'),
    # kills: testset 'restoreStandardStreams': ERROR slot !== err0
    dict(id='TRACE1D-9 restoreStandardStreams: user_error is not made again', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='        restoreStandardStream(ld, SNO_USER_ERROR)\n        restoreStandardStream(ld, SNO_USER_OUTPUT)', new='        restoreStandardStream(ld, SNO_USER_OUTPUT)'),
    # kills: testset 'restoreStandardStreams': OUTPUT slot !== out0
    dict(id='TRACE1D-10 restoreStandardStreams: user_output is made again as user_error', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='        restoreStandardStream(ld, SNO_USER_ERROR)\n        restoreStandardStream(ld, SNO_USER_OUTPUT)', new='        restoreStandardStream(ld, SNO_USER_ERROR)\n        restoreStandardStream(ld, SNO_USER_ERROR)'),
    # kills: testset 'unsafe: the keys c, p, h': the key text is not read (the memory stream is emptied)
    dict(id='TRACE1D-11 _tty_or_nothing: the terminals are the ones left alone', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='(s !== nothing && (s.flags & SIO_ISATTY) != 0) ? s : nothing', new='(s !== nothing && (s.flags & SIO_ISATTY) != 0) ? nothing : s'),
    # kills: testset 'unsafe: the keys c, p, h': the key text is not read
    dict(id='TRACE1D-12 _tty_or_nothing: a stream that is not a terminal is passed', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='(s !== nothing && (s.flags & SIO_ISATTY) != 0) ? s : nothing', new='(s !== nothing && (s.flags & SIO_ISATTY) == 0) ? s : nothing'),
    # kills: testset 'unsafe: e, end of file and the key a': the thread-exit rows ("" written)
    dict(id='TRACE1D-13 interruptHandler: the exit request test is inverted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='if ld.thread_exit_requested != 0 ', new='if ld.thread_exit_requested == 0 '),
    # kills: testset 'unsafe: e, end of file and the key a': _tdint(ld, "c\n", false) == ""
    dict(id='TRACE1D-14 interruptHandler: an exit request does not return', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='            return nothing\n        end\n    end\n\n    restoreStandardStreams(ld)', new='            nothing\n        end\n    end\n\n    restoreStandardStreams(ld)'),
    # kills: testset 'unsafe: the keys c, p, h': the first row (user_error text)
    dict(id='TRACE1D-15 interruptHandler: the text goes to user_output', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='    out = Suser_error(ld)::IOSTREAM                     # Sdout', new='    out = Suser_output(ld)::IOSTREAM                    # Sdout'),
    # kills: testset 'unsafe: the keys c, p, h': the first row (the key is lost)
    dict(id='TRACE1D-16 interruptHandler: Sreset empties user_input whatever it is', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old="Sreset(\n        _tty_or_nothing(Suser_input(ld)),\n        _tty_or_nothing(Suser_output(ld)),\n        _tty_or_nothing(Suser_error(ld))\n    )", new="Sreset(Suser_input(ld),\n        _tty_or_nothing(Suser_output(ld)),\n        _tty_or_nothing(Suser_error(ld))\n    )"),
    # kills: testset 'unsafe: the keys c, p, h': the first row (_TD_WARN)
    dict(id='TRACE1D-17 interruptHandler: the first-time warning is not shown', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='    firsttime = true                                    # int first = true', new='    firsttime = false                                   # int first = true'),
    # kills: testset 'unsafe: the keys c, p, h': the p row (no second warning)
    dict(id='TRACE1D-18 interruptHandler: the warning comes before every prompt', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='                firsttime = false\n                PutString(', new='                firsttime = true\n                PutString('),
    # kills: testset 'safe': the c row (no text, 8 messages)
    dict(id='TRACE1D-19 interruptHandler: the safe test of the prompt is inverted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old="        if safe\n            if !printMessage(\n                ld,\n                :debug,\n                _message_term(ld, :interrupt, _err_atom(ld, mk_sym(T, Symbol(\"begin\"))))\n            )", new="        if !safe\n            if !printMessage(\n                ld,\n                :debug,\n                _message_term(ld, :interrupt, _err_atom(ld, mk_sym(T, Symbol(\"begin\"))))\n            )"),
    # kills: testset 'safe': occursin("begin", ...)
    dict(id='TRACE1D-20 interruptHandler: the begin message is another word', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='Symbol("begin")', new='Symbol("start")'),
    # kills: testset 'unsafe: the keys c, p, h': the first row (_TD_WARN)
    dict(id="TRACE1D-21 interruptHandler: the warning's first line", file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='WARNING: By typing Control-C twice, you have forced an asynchronous', new='WARNING: By typing Control-C once, you have forced an asynchronous'),
    # kills: testset 'unsafe: the keys c, p, h': the first row (_TD_WARN)
    dict(id="TRACE1D-22 interruptHandler: the warning's list of safe keys", file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='s(stack) and e(xit).', new='s(stack) and q(uit).'),
    # kills: testset 'unsafe: the keys c, p, h': the first row (_TD_PROMPT)
    dict(id='TRACE1D-23 interruptHandler: the prompt text', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='PutString("Action (h for help) ? ", out)', new='PutString("Action (h for help) ?", out)'),
    # kills: testset 'unsafe: the keys c, p, h': @test ld.prompt_next after the c row
    dict(id='TRACE1D-24 interruptHandler: the typed-ahead text is kept', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='        ResetTty(ld)                                    # clear pending input -- atoenne --', new='        nothing                                         # clear pending input -- atoenne --'),
    # kills: testset 'unsafe: e, end of file and the key a': the a row
    dict(id='TRACE1D-25 interruptHandler: the key a is the key A', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='        if c == Int(\'a\')\n            PutString("abort\\n", out)', new='        if c == Int(\'A\')\n            PutString("abort\\n", out)'),
    # kills: testset 'unsafe: e, end of file and the key a': the a row (== _TD_AKEY "\n")
    dict(id='TRACE1D-26 interruptHandler: the echo of a has no newline', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='PutString("abort\\n", out)', new='PutString("abort", out)'),
    # kills: testset 'unsafe: e, end of file and the key a': PL_exception != 0 after a
    dict(id='TRACE1D-27 interruptHandler: the key a does not unwind', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='            PutString("abort\\n", out)                       # the echo of the key a\n            action_a = true', new='            PutString("abort\\n", out)                       # the echo of the key a\n            action_a = false'),
    # kills: testset 'unsafe: b, t refuse; g and s': the b row (prompt after the refusal)
    dict(id='TRACE1D-28 interruptHandler: the key b ends the handler', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old="            continue                                    # goto again\n        elseif c == Int('c')", new="            return nothing                              # goto again\n        elseif c == Int('c')"),
    # kills: testset 'unsafe: b, t refuse; g and s': the b row
    dict(id='TRACE1D-29 interruptHandler: the refusal of b has another text', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='Cannot break from forced interrupt', new='Cannot break'),
    # kills: testset 'unsafe: the keys c, p, h' (continue) and 'safe' (the c row)
    dict(id='TRACE1D-30 interruptHandler: the safe test of c is inverted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old="        elseif c == Int('c')\n            if safe\n", new="        elseif c == Int('c')\n            if !safe\n"),
    # kills: testset 'safe': occursin("end", ...)
    dict(id='TRACE1D-31 interruptHandler: the end message is another word', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='Symbol("end")', new='Symbol("stop")'),
    # kills: testset 'unsafe: the keys c, p, h': the c row ("continue\n")
    dict(id='TRACE1D-32 interruptHandler: continue is not echoed', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='PutString("continue\\n", out)', new='PutString("", out)'),
    # kills: testset 'unsafe: the keys c, p, h': the c row (no second prompt)
    dict(id='TRACE1D-33 interruptHandler: continue reads the next key', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='PutString("continue\\n", out)\n            end\n            return nothing', new='PutString("continue\\n", out)\n            end\n            continue'),
    # kills: testset 'unsafe: e, end of file and the key a': the e row
    dict(id='TRACE1D-34 interruptHandler: the key e is the key E', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old="elseif c == 4 || c == EOF || c == Int('e')", new="elseif c == 4 || c == EOF || c == Int('E')"),
    # kills: testset 'unsafe: e, end of file and the key a': the e row (no "EOF: ")
    dict(id='TRACE1D-35 interruptHandler: the end-of-file text is written for e', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='c == Int(\'e\') || PutString("EOF: ", out)', new='c == Int(\'e\') && PutString("EOF: ", out)'),
    # kills: testset 'unsafe: e, end of file and the key a': the end-of-file row
    dict(id='TRACE1D-36 interruptHandler: the end-of-file text', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='PutString("EOF: ", out)', new='PutString("EOF:", out)'),
    # kills: testset 'unsafe: e, end of file and the key a': halt_exited & 0xffff == 4
    dict(id='TRACE1D-37 interruptHandler: exit status 5', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='exitFromDebugger(ld, "", 4) == PL_TRACE_ACTION_ABORT', new='exitFromDebugger(ld, "", 5) == PL_TRACE_ACTION_ABORT'),
    # kills: testset 'unsafe: e, end of file and the key a': the second-thread row (PL_exception != 0)
    dict(id='TRACE1D-38 interruptHandler: the exit of a second thread returns', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='exitFromDebugger(ld, "", 4) == PL_TRACE_ACTION_ABORT', new='exitFromDebugger(ld, "", 4) != PL_TRACE_ACTION_ABORT'),
    # kills: testset 'unsafe: b, t refuse; g and s': the g row (bt of depth 5)
    dict(id='TRACE1D-39 interruptHandler: the goals are 1 deep', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='PL_backtrace(ld, 5, PL_BT_USER)\n            continue', new='PL_backtrace(ld, 1, PL_BT_USER)\n            continue'),
    # kills: testset 'unsafe: b, t refuse; g and s': the g row (the prompt after the goals)
    dict(id='TRACE1D-40 interruptHandler: g ends the handler', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='PL_backtrace(ld, 5, PL_BT_USER)\n            continue', new='PL_backtrace(ld, 5, PL_BT_USER)\n            return nothing'),
    # kills: testset 'unsafe: b, t refuse; g and s': length(ld.messages) == n0 + 1
    dict(id='TRACE1D-41 interruptHandler: s prints no backtrace', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='            print_backtrace_named(ld, "INT")', new='            nothing'),
    # kills: testset 'unsafe: the keys c, p, h': the p row
    dict(id='TRACE1D-42 interruptHandler: the pid line', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='string("PID: ", Libc.getpid(), "\\n")', new='string("PID ", Libc.getpid(), "\\n")'),
    # kills: testset 'unsafe: the keys c, p, h': the h row
    dict(id='TRACE1D-43 interruptHandler: the help is not shown', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='            helpInterrupt(ld)\n            continue', new='            continue'),
    # kills: testset 'unsafe: the keys c, p, h': the h row
    dict(id='TRACE1D-44 interruptHandler: the key h is the key H', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old="elseif c == Int('h') || c == Int('?')", new="elseif c == Int('H') || c == Int('?')"),
    # kills: testset 'unsafe: the keys c, p, h': the ? row
    dict(id='TRACE1D-45 interruptHandler: the key ? is the key /', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old="elseif c == Int('h') || c == Int('?')", new="elseif c == Int('h') || c == Int('/')"),
    # kills: testset 'unsafe: b, t refuse' (t) and 'safe' (the t row)
    dict(id='TRACE1D-46 interruptHandler: the safe test of t is inverted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old="        elseif c == Int('t')\n            if safe\n", new="        elseif c == Int('t')\n            if !safe\n"),
    # kills: testset 'safe': occursin("trace", the second message)
    dict(id='TRACE1D-47 interruptHandler: the trace message is another word', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='mk_sym(T, :trace)', new='mk_sym(T, :tra)'),
    # kills: testset 'safe': ld.debugstatus_tracing after t
    dict(id='TRACE1D-48 interruptHandler: t does not start the tracer', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='                pl_trace(ld)\n                return nothing', new='                return nothing'),
    # kills: testset 'unsafe: b, t refuse; g and s': the t row
    dict(id='TRACE1D-49 interruptHandler: the refusal of t has another text', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='Cannot start tracer from forced interrupt', new='Cannot start tracer'),
    # kills: testset 'unsafe: the keys c, p, h': the x row
    dict(id='TRACE1D-50 interruptHandler: the unknown-option text', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='PutString("Unknown option (h for help)\\n", out)', new='PutString("Unknown option\\n", out)'),
    # kills: testset 'unsafe: e, end of file and the key a' and 'safe': PL_exception != 0 after a
    dict(id='TRACE1D-51 interruptHandler: the unwind is not raised', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='            abortProlog(ld)                             # (PL_rethrow()', new='            nothing                                     # (PL_rethrow()'),
    # kills: testset 'PL_interrupt and prolog_interrupt/0': txt == "" and 8 messages
    dict(id='TRACE1D-52 PL_interrupt: the handler runs unsafe', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='    interruptHandler(ld, sig, true)\n    return nothing', new='    interruptHandler(ld, sig, false)\n    return nothing'),
    # kills: testset 'PL_interrupt and prolog_interrupt/0': r[] == FTRUE
    dict(id='TRACE1D-53 pl_prolog_interrupt0_va: the answer is inverted', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='PL_exception(ld, 0) == 0 ? FTRUE : FFALSE', new='PL_exception(ld, 0) != 0 ? FTRUE : FFALSE'),
    # kills: testset 'PL_interrupt and prolog_interrupt/0': the a row (r[] == FFALSE)
    dict(id='TRACE1D-54 pl_prolog_interrupt0_va: the handler is not run', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='    PL_interrupt(ld, 2)\n    return PL_exception(ld, 0) == 0', new='    return PL_exception(ld, 0) == 0'),
    # kills: no row (EQUIVALENT)
    dict(id='TRACE1D-55 pl_prolog_interrupt0_va: the signal number is 3', file='src/pl-trace.jl', targets=['test/core_lang/test_trace1d.jl'], old='    PL_interrupt(ld, 2)\n    return PL_exception(ld, 0) == 0', new='    PL_interrupt(ld, 3)\n    return PL_exception(ld, 0) == 0',
         equivalent='src/pl-trace.jl:1375-1482 interruptHandler: the argument `sig` is never read in the body (only `safe`, `ld`, `gd` are), so the number passed to PL_interrupt cannot reach a result'),
    # kills: testset 'ResetStdin and ResetTty': the plain-stream row (bufp/limitp as they were)
    dict(id='TRACE1D-56 ResetStdin: a stream that is not a terminal is emptied', file='src/os/pl-os.jl', targets=['test/core_lang/test_trace1d.jl'], old='if s !== nothing && (s.flags & SIO_ISATTY) != 0\n        s.bufp = s.limitp = s.buffer', new='if s !== nothing && (s.flags & SIO_ISATTY) == 0\n        s.bufp = s.limitp = s.buffer'),
    # kills: testset 'ResetStdin and ResetTty': the terminal row (bufp == limitp)
    dict(id='TRACE1D-57 ResetStdin: the buffer start is moved, not the limit', file='src/os/pl-os.jl', targets=['test/core_lang/test_trace1d.jl'], old='s.bufp = s.limitp = s.buffer                    # Sinput->limitp', new='s.bufp = s.buffer                               # Sinput->limitp'),
    # kills: testset 'ResetStdin and ResetTty': @test !ld.prompt_next after ResetStdin
    dict(id='TRACE1D-58 ResetStdin: asks for the prompt as well', file='src/os/pl-os.jl', targets=['test/core_lang/test_trace1d.jl'], old='    end\n    return nothing\nend\n\n# PORT: pl-os.c ResetTty', new='    end\n    ld.prompt_next = true\n    return nothing\nend\n\n# PORT: pl-os.c ResetTty'),
    # kills: testset 'ResetStdin and ResetTty': the ResetTty pass of the terminal row
    dict(id='TRACE1D-59 ResetTty: the typed-ahead text is kept', file='src/os/pl-os.jl', targets=['test/core_lang/test_trace1d.jl'], old='    ResetStdin(ld)\n    ld.prompt_next = true', new='    ld.prompt_next = true'),
    # kills: testset 'ResetStdin and ResetTty': @test ld.prompt_next
    dict(id='TRACE1D-60 ResetTty: the prompt is not asked for', file='src/os/pl-os.jl', targets=['test/core_lang/test_trace1d.jl'], old='ld.prompt_next = true                               # LD->prompt.next = true', new='ld.prompt_next = false                              # LD->prompt.next = true'),
]
