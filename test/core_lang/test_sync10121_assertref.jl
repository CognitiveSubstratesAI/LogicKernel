# ORIGINAL: the unit test of assert_term's argument `ref` (swipl-devel V10.1.21, pl-comp.c): the reference to the new clause is made
# BEFORE the clause is added to its predicate. No upstream test file reads the order: the values are those of the C text of 10.1.21.
# test/core_lang/test_sync10121_assertref.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the clauses go through the term layer: src/pl-comp.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _AF_CTX = LK.control_t{_AF}(LK.FRG_FIRST_CALL, UInt(0), nothing)

function _af_new()
    gd = LK.PL_global_data{_AF}()
    ld = LK.PL_local_data{_AF}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The term `text` in a fresh pair of term references, the second unbound."
function _af_read(ld, text::String)
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) || error("read failed")
    return t
end
function _af_def(gd, name::Symbol)
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_AF, name)), 1, LK.MODULE_user(gd))
    return proc === nothing ? nothing : proc.definition
end

@testset "as01 ref is unified with the reference to the clause that was added" begin
    gd, ld = _af_new()
    t = _af_read(ld, "af_p(a)")
    cl = LK.assert_term!(gd, ld, t, 0, LK.CL_END, nothing, nothing, 0, t + 1)
    @test cl isa LK.Clause
    @test LK.PL_get_clref(gd, ld, t + 1) == (1, cl)
    @test _af_def(gd, :af_p).impl_clauses.first_clause.clause === cl
end

@testset "as02 ref 0: no reference is made" begin
    gd, ld = _af_new()
    t = _af_read(ld, "af_p(a)")
    cl = LK.assert_term!(gd, ld, t, 0, LK.CL_END, nothing, nothing, 0, 0)
    @test cl isa LK.Clause && (cl.flags & LK.DBREF_CLAUSE) == 0
end

@testset "as03 a ref that does not unify: the clause is never added" begin
    gd, ld = _af_new()
    t = _af_read(ld, "af_p(a)")
    LK.PL_put_atom(ld, t + 1, lk_sym(_AF, :taken))
    @test LK.assert_term!(gd, ld, t, 0, LK.CL_END, nothing, nothing, 0, t + 1) === nothing
    def = _af_def(gd, :af_p)
    @test (def.flags & LK.P_DYNAMIC) != 0                           # setDynamicDefinition() came first
    @test def.impl_clauses.first_clause === nothing
end

@testset "as04 assertz/2 and asserta/2: the place of the clause, and a bound second argument" begin
    gd, ld = _af_new()
    refs = map((
        (LK.pl_assertz2_va, "af_p(b)"),
        (LK.pl_assertz2_va, "af_p(c)"),
        (LK.pl_asserta2_va, "af_p(a)")
    )) do (f, text)
        t = _af_read(ld, text)
        @test f(ld, t, 2, _AF_CTX) == LK.FTRUE
        rc, cl = LK.PL_get_clref(gd, ld, t + 1)
        @test rc == 1
        cl
    end
    c1 = _af_def(gd, :af_p).impl_clauses.first_clause
    @test c1.clause === refs[3] && c1.next.clause === refs[1] &&
        c1.next.next.clause === refs[2]
    t = _af_read(ld, "af_q(a)")
    LK.PL_put_atom(ld, t + 1, lk_sym(_AF, :taken))
    @test LK.pl_assertz2_va(ld, t, 2, _AF_CTX) == LK.FFALSE     # mustBeVar: before assert_term
    @test _af_def(gd, :af_q) === nothing
end
