# ORIGINAL: S13LV6's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LV6.py - first variables are unbound frame slots, protect_var names a slot. Format: tools/mutate_drive.py's.
# UNTESTED, nothing compiled.
L6 = "test/core_lang/test_s13lv6_swipl.jl"
W = "test/core_lang/test_wamgap1_swipl.jl"
W2 = "test/core_lang/test_wamgap2_swipl.jl"
LV2 = "test/core_lang/test_s13lv2_wb.jl"
TC = "test/core_lang/test_trie_compiled_swipl.jl"     # TRIE4.py's targets: T_TRIE_GEN2/3 and the trie clauses
TW = "test/core_lang/test_trie_swipl.jl"
TP = "test/core_lang/test_trie_preds_swipl.jl"
TO = "test/core_lang/test_cont_boot_swipl.jl"
TB = "test/db/test_boot_image_swipl.jl"
TG = "test/core_lang/test_trie_gen_swipl.jl"
TALL = [L6, W, W2, LV2, TC, TW, TP, TO, TB, TG]
TARGETS = TALL + ["test/core_lang/test_s13rows12_wb.jl"]     # the last one for S13LV6-A5 alone
WA = "src/pl-wam.jl"
CV = "    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = word(0)    # setVar(varFrame(FR, *PC++))\n"
CN = "        ld.slots[cvn_vp + cvn_i + 1] = word(0)      # setVar(*vp++)\n"
UF = "    ld.slots[ARGP.pos + 1] = word(0)                # setVar(*ARGP): needed for GC\n"
TV = "        ld.slots[argFrameP(tg_base, TRIE_VAR_OFFSET - 1 + tg_i) + 1] = word(0)\n"
PV = "        ld.slots[t + 1] = makeRefLok(l + 1)             # *valTermRef(t) = makeRefLok(v)"
DL = "            loc = -unRef(w)\n            w = ld.slots[-loc]\n"
MUTANTS = [
    dict(id="S13LV6-A1 C_VAR allocates a global cell (KILL L6: t_gu)", file=WA, targets=TALL, old=CV,
         new="    _slot_new_var!(ld, varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1)\n"),
    dict(id="S13LV6-A2 C_VAR leaves the slot as it was", file=WA, targets=TALL, old=CV, new=""),
    dict(id="S13LV6-A3 C_VAR_N allocates global cells (KILL L6: t_gu)", file=WA, targets=TALL, old=CN,
         new="        _slot_new_var!(ld, cvn_vp + cvn_i + 1)\n"),
    dict(id="S13LV6-A4 C_VAR_N clears the first variable only", file=WA, targets=TALL, old=CN,
         new="        ld.slots[cvn_vp + 1] = word(0)\n"),
    dict(id="S13LV6-A5 B_UNIFY_FIRSTVAR leaves the slot as it was", file=WA, targets=["test/core_lang/test_s13rows12_wb.jl"], old=UF, new=""),
    dict(id="S13LV6-A6 T_TRIE_GEN leaves the variables as they were", file=WA, targets=TALL, old=TV, new=""),
    dict(id="S13LV6-B1 protect_var copies the slot's content (KILL L6, W: the reference)", file=WA, targets=TALL, old=PV,
         new="        _slot_link!(ld, t + 1, l + 1)"),
    dict(id="S13LV6-B2 _deref_loc reads a local reference as a global one (KILL L6, W)", file="src/pl-prims.jl", targets=TALL,
         old="        while tagex(w) == (TAG_REFERENCE | STG_LOCAL) ", new="        while false "),
    dict(id="S13LV6-B3 _deref_loc keeps the location of the reference (KILL L6)", file="src/pl-prims.jl", targets=TALL,
         old=DL, new="            w = ld.slots[unRef(w)]\n"),
]
