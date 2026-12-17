# ORIGINAL: LK-ONLY — the producer side of the wait-area of THR-A29 (pl-proc.c at swipl-devel 18168e62, setLastModifiedPredicate :1336-1355, its callers assert :1490, retract :1702, the transaction commit through set_modified, pl-transaction.c:288; `$get_predicate_attribute(last_modified_generation)` :3690-3699). Expected values are taken from swipl 10.1.20 (evidence/THR-A30/probe_producer.pl and probe_producer.out, one process per case): the generation `last_modified_generation` of a predicate does NOT move when another predicate of the module changes (g01), a second assert raises it (g03), a retract raises it above the other predicate's (g02), a committed transaction raises the predicate it changed and no other (g04, g06); a thread waiting with `thread_wait(Goal, [wait_preds([p/1]), db(false), retry_every(30), timeout(10)])` is woken AT ONCE by an assert (w01), a retract (w02) and a transaction commit (w06) of `p/1`, a waiter on `+(p/1)` is NOT woken by a retract (w03), one on `-(p/1)` NOT by an assert (w04), one on `p/1` NOT by a change of another predicate (w05), and none by an assert inside a transaction before its commit (w07); `db(true)` is woken by a change of any predicate of the module (w09, w10). Relations only: the generation numbers differ between swipl and this kernel. NOT TESTED (named): the value `$get_predicate_attribute(P, last_modified_generation, V)` INSIDE a transaction (swipl g05: it differs from the global one; the `transaction_last_modified_predicate` branch has its own rows in test_transaction_swipl.jl txx05*). The `ld`-less `setLastModifiedPredicate!` wakes nobody (a named difference, no waiter can exist without an engine): a01 pins that it sets the generations only. NOTHING WAS RUN when this file was written: the expected values are read, not measured.
# allow-new-artifact: THR-A30, the test of the producer side of the wait-area (setLastModifiedPredicate!, definition.last_modified)
# test/core_lang/test_thra29_swipl.jl — what THR-A29 added, checked on the code:
#   * a01 `setLastModifiedPredicate!(gd, def, gen)` (the `ld`-less form): `def.last_modified = gen`, the module's rise;
#   * a02 `setLastModifiedPredicate!(gd, ld, def, gen, flags)`: a dynamic predicate wakes the registered waiters (flag masks), a static one does not;
#   * a03 the transaction arm (`gen >= GEN_TRANSACTION_BASE`): recorded, no wake, no `def.last_modified` until `set_modified` at the commit;
#   * a04 the closure copy of pl-wrap.jl carries `last_modified`;
#   * b01 a real assertz/retractall/retract: `def.last_modified` and `$get_predicate_attribute(last_modified_generation)` per predicate (swipl g01-g03);
#   * b02 a real transaction commit (swipl g04, g06);
#   * c01 a second engine waits in a task, a real assert / retract / commit of the first wakes it before its retry slice (swipl w01-w10).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
# A row that waits has a deadline of its own (`timeout(15)`, or `3` where nothing must wake it) and polls for the waiter's registration with a bounded
# `timedwait`: a broken wake-up shows as a false answer, never as a hang. The second engine runs in an `@async` task of the same Julia thread.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — these functions ride the term layer through the goal, option and clause terms; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database and an engine with an open foreign frame (as test_thra26_swipl.jl)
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
_noexc(ld) = LK.PL_exception(ld, 0) == 0

# a predicate of the kernel on arguments given as term references (copied) or terms: `(true or false, first reference)`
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
const _CREATE1 = LK.pl_message_queue_create1_va
const _SEND2 = LK.pl_thread_send_message2_va
const _ASSERTZ = LK.pl_assertz1_va
const _RETRACT = LK.pl_retract1_va
const _RETRACTALL = LK.pl_retractall1_va
const _TRANSACTION = LK.pl_transaction2_va
const _GETATTR = LK.pl_get_predicate_attribute3_va

# a procedure's definition in the module `m`
_def(gd, name::Symbol, arity::Int, m) =
    LK.lookupBodyProcedure(gd, _sym(name), arity, m).definition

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
_sg(e) = e.thread_waiting_for.signalled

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
_registered(ld2) =
    (twf=ld2.thread_waiting_for; twf !== nothing && twf.registered !== nothing)
_await_registered(ld2) = timedwait(() -> _registered(ld2), 10.0; pollint=0.01) === :ok

_pcl(x::Int) = _colon(:user, _c(:thra29_p, _i(x)))                  # user:thra29_p(x)
_qcl(x::Int) = _colon(:user, _c(:thra29_q, _i(x)))                  # user:thra29_q(x)

