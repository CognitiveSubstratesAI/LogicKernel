# ORIGINAL: S13PROP1's mutant list: no swipl-devel counterpart.
# Mutation battery of three rows: the `indexed(L)` property (src/pl-dict.jl, src/pl-proc.jl, src/pl-index.jl), dict clauses of a state file
# and spy points. Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION, none observed.
PR1 = "test/core_lang/test_pr1_swipl.jl"
IX = [PR1, "test/db/test_index_swipl.jl", "test/db/test_index_leftrows15.jl", "test/db/test_jit.jl"]
QLF = ["test/core_lang/test_qlfb.jl", "test/core_lang/test_qlfb9_load.jl", "test/core_lang/test_indgap1.jl", "test/files/test_qlf_swipl.jl"]
SPY = [PR1, "test/core_lang/test_comp_p1_swipl.jl", "test/core_lang/test_context_module_swipl.jl", "test/core_lang/test_cleanup_swipl.jl"]
TARGETS = [
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_comp_p1_swipl.jl",
    "test/core_lang/test_context_module_swipl.jl",
    "test/core_lang/test_cleanup_swipl.jl",
    "test/core_lang/test_qlfb.jl",
    "test/core_lang/test_qlfb9_load.jl",
    "test/core_lang/test_indgap1.jl",
    "test/files/test_qlf_swipl.jl",
    "test/db/test_index_swipl.jl",
    "test/db/test_index_leftrows15.jl",
    "test/db/test_jit.jl",
]
MUTANTS = [
    dict(id="S13PROP1-SP1 spy takes the defining lookup (KILL `pr130`: permission error on a system predicate)", file="src/pl-proc.jl", targets=SPY,
         old="        gd, ld, pred, (att & SPY_ME) != 0 ? GP_RESOLVE : GP_DEFINE | GP_NAMEARITY\n",
         new="        gd, ld, pred, GP_DEFINE | GP_NAMEARITY\n"),
    dict(id="S13PROP1-Q1 the dicts of a loaded clause are not re-sorted (KILL the resort row of test_qlfb9_load)", file="src/pl-qlf.jl", targets=QLF,
         old="                    resortDictsInClause(ld, clause) || outOfCore()\n",
         new="                    true || outOfCore()\n"),
    dict(id="S13PROP1-Q2 a dict functor is not counted (KILL `has_dicts == 1`)", file="src/pl-qlf.jl", targets=QLF,
         old="            b.has_dicts += 1\n", new="            b.has_dicts += 0\n"),
    dict(id="S13PROP1-IX1 the indexed key fails (KILL `pr128`)", file="src/pl-proc.jl", targets=IX,
         old="        return unify_index_pattern(ld, idef, value) ? FTRUE : FFALSE\n",
         new="        return FFALSE\n"),
    dict(id="S13PROP1-IX2 the list key is inverted (KILL `pr128`)", file="src/pl-dict.jl", targets=IX,
         old="        PL_unify_bool(ld, values + 4, ip.list) &&\n",
         new="        PL_unify_bool(ld, values + 4, !ip.list) &&\n"),
    dict(id="S13PROP1-IX3 the size is not the index's (KILL `pr128`)", file="src/pl-index.jl", targets=IX,
         old="ci.entries !== nothing, collisionCount(ci), sizeofClauseIndex(ci)\n",
         new="ci.entries !== nothing, collisionCount(ci), 0\n"),
    dict(id="S13PROP1-IX4 a predicate without index succeeds (KILL `pr129`)", file="src/pl-dict.jl", targets=IX,
         old="    props === nothing && return false\n",
         new="    props === nothing && return true\n"),
]
