# ORIGINAL: LK-ONLY — the thread table of THR-T2 (the main thread's record, id allocation, aliases, lookup). Expected values are written by hand from swipl-devel 18168e62's pl-thread.c (each testset names its lines), with these answers taken from swipl 10.1.20 where it can be queried: `thread_self(X)` gives `main`; `thread_property(main, id(1))`, `alias(main)`, `status(running)`, `detached(false)`, `debug(true)`, `engine(false)`; `thread_property(1, alias(main))`; `thread_property(nosuch, id(_))` raises `existence_error(thread, nosuch)`; `thread_property(1.5, id(_))` raises `type_error(thread, 1.5)`; `thread_create(true, _, [alias(main)])` raises `permission_error(create, thread, main)`. The slot, id-counter and free-list facts (`GD->thread.highest_id`, `highest_allocated`, `peak_id`, `PL_thread_info.status`) are fields no Prolog goal reads, so those rows are hand-written.
# allow-new-artifact: THR-T2, the test of the thread table (design evidence/THREADS-SCOPE/core_design.md row R1)
# test/core_lang/test_thr_t2_class_a_swipl.jl — what THR-T2 added, checked on the code (pin 18168e62):
#   * THE MAIN RECORD (pl-thread.c:990-1050, pl-init.c:1606): a database has thread 1 with status RUNNING, open_count 1, debug and has_tid true,
#     alias `main`, and `highest_id` 1; a new local data names it (`PL_thread_self` is 1); `initPrologThreads!` a second time changes nothing;
#   * `alloc_thread` (pl-thread.c:1693-1730): ids count up from 2, status RESERVED, a local data of its own that names the record,
#     `highest_id`, `peak_id` and the thread counter follow; a freed id is handed out again, the one freed last first;
#   * `free_thread_info` (pl-thread.c:2793-2850): status UNUSED, the slot is `nothing` and in the free list, the alias leaves the table, `highest_id` falls to the
#     highest id in use only when the highest id is freed;
#   * `aliasThread!` (pl-thread.c:1398-1427): the alias is entered; a taken name (including `main`) raises `permission_error(create, thread, Name)`;
#   * `get_thread` (pl-thread.c:2580-2628): an integer or an alias names a running thread; no thread, a thread not yet running, a freed one:
#     `existence_error(thread, T)`; a non-thread term: `type_error(thread, T)`; with `warn` false nothing is raised;
#   * `PL_unify_thread_id`, `PL_get_thread_alias`, `unify_thread_id`, `pl_thread_self` (pl-thread.c:1440-1465, 1758-1770, 2662-2672, 2759);
#   * a database made from the template has a thread table of its own.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-global.jl, src/pl-setup.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thr_t1_class_a_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
_key(name::Symbol) = LK.sym_key(_sym(name))

# a term reference holding the atom `name`, the integer `n`, the float `f`
function _ref_atom(ld, name::Symbol)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _sym(name))
    return t
end
function _ref_int(ld, n::Int)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, n)
    return t
end
function _ref_float(ld, f::Float64)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_float(ld, t, f)
    return t
end

# the atom a term reference holds as a name (`nothing`: not an atom)
function _atom_name(ld, t::Int)::Union{Nothing, String}
    a = LK.PL_get_atom(ld, t)
    return a === nothing ? nothing : LK.sym_text(a)
end

# the pending exception's formal as texts (`nothing`: none pending); the exception is cleared
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    for i in 1:LK.nchildren(f)
        c = LK.child(f, i)
        push!(out, LK.kind(c) === LK.SYM ? LK.sym_text(c) : "<other>")
    end
    LK.PL_clear_exception(ld)
    return out
end

