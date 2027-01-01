# S13CELLCOMP: the compiler on the cells (src/pl-comp.jl, `comp_cell`).
CC = "test/core_lang/test_s13cellcomp_wb.jl"
AC = "test/core_lang/test_assert_cells.jl"
GC = "test/core_lang/test_goal_clause.jl"
MC = "test/core_lang/test_metacall_control.jl"
BC = "test/compile/test_body_code_swipl.jl"
DC = "test/core_lang/test_s13divcomp_swipl.jl"
ROWS = [CC, AC, GC, MC, BC]
TARGETS = ROWS + [DC]
CO = "src/pl-comp.jl"
MUTANTS = [
    dict(id="S13CELLCOMP-M1 the analysis tests no compound for a cycle (KILL r04)", file=CO, targets=ROWS,
         old="        length(stack) + 1 == CYCLE_CHECK_AT && !_node_acyclic(head) && return AVARS_CYCLIC\n", new=""),
    dict(id="S13CELLCOMP-M2 child i of a compound is its argument i (KILL r01, r02)", file=CO, targets=ROWS,
         old="    return _cell_node(ld, q + i - 1, flag)\n", new="    return _cell_node(ld, q + i, flag)\n"),
    dict(id="S13CELLCOMP-M3 the head is no child (KILL r02)", file=CO, targets=ROWS,
         old="== ld.atom_dexpr ? 0 : 1)\nend\nfunction child(t::comp_cell", new="== ld.atom_dexpr ? 0 : 0)\nend\nfunction child(t::comp_cell"),
    dict(id="S13CELLCOMP-M4 every disjunction has one key (KILL r01, the clause with a nested disjunction)", file=CO, targets=ROWS,
         old="_an_ref_key(t::comp_cell)::UInt64 = t.w\n", new="_an_ref_key(t::comp_cell)::UInt64 = UInt64(0)\n"),
    dict(id="S13CELLCOMP-M5 an attributed variable of a clause is a plain one (KILL r03: X = b becomes true)", file=CO, targets=ROWS + [DC],
         old="a::comp_cell{T}) where {T} = a.kind == DU_ATTVAR\n", new="a::comp_cell{T}) where {T} = false\n"),
]
