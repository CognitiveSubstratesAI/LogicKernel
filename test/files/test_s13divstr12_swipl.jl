# ORIGINAL: no upstream file; LogicKernel's own rows for src/os/pl-file.jl and src/os/pl-os.jl (S13DIVSTR12).
# The expected lines of the first set are swipl 11.1.0's: `swipl -q -f none -F none -g "all(T),write(T),halt" test_s13divstr12_swipl.pl`.
# NOT RUN when written.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DS12_PL = joinpath(@__DIR__, "test_s13divstr12_swipl.pl")
const _DS12_OUT = joinpath(@__DIR__, "test_s13divstr12_swipl.out")

# the text of the atom that all/1 of the program `path` answers, run in a fresh directory
function _ds12_all(path::String)::String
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

@testset "S13DIVSTR12: aliases, stream_pair/3 and temporary files" begin
    want = split(chomp(read(_DS12_OUT, String)), '\n')
    got = split(chomp(_ds12_all(_DS12_PL)), '\n')
    @test length(want) == 13
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end
end

# white box from here: no goal of plain Prolog reads a lock count or asks for the C's accessors.

function _ds12_engine()
    gd = LK.PL_global_data{_TL}()
    return gd, LK.PL_local_data{_TL}(gd)
end

function _ds12_stream(ld, flags::UInt32)
    s = LK._std_stream(ld, IOBuffer(), flags | LK.SIO_LBUF)
    s.position = s.posbuf
    return s
end

# pl-file.c:6249-6259: every stream getIOStreams locked is released, the output twice when Error names it too
@testset "S13DIVSTR12: set_system_IO/3 leaves no lock behind" begin
    gd, ld = _ds12_engine()
    s = _ds12_stream(ld, LK.SIO_OUTPUT)
    LK.getStreamContext(ld, s)
    LK.aliasStream(ld, gd, s, lk_sym(_TL, :ds12b))
    LK.aliasStream(ld, gd, s, lk_sym(_TL, :ds12c))
    a = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, a, lk_sym(_TL, :user_input))
    LK.PL_put_atom(ld, a + 1, lk_sym(_TL, :ds12b))
    LK.PL_put_atom(ld, a + 2, lk_sym(_TL, :ds12c))
    @test s.locks == 0
    @test !LK._set_system_IO(ld, a, a + 1, a + 2, (x, y) -> 0)
    @test s.locks == 0
end

# SWI-Stream.h:334-336: `Sinput`, `Soutput` and `Serror` are `&S__iob[0..2]`, whatever the user streams are.
@testset "S13STDIO: Sinput, Soutput and Serror are the process's streams" begin
    _, ld = _ds12_engine()
    s = _ds12_stream(ld, LK.SIO_OUTPUT)
    in, out, err = LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld)
    @test in !== out && out !== err
    for n in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
        LK.setStandardStream(ld, n, s)
    end
    @test LK.Sinput(ld) === in && LK.Soutput(ld) === out && LK.Serror(ld) === err
end

# pl-file.c getStreamContext, SYNC 11.0.4: 244c67ec1: the stream address, where to report, a backtrace
@testset "S13DIVSTR12: an erased stream that is made known again gives a warning" begin
    _, ld = _ds12_engine()
    io = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, io)
    s = _ds12_stream(ld, LK.SIO_OUTPUT)
    LK.getStreamContext(ld, s)
    @test isempty(take!(io))
    s = _ds12_stream(ld, LK.SIO_OUTPUT)
    s.erased = true
    LK.getStreamContext(ld, s)
    @test occursin(
        r"^WARNING: created stream context for closed stream 0x[0-9a-f]+\.  Please report at:\nWARNING:   https://github\.com/SWI-Prolog/swipl-devel/issues\n",
        String(take!(io))
    )
end

# pl-os.c:612-623 and pl-file.c:3960-3976
@testset "S13DIVSTR12: file names go through the locale's encoding" begin
    _, ld = _ds12_engine()
    @test LK._os_file_name("abc.txt") == "abc.txt"
    @test sym_text(LK._file_name_atom(_TL, "/tmp/abc")) == "/tmp/abc"
    name, file = LK.TemporaryFile(ld, "ds12", "txt", true)
    close(file)
    @test isfile(name)
    @test LK.free_tmp_name(name, LK.TMP_FILE) && !isfile(name)
    @test !LK.free_tmp_name(name, LK.TMP_FILE)
end

# The difference that stands: `%p` of a stream blob is the stream's number in the table, not an address.
@testset "S13DIVSTR12: a stream blob prints the numbers of its streams" begin
    gd, ld = _ds12_engine()
    text(ref) = begin
        s = _ds12_stream(ld, LK.SIO_OUTPUT)
        io = s.handle.io
        LK.write_stream_ref(s, ref, 0)
        LK.Sflush(s)
        String(take!(io))
    end
    @test text(LK.stream_ref(10, 0)) == "<stream>(0xa)"
    @test text(LK.stream_ref(0, 11)) == "<stream>(0xb)"
    @test text(LK.stream_ref(10, 11)) == "<stream>(0xa,0xb)"
    io = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, io)
    @test !LK.save_stream_ref(gd, ld, LK.stream_ref(10, 0))
    LK.Sflush(LK.Serror(ld))
    @test occursin("Cannot save reference to <stream>(0xa,0x0)", String(take!(io)))
end

# The difference that stands: upstream dereferences NULL where the current stream is unset and the argument unbound.
@testset "S13DIVSTR12: current_input/1 without a current input is an existence error" begin
    _, ld = _ds12_engine()
    t = LK.PL_new_term_ref(ld)
    @test !LK.current_io(ld, t, nothing, :current_input)
    @test LK.PL_exception(ld, 0) != 0
end
