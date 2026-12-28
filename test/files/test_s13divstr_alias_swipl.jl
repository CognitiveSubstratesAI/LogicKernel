# ORIGINAL: a differential of a stream's aliases, of the source location after a close, and of a standard stream another thread closed
# test/files/test_s13divstr_alias_swipl.jl — (os/pl-file.c aliasStream, unaliasStream, freeStream, get_stream_handle) with swipl. The rows
# are test_s13divstr_alias_swipl.pl, run by its all/1 in a fresh directory; the .out holds swipl 11.1.0's lines (af9e2e7e).
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _ALIAS_PL = joinpath(@__DIR__, "test_s13divstr_alias_swipl.pl")
const _ALIAS_OUT = joinpath(@__DIR__, "test_s13divstr_alias_swipl.out")

# the text of the atom that all/1 of the program `path` answers, run in a fresh directory
function _alias_all(path::String)::String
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

@testset "S13DIVSTR3: aliases, the source being read, a closed standard stream" begin
    want = split(chomp(read(_ALIAS_OUT, String)), '\n')
    got = split(chomp(_alias_all(_ALIAS_PL)), '\n')
    @test length(want) == 14
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end
end
