# ORIGINAL: S13MAINLD — the main thread's engine in its task's slot (`_TLD_set_main!`, `_set_main_engine!`, `_database_ld`, src/pl-thread.jl), on every
# term type: `TLD_set_LD(&PL_local_data)` of `initPrologThreads` (pl-thread.c:990-1060 at the pin 18168e629eab) and what follows from it for
# `PL_thread_attach_engine` (:6927), `PL_thread_destroy_engine` (:7010) and `PL_set_engine` (:7074) in the main thread.
# These are C calls: no Prolog goal answers them, so the expected values are read from the C code. A C process has one `GD` and one
# `PL_local_data`: for several engines of one database, the copy of a database and two databases the choice is written at `_TLD_set_main!`.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the main thread's slot: src/pl-thread.jl, src/pl-global.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MLT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# Before the first database of the process, which boots the template: the boot runs in this task on an engine of its own.
const _ML_PRE_GD = LK.setupProlog(_MLT)
const _ML_PRE_LD = LK.PL_local_data{_MLT}(_ML_PRE_GD)
const _ML_FIRST_GD = LK.PL_global_data{_MLT}()
const _ML_AFTER_BOOT = LK.GLOBAL_LD()

"Run `f` with the slot of the calling task empty, and empty it again."
function _ml_clean(f)
    LK.TLD_set_LD(nothing)
    try
        return f()
    finally
        LK.TLD_set_LD(nothing)
    end
end

"A database and the engine this task made for it."
function _ml_new()
    gd = LK.PL_global_data{_MLT}()
    return gd, LK.PL_local_data{_MLT}(gd)
end

"What `f` answers in a task of its own, which is attached to nothing."
_ml_task(f) = fetch(Threads.@spawn f())

@testset "R1 the maker of the engine is the main thread (pl-thread.c:1022-1041)" begin
    _ml_clean() do
        gd, ld = _ml_new()
        info = gd.thread.infos[1]
        @test LK.GLOBAL_LD() === ld && LK.PL_current_engine() === ld
        @test LK.GET_LD(gd) === ld && LK._database_ld(gd) === ld
        @test LK.PL_thread_self() == 1
        @test ld.thread_info === info && info.open_count == 1 && info.has_tid
        @test info.tid > 0 && info.status == LK.PL_THREAD_RUNNING
        @test info.thread_data === nothing                      # entered when it is first named
        LK._set_main_engine!(gd, ld)
        @test info.thread_data === ld && LK.GLOBAL_LD() === ld
    end
end

@testset "R2 the boot of the template gives the task's engine back" begin
    @test _ML_AFTER_BOOT === _ML_PRE_LD
    @test LK.gd_template(_MLT).thread.infos[1].thread_data === nothing
    @test _ML_FIRST_GD.thread.infos[1].thread_data === nothing
end

@testset "R3 attach and destroy in the main thread (pl-thread.c:6934-6942, :7010-7022)" begin
    _ml_clean() do
        gd, ld = _ml_new()
        info = gd.thread.infos[1]
        n = gd.thread.highest_allocated
        @test LK.PL_thread_attach_engine(ld) == 1               # LD->thread.info->open_count++
        @test LK.PL_thread_attach_engine(ld) == 1
        @test info.open_count == 3 && gd.thread.highest_allocated == n
        @test LK.PL_thread_destroy_engine() && LK.PL_thread_destroy_engine()
        @test info.open_count == 1 && LK.GLOBAL_LD() === ld
        # the record holds no engine yet: the slot is cleared, the thread is not freed
        @test LK.PL_thread_destroy_engine()
        @test LK.GLOBAL_LD() === nothing && !info.has_tid && info.open_count == 0
        @test info.status == LK.PL_THREAD_RUNNING && (@atomic ld.magic) == LK.LD_MAGIC
        @test LK.PL_thread_destroy_engine() === false           # we had no thread
        @test LK.PL_thread_self() == -1
    end
end

