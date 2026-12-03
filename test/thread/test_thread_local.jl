# ORIGINAL: LK-ONLY — the rows of thread-local predicates across threads (THR-TL1): the kernel functions are called directly from Julia (the Prolog flag `threads` stays false and `thread_create/3`, `$thread_local_clause_count/3` and `$thread_local_predicate_size/3` are registered at THR-FLIP); the expected values come from swipl 10.1.20 (~/.local/bin/swipl), each row naming its probe.
# test/thread/test_thread_local.jl — step THR-TL1 (pl-thread.c localiseDefinition, cleanupLocalDefinitions, sizeof_local_definitions,
# thread_local_clause_count, thread_local_predicate_size; pl-wam.c localDefinition, getLocalProcDefinition; pl-proc.c `$local_definitions`/2;
# pl-thread.h GLOBAL_LD, TLD_set_LD, pl-builtin.h GET_LD at swipl-devel 18168e62).
# Each Prolog thread is a Julia Task with a local data of its own (`pl_thread_create`, as test/thread/test_thread_create.jl and the
# `_tq_spawn` of test/core_lang/test_queues_swipl.jl); the main side calls the kernel functions with term references of a booted kernel's
# main local data. The rows:
#   * tl01 two threads assert different clauses of ONE thread_local predicate and each sees only its own; the main thread sees none (swipl t1);
#   * tl02 a new thread starts empty although the main thread holds a clause; the main thread's clause stays (swipl t2);
#   * tl03 `$thread_local_clause_count/3` and `$thread_local_predicate_size/3` on a live thread: 3 clauses; a thread that never used the
#     predicate: count 0, size fails; the main thread; an unknown thread and a predicate that is not thread-local: fail (swipl t4);
#   * tl04 `$local_definitions/2` lists `Thread-Count` for the threads holding clauses, the main thread first as `main` (swipl t4, t5);
#   * tl05 the thread's exit frees its copy (cleanupLocalDefinitions): the list names only `main` again, the thread's slot of the definition
#     is empty, and the thread no longer answers a count (swipl t6, t7);
#   * tl06 the main thread is id 1 and `unify_thread_id` with no record answers `main` (swipl t5: thread_self(main));
#   * tl07 (kernel-only, no swipl value) `sizeof_local_definitions` is the size of the copy the thread holds;
#   * tl08 (kernel-only) `GET_LD` is `nothing` outside a query and for another database, the bound local data after `TLD_set_LD`, and a query
#     puts the previous binding back; `_ld_reload_generation` is GEN_INVALID with no binding.
# The probes (swipl 10.1.20, 2026-12-03, ~/.local/bin/swipl, a file of the prelude's predicates, `-t halt`): t1 t1(exited(r([1,11])),
# exited(r([2,12])),[]); t2 t2(exited(r([])),[99]); t5 t5(main), t5b([main-1]); t4 with the main thread holding 2 clauses and the thread tl_w 3:
# counts 3, 0 (tl_z never used the predicate), 2 (main), failed (no such thread), failed (a predicate that is not thread-local); size of tl_w
# positive, of tl_z failed, of main positive; `$local_definitions` [main-2,tl_w-3]; t6 after the thread's exit and join exited(done),
# `$local_definitions` [main-1], the count failed (the thread is gone); t7 [main-1]. (The module-qualified head `user:tl_p(_)` is needed: the
# two count predicates are not transparent.)
# NOT RUN when written (edit-only, 2026-12-03): every row is "UNVERIFIED on the kernel: the gate decides".
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the rows build goals and read answers through the FLI on the term layer: src/pl-thread.jl, src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_s(x) = lk_sym(_P, Symbol(x))
_i(n::Int) = lk_gnd(_P, n)
_c(f, args...) = mk_expr(_P, _P[_s(f), args...])
_v() = mk_var(_P, LK.fresh_var_keys!(1))
_lst(xs...) = foldr((h, t) -> mk_expr(_P, _P[_s(Symbol("[|]")), h, t]), xs; init=mk_nil(_P))

