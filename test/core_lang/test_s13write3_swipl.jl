# ORIGINAL: the signals of writeTerm, the limits of write_size/4 and write_term/2's options (pl-write.c) against swipl 11.1.0.
# test_s13write3_swipl.pl is consulted by the kernel; every row's answer is compared with swipl's, captured in
# test_s13write3_swipl.out (`swipl -q -f none -F none -g "go,halt"` with a driver that prints each row's name and answer).
# UNVERIFIED on the kernel: written without a Julia run, the gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-write.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _W3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_w3s(x) = lk_sym(_W3, Symbol(x))

# a booted database that has consulted the rows, its engine that of the calling task (thread_signal/2 names it)
function _w3_db()
    gd = LK.PL_global_data{_W3}()
    ld = LK.PL_local_data{_W3}(gd)
    ld.GD = gd
    LK.TLD_set_LD(ld)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13write3_swipl.pl"))
    return gd, ld, st
end

# the first answer of `name/1` of `user`, as text
function _w3_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_w3s(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_W3, LK.fresh_var_keys!(1)), LK.PutVarMap())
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

@testset "rows == swipl: a signal between two levels, write_size/4, write_term/2" begin
    expected = readlines(joinpath(@__DIR__, "test_s13write3_swipl.out"))
    @test length(expected) == 56
    try
        gd, ld, st = _w3_db()
        @test st === :ok
        for line in expected
            name, answer = split(line, ' '; limit=2)
            @test "$name $(_w3_row(gd, ld, String(name)))" == "$name $answer"
        end
    finally
        LK.TLD_set_LD(nothing)
    end
end

@testset "writeTopTerm locks its stream (pl-write.c:2772, 2796)" begin
    # Expected by hand: swipl has no Prolog view of a stream's lock count.
    gd = LK.PL_global_data{_W3}()
    ld = LK.PL_local_data{_W3}(gd)
    ld.GD = gd
    fid = LK.PL_open_foreign_frame(ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(ld, bufp, sizep, "w")
    o = LK.write_options(gd, ld, s)
    a = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, a, _w3s("a"))
    @test LK.writeTopTerm(a, 1200, o)
    @test s.locks == 0
    # X = f(X), cycles(false): the error returns in front of Sunlock
    x = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_functor(ld, x, _w3s("f"), 1) && LK.PL_unify_arg(ld, 1, x, x)
    o.flags |= LK.PL_WRT_NO_CYCLES
    @test !LK.writeTopTerm(x, 1200, o)
    @test LK.PL_exception(ld, 0) != 0
    @test s.locks == 1
    LK.PL_clear_exception(ld)
    LK.Sclose(s, ld)
    LK.PL_close_foreign_frame(ld, fid)
end
