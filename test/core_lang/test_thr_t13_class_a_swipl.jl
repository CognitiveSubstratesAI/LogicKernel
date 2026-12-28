# ORIGINAL: LK-ONLY — the mutex predicates and mutex_property/2 of THR-T13 (pl-mutex.c PRED_DEF table, mutex_property, unify_mutex_owner, advance_mstate; pl-thread.c get_prop_def, mutex_statistics). Expected values: swipl 10.1.20 (pin build) answered them, see evidence/THR-T13/handoff.md. Hand-written (swipl cannot answer): the order of mutexes in an enumeration (the test compares sets), the owner a thread holds (its alias), the lines of mutex_statistics (only the header is compared; swipl lists every counting mutex, the kernel the system ones: DIVERGES). Nothing prints in a thread.
# allow-new-artifact: THR-T13, the test of the mutex predicates' registration and mutex_property/2
using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_thr_t13_class_a_swipl.jl — what THR-T13 checks on the code (pin 18168e62):
#   * `PL_predicates_from_mutex` (pl-mutex.c:780-800), its place in `_PRED_TABLES`, `mutex_statistics/0` in the thread table;
#   * the mutex predicates run as goals; `get_prop_def` (pl-thread.c) and its two callers; `mutex_property/2` of one and of every mutex, its errors, the owner;
#   * `mutex_statistics/0`'s header and the line of L_MUTEX, which the call itself holds.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).

# TERM TYPES PER CHUNK: ALL — src/pl-mutex.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database with t13_wait :- thread_get_message(t13_go), its engine attached to the calling task as the main thread, with an open foreign frame
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    _radd!(db, _rs("t13_wait"), _rf("thread_get_message", _rs("t13_go")))
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)
_vv() = LK.mk_var(_R, LK.fresh_var_keys!(1))

