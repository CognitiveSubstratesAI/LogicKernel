# ORIGINAL: LK-ONLY — the engine and interactor group of THR-A24 (pl-thread.c at swipl-devel 18168e62: resizeThreadMax, get_interactor, activate_interactor, suspend_interactor, PL_create_engine, PL_destroy_engine, destroy_interactor, done_interactor, copy_debug_mode, attachConsole). swipl cannot answer any of these rows: the engines of this line are Julia tasks' slots, and no Prolog goal reads the thread array's capacity, a handle's flags or the count of finished engines; every expected value is written by hand from the C code (pl-thread.c:4048-4290 and 7026-7155 at the pin; each testset names its functions). NOTHING WAS RUN when this file was written: the expected values are read, not measured.
# allow-new-artifact: THR-A24, the test of the engine and interactor group (pl-thread.c)
# test/core_lang/test_thra24_swipl.jl — what THR-A24 added, checked on the code (pin 18168e62):
#   * `resizeThreadMax!`, `thread_max` (4 at `initPrologThreads!`, doubled by `alloc_thread` when the id equals it);
#   * `PL_create_engine`, `PL_destroy_engine` (the calling task keeps the engine it had);
#   * `activate_interactor`, `suspend_interactor`;
#   * `get_interactor` (blob, alias, the errors, `warn=false`);
#   * `done_interactor!`, `destroy_interactor!` (`engines_finished`, `th.info`, alias, flags, mutex);
#   * `copy_debug_mode!`, `attachConsole`.
# NOT COVERED (owed, the code is not here): the query path of `destroy_interactor!` (`interactor_query != 0`) and a defined `user:attach_console/0`.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
# A row never waits for a lock another task holds: the only lock a row takes is its own, in the calling task.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — these functions ride the term layer through the error terms and the blob atoms; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thra23_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.TLD_set_LD(nothing)          # the constructor made this task the main thread; the rows are about one attached to nothing
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
_key(name::Symbol) = LK.sym_key(_sym(name))

# run `f` with the calling task's slot empty, and empty again after it (as test/core_lang/test_thr_t3_class_a_swipl.jl)
function _clean(f)
    LK.TLD_set_LD(nothing)
    try
        return f()
    finally
        LK.TLD_set_LD(nothing)
    end
end

# a term reference holding the atom `name`, the atom word `a`, the integer `n`
function _ref_atom(ld, name::Symbol)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _sym(name))
    return t
end
function _ref_blob(ld, a)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, a)
    return t
end
function _ref_int(ld, n::Int)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, n)
    return t
end

# the formal part of the pending exception as texts, the exception cleared (nothing: none pending)

# a symbol that is a blob (an engine, a thread) has no text: `sym_text` refuses it (ArgumentError), the formal term shows it as "<other>"
_symtext_or_other(c) =
    try
        LK.sym_text(c)
    catch e
        e isa ArgumentError ? "<other>" : rethrow()
    end

function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    for i in 1:LK.nchildren(f)
        c = LK.child(f, i)
        push!(out, LK.kind(c) === LK.SYM ? _symtext_or_other(c) : "<other>")
    end
    LK.PL_clear_exception(ld)
    return out
end

# an engine that is an interactor: `is_engine` BEFORE the handle (the handle then has its mutex), the flag set; the calling task keeps its slot
# (in the order of `$engine_create/3`, pl-thread.c:4117-4131: `is_engine` first, so the handle has its mutex; the alias last)
function _interactor!(gd, ld, alias::Union{Nothing, Symbol}=nothing)
    e = LK.PL_create_engine(ld)
    info = e.thread_info
    info.is_engine = true
    h = LK.create_thread_handle(gd, info)
    h.flags |= LK.TH_IS_INTERACTOR
    alias === nothing ||
        @assert LK.aliasThread!(ld, info.pl_tid, _sym(:engine), _sym(alias))
    return e, info, h
