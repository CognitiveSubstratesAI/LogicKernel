# ORIGINAL: S13ONETHR — the locks and atomics of the C that were left out while the kernel had one thread, on every term type.
#   * functor table: pl-funct.c `lookupFunctorDef`/`isCurrentFunctor` (a writer is alone; a functor that exists is found without waiting)
# Not visible from Prolog on one thread: the expected values are read from the C files at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the locks: src/pl-funct.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _OTT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _ot_new()
    gd = LK.PL_global_data{_OTT}()
    ld = LK.PL_local_data{_OTT}(gd)
    ld.GD = gd
    return gd, ld
end

"Start `f` in a task while this task holds `l`; whether it finished before the release, and its result after it."
function _ot_beside(f, l)
    lock(l)
    t = try
        t = @async f()
        for _ in 1:10
            yield()
        end
        (t, istaskdone(t))
    finally
        unlock(l)
    end
    return t[2], fetch(t[1])
end

@testset "S13ONETHR: the functor table has one writer" begin
    gd, ld = _ot_new()
    fs = ld.functors
    a = LK._atom_word!(ld, LK.mk_sym(_OTT, :s13onethr_fn))
    early, w = _ot_beside(() -> LK.lookupFunctorDef(fs, a, 3), fs.lock)
    @test !early                                    # a new functor waits for the writer's lock
    early, w2 = _ot_beside(() -> LK.lookupFunctorDef(fs, a, 3), fs.lock)
    @test early && w2 == w                          # one that exists does not
    @test _ot_beside(() -> LK.isCurrentFunctor(fs, a, 3), fs.lock) == (true, w)
    @test _ot_beside(() -> LK.isCurrentFunctor(fs, a, 4), fs.lock) == (false, UInt64(0))
end

include(joinpath(@__DIR__, "rules_common.jl"))

@testset "S13ONETHR: transaction/3 holds its mutex around the constraint (pl-transaction.c TR_LOCK)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    text(s) = (t=LK.PL_new_term_ref(ld);
        LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(s)), t) || error("read failed");
        t)
    goal, mine = text("true"), text("s13onethr_m")
    # mutex_unlock/1 succeeds only for the owner of the mutex
    constraint = text("mutex_unlock(s13onethr_m)")
    @test LK.transaction(gd, ld, goal, constraint, mine, LK.TR_TRANSACTION)
    m = LK.get_mutex(ld, mine, false)
    @test m !== nothing && m.count == 0
    LK.put_mutex(ld, m)
    @test m.users == 0                                  # the transaction gave its claim back (10.1.21)
    # and the transaction gives the mutex back
    @test LK.transaction(gd, ld, goal, text("true"), mine, LK.TR_TRANSACTION)
    @test m.count == 0
end

@testset "S13ONETHR: pop_prolog_flag/1 takes L_PLFLAG (pl-prologflag.c)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    key = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}("s13onethr_flag"), key) || error("read failed")
    was = gd.thread_enabled
    gd.thread_enabled = true
    cm = gd.mutexes[LK.L_PLFLAG + 1]
    LK.countingMutexLock(cm)
    t = try
        t = @async LK.pop_prolog_flag(gd, ld, key)      # no push: an existence_error, false
        for _ in 1:10
            yield()
        end
        @test !istaskdone(t)
        t
    finally
        LK.countingMutexUnlock(cm)
    end
    @test !fetch(t)
    gd.thread_enabled = was
end

"Whether `f`, started in a task while this task holds the counted mutex `id` with threads on, waits for it; and its result."
function _ot_waits(f, gd, id)
    was = gd.thread_enabled
    gd.thread_enabled = true
    cm = gd.mutexes[id + 1]
    LK.countingMutexLock(cm)
    t = try
        t = @async f()
        for _ in 1:10
            yield()
        end
        (t, !istaskdone(t))
    finally
        LK.countingMutexUnlock(cm)
    end
    r = (t[2], fetch(t[1]))
    gd.thread_enabled = was
    return r
end

@testset "S13ONETHR: the registry of temporary files is changed under L_OS (pl-os.c)" begin
    gd, ld = _ot_new()
    n = @atomic gd.os_temp_counter
    waited, made = _ot_waits(
        () -> LK.TemporaryFile(ld, "s13onethr", "", false), gd, LK.L_OS
    )
    name = made[1]
    @test waited && haskey(gd.os_tmp_files, name) && (@atomic gd.os_temp_counter) == n + 1
    write(name, "x")
    @test _ot_waits(() -> LK.DeleteTemporaryFile(gd, name), gd, LK.L_OS) == (true, true)
    @test !ispath(name) && !haskey(gd.os_tmp_files, name)
    @test !LK.DeleteTemporaryFile(gd, name)
    name2 = LK.TemporaryFile(ld, "s13onethr", "", true)[1]
    waited, _ = _ot_waits(() -> LK.RemoveTemporaryFiles(gd), gd, LK.L_OS)
    @test waited && !ispath(name2) && isempty(gd.os_tmp_files)
end

@testset "S13ONETHR: a trie's reference count is atomic (pl-trie.h acquire_trie, release_trie)" begin
    gd, ld = _ot_new()
    tr = LK.trie_create(_OTT)
    @test Base.isfieldatomic(LK.trie{_OTT}, :references)     # a read without an order is allowed: getfield(tr, :references) raises nothing
    @test_throws ConcurrencyViolationError getfield(tr, :references, :not_atomic)
    Base.@sync for _ in 1:4
        Threads.@spawn for _ in 1:1000
            LK.acquire_trie(tr)
            LK.release_trie(gd, tr, ld)
        end
    end
    @test (@atomic tr.references) == 0
end

@testset "S13ONETHR: an event list is made under L_EVHOOK, changed and called under its lock (pl-event.c)" begin
    gd, ld = _ot_new()
    D = LK.definition{_OTT}
    loc = LK.event_location{_OTT}(LK.PLEV_ABORT, nothing)
    waited, list = _ot_waits(() -> LK.get_event_list!(gd, ld, loc), gd, LK.L_EVHOOK)
    @test waited && LK.get_event_list!(gd, ld, loc) === list
    cb = LK.event_callback{_OTT, D}(nothing, 0, nothing, 0, nothing, 0, UInt32(0))
    other = LK.event_list{_OTT, D}()
    @test _ot_beside(() -> LK.link_event(other, cb, true), other.lock) == (false, true)
    @test length(other.callbacks) == 1
    @test _ot_beside(() -> LK.call_event_list(gd, ld, list, 0, 0), list.lock) ==
        (false, true)
end

@testset "S13ONETHR: an engine's own thread number, not 1 (pl-os.c setRandom, pl-pro.c query_loop's PL_thread_self)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    @test LK.PL_thread_self() == LK.PL_thread_self(ld) == 1
    draws() = [ccall(:random, Clong, ()) for _ in 1:4]
    seeded(s) = (ccall(:srandom, Cvoid, (Cuint,), s); draws())
    LK.setRandom(UInt32(41))
    @test draws() == seeded(UInt32(42))                        # the seed plus the thread's number
    info = ld.thread_info
    was = info.pl_tid
    info.pl_tid = 5
    LK.setRandom(UInt32(41))
    r = draws()
    info.pl_tid = was
    @test r == seeded(UInt32(46))
end
