# ORIGINAL: PRIMS-B2's mutant list — no swipl-devel counterpart.
# tools/mutants/PRIMSB.py — the mutation battery of copy_term/4, copy_term_nat/4 and size_abstract_term/3 (src/pl-copyterm.jl,
# pl-copyterm.c at swipl-devel 18168e62), run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Each id names the
# rows of test/core_lang/test_copy_term4_swipl.jl it is aimed by. Verdicts: written by the battery, not yet run.
# C1-C15 are the PRIMS-B chain's, their `old` strings re-fitted to the replayed source (C11, C12: the size is read as a UInt64 now);
# C16, C17 are new, for the size clamp of `pl_size_abstract_term3_va`. The term_hash/2 and variant_hash/2 mutants (H1-H8) of the chain's
# list are not here: they belong to the hash rows' own step.
# Every `old` was counted to occur exactly once in src/pl-copyterm.jl at the head of wip/copyterm4-replay (a python3 -I text count, no
# Julia); the strings are in the repo's formatted style BEFORE `tools/warm.sh fmt` ran (the coding agent had no daemon): RE-FIT any
# that fmt rewraps (mutate_drive.py refuses a string that does not occur once).
# NOT LISTED (each with its reason):
#   * the `Symbol("-")` of `_functor_minus2`: copy_term_4 only builds a pair and takes its two arguments back, so any name of arity 2
#     gives the same answers (EQUIVALENT by its use; not a mutant).
#   * the engine edits of the copy port (mark_vars, the COPY_MARKED / COPYING_ATTVAR reads, the depth agenda `cell_agendaLRD`): the
#     step's own battery list covers them; this list is the predicates' (the entry points and their option words).
# TARGETS (audit D-0238). The mutated code (copy_term_4 and its three wrappers, the table entries) is reached only through Prolog calls
# of copy_term/4, copy_term_nat/4 and size_abstract_term/3: `git grep` over test/, src/ and vendor/ finds no caller of the three but
# the new file (sandbox.pl only NAMES copy_term/4 and size_abstract_term/3 as safe primitives). The rest of the list is every test file
# that runs the shared copy path of pl-copyterm.jl (copy_term/2, copy_term_nat/2, duplicate_term/2, nb_setarg/nb_setval/b_setval,
# the ball copy), the files that name those predicates most (a count over test/*.jl, the tabling files and the manifest apart).
T = ["test/core_lang/test_copy_term4_swipl.jl"]
TC = T + [
    "test/core_lang/test_copyterm_cells.jl",
    "test/core_lang/test_copyterm_swipl.jl",
    "test/core_lang/test_setarg_swipl.jl",
    "test/core_lang/test_gvar_swipl.jl",
    "test/core_lang/test_attvar_wakeup.jl",
    "test/core_lang/test_slot_indirects.jl",
    "test/core_lang/test_stack_limit.jl",
    "test/core_lang/test_var_identity.jl",
    "test/core_lang/test_same_term_swipl.jl",
    "test/core_lang/test_g1c_wiring_swipl.jl",
    "test/core_lang/test_g1gc_safe_points.jl",
    "test/core_lang/test_gc_mark.jl",
    "test/core_lang/test_compare_cells.jl",
    "test/core_lang/test_ball_cells.jl",
]
TARGETS = TC    # the baseline's (mutate_ci.py plan reads TARGETS)
C = "src/pl-copyterm.jl"
MUTANTS = [
    # ── pl-copyterm.c copy_term/4, copy_term_nat/4, size_abstract_term/3 (COPY-ENGINE edits 11-12) ──
    dict(id="PRIMSB-C1 copy_term/4 copies every variable, not only the marked ones (aimed by c01, c02, c03, c08, c11)",
         file=C, targets=TC,
         old="    opts = cp_options(COPY_SHARE | COPY_MARKED | flags)\n",
         new="    opts = cp_options(COPY_SHARE | flags)\n"),
    dict(id="PRIMSB-C2 copy_term/4 copies no attributes (aimed by c13, c16)",
         file=C, targets=TC,
         old="    return copy_term_4(ld, A1, A2, A3, A4, Int(COPY_ATTRS)) ? FTRUE : FFALSE\n",
         new="    return copy_term_4(ld, A1, A2, A3, A4, 0) ? FTRUE : FFALSE\n"),
    dict(id="PRIMSB-C3 copy_term_nat/4 copies the attributes (aimed by c14)",
         file=C, targets=TC,
         old="    return copy_term_4(ld, A1, A2, A3, A4, 0) ? FTRUE : FFALSE\n",
         new="    return copy_term_4(ld, A1, A2, A3, A4, Int(COPY_ATTRS)) ? FTRUE : FFALSE\n"),
    dict(id="PRIMSB-C4 copy_term/4 does not unify VarsOut (aimed by c08, c09, c10, c11, c26)",
         file=C, targets=TC,
         old="           PL_unify(ld, vs, term) &&\n",
         new="           true &&\n"),
    dict(id="PRIMSB-C5 copy_term/4 unifies the copy's first argument with Copy (aimed by c08, c09, c11, c25)",
         file=C, targets=TC,
         old="           _PL_get_arg(ld, 2, copy, term) &&\n",
         new="           _PL_get_arg(ld, 1, copy, term) &&\n"),
    dict(id="PRIMSB-C6 copy_term/4 never marks the variables of VarsIn (aimed by c01, c02, c08, c09)",
         file=C, targets=TC,
         old="           copy_term_refs(ld, term, copy, vs0, opts) &&\n",
         new="           copy_term_refs(ld, term, copy, opts) &&\n"),
    dict(id="PRIMSB-C7 size_abstract_term/3 does not abstract (aimed by c04, c07)",
         file=C, targets=TC,
         old="cp_options(Int(COPY_ATTRS | COPY_ABSTRACT), 0, 0, abstract)",
         new="cp_options(Int(COPY_ATTRS), 0, 0, abstract)"),
    dict(id="PRIMSB-C8 size_abstract_term/3 abstracts one level too deep (aimed by c04, c07)",
         file=C, targets=TC,
         old="cp_options(Int(COPY_ATTRS | COPY_ABSTRACT), 0, 0, abstract)",
         new="cp_options(Int(COPY_ATTRS | COPY_ABSTRACT), 0, 0, abstract + 1)"),
    dict(id="PRIMSB-C9 size_abstract_term/3 copies no attributes (aimed by c31)",
         file=C, targets=TC,
         old="cp_options(Int(COPY_ATTRS | COPY_ABSTRACT), 0, 0, abstract)",
         new="cp_options(Int(COPY_ABSTRACT), 0, 0, abstract)"),
    dict(id="PRIMSB-C10 size_abstract_term/3 unifies its input with the copy, not its third argument (aimed by c04, c05, c07, c32)",
         file=C, targets=TC,
         old="    return PL_unify(ld, copy, A3) ? FTRUE : FFALSE\n",
         new="    return PL_unify(ld, copy, A2) ? FTRUE : FFALSE\n"),
    dict(id="PRIMSB-C11 size_abstract_term/3 does not look at the result of its size check (aimed by b43, b44, b45)",
         file=C, targets=TC,
         old="    abstract === nothing && return FFALSE                   # the error is raised\n",
         new=""),
    dict(id="PRIMSB-C12 size_abstract_term/3 checks its second argument as the size (aimed by b43, b44)",
         file=C, targets=TC,
         old="    abstract = PL_get_size_ex(ld, A1, UInt64)",
         new="    abstract = PL_get_size_ex(ld, A2, UInt64)"),
    dict(id="PRIMSB-C13 the copy_term/4 entry is dropped from the table (aimed by c01-c26)",
         file=C, targets=TC,
         old='    PL_extension("copy_term", 4, pl_copy_term4_va, PL_FA_VARARGS),\n',
         new=""),
    dict(id="PRIMSB-C14 the copy_term_nat/4 entry is dropped from the table (aimed by c14, c17, c18, c22)",
         file=C, targets=TC,
         old='    PL_extension("copy_term_nat", 4, pl_copy_term_nat4_va, PL_FA_VARARGS),\n',
         new=""),
    dict(id="PRIMSB-C15 the size_abstract_term/3 entry runs copy_term/4's body (aimed by b43, c04, c05, c07)",
         file=C, targets=TC,
         old='    PL_extension("size_abstract_term", 3, pl_size_abstract_term3_va, PL_FA_VARARGS),\n',
         new='    PL_extension("size_abstract_term", 3, pl_copy_term4_va, PL_FA_VARARGS),\n'),
    dict(id="PRIMSB-C16 size_abstract_term/3 reads its size as an Int again: 2^63 and up raise representation_error(size_t), where upstream accepts every size_t (aimed by c44, c45)",
         file=C, targets=TC,
         old="    abstract = PL_get_size_ex(ld, A1, UInt64)",
         new="    abstract = PL_get_size_ex(ld, A1)"),
    dict(id="PRIMSB-C17 size_abstract_term/3 clamps the size from below: every size becomes no limit (aimed by c04, c05, c07, c30)",
         file=C, targets=TC,
         old="Int(min(abstract, UInt64(typemax(Int))))",
         new="Int(max(abstract, UInt64(typemax(Int))))"),
]