end

@testset "THR-A24 r01 thread_max and resizeThreadMax! (pl-thread.c:1675-1687, alloc_thread)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test ts.thread_max == 4 && (@atomic ts.engines_finished) == 0           # GD->thread.thread_max = 4
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    @test (i2.pl_tid, i3.pl_tid) == (2, 3) && ts.thread_max == 4
    @test length(ts.infos) == 3
    i4 = LK.alloc_thread(gd)                                       # i == thread_max: resizeThreadMax()
    @test i4.pl_tid == 4 && ts.thread_max == 8 && length(ts.infos) == 4
    for id in 5:7
        @test LK.alloc_thread(gd).pl_tid == id
        @test ts.thread_max == 8
    end
    @test LK.alloc_thread(gd).pl_tid == 8 && ts.thread_max == 16
    @test length(ts.infos) == 8
    for _ in 9:15
        LK.alloc_thread(gd)
    end
    @test ts.thread_max == 16
    @test LK.alloc_thread(gd).pl_tid == 16 && ts.thread_max == 32
    # the function itself: it doubles and answers nothing
    @test LK.resizeThreadMax!(gd) === nothing
    @test ts.thread_max == 64
    # a database that has its main thread already keeps the count
    LK.initPrologThreads!(gd)
    @test ts.thread_max == 64
    # a new database starts at 4 again
    gd2, _ = _gd_ld()
    @test gd2.thread.thread_max == 4
    @test LK.resizeThreadMax!(gd2) === nothing && gd2.thread.thread_max == 8
    @test LK.resizeThreadMax!(gd2) === nothing && gd2.thread.thread_max == 16
end

@testset "THR-A24 r02 PL_create_engine (pl-thread.c:7118-7132)" begin
    _clean() do
        gd, ld = _gd_ld()
        ts = gd.thread
        # no engine in the slot: a new engine, the slot stays empty
        e = LK.PL_create_engine(ld)
        @test e isa LK.PL_local_data{_P} && e !== ld
        @test e.thread_info.pl_tid == 2 && ts.infos[2] === e.thread_info
        @test e.thread_info.status == LK.PL_THREAD_RUNNING && e.thread_info.open_count == 1
        @test !e.thread_info.has_tid                                # PL_set_engine(NULL)
        @test LK.GLOBAL_LD() === nothing
        @test ts.thread_max == 4
        e3 = LK.PL_create_engine(ld)
        @test e3.thread_info.pl_tid == 3 && e3 !== e
        # the task keeps the engine it had
        LK.TLD_set_LD(ld)
        @test ld.thread_info.has_tid
        e4 = LK.PL_create_engine(ld)
        @test e4 isa LK.PL_local_data{_P} && e4.thread_info.pl_tid == 4
        @test LK.GLOBAL_LD() === ld
        @test ts.infos[1].has_tid && !e4.thread_info.has_tid
        @test ts.thread_max == 8                                    # the id 4 doubled the count
        LK.TLD_set_LD(nothing)
        # an engine copies the main thread's data, whatever engine makes it (pl-thread.c:6964; swipl 10.1.20 asked: false, not the thread's true)
        LK._set_main_engine!(gd, ld)
        @test ts.infos[1].thread_data === ld
        e4.prolog_flag_occurs_check = LK.OCCURS_CHECK_TRUE
        e4.arith_max_rational_size = 77
        en = LK.PL_create_engine(e4)
        @test en.prolog_flag_occurs_check === LK.OCCURS_CHECK_FALSE
        @test en.arith_max_rational_size == ld.arith_max_rational_size != 77
        @test LK.PL_destroy_engine(en)
        # the attributes
        e5 = LK.PL_create_engine(ld, LK.PL_thread_attr(alias="eng"))
        @test e5.thread_info.alias !== nothing &&
            LK.sym_key(e5.thread_info.alias) == _key(:eng)
        @test ts.thread_table[_key(:eng)] == e5.thread_info.pl_tid
        @test LK.GLOBAL_LD() === nothing
        # no engine can be made: nothing, and no record
        n = length(ts.infos)
        gd.thread_enabled = false
        @test LK.PL_create_engine(ld) === nothing
        @test length(ts.infos) == n && LK.GLOBAL_LD() === nothing
        gd.thread_enabled = true
        gd.halt_cleaning = LK.CLN_PROLOG
        @test LK.PL_create_engine(ld) === nothing
        @test length(ts.infos) == n
        gd.halt_cleaning = LK.CLN_NORMAL
        # with an engine in the slot and no engine possible: the slot is restored
        LK.TLD_set_LD(ld)
        gd.thread_enabled = false
        @test LK.PL_create_engine(ld) === nothing
        @test LK.GLOBAL_LD() === ld && ld.thread_info.has_tid
        gd.thread_enabled = true
        @test !LK.holdsLock(gd, LK.L_THREAD)
    end
