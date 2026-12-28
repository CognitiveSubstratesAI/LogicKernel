# ORIGINAL: LK-ONLY — the claims of get_mutex/put_mutex and what follows from them in the mutex predicates (pl-mutex.c of V10.1.21); upstream's own test is
# tests/thread/mutex_destroy_race.pl, which needs several threads at work.
# test/core_lang/test_sync10121_mutex.jl — 10.1.21; the installed swipl is 10.1.20 and answers the same for one thread, except that
# mutex_destroy/1 on a mutex another call still uses is now deferred. Expected values: HAND-WRITTEN from the C (the function named per testset).
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/SYNC10121C.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-mutex.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database, its engine attached to the calling task as the main thread, with an open foreign frame
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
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
"The body `f` of a mutex predicate on the one argument `a`."
function _mc(ld, f, a)::Bool
    r = _ref_var(ld)
    _put!(ld, r, a)
    return f(ld, r)
end
"The record of the mutex `name`, without a claim on it."
function _named(ld, name::String)
    r = _ref_var(ld)
    _put!(ld, r, _rs(name))
    m = LK.get_mutex(ld, r, false)
    LK.put_mutex(ld, m)
    return m
end

@testset "get_mutex claims, put_mutex gives back; the last user destroys (pl-mutex.c get_mutex, put_mutex, mutex_destroy)" begin
    _, ld = _gd_ld()
    @test _mc(ld, LK.mutex_create1, _rs("sy_a"))
    r = _ref_var(ld)
    _put!(ld, r, _rs("sy_a"))
    m = LK.get_mutex(ld, r, false)
    @test m.users == 1
    m2 = LK.get_mutex(ld, r, false)
    @test m2 === m && m.users == 2
    # destroyed while two users have it: marked only
    @test LK.mutex_destroy(ld, r)
    @test m.auto_destroy && !m.destroyed && m.users == 2
    LK.put_mutex(ld, m)
    @test !m.destroyed && m.users == 1
    LK.put_mutex(ld, m)
    @test m.destroyed && m.users == 0
    # the name is free again and makes a new mutex; a reference that is no longer known raises
    @test LK.get_mutex(ld, r, false) === nothing && _exc(ld)[1][1] == "existence_error"
    LK.PL_clear_exception(ld)
    @test _mc(ld, LK.mutex_create1, _rs("sy_a"))
    @test _named(ld, "sy_a") !== m
end

@testset "every mutex predicate gives its claim back" begin
    gd, ld = _gd_ld()
    @test _mc(ld, LK.mutex_create1, _rs("sy_b"))
    m = _named(ld, "sy_b")
    @test m.users == 0
    @test _mc(ld, LK.mutex_lock, _rs("sy_b")) && m.users == 0 && m.count == 1
    @test _mc(ld, LK.mutex_trylock, _rs("sy_b")) && m.users == 0 && m.count == 2
    @test _mc(ld, LK.mutex_unlock, _rs("sy_b")) && m.users == 0 && m.count == 1
    # mutex_destroy on a mutex the caller holds: `count == 1` after its own trylock is not so, the unlock destroys it
    @test _mc(ld, LK.mutex_destroy, _rs("sy_b"))
    @test m.auto_destroy && !m.destroyed && m.count == 1
    @test _mc(ld, LK.mutex_unlock, _rs("sy_b"))
    @test m.destroyed && m.users == 0
    # an unlock that is refused gives back too
    @test _mc(ld, LK.mutex_create1, _rs("sy_c"))
    c = _named(ld, "sy_c")
    @test !_mc(ld, LK.mutex_unlock, _rs("sy_c"))
    @test _exc(ld)[2] == "not locked" && c.users == 0
    LK.PL_clear_exception(ld)
    # with_mutex/2: the goal destroys its own mutex; the end of with_mutex/2 does it
    g = LK.PL_new_term_refs(ld, 2)
    _put!(ld, g, _rs("sy_c"))
    _put!(ld, g + 1, _rf("mutex_destroy", _rs("sy_c")))
    @test LK.pl_with_mutex(ld, g, g + 1) == LK.FTRUE
    @test c.destroyed && c.users == 0
end

@testset "mutex_property/2 claims the mutex it is at (next_enum_mutex, done_mstate)" begin
    _, ld = _gd_ld()
    for n in ("sy_1", "sy_2")
        @test _mc(ld, LK.mutex_create1, _rs(n))
    end
    m1, m2 = _named(ld, "sy_1"), _named(ld, "sy_2")
    # every answer of the enumeration, then no claim is left
    @test count(
        r -> any(n -> lk_eq(r[1], _rs(n)), ("sy_1", "sy_2")), _all(ld, _MPROP, _vv(), _vv())
    ) == 4
    @test m1.users == 0 && m2.users == 0
    @test length(_all(ld, _MPROP, _rs("sy_1"), _vv())) == 2
    @test m1.users == 0
    # the state between two answers holds the mutex: destroying it is deferred until the enumeration moves on
    t0 = LK.PL_new_term_refs(ld, 2)
    _put!(ld, t0, _rs("sy_1"))
    LK.PL_put_variable(ld, t0 + 1)
    rc = _MPROP(ld, t0, 2, _CTX)
    @test (rc & LK.FRG_REDO_MASK) == LK.REDO_INT
    @test m1.users == 1
    @test _mc(ld, LK.mutex_destroy, _rs("sy_1"))
    @test m1.auto_destroy && !m1.destroyed
    # the cut of the choice point gives it back, and that destroys it
    cut = LK.foreign_context{_R}(LK.FRG_CUTTED, UInt(rc >> LK.FRG_REDO_BITS), nothing)
    @test _MPROP(ld, t0, 2, cut) == LK.FTRUE
    @test m1.destroyed && m1.users == 0
end

@testset "unlock_mutexes_of_thread: every mutex of the calling thread, whatever its count" begin
    _, ld = _gd_ld()
    @test _mc(ld, LK.mutex_lock, _rs("sy_u"))
    @test _mc(ld, LK.mutex_lock, _rs("sy_u"))
    m = _named(ld, "sy_u")
    @test m.count == 2 && m.mutex.locked
    LK.unlock_mutexes_of_thread(ld)
    @test m.count == 0 && m.owner == 0 && !m.mutex.locked && !m.destroyed
    @test LK.mutex_unlock_all(ld)                       # nothing held: still true
end