function _exc(ld)::Union{Nothing, Tuple{Vector{String}, String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    e = lk_answer(ld, ex)
    f = LK.child(e, 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM ? LK.sym_text(c) : "<other>")
        end
    end
    msg = ""
    if LK.nchildren(e) >= 3
        ctx = LK.child(e, 3)
        if LK.kind(ctx) !== LK.SYM && LK.nchildren(ctx) >= 3
            m = LK.child(ctx, 3)
            LK.kind(m) === LK.SYM && (msg = LK.sym_text(m))
        end
    end
    LK.PL_clear_exception(ld)
    return out, msg
end
_formal(ld) = (r=_exc(ld); r === nothing ? nothing : r[1])

const _CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_put!(ld, dst::Int, x::Int) = LK.PL_put_term(ld, dst, x)
_put!(ld, dst::Int, x::_R) = LK.putSlotValue!(ld, dst + 1, x)
_ans(ld, t::Int) = lk_answer(ld, t)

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

# every answer of a non-deterministic predicate (first call, then redos with the returned context, bindings undone between)
function _all(ld, f, args...)::Vector{Vector{_R}}
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    for (i, a) in enumerate(args)
        _put!(ld, t0 + i - 1, a)
    end
    fid = LK.PL_open_foreign_frame(ld)
    out = Vector{Vector{_R}}()
    ctx = _CTX
    for _ in 1:200
        rc = f(ld, t0, n, ctx)
        rc == LK.FFALSE && break
        push!(out, _R[_ans(ld, t0 + i - 1) for i in 1:n])
        (rc & LK.FRG_REDO_MASK) == LK.REDO_INT || break
        LK.PL_rewind_foreign_frame(ld, fid)
        ctx = LK.foreign_context{_R}(LK.FRG_REDO, UInt(rc >> LK.FRG_REDO_BITS), nothing)
    end
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

const _MPROP = LK.pl_mutex_property2_va
const _CREATE3 = LK.pl_thread_create3_va
const _SEND2 = LK.pl_thread_send_message2_va

function _run(gd, ld, goal::_R)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, goal)
    return LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
end
_ended(info)::Bool =
    timedwait(() -> istaskdone(info.task::Task), 120.0) === :ok &&
    !istaskfailed(info.task::Task)

_opts(xs::_R...) = _rlist(xs...)
# the id `alloc_thread` hands out next: the slot freed last, else the next one never used
_next_tid(gd)::Int =
    isempty(gd.thread.free) ? gd.thread.highest_allocated + 1 : last(gd.thread.free)
function _spawn(gd, ld, goal::_R, alias::String)
    tid = _next_tid(gd)
    ok, _ = _call(ld, _CREATE3, goal, _ref_var(ld), _opts(_rf("alias", _rs(alias))))
    @assert ok
    return gd.thread.infos[tid]
end
function _named(ld, name::String)
    r = _ref_var(ld)
    _put!(ld, r, _rs(name))
    m = LK.get_mutex(ld, r, false)
    m === nothing || LK.put_mutex(ld, m)                # get_mutex claims the mutex (10.1.21)
    return m
end
_props(res, k::Int) = _R[r[k] for r in res]
_same(xs::Vector{_R}, ys::Vector{_R}) =
    length(xs) == length(ys) && all(i -> lk_eq(xs[i], ys[i]), eachindex(xs))
_has(xs::Vector{_R}, x::_R) = any(y -> lk_eq(y, x), xs)

@testset "THR-T13 r01: registration table (pl-mutex.c:780-800), place in the dispatch tables, mutex_statistics/0 in the thread table" begin
    names = [(e.predicate_name, e.arity) for e in LK.PL_predicates_from_mutex]
    for want in
        (("mutex_create", 1), ("mutex_create", 2), ("mutex_destroy", 1), ("mutex_lock", 1),
        ("mutex_trylock", 1), ("mutex_unlock", 1), ("mutex_unlock_all", 0),
        ("mutex_property", 2))
        @test count(==(want), names) == 1
    end
    @test length(names) == 8
    @test all(e -> (e.flags & LK.PL_FA_VARARGS) != 0, LK.PL_predicates_from_mutex)
    iso = Set(
        (e.predicate_name, e.arity) for
        e in LK.PL_predicates_from_mutex if (e.flags & LK.PL_FA_ISO) != 0
    )
    @test iso == Set([
        ("mutex_create", 2),
        ("mutex_destroy", 1),
        ("mutex_lock", 1),
        ("mutex_trylock", 1),
        ("mutex_unlock", 1),
        ("mutex_property", 2)
    ])
    nd = Set(
        (e.predicate_name, e.arity) for
        e in LK.PL_predicates_from_mutex if (e.flags & LK.PL_FA_NONDETERMINISTIC) != 0
    )
    @test nd == Set([("mutex_property", 2)])
    i = findfirst(t -> t === LK.PL_predicates_from_mutex, LK._PRED_TABLES)
    @test i !== nothing && LK._PRED_TABLES[i - 1] === LK.PL_predicates_from_tabling &&
        LK._PRED_TABLES[i + 1] === LK.PL_predicates_from_wrap
    tn = [(e.predicate_name, e.arity) for e in LK.PL_predicates_from_thread]
    @test count(==(("mutex_statistics", 0)), tn) == 1 &&
        count(==(("mutex_statistics", 0)), names) == 0
end

@testset "THR-T13 r02: the mutex predicates as goals (swipl 10.1.20)" begin
    gd, ld = _gd_ld()
    me = ld.thread_info.pl_tid
    @test _run(gd, ld, _rf("mutex_create", _rs("t13a")))
    @test !_run(gd, ld, _rf("mutex_create", _rs("t13a"))) &&
        _formal(ld) == ["permission_error", "create", "mutex", "t13a"]
    @test !_run(gd, ld, _rf("mutex_create", _rg(1))) &&
        _formal(ld) == ["type_error", "mutex", "<other>"]
    @test _run(gd, ld, _rf("mutex_create", _vv()))
    @test _run(gd, ld, _rf("mutex_create", _vv(), _opts(_rf("alias", _rs("t13b")))))
    @test _named(ld, "t13b") !== nothing
    a = _named(ld, "t13a")
    @test a !== nothing && a.owner == 0
    @test _run(gd, ld, _rf("mutex_lock", _rs("t13a"))) &&
        _run(gd, ld, _rf("mutex_lock", _rs("t13a")))
    @test a.owner == me && a.count == 2
    @test _run(
        gd,
        ld,
        _rf(
            "mutex_property", _rs("t13a"), _rf("status", _rf("locked", _rs("main"), _rg(2)))
        )
    )
    @test !_run(
        gd,
        ld,
        _rf(
            "mutex_property", _rs("t13a"), _rf("status", _rf("locked", _rs("main"), _rg(1)))
        )
    )
    @test _run(gd, ld, _rf("mutex_trylock", _rs("t13a"))) && a.count == 3
    @test _run(gd, ld, _rf("mutex_unlock", _rs("t13a"))) &&
        _run(gd, ld, _rf("mutex_unlock", _rs("t13a"))) && a.count == 1
    @test _run(
        gd,
        ld,
        _rf(
            "mutex_property", _rs("t13a"), _rf("status", _rf("locked", _rs("main"), _rg(1)))
        )
    )
    @test _run(gd, ld, _rf("mutex_unlock", _rs("t13a"))) && a.owner == 0
    @test _run(gd, ld, _rf("mutex_property", _rs("t13a"), _rf("status", _rs("unlocked"))))
    @test !_run(gd, ld, _rf("mutex_unlock", _rs("t13a")))
    r = _exc(ld)
    @test r !== nothing && r[1] == ["permission_error", "unlock", "mutex", "t13a"] &&
        r[2] == "not locked"
    @test !_run(gd, ld, _rf("mutex_unlock", _rs("t13nosuch"))) &&
        _formal(ld) == ["existence_error", "mutex", "t13nosuch"]
    @test !_run(gd, ld, _rf("mutex_destroy", _rs("t13nosuch"))) &&
        _formal(ld) == ["existence_error", "mutex", "t13nosuch"]
    @test !_run(gd, ld, _rf("mutex_lock", _rg(1))) &&
        _formal(ld) == ["type_error", "mutex", "<other>"]
    @test all(_ -> _run(gd, ld, _rf("mutex_lock", _rs("t13a"))), 1:3) && a.count == 3
    @test _run(gd, ld, _rs("mutex_unlock_all")) && a.owner == 0 && a.count == 0
    @test _run(gd, ld, _rf("mutex_property", _rs("t13a"), _rf("status", _rs("unlocked"))))
    @test _run(gd, ld, _rf("mutex_destroy", _rs("t13a"))) && a.destroyed
    @test !_run(gd, ld, _rf("mutex_property", _rs("t13a"), _rf("alias", _vv()))) &&
        _formal(ld) == ["existence_error", "mutex", "t13a"]
end

@testset "THR-T13 r03: get_prop_def (pl-thread.c:8375)" begin
    gd, ld = _gd_ld()
    prop(x::_R) = (r=_ref_var(ld); _put!(ld, r, x); r)
    g(x::_R) = LK.get_prop_def(ld, prop(x), :mutex_property, LK.mprop_list)
    @test LK.mprop_list == (:alias, :status)
    @test g(_rf("alias", _vv())) == (1, 1)
    @test g(_rf("status", _rs("unlocked"))) == (1, 2)
    @test g(_vv()) == (0, 0) && LK.PL_exception(ld, 0) == 0
    @test g(_rs("foo")) == (-1, 0) &&
        _formal(ld) == ["domain_error", "mutex_property", "foo"]
    @test g(_rf("foo", _vv())) == (-1, 0) &&
        _formal(ld) == ["domain_error", "mutex_property", "<other>"]
    @test g(_rs("alias")) == (-1, 0) &&
        _formal(ld) == ["domain_error", "mutex_property", "alias"]
    @test g(_rf("alias", _vv(), _vv())) == (-1, 0) &&
        _formal(ld) == ["domain_error", "mutex_property", "<other>"]
    @test g(_rg(1)) == (-1, 0) && _formal(ld) == ["type_error", "mutex_property", "<other>"]
    @test LK._queue_get_prop_def(ld, prop(_rf("alias", _vv()))) == (1, 1)
    @test LK._queue_get_prop_def(ld, prop(_rs("zz"))) == (-1, 0) &&
        _formal(ld) == ["domain_error", "message_queue_property", "zz"]
end

@testset "THR-T13 r04: mutex_property/2 of one mutex (swipl 10.1.20)" begin
    gd, ld = _gd_ld()
    @test _run(gd, ld, _rf("mutex_create", _rs("t13p")))
    res = _all(ld, _MPROP, _rs("t13p"), _rf("alias", _vv()))
    @test length(res) == 1 && lk_eq(res[1][2], _rf("alias", _rs("t13p")))
    res = _all(ld, _MPROP, _rs("t13p"), _rf("status", _vv()))
    @test length(res) == 1 && lk_eq(res[1][2], _rf("status", _rs("unlocked")))
    @test isempty(_all(ld, _MPROP, _rs("t13p"), _rf("alias", _rs("other"))))
    @test isempty(_all(ld, _MPROP, _rs("t13p"), _rf("status", _rf("locked", _vv(), _vv()))))
    res = _all(ld, _MPROP, _rs("t13p"), _vv())
    @test _same(
        _props(res, 2), _R[_rf("alias", _rs("t13p")), _rf("status", _rs("unlocked"))]
    )
    @test _run(gd, ld, _rf("mutex_lock", _rs("t13p"))) &&
        _run(gd, ld, _rf("mutex_lock", _rs("t13p")))
    res = _all(ld, _MPROP, _rs("t13p"), _vv())
    @test _same(
        _props(res, 2),
        _R[_rf("alias", _rs("t13p")), _rf("status", _rf("locked", _rs("main"), _rg(2)))]
    )
    @test isempty(_all(ld, _MPROP, _rs("t13p"), _rf("status", _rs("unlocked"))))
    @test _run(gd, ld, _rs("mutex_unlock_all"))
    v = _ref_var(ld)
    @test LK.mutex_create1(ld, v)
    am = LK.get_mutex(ld, v, false)
    @test am !== nothing && am.anonymous
    LK.put_mutex(ld, am)
    @test isempty(_all(ld, _MPROP, v, _rf("alias", _vv())))
    res = _all(ld, _MPROP, v, _vv())
    @test _same(_props(res, 2), _R[_rf("status", _rs("unlocked"))])
    @test LK.mutex_destroy(ld, v)
end

@testset "THR-T13 r05: mutex_property/2 over every mutex" begin
    gd, ld = _gd_ld()
    # the mutexes a booted database already holds (counted, not assumed): every count below is relative to them
    base_alias = length(_all(ld, _MPROP, _vv(), _rf("alias", _vv())))
    base_status = length(_all(ld, _MPROP, _vv(), _rf("status", _vv())))
    for n in ("t13x", "t13y")
        @test _run(gd, ld, _rf("mutex_create", _rs(n)))
    end
    v = _ref_var(ld)
    @test LK.mutex_create1(ld, v)
    anon = _ans(ld, v)
    res = _all(ld, _MPROP, _vv(), _rf("alias", _vv()))
    @test length(res) == base_alias + 2 && _has(_props(res, 1), _rs("t13x")) &&
        _has(_props(res, 1), _rs("t13y"))
    @test !_has(_props(res, 1), anon)
    res = _all(ld, _MPROP, _vv(), _rf("status", _vv()))
    @test length(res) == base_status + 3 && _has(_props(res, 1), anon)
    @test _run(gd, ld, _rf("mutex_lock", _rs("t13y")))
    res = _all(ld, _MPROP, _vv(), _rf("status", _rf("locked", _vv(), _vv())))
    @test length(res) == 1 && lk_eq(res[1][1], _rs("t13y"))
    res = _all(ld, _MPROP, _vv(), _vv())
    @test length(res) == base_alias + base_status + 5          # t13x, t13y: two properties each; the anonymous one: one
    @test count(r -> lk_eq(r[1], _rs("t13x")), res) == 2 &&
        count(r -> lk_eq(r[1], anon), res) == 1
    @test _run(gd, ld, _rf("mutex_destroy", _rs("t13x")))
    res = _all(ld, _MPROP, _vv(), _rf("alias", _vv()))
    @test length(res) == base_alias + 1 && _has(_props(res, 1), _rs("t13y")) &&
        !_has(_props(res, 1), _rs("t13x"))
    @test _run(gd, ld, _rf("mutex_unlock", _rs("t13y")))
    @test _run(gd, ld, _rf("mutex_destroy", _rs("t13y")))
    @test LK.mutex_destroy(ld, v)
    # the mutexes that were there before: a status each, and an alias for each that has one
    @test length(_all(ld, _MPROP, _vv(), _vv())) == base_alias + base_status &&
        LK.PL_exception(ld, 0) == 0
end

@testset "THR-T13 r06: mutex_property/2 errors (swipl 10.1.20, 11.1.0)" begin
    gd, ld = _gd_ld()
    @test _run(gd, ld, _rf("mutex_create", _rs("t13e")))
    for p in (_rf("alias", _vv()), _vv())
        @test !_run(gd, ld, _rf("mutex_property", _rs("t13nosuch"), p)) &&
            _formal(ld) == ["existence_error", "mutex", "t13nosuch"]
    end
    @test !_run(gd, ld, _rf("mutex_property", _rg(1), _rf("alias", _vv()))) &&
        _formal(ld) == ["type_error", "mutex", "<other>"]
    for m in (_rs("t13e"), _vv())
        @test !_run(gd, ld, _rf("mutex_property", m, _rf("foo", _vv()))) &&
            _formal(ld) == ["domain_error", "mutex_property", "<other>"]
        @test !_run(gd, ld, _rf("mutex_property", m, _rs("foo"))) &&
            _formal(ld) == ["domain_error", "mutex_property", "foo"]
        @test !_run(gd, ld, _rf("mutex_property", m, _rg(1))) &&
            _formal(ld) == ["type_error", "mutex_property", "<other>"]
    end
    # swipl 11.1.0 (af9e2e7e): after the calls above t13e still answers when it was destroyed
    @test _run(gd, ld, _rf("mutex_destroy", _rs("t13e")))
    @test _run(gd, ld, _rf("mutex_property", _rs("t13e"), _rf("alias", _rs("t13e"))))
    # a mutex without such calls does not
    @test _run(gd, ld, _rf("mutex_create", _rs("t13g")))
    @test _run(gd, ld, _rf("mutex_property", _rs("t13g"), _rf("alias", _rs("t13g"))))
    @test _run(gd, ld, _rf("mutex_destroy", _rs("t13g")))
    @test !_run(gd, ld, _rf("mutex_property", _rs("t13g"), _rf("alias", _vv()))) &&
        _formal(ld) == ["existence_error", "mutex", "t13g"]
end

@testset "THR-T13 r07: the owner a thread holds is its alias (hand-written)" begin
    gd, ld = _gd_ld()
    @test _run(gd, ld, _rf("mutex_create", _rs("t13o")))
    m = _named(ld, "t13o")
    info = _spawn(gd, ld, _rs("t13_wait"), "t13w1")
    tld = LK._thread_ld(ld, info)
    @test LK.PL_mutex_lock(tld, m) && LK.PL_mutex_lock(tld, m) && LK.PL_mutex_lock(tld, m)
    res = _all(ld, _MPROP, _rs("t13o"), _rf("status", _vv()))
    @test length(res) == 1 &&
        lk_eq(res[1][2], _rf("status", _rf("locked", _rs("t13w1"), _rg(3))))
    @test !_run(gd, ld, _rf("mutex_trylock", _rs("t13o"))) && LK.PL_exception(ld, 0) == 0
    @test LK.PL_mutex_unlock(tld, m) && LK.PL_mutex_unlock(tld, m) &&
        LK.PL_mutex_unlock(tld, m)
    @test _run(gd, ld, _rf("mutex_property", _rs("t13o"), _rf("status", _rs("unlocked"))))
    ok, _ = _call(ld, _SEND2, _rs("t13w1"), _rs("t13_go"))
    @test ok && _ended(info)
end

@testset "THR-T13 r08: mutex_statistics/0 header and the L_MUTEX line (pl-thread.c:413)" begin
    gd, ld = _gd_ld()
    header = "Name" * " "^55 * "locked collisions\n" * "-"^76 * "\n"
    s = _vv()
    check = _rconj(
        _rf("with_output_to", _rf("string", s), _rs("mutex_statistics")),
        _rf("sub_string", s, _rg(0), _rg(length(header)), _vv(), _rs(header))
    )
    @test _run(gd, ld, check)
    # the chain is the L_* table (link_mutexes): the line of L_MUTEX, whose only hold is the one of this call (no LOCKS column)
    io = IOBuffer()
    gd.thread_enabled = true
    @test LK.mutex_statistics(gd, io)
    lines = split(String(take!(io)), '\n')
    own = filter(l -> startswith(l, "L_MUTEX "), lines)
    @test length(own) == 1 && !occursin("LOCKS", own[1])
    @test !_run(gd, ld, _rf("mutex_statistics", _rg(1)))
end
