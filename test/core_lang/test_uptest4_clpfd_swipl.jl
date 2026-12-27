# ORIGINAL: S13UPTEST4, a differential of tabled calls whose arguments carry clpfd attributes (the unit tabling_clpfd of
# tests/tabling/test_tabling.pl, swipl-devel 18168e629eab, whose test fib_error is `fib(N, 13)`) against swipl 10.1.20.
# The rows go from the parts to the whole, so a failing row names the layer: a* library(clpfd) alone, b* trie_gen/2 and small tables
# read with an attributed argument, c* and d* the tabled Fibonacci relation, e* the tables it leaves behind, f* the same without
# library(clpfd): a tabled call inside a tabled call whose argument is attributed (freeze/2, a hook), and the terms of the answer tables.
# The f* rows are the small form of c4 (S13UPTEST5): an attributed variable is ONE argument of the table's ret/N (pl-tabling.c 2951, 2984).
# Every expected line is swipl's own; with `swipl` on PATH the same program is run there again.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones

using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _U4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _U4_SWIPL = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
_U4_SWIPL === nothing &&
    @info "TABLED CLPFD DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."

const _U4_PROGRAM = raw"""
:- use_module(library(clpfd)).
ufib(1, 1).
ufib(2, 2).
ufib(N, X) :-
    N #> 2, N #< 10, N1 #= N-1, N2 #= N-2,
    ufib(N1, X1), ufib(N2, X2), X #= X1+X2.
:- table tfib/2.
tfib(1, 1).
tfib(2, 2).
tfib(N, X) :-
    N #> 2, N #< 10, N1 #= N-1, N2 #= N-2,
    tfib(N1, X1), tfib(N2, X2), X #= X1+X2.
:- table p/2.
p(1, a).
p(2, b).
p(3, c).
:- table s/2.
s(N, X) :- N #> 2, N #< 5, X = w.
s(1, u).
s(4, v).
:- table lev/2.
lev(1, a).
lev(2, b).
lev(N, X) :- N #> 2, N #< 5, M #= N-1, lev(M, X).
abc(T) :- trie_new(T), trie_insert(T, r(1, a)), trie_insert(T, r(2, b)), trie_insert(T, r(3, c)).
:- table fa/1, fb/1, fr/2, ft/2, fu/2.
fa(1). fa(2). fa(3). fa(4).
fb(1). fb(2). fb(3). fb(4).
fr(X, Y) :- freeze(X, Y = X), fa(X), fb(Y).
ft(X, Y) :- fa(X), Y = X.
fu(X, Y) :- freeze(X, Y = X), ft(X, _).
fhook:attr_unify_hook(st(_), V) :- integer(V).
% the answers of the tables of the f* predicates, as the ret/N terms the tries hold
frets(L) :-
    findall(D-K,
            ( current_table(user:G, T), functor(G, D, _), memberchk(D, [fa, ft]),
              findall(K0, ( trie_gen(T, K0), numbervars(K0, 0, _) ), K1), msort(K1, K) ),
            L0),
    msort(L0, L).
% the tables of tfib/2: what is known of the first argument and the number of answers
tables(L) :-
    findall(D-C,
            ( current_table(user:V, T), V = tfib(N, _),
              ( integer(N) -> D = N ; fd_dom(N, D) ),
              ( trie_property(T, value_count(C)) -> true ; C = 0 ) ),
            L0),
    msort(L0, L).

g(a1, [DN, DM]) :- N #> 2, N #< 10, M #= N-1, M #> 2, fd_dom(N, DN), fd_dom(M, DM).
g(a1b, [DA, DB, DC]) :- A in 2..8, B #= A+1, C #= A-1, A #> 2, fd_dom(A, DA), fd_dom(B, DB), fd_dom(C, DC).
g(a1c, L) :- N #> 2, N #< 10, M #= N-1, findall(N, member(M, [1,2,3,8,9]), L).
g(a2, L) :- findall(N, ufib(N, 5), L).
g(a2b, L) :- findall(N-X, ufib(N, X), L).
g(b0, L) :- abc(T), findall(X-Y, trie_gen(T, r(X, Y)), L0), sort(L0, L).
g(b1, L) :- abc(T), freeze(X, true), findall(X-Y, trie_gen(T, r(X, Y)), L0), sort(L0, L).
g(b2, L) :- abc(T), freeze(X, true), freeze(Y, true), findall(X-Y, trie_gen(T, r(X, Y)), L0), sort(L0, L).
g(b2b, L) :- abc(T), freeze(X, X > 1), findall(X-Y, trie_gen(T, r(X, Y)), L0), sort(L0, L).
g(b2c, L) :- abc(T), X in 2..3, findall(X-Y, trie_gen(T, r(X, Y)), L0), sort(L0, L).
g(b2d, L) :- abc(T), X in 2..3, Z #= X+1, findall(X-Y-Z, trie_gen(T, r(X, Y)), L0), sort(L0, L).
g(b2e, L) :- abc(T), freeze(X, X > 1), findall(X-Y, trie_gen_compiled(T, r(X, Y)), L0), sort(L0, L).
g(b3, [L1, L2]) :- freeze(X, true), findall(X-Y, p(X, Y), A), findall(X-Y, p(X, Y), B), sort(A, L1), sort(B, L2).
g(b3b, [L1, L2]) :- X in 2..3, findall(X-Y, p(X, Y), A), findall(X-Y, p(X, Y), B), sort(A, L1), sort(B, L2).
g(b4, [L1, L2]) :- findall(D-X, (s(N, X), (integer(N) -> D = N ; fd_dom(N, D))), A),
    findall(D-X, (s(N, X), (integer(N) -> D = N ; fd_dom(N, D))), B), sort(A, L1), sort(B, L2).
g(b5, L) :- findall(N-X, lev(N, X), L0), sort(L0, L).
g(c1, [A, B, C, D]) :- findall(X, tfib(2, X), A), findall(X, tfib(2, X), B), findall(X, tfib(1, X), C), findall(X, tfib(1, X), D).
g(c1b, L) :- X #> 1, X #< 3, findall(X-Y, tfib(X, Y), L).
g(c2, L) :- findall(X, tfib(3, X), L).
g(c3, L) :- N in 2..3, findall(N-X, tfib(N, X), L0), sort(L0, L).
g(c4, L) :- N in 2..4, findall(N-X, tfib(N, X), L0), sort(L0, L).
g(c5, L) :- N in 2..8, findall(N-X, tfib(N, X), L0), sort(L0, L).
g(c6, L) :- N in 2..8, _ #= N+1, findall(N-X, tfib(N, X), L0), sort(L0, L).
g(d1, L) :- findall(N, tfib(N, 5), L).
g(d2, L) :- findall(N-X, tfib(N, X), L0), sort(L0, L).
g(d3, L) :- findall(N, tfib(N, 13), L).
g(e1, L) :- findall(N, tfib(N, _), _), tables(L).
g(e2, L) :- N in 2..4, findall(N, tfib(N, _), _), tables(L).
g(f1, L) :- freeze(X, true), findall(X-Y, fr(X, Y), L0), sort(L0, L).
g(f2, L) :- freeze(X, true), findall(X-Y, ft(X, Y), L0), sort(L0, L).
g(f3, L) :- put_attr(X, fhook, st(_)), findall(X-Y, ft(X, Y), L0), sort(L0, L).
g(f4, L) :- put_attr(X, fhook, st(Z)), findall(X-Z, ft(X, Z), L0), sort(L0, L).
g(f5, L) :- freeze(X, true), findall(X-Y, fu(X, Y), L0), sort(L0, L).
g(f6, L) :- freeze(X, true), freeze(Y, true), findall(X-Y, ft(X, Y), L0), sort(L0, L).
g(f7, L) :- freeze(X, true), ( ft(X, _), fail ; true ), frets(L).
g(f8, L) :- put_attr(X, fhook, st(_)), ( ft(X, _), fail ; true ), frets(L).

row(Name, R) :-
    abolish_all_tables,
    ( catch(g(Name, T), E, true)
    -> ( nonvar(E) -> ( E = error(F, _) -> T1 = raised(F) ; T1 = raised(E) ) ; T1 = T )
    ;  T1 = failed ),
    format(atom(R), '~q', [T1]).
"""
# swipl 10.1.20
const _U4_EXPECTED = [
    "clpfd without tabling" => [
        "a1 [4..9,3..8]",
        "a1b [3..8,4..9,2..7]",
        "a1c [3,4,9]",
        "a2 [4]",
        "a2b [1-1,2-2,3-3,4-5,5-8,6-13,7-21,8-34,9-55]",
    ],
    "trie_gen/2 and small tables with an attributed argument" => [
        "b0 [1-a,2-b,3-c]",
        "b1 [1-a,2-b,3-c]",
        "b2 [1-a,2-b,3-c]",
        "b2b [2-b,3-c]",
        "b2c [2-b,3-c]",
        "b2d [2-b-3,3-c-4]",
        "b2e [2-b,3-c]",
        "b3 [[1-a,2-b,3-c],[1-a,2-b,3-c]]",
        "b3b [[2-b,3-c],[2-b,3-c]]",
        "b4 [[1-u,4-v,3..4-w],[1-u,4-v,3..4-w]]",
        "b5 [1-a,2-b,3-b,4-b]",
    ],
    "tfib/2 with a bound or a constrained first argument" => [
        "c1 [[2],[2],[1],[1]]",
        "c1b [2-2]",
        "c2 [3]",
        "c3 [2-2,3-3]",
        "c4 [2-2,3-3,4-5]",
        "c5 [2-2,3-3,4-5,5-8,6-13,7-21,8-34]",
        "c6 [2-2,3-3,4-5,5-8,6-13,7-21,8-34]",
    ],
    "tfib/2 with a free first argument" => [
        "d1 [4]",
        "d2 [1-1,2-2,3-3,4-5,5-8,6-13,7-21,8-34,9-55]",
        "d3 [6]",
    ],
    "the tables tfib/2 leaves behind" => [
        "e1 [1-1,2-1,3-1,4-1,5-1,6-1,7-1,2..3-2,2..4-3,2..5-4,2..6-5,2..7-6,2..8-7,inf..sup-9]",
        "e2 [1-1,2-1,2..3-2,2..4-3]",
    ],
    "without library(clpfd): an attributed argument is one argument of ret/N" => [
        "f1 [1-1,2-2,3-3,4-4]",
        "f2 [1-1,2-2,3-3,4-4]",
        "f3 [1-1,2-2,3-3,4-4]",
        "f4 [1-1,2-2,3-3,4-4]",
        "f5 [1-1,2-2,3-3,4-4]",
        "f6 [1-1,2-2,3-3,4-4]",
        "f7 [fa-[ret(1),ret(2),ret(3),ret(4)],ft-[ret(1,1),ret(2,2),ret(3,3),ret(4,4)]]",
        "f8 [fa-[ret(1,A),ret(2,A),ret(3,A),ret(4,A)],ft-[ret(1,A,1),ret(2,A,2),ret(3,A,3),ret(4,A,4)]]",
    ],
]
_u4_name(line::String)::String = String(first(split(line, ' ')))

