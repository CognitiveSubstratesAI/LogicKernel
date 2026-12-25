# ORIGINAL: S13LV1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LV1.py - unbound local variables: words, bind, trail, undo, unify, order (src/pl-inline.jl, src/pl-attvar.jl,
# src/pl-prims.jl, src/pl-wam.jl, src/pl-fli.jl, src/pl-write.jl). Format: tools/mutate_drive.py's. UNTESTED, nothing compiled.
# TARGETS (audit D-0238): the step's own file reaches every slot arm; test_s13lv5_swipl.jl reaches slots that B_VOID and L_VOID leave
# unbound; the other files run the global arms of the same functions.
# NOT LISTED: `Undo!`'s undo-list test without the stack code (a slot whose number is `ld.undo_list`): no row builds that slot.
T = [
    "test/core_lang/test_s13lv1_wb.jl",
    "test/core_lang/test_s13lv5_swipl.jl",
    "test/core_lang/test_unify_cells.jl",
    "test/core_lang/test_trail_words.jl",
    "test/core_lang/test_compare_cells.jl",
    "test/core_lang/test_slot_words.jl",
]
TARGETS = T
IN, AT, PR = "src/pl-inline.jl", "src/pl-attvar.jl", "src/pl-prims.jl"
FL, WR = "src/pl-fli.jl", "src/pl-write.jl"
LB = "@inline _loc_before(a::Int, b::Int)::Bool = b > 0 ? 0 < a < b : (a > 0 || a > b)"
LBH = "@inline _loc_before(a::Int, b::Int)::Bool = "
MUTANTS = [
    dict(id="S13LV1-O1 the order helper turned round", file=IN, targets=T, old=LB, new=LBH + "a > 0 ? 0 < b < a : (b > 0 || b > a)"),
    dict(id="S13LV1-O2 the order is the raw compare of signed locations", file=IN, targets=T, old=LB, new=LBH + "a < b"),
    dict(id="S13LV1-O3 two slots in the wrong order", file=IN, targets=T, old=LB, new=LBH + "b > 0 ? 0 < a < b : (a > 0 || a < b)"),
    dict(id="S13LV1-B1 a slot binding is not trailed", file=AT, targets=T,
         old="    _trail_push!(ld, _trail_addr(-p, TRAIL_LOCAL))  # trail_ptr(p)\n", new=""),
    dict(id="S13LV1-B2 a slot binding is trailed as a global cell", file=AT, targets=T,
         old="_trail_addr(-p, TRAIL_LOCAL))  # trail_ptr(p)", new="_trail_addr(-p, TRAIL_GLOBAL))  # trail_ptr(p)"),
    dict(id="S13LV1-B3 an older global cell is not trailed", file=AT, targets=T,
         old="        _trail_push!(ld, _trail_addr(p, TRAIL_GLOBAL))  # p < LD->mark_bar: trail_ptr(p)\n", new=""),
    dict(id="S13LV1-U1 undo leaves a slot bound", file=IN, targets=T,
         old="        ld.slots[_trail_pos(e)] = word(0)   # setVar(*p), p >= lBase\n", new="        nothing\n"),
    dict(id="S13LV1-U2 undo leaves an assigned slot", file=IN, targets=T,
         old="        ld.slots[_trail_pos(a)] = old\n", new="        nothing\n"),
    dict(id="S13LV1-A1 an assignment's entry names the global stack", file=IN, targets=T,
         old="_trail_addr(loc, TRAIL_GLOBAL) : _trail_addr(-loc, TRAIL_LOCAL)",
         new="_trail_addr(loc, TRAIL_GLOBAL) : _trail_addr(-loc, TRAIL_GLOBAL)"),
    dict(id="S13LV1-V1 two local variables: the second is not bound to the fresh cell", file=PR, targets=T,
         old="                _bind_const!(ld, p2, makeRefG(v))   # Trail(t2, makeRefG(v))\n", new=""),
    dict(id="S13LV1-V2 two local variables: no fresh cell", file=PR, targets=T,
         old="            if p1 < 0                               # if ( t1 > lBase ): both local",
         new="            if false                                # if ( t1 > lBase ): both local"),
    dict(id="S13LV1-L1 linkValI into a slot leaves the variable local", file=IN, targets=T,
         old="        ld.slots[to] = makeRefG(globaliseVar!(ld, from))", new="        ld.slots[to] = w"),
    dict(id="S13LV1-L2 linkValI into a cell copies the unbound word", file=IN, targets=T,
         old="        ld.gstack[p] = makeRefG(globaliseVar!(ld, i))", new="        ld.gstack[p] = w"),
    dict(id="S13LV1-L3 B_ARGVAR leaves the argument cell's old word", file=IN, targets=T,
         old="        ld.gstack[p] = word(0)                          #   setVar(*ARGP)\n", new=""),
    dict(id="S13LV1-L4 linkValNoG globalises", file=FL, targets=T,
         old="    loc[1] == DU_CELL && loc[3] < 0 && return loc[2]        # needsRef(w), p > lBase: return w\n", new=""),
    dict(id="S13LV1-G1 globalizeTermRef leaves the variable local", file=FL, targets=T,
         old="    isVar(ld.slots[t + 1]) && globaliseVar!(ld, t + 1)", new="    false && globaliseVar!(ld, t + 1)"),
    dict(id="S13LV1-N1 a slot is named by an even number", file=WR, targets=T,
         old="        (-p - 1) * 2 + 1 ", new="        (-p - 1) * 2 "),
]
