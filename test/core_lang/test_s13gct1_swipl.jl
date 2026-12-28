# ORIGINAL: LK-ONLY — predicate locking (S13GCT1: LOCKDEF/UNLOCKDEF of pl-proc.c, pl-index.c, pl-supervisor.c and the compare-and-swap of `GD->clauses.cgc_active`, swipl-devel 18168e629eab); no swipl-devel test counterpart. Expected values are hand-written from the C code (clause counts, locks and flags are fields no Prolog goal reads), except `primary_index` of s13 row pi, printed by the pin's swipl (10.1.20): `[1,1]`.
# allow-new-artifact: S13GCT3, the test of the predicate locking the two S13GCT1 commits added
# test/core_lang/test_s13gct1_swipl.jl
#   * pl-proc.c assertDefinition, retract_clause, setDynamicDefinition, cleanDefinition, maybeUnregisterDirtyDefinition, abolishProcedure,
#     setThreadLocalDefinition, destroyDefinition, pl_garbage_collect_clauses; pl-supervisor.c setSupervisor, setDefaultSupervisor.
#   * A LOCK PLACE is checked by holding L_PREDICATE here while another task runs the operation: with the lock the operation changes nothing
#     until it is released. Each operation is first run once on a predicate of its own, so that no compile time is inside the bounded wait.
#   * No row for cleanDefinition's second place (cleanClauseIndexes: the first place already blocks the task), hashDefinition and
#     set_candidate_indexes (they need an index in the making).
#   * Every wait is bounded (`timedwait`) and ends in a failed test.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13GCT3); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-proc.jl, src/pl-supervisor.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# `w_*` are the warm-up twins of the predicates the rows change
const _S1_PROGRAM = raw"""
:- dynamic s1a/0, w_a/0, s1r/1, w_r/1, s1c/1, w_c/1, s1p/1, s1ab/1, w_ab/1, s1d/1, w_d/1, s1n/0.
s1r(1). s1r(2).  w_r(1). w_r(2).
s1c(1). s1c(2). s1c(3).  w_c(1). w_c(2). w_c(3).
s1ab(1).  w_ab(1).
s1d(1). s1d(2).  w_d(1). w_d(2).
s1p(1). s1p(2).
s1q(1). s1q(2).  w_q(1). w_q(2).
s1s(1). s1s(2).  w_s(1). w_s(2).
g(R) :- s1p(1), !, predicate_property(s1p(_), primary_index(A)), predicate_property(s1p(_), primary_index(B)), R = [A,B].
pi :- g(R), R == [1,1].
"""

function _s1_load()
    f = joinpath(realpath(mktempdir()), "s13gct1.pl")
    write(f, _S1_PROGRAM)
    gd = LK.PL_global_data{_S1}()
    ld = LK.PL_local_data{_S1}(gd)
    ld.GD = gd
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

_proc(gd, name::Symbol, arity::Int) =
    LK.isCurrentProcedure(sym_key(lk_sym(_S1, name)), arity, LK.MODULE_user(gd))
_def(gd, name::Symbol, arity::Int) = _proc(gd, name, arity).definition
_new_def(gd, name::Symbol) =
    LK.lookupProcedure(lk_sym(_S1, name), 0, LK.MODULE_user(gd)).definition

_free(m) = !islocked(m.mutex) && (@atomic m.owner) === nothing && m.lock_count == 0
_predicate_mutex(gd) = gd.mutexes[LK.L_PREDICATE + 1]

"""
Run `f()` on another task while this one holds L_PREDICATE; wait at most `bound` seconds for it to end or for `observe()` to change, read
`observe()`, release, and wait for the end. Answers (whether `f` ended while the lock was held, `observe()` before, while held, after).
"""
function _s1_hold(f, gd, observe; bound=3.0)
    m = _predicate_mutex(gd).mutex
    before = observe()
    local t, early, seen
    lock(m)
    try
        started = Threads.Atomic{Int}(0)
        t = Threads.@spawn begin
            started[] = 1
            f()
        end
        @test timedwait(() -> started[] == 1, 30.0; pollint=0.005) === :ok
        timedwait(() -> istaskdone(t) || observe() != before, bound; pollint=0.005)
        seen = observe()
        early = istaskdone(t)
    finally
        unlock(m)
    end
    ended = timedwait(() -> istaskdone(t), 30.0; pollint=0.005) === :ok
    @test ended
    ended && fetch(t)
    return early, before, seen, observe()
