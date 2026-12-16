# ORIGINAL: TBP's mutant list, a kernel-only file (a battery has no upstream text).
# tools/mutants/TBP.py: the mutation battery of TBP (the branches of `'$trie_property'/2` that read a trie's compiled clause or IDG node):
# src/pl-trie.jl `pl_trie_property2_va` (compiled_size, invalidated, reevaluated, idg_affected_count, idg_dependent_count, idg_size) and
# `sizeofTablePP`; src/pl-incl.jl `SIZEOF_TABLE`, `SIZEOF_KVS`, `SIZEOF_SYMBOL`, `SIZEOF_IDG_NODE`.
# NOT RUN (written edit-only on wip/tbp, 2026-11-14, nothing compiled): every KILL below is read off the rows of the file TP.
# KILL ROWS: TP = test/core_lang/test_trie_property_idg_swipl.jl: the cases tp01 (after the first evaluation: counters 0, edge counts, sizes 80/136),
#   tp02 (after `assertz(tp_d(2))`: invalidated 1), tp03 (after the re-evaluation: reevaluated 1, compiled_size an integer), tp04 (a plain trie: the
#   four IDG branches fail, compiled_size fails until the trie is compiled), tp05 (a monotonic chain: idg_size 248 = 80 + 24 + 144) and the testset
#   `sizeofTablePP` (the modelled capacity: 144 for up to two entries, 208 for three; `struct kvs` has 48 bytes at swipl-devel af9e2e7e, 40 at the pin: TAG1 C9).
# EQUIVALENT: none. TBP-E1 was declared one (the number of `compiled_size` as a machine size, pinned only as "an integer > 0"); the audit ruled it a KILL
#   row (D-1028 (2)): the kernel's number is deterministic and the mutant moves it by the factor 8; the row tp06 pins it (swipl's 192 in a comment).
# TARGETS (audit D-0238): TH = test/core_lang/test_htable.jl for TBP-K1..K3 (`sizeofTable` reads the three constants); TP for every mutant; TG (the trie rows that call `'$trie_property'/2`) and TZ (`compiled_size` of the answer-discard rows)
#   for the property function; the tabling rows that read the IDG sizes (`'$idg_thread_summary'/3`, the pools) for SIZEOF_IDG_NODE.
TP = "test/core_lang/test_trie_property_idg_swipl.jl"
TG = "test/core_lang/test_trie_gen_swipl.jl"
TZ = "test/core_lang/test_tabling_answer_discard_upstream_swipl.jl"
TAB_IDG = "test/core_lang/test_tabling_idg_swipl.jl"
TST = "test/core_lang/test_tabling_table_statistics_upstream_swipl.jl"
TH = "test/core_lang/test_htable.jl"
TARGETS = [TP, TG, TZ, TAB_IDG, TST, TH]
TR = "src/pl-trie.jl"
INC = "src/pl-incl.jl"
MUTANTS = [
    dict(id='TBP-C1 compiled_size answers 0 for a trie with a clause (KILL TP tp03: the answer tries are compiled, the property must be an integer > 0; tp04 after trie_gen_compiled)',
         file=TR, targets=[TP, TG, TZ],
         old='PL_unify_int64(ld, arg, 8 * sizeofClause(length(cref.clause.codes)))',
         new='PL_unify_int64(ld, arg, 0)'),
    dict(id='TBP-C2 compiled_size fails again, the `if` never taken (KILL TP tp03 and tp04: `none` where the pin has an integer)',
         file=TR, targets=[TP, TG, TZ],
         old='        if (cref = tr.clause_cref) !== nothing          # (dbref = trie->clause) && (cref = clause_clref(dbref))\n',
         new='        if false          # (dbref = trie->clause) && (cref = clause_clref(dbref))\n'),
    dict(id="TBP-E1 compiled_size counts positions, not bytes (KILL TP tp06, test_trie_property_idg_swipl.jl:162-163: the tp04 trie's exact compiled_size is the kernel's own 8 * sizeofClause(n); the mutant answers sizeofClause(n), one eighth; swipl answers 192, a DIVERGES of pl_trie_property2_va, src/pl-trie.jl:3253)",
         file=TR, targets=[TP, TG, TZ],
         old='PL_unify_int64(ld, arg, 8 * sizeofClause(length(cref.clause.codes)))',
         new='PL_unify_int64(ld, arg, sizeofClause(length(cref.clause.codes)))'),
    dict(id='TBP-I1 invalidated reads the reevaluated counter (KILL TP tp02: the pin is invalidated 1, reevaluated 0)',
         file=TR, targets=[TP, TG, TZ],
         old='return PL_unify_int64(ld, arg, idg.stats_invalidated) ? FTRUE : FFALSE\n',
         new='return PL_unify_int64(ld, arg, idg.stats_reevaluated) ? FTRUE : FFALSE\n'),
    dict(id='TBP-I2 reevaluated reads the invalidated counter (KILL TP tp02: reevaluated is 0 where invalidated is 1; tp03 the dynamic node d: 0 against 1)',
         file=TR, targets=[TP, TG, TZ],
         old='return PL_unify_int64(ld, arg, idg.stats_reevaluated) ? FTRUE : FFALSE\n',
         new='return PL_unify_int64(ld, arg, idg.stats_invalidated) ? FTRUE : FFALSE\n'),
    dict(id='TBP-I3 invalidated fails again (KILL TP tp01: `none` where the pin is 0)',
         file=TR, targets=[TP, TG, TZ],
         old='return PL_unify_int64(ld, arg, idg.stats_invalidated) ? FTRUE : FFALSE\n',
         new='return FFALSE\n'),
    dict(id='TBP-I4 reevaluated fails again (KILL TP tp01: `none` where the pin is 0)',
         file=TR, targets=[TP, TG, TZ],
         old='return PL_unify_int64(ld, arg, idg.stats_reevaluated) ? FTRUE : FFALSE\n',
         new='return FFALSE\n'),
    dict(id='TBP-I5 invalidated drops its IDG guard (KILL TP tp04: a plain trie has no IDG node, the property must fail, not raise)',
         file=TR, targets=[TP, TG, TZ],
         old='elseif name == sym_key(mk_sym(T, :invalidated)) && (idg = tr.IDG) !== nothing\n',
         new='elseif name == sym_key(mk_sym(T, :invalidated))\n'),
    dict(id='TBP-A1 idg_affected_count answers the dependent count (KILL TP tp01: q has 1 affected and 1 dependent, t 0 and 3, p 2 and 1)',
         file=TR, targets=[TP, TG, TZ],
         old='idg_set_size(idg.affected)) ? FTRUE : FFALSE',
         new='idg_set_size(idg.dependent)) ? FTRUE : FFALSE'),
    dict(id='TBP-A2 idg_dependent_count answers the affected count (KILL TP tp01: t has 3 dependents and 0 affected)',
         file=TR, targets=[TP, TG, TZ],
         old='idg_set_size(idg.dependent)) ? FTRUE : FFALSE',
         new='idg_set_size(idg.affected)) ? FTRUE : FFALSE'),
    dict(id='TBP-A3 idg_affected_count fails again (KILL TP tp01: `none` where the pin is a count)',
         file=TR, targets=[TP, TG, TZ],
         old='            return PL_unify_int64(ld, arg, idg_set_size(idg.affected)) ? FTRUE : FFALSE\n',
         new='            return FFALSE\n'),
    dict(id='TBP-A4 idg_dependent_count fails again (KILL TP tp01: `none` where the pin is a count)',
         file=TR, targets=[TP, TG, TZ],
         old='            return PL_unify_int64(ld, arg, idg_set_size(idg.dependent)) ? FTRUE : FFALSE\n',
         new='            return FFALSE\n'),
    dict(id='TBP-S1 idg_size does not start from sizeof(idg_node) (KILL TP tp01: 0 and 56 where the pins are 80 and 136)',
         file=TR, targets=[TP, TG, TZ],
         old='size = SIZEOF_IDG_NODE ',
         new='size = 0 '),
    dict(id='TBP-S2 idg_size omits the size of the affected set (KILL TP tp01 p and d: two affected nodes make a block, 136 against 80)',
         file=TR, targets=[TP, TG, TZ],
         old='            size += idg_set_sizeof(idg.affected)\n',
         new=''),
    dict(id='TBP-S3 idg_size omits the size of the dependent set (KILL TP tp01 t: three dependents make a block, 136 against 80)',
         file=TR, targets=[TP, TG, TZ],
         old='            size += idg_set_sizeof(idg.dependent)\n',
         new=''),
    dict(id='TBP-S4 idg_size omits sizeof(idg_mono) (KILL TP tp05 p: 224 against 248)',
         file=TR, targets=[TP, TG, TZ],
         old='size += SIZEOF_IDG_MONO ',
         new='size += 0 '),
    dict(id='TBP-S5 idg_size omits the table of the mono dependencies (KILL TP tp05 p: 104 against 248)',
         file=TR, targets=[TP, TG, TZ],
         old='size += sizeofTablePP(mdeps) ',
         new='size += 0 '),
    dict(id='TBP-S6 idg_size fails again (KILL TP tp01: `none` where the pin is 80)',
         file=TR, targets=[TP, TG, TZ],
         old='            return PL_unify_int64(ld, arg, size) ? FTRUE : FFALSE\n',
         new='            return FFALSE\n'),
    dict(id='TBP-T1 sizeofTablePP starts from eight slots (KILL TP testset sizeofTablePP: 144 is pinned for up to two entries; tp05 p: 312 against 248)',
         file=TR, targets=[TP],
         old='    len = 4\n',
         new='    len = 8\n'),
    dict(id='TBP-T2 sizeofTablePP doubles at half full (`>=`) (KILL TP testset sizeofTablePP: two entries must stay 144)',
         file=TR, targets=[TP],
         old='while 2 * length(ht) > len\n',
         new='while 2 * length(ht) >= len\n'),
    dict(id='TBP-T3 sizeofTablePP quadruples (KILL TP testset sizeofTablePP: three entries must be 208)',
         file=TR, targets=[TP],
         old='        len <<= 1\n',
         new='        len <<= 2\n'),
    dict(id='TBP-T4 sizeofTablePP counts one symbol (KILL TP testset sizeofTablePP and tp05)',
         file=TR, targets=[TP],
         old='SIZEOF_KVS + len * SIZEOF_SYMBOL',
         new='SIZEOF_KVS + SIZEOF_SYMBOL'),
    dict(id='TBP-K1 SIZEOF_TABLE is 33 (KILL TP testset sizeofTablePP: the constant and 144)',
         file=INC, targets=[TP, TH],
         old='const SIZEOF_TABLE = 32\n',
         new='const SIZEOF_TABLE = 33\n'),
    dict(id='TBP-K2 SIZEOF_KVS is 41 (KILL TP testset sizeofTablePP; TH `SIZEOF_KVS == 48`, `sizeofTable == 32 + 48 + 256`)',
         file=INC, targets=[TP, TH],
         old='const SIZEOF_KVS = 48\n',
         new='const SIZEOF_KVS = 41\n'),
    dict(id='TBP-K3 SIZEOF_SYMBOL is 17 (KILL TP testset sizeofTablePP and tp05)',
         file=INC, targets=[TP, TH],
         old='const SIZEOF_SYMBOL = 16\n',
         new='const SIZEOF_SYMBOL = 17\n'),
    dict(id='TBP-K4 SIZEOF_IDG_NODE is 81 (KILL TP tp01: idg_size 81 and 137)',
         file=INC, targets=[TP, TAB_IDG, TST],
         old='const SIZEOF_IDG_NODE = 80\n',
         new='const SIZEOF_IDG_NODE = 81\n'),
]

