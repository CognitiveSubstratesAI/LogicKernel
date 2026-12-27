# ORIGINAL: LK-ONLY — S13DIVCOMP: `'$vm_assert'/3` of pl-comp.c on a thread-local predicate.
# allow-new-artifact: S13DIVCOMP, a repair of '$vm_assert'/3 of pl-comp.c
# test/core_lang/test_s13divcomp_swipl.jl — `def = getProcDefinition(proc)` (pl-comp.c:8455 at 18168e629eab): the clause is added to
# the calling thread's instance of a thread-local predicate, not to the shared definition. swipl 10.1.20:
#   ?- thread_local(tl/1), '$vm_assert'(tl/1, [h_atom(a),i_exitfact], R), tl(X), clause(tl(_), true, R2), R == R2.      X = a
#   and `tl(_)` called in another thread fails.
# Written without a run: the first run is the gate's.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])

# the number of clauses in the chain of `def`
function _count(def)
    n = 0
    cr = def.impl_clauses.first_clause
    while cr !== nothing
        n += 1
        cr = cr.next
    end
    return n
end

# a database, and an engine with an open foreign frame
function _db()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# `'$vm_assert'(tl/1, [h_atom(a), i_exitfact], Ref)`: (result, the clause of Ref or nothing)
function _assert_fact(gd, ld)
    body = LK.mk_nil(_P)
    for x in (_sym(:i_exitfact), _c(:h_atom, _sym(:a)))
        body = LK.mk_expr(_P, _P[_sym(Symbol("[|]")), x, body])
    end
    t0 = LK.PL_new_term_refs(ld, 3)
    LK.putSlotValue!(ld, t0 + 1, _c(Symbol("/"), _sym(:tl), lk_gnd(_P, 1)))
    LK.putSlotValue!(ld, t0 + 2, body)
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    rc = LK.pl_vm_assert3_va(ld, t0, 3, ctx)
    rc == LK.FFALSE && return rc, nothing
    r, c = LK.PL_get_clref(gd, ld, t0 + 2)
    return rc, (r == 1 ? c : nothing)
end

@testset "S13DIVCOMP d01: the clause goes to the thread's instance of a thread-local predicate" begin
    gd, ld = _db()
    proc = LK.lookupProcedure(_sym(:tl), 1, LK.MODULE_user(gd))
    @test LK.setAttrDefinition(ld, proc.definition, LK.P_THREAD_LOCAL, true)
    rc, cl = _assert_fact(gd, ld)
    @test rc == LK.FTRUE && cl !== nothing
    mine = LK.getProcDefinition(gd, ld, proc)
    @test mine !== proc.definition
    @test _count(mine) == 1                             # swipl: tl(X) gives X = a in this thread
    @test _count(proc.definition) == 0                  # swipl: tl(_) fails in another thread
    @test cl !== nothing && cl.predicate === mine       # clause.predicate = def
end

@testset "S13DIVCOMP d02: a shared predicate keeps its one definition" begin
    gd, ld = _db()
    proc = LK.lookupProcedure(_sym(:tl), 1, LK.MODULE_user(gd))
    rc, cl = _assert_fact(gd, ld)
    @test rc == LK.FTRUE && cl !== nothing
    @test LK.getProcDefinition(gd, ld, proc) === proc.definition
    @test _count(proc.definition) == 1
    @test cl !== nothing && cl.predicate === proc.definition
end

# pl-comp.c:4189 `if ( isTerm(*arg) && !ci->islocal )`: the compiler's own state, no query of swipl shows it (a goal clause's
# variables all count as set, so the walk emits nothing there); the code words are the port's own.
@testset "S13DIVCOMP d03: skippedVar enters a compound in a clause, not in a goal clause" begin
    for local_ in (false, true)
        gd, ld = _db()
        user = LK.MODULE_user(gd)
        x, y = LK.mk_var(_P, LK.fresh_var_keys!(1)), LK.mk_var(_P, LK.fresh_var_keys!(1))
        head, body = _c(:sv, y), _c(:q, _c(:f, x), x, y)
        ci = LK.compileInfo{_P}(gd, 1, user, LK.lookupProcedure(_sym(:sv), 1, user))
        LK.analyse_variables!(gd, ci, head, body)
        ci.used_var = falses(length(ci.used_var))
        ci.islocal = local_
        n = length(ci.codes)
        LK.skippedVar!(ci, _c(:f, x))
        @test (length(ci.codes) > n) == !local_             # C_VAR for x inside f(x)
        LK.skippedVar!(ci, x)
        @test length(ci.codes) > n                          # the variable itself: both
    end
end

# The code of a goal clause (`call/1` of a control construct), op by op with every jump: pl-comp.c compileBody with
# `ci->islocal`, which keeps no variable table (`vsave = valt1 = valt2 = NULL`, c:2488-2498, 2592-2595), so no branch gets a
# `C_VAR` and `\+` no `C_JMP` (c:2805-2806). Hand-written from those lines: swipl lists no goal clause (`vm_list/1` takes a predicate).
function _goal_code(goal::_P)
    gd, ld = _db()
    g0 = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g0 + 1, goal)
    cl = LK.compileGoalClause(gd, ld, -(g0 + 1), LK.MODULE_user(gd), ld.lTop)
    cl isa LK.Clause || return Tuple{String, Int}[]
    ops = Tuple{String, Int}[]
    pc = 1
    while pc <= length(cl.codes)
        info = LK.codeTable(cl.codes[pc])
        name = String(info.name)
        jump = 0
        if name in ("C_OR", "C_JMP")
            jump = Int(cl.codes[pc + 1])
        elseif name in ("C_IFTHENELSE", "C_SOFTIF", "C_NOT", "C_DET")    # the choice variable, then the jump
            jump = Int(cl.codes[pc + 2])
        end
        push!(ops, (name, jump))
        pc += 1 + info.arguments
    end
    return ops
