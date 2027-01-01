# ORIGINAL: the module path (V5c) unit by unit; its differentials against swipl are the qualified contexts of test_builtins_swipl.jl, test_assert_swipl.jl, test_arith_swipl.jl and the others, and MQ6 in test_rules_swipl.jl.
# test/core_lang/test_module_path.jl — V5c's units (port_inventory row V5; as decided since Q-A, and
# by the user, 2026-10-07):
#   * the module table: `system` (index 1, a system module, `unknown` = error) and `user` (index 2,
#     its super `system`), a REAL vector any other name adds to (MOD1: `lookupModule` creates the module
#     a name asks for; until then it raised `NotPortedError`, "R2"; test_module_swipl.jl has the rest);
#   * a definition's module is its index; `getUnknownModule` inherits through the supers;
#   * `autoImport` links a super's definition into the module's procedure; a defined procedure
#     keeps its own, a `P_AUTOLOAD` one imports nothing; `trapUndefined` installs `S_UNDEF` when
#     nothing is found;
#   * `unify_definition`: unqualified from its own module (or a system module under
#     `GP_HIDESYSTEM`), else `Module:…`; `GP_QUALIFY`; a head of fresh variables without
#     `GP_NAMEARITY`;
#   * `PL_strip_module_ex`: the innermost atom qualifier, a module that is no atom
#     (`type_error(module, M)`), a variable (`instantiation_error`), a plain term (the given module,
#     or `user`), a cyclic chain (`type_error(acyclic_term, …)`), and an unknown module created (MOD1).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_mps(x) = lk_sym(_MP, Symbol(x))
_mpf(f, xs::_MP...) = mk_expr(_MP, _MP[_mps(f), xs...])
_mpv() = mk_var(_MP, LK.fresh_var_keys!(1))

@testset "the module table: system, then user, its super" begin
    gd = LK.setupProlog(_MP)            # the table setupProlog builds, before the boot adds the boot modules (LB4 b2)
    # D-0083 disclosure (internal identity: the table's size and the next index): since ALLOC-FIX f (375d2227)
    # initBuildIns! makes PROCEDURE_tune_gc3 = PL_predicate("tune_gc", 3, "prolog") (pl-ext.c:385-386 at 18168e62),
    # and PL_predicate creates the module `prolog` there as upstream's initBuildIns does (pl-ext.c:381-386
    # PL_new_module(ATOM_prolog) for heartbeat0): the table is system, user, prolog (3), not 2; no behaviour moved.
    @test length(gd.modules) == 3 && lk_name(gd.modules[3].atom) === :prolog &&
        gd.modules[3].index == 3
    sys, user = gd.modules
    @test sys === LK.MODULE_system(gd) && user === LK.MODULE_user(gd)
    @test (sys.index, user.index) == (1, 2)
    @test lk_name(sys.atom) === :system && lk_name(user.atom) === :user
    syntax = LK.M_CHARESCAPE | LK.DBLQ_STRING | LK.BQ_CODES | LK.O_RATIONAL_SYNTAX   # since R1c
    @test sys.flags == (syntax | LK.M_SYSTEM | UInt32(LK.UNKNOWN_ERROR)) &&
        isempty((@atomic :acquire sys.supers))
    @test user.flags == syntax && (@atomic :acquire user.supers) == [sys.index]
    @test LK.isCurrentModule(gd.modules, _mps(:user)) === user
    @test LK.isCurrentModule(gd.modules, _mps(:nomod)) === nothing
    @test LK.lookupModule(gd, _mps(:system)) === sys                # found, not created
    @test length(gd.modules) == 3
    # any other name makes a module, appended (MOD1; was NotPortedError "R2"): the next index, its super `user`
    mm = LK.lookupModule(gd, _mps(:mm))
    @test length(gd.modules) == 4 && mm.index == 4 && gd.modules[4] === mm
    @test (@atomic :acquire mm.supers) == [user.index] && lk_name(mm.atom) === :mm
    @test LK.lookupModule(gd, _mps(:mm)) === mm && length(gd.modules) == 4   # found, not created again
    @test LK.isCurrentModule(gd.modules, _mps(:mm)) === mm
    # the unknown flag: system's own, inherited by user
    @test LK.getUnknownModule(gd, sys) == LK.UNKNOWN_ERROR
    @test LK.inheritUnknown(gd, user) == LK.UNKNOWN_ERROR
    # a definition's module is its module's index
    @test LK.lookupProcedure(_mps(:p), 1, user).definition.module_ == user.index
    @test gd.procedures_dc_call_prolog0.definition.module_ == sys.index
    @test gd.procedures_equals2.definition.module_ == sys.index
