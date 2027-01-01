# ORIGINAL: LK-ONLY — COMP3 of pl-comp.c: the instruction-table set-up, the VMI lister, the merge-table builders and the small readers. The expected values are written by hand from the C source (pin 18168e62); where swipl can answer (redefine_system_predicate/1) its answer is quoted in a comment.
# allow-new-artifact: COMP3, the test of the 18 functions pl-comp.c still lacked (evidence/COMP3/handoff.md)
# test/core_lang/test_comp3_swipl.jl — what COMP3 added, checked on the code (pin 18168e62):
#   * `checkCodeTable`, `initWamTable`, `cleanupWamTable`, `separate_vmi` (pl-comp.c:1637-1700): the table agrees with the opcode constants;
#   * the merge-table builders `mergeCount`, `addMerge!`, `mergeSeq!`, `mergeStep!`, `cleanupMerge!`: the table the C `initVMIMerge`
#     body builds (pl-comp.c:1876-1888) equals the kernel's constant function `initVMIMerge`, entry for entry;
#   * `vm_list` (`%-3zd %s` per instruction), `stepDynPC`, `clauseBodyContext`, `wouldBindToDefinition`, `PL_unify_predicate`,
#     `output_indirect!`, `free_compiler_warnings!`, `clearVarTable!`;
#   * `redefine_system_predicate/1` (pl-comp.c:5244-5265) and its place in the registration table;
#   * `PL_assert` (pl-comp.c:9225-9234);
#   * `not_breakable` (pl-comp.c:8621) and `'$xr_member'/2` (pl-comp.c:7703): expected values hand-written from the C source (swipl cannot answer
#     here: `$xr_member` needs the reference of a clause of a loaded predicate and its answer order is the operands' order in the code array).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))

# a database and an engine with an open foreign frame
function _db()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# a term reference holding the term `x`
function _ref(ld, x::_P)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x)
    return t
end

# the reference's term as text: atoms by name, compounds `name(args)`, a variable `_`, a ground value by `repr`
function _show(t::_P)::String
    k = LK.kind(t)
    k === LK.SYM && return LK.sym_text(t)
    k === LK.VAR && return "_"
    k === LK.GND && return repr(lk_value(t))
    return _show(LK.child(t, 1)) * "(" *
           join([_show(LK.child(t, i)) for i in 2:LK.nchildren(t)], ",") * ")"
end
_shown(ld, t::Int) = _show(lk_answer(ld, t))

# the formal part of the pending exception as texts, the exception cleared (nothing: none pending)
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM ? LK.sym_text(c) : "<other>")
        end
    end
    LK.PL_clear_exception(ld)
    return out
end

# the clause of `head` (and `body`) compiled into module `m`, a clause of a predicate of `user` (never asserted)
function _clause(
    gd,
    ld,
    head::_P,
    body::Union{Nothing, _P}=nothing;
    m=LK.MODULE_user(gd),
    pm=LK.MODULE_user(gd)
)
    proc = LK.lookupProcedure(LK.child(head, 1), LK.nchildren(head) - 1, pm)
    return LK.compileClause(gd, ld, head, body, proc, m)
end

# the instruction positions and names of clause `cl`, walked by `decode`/`stepPC`
function _walk(cl)
    out = Tuple{Int, String}[]
    pc = LK.Code(cl, 1)
    while pc.pc <= length(cl.codes)
        push!(out, (pc.pc, string(LK.codeTable(LK.decode(pc)).name)))
        pc = LK.stepPC(pc)
    end
    return out
end

@testset "COMP3 c01: checkCodeTable, initWamTable, cleanupWamTable, separate_vmi" begin
    @test LK.checkCodeTable() === nothing
    @test LK.I_HIGHEST == length(LK._CODE_TABLE)
    @test LK.I_HIGHEST == Int(LK.T_CHECKWAKEUP) + 1
    @test all(i -> getglobal(LK, LK._CODE_TABLE[i].name) == LK.code(i - 1), 1:LK.I_HIGHEST)  # slot n holds the instruction numbered n
    @test LK.initWamTable() isa LK.PL_code_data
    @test LK.cleanupWamTable() === nothing
    @test LK.separate_vmi(0) === nothing && LK.separate_vmi(7) === nothing
end

