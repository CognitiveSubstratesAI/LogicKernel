# ORIGINAL: LK-ONLY — the thread blob gives up its handle when its atom goes (S13THRBLOB): pl-thread.c `release_thread_handle` through the
# slot of `thread_blob`, `free_thread_info` (`th->info = NULL`), `gc_thread`, `thread_gc_loop` and `discard_thread`, and the handle that is
# `thread_create/3` makes. Not visible from Prolog: the expected values are read from
# pl-thread.c at the pin 18168e629eab; swipl frees an engine's handle in a thread of its own, at no fixed time.
# UNVERIFIED on the kernel: written without a Julia run.
# test/core_lang/test_s13thrblob_wb.jl
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-fli.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

function _with(f)
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    try
        return f(gd, ld)
    finally
        LK.TLD_set_LD(nothing)
    end
end

const _CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)

# call the predicate `f` on the terms `args`; `(succeeded, first argument's reference)`
function _call(ld, f, args...)
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    pvm = LK.PutVarMap()
    for (i, a) in enumerate(args)
        LK.putSlotValue!(ld, t0 + i, a, pvm)
    end
    return f(ld, t0, n, _CTX) == LK.FTRUE, t0
end

_rec(ld, w::UInt64) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
_refs(ld, w::UInt64) = Int(LK.ATOM_REF_COUNT(@atomic _rec(ld, w).references))

"Whether the atom of the word `w` is still a valid thread blob."
function _alive(ld, w::UInt64)::Bool
    a = _rec(ld, w)
    return LK.ATOM_IS_VALID(@atomic a.references) && a.type === LK.thread_blob
end

"One collection, which ran."
function _collect!(gd, ld)
    @atomic ld.atoms_unregistering = 0
    # the scan goes AGC_LOCAL_MARGIN words above lTop (pl-gc.c markAtomsOnLocalStack): what a goal before left there would keep its atom
    fill!(view(ld.slots, (ld.lTop + 1):length(ld.slots)), LK.word(0))
    n = gd.atoms.gc
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test gd.atoms.gc == n + 1
    return nothing
end

"The record of a thread that has ended: no local data, not alive."
function _dead_info!(gd)
    info = LK.alloc_thread(gd)
    info.thread_data = nothing
    info.status = LK.PL_THREAD_SUCCEEDED
    return info
end

"Wait until the task that frees the handles of ended threads has none left."
_handles_done(gd) =
    timedwait(() -> !gd.thread.thread_gc_running, 30.0; pollint=0.01) === :ok

_slot(gd, h) = gd.thread.handles[h.serial]

"`\$engine_create(E, X-true, Options)`: the engine's handle and its symbol; no term names it when this returns."
function _engine!(f, gd, ld, opts...)
    fid = LK.PL_open_foreign_frame(ld)
    goal = _rf("-", _rv(1), _rs("true"))
    ok, t = _call(ld, LK.pl_engine_create3_va, _rv(99), goal, _rlist(opts...))
    @test ok
    th = LK.get_interactor(gd, ld, t, false)
    w = th.info.symbol
    f(th, w)
    LK.PL_discard_foreign_frame(ld, fid)
    return th, w
end

@testset "a thread's handle goes with its blob, once the record is freed (pl-thread.c:1583, :2785)" begin
    _with() do gd, ld
        @test LK.thread_blob.release === LK.release_thread_handle
        i1, i2 = _dead_info!(gd), _dead_info!(gd)
        h1 = LK.create_thread_handle(gd, i1)
        h2 = LK.create_thread_handle(gd, i2)            # keeps the reference of its `lookupBlob`
        w1, w2 = i1.symbol, i2.symbol
        @test LK.aliasThread!(ld, i1.pl_tid, _rs("thread"), _rs("zz_tb1"))
        LK.PL_unregister_atom(gd.atoms, w1, ld)         # as thread_create/3: the creator's
        @test _refs(ld, w1) == 1 && _refs(ld, w2) == 1
        _collect!(gd, ld)
        @test _alive(ld, w1) && _slot(gd, h1) === h1 && h1.info === i1

        LK.free_thread_info(gd, i1)
        @test h1.info === nothing && _refs(ld, w1) == 0
        @test _alive(ld, w1) && _slot(gd, h1) === h1    # the handle outlives the record
        _collect!(gd, ld)
        @test !_alive(ld, w1) && _slot(gd, h1) === nothing
        @test _alive(ld, w2) && _slot(gd, h2) === h2 && h2.info === i2
    end
