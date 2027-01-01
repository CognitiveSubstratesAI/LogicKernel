# ORIGINAL: LK-ONLY — the current engine of THR-T3 (the task-local slot, PL_thread_self(), PL_set_engine, _PL_switch_engine, attach, destroy). Expected values are written by hand from swipl-devel 18168e62's pl-thread.c (each testset names its lines): the C interface (PL_thread_attach_engine, PL_set_engine) cannot be asked from a Prolog goal, and no swipl probe reads the engine slot, so no value comes from the oracle.
# allow-new-artifact: THR-T3, the test of the current engine (design evidence/THREADS-SCOPE/core_design.md row R2 (c))
# test/core_lang/test_thr_t3_class_a_swipl.jl — what THR-T3 added, checked on the code (pin 18168e62):
#   * THE SLOT (pl-thread.h:423-426): `GLOBAL_LD`, `TLD_set_LD`, `GET_LD(gd)` over the calling task's storage; the slot of another database is not `gd`'s;
#   * `PL_thread_self()` (pl-thread.c:1745-1755): the id of the engine in the slot, -1 with none;
#   * `PL_thread_attach_engine` (pl-thread.c:6927-7007): a record RUNNING with the slot written; a second attach raises the open count; the attributes
#     (alias, class, flags, stack_limit); a taken alias answers -1 and leaves nothing; threads disabled or the halt in progress answer -1;
#   * `copy_local_data!` (pl-thread.c:2263-2320): the inherited settings and the debug status rules;
#   * `PL_thread_destroy_engine` (pl-thread.c:7010-7022): the count falls, at 0 the record is freed and the slot cleared; false with no engine;
#   * `PL_set_engine`, `_PL_switch_engine`, `_PL_reset_engine` (pl-thread.c:7074-7176): SET, INVAL, INUSE, the old engine, CURRENT and NONE;
#   * the query hot path writes no slot (design R2 (c)): a task that only runs a query has no engine in the slot.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/SWI-Prolog.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thr_t2_class_a_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.TLD_set_LD(nothing)          # the constructor made this task the main thread; the rows are about one attached to nothing
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
_key(name::Symbol) = LK.sym_key(_sym(name))

# run `f` with the calling task's slot empty, and empty again after it
function _clean(f)
    LK.TLD_set_LD(nothing)
    try
        return f()
    finally
        LK.TLD_set_LD(nothing)
    end
end

@testset "THR-T3 r01: the slot accessors (pl-thread.h:423-426)" begin
    _clean() do
        gd, ld = _gd_ld()
        gd2, ld2 = _gd_ld()
        @test LK.GLOBAL_LD() === nothing && LK.PL_current_engine() === nothing
        @test LK.GET_LD(gd) === nothing
        LK.TLD_set_LD(ld)
        @test LK.GLOBAL_LD() === ld && LK.PL_current_engine() === ld
        @test LK.GET_LD(gd) === ld
        @test LK.GET_LD(gd2) === nothing                            # the slot holds another database's engine
        LK.TLD_set_LD(nothing)
        @test LK.GLOBAL_LD() === nothing && LK.GET_LD(gd) === nothing
        LK.TLD_set_LD(ld)
        @test LK.GLOBAL_LD() === ld
    end
end

@testset "THR-T3 r02: PL_thread_self() (pl-thread.c:1745-1755)" begin
    _clean() do
        gd, ld = _gd_ld()
        @test LK.PL_thread_self() == -1                             # thread has no Prolog thread
        LK.TLD_set_LD(ld)
        @test LK.PL_thread_self() == 1 && LK.PL_thread_self() == LK.PL_thread_self(ld)
        info = LK.alloc_thread(gd)
        LK.TLD_set_LD(info.thread_data)
        @test LK.PL_thread_self() == 2
        LK.TLD_set_LD(nothing)
        @test LK.PL_thread_self() == -1
    end
end

