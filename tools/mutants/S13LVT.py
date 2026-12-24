# ORIGINAL: S13LVT's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LVT.py - unbound local variables over frames, choice points and library predicates. Format:
# tools/mutate_drive.py's. UNTESTED, nothing compiled.
LVT = "test/core_lang/test_s13lvt_swipl.jl"
L1 = "test/core_lang/test_s13lv1_wb.jl"
L3 = "test/core_lang/test_s13lv3_wb.jl"
L5 = "test/core_lang/test_s13lv5_swipl.jl"
TARGETS = [LVT, L1, L3, L5]
P = "src/pl-prims.jl"
I = "src/pl-inline.jl"
MUTANTS = [
    dict(id="S13LVT-1 the younger of two variables is not bound to the older (KILL LVT: t_vg)", file=P, targets=TARGETS,
         old="            _bind_const!(ld, p2, makeRefG(p1))      # Trail(t2, makeRefG(t1)): always point downwards\n",
         new="            nothing\n"),
    dict(id="S13LVT-2 two local variables are bound one to the other (KILL LVT: t_dp)", file=P, targets=TARGETS,
         old="            if p1 < 0                               # if ( t1 > lBase ): both local\n",
         new="            if false\n"),
    dict(id="S13LVT-3 the undo leaves a slot bound (KILL LVT: t_uv)", file=I, targets=TARGETS,
         old="        ld.slots[_trail_pos(e)] = word(0)   # setVar(*p), p >= lBase\n",
         new="        nothing\n"),
    dict(id="S13LVT-4 a globalised slot is not trailed (KILL LVT: t_gz)", file=I, targets=TARGETS,
         old="    _bind_const!(ld, -i, makeRefG(v))               # Trail(p, makeRefG(__v))\n",
         new="    ld.slots[i] = makeRefG(v)\n"),
    dict(id="S13LVT-5 setarg/3 on an unbound argument binds nothing (KILL LVT: t_sa)", file=P, targets=TARGETS,
         old="            return unify_ptrs_cells(ld, -(value + 1), apos, ALLOW_GC | ALLOW_SHIFT)\n",
         new="            return true\n"),
    dict(id="S13LVT-6 an argument cell made from a local variable leaves the slot unbound (KILL LVT: t_bs, t_fa, t_th, t_rc)",
         file=I, targets=TARGETS,
         old="        _bind_const!(ld, -i, makeRefG(p))               #   Trail(k, makeRefG(ARGP++))\n",
         new="        nothing\n"),
]