end

@testset "THR-A24 r03 PL_destroy_engine (pl-thread.c:7134-7155)" begin
    _clean() do
        gd, ld = _gd_ld()
        ts = gd.thread
        # an engine that is not the current one, the slot empty
        e = LK.PL_create_engine(ld)
        info = e.thread_info
        @test LK.PL_destroy_engine(e) === true
        @test info.status == LK.PL_THREAD_UNUSED && ts.infos[2] === nothing
        @test LK.GLOBAL_LD() === nothing
        # with an engine c in the slot: c is attached again afterwards
        e2 = LK.PL_create_engine(ld)
        info2 = e2.thread_info
        LK.TLD_set_LD(ld)
        @test LK.PL_destroy_engine(e2) === true
        @test info2.status == LK.PL_THREAD_UNUSED && ts.infos[info2.pl_tid] === nothing
        @test LK.GLOBAL_LD() === ld && ld.thread_info.has_tid
        LK.TLD_set_LD(nothing)
        # the engine is the current one: PL_thread_destroy_engine
        e3 = LK.PL_create_engine(ld)
        info3 = e3.thread_info
        @test LK.PL_set_engine(e3)[1] == LK.PL_ENGINE_SET
        @test LK.GLOBAL_LD() === e3
        @test LK.PL_destroy_engine(e3) === true
        @test info3.status == LK.PL_THREAD_UNUSED && ts.infos[info3.pl_tid] === nothing
        @test LK.GLOBAL_LD() === nothing
        # no engine: false
        @test LK.PL_destroy_engine(nothing) === false
        # the main engine is in use (its record has a thread id): false, the slot unchanged
        @test LK.PL_destroy_engine(ld) === false
        @test LK.GLOBAL_LD() === nothing && ts.infos[1].status == LK.PL_THREAD_RUNNING
        # an engine that has been destroyed cannot be set: false
        @test LK.PL_destroy_engine(e) === false
        @test LK.GLOBAL_LD() === nothing
        # an engine in use by another slot of the same task: INUSE, false
        e4 = LK.PL_create_engine(ld)
        LK.TLD_set_LD(e4)
        LK.set_system_thread_id(e4.thread_info)
        LK.TLD_set_LD(nothing)                                      # the record says "has a thread", the slot is empty
        @test e4.thread_info.has_tid
        @test LK.PL_destroy_engine(e4) === false
        @test e4.thread_info.status == LK.PL_THREAD_RUNNING
        @test !LK.holdsLock(gd, LK.L_THREAD)
    end
end

