# ORIGINAL: S13JPL11's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPL11.py — the mutation battery of S13JPL11 (packages/jpl/jpl_pool.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/foreign/test_jpl_pool.jl"]
TARGETS = T
R = "packages/jpl/jpl_pool.jl"

MUTANTS = [
    dict(id="JPL11-1 the current engine is not pooled", file=R, targets=T,
         old="    jpl.engines[1] = current ", new="    jpl.engines[1] = nothing "),
    dict(id="JPL11-2 the pool index is one based", file=R, targets=T,
         old="            return i - 1\n", new="            return i\n"),
    dict(id="JPL11-3 an engine in use ends the search", file=R, targets=T,
         old="rc != PL_ENGINE_INUSE && return nothing", new="return nothing"),
    dict(id="JPL11-4 the first engine is released too", file=R, targets=T,
         old="        if i > 0\n", new="        if i >= 0\n"),
    dict(id="JPL11-5 a released engine stays attached", file=R, targets=T,
         old="                _set_engine(nothing)                # PL_set_engine(NULL, NULL);\n", new=""),
    dict(id="JPL11-6 options can be set after the JVM started", file=R, targets=T,
         old="jpl.jvm_aia === nothing || return FFALSE", new="true || return FFALSE"),
    dict(id="JPL11-7 the old options stay", file=R, targets=T,
         old="    empty!(jpl.jvm_dia)\n", new=""),
    dict(id="JPL11-8 an improper option list succeeds", file=R, targets=T,
         old="return PL_get_nil(ld, list) ? FTRUE : FFALSE", new="return FTRUE"),
    dict(id="JPL11-9 the default options outlive the start", file=R, targets=T,
         old="jpl.jvm_aia === nothing ? jpl.jvm_dia : nothing", new="jpl.jvm_dia"),
    dict(id="JPL11-10 the syntax is found every time", file=R, targets=T,
         old="if jpl.jpl_syntax == JPL_SYNTAX_UNDEFINED &&", new="if"),
]