@testset "THR-T2 r01: the main thread's record (pl-thread.c:1028-1040, pl-init.c:1606)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    info = ts.infos[1]
    @test info isa LK.PL_thread_info{_P}
    @test info.pl_tid == 1 && info.open_count == 1
    @test info.status == LK.PL_THREAD_RUNNING                       # thread_property(main, status(running))
    @test info.debug && info.has_tid                                # thread_property(main, debug(true))
    @test !info.detached && !info.is_engine                         # detached(false), engine(false)
    @test info.thread_data === nothing && info.class === nothing && info.stack_limit == 0
    # its handle is made with the alias (aliasThread, pl-thread.c:1456-1459), whose registration the alias keeps
    h1 = LK.symbol_thread_handle(gd, info.symbol)
    @test h1.info === info && h1.engine_id == 1 && LK.sym_key(h1.alias) == _key(:main)
    @test LK.ATOM_REF_COUNT((@atomic :acquire LK.atomValue(gd.atoms, info.symbol).references)) ==
        1
    @test length(ts.infos) == 1
    @test ts.highest_id == 1 && ts.highest_allocated == 1 && ts.peak_id == 0
    @test ts.thread_table == Dict{UInt64, UInt64}(_key(:main) => info.symbol)    # name --> reference symbol
    @test gd.statistics_threads_created == 1
    @test ld.thread_info === info                                   # LD->thread.info
    @test LK.PL_thread_self(ld) == 1
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T2 r02: the status table and initPrologThreads! twice (pl-thread.h:85-98, pl-thread.c:1002)" begin
    @test (
        LK.PL_THREAD_UNUSED, LK.PL_THREAD_RESERVED, LK.PL_THREAD_JOINED,
        LK.PL_THREAD_RUNNING,
        LK.PL_THREAD_EXITED, LK.PL_THREAD_SUCCEEDED, LK.PL_THREAD_FAILED,
        LK.PL_THREAD_EXCEPTION, LK.PL_THREAD_NOMEM, LK.PL_THREAD_CREATED
    ) == (0, 1, 2, 3, 4, 5, 6, 7, 8, 9)
    # THREAD_STATUS_INVALID: below RUNNING
    @test all(LK.THREAD_STATUS_INVALID, 0:2)
    @test !any(LK.THREAD_STATUS_INVALID, 3:9)
    gd, ld = _gd_ld()
    info = gd.thread.infos[1]
    LK.alloc_thread(gd)                                             # a second thread, so a second init would show
    LK.initPrologThreads!(gd)
    @test gd.thread.infos[1] === info
    @test length(gd.thread.infos) == 2 && gd.thread.highest_allocated == 2
    @test gd.thread.thread_table ==
        Dict{UInt64, UInt64}(_key(:main) => gd.thread.infos[1].symbol)
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T2 r03: alloc_thread (pl-thread.c:1693-1730)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    i2 = LK.alloc_thread(gd)
    @test i2 isa LK.PL_thread_info{_P} && i2.pl_tid == 2
    @test i2.status == LK.PL_THREAD_RESERVED && i2.debug && !i2.has_tid && !i2.detached
    @test LK.info_alias(gd, i2) === nothing && i2.class === nothing && i2.open_count == 0
    @test i2.thread_data isa LK.PL_local_data{_P} && i2.thread_data !== ld
    @test i2.thread_data.thread_info === i2                         # ld->thread.info = info
    @test i2.thread_data.GD === gd
    @test ts.infos[2] === i2 && length(ts.infos) == 2
    @test ts.highest_allocated == 2 && ts.highest_id == 2 && ts.peak_id == 2
    @test gd.statistics_threads_created == 2
    @test LK.PL_thread_self(i2.thread_data) == 2
    @test LK.PL_thread_self(ld) == 1                                # the first engine is still thread 1
    i3 = LK.alloc_thread(gd)
    @test i3.pl_tid == 3 && ts.infos[3] === i3 && ts.highest_id == 3 && ts.peak_id == 3
    @test gd.statistics_threads_created == 3
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T2 r04: free_thread_info: slots, highest_id, the free list (pl-thread.c:2793-2850)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    infos = [LK.alloc_thread(gd) for _ in 1:3]                      # ids 2, 3, 4
    @test [i.pl_tid for i in infos] == [2, 3, 4] && ts.highest_id == 4
    LK.free_thread_info(gd, infos[3])                               # the highest id: highest_id falls to 3
    @test infos[3].status == LK.PL_THREAD_UNUSED && infos[3].thread_data === nothing
    @test ts.infos[4] === nothing && ts.highest_id == 3
    LK.free_thread_info(gd, infos[1])                               # not the highest: highest_id stays
    @test ts.infos[2] === nothing && ts.highest_id == 3
    LK.free_thread_info(gd, infos[2])                               # the highest one again: falls past the freed slot 2 to 1
    @test ts.infos[3] === nothing && ts.highest_id == 1
    @test ts.infos[1] !== nothing                                   # thread 1 is never freed here
    @test ts.free == [4, 2, 3]
    # the slot freed last is handed out first (GD->thread.free). swipl 10.1.20: of the threads 2, 3 and 4 the first two are joined in this
    # order; the next two threads get the ids 3 and 2
    a = LK.alloc_thread(gd)
    @test a.pl_tid == 3 && a !== infos[2] && infos[2].status == LK.PL_THREAD_UNUSED
    @test a.status == LK.PL_THREAD_RESERVED && a.debug && ts.infos[3] === a
    @test ts.highest_id == 3 && ts.highest_allocated == 4 && ts.peak_id == 4
    b = LK.alloc_thread(gd)
    @test b.pl_tid == 2 && ts.infos[2] === b && ts.highest_id == 3      # below the highest id: it stays
    c = LK.alloc_thread(gd)
    @test c.pl_tid == 4 && ts.highest_id == 4 && isempty(ts.free)
    @test ts.highest_allocated == 4 && length(ts.infos) == 4
    d = LK.alloc_thread(gd)                                         # no free slot: the next id
    @test d.pl_tid == 5 && ts.highest_allocated == 5 && ts.highest_id == 5 &&
        ts.peak_id == 5
    @test length(ts.infos) == 5 && ts.thread_max == 8
    @test gd.statistics_threads_created == 8                        # the counter counts every start
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T2 r05: aliasThread!, unalias, a taken name (pl-thread.c:1398-1427, 2830-2840)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    @test LK.aliasThread!(ld, 2, _sym(:thread), _sym(:worker))
    h2 = LK.symbol_thread_handle(gd, ts.thread_table[_key(:worker)])
    @test LK.sym_key(LK.info_alias(gd, i2)) == _key(:worker) && h2.info === i2 &&
        h2.engine_id == 2
    @test LK.PL_exception(ld, 0) == 0
    # the name is taken, by a thread (and by the main thread's `main`): permission_error(create, thread, Name)
    @test !LK.aliasThread!(ld, 3, _sym(:thread), _sym(:worker))
    @test _formal(ld) == ["permission_error", "create", "thread", "worker"]
    @test LK.info_alias(gd, i3) === nothing && length(ts.thread_table) == 2
    @test !LK.aliasThread!(ld, 3, _sym(:thread), _sym(:main))
    @test _formal(ld) == ["permission_error", "create", "thread", "main"]
    @test lk_lock_free(gd, LK.L_THREAD)                            # released on the error path
    # unalias: the alias leaves the table; a handle with no alias changes nothing
    LK.unalias_thread!(gd, LK.create_thread_handle(gd, i3))
    @test length(ts.thread_table) == 2
    LK.unalias_thread!(gd, h2)
    @test h2.alias === nothing && LK.info_alias(gd, i2) === nothing &&
        !haskey(ts.thread_table, _key(:worker))
    # free_thread_info unaliases a thread that is no engine
    @test LK.aliasThread!(ld, 3, _sym(:thread), _sym(:worker))      # the name is free again
    LK.free_thread_info(gd, i3)
    @test !haskey(ts.thread_table, _key(:worker)) && i3.class === nothing
