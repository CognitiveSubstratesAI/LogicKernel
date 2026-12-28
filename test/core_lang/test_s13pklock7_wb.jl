# ORIGINAL: LK-ONLY — the L_* mutexes are given back when an error ends a locked region (S13PKLOCK7: pl-mutex.c, pl-prof.c, pl-proc.c, pl-thread.c),
# swipl-devel af9e2e7e. No swipl-devel test counterpart: the C cannot raise inside these regions, so the values are hand-written.
# allow-new-artifact: S13PKLOCK7, the white-box rows asked for by the step's brief
# test/core_lang/test_s13pklock7_wb.jl
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
# Each row breaks one table of a database of its own, so that the code raises between lock and unlock, looks at the mutex, mends the
# table and makes the same call again.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-mutex.jl, src/pl-prof.jl, src/pl-proc.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"Whether somebody holds the mutex `id` of `gd`."
_p7_held(gd, id::Int)::Bool = islocked(gd.mutexes[id + 1].mutex)

function _p7_gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    gd.thread_enabled = true                            # PL_LOCK takes the mutexes other than L_THREAD only then
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return db, gd, ld
end

function _p7_atom(ld, name)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _rs(name))
    return t
end

function _p7_put(ld, x::_R)
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x, LK.PutVarMap())        # term reference t is slot t + 1
    return t
end

"Run `f` without the table of the mutexes."
function _p7_no_table(f, ts)
    mt = ts.mutex_table
    ts.mutex_table = nothing
    try
        f()
    finally
        ts.mutex_table = mt
    end
    return nothing
end

@testset "mutex_create/1,2 and mutex_destroy/1 give L_UMUTEX back after an error" begin
    _, gd, ld = _p7_gd_ld()
    ts = gd.thread
    a = _p7_atom(ld, "p7_a")
    b = _p7_atom(ld, "p7_b")
    nil = _p7_put(ld, _rnil())
    _p7_no_table(ts) do
        @test_throws TypeError LK.mutex_create1(ld, a)
        @test !_p7_held(gd, LK.L_UMUTEX)
        @test_throws TypeError LK.mutex_create2(ld, b, nil)
        @test !_p7_held(gd, LK.L_UMUTEX)
    end
    @test LK.mutex_create1(ld, a)
    @test LK.mutex_create2(ld, b, nil)

    v = LK.PL_new_term_ref(ld)
    @test LK.mutex_create1(ld, v)                       # an anonymous one: get_mutex does not read the table for it
    _p7_no_table(ts) do
        @test_throws TypeError LK.mutex_destroy(ld, v)
        @test !_p7_held(gd, LK.L_UMUTEX)
    end

    w = LK.PL_new_term_ref(ld)
    @test LK.mutex_create1(ld, w)
    m = LK.get_mutex(ld, w, false)
    m.auto_destroy = true                               # the last user destroys it
    _p7_no_table(ts) do
        @test_throws TypeError LK.put_mutex(ld, m)
        @test !_p7_held(gd, LK.L_UMUTEX)
    end
end

@testset "get_mutex and unlock_mutexes_of_thread give L_UMUTEX back after an error" begin
    _, gd, ld = _p7_gd_ld()
    mt = gd.thread.mutex_table
    t = _p7_atom(ld, "p7_gone")
    key = LK.sym_key(_rs("p7_gone"))
    @test LK.get_mutex(ld, t, false) === nothing        # existence_error, raised after the unlock
    @test LK.PL_exception(ld, 0) != 0
    @test !_p7_held(gd, LK.L_UMUTEX)
    LK.PL_clear_exception(ld)
    LK.addHTable(mt, key, UInt64(10^6))                 # a name for a mutex that has no record
    @test_throws BoundsError LK.get_mutex(ld, t, false)
    @test !_p7_held(gd, LK.L_UMUTEX)
    @test_throws BoundsError LK.unlock_mutexes_of_thread(ld)
    @test !_p7_held(gd, LK.L_UMUTEX)
    LK.deleteHTable(mt, key)
    @test LK.unlock_mutexes_of_thread(ld) === nothing
    @test !_p7_held(gd, LK.L_UMUTEX)
    m = LK.get_mutex(ld, t, true)                       # made, and claimed once
    @test m !== nothing && m.users == 1 && !_p7_held(gd, LK.L_UMUTEX)
end

@testset "activateProfiler gives L_THREAD back after an error and when it refuses" begin
    _, gd, ld = _p7_gd_ld()
    types = copy(gd.profile.types)
    empty!(gd.profile.types)
    try
        @test_throws BoundsError LK.activateProfiler(ld, LK.PROF_CPU)
    finally
        append!(gd.profile.types, types)
    end
    @test !_p7_held(gd, LK.L_THREAD)
    @test LK.activateProfiler(ld, LK.PROF_CPU)
    @test gd.profile.thread === ld
    @test !LK.activateProfiler(ld, LK.PROF_CPU)         # "Already profiling thread": the error is raised after the unlock
    @test !_p7_held(gd, LK.L_THREAD)
    LK.PL_clear_exception(ld)
    @test LK.activateProfiler(ld, LK.PROF_INACTIVE) && gd.profile.thread === nothing
end

