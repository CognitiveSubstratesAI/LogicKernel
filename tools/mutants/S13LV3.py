# ORIGINAL: S13LV3's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LV3.py - unbound local variables in the built-ins and the C-interface functions (src/pl-prims.jl, src/pl-fli.jl,
# src/pl-cont.jl, src/pl-gvar.jl, src/pl-attvar.jl). Format: tools/mutate_drive.py's. UNTESTED, nothing compiled.
# TARGETS (audit D-0238): the step's own file reaches every slot arm; test_s13lv5_swipl.jl reaches slots that B_VOID and L_VOID leave
# unbound; the other files run the global arms of the same functions.
# NOT LISTED, no row can tell them apart while no global cell refers to a slot:
#   * `p1 > 0 &&` / `p2 > 0 &&` before `var_occurs_in_cells` (src/pl-prims.jl `unify_with_occurs_check_cells`): the walk never meets a
#     negative location, so it answers false for a slot as well; the test only saves the walk;
#   * `_trail_loc` and `q == 0` in that function's trail loop: two bound terms are unified there, whose variables are global cells;
#   * unifiable's `_trail_stack(e) == TRAIL_GLOBAL`: an assertion (a variable argument returned earlier).
T = [
    "test/core_lang/test_s13lv3_wb.jl",
    "test/core_lang/test_s13lv5_swipl.jl",
    "test/core_lang/test_s13lv1_wb.jl",
    "test/core_lang/test_occurs_cells.jl",
    "test/core_lang/test_unifiable_cells.jl",
    "test/core_lang/test_attvar_wakeup.jl",
    "test/core_lang/test_fli_words.jl",
    "test/core_lang/test_cont_run_swipl.jl",
    "test/core_lang/test_g1d_swipl.jl",
]
TARGETS = T
IN, AT, PR = "src/pl-inline.jl", "src/pl-attvar.jl", "src/pl-prims.jl"
FL, CO, GV = "src/pl-fli.jl", "src/pl-cont.jl", "src/pl-gvar.jl"
MUTANTS = [
    dict(id="S13LV3-H1 a slot's entry is read as a global position", file=IN, targets=T,
         old="    _trail_stack(e) == TRAIL_GLOBAL ? _trail_pos(e) : -_trail_pos(e)\n", new="    _trail_pos(e)\n"),
    dict(id="S13LV3-H2 a word for a slot is not stored", file=IN, targets=T,
         old="        ld.slots[-loc] = w\n", new="        nothing\n"),
    dict(id="S13LV3-P1 unify_vp compares the signed locations", file=PR, targets=T,
         old="        if _loc_before(v, vp)                               # if ( val < vp )\n",
         new="        if v < vp                                           # if ( val < vp )\n"),
    dict(id="S13LV3-P2 unify_vp leaves the local variable unbound", file=PR, targets=T,
         old="            _bind_const!(ld, v, makeRefG(vp))               # Trail(val, makeRefG(vp))\n", new=""),
    dict(id="S13LV3-P3 unifiable globalises the variable apart from its cell", file=PR, targets=T,
         old="    _cell_link_lower!(ld, p + 4, t1 + 1) ", new="    _cell_link!(ld, p + 4, t1 + 1) "),
    dict(id="S13LV3-P4 unifiable's restore clears an address entry's global cell", file=PR, targets=T,
         old="        _untrail!(ld, e)                                      # else setVar(*p)\n",
         new="        ld.gstack[_trail_pos(e)] = word(0)\n"),
    dict(id="S13LV3-F1 bindConsVal compares the signed locations", file=FL, targets=T,
         old="    if k == DU_CELL && _loc_before(to, q) ", new="    if k == DU_CELL && to < q "),
    dict(id="S13LV3-F2 bindConsVal trails the variable", file=FL, targets=T,
         old="        _loc_store!(ld, q, makeRefG(to))                    # *p = makeRefG(to)\n",
         new="        _bind_const!(ld, q, makeRefG(to))\n"),
    dict(id="S13LV3-C1 put_environment gives a local variable a cell of its own", file=CO, targets=T,
         old="            if k == DU_CELL && q < 0 ", new="            if false "),
    dict(id="S13LV3-C2 put_environment does not trail the slot", file=CO, targets=T,
         old="                _bind_const!(ld, q, makeRefG(p))                #   LTrail(vp); *vp = makeRefG(p)\n",
         new="                _loc_store!(ld, q, makeRefG(p))\n"),
    dict(id="S13LV3-G1 b_setval stores a reference made from the slot's number", file=GV, targets=T,
         old="        w = makeRefG(q > 0 ? q : globaliseVar!(ld, -q)) ", new="        w = makeRefG(q > 0 ? q : -q) "),
    dict(id="S13LV3-A1 put_attr globalises the value after the attributed variable", file=AT, targets=T,
         old="    if vp[1] == DU_CELL && vp[3] < 0 ", new="    if false "),
    dict(id="S13LV3-A2 $suspend globalises the goal variable", file=AT, targets=T,
         old="        ld.gstack[t + 2] = linkValNoG(ld, -(A3 + 1)) ", new="        ld.gstack[t + 2] = linkValG(ld, -(A3 + 1)) "),
    dict(id="S13LV3-A3 scan_trail marks the global cell of the slot's number", file=AT, targets=T,
         old="            p = _trail_loc(ld.trail[te])\n", new="            p = _trail_pos(ld.trail[te])\n"),
    dict(id="S13LV3-A4 scan_trail does not clear the mark", file=AT, targets=T,
         old="                _loc_store!(ld, p, _loc_word(ld, p) & ~MARK_MASK) ",
         new="                _loc_store!(ld, p, _loc_word(ld, p)) "),
    dict(id="S13LV3-P5 term_variables_to_termv walks a local root as a global cell", file=PR, targets=T,
         old="""    if k == DU_CELL && p < 0                                # canBind(w), p on the local stack
        (flags & TV_ATTVAR) != 0 && return (0, v0)          # (flags&TV_ATTVAR) && !isAttVar(w)
        maxcount < 1 && return (1, v0)                      # if ( ++count > maxcount ) return count
        _new_term_ref_word!""",
         new="""    if k == DU_CELL && false                                # canBind(w), p on the local stack
        (flags & TV_ATTVAR) != 0 && return (0, v0)          # (flags&TV_ATTVAR) && !isAttVar(w)
        maxcount < 1 && return (1, v0)                      # if ( ++count > maxcount ) return count
        _new_term_ref_word!"""),
    dict(id="S13LV3-P6 the singleton/shared walk takes a local root for a global cell", file=PR, targets=T,
         old="""    if k == DU_CELL && p < 0                                # canBind(w), p on the local stack
        (flags & TV_ATTVAR) != 0 && return (0, v0)          # (flags&TV_ATTVAR) && !isAttVar(w)
        (flags & TV_SINGLETON) != 0 || return (0, v0)       # no FIRST_MASK: not shared, dropped, also past maxcount
        maxcount < 1 && return (1, v0)""",
         new="""    if k == DU_CELL && false                                # canBind(w), p on the local stack
        (flags & TV_ATTVAR) != 0 && return (0, v0)          # (flags&TV_ATTVAR) && !isAttVar(w)
        (flags & TV_SINGLETON) != 0 || return (0, v0)       # no FIRST_MASK: not shared, dropped, also past maxcount
        maxcount < 1 && return (1, v0)"""),
    dict(id="S13LV3-P7 free_variables_loop walks a local root as a global cell", file=PR, targets=T,
         old="    if k == DU_CELL && p < 0                                # canBind(*t), t on the local stack",
         new="    if k == DU_CELL && false                                # canBind(*t), t on the local stack"),
    dict(id="S13LV3-P9 free_variables_loop globalises a local root", file=PR, targets=T,
         old="""        _new_term_ref_word!(ld, makeRefLok(-p)) == 0 &&     # *valTermRef(v) = makeRefG(t)""",
         new="""        globaliseVar!(ld, -p)
        _new_term_ref_word!(ld, makeRefLok(-p)) == 0 &&     # *valTermRef(v) = makeRefG(t)"""),
    dict(id="S13LV3-P8 unifiable's occurs check refuses an attributed variable", file=PR, targets=T,
         old="    @assert k == DU_CELL || k == DU_ATTVAR          # PL_is_variable(t1)",
         new="    @assert k == DU_CELL          # PL_is_variable(t1)"),
    dict(id="S13LV3-C1b mark_vars takes a slot for a global position", file="src/pl-copyterm.jl", targets=T,
         old="        elseif k == DU_CELL && p > 0      ", new="        elseif k == DU_CELL      "),
]