# `$get_predicate_attribute(user:Name(_...), last_modified_generation, V)` answers the number `n` (the kernel's own generation, compared with the definition's field)
function _lm_attr(ld, name::Symbol, arity::Int, n)
    head = _c(name, (_v() for _ in 1:arity)...)
    ok, t0 = _call(ld, _GETATTR, _colon(:user, head), _a(:last_modified_generation), _v())
    return ok && lk_eq(_ans(ld, t0 + 2), _i(Int(n)))
end

@testset "THR-A30 a01 setLastModifiedPredicate! without ld: def.last_modified = gen, the module's rise (pl-proc.c:1336-1355)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    dp = _def(gd, :thra29_p, 1, m)
    dq = _def(gd, :thra29_q, 1, m)
    @test dp.last_modified == LK.gen_t(0) && dq.last_modified == LK.gen_t(0)     # a new definition: 0
    base = m.last_modified + LK.gen_t(100)
    @test LK.setLastModifiedPredicate!(gd, dp, base + LK.gen_t(5)) === nothing
    @test dp.last_modified == base + LK.gen_t(5) && m.last_modified == base + LK.gen_t(5)
    @test dq.last_modified == LK.gen_t(0)                                        # another predicate of the module is not touched
    LK.setLastModifiedPredicate!(gd, dq, base + LK.gen_t(9))
    @test dq.last_modified == base + LK.gen_t(9) && m.last_modified == base + LK.gen_t(9) &&
        dp.last_modified == base + LK.gen_t(5)
    # the definition takes the generation as it is, also a LOWER one (upstream: `def->last_modified = gen`, no maximum; hand-written, a producer never goes down);
    # the module's generation only rises
    LK.setLastModifiedPredicate!(gd, dp, base + LK.gen_t(3))
    @test dp.last_modified == base + LK.gen_t(3)
    @test m.last_modified == base + LK.gen_t(9)
    # a module with no wait area and a predicate of it: nothing to wake, no error
    m3 = LK.lookupModule(gd, _sym(:thra29n))
    d3 = _def(gd, :thra29_p, 1, m3)
    d3.flags |= LK.P_DYNAMIC
    @test m3.wait === nothing
    @test LK.setLastModifiedPredicate!(gd, ld, d3, LK.gen_t(4), LK.TWF_ASSERT) === nothing
    @test d3.last_modified == LK.gen_t(4) && m3.last_modified >= LK.gen_t(4) &&
        m3.wait === nothing
end