end

@testset "free_thread_info of a record whose symbol is a freed atom (pl-thread.c:2806-2813)" begin
    for check in (false, true)
        _with() do gd, ld
            gd.atoms.check_freed = check
            i1, i2 = _dead_info!(gd), _dead_info!(gd)
            h = LK.create_thread_handle(gd, i1)
            w = i1.symbol
            LK.PL_unregister_atom(gd.atoms, w, ld)
            LK.free_thread_info(gd, i1)                 # the handle lets the record go
            _collect!(gd, ld)
            @test !_alive(ld, w) && _slot(gd, h) === nothing
            i2.symbol = w                               # a record left with the word of the freed atom
            id = i2.pl_tid
            LK.free_thread_info(gd, i2)
            @test i2.status == LK.PL_THREAD_UNUSED && gd.thread.infos[id] === nothing
        end
    end
end

# pl-thread.c:2661 (af9e2e7e) symbol_thread_handle: `a && PL_blob_data(a, &len, &type) && type == &thread_blob`. The type is asked before
# the payload is read: an atom of another blob type that holds the 8 bytes of a handle's number names no thread.
const _TB_OTHER = LK.PL_blob_t(UInt32(0), "lk_tb_other")

@testset "symbol_thread_handle of an atom of another blob type with a handle's bytes is NULL (pl-thread.c:2661)" begin
    _with() do gd, ld
        i1 = _dead_info!(gd)
        h = LK.create_thread_handle(gd, i1)
        @test LK.symbol_thread_handle(gd, i1.symbol) === h
        bytes = LK._thread_handle_bytes(h.serial)
        w, _ = LK.lookupBlob(gd.atoms, bytes, length(bytes), _TB_OTHER)
        @test w != i1.symbol && length(_rec(ld, w).name) == 8
        @test LK.symbol_thread_handle(gd, w) === nothing
    end
end

# pl-thread.c:2998 (af9e2e7e) free_thread_info: `registered = !ATOM_IS_DESTROYED(atomValue(symbol)->references);`. White box: the
# destroy bit is set on the handle's atom (atom-GC is destroying it), so the detached thread gives no reference back.
@testset "free_thread_info unregisters no atom that is being destroyed (pl-thread.c:2998)" begin
    _with() do gd, ld
        i1 = _dead_info!(gd)
        h = LK.create_thread_handle(gd, i1)
        w = i1.symbol
        i1.detached = true
        rec = _rec(ld, w)
        refs = @atomic rec.references
        @atomic rec.references = refs | LK.ATOM_DESTROY_REFERENCE
        LK.free_thread_info(gd, i1)
        @test h.info === nothing && i1.status == LK.PL_THREAD_UNUSED
        @test _refs(ld, w) == 1                         # the reference of `lookupBlob` stays
        @atomic rec.references = refs                   # give the table its atom back
    end
end

@testset "thread_create/3 makes the handle and gives its first reference back (pl-thread.c:2474, :2487)" begin
    _with() do gd, ld
        ok, t0 = _call(ld, LK.pl_thread_create3_va, _rs("true"), _rv(1), _rnil())
        @test ok
        info = gd.thread.infos[gd.thread.highest_id]
        w = info.symbol
        @test w != 0 && _refs(ld, w) == 0               # only the term names it
        b = LK.PL_get_atom(ld, t0 + 1)
        h = LK.symbol_thread_handle(gd, b)
        @test h.info === info && LK.create_thread_handle(gd, info) === h
        @test _refs(ld, w) == 1                         # the caller's (current_thread_handle, pl-thread.c:2759): given back
        LK.PL_unregister_atom(gd.atoms, w)
        wait(info.task)
        _collect!(gd, ld)
        @test _alive(ld, w) && _slot(gd, h) === h

        @test LK.pl_thread_detach1_va(ld, t0 + 1, 1, _CTX) == LK.FTRUE
        # exited without being detached: its record goes now (pl-thread.c:3197, :3211 at af9e2e7e), no reference is taken
        @test !info.detached && info.status == LK.PL_THREAD_UNUSED
        @test h.info === nothing && _refs(ld, w) == 0
        # the thread is gone: its blob names none
        @test LK.get_thread(ld, t0 + 1, false) === nothing
        @test LK.get_message_queue_unlocked(ld, t0 + 1) === nothing &&
            LK.PL_exception(ld, 0) != 0
        LK.PL_clear_exception(ld)
    end
