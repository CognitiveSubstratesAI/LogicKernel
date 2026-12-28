# ORIGINAL: a differential of the output redirect, of open/4's locale option and of wait_for_input/3 — test/files/test_s13divstr_redirect_swipl.jl —
# (os/pl-file.c setupOutputRedirect, closeOutputRedirect, popOutputContext, openStream, open_null_stream, wait_for_input) with swipl. The rows
# are test_s13divstr_redirect_swipl.pl, run by its all/1 in a fresh directory; the .out holds swipl 11.1.0's lines (af9e2e7e).
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _REDIR_PL = joinpath(@__DIR__, "test_s13divstr_redirect_swipl.pl")
const _REDIR_OUT = joinpath(@__DIR__, "test_s13divstr_redirect_swipl.out")

# the text of the atom that all/1 of the program `path` answers, run in a fresh directory
function _redir_all(path::String)::String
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

@testset "S13DIVSTR4: the output redirect, the locale option, wait_for_input/3" begin
    want = split(chomp(read(_REDIR_OUT, String)), '\n')
    got = split(chomp(_redir_all(_REDIR_PL)), '\n')
    @test length(want) == 18
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end
end

# swipl writes this message to the process's standard error, which no goal can read: the text is pl-file.c:1723's
@testset "S13DIVSTR4: popOutputContext says that the waiting output was closed" begin
    ld = LK.PL_local_data{_TL}(LK.PL_global_data{_TL}())
    memory() = (Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0))
    data, size = memory()
    err = LK.Sopenmem(ld, data, size, "w")
    ld.S__iob[LK.SNO_USER_ERROR + 1] = err                  # Serror; user_error is another stream and gets nothing
    udata, usize = memory()
    uerr = LK.Sopenmem(ld, udata, usize, "w")
    LK.setStandardStream(ld, LK.SNO_USER_ERROR, uerr)
    out = LK.Sopenmem(ld, memory()..., "w")
    LK.setStandardStream(ld, LK.SNO_CURRENT_OUTPUT, out)
    LK.pushOutputContext(ld, LK.Sopenmem(ld, memory()..., "w"))
    LK.Sclose(out, ld)
    LK.popOutputContext(ld)
    @test LK.Scurout(ld) === LK.Suser_output(ld)
    LK.Sflush(err)
    @test String(data[][1:size[]]) == "[1] current_output closed; set to user_output\n"
    LK.Sflush(uerr)
    @test usize[] == 0
end

@testset "S13DIVSTR4: bytes a Julia IO holds count as input" begin
    io = IOBuffer()
    write(io, "abc")
    held = LK.Sjulia_io(seekstart(io), true)
    empty = LK.Sjulia_io(IOBuffer(), true)
    fds = [LK._PollFd(Cint(-1), LK._POLLIN, Cshort(0)) for _ in 1:3]
    hs = Union{Nothing, LK.Sjulia_io}[nothing, held, empty]
    @test LK.S__poll(nothing, hs, fds, 0) == 1              # (poll(2) ignores a negative descriptor)
    @test [f.revents for f in fds] == [0, LK._POLLIN, 0]
    @test LK.S__poll(nothing, hs[[1, 3]], fds[[1, 3]], 0) == 0
end