@testset "THR-A24 r04 activate_interactor and suspend_interactor (pl-thread.c:4266-4290)" begin
    _clean() do
        gd, ld = _gd_ld()
        e, info, h = _interactor!(gd, ld)
        @test h.interactor_mutex isa ReentrantLock && h.flags & LK.TH_IS_INTERACTOR != 0
        @test !info.has_tid && LK.GLOBAL_LD() === nothing
        @test LK.activate_interactor(h) === e
        @test LK.GLOBAL_LD() === e && info.has_tid && info.tid == LK.gettid()
        # suspend with no engine to go back to
        @test LK.suspend_interactor(nothing, h) === nothing
        @test LK.GLOBAL_LD() === nothing && !info.has_tid
        # suspend with the engine the task had
        LK.activate_interactor(h)
        @test LK.suspend_interactor(ld, h) === ld
        @test LK.GLOBAL_LD() === ld && !info.has_tid
        # a handle without a record: only the slot is set
        LK.activate_interactor(h)
        h.info = nothing
        @test LK.suspend_interactor(nothing, h) === nothing
        @test LK.GLOBAL_LD() === nothing && info.has_tid            # the record was not touched
    end
end

@testset "THR-A24 r05 get_interactor (pl-thread.c:4048-4093)" begin
    _clean() do
        gd, ld = _gd_ld()
        ts = gd.thread
        e, info, h = _interactor!(gd, ld, :eng)
        # by its blob
        t = _ref_blob(ld, h.symbol)
        @test LK.get_interactor(gd, ld, t, true) === h
        @test LK.PL_exception(ld, 0) == 0
        # by its alias
        ta = _ref_atom(ld, :eng)
        @test LK.get_interactor(gd, ld, ta, true) === h
        @test LK.PL_exception(ld, 0) == 0
        # a term that is no atom
        ti = _ref_int(ld, 5)
        @test LK.get_interactor(gd, ld, ti, true) === nothing
        @test _formal(ld) == ["type_error", "engine", "<other>"]
        @test LK.get_interactor(gd, ld, ti, false) === nothing
        @test LK.PL_exception(ld, 0) == 0
        # an atom that names nothing
        tn = _ref_atom(ld, :nosuch)
        @test LK.get_interactor(gd, ld, tn, true) === nothing
        @test _formal(ld) == ["existence_error", "engine", "nosuch"]
        @test LK.get_interactor(gd, ld, tn, false) === nothing
        @test LK.PL_exception(ld, 0) == 0
        # the alias of a thread that has no handle (the main thread)
        tm = _ref_atom(ld, :main)
        @test LK.get_interactor(gd, ld, tm, true) === nothing
        @test _formal(ld) == ["type_error", "engine", "main"]
        @test LK.get_interactor(gd, ld, tm, false) === nothing
        @test LK.PL_exception(ld, 0) == 0
        # `[]` is no text atom (swipl 10.1.20: type_error(engine, []))
        tl = LK.PL_new_term_ref(ld)
        LK.PL_put_nil(ld, tl)
        @test LK.get_interactor(gd, ld, tl, true) === nothing
        @test _formal(ld)[1:2] == ["type_error", "engine"]
        # a handle that is no interactor: a thread's
        i3 = LK.alloc_thread(gd)
        h3 = LK.create_thread_handle(gd, i3)
        t3 = _ref_blob(ld, h3.symbol)
        @test LK.get_interactor(gd, ld, t3, true) === nothing
        f = _formal(ld)
        @test f !== nothing && f[1:2] == ["type_error", "engine"]
        @test LK.get_interactor(gd, ld, t3, false) === nothing
        @test LK.PL_exception(ld, 0) == 0
        # an interactor without a record that has not finished: it does not exist
        h.info = nothing
        @test LK.get_interactor(gd, ld, t, true) === nothing
        f = _formal(ld)
        @test f !== nothing && f[1:2] == ["existence_error", "engine"]
        @test LK.get_interactor(gd, ld, t, false) === nothing
        @test LK.PL_exception(ld, 0) == 0
        # ... that has finished (no more answers, or done): it is returned
        h.flags |= LK.TH_INTERACTOR_NOMORE
        @test LK.get_interactor(gd, ld, t, true) === h
        h.flags &= ~LK.TH_INTERACTOR_NOMORE
        h.flags |= LK.TH_INTERACTOR_DONE
        @test LK.get_interactor(gd, ld, t, true) === h
        @test LK.PL_exception(ld, 0) == 0
        # by its alias, once its record is gone: the handle is found by the engine's id
        ts.infos[info.pl_tid] = nothing                             # h.info stays nothing
        h.alias = info.alias                                        # as `done_interactor!` leaves it
        @test LK.get_interactor(gd, ld, ta, true) === h
        @test LK.PL_exception(ld, 0) == 0
        al = info.alias
        @test LK._symbol_of_tid(gd, info.pl_tid, al) === h.symbol
        @test LK._symbol_of_tid(gd, 1, _sym(:main)) === nothing     # the main thread: no handle
        @test LK._symbol_of_tid(gd, 99, al) === nothing             # no such thread
        # another thread has the id now: the alias still names the engine that has ended
        other = LK.alloc_thread(gd)
        LK.create_thread_handle(gd, other)
        ts.infos[info.pl_tid] = other
        @test LK._symbol_of_tid(gd, info.pl_tid, al) === h.symbol
        @test LK.get_interactor(gd, ld, ta, true) === h
        other.status = LK.PL_THREAD_RUNNING
        @test LK.get_thread(ld, ta, false) === nothing              # no thread: `er->info` is NULL
        ts.infos[info.pl_tid] = info
        h.alias = nothing
        @test LK._symbol_of_tid(gd, info.pl_tid, al) === h.symbol   # from its record
    end
