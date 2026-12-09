# ORIGINAL: LEFTROWS15's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS15.py — the mutation battery of the pl-index.c / pl-fli.c functions LEFTROWS15 added: `$set_candidate_indexes/2`
# (pl_set_candidate_indexes2_va, src/pl-proc.jl) and sort_indexes! (src/pl-index.jl) in piece 1. Run ONCE, in CI (.github/workflows/mutation.yml;
# locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as LEFTROWS11.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `equivalent` and `targets`. Each id names the testset of the new test file that kills it (KILL). Verdicts: written by the battery, not yet
# run. The `old` strings are code-only substrings, each counted once in its file by chk2.py at write time (no Julia was run by the coding agent).
# TARGETS (audit D-0238): every test file that exercises the mutated code.
#   * the `$set_candidate_indexes` entry has no caller in src/ (unregistered): the new test file only.
#   * sort_indexes! is called by set_candidate_indexes!, which update_primary_index! calls for a MAYBEDEEP predicate: the kill row is in the
#     new file; test_jit.jl and test_index_swipl.jl run the JIT units that reach it. Every other test that runs a booted database reaches
#     it too (the boot's static predicates) and cannot kill it: sorting is the identity where candidate_indexes! already returns the
#     indexes sorted. They are not listed.
NEW = "test/db/test_index_leftrows15.jl"
TARGETS = [NEW]
SORT_TARGETS = [NEW, "test/db/test_jit.jl", "test/db/test_index_swipl.jl"]
P = "src/pl-proc.jl"
I = "src/pl-index.jl"
FLI = "src/pl-fli.jl"
DICT = "src/pl-dict.jl"
DICT_TARGETS = ["test/foreign/test_put_dict_leftrows15.jl"]
MUTANTS = [
    # sort_indexes!
    dict(id="LEFTROWS15-S1 sort_indexes! sorts by increasing speedup (KILL `sort_indexes!`)",
         file=I, targets=SORT_TARGETS,
         old="while j > 1 && cip[j - 1].speedup < ci.speedup",
         new="while j > 1 && cip[j - 1].speedup > ci.speedup"),
    dict(id="LEFTROWS15-S2 sort_indexes! moves equal speedups past each other: not stable (KILL `sort_indexes!`, the two 3s)",
         file=I, targets=SORT_TARGETS,
         old="while j > 1 && cip[j - 1].speedup < ci.speedup",
         new="while j > 1 && cip[j - 1].speedup <= ci.speedup"),
    dict(id="LEFTROWS15-S3 sort_indexes! leaves the last element where it is (KILL `sort_indexes!`)",
         file=I, targets=SORT_TARGETS,
         old="    for i in 2:count\n        ci = cip[i]",
         new="    for i in 2:(count - 1)\n        ci = cip[i]"),
    dict(id="LEFTROWS15-S4 sort_indexes! never moves an element to the first place (KILL `sort_indexes!`)",
         file=I, targets=SORT_TARGETS,
         old="while j > 1 && cip[j - 1].speedup < ci.speedup",
         new="while j > 2 && cip[j - 1].speedup < ci.speedup"),
    dict(id="LEFTROWS15-S5 sort_indexes! sorts the whole array, not its first `count` elements (KILL `sort_indexes!`, count 3 of 4)",
         file=I, targets=SORT_TARGETS,
         old="    for i in 2:count\n        ci = cip[i]",
         new="    for i in 2:length(cip)\n        ci = cip[i]"),
    dict(id="LEFTROWS15-S6 set_candidate_indexes! does not sort (KILL `a combination of two arguments, sorted by speedup`)",
         file=I, targets=SORT_TARGETS,
         old="        sort_indexes!(cip, max)\n        setIndexes!(def, clist, cip)",
         new="        setIndexes!(def, clist, cip)"),
    # $set_candidate_indexes/2
    dict(id="LEFTROWS15-P1 `$set_candidate_indexes` finds the procedure with GP_FIND: an undefined predicate fails (KILL `nothing worth an index`, nosuch/2)",
         file=P, targets=TARGETS,
         old="get_procedure(gd, ld, A1, GP_RESOLVE | GP_NAMEARITY)",
         new="get_procedure(gd, ld, A1, GP_FIND | GP_NAMEARITY)"),
    dict(id="LEFTROWS15-P2 `$set_candidate_indexes` accepts Max = -1 (KILL `errors`, the domain_error row)",
         file=P, targets=TARGETS,
         old="    if maxn < 0\n        PL_domain_error",
         new="    if maxn < -1\n        PL_domain_error"),
    dict(id="LEFTROWS15-P3 `$set_candidate_indexes` refuses Max = 0 (KILL `Max bounds the number of indexes`, e0/2)",
         file=P, targets=TARGETS,
         old="    if maxn < 0\n        PL_domain_error",
         new="    if maxn <= 0\n        PL_domain_error"),
    dict(id="LEFTROWS15-P4 `$set_candidate_indexes` names the wrong domain (KILL `errors`, the domain_error row)",
         file=P, targets=TARGETS,
         old='PL_domain_error(ld, "not_less_than_zero", A2)       # (A3 upstream',
         new='PL_domain_error(ld, "not_less_than_one", A2)       # (A3 upstream'),
    dict(id="LEFTROWS15-P5 `$set_candidate_indexes` names the predicate indicator as the culprit of the domain error (KILL `errors`, the -1)",
         file=P, targets=TARGETS,
         old='PL_domain_error(ld, "not_less_than_zero", A2)       # (A3 upstream',
         new='PL_domain_error(ld, "not_less_than_zero", A1)       # (A3 upstream'),
    dict(id="LEFTROWS15-P6 `$set_candidate_indexes` passes Max 1 whatever it was given (KILL `two single-argument indexes`, e/2 and c/3)",
         file=P, targets=TARGETS,
         old="set_candidate_indexes!(def, def.impl_clauses, maxn, true)",
         new="set_candidate_indexes!(def, def.impl_clauses, 1, true)"),
    dict(id="LEFTROWS15-P7 `$set_candidate_indexes` reads Max from the first argument (KILL every row)",
         file=P, targets=TARGETS,
         old="maxn = PL_get_integer_ex(ld, A2)",
         new="maxn = PL_get_integer_ex(ld, A1)"),
    dict(id="LEFTROWS15-P8 `$set_candidate_indexes` goes on after a Max that is no integer (KILL `errors`, Max = a)",
         file=P, targets=TARGETS,
         old="    maxn === nothing && return FFALSE\n    if maxn < 0",
         new="    maxn === nothing && (maxn = 10)\n    if maxn < 0"),
    dict(id="LEFTROWS15-P9 `$set_candidate_indexes` goes on after an unbound predicate indicator (KILL `errors`, instantiation_error)",
         file=P, targets=TARGETS,
         old="    proc === nothing && return FFALSE\n    def = proc.definition\n    maxn",
         new="    proc === nothing && (proc = lookupProcedure(mk_sym(T, :nosuch), 2, MODULE_user(gd)))\n    def = proc.definition\n    maxn"),
    dict(id="LEFTROWS15-P10 `$set_candidate_indexes` answers the opposite of what set_candidate_indexes! did (KILL `set_candidate_indexes: one hashed argument`)",
         file=P, targets=TARGETS,
         old="set_candidate_indexes!(def, def.impl_clauses, maxn, true) ? FTRUE : FFALSE",
         new="set_candidate_indexes!(def, def.impl_clauses, maxn, true) ? FFALSE : FTRUE"),
    # PL_put_bool, PL_put_dict (piece 2): test/foreign/test_put_dict_leftrows15.jl; no caller in src/ before piece 3's put_hints (which
    # is reached by test_index_leftrows15.jl: see the PUT_DICT_TARGETS below).
    dict(id="LEFTROWS15-B1 PL_put_bool puts the opposite atom (KILL `PL_put_bool`)",
         file=FLI, targets=DICT_TARGETS,
         old='PL_put_atom(ld, t, mk_sym(T, val ? Symbol("true") : Symbol("false")))',
         new='PL_put_atom(ld, t, mk_sym(T, val ? Symbol("false") : Symbol("true")))'),
    dict(id="LEFTROWS15-B2 PL_put_bool answers false (KILL `PL_put_bool`)",
         file=FLI, targets=DICT_TARGETS,
         old='Symbol("false")))\n    return true\nend',
         new='Symbol("false")))\n    return false\nend'),
    dict(id="LEFTROWS15-D1 PL_put_dict leaves the tag unbound whatever it was given (KILL `PL_put_dict: tag, pairs, ordered by the key word`)",
         file=DICT, targets=DICT_TARGETS,
         old="ld.gstack[p] = tag === nothing ? word(0) : _atom_word!(ld, tag)",
         new="ld.gstack[p] = word(0)"),
    dict(id="LEFTROWS15-D2 PL_put_dict gives every key the first value (KILL `PL_put_dict: tag, pairs, ordered by the key word`)",
         file=DICT, targets=DICT_TARGETS,
         old="_dict_link!(ld, p, -(values + i + 1))",
         new="_dict_link!(ld, p, -(values + 1))"),
    dict(id="LEFTROWS15-D3 PL_put_dict never makes an integer key (KILL `PL_put_dict: integer keys`)",
         file=DICT, targets=DICT_TARGETS,
         old="kw = _tagged_int_word(T, keys[i + 1])",
         new="kw = word(0)"),
    dict(id="LEFTROWS15-D4 PL_put_dict does not order the pairs nor looks for a duplicate (KILL `PL_put_dict: tag, pairs, ordered by the key word`)",
         file=DICT, targets=DICT_TARGETS,
         old="rc, dupl = dict_order(ld, p0)",
         new="rc, dupl = PL_DICT_TRUE, word(0)"),
    dict(id="LEFTROWS15-D5 PL_put_dict puts the dict although a key is duplicate (KILL `PL_put_dict: a duplicate key`)",
         file=DICT, targets=DICT_TARGETS,
         old="    Undo!(ld, m)                                            # gTop -= size\n",
         new="    ld.slots[t + 1] = consPtr(p0, TAG_COMPOUND | STG_GLOBAL)\n"),
    dict(id="LEFTROWS15-D6 PL_put_dict names no culprit in duplicate_key (KILL `PL_put_dict: a duplicate key`)",
         file=DICT, targets=DICT_TARGETS,
         old="ld.slots[ex + 1] = dupl                                 # *valTermRef(t) = dupl",
         new="ld.slots[ex + 1] = word(0)                               # *valTermRef(t) = dupl"),
    dict(id="LEFTROWS15-D7 PL_put_dict drops the last pair's value and key (KILL `PL_put_dict: tag, pairs, ordered by the key word`)",
         file=DICT, targets=DICT_TARGETS,
         old="    for i in 0:(len - 1)\n        _dict_link!(ld, p, -(values + i + 1))",
         new="    for i in 0:(len - 2)\n        _dict_link!(ld, p, -(values + i + 1))"),
    dict(id="LEFTROWS15-D8 PL_put_dict answers false for a good dict (KILL `PL_put_dict: tag, pairs, ordered by the key word`)",
         file=DICT, targets=DICT_TARGETS,
         old="consPtr(p0, TAG_COMPOUND | STG_GLOBAL)    # setHandle(t, consCompound(p0))\n        return true",
         new="consPtr(p0, TAG_COMPOUND | STG_GLOBAL)    # setHandle(t, consCompound(p0))\n        return false"),
]