@testset "COMP3 c02: free_compiler_warnings!, clearVarTable!" begin
    gd, ld = _db()
    user = LK.MODULE_user(gd)
    proc = LK.lookupProcedure(_sym(:comp3_cw), 0, user)
    ci = LK.compileInfo{_P}(gd, 0, user, proc)
    ci.warnings = [LK.c_warning{_P}(LK.cw_defs[1], 0, _P[])]
    @test ci.warnings !== nothing && length(ci.warnings) == 1
    @test LK.free_compiler_warnings!(ci) === nothing
    @test ci.warnings === nothing
    @test LK.free_compiler_warnings!(ci) === nothing                  # freeing nothing is fine
    ci.used_var = trues(5)
    ci.used_var[2] = false
    @test LK.clearVarTable!(ci) === nothing
    @test length(ci.used_var) == 5 && !any(ci.used_var)              # every entry clear, the size kept
end

@testset "COMP3 c03: the merge-table builders" begin
    t = LK.new_merge_table()
    @test length(t) == LK.I_HIGHEST && all(isnothing, t)
    e = LK._merge_end()
    @test e.code == LK.I_HIGHEST
    @test LK.mergeCount([e]) == 0
    # the table upstream's initVMIMerge builds (pl-comp.c:1876-1888), compared with the constant function
    LK.mergeStep!(t, LK.H_VOID_N, LK.H_VOID)
    LK.mergeSeq!(t, LK.H_VOID, LK.H_VOID, LK.H_VOID_N, 1, LK.code(2))
    for c1 in (LK.H_VOID_N, LK.H_VOID)
        for c2 in (LK.I_ENTER, LK.I_EXITFACT, LK.I_SSU_COMMIT, LK.I_SSU_CHOICE, LK.H_POP)
            LK.mergeSeq!(t, c1, c2, c2, 0)
        end
    end
    for c1 in (LK.H_VOID_N, LK.H_VOID)
        l = t[Int(c1) + 1]
        @test l !== nothing
        @test LK.mergeCount(l) == 6
        @test l[end].code == LK.I_HIGHEST                              # the list stays ended
        @test Tuple(l[1:6]) == LK.initVMIMerge(c1)
    end
    @test count(!isnothing, t) == 2                                    # no other slot is touched
    # addMerge!: a fresh slot, then the second entry after the first, the end kept
    t2 = LK.new_merge_table()
    m1 = LK.vmi_merge(LK.H_ATOM, LK.VMI_REPLACE, LK.H_ATOM, 0, LK.code(0))
    m2 = LK.vmi_merge(LK.H_FIRSTVAR, LK.VMI_STEP_ARGUMENT, LK.code(0), 0, LK.code(0))
    LK.addMerge!(t2, LK.H_VOID, m1)
    @test t2[Int(LK.H_VOID) + 1] == [m1, e]
    LK.addMerge!(t2, LK.H_VOID, m2)
    @test t2[Int(LK.H_VOID) + 1] == [m1, m2, e]
    @test LK.mergeCount(t2[Int(LK.H_VOID) + 1]) == 2
    @test count(!isnothing, t2) == 1
    # mergeSeq!: the operand is kept for one, dropped for none, and a second operand is refused
    t3 = LK.new_merge_table()
    LK.mergeSeq!(t3, LK.H_VOID, LK.H_VOID, LK.H_VOID_N, 1, LK.code(9))
    LK.mergeSeq!(t3, LK.H_VOID, LK.H_ATOM, LK.H_ATOM, 0, LK.code(9))
    l3 = t3[Int(LK.H_VOID) + 1]
    @test l3[1] == LK.vmi_merge(LK.H_VOID, LK.VMI_REPLACE, LK.H_VOID_N, 1, LK.code(9))
    @test l3[2] == LK.vmi_merge(LK.H_ATOM, LK.VMI_REPLACE, LK.H_ATOM, 0, LK.code(0))
    @test_throws ArgumentError LK.mergeSeq!(t3, LK.H_VOID, LK.H_VOID, LK.H_VOID_N, 2)
    @test LK.mergeCount(l3) == 2                                       # the refused call added nothing
    # mergeStep!
    t4 = LK.new_merge_table()
    LK.mergeStep!(t4, LK.H_VOID_N, LK.H_VOID)
    @test t4[Int(LK.H_VOID_N) + 1][1] ==
        LK.vmi_merge(LK.H_VOID, LK.VMI_STEP_ARGUMENT, LK.code(0), 0, LK.code(0))
    # cleanupMerge!: every slot empty again
    @test LK.cleanupMerge!(t) === nothing
    @test length(t) == LK.I_HIGHEST && all(isnothing, t)
    # ... also the LAST slot (the table the C code frees is filled to its end; kills COMP3-M9)
    t5 = LK.new_merge_table()
    for i in 1:LK.I_HIGHEST
        t5[i] = [LK._merge_end()]
    end
    @test !any(isnothing, t5)
    @test LK.cleanupMerge!(t5) === nothing
    @test all(isnothing, t5)
