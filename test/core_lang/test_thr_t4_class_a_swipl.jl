# ORIGINAL: LK-ONLY — the message queue table of THR-T4 (queueTable with its free_symbol hook, unlocked_message_queue_create, get_message_queue_unlocked, get_message_queue, release_message_queue, unify_queue, and the queue half of aliasThread's taken-name test). Expected values are written by hand from swipl-devel 18168e62's pl-thread.c (each testset names its lines), with these answers taken from swipl 10.1.20 where it can be queried: `message_queue_create(a)` twice raises `permission_error(create, message_queue, a)` (context message_queue_create/1); `message_queue_create(main)` the same with `main`; `message_queue_create(1)` and `message_queue_create(1.5)` raise `type_error(message_queue, 1)`; `thread_create(true, _, [alias(a)])` with the queue `a` present raises `permission_error(create, thread, a)` with the message 'Alias name already taken'; `thread_send_message(nosuchq, x)` raises `existence_error(message_queue, nosuchq)`; `thread_send_message(0, x)` and `(-1, x)` raise `type_error(message_queue, N)`; `thread_send_message(99, x)` raises `type_error(thread, 99)`; `thread_send_message(Unbound, x)` raises `instantiation_error`. The table, the queue numbers, the blob payload and the locks are fields no Prolog goal reads, so those rows are hand-written. KNOWN DIFFERENCE (r04): swipl answers `thread_send_message(1, x)` and `(main, x)` with true; here thread 1 has no local data and no queue until the thread core makes one, so the answer is existence_error(thread, 1).
# allow-new-artifact: THR-T4, the test of the message queue table (design evidence/THREADS-SCOPE/core_design.md row R9)
# test/core_lang/test_thr_t4_class_a_swipl.jl — what THR-T4 added, checked on the code (pin 18168e62):
#   * `unlocked_message_queue_create` (pl-thread.c:5566-5618): the table is made at the first queue; a named queue is keyed by its atom; a variable gets an anonymous queue
#     (a blob atom of the `message_queue` type); a taken name (queue or thread alias) raises permission_error(create, message_queue, Name); a non-atom, non-variable
#     raises type_error(message_queue, T); the queue is unified with the term; `type` is QTYPE_QUEUE;
#   * `unify_queue` (pl-thread.c:5551-5556);
#   * `get_message_queue_unlocked` (pl-thread.c:5631-5694): queue id, blob, thread alias, thread id; the errors of each;
#   * `get_message_queue` (pl-thread.c:5698-5733): the queue is returned locked; a destroyed queue raises existence_error(message_queue, T); L_THREAD is released;
#   * `release_message_queue` (pl-thread.c:5738-5752): unlocks; destroys a destroyed queue nobody waits on, never a thread's queue;
#   * the `free_symbol` hook (pl-thread.c:5558-5565): clearing the table destroys the queues;
#   * `aliasThread!` (pl-thread.c:1409): a name that a queue holds is taken.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-global.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thr_t2_class_a_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
_key(name::Symbol) = LK.sym_key(_sym(name))

