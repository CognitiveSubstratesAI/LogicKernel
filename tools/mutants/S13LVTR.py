# ORIGINAL: S13LVTR's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LVTR.py - a new term reference is an unbound slot. Format: tools/mutate_drive.py's. UNTESTED, nothing compiled.
LT = "test/core_lang/test_s13lvtr_wb.jl"
LV2 = "test/core_lang/test_s13lv2_wb.jl"
CT = "test/core_lang/test_copyterm_swipl.jl"
TARGETS = [LT, LV2, CT]
FL = "src/pl-fli.jl"
PR = "src/pl-prims.jl"
SE = "src/pl-setup.jl"
RS = "        ld.slots[t + 1] = word(0)               # setVar(*t++)\n"
R1 = "    ld.slots[t + 1] = word(0)                   # setVar(*t++)\n"
PV = "    ld.slots[t + 1] = word(0)                       # setVar(*valTermRef(t))\n"
SG = "        (flags & TV_SINGLETON) != 0 || return (0, v0)       # no FIRST_MASK: not shared, dropped\n"
SU = "(p > 0 && visitedWord_cells(ld, p))"
LV = """    @label L_VAR
    _slot_link!(
"""
MUTANTS = [
    dict(id="S13LVTR-A1 PL_new_term_refs allocates global cells", file=FL, targets=TARGETS, old=RS,
         new="        _slot_new_var!(ld, t + 1)\n"),
    dict(id="S13LVTR-A2 PL_new_term_refs leaves the slots as they were", file=FL, targets=TARGETS, old=RS, new=""),
    dict(id="S13LVTR-A3 new_term_ref allocates a global cell", file=FL, targets=TARGETS, old=R1,
         new="    _slot_new_var!(ld, t + 1)\n"),
    dict(id="S13LVTR-A4 new_term_ref leaves the slot as it was", file=FL, targets=TARGETS, old=R1, new=""),
    dict(id="S13LVTR-A5 PL_put_variable allocates a global cell", file=FL, targets=TARGETS, old=PV,
         new="    _slot_new_var!(ld, t + 1)\n"),
    dict(id="S13LVTR-A6 PL_put_variable leaves the slot as it was", file=FL, targets=TARGETS, old=PV, new=""),
    dict(id="S13LVTR-B1 a shared variable: the slot is not dropped", file=PR, targets=TARGETS, old=SG, new=""),
    dict(id="S13LVTR-B2 subsumes marks a slot as a global cell", file=PR, targets=TARGETS, old=SU,
         new="visitedWord_cells(ld, p)"),
    dict(id="S13LVTR-C1 the tmp references get no permanent cell", file=SE, targets=TARGETS,
         old="        _slot_new_var!(ld, ld.tmp_h + i) ", new="        nothing "),
    dict(id="S13LVTR-D1 L_VAR copies the slot as it is", file="src/pl-wam.jl", targets=TARGETS, old=LV,
         new=LV.replace("_slot_link!", "_slot_copy!")),
]