end

@testset "COMP3 c04: vm_list and stepDynPC" begin
    gd, ld = _db()
    cl = _clause(gd, ld, _c(:comp3_f, _sym(:a)))
    walk = _walk(cl)
    @test length(walk) >= 2
    @test walk[end][2] == "I_EXITFACT"
    start = LK.Code(cl, 1)
    io = IOBuffer()
    @test LK.vm_list(gd, io, start, nothing) === nothing
    expected = join([
        rpad(string(pc - 1), 3) * " " * lowercase(n) * "\n" for (pc, n) in walk
    ])   # C: "%-3zd %s\n", the offset from the start
    @test String(take!(io)) == expected                                # (no end: up to the first exit instruction, which is the last one)
    @test startswith(expected, "0   ")
    # an end position: only the instructions before it
    stop = LK.Code(cl, walk[2][1])
    io = IOBuffer()
    LK.vm_list(gd, io, start, stop)
    @test String(take!(io)) == rpad("0", 3) * " " * lowercase(walk[1][2]) * "\n"
    io = IOBuffer()
    LK.vm_list(gd, io, start, start)                                       # an empty range lists nothing
    @test String(take!(io)) == ""
    # stepDynPC: the position of the operands (the opcode's slot + 1) goes past them
    for (pc, _) in walk
        p = LK.Code(cl, pc)
        info = LK.codeTable(LK.decode(p))
        q = LK.stepDynPC(LK.Code(cl, pc + 1), info)
        @test q.pc == LK.stepPC(p).pc == pc + 1 + info.arguments
        @test q.codes === cl.codes
    end
end

@testset "COMP3 c05: clauseBodyContext" begin
    gd, ld = _db()
    user = LK.MODULE_user(gd)
    qm = LK.lookupModule(gd, _sym(:comp3_qm))
    @test qm.index != user.index
    # a fact, and a rule compiled into its own module: the predicate's module
    cl1 = _clause(gd, ld, _c(:comp3_c1, _v()))
    @test (cl1.flags & LK.CL_BODY_CONTEXT) == 0
    @test LK.clauseBodyContext(gd, cl1) == user.index
    cl2 = _clause(gd, ld, _c(:comp3_c2, _sym(:x)), _sym(:comp3_g))
    @test (cl2.flags & LK.CL_BODY_CONTEXT) == 0
    @test LK.clauseBodyContext(gd, cl2) == user.index
    # a rule of a predicate of `user` compiled in module `qm`: the body runs in `qm` (I_CONTEXT's operand)
    cl3 = _clause(gd, ld, _c(:comp3_c3, _sym(:x)), _sym(:comp3_g); m=qm)
    @test (cl3.flags & LK.CL_BODY_CONTEXT) != 0
    @test LK.I_CONTEXT in [LK.decode(LK.Code(cl3, pc)) for (pc, _) in _walk(cl3)]
    @test LK.clauseBodyContext(gd, cl3) == qm.index
    @test LK.clauseBodyContext(gd, cl3) != cl3.predicate.module_   # not the predicate's module
    # a rule of a predicate of `qm`, compiled in `qm`: no context word, the predicate's module (not `user`)
    cl4 = _clause(gd, ld, _c(:comp3_c4, _sym(:x)), _sym(:comp3_g); m=qm, pm=qm)
    @test (cl4.flags & LK.CL_BODY_CONTEXT) == 0
    @test LK.clauseBodyContext(gd, cl4) == qm.index
end

@testset "COMP3 c06: wouldBindToDefinition" begin
    gd, ld = _db()
    user = LK.MODULE_user(gd)
    system = LK.MODULE_system(gd)
    sysproc = LK.isCurrentProcedure(LK.sym_key(_sym(:atom_length)), 2, system)
    @test sysproc !== nothing
    sysdef = sysproc.definition
    udef = LK.lookupProcedure(_sym(:atom_length), 2, user).definition   # user's own, undefined
    @test udef !== sysdef
    @test LK.wouldBindToDefinition(gd, ld, udef, sysdef)                    # undefined in user: found in its super `system`
    @test LK.wouldBindToDefinition(gd, ld, udef, udef)                      # itself
    @test !LK.wouldBindToDefinition(gd, ld, sysdef, udef)                   # defined, and not the same
    @test LK.wouldBindToDefinition(gd, ld, sysdef, sysdef)
    ghost = LK.lookupProcedure(_sym(:comp3_nowhere), 0, user).definition
    @test !LK.wouldBindToDefinition(gd, ld, ghost, sysdef)                  # undefined everywhere: reaches no definition
    @test LK.wouldBindToDefinition(gd, ld, ghost, ghost)
    # a user predicate that is DEFINED stops the search
    dpred = LK.lookupProcedure(_sym(:atom_codes), 2, user).definition
    dpred.flags |= LK.PROC_DEFINED
    @test !LK.wouldBindToDefinition(
        gd,
        ld,
        dpred,
        LK.isCurrentProcedure(LK.sym_key(_sym(:atom_codes)), 2, system).definition
    )