@testset "THR-T3 r03: attach and destroy (pl-thread.c:6927-7022)" begin
    _clean() do
        gd, ld = _gd_ld()
        @test LK.PL_thread_attach_engine(ld) == 2
        ldnew = LK.GLOBAL_LD()
        info = gd.thread.infos[2]
        @test ldnew isa LK.PL_local_data{_P} && ldnew !== ld && info.thread_data === ldnew
        @test ldnew.thread_info === info && ldnew.GD === gd && LK.GET_LD(gd) === ldnew
        @test info.status == LK.PL_THREAD_RUNNING && info.open_count == 1
        @test info.has_tid && info.debug && info.detached             # no PL_THREAD_NOT_DETACHED: detached
        @test info.goal === nothing && info.module_ == LK.MODULE_user(gd).index != 0      # pl-thread.c:7357-7358 (af9e2e7e)
        @test LK.sym_text(info.class) == "user" && LK.info_alias(gd, info) === nothing
        @test info.stack_limit == gd.options.stackLimit != 0          # initialise_thread: no limit given, the option's (pl-thread.c:647)
        @test LK.PL_thread_self() == 2 && gd.thread.highest_id == 2
        @test gd.statistics_threads_created == 2
        @test lk_lock_free(gd, LK.L_THREAD)
        # attached already: the count is raised, no record is made
        @test LK.PL_thread_attach_engine(ld) == 2
        @test info.open_count == 2 && length(gd.thread.infos) == 2 &&
            LK.GLOBAL_LD() === ldnew
        # destroy: the count falls; at 0 the record is freed and the slot cleared
        @test LK.PL_thread_destroy_engine()
        @test info.open_count == 1 && LK.GLOBAL_LD() === ldnew &&
            info.status == LK.PL_THREAD_RUNNING
        @test LK.PL_thread_destroy_engine()
        @test info.open_count == 0 && info.status == LK.PL_THREAD_UNUSED && !info.has_tid
        @test gd.thread.infos[2] === nothing && gd.thread.highest_id == 1
        @test LK.GLOBAL_LD() === nothing && LK.PL_thread_self() == -1
        @test !LK.PL_thread_destroy_engine()                        # we had no thread
        @test lk_lock_free(gd, LK.L_THREAD)
    end
end

@testset "THR-T3 r04: the attributes (pl-thread.c:6954-7003)" begin
    _clean() do
        gd, ld = _gd_ld()
        attr = LK.PL_thread_attr(
            stack_limit=12345, alias="worker", thread_class="system",
            flags=LK.PL_THREAD_NO_DEBUG | LK.PL_THREAD_NOT_DETACHED
        )
        @test LK.PL_thread_attach_engine(ld, attr) == 2
        info = gd.thread.infos[2]
        ldnew = info.thread_data
        @test info.stack_limit == 12345 && LK.sym_text(info.class) == "system"
        @test ldnew.stacks_limit == 12345 ÷ 8                       # initialise_thread: initPrologStacks(info->stack_limit), in words
        # the limit is below the stacks a thread starts with, and only a growth looks at it: goals run (a C thread attached to swipl
        # with this limit ran `$thread_init` without an exception; `thread_create(true,Id,[stack_limit(12345)])` ends with `true`)
        tru = LK.visibleProcedure(gd, _sym(Symbol("true")), 0, LK.MODULE_system(gd))
        @test LK.PL_call_predicate(
            gd, ldnew, LK.MODULE_system(gd), LK.PL_Q_CATCH_EXCEPTION, tru, 0
        )
        @test !info.detached                                        # PL_THREAD_NOT_DETACHED: Prolog may join
        @test !info.debug && !ldnew.debugstatus_tracing && !ldnew.debugstatus_debugging
        @test LK.sym_key(LK.info_alias(gd, info)) == _key(:worker)
        @test gd.thread.thread_table[_key(:worker)] == info.symbol != 0
        @test LK.sym_key(LK.PL_get_thread_alias(ld, 2)) == _key(:worker)
        @test LK.PL_thread_destroy_engine()
        # not detached: the record and its alias stay for the thread that joins it (freePrologThread, pl-thread.c:846). A C thread of
        # swipl 10.1.20 attached with these flags is `thread_property(worker, status(exited(_)))` after it let its engine go
        @test gd.thread.thread_table[_key(:worker)] == info.symbol != 0 &&
            gd.thread.infos[2] === info
        @test info.status == LK.PL_THREAD_EXITED && info.thread_data === nothing
        # the flags are three distinct bits (SWI-Prolog.h:1402-1404)
        @test (
            LK.PL_THREAD_NO_DEBUG, LK.PL_THREAD_NOT_DETACHED, LK.PL_THREAD_CUR_STREAMS
        ) == (1, 2, 4)
        # the defaults of an attribute record are upstream's zeroed one
        d = LK.PL_thread_attr()
        @test d.stack_limit == 0 && d.alias === nothing && d.flags == 0 &&
            d.thread_class === nothing
    end
