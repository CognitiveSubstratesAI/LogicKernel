# ORIGINAL: LK-ONLY — COMP3 of pl-comp.c: the instruction-table set-up, the VMI lister, the merge-table builders and the small readers. The expected values are written by hand from the C source (pin 18168e62); where swipl can answer (redefine_system_predicate/1) its answer is quoted in a comment.
# allow-new-artifact: COMP3, the test of the 18 functions pl-comp.c still lacked (evidence/COMP3/handoff.md)
# test/core_lang/test_comp3_swipl.jl — what COMP3 added, checked on the code (pin 18168e62):
#   * `checkCodeTable`, `initWamTable`, `cleanupWamTable`, `separate_vmi` (pl-comp.c:1637-1700): the table agrees with the opcode constants;
#   * the merge-table builders `mergeCount`, `addMerge!`, `mergeSeq!`, `mergeStep!`, `cleanupMerge!`: the table the C `initVMIMerge`
#     body builds (pl-comp.c:1876-1888) equals the kernel's constant function `initVMIMerge`, entry for entry;
#   * `vm_list` (`%-3zd %s` per instruction), `stepDynPC`, `clauseBodyContext`, `wouldBindToDefinition`, `PL_unify_predicate`,
#     `output_indirect!`, `free_compiler_warnings!`, `clearVarTable!`;
#   * `redefine_system_predicate/1` (pl-comp.c:5244-5265) and its place in the registration table.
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
    @test LK.vm_list(io, start, nothing) === nothing
    expected = join([rpad(string(pc - 1), 3) * " " * n * "\n" for (pc, n) in walk])   # C: "%-3zd %s\n", the offset from the start
    @test String(take!(io)) == expected                                # (no end: up to the first exit instruction, which is the last one)
    @test startswith(expected, "0   ")
    # an end position: only the instructions before it
    stop = LK.Code(cl, walk[2][1])
    io = IOBuffer()
    LK.vm_list(io, start, stop)
    @test String(take!(io)) == rpad("0", 3) * " " * walk[1][2] * "\n"
    io = IOBuffer()
    LK.vm_list(io, start, start)                                       # an empty range lists nothing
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
    @test LK.clauseBodyContext(gd, cl1).index == user.index
    cl2 = _clause(gd, ld, _c(:comp3_c2, _sym(:x)), _sym(:comp3_g))
    @test (cl2.flags & LK.CL_BODY_CONTEXT) == 0
    @test LK.clauseBodyContext(gd, cl2).index == user.index
    # a rule of a predicate of `user` compiled in module `qm`: the body runs in `qm` (I_CONTEXT's operand)
    cl3 = _clause(gd, ld, _c(:comp3_c3, _sym(:x)), _sym(:comp3_g); m=qm)
    @test (cl3.flags & LK.CL_BODY_CONTEXT) != 0
    @test LK.I_CONTEXT in [LK.decode(LK.Code(cl3, pc)) for (pc, _) in _walk(cl3)]
    @test LK.clauseBodyContext(gd, cl3).index == qm.index
    @test LK.clauseBodyContext(gd, cl3).index != cl3.predicate.module_   # not the predicate's module
    # a rule of a predicate of `qm`, compiled in `qm`: no context word, the predicate's module (not `user`)
    cl4 = _clause(gd, ld, _c(:comp3_c4, _sym(:x)), _sym(:comp3_g); m=qm, pm=qm)
    @test (cl4.flags & LK.CL_BODY_CONTEXT) == 0
    @test LK.clauseBodyContext(gd, cl4).index == qm.index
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
    @test LK.wouldBindToDefinition(gd, udef, sysdef)                    # undefined in user: found in its super `system`
    @test LK.wouldBindToDefinition(gd, udef, udef)                      # itself
    @test !LK.wouldBindToDefinition(gd, sysdef, udef)                   # defined, and not the same
    @test LK.wouldBindToDefinition(gd, sysdef, sysdef)
    ghost = LK.lookupProcedure(_sym(:comp3_nowhere), 0, user).definition
    @test !LK.wouldBindToDefinition(gd, ghost, sysdef)                  # undefined everywhere: reaches no definition
    @test LK.wouldBindToDefinition(gd, ghost, ghost)
    # a user predicate that is DEFINED stops the search
    dpred = LK.lookupProcedure(_sym(:atom_codes), 2, user).definition
    dpred.flags |= LK.PROC_DEFINED
    @test !LK.wouldBindToDefinition(
        gd,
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
    # PL_CREATE_THREAD_LOCAL on a new predicate is refused by name (TH1), as in assert_term!
    @test_throws LK.NotPortedError LK.PL_assert(
        gd, ld, _ref(ld, _c(:comp3_pt, _sym(:a))), 0, LK.PL_CREATE_THREAD_LOCAL
    )
end
