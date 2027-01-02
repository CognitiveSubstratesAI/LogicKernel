# ORIGINAL: S13RDSP2 - complex_term works in records the read data keeps (src/pl-read.jl): frames, operator copies, queue state. Terms
# nested deeper than what is kept, operators, and reads after a syntax error deep inside give what swipl 11.1.0 gives.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SR2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SR2S_PL = joinpath(@__DIR__, "test_s13rdsp2_swipl.pl")
const _SR2S_IDS = [
    "deep", "operators", "after_deep_error", "operator_errors", "variables", "texts"
]

"Whether `check(id)` succeeds in the database `gd`."
function _sr2_check(gd, ld, id::String)::Bool
    check = lk_sym(_SR2, :check)
    proc = LK.isCurrentProcedure(sym_key(check), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, a, lk_sym(_SR2, Symbol(id)))
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = LK.PL_next_solution(gd, ld, qid)
        return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

@testset "reads in the kept frames (test_s13rdsp2_swipl.pl)" begin
    gd = LK.PL_global_data{_SR2}()
    ld = LK.PL_local_data{_SR2}(gd)
    st, _ = LK.load_file!(gd, ld, _SR2S_PL)
    @test st === :ok
    @testset "$id" for id in _SR2S_IDS
        @test _sr2_check(gd, ld, id)
    end
    @testset "a kept read data: no open frame, a bounded number of spare records" begin
        @test !isempty(ld.spare_reads)
        @test all(rd -> rd.nframes == 0, ld.spare_reads)
        @test all(rd -> length(rd.frames) <= LK.MAX_SPARE_FRAMES, ld.spare_reads)
        @test all(rd -> length(rd.op.side_free) <= LK.MAX_SPARE_FRAMES, ld.spare_reads)
        @test all(rd -> length(rd.vt.var_free) <= LK.MAX_SPARE_FRAMES, ld.spare_reads)
        @test all(rd -> isempty(rd._rb.base) && isempty(rd.vt.var_buffer), ld.spare_reads)
    end
end

@testset "S13RDSP2 ci_is_flag: the five names and no other" begin
    for n in LK.CI_FLAG_NAMES
        @test LK.ci_is_flag(_SR2, lk_sym(_SR2, Symbol(n)))
    end
    @test !LK.ci_is_flag(_SR2, lk_sym(_SR2, :ci_min))
end

const _SR2_SWIPL =
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

if _SR2_SWIPL !== nothing
    @testset "the checks of test_s13rdsp2_swipl.pl hold in swipl" begin
        ids = join(_SR2S_IDS, ",")
        goal = "forall(member(I, [$ids]), (check(I) -> true ; writeln(failed(I)))), writeln(done)"
        cmd = `$_SR2_SWIPL -q -f none -F none -g "consult('$_SR2S_PL'), $goal, halt"`
        @test strip(read(pipeline(cmd; stdin=devnull), String)) == "done"
    end
end