end

@testset "THR-T3 r05: attach is refused (pl-thread.c:6942-6960, 6990-6997)" begin
    _clean() do
        gd, ld = _gd_ld()
        # -1 and the errno the C sets (S13RULE1J)
        refused(args...) = begin
            Libc.errno(0)
            tid = LK.PL_thread_attach_engine(ld, args...)
            (tid, Libc.errno())
        end
        # a taken alias: -1, the slot is cleared, the record is freed
        @test refused(LK.PL_thread_attr(alias="main")) == (-1, Libc.EPERM)
        @test LK.GLOBAL_LD() === nothing && LK.PL_thread_self() == -1
        @test length(gd.thread.infos) == 2 && gd.thread.infos[2] === nothing &&
            gd.thread.highest_id == 1
        @test gd.thread.thread_table ==
            Dict{UInt64, UInt64}(_key(:main) => gd.thread.infos[1].symbol)
        # threads disabled
        gd.thread_enabled = false
        @test refused() == (-1, Libc.EPERM)
        gd.thread_enabled = true
        @test length(gd.thread.infos) == 2 && LK.GLOBAL_LD() === nothing
        # the halt in progress
        gd.halt_cleaning = LK.CLN_IO
        @test refused() == (-1, Libc.EPERM)
        gd.halt_cleaning = LK.CLN_NORMAL
        @test length(gd.thread.infos) == 2 && LK.GLOBAL_LD() === nothing
        @test LK.PL_thread_attach_engine(ld) == 2                   # the slot freed last is taken first (alloc_thread)
        @test lk_lock_free(gd, LK.L_THREAD)
    end
end

@testset "THR-T3 r06: copy_local_data! (pl-thread.c:2263-2320)" begin
    _clean() do
        gd, ld = _gd_ld()
        ld.prompt_current = _sym(:foo)
        ld.prompt_first = _sym(:bar)
        ld.modules_source = 7
        ld.modules_typein = 8
        ld.prolog_flag_mask = UInt64(0x1234)
        ld.debugstatus_skiplevel = UInt(5)                          # not SKIP_VERY_DEEP
        ld.debugstatus_tracing = true
        ld.debugstatus_debugging = true
        # copied with the rest of _debugstatus (pl-thread.c:2282 at 18168e629eab)
        ld.debugstatus_leashing = 3
        ld.debugstatus_visible = 9
        # swipl 10.1.20: after set_prolog_flag(encoding, octet) a file a new thread opens has encoding(octet)
        ld.encoding = LK.ENC_OCTET
        # not copied (pl-thread.c): swipl 10.1.20 gives a file a new thread reads unicode_atoms(accept) after `reject`
        ld.unicode_atoms = LK.S_UATOMS_REJECT
        @test LK.PL_thread_attach_engine(ld) == 2
        n = gd.thread.infos[2].thread_data
        @test n.encoding === LK.ENC_OCTET
        @test n.unicode_atoms === LK.S_UATOMS_ACCEPT
        @test LK.sym_key(n.prompt_current) == _key(:foo) &&
            LK.sym_key(n.prompt_first::_P) == _key(:bar)
        @test n.modules_source == 7 && n.modules_typein == 8 &&
            n.prolog_flag_mask == UInt64(0x1234)
        @test n.prolog_flag_occurs_check == ld.prolog_flag_occurs_check &&
            n.arith_f_flags == ld.arith_f_flags
        @test n.debugstatus_skiplevel == LK.SKIP_VERY_DEEP          # a skip level of the parent is not inherited
        @test !n.debugstatus_tracing && !n.debugstatus_debugging
        @test n.debugstatus_leashing == 3 && n.debugstatus_visible == 9
        @test ld.debugstatus_tracing && ld.debugstatus_debugging &&
            ld.debugstatus_skiplevel == UInt(5)   # the parent is unchanged
        @test LK.PL_thread_destroy_engine()
        # skip level SKIP_VERY_DEEP: the debug state is copied. The freed number is given again (swipl: 2, 2, 2 for a C thread that
        # attaches and lets go three times)
        ld.debugstatus_skiplevel = LK.SKIP_VERY_DEEP
        @test LK.PL_thread_attach_engine(ld) == 2
        n = gd.thread.infos[2].thread_data
        @test n.debugstatus_tracing && n.debugstatus_debugging
        @test LK.PL_thread_destroy_engine()
        # a thread that cannot be debugged ends in nodebug mode whatever the parent has
        @test LK.PL_thread_attach_engine(
            ld, LK.PL_thread_attr(flags=LK.PL_THREAD_NO_DEBUG)
        ) == 2
        n = gd.thread.infos[2].thread_data
        @test !n.debugstatus_tracing && !n.debugstatus_debugging &&
            !gd.thread.infos[2].debug
    end