end

@testset "a detached thread keeps the first reference of its handle until it ends (pl-thread.c:2487, :2816)" begin
    _with() do gd, ld
        ok, t0 = _call(ld, LK.pl_thread_create3_va,
            _rf("thread_get_message", _rs("go")), _rv(1),
            _rlist(_rf("detached", _rs("true"))))
        @test ok
        info = gd.thread.infos[gd.thread.highest_id]
        w = info.symbol
        @test w != 0 && _refs(ld, w) == 1
        # a message goes to the thread its blob names
        @test LK.get_message_queue_unlocked(ld, t0 + 1) === info.thread_data.thread_messages
        ok, _ = _call(
            ld, LK.pl_thread_send_message2_va, LK.PL_get_atom(ld, t0 + 1), _rs("go")
        )
        @test ok
        wait(info.task)
        @test info.status == LK.PL_THREAD_UNUSED && _refs(ld, w) == 0
    end
end

@testset "a running thread that is detached has a reference of its handle until it ends (thread_detach/1; free_thread_info)" begin
    _with() do gd, ld
        ok, t0 = _call(ld, LK.pl_thread_create3_va,
            _rf("thread_get_message", _rs("go")), _rv(1), _rnil())
        @test ok
        info = gd.thread.infos[gd.thread.highest_id]
        w = info.symbol
        @test w != 0 && _refs(ld, w) == 0
        @test LK.pl_thread_detach1_va(ld, t0 + 1, 1, _CTX) == LK.FTRUE
        @test info.detached && _refs(ld, w) == 1        # registerAtomIfLive(info->symbol)
        ok, _ = _call(
            ld, LK.pl_thread_send_message2_va, LK.PL_get_atom(ld, t0 + 1), _rs("go")
        )
        @test ok
        wait(info.task)
        @test info.status == LK.PL_THREAD_UNUSED && _refs(ld, w) == 0
    end
end

@testset "an engine no term names is destroyed with its blob (pl-thread.c:1583, :1560, discard_thread)" begin
    _with() do gd, ld
        n = @atomic gd.thread.engines_finished
        th, w = _engine!(gd, ld) do th, w
            @test _refs(ld, w) == 0                     # only the term names it
            _collect!(gd, ld)
            @test _alive(ld, w) && _slot(gd, th) === th
            @test th.info !== nothing && th.interactor_query != 0
        end
        @test _alive(ld, w) && th.info !== nothing
        _collect!(gd, ld)
        @test !_alive(ld, w)
        @test _handles_done(gd)
        @test th.info === nothing && th.interactor_query == 0
        @test (@atomic gd.thread.engines_finished) == n + 1
        @test _slot(gd, th) === nothing
    end
end

@testset "an engine with an alias stays while no term names it (pl-thread.c:1421)" begin
    _with() do gd, ld
        n = @atomic gd.thread.engines_finished
        th, w = _engine!((_, _) -> nothing, gd, ld, _rf("alias", _rs("zz_tb3")))
        @test _refs(ld, w) == 1                         # the alias's
        _collect!(gd, ld)
        @test _alive(ld, w) && _slot(gd, th) === th
        @test th.info !== nothing && th.interactor_query != 0 &&
            (@atomic gd.thread.engines_finished) == n

        ok, _ = _call(ld, LK.pl_engine_destroy1_va, _rs("zz_tb3"))
        @test ok
        @test th.info === nothing && _refs(ld, w) == 0
        @test (@atomic gd.thread.engines_finished) == n + 1
        _collect!(gd, ld)
        @test !_alive(ld, w) && _slot(gd, th) === nothing
        @test (@atomic gd.thread.engines_finished) == n + 1       # not destroyed twice
    end
end
