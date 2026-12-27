# ORIGINAL: S13T1, S13GCLIFT2 — the atom collector (`pl_garbage_collect_atoms`, src/pl-fli.jl) beside a second thread, on every term type:
#   * an atom only another thread holds, on its stacks or in its message queue, survives, whether that thread waits or runs; it goes once
#     the thread has ended; an atom nobody holds goes meanwhile;
#   * the main thread is marked when a worker collects: in a wait for a message, in thread_join/2 and while it runs;
#   * the queue of a thread that is created and does not run yet is marked, and so is a message queued while a collection runs;
#   * a call beside a main thread whose record names no engine collects, and what the main engine holds survives (S13GCLIFT3).
# Expected values: the goals of `_T1_PROGRAM` are true in swipl 10. Which atom is alive is read from pl-atom.c, pl-gc.c and pl-thread.c at
# the pin 18168e629eab: `garbage_collect_atoms/0` does not show it. The last rule above is our own, as is that of the two queues before it.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atom collector beside a second thread: src/pl-fli.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T1T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _T1_PROGRAM = raw"""
hold(Main) :-
    atom_concat(s13t1_only_, stack, A), thread_send_message(Main, ready),
    thread_get_message(go), atom_length(A, L), thread_send_message(Main, seen(L)).
hold_queue(_) :- thread_self(Me), queued(Me).
hold_queue(Main) :-
    thread_send_message(Main, ready), thread_get_message(go),
    thread_get_message(keep(A)), atom_length(A, L), thread_send_message(Main, seen(L)).
queued(Me) :- atom_concat(s13t1_only_, queue, A), thread_send_message(Me, keep(A)), fail.
start(P) :- thread_self(Main), G =.. [P, Main], thread_create(G, _, [alias(s13t1_w)]), thread_get_message(ready).
finish(L) :- thread_send_message(s13t1_w, go), thread_get_message(seen(L)), thread_join(s13t1_w, S), S == true.
start_stack :- start(hold).
finish_stack :- finish(16).
start_queue :- start(hold_queue).
finish_queue :- finish(16).
hold_run(Main) :-
    atom_concat(s13t1_only_, run, A), thread_send_message(Main, ready),
    repeat, thread_peek_message(go), !,
    atom_length(A, L), thread_send_message(Main, seen(L)).
start_run :- start(hold_run).
finish_run :- finish(14).
collect :- garbage_collect_atoms.
worker_collects(Main) :- collect, thread_send_message(Main, done).
main_waits :-
    atom_concat(s13t1_only_, main, A), thread_self(Main),
    thread_create(worker_collects(Main), Id, []), thread_get_message(done),
    thread_join(Id, S), S == true, atom_length(A, 15).
main_joins :-
    atom_concat(s13t1_only_, join, A), thread_create(collect, Id, []),
    thread_join(Id, S), S == true, atom_length(A, 15).
main_runs :-
    atom_concat(s13t1_only_, mainrun, A), thread_self(Main),
    thread_create(worker_collects(Main), Id, []),
    repeat, thread_peek_message(done), !,
    thread_get_message(done), thread_join(Id, S), S == true, atom_length(A, 18).
