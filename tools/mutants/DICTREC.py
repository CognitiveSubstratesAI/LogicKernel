# ORIGINAL: DICTREC's mutant list — no swipl-devel counterpart.
# tools/mutants/DICTREC.py — the mutation battery of DICT-REC (the three UPSTREAM commits of wip/dict-rec): pl-dict.c
# b_set_dict/3, nb_set_dict/3, nb_link_dict/3 (setdict, src/pl-dict.jl) and pl-write.c
# $needs_quotes/1 (src/pl-write.jl) — run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format:
# tools/mutate_drive.py's (as DICT.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Aimed at test/core_lang/test_dictrec_swipl.jl (rows dr01-dr131 without dr51-dr99, named in each id's "aimed by").
# Verdicts: written by the battery, not yet run.
# The `old` strings are written in the repo's formatted style BEFORE `tools/warm.sh fmt` ran (the coding agent had no daemon): RE-FIT
# any that fmt rewraps (mutate_drive.py refuses a string that does not occur exactly once). Every `old` was checked to occur exactly
# once in its file at the wip/dict-rec tip (a text count, python3 -I, no Julia).
# NOT LISTED (each with its reason):
#   * the `a === nothing && return FFALSE` of pl_needs_quotes1_va (a non-atom): PL_get_atom_ex has already raised the error, and what
#     the kernel does with `true` returned over a pending exception is not something a row can name, so a mutant gives no verdict.
# TARGETS (audit D-0238): every mutant lists every test file that exercises its mutated code: the step's own file first, then
# test_dict_preds_swipl.jl (the dict cells these setters write: get_dict, put_dict and dict_pairs are its rows) and
# test_type_discipline.jl (the three term types). No other file calls b_set_dict/3, nb_set_dict/3, nb_link_dict/3
# or $needs_quotes/1 on the kernel (a text search of test/ found only the two rows files).
TR = "test/core_lang/test_dictrec_swipl.jl"
TD = "test/core_lang/test_dict_preds_swipl.jl"
TT = "test/test_type_discipline.jl"
TARGETS = [TR, TD, TT]
D = "src/pl-dict.jl"
W = "src/pl-write.jl"
MUTANTS = [
    # ── pl-dict.c setdict, b_set_dict, nb_set_dict, nb_link_dict ──
    dict(id="DICTREC-S1 setdict assigns the KEY cell of the pair (argument arg*2+1), not its value (aimed by dr01, dr02, dr20)", file=D, targets=TARGETS,
         old="return setarg(ld, r[2] * 2, dict, value, flags)",
         new="return setarg(ld, r[2] * 2 + 1, dict, value, flags)"),
    dict(id="DICTREC-S2 b_set_dict/3 is not backtrackable: the assignment survives `fail` (aimed by dr03, dr05, dr16)", file=D, targets=TARGETS,
         old="ok = setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_BACKTRACKABLE)",
         new="ok = setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, UInt32(0))"),
    dict(id="DICTREC-S3 b_set_dict/3 links without trailing: the assignment survives `fail` (aimed by dr03, dr05)", file=D, targets=TARGETS,
         old="ok = setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_BACKTRACKABLE)",
         new="ok = setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_LINK)"),
    dict(id="DICTREC-S4 nb_set_dict/3 is backtrackable: `fail` undoes it (aimed by dr22, dr33)", file=D, targets=TARGETS,
         old="setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, UInt32(0)) ? FTRUE : FFALSE",
         new="setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_BACKTRACKABLE) ? FTRUE : FFALSE"),
    dict(id="DICTREC-S5 nb_set_dict/3 links the value instead of duplicating it: the caller's variable is shared (aimed by dr31, dr32)", file=D, targets=TARGETS,
         old="setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, UInt32(0)) ? FTRUE : FFALSE",
         new="setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_LINK) ? FTRUE : FFALSE"),
    dict(id="DICTREC-S6 nb_link_dict/3 duplicates the value: the caller's variable is no longer shared (aimed by dr47, dr48)", file=D, targets=TARGETS,
         old="setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_LINK) ? FTRUE : FFALSE",
         new="setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, UInt32(0)) ? FTRUE : FFALSE"),
    dict(id="DICTREC-S7 nb_link_dict/3 is backtrackable: `fail` undoes it (aimed by dr39)", file=D, targets=TARGETS,
         old="setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_LINK) ? FTRUE : FFALSE",
         new="setdict(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, SETARG_BACKTRACKABLE) ? FTRUE : FFALSE"),
    dict(id="DICTREC-S8 setdict checks the key before the dict: a bad key and a non-dict raise the key's error (aimed by dr129, dr130, dr131)", file=D, targets=TARGETS,
         old="    m = get_dict_ex(ld, dict, true)\n    m === nothing && return false\n    k = get_name_ex(ld, key)\n    k === nothing && return false\n",
         new="    k = get_name_ex(ld, key)\n    k === nothing && return false\n    m = get_dict_ex(ld, dict, true)\n    m === nothing && return false\n"),
    dict(id="DICTREC-S9 the missing-key error names `value` as the thing missing (aimed by dr06, dr24, dr40)", file=D, targets=TARGETS,
         old="PL_existence_error3(ld, mk_sym(T, :key), key, dict)",
         new="PL_existence_error3(ld, mk_sym(T, :value), key, dict)"),
    # ── pl-write.c $needs_quotes/1 ──
    dict(id="DICTREC-Q1 $needs_quotes/1 answers the opposite (aimed by dr100, dr101, dr104, dr105)", file=W, targets=TARGETS,
         old="    return !unquoted_atom(\n",
         new="    return unquoted_atom(\n"),
]