end

"The row of one lock place: `f` waits while the lock is held and does its work after."
function _s1_waits(f, gd, observe)
    early, before, seen, after = _s1_hold(f, gd, observe)
    @test !early
    @test seen == before
    @test after != before                                   # non-vacuity: `f` changes what is observed
    @test _free(_predicate_mutex(gd))
    return nothing
end

"`a` asserted to the 0-arity predicate `name`."
function _s1_assert(gd, ld, name::Symbol)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, lk_sym(_S1, name))
    return LK.assert_term!(gd, ld, t, LK.CL_END)
end

@testset "s13 assert: assertDefinition takes L_PREDICATE (pl-proc.c)" begin
    gd, ld = _s1_load()
    @test _s1_assert(gd, ld, :w_a) !== nothing
    def = _def(gd, :s1a, 0)
    _s1_waits(gd, () -> Int(def.impl_clauses.number_of_clauses)) do
        _s1_assert(gd, ld, :s1a)
    end
end

_retract_first!(gd, def) =
    LK.retract_clause!(gd, nothing, def.impl_clauses.first_clause.clause, LK.gen_t(0))

@testset "s13 retract: retract_clause takes L_PREDICATE (pl-proc.c)" begin
    gd, ld = _s1_load()
    @test _retract_first!(gd, _def(gd, :w_r, 1))
    def = _def(gd, :s1r, 1)
    _s1_waits(gd, () -> Int(def.impl_clauses.number_of_clauses)) do
        _retract_first!(gd, def)
    end
end

@testset "s13 dynamic: setDynamicDefinition takes L_PREDICATE (pl-proc.c)" begin
    gd, ld = _s1_load()
    @test LK.setDynamicDefinition!(gd, _new_def(gd, :w_dy), true)
    def = _new_def(gd, :s1dy)
    _s1_waits(gd, () -> (def.flags & LK.P_DYNAMIC) != 0) do
        LK.setDynamicDefinition!(gd, def, true)
    end
end

@testset "s13 thread_local: setThreadLocalDefinition takes L_PREDICATE (pl-proc.c)" begin
    gd, ld = _s1_load()
    @test LK.setThreadLocalDefinition!(ld, _new_def(gd, :w_tl), true)
    def = _new_def(gd, :s1tl)
    _s1_waits(gd, () -> (def.flags & LK.P_THREAD_LOCAL) != 0) do
        LK.setThreadLocalDefinition!(ld, def, true)
    end
end

function _s1_abolish(gd, ld, name::Symbol)
    proc = _proc(gd, name, 1)
    return LK.abolishProcedure!(gd, ld, proc, gd.modules[proc.definition.module_])
end

@testset "s13 abolish: abolishProcedure takes L_PREDICATE (pl-proc.c)" begin
    gd, ld = _s1_load()
    @test _s1_abolish(gd, ld, :w_ab)
    def = _def(gd, :s1ab, 1)
    _s1_waits(gd, () -> Int(def.impl_clauses.number_of_clauses)) do
        _s1_abolish(gd, ld, :s1ab)
    end
end

@testset "s13 destroy: destroyDefinition takes L_PREDICATE (pl-proc.c)" begin
    gd, ld = _s1_load()
    LK.destroyDefinition!(gd, _def(gd, :w_d, 1))
    def = _def(gd, :s1d, 1)
    _s1_waits(gd, () -> Int(def.impl_clauses.number_of_clauses)) do
        LK.destroyDefinition!(gd, def)
    end
end

