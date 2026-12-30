# ORIGINAL: LK-ONLY — the thread handle blob group of THR-A23 (pl-thread.c at swipl-devel 18168e62: create_thread_handle, symbol_thread_handle, write_thread_handle, gc_thread, release_thread_handle, save_thread, load_thread, discard_thread, thread_gc_loop, start_thread_gc_thread). swipl cannot answer any of these rows: no Prolog goal reads a thread blob's payload, the chain of handles awaiting the collector or the return of `gc_thread`; every expected value is written by hand from the C code (pl-thread.c:1470-1600 at the pin; each testset names its functions, a C line stands in a comment at the value it gives). NOTHING WAS RUN when this file was written: the expected values are read, not measured.
# allow-new-artifact: THR-A23, the test of the thread handle blob group (pl-thread.c)
# test/core_lang/test_thra23_swipl.jl — what THR-A23 added, checked on the code (pin 18168e62):
#   * `create_thread_handle`, `symbol_thread_handle`, `thread_blob`, the handle's members and the flags TH_IS_INTERACTOR/NOMORE/DONE;
#   * `write_thread_handle`, `save_thread`, `load_thread` (the three text forms);
#   * `gc_thread`, `release_thread_handle` (the chain `gd.thread.gced_threads`, `info.symbol` cleared, a handle freed at once);
#   * `discard_thread` (detach, join, wait for the thread's data, free the record, the interactor argument);
#   * `thread_gc_loop`, `start_thread_gc_thread` (the loop task and its `thread_gc_running` flag).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
# A row never waits for a lock another task holds. The tasks a row starts only sleep a few milliseconds and end, or clear a field.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — these functions ride the term layer through the blob atoms and `PL_warningX`; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thr_a22_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)

# a thread record that has finished: its local data is gone and its status is SUCCEEDED (not alive)
function _dead_info!(gd)
    info = LK.alloc_thread(gd)
    info.thread_data = nothing
    info.status = LK.PL_THREAD_SUCCEEDED
    return info
end

# the text a stream made by `Sopen_string(buf, n, "w")` holds
_written(s::LK.IOSTREAM, buf::Vector{UInt8}) = String(buf[1:(s.bufp - 1)])

# the handle text `write_thread_handle` gives
function _text(gd, h)
    io = IOBuffer()
    @test LK.write_thread_handle(gd, io, h.symbol, 0)
    return String(take!(io))
end

@testset "THR-A23 r01 the constants, thread_blob, thread_handle (pl-thread.h:161-177, pl-thread.c:1650-1659)" begin
    @test LK.TH_IS_INTERACTOR == UInt32(1)
    @test LK.TH_INTERACTOR_NOMORE == UInt32(2)
    @test LK.TH_INTERACTOR_DONE == UInt32(4)
    @test LK.TH_IS_INTERACTOR isa UInt32 && LK.TH_INTERACTOR_NOMORE isa UInt32 &&
        LK.TH_INTERACTOR_DONE isa UInt32
    @test LK.thread_blob.name == "thread"                       # PL_BLOB_UNIQUE, "thread"
    @test LK.thread_blob.flags == LK.PL_BLOB_UNIQUE
    # the payload: the handle's number, 8 bytes, little-endian
    @test LK._thread_handle_bytes(1) == UInt8[1, 0, 0, 0, 0, 0, 0, 0]
    @test LK._thread_handle_bytes(258) == UInt8[2, 1, 0, 0, 0, 0, 0, 0]
    @test length(LK._thread_handle_bytes(77)) == 8
end

