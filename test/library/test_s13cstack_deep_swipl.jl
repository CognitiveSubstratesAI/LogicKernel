# ORIGINAL: S13CSTACK - the walks over a term nested 200000 levels, against swipl 11.1.0 (af9e2e7e).
#   * ROWS: test_s13cstack_deep_swipl.pl is consulted by the kernel; every answer is compared with swipl's (test_s13cstack_deep_swipl.out).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TCD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tcds(x) = lk_sym(_TCD, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _tcd_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_tcds(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TCD, LK.fresh_var_keys!(1)), pvm)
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

@testset "S13CSTACK deep terms: the rows == swipl 11.1.0, through a program" begin
    gd = LK.PL_global_data{_TCD}()
    ld = LK.PL_local_data{_TCD}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13cstack_deep_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13cstack_deep_swipl.out"))
    @test length(expected) == 36
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_tcd_row(gd, ld, String(name)))" == "$name $answer"
    end
end

# ORIGINAL: `hash` and `show` of the default term walk with a stack of their own; no upstream counterpart (a term as a Julia value).
@testset "S13CSTACK deep terms: hash and show of a DefaultTerm" begin
    D = LK.DefaultTerm
    a = LK.mk_sym(D, :a)
    function nested(n::Int)
        t = a
        for _ in 1:n
            t = LK.mk_expr(D, D[LK.mk_sym(D, :f), t, LK.mk_sym(D, :b)])
        end
        return t
    end
    @test sprint(show, nested(2)) == "(f (f a b) b)"
    @test hash(nested(3)) == hash(nested(3)) && hash(nested(3)) != hash(nested(2))
    t = nested(200_000)
    @test hash(t) == hash(nested(200_000)) && t == nested(200_000)
    @test length(sprint(show, t)) == 6 * 200_000 + 1    # "(f " and " b)" a level, and the atom
end
