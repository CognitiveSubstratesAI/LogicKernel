# ORIGINAL: S13RULE1812's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13RULE1812.py - the audit's rulings of D-1812. Format: tools/mutate_drive.py's. UNTESTED, nothing compiled.
L5 = "test/core_lang/test_s13lv5_swipl.jl"
LV2 = "test/core_lang/test_s13lv2_wb.jl"
RO = "test/core_lang/test_arith_roundopt_swipl.jl"
TARGETS = [L5, LV2, RO]
AR = "src/pl-arith.jl"
WA = "src/pl-wam.jl"
LV = """    if isVar(ld.slots[lv_from])
        ld.slots[lv_to] = word(0)
    else
        _slot_link!(ld, lv_to, lv_from)
    end
"""
MUTANTS = [
    dict(id="S13RULE1812-A1 L_VAR globalises a void slot before the copy", file=WA, targets=TARGETS, old=LV,
         new="    _slot_link!(ld, lv_to, lv_from)\n"),
    dict(id="S13RULE1812-A2 L_VAR makes every destination unbound", file=WA, targets=TARGETS, old=LV,
         new="    ld.slots[lv_to] = word(0)\n"),
    dict(id="S13RULE1812-B1 a compiled error puts the entry mode back", file=WA, targets=TARGETS,
         old="    _ar_cleanup_mode(ld, ar_roundmode, ar_femode)       # AR_CLEANUP()\n",
         new="    fegetround() != ar_femode && fesetround(ar_femode)\n"),
    dict(id="S13RULE1812-B2 A_ROUNDTOWARDS_A keeps no femode", file=WA, targets=TARGETS,
         old="    art_n.i = Int64(ar_roundmode)\n", new="    art_n.i = Int64(ar_roundmode)\n    ar_roundmode = -1\n"),
    dict(id="S13RULE1812-B3 an error in the walk puts the entry mode back", file=AR, targets=TARGETS,
         old="        raised = !ok\n", new=""),
    dict(id="S13RULE1812-B4 set_prolog_flag(float_rounding) leaves the hardware", file=AR, targets=TARGETS,
         old="        fegetround() != FE_TONEAREST && fesetround(FE_TONEAREST)    # set_rounding(i): see DIVERGES (1)\n", new=""),
]
