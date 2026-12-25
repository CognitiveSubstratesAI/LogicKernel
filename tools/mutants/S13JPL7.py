# ORIGINAL: S13JPL7's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPL7.py — the mutation battery of S13JPL7 (packages/jpl: jpl_init.jl, jpl_func2.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/foreign/test_jpl_init.jl"]
TARGETS = T
R = "packages/jpl/jpl_init.jl"
F = "packages/jpl/jpl_func2.jl"

MUTANTS = [
    dict(id="JPL7-1 the second jpl init runs again", file=R, targets=T,
         old="    jpl.jpl_status != JPL_INIT_RAW && return true", new="    false && return true"),
    dict(id="JPL7-2 the array elements are one off", file=R, targets=T,
         old="env, jpl.pvm_dia, i - 1, to", new="env, jpl.pvm_dia, i, to"),
    dict(id="JPL7-3 a missing class is not noticed", file=R, targets=T,
         old="        ref == C_NULL && return msg\n", new=""),
    dict(id="JPL7-4 a failed jpl init says PVM_MAYBE", file=R, targets=T,
         old="    jpl.jpl_status = JPL_INIT_JPL_FAILED            # err:\n",
         new="    jpl.jpl_status = JPL_INIT_PVM_MAYBE\n"),
    dict(id="JPL7-5 a failed state is not refused", file=R, targets=T,
         old="    elseif jpl.jpl_status == JPL_INIT_JPL_FAILED || jpl.jpl_status == JPL_INIT_PVM_FAILED\n",
         new="    elseif false\n"),
    dict(id="JPL7-6 an engine not initialised counts as ready", file=R, targets=T,
         old="        initialised || return false ", new="        initialised || return true "),
    dict(id="JPL7-7 no default args is accepted", file=R, targets=T,
         old="    argc <= 0 && return", new="    argc < 0 && return"),
    dict(id="JPL7-8 an unknown function index succeeds", file=F, targets=T,
         old="        return FFALSE                                   # oughta throw",
         new="        return FTRUE                                    # oughta throw"),
    dict(id="JPL7-9 four arguments succeed", file=F, targets=T,
         old="    return FFALSE                              # oughta throw",
         new="    return FTRUE                               # oughta throw"),
]
