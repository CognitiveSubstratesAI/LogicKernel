# ORIGINAL: S13BIG1 — the collection of procedures created at runtime (pl-proc.c "PROCEDURE GC", swipl-devel ff01f74d8 as it stands in
# af9e2e7e, 11.1.0): what makes a procedure volatile, what keeps it from the collector (the hazard, a counted reference, a frame or a
# predicate access), what pins it, and which predicates see it. The goals are upstream's own (tests/GC/test_proc_gc.pl, run by
# test/core_lang/test_s13up_gc2.jl); no Prolog goal shows the states below, whose expected values are read from the C function named in the
# testset (`git show af9e2e7e:src/pl-proc.c`).
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — procedures are found by the name symbol of the term type: src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_bga(x) = lk_sym(_BG, Symbol(x))

"A database without a boot, its engine with a foreign frame open; `gc_code` is the level of the flag of that name."
function _bg_new(gc_code::Int=LK.GC_CODE_PROCEDURE)
    gd = LK.PL_global_data{_BG}()
    ld = LK.PL_local_data{_BG}(gd)
    ld.GD = gd
    @atomic gd.modules.gc_sync.gc_level = gc_code
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_bg_key(name, arity) = (sym_key(_bga(name)), arity)
"The procedure `name/arity` as the table of `m` holds it: a lookup of the engine would pin it."
_bg_proc(m, name, arity) = get(m.procedures, _bg_key(name, arity), nothing)
_bg_flags(p) = @atomic p.flags
_bg_refs(p) = Int(@atomic p.references)
"The stub call/N makes for the undefined `name/0`."
_bg_stub(gd, ld, name, m=LK.MODULE_user(gd)) =
    LK.resolveVolatileProcedure(gd, ld, _bga(name), 0, m)
_bg_unhazard(ld) = (@atomic ld.volatile_procedure = nothing; nothing)
function _bg_assert(gd, ld, text::String)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) || error("read failed")
    return LK.assert_term!(gd, ld, t, 0, LK.CL_END, nothing, nothing, 0, 0)
end

@testset "bg1: the stub of the meta-call is volatile and kept by the hazard only (resolveVolatileProcedure, markVolatileProcedures)" begin
    gd, ld = _bg_new()
    user = LK.MODULE_user(gd)
    size0, defs0 = user.code_size, @atomic user.definitions
    p = _bg_stub(gd, ld, :bg_a)
    @test _bg_flags(p) == LK.PROC_VOLATILE | LK.PROC_CANDIDATE && _bg_refs(p) == 0
    @test _bg_proc(user, :bg_a, 0) === p && (@atomic ld.volatile_procedure) === p
    @test _bg_stub(gd, ld, :bg_a) === p                     # found again, not made again
    @test user.code_size == size0 + LK.SIZEOF_PROC &&
        (@atomic user.definitions) == defs0 + 1

    @test LK.collectVolatileProcedures(gd, ld) == 0         # the hazard
    @test _bg_proc(user, :bg_a, 0) === p && _bg_flags(p) & LK.PROC_DESTROY == 0
    _bg_unhazard(ld)
    @test LK.collectVolatileProcedures(gd, ld) == 1
    @test _bg_proc(user, :bg_a, 0) === nothing && _bg_flags(p) & LK.PROC_DESTROY != 0
    @test user.code_size == size0 && (@atomic user.definitions) == defs0
    @test gd.modules.gc_sync.procedures_collected == 1
    @test (@atomic gd.modules.gc.procedures_candidates) === nothing
    @test (@atomic gd.modules.gc_sync.procedures_created) == 0
end

@testset "bg2: a counted reference and a predicate access keep a volatile procedure (collectVolatileProcedures)" begin
    gd, ld = _bg_new()
    user = LK.MODULE_user(gd)
    p = LK.lookupBodyProcedureRef(gd, ld, _bga(:bg_b), 0, user)     # as the compiler
    @test _bg_refs(p) == 1 && _bg_flags(p) & LK.PROC_VOLATILE != 0
    @test LK.collectVolatileProcedures(gd, ld) == 0 && _bg_proc(user, :bg_b, 0) === p
    @test _bg_flags(p) & LK.PROC_DESTROY == 0
    LK.releaseProcedureRef(p)

    LK.pushPredicateAccessObj!(ld, gd, p.definition)
    @test LK.collectVolatileProcedures(gd, ld) == 0 && _bg_proc(user, :bg_b, 0) === p
    @test _bg_flags(p) & LK.PROC_DESTROY == 0
    LK.popPredicateAccess!(ld, p.definition)
    @test LK.collectVolatileProcedures(gd, ld) == 1 && _bg_proc(user, :bg_b, 0) === nothing
