# ORIGINAL: white-box rows of `restoreStandardStreams` (src/pl-trace.jl, pl-trace.c at the pin 18168e62) — no swipl-devel counterpart in this file.
# The C function is `static` and runs from the interrupt handler only (with the `epilog` flag, on thread 1, it puts user_error and user_output
# back); swipl has no test that reaches it. Expected behaviour is read off the C: the flag decides, user_error and user_output are replaced by
# the process's own (`restoreStandardStream`, Serror and Soutput: user_error unbuffered, user_output line-buffered), user_input is not touched.
# test/core_lang/test_trace_leftrows17.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS17.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the engine and its stream table are built per term type: src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TRT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine with its three standard streams made by `restoreStandardStream`: `(ld, in, out, err)`."
function _rss_engine()
    gd = LK.setupProlog(_TRT)
    ld = LK.PL_local_data{_TRT}(gd)
    i = LK.restoreStandardStream(ld, LK.SNO_USER_INPUT)
    o = LK.restoreStandardStream(ld, LK.SNO_USER_OUTPUT)
    e = LK.restoreStandardStream(ld, LK.SNO_USER_ERROR)
    return ld, i, o, e
end

@testset "restoreStandardStreams: the epilog flag decides" begin
    ld, i, o, e = _rss_engine()
    @test !LK.truePrologFlag(ld, LK.PLFLAG_EPILOG)              # swipl's default: not an epilog process
    @test LK.restoreStandardStreams(ld) === nothing
    @test LK.Suser_input(ld) === i && LK.Suser_output(ld) === o && LK.Suser_error(ld) === e    # nothing edited

    for n in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)      # the three names bound to other streams
        LK.setStandardStream(ld, n, n == LK.SNO_USER_ERROR ? o : e)
    end
    @test LK.restoreStandardStreams(ld) === nothing             # the flag is still off
    @test LK.Suser_error(ld) === o && LK.Suser_output(ld) === e
    LK.setPrologFlagMask!(ld, LK.PLFLAG_EPILOG)
    @test LK.truePrologFlag(ld, LK.PLFLAG_EPILOG)
    @test LK.restoreStandardStreams(ld) === nothing
    @test LK.Suser_error(ld) === e && LK.Suser_output(ld) === o
    @test LK.Suser_input(ld) === e                              # user_input is not restored by this function
end

@testset "restoreStandardStreams: user_error and user_output are the standard streams restoreStandardStream makes" begin
    ld, i, o, e = _rss_engine()
    LK.setPrologFlagMask!(ld, LK.PLFLAG_EPILOG)
    LK.restoreStandardStreams(ld)
    err, out = LK.Suser_error(ld), LK.Suser_output(ld)
    @test (err.flags & LK.SIO_OUTPUT) != 0 && (err.flags & LK.SIO_NBUF) != 0    # user_error: unbuffered output
    @test (out.flags & LK.SIO_OUTPUT) != 0 && (out.flags & LK.SIO_LBUF) != 0    # user_output: line buffered output
    @test err !== out
    # a second call puts back the same two (pl-file.c:404: `Serror`, `Soutput`)
    LK.restoreStandardStreams(ld)
    @test LK.Suser_error(ld) === err && LK.Suser_output(ld) === out
end

@testset "restoreStandardStreams: another engine's streams are not touched" begin
    ld, i, o, e = _rss_engine()
    ld2, i2, o2, e2 = _rss_engine()
    LK.setPrologFlagMask!(ld, LK.PLFLAG_EPILOG)
    LK.setStandardStream(ld, LK.SNO_USER_ERROR, o)
    LK.setStandardStream(ld2, LK.SNO_USER_ERROR, o2)
    LK.restoreStandardStreams(ld)
    @test LK.Suser_error(ld) === e
    @test LK.Suser_error(ld2) === o2
    LK.restoreStandardStream(ld2, LK.SNO_USER_ERROR)
    @test LK.Suser_error(ld2) === e2 && LK.Suser_output(ld2) === o2 &&
        LK.Suser_input(ld2) === i2
end