@testset "R4 the main thread's own engine is freed at 0 (pl-thread.c:7014-7017)" begin
    _ml_clean() do
        gd, ld = _ml_new()
        info = gd.thread.infos[1]
        e = LK.PL_create_engine(ld)                             # a second thread: freePrologThread asserts that one is left
        @test e !== nothing && info.thread_data === ld && LK.GLOBAL_LD() === ld
        @test info.has_tid && info.open_count == 1
        @test LK.PL_thread_destroy_engine()
        @test LK.GLOBAL_LD() === nothing && info.thread_data === nothing
        @test info.status == LK.PL_THREAD_EXITED && !info.has_tid
        @test (@atomic ld.magic) == 0
        @test LK.PL_set_engine(ld) == (LK.PL_ENGINE_INVAL, nothing)
        # the record is empty again, but a task attached to another thread of the database is not the main thread
        @test LK.PL_set_engine(e) == (LK.PL_ENGINE_SET, nothing)
        LK.PL_local_data{_MLT}(gd)
        @test LK.GLOBAL_LD() === e && !info.has_tid && LK.PL_thread_self() == 2
    end
end

@testset "R5 PL_set_engine in the main thread (pl-thread.c:7074-7115)" begin
    _ml_clean() do
        gd, ld = _ml_new()
        info = gd.thread.infos[1]
        @test LK.PL_set_engine(ld) == (LK.PL_ENGINE_SET, ld)                    # new == current
        @test LK.PL_set_engine(LK.PL_ENGINE_CURRENT) == (LK.PL_ENGINE_SET, ld)
        @test LK.PL_set_engine(LK.PL_ENGINE_MAIN, ld) == (LK.PL_ENGINE_INUSE, ld)   # the name is not `current`
        @test _ml_task(() -> LK.PL_set_engine(ld)) == (LK.PL_ENGINE_INUSE, nothing)
        @test LK.GLOBAL_LD() === ld && info.has_tid
        @test LK.PL_set_engine(nothing) == (LK.PL_ENGINE_SET, ld)
        @test LK.GLOBAL_LD() === nothing && !info.has_tid && LK.PL_thread_self() == -1
        # any thread can take the main engine now, and this one not while it runs there
        there = _ml_task() do
            took = LK.PL_set_engine(LK.PL_ENGINE_MAIN, ld)
            again = _ml_task(() -> LK.PL_set_engine(ld))
            return (
                took,
                again,
                LK.GLOBAL_LD() === ld,
                LK.PL_thread_self(),
                LK.PL_set_engine(nothing)
            )
        end
        @test there == (
            (LK.PL_ENGINE_SET, nothing), (LK.PL_ENGINE_INUSE, nothing), true, 1,
            (LK.PL_ENGINE_SET, ld)
        )
        @test LK.PL_set_engine(ld) == (LK.PL_ENGINE_SET, nothing)
        @test LK.GLOBAL_LD() === ld && info.has_tid
        # another engine and back: the main engine rests meanwhile
        e = LK.PL_create_engine(ld)
        @test LK.GLOBAL_LD() === ld && info.has_tid
        @test LK.PL_set_engine(e) == (LK.PL_ENGINE_SET, ld) && !info.has_tid
        @test LK.PL_thread_self() == 2
        @test LK.PL_set_engine(ld) == (LK.PL_ENGINE_SET, e) && info.has_tid
        @test LK.PL_destroy_engine(e) && LK.GLOBAL_LD() === ld
    end
end

@testset "R6 a host task that never attached (pl-thread.c:6944-7007)" begin
    _ml_clean() do
        gd, ld = _ml_new()
        info = gd.thread.infos[1]
        @test _ml_task() do
            LK.GLOBAL_LD() === nothing && LK.GET_LD(gd) === nothing &&
                LK.PL_thread_self() == -1
        end
        LK._set_main_engine!(gd, ld)
        @test _ml_task(() -> LK._database_ld(gd)) === nothing   # nor does it run the main engine
        @test _ml_task(() -> LK._flag_ld(gd)) === nothing
        @test _ml_task(LK.PL_thread_destroy_engine) === false
        @test _ml_task(LK.initEncoding) === LK.ENC_ANSI         # pl-ctype.c initEncoding: !HAS_LD
        @test LK.initEncoding() === ld.encoding
        there = _ml_task() do
            tid = LK.PL_thread_attach_engine(ld)
            mine = LK.GLOBAL_LD()
            own = mine !== ld && LK.GET_LD(gd) === mine && LK._database_ld(gd) === mine
            # an engine of thread 1 made here does not take the slot of an attached thread
            LK.PL_local_data{_MLT}(gd)
            kept = LK.GLOBAL_LD() === mine
            return (
                tid, own, kept, LK.PL_thread_destroy_engine(), LK.GLOBAL_LD() === nothing
            )
        end
        @test there == (2, true, true, true, true)
        @test LK.GLOBAL_LD() === ld && info.open_count == 1 && info.has_tid
        @test info.thread_data === ld
    end