end

@testset "COMP3 c07: PL_unify_predicate" begin
    gd, ld = _db()
    user = LK.MODULE_user(gd)
    system = LK.MODULE_system(gd)
    proc = LK.lookupProcedure(_sym(:comp3_p), 2, user)
    sysproc = LK.isCurrentProcedure(LK.sym_key(_sym(:atom_length)), 2, system)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_predicate(gd, ld, t, proc, LK.GP_NAMEARITY)       # a user predicate seen from user: Name/Arity
    @test _shown(ld, t) == "/(comp3_p,2)"
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_predicate(gd, ld, t, proc, 0)                     # the head
    @test _shown(ld, t) == "comp3_p(_,_)"
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_predicate(gd, ld, t, proc, LK.GP_NAMEARITY | LK.GP_QUALIFY)
    @test _shown(ld, t) == ":(user,/(comp3_p,2))"
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_predicate(gd, ld, t, sysproc, LK.GP_NAMEARITY)    # a system predicate is qualified …
    @test _shown(ld, t) == ":(system,/(atom_length,2))"
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_predicate(gd, ld, t, sysproc, LK.GP_NAMEARITY | LK.GP_HIDESYSTEM)   # … unless GP_HIDESYSTEM
    @test _shown(ld, t) == "/(atom_length,2)"
    # a bound head must name the predicate
    t = _ref(ld, _c(:/, _sym(:comp3_p), lk_gnd(_P, 2)))
    @test LK.PL_unify_predicate(gd, ld, t, proc, LK.GP_NAMEARITY)
    t = _ref(ld, _c(:/, _sym(:comp3_q), lk_gnd(_P, 2)))
    @test !LK.PL_unify_predicate(gd, ld, t, proc, LK.GP_NAMEARITY)
    t = _ref(ld, _c(:(:), _sym(:user), _c(:/, _sym(:comp3_p), lk_gnd(_P, 2))))
    @test LK.PL_unify_predicate(gd, ld, t, proc, LK.GP_NAMEARITY)
    t = _ref(ld, _c(:(:), _sym(:comp3_other), _c(:/, _sym(:comp3_p), lk_gnd(_P, 2))))
    @test !LK.PL_unify_predicate(gd, ld, t, proc, LK.GP_NAMEARITY)
end

@testset "COMP3 c08: output_indirect!" begin
    gd, ld = _db()
    user = LK.MODULE_user(gd)
    proc = LK.lookupProcedure(_sym(:comp3_oi), 0, user)
    ci = LK.compileInfo{_P}(gd, 0, user, proc)
    s1 = lk_gnd(_P, "one")
    s2 = lk_gnd(_P, "two")
    @test LK.output_indirect!(ci, LK.H_STRING, s1) === true
    @test ci.codes == [LK.H_STRING, LK.code(1)]                         # the instruction, then the literal's index
    @test length(ci.literals) == 1 && LK.compareStandard(ci.literals[1], s1, true) == 0
    @test LK.output_indirect!(ci, LK.H_STRING, s2) === true
    @test ci.codes == [LK.H_STRING, LK.code(1), LK.H_STRING, LK.code(2)]
    @test length(ci.literals) == 2 && LK.compareStandard(ci.literals[1], s1, true) == 0 &&
        LK.compareStandard(ci.literals[2], s2, true) == 0
end

