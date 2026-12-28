# ORIGINAL: LK-ONLY — the procedure table of a module (S13PTAB: `procedure_table`, src/pl-incl.jl, for the `Table` of `m->procedures`) and the
# places that add to it: pl-proc.c lookupProcedure, importDefinitionModule; pl-modul.c import (swipl-devel 18168e629eab).
# allow-new-artifact: S13PTAB, the test of the table type its first commit added
# test/core_lang/test_s13ptab_swipl.jl
#   * Oracle (pt rows): the goals `rN(R)` of `_PT_PROGRAM` start Prolog threads that make, enumerate and import procedures at the same time;
#     the answers in `_PT_ROWS` are those of the pin's swipl (10.1.20, three runs, all the same).
#   * A LOST RACE is made certain: this task holds the table's lock, a second task runs the operation until it waits to add (seen in the
#     bytes or the share count it changes before that), this task adds the procedure first, then releases.
#   * The table alone: against `Dict` (contents and order), deletion, an enumeration with additions in it, a copy.
#   * Every wait is bounded (`timedwait`) and ends in a failed test. The expected values outside the pt rows are derived from the C.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13PTAB); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-proc.jl, src/pl-modul.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PT_PROGRAM = raw"""
:- dynamic en_1/1, en_2/1, en_3/1.
en_1(1). en_2(2). en_3(3).
name_(P, I, N) :- atomic_list_concat([P, I], '_', N).
join(Id) :- thread_join(Id, S), ( S == true -> true ; throw(S) ).
threads(N, G) :- findall(Id, ( between(1, N, T), thread_create(call(G, T), Id, []) ), Ids), forall(member(Id, Ids), join(Id)).

add(M, P, K, T) :- forall(between(1, K, I), ( name_(P, I, N), H =.. [N, T], dynamic(M:N/1), assertz(M:H) )).
facts(M, P, K, C) :- findall(X, ( between(1, K, I), name_(P, I, N), H =.. [N, X], M:H ), L), length(L, C).
% four threads make the same 150 predicates: no clause is lost (declared dynamic first, as threads that share a predicate must)
r1(C) :- threads(4, add(ptab1, a, 150)), facts(ptab1, a, 150, C).
% four threads make predicates of their own in one module
own(M, K, T) :- name_(o, T, P), add(M, P, K, T).
r2(C) :- threads(4, own(ptab2, 100)), findall(N, ( current_predicate(ptab2:N/1), sub_atom(N, 0, _, _, o_) ), L), sort(L, L1), length(L1, C).
% predicates are enumerated while another thread makes new ones
enum(0) :- !.
enum(K) :- findall(N, ( current_predicate(N/1), memberchk(N, [en_1,en_2,en_3]) ), L), msort(L, [en_1,en_2,en_3]), K1 is K-1, enum(K1).
r3(ok) :- thread_create(add(user, e, 400, 1), Id, []), enum(20), join(Id).
% several threads import one predicate into one module
imp(M, _) :- forall(between(1, 60, I), ( name_(x, I, N), M:import(ptab4:N/1) )).
r4(C-D) :- add(ptab4, x, 60, 1), forall(between(1, 60, I), ( name_(x, I, N), ptab4:export(N/1) )),
    threads(4, imp(ptab5)), facts(ptab5, x, 60, C),
    findall(I, ( between(1, 60, I), name_(x, I, N), H =.. [N, _], predicate_property(ptab5:H, imported_from(ptab4)) ), L), length(L, D).

