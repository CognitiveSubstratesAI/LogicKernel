# PORT: pl-copyterm.c fast_record, fast_recorded (the mutant list of FAST-RECORD; swipl-devel 18168e62).
# tools/mutants/FASTREC.py — the mutation battery of FAST-RECORD (`$fast_record/2`, `$fast_recorded/2`: src/pl-copyterm.jl
# `pl_fast_record2_va`, `pl_fast_recorded2_va` and their two table entries), run ONCE, in CI (.github/workflows/mutation.yml;
# locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as SETARG3.py): `id`, `file`, `old` (must occur EXACTLY once),
# `new`, optional `equivalent` and `targets`. Killed by test/core_lang/test_fastrecord_swipl.jl (rows fr1-fr16, er1-er5, nr1-nr3
# and the registry testset named in each id's KILL). Verdicts: written by the battery, not yet run.
# The `old` strings are written in the repo's formatted style BEFORE `tools/warm.sh fmt` ran (the coding agent had no
# daemon): RE-FIT any that fmt rewraps at the first battery run. Every `old` was checked to occur exactly once in
# src/pl-copyterm.jl at wip/fast-record (a text count, no Julia).
# NOT LISTED (each with its reason):
#   * `put_fastheap(...) || return FFALSE` in `pl_fast_recorded2_va`: false only when the term does not fit the global stack, a
#     state no row reaches (as `ensureGlobalSpace` in SETARG's list).
#   * the `A1, A2 = PL__t0, PL__t0 + 1` lines: identical in every predicate of the file; one mutant per line would
#     repeat the rows that kill the argument mutants below.
# TARGETS (audit D-0238): test_fastrecord_swipl.jl is the only file that names `$fast_record` or `$fast_recorded` (a
# `git grep` over the tree at wip/fast-record: only src/pl-copyterm.jl, the snapshot docs/r2_upstream.tsv and this test). The
# mutated code is reached by no other test, so the one target is complete.
TARGETS = ["test/core_lang/test_fastrecord_swipl.jl"]
C = "src/pl-copyterm.jl"
MUTANTS = [
    dict(id="FASTREC-A1 the pointer is 0-based: the first record is named 0, which `$fast_recorded/2` refuses (KILL fr1-fr13, fr16, registry)",
         file=C, targets=TARGETS,
         old="    return PL_unify_int64(ld, A2, length(gd.fastheap_refs)) ? FTRUE : FFALSE    # PL_unify_pointer(A2, t)\n",
         new="    return PL_unify_int64(ld, A2, length(gd.fastheap_refs) - 1) ? FTRUE : FFALSE    # PL_unify_pointer(A2, t)\n"),
    dict(id="FASTREC-A2 `$fast_record/2` always succeeds: a second argument that is no pointer is accepted (KILL fr14)",
         file=C, targets=TARGETS,
         old="    return PL_unify_int64(ld, A2, length(gd.fastheap_refs)) ? FTRUE : FFALSE    # PL_unify_pointer(A2, t)\n",
         new="    PL_unify_int64(ld, A2, length(gd.fastheap_refs))    # PL_unify_pointer(A2, t)\n    return FTRUE\n"),
    dict(id="FASTREC-A3 the record is not kept: no record is named by the pointer (KILL fr1-fr13, fr16, registry)",
         file=C, targets=TARGETS,
         old="    push!(gd.fastheap_refs, t)\n",
         new="    nothing\n"),
    dict(id="FASTREC-A4 `$fast_record/2` records the second argument instead of the first (KILL fr1, fr2, fr4, fr5)",
         file=C, targets=TARGETS,
         old="    t = term_to_fastheap(ld, A1)",
         new="    t = term_to_fastheap(ld, A2)"),
    dict(id="FASTREC-A5 the NULL case of `term_to_fastheap` is dropped (EQUIVALENT)",
         file=C, targets=TARGETS,
         old="    t === nothing && return FFALSE\n",
         new="    nothing\n",
         equivalent="src/pl-copyterm.jl `term_to_fastheap` returns `fastheap_term{T}(...)` on every path (its `Union{Nothing, ...}` return type is upstream's NULL, which the kernel's record building never produces); the line is the defensive port of upstream's NULL."),
    dict(id="FASTREC-B1 the pointer is read without the error: a non-integer fails with no exception (KILL er1-er5)",
         file=C, targets=TARGETS,
         old="    ptr = PL_get_pointer_ex(ld, A1)",
         new="    ptr = PL_get_int64(ld, A1)"),
    dict(id="FASTREC-B2 the range check lets 0 through: the registry is read out of bounds (KILL nr1)",
         file=C, targets=TARGETS,
         old="    if !(1 <= ptr <= length(gd.fastheap_refs))\n",
         new="    if !(0 <= ptr <= length(gd.fastheap_refs))\n"),
    dict(id="FASTREC-B3 the last record cannot be read: the upper bound is exclusive (KILL fr1-fr13, fr16, registry)",
         file=C, targets=TARGETS,
         old="    if !(1 <= ptr <= length(gd.fastheap_refs))\n",
         new="    if !(1 <= ptr < length(gd.fastheap_refs))\n"),
    dict(id="FASTREC-B4 a number naming no record raises another type: type_error(integer, N) (KILL nr1-nr3)",
         file=C, targets=TARGETS,
         old="        PL_error(ld, ERR_TYPE, mk_sym(T, :address), A1)\n",
         new="        PL_error(ld, ERR_TYPE, mk_sym(T, :integer), A1)\n"),
    dict(id="FASTREC-B5 a number naming no record fails with no error (KILL nr1-nr3)",
         file=C, targets=TARGETS,
         old="        PL_error(ld, ERR_TYPE, mk_sym(T, :address), A1)\n        return FFALSE\n",
         new="        return FFALSE\n"),
    dict(id="FASTREC-B6 `$fast_recorded/2` does not unify the copy with its second argument: always succeeds (KILL fr15)",
         file=C, targets=TARGETS,
         old="    return PL_unify(ld, A2, tmp) ? FTRUE : FFALSE\nend\n\n# PORT: pl-copyterm.c BeginPredDefs",
         new="    PL_unify(ld, A2, tmp)\n    return FTRUE\nend\n\n# PORT: pl-copyterm.c BeginPredDefs"),
    dict(id="FASTREC-C1 the `$fast_record/2` table entry is dropped (KILL fr1-fr16, registry)",
         file=C, targets=TARGETS,
         old='    PL_extension("\\$fast_record", 2, pl_fast_record2_va, PL_FA_VARARGS),\n',
         new=""),
    dict(id="FASTREC-C2 `$fast_record/2` is bound to the body of `$fast_recorded/2` (KILL fr1-fr16)",
         file=C, targets=TARGETS,
         old='PL_extension("\\$fast_record", 2, pl_fast_record2_va, PL_FA_VARARGS)',
         new='PL_extension("\\$fast_record", 2, pl_fast_recorded2_va, PL_FA_VARARGS)'),
    dict(id="FASTREC-C3 `$fast_recorded/2` is registered with arity 3: the call is an existence error (KILL fr1-fr13, fr15, fr16, er1-er5)",
         file=C, targets=TARGETS,
         old='PL_extension("\\$fast_recorded", 2, pl_fast_recorded2_va, PL_FA_VARARGS)',
         new='PL_extension("\\$fast_recorded", 3, pl_fast_recorded2_va, PL_FA_VARARGS)'),
]
