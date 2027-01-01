# ORIGINAL: LK-ONLY — what a new thread makes (S13THRLOC): the state pools of the non-deterministic built-ins hold nothing before
# their first state, as upstream allocates at the built-in's first call (`allocForeignState`, pl-fli.c).
# test/thread/test_s13thrloc.jl
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-fli.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))
include(joinpath(@__DIR__, "..", "alloc_pin.jl"))

_pools(ld) = [
    getfield(ld, i) for i in 1:fieldcount(typeof(ld)) if
    fieldtype(typeof(ld), i) <: LK.foreign_state_pool
]

# `_task_timedjoin` is one slice: it comes back when the slice is over though the task still runs (a join that does not would
# never let its caller see a signal). First in this file, and with an end of its own, so that a slice that never ends fails here.
@testset "S13THRLOC: a timed join of a running task ends with its slice" begin
    release = Base.Event()
    running = @async wait(release)
    waiter = @async LK._task_timedjoin(running, 0.05)
    @test timedwait(() -> istaskdone(waiter), 60.0; pollint=0.05) === :ok
    notify(release)
    @test fetch(waiter) == false
end

@testset "S13THRLOC: a pool of a new engine holds nothing" begin
    db = _RDB()
    ld = LK._bare_local_data(db.gd)
    pools = _pools(ld)
    @test length(pools) >= 15                   # the pools `PL_local_data` has: an empty list would prove nothing
    @test all(p -> p.live == 0, pools)
    @test !any(p -> isdefined(p, :states) || isdefined(p, :free), pools)
    pool = ld.between_states
    k = LK.alloc_foreign_state!(pool)
    record = pool.states[k]
    @test (k, pool.live, length(pool.states), length(pool.free)) == (1, 1, 1, 0)
    LK.free_foreign_state!(pool, k)
    # the record is kept and handed out again, and that allocates nothing
    @test LK.alloc_foreign_state!(pool) == 1 && pool.states[1] === record
    LK.free_foreign_state!(pool, 1)
    cycle(p) = LK.free_foreign_state!(p, LK.alloc_foreign_state!(p))
    cycle(pool)
    @test @lk_least_allocated(cycle(pool)) == 0
    done = Threads.@spawn nothing
    wait(done)
    @test LK._task_timedjoin(done, 1.0)
    @test @lk_least_allocated(LK._task_timedjoin(done, 1.0)) == 0
end

# Each line is the first call of its built-in in a thread of its own: the pool is made there.
const _THRLOC_PROGRAM = """
:- module(thl, []).
:- dynamic sink/1, d/1, t/1.
d(1). d(2). d(3).
row(X) :- sink(S), format(S, "~q~n", [X]).
in(G) :- thread_create(G, T), thread_join(T, S), (S == true -> true ; row(S)).
g1 :- findall(X, between(1, 3, X), L), row(L).
g2 :- findall(B, clause(d(_), B), L), row(L).
g3 :- assertz(t(1)), assertz(t(2)), findall(X, retract(t(X)), L), row(L).
g4 :- findall(P-T, current_op(P, T, =), L), row(L).
g5 :- findall(x, current_prolog_flag(bounded, _), L), row(L).
g6 :- nb_setval(k, v), findall(K-V, (nb_current(K, V), K == k), L), row(L).
g7 :- recorda(key, 1), recorda(key, 2), findall(X, recorded(key, X), L), row(L).
g8 :- findall(A, current_predicate(thl:d/A), L), row(L).
g9 :- findall(M, (current_module(M), M == thl), L), row(L).
rows :- forall(member(G, [g1,g2,g3,g4,g5,g6,g7,g8,g9]), in(G)).
"""

const _THRLOC_ROWS = [
    "[1,2,3]", "[true,true,true]", "[1,2]", "[700-xfx]", "[x]", "[k-v]", "[2,1]", "[1]",
    "[thl]"
]

function _thrloc_swipl()::Vector{String}
    return mktempdir() do d
        write(joinpath(d, "thl.pl"), _THRLOC_PROGRAM)
        g = "consult('$(joinpath(d, "thl.pl"))'), assertz(thl:sink(user_output)), thl:rows, halt"
        return split(
            read(pipeline(`swipl -q -f none -F none -g $g`; stdin=devnull), String), '\n';
            keepempty=false
        )
    end
end

function _thrloc_lines()::Vector{String}
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    try
        return mktempdir() do d
            write(joinpath(d, "thl.pl"), _THRLOC_PROGRAM)
            out = joinpath(d, "out")
            text = "consult('$(joinpath(d, "thl.pl"))'), open('$out', write, S), assertz(thl:sink(S)), thl:rows, close(S)"
            t = LK.PL_new_term_ref(ld)
            LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
                error("the goal is not read")
            ok = LK.callProlog(gd, ld, LK.MODULE_user(gd).index, t, LK.PL_Q_PASS_EXCEPTION)
            lines = readlines(out)
            ok || push!(lines, "the goal failed or raised")
            return lines
        end
    finally
        LK.TLD_set_LD(nothing)
    end
end

@testset "S13THRLOC: the first enumeration of a built-in in a new thread" begin
    _R_SWIPL && @test _thrloc_swipl() == _THRLOC_ROWS
    @test _thrloc_lines() == _THRLOC_ROWS
end