end

@testset "THR-A24 r06 done_interactor! (pl-thread.c:4216-4230)" begin
    _clean() do
        gd, ld = _gd_ld()
        ts = gd.thread
        e, info, h = _interactor!(gd, ld, :eng)
        tid = info.pl_tid
        LK.activate_interactor(h)
        @test info.open_count == 1 && LK.GLOBAL_LD() === e
        @test LK.done_interactor!(gd, h) === nothing
        @test h.flags & LK.TH_INTERACTOR_DONE != 0 && h.flags & LK.TH_IS_INTERACTOR != 0
        @test h.alias !== nothing && LK.sym_key(h.alias) == _key(:eng)     # copied from the record
        @test h.info === nothing
        @test (@atomic ts.engines_finished) == 1
        @test ts.infos[tid] === nothing && info.status == LK.PL_THREAD_UNUSED
        @test LK.GLOBAL_LD() === nothing
        # the alias stays valid for the last engine_next/2
        @test ts.thread_table[_key(:eng)] == tid
        @test LK.get_interactor(gd, ld, _ref_atom(ld, :eng), true) === h
        @test !LK.holdsLock(gd, LK.L_THREAD)
        # an interactor that has no alias
        e2, info2, h2 = _interactor!(gd, ld)
        LK.activate_interactor(h2)
        LK.done_interactor!(gd, h2)
        @test h2.alias === nothing && h2.info === nothing &&
            (@atomic ts.engines_finished) == 2
        @test h2.flags & LK.TH_INTERACTOR_DONE != 0
    end
end