end

@testset "autoImport and trapUndefined" begin
    gd = LK.setupProlog(_MP)
    ld = LK.PL_local_data{_MP}(gd)
    sys, user = LK.MODULE_system(gd), LK.MODULE_user(gd)
    sysdef = LK.isCurrentProcedure(sym_key(_mps(:rational)), 1, sys).definition
    # nothing in user yet: autoImport creates the procedure and links system's definition
    @test LK.autoImport(gd, _mps(:rational), 1, user) === sysdef
    up = LK.isCurrentProcedure(sym_key(_mps(:rational)), 1, user)
    @test up !== nothing && up.definition === sysdef
    # an undefined user procedure is linked the same way, by trapUndefined
    p = LK.lookupProcedure(_mps(:string), 1, user)
    own = p.definition
    @test own.module_ == user.index
    got = LK.trapUndefined(gd, ld, own)
    @test got === LK.isCurrentProcedure(sym_key(_mps(:string)), 1, sys).definition
    @test p.definition === got
    # a defined user procedure keeps its own: no import
    q = LK.lookupProcedure(_mps(:atom), 1, user)
    LK.setDynamicDefinition!(q.definition, true)                     # defined: P_DYNAMIC
    @test LK.autoImport(gd, _mps(:atom), 1, user) === q.definition
    # an explicit autoload import of its own imports nothing
    r = LK.lookupProcedure(_mps(:var), 1, user)
    r.definition.flags |= LK.P_AUTOLOAD
    @test LK.autoImport(gd, _mps(:var), 1, user) === nothing
    # nothing to import: trapUndefined keeps the definition and installs S_UNDEF
    u = LK.lookupProcedure(_mps(:nowhere), 0, user)
    @test u.definition.codes[1] == LK.S_VIRGIN
    # this database has no boot: the autoloader raises, and the definition stays as it is (SYNC: 11.1.3 72d3b05e8)
    @test LK.trapUndefined(gd, ld, u.definition) === u.definition
    @test ld.exception_term != 0 && u.definition.codes[1] == LK.S_VIRGIN
    LK.PL_clear_exception(ld)
    LK.setAutoload(ld, LK.mk_sym(_MP, Symbol("false")))              # without the autoloader it is undefined for good
    @test LK.trapUndefined(gd, ld, u.definition) === u.definition
    @test u.definition.codes[1] == LK.S_UNDEF
    @test LK.getProcDefinedDefinition(gd, ld, u.definition) === u.definition
end

@testset "unify_definition on a term reference (f3b-4): the same references, on the cells" begin
    gd = LK.setupProlog(_MP)
    ld = LK.PL_local_data{_MP}(gd)
    sys, user = LK.MODULE_system(gd), LK.MODULE_user(gd)
    ud = LK.lookupProcedure(_mps(:p), 2, user).definition
    sd = LK.isCurrentProcedure(sym_key(_mps(:compare)), 3, sys).definition
    z = LK.lookupProcedure(_mps(:z), 0, user).definition
    pi(n, a) = _mpf("/", _mps(n), lk_gnd(_MP, a))
    q(m, t) = _mpf(":", _mps(m), t)
    fid = LK.PL_open_foreign_frame(ld)
    "unify_definition into a fresh reference (and `thehead`), both read off the cells."
    function ref(ctx, def, how)
        t, th = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        @test LK.unify_definition(gd, ld, ctx, t, def, th, how)
        rd(r) = LK.export_cells(ld, LK.cell_export{_MP}(), -(r + 1))
        return rd(t), rd(th)
    end
    for (ctx, def, how, want, plain) in (
        (user, ud, LK.GP_NAMEARITY, pi(:p, 2), pi(:p, 2)),
        (user, sd, LK.GP_NAMEARITY, q(:system, pi(:compare, 3)), pi(:compare, 3)),
        (user, sd, LK.GP_NAMEARITY | LK.GP_HIDESYSTEM, pi(:compare, 3), pi(:compare, 3)),
        (sys, sd, LK.GP_NAMEARITY, pi(:compare, 3), pi(:compare, 3)),
        (user, ud, LK.GP_NAMEARITY | LK.GP_QUALIFY, q(:user, pi(:p, 2)), pi(:p, 2)),
        (sys, z, 0, q(:user, _mps(:z)), _mps(:z))
    )
        r, th = ref(ctx, def, how)
        @test lk_eq(r, want)
        @test lk_eq(th, plain)                              # thehead: the plain reference
    end
    h, _ = ref(user, ud, 0)                                 # a head of fresh variables
    @test lk_name(child(h, 1)) === :p && nchildren(h) == 3 &&
        kind(child(h, 2)) === VAR && kind(child(h, 3)) === VAR &&
        var_key(child(h, 2)) != var_key(child(h, 3))
    LK.PL_discard_foreign_frame(ld, fid)
