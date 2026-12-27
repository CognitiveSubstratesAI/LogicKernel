# ORIGINAL: S13UPTEST2, a differential of the loop of tests/db/test_abolish.pl (swipl-devel 18168e629eab) against swipl
# asserta/1 and abolish/1 in turn on the same predicates: abolish/1 walks every clause still in the list, erased or not (pl-proc.c
# removeClausesPredicate), so the loop is only fast when registerDirtyDefinition has clause GC started as it goes (pl-proc.c:2625).
# t_abolish, t_again: the erased clauses stay fewer than the rounds. t_no_cgc (the control): with the three factors of
# '$cgc_params'/6 out of reach nothing is collected and they pile up.
# The flag gc_thread is false in every row: the signal is raised in the engine that runs the loop, on both systems.
# UNTESTED: nothing was run on the kernel when this was written.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones

using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _U2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _U2_SWIPL = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
_U2_SWIPL === nothing &&
    @info "ABOLISH DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."

const _U2_PROGRAM = raw"""
:- dynamic(u2_a/3).
rounds(N) :- between(1, N, _), u2_round, fail.
rounds(_).
u2_round :-
    asserta(u2_a(_, _, _)), asserta(u2_b(_, _, _, _)), asserta(u2_b(_, _, _, _)),
    abolish(u2_a/3), abolish(u2_b/4), abolish(u2_none/2).
u2_left(N, R) :-
    set_prolog_flag(gc_thread, false),
    garbage_collect_clauses, statistics(erased_clauses, E0),
    rounds(N), statistics(erased_clauses, E1),
    D is E1 - E0, ( D < N -> R = bounded ; R = piled_up ).
t_abolish(R) :- u2_left(2000, R).
t_no_cgc(R) :-
    '$cgc_params'(A, B, C, 0, 1000000000, 1000000000),
    u2_left(500, R),
    '$cgc_params'(_, _, _, A, B, C).
t_again(R) :- u2_left(2000, R).
"""
# swipl 10.1.20
const _U2_EXPECTED = ["t_abolish bounded", "t_no_cgc piled_up", "t_again bounded"]
const _U2_NAMES = String[String(first(split(e, ' '))) for e in _U2_EXPECTED]

function _u2_kernel(path::String)::Vector{String}
    gd = LK.PL_global_data{_U2}()
    ld = LK.PL_local_data{_U2}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    st === :ok || return ["consult failed"]
    out = String[]
    for name in _U2_NAMES
        proc = LK.isCurrentProcedure(
            sym_key(lk_sym(_U2, Symbol(name))), 1, LK.MODULE_user(gd)
        )
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, mk_var(_U2, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(out, "$name " * String(sym_text(only(lk_answers(ld, (a:a)...)))))
        else
            push!(out, rc == LK.PL_S_EXCEPTION ? "$name exception" : "$name failed")
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return out
end

function _u2_swipl(path::String)::Vector{String}
    goal =
        "consult('$path'), forall(member(P, [" * join(_U2_NAMES, ",") *
        "]), (call(P, R) -> format('~w ~w~n', [P, R]) ; format('~w failed~n', [P]))), halt"
    cmd = `swipl -q -f none -F none -g $goal`
    out = read(pipeline(cmd; stdin=devnull, stderr=devnull), String)
    return String.(split(chomp(out), '\n'; keepempty=false))
end

@testset "clause GC starts by itself while asserta/1 and abolish/1 alternate, as swipl's" begin
    mktempdir() do d
        f = joinpath(d, "uptest2.pl")
        write(f, _U2_PROGRAM)
        @test _u2_kernel(f) == _U2_EXPECTED
        if _U2_SWIPL !== nothing
            @test _u2_swipl(f) == _U2_EXPECTED
        end
    end
end