end

@testset "S13DIVCOMP d04: a goal clause's control constructs, no variable table" begin
    x, y, z = (LK.mk_var(_P, LK.fresh_var_keys!(1)) for _ in 1:3)
    p, q, r = _c(:p, x), _c(:q, y), _c(:r, z)
    semi(a, b) = _c(Symbol(";"), a, b)
    @test _goal_code(semi(p, q)) == [
        ("C_OR", 5), ("B_VAR1", 0), ("I_CALL", 0), ("C_JMP", 3), ("B_VAR2", 0),
        ("I_DEPART", 0), ("I_EXIT", 0)
    ]
    for (arrow, cond, cut) in
        ((:->, "C_IFTHENELSE", "C_CUT"), (Symbol("*->"), "C_SOFTIF", "C_SOFTCUT"))
        @test _goal_code(semi(_c(arrow, p, q), r)) == [
            (cond, 10), ("B_VAR1", 0), ("I_CALL", 0), (cut, 0), ("B_VAR2", 0),
            ("I_DEPART", 0), ("C_JMP", 4), ("B_VAR", 0), ("I_DEPART", 0), ("I_EXIT", 0)
        ]
    end
    @test _goal_code(_c(Symbol("\\+"), p)) == [
        ("C_NOT", 6), ("B_VAR1", 0), ("I_CALL", 0), ("C_CUT", 0), ("C_FAIL", 0),
        ("I_EXIT", 0)
    ]
    @test _goal_code(_c(Symbol("\$"), p)) == [
        ("C_DET", 7), ("B_VAR1", 0), ("I_CALL", 0), ("C_DETTRUE", 0), ("C_JMP", 1),
        ("C_DETFALSE", 0), ("I_EXIT", 0)
    ]
end

# does `'$xr_member'(Clause, obj)` succeed for the instantiated `obj`?
function _xr_has(gd, ld, cl, obj::_P)::Bool
    t0 = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_clref(gd, ld, t0, cl)
    LK.putSlotValue!(ld, t0 + 2, obj)
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    return LK.pl_xr_member2_va(ld, t0, 2, ctx) == LK.FTRUE
end

# `getProcDefinition` on both sides of `'$xr_member'`'s comparison and in wouldBindToDefinition (pl-comp.c:7687, 7818, 7829). swipl 10.1.20:
#   ?- thread_local(tl/1), assertz((p(X) :- tl(X))), clause(p(_), _, R), '$xr_member'(R, user:tl(_)).               true
#      the same with system:tl(_): false
#   ?- system:thread_local(system:stl/1), assertz((q(X) :- stl(X))), clause(q(_), _, R), '$xr_member'(R, system:stl(_)).   true
@testset "S13DIVCOMP d05: '\$xr_member'/2 finds a thread-local predicate, also through the super module" begin
    gd, ld = _db()
    user, system = LK.MODULE_user(gd), LK.MODULE_system(gd)
    x = LK.mk_var(_P, LK.fresh_var_keys!(1))
    function rule(h, b)
        return LK.compileClause(
            gd, ld, h, b, LK.lookupProcedure(LK.child(h, 1), 1, user), user
        )
    end
    qualified(m, name) = _c(:(:), _sym(m), _c(name, LK.mk_var(_P, LK.fresh_var_keys!(1))))
    tl = LK.lookupProcedure(_sym(:tl), 1, user)
    @test LK.setAttrDefinition(ld, tl.definition, LK.P_THREAD_LOCAL, true)
    cp = rule(_c(:p, x), _c(:tl, x))
    @test _xr_has(gd, ld, cp, qualified(:user, :tl))
    @test !_xr_has(gd, ld, cp, qualified(:system, :tl))
    stl = LK.lookupProcedure(_sym(:stl), 1, system)
    @test LK.setAttrDefinition(ld, stl.definition, LK.P_THREAD_LOCAL, true)
    cq = rule(_c(:q, x), _c(:stl, x))
    @test _xr_has(gd, ld, cq, qualified(:system, :stl))
end

# pl-comp.c:905-909 and 1369-1370: AVARS_MAX, which compileClause raises as `representation_error(max_frame_size)`. No clause of a test
# reaches 10^9 variables, in swipl neither: the analysis is asked at the bound itself.
@testset "S13DIVCOMP d06: the variable analysis answers AVARS_MAX past MAX_VARIABLES" begin
    gd, _ = _db()
    user = LK.MODULE_user(gd)
    x = LK.mk_var(_P, LK.fresh_var_keys!(1))
    info() = LK.compileInfo{_P}(gd, 0, user, LK.lookupProcedure(_sym(:mv), 0, user))
    top = LK.MAX_VARIABLES
    @test LK.analyseVariables2!(gd, info(), x, top, 0, false) == LK.AVARS_MAX
    @test LK.analyseVariables2!(gd, info(), x, top - 1, 0, false) == top
    for (argvars, answer) in ((top, LK.AVARS_MAX), (top - 1, top))
        ci = info()
        ci.islocal = true                                   # the variable is counted, and no variable table is made
        ci.argvars = argvars
        @test LK.analyse_variables!(gd, ci, nothing, x) == answer
    end
end
