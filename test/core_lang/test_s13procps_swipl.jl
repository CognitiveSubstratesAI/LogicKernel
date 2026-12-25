# ORIGINAL: LK-ONLY — the pl-thread.c functions of S13PROCPS (pin 18168e62): the /proc CPU-time cache (close/reclaim/open/get_procps_entry, 7600-7685), SyncUserCPU and SyncSystemCPU (7746-7772), free_prolog_thread (872) and reinit_threads_after_fork (910-962). swipl reaches none of them from Prolog (the pinned Linux build compiles neither the cache nor the handlers, and `O_ATFORK` no build), so every answer is read from the C; the /proc texts are read from this process.
# allow-new-artifact: S13PROCPS, the test of the pl-thread.c functions that were named refusals
# test/core_lang/test_s13procps_swipl.jl — fork is never called: `reinit_threads_after_fork` runs on a database of its own.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-incl.jl, src/pl-global.jl, src/pl-setup.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database and its engine, attached to the calling task as the main thread
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    return gd, ld
end

_devnull() = LK._c_open("/dev/null", Cint(0))
_is_open(fd) = ccall(:fcntl, Cint, (Cint, Cint), fd, 1) >= 0       # F_GETFD
_fields(e) = (e.tid, e.fd, e.offset, e.usecoount)

# a thread record with a local data of the database, running
function _thread(gd)
    info = LK.alloc_thread(gd)
    info.thread_data.GD = gd
    @atomic info.thread_data.magic = LK.LD_MAGIC    # started: `initialise_thread`
    info.status = LK.PL_THREAD_RUNNING
    return info
end

@testset "close_procps_entry" begin
    fd = _devnull()
    e = LK.procps_entry(0, fd, 3, 4)
    LK.close_procps_entry(e)                    # free entry: nothing
    @test _fields(e) == (0, fd, 3, 4)
    @test _is_open(fd)
    e.tid = 7
    LK.close_procps_entry(e)
    @test !_is_open(fd)
    @test _fields(e) == (0, 0, 0, 0)
end

@testset "open_procps_entry" begin
    tid = Int(LK.gettid())
    e = LK.procps_entry()
    @test LK.open_procps_entry(e, tid) === e
    stat = read("/proc/self/task/$tid/stat", String)
    @test e.tid == tid
    @test e.usecoount == 1
    @test e.offset == findlast(')', stat) - 1 + 4
    # the numbers start at field 4, the parent process id
    @test first(split(stat[(e.offset + 1):end])) == string(ccall(:getppid, Cint, ()))
    @test _is_open(e.fd)
    LK.close_procps_entry(e)

    none = LK.procps_entry()
    @test LK.open_procps_entry(none, 1 << 30) === nothing
    @test _fields(none) == (0, 0, 0, 0)

    buf = Vector{UInt8}(undef, 8)
    fd = LK._c_open("/proc/self/task/$tid/stat", Cint(0))
    @test LK._procps_read(fd, buf) == 7         # sizeof(buffer)-1
    LK._c_close(fd)
end

# the cache of `gd` filled with the use counts `uses`, on descriptors of /dev/null
function _fill(gd, uses)
    for (i, e) in enumerate(gd.procps_entries)
        e.tid = 1000 + i
        e.fd = _devnull()
        e.offset = 1
        e.usecoount = uses[i]
    end
    return [e.fd for e in gd.procps_entries]
end
_empty(gd) = foreach(LK.close_procps_entry, gd.procps_entries)

@testset "reclaim_procps_entry" begin
    gd, _ = _gd_ld()
    @test length(gd.procps_entries) == 5
    for (uses, low) in (([3, 1, 2, 1, 5], 2), ([1, 2, 1, 2, 2], 1), ([4, 4, 4, 4, 0], 5))
        fds = _fill(gd, uses)
        e = LK.reclaim_procps_entry(gd)
        @test e === gd.procps_entries[low]
        @test _fields(e) == (0, 0, 0, 0)
        @test !_is_open(fds[low])
        @test all(x -> x.usecoount == 0, gd.procps_entries)
        @test [x.tid for x in gd.procps_entries] == [i == low ? 0 : 1000 + i for i in 1:5]
        _empty(gd)
    end
end

