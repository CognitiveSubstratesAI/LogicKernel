# ORIGINAL: LK-ONLY — rows of a thread-local predicate CALLED from several threads (THR-TL1, the S_THREAD_LOCAL supervisor and the S_VIRGIN thread-local branch, pl-vmi.c:3343-3349 and :3499, pl-wam.c getLocalProcDefinition): the expected values come from swipl 10.1.20 (~/.local/bin/swipl, `swipl -q`, LC_ALL=C), each row naming its probe.
# test/thread/test_thread_local.jl — step THR-TL1 (pl-thread.c localiseDefinition, cleanupLocalDefinitions, sizeof_local_definitions; pl-wam.c
# localDefinition, getLocalProcDefinition; pl-vmi.c S_THREAD_LOCAL; swipl-devel 18168e62).
# WHAT THE SERIES' ROWS tl01-tl08 BECAME ON S02 (the overlap, row by row; D-1478 drops the GET_LD / reload.generation commit 40301fa3f):
#   * tl01 (two threads assert, each sees only its own) and tl02 (a new thread starts empty): KEPT, rows tl01 and tl02 below. s02-r1's rows tl25-tl31 of
#     test/db/test_thread_local_off_swipl.jl run two threads too, but read through `clause/2`, `predicate_property/2` and `'$local_definitions'/2`
#     and never CALL the predicate from the thread (the VM path: the `S_THREAD_LOCAL` supervisor / the `S_VIRGIN` branch). These rows call it.
#   * tl03 (count/size predicates on a live thread): COVERED, test/core_lang/test_thr_rest1_class_a_swipl.jl r06 (count 3, by name and by number, size
#     positive, the failures, main 0 / size fails, then 1).
#   * tl04 (`'$local_definitions'/2` with live threads) and tl05 (the exit frees the copy): COVERED, test/core_lang/test_thr_t14_class_a_swipl.jl
#     (`[main-2,w1-1,w4-3]`, the slots empty after the join) and tl28 of the off file (`[main-1]` after the join).
#   * tl06 (`unify_thread_id` with no record answers `main`): not a thread-local row (pl-thread.c unify_thread_id), not taken here.
#   * tl07 (`sizeof_local_definitions` of a thread that holds a copy): KEPT as tl05 below (test_thr_a3_class_a_swipl.jl asserts only the 0 of a thread
#     that localised nothing).
#   * tl08 (`GET_LD`, `GLOBAL_LD`, `_ld_reload_generation`): VOID since D-1478, commit 40301fa3f is dropped (s02-r1 keeps `gd.reload_generation`).
# The rows (a clause of the program per row, its own predicate, no state shared between rows; `:- thread_local` declares them at load):
#   * tl01 two threads each assert two clauses and read them back by a CALL; the main thread, which asserted none, calls it afterwards: `r([1,11],[2,12],[])`;
#   * tl02 the main thread asserts tl02(99); a new thread calls tl02/1 and sees none; main still has its clause: `r([],[99])`;
#   * tl03 main asserts and calls tl03/1 first (the supervisor is hot); a new thread's call FAILS (an instance without clauses, no existence error), it asserts
#     tl03(5) and sees only that; main keeps tl03(1): `r(yes,no,[5],[1])`;
#   * tl04 two threads alive AT THE SAME TIME each assert one clause, wait for `go`, then call: each sees only its own: `r([1],[2])`;
#   * tl05 (kernel-only, no swipl value: the byte count is the kernel's own) `sizeof_local_definitions` is the sum of `sizeof_predicate` over the copies the
#     calling thread holds, 0 before it localised one, the copy's size after one, the sum of both after a second.
# The probes (swipl 10.1.20, 2026-12-15, `LC_ALL=C swipl -q <program>`, the goals `t_tlNN(R)` printed with `~q`): t_tl01 `r([1,11],[2,12],[])`; t_tl02
# `r([],[99])`; t_tl03 `r(yes,no,[5],[1])`; t_tl04 `r([1],[2])` (two runs, byte-identical). `_TLT_SWIPL` below is those four lines; a live check runs swipl when it is on PATH.
# NOT RUN when written (edit-only): every kernel answer is "UNVERIFIED: the gate decides".
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-wam.jl, src/pl-thread.jl, src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TLT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tlts(x) = lk_sym(_TLT, Symbol(x))