keep_for(Id) :- atom_concat(s13t1_only_, created, A), thread_send_message(Id, keep(A)), fail.
keep_for(_).
"""

"A new database with `_T1_PROGRAM` loaded; `main`: the record of the main thread names its engine."
function _t1_program(main::Bool)
    gd = LK.PL_global_data{_T1T}()
    ld = LK.PL_local_data{_T1T}(gd)
    ld.GD = gd
    main && LK._set_main_engine!(gd, ld)
    f = joinpath(mktempdir(), "s13t1.pl")
    write(f, _T1_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

"Whether the goal `name` of the program is true (false also for an exception)."
function _t1_true(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_T1T, Symbol(name))), 0, LK.MODULE_user(gd)
    )
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

"The references word of the valid text atom `name`, `nothing` without one. Not a lookup: that would hold the atom."
function _t1_find(atoms, name::String)::Union{Nothing, UInt32}
    bytes = Vector{UInt8}(codeunits(name))
    for i in (atoms.builtin):((@atomic atoms.highest) - 1)
        a = LK.fetchAtomArray(atoms, i)
        LK.ATOM_IS_VALID(@atomic a.references) && a.type === LK.text_atom || continue
        a.name[1:(a.length)] == bytes && return (@atomic a.references)
    end
    return nothing
end

@testset "the only holder is a second thread: $where" for where in ("stack", "queue", "run")
    gd, ld = _t1_program(true)
    name = "s13t1_only_" * where
    @test _t1_find(gd.atoms, name) === nothing
    @test _t1_true(gd, ld, "start_" * where)
    ref = _t1_find(gd.atoms, name)
    @test ref !== nothing && LK.ATOM_REF_COUNT(ref) == 0            # nothing but a mark keeps it
    LK._atom_word!(ld, LK.mk_sym(_T1T, :s13t1_only_nobody))         # an atom no stack holds
    LK._atom_word!(ld, LK.mk_sym(_T1T, :s13t1_last))                # the last one looked up is the engine's `atoms_unregistering`
    @test _t1_find(gd.atoms, "s13t1_only_nobody") !== nothing
    n = gd.atoms.gc
    @test _t1_true(gd, ld, "collect")
    @test gd.atoms.gc == n + 1 && !(@atomic gd.atoms.gc_active)
    @test _t1_find(gd.atoms, name) !== nothing
    @test _t1_find(gd.atoms, "s13t1_only_nobody") === nothing
    @test _t1_true(gd, ld, "finish_" * where)                       # the thread goes on and reads the atom; joined
    fill!(view(ld.slots, (ld.lTop + 1):length(ld.slots)), LK.word(0))   # the scan reads above lTop too (pl-gc.c AGC_LOCAL_MARGIN)
    @test _t1_true(gd, ld, "collect")
    @test gd.atoms.gc == n + 2
    @test _t1_find(gd.atoms, name) === nothing                      # its stacks are gone
end

@testset "a worker collects while the main thread waits or runs (engine in its record: $main)" for main in
                                                                                                   (
    false, true
)
    gd, ld = _t1_program(main)
    for goal in ("main_waits", "main_joins", "main_runs")
        n = gd.atoms.gc
        @test _t1_true(gd, ld, goal)
        @test gd.atoms.gc == n + 1 && !(@atomic gd.atoms.gc_active)
        @test gd.thread.infos[1].thread_data === ld                 # entered by thread_create/3 at the latest
    end
end

"Clear what the ended goals of `ld` left above its local top (atom GC reads there too) and in `atoms_unregistering`."
function _t1_wipe!(ld)
    fill!(view(ld.slots, (ld.lTop + 1):length(ld.slots)), LK.word(0))
    LK._atom_word!(ld, LK.mk_sym(_T1T, :s13t1_last))
    return nothing
end

"An engine beside `ld`, made with no engine attached to the task."
function _t1_engine(ld)
    LK.TLD_set_LD(nothing)
    e = LK.PL_create_engine(ld)
    @test e !== nothing && e !== ld
    return e
end

@testset "KNOWN DIFFERENCE: the queue of a thread that is created and does not run is marked" begin
    # upstream passes such a thread over; here more atoms are kept
    gd, ld = _t1_program(true)
    e = _t1_engine(ld)
    info = e.thread_info
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_T1T, :keep_for)), 1, LK.MODULE_user(gd)
    )
    @test proc !== nothing
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_int64(ld, h, info.pl_tid)
    @test LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    @test e.thread_messages !== nothing && e.thread_messages.size == 1

    _t1_wipe!(ld)
    info.status = LK.PL_THREAD_CREATED
    @test _t1_true(gd, ld, "collect")
    @test _t1_find(gd.atoms, "s13t1_only_created") !== nothing
    info.status = LK.PL_THREAD_SUCCEEDED                            # neither created nor running: its queue holds nothing
    @test _t1_true(gd, ld, "collect")
    @test _t1_find(gd.atoms, "s13t1_only_created") === nothing
    LK.TLD_set_LD(nothing)
end

@testset "KNOWN DIFFERENCE: a message queued while a collection runs is marked" begin
    # upstream leaves it to the stacks of the sender
    gd, ld = _t1_program(true)
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atom(ld, h, LK.mk_sym(_T1T, :s13t1_only_sent))
    msg = LK.create_thread_message(ld, h)
    LK.unmarkAtoms(gd.atoms)
    @test !LK.ATOM_IS_MARKED(_t1_find(gd.atoms, "s13t1_only_sent"))
    q = LK._thread_queue(ld)
    @test LK._agc_claim!(gd)
    lock(q.mutex)
    try
        @test LK.queue_message!(ld, q, msg, nothing, nothing) == 1
    finally
        unlock(q.mutex)
        @atomic gd.atoms.gc_active = false
    end
    @test LK.ATOM_IS_MARKED(_t1_find(gd.atoms, "s13t1_only_sent"))
    LK.PL_discard_foreign_frame(ld, fid)
end

@testset "beside a main thread whose record names no engine: collects, and the main engine's atom survives" begin
    # upstream's record always names one; the engines the host made are found in `gd.thread.host_engines`
    gd, ld = _t1_program(true)
    e = _t1_engine(ld)
    main = gd.thread.infos[1]
    main.thread_data = nothing
    name = "s13t1_only_unnamed_main"
    w = LK._atom_word!(ld, LK.mk_sym(_T1T, Symbol(name)))
    p = LK.allocGlobalCells!(ld, 1)
    ld.gstack[p] = w
    LK._atom_word!(ld, LK.mk_sym(_T1T, :s13t1_last))
    LK._atom_word!(e, LK.mk_sym(_T1T, :s13t1_only_nobody))
    LK._atom_word!(e, LK.mk_sym(_T1T, :s13t1_last))
    n = gd.atoms.gc
    LK.TLD_set_LD(e)
    @test _t1_true(gd, e, "collect")
    @test gd.atoms.gc == n + 1 && !(@atomic gd.atoms.gc_active)
    @test _t1_find(gd.atoms, name) !== nothing
    @test _t1_find(gd.atoms, "s13t1_only_nobody") === nothing
    main.thread_data = ld
    LK.TLD_set_LD(nothing)
end

@testset "one collector at a time" begin
    gd, _ = _t1_program(true)
    @test LK._agc_claim!(gd) && (@atomic gd.atoms.gc_active)
    @test !LK._agc_claim!(gd)
    @atomic gd.atoms.gc_active = false
end
