# ORIGINAL: LK-ONLY — two live threads never report one `system_thread_id` (S13UDP1104; pl-thread.c `thread_tid_property` at V11.0.4)
# test/core_lang/test_s13udp1104_swipl.jl — a Prolog thread is a Julia task (R5 (a)), so a new one may start on the OS thread of a live one.
# `packages/clib/test_udp_sockets.pl` (restart_after_abort) compares the id of the restarted proxy with the old one's and failed so in CI.
# `want/2` is swipl 11.0.4's answer. 24 threads are alive at once, more than the OS threads of a CI run, so the answer does not hang on
# the scheduler. UNVERIFIED on the kernel when written: the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SU = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_sus(x) = lk_sym(_SU, Symbol(x))

const _SU_PROGRAM = raw"""
w(Q) :- thread_send_message(Q, ready), thread_get_message(stop).
mk(0, _, []) :- !.
mk(N, Q, [T|Ts]) :- thread_create(w(Q), T, []), thread_get_message(Q, ready), M is N-1, mk(M, Q, Ts).
ids([], []).
ids([T|Ts], [I|Is]) :- thread_property(T, system_thread_id(I)), ids(Ts, Is).
stop([]).
stop([T|Ts]) :- thread_send_message(T, stop), thread_join(T), stop(Ts).
% how many ids, how many different ones, and whether the smallest is an OS thread id (32 bits)
c(1, N-U-K) :- message_queue_create(Q), mk(24, Q, Ts), ids(Ts, Is), stop(Ts), message_queue_destroy(Q),
    length(Is, N), sort(Is, S), length(S, U), S = [Min|_], ( Min < 4294967296 -> K = os ; K = other(Min) ).
% every reported id is an OS thread id or 2^32 plus the thread's Prolog id; the list of those that are neither
c(2, Bad) :- message_queue_create(Q), mk(24, Q, Ts), bad(Ts, Bad), stop(Ts), message_queue_destroy(Q).
% `set_thread(self, alias([]))` (upstream b99e09437, after the target): the rows of its tests/thread/test_threads.pl, and main by itself
c(3, A) :- thread_self(Me), thread_create(( set_thread(self, alias([])), thread_self(S),
      ( thread_property(S, alias(A0)) -> true ; A0 = none ), thread_send_message(Me, al(S, A0)) ), _, [alias(su_unalias)]),
    thread_get_message(Me, al(H, A), [timeout(10)]), thread_join(H).
c(4, St) :- thread_self(Me), thread_create(true, _, [alias(su_again), detached(true), at_exit(( set_thread(self, alias([])),
      thread_create(true, N, [alias(su_again)]), thread_send_message(Me, new(N)) ))]),
    thread_get_message(Me, new(N1), [timeout(10)]), thread_join(N1, St).
c(5, _) :- thread_create(thread_get_message(done), Id, [alias(su_other)]),
    call_cleanup(set_thread(Id, alias([])), ( thread_send_message(Id, done), thread_join(Id) )).
c(6, E) :- thread_create(set_thread(main, alias([])), Id, []), thread_join(Id, exception(error(E, _))).
c(7, _) :- set_thread(self, alias([])).
bad([], []).
bad([T|Ts], B) :- thread_property(T, id(Id)), thread_property(T, system_thread_id(I)),
    ( I < 4294967296 -> B = R ; I =:= 4294967296 + Id -> B = R ; B = [Id-I|R] ), bad(Ts, R).
want(1, 24-24-os).
want(2, []).
want(3, none).
want(4, true).
want(5, raised(permission_error(unalias, thread, su_other))).
want(6, permission_error(unalias, thread, main)).
want(7, raised(permission_error(unalias, thread, self))).
chk(N, Out) :- ( catch(c(N, R), error(E, _), R = raised(E)) -> true ; R = false ),
    want(N, W), ( R == W -> Out = ok ; Out = got(R) ).
"""
const _SU_N = 7          # the rows; the live swipl of the target answers the first `_SU_N_LIVE`, rows 3 to 7 are swipl 11.1.3's
const _SU_N_LIVE = 2

function _su_file(extra::String)::String
    f = joinpath(mktempdir(), "s13udp1104.pl")
    write(f, _SU_PROGRAM * join(("t$n(R) :- chk($n, R).\n" for n in 1:_SU_N)) * extra)
    return f
end

function _su_engine()
    gd = LK.PL_global_data{_SU}()
    ld = LK.PL_local_data{_SU}(gd)
    ld.GD = gd
    LK.TLD_set_LD(ld)
    return gd, ld
end

# the first answer of `name/1`: the answer is the atom `ok`
function _su_ok(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(_sus(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_SU, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ok = false
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        ans = lk_answers(ld, (a:a)...)[1]
        ok = kind(ans) === SYM && sym_text(ans) == "ok"
        ok || println(stderr, "  ", name, " answered ", ans)
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ok
end

@testset "S13UDP1104 24 live threads report 24 system_thread_ids, and a thread gives up its alias, as swipl" begin
    gd, ld = _su_engine()
    st, _ = LK.load_file!(gd, ld, _su_file(""))
    @test st === :ok
    for n in 1:_SU_N
        @test _su_ok(gd, ld, "t$n")
    end
end

# DIVERGES (src/pl-thread.jl `_distinct_os_id!`): a thread on the OS thread of a live one reports 2^32 plus its Prolog id; upstream's
# threads are pthreads and never share one. Both records are marked on this task, so they share for certain.
@testset "S13UDP1104 a shared OS thread: the later record reports 2^32 plus its Prolog id" begin
    gd, _ = _su_engine()
    a, b = LK.alloc_thread(gd), LK.alloc_thread(gd)
    LK.set_system_thread_id(a)
    LK.set_system_thread_id(b)
    @test a.tid == b.tid
    LK._distinct_os_id!(gd, b)
    @test b.made_tid == 4294967296 + b.pl_tid
    @test b.tid == a.tid                                            # the OS thread's id itself is kept
end

# the live check: the same program, run by swipl when it is on PATH
if Sys.which("swipl") !== nothing
    @testset "S13UDP1104 the answer is swipl's" begin
        f = _su_file(
            "main :- forall(between(1, $_SU_N_LIVE, N), (chk(N, O), writeq(N-O), nl)).\n"
        )
        out = read(`swipl -q -f none -F none -g main -t halt $f`, String)
        @test split(strip(out), '\n') == ["$n-ok" for n in 1:_SU_N_LIVE]
    end
end
