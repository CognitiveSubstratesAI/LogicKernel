# ORIGINAL: one row on `sweep_global_mark` (src/pl-gcsweep.jl; upstream's pl-gc.c sweep_global_mark) by itself: the scan below a height steps
# OVER a garbage variable cell (a zero word) and stops only at a marked cell or at the non-zero filler of an earlier scan. The chains and the
# fillers are internal to the collector, so no row consults swipl.
# test/core_lang/test_gc_sweep_filler.jl — the chains of a whole sweep are test/core_lang/test_gc_sweep.jl's.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

@testset "a garbage variable cell (word 0) below a height is not taken for a filler" begin
    ld = _RDB_unbooted().ld                                     # no boot: it runs whole collections of the code under test
    LK.PL_open_foreign_frame(ld)
    tr = LK.PL_new_term_refs(ld, 2)
    live = LK.allocGlobalCells!(ld, 1)
    garbage = LK.allocGlobalCells!(ld, 1)                       # the cell the height names
    ld.gstack[live] = LK.set_marked(LK._atom_word!(ld, _rs("live")))
    ld.gstack[garbage] = UInt64(0)
    ld.slots[tr + 1] = LK.makeRefG(garbage)                     # a saved bar whose cell is that garbage cell
    @test garbage == live + 1 && ld.gc.young_base == 0 && tr != 0

    st = LK.gc_mark_counts()
    sw = LK.gc_sweep_counts()
    LK.sweep_frozen_bar(ld, st, sw, tr)

    @test st.needs_relocation == 1                              # the new height names a cell, so it is chained
    @test sw.alien_relocations == 1
    head = ld.gstack[live]
    @test LK.is_first(head) && LK._gcs_unptr(head) == -(tr + 1) # the chain of the live cell leads to the saved bar
    @test ld.gstack[garbage] == LK.consTagged(live, LK.TAGEX_VAR)   # the region skipped holds the filler of the new height
end