# TAB1 GATE: the files of evidence/TAB1/tab1_late.md are not in the gate tree (they stay on wip/tab1-late, each with the line it waits for): a target that is not in the tree makes the
# Baseline job fail (`exit notest`), so they are dropped from TARGETS and from every mutant's `targets`. A mutant whose kill row
# lived only in such a file keeps the remaining targets and shows in the verdict table as it is (survivor or caught).
# Remove this block when the late files return to the gate.
_TAB1_LATE = [
    "test/core_lang/test_tabling_answer_discard_upstream_swipl.jl",
    "test/core_lang/test_tabling_supervisor_upstream_swipl.jl",
    "test/core_lang/test_tabling_trie_children_upstream_swipl.jl",
    "test/core_lang/test_tabling_trie_index_upstream_swipl.jl",
    "test/core_lang/test_tabling_trie_upstream_swipl.jl",
    "test/core_lang/test_tabling_table_statistics_upstream_swipl.jl",
    "test/core_lang/test_tabling_tabling_upstream_b_swipl.jl",
    "test/core_lang/test_tabling_trie_attvars_upstream_swipl.jl",
    "test/core_lang/test_tabling_incr_dyn_nodes_upstream_swipl.jl",
    "test/core_lang/test_transaction_swipl.jl",
]
TARGETS = [_t for _t in TARGETS if _t not in _TAB1_LATE]
for _m in MUTANTS:
    _m["targets"] = [_t for _t in _m.get("targets", TARGETS) if _t not in _TAB1_LATE] or list(TARGETS)
