# tools/mutants/S13CYCAT.py — the two repairs: the module argument of `:`/`@` in a goal clause keeps its own word
# (src/pl-comp.jl), and the booted database has the flag toplevel_thread (src/pl-qlf.jl).
CY = "test/library/test_s13cycat_swipl.jl"
TARGETS = [CY]

MUTANTS = [
    dict(id="S13CYCAT-M1 the culprit of a target module is another word (KILL the culprits of `:` and `@`)",
         file="src/pl-comp.jl", targets=[CY],
         old="    ld.slots[b + 1] = _node_word(t)\n",
         new="    ld.slots[b + 1] = ld.atom_nil\n"),
    dict(id="S13CYCAT-M4 the boot session does not call '$thread_init' (KILL the flag)",
         file="src/pl-qlf.jl", targets=[CY],
         old="PL_call_predicate(gd, ld, MODULE_system(gd), PL_Q_NORMAL, init0, 0)\n",
         new="true\n"),
]
