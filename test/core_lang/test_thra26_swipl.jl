# ORIGINAL: LK-ONLY — the wait-area group of THR-A26 (pl-thread.c at swipl-devel 18168e62: new_wait_area, free_wait_area, free_thread_wait, ensure_wait_area_module, ensure_waiting_for, register_waiting, unregister_waiting, add_wch, add_wait_for_module, thread_wait_preds, unify_modified, wait_filter_satisfied, signal_waiting_thread, updating, signal_waiting_threads, the wakeupThreads macros of pl-thread.h, thread_wait/2, thread_update/2). Expected values of the predicates are taken from swipl 10.1.20 (evidence/THR-A26/probe_wait.pl and probe_wait.out, one process per case): thread_wait(true, []) and thread_wait(true, [modified(M)]) (M = []), `wait_preds([p/1, +q/2, -r/0])`, `db(true)`, `module(M)` and `[bad_option]` succeed; `thread_wait(fail, [timeout(0)])`, `timeout(0.1)` with `retry_every(0.05)` and `timeout(-1)` (even on `true`) fail without an exception; the errors are `uninstantiation_error(foo)` for `modified(foo)`, `type_error(bool, foo)`, `type_error(float, a)` for `retry_every(a)`, `type_error(atom, 1)` for `module(1)`, `type_error(list, foo)` and `instantiation_error` for an option list that is no list, a variable or a partial list, `type_error(predicate_indicator, 1)`, `type_error(integer, a)` for `foo/a`, `type_error(predicate_indicator, p)` for a bare name and `type_error(predicate_indicator, -(p/1))` for `-(-(p/1))`, `permission_error(thread_wait, external_procedure, lists:append/3)`, `permission_error(thread, wait, true)` inside a transaction, `existence_error(message_queue, Q)` from a goal; `thread_update(true, [])` and the options `notify(signal)`, `notify(broadcast)`, `module(M)` succeed, `thread_update(fail, [])` fails, `notify(foo)` raises `domain_error(notify_option, foo)`, `notify(1)` and `module(1)` `type_error(atom, 1)`, an option list `foo` `type_error(list, foo)`; a thread that waits for a flag is woken by `thread_update(assertz(Flag), [notify(broadcast or signal)])`, a wait with `timeout(0.3)` ends false, a goal that becomes true when a message arrives is found by `retry_every(0.05)` alone, and the modified list after a change of `p/1` of `[p/1, q/2]` is `[p/1]`. KNOWN DIFFERENCES (named, not tested): (1) swipl blocks (probe rc=124) in `thread_wait(thread_wait(true, []), [])`, `thread_update(thread_wait(true, []), [])`, `thread_wait(thread_update(true, []), [])` and `thread_update(thread_update(true, []), [])` (cases w28, u12, u13, u14): these are not tested; the `ReentrantLock` of the Julia wait area would not hang on the nested relock. (2) `thread_wait(true, [wait_preds([thread_local_pred/1])])` succeeds in swipl 10.1.20 (case w29); the C code at the pin (pl-thread.c:6360-6399) raises `permission_error(thread_wait, thread_local, PI)`, so that row is hand-written from the C. (3) the predicate generation is the module's (`_wait_def_last_modified`, the definition of this kernel has no `last_modified`): the modified list is `[p/1, q/2]` where swipl answers `[p/1]`; pinned in r05 and r12 and named in the checklist. (4) `wait_preds(foo)` and a partial `wait_preds` list make swipl answer true with the type or instantiation error left pending ("foreign predicate did not clear exception", cases w07 and w31); the rows of r10 that read this are guarded. (5) `throw(oops)` as a goal (w17, u10) is not tested: whether `throw/1` is built in for a database that was not booted is not known here. The producer side (`setLastModifiedPredicate!` calling `wakeupThreads`, THR-A29) has no test row yet (a later step: see evidence/THR-A26/handoff.md), so a waiter on predicate channels alone is tested only through a direct `wakeupThreads` call. NOTHING WAS RUN when this file was written: the expected values are read, not measured.
# allow-new-artifact: THR-A26, the test of thread_wait/2, thread_update/2 and the wait-area group (pl-thread.c)
# test/core_lang/test_thra26_swipl.jl — what THR-A26 added, checked on the code (pin 18168e62; the code is src/pl-thread.jl section THR-A26):
#   * r01 `new_wait_area`, `free_wait_area`, `ensure_wait_area_module`, `ensure_waiting_for`, `free_thread_wait`;
#   * r02 `register_waiting`, `unregister_waiting` (the chain of three threads);
#   * r03 `add_wch` (a copy), `add_wait_for_module`;
#   * r04 `thread_wait_preds` (flags, P_WAITED_FOR, the errors);
#   * r05 `unify_modified` (and the per-predicate generation);
#   * r06 `wait_filter_satisfied`;
#   * r07 `signal_waiting_thread`;
#   * r08 `updating`;
#   * r09 `signal_waiting_threads`, `wakeupThreadsModule`, `wakeupThreads`;
#   * r10 `thread_wait/2` on one task (answers, errors, state afterwards);
#   * r11 `thread_update/2` on one task;
#   * r12 a second engine waits in a task, the first wakes it (`thread_update/2`, the retry slice, the modified list).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
# A row that waits has a deadline of its own (`timeout(10)`) and polls for the waiter's registration with a bounded `timedwait`: a broken wake-up
# shows as a false answer, never as a hang. The second engine runs in an `@async` task of the same Julia thread (cooperative: the waiter holds its
# area's lock until it is inside `wait(cond)`, so the first task's `lock` returns only after that).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — these functions ride the term layer through the goal, option and error terms; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database and an engine with an open foreign frame (as test/core_lang/test_thr_t7_class_a_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# a second engine on the same database
function _engine2(gd)
    ld2 = LK.PL_local_data{_P}(gd)
    ld2.GD = gd
    LK.PL_open_foreign_frame(ld2)
    return ld2
end

# run `f(gd, ld)` with the engine in the calling task's slot, the slot empty again after it
function _run(f)
    gd, ld = _gd_ld()
    LK.TLD_set_LD(ld)
    try
        return f(gd, ld)
    finally
        LK.TLD_set_LD(nothing)
    end
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_a(name::Symbol) = _sym(name)
_a(b::Bool) = _sym(Symbol(b))       # `:true` and `:false` read as the Bool literals
_i(n::Int) = lk_gnd(_P, n)
_f(x::Float64) = lk_gnd(_P, x)
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))
_l(xs::_P...; tail::_P=LK.mk_nil(_P)) =
    foldr((h, t) -> LK.mk_expr(_P, _P[_sym(Symbol("[|]")), h, t]), collect(xs); init=tail)