c1 :- r1(R), R == 600.
c2 :- r2(R), R == 400.
c3 :- r3(R), R == ok.
c4 :- r4(R), R == 60-60.
ptab7:g(1).
:- ptab7:export(ptab7:g/1).
"""

const _PT_ROWS = [("c1", "600"), ("c2", "400"), ("c3", "ok"), ("c4", "60-60")]

function _pt_load()
    f = joinpath(realpath(mktempdir()), "s13ptab.pl")
    write(f, _PT_PROGRAM)
    gd = LK.PL_global_data{_PT}()
    ld = LK.PL_local_data{_PT}(gd)
    ld.GD = gd
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

_pt_sym(name) = lk_sym(_PT, Symbol(name))

function _pt_holds(gd, ld, name)
    proc = LK.isCurrentProcedure(sym_key(_pt_sym(name)), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
        LK.PL_new_term_ref(ld)
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

"""
Hold the lock of the table `t`, run `f()` on another task until `waits()` says it is about to add, run `first()` here, release. Answers
(whether `waits()` came true, the value of `first()`, the value of `f()`; `nothing` when it did not end).
"""
function _pt_lose(f, t, waits, first; bound=60.0)
    local task, seen, mine
    lock(t.lock)
    try
        task = Threads.@spawn f()
        seen = timedwait(waits, bound; pollint=0.01) === :ok
        mine = first()
    finally
        unlock(t.lock)
    end
    done = timedwait(() -> istaskdone(task), bound; pollint=0.01) === :ok
    return seen, mine, done ? fetch(task) : nothing
end

const _PT_BOX = Base.RefValue{Int}
_pt_table() = LK.procedure_table{_PT_BOX}()
_pt_key(i) = (UInt64(i) * 0x9e3779b97f4a7c15, i % 7)

@testset "s13ptab the table answers as a Dict, in the same order" begin
    t, d = _pt_table(), Dict{Tuple{UInt64, Int}, _PT_BOX}()
    @test isempty(t) && length(t) == 0 && collect(keys(t)) == collect(keys(d))
    same = true
    for i in 1:3000
        b = Ref(i)
        t[_pt_key(i)] = b
        d[_pt_key(i)] = b
        same &= length(t) == length(d) && get(t, _pt_key(i), nothing) === b
        i % 97 == 0 && (same &= collect(keys(t)) == collect(keys(d)))
    end
    @test same
    @test collect(keys(t)) == collect(keys(d))
    @test all(collect(values(t)) .=== collect(values(d)))
    @test all(t[_pt_key(i)][] == i for i in 1:3000)
    @test !haskey(t, _pt_key(3001)) && get(t, _pt_key(3001), nothing) === nothing
    @test_throws KeyError t[_pt_key(3001)]
    c = Ref(-5)                                         # a second value replaces the first
    t[_pt_key(5)] = c
    @test t[_pt_key(5)] === c && length(t) == 3000
end

@testset "s13ptab addHTable answers the value that was there first" begin
    t = _pt_table()
    a, b = Ref(1), Ref(2)
    @test LK.addHTable(t, _pt_key(1), a) === a
    @test LK.addHTable(t, _pt_key(1), b) === a
    @test t[_pt_key(1)] === a && length(t) == 1
    @test !islocked(t.lock)
end

@testset "s13ptab a deleted entry, and the same name again" begin
    t = _pt_table()
    for i in 1:10
        t[_pt_key(i)] = Ref(i)
    end
    before = collect(keys(t))
    delete!(t, _pt_key(4))
    @test length(t) == 9 && !haskey(t, _pt_key(4)) && !(_pt_key(4) in keys(t))
    @test length(collect(t)) == 9
    delete!(t, _pt_key(4))                              # no entry: nothing changes
    delete!(t, _pt_key(99))
    @test length(t) == 9
    b = Ref(44)
    @test LK.addHTable(t, _pt_key(4), b) === b
    @test length(t) == 10 && collect(keys(t)) == before # the name kept its slot
    delete!(t, _pt_key(7))
    for i in 11:200                                     # the deleted entry is not copied to a larger KVS
        t[_pt_key(i)] = Ref(i)
    end
    @test length(t) == 199 && length(collect(t)) == 199 && !haskey(t, _pt_key(7))
    @test all(haskey(t, _pt_key(i)) for i in 1:200 if i != 7)
    @test !islocked(t.lock)
end

@testset "s13ptab an enumeration goes on while entries are added" begin
    t = _pt_table()
    for i in 1:10
        t[_pt_key(i)] = Ref(i)
    end
    seen = Int[]
    next = iterate(t)
    while next !== nothing
        (_, b), state = next
        push!(seen, b[])
        for i in (1000 * length(seen)):(1000 * length(seen) + 50)
            t[_pt_key(i)] = Ref(i)
        end
        next = iterate(t, state)
    end
    @test issubset(1:10, seen) && allunique(seen)
    @test length(t) == 10 + 51 * length(seen)
    # the number of entries is no promise of how many an enumeration answers
    for x in (t, keys(t), values(t))
        @test Base.IteratorSize(typeof(x)) === Base.SizeUnknown()
    end
    writer = Threads.@spawn for i in 100_001:120_000
        t[_pt_key(i)] = Ref(i)
        i % 100 == 0 && yield()
    end
    ok, rounds = true, 0
    while rounds < 20 || (!istaskdone(writer) && rounds < 100_000)
        ks = collect(keys(t))
        ok &= allunique(ks) && issubset(_pt_key.(1:10), ks)
        ok &= all(haskey(t, k) for k in ks)
        rounds += 1
        yield()
    end
    wait(writer)
    @test ok
    @test length(t) == length(collect(t))
end

@testset "s13ptab a read takes no lock" begin
    gd, ld = _pt_load()
    m = LK.MODULE_user(gd)
    k = sym_key(_pt_sym("en_1"))
    look() = (LK.isCurrentProcedure(k, 1, m), length(collect(keys(m.procedures))))
    want = look()                                       # compiled before the wait
    @test want[1] !== nothing
    lock(m.procedures.lock)
    try
        task = Threads.@spawn look()
        @test timedwait(() -> istaskdone(task), 30.0; pollint=0.01) === :ok
        @test istaskdone(task) && fetch(task) == want
    finally
        unlock(m.procedures.lock)
    end
end

@testset "s13ptab tasks that make the same procedures get the same ones" begin
    gd = LK.PL_global_data{_PT}()
    m = LK.lookupModule(gd, _pt_sym("ptab6"))
    names = [_pt_sym("same_$i") for i in 1:300]
    tasks = [Threads.@spawn([LK.lookupProcedure(s, 1, m) for s in names]) for _ in 1:4]
    got = fetch.(tasks)
    @test all(all(got[j] .=== got[1]) for j in 2:4)
    @test length(m.procedures) == 300
    @test all(LK.isCurrentProcedure(sym_key(names[i]), 1, m) === got[1][i] for i in 1:300)
end

@testset "s13ptab lookupProcedure answers the procedure another thread added first (pl-proc.c:154)" begin
    gd = LK.PL_global_data{_PT}()
    m = LK.lookupModule(gd, _pt_sym("ptab6"))
    s = _pt_sym("lost")
    size0 = m.code_size
    seen, mine, theirs = _pt_lose(
        () -> LK.lookupProcedure(s, 2, m), m.procedures,
        () -> m.code_size == size0 + LK.SIZEOF_PROC, () -> LK.lookupProcedure(s, 2, m)
    )
    @test seen
    @test theirs === mine
    @test LK.isCurrentProcedure(sym_key(s), 2, m) === mine && length(m.procedures) == 1
end

@testset "s13ptab importDefinitionModule finds the procedure another thread added first" begin
    gd, ld = _pt_load()
    m = LK.lookupModule(gd, _pt_sym("ptab6"))
    src = LK.isCurrentProcedure(sym_key(_pt_sym("en_1")), 1, LK.MODULE_user(gd))
    def = src.definition
    @test def.shared == 1
    seen, mine, rc = _pt_lose(
        () -> LK.importDefinitionModule(gd, ld, m, def, 0), m.procedures,
        () -> def.shared == 2, () -> LK.lookupProcedure(_pt_sym("en_1"), 1, m)
    )
    @test seen
    @test rc === true
    @test LK.isCurrentProcedure(sym_key(_pt_sym("en_1")), 1, m) === mine
    @test mine.definition === def && def.shared == 2    # it had no definition: it takes `def`
end

@testset "s13ptab import/1 tries again when another thread added first (pl-modul.c:1787)" begin
    gd, ld = _pt_load()
    user = LK.MODULE_user(gd)
    m = LK.lookupModule(gd, _pt_sym("ptab7"))
    def = LK.isCurrentProcedure(sym_key(_pt_sym("g")), 1, m).definition
    @test def.shared == 1
    pi = LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}("ptab7:g/1"), pi)
    seen, mine, rc = _pt_lose(
        () -> LK.import_(gd, ld, pi, 0), user.procedures,
        () -> def.shared == 2, () -> LK.lookupProcedure(_pt_sym("g"), 1, user)
    )
    @test seen
    @test rc === true
    @test LK.isCurrentProcedure(sym_key(_pt_sym("g")), 1, user) === mine
    @test mine.definition === def && def.shared == 2
    @test ((@atomic mine.flags) & LK.PROC_IMPORTED) != 0
end

@testset "s13ptab a copy of the database has a table and a lock of its own" begin
    t = _pt_table()
    for i in 1:40
        t[_pt_key(i)] = Ref(i)
    end
    lock(t.lock)
    y = try
        deepcopy(t)
    finally
        unlock(t.lock)
    end
    @test y !== t && y.lock !== t.lock && !islocked(y.lock)
    @test Set(keys(y)) == Set(keys(t))
    @test all(y[k][] == t[k][] && y[k] !== t[k] for k in keys(t))
    y[_pt_key(41)] = Ref(41)
    @test length(y) == 41 && length(t) == 40
end

@testset "s13ptab Prolog threads make, enumerate and import procedures (swipl 10.1.20)" begin
    gd, ld = _pt_load()
    for (name, answer) in _PT_ROWS
        @testset "$name: $answer" begin
            @test _pt_holds(gd, ld, name)
        end
    end
end