"Two clauses of `name/1` erased and collectable; (definition, its dirty info, the start generation)."
function _s1_erased(gd, name::Symbol)
    def = _def(gd, name, 1)
    _retract_first!(gd, def)
    c = def.impl_clauses.first_clause.next
    LK.retract_clause!(gd, nothing, c.clause, LK.gen_t(0))
    ddi = gd.procedures_dirty[def]
    LK.ddi_reset!(ddi)
    @atomic gd._generation += 1                             # a clause erased in the current generation is not garbage
    return def, ddi, LK.global_generation(gd)
end

@testset "s13 clean: cleanDefinition unlinks a clause under L_PREDICATE (pl-proc.c)" begin
    gd, ld = _s1_load()
    wdef, wddi, wstart = _s1_erased(gd, :w_c)
    @test LK.cleanDefinition!(gd, ld, wdef, wddi, wstart, nothing, Ref(true)) == 2
    def, ddi, start = _s1_erased(gd, :s1c)
    _s1_waits(gd, () -> Int(def.impl_clauses.erased_clauses)) do
        LK.cleanDefinition!(gd, ld, def, ddi, start, nothing, Ref(true))
    end
    @test def.impl_clauses.erased_clauses == 0
end

@testset "s13 unregister: maybeUnregisterDirtyDefinition takes L_PREDICATE (pl-proc.c)" begin
    gd, ld = _s1_load()
    for (name, hold) in ((:w_u, false), (:s1u, true))
        def = _new_def(gd, name)
        LK.registerDirtyDefinition!(gd, def)
        @test (def.flags & LK.P_DIRTYREG) != 0
        ddi = LK.ddi_new(def)                       # no goal runs it
        LK.ddi_reset!(ddi)
        if hold
            _s1_waits(gd, () -> (def.flags & LK.P_DIRTYREG) != 0) do
                LK.maybeUnregisterDirtyDefinition!(gd, def, ddi)
            end
        else
            LK.maybeUnregisterDirtyDefinition!(gd, def, ddi)
        end
    end
end

@testset "s13 supervisor: setSupervisor takes L_PREDICATE (pl-supervisor.c)" begin
    gd, ld = _s1_load()
    install(def) = LK.setSupervisor!(
        gd, def, def.code_data.thread_local, eltype(typeof(def.codes_crefs))[]
    )
    install(_def(gd, :w_s, 1))
    def = _def(gd, :s1s, 1)
    _s1_waits(gd, () -> objectid(def.codes)) do
        install(def)
    end
end

@testset "s13 default supervisor: setDefaultSupervisor takes L_PREDICATE (pl-supervisor.c)" begin
    gd, ld = _s1_load()
    LK.setDefaultSupervisor(gd, _def(gd, :w_s, 1))
    def = _def(gd, :s1s, 1)
    @test def.codes === def.code_data.virgin
    _s1_waits(gd, () -> def.codes === def.code_data.virgin) do
        LK.setDefaultSupervisor(gd, def)
    end
end

@testset "s13 two tasks assert and retract one predicate (pl-proc.c assertDefinition, retract_clause)" begin
    gd, ld = _s1_load()
    def = _def(gd, :s1n, 0)
    rounds = 200
    function churn()
        mine = LK.PL_local_data{_S1}(gd)
        mine.GD = gd
        t = LK.PL_new_term_ref(mine)
        ok = 0
        for _ in 1:rounds
            LK.PL_put_atom(mine, t, lk_sym(_S1, :s1n))
            clause = LK.assert_term!(gd, mine, t, LK.CL_END)
            clause === nothing && continue
            ok += LK.retract_clause!(gd, nothing, clause, LK.gen_t(0))
        end
        return ok
    end
    tasks = [Threads.@spawn(churn()) for _ in 1:2]
    ended = timedwait(() -> all(istaskdone, tasks), 120.0; pollint=0.01) === :ok
    @test ended
    if ended
        @test fetch.(tasks) == [rounds, rounds]
        @test def.impl_clauses.number_of_clauses == 0
        @test def.impl_clauses.erased_clauses == 2 * rounds
        n = 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            n += 1
            c = c.next
        end
        @test n == 2 * rounds                               # every clause reference is still linked, erased
        @test def.impl_clauses.last_clause !== nothing &&
            def.impl_clauses.last_clause.next === nothing
        @test _free(_predicate_mutex(gd))
    end
