# ORIGINAL: PAIR's mutant list — no swipl-devel counterpart.
# tools/mutants/PAIR.py — the mutation battery of PORT-E2: stream_pair/3 (pl_stream_pair3_va), the pair branches of get_stream_handle and
# pl_close and the SH_NOPAIR sites (src/os/pl-file.jl, src/pl-write.jl). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as MUTEX.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, optional `equivalent`.
# NOT RUN YET: written edit-only on wip/port-e1, nothing compiled; every `old` was counted once in its file (python3 -I text count, no Julia).
# Each id names the rows that aim at it (rows tN of test/files/test_stream_pair_swipl.pl). Verdicts: written by the battery, not yet run.
# TARGETS (audit D-0238): every test file that calls pl_close or get_stream_handle, by name (greps of the test tree, directory by directory:
# test/core_lang/test_s2a_swipl.jl, test/core_text/test_io.jl, test/core_text/test_read_positions_swipl.jl, test/files/test_open_close_swipl.jl,
# test/files/test_qlf_swipl.jl) and the new test/files/test_stream_pair_swipl.jl; '$put_token'/2 also runs in test/core_lang/test_q10_swipl.jl;
# the registration mutant lists the dispatch-table walker test/foreign/test_builtins_swipl.jl too.
TM = [
    "test/files/test_stream_pair_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_qlf_swipl.jl",
    "test/core_text/test_io.jl",
    "test/core_text/test_read_positions_swipl.jl",
    "test/core_lang/test_s2a_swipl.jl",
]
TW = TM + ["test/core_lang/test_q10_swipl.jl"]
TX = TM + ["test/foreign/test_builtins_swipl.jl"]
TARGETS = TM + ["test/core_lang/test_q10_swipl.jl", "test/foreign/test_builtins_swipl.jl"]
PF = "src/os/pl-file.jl"
PW = "src/pl-write.jl"
MUTANTS = [
    dict(id='PAIR-1 SH_NOPAIR has another value: the flag test (aimed by the registration testset)', file=PF, targets=TM,
         old='const SH_NOPAIR = Int(0x20)',
         new='const SH_NOPAIR = Int(0x40)'),
    dict(id='PAIR-2 a pair asked for SH_OUTPUT gives its read side (aimed by t2, t26, t27, t29, t39, t46, t54)', file=PF, targets=TM,
         old='                    sid = ref.write\n                elseif (flags & SH_INPUT) != 0',
         new='                    sid = ref.read\n                elseif (flags & SH_INPUT) != 0'),
    dict(id='PAIR-3 a pair asked for SH_INPUT gives its write side (aimed by t26, t28, t40, t54)', file=PF, targets=TM,
         old='                    sid = ref.read\n                elseif (flags & SH_NOPAIR) != 0',
         new='                    sid = ref.write\n                elseif (flags & SH_NOPAIR) != 0'),
    dict(id='PAIR-4 SH_NOPAIR is not looked at: a pair is taken for the dubious case (aimed by t50, t51, t53, t61)', file=PF, targets=TM,
         old='                elseif (flags & SH_NOPAIR) != 0\n',
         new='                elseif false\n'),
    dict(id='PAIR-5 the flag error_ambiguous_stream_pair is read inverted (aimed by t47-t51, t53, t61)', file=PF, targets=TM,
         old='                    if truePrologFlag(ld, PLFLAG_ERROR_AMBIGUOUS_STREAM_PAIR)',
         new='                    if !truePrologFlag(ld, PLFLAG_ERROR_AMBIGUOUS_STREAM_PAIR)'),
    dict(id='PAIR-6 a warned-about pair uses its write side (aimed by t59, t60)', file=PF, targets=TM,
         old='                        ) || return nothing\n                        sid = ref.read',
         new='                        ) || return nothing\n                        sid = ref.write'),
    dict(id='PAIR-7 the dubious case (no flag asked) uses the write side (aimed by t63, t64, t65)', file=PF, targets=TM,
         old='                    sid = ref.read                  # dubious',
         new='                    sid = ref.write                 # dubious'),
    dict(id='PAIR-8 a pair closes no write side (aimed by t2, t31, t34)', file=PF, targets=TM,
         old='            if ws !== nothing && !ws.erased\n                rc = do_close(ld, getStream(ws), force)',
         new='            if false && ws !== nothing && !ws.erased\n                rc = do_close(ld, getStream(ws), force)'),
    dict(id='PAIR-9 a pair closes no read side (aimed by t36, t38)', file=PF, targets=TM,
         old='            if rs !== nothing && !rs.erased\n                rc = do_close(ld, getStream(rs), force) && rc',
         new='            if false && rs !== nothing && !rs.erased\n                rc = do_close(ld, getStream(rs), force) && rc'),
    dict(id='PAIR-10 a pair with both sides gone closes to false: close(Pair) twice is an error (aimed by t31, t32, t35, t43, t44)', file=PF, targets=TM,
         old='        rc = true\n        if ref.read != 0 && ref.write != 0\n',
         new='        rc = false\n        if ref.read != 0 && ref.write != 0\n'),
    dict(id='PAIR-11 the pair branch of pl_close is taken for a single-sided blob too (aimed by t56, t57, t45, t58)', file=PF, targets=TM,
         old='        if ref.read != 0 && ref.write != 0\n            ws = _stream_of(gd, ref.write)',
         new='        if ref.read != 0 || ref.write != 0\n            ws = ref.write != 0 ? _stream_of(gd, ref.write) : nothing'),
    dict(id="PAIR-12 stream_pair/3 on a pair: the write side is unified without the read side's result (aimed by t7, t8)", file=PF, targets=TM,
         old='                rc = rc && PL_unify_stream_or_alias(ld, A3, ws)',
         new='                rc = PL_unify_stream_or_alias(ld, A3, ws)'),
    dict(id='PAIR-13 stream_pair/3 on a single stream: an input stream answers in the write argument (aimed by t0, t1, t56, t57)', file=PF, targets=TM,
         old='                if (s.flags & SIO_INPUT) != 0\n                    rc = PL_unify_stream_or_alias(ld, A2, s)',
         new='                if (s.flags & SIO_INPUT) == 0\n                    rc = PL_unify_stream_or_alias(ld, A2, s)'),
    dict(id='PAIR-14 stream_pair/3 on a non-stream: the type error names another type (aimed by t21-t25)', file=PF, targets=TM,
         old='PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :stream_pair), A1)',
         new='PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :stream), A1)'),
    dict(id='PAIR-15 stream_pair/3 looks an alias up without SH_ERRORS: the existence error is lost (aimed by t20, t24, t58)', file=PF, targets=TM,
         old='get_stream_handle(ld, a, SH_ERRORS | SH_ALIAS | SH_UNLOCKED)',
         new='get_stream_handle(ld, a, SH_ALIAS | SH_UNLOCKED)'),
    dict(id='PAIR-16 stream_pair/3 treats a bound first argument as unbound: the -Pair mode (aimed by t0, t4, t20)', file=PF, targets=TM,
         old='    if !PL_is_variable(ld, A1)\n        rc = true\n        a = PL_get_atom(ld, A1)',
         new='    if PL_is_variable(ld, A1)\n        rc = true\n        a = PL_get_atom(ld, A1)'),
    dict(id='PAIR-17 stream_pair/3 makes the pair with its sides swapped (aimed by t4, t5, t6, t26, t27)', file=PF, targets=TM,
         old='        ref = stream_ref(getStreamContext(gd, in), getStreamContext(gd, out))',
         new='        ref = stream_ref(getStreamContext(gd, out), getStreamContext(gd, in))'),
    dict(id='PAIR-18 stream_pair/3 is no registered predicate (aimed by every row; the registration testset)', file=PF, targets=TX,
         old='    PL_extension("stream_pair", 3, pl_stream_pair3_va, PL_FA_VARARGS),\n',
         new=''),
    dict(id='PAIR-19 getStreamWithPosition drops SH_NOPAIR: line_count(Pair, _) is never refused (aimed by t50, t51)', file=PF, targets=TM,
         old='    s = term_stream_handle(ld, stream, SH_ERRORS | SH_NOPAIR)\n',
         new='    s = term_stream_handle(ld, stream, SH_ERRORS)\n'),
    dict(id='PAIR-20 seek/4 drops SH_NOPAIR: seek(Pair, ...) is never refused (aimed by t53)', file=PF, targets=TM,
         old='\n    s = term_stream_handle(ld, stream, SH_ERRORS | SH_ALIAS | SH_NOPAIR)    # PL_get_stream_handle\n',
         new='\n    s = term_stream_handle(ld, stream, SH_ERRORS | SH_ALIAS)    # PL_get_stream_handle\n'),
    dict(id='PAIR-21 set_stream/2 drops SH_NOPAIR on its alias lookup', file=PF, targets=TM,
         old='        s = term_stream_handle(ld, stream, SH_ERRORS | SH_ALIAS | SH_NOPAIR)    # PL_get_stream_handle\n',
         new='        s = term_stream_handle(ld, stream, SH_ERRORS | SH_ALIAS)    # PL_get_stream_handle\n',
         equivalent="src/os/pl-file.jl pl_set_stream2_va: a stream blob (pair or not) takes the `ref !== nothing` branch above this line, which refuses a pair by its own SS_NOPAIR test (symbol_stream_pair_not_allowed); this line is reached only for an alias or a non-stream atom, and get_stream_handle reads SH_NOPAIR only in a stream blob's pair case (src/os/pl-file.jl get_stream_handle), so the flag cannot change the answer"),
    dict(id="PAIR-22 '$put_token'/2 drops SH_NOPAIR: a pair is taken for its read side (aimed by t61)", file=PW, targets=TW,
         old='    out = term_stream_handle(ld, A1, SH_ERRORS | SH_ALIAS | SH_NOPAIR)  # PL_get_stream_handle(A1, &out)',
         new='    out = term_stream_handle(ld, A1, SH_ERRORS | SH_ALIAS)  # PL_get_stream_handle(A1, &out)'),
]
