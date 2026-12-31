# tools/mutants/S13CYCAT.py — the two repairs: the module argument of `:`/`@` in a goal clause keeps its own word
# (src/pl-comp.jl), and the booted database has the flag toplevel_thread (src/pl-qlf.jl).
CY = "test/library/test_s13cycat_swipl.jl"
TARGETS = [CY]

MUTANTS = [
    dict(id="S13CYCAT-M1 the module argument is read as a sub-goal (KILL the cut culprit)",
         file="src/pl-comp.jl", targets=[CY],
         old="g = _local_module(ld, ci, ld.gstack[f], i, d)",
         new="g = nothing"),
    dict(id="S13CYCAT-M2 only the module of `:` is a module argument (KILL the culprit of @/2)",
         file="src/pl-comp.jl", targets=[CY],
         old='(i == 2 && key == sym_key(mk_sym(T, Symbol("@")))) || return nothing',
         new="return nothing"),
    dict(id="S13CYCAT-M3 the culprit is the placeholder, not its word (KILL the fresh variables as culprit)",
         file="src/pl-comp.jl", targets=[CY],
         old="""            if a === t
                ld.slots[b + 1] = w""",
         new="""            if a === t && false
                ld.slots[b + 1] = w"""),
    dict(id="S13CYCAT-M4 the boot session does not call '$thread_init' (KILL the flag)",
         file="src/pl-qlf.jl", targets=[CY],
         old="PL_call_predicate(gd, ld, MODULE_system(gd), PL_Q_NORMAL, init0, 0)\n",
         new="true\n"),
]