"A term as swipl's `~q` writes it, for the shapes of these rows: integers, atoms, lists, compounds (a variable as `_`)."
function _tlt_show(t::_TLT)::String
    k = kind(t)
    k === VAR && return "_"
    k === SYM && return is_nil(t) ? "[]" : sym_text(t)
    k === GND && return string(lk_value(t))
    h = child(t, 1)
    if !is_nil(h) && sym_text(h) == "[|]" && nchildren(t) == 3
        items = String[]
        cur = t
        while kind(cur) !== SYM && kind(cur) !== VAR && kind(cur) !== GND &&
            !is_nil(child(cur, 1)) && sym_text(child(cur, 1)) == "[|]" && nchildren(cur) == 3
            push!(items, _tlt_show(child(cur, 2)))
            cur = child(cur, 3)
        end
        tail = is_nil(cur) ? "" : "|" * _tlt_show(cur)
        return "[" * join(items, ",") * tail * "]"
    end
    return (is_nil(h) ? "[]" : sym_text(h)) * "(" *
           join([_tlt_show(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

const _TLT_PROGRAM = raw"""
:- thread_local tl01/1, tl02/1, tl03/1, tl04/1, tl05a/1, tl05b/1.
tl01_w(K, Me) :- K2 is K + 10, assertz(tl01(K)), assertz(tl01(K2)), findall(X, tl01(X), L), thread_send_message(Me, got(K, L)).
t_tl01(R) :- thread_self(Me), thread_create(tl01_w(1, Me), A, []), thread_create(tl01_w(2, Me), B, []),
    thread_get_message(got(1, La)), thread_get_message(got(2, Lb)), thread_join(A, _), thread_join(B, _),
    findall(X, tl01(X), Lm), R = r(La, Lb, Lm).
tl02_w(Me) :- findall(X, tl02(X), L), thread_send_message(Me, got(L)).
t_tl02(R) :- assertz(tl02(99)), thread_self(Me), thread_create(tl02_w(Me), A, []),
    thread_get_message(got(Lt)), thread_join(A, _), findall(X, tl02(X), Lm), R = r(Lt, Lm).
tl03_w(Me) :- ( tl03(_) -> T = yes ; T = no ), assertz(tl03(5)), findall(X, tl03(X), L), thread_send_message(Me, got(T, L)).
t_tl03(R) :- assertz(tl03(1)), ( tl03(_) -> M = yes ; M = no ), thread_self(Me), thread_create(tl03_w(Me), A, []),
    thread_get_message(got(T, Lt)), thread_join(A, _), findall(X, tl03(X), Lm), R = r(M, T, Lt, Lm).
tl04_w(K, Me) :- assertz(tl04(K)), thread_send_message(Me, ready(K)), thread_get_message(go), findall(X, tl04(X), L), thread_send_message(Me, got(K, L)).
t_tl04(R) :- thread_self(Me), thread_create(tl04_w(1, Me), A, [alias(tl04a)]), thread_create(tl04_w(2, Me), B, [alias(tl04b)]),
    thread_get_message(ready(1)), thread_get_message(ready(2)), thread_send_message(tl04a, go), thread_send_message(tl04b, go),
    thread_get_message(got(1, La)), thread_get_message(got(2, Lb)), thread_join(A, _), thread_join(B, _), R = r(La, Lb).
t_tl05a(ok) :- assertz(tl05a(1)), assertz(tl05a(2)).
t_tl05b(ok) :- assertz(tl05b(1)).
"""

# swipl 10.1.20's answers (the probes in the header)
const _TLT_SWIPL = [
    "t_tl01 r([1,11],[2,12],[])",
    "t_tl02 r([],[99])",
    "t_tl03 r(yes,no,[5],[1])",
    "t_tl04 r([1],[2])"
]
const _TLT_ROWS = ["t_tl01", "t_tl02", "t_tl03", "t_tl04"]

"A fresh kernel with the program consulted: `(gd, ld)`; the engine is the main thread of this database (`ld.GD`), as the rows tl25-tl29 of the off file."
function _tlt_load()
    f = joinpath(mktempdir(), "tlt.pl")
    write(f, _TLT_PROGRAM)
    gd = LK.PL_global_data{_TLT}()
    ld = LK.PL_local_data{_TLT}(gd)
    ld.GD = gd
    LK.TLD_set_LD(ld)
    st, ball = LK.load_file!(gd, ld, f)
    @assert st === :ok
    return gd, ld
end

"The first answer of `pred(R)` as text (`exception` when it raises, `fails` when it does not succeed, `undefined` without the predicate)."
function _tlt_ask(gd, ld, pred::String)::String
    proc = LK.isCurrentProcedure(sym_key(_tlts(pred)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TLT, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ans = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        _tlt_show(only(lk_answers(ld, (a:a)...)))
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "fails"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ans
end

@testset "tl01-tl04 a thread-local predicate called from several threads: each thread's call reaches its own clauses (swipl probes in the header)" begin
    gd, ld = _tlt_load()
    kl = String[]
    for name in _TLT_ROWS
        push!(kl, name * " " * _tlt_ask(gd, ld, name))
    end
    @test length(kl) == length(_TLT_SWIPL) == 4
    for (k, o) in zip(kl, _TLT_SWIPL)
        k == o || println(stderr, "  ours   ", k, "\n  oracle ", o)
        @test k == o
    end
end

"The thread-local master definition of `name/1`."
function _tlt_def(gd, name::String)
    p = LK.isCurrentProcedure(sym_key(_tlts(name)), 1, LK.MODULE_user(gd))
    @assert p !== nothing
    return p.definition
end

@testset "tl05 (kernel-only) sizeof_local_definitions is the sum of the copies the calling thread holds" begin
    gd, ld = _tlt_load()
    tid = ld.thread_info.pl_tid
    @test ld.thread_local_definitions === nothing
    @test LK.sizeof_local_definitions(ld) == 0                       # nothing localised yet
    @test _tlt_ask(gd, ld, "t_tl05a") == "ok"
    ca = LK.getProcDefinitionForThread(_tlt_def(gd, "tl05a"), tid)
    @test ca !== nothing
    @test ld.thread_local_definitions.next === nothing               # one localised predicate
    @test LK.sizeof_local_definitions(ld) == LK.sizeof_predicate(ca) > 0
    @test _tlt_ask(gd, ld, "t_tl05b") == "ok"
    cb = LK.getProcDefinitionForThread(_tlt_def(gd, "tl05b"), tid)
    @test cb !== nothing && cb !== ca
    @test ld.thread_local_definitions.next !== nothing && ld.thread_local_definitions.next.next === nothing
    @test LK.sizeof_local_definitions(ld) == LK.sizeof_predicate(ca) + LK.sizeof_predicate(cb)
end

@testset "the oracle's lines are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    @test !isempty(_TLT_SWIPL)
    if swipl === nothing
        @info "THR-TL1 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        out = mktempdir() do d
            f = joinpath(d, "tlt.pl")
            write(
                f,
                _TLT_PROGRAM * "run :- forall(member(G, [" * join(_TLT_ROWS, ",") *
                "]), ( call(G, R), format(\"~w ~q~n\", [G, R]) )).\n:- initialization((run, halt)).\n"
            )
            read(
                pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
                String
            )
        end
        @test String.(split(chomp(out), '\n'; keepempty=false)) == _TLT_SWIPL
    end
end