@testset "\$local_definitions/2 gives L_THREAD back after an error" begin
    db, gd, ld = _p7_gd_ld()
    _rcall(db, _rf("thread_local", _rf("/", _rs("p7_tl"), _rg(1))))
    _rcall(db, _rf("assertz", _rf("p7_tl", _rg(1))))
    tid = ld.thread_info.pl_tid
    ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    args = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(
        ld, args + 1, _rf(":", _rs("user"), _rf("p7_tl", _rv(1))), LK.PutVarMap()
    )
    info = gd.thread.infos[tid]
    gd.thread.infos[tid] = nothing                      # a localised instance of a thread that is not there
    try
        @test_throws TypeError LK.pl_local_definitions2_va(ld, args, 2, ctx)
    finally
        gd.thread.infos[tid] = info
    end
    @test !_p7_held(gd, LK.L_THREAD)
end

const _P7_NO_TERM = 10^9                                # no such term reference: reading it raises

@testset "the message queues give L_THREAD back after an error" begin
    _, gd, ld = _p7_gd_ld()
    ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test_throws Exception LK.pl_message_queue_create1_va(ld, _P7_NO_TERM, 1, ctx)
    @test !_p7_held(gd, LK.L_THREAD)
    t = _p7_atom(ld, "p7_q")
    key = LK.sym_key(_rs("p7_q"))
    qt = gd.thread.queue_table                          # made by the call above, before it raised
    LK.addHTable(qt, key, UInt64(10^6))                 # a name for a queue that has no record
    @test_throws BoundsError LK.get_message_queue(ld, t)
    @test !_p7_held(gd, LK.L_THREAD)
    @test_throws BoundsError LK.pl_is_message_queue1_va(ld, t, 1, ctx)
    @test !_p7_held(gd, LK.L_THREAD)
    @test_throws BoundsError LK.pl_message_queue_destroy1_va(ld, t, 1, ctx)
    @test !_p7_held(gd, LK.L_THREAD)
    LK.deleteHTable(qt, key)
    @test LK.pl_message_queue_create1_va(ld, t, 1, ctx) == LK.FTRUE
    @test LK.pl_is_message_queue1_va(ld, t, 1, ctx) == LK.FTRUE
    @test !_p7_held(gd, LK.L_THREAD)
end

@testset "the status of a thread gives L_THREAD back after an error" begin
    _, gd, ld = _p7_gd_ld()
    info = LK.alloc_thread(gd)
    info.is_engine = true
    info.has_tid = false
    @test_throws Exception LK.unify_thread_status(
        ld, _P7_NO_TERM, info, LK.PL_THREAD_RUNNING, true
    )
    @test !_p7_held(gd, LK.L_THREAD)
    v = LK.PL_new_term_ref(ld)
    @test LK.unify_thread_status(ld, v, info, LK.PL_THREAD_RUNNING, true)
    @test sym_key(LK.PL_get_atom(ld, v)) == sym_key(_rs("suspended"))
    @test_throws Exception LK.set_thread_completion(gd, ld, info, false, _P7_NO_TERM)
    @test !_p7_held(gd, LK.L_THREAD)
end

@testset "the thread records give L_THREAD back after an error" begin
    _, gd, ld = _p7_gd_ld()
    ts = gd.thread
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_CREATED
    tid = info.pl_tid
    push!(ts.free, tid)                                 # a free number whose slot is taken
    @test_throws AssertionError LK.alloc_thread(gd)
    @test !_p7_held(gd, LK.L_THREAD)

    thread = _rs("thread")
    @test_throws Exception LK.aliasThread!(ld, 10^6, thread, _rs("p7_alias"))   # no such thread
    @test !_p7_held(gd, LK.L_THREAD)
    @test LK.aliasThread!(ld, tid, thread, _rs("p7_alias"))
    @test !_p7_held(gd, LK.L_THREAD)
    @test !LK.aliasThread!(ld, tid, thread, _rs("p7_alias"))    # "Alias name already taken": raised after the unlock
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test !_p7_held(gd, LK.L_THREAD)

    info.thread_data = nothing
    symbol = info.symbol
    @test symbol != 0
    info.symbol = typemax(UInt64)                       # no such atom
    @test_throws Exception LK.free_thread_info(gd, info)
    @test !_p7_held(gd, LK.L_THREAD)
    @test !islocked(ts.handle_mutex)
end

@testset "thread_detach/1, thread_signal/2 and thread_statistics/3 give L_THREAD back after an error" begin
    _, gd, ld = _p7_gd_ld()
    ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    info.symbol = typemax(UInt64)                       # no such atom
    a = _p7_put(ld, _rg(info.pl_tid))
    @test_throws Exception LK.pl_thread_detach1_va(ld, a, 1, ctx)
    @test !_p7_held(gd, LK.L_THREAD)
    @test !islocked(gd.thread.handle_mutex)

    b = LK.PL_new_term_refs(ld, 2)                      # thread_signal(Me, true), the queue of signals has no end
    LK.PL_put_int64_api(ld, b, Int64(ld.thread_info.pl_tid))
    LK.PL_put_atom(ld, b + 1, _rs("true"))
    ld.thread_sig_head = LK.thread_sig{_R}(nothing, 1, nothing, false)
    ld.thread_sig_tail = nothing
    @test_throws TypeError LK.pl_thread_signal2_va(ld, b, 2, ctx)
    ld.thread_sig_head = nothing
    @test !_p7_held(gd, LK.L_THREAD)

    @test_throws Exception LK.pl_thread_statistics3_va(ld, _P7_NO_TERM, 3, ctx)
    @test !_p7_held(gd, LK.L_THREAD)
end
