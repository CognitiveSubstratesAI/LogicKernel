# ORIGINAL: the mutant list of S13PIN8, lines of pl-vmi.c and pl-gc.c that the second pin (af9e2e7e) has and we did not - no swipl-devel
# counterpart. NOTHING was run when this list was written. Each id names the row that kills it.
#   tools/mutate.sh run tools/mutants/S13PIN8.py
T8 = "test/core_lang/test_s13pin8_swipl.jl"
TARGETS = [
    T8,
    "test/core_lang/test_attvar_wakeup.jl",
    "test/core_lang/test_occurs_check.jl",
    "test/core_lang/test_unify_cells.jl",
    "test/core_lang/test_gc_vmi_state.jl",
]
WAM = "src/pl-wam.jl"
GCD = "src/pl-gcdriver.jl"
TRY = "        buvv_try = do_unify_cells(ld, -(buvv_1 + 1), -(buvv_2 + 1))"
FLAG = "    if ld.prolog_flag_occurs_check == OCCURS_CHECK_FALSE\n"


def m(id, file, old, new):
    return dict(id=id, file=file, old=old, new=new, targets=TARGETS)


MUTANTS = [
    m("S13PIN8-1 B_UNIFY_VV: in place under every occurs_check (KILL unify t4, t5)", WAM,
      FLAG + TRY, "    if true\n" + TRY),
    m("S13PIN8-2 B_UNIFY_VV: no wakeup after the unification in place (KILL unify t3)", WAM,
      "        if buvv_try == BOOLEX_TRUE\n"
      "            ((@atomic :monotonic ld.alerted) & ALERT_WAKEUP) != 0 && @goto check_wakeup",
      "        if buvv_try == BOOLEX_TRUE\n"
      "            false && @goto check_wakeup"),
    m("S13PIN8-3 B_UNIFY_VV: a failure in place goes on (KILL unify t2, t7)", WAM,
      # only a clause of `user`: a failure in boot/*.pl that goes on runs without an end (no verdict)
      "        if buvv_try == BOOLEX_FALSE\n            @goto shallow_backtrack",
      "        if buvv_try == BOOLEX_FALSE\n"
      "            ld.frames[FR].predicate.module_ == MODULE_user(gd).index && @goto next_instruction\n"
      "            @goto shallow_backtrack"),
    m("S13PIN8-4 gc_walk_start_of_vmi!: H_SMALLINTW reads no argument (KILL walk)", GCD,
      " || op == H_PTRINT ||\n            op == H_SMALLINTW\n", " || op == H_PTRINT\n"),
]

# Read in evidence/S13R1110D (S13FAULTTAB): no program and no test can tell these faults from the code.
_EQUIVALENT = {
    "S13PIN8-1": "src/pl-wam.jl:6925 B_UNIFY_VV: under the other occurs_check values the slow path answers the same (widened_survivors.md, run 52377845791)",
}
for _m in MUTANTS:
    if _m["id"].split()[0] in _EQUIVALENT:
        _m["equivalent"] = _EQUIVALENT[_m["id"].split()[0]]
