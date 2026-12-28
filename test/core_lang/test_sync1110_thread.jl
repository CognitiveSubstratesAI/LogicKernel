# ORIGINAL: white-box rows of S13TGTI: the changes of pl-thread.c from V10.1.21 to af9e2e7e (11.1.0): who may create the handle of a thread, the mutex
# of an engine's handle, `thread_property(E, thread(T))` under the handle mutex, popping a predicate reference out of order, a localised definition.
# No Prolog goal shows them; every expected value is read from the C function named in the testset (`git show af9e2e7e:src/pl-thread.c`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the handle's atom and its references, on every term type: src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _tg_new()
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    ld.GD = gd
    return gd, ld
end
_tg_count(gd, w) =
    Int(LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references))

@testset "tgi1: only the owner creates the handle of a reserved thread (create_thread_handle_)" begin
    gd, ld = _tg_new()
    info = LK.alloc_thread(gd)
    @test info.status == LK.PL_THREAD_RESERVED
    @test LK.create_thread_handle_(gd, info, false) === nothing && info.symbol == 0
    # unify_thread_id() of such a thread answers its integer id
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_thread_id(ld, t, info) && LK.PL_get_integer(ld, t) == info.pl_tid
    h = LK.create_thread_handle(gd, info)
    @test h.info === info && LK.create_thread_handle_(gd, info, false) === h      # the one that exists is for everybody
    @test _tg_count(gd, info.symbol) == 2
    # a thread that runs: everybody
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    @test LK.create_thread_handle_(gd, info, false).info === info
end

@testset "tgi2: the mutex of an engine whose handle was made too early (init_interactor_mutex)" begin
    gd, ld = _tg_new()
    info = LK.alloc_thread(gd)
    h = LK.create_thread_handle(gd, info)
    @test h.interactor_mutex === nothing
    info.is_engine = true
    @test LK.init_interactor_mutex(h) === nothing
    m = h.interactor_mutex
    @test m isa ReentrantLock
    LK.init_interactor_mutex(h)
    @test h.interactor_mutex === m
end

@testset "tgi3: the thread an engine runs in (thread_thread_property)" begin
    gd, ld = _tg_new()
    engine = LK.alloc_thread(gd)
    engine.is_engine = true
    t = LK.PL_new_term_ref(ld)
    @test !LK.thread_thread_property(ld, engine, t)              # no handle: info->symbol is 0
    eh = LK.create_thread_handle(gd, engine)
    @test !LK.thread_thread_property(ld, engine, t)              # it runs in no thread
    runner = LK.alloc_thread(gd)
    rh = LK.create_thread_handle(gd, runner)
    eh.interactor_thread = rh.symbol
    @test LK.thread_thread_property(ld, engine, t) &&
        lk_eq(LK.PL_get_atom(ld, t), rh.symbol)
    @test _tg_count(gd, runner.symbol) == 1                      # registered and unregistered
    @test !islocked(gd.thread.handle_mutex)
    rh.alias = lk_sym(_TG, :runner)                              # the handle has it, as in upstream's thread_handle
    t = LK.PL_new_term_ref(ld)
    @test LK.thread_thread_property(ld, engine, t) &&
        lk_eq(LK.PL_get_atom(ld, t), lk_sym(_TG, :runner))
    @test _tg_count(gd, runner.symbol) == 1
end

@testset "tgi4: a pop out of order moves the later entries down and leaves the top (popPredicateAccessOutOfOrder)" begin
    gd = LK.setupProlog(_TG)
    ld = LK.PL_local_data{_TG}(gd)
    refs = ld.predicate_references
    defs = [
        LK.lookupProcedure(lk_sym(_TG, n), 0, LK.MODULE_user(gd)).definition for
        n in (:tg_a, :tg_b, :tg_c)
    ]
    foreach(d -> LK.pushPredicateAccessObj!(ld, gd, d), defs)
    LK.popPredicateAccessOutOfOrder!(ld, refs, defs[1])
    @test length(refs) == 3
    @test [LK.def_ref(refs, i).predicate for i in 1:2] == defs[2:3]
    @test !islocked(ld.scan_lock)
    @atomic refs.top = 2
    LK.popPredicateAccess!(ld, defs[2])
    @test length(refs) == 1 && LK.def_ref(refs, 1).predicate === defs[3]
    LK.popPredicateAccess!(ld, defs[3])
    @test length(refs) == 0 && LK.def_ref(refs, 1).predicate === nothing
end

@testset "tgi5: a localised definition has no index fill and no old assessments (localiseDefinition)" begin
    gd = LK.setupProlog(_TG)
    ld = LK.PL_local_data{_TG}(gd)
    def = LK.lookupProcedure(lk_sym(_TG, :tg_local), 1, LK.MODULE_user(gd)).definition
    def.last_erased = LK.gen_t(7)
    @atomic def.filling = UInt32(1)
    @atomic def.erased_args = LK.arg_info[]
    loc = LK.localiseDefinition(gd, ld, def)
    @test loc !== def && loc.last_erased == LK.gen_t(0)
    @test (@atomic loc.filling) == 0 && (@atomic loc.erased_args) === nothing
end
