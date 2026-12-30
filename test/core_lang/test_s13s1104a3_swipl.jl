# ORIGINAL: S13S1104A3 - the fixes of swipl-devel between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4, b610936f1): threads and predicates.
# test_s13s1104a3_swipl.pl is consulted by the kernel; every row is the test the upstream commit brought (named there) and its answer in
# test_s13s1104a3_swipl.out is what that test asks for. Asked of 11.0.4: the same (no live comparison).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_fbs(x) = lk_sym(_FB, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _fb_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_fbs(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_FB, LK.fresh_var_keys!(1)), pvm)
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

@testset "MonotonicTimeNS runs, in nanoseconds (pl-os.c, swipl-devel 6e18e3242)" begin
    t0, w0 = LK.MonotonicTimeNS(), time_ns()
    sleep(0.01)
    t1, w1 = LK.MonotonicTimeNS(), time_ns()
    @test 9_000_000 <= t1 - t0
    @test abs((t1 - t0) - Int(w1 - w0)) < 5_000_000
end

@testset "a pin protects a procedure of a permanent module only (pl-proc.c, swipl-devel 1c713d277)" begin
    gd = LK.PL_global_data{_FB}()
    ld = LK.PL_local_data{_FB}(gd)
    m = LK.lookupModule(gd, _fbs("fb_temp"))
    p = LK.lookupProcedure(_fbs("fb_p"), 0, m)
    p.definition.flags |= LK.P_DYNAMIC                      # defined, without clauses
    @atomic p.flags = LK.PROC_PINNED
    key = (sym_key(_fbs("fb_p")), 0)
    find = (
        () -> LK.protectProcedure(ld, m, key, LK.VP_HAZARD),
        () -> LK.moduleProcedureNoPin(gd, ld, _fbs("fb_p"), 0, m)
    )
    for (flags, hazard) in
        ((LK.MG_PINNED, nothing), (LK.MG_PINNED | LK.MG_TEMPORARY, p)),
        f in find

        @atomic m.gc_flags = flags
        @atomic ld.volatile_procedure = nothing
        @test f() === p
        @test (@atomic ld.volatile_procedure) === hazard
    end
    refs = @atomic p.references
    @test LK.protectProcedure(ld, m, key, LK.VP_REF) === p &&
        (@atomic p.references) == refs + 1
end

@testset "a thread's copy does not free what it shares (pl-proc.c unallocDefinition, swipl-devel 1afc5c213)" begin
    gd = LK.PL_global_data{_FB}()
    ld = LK.PL_local_data{_FB}(gd)
    def = LK.lookupProcedure(_fbs("fb_tl"), 1, LK.MODULE_user(gd)).definition
    @test LK.setThreadLocalDefinition!(ld, def, true)
    def.tabling = LK.table_props()
    def.events = LK.event_list{_FB, LK.definition{_FB}}()
    loc = LK.localiseDefinition(gd, ld, def)
    @test loc.events === def.events && loc.tabling === def.tabling
    @test loc.lingering === nothing && !loc.functor_ref
    events, tabling = def.events, def.tabling
    LK.unallocDefinition!(gd, loc, ld)
    @test loc.events === events && loc.tabling === tabling      # left alone: they are the global definition's
    @test def.events === events && def.tabling === tabling
end

@testset "a clause made for the global definition becomes one of the thread's copy (pl-proc.c localiseClause, swipl-devel e9b707454)" begin
    gd = LK.PL_global_data{_FB}()
    ld = LK.PL_local_data{_FB}(gd)
    user = LK.MODULE_user(gd)
    proc = LK.lookupProcedure(_fbs("fb_tl"), 1, user)
    def = proc.definition
    cl = LK.compileClause(
        gd, ld, mk_expr(_FB, _FB[def.name, _fbs("a")]), nothing, proc, user
    )
    @test cl isa LK.Clause{_FB} && cl.predicate === def     # as a .qlf file's: compiled for the predicate itself
    @test LK.setThreadLocalDefinition!(ld, def, true)
    loc = LK.localiseDefinition(gd, ld, def)
    LK.set(cl, LK.CL_DEF_REF)
    n = def.clause_refs
    LK.ATOMIC_ADD(def, Val(:clause_refs), 1)
    @test LK.assertDefinition!(gd, ld, loc, cl, LK.CL_END) !== nothing
    @test cl.predicate === loc && def.clause_refs == n
    @test (cl.flags & LK.CL_DEF_REF) != 0 && loc.clause_refs == 2       # the clauses keep the copy (3e6d374f2)
    @test LK.isOwnLocalDefinition(ld, loc) && !LK.foreignLocalClause(gd, ld, cl)
    # a clause made for the copy is counted as well
    own = LK.getProcDefinition(gd, ld, proc)
    @test own !== def && own.clause_refs == 1
    c2 = LK.compileClause(
        gd, ld, mk_expr(_FB, _FB[def.name, _fbs("b")]), nothing, proc, user
    )
    @test c2.predicate === own &&
        LK.assertDefinition!(gd, ld, own, c2, LK.CL_END) !== nothing
    @test (c2.flags & LK.CL_DEF_REF) != 0 && own.clause_refs == 2
    # the thread's end clears the owner: the clause is foreign to all threads
    LK.destroyLocalDefinition(gd, def, ld.thread_info.pl_tid, ld)
    @test own.shared == 0 && LK.foreignLocalClause(gd, ld, c2)
end

@testset "the rows of the 11.0.4 fixes, through a program" begin
    gd = LK.PL_global_data{_FB}()
    ld = LK.PL_local_data{_FB}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13s1104a3_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13s1104a3_swipl.out"))
    @test !isempty(expected)
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_fb_row(gd, ld, String(name)))" == "$name $answer"
    end

    @testset "a thread-local predicate that is abolished loses its listeners (pl-proc.c, swipl-devel 029dff8fd, 969ea5d59)" begin
        @test _fb_row(gd, ld, "w_tl_listen") == "yes"
        m = LK.MODULE_user(gd)
        proc = LK.isCurrentProcedure(sym_key(_fbs("tl_ev")), 1, m)
        def = proc.definition
        @test length(def.events.callbacks) == 1
        @test LK.abolishThreadLocalProcedure(gd, ld, proc, m, false)
        @test isempty(def.events.callbacks) && (def.flags & LK.P_THREAD_LOCAL) == 0
    end

    @testset "retractall/1 holds the predicate while it calls the `end` listener (pl-proc.c, swipl-devel 488b4c5be)" begin
        @test _fb_row(gd, ld, "w_ra_collect") == "yes"
        e0 = gd.clauses_erased
        @test _fb_row(gd, ld, "w_ra_end") == "yes"          # the listener ran garbage_collect_clauses
        @test gd.clauses_erased >= e0 + 2                   # which kept what the running retractall/1 may see
        @test _fb_row(gd, ld, "w_ra_collect") == "yes"
        @test gd.clauses_erased <= e0
    end
end