@testset "THR-A30 a02 setLastModifiedPredicate! with ld wakes the waiters of a DYNAMIC predicate by the flag masks (pl-proc.c:1336-1355; swipl w01-w05, w09)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    m2 = LK.lookupModule(gd, _sym(:thra29m))
    LK.ensure_wait_area_module(gd, m)
    LK.ensure_wait_area_module(gd, m2)
    dp = _def(gd, :thra29_p, 1, m)
    dq = _def(gd, :thra29_q, 1, m)
    ds = _def(gd, :thra29_s, 1, m)                                               # static: no P_DYNAMIC
    d2 = _def(gd, :thra29_p, 1, m2)
    dp.flags |= LK.P_DYNAMIC
    dq.flags |= LK.P_DYNAMIC
    d2.flags |= LK.P_DYNAMIC
    @test (ds.flags & LK.P_DYNAMIC) == 0
    e1 = _waiting_engine(gd, m, _chan(LK.TWF_PREDICATE, dp, LK.TWF_ASSERT))      # p/1, assert only
    e2 = _waiting_engine(gd, m, _chan(LK.TWF_PREDICATE, dp, LK.TWF_RETRACT))     # p/1, retract only
    e3 = _waiting_engine(gd, m, _chan(LK.TWF_MODULE, m))                         # the module
    e4 = _waiting_engine(gd, m, _chan(LK.TWF_PREDICATE, ds, LK.TWF_ASSERT))      # the static predicate
    e5 = _waiting_engine(gd, m2, _chan(LK.TWF_MODULE, m2))                       # another module
    es = (e1, e2, e3, e4, e5)
    sig() = [_sg(e) for e in es]
    clear() = foreach(e -> (e.thread_waiting_for.signalled = false), es)
    # an assert: the assert channel of the predicate and the module channel
    @test LK.setLastModifiedPredicate!(gd, ld, dp, LK.gen_t(10), LK.TWF_ASSERT) === nothing
    @test dp.last_modified == LK.gen_t(10) && m.last_modified >= LK.gen_t(10)
    @test sig() == [true, false, true, false, false]
    # a retract: the retract channel and the module channel
    clear()
    LK.setLastModifiedPredicate!(gd, ld, dp, LK.gen_t(11), LK.TWF_RETRACT)
    @test dp.last_modified == LK.gen_t(11)
    @test sig() == [false, true, true, false, false]
    # both flags: both channels
    clear()
    LK.setLastModifiedPredicate!(gd, ld, dp, LK.gen_t(12), LK.TWF_ASSERT | LK.TWF_RETRACT)
    @test sig() == [true, true, true, false, false]
    @test !islocked(m.wait.mutex) && !islocked(m2.wait.mutex)
    # another dynamic predicate of the module: the module channel only; the first predicate's generation stays
    clear()
    LK.setLastModifiedPredicate!(gd, ld, dq, LK.gen_t(13), LK.TWF_ASSERT)
    @test dq.last_modified == LK.gen_t(13) && dp.last_modified == LK.gen_t(12)
    @test sig() == [false, false, true, false, false]
    # a STATIC predicate: the generation is recorded, nobody is woken (not even its own channel, not the module's)
    clear()
    LK.setLastModifiedPredicate!(gd, ld, ds, LK.gen_t(14), LK.TWF_ASSERT)
    @test ds.last_modified == LK.gen_t(14) && m.last_modified >= LK.gen_t(14)
    @test sig() == [false, false, false, false, false]
    # a dynamic predicate of another module wakes the waiters of THAT module only
    clear()
    LK.setLastModifiedPredicate!(gd, ld, d2, LK.gen_t(15), LK.TWF_ASSERT)
    @test d2.last_modified == LK.gen_t(15) && dp.last_modified == LK.gen_t(12)
    @test sig() == [false, false, false, false, true]
    # the last generation of the global space still wakes (the transaction space starts at GEN_TRANSACTION_BASE)
    clear()
    g = LK.GEN_TRANSACTION_BASE - LK.gen_t(1)
    LK.setLastModifiedPredicate!(gd, ld, dp, g, LK.TWF_ASSERT)
    @test dp.last_modified == g
    @test sig() == [true, false, true, false, false]
end

@testset "THR-A30 a03 the transaction arm: recorded, no wake, def.last_modified only at set_modified (pl-proc.c:1336-1355, pl-transaction.c:288)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    LK.ensure_wait_area_module(gd, m)
    dp = _def(gd, :thra29_p, 1, m)
    dq = _def(gd, :thra29_q, 1, m)
    dp.flags |= LK.P_DYNAMIC
    dq.flags |= LK.P_DYNAMIC
    e1 = _waiting_engine(gd, m, _chan(LK.TWF_PREDICATE, dp, LK.TWF_ASSERT))
    e3 = _waiting_engine(gd, m, _chan(LK.TWF_MODULE, m))
    LK.setLastModifiedPredicate!(gd, ld, dp, LK.gen_t(20), LK.TWF_ASSERT)         # a global generation first: the baseline
    mod0 = m.last_modified
    e1.thread_waiting_for.signalled = false
    e3.thread_waiting_for.signalled = false
    tr = ld.transaction
    gb0 = tr.gen_base
    tr.gen_base = LK.GEN_TRANSACTION_BASE + LK.GEN_TRANSACTION_SIZE
    try
        tg = tr.gen_base + LK.gen_t(1)
        @test LK.setLastModifiedPredicate!(gd, ld, dp, tg, LK.TWF_ASSERT) === nothing
        @test !_sg(e1) && !_sg(e3)                                              # no wake in the transaction
        @test dp.last_modified == LK.gen_t(20) && m.last_modified == mod0       # no generation of the global space moved
        @test tr.predicates !== nothing && haskey(tr.predicates, dp)
        @test LK.VAL_GEN_FLAGS(tr.predicates[dp]) == LK.TWF_ASSERT
        LK.setLastModifiedPredicate!(gd, ld, dp, tg + LK.gen_t(1), LK.TWF_RETRACT)
        @test LK.VAL_GEN_FLAGS(tr.predicates[dp]) == (LK.TWF_ASSERT | LK.TWF_RETRACT)   # the flags of one predicate accumulate
        LK.setLastModifiedPredicate!(gd, ld, dq, tg + LK.gen_t(2), LK.TWF_ASSERT)
        @test haskey(tr.predicates, dq) && !_sg(e1) && !_sg(e3)
        # the commit: every changed predicate gets the generation of the commit and wakes by ITS flags
        gen_commit = LK.gen_t(30)
        @test LK.set_modified(gd, ld, gen_commit) === nothing
        @test tr.predicates === nothing
        @test dp.last_modified == gen_commit && dq.last_modified == gen_commit &&
            m.last_modified >= gen_commit
        @test _sg(e1) && _sg(e3)
    finally
        tr.gen_base = gb0
        tr.predicates = nothing
    end