@testset "COMP3 c09: redefine_system_predicate/1 (pl-comp.c:5244-5265)" begin
    gd, ld = _db()
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    user = LK.MODULE_user(gd)
    call(h::_P) = LK.pl_redefine_system_predicate1_va(ld, _ref(ld, h), 1, ctx)
    # swipl 10.1.20: redefine_system_predicate(comp3_rsp(_)) succeeds, and `predicate_property(comp3_rsp(_), redefined)` holds
    @test call(_c(:comp3_rsp, _v())) == LK.FTRUE
    @test (
        LK.lookupProcedure(_sym(:comp3_rsp), 1, user).definition.flags & LK.P_REDEFINED
    ) != 0
    # a module-qualified head acts in that module
    @test call(_c(:(:), _sym(:comp3_rsm), _c(:comp3_rsq, _v(), _v()))) == LK.FTRUE
    m = LK.lookupModule(gd, _sym(:comp3_rsm))
    @test (LK.lookupProcedure(_sym(:comp3_rsq), 2, m).definition.flags & LK.P_REDEFINED) !=
        0
    @test (
        LK.lookupProcedure(_sym(:comp3_rsq), 2, user).definition.flags & LK.P_REDEFINED
    ) == 0   # not in user
    # an atom is a head of arity 0
    @test call(_sym(:comp3_rs0)) == LK.FTRUE
    @test (
        LK.lookupProcedure(_sym(:comp3_rs0), 0, user).definition.flags & LK.P_REDEFINED
    ) != 0
    # not callable: swipl 10.1.20 gives type_error(callable, 1)
    @test call(lk_gnd(_P, 1)) == LK.FFALSE
    @test _formal(ld) == ["type_error", "callable", "<other>"]
    # the registration table has the predicate, transparent
    es = [
        e for
        e in LK.PL_predicates_from_comp if e.predicate_name == "redefine_system_predicate"
    ]
    @test length(es) == 1
    @test es[1].arity == 1 && es[1].function_ === LK.pl_redefine_system_predicate1_va
    @test (es[1].flags & LK.PL_FA_TRANSPARENT) != 0 && (es[1].flags & LK.PL_FA_VARARGS) != 0
end

@testset "COMP3 c10: PL_assert (pl-comp.c:9225-9234)" begin
    gd, ld = _db()
    user = LK.MODULE_user(gd)
    fact(x::Symbol) = _ref(ld, _c(:comp3_pa, _sym(x)))
    pl() = LK.lookupProcedure(_sym(:comp3_pa), 1, user).definition.impl_clauses
    # PL_assertz (flags 0) puts the clause at the end; the first one is both first and last
    @test LK.PL_assert(gd, ld, fact(:a), 0, LK.PL_ASSERTZ)
    c1 = pl().first_clause.clause
    @test c1 !== nothing && pl().last_clause.clause === c1
    # PL_ASSERTA puts the next one at the start
    @test LK.PL_assert(gd, ld, fact(:b), 0, LK.PL_ASSERTA)
    c2 = pl().first_clause.clause
    @test c2 !== c1 && pl().first_clause.next.clause === c1 &&
        pl().last_clause.clause === c1
    # PL_ASSERTZ again: at the end
    @test LK.PL_assert(gd, ld, fact(:c), 0, LK.PL_ASSERTZ)
    @test pl().first_clause.clause === c2
    @test pl().last_clause.clause !== c1 && pl().first_clause.next.next.clause !== nothing
    @test pl().number_of_clauses == 3
    # a head that is no callable term: the call fails (assert_term! raises the error and returns nothing)
    @test !LK.PL_assert(gd, ld, _ref(ld, lk_gnd(_P, 1)), 0, LK.PL_ASSERTZ)
    # the flag constants of the header (SWI-Prolog.h:483-486)
    @test (LK.PL_ASSERTZ, LK.PL_ASSERTA) == (0x0000, 0x0001)
    # PL_CREATE_THREAD_LOCAL (pl-comp.c:4918-4919; by hand from the C, no Prolog predicate passes the flag): a new predicate becomes
    # thread-local and the clause goes to the calling thread's instance, not to the shared definition
    tl(x::Symbol) = _ref(ld, _c(:comp3_pt, _sym(x)))
    @test LK.PL_assert(gd, ld, tl(:a), 0, LK.PL_CREATE_THREAD_LOCAL)
    dt = LK.lookupProcedure(_sym(:comp3_pt), 1, user).definition
    tlflags = LK.P_DYNAMIC | LK.P_TRANSACT | LK.P_VOLATILE | LK.P_THREAD_LOCAL
    @test (dt.flags & tlflags) == tlflags
    @test dt.impl_clauses.first_clause === nothing
    inst = LK.getLocalProcDefinition(gd, ld, dt)
    @test inst !== dt && (inst.flags & LK.P_LOCALISED) != 0
    @test inst.impl_clauses.number_of_clauses == 1
    # the predicate is defined now: the same flag adds to the same instance
    @test LK.PL_assert(gd, ld, tl(:b), 0, LK.PL_CREATE_THREAD_LOCAL)
    @test LK.getLocalProcDefinition(gd, ld, dt) === inst &&
        inst.impl_clauses.number_of_clauses == 2
    # a predicate that is defined keeps its attributes: `flags && !isDefinedProcedure(proc)` (a fresh database: no error is pending)
    gd2, ld2 = _db()
    pd(x::Symbol) = _ref(ld2, _c(:comp3_pd, _sym(x)))
    @test LK.PL_assert(gd2, ld2, pd(:a), 0, LK.PL_ASSERTZ)
    @test LK.PL_assert(gd2, ld2, pd(:b), 0, LK.PL_CREATE_THREAD_LOCAL)
    @test LK.PL_exception(ld2, 0) == 0
    dd = LK.lookupProcedure(_sym(:comp3_pd), 1, LK.MODULE_user(gd2)).definition
    @test (dd.flags & LK.P_THREAD_LOCAL) == 0 && dd.impl_clauses.number_of_clauses == 2
