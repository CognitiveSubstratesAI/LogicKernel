# ORIGINAL: a differential of the process's own standard streams — test/files/test_s13divstr10_swipl.jl — (os/pl-file.c restoreStandardStream,
# freeStream, popOutputContext, pop_input_context: Sinput, Soutput, Serror), of set_stream/2's file_name and of the stream arguments of
# set_prolog_IO/3, set_system_IO/3 and set_end_of_stream/1 (PL_get_stream) with swipl. The rows are test_s13divstr10_swipl.pl, run by its
# all/1 in a fresh directory; the .out holds swipl 11.1.0's lines (af9e2e7e).
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DS10_PL = joinpath(@__DIR__, "test_s13divstr10_swipl.pl")
const _DS10_OUT = joinpath(@__DIR__, "test_s13divstr10_swipl.out")

# the text of the atom that all/1 of the program `path` answers, run in a fresh directory
function _ds10_all(path::String)::String
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    st === :ok || return "not loaded"
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_TL, :all)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = mktempdir(d -> cd(() -> LK.PL_next_solution(gd, ld, qid), d))
        (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || return "no answer: $rc"
        return sym_text(only(lk_answers(ld, (a:a)...)))
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

@testset "S13DIVSTR10: the process's streams come back, file_name keeps its atom, PL_get_stream's errors" begin
    want = split(chomp(read(_DS10_OUT, String)), '\n')
    got = split(chomp(_ds10_all(_DS10_PL)), '\n')
    @test length(want) == 20
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end
end

# white box: `S__iob` is C-internal, no goal reads it. Read off pl-file.c:371-430, 433-497 and 1717-1734.
@testset "S13DIVSTR10: S__iob" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    names = (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
    for i in names
        @test LK.process_stream(ld, i) === LK._PL_stream(ld, i) !== nothing
    end
    out, err = LK.Suser_output(ld), LK.Suser_error(ld)

    # with no saved output, popOutputContext takes Soutput, not user_output (pl-file.c:1733)
    LK.setStandardStream(ld, LK.SNO_USER_OUTPUT, err)
    LK.setStandardStream(ld, LK.SNO_CURRENT_OUTPUT, err)
    @test isempty(ld.IO_output_stack)
    LK.popOutputContext(ld)
    @test LK.Scurout(ld) === out && LK.Suser_output(ld) === err

    # a thread has its creator's user streams and the same process streams
    ldnew = LK._bare_local_data(gd)
    LK.copyStandardStreams(ld, ldnew, ld, 0)
    @test LK.Suser_output(ldnew) === err &&
        LK.process_stream(ldnew, LK.SNO_USER_OUTPUT) === out
    @test ldnew.S__iob === ld.S__iob
    LK.unreferenceStandardStreams(ldnew)

    # a host's replacement is the process's stream from then on
    s = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, IOBuffer())
    @test LK.process_stream(ld, LK.SNO_USER_OUTPUT) === s !== out
    LK.setStandardStream(ld, LK.SNO_USER_OUTPUT, err)
    @test LK.restoreStandardStream(ld, LK.SNO_USER_OUTPUT) === s

    # a process stream a host closes gives way to a new one (freeStream, for a stream Prolog knows)
    LK.getStreamContext(ld, s)
    LK.Sclose(s, ld)
    @test LK.Suser_output(ld) !== s && LK.Suser_output(ld).magic == LK.SIO_MAGIC
    @test LK.process_stream(ld, LK.SNO_USER_OUTPUT) === LK.Suser_output(ld)
end