end

@testset "THR-A30 a04 the closure copy of unify_closure carries last_modified (pl-wrap.c: c.def = *def)" begin
    gd, ld = _gd_ld()
    m = LK.MODULE_user(gd)
    def = _def(gd, :thra29_p, 1, m)
    LK.setLastModifiedPredicate!(gd, def, LK.gen_t(33))
    t = _ref_var(ld)
    r = _try(() -> LK.unify_closure(gd, ld, t, def, LK.code[], LK.ClauseRef{_P}[]))
    @test r === true
    if r === true
        c = gd.closure_refs[end]
        @test c.predicate === def
        @test c.def.last_modified == LK.gen_t(33) && c.def !== def
    end
end

@testset "THR-A30 b01 a real assertz, retractall, retract: def.last_modified per predicate, `\$get_predicate_attribute` (swipl g01-g03, g02)" begin
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        ok, _ = _call(ld, _ASSERTZ, _pcl(1))
        @test ok
        dp = _def(gd, :thra29_p, 1, m)
        g1 = dp.last_modified
        @test (dp.flags & LK.P_DYNAMIC) != 0
        @test g1 != 0 && g1 == LK.global_generation(gd) && m.last_modified == g1
        @test _lm_attr(ld, :thra29_p, 1, g1)
        # g01: a change of ANOTHER predicate of the module does not move this one; it is after it
        ok, _ = _call(ld, _ASSERTZ, _qcl(1))
        @test ok
        dq = _def(gd, :thra29_q, 1, m)
        gq = dq.last_modified
        @test dp.last_modified == g1 && gq > g1 && gq == LK.global_generation(gd) &&
            m.last_modified == gq
        @test _lm_attr(ld, :thra29_p, 1, g1) && _lm_attr(ld, :thra29_q, 1, gq)
        # g03: a second assert of the first predicate raises it, the other stays
        ok, _ = _call(ld, _ASSERTZ, _pcl(2))
        @test ok
        g3 = dp.last_modified
        @test g3 > gq && g3 == LK.global_generation(gd) && dq.last_modified == gq
        @test _lm_attr(ld, :thra29_p, 1, g3)
        # g02: a retract raises it above the other predicate's, the other stays
        ok, _ = _call(ld, _RETRACTALL, _colon(:user, _c(:thra29_p, _v())))
        @test ok
        g4 = dp.last_modified
        @test g4 > g3 && g4 == LK.global_generation(gd) && dq.last_modified == gq &&
            m.last_modified == g4
        @test _lm_attr(ld, :thra29_p, 1, g4) && _lm_attr(ld, :thra29_q, 1, gq)
        # retract/1 goes the same way (guarded: the first call of a non-deterministic predicate)
        ok, _ = _call(ld, _ASSERTZ, _pcl(5))
        @test ok
        g5 = dp.last_modified
        # retract/1 reads and writes the generation of its own call frame (`ld.environment_frame`, which the VM sets before a foreign
        # call, pl-proc.c:3179-3180); this test calls it without a VM, so frame 1 of the engine's frame vector stands for that frame
        ld.environment_frame = 1
        r = _try(() -> _call(ld, _RETRACT, _pcl(5)))
        ld.environment_frame = 0
        @test r isa Tuple
        if r isa Tuple
            @test r[1] && dp.last_modified > g5 &&
                dp.last_modified == LK.global_generation(gd) && dq.last_modified == gq
        end
    end
end