end

@testset "THR-T3 r06b: an attached engine shares the standard streams (pl-file.c copyStandardStreams, unreferenceStandardStreams)" begin
    _clean() do
        gd, ld = _gd_ld()
        sin, sout, serr = LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld)
        refs() = (sin.references[], sout.references[], serr.references[])
        r0 = refs()
        @test r0 == (2, 2, 1)                                       # initIO: referenceStandardStreams(LD)
        f, _ = LK.Sopen_file(tempname(), "w")
        ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = f
        # no PL_THREAD_CUR_STREAMS: the current streams are the user streams, not the creator's current ones
        @test LK.PL_thread_attach_engine(ld) == 2
        n = LK.GLOBAL_LD()
        @test LK.Suser_input(n) === sin && LK.Suser_output(n) === sout &&
            LK.Suser_error(n) === serr
        @test LK.Scurin(n) === sin && LK.Scurout(n) === sout
        @test refs() == r0 .+ (2, 2, 1)
        @test LK.PL_thread_destroy_engine()                         # freePrologLocalData: unreferenceStandardStreams
        @test refs() == r0
        # with it: the creator's current output
        @test LK.PL_thread_attach_engine(
            ld, LK.PL_thread_attr(flags=LK.PL_THREAD_CUR_STREAMS)
        ) == 2
        @test LK.Scurout(LK.GLOBAL_LD()) === f && f.references[] == 1
        @test LK.PL_thread_destroy_engine()
        @test refs() == r0 && f.references[] == 0
        ld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = sout
        LK.Sclose(f)
    end
end