"The kernel's line for the row `name`: the atom row/2 answers with."
function _u4_row(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, name::String
)::String where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, :row)), 2, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$name undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, a + 1, lk_sym(T, Symbol(name)), LK.PutVarMap())
    LK.putSlotValue!(ld, a + 2, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    line = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        "$name " * String(sym_text(last(lk_answers(ld, (a:(a + 1))...))))
    else
        rc == LK.PL_S_EXCEPTION ? "$name exception" : "$name failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return line
end

function _u4_swipl(path::String)::Vector{String}
    names = join([_u4_name(e) for (_, es) in _U4_EXPECTED for e in es], ",")
    goal =
        "consult('$path'), forall(member(N, [$names]), " *
        "(row(N, R), format('~w ~w~n', [N, R]))), halt"
    cmd = `swipl -q -f none -F none -g $goal`
    out = read(pipeline(cmd; stdin=devnull, stderr=devnull), String)
    return String.(split(chomp(out), '\n'; keepempty=false))
end

@testset "tabled calls with clpfd attributes answer as swipl's [$(nameof(_U4))]" begin
    mktempdir() do d
        f = joinpath(d, "uptest4.pl")
        write(f, _U4_PROGRAM)
        gd = LK.PL_global_data{_U4}()
        ld = LK.PL_local_data{_U4}(gd)
        st, _ = LK.load_file!(gd, ld, f)
        @test st === :ok
        for (part, lines) in _U4_EXPECTED
            @testset "$part" begin
                for want in lines
                    @test _u4_row(gd, ld, _u4_name(want)) == want
                end
            end
        end
        if _U4_SWIPL !== nothing
            @test _u4_swipl(f) == reduce(vcat, last.(_U4_EXPECTED))
        end
    end
end
