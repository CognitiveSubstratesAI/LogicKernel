# ORIGINAL: S13RULE1L — notes whose reason was no reason, written as the C has them; on every term type.
#   * pl-thread.c ThreadCPUTime :7929 (`PTHREAD_CPUCLOCKS`): the CPU time of another thread is its CPU clock, no ticks of /proc; its system time is 0
#   * pl-prof.c stopProfiler: the end of a CPU profile is read off the clock of the profiled thread, whichever thread stops it
# swipl 11.1.0 for the thread row: thread_statistics(Id, cputime, C) of a thread that sorted a list: C > 0 and no multiple of 0.01;
# thread_statistics(Id, system_time, S): S = [0,0]. The rest is read from the C.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-prof.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A new database that ends no process, and its local data."
function _l1_dbs()
    db = _RDB()
    db.gd.halt_exit = false
    empty!(db.gd.halt_exited)
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    return (db, db.gd, db.ld)
end

"Whether the goal `text` succeeds in the database `db`."
function _l1_call(db::_RDB, text::String)::Bool
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(db.gd, ld, db.user.index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

@testset "the CPU time of a thread's record is its CPU clock (pl-thread.c ThreadCPUTime)" begin
    _, gd, _ = _l1_dbs()
    info = gd.thread.infos[1]
    if Sys.islinux()
        seen = 0
        for _ in 1:20
            LK.set_system_thread_id(info)
            before = LK.ThreadCPUTime(LK.CPU_USER)
            t = LK.ThreadCPUTime(gd, info, LK.CPU_USER)
            after = LK.ThreadCPUTime(LK.CPU_USER)
            Int(LK.gettid()) == info.tid || continue                        # the task was moved meanwhile
            seen += 1
            @test before <= t <= after
        end
        @test seen > 0
        @test LK.ThreadCPUTime(gd, info, LK.CPU_SYSTEM) == 0.0
        tid = info.tid
        info.tid = 1 << 28                                                  # no thread of this process: no clock
        @test LK.ThreadCPUTime(gd, info, LK.CPU_USER) == 0.0
        info.tid = tid
    end
end

@testset "thread_statistics/3 of another thread" begin
    db, _, _ = _l1_dbs()
    if Sys.islinux()
        @test _l1_call(
            db,
            "thread_self(Me), " *
            "thread_create((numlist(1, 20000, L), msort(L, _), thread_send_message(Me, l1go), thread_get_message(l1stop)), Id, []), " *
            "thread_get_message(l1go), " *
            "thread_statistics(Id, cputime, C), thread_statistics(Id, system_time, S), " *
            "thread_send_message(Id, l1stop), thread_join(Id, _), " *
            "C > 0, X is C*100, F is abs(X-round(X)), F > 1.0e-6, S = [0,0]"
        )
    end
end

@testset "stopProfiler reads the clock of the profiled thread (pl-prof.c)" begin
    _, gd, ld = _l1_dbs()
    e = LK.PL_create_engine(ld)
    @test e !== nothing
    if e !== nothing
        @test LK.activateProfiler(e, LK.PROF_CPU)
        @test gd.profile.thread === e
        e.profile.time = 0.0
        e.profile.time_at_start = 0.0
        e.thread_info.tid = 0                                               # `!info->has_tid`: its clock is 0.0
        @test LK.ThreadCPUTime(LK.CPU_USER) > 0.0                           # the caller's is not
        @test LK.stopProfiler(ld)
        @test e.profile.active == LK.PROF_INACTIVE
        @test e.profile.time == 0.0
    end
end