@testset "THR-A24 r07 destroy_interactor! (pl-thread.c:4179-4206)" begin
    _clean() do
        gd, ld = _gd_ld()
        ts = gd.thread
        e, info, h = _interactor!(gd, ld, :eng)
        tid = info.pl_tid
        mx = h.interactor_mutex
        @test mx isa ReentrantLock
        h.flags |= LK.TH_INTERACTOR_NOMORE | LK.TH_INTERACTOR_DONE
        fid = LK.PL_open_foreign_frame(ld)
        h.interactor_package = LK.PL_record(ld, LK.PL_new_term_ref(ld))     # engine_post/2's record
        LK.PL_discard_foreign_frame(ld, fid)
        @test LK.destroy_interactor!(gd, h, true, false) === nothing
        @test (@atomic ts.engines_finished) == 1
        @test h.info === nothing
        @test info.status == LK.PL_THREAD_UNUSED && ts.infos[tid] === nothing
        @test !haskey(ts.thread_table, _key(:eng)) && h.alias === nothing
        @test h.flags == LK.TH_IS_INTERACTOR                        # NOMORE and DONE are cleared, the interactor bit stays
        @test h.interactor_package === nothing
        @test h.interactor_mutex === nothing
        @test !islocked(mx)
        @test LK.GLOBAL_LD() === nothing
        # a second call: no record, nothing counted
        @test LK.destroy_interactor!(gd, h, true, false) === nothing
        @test (@atomic ts.engines_finished) == 1 && h.info === nothing
        # unlock = true releases the lock `engine_destroy` took
        e2, info2, h2 = _interactor!(gd, ld)
        mx2 = h2.interactor_mutex
        lock(mx2)
        @test islocked(mx2)
        LK.destroy_interactor!(gd, h2, true, true)
        @test !islocked(mx2) && h2.interactor_mutex === nothing
        @test (@atomic ts.engines_finished) == 2
        # unlock = false leaves the lock where it is
        e3, info3, h3 = _interactor!(gd, ld)
        mx3 = h3.interactor_mutex
        lock(mx3)
        LK.destroy_interactor!(gd, h3, true, false)
        @test islocked(mx3) && h3.interactor_mutex === nothing
        unlock(mx3)
        @test (@atomic ts.engines_finished) == 3
        # after done_interactor!: the engine is gone already, nothing is counted again, DONE is cleared, the alias is removed
        e4, info4, h4 = _interactor!(gd, ld, :eng4)
        LK.activate_interactor(h4)
        LK.done_interactor!(gd, h4)
        @test (@atomic ts.engines_finished) == 4 && haskey(ts.thread_table, _key(:eng4))
        LK.destroy_interactor!(gd, h4, true, false)
        @test (@atomic ts.engines_finished) == 4
        @test h4.flags == LK.TH_IS_INTERACTOR
        @test !haskey(ts.thread_table, _key(:eng4)) && h4.alias === nothing
        @test !LK.holdsLock(gd, LK.L_THREAD)
    end
end

@testset "THR-A24 r08 _unalias_handle! (pl-thread.c unalias_thread, over the handle)" begin
    _clean() do
        gd, ld = _gd_ld()
        ts = gd.thread
        e, info, h = _interactor!(gd, ld, :eng)
        # a handle without an alias: nothing
        @test LK._unalias_handle!(gd, h) === nothing
        @test h.alias === nothing && haskey(ts.thread_table, _key(:eng))
        # an alias in the table: removed from the table and from the handle
        h.alias = _sym(:eng)
        @test LK._unalias_handle!(gd, h) === nothing
        @test !haskey(ts.thread_table, _key(:eng)) && h.alias === nothing
        # an alias that is not in the table is kept on the handle
        h.alias = _sym(:nowhere)
        @test LK._unalias_handle!(gd, h) === nothing
        @test h.alias !== nothing && LK.sym_key(h.alias) == _key(:nowhere)
        # the main thread's alias is not touched
        @test ts.thread_table[_key(:main)] == 1
    end
end