end

@testset "bg3: lookups act as if a volatile procedure does not exist, or pin it (isCurrentProcedure, pinCurrentProcedure, lookupProcedure)" begin
    gd, ld = _bg_new()
    user = LK.MODULE_user(gd)
    for (name, look) in (
        (:bg_c, () -> LK.pinCurrentProcedure(_bg_key(:bg_c, 0)..., user)),
        (:bg_d, () -> LK.lookupProcedure(_bga(:bg_d), 0, user))
    )
        p = _bg_stub(gd, ld, name)
        _bg_unhazard(ld)
        @test LK.isCurrentProcedure(_bg_key(name, 0)..., user) === nothing
        @test LK.isCurrentProcedureRef(ld, _bg_key(name, 0)..., user) === nothing
        @test _bg_flags(p) & LK.PROC_VOLATILE != 0 && _bg_refs(p) == 0
        @test look() === p
        @test _bg_flags(p) == LK.PROC_PINNED | LK.PROC_CANDIDATE
        @test LK.collectVolatileProcedures(gd, ld) == 0 && _bg_proc(user, name, 0) === p
        @test _bg_flags(p) == LK.PROC_PINNED                # no longer a candidate
        @test (@atomic gd.modules.gc.procedures_candidates) === nothing
    end
    # a procedure that was collected after the caller read it from the table
    p = _bg_stub(gd, ld, :bg_e)
    _bg_unhazard(ld)
    @test LK.collectVolatileProcedures(gd, ld) == 1
    @test LK.pinProcedure(user, _bg_key(:bg_e, 0), p, true) === nothing
    @test !LK.acquireTableProcedure(user, _bg_key(:bg_e, 0), p) && _bg_refs(p) == 0
end

@testset "bg4: abolishing a procedure that is not pinned makes it a candidate, an assert ends that (abolishedProcedure, unvolatileProcedure)" begin
    gd, ld = _bg_new()
    user = LK.MODULE_user(gd)
    @test _bg_assert(gd, ld, "bg_f") !== nothing
    p = _bg_proc(user, :bg_f, 0)
    @test _bg_flags(p) & (LK.PROC_PINNED | LK.PROC_VOLATILE) == 0
    @test LK.collectVolatileProcedures(gd, ld) == 0         # defined: the cell goes, the procedure stays
    @test _bg_flags(p) & LK.PROC_CANDIDATE == 0 && _bg_proc(user, :bg_f, 0) === p

    @test LK.abolishProcedure!(gd, ld, p, user)
    @test _bg_flags(p) == LK.PROC_VOLATILE | LK.PROC_CANDIDATE
    @test LK.isCurrentProcedure(_bg_key(:bg_f, 0)..., user) === nothing
    @test _bg_assert(gd, ld, "bg_f") !== nothing
    @test _bg_proc(user, :bg_f, 0) === p && _bg_flags(p) & LK.PROC_VOLATILE == 0
    @test LK.collectVolatileProcedures(gd, ld) == 0 && _bg_proc(user, :bg_f, 0) === p

    @test LK.abolishProcedure!(gd, ld, p, user)
    @test LK.pl_garbage_collect_clauses!(gd, ld)            # the clauses first, which hold the definition, then the procedure
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test _bg_proc(user, :bg_f, 0) === nothing

    q = LK.lookupProcedure(_bga(:bg_g), 0, user)            # pinned
    @test LK.abolishProcedure!(gd, ld, q, user) && _bg_flags(q) == LK.PROC_PINNED
end

@testset "bg5: without procedure GC every new procedure is pinned (procedureGCEnabled, disableProcedureGC)" begin
    for off in (:level, :profiler)
        gd, ld = _bg_new(off === :level ? LK.GC_CODE_CLAUSE : LK.GC_CODE_PROCEDURE)
        off === :profiler && LK.disableProcedureGC(gd)
        p = _bg_stub(gd, ld, :bg_h)
        @test _bg_flags(p) == LK.PROC_PINNED
        r = LK.lookupProcedureRef(gd, ld, _bga(:bg_i), 1, LK.MODULE_user(gd))
        @test _bg_flags(r) == LK.PROC_PINNED && _bg_refs(r) == 1
        @test LK.collectVolatileProcedures(gd, ld) == 0
    end