@testset "THR-A30 b02 a real transaction commit: the changed predicate gets the commit's generation, no other (swipl g04, g06)" begin
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        ok, _ = _call(ld, _ASSERTZ, _pcl(1))
        @test ok
        ok, _ = _call(ld, _ASSERTZ, _qcl(1))
        @test ok
        dp = _def(gd, :thra29_p, 1, m)
        dq = _def(gd, :thra29_q, 1, m)
        g1 = dp.last_modified
        gq = dq.last_modified
        @test gq > g1
        # g04: an assert in a transaction
        r = _try(
            () -> _call(ld, _TRANSACTION, _colon(:user, _c(:assertz, _pcl(2))), _nil())
        )
        @test r isa Tuple
        if r isa Tuple
            @test r[1]
            g3 = dp.last_modified
            @test g3 > g1 && g3 > gq && g3 == LK.global_generation(gd) &&
                dq.last_modified == gq
            @test ld.transaction.predicates === nothing && ld.transaction.generation == 0
            @test _lm_attr(ld, :thra29_p, 1, g3)
            # g06: a retract in a transaction
            r = _try(
                () -> _call(
                    ld,
                    _TRANSACTION,
                    _colon(:user, _c(:retractall, _colon(:user, _c(:thra29_p, _v())))),
                    _nil()
                )
            )
            @test r isa Tuple
            if r isa Tuple
                @test r[1]
                @test dp.last_modified > g3 && dq.last_modified == gq &&
                    dp.last_modified > dq.last_modified
            end
        end
    end
end

# the opts of a waiter: the predicate channel list (nothing: `db(true)` and no predicate), the slice of 30 s, the deadline
function _wopts(pred::Union{Nothing, _P}, deadline::Float64)
    return if pred === nothing
        _l(_c(:db, _a(:true)), _c(:retry_every, _f(30.0)), _c(:timeout, _f(deadline)))
    else
        _l(
            _c(:wait_preds, _l(pred)),
            _c(:db, _a(:false)),
            _c(:retry_every, _f(30.0)),
            _c(:timeout, _f(deadline))
        )
    end
end

# (name, the waited predicate, a clause is there before the waiter starts, the change, woken at once)
const _C_CASES = [
    (:assert, _pi(:thra29_p, 1), false, :assert_p, true),                       # w01
    (:retract, _pi(:thra29_p, 1), true, :retractall_p, true),                   # w02
    (:commit, _pi(:thra29_p, 1), false, :commit_p, true),                       # w06
    (:db_true, nothing, false, :assert_q, true),                                # w09: any predicate of the module
    (:plus_retract, _c(:+, _pi(:thra29_p, 1)), true, :retractall_p, false),     # w03: `+` is assert only
    (:minus_assert, _c(:-, _pi(:thra29_p, 1)), false, :assert_p, false),        # w04: `-` is retract only
    (:other_predicate, _pi(:thra29_p, 1), false, :assert_q, false)             # w05
]

function _change(ld, what::Symbol)
    what === :assert_p && return _call(ld, _ASSERTZ, _pcl(1))
    what === :assert_q && return _call(ld, _ASSERTZ, _qcl(1))
    what === :retractall_p &&
        return _call(ld, _RETRACTALL, _colon(:user, _c(:thra29_p, _v())))
    what === :commit_p &&
        return _call(ld, _TRANSACTION, _colon(:user, _c(:assertz, _pcl(1))), _nil())
    error("no change named $what")
end

@testset "THR-A30 c01 a second engine waits, a real $(cs[1]) of the first engine wakes it before its 30 s slice" for cs in
                                                                                                                     _C_CASES

    name, pred, pre, what, woken = cs
    _run() do gd, ld
        m = LK.MODULE_user(gd)
        ld2 = _engine2(gd)
        ok, _ = _call(ld, _CREATE1, _a(:thra29_qu))
        @test ok
        if pre
            ok, _ = _call(ld, _ASSERTZ, _pcl(1))
            @test ok
        end
        # the goal is true once the message `go` is in the queue; the plain send wakes nobody (swipl: only the producer or the slice does)
        goal = _c(:thread_peek_message, _a(:thra29_qu), _a(:go))
        tspawn = time_ns()
        task = _spawn_wait(ld2, goal, _wopts(pred, woken ? 15.0 : 3.0))
        @test _await_registered(ld2)
        LK.TLD_set_LD(ld)                                                        # in case a task shares the slot of its parent
        @test !istaskdone(task)
        ok, _ = _call(ld, _SEND2, _a(:thra29_qu), _a(:go))
        @test ok
        r = _try(() -> _change(ld, what))
        t = time_ns()                                                            # the change is done; the waiter runs when this task yields (`fetch`)
        @test r isa Tuple
        r isa Tuple && @test r[1]
        res = fetch(task)
        el = (time_ns() - t) / 1.0e9
        @test res[3]                                                             # no exception
        if woken
            @test res[1] && el < 6.0                                             # woken by the producer: the goal was found true at once, not after the 30 s slice
        else
            @test !res[1] && (time_ns() - tspawn) / 1.0e9 >= 2.9                 # nobody woke it: the deadline ended the wait
        end
        @test _idle(ld2, m)
    end
end