@testset "THR-A23 r02 create_thread_handle and symbol_thread_handle (pl-thread.c:1470-1530)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test length(ts.handles) == 1 && ts.handles[1].info === ts.infos[1]     # thread 1's (aliasThread(1, thread, main))
    @test ts.gced_threads === nothing && !ts.thread_gc_running
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    @test i2.symbol == UInt64(0)
    h2 = LK.create_thread_handle(gd, i2)
    @test h2 isa LK.thread_handle{_P}
    @test h2.info === i2                                        # ref->info = info
    @test h2.engine_id == i2.pl_tid == 2                        # ref->engine_id = info->pl_tid
    @test h2.flags == UInt32(0) && h2.alias === nothing && h2.next_free === nothing
    @test h2.interactor_query == 0 && h2.interactor_argv == 0
    @test h2.interactor_package === nothing && h2.interactor_thread === nothing
    @test h2.interactor_mutex === nothing                       # a thread: no mutex (`info.is_engine` false)
    @test h2.serial == 2 && length(ts.handles) == 2 && ts.handles[2] === h2
    @test i2.symbol != UInt64(0)                                # info->symbol = ref->symbol
    @test h2.symbol !== nothing && LK.is_blob(h2.symbol)
    @test LK.blob_handle(h2.symbol) == i2.symbol
    # a record has ONE handle: the second call answers the first
    @test LK.create_thread_handle(gd, i2) === h2
    @test length(ts.handles) == 2
    @test LK.symbol_thread_handle(gd, h2.symbol) === h2
    # a second record, a second handle with its own blob
    h3 = LK.create_thread_handle(gd, i3)
    @test h3 !== h2 && h3.serial == 3 && ts.handles[3] === h3 && h3.engine_id == 3
    @test LK.blob_handle(h3.symbol) != LK.blob_handle(h2.symbol)
    @test LK.symbol_thread_handle(gd, h3.symbol) === h3
    @test LK.symbol_thread_handle(gd, h2.symbol) === h2
    # a record of an engine has the handle's mutex
    i4 = LK.alloc_thread(gd)
    i4.is_engine = true
    h4 = LK.create_thread_handle(gd, i4)
    @test h4.interactor_mutex isa ReentrantLock && !islocked(h4.interactor_mutex)
    @test h4.serial == 4
    # a record whose symbol is cleared (`release_thread_handle`) makes a new handle, a new blob
    i3.symbol = UInt64(0)
    h3b = LK.create_thread_handle(gd, i3)
    @test h3b !== h3 && h3b.serial == 5 && i3.symbol != UInt64(0)
    @test LK.blob_handle(h3b.symbol) != LK.blob_handle(h3.symbol)
    # symbol_thread_handle: no thread blob, no handle
    @test LK.symbol_thread_handle(gd, _sym(:foo)) === nothing           # a text atom
    tq = LK.PL_new_term_ref(ld)
    @test LK.unlocked_message_queue_create(ld, tq, 0) !== nothing
    qa = LK.PL_get_atom(ld, tq)
    @test qa !== nothing && LK.is_blob(qa)
    @test LK.symbol_thread_handle(gd, qa) === nothing                   # a blob of another type (type == &thread_blob)
    # a thread blob of a number no handle has: 0, 99, -1
    for n in (0, 99, -1)
        bytes = LK._thread_handle_bytes(n)
        w, _ = LK.lookupBlob(gd.atoms, bytes, length(bytes), LK.thread_blob)
        a = LK._blob_term!(gd.atoms, gd.atom_symbols, _P, w)
        @test LK.symbol_thread_handle(gd, a) === nothing
    end
    # a freed handle reads as NULL, its blob stays
    LK._free_thread_handle!(gd, h2)
    @test ts.handles[2] === nothing
    @test LK.symbol_thread_handle(gd, h2.symbol) === nothing
    @test LK.symbol_thread_handle(gd, h3b.symbol) === h3b
    # freeing again, or freeing a handle that is not in its slot, changes nothing
    LK._free_thread_handle!(gd, h2)
    @test ts.handles[3] === h3
    stray = LK.thread_handle{_P}(
        nothing, nothing, nothing, 0, UInt32(0), 3, 0, 0, nothing, nothing, nothing, nothing
    )
    LK._free_thread_handle!(gd, stray)
    @test ts.handles[3] === h3
end

@testset "THR-A23 r03 write_thread_handle (pl-thread.c:1540-1555)" begin
    gd, ld = _gd_ld()
    i2 = LK.alloc_thread(gd)
    h2 = LK.create_thread_handle(gd, i2)
    @test _text(gd, h2) == "<thread>(2,0x2)"                    # Sfprintf("<%s>(%d,%p)", "thread", engine_id, ref)
    h2.flags |= LK.TH_IS_INTERACTOR
    @test _text(gd, h2) == "<engine>(2,0x2)"
    h2.flags = LK.TH_INTERACTOR_NOMORE | LK.TH_INTERACTOR_DONE      # the other flags do not make an engine
    @test _text(gd, h2) == "<thread>(2,0x2)"
    h2.flags = LK.TH_IS_INTERACTOR | LK.TH_INTERACTOR_DONE
    @test _text(gd, h2) == "<engine>(2,0x2)"
    # the number is written in hex: the twelfth handle is 0xc, of the record of id 12
    hs = [h2]
    for _ in 1:10
        push!(hs, LK.create_thread_handle(gd, LK.alloc_thread(gd)))
    end
    @test hs[end].serial == 12 && hs[end].engine_id == 12
    @test _text(gd, hs[end]) == "<thread>(12,0xc)"
    @test _text(gd, hs[10]) == "<thread>(11,0xb)"
    # nothing else is written, and the answer is true whatever `flags` is
    io = IOBuffer()
    @test LK.write_thread_handle(gd, io, hs[3].symbol, 12345)
    @test String(take!(io)) == "<thread>(4,0x4)"