_nil() = LK.mk_nil(_P)
_pi(name::Symbol, arity::Int) = _c(:/, _a(name), _i(arity))        # Name/Arity
_colon(m::Symbol, x::_P) = LK.mk_expr(_P, _P[_sym(Symbol(":")), _a(m), x])

# a term reference holding the term `x`, and a fresh variable
function _ref(ld, x::_P)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x)
    return t
end
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# the formal part of the pending exception as texts (a symbol as its name, any other child as "<other>"), the exception cleared (nothing: none pending)
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))                  # `instantiation_error` is an atom
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM && !LK.is_blob(c) ? LK.sym_text(c) : "<other>")   # a blob has no text
        end
    end
    LK.PL_clear_exception(ld)
    return out
end
_noexc(ld) = LK.PL_exception(ld, 0) == 0

# the culprit (the last argument of the formal part) of the pending exception, the exception cleared (nothing: none pending)
function _culprit(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    c = LK.child(f, LK.nchildren(f))
    LK.PL_clear_exception(ld)
    return c
end

# a predicate of src/pl-thread.jl on arguments given as term references (copied) or terms: `(true or false, first reference)`
const _CTX = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_put!(ld, dst::Int, x::Int) = LK.PL_put_term(ld, dst, x)
_put!(ld, dst::Int, x::_P) = LK.putSlotValue!(ld, dst + 1, x)
function _call(ld, f, args...)
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    for (i, a) in enumerate(args)
        _put!(ld, t0 + i - 1, a)
    end
    rc = f(ld, t0, n, _CTX)
    @assert rc == LK.FTRUE || rc == LK.FFALSE
    return rc == LK.FTRUE, t0
end
_ans(ld, t::Int) = lk_answer(ld, t)

# the result of `f()`, or the exception it threw (a row whose code path has not run yet must not end the testset)
function _try(f)
    try
        return f()
    catch e
        return e
    end
end

const _WAIT = LK.pl_thread_wait2_va
const _UPDATE = LK.pl_thread_update2_va
const _CREATE1 = LK.pl_message_queue_create1_va
const _SEND2 = LK.pl_thread_send_message2_va

# thread_wait/2 left nothing behind: not registered, no channels, no update in progress, the area's lock free
function _idle(ld, m)
    twf = ld.thread_waiting_for
    return twf !== nothing && twf.registered === nothing && isempty(twf.channels) &&
           twf.updating === nothing && m.wait !== nothing && !islocked(m.wait.mutex)
end

# a waiter: thread_wait(goal, opts) on the engine `ld2`, in a task of its own; the task answers (true or false, the options after the call, no exception pending)
function _spawn_wait(ld2, goal::_P, opts::_P)
    return @async begin
        LK.TLD_set_LD(ld2)
        ok, t0 = _call(ld2, _WAIT, goal, opts)
        (ok, _ans(ld2, t0 + 1), _noexc(ld2))
    end
end

# has the waiter on `ld2` registered in its area? (it holds the area's lock from then on until it is inside `wait`)
_registered(ld2) =
    (twf=ld2.thread_waiting_for; twf !== nothing && twf.registered !== nothing)
_await_registered(ld2) = timedwait(() -> _registered(ld2), 10.0; pollint=0.01) === :ok

@testset "THR-A26 r01 new_wait_area, free_wait_area, ensure_wait_area_module, ensure_waiting_for, free_thread_wait (pl-thread.c:6224-6283)" begin
    gd, ld = _gd_ld()
    wa = LK.new_wait_area()
    @test wa isa LK.thread_wait_area && wa.w_head === nothing && wa.w_tail === nothing
    @test wa.cond.lock === wa.mutex && !islocked(wa.mutex)
    @test LK.free_wait_area(wa) === nothing
    m = LK.MODULE_user(gd)
    @test m.wait === nothing
    @test LK.ensure_wait_area_module(gd, m)
    wa1 = m.wait
    @test wa1 isa LK.thread_wait_area && wa1.w_head === nothing
    @test LK.ensure_wait_area_module(gd, m) && m.wait === wa1                    # made once
    # upstream (pl-thread.c:6254-6269) takes no lock once `module->wait` is set: the L_MISC count stays
    c0 = gd.mutexes[LK.L_MISC + 1].count
    @test LK.ensure_wait_area_module(gd, m) && m.wait === wa1
    @test gd.mutexes[LK.L_MISC + 1].count == c0
    m2 = LK.lookupModule(gd, _sym(:thra26m))
    @test m2 !== m && m2.wait === nothing                                        # each module has its own
    @test LK.ensure_wait_area_module(gd, m2) && m2.wait isa LK.thread_wait_area &&
        m2.wait !== wa1
    # the thread's record
    @test ld.thread_waiting_for === nothing
    @test LK.ensure_waiting_for(ld)
    twf = ld.thread_waiting_for
    @test twf isa LK.thread_wait_for{_P} && isempty(twf.channels) && !twf.signalled
    @test twf.registered === nothing && twf.updating === nothing
    @test LK.ensure_waiting_for(ld) && ld.thread_waiting_for === twf             # made once
    push!(twf.channels, LK.thread_wait_channel{_P}())
    @test LK.free_thread_wait(ld) === nothing
    @test ld.thread_waiting_for === nothing && isempty(twf.channels)
    @test LK.free_thread_wait(ld) === nothing                                    # none: nothing to do
end

@testset "THR-A26 r02 register_waiting, unregister_waiting: a chain of three threads (pl-thread.c:6285-6335)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    LK.ensure_wait_area_module(gd, m)
    wa = m.wait
    engs = [ld, _engine2(gd), _engine2(gd)]
    for e in engs
        LK.ensure_waiting_for(e)
    end
    cells = [LK.register_waiting(gd, m, e) for e in engs]
    @test all(i -> cells[i].ld === engs[i], 1:3)
    @test wa.w_head === cells[1] && wa.w_tail === cells[3]
    @test cells[1].prev === nothing && cells[1].next === cells[2]
    @test cells[2].prev === cells[1] && cells[2].next === cells[3]
    @test cells[3].prev === cells[2] && cells[3].next === nothing
    @test all(i -> engs[i].thread_waiting_for.registered === cells[i], 1:3)
    # registering again gives the same cell and does not touch the chain
    @test LK.register_waiting(gd, m, engs[2]) === cells[2]
    @test wa.w_head === cells[1] && wa.w_tail === cells[3] && cells[1].next === cells[2]
    # the middle one leaves
    LK.unregister_waiting(gd, m, engs[2])
    @test engs[2].thread_waiting_for.registered === nothing
    @test cells[1].next === cells[3] && cells[3].prev === cells[1]
    @test wa.w_head === cells[1] && wa.w_tail === cells[3]
    # the head leaves
    LK.unregister_waiting(gd, m, engs[1])
    @test wa.w_head === cells[3] && wa.w_tail === cells[3] && cells[3].prev === nothing
    # a thread that is not registered: nothing happens
    LK.unregister_waiting(gd, m, engs[1])
    @test wa.w_head === cells[3] && wa.w_tail === cells[3]
    # the last one leaves: the chain is empty
    LK.unregister_waiting(gd, m, engs[3])
    @test wa.w_head === nothing && wa.w_tail === nothing
    # a new registration makes a new cell, at the head of the empty chain; then the tail leaves
    c1 = LK.register_waiting(gd, m, engs[1])
    c2 = LK.register_waiting(gd, m, engs[2])
    @test c1 !== cells[1] && wa.w_head === c1 && wa.w_tail === c2
    LK.unregister_waiting(gd, m, engs[2])
    @test wa.w_head === c1 && wa.w_tail === c1 && c1.next === nothing
    LK.unregister_waiting(gd, m, engs[1])
    @test wa.w_head === nothing && wa.w_tail === nothing
end

@testset "THR-A26 r03 add_wch copies the channel, add_wait_for_module (pl-thread.c:6338-6358)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    LK.ensure_waiting_for(ld)
    chs = ld.thread_waiting_for.channels
    wch = LK.thread_wait_channel{_P}()
    wch.signalled = true
    wch.type = LK.TWF_MODULE
    wch.flags = UInt32(3)
    wch.generation = LK.gen_t(7)
    wch.obj = m
    @test LK.add_wch(ld, wch)
    @test !wch.signalled                                                         # reset before the copy is made
    @test length(chs) == 1 && chs[1] !== wch
    @test chs[1].type == LK.TWF_MODULE && !chs[1].signalled && chs[1].flags == UInt32(3)
    @test chs[1].generation == LK.gen_t(7) && chs[1].obj === m
    wch.flags = UInt32(1)                                                        # a later change is not seen
    wch.signalled = true
    @test chs[1].flags == UInt32(3) && !chs[1].signalled
    # the channel of a module
    m2 = LK.lookupModule(gd, _sym(:thra26m))
    m2.last_modified = LK.gen_t(9)
    @test (m2.flags & LK.M_WAITED_FOR) == 0
    @test LK.add_wait_for_module(ld, m2)
    @test (m2.flags & LK.M_WAITED_FOR) != 0
    @test (m.flags & LK.M_WAITED_FOR) == 0
    @test length(chs) == 2
    @test chs[2].type == LK.TWF_MODULE && chs[2].obj === m2 &&
        chs[2].generation == LK.gen_t(9) && !chs[2].signalled
end

# a procedure's definition in the module `m`
_def(gd, name::Symbol, arity::Int, m) =
    LK.lookupBodyProcedure(gd, _sym(name), arity, m).definition

@testset "THR-A26 r04 thread_wait_preds: flags, P_WAITED_FOR and the errors (pl-thread.c:6360-6399; swipl w05, w08, w14, w15, w24, w26, w30, w32)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    LK.ensure_waiting_for(ld)
    chs = ld.thread_waiting_for.channels
    # `[p/1, +q/2, -r/0]`: both, assert only, retract only
    preds = _l(_pi(:thra26_p, 1), _c(:+, _pi(:thra26_q, 2)), _c(:-, _pi(:thra26_r, 0)))
    @test LK.thread_wait_preds(gd, ld, m, _ref(ld, preds))
    @test _noexc(ld) && length(chs) == 3
    @test all(c -> c.type == LK.TWF_PREDICATE && !c.signalled, chs)
    @test [c.flags for c in chs] ==
        [LK.TWF_ASSERT | LK.TWF_RETRACT, LK.TWF_ASSERT, LK.TWF_RETRACT]
    defs = [_def(gd, :thra26_p, 1, m), _def(gd, :thra26_q, 2, m), _def(gd, :thra26_r, 0, m)]
    @test all(i -> chs[i].obj === defs[i], 1:3)
    @test all(d -> (d.flags & LK.P_WAITED_FOR) != 0, defs)
    @test all(i -> chs[i].generation == defs[i].last_modified, 1:3)               # the predicate's own generation (THR-A29)
    # `[]` and `[+p/1]`: nothing, one channel (swipl w30, w32)
    empty!(chs)
    @test LK.thread_wait_preds(gd, ld, m, _ref(ld, _nil())) && isempty(chs) && _noexc(ld)
    @test LK.thread_wait_preds(gd, ld, m, _ref(ld, _l(_c(:+, _pi(:thra26_p, 1))))) &&
        length(chs) == 1
    @test chs[1].flags == LK.TWF_ASSERT
    @test LK.thread_wait_preds(
        gd, ld, m, _ref(ld, _l(_c(:+, _pi(:thra26_p, 1)), _c(:-, _pi(:thra26_p, 1))))
    ) # swipl w25: true
    @test length(chs) == 3 && chs[2].obj === chs[3].obj && chs[2].flags == LK.TWF_ASSERT &&
        chs[3].flags == LK.TWF_RETRACT
    # a predicate of another module: permission_error (swipl w08)
    empty!(chs)
    lp = _colon(:lists, _pi(:append, 3))                                         # lists:append/3 is lists:(append/3): `:` is 600, `/` 400 (op table)
    @test !LK.thread_wait_preds(gd, ld, m, _ref(ld, _l(lp)))
    @test _formal(ld) ==
        ["permission_error", "thread_wait", "external_procedure", "<other>"]
    @test isempty(chs)
    # a thread_local predicate: permission_error. HAND-WRITTEN from pl-thread.c:6384-6392: swipl 10.1.20 answers true (case w29), see the header.
    tl = _def(gd, :thra26_tl, 1, m)
    tl.flags |= LK.P_THREAD_LOCAL
    @test !LK.thread_wait_preds(gd, ld, m, _ref(ld, _l(_pi(:thra26_tl, 1))))
    @test _formal(ld) == ["permission_error", "thread_wait", "thread_local", "<other>"]
    @test isempty(chs) && (tl.flags & LK.P_WAITED_FOR) == 0
    # the culprit is the entry that was refused (`head`), not the list of entries (`preds`), after an entry that was taken
    @test !LK.thread_wait_preds(
        gd, ld, m, _ref(ld, _l(_pi(:thra26_p, 1), _pi(:thra26_tl, 1), _pi(:thra26_q, 2)))
    )
    @test length(chs) == 1                                                       # `p/1` only: the loop ends at the error
    culprit = _culprit(ld)
    @test culprit !== nothing && lk_eq(culprit, _pi(:thra26_tl, 1))
    empty!(chs)
    # the type errors
    for (bad, want) in (
        (_i(1), ["type_error", "predicate_indicator", "<other>"]),               # w14
        (_c(:/, _a(:foo), _a(:a)), ["type_error", "integer", "a"]),              # w15
        (_a(:thra26_p), ["type_error", "predicate_indicator", "thra26_p"]),      # w24
        (
            _c(:-, _c(:-, _pi(:thra26_p, 1))),
            ["type_error", "predicate_indicator", "<other>"]
        )   # w26
    )
        @test !LK.thread_wait_preds(gd, ld, m, _ref(ld, _l(bad)))
        @test _formal(ld) == want
        @test isempty(chs)
    end
end

@testset "THR-A26 r05 unify_modified, and the per-predicate generation (pl-thread.c:6402-6425; swipl w04, e05)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    # no record: []
    t = _ref_var(ld)
    @test LK.unify_modified(gd, ld, t) && lk_eq(_ans(ld, t), _nil())
    LK.ensure_waiting_for(ld)
    t = _ref_var(ld)
    @test LK.unify_modified(gd, ld, t) && lk_eq(_ans(ld, t), _nil())             # a record without channels
    chs = ld.thread_waiting_for.channels
    LK.add_wait_for_module(ld, m)                                                # a module channel is never listed
    @test LK.thread_wait_preds(
        gd, ld, m, _ref(ld, _l(_pi(:thra26_p, 1), _pi(:thra26_q, 2)))
    )
    @test length(chs) == 3
    t = _ref_var(ld)
    @test LK.unify_modified(gd, ld, t) && lk_eq(_ans(ld, t), _nil())             # nothing changed
    # a channel whose generation is old is listed, one that is current is not (the compare is per channel)
    defp = _def(gd, :thra26_p, 1, m)
    defq = _def(gd, :thra26_q, 2, m)
    defp.last_modified += 1
    chs[3].generation = defq.last_modified
    t = _ref_var(ld)
    @test LK.unify_modified(gd, ld, t) && lk_eq(_ans(ld, t), _l(_pi(:thra26_p, 1)))
    # the list is unified, not made: a term that does not match fails
    @test !LK.unify_modified(gd, ld, _ref(ld, _l(_a(:x))))
    # the generation is per predicate (THR-A29; swipl case e05): a change of one predicate lists only it, a change of the MODULE's generation lists none
    m.last_modified += 1
    t = _ref_var(ld)
    @test LK.unify_modified(gd, ld, t) && lk_eq(_ans(ld, t), _l(_pi(:thra26_p, 1)))
    defq.last_modified += 1
    t = _ref_var(ld)
    @test LK.unify_modified(gd, ld, t) &&
        lk_eq(_ans(ld, t), _l(_pi(:thra26_p, 1), _pi(:thra26_q, 2)))
    @test LK._wait_def_last_modified(gd, defq) == defq.last_modified
end

@testset "THR-A26 r06 wait_filter_satisfied (pl-thread.c:6541-6550)" begin
    gd, ld = _gd_ld()
    LK.ensure_waiting_for(ld)
    twf = ld.thread_waiting_for
    @test !LK.wait_filter_satisfied(ld) && !twf.signalled
    twf.signalled = true
    @test LK.wait_filter_satisfied(ld)                                           # read, and cleared
    @test !twf.signalled
    @test !LK.wait_filter_satisfied(ld)
end

# a waiting engine of the module `m` with the channels `chans`, registered in `m`'s area
function _waiting_engine(gd, m, chans...)
    e = _engine2(gd)
    LK.ensure_waiting_for(e)
    append!(e.thread_waiting_for.channels, chans)
    LK.register_waiting(gd, m, e)
    return e
end
_chan(type, obj, flags=UInt32(0)) =
    LK.thread_wait_channel{_P}(type, false, UInt32(flags), LK.gen_t(0), obj)

@testset "THR-A26 r07 signal_waiting_thread (pl-thread.c:6552-6612)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    m2 = LK.lookupModule(gd, _sym(:thra26m))
    def = _def(gd, :thra26_p, 1, m)
    def2 = _def(gd, :thra26_p, 1, m2)
    e = _engine2(gd)
    LK.ensure_waiting_for(e)
    twf = e.thread_waiting_for
    mk() = (empty!(twf.channels);
        append!(
            twf.channels,
            [
                _chan(LK.TWF_DB, nothing),
                _chan(LK.TWF_MODULE, m),
                _chan(LK.TWF_PREDICATE, def, LK.TWF_ASSERT)
            ]
        );
        twf.signalled=false)
    sig() = [c.signalled for c in twf.channels]
    # a retract of the predicate hits the db channel and the module channel, not the assert-only predicate channel
    mk()
    @test LK.signal_waiting_thread(gd, e, _chan(LK.TWF_PREDICATE, def, LK.TWF_RETRACT)) == 2
    @test sig() == [true, true, false] && twf.signalled
    # an assert of it hits all three
    mk()
    @test LK.signal_waiting_thread(gd, e, _chan(LK.TWF_PREDICATE, def, LK.TWF_ASSERT)) == 3
    @test sig() == [true, true, true] && twf.signalled
    # a predicate of another module: the db channel only
    mk()
    @test LK.signal_waiting_thread(gd, e, _chan(LK.TWF_PREDICATE, def2, LK.TWF_ASSERT)) == 1
    @test sig() == [true, false, false] && twf.signalled
    # a module: the db channel and its module channel; a predicate channel needs a predicate
    mk()
    @test LK.signal_waiting_thread(gd, e, _chan(LK.TWF_MODULE, m)) == 2
    @test sig() == [true, true, false]
    mk()
    @test LK.signal_waiting_thread(gd, e, _chan(LK.TWF_MODULE, m2)) == 1
    @test sig() == [true, false, false]
    # an already signalled thread is left alone
    mk()
    twf.signalled = true
    @test LK.signal_waiting_thread(gd, e, _chan(LK.TWF_MODULE, m)) == 0
    @test sig() == [false, false, false]
    # a thread in a transaction is left alone
    mk()
    e.transaction.generation = LK.gen_t(1)
    @test LK.signal_waiting_thread(gd, e, _chan(LK.TWF_MODULE, m)) == 0
    @test sig() == [false, false, false] && !twf.signalled
    e.transaction.generation = LK.gen_t(0)
    # a thread without a record
    @test LK.signal_waiting_thread(gd, ld, _chan(LK.TWF_MODULE, m)) == 0
    # a thread with no channel that is hit: not signalled
    empty!(twf.channels)
    push!(twf.channels, _chan(LK.TWF_MODULE, m2))
    @test LK.signal_waiting_thread(gd, e, _chan(LK.TWF_MODULE, m)) == 0 && !twf.signalled
    # the channel type of a change must be a predicate or a module (upstream asserts)
    mk()
    @test_throws ErrorException LK.signal_waiting_thread(gd, e, _chan(LK.TWF_DB, nothing))
end

@testset "THR-A26 r08 updating (pl-thread.c:6622-6634)" begin
    gd, ld = _gd_ld()
    m1 = LK.MODULE_user(gd)
    m2 = LK.lookupModule(gd, _sym(:thra26m))
    m3 = LK.lookupModule(gd, _sym(:thra26n))
    @test !LK.updating(ld, m1)                                                   # no record
    LK.ensure_waiting_for(ld)
    @test !LK.updating(ld, m1)                                                   # no cell
    twf = ld.thread_waiting_for
    twf.updating = LK.module_cell{_P}(m1, nothing)
    twf.updating = LK.module_cell{_P}(m2, twf.updating)
    @test LK.updating(ld, m2) && LK.updating(ld, m1)                             # the whole chain is searched
    @test !LK.updating(ld, m3)
    twf.updating = twf.updating.prev
    @test !LK.updating(ld, m2) && LK.updating(ld, m1)
end

@testset "THR-A26 r09 signal_waiting_threads, wakeupThreadsModule, wakeupThreads (pl-thread.c:6637-6659, pl-thread.h:477-503)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    def = _def(gd, :thra26_p, 1, m)
    # no wait area, or no waiter: nothing happens
    @test LK.wakeupThreadsModule(ld, m) === nothing
    @test LK.wakeupThreads(gd, ld, def, LK.TWF_ASSERT) === nothing
    LK.ensure_wait_area_module(gd, m)
    @test LK.wakeupThreadsModule(ld, m) === nothing && !islocked(m.wait.mutex)
    # two waiters: the first on the module, the second on the predicate (assert only)
    e1 = _waiting_engine(gd, m, _chan(LK.TWF_MODULE, m))
    e2 = _waiting_engine(gd, m, _chan(LK.TWF_PREDICATE, def, LK.TWF_ASSERT))
    sg(e) = e.thread_waiting_for.signalled
    wch = _chan(LK.TWF_MODULE, m)
    @test LK.signal_waiting_threads(ld, m, wch) == 1                             # the module change reaches the module channel only
    @test sg(e1) && !sg(e2) && !islocked(m.wait.mutex)
    e1.thread_waiting_for.signalled = false
    @test LK.wakeupThreadsModule(ld, m) === nothing
    @test sg(e1) && !sg(e2) && !islocked(m.wait.mutex)
    e1.thread_waiting_for.signalled = false
    # a retract of the predicate: the module waiter only; an assert: both
    @test LK.wakeupThreads(gd, ld, def, LK.TWF_RETRACT) === nothing
    @test sg(e1) && !sg(e2)
    e1.thread_waiting_for.signalled = false
    @test LK.wakeupThreads(gd, ld, def, LK.TWF_ASSERT) === nothing
    @test sg(e1) && sg(e2) && !islocked(m.wait.mutex)
    e1.thread_waiting_for.signalled = false
    e2.thread_waiting_for.signalled = false
    # the caller is updating this module: nobody is signalled (upstream returns 0 before the lock)
    LK.ensure_waiting_for(ld)
    ld.thread_waiting_for.updating = LK.module_cell{_P}(m, nothing)
    @test LK.signal_waiting_threads(ld, m, _chan(LK.TWF_MODULE, m)) == 0
    @test !sg(e1) && !sg(e2)
    ld.thread_waiting_for.updating = nothing
    # the caller is registered in this module (so it holds the area's lock, as thread_wait/2 does): the lock is not taken again and stays held
    LK.register_waiting(gd, m, ld)
    lock(m.wait.mutex)
    try
        @test LK.signal_waiting_threads(ld, m, _chan(LK.TWF_MODULE, m)) == 1     # e1 only: e2 waits on a predicate channel, which a module change does not hit
    finally
        unlock(m.wait.mutex)
    end
end

@testset "THR-A26 r09b signal_waiting_threads by a registered caller on ANOTHER module (risk spot 6 of the handoff)" begin
    # The caller is registered in the area of `m` (so it does not lock) but changes `m2`; the broadcast of `m2`'s area then needs `m2`'s lock, which nobody holds.
    # `notify` of a `Threads.Condition` throws a ConcurrencyViolationError when its lock is not held. Expected by this row: the call answers the count. If
    # it throws, that is the finding: take `m2.wait.mutex` always (the lock is reentrant) and name it a DIVERGES.
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    m2 = LK.lookupModule(gd, _sym(:thra26m))
    LK.ensure_wait_area_module(gd, m)
    LK.ensure_wait_area_module(gd, m2)
    e = _waiting_engine(gd, m2, _chan(LK.TWF_MODULE, m2))
    LK.ensure_waiting_for(ld)
    LK.register_waiting(gd, m, ld)
    r = _try(() -> LK.signal_waiting_threads(ld, m2, _chan(LK.TWF_MODULE, m2)))
    @test r == 1
    @test e.thread_waiting_for.signalled
    # another thread holds the lock of `m2`'s area: the caller waits for it (the C of 10.1.21: `locked != m`)
    e.thread_waiting_for.signalled = false
    mx = m2.wait.mutex
    held = Base.Event()
    go = Base.Event()
    owner = Threads.@spawn begin
        lock(mx)
        notify(held)
        wait(go)
        unlock(mx)
        true
    end
    wait(held)
    waker = Threads.@spawn LK.signal_waiting_threads(ld, m2, _chan(LK.TWF_MODULE, m2))
    @test timedwait(() -> istaskdone(waker), 0.5) === :timed_out
    notify(go)
    @test fetch(owner) && fetch(waker) == 1 && e.thread_waiting_for.signalled
    # `_cv_wake` with the lock held elsewhere: the waiter wakes once the lock is free
    # (the broadcast that follows the call above may come after the waiter began: the waiter goes on only once `open` is set)
    woken = Ref(false)
    open = Ref(false)
    waiter = Threads.@spawn begin
        lock(mx)
        try
            while !open[]
                wait(m2.wait.cond)
            end
            woken[] = true
        finally
            unlock(mx)
        end
    end
    @test timedwait(() -> !isempty(m2.wait.cond.waitq), 30.0) === :ok
    lock(mx)
    open[] = true
    other = Threads.@spawn LK._cv_wake(m2.wait.cond, false)
    @test timedwait(() -> istaskdone(other), 30.0) === :ok
    unlock(mx)
    @test timedwait(() -> istaskdone(waiter), 30.0) === :ok
    @test woken[]
end

@testset "S13DIVTHR3 thread_update/2 by a registered caller on another module wakes it (pl-thread.c:6668-6725)" begin
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        m2 = LK.lookupModule(gd, _sym(:thra26m))
        LK.ensure_wait_area_module(gd, m)
        LK.ensure_waiting_for(ld)
        LK.register_waiting(gd, m, ld)
        opts = _l(_c(:module, _a(:thra26m)))
        ok, _ = _call(ld, _UPDATE, _a(:true), opts)
        @test ok && _noexc(ld)
        ok, _ = _call(
            ld, _UPDATE, _a(:true), _l(_c(:notify, _a(:signal)), _c(:module, _a(:thra26m)))
        )
        @test ok && _noexc(ld)
        LK.unregister_waiting(gd, m, ld)
        @test m2.wait !== nothing && !islocked(m2.wait.mutex)
    end
end

@testset "THR-A26 r10 thread_wait/2 on one task: answers, errors, state afterwards (pl-thread.c:6445-6540; swipl w01-w27)" begin
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        tmo0 = _c(:timeout, _i(0))
        # a goal that is true: at once, with every option (swipl w01, w04, w05, w09 shape, w10, w23, w25)
        for opts in (
            _nil(), _l(_c(:db, _a(:true))), _l(_a(:bad_option)), _l(tmo0),
            _l(_c(:retry_every, _f(0.5))),
            _l(
                _c(
                    :wait_preds,
                    _l(
                        _pi(:thra26_p, 1),
                        _c(:+, _pi(:thra26_q, 2)),
                        _c(:-, _pi(:thra26_r, 0))
                    )
                )
            ),
            _l(_c(:wait_preds, _l(_c(:+, _pi(:thra26_p, 1)), _c(:-, _pi(:thra26_p, 1))))),
            _l(_c(:wait_preds, _nil()))
        )
            ok, _ = _call(ld, _WAIT, _a(:true), opts)
            @test ok && _noexc(ld) && _idle(ld, m)
        end
        # modified(M): [] when nothing changed (swipl w04, w05)
        ok, t0 = _call(ld, _WAIT, _a(:true), _l(_c(:modified, _v())))
        @test ok && lk_eq(_ans(ld, t0 + 1), _l(_c(:modified, _nil()))) && _idle(ld, m)
        ok, t0 = _call(
            ld,
            _WAIT,
            _a(:true),
            _l(
                _c(:wait_preds, _l(_pi(:thra26_p, 1), _c(:+, _pi(:thra26_q, 2)))),
                _c(:modified, _v())
            )
        )
        @test ok && lk_eq(
            _ans(ld, t0 + 1),
            _l(
                _c(:wait_preds, _l(_pi(:thra26_p, 1), _c(:+, _pi(:thra26_q, 2)))),
                _c(:modified, _nil())
            )
        )
        @test (_def(gd, :thra26_p, 1, m).flags & LK.P_WAITED_FOR) != 0 && _idle(ld, m)
        # a goal that is false, with timeout(0): false, no exception (swipl w02)
        ok, _ = _call(ld, _WAIT, _a(:fail), _l(tmo0))
        @test !ok && _noexc(ld) && _idle(ld, m)
        # a deadline that the retry slice does not reach: false after the timeout (swipl w03, e03)
        t = time_ns()
        ok, _ = _call(
            ld, _WAIT, _a(:fail), _l(_c(:timeout, _f(0.1)), _c(:retry_every, _f(0.05)))
        )
        el = (time_ns() - t) / 1.0e9
        @test !ok && _noexc(ld) && _idle(ld, m) && 0.09 <= el < 5.0
        t = time_ns()
        ok, _ = _call(
            ld, _WAIT, _a(:fail), _l(_c(:timeout, _f(0.2)), _c(:retry_every, _f(30.0)))
        )
        el = (time_ns() - t) / 1.0e9
        @test !ok && _noexc(ld) && _idle(ld, m) && 0.19 <= el < 5.0               # the deadline cuts the 30 s slice
        # a negative timeout fails before the goal is run (swipl w21: false even for `true`)
        ok, _ = _call(ld, _WAIT, _a(:true), _l(_c(:timeout, _i(-1))))
        @test !ok && _noexc(ld)
        # the module option: its own area (swipl w09)
        @test LK.lookupModule(gd, _sym(:thra26m)).wait === nothing
        ok, _ = _call(ld, _WAIT, _a(:fail), _l(tmo0, _c(:module, _a(:thra26m))))
        @test !ok && _noexc(ld)
        m2 = LK.lookupModule(gd, _sym(:thra26m))
        @test m2.wait isa LK.thread_wait_area && !islocked(m2.wait.mutex) &&
            ld.thread_waiting_for.registered === nothing
        # the option errors (swipl w06, w11, w12, w13, w19, w20, w22)
        for (opts, want) in (
            (_l(_c(:modified, _a(:foo))), ["uninstantiation_error", "foo"]),                  # w06
            (_l(_c(:db, _a(:foo))), ["type_error", "bool", "foo"]),                           # w11
            (_l(_c(:retry_every, _a(:a))), ["type_error", "float", "a"]),                     # w12
            (_l(_c(:module, _i(1))), ["type_error", "atom", "<other>"]),                      # w13
            (_a(:foo), ["type_error", "list", "foo"]),                                        # w19
            (_v(), ["instantiation_error"]),                                                  # w20
            (_l(tmo0; tail=_v()), ["instantiation_error"])                                 # w22
        )
            ok, _ = _call(ld, _WAIT, _a(:true), opts)
            @test !ok && _formal(ld) == want
        end
        # the bad predicate indicators are r04's; through thread_wait/2 they leave the thread idle (swipl w14, w15, w24, w26)
        for (bad, want) in (
            (_i(1), ["type_error", "predicate_indicator", "<other>"]),
            (_a(:thra26_p), ["type_error", "predicate_indicator", "thra26_p"]),
            (
                _c(:-, _c(:-, _pi(:thra26_p, 1))),
                ["type_error", "predicate_indicator", "<other>"]
            )
        )
            ok, _ = _call(ld, _WAIT, _a(:true), _l(_c(:wait_preds, _l(bad))))
            @test !ok && _formal(ld) == want && _idle(ld, m)
        end
        ok, _ = _call(
            ld,
            _WAIT,
            _a(:true),
            _l(_c(:wait_preds, _l(_colon(:lists, _pi(:append, 3)))))
        )
        @test !ok &&
            _formal(ld) ==
            ["permission_error", "thread_wait", "external_procedure", "<other>"] &&
            _idle(ld, m)   # w08
        # an exception of the goal ends the wait and is passed on (swipl g01), the thread stays idle
        q = _c(:thread_peek_message, _a(:thra26_nosuchq), _a(:x))
        ok, _ = _call(ld, _WAIT, q, _l(tmo0))
        @test !ok &&
            _formal(ld) == ["existence_error", "message_queue", "thra26_nosuchq"] &&
            _idle(ld, m)
        # an undefined procedure as the goal (swipl w16): the same pending error kind; the exact term is the kernel's
        ok, _ = _call(ld, _WAIT, _a(:nosuch_thra26), _l(tmo0))
        f = _formal(ld)
        @test !ok && f !== nothing && length(f) >= 2 &&
            f[1:2] == ["existence_error", "procedure"] && _idle(ld, m)
        # an unbound goal (swipl w18)
        r = _try(() -> _call(ld, _WAIT, _v(), _l(tmo0)))
        @test r isa Tuple
        if r isa Tuple
            @test !r[1] && _formal(ld) == ["instantiation_error"] && _idle(ld, m)
        end
    end
end

@testset "THR-A26 r10b thread_wait/2: in a transaction, recursive call (pl-thread.c:6477-6490; swipl w27)" begin
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        # in a transaction: permission_error(thread, wait, Goal) (swipl w27: context thread_wait/2, 'in transaction'); the record is not made yet
        ld.transaction.generation = LK.gen_t(1)
        ok, _ = _call(ld, _WAIT, _a(:true), _nil())
        @test !ok && _formal(ld) == ["permission_error", "thread", "wait", "true"]
        @test ld.thread_waiting_for === nothing && m.wait === nothing
        ld.transaction.generation = LK.gen_t(0)
        # a recursive call: hand-written (swipl blocks on the nested call, w28). The pending registration is left as it was.
        LK.ensure_waiting_for(ld)
        cell = LK.thread_dcell(ld, nothing, nothing)
        ld.thread_waiting_for.registered = cell
        ok, _ = _call(ld, _WAIT, _a(:true), _nil())
        @test !ok && _formal(ld) == ["permission_error", "thread", "wait", "true"]
        @test ld.thread_waiting_for.registered === cell
        ld.thread_waiting_for.registered = nothing
        ok, _ = _call(ld, _WAIT, _a(:true), _nil())
        @test ok && _idle(ld, m)
    end
end

@testset "THR-A26 r10c thread_wait/2: a wait_preds that is no list answers true with the error pending (swipl w07, w31; guarded)" begin
    _run() do gd, ld
        # upstream: `thread_wait_preds` ends its loop with the type or instantiation error raised by PL_get_list_ex and answers true; thread_wait/2 goes on
        # (swipl: "foreign predicate did not clear exception"). The Julia answer on a pending exception reaches `callProlog`; if that asserts, it is a
        # finding of the faithful port (report it), the guard keeps the other rows of this testset alive.
        for (bad, want) in (
            (_a(:foo), ["type_error", "list", "foo"]),
            (_l(_pi(:thra26_p, 1); tail=_v()), ["instantiation_error"])
        )
            r = _try(() -> _call(ld, _WAIT, _a(:true), _l(_c(:wait_preds, bad))))
            @test r isa Tuple
            if r isa Tuple
                @test r[1]
                f = _formal(ld)
                @test f == want
            end
            LK.PL_clear_exception(ld)
        end
        @test _idle(ld, LK.MODULE_user(gd))
    end
end

@testset "THR-A26 r11 thread_update/2 on one task (pl-thread.c:6663-6725; swipl u01-u11, u15, g02)" begin
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        for opts in (
            _nil(),
            _l(_c(:notify, _a(:signal))),
            _l(_c(:notify, _a(:broadcast))),
            _l(_c(:module, _a(:thra26m)))
        )
            ok, _ = _call(ld, _UPDATE, _a(:true), opts)
            @test ok && _noexc(ld)
        end
        @test LK.lookupModule(gd, _sym(:thra26m)).wait isa LK.thread_wait_area                # the module option names the module
        @test m.wait isa LK.thread_wait_area
        twf = ld.thread_waiting_for
        @test twf !== nothing && twf.updating === nothing && twf.registered === nothing
        @test !islocked(m.wait.mutex) &&
            !islocked(LK.lookupModule(gd, _sym(:thra26m)).wait.mutex)
        ok, _ = _call(ld, _UPDATE, _a(:fail), _nil())                                          # u02
        @test !ok && _noexc(ld) && twf.updating === nothing && !islocked(m.wait.mutex)
        # the option errors
        for (opts, want) in (
            (_l(_c(:notify, _a(:foo))), ["domain_error", "notify_option", "foo"]),             # u05
            (_l(_c(:notify, _i(1))), ["type_error", "atom", "<other>"]),                       # u07
            (_a(:foo), ["type_error", "list", "foo"]),                                         # u08
            (_v(), ["instantiation_error"]),                                                   # u09
            (_l(_c(:module, _i(1))), ["type_error", "atom", "<other>"])                       # u15
        )
            ok, _ = _call(ld, _UPDATE, _a(:true), opts)
            @test !ok && _formal(ld) == want
        end
        # an exception of the goal is passed on, and the update leaves no cell and no lock behind (swipl g02)
        q = _c(:thread_peek_message, _a(:thra26_nosuchq), _a(:x))
        ok, _ = _call(ld, _UPDATE, q, _nil())
        @test !ok && _formal(ld) == ["existence_error", "message_queue", "thra26_nosuchq"]
        @test twf.updating === nothing && !islocked(m.wait.mutex)
        # an unbound goal (swipl u11)
        r = _try(() -> _call(ld, _UPDATE, _v(), _nil()))
        @test r isa Tuple
        if r isa Tuple
            @test !r[1] && _formal(ld) == ["instantiation_error"] &&
                twf.updating === nothing && !islocked(m.wait.mutex)
        end
        # a successful update when nobody waits: the cell is gone again (the cell during the goal is checked on `updating` in r08/r09)
        ok, _ = _call(ld, _UPDATE, _a(:true), _nil())
        @test ok && twf.updating === nothing
    end
end

@testset "THR-A26 r12 a second engine waits, thread_update/2 of the first wakes it (swipl e01, e02)" for notify in
                                                                                                         (
    :broadcast, :signal
)
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        ld2 = _engine2(gd)
        ok, _ = _call(ld, _CREATE1, _a(:thra26_q))
        @test ok
        # the goal becomes true when the message `go` is in the queue; the slice is 30 s and the deadline 10 s: only the wake-up can make it true
        goal = _c(:thread_peek_message, _a(:thra26_q), _a(:go))
        opts = _l(_c(:retry_every, _f(30.0)), _c(:timeout, _f(10.0)))
        task = _spawn_wait(ld2, goal, opts)
        @test _await_registered(ld2)
        LK.TLD_set_LD(ld)                                                        # in case a task shares the slot of its parent
        @test !istaskdone(task)
        t = time_ns()
        ok, _ = _call(
            ld,
            _UPDATE,
            _c(:thread_send_message, _a(:thra26_q), _a(:go)),
            _l(_c(:notify, _a(notify)))
        )
        @test ok
        res = fetch(task)
        @test res[1] && res[3]                                                   # true: woken, not timed out
        @test (time_ns() - t) / 1.0e9 < 8.0
        @test _idle(ld2, m)
        @test _idle(ld, m)
    end
end

# The wake-up BEFORE the goal (`wakeupThreadsModule`) wakes every waiter that is not signalled yet, and the waiter needs the area's lock, which `thread_update/2` holds
# while the goal runs: so in r12 the waiter is woken whatever the broadcast after the goal does. Here the waiter is flagged `signalled` by hand (as a producer that
# signalled it without a wake-up would leave it), so the first wake finds it signalled, skips it and does not notify (`signal_waiting_threads`: `done == 0`): only the
# `cv_broadcast`/`cv_signal` after a goal that succeeded (pl-thread.c:6711-6716) wakes it, and it then finds its goal true.
@testset "THR-A26 r12e only the notify after a goal that succeeded wakes a flagged waiter" begin
    for notify in (:broadcast, :signal)
        _run() do gd, ld
            m = LK.MODULE_user(gd)
            ld2 = _engine2(gd)
            ok, _ = _call(ld, _CREATE1, _a(:thra26_q))
            @test ok
            goal = _c(:thread_peek_message, _a(:thra26_q), _a(:go))
            opts = _l(_c(:retry_every, _f(30.0)), _c(:timeout, _f(10.0)))
            task = _spawn_wait(ld2, goal, opts)
            @test _await_registered(ld2)
            LK.TLD_set_LD(ld)
            twf2 = ld2.thread_waiting_for
            @test !twf2.signalled
            twf2.signalled = true                   # flagged, not woken: the first wake skips it
            t = time_ns()
            send = _c(:thread_send_message, _a(:thra26_q), _a(:go))
            ok, _ = _call(ld, _UPDATE, send, _l(_c(:notify, _a(notify))))
            @test ok
            res = fetch(task)
            @test res[1] && res[3]                  # true: woken by the notify, not timed out
            @test (time_ns() - t) / 1.0e9 < 8.0
            @test !twf2.signalled                   # the woken waiter took the flag
            @test _idle(ld2, m)
            @test _idle(ld, m)
        end
    end
end

# `cv_broadcast` wakes every waiter, `cv_signal` one (pl-thread.c:6711-6716). Both waiters are flagged `signalled`, so the wake before the goal does nothing
# (as in r12e); the update is made only after both are parked in the condition's wait queue, and the slice (60 s) and the deadline (20 s) are longer than the
# 8 s bound: only the wake after the goal can end them in time.
@testset "THR-A26 r12f broadcast wakes both waiters, signal one of them (swipl: cv_broadcast, cv_signal)" begin
    for notify in (:broadcast, :signal)
        _run() do gd, ld
            m = LK.MODULE_user(gd)
            eng = [_engine2(gd), _engine2(gd)]
            ok, _ = _call(ld, _CREATE1, _a(:thra26_q))
            @test ok
            goal = _c(:thread_peek_message, _a(:thra26_q), _a(:go))
            opts = _l(_c(:retry_every, _f(60.0)), _c(:timeout, _f(20.0)))
            tasks = [_spawn_wait(e, goal, opts) for e in eng]
            @test all(_await_registered, eng)
            wa = m.wait
            parked() = lock(() -> length(wa.cond.waitq), wa.mutex)
            @test timedwait(() -> parked() == 2, 10.0; pollint=0.01) === :ok
            LK.TLD_set_LD(ld)
            foreach(e -> e.thread_waiting_for.signalled = true, eng)     # flagged, not woken: the first wake skips them
            send = _c(:thread_send_message, _a(:thra26_q), _a(:go))
            ok, _ = _call(ld, _UPDATE, send, _l(_c(:notify, _a(notify))))
            @test ok
            if notify === :broadcast
                @test timedwait(() -> all(istaskdone, tasks), 8.0) === :ok
            else
                @test timedwait(() -> any(istaskdone, tasks), 8.0) === :ok
                @test count(istaskdone, tasks) == 1 && parked() == 1
                ok, _ = _call(ld, _UPDATE, _a(:true), _l(_c(:notify, _a(:broadcast))))     # end the other one
                @test ok
            end
            res = fetch.(tasks)
            @test all(r -> r[1] && r[3], res)                            # true: woken, not timed out
            @test all(e -> _idle(e, m), eng) && m.wait.w_head === nothing &&
                m.wait.w_tail === nothing
        end
    end
end

@testset "THR-A26 r12b the retry slice alone finds a goal that became true (swipl g03)" begin
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        ld2 = _engine2(gd)
        ok, _ = _call(ld, _CREATE1, _a(:thra26_q))
        @test ok
        goal = _c(:thread_peek_message, _a(:thra26_q), _a(:go))
        task = _spawn_wait(
            ld2, goal, _l(_c(:retry_every, _f(0.05)), _c(:timeout, _f(10.0)))
        )
        @test _await_registered(ld2)
        ok, _ = _call(ld, _SEND2, _a(:thra26_q), _a(:go))                         # a plain send: no wake-up, no thread_update/2
        @test ok
        res = fetch(task)
        @test res[1] && res[3] && _idle(ld2, m)
    end
end

@testset "THR-A26 r12c a waiter that nobody wakes ends by its deadline (swipl e03)" begin
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        ld2 = _engine2(gd)
        t = time_ns()
        task = _spawn_wait(
            ld2, _a(:fail), _l(_c(:retry_every, _f(30.0)), _c(:timeout, _f(0.3)))
        )
        res = fetch(task)
        @test !res[1] && res[3] && _idle(ld2, m)
        @test 0.29 <= (time_ns() - t) / 1.0e9 < 8.0
    end
end

@testset "THR-A26 r12d the modified list of a woken waiter (swipl e05; per-predicate generation)" begin
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        ld2 = _engine2(gd)
        ok, _ = _call(ld, _CREATE1, _a(:thra26_q))
        @test ok
        goal = _c(:thread_peek_message, _a(:thra26_q), _a(:go))
        preds = _l(_pi(:thra26_p, 1), _pi(:thra26_q, 2))
        mkopts(mv) = _l(
            _c(:modified, mv), _c(:db, _a(:true)), _c(:wait_preds, preds),
            _c(:retry_every, _f(30.0)), _c(:timeout, _f(10.0))
        )
        task = _spawn_wait(ld2, goal, mkopts(_v()))
        @test _await_registered(ld2)
        # the first test of the goal bound `modified` to [] and `Undo!` unbound it again: the waiter holds no binding of M here
        # a change of `thra26_p/1` (the writer's `setLastModifiedPredicate!` has no clause to add here: its effect is made by hand), then thread_update/2 wakes the waiter
        _def(gd, :thra26_p, 1, m).last_modified += 1
        ok, _ = _call(ld, _UPDATE, _c(:thread_send_message, _a(:thra26_q), _a(:go)), _nil())
        @test ok
        res = fetch(task)
        @test res[1] && res[3]
        # only the changed predicate is listed, as swipl (case e05)
        @test lk_eq(res[2], mkopts(_l(_pi(:thra26_p, 1))))
        @test _idle(ld2, m)
    end
end
