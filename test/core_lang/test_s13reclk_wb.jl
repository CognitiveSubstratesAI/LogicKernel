# ORIGINAL: LK-ONLY — S13RECLK: the walks of a record list (recorded/3, current_key/1, erase/1) hold L_RECORD where pl-rec.c takes it,
# and see/1 and tell/1 hold L_SEETELL where pl-file.c does. The mutex counts its takings and its collisions; upstream has no test of
# them to run against. The answers of the predicates themselves are compared with swipl in test/db/test_record_swipl.jl.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using LogicKernel, Test
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RLT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database of this test's own, its locks on, and an engine of it."
function _rl_engine()
    gd = LK.PL_global_data_from_template(_RLT)
    gd.thread_enabled = true
    return gd, LK.PL_local_data{_RLT}(gd)
end

"Run `f` and answer how often it took the mutex `id`."
function _rl_takes(f, gd, id)
    n = gd.mutexes[id + 1].count
    f()
    return Int(gd.mutexes[id + 1].count - n)
end

"Run `f` in another task while this one holds the mutex `id`: whether it waited, and its answer. `meanwhile` runs while it waits."
function _rl_held(f, gd, id, meanwhile=() -> nothing)
    m = gd.mutexes[id + 1]
    n = m.collisions
    LK.PL_LOCK(gd, id)
    t = Threads.@spawn f()
    while m.collisions == n && !istaskdone(t)
        yield()
    end
    waited = !istaskdone(t)
    try
        meanwhile()
    finally
        LK.PL_UNLOCK(gd, id)
    end
    return waited, fetch(t)
end

_rl_free(gd, id) =
    !LK.holdsLock(gd, id) && (@atomic gd.mutexes[id + 1].owner) === nothing

_rl_first() = LK.foreign_context{_RLT}(LK.FRG_FIRST_CALL, UInt(0), nothing)
"The context of the call after the answer `rc` (`PL_retry_address`)."
_rl_again(rc, control) = LK.foreign_context{_RLT}(control, rc, nothing)

function _rl_atom(ld, name)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, LK.mk_sym(_RLT, name))
    return t
end

"Record the integer `n` last under the atom `name`: the record's reference."
function _rl_record(gd, ld, name, n)
    a = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, a, LK.mk_sym(_RLT, name))
    LK.PL_unify_integer(ld, a + 1, n)
    @assert LK.pl_recordzva_va(ld, a, 3, _rl_first()) == LK.FTRUE
    return LK.PL_get_recref(gd, ld, a + 2), a + 2
end

"One call of recorded/2 with the key `name` (unbound: `nothing`): its return code and the integer answered."
function _rl_recorded(ld, name, ctx)
    a = LK.PL_new_term_refs(ld, 2)
    name === nothing || LK.PL_put_atom(ld, a, LK.mk_sym(_RLT, name))
    rc = LK.pl_recordedva_va(ld, a, 2, ctx)
    return rc, rc == LK.FFALSE ? nothing : LK.PL_get_integer(ld, a + 1)
end

const _RLR = LK.L_RECORD

@testset "S13RECLK r01: recorded/2 holds L_RECORD for each answer and not between them (pl-rec.c recorded)" begin
    gd, ld = _rl_engine()
    r1, _ = _rl_record(gd, ld, :rl_key, 1)
    _rl_record(gd, ld, :rl_key, 2)
    _rl_record(gd, ld, :rl_key, 3)
    rl = r1.list
    local rc, x
    @test _rl_takes(() -> ((rc, x) = _rl_recorded(ld, :rl_key, _rl_first())), gd, _RLR) == 1
    @test x == 1 && rc != LK.FTRUE
    @test _rl_free(gd, _RLR) && rl.references == 1          # the walk holds the list, not the mutex
    again = _rl_again(rc, LK.FRG_REDO)
    @test _rl_takes(() -> ((rc, x) = _rl_recorded(ld, :rl_key, again)), gd, _RLR) == 1
    @test x == 2 && _rl_free(gd, _RLR) && rl.references == 1
    cut = _rl_again(rc, LK.FRG_CUTTED)
    @test _rl_takes(
        () -> (@test _rl_recorded(ld, :rl_key, cut)[1] == LK.FTRUE), gd, _RLR
    ) == 1
    @test _rl_free(gd, _RLR) && rl.references == 0 && ld.recorded_states.live == 0
    # a key without a record: the mutex is given back on that way out too
    @test _rl_recorded(ld, :rl_none, _rl_first())[1] == LK.FFALSE
    @test _rl_free(gd, _RLR)
end

@testset "S13RECLK r02: each call of recorded/2,3 waits for the mutex" begin
    gd, ld = _rl_engine()
    r1, ref = _rl_record(gd, ld, :rl_wait, 1)
    _rl_record(gd, ld, :rl_wait, 2)
    _rl_record(gd, ld, :rl_wait, 3)
    waited, (rc, x) = _rl_held(() -> _rl_recorded(ld, :rl_wait, _rl_first()), gd, _RLR)
    @test waited && x == 1
    again = _rl_again(rc, LK.FRG_REDO)
    waited, (rc, x) = _rl_held(() -> _rl_recorded(ld, :rl_wait, again), gd, _RLR)
    @test waited && x == 2
    cut = _rl_again(rc, LK.FRG_CUTTED)
    @test _rl_held(() -> _rl_recorded(ld, :rl_wait, cut)[1], gd, _RLR) == (true, LK.FTRUE)
    @test r1.list.references == 0
    # an unbound key
    waited, (rc, x) = _rl_held(() -> _rl_recorded(ld, nothing, _rl_first()), gd, _RLR)
    @test waited && x isa Int
    _rl_recorded(ld, nothing, _rl_again(rc, LK.FRG_CUTTED))
    @test ld.recorded_states.live == 0
    # recorded(-, -, +Ref)
    function byref()
        a = LK.PL_new_term_refs(ld, 3)
        LK.PL_put_term(ld, a + 2, ref)
        return LK.pl_recordedva_va(ld, a, 3, _rl_first()), LK.PL_get_integer(ld, a + 1)
    end
    @test _rl_held(byref, gd, _RLR) == (true, (LK.FTRUE, 1))
    @test _rl_free(gd, _RLR)