const _TL_PRELUDE = """
:- thread_local tl_p/1.
tl_all(L) :- findall(X, tl_p(X), L).
tl_add(K) :- assertz(tl_p(K)).
tl_poll :- ( thread_get_message(main, _, [timeout(0)]) -> true ; true ).
tl_ready(K) :- thread_get_message(main, ready(K), [timeout(30)]).
tl_work(K) :- K2 is K + 10, assertz(tl_p(K)), assertz(tl_p(K2)), findall(X, tl_p(X), L), thread_exit(r(L)).
tl_empty :- findall(X, tl_p(X), L), thread_exit(r(L)).
tl_hold(K) :- assertz(tl_p(K)), assertz(tl_p(K)), assertz(tl_p(K)), thread_send_message(main, ready(K)), thread_get_message(go), findall(X, tl_p(X), L), thread_exit(r(L)).
tl_hold0 :- thread_send_message(main, ready(0)), thread_get_message(go), thread_exit(done).
tl_clean(K) :- assertz(tl_p(K)), assertz(tl_p(K)), thread_exit(done).
tl_go(T) :- thread_send_message(T, go).
tl_defs(A) :- ( '\$local_definitions'(user:tl_p(_), L) -> A = L ; A = failed ).
"""

"A booted kernel with the prelude consulted: `(gd, ld)`, `ld.GD` set (the functions run outside a query)."
function _tl_kernel()
    f = joinpath(mktempdir(), "tl.pl")
    write(f, _TL_PRELUDE)
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @assert st === :ok
    ld.GD = gd
    return gd, ld
end

"A new term reference holding `t`."
function _ref(ld, t)
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, t, LK.PutVarMap())
    return r
end

"The option list of the terms `opts`."
function _opts(ld, opts...)
    l = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, l)
    for o in reverse(collect(opts))
        LK.PL_cons_list(ld, l, _ref(ld, o), l)
    end
    return l
end

"`thread_create(Goal, Id, Options)`: `(rc, id ref)`."
function _create(ld, goal, opts...)
    idr = LK.PL_new_term_ref(ld)
    rc = LK.pl_thread_create(ld, _ref(ld, goal), idr, _opts(ld, opts...))
    return rc, idr
end

"`thread_join(Id, Status)`: `(rc, status term or nothing)`."
function _join(ld, idr)
    st = LK.PL_new_term_ref(ld)
    rc = LK.pl_thread_join(ld, idr, st)
    return rc, (rc == LK.FTRUE ? lk_answer(ld, st) : nothing)
end

"Run the goal `goal` on `ld` (exceptions caught): its instantiated answer, or `nothing` when it fails or raises."
function _ask(gd, ld, goal)
    fid = LK.PL_open_foreign_frame(ld)
    q = _ref(ld, goal)
    ok = LK.callProlog(gd, ld, LK.MODULE_user(gd).index, q, LK.PL_Q_CATCH_EXCEPTION, nothing)
    ans = ok ? lk_answer(ld, q) : nothing
    LK.PL_close_foreign_frame(ld, fid)
    return ans
end

"`'\$thread_local_clause_count'` or `'\$thread_local_predicate_size'` (`fn`) of `user:Head` for the thread named `who`: `(true, answer)` or `(false, nothing)`."
function _tl_ask3(fn, ld, head::Symbol, who::Symbol)
    fid = LK.PL_open_foreign_frame(ld)
    h = _ref(ld, _c(Symbol(":"), _s(:user), _c(head, _v())))
    t = _ref(ld, _s(who))
    n = LK.PL_new_term_ref(ld)
    rc = fn(ld, h, t, n)
    ans = rc == LK.FTRUE ? lk_answer(ld, n) : nothing
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.FTRUE, ans
end

_count(ld, who::Symbol, head::Symbol=:tl_p) = _tl_ask3(LK.pl_thread_local_clause_count, ld, head, who)
_size(ld, who::Symbol) = _tl_ask3(LK.pl_thread_local_predicate_size, ld, :tl_p, who)

"The `tl_defs` answer's list: `\$local_definitions(user:tl_p(_), L)` run as a goal (`failed` when it fails)."
_defs(gd, ld) = _ask(gd, ld, _c(:tl_defs, _v()))