end

@testset "THR-A23 r04 save_thread and load_thread (pl-thread.c:1560-1580)" begin
    gd, ld = _gd_ld()
    h = LK.create_thread_handle(gd, LK.alloc_thread(gd))
    # `report_error` off: the warning is silent, the answer is false, no exception
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_REPORT_ERROR)
    @test !LK.save_thread(gd, ld, h.symbol, nothing)
    @test LK.PL_exception(ld, 0) == 0
    # `report_error` on, in the boot session: the text goes to user_error
    err = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_REPORT_ERROR)
    gd.bootsession = true
    @test !LK.save_thread(gd, ld, h.symbol, nothing)
    LK.Sflush(LK.Suser_error(ld))
    @test String(take!(err)) == "ERROR: Cannot save reference to <thread>(2,0x2)\n"
    h.flags |= LK.TH_IS_INTERACTOR
    @test !LK.save_thread(gd, ld, h.symbol, nothing)
    LK.Sflush(LK.Suser_error(ld))
    @test String(take!(err)) == "ERROR: Cannot save reference to <engine>(2,0x2)\n"
    @test LK.PL_exception(ld, 0) == 0
    gd.bootsession = false
    # the saved reference reads back as the atom `<saved-thread-handle>`, no blob, no handle
    a = LK.load_thread(ld, nothing)
    x = LK.atomValue(gd.atoms, a)                               # name: `length` bytes, then the text blob's NUL padding
    @test x.name[1:x.length] == codeunits("<saved-thread-handle>")   # PL_new_atom (pl-thread.c load_thread)
    @test a == LK.load_thread(ld, nothing)
    @test LK.atomValue(gd.atoms, a).type === LK.text_atom
end

@testset "THR-A23 r05 gc_thread and release_thread_handle (pl-thread.c:1560-1600)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    ts.thread_gc_running = true                                 # no collector task starts: the chain stays to read
    ia, ib, ic = _dead_info!(gd), _dead_info!(gd), _dead_info!(gd)
    ha, hb, hc = (LK.create_thread_handle(gd, i) for i in (ia, ib, ic))
    @test ia.symbol != UInt64(0)
    # a handle with a record: its symbol is cleared and it goes on the chain, the newest first
    @test LK.release_thread_handle(gd, ha.symbol)
    @test ia.symbol == UInt64(0)                                # info->symbol = 0
    @test ts.gced_threads === ha && ha.next_free === nothing
    @test ts.handles[ha.serial] === ha                          # not freed yet
    @test LK.release_thread_handle(gd, hb.symbol)
    @test ts.gced_threads === hb && hb.next_free === ha && ha.next_free === nothing
    @test ib.symbol == UInt64(0) && ic.symbol != UInt64(0)
    @test ts.thread_gc_running                                  # still the flag we set: a running loop is not started again
    # a handle without a record is freed at once (PL_free), the chain is not touched
    hc.info = nothing
    @test LK.release_thread_handle(gd, hc.symbol)
    @test ts.handles[hc.serial] === nothing
    @test LK.symbol_thread_handle(gd, hc.symbol) === nothing
    @test ts.gced_threads === hb
    # a blob that is no thread, a handle already freed: released as nothing (answer true, nothing changes)
    @test LK.release_thread_handle(gd, _sym(:nothread))
    @test LK.release_thread_handle(gd, hc.symbol)
    @test ts.gced_threads === hb && hb.next_free === ha
    # the system terminating: the handle is freed at once, whatever its record
    gd2, _ = _gd_ld()
    gd2.thread.thread_gc_running = true
    id = _dead_info!(gd2)
    hd = LK.create_thread_handle(gd2, id)
    gd2.halt_cleaning = LK.CLN_PROLOG
    @test LK.release_thread_handle(gd2, hd.symbol)
    @test id.symbol == UInt64(0)
    @test gd2.thread.handles[hd.serial] === nothing
    @test gd2.thread.gced_threads === nothing
    # gc_thread itself: normal mode chains, terminating frees
    gd3, _ = _gd_ld()
    gd3.thread.thread_gc_running = true
    he = LK.create_thread_handle(gd3, _dead_info!(gd3))
    hf = LK.create_thread_handle(gd3, _dead_info!(gd3))
    @test LK.gc_thread(gd3, he) === nothing
    @test LK.gc_thread(gd3, hf) === nothing
    @test gd3.thread.gced_threads === hf && hf.next_free === he && he.next_free === nothing
    gd3.halt_cleaning = LK.CLN_FOREIGN
    hg = LK.create_thread_handle(gd3, _dead_info!(gd3))
    @test LK.gc_thread(gd3, hg) === nothing
    @test gd3.thread.handles[hg.serial] === nothing
    @test gd3.thread.gced_threads === hf
    @test lk_lock_free(gd3, LK.L_THREAD)
