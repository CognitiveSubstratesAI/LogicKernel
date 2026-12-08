# ORIGINAL: CLAPRIMS's mutant list — no swipl-devel counterpart.
# tools/mutants/CLAPRIMS.py — the mutation battery of the three class-A rows of src/pl-prims.c ported by wip/cla-prims:
# `$term_id`/2 (src/pl-prims.jl `pl_term_id2_va`), `var_number`/2 (`pl_var_number2_va`), `'$unbind_template'`/1
# (`pl_unbind_template1_va`, REPLAY-EASY's function in this tree: the U rows were re-fitted to its text on the c1 stack) and their entries in `PL_predicates_from_prims`; run ONCE, in CI (.github/workflows/mutation.yml;
# locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as Q10.py): `id`, `file`, `old` (must occur EXACTLY once),
# `new`, optional `equivalent` and `targets`. Killed by test/core_lang/test_term_id_var_number_swipl.jl (rows named in each id's
# KILL: vn_* = var_number, ub_* = '$unbind_template', ti_* = '$term_id'). Verdicts: written by the battery, not yet run.
# The `old` strings are written in the repo's formatted style BEFORE `tools/warm.sh fmt` ran (the coding agent had no daemon):
# RE-FIT any that fmt rewraps (mutate_drive.py refuses a string that does not occur exactly once). Every `old` was checked to
# occur exactly once in src/pl-prims.jl (a text count, no Julia).
# NOT LISTED (with its reason):
#   * the `- 1` of `f - 1` in `$term_id` (the gBase offset): the id is a position, the rows compare ids with each other only,
#     so `f`, `f - 1` and `f + 1` give the same verdicts: EQUIVALENT by the code's own contract (the number is representation).
#   * the `PL_FA_VARARGS` flag of the table entries: a broken call path, not a verdict about the port (as Q10.py).
# TARGETS (audit D-0238): the only test file that calls these three predicates (`git grep -l` of the three names over test/:
# test_variant_cells.jl's `term_id` is pl-variant.c's own function; the manifest only names the Julia functions). The readers
# they use (`_deref_loc`, `PL_unify_atomic`, `PL_type_error`) are shared code, not mutated here.
TARGETS = ["test/core_lang/test_term_id_var_number_swipl.jl"]
P = "src/pl-prims.jl"
MUTANTS = [
    dict(id="CLAPRIMS-T1 `$term_id` answers 0 for every compound: two compounds share an id (KILL ti_diff, ti_arg, ti_bound_no)",
         file=P, targets=TARGETS,
         old="        return PL_unify_int64(ld, A2, f - 1) ? FTRUE : FFALSE   # PL_unify_int64(A2, (Word)f-gBase)\n",
         new="        return PL_unify_int64(ld, A2, 0) ? FTRUE : FFALSE   # PL_unify_int64(A2, (Word)f-gBase)\n"),
    dict(id="CLAPRIMS-T2 `$term_id` of a non-compound fails instead of raising the type error (KILL ti_atom, ti_int, ti_var, ti_string)",
         file=P, targets=TARGETS,
         old="    return PL_type_error(ld, \"compound\", A1) ? FTRUE : FFALSE\n",
         new="    return FFALSE\n"),
    dict(id="CLAPRIMS-T3 `$term_id` raises type_error(atom, X): the expected type is wrong (KILL ti_atom, ti_int, ti_string)",
         file=P, targets=TARGETS,
         old="    return PL_type_error(ld, \"compound\", A1) ? FTRUE : FFALSE\n",
         new="    return PL_type_error(ld, \"atom\", A1) ? FTRUE : FFALSE\n"),
    dict(id="CLAPRIMS-T4 `$term_id` is registered with arity 3: every ti_ row calls an undefined predicate (KILL ti_*)",
         file=P, targets=TARGETS,
         old="PL_extension(\"\\$term_id\", 2, pl_term_id2_va, PL_FA_VARARGS)",
         new="PL_extension(\"\\$term_id\", 3, pl_term_id2_va, PL_FA_VARARGS)"),
    dict(id="CLAPRIMS-V1 var_number does not test the functor: any compound of one argument counts (KILL vn_other_functor, vn_arity2)",
         file=P, targets=TARGETS,
         old="        if ld.gstack[f] == isovar1                           # f->definition == FUNCTOR_isovar1\n",
         new="        if true                           # f->definition == FUNCTOR_isovar1\n"),
    dict(id="CLAPRIMS-V2 var_number takes a compound argument for an atom (KILL vn_compound)",
         file=P, targets=TARGETS,
         old="            if (ka == DU_WORD && isAtomW(wa)) ||             # isAtom(*a)\n",
         new="            if (ka == DU_WORD) ||             # isAtom(*a)\n"),
    dict(id="CLAPRIMS-V3 var_number takes any value (a float, a string) for an integer (KILL vn_float, vn_string)",
         file=P, targets=TARGETS,
         old="                (ka == DU_VALUE && (isTaggedIntW(wa) || isInteger(_indirect_value(ld, wa))))   # isInteger(*a)\n",
         new="                (ka == DU_VALUE)   # isInteger(*a)\n"),
    dict(id="CLAPRIMS-V4 var_number does not use the unification's verdict: a bound second argument always succeeds (KILL vn_bound_no, vn_int_atom_no)",
         file=P, targets=TARGETS,
         old="                return PL_unify_atomic(ld, A2, _loc_atomic(ld, ka, wa)) ? FTRUE : FFALSE\n",
         new="                PL_unify_atomic(ld, A2, _loc_atomic(ld, ka, wa)); return FTRUE\n"),
    dict(id="CLAPRIMS-V5 var_number reads the argument without dereferencing it (KILL vn_deref)",
         file=P, targets=TARGETS,
         old="            ka, wa, _ = _deref_loc(ld, f + 1)                # Word a = &f->arguments[0]; deRef(a)\n",
         new="            ka, wa = DU_WORD, ld.gstack[f + 1]                # Word a = &f->arguments[0]; deRef(a)\n"),
    dict(id="CLAPRIMS-V6 var_number is registered under another name: every vn_ row is undefined (KILL vn_*)",
         file=P, targets=TARGETS,
         old="PL_extension(\"var_number\", 2, pl_var_number2_va, PL_FA_VARARGS)",
         new="PL_extension(\"var_number_\", 2, pl_var_number2_va, PL_FA_VARARGS)"),
    dict(id="CLAPRIMS-U1 the cell a template argument references is not reset (KILL ub_roundtrip)",
         file=P, targets=TARGETS,
         old="                ld.gstack[unRef(c)] = word(0)           # setVar(*tp)\n",
         new="                nothing           # setVar(*tp)\n"),
    dict(id="CLAPRIMS-U2 a template argument that is no reference is skipped, not a type error (KILL ub_arg_atom)",
         file=P, targets=TARGETS,
         old="            else\n                return PL_type_error(ld, \"template\", A1) ? FTRUE : FFALSE\n",
         new="            else\n                continue\n"),
    dict(id="CLAPRIMS-U3 a non-compound, non-atom template is accepted (KILL ub_int, ub_var, ub_string)",
         file=P, targets=TARGETS,
         old="    elseif !(k == DU_WORD && isAtomW(w))                # !isAtom(*p)\n",
         new="    elseif false                # !isAtom(*p)\n"),
    dict(id="CLAPRIMS-U4 an atom template is a type error (KILL ub_atom, ub_nil)",
         file=P, targets=TARGETS,
         old="    elseif !(k == DU_WORD && isAtomW(w))                # !isAtom(*p)\n",
         new="    elseif true                # !isAtom(*p)\n"),
    dict(id="CLAPRIMS-U5 the last argument of the template is not reset (KILL ub_roundtrip)",
         file=P, targets=TARGETS,
         old="        for i in 1:arity\n            c = ld.gstack[q + i]                        # w = f->arguments[i]\n",
         new="        for i in 1:(arity - 1)\n            c = ld.gstack[q + i]                        # w = f->arguments[i]\n"),
    dict(id="CLAPRIMS-U6 `$unbind_template` is registered with arity 2: every ub_ row is undefined (KILL ub_*)",
         file=P, targets=TARGETS,
         old="PL_extension(\"\\$unbind_template\", 1, pl_unbind_template1_va, PL_FA_VARARGS)",
         new="PL_extension(\"\\$unbind_template\", 2, pl_unbind_template1_va, PL_FA_VARARGS)"),
]
