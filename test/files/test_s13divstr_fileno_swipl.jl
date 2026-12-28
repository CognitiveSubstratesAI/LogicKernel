# ORIGINAL: a differential of the file number of a stream (os/pl-stream.c S__fileno, os/pl-file.c stream_file_no_prop) with swipl
# test/files/test_s13divstr_fileno_swipl.jl — the rows are test_s13divstr_fileno_swipl.pl, run by its all/1 in a fresh directory; the
# .out holds swipl 11.1.0's lines (af9e2e7e). Below them: S_control of the kernel's own function sets (pl-stream.c Scontrol_file,
# Scontrol_pipe, Scontrol_memfile at 18168e629eab), expected values read off the C.
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DIVFN_PL = joinpath(@__DIR__, "test_s13divstr_fileno_swipl.pl")
const _DIVFN_OUT = joinpath(@__DIR__, "test_s13divstr_fileno_swipl.out")

# the text of the atom that all/1 of the program `path` answers, run in a fresh directory
function _divfn_all(path::String)::String
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    st === :ok || return "not loaded"
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_TL, :all)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = mktempdir(d -> cd(() -> LK.PL_next_solution(gd, ld, qid), d))
        (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || return "no answer: $rc"
        return sym_text(only(lk_answers(ld, (a:a)...)))
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

@testset "S13DIVSTR2: file_no/1, nlink/1, close_on_exec/1, reposition/1, the encoding of a memory stream, wait_for_input/3" begin
    want = split(chomp(read(_DIVFN_OUT, String)), '\n')
    got = split(chomp(_divfn_all(_DIVFN_PL)), '\n')
    @test length(want) > 40
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end
end

@testset "S13DIVSTR2: S_control asks the kernel's own function sets" begin
    mktempdir() do d
        path = joinpath(d, "f")
        write(path, "hello")
        s, errno = LK.Sopen_file(path, "r")
        @test errno == 0
        n = Ref(Int64(0))
        @test LK.S_control(s, LK.SIO_GETFILENO, n) == 0 && n[] == LK.Sfileno(s) > 2
        @test LK.S_control(s, LK.SIO_GETSIZE, n) == 0 && n[] == 5
        @test LK.Ssize(s) == 5
        @test LK.S_control(s, LK.SIO_FLUSHOUTPUT, nothing) == 0
        @test LK.S_control(s, LK.SIO_SETENCODING, Ref(LK.ENC_UTF8)) == 0
        @test LK.S_control(s, LK.SIO_GETREPOSITION, n) == -1
        @test LK.S_control(s, LK.SIO_LASTERROR, Ref{Union{Nothing, String}}(nothing)) == -1
        fd = LK.Sfileno(s)
        @test LK.S__fstat(fd).size == 5
        LK.Sclose(s)
        @test LK.S__fstat(fd) === nothing && LK.S__fstat(-1) === nothing
    end
    t = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")
    @test LK.S_control(t, LK.SIO_GETSIZE, Ref(Int64(0))) == LK.SCONTROL_NONE
    @test LK.Sfileno(t) == -1
end