@testset "THR-A24 r09 copy_debug_mode! (pl-thread.c:4252-4264)" begin
    # `debugmode` and `tracemode` print a silent message through printMessage; pinned: the two flags only (UNVERIFIED on a bare database)
    gd, from = _gd_ld()
    to = LK.PL_local_data{_P}(gd)
    to.GD = gd
    to.debugstatus_debugging = false
    to.debugstatus_tracing = false
    from.debugstatus_debugging = true
    from.debugstatus_tracing = false
    @test LK.copy_debug_mode!(to, from) === nothing
    @test to.debugstatus_debugging && !to.debugstatus_tracing
    @test from.debugstatus_debugging && !from.debugstatus_tracing
    from.debugstatus_tracing = true
    @test LK.copy_debug_mode!(to, from) === nothing
    @test to.debugstatus_debugging && to.debugstatus_tracing
    @test from.debugstatus_debugging && from.debugstatus_tracing
    # both off
    from.debugstatus_debugging = false
    from.debugstatus_tracing = false
    @test LK.copy_debug_mode!(to, from) === nothing
    @test !to.debugstatus_debugging && !to.debugstatus_tracing
    @test !from.debugstatus_debugging && !from.debugstatus_tracing
    # equal already: nothing changes
    @test LK.copy_debug_mode!(to, from) === nothing
    @test !to.debugstatus_debugging && !to.debugstatus_tracing
    # tracing only on the target: it is turned off
    to.debugstatus_debugging = true
    to.debugstatus_tracing = true
    from.debugstatus_debugging = true
    from.debugstatus_tracing = false
    @test LK.copy_debug_mode!(to, from) === nothing
    @test to.debugstatus_debugging && !to.debugstatus_tracing
end

# pl-thread.c:1484-1488: `discard_thread` calls `destroy_interactor(h, true, false)` for an engine; the thread of `start_thread_gc_thread` reaches it
@testset "S13GCLIFT r01 a dropped engine is destroyed by the collector of handles (pl-thread.c:1484-1550)" begin
    _clean() do
        gd, ld = _gd_ld()
        ts = gd.thread
        e, info, h = _interactor!(gd, ld)
        e2, info2, h2 = _interactor!(gd, ld)
        n = @atomic ts.engines_finished
        LK.release_thread_handle(gd, h.symbol)                      # the atom of the engine is collected: gc_thread starts the task
        LK.release_thread_handle(gd, h2.symbol)
        @test ts.thread_gc_running
        for _ in 1:1000
            ts.thread_gc_running || break
            yield()
        end
        @test !ts.thread_gc_running && ts.gced_threads === nothing  # the task came to its end
        @test (@atomic ts.engines_finished) == n + 2
        @test h.info === nothing && h2.info === nothing
        @test info.status == LK.PL_THREAD_UNUSED && info2.status == LK.PL_THREAD_UNUSED
        @test ts.handles[h.serial] === nothing && ts.handles[h2.serial] === nothing
        # a later handle finds a collector that can start again
        _, info3, h3 = _interactor!(gd, ld)
        LK.release_thread_handle(gd, h3.symbol)
        for _ in 1:1000
            ts.thread_gc_running || break
            yield()
        end
        @test !ts.thread_gc_running && (@atomic ts.engines_finished) == n + 3
        @test info3.status == LK.PL_THREAD_UNUSED
    end
end

@testset "THR-A24 r10 attachConsole (pl-thread.c:7026-7040)" begin
    # a database with no `user:attach_console/0`: the call does not succeed; the exception it may leave is cleared
    gd, ld = _gd_ld()
    # swipl (oracle): with the autoload flag off, `user:attach_console` raises existence_error(procedure, attach_console/0) and the call answers `no`;
    # with autoload on, a booted swipl autoloads library(threadutil) and answers `yes`. This database has no `$undefined_procedure/4` hook, so the
    # autoload flag is switched off to reach the existence-error path swipl takes (pending a state probe of the autoload-on path, S04B-FIX3 option A).
    # The flag itself too, as set_prolog_flag/2 does: `'$undefined_procedure'/4` (boot/init.pl:965) reads the flag, not the mask bit.
    LK.setPrologFlag(gd, "autoload", LK.FT_ATOM, "false")
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_AUTOLOAD)
    @test LK.attachConsole(gd, ld) === false
    LK.PL_clear_exception(ld)
    @test LK.attachConsole(gd, ld) === false                        # the foreign frame was discarded: a second call works the same
    LK.PL_clear_exception(ld)
end
