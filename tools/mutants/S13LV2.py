# ORIGINAL: S13LV2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LV2.py - unbound local variables: the VM's readers (src/pl-wam.jl). Format: tools/mutate_drive.py's. UNTESTED,
# nothing compiled.
# TARGETS (audit D-0238): the step's own file reaches every arm by hand-written slots; test_s13lv5_swipl.jl reaches the slots that
# B_VOID and L_VOID leave unbound.
# NOT LISTED, the answer is the same without the arm: bvar_cont's test, I_YIELD's (`_slot_link!` globalises too, without the space
# check); B_EQ_*, B_NEQ_*, debug_pred1 (the callee only compares or tests the copied unbound word); arg3_fast's (arg/3 raises the
# same error for it); m_qualify_argument's binding (the slot itself is overwritten with the compound right after).
T = ["test/core_lang/test_s13lv2_wb.jl", "test/core_lang/test_s13lv5_swipl.jl"]
M20 = ["test/core_lang/test_s13mut20.jl"]     # LD->slow_unify set by updateAlerted: the flag vmi_builtin alone does not set it
TARGETS = T + M20
WA = "src/pl-wam.jl"
MUTANTS = [
    dict(id="S13LV2-B1 bvar_globalise hands on an unbound word", file=WA, targets=T,
         old="        ld.slots[ARGP.pos + 1] = makeRefG(bvg_v)\n", new="        ld.slots[ARGP.pos + 1] = word(0)\n"),
    dict(id="S13LV2-U1 the slow B_UNIFY_VAR copies the unbound word", file=WA, targets=M20,
         old="            globaliseVar!(ld, uvc_k)\n", new=""),
    dict(id="S13LV2-U2 the slow B_UNIFY_FV copies the unbound word", file=WA, targets=M20,
         old="    isVar(ld.slots[bufv_v + 1]) && globaliseVar!(ld, bufv_v + 1)", new="    false && globaliseVar!(ld, bufv_v + 1)"),
    dict(id="S13LV2-U3 the slow B_UNIFY_VV leaves its first variable local", file=WA, targets=M20,
         old="            isVar(ld.slots[buvv_1 + 1]) && globaliseVar!(ld, buvv_1 + 1)", new="            false && globaliseVar!(ld, buvv_1 + 1)"),
    dict(id="S13LV2-U4 the slow B_UNIFY_VV leaves its second variable local", file=WA, targets=M20,
         old="            isVar(ld.slots[buvv_2 + 1]) && globaliseVar!(ld, buvv_2 + 1)", new="            false && globaliseVar!(ld, buvv_2 + 1)"),
    dict(id="S13LV2-U5 the slow B_UNIFY_VC leaves its variable local", file=WA, targets=M20,
         old="            globaliseVar!(ld, buvc_k + 1)\n", new=""),
    dict(id="S13LV2-A1 B_ARG_VF leaves the index local", file=WA, targets=T,
         old="    isVar(ld.slots[a3_idx]) && globaliseVar!(ld, a3_idx)", new="    false && globaliseVar!(ld, a3_idx)"),
    dict(id="S13LV2-H1 the read-mode dereference takes an unbound slot as a value", file=WA, targets=T,
         old="            isVar(w) && return (DREF_CELL, reinterpret(word, -(a.pos + 1)))", new="            isVar(w) && return (DREF_TERM, word(0))"),
    dict(id="S13LV2-G1 unify_gl leaves the cell's old word", file=WA, targets=T,
         old="        ld.gstack[g] = word(0)                          # setVar(*g)\n", new=""),
    dict(id="S13LV2-G2 unify_gl does not trail the slot", file=WA, targets=T,
         old="        _bind_const!(ld, -(l + 1), makeRefG(g))         # *l = makeRefG(g); LTrail(l)\n",
         new="        ld.slots[l + 1] = makeRefG(g)\n"),
    dict(id="S13LV2-T1 grow_trail_ptr takes every location as a global cell", file=WA, targets=T,
         old="    _trail_push!(ld, _trail_loc_addr(p))                # (tTop++)->address = p\n",
         new="    _trail_push!(ld, _trail_addr(abs(p), TRAIL_GLOBAL))\n"),
]
