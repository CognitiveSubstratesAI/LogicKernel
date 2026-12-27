# ORIGINAL: S13LV4's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LV4.py - unbound local variables: the collector's side (src/pl-gc*.jl). Format: tools/mutate_drive.py's. UNTESTED,
# nothing compiled.
# TARGETS (audit D-0238): no instruction trails a slot yet, so only the step's own file reaches the local arms; the two rows on the
# trail's tag also name test_gc_trail.jl, which tags a slot by hand. The older rows of these functions are in G1GC1, G1GC3 and G1GC4.
T = ["test/core_lang/test_s13lv4_wb.jl"]
GT = "test/core_lang/test_gc_trail.jl"
TARGETS = T + [GT]
IN, GC, MA, WK, TR = "src/pl-inline.jl", "src/pl-gc.jl", "src/pl-gcmark.jl", "src/pl-gcwalk.jl", "src/pl-gctrail.jl"
MUTANTS = [
    dict(id="S13LV4-L1 _trail_loc gives a slot as a global position", file=IN, targets=T,
         old="_trail_pos(e) : -_trail_pos(e)\n", new="_trail_pos(e) : _trail_pos(e)\n"),
    dict(id="S13LV4-T1 untag_trail turns a slot into a global cell", file=TR, targets=TARGETS,
         old="        return _trail_addr(p, TRAIL_LOCAL)\n", new="        return _trail_addr(p, TRAIL_GLOBAL)\n"),
    dict(id="S13LV4-T2 tag_trail tags a slot as a global cell", file=TR, targets=TARGETS,
         old="== TRAIL_LOCAL ? STG_LOCAL : STG_GLOBAL", new="== TRAIL_LOCAL ? STG_GLOBAL : STG_GLOBAL"),
    dict(id="S13LV4-E1 early reset: a variable at `top` is not dropped", file=WK, targets=T,
         old="            if !_loc_before(tard, top)                  #", new="            if false                  #"),
    dict(id="S13LV4-E2 early reset: a variable exactly at `top` counts as below it", file=WK, targets=T,
         old="            if !_loc_before(tard, top)                  #", new="            if _loc_before(top, tard)                  #"),
    dict(id="S13LV4-E3 early reset: an assignment at `top` is not dropped", file=WK, targets=T,
         old="            if !_loc_before(tard, top) || tard > gk ", new="            if tard > gk "),
    dict(id="S13LV4-F1 mark_foreign_frame: no slot is above `top`", file=MA, targets=T,
         old="early_reset_vars(ld, st, f.mark, -(f.base + 1), te)", new="early_reset_vars(ld, st, f.mark, typemin(Int), te)"),
    dict(id="S13LV4-C1 a clause choice: `top` is the last argument", file=WK, targets=T,
         old="        top = -(argFrameP(fr.base, fr.predicate.arity) + 1) ", new="        top = -argFrameP(fr.base, fr.predicate.arity) "),
    dict(id="S13LV4-C2 a clause choice: `top` is one slot too high", file=WK, targets=T,
         old="        top = -(argFrameP(fr.base, fr.predicate.arity) + 1) ", new="        top = -(argFrameP(fr.base, fr.predicate.arity) + 2) "),
    dict(id="S13LV4-C3 another choice: `top` is one slot too high", file=WK, targets=T,
         old="        top = -(ch.base + 1) ", new="        top = -(ch.base + 2) "),
    dict(id="S13LV4-M1 mark_local_variable: the referring slot is not marked", file=MA, targets=T,
         old="        _gc_set!(ld, a, set_marked(w))                  # ldomark(p)\n        w = ", new="        w = "),
    dict(id="S13LV4-M2 mark_local_variable: a marked slot is marked again", file=MA, targets=T,
         old="        is_marked(w) && return nothing                  # if ( is_marked(p2) ) return\n", new=""),
    dict(id="S13LV4-K1 the checker takes any slot number", file=GC, targets=T,
         old="                if p < 1 || p > length(ld.slots)\n", new="                if false\n"),
    dict(id="S13LV4-K2 the checker refuses the last slot", file=GC, targets=T,
         old="                if p < 1 || p > length(ld.slots)\n", new="                if p < 1 || p >= length(ld.slots)\n"),
    dict(id="S13LV4-K3 the checker compares a saved value with a slot number", file=GC, targets=T,
         old="&& p <= _trail_loc(tr[i - 1])\n", new="&& p <= _trail_pos(tr[i - 1])\n"),
]
