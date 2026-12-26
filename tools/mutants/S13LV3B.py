# ORIGINAL: S13LV3B's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LV3B.py - unbound local variables in tries, tabling, frame goals, the decompiler, dicts and records
# (src/pl-trie.jl, src/pl-tabling.jl, src/pl-trace.jl, src/pl-comp.jl, src/pl-dict.jl, src/pl-rec.jl, src/pl-inline.jl).
# Format: tools/mutate_drive.py's. UNTESTED, nothing compiled.
# TARGETS (audit D-0238): the step's own file reaches every slot arm; test_s13lv5_swipl.jl reaches slots that B_VOID and L_VOID leave
# unbound; the other files run the global arms of the same functions.
# NOT LISTED: the three `@assert p > 0` of `_local_cell!`, `unifyVar` and `import_cells!`'s compound arm: no caller reaches them.
T = [
    "test/core_lang/test_s13lv3b_wb.jl",
    "test/core_lang/test_s13lv5_swipl.jl",
    "test/core_lang/test_trie_swipl.jl",
    "test/core_lang/test_trie_compiled_swipl.jl",
    "test/core_lang/test_tabling_tb9rows_swipl.jl",
]
TARGETS = T
TR, TA, TC = "src/pl-trie.jl", "src/pl-tabling.jl", "src/pl-trace.jl"
CO, DI, RE, IN = "src/pl-comp.jl", "src/pl-dict.jl", "src/pl-rec.jl", "src/pl-inline.jl"
MUTANTS = [
    dict(id="S13LV3B-T1 trie_deref gives no location for a variable in a slot", file=TR, targets=T,
         old="return (tag(w) == TAG_VAR ? loc : 0, w)", new="return (0, w)"),
    dict(id="S13LV3B-T2 the key's variable is not numbered in place", file=TR, targets=T,
         old="tag(w) == TAG_VAR && _loc_store!(ld, p, w2) ", new="false && _loc_store!(ld, p, w2) "),
    dict(id="S13LV3B-T3 a value's variable in a slot keeps its number", file=TR, targets=T,
         old="        vp = varb[i]                                            # a cell, or the value's slot (S13LV3)\n",
         new="        vp = varb[i]\n        vp < 0 && (i += 1; continue)\n"),
    dict(id="S13LV3B-T4 a key's variable in a slot keeps its number", file=TR, targets=T,
         old="        vp = vl[i]                                              # a cell, or the root's slot (S13LV3)\n",
         new="        vp = vl[i]\n        vp < 0 && (i += 1; continue)\n"),
    dict(id="S13LV3B-S1 the store goes to the wrong slot", file=IN, targets=T,
         old="        ld.slots[-loc] = w\n", new="        ld.slots[-loc + 1] = w\n"),
    dict(id="S13LV3B-F1 flat_skeleton does not bind the slot", file=TA, targets=T,
         old="            _bind_const!(ld, vp, makeRefG(p + i))   # LTrail(vp); *vp = makeRefG(p)\n", new=""),
    dict(id="S13LV3B-F2 flat_skeleton binds the slot untrailed", file=TA, targets=T,
         old="            _bind_const!(ld, vp, makeRefG(p + i))   # LTrail(vp)", new="            ld.slots[-vp] = makeRefG(p + i)         # LTrail(vp)"),
    dict(id="S13LV3B-F3 unify_trie_ret references an abstracted compound's cell", file=TA, targets=T,
         old="            ld.gstack[p + n] = c\n", new="            ld.gstack[p + n] = makeRefG(vp)\n"),
    dict(id="S13LV3B-P1 put_supervisor_goal does not bind the slot", file=TA, targets=T,
         old="                _bind_const!(ld, -(argv + i), makeRefG(argp + i))   # LTrail(fa); *fa = makeRefG(ap)\n", new=""),
    dict(id="S13LV3B-P2 put_supervisor_goal globalises the slot's variable instead", file=TA, targets=T,
         old="            if isVar(ld.slots[argv + i])            # isVar(*fa) && onStack(local, fa) (S13LV3)", new="            if false"),
    dict(id="S13LV3B-P3 put_frame_goal globalises the slot's variable instead", file=TC, targets=T,
         old="            _cell_link_lower!(ld, argp + i, argv + i)   # deRef2(argv+i, a);", new="            _cell_link!(ld, argp + i, argv + i)   # deRef2(argv+i, a);"),
    dict(id="S13LV3B-U1 unifyVar binds the cell to the clause variable in a slot", file=CO, targets=T,
         old="        if _loc_before(pv, p)                                   # v < var\n", new="        if pv < p                                               # v < var\n"),
    dict(id="S13LV3B-C1 import_cells! writes a reference for a variable in a slot", file=CO, targets=T,
         old='        @assert p >= 0 "import_cells!: a variable on the local stack"   # a word may not name a slot (S13LV3)\n', new=""),
    dict(id="S13LV3B-D1 assign_in_dict compares the signed locations", file=DI, targets=T,
         old="        if _loc_before(dp, q)                       # dp < val\n", new="        if dp < q                                   # dp < val\n"),
    dict(id="S13LV3B-D2 assign_in_dict binds the value untrailed", file=DI, targets=T,
         old="            _bind_const!(ld, q, makeRefG(dp))       # Trail(val, makeRefG(dp))\n",
         new="            _loc_store!(ld, q, makeRefG(dp))        # Trail(val, makeRefG(dp))\n"),
    dict(id="S13LV3B-D3 _dict_link! does not dereference to the variable", file=DI, targets=T,
         old="    w = _link_val_loc!(ld, _deref_loc(ld, loc))     # first: it may grow the global stack\n", new="    w = _deref_loc(ld, loc)[2]\n"),
    dict(id="S13LV3B-R1 a root variable in a slot is numbered on the global stack", file=RE, targets=T,
         old="            if p > 0                                        # a slot is the root alone (S13LV3)\n", new="            if true\n"),
]