end

@testset "THR-T2 r06: get_thread (pl-thread.c:2580-2628)" begin
    gd, ld = _gd_ld()
    i2 = LK.alloc_thread(gd)
    @test LK.aliasThread!(ld, 2, _sym(:thread), _sym(:worker))
    # thread 1, by integer and by alias (thread_property(1, alias(main)), thread_property(main, id(1)))
    @test LK.get_thread(ld, _ref_int(ld, 1), true) === gd.thread.infos[1]
    @test LK.get_thread(ld, _ref_atom(ld, :main), true) === gd.thread.infos[1]
    # RESERVED: below RUNNING, so no thread yet (THREAD_STATUS_INVALID)
    @test LK.get_thread(ld, _ref_int(ld, 2), false) === nothing
    @test LK.PL_exception(ld, 0) == 0                               # warn false: nothing raised
    @test LK.get_thread(ld, _ref_atom(ld, :worker), true) === nothing
    @test _formal(ld) == ["existence_error", "thread", "worker"]   # the alias names a thread that is not running yet
    i2.status = LK.PL_THREAD_RUNNING
    @test LK.get_thread(ld, _ref_int(ld, 2), true) === i2
    @test LK.get_thread(ld, _ref_atom(ld, :worker), true) === i2
    # no such thread: existence_error(thread, T)
    @test LK.get_thread(ld, _ref_atom(ld, :nosuch), true) === nothing
    @test _formal(ld) == ["existence_error", "thread", "nosuch"]
    for n in (0, -1, 3, 99)                                         # below 1, above highest_id
        @test LK.get_thread(ld, _ref_int(ld, n), true) === nothing
        f = _formal(ld)
        @test f !== nothing && f[1] == "existence_error" && f[2] == "thread"
    end
    @test LK.get_thread(ld, _ref_int(ld, 3), false) === nothing &&
        LK.PL_exception(ld, 0) == 0
    # not a thread name: type_error(thread, T)  (thread_property(1.5, id(_)))
    @test LK.get_thread(ld, _ref_float(ld, 1.5), true) === nothing
    @test _formal(ld) == ["type_error", "thread", "<other>"]
    @test LK.get_thread(ld, _ref_float(ld, 1.5), false) === nothing &&
        LK.PL_exception(ld, 0) == 0
    # a freed thread is no thread, by integer or by alias
    LK.free_thread_info(gd, i2)
    @test LK.get_thread(ld, _ref_int(ld, 2), false) === nothing
    @test LK.get_thread(ld, _ref_atom(ld, :worker), false) === nothing
    @test LK.get_thread(ld, _ref_int(ld, 1), false) === gd.thread.infos[1]