end

@testset "COMP3 c11: not_breakable (pl-comp.c:8621)" begin
    # C: `PL_unify_term(av, PL_FUNCTOR, FUNCTOR_break2, PL_TERM, av+1, PL_INT, offset)` with av+1 the clause reference, then
    # `PL_error(NULL, 0, NULL, ERR_PERMISSION, op, ATOM_break, av)`: permission_error(Op, break, break(ClauseRef, Offset)), always false.
    gd, ld = _db()
    cl = _clause(gd, ld, _c(:comp3_nb, _sym(:a)))
    @test LK.not_breakable(gd, ld, _sym(:comp3_br), cl, 7) === false
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    formal = LK.child(lk_answer(ld, ex), 2)
    @test LK.nchildren(formal) == 4
    @test _show(LK.child(formal, 1)) == "permission_error"
    @test _show(LK.child(formal, 2)) == "comp3_br"                      # the operation, as given
    @test _show(LK.child(formal, 3)) == "break"                         # the type, ATOM_break
    culprit = LK.child(formal, 4)
    @test LK.nchildren(culprit) == 3                                    # break(Ref, Offset)
    @test _show(LK.child(culprit, 1)) == "break"
    tref = LK.PL_new_term_ref(ld)
    LK.PL_put_clref(gd, ld, tref, cl)
    @test lk_eq(LK.child(culprit, 2), lk_answer(ld, tref))              # the reference of THIS clause
    @test lk_value(LK.child(culprit, 3)) == 7                           # the offset
    LK.PL_clear_exception(ld)
    @test LK.not_breakable(gd, ld, _sym(:comp3_br), cl, 0) === false
    @test _formal(ld) == ["permission_error", "comp3_br", "break", "<other>"]
end

# the operands of the kinds `$xr_member` answers (CA1_PROC, CA1_LPROC, CA1_FUNC, CA1_DATA, CA1_MODULE) a code walk of `cl` finds
function _xr_operands(cl)::Int
    n = 0
    pc = LK.Code(cl, 1)
    while pc.pc <= length(cl.codes)
        for k in LK.codeTable(LK.decode(pc)).argtype
            k in (LK.CA1_PROC, LK.CA1_LPROC, LK.CA1_FUNC, LK.CA1_DATA, LK.CA1_MODULE) &&
                (n += 1)
        end
        pc = LK.stepPC(pc)
    end
    return n
end

# every answer of `'$xr_member'(Clause, X)` as text, in the order given, through the redo idiom of test_thr_t7_class_a_swipl.jl
# (`limit` answers at most: a resume that does not advance cannot run forever in the test)
function _xr_all(gd, ld, cl; limit::Int=64)::Vector{String}
    out = String[]
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    for _ in 1:limit
        t0 = LK.PL_new_term_refs(ld, 2)
        LK.PL_put_clref(gd, ld, t0, cl)
        r = LK.pl_xr_member2_va(ld, t0, 2, ctx)
        r == LK.FFALSE && break
        push!(out, _shown(ld, t0 + 1))
        (r & LK.FRG_REDO_MASK) == LK.REDO_INT || break               # FTRUE: the last answer
        ctx = LK.foreign_context{_P}(LK.FRG_REDO, UInt(r >> LK.FRG_REDO_BITS), nothing)
    end
    return out
end

# does `'$xr_member'(Clause, obj)` succeed for the instantiated `obj`?
function _xr_has(gd, ld, cl, obj::_P)::Bool
    t0 = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_clref(gd, ld, t0, cl)
    LK.putSlotValue!(ld, t0 + 1 + 1, obj)
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    return LK.pl_xr_member2_va(ld, t0, 2, ctx) == LK.FTRUE
end