end

@testset "PL_strip_module_ex" begin
    gd = LK.setupProlog(_MP)
    sys, user = LK.MODULE_system(gd), LK.MODULE_user(gd)
    "Strip the term `t` with module `m` given: `(ok, module, plain, the pending formal)`."
    function strip(t, m=0)
        ld = LK.PL_local_data{_MP}(gd)
        r = LK.PL_new_term_refs(ld, 2)
        LK.putSlotValue!(ld, r + 1, t)
        ok, mod = LK.PL_strip_module_ex(gd, ld, r, m, r + 1)
        formal =
            if ld.exception_term == 0
                nothing
            else
                child(lk_answer(ld, ld.exception_term), 2)
            end
        return (ok, mod, lk_answer(ld, r + 1), formal)
    end
    ok, m, plain, _ = strip(_mpf(":", _mps(:user), _mps(:foo)))
    @test ok && m == user.index && lk_eq(plain, _mps(:foo))
    ok, m, plain, _ = strip(_mpf(":", _mps(:user), _mpf(":", _mps(:system), _mps(:foo))))
    @test ok && m == sys.index && lk_eq(plain, _mps(:foo))           # the innermost
    ok, m, plain, _ = strip(_mps(:foo))                              # plain: user
    @test ok && m == user.index && lk_eq(plain, _mps(:foo))
    ok, m, _, _ = strip(_mps(:foo), sys.index)                       # plain, a module given
    @test ok && m == sys.index
    ok, _, _, formal = strip(_mpf(":", lk_gnd(_MP, 1), _mps(:x)))
    @test !ok && lk_eq(formal, _mpf("type_error", _mps(:module), lk_gnd(_MP, 1)))
    ok, _, _, formal = strip(_mpf(":", _mpv(), _mps(:x)))
    @test !ok && lk_eq(formal, _mps(:instantiation_error))
    # a qualifier naming no module yet creates it (MOD1; was NotPortedError "R2")
    @test LK.isCurrentModule(gd.modules, _mps(:mm)) === nothing
    ok, m, plain, _ = strip(_mpf(":", _mps(:mm), _mps(:x)))
    @test ok && m == 4 && lk_eq(gd.modules[m].atom, _mps(:mm)) && lk_eq(plain, _mps(:x))
    @test LK.isCurrentModule(gd.modules, _mps(:mm)) === gd.modules[4] &&
        length(gd.modules) == 4
    # a cyclic chain X = user:X (on the cells since L1f f3: the term-level `pl_unify!` and
    # `stripModuleName` before): stripModuleName gives up after 100 levels
    ld = LK.PL_local_data{_MP}(gd)
    X = _mpv()
    r = LK.PL_new_term_refs(ld, 2)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, r + 1, X, pvm)
    LK.putSlotValue!(ld, r + 2, _mpf(":", _mps(:user), X), pvm)
    @test LK.PL_unify(ld, r, r + 1)
    ok, _, _ = LK.stripModuleName_cells(ld, -(r + 1))
    # the ball holds a cyclic culprit: read through the FLI, no export
    f, a = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test !ok && LK._PL_get_arg(ld, 1, ld.exception_term, f) &&
        LK._PL_get_arg(ld, 1, f, a) &&
        lk_name(LK.PL_get_atom(ld, a)) === :acyclic_term
end