"The thread-local master definition of `tl_p/1`."
_tl_def(gd) = LK.lookupProcedure(_s(:tl_p), 1, LK.MODULE_user(gd)).definition

const (TLGD, TLLD) = _tl_kernel()

"A message `ready(K)` from a thread is taken off the main queue (the queue is made first by `tl_poll`)."
_wait_ready(ld, k::Int) = _ask(TLGD, ld, _c(:tl_ready, _i(k))) !== nothing

@testset "tl01 two threads assert different clauses of one thread_local predicate: each sees only its own (swipl t1)" begin
    gd, ld = TLGD, TLLD
    fid = LK.PL_open_foreign_frame(ld)
    @test _ask(gd, ld, _c(:tl_poll)) !== nothing
    rc1, a = _create(ld, _c(:tl_work, _i(1)))
    rc2, b = _create(ld, _c(:tl_work, _i(2)))
    @test rc1 == LK.FTRUE && rc2 == LK.FTRUE
    rc, sa = _join(ld, a)
    @test rc == LK.FTRUE && lk_eq(sa, _c(:exited, _c(:r, _lst(_i(1), _i(11)))))
    rc, sb = _join(ld, b)
    @test rc == LK.FTRUE && lk_eq(sb, _c(:exited, _c(:r, _lst(_i(2), _i(12)))))
    @test lk_eq(_ask(gd, ld, _c(:tl_all, _v())), _c(:tl_all, _lst()))       # the main thread holds none of them
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tl02 a new thread starts empty; the main thread's clause stays (swipl t2)" begin
    gd, ld = TLGD, TLLD
    fid = LK.PL_open_foreign_frame(ld)
    @test _ask(gd, ld, _c(:tl_add, _i(99))) !== nothing
    rc, idr = _create(ld, _s(:tl_empty))
    @test rc == LK.FTRUE
    rc, st = _join(ld, idr)
    @test rc == LK.FTRUE && lk_eq(st, _c(:exited, _c(:r, _lst())))
    @test lk_eq(_ask(gd, ld, _c(:tl_all, _v())), _c(:tl_all, _lst(_i(99))))
    LK.PL_close_foreign_frame(ld, fid)
end