@testset "COMP3 c12: '\$xr_member'/2 (pl-comp.c:7703)" begin
    # Expected values are hand-written from the C source (swipl cannot answer here: the predicate takes the reference of a clause
    # of a loaded predicate, and its answers come in the order of the operands in the code array, which this port lays out itself).
    # C: an unbound Object enumerates, per instruction, the operands of kind CA1_PROC/CA1_LPROC (the predicate, `unify_definition`
    # with flags 0), CA1_FUNC (the functor, `PL_unify_functor`), CA1_DATA (`PL_unify_atomic`) and CA1_MODULE (the module's name);
    # an instantiated Object answers once (true) when an operand equals it, with the module-colon functor excluded.
    gd, ld = _db()
    comma = Symbol(",")
    cf = _clause(gd, ld, _c(:comp3_xf, _sym(:a), lk_gnd(_P, 7)))
    cr = _clause(
        gd, ld, _c(:comp3_xr, _v()), _c(comma, _c(:comp3_xp, _sym(:b)), _sym(:comp3_xq))
    )
    cg = _clause(gd, ld, _c(:comp3_xg, _v()), _c(:comp3_xh, _c(:f, _sym(:c))))
    cc = _clause(gd, ld, _c(:comp3_xc, _v()), _c(:comp3_xd, _c(:(:), _sym(:k), _sym(:v))))
    cm = _clause(
        gd, ld, _c(:comp3_xm, _v()), _c(:(:), _sym(:comp3_xqm), _c(:comp3_xn, _sym(:a)))
    )
    # H_ATOM is CA1_DATA, H_SMALLINT CA1_INTEGER: the fact answers its atom only
    @test sort(_xr_all(gd, ld, cf)) == ["a"]
    # a rule: B_ATOM b (data), the called comp3_xp/1, and comp3_xq/0 TWICE (the last call compiles to `I_LCALL comp3_xq` and
    # `I_DEPART comp3_xq`, behind `L_NOLCO`): swipl 10.1.20 answers `b`, `comp3_xp(_)`, `comp3_xq`, `comp3_xq` (queried with vm_list/1
    # and `'$xr_member'(Ref, X)`); four answers, so three redos (the order is the code array's: not asserted)
    @test sort(_xr_all(gd, ld, cr)) == ["b", "comp3_xp(_)", "comp3_xq", "comp3_xq"]
    ag = _xr_all(gd, ld, cg)
    @test "f(_)" in ag && "comp3_xh(_)" in ag
    @test length(ag) == _xr_operands(cg)                                # one answer per operand, none twice, none lost
    @test length(_xr_all(gd, ld, cr)) == _xr_operands(cr) == 4
    ac = _xr_all(gd, ld, cc)
    @test length(ac) == _xr_operands(cc)
    @test "v" in ac && "k" in ac
    am = _xr_all(gd, ld, cm)                                            # the module operand: its name is an answer
    @test "comp3_xqm" in am
    @test length(am) == _xr_operands(cm)
    # an instantiated Object
    @test _xr_has(gd, ld, cf, _sym(:a))
    @test !_xr_has(gd, ld, cf, _sym(:zzz))
    @test !_xr_has(gd, ld, cf, lk_gnd(_P, 7))                           # an integer operand (CA1_INTEGER) is not CA1_DATA
    @test !_xr_has(gd, ld, cf, _c(:/, _sym(:comp3_xf), lk_gnd(_P, 2)))  # the clause's own predicate is no operand
    @test _xr_has(gd, ld, cr, _sym(:b))
    # `Name/Arity` is NOT an operand form: get_procedure runs without GP_NAMEARITY, so `comp3_xp/1` reads as the head `/(comp3_xp, 1)`,
    # the procedure `//2`, which no operand is (swipl 10.1.20: `'$xr_member'(Ref, user:comp3_xp/1)` is false)
    @test !_xr_has(gd, ld, cr, _c(:/, _sym(:comp3_xp), lk_gnd(_P, 1)))
    @test !_xr_has(gd, ld, cr, _c(:/, _sym(:comp3_xp), lk_gnd(_P, 2)))
    @test !_xr_has(gd, ld, cr, _c(:/, _sym(:comp3_nowhere), lk_gnd(_P, 0)))
    @test _xr_has(gd, ld, cr, _sym(:comp3_xq))                          # an atom is a predicate of arity 0
    @test _xr_has(gd, ld, cr, _c(:comp3_xp, _v()))
    @test _xr_has(gd, ld, cg, _c(:f, _v()))                             # the functor operand
    @test !_xr_has(gd, ld, cg, _c(:g, _v()))
    @test _xr_has(gd, ld, cg, _c(:comp3_xh, _v()))
    @test _xr_has(gd, ld, cg, _c(:(:), _sym(:user), _c(:comp3_xh, _v())))   # a module-qualified predicate
    @test !_xr_has(gd, ld, cg, _c(:(:), _sym(:user), _c(:f, _v())))     # a functor under `:` is no functor operand (fd != FUNCTOR_colon2)
    # a qualifier naming no module: looked up in user, no module is made (swipl 11.1.0: `'$xr_member'(Ref, nomod:p(_))` is true
    # for a clause calling user:p/1, and current_module(nomod) stays false)
    @test _xr_has(gd, ld, cg, _c(:(:), _sym(:comp3_nomod), _c(:comp3_xh, _v())))
    @test LK.isCurrentModule(gd.modules, _sym(:comp3_nomod)) === nothing
    @test !_xr_has(gd, ld, cc, _c(:(:), _sym(:k), _sym(:v)))            # the clause HAS the functor `:`/2, which is not searched
    @test _xr_has(gd, ld, cc, _sym(:v))
    @test _xr_has(gd, ld, cm, _sym(:comp3_xqm))                         # a module operand, by name
    @test !_xr_has(gd, ld, cm, _sym(:comp3_other))
    # an erased clause fails, no exception (PL_get_clref's -1)
    ce = _clause(gd, ld, _c(:comp3_xe, _sym(:a)))
    @test _xr_has(gd, ld, ce, _sym(:a))
    ce.flags |= LK.CL_ERASED
    @test !_xr_has(gd, ld, ce, _sym(:a))
    @test isempty(_xr_all(gd, ld, ce))
    @test LK.PL_exception(ld, 0) == 0
    # a first argument that is no clause reference: fails, type_error(db_reference, 1)
    t0 = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, t0 + 1, lk_gnd(_P, 1))
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_xr_member2_va(ld, t0, 2, ctx) == LK.FFALSE
    @test _formal(ld) == ["type_error", "db_reference", "<other>"]
    # FRG_CUTTED: succeed at once, the arguments unread
    t1 = LK.PL_new_term_refs(ld, 2)
    cut = LK.foreign_context{_P}(LK.FRG_CUTTED, UInt(0), nothing)
    @test LK.pl_xr_member2_va(ld, t1, 2, cut) == LK.FTRUE
    # the registration table: '$xr_member'/2, non-deterministic, not transparent
    es = [e for e in LK.PL_predicates_from_comp if e.predicate_name == "\$xr_member"]
    @test length(es) == 1
    @test es[1].arity == 2 && es[1].function_ === LK.pl_xr_member2_va
    @test (es[1].flags & LK.PL_FA_NONDETERMINISTIC) != 0 &&
        (es[1].flags & LK.PL_FA_VARARGS) != 0
    @test (es[1].flags & LK.PL_FA_TRANSPARENT) == 0
