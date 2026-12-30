# ORIGINAL: S13S1104A - the fixes of swipl-devel between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4, b610936f1): stack and atom collection, flags,
# threads. test_s13s1104a_swipl.pl is consulted by the kernel; every row is the test the upstream commit brought (named there) and its
# answer in test_s13s1104a_swipl.out is what that test asks for. Asked of 11.0.4: the same (no live comparison).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_fas(x) = lk_sym(_FA, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _fa_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_fas(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_FA, LK.fresh_var_keys!(1)), pvm)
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

@testset "checkPrologFlagsAccess on an engine without stacks (pl-prologflag.c, swipl-devel 24ce35d98)" begin
    gd = LK.PL_global_data{_FA}()
    ld = LK.PL_local_data{_FA}(gd)
    @test LK.checkPrologFlagsAccess(gd, ld)
    LK.freeStacks!(ld)
    @test LK.checkPrologFlagsAccess(gd, ld)
    @test ld.nfliframes == 0                            # no foreign frame was opened
end

@testset "createSupervisor of a thread-local predicate's global definition (pl-supervisor.c, swipl-devel ebe5aad9b)" begin
    gd = LK.PL_global_data{_FA}()
    ld = LK.PL_local_data{_FA}(gd)
    ld.GD = gd
    def = LK.lookupProcedure(_fas("fa_tl"), 1, LK.MODULE_user(gd)).definition
    @test LK.setThreadLocalDefinition!(ld, def, true)
    codes, refs = LK.createSupervisor(gd, def)
    @test codes === def.code_data.thread_local && isempty(refs)
end

@testset "the rows of the 11.0.4 fixes, through a program" begin
    gd = LK.PL_global_data{_FA}()
    ld = LK.PL_local_data{_FA}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13s1104a_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13s1104a_swipl.out"))
    @test !isempty(expected)
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_fa_row(gd, ld, String(name)))" == "$name $answer"
    end
end
