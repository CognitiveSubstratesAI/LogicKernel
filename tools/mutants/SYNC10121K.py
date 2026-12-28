# ORIGINAL: the mutant list of the shared frame slots of the upstream sync 10.1.20 -> 10.1.21 (swipl-devel V10.1.21, pl-comp.c); the list itself is
# the kernel's own. tools/mutants/SYNC10121K.py: each id names the testset that kills it. NOTHING was run when this list was written.
TARGETS = [
    "test/core_lang/test_sync10121_slots.jl",
    "test/compile/test_analyse_variables_swipl.jl",
    "test/compile/test_body_code_swipl.jl",
]
C = 'src/pl-comp.jl'


def m(id, old, new):
    return dict(id=id, file=C, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('SYK-S1 a variable of two nodes shares its slot (KILL sl02)', '        vd.flags |= VD_NOSHARE\n', '        vd.flags |= UInt32(0)\n'),
    m('SYK-S2 `|` is no disjunction of the analysis (KILL sl01)', '_has_functor(head, cf.semicolon, 2) || _has_functor(head, cf.bar, 2)   # (10', '_has_functor(head, cf.semicolon, 2)   # (10'),
    m('SYK-S3 two disjunctions of a node overlap (KILL sl03)', '            p.disj_next += d.size\n', ''),
    m('SYK-S4 a nested disjunction starts at its node (KILL sl03)', '        n.disj_next = d.start + n.own\n', '        n.disj_next = d.start\n'),
    m('SYK-S5 the size is that of the last alternative seen (KILL sl03)', '            if n.size > d.size\n', '            if true\n'),
    m('SYK-S6 the sets leave out the nested alternatives (KILL sl03)', '            append!(gather, view(ci.an_slots, (cn.slots + 1):(cn.slots + cn.nslots)))\n', ''),
    m('SYK-S7 a set holds a slot twice (KILL sl01)', '            unique!(gather)\n', ''),
    # only for modules of class `user`: made fresh in every module, boot's clauses lose a set variable and the tree does not load
    m('SYK-S8 a slot set before the disjunction is made fresh (KILL sl05)', '== n) || !isFirstVar(entry, n)',
      '== n) || (!isFirstVar(entry, n) && ci.module_.class != mk_sym(typeof(ci.module_.class), :user))'),
    m('SYK-S9 every slot needed is made fresh (KILL sl05)', '        if (h <= he && have.slots[have.off + h] == n) || !isFirstVar(entry, n)\n', '        if !isFirstVar(entry, n)\n'),
    m('SYK-S10 the clause has no shared_base (KILL sl06)', '        clsize_t(ci.shared_base)  ', '        clsize_t(0)  '),
    m('SYK-S11 a slot is not stamped (KILL sl06)', '        di.touched[slot + 1] = di.clock ', '        di.touched[slot + 1] = 0 '),
    m('SYK-S12 the variables of A are renewed for no slot (KILL sl06)', '        if di.touched[i + 1] > since\n', '        if false\n'),
    m('SYK-S13 the flag is not set (KILL sl01)', '            ci.flags |= CL_SHARED_SLOTS ', '            ci.flags |= UInt32(0) '),
]