end

@testset "COMP3 c13: freeVarDefs and make_atom_reachable have no code: what Julia does instead (pl-comp.c:631, :2317; GAP-W3)" begin
    # freeVarDefs (pl-comp.c:631): upstream frees `ld->comp.vardefs` when the local data goes (pl-setup.c:1774); here `vardefs` is a Dict of the
    # `compileInfo` of ONE compilation (src/pl-comp.jl DIVERGES on `compileInfo`), so no variable state survives a compile: a clause compiled again
    # on the same `ld`, after another clause that used the same variables in another order, gives the same code and the same frame size. The expected
    # values are written by hand from the C lines (swipl cannot answer: the vardefs are internal).
    gd, ld = _db()
    x, y, z = _v(), _v(), _v()
    head = _c(:comp3_fv, x, y)
    body = _c(:comp3_fvq, y, x)
    c1 = _clause(gd, ld, head, body)
    other = _clause(gd, ld, _c(:comp3_fw, y, z, x), _c(:comp3_fvq, z, x))      # the same variables, another order, one more; the body reads argument 1 then 2 (c1: 1 then 0)
    c2 = _clause(gd, ld, head, body)
    @test !isempty(c1.codes) && !isempty(other.codes)
    @test c2.codes == c1.codes                                               # no leftover of `other`'s compile
    @test c2.variables == c1.variables && c2.prolog_vars == c1.prolog_vars
    @test other.codes != c1.codes                                            # the control: the other clause is not the same code
    # make_atom_reachable (pl-comp.c:2317, inside `#if SIZEOF_CODE < SIZEOF_WORD`, pl-comp.c:2253, :2288): `code` and `word` are the same size, so
    # upstream compiles neither it nor `make_atoms_reachable` (pl-incl.h:841, :884; the types: src/pl-incl.jl `word`, `code`). The kernel compiles
    # both for a goal clause, whose code is not on the local stack (DIVERGES, src/pl-comp.jl; test/core_lang/test_s13atomhold2_wb.jl)
    @test sizeof(LK.code) == sizeof(LK.word)
    @test !(sizeof(LK.code) < sizeof(LK.word))
    @test sizeof(LK.word) == 8
end