@testset "get_procps_entry" begin
    gd, _ = _gd_ld()
    tid = Int(LK.gettid())
    @test all(x -> x.tid == 0, gd.procps_entries)
    e = LK.get_procps_entry(gd, tid)
    @test e === gd.procps_entries[1]
    @test (e.tid, e.usecoount) == (tid, 1)
    @test LK.get_procps_entry(gd, tid) === e
    @test e.usecoount == 2
    @test LK.get_procps_entry(gd, 1 << 30) === nothing
    @test gd.procps_entries[2].tid == 0
    _empty(gd)

    fds = _fill(gd, [5, 5, 2, 5, 5])            # full: the least used is reclaimed
    e = LK.get_procps_entry(gd, tid)
    @test e === gd.procps_entries[3]
    @test (e.tid, e.usecoount) == (tid, 1)
    @test [x.usecoount for x in gd.procps_entries] == [0, 0, 1, 0, 0]
    _empty(gd)
end

@testset "SyncUserCPU and SyncSystemCPU" begin
    gd, ld = _gd_ld()
    ld.statistics.user_cputime = -1.0
    LK.SyncUserCPU(gd, 0)
    @test ld.statistics.user_cputime > 0.0
    @test gd.sem_synctime == 0
    LK.SyncUserCPU(gd, 10)
    @test gd.sem_synctime == 1

    LK.TLD_set_LD(nothing)                      # no LD: only the post
    ld.statistics.user_cputime = -1.0
    LK.SyncUserCPU(gd, 10)
    @test ld.statistics.user_cputime == -1.0
    @test gd.sem_synctime == 2
    LK.TLD_set_LD(ld)

    @test_throws AssertionError LK.SyncSystemCPU(gd, 10)
end

@testset "free_prolog_thread" begin
    gd, ld = _gd_ld()
    info = _thread(gd)
    finished = gd.statistics_threads_finished
    LK.free_prolog_thread(gd, info.thread_data)
    @test info.status == LK.PL_THREAD_EXITED    # not detached: the record stays
    @test info.thread_data === nothing
    @test gd.statistics_threads_finished == finished + 1
    @test LK.GET_LD(gd) === ld

    other = _thread(gd)                         # after a fork: detached, freed, not counted
    finished = gd.statistics_threads_finished
    LK.freePrologThread!(gd, other.thread_data, true)
    @test other.detached                        # cleanup
    @test other.status == LK.PL_THREAD_UNUSED
    @test gd.thread.infos[other.pl_tid] === nothing
    @test gd.statistics_threads_finished == finished
end

# the L_MUTEX lock of the table, with counts as if taken
function _dirty_mutex(gd)
    m = gd.mutexes[LK.L_MUTEX + 1]
    m.count, m.lock_count, m.collisions = 7, 1, 3
    return m, m.mutex
end

@testset "reinit_threads_after_fork: nothing to do" begin
    gd, _ = _gd_ld()
    m, old = _dirty_mutex(gd)
    LK.reinit_threads_after_fork(gd)            # one thread alive
    @test m.mutex === old
    @test m.count == 7

    info = _thread(gd)
    gd.will_exec = true
    LK.reinit_threads_after_fork(gd)
    @test m.mutex === old
    @test gd.thread.infos[info.pl_tid] === info
end

@testset "reinit_threads_after_fork: forked from the main thread" begin
    gd, ld = _gd_ld()
    two = _thread(gd)
    three = _thread(gd)
    three.status = LK.PL_THREAD_EXITED          # ended, not joined: no local data
    three.thread_data = nothing
    main = ld.thread_info
    m, old = _dirty_mutex(gd)
    @test m in gd.thread.mutexes
    LK.reinit_threads_after_fork(gd)
    @test m.mutex !== old
    @test (m.count, m.lock_count, m.collisions) == (0, 0, 0)
    @test ld.thread_info === main
    @test gd.thread.infos[1] === main
    @test (main.pl_tid, main.tid) == (1, Int(LK.gettid()))
    @test two.status == LK.PL_THREAD_UNUSED
    @test two.thread_data === nothing
    @test three.status == LK.PL_THREAD_UNUSED
    @test gd.thread.highest_id == 1
    @test gd.statistics_threads_created == 1
    @test gd.statistics_threads_finished == 0
end

@testset "reinit_threads_after_fork: forked from another thread" begin
    gd, ld = _gd_ld()
    two = _thread(gd)
    ld2 = two.thread_data
    three = _thread(gd)
    LK.TLD_set_LD(ld2)
    LK.reinit_threads_after_fork(gd)
    @test LK.PL_thread_self() == 1
    @test ld2.thread_info === two
    @test two.pl_tid == 1
    @test two.has_tid
    @test two.tid == Int(LK.gettid())
    @test two.status == LK.PL_THREAD_RUNNING
    @test gd.thread.infos[1] === two
    @test gd.thread.infos[2] === nothing
    @test three.status == LK.PL_THREAD_UNUSED
    @test gd.thread.highest_id == 1
    LK.TLD_set_LD(ld)
end
