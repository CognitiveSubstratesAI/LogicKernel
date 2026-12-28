# ORIGINAL: S13OPCHK's mutant list (pl-op.c op_names, swipl-devel ed5a27d60): no swipl-devel counterpart.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once in its file), `new`, `targets`. NOT RUN (edit-only): every KILL is an
# EXPECTATION read off the test rows. TARGETS: the step's file and the files that ask currentOperator or priorityOperator themselves.
S = "test/core_lang/test_s13opchk_swipl.jl"
O = "test/core_lang/test_op_swipl.jl"
L = "test/core_lang/test_s13modlk_swipl.jl"
C = "test/core_lang/test_s13clean1_swipl.jl"
TR = "test/core_lang/test_s13trad_swipl.jl"
G = "test/db/test_gd_template.jl"
TARGETS = [S, O, L, C, TR, G]
OP = "src/pl-op.jl"
MO = "src/pl-modul.jl"
IN = "src/pl-init.jl"
IC = "src/pl-incl.jl"


def m(name, file, old, new, targets=TARGETS):
    return dict(id="S13OPCHK-" + name, file=file, old=old, new=new, targets=targets)


ENTER = "        op === nothing && addOperatorName(gd, key)          # before the entry: a reader takes no lock\n"
MUTANTS = [
    # E1, E3, E4 and A4 spare the boot's own operators: a fault that reaches them ends the process, which is no verdict
    m("E1 defOperator! enters no name of a module but system (KILL rows a02..)", OP, ENTER,
      ENTER.replace("op === nothing &&", "op === nothing && m.index == MODULE_system(gd).index &&")),
    m("E2 only a definition without an engine enters its name (KILL rows a02..)", OP, ENTER,
      ENTER.replace("op === nothing &&", "op === nothing && ld === nothing &&")),
    m("E3 without an engine only a definition in system enters its name (KILL `a module's name leaves`)", OP, ENTER,
      ENTER.replace("op === nothing &&", "op === nothing && (ld !== nothing || m.index == MODULE_system(gd).index) &&")),
    m("E4 a module's name takes the others of its word out (KILL `a module's name leaves`)", OP, ENTER,
      "        op === nothing && m.index != MODULE_system(gd).index &&\n"
      "            (@atomic gd.op_names.words[_operator_name_bit(key) ÷ OP_NAME_WBITS + 1] = UInt32(0))\n" + ENTER),
    m("A1 currentOperator does not ask the set (KILL `ask the set before the tables`)", OP,
      "    maybeOperatorName(gd, sym_key(name)) || return (false, 0x00, Int16(0))\n", "", [S]),
    m("A2 priorityOperator does not ask the set (KILL `ask the set before the tables`)", OP,
      "    maybeOperatorName(gd, sym_key(name)) || return 0\n", "", [S]),
    m("A3 the set says that every name may be one (KILL `A question sets nothing`)", OP,
      "    return (w & (UInt32(1) << (bit % OP_NAME_WBITS))) != 0\n", "    return true\n", [S]),
    m("A4 priorityOperator reads the bit of the next name (KILL `ask the set before the tables`)", OP,
      "    maybeOperatorName(gd, sym_key(name)) || return 0\n",
      "    let b = (_operator_name_bit(sym_key(name)) + 1) % OP_NAME_BITS\n"
      "        (@atomic gd.op_names.words[b ÷ OP_NAME_WBITS + 1]) & (UInt32(1) << (b % OP_NAME_WBITS)) != 0\n"
      "    end || return 0\n"),
    # what clears the state: PL_cleanup, and nothing else
    m("C1 PL_cleanup leaves the set (KILL `PL_cleanup empties the set`)", IN, "    cleanupOperators(gd)\n", "", [S, C]),
    m("C2 cleanupOperators empties one word (KILL `all(iszero)`)", OP,
      "    for i in 1:length(words)                            # memset(op_names, 0, sizeof(op_names))\n",
      "    for i in 1:1\n", [S, C]),
    m("C3 op(0, ...) empties the set (KILL b02, `nothing that takes an operator away`)", OP, ENTER,
      ENTER + "        priority == 0 && cleanupOperators(gd)\n"),
    m("C4 clearOperatorsModule empties the set (KILL b07, `nothing that takes an operator away`)", MO,
      "    clearOperatorsModule(gd, m)\n", "    clearOperatorsModule(gd, m)\n    cleanupOperators(gd)\n"),
    m("C5 clearOperatorsModule itself empties the set (KILL b07, `nothing that takes an operator away`)", OP,
      "        for (name, op) in collect(m.operators)\n",
      "        cleanupOperators(gd)\n        for (name, op) in collect(m.operators)\n"),
    m("C6 a freed module empties the set (KILL `nothing that takes an operator away`)", MO,
      "    empty!(m.operators)                                 # if ( m->operators ) destroyHTableWP(m->operators)\n",
      "    empty!(m.operators)\n    cleanupOperators(gd)\n", [S]),
    m("C7 a collected module empties the set (KILL `a collected module leaves the bits`)", MO,
      "    empty!(m.operators)                                 # only cleared entries\n",
      "    empty!(m.operators)\n    cleanupOperators(gd)\n", [S]),
    # the copy of a database
    m("D1 a copied database starts with an empty set (KILL every row)", IC,
      "        @atomic :monotonic y.words[i] = @atomic x.words[i]\n", "        nothing\n"),
    m("D2 a copied database shares the set (KILL `a copied database has its own set`)", IC,
      "    haskey(stay, x) && return stay[x]::op_name_set\n", "    return x\n", [S, G]),
]
