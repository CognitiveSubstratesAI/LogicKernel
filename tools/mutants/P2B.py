# ORIGINAL: P2b's mutant list — no swipl-devel counterpart.
# tools/mutants/P2B.py — the mutation battery of P2b (pl-prims.c '$seek_list'/4, sub_atom_icasechk/3 in src/pl-prims.jl),
# run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as P2.py):
# `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Killed by
# test/core_lang/test_p2b_swipl.jl (rows q01-q59 named in each id's KILL). UNTESTED, nothing compiled: verdicts are the battery's.
# Every `old` was checked to occur exactly once in src/pl-prims.jl at the lane-F branch head (a text count, no Julia).
# TARGETS (audit D-0238): '$seek_list'/4 and sub_atom_icasechk/3 have no other caller in the tests (git grep: only
# test/static_analysis_manifest.jl names them), so test_p2b_swipl.jl is the one file that runs them on the kernel.
T = ["test/core_lang/test_p2b_swipl.jl"]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
P = "src/pl-prims.jl"
MUTANTS = [
    # ── pl-prims.c seek_list ──
    dict(id="P2B-S1 the count is read as a size: a negative count raises, not answers (KILL q45)", file=P, targets=T,
         old="sz = PL_get_int64_ex(ld, A1)",
         new="sz = PL_get_size_ex(ld, A1)"),
    dict(id="P2B-S2 the loop leaves one cell early (KILL q40, q49, q54)", file=P, targets=T,
         old="while sz > 0",
         new="while sz > 1"),
    dict(id="P2B-S3 the step takes the head cell, not the tail (KILL q40, q41, q49)", file=P, targets=T,
         old="tail = valPtr(w) + 2 ",
         new="tail = valPtr(w) + 1 "),
    dict(id="P2B-S4 a step counts two cells (KILL q40, q49)", file=P, targets=T,
         old="            sz -= 1\n            if sz % 1024 == 0",
         new="            sz -= 2\n            if sz % 1024 == 0"),
    dict(id="P2B-S5 the walk goes on past a non-list tail (KILL q41, q44, q48)", file=P, targets=T,
         old="        if _is_list_word(ld, k, w)  ",
         new="        if true  "),
    dict(id="P2B-S6 the rest count is unified with the count plus one (KILL q40, q41, q42)", file=P, targets=T,
         old="PL_unify_int64(ld, A3, sz)",
         new="PL_unify_int64(ld, A3, sz + 1)"),
    dict(id="P2B-S7 the rest is not unified (KILL q51, q58)", file=P, targets=T,
         old="        unify_ptrs_cells(ld, -(A4 + 1), tail, ALLOW_GC | ALLOW_SHIFT) &&\n",
         new="        true &&\n"),
    dict(id="P2B-S8 the rest location is the cell, not its dereferenced position",
         file=P, targets=T,
         old="            tail = p > 0 ? p : tail ",
         new="            tail = tail ",
         equivalent="src/pl-prims.jl:952 — read, not run: unify_ptrs_cells is raw_unify_cells, which dereferences both locations "
                    "before it compares them (as upstream's unify_ptrs), so a cell and its dereferenced position unify alike"),
    # ── pl-prims.c sub_atom_icasechk ──
    dict(id="P2B-I1 a bound start is not read as a position (a variable's way) (KILL q01, q03, q20)", file=P, targets=T,
         old="if PL_is_variable(ld, start)",
         new="if true"),
    dict(id="P2B-I2 a bound start is searched from, not only at (equivalent: the answers are the same; the timing row lives in test_p2b_perf_swipl.jl, a performance guard outside this battery's targets, so it is not run here)", file=P, targets=T,
         old="        has_offset = true\n",
         new="        has_offset = false\n",
         equivalent="src/pl-prims.jl:4098 (pl_sub_atom_icasechk3_va) — for a bound Start the first match at or after Start is Start itself when a match AT Start exists, and a later match then fails to unify with the bound Start: \"match at Start\" and \"unify(Start, first match from Start)\" are the same predicate, so the answer is identical and only the work differs (one pass of l1 characters against every later position). Exhaustive probe (haystacks of 0-3 characters over {a, b, A, 233, 201, 945}, needles of 0-2 characters, Start 0..5): swipl, the original and the mutant all give 2785 successes and the same answer list, with 936 calls on the mutant's divergent path (output-identical, slower); the timing row f06face9 is in test_p2b_perf_swipl.jl (a performance guard only, not run by this battery, D-0903 (2), D-0915 (3)(e)), so the mutant survives as declared"),
    dict(id="P2B-I3 a variable start begins at 1 (KILL q09, q15)", file=P, targets=T,
         old="        has_offset = false\n        offset = 0\n",
         new="        has_offset = false\n        offset = 1\n"),
    dict(id="P2B-I4 a bad start answers true with the error pending (KILL q20, q21)", file=P, targets=T,
         old="o === nothing && return FFALSE",
         new="o === nothing && return FTRUE"),
    # P2B-I5 to P2B-I19 went with the two loops of 10.1.20 (swipl-devel 9c5dd06b4): the one loop has its mutants in S13S1104C.py
    # ── the registration table ──
    dict(id="P2B-R1 '$seek_list'/4 is registered with the arity of '$skip_list'/3 (KILL q40)", file=P, targets=T,
         old="PL_extension(\"\\$seek_list\", 4, pl_seek_list4_va, PL_FA_VARARGS)",
         new="PL_extension(\"\\$seek_list\", 3, pl_seek_list4_va, PL_FA_VARARGS)"),
    dict(id="P2B-R2 sub_atom_icasechk/3 is registered as /2 (KILL q01)", file=P, targets=T,
         old="PL_extension(\"sub_atom_icasechk\", 3,",
         new="PL_extension(\"sub_atom_icasechk\", 2,"),
]
