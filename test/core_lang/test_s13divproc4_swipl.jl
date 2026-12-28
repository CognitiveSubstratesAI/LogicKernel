# ORIGINAL: S13DIVPROC4 — the rest of pl-proc.c, pl-op.c and pl-prof.c (pin 18168e629eab) read function by function against
# src/pl-proc.jl, src/pl-op.jl and src/pl-prof.jl: the differences repaired there.
# Every goal of the programs is true in swipl 10.1.20 (`swipl -g` on the same text, each in a process of its own).
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the predicate attributes and the operator tables: src/pl-proc.jl, src/pl-op.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _D4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# The flag cannot be set back to false in the same process, so each goal gets an engine of its own.
const _D4_PROGRAM = raw"""
s13p(1).
s13p(2).
:- dynamic(s13d/1).
s13d(1).
s13_protect :- set_prolog_flag(protect_static_code, true).
s13_formal(G, F) :- catch((G, F = none), error(F, _), true).

g_protect_dynamic :-
    s13_protect, s13_formal(dynamic(s13p/1), F), F == permission_error(modify, static_procedure, s13p/1),
    \+ predicate_property(s13p(_), dynamic), findall(X, s13p(X), L), L == [1, 2].
g_protect_attribute :-
    s13_protect, s13_formal('$set_predicate_attribute'(s13p(_), dynamic, true), F),
    F == permission_error(modify, static_procedure, s13p/1).
g_protect_no_clauses :-
    s13_protect, s13_formal(dynamic(s13new/1), F), F == none, predicate_property(s13new(_), dynamic),
    assertz(s13new2(1)), predicate_property(s13new2(_), dynamic).
g_protect_to_static :-
    s13_protect, s13_formal(compile_predicates([s13d/1]), F), F == none, \+ predicate_property(s13d(_), dynamic),
    s13_formal(dynamic(s13d/1), F2), F2 == permission_error(modify, static_procedure, s13d/1).
:- dynamic(s13r/2).
:- '$set_source_module'(_, s13opm).
:- op(700, xfx, ===>>).
:- ( current_op(P, T, ===>>) -> true ; P = none, T = none ), assertz(user:s13r(dir, P-T)).
:- ( '$local_op'(P, T, ===>>) -> true ; P = none, T = none ), assertz(user:s13r(loc, P-T)).
:- ( current_op(P, T, user:(===>>)) -> true ; P = none, T = none ), assertz(user:s13r(usr, P-T)).
:- '$set_source_module'(_, user).
g_op_source_module :- s13r(dir, 700-xfx), s13r(loc, none-none), s13r(usr, none-none).
g_op_typein_module :-
    \+ current_op(_, _, ===>>), findall(P-T, current_op(P, T, s13opm:(===>>)), L), L == [700-xfx],
    '$current_typein_module'(O), '$set_typein_module'(s13opm), findall(P-T, current_op(P, T, ===>>), L2),
    '$set_typein_module'(O), L2 == [700-xfx].
g_op_temporary_module :-
    set_module(s13tm:class(temporary)), op(200, fy, s13tm:s13o), op(300, xfx, s13tm:s13o),
    findall(P-T, current_op(P, T, s13tm:s13o), L0), msort(L0, L), L == [200-fy, 300-xfx],
    once(current_op(_, _, s13tm:s13o)), \+ current_op(_, xfy, s13tm:s13o).
g_op_temporary_typein :-
    set_module(s13tm:class(temporary)), op(200, fy, s13tm:s13o), '$current_typein_module'(O), '$set_typein_module'(s13tm),
    findall(P, current_op(P, _, s13tm:s13o), L), '$set_typein_module'(O), L == [200].
g_index :- forall(between(1, 20, I), assertz(s13ix(I))), s13ix(7).
g_unprotected :-
    s13_formal(dynamic(s13p/1), F), F == none, predicate_property(s13p(_), dynamic), findall(X, s13p(X), L), L == [1, 2].
"""

function _d4_new(program::String=_D4_PROGRAM)
    gd = LK.PL_global_data{_D4}()
    ld = LK.PL_local_data{_D4}(gd)
    ld.GD = gd
    f = joinpath(mktempdir(), "s13divproc4.pl")
    write(f, program)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

"Whether the goal `name` of the program is true (false also for an exception)."
function _d4_true(gd, ld, name::Symbol)::Bool
    proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_D4, name)), 0, LK.MODULE_user(gd))
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

const _D4_GOALS = [Symbol(m.captures[1]) for m in eachmatch(r"^(g_\w+) :-"m, _D4_PROGRAM)]

@testset "programs: every goal is true, as in swipl" begin
    @test length(_D4_GOALS) == 10
    @testset "$g" for g in _D4_GOALS
        gd, ld = _d4_new()
        @test _d4_true(gd, ld, g)
    end
end

@testset "setLastModifiedPredicate!: the module's generation only rises (pl-proc.c:1337-1358)" begin
    gd = LK.PL_global_data{_D4}()
    user = LK.MODULE_user(gd)
    def = LK.lookupProcedure(lk_sym(_D4, :s13lm), 1, user).definition
    g0 = user.last_modified
    LK.setLastModifiedPredicate!(gd, def, g0 + UInt64(10))
    @test (def.last_modified, user.last_modified) == (g0 + UInt64(10), g0 + UInt64(10))
    LK.setLastModifiedPredicate!(gd, def, g0 + UInt64(5))          # the predicate's own takes any value, the module's does not sink
    @test (def.last_modified, user.last_modified) == (g0 + UInt64(5), g0 + UInt64(10))
end

@testset "current_op/3 gives the reference to a temporary module back (pl-op.c:595-631)" begin
    @testset "$g" for g in (:g_op_temporary_module, :g_op_temporary_typein)
        gd, ld = _d4_new()
        @test _d4_true(gd, ld, g)
        m = LK.isCurrentModule(gd.modules, lk_sym(_D4, :s13tm))
        @test LK.sym_key(m.class) == LK.sym_key(lk_sym(_D4, :temporary))
        @test (@atomic m.gc_references) == 0
    end
end

# Upstream compiles these three into a debug or maintenance build only, so the oracle cannot answer: the expected texts are read
# from pl-proc.c:2788-2830, :4301-4358 and pl-index.c:2257-2417.
@testset "the debug checks look at the clause indexes too" begin
    gd, ld = _d4_new()
    @test _d4_true(gd, ld, :g_index)
    user = LK.MODULE_user(gd)
    proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_D4, :s13ix)), 1, user)
    def = proc.definition
    ci = only(c for c in def.impl_clauses.clause_indexes if !LK.ISDEADCI(c))
    texts(n) = String[String(sym_text(m[2])) for m in ld.messages[(n + 1):end]]

    @test LK.checkDefinition(ld, def) === nothing
    ci.size += 1
    @test_throws AssertionError LK.checkDefinition(ld, def)
    ci.size -= 1

    # `nindexable` counts the references whose key is 0, as the C does: none of the 20, so the size 20 is reported
    n = length(ld.messages)
    a, h, t = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, a, lk_sym(_D4, :user))
    @test LK.PL_unify_functor(ld, h, lk_sym(_D4, :s13ix), 1)
    LK.PL_cons_functor(ld, t, LK._err_functor(ld, :(:), 2), a, h)
    @test LK.pl_check_definition(ld, t) == LK.FTRUE
    @test count(x -> occursin("has inconsistent clause index->size", x), texts(n)) == 1

    n = length(ld.messages)
    LK.listGenerations!(gd, ld, def, LK.global_generation(gd))
    @test count(x -> occursin("index for", x), texts(n)) == 1
end