end

@testset "THR-A23 r06 gc_thread starts the collector (pl-thread.c:1560-1600, 1610-1640)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    info = _dead_info!(gd)
    h = LK.create_thread_handle(gd, info)
    @test !ts.thread_gc_running
    @test LK.gc_thread(gd, h) === nothing
    @test ts.thread_gc_running                                  # start_thread_gc_thread set it before the task runs
    @test ts.gced_threads === h
    for _ in 1:100                                              # the collector task runs when this task yields
        ts.thread_gc_running || break
        yield()
    end
    @test !ts.thread_gc_running
    @test ts.gced_threads === nothing
    @test ts.handles[h.serial] === nothing                      # PL_free(h)
    @test info.status == LK.PL_THREAD_UNUSED                    # discard_thread freed the record
    @test ts.infos[info.pl_tid] === nothing
end

@testset "THR-A23 r07 discard_thread (pl-thread.c:1380-1465)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # an interactor: `destroy_interactor(h, true, false)`, nothing else
    calls = Any[]
    ia = LK.alloc_thread(gd)
    ia.status = LK.PL_THREAD_RUNNING
    ia.has_tid = true
    ha = LK.create_thread_handle(gd, ia)
    ha.flags |= LK.TH_IS_INTERACTOR
    @test LK.discard_thread(gd, ha, (h, gc, unlock) -> push!(calls, (h, gc, unlock))) ===
        nothing
    @test length(calls) == 1 && calls[1][1] === ha && calls[1][2] === true &&
        calls[1][3] === false
    @test !ia.detached && ts.infos[ia.pl_tid] === ia && ia.status == LK.PL_THREAD_RUNNING
    # the default destroy_interactor raises: the engines work supplies it
    @test_throws ErrorException LK.discard_thread(gd, ha)
    # a handle without a record is left alone
    hn = LK.thread_handle{_P}(
        nothing, nothing, nothing, 0, UInt32(0), 0, 0, 0, nothing, nothing, nothing, nothing
    )
    @test LK.discard_thread(gd, hn) === nothing
    # an alive thread with a thread id: pthread_detach, the record stays
    ib = LK.alloc_thread(gd)
    ib.status = LK.PL_THREAD_RUNNING
    ib.has_tid = true
    hb = LK.create_thread_handle(gd, ib)
    @test !ib.detached
    @test LK.discard_thread(gd, hb) === nothing
    @test ib.detached
    @test ts.infos[ib.pl_tid] === ib && ib.status == LK.PL_THREAD_RUNNING &&
        ib.joining_by == 0
    # a CREATED thread is alive too
    ic = LK.alloc_thread(gd)
    ic.status = LK.PL_THREAD_CREATED
    ic.has_tid = true
    LK.discard_thread(gd, LK.create_thread_handle(gd, ic))
    @test ic.detached && ts.infos[ic.pl_tid] === ic
    # alive, no thread id: nothing to detach
    id = LK.alloc_thread(gd)
    id.status = LK.PL_THREAD_RUNNING
    LK.discard_thread(gd, LK.create_thread_handle(gd, id))
    @test !id.detached && ts.infos[id.pl_tid] === id
    # not alive (SUCCEEDED): not detached, joined (no task), the record is freed
    ie = _dead_info!(gd)
    he = LK.create_thread_handle(gd, ie)
    @test LK.discard_thread(gd, he) === nothing
    @test ie.joining_by == -1                                   # COMPARE_AND_SWAP_INT(&info->joining_by, 0, -1)
    @test !ie.detached
    @test ie.status == LK.PL_THREAD_UNUSED && ts.infos[ie.pl_tid] === nothing
    @test lk_lock_free(gd, LK.L_THREAD)
    # not alive and detached: it joins nobody, the record is freed all the same
    iff = _dead_info!(gd)
    iff.detached = true
    LK.discard_thread(gd, LK.create_thread_handle(gd, iff))
    @test iff.joining_by == 0
    @test iff.status == LK.PL_THREAD_UNUSED && ts.infos[iff.pl_tid] === nothing
    # a detached thread is never pthread_join'ed (`join` stays false): the record goes while its task still runs
    ik = _dead_info!(gd)
    ik.detached = true
    gate = Channel{Nothing}(1)
    running = @async take!(gate)
    ik.task = running
    hk = LK.create_thread_handle(gd, ik)
    discarding = @async LK.discard_thread(gd, hk)
    @test timedwait(() -> istaskdone(discarding), 60.0) === :ok
    @test !istaskdone(running)
    @test ik.status == LK.PL_THREAD_UNUSED && ts.infos[ik.pl_tid] === nothing
    put!(gate, nothing)                                         # let both tasks end, whatever the result was
    wait(running)
    wait(discarding)
    # someone joins already: the joiner is kept, and it reclaims the record (11.1.0); the handle lets go of it
    ig = _dead_info!(gd)
    ig.joining_by = 5
    not_waited = Ref(false)
    ig.task = @async (sleep(0.05); not_waited[]=true)
    hg = LK.create_thread_handle(gd, ig)
    LK.discard_thread(gd, hg)
    @test ig.joining_by == 5
    @test hg.info === nothing && ig.discarded === nothing
    @test !not_waited[]                                         # a thread someone else joins is not waited for here
    @test ig.status != LK.PL_THREAD_UNUSED && ts.infos[ig.pl_tid] === ig
    @test !LK.holdsLock(gd, LK.L_THREAD)
    # a task that ends later is waited for (pthread_join)
    ih = _dead_info!(gd)
    done = Ref(false)
    ih.task = @async (sleep(0.02); done[]=true)
    LK.discard_thread(gd, LK.create_thread_handle(gd, ih))
    @test done[]
    @test istaskdone(ih.task::Task) && ih.joining_by == -1
    @test ih.status == LK.PL_THREAD_UNUSED
    # a task that failed is joined all the same
    ii = _dead_info!(gd)
    t = Task(() -> error("thra23 failed task"))
    schedule(t)
    @test (
        try
            wait(t)
            false
        catch err
            err isa TaskFailedException
        end
    )
    ii.task = t
    @test LK.discard_thread(gd, LK.create_thread_handle(gd, ii)) === nothing
    @test ii.joining_by == -1 && ii.status == LK.PL_THREAD_UNUSED
    # the thread's data goes first: the record is freed after the data is gone (pthread_join returned, the thread still clears its local data)
    ij = _dead_info!(gd)
    ij.thread_data = LK.PL_local_data{_P}(gd)
    cleared = Ref(false)
    @async (sleep(0.02); cleared[]=true; ij.thread_data=nothing)
    LK.discard_thread(gd, LK.create_thread_handle(gd, ij))
    @test cleared[]
    @test ij.thread_data === nothing && ij.status == LK.PL_THREAD_UNUSED &&
        ts.infos[ij.pl_tid] === nothing
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-A23 r08 thread_gc_loop and start_thread_gc_thread (pl-thread.c:1610-1650)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # an empty chain: the flag is cleared and nothing else happens
    ts.thread_gc_running = true
    @test LK.thread_gc_loop(gd) === nothing
    @test !ts.thread_gc_running && ts.gced_threads === nothing
    # a chain of three handles: each is discarded and freed, newest first
    ts.thread_gc_running = true
    infos = [_dead_info!(gd) for _ in 1:3]
    hs = [LK.create_thread_handle(gd, i) for i in infos]
    for h in hs
        LK.release_thread_handle(gd, h.symbol)
    end
    @test ts.gced_threads === hs[3] && hs[3].next_free === hs[2] &&
        hs[2].next_free === hs[1]
    @test LK.thread_gc_loop(gd) === nothing
    @test ts.gced_threads === nothing
    @test !ts.thread_gc_running
    @test all(h -> ts.handles[h.serial] === nothing, hs)
    @test all(i -> i.status == LK.PL_THREAD_UNUSED && ts.infos[i.pl_tid] === nothing, infos)
    @test lk_lock_free(gd, LK.L_THREAD)
    # an interactor on the chain goes to the argument, in the chain's order
    ts.thread_gc_running = true
    i1, i2 = LK.alloc_thread(gd), _dead_info!(gd)
    h1, h2 = LK.create_thread_handle(gd, i1), LK.create_thread_handle(gd, i2)
    h1.flags |= LK.TH_IS_INTERACTOR
    LK.release_thread_handle(gd, h1.symbol)
    LK.release_thread_handle(gd, h2.symbol)
    seen = Any[]
    LK.thread_gc_loop(gd, (h, gc, unlock) -> push!(seen, (h, gc, unlock)))
    @test length(seen) == 1 && seen[1][1] === h1 && seen[1][2] === true &&
        seen[1][3] === false
    @test i2.status == LK.PL_THREAD_UNUSED
    @test ts.handles[h1.serial] === nothing && ts.handles[h2.serial] === nothing
    @test !ts.thread_gc_running
    # the system terminating: the handles are freed, the records are not discarded
    gd2, _ = _gd_ld()
    ts2 = gd2.thread
    ts2.thread_gc_running = true
    j1, j2 = _dead_info!(gd2), _dead_info!(gd2)
    g1, g2 = LK.create_thread_handle(gd2, j1), LK.create_thread_handle(gd2, j2)
    LK.release_thread_handle(gd2, g1.symbol)
    LK.release_thread_handle(gd2, g2.symbol)
    gd2.halt_cleaning = LK.CLN_IO
    LK.thread_gc_loop(gd2)
    @test ts2.handles[g1.serial] === nothing && ts2.handles[g2.serial] === nothing
    @test j1.status == LK.PL_THREAD_SUCCEEDED && ts2.infos[j1.pl_tid] === j1
    @test j2.status == LK.PL_THREAD_SUCCEEDED && ts2.infos[j2.pl_tid] === j2
    @test ts2.gced_threads === nothing && !ts2.thread_gc_running
    # start_thread_gc_thread: a task runs the loop; a second call while it runs answers nothing
    gd3, _ = _gd_ld()
    ts3 = gd3.thread
    k = _dead_info!(gd3)
    hk = LK.create_thread_handle(gd3, k)
    LK.release_thread_handle(gd3, hk.symbol)                    # starts the collector task itself (pl-thread.c gc_thread)
    @test ts3.thread_gc_running
    @test LK.start_thread_gc_thread(gd3) === nothing            # `if ( !thread_gc_running )` is false
    for _ in 1:100
        ts3.thread_gc_running || break
        yield()
    end
    @test !ts3.thread_gc_running
    @test ts3.handles[hk.serial] === nothing && k.status == LK.PL_THREAD_UNUSED
    # not running: a Task is answered, it ends and clears the flag
    t = LK.start_thread_gc_thread(gd3)
    @test t isa Task
    @test ts3.thread_gc_running
    wait(t)
    @test !ts3.thread_gc_running && istaskdone(t)
