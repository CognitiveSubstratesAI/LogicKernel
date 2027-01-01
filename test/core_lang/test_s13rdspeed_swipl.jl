# ORIGINAL: S13RDSPEED - an engine keeps the read data of a small term for its next read (src/pl-read.jl); upstream's is a struct
# on the C stack. A read inside a read, a read after a large term and one after a syntax error give what swipl 11.1.0 gives.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SRD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SRDS_PL = joinpath(@__DIR__, "test_s13rdspeed_swipl.pl")
const _SRDS_IDS = ["nested_read", "after_large", "after_error"]

"Whether `check(id)` succeeds in the database `gd`."
function _srd_check(gd, ld, id::String)::Bool
    check = lk_sym(_SRD, :check)
    proc = LK.isCurrentProcedure(sym_key(check), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, a, lk_sym(_SRD, Symbol(id)))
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

@testset "reads that share a kept read data (test_s13rdspeed_swipl.pl)" begin
    gd = LK.PL_global_data{_SRD}()
    gd.halt_exit = false                # a fatal error fails the row, it does not end the test process
    ld = LK.PL_local_data{_SRD}(gd)
    st, _ = LK.load_file!(gd, ld, _SRDS_PL)
    @test st === :ok
    @testset "$id" for id in _SRDS_IDS
        @test _srd_check(gd, ld, id)
    end
    @testset "what the engine keeps: a few, each ended, none with a large buffer" begin
        @test 1 <= length(ld.spare_reads) <= LK.MAX_SPARE_READS
        @test allunique(objectid.(ld.spare_reads))
        @test all(rd -> rd.magic == 0, ld.spare_reads)
        @test all(rd -> length(rd.fast) <= LK.MAX_SPARE_BUFFER, ld.spare_reads)
    end
    @testset "a second free of one read data does not keep it twice" begin
        s = ld.spare_reads[end]
        n = length(ld.spare_reads)
        LK.free_read_data(s)
        @test length(ld.spare_reads) == n
    end
end

const _SRDS_SWIPL =
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

if _SRDS_SWIPL !== nothing
    @testset "the checks of test_s13rdspeed_swipl.pl hold in swipl" begin
        ids = join(_SRDS_IDS, ",")
        goal = "forall(member(I, [$ids]), (check(I) -> true ; writeln(failed(I)))), writeln(done)"
        cmd = `$_SRDS_SWIPL -q -f none -F none -g "consult('$_SRDS_PL'), $goal, halt"`
        @test strip(read(pipeline(cmd; stdin=devnull), String)) == "done"
    end
end
