# ORIGINAL: S13TGTN's mutant list - no swipl-devel counterpart.
# tools/mutants/S13TGTN.py - the write barrier of the generational collector in resortDict (src/pl-dict.jl), readValHandle and
# read_list_resume_elem (src/pl-read.jl), and what a minor collection whose survivors stay young remembers (src/pl-gcdriver.jl)
# and what it does to a height (src/pl-gcsweep.jl).
# S13TGTM.py has the other barriers.
#   tools/mutate.sh run tools/mutants/S13TGTN.py
T = "test/core_lang/test_s13tgtn_gengc_wb.jl"
TARGETS = [T]
D = "src/pl-dict.jl"
R = "src/pl-read.jl"
G = "src/pl-gcdriver.jl"
S = "src/pl-gcsweep.jl"


def m(id, file, old, new, targets=None, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T], **kw)


MUTANTS = [
    m("S13TGTN-R1 resortDict: no barrier", D,
      "        if t <= ld.gen_bar                          # moved values may be young",
      "        if false                          # moved values may be young"),
    m("S13TGTN-R2 resortDict: the last two cells are not remembered", D,
      "            for i in 1:arity                        # see gen_assign()",
      "            for i in 1:(arity - 2)                        # see gen_assign()"),
    m("S13TGTN-R3 resortDict: a new dict is remembered too", D,
      "        if t <= ld.gen_bar                          # moved values may be young",
      "        if true                          # moved values may be young"),
    m("S13TGTN-R4 readValHandle: a plain value without the barrier", R,
      "        gen_assign(ld, argp, w)                     # plain value",
      "        ld.gstack[argp] = w                     # plain value"),
    m("S13TGTN-R5 readValHandle: a variable met before without the barrier", R,
      "            gen_assign(ld, argp, ld.slots[var.variable + 1])",
      "            ld.gstack[argp] = ld.slots[var.variable + 1]"),
    m("S13TGTN-R6 read_list_resume_elem: the tail without the barrier", R,
      "    gen_assign(\n        ld, unRef(ld.slots[f.list_tail + 1]), consPtr(argp, TAG_COMPOUND | STG_GLOBAL)\n    )",
      "    setindex!(\n        ld.gstack, consPtr(argp, TAG_COMPOUND | STG_GLOBAL), unRef(ld.slots[f.list_tail + 1])\n    )"),
    m("S13TGTN-R7 the roots of survivors that stay young are forgotten", G,
      "            keep && gen_points_young(ld, p) && gen_remember(ld, p)\n",
      ""),
    m("S13TGTN-R8 the roots are remembered after a promotion too", G,
      "            keep && gen_points_young(ld, p) && gen_remember(ld, p)\n",
      "            gen_points_young(ld, p) && gen_remember(ld, p)\n"),
    m("S13TGTN-R9 a trail's saved values are not looked at", G,
      "            isOldCell(ld, p) && gen_points_young(ld, gp) && gen_remember(ld, p)\n",
      ""),
    m("S13TGTN-R10 a trail's saved value is remembered whatever it is", G,
      "            isOldCell(ld, p) && gen_points_young(ld, gp) && gen_remember(ld, p)\n",
      "            isOldCell(ld, p) && gen_remember(ld, p)\n"),
    m("S13TGTN-R11 the relocated value of a root is not written back", G,
      "            ld.gstack[p] = gc_get_value(ld.slots[_gc_fli_slot(f, i - 1)])\n",
      ""),
    m("S13TGTN-R12 an old height is swept as a new one (KILL the frozen bar below the top of the old generation)", S,
      "    if yb != 0 && m <= yb                               # old generation does not move\n",
      "    if false                                            # old generation does not move\n"),
]