end

@testset "s13 cgc_active: the second caller of a running clause GC collects nothing (pl-proc.c pl_garbage_collect_clauses)" begin
    gd, ld = _s1_load()
    def, _, _ = _s1_erased(gd, :s1c)
    @atomic gd.clauses_cgc_active = true                    # a clause GC is running
    count = gd.clauses_cgc_count
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test gd.clauses_cgc_count == count
    @test def.impl_clauses.erased_clauses == 2
    @test (@atomic gd.clauses_cgc_active)                   # it is not this caller's to clear
    @atomic gd.clauses_cgc_active = false
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test gd.clauses_cgc_count == count + 1
    @test def.impl_clauses.erased_clauses == 0
    @test !(@atomic gd.clauses_cgc_active)
end

@testset "s13 the lock is free after a refusal (pl-proc.c abolishProcedure, setThreadLocalDefinition)" begin
    gd, ld = _s1_load()
    def = _def(gd, :s1r, 1)
    @test !LK.setThreadLocalDefinition!(ld, def, true)      # a predicate with clauses
    @test _free(_predicate_mutex(gd))
    LK.PL_clear_exception(ld)
    tl = _new_def(gd, :s1tlx)
    @test LK.setThreadLocalDefinition!(ld, tl, true)
    @test !LK.setThreadLocalDefinition!(ld, tl, false)      # thread-local to static
    @test _free(_predicate_mutex(gd))
    LK.PL_clear_exception(ld)
    @test !LK.abolishProcedure!(gd, ld, _proc(gd, :s1tlx, 0), LK.MODULE_user(gd))
    @test _free(_predicate_mutex(gd))
end

@testset "s13 a second PL_LOCK by the same task raises (pl-thread.h countingMutexLock: the mutex is not recursive)" begin
    gd, ld = _s1_load()
    LK.PL_LOCK(gd, LK.L_PREDICATE)
    @test_throws ErrorException LK.PL_LOCK(gd, LK.L_PREDICATE)
    LK.PL_UNLOCK(gd, LK.L_PREDICATE)
    @test _free(_predicate_mutex(gd))
end

@testset "s13 pi: predicate_property/2 primary_index, asked twice (pl-proc.c get_predicate_attribute)" begin
    gd, ld = _s1_load()
    proc = _proc(gd, :pi, 0)
    fid = LK.PL_open_foreign_frame(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
        LK.PL_new_term_ref(ld)
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    @test _free(_predicate_mutex(gd))
end

"`\$get_predicate_attribute(name(_), primary_index, V)` called as the foreign predicate it is."
function _s1_primary_index(gd, ld, name::Symbol)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 3)
    goal = mk_expr(_S1, _S1[lk_sym(_S1, name), mk_var(_S1, LK.fresh_var_keys!(1))])
    LK.putSlotValue!(ld, t + 1, goal, LK.PutVarMap())
    LK.PL_put_atom(ld, t + 1, lk_sym(_S1, :primary_index))
    ctx = LK.foreign_context{_S1}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    rc = LK.pl_get_predicate_attribute3_va(ld, t, 3, ctx)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

@testset "s13 pi lock: primary_index of a predicate not yet looked at takes L_PREDICATE (pl-proc.c:3726-3728)" begin
    gd, ld = _s1_load()
    @test _s1_primary_index(gd, ld, :w_q) == LK.FTRUE       # warm-up
    def = _def(gd, :s1q, 1)
    _s1_waits(gd, () -> def.impl_clauses.pindex_verified) do
        _s1_primary_index(gd, ld, :s1q)
    end
end
