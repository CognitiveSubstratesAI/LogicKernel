# ORIGINAL: LK-ONLY — the record pools of the local stack (S13POOL, src/pl-gc.jl "THE RECORD POOLS"), white box: they hold the records in use and a
# reserve, grow where a record is taken, and are given back where upstream makes the local stack smaller (`trimStacks(true)`, `freeStacks`).
# Upstream's records are positions of the stack itself, so no goal shows a pool. The depths at the overflow are swipl's (11.1.0, af9e2e7e).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gc.jl, src/pl-setup.jl, src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PO_PROGRAM = raw"""
:- dynamic(f/1).
p(X) :- p(X), q.
p(a).
q.
d(X) :- d(X), q.
n(0) :- !.
n(N) :- N1 is N-1, n(N1), q.
k(N) :- N =:= 0.
k(N) :- N > 0, N1 is N-1, k(N1), q.
k(_) :- fail.
ov(G, F-D) :-
    catch(G, error(E, C), true),
    ( var(E) -> F = none, D = 0 ; F = E, get_dict(depth, C, D) ).
t(M, G, R) :- B is M<<20, set_prolog_flag(stack_limit, B), ov(G, R).
t2(M, G, R-S) :- t(M, G, R), t(M, G, S).
th(M, G, R-S) :-
    thread_self(Me),
    thread_create((t(M, G, R0), thread_send_message(Me, r(R0))), Id),
    gcl(Id),
    thread_join(Id, S),
    thread_get_message(r(R)).
gcl(Id) :-
    repeat,
    assertz(f(1)), retract(f(1)),
    garbage_collect_clauses, garbage_collect_atoms,
    thread_property(Id, status(S)),
    S \== running, !.