@testset "THR-T3 r07: PL_set_engine (pl-thread.c:7074-7127)" begin
    _clean() do
        gd, ld = _gd_ld()
        @test LK.PL_thread_attach_engine(ld) == 2
        e = LK.GLOBAL_LD()
        info = e.thread_info
        @test (LK.PL_ENGINE_SET, LK.PL_ENGINE_INVAL, LK.PL_ENGINE_INUSE) == (0, 2, 3)
        # CURRENT, and the engine it already is: nothing changes
        @test LK.PL_set_engine(LK.PL_ENGINE_CURRENT) == (LK.PL_ENGINE_SET, e)
        @test LK.PL_set_engine(e) == (LK.PL_ENGINE_SET, e) && info.has_tid &&
            LK.GLOBAL_LD() === e
        # no engine: the old one is detached
        @test LK.PL_set_engine(nothing) == (LK.PL_ENGINE_SET, e)
        @test LK.GLOBAL_LD() === nothing && !info.has_tid && LK.PL_thread_self() == -1
        @test LK.PL_set_engine(nothing) == (LK.PL_ENGINE_SET, nothing)
        # an engine of a record that runs on no thread
        @test LK.PL_set_engine(e) == (LK.PL_ENGINE_SET, nothing)
        @test LK.GLOBAL_LD() === e && info.has_tid && LK.PL_thread_self() == 2
        # the main engine runs (has_tid): in use, also through PL_ENGINE_MAIN; nothing changes
        @test LK.PL_set_engine(ld) == (LK.PL_ENGINE_INUSE, e)
        @test LK.PL_set_engine(LK.PL_ENGINE_MAIN, ld) == (LK.PL_ENGINE_INUSE, e)
        @test LK.GLOBAL_LD() === e && info.has_tid
        # PL_ENGINE_MAIN without the main engine, and PL_ENGINE_NONE as an argument: not an engine
        @test LK.PL_set_engine(LK.PL_ENGINE_MAIN) == (LK.PL_ENGINE_INVAL, e)
        @test LK.PL_set_engine(LK.PL_ENGINE_NONE) == (LK.PL_ENGINE_INVAL, e)
        # the main record released by its thread: the main engine can be set, the old engine is detached
        gd.thread.infos[1].has_tid = false
        @test LK.PL_set_engine(LK.PL_ENGINE_MAIN, ld) == (LK.PL_ENGINE_SET, e)
        @test LK.GLOBAL_LD() === ld && !info.has_tid && gd.thread.infos[1].has_tid &&
            LK.PL_thread_self() == 1
        # an engine that was destroyed is no engine; one with no database is none either
        LK.TLD_set_LD(e)
        info.has_tid = true
        @test LK.PL_thread_destroy_engine() && info.status == LK.PL_THREAD_UNUSED
        @test LK.PL_set_engine(e) == (LK.PL_ENGINE_INVAL, nothing)
        bare = LK.PL_local_data{_P}(gd)             # the constructor sets `GD` and names the main record: in use
        @test LK.GLOBAL_LD() === nothing            # the record holds `ld`: initPrologThreads returns, threads_ready
        @test LK.PL_set_engine(bare) == (LK.PL_ENGINE_INUSE, nothing)
        bare.GD = nothing                                           # no database: no engine
        @test LK.PL_set_engine(bare) == (LK.PL_ENGINE_INVAL, nothing)
        @test lk_lock_free(gd, LK.L_THREAD)
    end
end

@testset "THR-T3 r08: _PL_switch_engine and _PL_reset_engine (pl-thread.c:7157-7176)" begin
    _clean() do
        gd, ld = _gd_ld()
        a = LK.alloc_thread(gd).thread_data                         # RESERVED: runs on no thread
        a.GD = gd
        @atomic a.magic = LK.LD_MAGIC                               # as `initialise_thread` leaves it
        b = LK.alloc_thread(gd).thread_data
        b.GD = gd
        @atomic b.magic = LK.LD_MAGIC
        old = LK._PL_switch_engine(a)
        @test old === LK.PL_ENGINE_NONE && LK.GLOBAL_LD() === a     # was attached to none
        old2 = LK._PL_switch_engine(b)
        @test old2 === a && LK.GLOBAL_LD() === b && !a.thread_info.has_tid
        @test LK._PL_switch_engine(ld) === nothing                  # main is in use: not set
        @test LK.GLOBAL_LD() === b
        @test LK._PL_reset_engine(old2) === nothing
        @test LK.GLOBAL_LD() === a && b.thread_info.has_tid == false
        @test LK._PL_reset_engine(old) === nothing                  # PL_ENGINE_NONE: no engine
        @test LK.GLOBAL_LD() === nothing && !a.thread_info.has_tid
    end
end

@testset "THR-T3 r09: running a query writes no slot (design R2 (c))" begin
    _clean() do
        gd, ld = _gd_ld()
        @test LK.GLOBAL_LD() === nothing
        # one answer, `true`: the query runs on `ld` as an argument; the slot is as it was
        @test length(LK.query_answers(ld, _sym(Symbol("true")))) == 1
        @test LK.GLOBAL_LD() === nothing && LK.PL_thread_self() == -1
        # with an attached engine, a query on the main engine leaves the slot on the attached one
        @test LK.PL_thread_attach_engine(ld) == 2
        e = LK.GLOBAL_LD()
        @test length(LK.query_answers(ld, _sym(Symbol("true")))) == 1
        @test LK.GLOBAL_LD() === e && LK.PL_thread_self() == 2
        @test length(LK.query_answers(e, _sym(Symbol("true")))) == 1
        @test LK.GLOBAL_LD() === e
        @test LK.PL_thread_destroy_engine()
    end
end