# a term reference holding the atom `name`, the integer `n`, the float `f`, a fresh variable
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
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# the formal part of the pending exception as texts, the exception cleared (nothing: none pending)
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
# the formal part of an error that names a number: the head and the culprit's text
function _formal_num(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    h = LK.kind(f) === LK.SYM ? LK.sym_text(f) : LK.sym_text(LK.child(f, 1))   # `instantiation_error` is an atom
    LK.PL_clear_exception(ld)
    return h
end

@testset "THR-T4 r01: a named queue (pl-thread.c:5566-5618)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # the boot files' load made and destroyed queues (boot/init.pl '$mt_start_load'/3): their numbers stay used, as upstream frees an
    # anonymous queue with its blob only (release_message_queue, pl-thread.c:5747)
    n0 = length(ts.queue_refs)
    @test all(r -> r === nothing || r.destroyed, ts.queue_refs)
    t = _ref_atom(ld, :a)
    q = LK.unlocked_message_queue_create(ld, t, 0)
    @test q isa LK.message_queue{_P}
    @test ts.queue_table isa LK.QueueTable
    @test q.initialized && !q.destroyed && !q.anonymous && q.type == LK.QTYPE_QUEUE
    @test q.max_size == 0 && q.drain_var isa Threads.Condition
    @test LK.sym_key(q.id) == _key(:a)
    @test length(ts.queue_refs) == n0 + 1 && ts.queue_refs[n0 + 1] === q
    @test LK.lookupHTable(ts.queue_table, _key(:a)) == n0 + 1             # the queue's number
    @test LK.PL_exception(ld, 0) == 0
    # a bounded queue
    q2 = LK.unlocked_message_queue_create(ld, _ref_atom(ld, :b), 3)
    @test q2 !== q && q2.max_size == 3 && q2.drain_var isa Threads.Condition
    @test LK.lookupHTable(ts.queue_table, _key(:b)) == n0 + 2 &&
        ts.queue_refs[n0 + 2] === q2
    @test LK.lookupHTable(ts.queue_table, _key(:nosuch)) == 0
end

@testset "THR-T4 r02: an anonymous queue and unify_queue (pl-thread.c:5551-5556, 5598-5612)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    n0 = length(ts.queue_refs)
    t = _ref_var(ld)
    q = LK.unlocked_message_queue_create(ld, t, 0)
    @test q !== nothing && q.anonymous && q.type == LK.QTYPE_QUEUE
    @test LK.is_blob(q.id::_P)                                       # a blob atom of the message_queue type
    a = LK.PL_get_atom(ld, t)                                        # the variable was unified with the id (unify_queue)
    @test a !== nothing && LK.sym_key(a) == LK.sym_key(q.id::_P)
    @test LK.queue_of_blob(gd, a) === q
    @test LK.lookupHTable(ts.queue_table, LK.sym_key(a)) == n0 + 1
    @test LK.unify_queue(ld, _ref_var(ld), q)
    @test !LK.unify_queue(ld, _ref_atom(ld, :other), q)              # the id is a blob, not that atom
    @test LK.unify_queue(ld, t, q)                                   # the same blob
    # two anonymous queues are two blobs
    t2 = _ref_var(ld)
    q2 = LK.unlocked_message_queue_create(ld, t2, 0)
    @test q2 !== q && LK.sym_key(q2.id::_P) != LK.sym_key(q.id::_P)
    @test LK.queue_of_blob(gd, q2.id::_P) === q2 && LK.queue_of_blob(gd, q.id::_P) === q
    # a text atom is no queue blob
    @test LK.queue_of_blob(gd, _sym(:a)) === nothing
end

@testset "THR-T4 r03: a name that is taken, a term that is no name (pl-thread.c:5581-5594)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test LK.unlocked_message_queue_create(ld, _ref_atom(ld, :a), 0) !== nothing
    n = length(ts.queue_refs)
    # a queue of that name: permission_error(create, message_queue, a)
    @test LK.unlocked_message_queue_create(ld, _ref_atom(ld, :a), 0) === nothing
    @test _formal(ld) == ["permission_error", "create", "message_queue", "a"]
    # the main thread's alias: permission_error(create, message_queue, main)
    @test LK.unlocked_message_queue_create(ld, _ref_atom(ld, :main), 0) === nothing
    @test _formal(ld) == ["permission_error", "create", "message_queue", "main"]
    # an integer, a float: type_error(message_queue, T)
    @test LK.unlocked_message_queue_create(ld, _ref_int(ld, 1), 0) === nothing
    @test _formal_num(ld) == "type_error"
    @test LK.unlocked_message_queue_create(ld, _ref_float(ld, 1.5), 0) === nothing
    @test _formal_num(ld) == "type_error"
    @test length(ts.queue_refs) == n                                 # nothing was made on an error
    @test LK.lookupHTable(ts.queue_table, _key(:main)) == 0
end

@testset "THR-T4 r04: get_message_queue_unlocked (pl-thread.c:5631-5694)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    q = LK.unlocked_message_queue_create(ld, _ref_atom(ld, :a), 0)
    # by queue id
    @test LK.get_message_queue_unlocked(ld, _ref_atom(ld, :a)) === q
    # by blob
    tv = _ref_var(ld)
    qa = LK.unlocked_message_queue_create(ld, tv, 0)
    @test LK.get_message_queue_unlocked(ld, tv) === qa
    # an unknown atom: existence_error(message_queue, nosuchq)
    @test LK.get_message_queue_unlocked(ld, _ref_atom(ld, :nosuchq)) === nothing
    @test _formal(ld) == ["existence_error", "message_queue", "nosuchq"]
    # 0, -1, 1.5: type_error(message_queue, T); an unbound term: instantiation_error
    @test LK.get_message_queue_unlocked(ld, _ref_int(ld, 0)) === nothing
    @test _formal_num(ld) == "type_error"
    @test LK.get_message_queue_unlocked(ld, _ref_int(ld, -1)) === nothing
    @test _formal_num(ld) == "type_error"
    @test LK.get_message_queue_unlocked(ld, _ref_float(ld, 1.5)) === nothing
    @test _formal_num(ld) == "type_error"
    @test LK.get_message_queue_unlocked(ld, _ref_var(ld)) === nothing
    @test _formal_num(ld) == "instantiation_error"
    # a thread id above the highest: type_error(thread, 99)
    @test LK.get_message_queue_unlocked(ld, _ref_int(ld, 99)) === nothing
    @test _formal(ld) == ["type_error", "thread", "<other>"]
    # thread 1: its queue, as swipl answers (`&info->thread_data->thread.messages`); since THR-T8 the main thread's queue is made by
    # `initPrologThreads!` and kept in `gd.thread.main_messages` (not in the local data: representation only); by id and by alias
    @test LK.get_message_queue_unlocked(ld, _ref_int(ld, 1)) === ts.main_messages
    @test LK.get_message_queue_unlocked(ld, _ref_atom(ld, :main)) === ts.main_messages
    @test LK.PL_exception(ld, 0) == 0
    # a thread with local data but no queue made yet (thread create is later): existence_error(thread, 2)
    i2 = LK.alloc_thread(gd)
    @test LK.get_message_queue_unlocked(ld, _ref_int(ld, 2)) === nothing    # RESERVED
    @test _formal(ld) == ["existence_error", "thread", "<other>"]
    i2.status = LK.PL_THREAD_RUNNING
    @test LK.aliasThread!(ld, 2, _sym(:thread), _sym(:worker))
    @test LK.get_message_queue_unlocked(ld, _ref_int(ld, 2)) === nothing    # no queue in the local data
    @test _formal(ld) == ["existence_error", "thread", "<other>"]
    tq = LK.message_queue{_P}()
    LK.init_message_queue!(tq, 0)                                    # type QTYPE_THREAD
    (i2.thread_data::LK.PL_local_data{_P}).thread_messages = tq
    @test LK.get_message_queue_unlocked(ld, _ref_int(ld, 2)) === tq   # by id
    @test LK.get_message_queue_unlocked(ld, _ref_atom(ld, :worker)) === tq   # by alias, through threadTable
    @test LK.PL_exception(ld, 0) == 0
    # a freed thread: existence_error again
    i2.status = LK.PL_THREAD_UNUSED
    @test LK.get_message_queue_unlocked(ld, _ref_int(ld, 2)) === nothing
    @test _formal(ld) == ["existence_error", "thread", "<other>"]
end

@testset "THR-T4 r05: get_message_queue locks, release_message_queue unlocks (pl-thread.c:5698-5752)" begin
    gd, ld = _gd_ld()
    q = LK.unlocked_message_queue_create(ld, _ref_atom(ld, :a), 0)
    tv = _ref_var(ld)
    qa = LK.unlocked_message_queue_create(ld, tv, 0)
    # by id: returned with its mutex held; L_THREAD is released
    @test !islocked(q.mutex)
    @test LK.get_message_queue(ld, _ref_atom(ld, :a)) === q
    @test islocked(q.mutex) && lk_lock_free(gd, LK.L_THREAD)
    LK.release_message_queue(q)
    @test !islocked(q.mutex) && q.initialized                        # not destroyed: it stays
    # by blob: no L_THREAD needed
    @test LK.get_message_queue(ld, tv) === qa
    @test islocked(qa.mutex)
    LK.release_message_queue(qa)
    @test !islocked(qa.mutex)
    # an error leaves nothing locked
    @test LK.get_message_queue(ld, _ref_atom(ld, :nosuchq)) === nothing
    @test _formal(ld) == ["existence_error", "message_queue", "nosuchq"]
    @test lk_lock_free(gd, LK.L_THREAD)
    # a destroyed queue: existence_error(message_queue, T), by id and by blob, and the mutex is free
    q.destroyed = true
    qa.destroyed = true
    @test LK.get_message_queue(ld, _ref_atom(ld, :a)) === nothing
    @test _formal(ld) == ["existence_error", "message_queue", "a"]
    @test !islocked(q.mutex) && lk_lock_free(gd, LK.L_THREAD)
    @test LK.get_message_queue(ld, tv) === nothing
    @test _formal_num(ld) == "existence_error"
    @test !islocked(qa.mutex)
end

@testset "THR-T4 r06: release_message_queue destroys a destroyed queue nobody waits on (pl-thread.c:5738-5752)" begin
    gd, ld = _gd_ld()
    q = LK.unlocked_message_queue_create(ld, _ref_atom(ld, :a), 0)
    lock(q.mutex)
    LK.release_message_queue(q)                                      # not destroyed
    @test q.initialized
    q.destroyed = true
    q.waiting = 1                                                    # a thread waits: kept
    lock(q.mutex)
    LK.release_message_queue(q)
    @test q.initialized && !islocked(q.mutex)
    q.waiting = 0
    q.wait_for_drain = 1                                             # a writer waits for the drain: kept
    lock(q.mutex)
    LK.release_message_queue(q)
    @test q.initialized
    q.wait_for_drain = 0
    lock(q.mutex)
    LK.release_message_queue(q)                                      # destroyed, nobody waits: destroy_message_queue
    @test !q.initialized && !islocked(q.mutex)
    # a thread's own queue is never deleted here
    tq = LK.message_queue{_P}()
    LK.init_message_queue!(tq, 0)
    @test tq.type == LK.QTYPE_THREAD
    tq.destroyed = true
    lock(tq.mutex)
    LK.release_message_queue(tq)
    @test tq.initialized && !islocked(tq.mutex)
end

@testset "THR-T4 r07: the queue half of aliasThread's taken-name test (pl-thread.c:1409)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test LK.aliasThread!(ld, LK.alloc_thread(gd).pl_tid, _sym(:thread), _sym(:free_name))   # no queue table yet
    i3 = LK.alloc_thread(gd)
    @test LK.unlocked_message_queue_create(ld, _ref_atom(ld, :a), 0) !== nothing
    # thread_create(true, _, [alias(a)]) with the queue a: permission_error(create, thread, a)
    @test !LK.aliasThread!(ld, i3.pl_tid, _sym(:thread), _sym(:a))
    @test _formal(ld) == ["permission_error", "create", "thread", "a"]
    @test LK.info_alias(gd, i3) === nothing && !haskey(ts.thread_table, _key(:a))
    @test lk_lock_free(gd, LK.L_THREAD)
    # an anonymous queue's blob is no text name; another name is free
    @test LK.aliasThread!(ld, i3.pl_tid, _sym(:thread), _sym(:b))
    # and a thread alias keeps a queue of that name from being made (r03)
    @test LK.unlocked_message_queue_create(ld, _ref_atom(ld, :b), 0) === nothing
    @test _formal(ld) == ["permission_error", "create", "message_queue", "b"]
end

@testset "THR-T4 r08: the free_symbol hook (pl-thread.c:5558-5565, 5577-5578)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    n0 = length(ts.queue_refs)
    q1 = LK.unlocked_message_queue_create(ld, _ref_atom(ld, :a), 0)
    q2 = LK.unlocked_message_queue_create(ld, _ref_var(ld), 2)
    @test q1.initialized && q2.initialized && q2.drain_var isa Threads.Condition
    m = LK.create_thread_message(ld, _ref_atom(ld, :hello))          # a message the destroy frees
    lock(q1.mutex) do
        @test LK.queue_message!(ld, q1, m, nothing, nothing) == 1
    end
    @test q1.size == 1
    LK.destroyHTable(ts.queue_table)                                 # runs free_symbol on every entry
    @test !q1.initialized && !q2.initialized                         # free_queue_symbol: destroy_message_queue
    @test ts.queue_refs[n0 + 1] === nothing && ts.queue_refs[n0 + 2] === nothing
    # a second database has a table of its own
    gd2, ld2 = _gd_ld()
    @test gd2.thread.queue_refs !== ts.queue_refs
    @test LK.unlocked_message_queue_create(ld2, _ref_atom(ld2, :a), 0) !== nothing   # `a` is free there
end