# tl03/tl04 hold two live threads: tl_w asserts 3 clauses, tl_z none; the main thread holds tl_p(99) (tl02)
const _TL_LIVE = Ref{Any}(nothing)
@testset "tl03 the count and size predicates (swipl t4); tl04 `\$local_definitions/2` (swipl t4)" begin
    gd, ld = TLGD, TLLD
    fid = LK.PL_open_foreign_frame(ld)
    rcw, w = _create(ld, _c(:tl_hold, _i(7)), _c(:alias, _s(:tl_w)))
    rcz, z = _create(ld, _s(:tl_hold0), _c(:alias, _s(:tl_z)))
    @test rcw == LK.FTRUE && rcz == LK.FTRUE
    @test _wait_ready(ld, 7) && _wait_ready(ld, 0)
    ok, n = _count(ld, :tl_w)
    @test ok && lk_eq(n, _i(3))                                              # t4: 3
    ok, n = _count(ld, :tl_z)
    @test ok && lk_eq(n, _i(0))                                              # t4: 0, the thread never used the predicate
    ok, n = _count(ld, :main)
    @test ok && lk_eq(n, _i(1))                                              # t4: the main thread's clauses (here tl_p(99))
    @test _count(ld, :tl_nosuch)[1] == false                                 # t4: no such thread
    @test _count(ld, :main, :tl_all)[1] == false                             # t4: not a thread-local predicate (a static one, tl_all/1)
    ok, s = _size(ld, :tl_w)
    @test ok && !lk_eq(s, _i(0))                                             # t4: positive
    @test _size(ld, :tl_z)[1] == false                                       # t4: failed, no copy
    ok, s = _size(ld, :main)
    @test ok && !lk_eq(s, _i(0))
    @test lk_eq(
        _defs(gd, ld),
        _c(:tl_defs, _lst(_c(:-, _s(:main), _i(1)), _c(:-, _s(:tl_w), _i(3))))
    )                                                                        # t4: [main-N, tl_w-3], tl_z holds no clause: not listed
    _TL_LIVE[] = (w, z)
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tl05 the exit of a thread frees its copy (swipl t6, t7)" begin
    gd, ld = TLGD, TLLD
    fid = LK.PL_open_foreign_frame(ld)
    w, z = _TL_LIVE[]
    tid = LK.get_thread(gd, ld, w, false)                                    # the id, read before the join frees the record
    @test tid > 1
    def = _tl_def(gd)
    @test LK.getProcDefinitionForThread(def, tid) !== nothing                # the copy exists while the thread lives
    @test _ask(gd, ld, _c(:tl_go, _s(:tl_w))) !== nothing
    @test _ask(gd, ld, _c(:tl_go, _s(:tl_z))) !== nothing
    rc, st = _join(ld, w)
    @test rc == LK.FTRUE && lk_eq(st, _c(:exited, _c(:r, _lst(_i(7), _i(7), _i(7)))))   # (tl_hold's own clauses)
    rc, st = _join(ld, z)
    @test rc == LK.FTRUE && lk_eq(st, _c(:exited, _s(:done)))
    @test LK.getProcDefinitionForThread(def, tid) === nothing                # cleanupLocalDefinitions: the slot is empty
    @test lk_eq(_defs(gd, ld), _c(:tl_defs, _lst(_c(:-, _s(:main), _i(1)))))  # t6, t7: [main-1]
    @test _count(ld, :tl_w)[1] == false                                      # t6: the thread is gone
    rc, c = _create(ld, _c(:tl_clean, _i(7)), _c(:alias, _s(:tl_c)))         # t6: a thread that asserts and ends at once
    rc, st = _join(ld, c)
    @test rc == LK.FTRUE && lk_eq(st, _c(:exited, _s(:done)))
    @test lk_eq(_defs(gd, ld), _c(:tl_defs, _lst(_c(:-, _s(:main), _i(1)))))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tl06 the main thread is id 1 and `unify_thread_id` with no record answers main (swipl t5)" begin
    gd, ld = TLGD, TLLD
    fid = LK.PL_open_foreign_frame(ld)
    @test LK.PL_thread_self(ld) == 1
    r = LK.PL_new_term_ref(ld)
    @test LK.unify_thread_id(gd, ld, r, nothing)
    @test lk_eq(lk_answer(ld, r), _s(:main))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "tl07 (kernel-only) sizeof_local_definitions is the size of the copy the thread holds" begin
    gd, ld = TLGD, TLLD
    copy = LK.getProcDefinitionForThread(_tl_def(gd), LK.PL_thread_self(ld))
    @test copy !== nothing
    @test LK.sizeof_local_definitions(ld) == LK.sizeof_predicate(copy)       # tl_p/1 is the one thread-local predicate of the database
    @test LK.sizeof_local_definitions(ld) > 0
end

@testset "tl08 (kernel-only) GET_LD and the current local data of the task (THR-TL1)" begin
    gd, ld = TLGD, TLLD
    other = LK.PL_global_data{_P}()
    @test LK.GLOBAL_LD() === nothing && LK.GET_LD(gd) === nothing            # outside any query
    @test LK._ld_reload_generation(gd) == LK.GEN_INVALID
    LK.TLD_set_LD(ld)
    try
        @test LK.GLOBAL_LD() === ld && LK.GET_LD(gd) === ld
        @test LK.GET_LD(other) === nothing                                   # a local data of another database is not `other`'s
        @test LK._ld_reload_generation(gd) == ld.reload_generation
        @test _ask(gd, ld, _c(:tl_all, _v())) !== nothing                    # a query runs with its own binding ...
        @test LK.GLOBAL_LD() === ld                                          # ... and puts the previous one back
    finally
        LK.TLD_set_LD(nothing)
    end
    @test LK.GLOBAL_LD() === nothing && LK.GET_LD(gd) === nothing
    @test _ask(gd, ld, _c(:tl_all, _v())) !== nothing                        # a query from an unbound task ends unbound
    @test LK.GLOBAL_LD() === nothing
end
