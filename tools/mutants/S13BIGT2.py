# ORIGINAL: S13BIGT2's mutant list: the rows S13BIG3 (upstream 25ebf765d, the generational collector) left owing. Each id names the
# testset of test_s13bigt2_wb.jl that kills it. NOTHING was run when this list was written.
WB = "test/core_lang/test_s13bigt2_wb.jl"
TM = "test/core_lang/test_s13tgtm_gengc_wb.jl"
TN = "test/core_lang/test_s13tgtn_gengc_wb.jl"
DR = "test/core_lang/test_gc_driver.jl"
SP = "test/core_lang/test_g1gc_safe_points.jl"
TARGETS = [WB, TM, TN, DR, SP]


def m(id, file, old, new, targets=TARGETS):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('BT2-E1 early reset unbinds an old cell (KILL: a foreign frame\'s mark)', 'src/pl-gcwalk.jl',
      '            elseif !is_marked(_gc_get(ld, tard)) && !isOldCell(ld, tard)\n',
      '            elseif !is_marked(_gc_get(ld, tard))\n'),
    m('BT2-E2 early reset undoes a trailed assignment into an old cell (KILL: a trailed assignment)', 'src/pl-gcwalk.jl',
      '            elseif is_marked(_gc_get(ld, tard)) || isOldCell(ld, tard)\n',
      '            elseif is_marked(_gc_get(ld, tard))\n'),
    m('BT2-U1 Undo! leaves gen_bar above the global top (KILL: a foreign frame\'s mark)', 'src/pl-inline.jl',
      '    ld.gen_bar > ngtop && (ld.gen_bar = ngtop)  # if', '    nothing  # if'),
    m('BT2-V1 an old global variable value gets a term reference (KILL: gvars_to_term_refs)', 'src/pl-gcmark.jl',
      '_gc_is_global_ref(ld, w) && gc_new_term_ref!(ld, w)', 'gc_new_term_ref!(ld, w)'),
    m('BT2-A1 clean_attvar_chain cleans the old part too (KILL: clean_attvar_chain)', 'src/pl-gctrail.jl',
      '    while p > ld.gc.young_base ', '    while p > 0 '),
    m('BT2-S1 a minor collection is not counted (KILL: counted and traced)', 'src/pl-gc.jl',
      '    minor && (stats.totals.minor_collections += 1)\n', ''),
    m('BT2-S2 a minor collection is traced as a major one (KILL: counted and traced)', 'src/pl-gcdriver.jl',
      'minor ? GC_TRACE_MINOR_GC : GC_TRACE_GC,', 'GC_TRACE_GC,'),
    m('BT2-F1 no major collection is forced (KILL: tight=true)', 'src/pl-gcdriver.jl',
      '        (tight(ld, :global) != 0 || tight(ld, :trail) != 0)\n        ld.gc.force_major',
      '        false\n        ld.gc.force_major'),
    m('BT2-F2 a major collection is forced with room to spare (KILL: tight=false)', 'src/pl-gcdriver.jl',
      '        (tight(ld, :global) != 0 || tight(ld, :trail) != 0)\n        ld.gc.force_major',
      '        true\n        ld.gc.force_major'),
    m('BT2-K1 freeStacks! keeps the remembered set (KILL: freeStacks!)', 'src/pl-setup.jl',
      '    ld.gc.remembered = gc_remembered()   ', '    nothing   '),
    # the third run of the safe points' rows is the one that asks real programs; TM kills it for certain
    m('BT2-R1 the trail is not scanned for old-to-young pointers (KILL: TM; SP with its check on)', 'src/pl-gcdriver.jl',
      '        if 0 < p <= yb && gen_points_young(ld, p)\n', '        if false\n'),
]
