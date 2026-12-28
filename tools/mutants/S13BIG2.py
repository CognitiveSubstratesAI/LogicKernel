# ORIGINAL: the mutant list of S13BIG2, fa69b38e5 and bc07dc370 where S13TGTC's list has no row: what adds or erases a clause waits for the
# fills and keeps `last_erased`. Each id names the testset that kills it. NOTHING was run when this list was written.
WB = "test/db/test_sync1110_index.jl"
GO = "test/core_lang/test_s13big2_swipl.jl"
TARGETS = [WB, GO]
P = 'src/pl-proc.jl'
I = 'src/pl-index.jl'


def m(id, old, new, file=P):
    return dict(id=id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('BIG2-W1 the assert does not wait for the fills (KILL syx16)',
      '        waitIndexFills(gd, def)\n        if cl.last_clause === nothing\n', '        if cl.last_clause === nothing\n'),
    m('BIG2-W2 retract_clause does not wait for the fills (KILL syx16)',
      '        waitIndexFills(gd, def)\n        ATOMIC_OR(clause, Val(:flags), CL_ERASED)\n', '        ATOMIC_OR(clause, Val(:flags), CL_ERASED)\n'),
    m('BIG2-W3 clause GC cleans the indexes during a fill (KILL syx16)',
      '                gd === nothing || waitIndexFills(gd, def) ', '                nothing '),
    m('BIG2-W4 reconsult does not wait for the fills (KILL syx16)',
      '            waitIndexFills(gd, def)\n            PL_LOCK(gd, L_GENERATION)\n', '            PL_LOCK(gd, L_GENERATION)\n'),
    m('BIG2-W5 removeClausesPredicate does not wait for the fills (KILL syx16)',
      '\n    waitIndexFills(gd, def)\n    PL_LOCK(gd, L_GENERATION)\n', '\n    PL_LOCK(gd, L_GENERATION)\n'),
    m('BIG2-E1 retract_clause leaves last_erased (KILL syx5, syx16, g_all)',
      '        setLastErased(def, clause.generation_erased)\n', ''),
    m('BIG2-E2 reconsult leaves last_erased (KILL syx16, g_reload)',
      '                        setLastErased(def, update)\n                        deleted += 1\n', '                        deleted += 1\n'),
    m('BIG2-E3 removeClausesPredicate leaves last_erased (KILL syx16, g_unload)',
      '\n                setLastErased(def, update)\n                deleted += 1\n', '\n                deleted += 1\n'),
    m('BIG2-E4 no clause that is not erased is no clause (KILL syx7, g_all)',
      '        if no_visible_clause(clist, ctx)\n            return nothing\n        end\n', '        return nothing\n', file=I),
]
