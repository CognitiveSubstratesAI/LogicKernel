# ORIGINAL: S13S1104D - procedures, clauses, indexing and the run loop of swipl-devel 11.0.4 (V11.0.4, b610936f1): the commits from a12a08301 to d952e0d40.
# test_s13s1104d_swipl.pl is consulted by the kernel; every row is a test the upstream commit brought (named there) and its answer in
# test_s13s1104d_swipl.out is what that test asks for. Asked of 11.0.4: the same (no live comparison).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_pds(x) = lk_sym(_PD, Symbol(x))

# the definition of `mod:name/arity`
function _pd_def(gd, mod::String, name::String, arity::Int)
    m = LK.isCurrentModule(gd.modules, _pds(mod))
    return LK.isCurrentProcedure(sym_key(_pds(name)), arity, m).definition
end

# the single answer of `name/1` of `user`, as text
function _pd_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_pds(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_PD, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        t = only(lk_answers(ld, (a:a)...))
        kind(t) === SYM ? sym_text(t) : "not an atom"
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

@testset "the rows of the commits on procedures and clauses of 11.0.4, through a program" begin
    gd = LK.PL_global_data{_PD}()
    ld = LK.PL_local_data{_PD}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13s1104d_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13s1104d_swipl.out"))
    @test !isempty(expected)
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_pd_row(gd, ld, String(name)))" == "$name $answer"
    end
end

# WHITE BOX: pl-proc.c reconsultFinalizePredicate, V11.0.4:src/pl-proc.c:3302 (62bb4a49b)
@testset "a predicate that a reload did not change is no longer marked as reloading" begin
    gd = LK.PL_global_data{_PD}()
    ld = LK.PL_local_data{_PD}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13s1104d_swipl.pl"))
    @test st === :ok
    @test _pd_row(gd, ld, "t_same_reload") == "yes"
    def = _pd_def(gd, "same_reload", "p", 1)
    @test def.impl_clauses.number_of_clauses == 2
    @test (def.flags & LK.P_RELOADING) == 0
end

# WHITE BOX: pl-proc.c setDynamicDefinition_unlocked, V11.0.4 (7f5d4082f). The state between retract_clause()'s UNLOCKDEF and its registerDirtyDefinition()
# is made by hand: a dynamic predicate with an erased clause that is not registered.
@testset "a dynamic predicate with erased clauses is registered as dirty when it becomes static" begin
    gd = LK.PL_global_data{_PD}()
    ld = LK.PL_local_data{_PD}(gd)
    for erased in (0, 1)
        proc = LK.lookupProcedure(_pds("pd_dyn$erased"), 1, LK.MODULE_user(gd))
        def = proc.definition
        @test LK.setDynamicDefinition!(gd, def, true, ld)
        def.impl_clauses.erased_clauses += erased
        @test (def.flags & LK.P_DIRTYREG) == 0
        @test LK.setDynamicDefinition!(gd, def, false, ld)
        @test (def.flags & LK.P_DYNAMIC) == 0
        @test ((def.flags & LK.P_DIRTYREG) != 0) == (erased == 1)
        @test haskey(gd.procedures_dirty, def) == (erased == 1)
    end
end

# WHITE BOX: pl-proc.c copy_predicate_clauses, V11.0.4 (1c573f218): the bookkeeping of the original does not come along with the copy
@testset "a copied clause is not referenced, not held by a clause reference and has no breakpoints" begin
    gd = LK.PL_global_data{_PD}()
    ld = LK.PL_local_data{_PD}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13s1104d_swipl.pl"))
    @test st === :ok
    cl = _pd_def(gd, "user", "cp_rule", 1).impl_clauses.first_clause.clause
    LK.acquire_clause(cl)
    cl.flags |= LK.DBREF_CLAUSE | LK.HAS_BREAKPOINTS
    push!(gd.comp_breakpoints, LK.break_point{_PD}(cl, 0, cl.codes[1], 1))
    saved = cl.codes[1]
    cl.codes[1] = LK.D_BREAK
    dup = LK.dupClause(gd, cl)
    @test dup.codes[1] == saved && cl.codes[1] == LK.D_BREAK
    @test dup.codes !== cl.codes && dup.procedures !== cl.procedures
    @test (dup.flags & LK.HAS_BREAKPOINTS) == 0 && (cl.flags & LK.HAS_BREAKPOINTS) != 0
    LK.cleanupBreakPoints(gd)
    @test cl.codes[1] == saved
    @test _pd_row(gd, ld, "t_copy_breakpoint") == "yes"
    copied = _pd_def(gd, "user", "cp_rule_copy", 1).impl_clauses.first_clause.clause
    @test copied.references == 1 && (copied.flags & LK.DBREF_CLAUSE) == 0
end

# WHITE BOX: pl-proc.c cleanDefinition, V11.0.4 (4695c0cc6)
@testset "a clause that clause GC takes out of a pinned predicate keeps the definition from then on" begin
    gd = LK.PL_global_data{_PD}()
    ld = LK.PL_local_data{_PD}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13s1104d_swipl.pl"))
    @test st === :ok
    def = _pd_def(gd, "user", "pgc_w", 1)
    cl = def.impl_clauses.first_clause.clause
    LK.acquire_clause(cl)                                       # as a clause reference does: the clause outlives its place in the list
    @test (cl.flags & LK.CL_DEF_REF) == 0 && def.clause_refs == 1
    @test _pd_row(gd, ld, "t_pgc_w") == "yes"
    @test def.impl_clauses.first_clause === nothing
    @test (cl.flags & LK.CL_DEF_REF) != 0 && def.clause_refs == 2
end

# WHITE BOX: pl-modul.c freeLingeringDefinitions, V11.0.4 (d6b2849fc): at halt a definition that a clause still uses is left to that clause
@testset "a lingering definition with a clause that is held is detached from its module, not freed" begin
    gd = LK.PL_global_data{_PD}()
    ld = LK.PL_local_data{_PD}(gd)
    m = LK.lookupModule(gd, _pds("pd_lingers"))
    for (name, refs) in (("pd_free", 1), ("pd_held", 2))
        def = LK.lookupProcedure(_pds(name), 1, m).definition
        def.clause_refs = refs
        m.lingering = LK.list_cell{LK.Definition{_PD}}(def, nothing)
        @test LK.hasReferencedLingeringDefinition(m) == (refs == 2)
        LK.freeLingeringDefinitions(gd, m.lingering, ld)
        m.lingering = nothing
        @test def.module_ == (refs == 2 ? 0 : m.index)
        @test def.clause_refs == 1
    end
end
