# ORIGINAL: S13JPL4's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPL4.py — packages/jpl/jpl_buffers.jl, jpl_jvm.jl. Format: tools/mutate_drive.py's. NOT RUN when written
# (edit-only): no mutant has a verdict yet.
T = ["test/foreign/test_jpl_jvm.jl"]
TARGETS = T
J = "packages/jpl/jpl_jvm.jl"
B = "packages/jpl/jpl_buffers.jl"

MUTANTS = [
    dict(id="JPL4-1 the stack size differs", file=J, targets=T,
         old='push!(opt, "-Xss1280k")', new='push!(opt, "-Xss1m")'),
    dict(id="JPL4-2 an initialised VM answers 0", file=J, targets=T,
         old='jpl.jvm != C_NULL && return 1 ', new='jpl.jvm != C_NULL && return 0 '),
    dict(id="JPL4-3 the jre directory is not tried", file=J, targets=T,
         old='push!(out, joinpath(home, server), joinpath(home, "jre", server))', new='push!(out, joinpath(home, server))'),
    dict(id="JPL4-4 a negative length is taken", file=B, targets=T,
         old='(len !== nothing && len >= 0) || return FFALSE', new='len !== nothing || return FFALSE'),
    dict(id="JPL4-5 REF and above allocate", file=B, targets=T,
         old='|| xc == JNI_XPUT_JVALUE) ||\n        return FFALSE', new='|| xc >= JNI_XPUT_REF) || return FFALSE'),
    dict(id="JPL4-6 the index is one low", file=B, targets=T,
         old='j = i + 1\n', new='j = i\n'),
    dict(id="JPL4-7 the first byte is skipped", file=B, targets=T,
         old='for i in 1:len\n', new='for i in 2:len\n'),
    dict(id="JPL4-8 no pending exception answers false", file=B, targets=T,
         old='ej == C_NULL && return true', new='ej == C_NULL && return false'),
]