end

@testset "bg6: the candidates of a module go with it, the others stay (purgeProcedureCandidates)" begin
    gd, ld = _bg_new()
    m = LK.lookupModule(gd, _bga(:bg_mod))
    p, q = _bg_stub(gd, ld, :bg_j), _bg_stub(gd, ld, :bg_j, m)
    _bg_unhazard(ld)
    @test p !== q
    LK.purgeProcedureCandidates(gd, m)
    c = @atomic gd.modules.gc.procedures_candidates
    @test c !== nothing && c.procedure_ === p && c.next === nothing
    @test LK.collectVolatileProcedures(gd, ld) == 1 && _bg_proc(m, :bg_j, 0) === q
end

@testset "bg7: '\$c_current_predicate'/2 reports a volatile procedure if a clause calls it (pl_current_predicate)" begin
    gd, ld = _bg_new()
    ctx = LK.control_t{_BG}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    p = _bg_stub(gd, ld, :bg_k)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, a + 1, _bga(:bg_k))
    @test LK.pl_current_predicate(ld, a, a + 1, ctx) == LK.FFALSE
    LK.acquireProcedureRef(p)
    @test LK.pl_current_predicate(ld, a, a + 1, ctx) == LK.FTRUE
    @test sym_key(LK.PL_get_atom(ld, a)) == sym_key(_bga(:bg_k))
    LK.releaseProcedureRef(p)
    @test _bg_flags(p) & LK.PROC_VOLATILE != 0 && _bg_refs(p) == 0
end

@testset "bg8: retractall/1 and hasVisibleProcedure give their reference back and do not pin (retractall)" begin
    gd, ld = _bg_new()
    user = LK.MODULE_user(gd)
    ctx = LK.control_t{_BG}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits("bg_l(_)")), t)
    @test LK.pl_retractall1_va(ld, t, 1, ctx) == LK.FTRUE   # makes it dynamic: nothing to retract
    p = _bg_proc(user, :bg_l, 1)
    @test p !== nothing && _bg_refs(p) == 0 && _bg_flags(p) & LK.PROC_PINNED == 0
    @test _bg_assert(gd, ld, "bg_l(1)") !== nothing
    @test LK.hasVisibleProcedure(gd, ld, _bga(:bg_l), 1, user) && _bg_refs(p) == 0
    @test LK.pl_retractall1_va(ld, t, 1, ctx) == LK.FTRUE
    @test p.definition.impl_clauses.number_of_clauses == 0
    @test _bg_refs(p) == 0 && _bg_flags(p) & (LK.PROC_PINNED | LK.PROC_VOLATILE) == 0
end

@testset "bg9: the replay of the boot files' imports leaves the links of autoImport, which are pinned only (src/pl-qlf.jl)" begin
    gd, ld = _bg_new()
    user, system = LK.MODULE_user(gd), LK.MODULE_system(gd)
    m = LK.lookupModule(gd, _bga(:bg_lib))
    link = LK.lookupProcedure(_bga(:bg_link), 0, m).definition
    weak = LK.lookupProcedure(_bga(:bg_weak), 0, m).definition
    @test LK.importDefinitionModule(gd, ld, user, link, 0)          # what autoImport leaves: no import flag
    @test LK.importDefinitionModule(gd, ld, user, weak, Int(LK.PROC_WEAK))
    @test _bg_flags(_bg_proc(user, :bg_link, 0)) == LK.PROC_PINNED
    @test LK.replay_boot_imports!(gd, ld) == 1
    @test _bg_proc(user, :bg_link, 0).definition === link
    @test _bg_proc(system, :bg_link, 0) === nothing &&
        _bg_proc(user, :bg_weak, 0) === nothing
    s = _bg_proc(system, :bg_weak, 0)
    @test s.definition === weak && _bg_flags(s) == LK.PROC_WEAK | LK.PROC_PINNED
    @test weak.shared == 2 && link.shared == 2
end