end

@testset "R7 the copy of a database has a main thread nobody attached to" begin
    _ml_clean() do
        gd, ld = _ml_new()
        LK._set_main_engine!(gd, ld)
        @test LK.PL_thread_attach_engine(ld) == 1
        c = LK.PL_global_data{_MLT}()                           # the copy of the booted template
        @test LK.GLOBAL_LD() === ld && LK.GET_LD(c) === nothing
        @test LK._database_ld(c) === nothing                    # no engine at all
        info = gd.thread.infos[1]
        y = Base.deepcopy_internal(info, IdDict())
        @test info.open_count == 2 && y.open_count == 1 && y.thread_data === nothing
        cld = LK.PL_local_data{_MLT}(c)
        @test LK.GLOBAL_LD() === cld && LK.GET_LD(gd) === nothing
        @test info.open_count == 2 && info.thread_data === ld
        # the task's slot names the engine of another database: for `gd` it is still the main thread
        @test LK._database_ld(gd) === ld && LK._database_ld(c) === cld
    end
end

@testset "R8 several engines made by hand: one is the main engine" begin
    _ml_clean() do
        # the record holds none: the one made last, as after PL_cleanup and PL_initialise
        gd, a = _ml_new()
        info = gd.thread.infos[1]
        @test LK.PL_thread_attach_engine(a) == 1 && info.open_count == 2
        b = LK.PL_local_data{_MLT}(gd)
        @test LK.GLOBAL_LD() === b && info.open_count == 1 && info.has_tid
        # the engine that is named first is entered, and gets the slot
        LK._set_main_engine!(gd, a)
        @test info.thread_data === a && LK.GLOBAL_LD() === a
        LK._set_main_engine!(gd, b)
        @test info.thread_data === a && LK.GLOBAL_LD() === a
        # threads_ready: a further one changes nothing
        @test LK.PL_thread_attach_engine(a) == 1 && info.open_count == 2
        c = LK.PL_local_data{_MLT}(gd)
        @test c.thread_info === info && LK.GLOBAL_LD() === a && info.open_count == 2
        @test LK.PL_thread_destroy_engine() && info.open_count == 1
        # nor in a task that left the engine
        @test LK.PL_set_engine(nothing) == (LK.PL_ENGINE_SET, a)
        LK.PL_local_data{_MLT}(gd)
        @test LK.GLOBAL_LD() === nothing && !info.has_tid
        # the end of an engine that the record does not hold leaves the main one
        LK.TLD_set_LD(c)
        @test LK.PL_thread_destroy_engine() && LK.GLOBAL_LD() === nothing
        @test info.thread_data === a && info.status == LK.PL_THREAD_RUNNING
        @test (@atomic a.magic) == LK.LD_MAGIC && (@atomic c.magic) == LK.LD_MAGIC
    end
    _ml_clean() do
        # PL_create_engine puts the main engine back that it entered in the record
        gd, a = _ml_new()
        LK.PL_local_data{_MLT}(gd)
        e = LK.PL_create_engine(a)
        @test e !== nothing && LK.GLOBAL_LD() === a
        @test gd.thread.infos[1].thread_data === a && gd.thread.infos[1].has_tid
        @test LK.PL_destroy_engine(e)
    end
end

@testset "R9 a stream call is of the calling task's engine (src/os/pl-stream.jl S__engine)" begin
    _ml_clean() do
        gd, ld = _ml_new()
        s = LK.IOSTREAM()
        @test LK.S__engine(nothing) === ld && LK.S__engine(s) === ld    # registered by no engine
        s.ld = ld
        @test LK.S__engine(s) === ld
        @test _ml_task(() -> LK.S__engine(s)) === nothing
        gd2, ld2 = _ml_new()
        @test LK.GLOBAL_LD() === ld2 && LK.S__engine(nothing) === ld2
        @test LK.S__engine(s) === ld                            # the engine of the stream's database: the one that registered it
        other = LK.PL_local_data{_MLT}(gd)
        LK._set_main_engine!(gd, other)
        LK.TLD_set_LD(ld2)
        @test LK.S__engine(s) === other                         # and its main engine once the record holds one
    end
end
