# ORIGINAL: LK-ONLY — the life of an engine's `magic` and the CPU time of the threads that ended, white box (S13THRC)
# (pl-thread.c `alloc_thread`, `initialise_thread`:657, `freePrologThread`:752-822, `PL_thread_raise`, `PL_set_engine`,
# `thread_join/2`:2973; pl-prims.c `swi_statistics`; swipl-devel 18168e629eab).
# test/core_lang/test_s13thrc_wb.jl
# No goal can name an engine that has not started, and CPU times differ from run to run, so no value here is swipl's: they are read off the C.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-prims.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_rcs(x) = lk_sym(_RC, Symbol(x))

const _RC_PROGRAM = """
:- dynamic th/1.
mk(ok) :- thread_create(true, Id), assertz(th(Id)).
jn(ok) :- retract(th(Id)), thread_join(Id, true).
"""

function _rc_load()
    gd = LK.PL_global_data{_RC}()
    ld = LK.PL_local_data{_RC}(gd)
    ld.GD = gd
    LK.TLD_set_LD(ld)
    f = joinpath(mktempdir(), "s13thrc.pl")
    write(f, _RC_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

"Whether `name(X)` succeeds."
function _rc_ok(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(_rcs(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_RC, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

"A thread record as `thread_create/3` leaves it before its task runs: CREATED, its engine not started."
function _rc_created(gd)
    info = LK.alloc_thread(gd)
    e = info.thread_data
    e.GD = gd
    info.status = LK.PL_THREAD_CREATED
    return info, e
end

_rc_magic(e) = @atomic e.magic

function _rc_statistics(ld, key::Symbol)::Float64
    v = LK.number()
    @test LK.swi_statistics(ld, key, v) == 1
    @test v.type == LK.V_FLOAT
    return v.f
end

# (11.1.0 reads the thread's CPU clock, user and system time in one: pl-thread.c ThreadCPUTime with NO_THREAD_SYSTEM_TIME; schedstat's first
# number is that clock in nanoseconds, brought up to date at a scheduler tick, so a reading may lag behind the clock by one tick)
"The CPU time of the OS thread `tid` in seconds, read from /proc without the kernel's reader."
_rc_ticks(tid::Int)::Float64 =
    parse(Int, first(split(read("/proc/self/task/$tid/schedstat", String)))) / 1e9
"The most a reading of `_rc_ticks` lags behind the clock: a scheduler tick at 100 Hz."
const _RC_LAG = 0.01

"Use CPU on the calling OS thread `tid` until its user clock reads `upto`."
function _rc_burn(tid::Int, upto::Float64)::Bool
    stop = time() + 20.0
    x = 0.0
    while _rc_ticks(tid) < upto && time() < stop
        x += sum(sin, 1:10_000)
    end
    return isfinite(x) && _rc_ticks(tid) >= upto
end

@testset "R1 magic: 0, LD_MAGIC from initialise_thread on, 0 when the thread ended" begin
    gd, ld = _rc_load()
    @test _rc_magic(ld) == LK.LD_MAGIC == 0x3cfd82b4        # the main engine
    info, e = _rc_created(gd)
    try
        @test _rc_magic(e) == 0
        @test LK.initialise_thread(info)
        @test _rc_magic(e) == LK.LD_MAGIC && LK.GET_LD(gd) === e
    finally
        LK.TLD_set_LD(ld)
    end
    LK.freePrologThread!(gd, e)
    @test _rc_magic(e) == 0 && isempty(e.slots)
    @test info.thread_data === nothing
end

@testset "R2 PL_thread_raise and PL_set_engine refuse an engine that is not started" begin
    gd, ld = _rc_load()
    info, e = _rc_created(gd)
    sig = LK.SIG_THREAD_SIGNAL
    @test !LK.PL_thread_raise(ld, info.pl_tid, sig)
    @test !LK.pendingGcSignal(e, sig)
    @test !isempty(e.slots)                                 # its stacks exist: the magic decides
    LK.TLD_set_LD(nothing)
    try
        @test LK.PL_set_engine(e) == (LK.PL_ENGINE_INVAL, nothing)
        @test LK.GLOBAL_LD() === nothing && !info.has_tid
        @atomic e.magic = LK.LD_MAGIC                       # the same record, started
        @test LK.PL_set_engine(e) == (LK.PL_ENGINE_SET, nothing)
        @test LK.PL_set_engine(nothing) == (LK.PL_ENGINE_SET, e)
    finally
        LK.TLD_set_LD(ld)
    end
    @test LK.PL_thread_raise(ld, info.pl_tid, sig)
    @test LK.pendingGcSignal(e, sig)
end

@testset "R3 the exit hooks run only for a thread that started (pl-thread.c:752)" begin
    gd, ld = _rc_load()
    seen = Int[]
    fn = (g, l, c) -> (push!(seen, l.thread_info.pl_tid); nothing)
    @test LK.PL_thread_at_exit(gd, ld, fn, :global, true)
    _, e = _rc_created(gd)
    LK.freePrologThread!(gd, e)
    @test isempty(seen)
    info, e = _rc_created(gd)
    @atomic e.magic = LK.LD_MAGIC
    LK.freePrologThread!(gd, e)
    @test seen == [info.pl_tid]
end

@testset "S13LAST a thread's transaction stack of library(bdb) goes when the thread ends (bdb4pl.c:1823)" begin
    gd, ld = _rc_load()
    LK.install_bdb4pl(gd, ld, LK.MODULE_user(gd))           # pthread_key_create(&transaction_key, free_transaction_stack)
    own = LK.my_tr_stack(ld)
    info, e = _rc_created(gd)
    @atomic e.magic = LK.LD_MAGIC
    @test isempty(LK.my_tr_stack(e)) && LK.my_tr_stack(e) !== own
    @test sort!(collect(keys(gd.bdb.transactions))) ==
        sort!([ld.thread_info.pl_tid, info.pl_tid])
    LK.freePrologThread!(gd, e)
    @test collect(keys(gd.bdb.transactions)) == [ld.thread_info.pl_tid]
    @test LK.my_tr_stack(ld) === own
end

@testset "R8 free_thread_info frees a thread's engine as freePrologThread does (pl-thread.c:2800-2802)" begin
    gd, ld = _rc_load()
    info, e = _rc_created(gd)
    @test !isempty(e.slots)
    finished, id = gd.statistics_threads_finished, info.pl_tid
    LK.free_thread_info(gd, info)
    @test isempty(e.slots) && info.thread_data === nothing          # its stacks are gone
    @test info.status == LK.PL_THREAD_UNUSED && gd.thread.infos[id] === nothing
    @test gd.statistics_threads_finished == finished + 1
    @test LK.GET_LD(gd) === ld                                      # the caller's engine again
end

@testset "R4 joined_by_creator needs a creator that is valid (pl-thread.c:811-815)" begin
    gd, ld = _rc_load()
    creator, ce = _rc_created(gd)
    @atomic ce.magic = LK.LD_MAGIC
    info, e = _rc_created(gd)
    e.thread_creator = creator
    LK.freePrologThread!(gd, e)
    @test info.joined_by_creator
    @atomic ce.magic = UInt64(0)                            # the creator ends: its record names its data still
    @test creator.thread_data === ce
    info, e = _rc_created(gd)
    e.thread_creator = creator
    LK.freePrologThread!(gd, e)
    @test !info.joined_by_creator
end

@testset "R5 a join adds the child's CPU time to its creator's (pl-thread.c:2973)" begin
    gd, ld = _rc_load()
    @test ld.child_cputime == 0.0
    @test _rc_ok(gd, ld, "mk")
    info = gd.thread.infos[end]
    wait(info.task)
    @test info.joined_by_creator
    info.statistics.cputime = 1.5
    @test _rc_ok(gd, ld, "jn")
    @test ld.child_cputime == 1.5
    ld.statistics.user_cputime = 2.0
    @test _rc_statistics(ld, :cputime) == 3.5
    @test _rc_statistics(ld, :self_cputime) == 2.0
    gd.statistics_thread_cputime = 4.25
    @test _rc_statistics(ld, :thread_cputime) == 4.25
end

# DIVERGES (pinned here): a pthread's clock starts at 0; the OS thread of a task has run before, so the thread is charged the difference.
if Sys.islinux()
    @testset "R6 a thread is charged the CPU time since its start" begin
        gd, ld = _rc_load()
        info, e = _rc_created(gd)
        LK.set_system_thread_id(info)
        tid = info.tid
        @test _rc_burn(tid, 0.3)
        before = _rc_ticks(tid)
        LK._keep_cputime_base!(gd, info)
        @test info.cputime_tid == tid
        @test before <= info.cputime_base <= _rc_ticks(tid) + _RC_LAG
        base = info.cputime_base
        @test _rc_burn(tid, base + 0.1)
        low = _rc_ticks(tid)
        LK.freePrologThread!(gd, e)
        high = _rc_ticks(tid)
        t = info.statistics.cputime
        @test low - base - 1e-6 <= t <= high - base + _RC_LAG
        @test t >= 0.09
        @test gd.statistics_thread_cputime == t             # GD->statistics.thread_cputime += time

        # an engine is charged nothing
        info, e = _rc_created(gd)
        LK.set_system_thread_id(info)
        info.is_engine = true
        info.cputime_tid = info.tid
        LK.freePrologThread!(gd, e)
        @test info.statistics.cputime == 0.0

        # the record names another OS thread than the one of the base
        info, e = _rc_created(gd)
        LK.set_system_thread_id(info)
        info.cputime_tid = info.tid + 1
        LK.freePrologThread!(gd, e)
        @test info.statistics.cputime == 0.0

        # a clock behind the base (the id was given to a new OS thread): never negative
        info, e = _rc_created(gd)
        LK.set_system_thread_id(info)
        info.cputime_tid = info.tid
        info.cputime_base = 1.0e9
        LK.freePrologThread!(gd, e)
        @test info.statistics.cputime == 0.0
        @test gd.statistics_thread_cputime == t

        # the task that ends its own thread was moved: the record's OS thread is another one that lives
        other = findfirst(
            d -> parse(Int, d) != Int(LK.gettid()), readdir("/proc/self/task")
        )
        if other !== nothing
            info, _ = _rc_created(gd)
            info.tid = parse(Int, readdir("/proc/self/task")[other])
            info.cputime_tid = info.tid
            info.cputime_base = -1.0
            @test LK._cputime_since_start(gd, info, false) >= 1.0   # another task asks: the clock is read
            info.task = current_task()
            @test LK._cputime_since_start(gd, info, false) == 0.0
        end
        @test lk_lock_free(gd, LK.L_THREAD)
    end

    @testset "R7 two joined threads do not add the time before their start" begin
        gd, ld = _rc_load()
        @test _rc_ok(gd, ld, "mk") && _rc_ok(gd, ld, "jn")  # what the first thread compiles is its own time
        total = gd.statistics_thread_cputime
        children = ld.child_cputime
        infos = map(1:2) do _
            @test _rc_ok(gd, ld, "mk")
            info = gd.thread.infos[end]
            wait(info.task)
            @test info.cputime_tid == info.tid != 0         # start_thread kept the base
            # at most what its OS thread used since the start, never what it used before
            @test 0.0 <= info.statistics.cputime <=
                _rc_ticks(info.tid) - info.cputime_base + _RC_LAG
            @test _rc_ok(gd, ld, "jn")
            info
        end
        sum2 = sum(i -> i.statistics.cputime, infos)
        @test gd.statistics_thread_cputime ≈ total + sum2 atol = 1e-6
        @test ld.child_cputime ≈ children + sum2 atol = 1e-6

        # an attached thread keeps a base too
        LK.TLD_set_LD(nothing)
        try
            @test LK.PL_thread_attach_engine(ld) >= 0
            info = LK.GLOBAL_LD().thread_info
            @test info.cputime_tid == info.tid != 0
            @test LK.PL_thread_destroy_engine()
        finally
            LK.TLD_set_LD(ld)
        end
    end
end
