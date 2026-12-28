# ORIGINAL: S13CSTACK - resource_error(c_stack) and the option c_stack of thread_create/3, against swipl 11.1.0 (af9e2e7e).
#   * ROWS: test_s13cstack_swipl.pl is consulted by the kernel; every answer is compared with swipl's (test_s13cstack_swipl.out).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
# The depths suit Julia's default optimisation: a level of sig_atomic/1 takes 25 kB of C stack there (the frame of the run loop is 22 kB), but
# 160 kB with -O0, where the rows of 200 and 10000 levels answer resource_error(c_stack).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TCS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tcss(x) = lk_sym(_TCS, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _tcs_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_tcss(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TCS, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        t = only(lk_answers(ld, (a:a)...))
        kind(t) === SYM ? sym_text(t) : "not an atom"
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

@testset "S13CSTACK: the rows == swipl 11.1.0, through a program" begin
    gd = LK.PL_global_data{_TCS}()
    ld = LK.PL_local_data{_TCS}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13cstack_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13cstack_swipl.out"))
    @test length(expected) == 15
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_tcs_row(gd, ld, String(name)))" == "$name $answer"
    end
end
