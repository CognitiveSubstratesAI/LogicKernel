# ORIGINAL: S13EG (audit D-1619 item 4) — a string's bytes count in statistics(globalused) and against stack_limit, as pl-alloc.c
# `globalBlob`'s cells do (src/pl-alloc.jl). test/core_lang/test_globalblob_swipl.jl — on every term type, a differential against
# swipl. The two systems lay their frames and terms out differently, so every row is a DIFFERENCE between the same measurement for a
# string of `L` characters and for a shorter one: upstream's blob of `len` bytes is `2 + (len+8)÷8` words, so the difference is exact.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _GB_PROG = """
fill([], _).
fill([C|T], C) :- fill(T, C).
used(U) :- statistics(globalused, U).
codes(L, C, Cs) :- length(Cs, L), fill(Cs, C).
grown(L, C, D) :- codes(L, C, Cs), used(A), string_codes(S, Cs), used(B), D is B-A, S \\== x.
undone(L, D) :- codes(L, 0'a, Cs), used(A), \\+ \\+ (string_codes(S, Cs), S \\== x), used(B), D is B-A.
found(L, D) :- codes(L, 0'a, Cs), string_codes(S, Cs), used(A), findall(S, true, R), used(B), D is B-A, R \\== x.
drop(Cs) :- string_codes(S, Cs), S \\== x.
collected(L, D) :- codes(L, 0'a, Cs), garbage_collect, used(A), drop(Cs), garbage_collect, used(B), D is B-A, Cs \\== x.
kept(L, D) :- codes(L, 0'a, Cs), garbage_collect, used(A), string_codes(S, Cs), garbage_collect, used(B), D is B-A, S \\== Cs.
more(G, L0, L, N) :- call(G, L0, D0), call(G, L, D), N is D-D0.
narrow(r(A, B, C, D)) :-
    more(a, 0, 6, A), more(a, 0, 7, B), more(a, 0, 8, C), more(a, 0, 100000, D).
a(L, D) :- grown(L, 0'a, D).
latin(N) :- more(e, 0, 100000, N).
e(L, D) :- grown(L, 233, D).
wide(r(A, B)) :- more(w, 0, 100, A), more(w, 0, 100000, B).
w(L, D) :- grown(L, 955, D).
tbt(N) :- more(undone, 0, 100000, N).
tfindall(N) :- more(found, 0, 100000, N).
tcollected(N) :- more(collected, 0, 100000, N).
tkept(N) :- more(kept, 0, 100000, N).
double(S) :- string_concat(S, S, T), double(T).
hold(0, S, S) :- !.
hold(N, _, S) :-
    string_concat("round ", N, T), N1 is N-1,
    ( N mod 1000 =:= 1 -> garbage_collect ; true ),
    hold(N1, T, S).
thold(r(A, F, S, B)) :- string_concat("old ", 1, A), F is 3/2.0, hold(20000, "", S), B = f(S, F, A).
tover(R) :- catch(double("aaaaaaaaaaaaaaaa"), error(E, _), true), R = E.
"""

const _GB_GOALS = (
    "narrow", "latin", "wide", "tbt", "tfindall", "tcollected", "tkept", "thold", "tover"
)

"8 000 000 bytes in words: swipl's `stack_limit` below."
const _GB_LIMIT = 8_000_000 ÷ 8

@testset "string bytes on the global stack, as swipl" begin
    goals = _R[_rf(n, _rv(60)) for n in _GB_GOALS]
    db = _RDB()
    f = joinpath(mktempdir(), "gb.pl")
    write(f, _GB_PROG)
    st, _ = LK.load_file!(db.gd, db.ld, f)
    @assert st === :ok "test_globalblob_swipl: the program did not load: $st"
    db.ld.stacks_limit = _GB_LIMIT
    ours = _rlines(db, goals)
    @test count(==("end"), ours) == length(goals)
    # swipl's answers (measured 2026-12-22, the program above)
    @test "narrow(r(0,8,8,100000)) det" in ours
    @test "latin(100000) det" in ours
    @test "wide(r(400,400000)) det" in ours
    @test "tbt(0) det" in ours
    @test "tfindall(100000) det" in ours
    @test "tcollected(0) det" in ours
    @test "tkept(100000) det" in ours
    # S13G1D: twenty collections of a loop that holds its newest string over two older values: each word still names its own value
    @test "thold(r(\"old 1\",1.5,\"round 1\",f(\"round 1\",1.5,\"old 1\"))) det" in ours
    @test "tover(resource_error(stack)) det" in ours
    @test db.ld.gblob >= 0 && db.ld.gblob == sum(db.ld.vblob; init=0)
    @test length(db.ld.vblob) == length(db.ld.vtable)
    if _R_SWIPL
        theirs = _rswipl(
            Tuple{_R, Union{Nothing, _R}}[], goals;
            extra=":- set_prolog_flag(stack_limit, 8000000).\n" * _GB_PROG
        )
        @test ours == theirs
        ours == theirs || @info "globalBlob differential" ours theirs
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end
