# ORIGINAL: SUCC2's mutant list — no swipl-devel counterpart.
# tools/mutants/SUCC2.py — the mutation battery of SUCC2 (pl-arith.c succ/2): the rows AR1-S1..S6 of the AR1 line's list.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `targets`. The tNN are the
# rows of test/core_lang/test_arith_preds_swipl.pl. Verdicts: written by the battery, not yet run.
# TARGETS (audit D-0238): every test file whose kernel run calls succ/2: its differential and the three GC files
# (test_gc_frames.jl t_gc12-t_gc14, test_gc_upstream_swipl.jl t_cg01, test_gc_leak_reset_upstream_swipl.jl t_gl01).
TARGETS = ["test/core_lang/test_arith_preds_swipl.jl", "test/core_lang/test_gc_frames.jl",
           "test/core_lang/test_gc_upstream_swipl.jl", "test/core_lang/test_gc_leak_reset_upstream_swipl.jl"]
A = "src/pl-arith.jl"
MUTANTS = [
    dict(id="SUCC2-S1 succ: the tagged fast path answers one too many (KILL t0)", file=A,
         old="return PL_unify_int64(ld, A2, i1.i + 1)",
         new="return PL_unify_int64(ld, A2, i1.i + 2)"),
    dict(id="SUCC2-S2 succ: a negative first argument adds one instead of the domain error (KILL t7, t24)", file=A,
         old="if ar_sign_i(i1) < 0",
         new="if ar_sign_i(i1) < -1"),
    dict(id="SUCC2-S3 succ(X, 0) answers instead of failing (KILL t3)", file=A,
         old="i2.i == 0 && return false",
         new="i2.i == 0 && return PL_unify_int64(ld, A1, 0)"),
    dict(id="SUCC2-S4 succ: the predecessor is one too many (KILL t1, t4)", file=A,
         old="i2.i > 0 && return PL_unify_int64(ld, A1, i2.i - 1)",
         new="i2.i > 0 && return PL_unify_int64(ld, A1, i2.i)"),
    dict(id="SUCC2-S5 succ: a negative second argument is not a domain error (KILL t8, t25, t_gc12-t_gc14)", file=A,
         old="return PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), A2)",
         new="return false"),
    dict(id="SUCC2-S6 succ: the big predecessor adds one (KILL t18, t21)", file=A,
         old="rc = ar_minus(ld, i2, one, i1) && PL_unify_number(ld, A1, i1)",
         new="rc = pl_ar_add(ld, i2, one, i1) && PL_unify_number(ld, A1, i1)"),
]