end

@testset "THR-A23 r09 save_thread writes the handle number in hex (pl-thread.c:1632-1640, %p)" begin
    # Row for A23-M23: r04 reads only the handle with number 1, where hex and decimal agree. The warning's
    # pointer text is `%p` upstream, `0x` and the number in base 16 here: the eleventh handle is 0xb, the sixteenth 0x10.
    gd, ld = _gd_ld()
    hs = [LK.create_thread_handle(gd, LK.alloc_thread(gd)) for _ in 1:16]
    @test hs[11].serial == 12 && hs[11].engine_id == 12
    @test hs[16].serial == 17 && hs[16].engine_id == 17
    err = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_REPORT_ERROR)
    gd.bootsession = true
    @test !LK.save_thread(gd, ld, hs[11].symbol, nothing)
    LK.Sflush(LK.Suser_error(ld))
    @test String(take!(err)) == "ERROR: Cannot save reference to <thread>(12,0xc)\n"
    @test !LK.save_thread(gd, ld, hs[16].symbol, nothing)
    LK.Sflush(LK.Suser_error(ld))
    @test String(take!(err)) == "ERROR: Cannot save reference to <thread>(17,0x11)\n"
    hs[16].flags |= LK.TH_IS_INTERACTOR
    @test !LK.save_thread(gd, ld, hs[16].symbol, nothing)
    LK.Sflush(LK.Suser_error(ld))
    @test String(take!(err)) == "ERROR: Cannot save reference to <engine>(17,0x11)\n"
    gd.bootsession = false
end
