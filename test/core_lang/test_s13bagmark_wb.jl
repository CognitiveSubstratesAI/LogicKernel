# ORIGINAL: S13BAGMARK — white-box test of the findall bags' mutex (pl-bag.c `state->mutex`, `ld.bags_mutex`) and of the push of
# `message_queue_create` under `queueTable_mutex`: a marker waits for a writer and each writer for the marker, a marker task runs
# against an adder task, and the mutex is free after a raising findall/3. No answer of swipl: the holds are read from the C code
# at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the findall bags' mutex and the queue push: src/pl-bag.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "alloc_pin.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"Whether the atom of the word `w` is marked."
_bm_marked(ld, w) =
    LK.ATOM_IS_MARKED(@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references)

"The word of a new atom named `name`, and a term reference to it."
function _bm_atom(ld, name::String)
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, a)
    return LK._atom_word!(ld, a), t
end

_bm_ctx() = LK.control_t{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_bm_new(ld) = LK.pl_new_findall_bag0_va(ld, LK.term_t(0), 0, _bm_ctx())
_bm_destroy(ld) = LK.pl_destroy_findall_bag0_va(ld, LK.term_t(0), 0, _bm_ctx())

# `f` runs in another task while this one holds `ld.bags_mutex`: whether it waited for the mutex, and `seen()` while it did
function _bm_held(f, ld, seen)
    m = ld.bags_mutex
    n = m.collisions
    LK.countingMutexLock(m)
    t = Threads.@spawn f()
    while m.collisions == n && !istaskdone(t)
        yield()
    end
    waited = !istaskdone(t)
    state = seen()
    LK.countingMutexUnlock(m)
    wait(t)
    return waited, state
end

_bm_free(ld) = ld.bags_mutex.lock_count == 0 && (@atomic ld.bags_mutex.owner) === nothing

@testset "S13BAGMARK r01: every writer of the bags waits for the mutex (pl-bag.c)" begin
    db = _RDB()
    ld = db.ld
    _, t = _bm_atom(ld, "bagmark_r01")

    @test _bm_held(() -> _bm_new(ld), ld, () -> length(ld.bags)) == (true, 0)
    @test length(ld.bags) == 1 && _bm_free(ld)
    bag = ld.bags[1]

    add() = LK.add_findall_bag(ld, t, LK.term_t(0))
    @test _bm_held(add, ld, () -> length(bag.answers)) == (true, 0)
    @test length(bag.answers) == 1 && _bm_free(ld)

    av = LK.PL_new_term_refs(ld, 2)                  # -List, +Tail: consecutive
    LK.PL_put_nil(ld, av + 1)
    collect_bag() = LK.pl_collect_findall_bag2_va(ld, av, 2, _bm_ctx())
    @test _bm_held(collect_bag, ld, () -> length(bag.answers)) == (true, 1)
    @test isempty(bag.answers) && _bm_free(ld)

    @test _bm_held(() -> _bm_destroy(ld), ld, () -> length(ld.bags)) == (true, 1)
    @test isempty(ld.bags) && _bm_free(ld)
end

@testset "S13BAGMARK r02: markAtomsFindall waits for the mutex and then sees what was added" begin
    db = _RDB()
    ld = db.ld
    w, t = _bm_atom(ld, "bagmark_r02")
    _bm_new(ld)
    LK.add_findall_bag(ld, t, LK.term_t(0))
    LK.unmarkAtoms(ld.atoms)
    @test _bm_held(() -> LK.markAtomsFindall(ld), ld, () -> _bm_marked(ld, w)) ==
        (true, false)
    @test _bm_marked(ld, w) && _bm_free(ld)
    _bm_destroy(ld)
    LK.unmarkAtoms(ld.atoms)
    before = ld.bags_mutex.count
    LK.markAtomsFindall(ld)                          # no bag: taken and given back
    @test ld.bags_mutex.count == before + 1 && _bm_free(ld)
end

@testset "S13BAGMARK r03: a marker task against an adder task" begin
    db = _RDB()
    ld = db.ld
    w, t = _bm_atom(ld, "bagmark_r03")
    adder = Threads.@spawn for _ in 1:100
        _bm_new(ld)
        for _ in 1:40
            LK.add_findall_bag(ld, t, LK.term_t(0))
        end
        yield()
        _bm_destroy(ld)
    end
    marks = 0
    while !istaskdone(adder)
        LK.markAtomsFindall(ld)
        marks += 1
        yield()
    end
    wait(adder)
    @test marks > 0
    @test isempty(ld.bags) && _bm_free(ld)
    LK.unmarkAtoms(ld.atoms)
end

@testset "S13BAGMARK r04: the mutex is free after findall/3 whose goal raises" begin
    db = _RDB()
    ld = db.ld
    X, L = _rv(1), _rv(2)
    goal = _rf("findall", X, _rf(";", _rf("=", X, _rg(1)), _rf("throw", _rs("x"))), L)
    before = ld.bags_mutex.count
    @test first.(_rcall(db, goal)) == ["exception(x)"]
    @test ld.bags_mutex.count > before
    @test isempty(ld.bags) && _bm_free(ld)
    @test _bm_held(() -> _bm_new(ld), ld, () -> nothing)[1]    # another task can take it
    _bm_destroy(ld)
end

# allocation of one uncontended hold
_bm_pair(m) = (LK.countingMutexLock(m); LK.countingMutexUnlock(m); nothing)
_bm_alloc(m) = @lk_least_allocated _bm_pair(m)

@testset "S13BAGMARK r05: a hold of the bags' mutex allocates nothing" begin
    ld = _RDB().ld
    _bm_alloc(ld.bags_mutex)
    @test _bm_alloc(ld.bags_mutex) == 0
end

@testset "S13BAGMARK r06: message_queue_create pushes on queue_refs under queueTable_mutex" begin
    db = _RDB()
    ld = db.ld
    ts = db.gd.thread
    q = LK.PL_new_term_ref(ld)
    n = length(ts.queue_refs)
    lock(ts.queueTable_mutex)
    task = Threads.@spawn LK.unlocked_message_queue_create(ld, q, 0)
    done = timedwait(() -> istaskdone(task), 5.0)
    pushed = length(ts.queue_refs) - n
    unlock(ts.queueTable_mutex)
    @test done === :timed_out && pushed == 0
    @test fetch(task) !== nothing
    @test length(ts.queue_refs) == n + 1
end