end

@testset "S13RECLK r03: erase/1 waits for the mutex; a list being walked is only marked, and cleaned when the walk leaves it" begin
    gd, ld = _rl_engine()
    r1, ref1 = _rl_record(gd, ld, :rl_erase, 1)
    r2, _ = _rl_record(gd, ld, :rl_erase, 2)
    rl = r1.list
    rc, x = _rl_recorded(ld, :rl_erase, _rl_first())
    @test x == 1 && rl.references == 1
    erase(t) = LK.pl_erase1_va(ld, t, 1, _rl_first())
    @test _rl_held(() -> erase(ref1), gd, _RLR) == (true, LK.FTRUE)
    @test _rl_free(gd, _RLR)
    @test (r1.flags & LK.R_ERASED) != 0 && r1.record !== nothing && rl.firstRecord === r1
    # the last answer leaves the list (advance_state): the marked record goes
    rc, x = _rl_recorded(ld, :rl_erase, _rl_again(rc, LK.FRG_REDO))
    @test rc == LK.FTRUE && x == 2
    @test rl.references == 0 && r1.record === nothing &&
        rl.firstRecord === r2 === rl.lastRecord
    @test _rl_free(gd, _RLR) && ld.recorded_states.live == 0
end

@testset "S13RECLK r04: a record that goes while its reference waits for the mutex is an erased one" begin
    gd, ld = _rl_engine()
    r1, ref1 = _rl_record(gd, ld, :rl_gone, 1)
    r2, ref2 = _rl_record(gd, ld, :rl_gone, 2)
    r3, _ = _rl_record(gd, ld, :rl_gone, 3)
    rl = r1.list
    erase() = LK.pl_erase1_va(ld, ref1, 1, _rl_first())
    @test _rl_held(erase, gd, _RLR, () -> LK.remove_record(ld, r1)) == (true, LK.FFALSE)
    @test rl.firstRecord === r2 && r2.prev === nothing
    function byref()
        a = LK.PL_new_term_refs(ld, 3)
        LK.PL_put_term(ld, a + 2, ref2)
        return LK.pl_recordedva_va(ld, a, 3, _rl_first())
    end
    @test _rl_held(byref, gd, _RLR, () -> LK.remove_record(ld, r2)) == (true, LK.FFALSE)
    @test rl.firstRecord === r3 === rl.lastRecord
    @test _rl_free(gd, _RLR)
end

@testset "S13RECLK r05: current_key/1 looks at a key's first record under L_RECORD (pl-rec.c current_key)" begin
    gd, ld = _rl_engine()
    _rl_record(gd, ld, :rl_cur, 1)
    call() = LK.pl_current_key1_va(ld, LK.PL_new_term_ref(ld), 1, _rl_first())
    waited, rc = _rl_held(call, gd, _RLR)
    @test waited && rc != LK.FFALSE
    @test _rl_free(gd, _RLR)
    bound() = LK.pl_current_key1_va(ld, _rl_atom(ld, :rl_cur), 1, _rl_first())
    @test _rl_held(bound, gd, _RLR) == (true, LK.FTRUE)
    @test _rl_free(gd, _RLR)
end

@testset "S13RECLK r06: see/1 and tell/1 hold L_SEETELL (pl-file.c pl_see, do_tell)" begin
    gd, ld = _rl_engine()
    id = LK.L_SEETELL
    s = LK.Sopen_string(Vector{UInt8}("a"), 1, "r")
    LK.getStreamContext(ld, s)
    LK.PL_LOCK(gd, LK.L_FILE)
    try
        LK.aliasStream(ld, gd, s, LK.mk_sym(_RLT, :rl_stream))
    finally
        LK.PL_UNLOCK(gd, LK.L_FILE)
    end
    see(name) = LK.pl_see(ld, _rl_atom(ld, name))
    tell(name) = LK.do_tell(ld, _rl_atom(ld, name), LK.mk_sym(_RLT, :write))
    @test _rl_held(() -> see(:rl_stream), gd, id) == (true, true)
    @test LK.Scurin(ld) === s && _rl_free(gd, id)
    @test _rl_held(() -> tell(:rl_stream), gd, id) == (true, true)
    @test LK.Scurout(ld) === s && _rl_free(gd, id)
    # a hook of the open that calls see/1 or tell/1 itself does not take the mutex twice
    for f in (see, tell)
        n = _rl_takes(gd, id) do
            LK.PL_LOCK(gd, id)
            try
                @test f(:rl_stream)
            finally
                LK.PL_UNLOCK(gd, id)
            end
        end
        @test n == 1
    end
    # a file that cannot be opened: the mutex is given back
    @test !see(Symbol(joinpath(@__DIR__, "no_such_dir", "rl_none")))
    @test _rl_free(gd, id)
end