job(d16, R) :- t2(16, d(b), R).
job(d32, R) :- t2(32, d(b), R).
job(p16, R) :- t2(16, p(_), R).
job(p32, R) :- t2(32, p(_), R).
job(td16, R) :- th(16, d(b), R).
job(tp16, R) :- th(16, p(_), R).
job(n, R) :- t(16, n(50000), R).
job(k, R) :- t(16, k(20000), R).
job(trim, yes) :- trim_stacks.
job(small, yes) :- n(3).
go(K, A) :- job(K, R), !, format(atom(A), "~w", [R]).
"""

function _po_env()
    gd = LK.PL_global_data{_PO}()
    ld = LK.PL_local_data{_PO}(gd)
    ld.GD = gd
    st = mktempdir() do dir
        f = joinpath(dir, "s13pool.pl")
        write(f, _PO_PROGRAM)
        first(LK.load_file!(gd, ld, f))
    end
    @test st === :ok
    return gd, ld
end

"The answer of `job(k, R)`, written."
function _po_ask(ld, k::Symbol)::String
    q = LK.mk_expr(_PO, _PO[lk_sym(_PO, :go), lk_sym(_PO, k), lk_var(_PO, UInt64(1))])
    r = "no answer"
    for a in LK.query_answers(ld, q)
        r = LK.sym_text(LK.child(a, 3))
        break
    end
    return r
end

_po_lengths(ld)::NTuple{4, Int} =
    (length(ld.frames), length(ld.choices), length(ld.fliframes), length(ld.queries))
const _PO_LEAST = (64, 64, 32, 4)
"The bytes the engine's local stack takes: its cells and its records."
function _po_bytes(ld)::Int
    rec(pool) = isempty(pool) ? 0 : length(pool) * (sizeof(pool[1]) + 16)   # the object, its header, the pool's pointer to it
    side = sum(c -> sizeof(c.value_clause) + 8, ld.choices; init=0)
    return sizeof(ld.slots) + sizeof(ld.slot_values) + side +
           rec(ld.frames) + rec(ld.choices) + rec(ld.fliframes) + rec(ld.queries)
end
_po_size(ld)::Int = ld.lMax + ld.local_spare                                # sizeStackP(local), in positions

@testset "a new engine's pools hold their least number of records" begin
    gd = LK.PL_global_data{_PO}()
    ld = LK.PL_local_data{_PO}(gd)
    @test _po_lengths(ld) == _PO_LEAST
    @test length(ld.slots) == LK.LOCAL_INITIAL
end

@testset "a deep recursion takes the records it uses and a reserve; trim_stacks/0 gives them back" begin
    gd, ld = _po_env()
    @test _po_ask(ld, :small) == "yes"
    first_frame, first_choice = ld.frames[1], ld.choices[1]
    @test _po_ask(ld, :n) == "none-0"                       # 50,000 frames, one choice point at a time
    nf, nc, nl, nq = _po_lengths(ld)
    @test 50_000 < nf <= 51_000 + 51_000 >> 3
    @test nc <= 200 && nl <= 100 && nq <= 20
    @test ld.frames[1] === first_frame                      # the pool grew: its records are the same objects
    @test _po_ask(ld, :trim) == "yes"
    @test all(_po_lengths(ld) .<= _PO_LEAST .+ 32)          # what the goal itself uses, and the reserve
    @test _po_ask(ld, :k) == "none-0"                       # 20,000 frames, a choice point for each
    nf, nc, nl, nq = _po_lengths(ld)
    @test 20_000 < nf <= 21_000 + 21_000 >> 3
    @test 20_000 < nc <= 21_000 + 21_000 >> 3
    @test nl <= 100 && nq <= 20
    @test ld.choices[1] === first_choice
    # the records take less than twice the cells; one pool of each kind for the whole stack took seven times the cells
    @test _po_bytes(ld) < 3 * (sizeof(ld.slots) + sizeof(ld.slot_values))
    @test _po_ask(ld, :trim) == "yes"
    @test all(_po_lengths(ld) .<= _PO_LEAST .+ 32)
    @test length(ld.slots) == length(ld.slot_values) == _po_size(ld)
    # the memory went too, not the length alone
    @test all(v -> length(v.ref.mem) <= 2 * length(v) + 8, (ld.slots, ld.slot_values))
    @test length(ld.frames.ref.mem) < 1000 && length(ld.choices.ref.mem) < 1000
end

# The depths are those of the kernel before S13POOL (2f8ef5476): what the limit counts did not change. swipl 11.1.0 says 232033, 465050, 116025 and
# 232534 for `swipl -g "consult('d.pl'), once(t2(16, d(b), R)), print(R)"` and so on: its toplevel has more of the stacks in use below the goal. In a
# thread, where nothing is below the goal, the depths are equal (the next testset).
@testset "the overflow comes at the depth it had, twice in one engine; the pools are given back: $k" for (
    k, depth, mb
) in (
    (:d16, 232_152, 16), (:d32, 465_169, 32), (:p16, 116_080, 16), (:p32, 232_588, 32)
)
    gd, ld = _po_env()
    @test _po_ask(ld, :small) == "yes"
    GC.gc()
    live = Base.gc_live_bytes()
    r = _po_ask(ld, k)
    m = match(r"^resource_error\(stack\)-(\d+)-\(?resource_error\(stack\)-(\d+)\)?$", r)
    @test m !== nothing
    m === nothing && continue
    a, b = parse(Int, m[1]), parse(Int, m[2])
    @test a == depth
    @test abs(b - a) <= 5                                   # the first answer is on the stacks
    @test all(_po_lengths(ld) .<= _PO_LEAST .+ 32)
    @test length(ld.slots) == length(ld.slot_values) == _po_size(ld) <= 2 * LK.LOCAL_INITIAL
    GC.gc()
    # nothing of the full stack is left: a quarter of the limit is less than its cells alone take
    @test Base.gc_live_bytes() - live < (mb << 20) ÷ 4
end

@testset "an overflow in another thread while clauses and atoms are collected: $k" for (
    k, depth
) in (
    (:td16, 232_433), (:tp16, 116_220)
)
    gd, ld = _po_env()
    r = _po_ask(ld, k)
    m = match(r"^resource_error\(stack\)-(\d+)-true$", r)
    @test m !== nothing
    m === nothing || @test parse(Int, m[1]) == depth        # swipl's
end

@testset "the frames grow under the scan lock, the other pools without it" begin
    gd = LK.PL_global_data{_PO}()
    ld = LK.PL_local_data{_PO}(gd)
    LK._more_frames!(ld, 1)                                 # compiled here, not under the lock
    LK._more_records!(ld, ld.choices, 1)
    LK._more_records!(ld, ld.fliframes, 1)
    LK._more_records!(ld, ld.queries, 1)
    n = _po_lengths(ld)
    lock(ld.scan_lock)                                      # as a clause or atom collection of another thread
    grower = try
        others = Threads.@spawn begin
            LK._more_records!(ld, ld.choices, n[2] + 1)
            LK._more_records!(ld, ld.fliframes, n[3] + 1)
            LK._more_records!(ld, ld.queries, n[4] + 1)
        end
        @test timedwait(() -> istaskdone(others), 60.0; pollint=0.01) === :ok
        @test all(_po_lengths(ld)[2:4] .> n[2:4])
        g = Threads.@spawn LK._more_frames!(ld, n[1] + 1)
        @test timedwait(() -> istaskdone(g), 1.0; pollint=0.01) === :timed_out
        @test length(ld.frames) == n[1]
        g
    finally
        unlock(ld.scan_lock)
    end
    wait(grower)
    @test length(ld.frames) > n[1]
end

# The scanner holds the `scan_lock` and would next take L_TABLE: a foreign frame opened under L_TABLE must not wait for the lock.
@testset "foreign frames are opened under L_TABLE while a scan holds the lock" begin
    gd = LK.PL_global_data{_PO}()
    ld = LK.PL_local_data{_PO}(gd)
    n = length(ld.fliframes) + 8                            # past the pool: it grows
    lock(ld.scan_lock)
    opener = try
        t = Threads.@spawn begin
            LK.PL_LOCK(gd, LK.L_TABLE)
            try
                fids = [LK.PL_open_foreign_frame(ld) for _ in 1:n]
                foreach(f -> LK.PL_close_foreign_frame(ld, f), reverse(fids))
            finally
                LK.PL_UNLOCK(gd, LK.L_TABLE)
            end
        end
        @test timedwait(() -> istaskdone(t), 60.0; pollint=0.01) === :ok
        t
    finally
        unlock(ld.scan_lock)
    end
    wait(opener)
    @test length(ld.fliframes) >= n
end

@testset "a blocked shift keeps the pools; freed stacks keep the least of them" begin
    gd = LK.PL_global_data{_PO}()
    ld = LK.PL_local_data{_PO}(gd)
    LK._more_frames!(ld, 5000)
    LK._more_records!(ld, ld.choices, 5000)
    n = _po_lengths(ld)
    ld.shift_status.blocked += 1
    LK.trimStacks!(ld, true)
    @test _po_lengths(ld) == n
    ld.shift_status.blocked -= 1
    LK.trimStacks!(ld, false)                               # the spares only
    @test _po_lengths(ld) == n
    LK.freeStacks!(ld)
    @test _po_lengths(ld) == _PO_LEAST
    @test isempty(ld.slots) && isempty(ld.slot_values)
    @test isempty(ld.slots.ref.mem) && isempty(ld.slot_values.ref.mem)
    @test LK.allocStacks!(ld)                               # and they can be made again
    LK.emptyStacks!(ld)
    @test _po_lengths(ld) == _PO_LEAST && length(ld.slots) == LK.LOCAL_INITIAL
end