end

@testset "THR-T2 r07: unify_thread_id, pl_thread_self, PL_unify_thread_id, PL_get_thread_alias (pl-thread.c:1440-1465, 1758-1770, 2662-2672, 2759)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # thread_self(X) gives main
    t = LK.PL_new_term_ref(ld)
    @test LK.pl_thread_self(ld, t) == LK.FTRUE && _atom_name(ld, t) == "main"
    # the same call on another thread's local data names that thread: no alias -> the blob of its handle. swipl 10.1.20: `thread_create(G, T, [])`
    # gives `<thread>(2,0x...)`, `blob(T, thread)` is true, and `thread_self/1` in the thread gives the same blob
    i2 = LK.alloc_thread(gd)
    i2.status = LK.PL_THREAD_RUNNING                                # of a RESERVED thread only its creator makes the handle (11.1.0)
    ld2 = i2.thread_data                                            # its own term references: a reference names a cell of ITS engine's stacks
    t2 = LK.PL_new_term_ref(ld2)
    @test LK.unify_thread_id(ld2, t2) && LK.PL_get_integer(ld2, t2) === nothing
    b2 = LK.PL_get_atom(ld2, t2)
    @test b2 !== nothing && LK.symbol_thread_handle(gd, b2).info === i2
    tb = LK.PL_new_term_ref(ld)
    @test LK.unify_thread_id(ld, tb, i2) && LK.unify_thread_id(ld2, t2)     # the same blob each time
    i2.status = LK.PL_THREAD_RESERVED
    @test LK.get_thread(ld, tb, false) === nothing                  # RESERVED: not yet a thread
    i2.status = LK.PL_THREAD_RUNNING
    @test LK.get_thread(ld, tb, true) === i2                        # a thread is named by its blob
    i2.status = LK.PL_THREAD_RESERVED
    @test LK.aliasThread!(ld, 2, _sym(:thread), _sym(:worker))
    t3 = LK.PL_new_term_ref(ld2)
    @test LK.unify_thread_id(ld2, t3) && _atom_name(ld2, t3) == "worker"
    # unify_thread_id with the record
    t4 = LK.PL_new_term_ref(ld)
    @test LK.unify_thread_id(ld, t4, ts.infos[1]) && _atom_name(ld, t4) == "main"
    @test !LK.unify_thread_id(ld, t4, i2)                           # `main` is bound: a different thread does not unify
    # PL_unify_thread_id: 1 for the unification; -1 for no thread (below 1, above highest_id, RESERVED, freed)
    t5 = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_thread_id(ld, t5, 1) == 1 && _atom_name(ld, t5) == "main"
    @test LK.PL_unify_thread_id(ld, t5, 2) == -1                    # RESERVED: no thread yet, nothing unified
    i2.status = LK.PL_THREAD_RUNNING
    t6 = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_thread_id(ld, t6, 2) == 1 && _atom_name(ld, t6) == "worker"
    @test LK.PL_unify_thread_id(ld, LK.PL_new_term_ref(ld), 0) == -1
    @test LK.PL_unify_thread_id(ld, LK.PL_new_term_ref(ld), 3) == -1
    i3 = LK.alloc_thread(gd)                                        # RESERVED
    @test LK.PL_unify_thread_id(ld, LK.PL_new_term_ref(ld), 3) == -1
    LK.free_thread_info(gd, i3)
    @test LK.PL_unify_thread_id(ld, LK.PL_new_term_ref(ld), 3) == -1
    # the main thread's id as the integer 1 is not the unification of `main`: a bound integer does not unify with the alias
    t7 = _ref_int(ld, 1)
    @test LK.PL_unify_thread_id(ld, t7, 1) == 0
    # PL_get_thread_alias: 0 is the calling thread
    @test LK.sym_key(LK.PL_get_thread_alias(ld, 0)) == _key(:main)
    @test LK.sym_key(LK.PL_get_thread_alias(ld, 1)) == _key(:main)
    @test LK.sym_key(LK.PL_get_thread_alias(ld, 2)) == _key(:worker)
    @test LK.PL_get_thread_alias(i2.thread_data, 0) !== nothing &&
        LK.sym_key(LK.PL_get_thread_alias(i2.thread_data, 0)) == _key(:worker)
    @test LK.PL_get_thread_alias(ld, -1) === nothing &&
        LK.PL_get_thread_alias(ld, 9) === nothing
    LK.free_thread_info(gd, i2)
    @test LK.PL_get_thread_alias(ld, 2) === nothing
end

@testset "THR-T2 r08: a database has its own thread table (copy of the template)" begin
    gd1, ld1 = _gd_ld()
    gd2, ld2 = _gd_ld()
    @test gd1.thread !== gd2.thread && gd1.thread.infos[1] !== gd2.thread.infos[1]
    @test ld1.thread_info === gd1.thread.infos[1] && ld2.thread_info === gd2.thread.infos[1]
    i = LK.alloc_thread(gd1)
    @test LK.aliasThread!(ld1, 2, _sym(:thread), _sym(:worker))
    @test length(gd2.thread.infos) == 1 && gd2.thread.highest_id == 1
    @test !haskey(gd2.thread.thread_table, _key(:worker))
    @test gd2.statistics_threads_created == 1
    @test LK.PL_thread_self(ld2) == 1 && i.pl_tid == 2
end
