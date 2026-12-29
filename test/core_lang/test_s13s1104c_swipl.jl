# ORIGINAL: S13S1104C - the fixes of swipl-devel between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4, b610936f1): the other kernel C (text, dicts,
# transactions, arithmetic, streams). test_s13s1104c_swipl.pl is consulted by the kernel; every row is the test the upstream commit brought (named there) and its
# answer in test_s13s1104c_swipl.out is what that test asks for. Asked of 11.0.4: the same (no live comparison).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_fcs(x) = lk_sym(_FC, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _fc_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_fcs(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_FC, LK.fresh_var_keys!(1)), pvm)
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

@testset "a stream context after the close is warned of, with a backtrace (pl-file.c, pl-stream.c, swipl-devel 244c67ec1)" begin
    gd = LK.PL_global_data{_FC}()
    ld = LK.PL_local_data{_FC}(gd)
    ld.GD = gd
    s = LK.Snew(ld, LK.Sjulia_io(IOBuffer(), false), LK.SIO_OUTPUT, LK.Siofunctions)
    n0 = length(ld.messages)
    @test LK.getStreamContext(ld, s) != 0
    @test length(ld.messages) == n0                     # an open stream: nothing is said
    err = IOBuffer()
    LK.unallocStream(s, err, ld)
    @test occursin(
        r"^WARNING: unallocStream\(\): stream 0x[0-9a-f]+ has context\?\?\n$",
        String(take!(err))
    )
    @test length(ld.messages) == n0 + 1                 # print_backtrace_named("unallocStream")
    c = LK.Snew(ld, LK.Sjulia_io(IOBuffer(), false), LK.SIO_OUTPUT, LK.Siofunctions)
    c.magic = LK.SIO_CMAGIC                             # what Sclose() leaves
    LK.getStreamContext(ld, c)
    @test length(ld.messages) == n0 + 2                 # print_backtrace_named("getStreamContext")
    d = LK.Snew(ld, LK.Sjulia_io(IOBuffer(), false), LK.SIO_OUTPUT, LK.Siofunctions)
    d.context_closed = true                             # what freeStream() leaves while the stream is still open (964abee0d)
    LK.getStreamContext(ld, d)
    @test length(ld.messages) == n0 + 3
    # closed while another thread holds its lock: Sunlock() frees it after freeStream() removed the context, and nothing is said
    e = LK.Snew(ld, LK.Sjulia_io(IOBuffer(), false), LK.SIO_OUTPUT, LK.Siofunctions)
    @test LK.getStreamContext(ld, e) != 0
    LK.freeStream(ld, e)
    n1 = length(ld.messages)
    LK.unallocStream(e, err, ld)
    @test isempty(String(take!(err)))
    @test length(ld.messages) == n1
end

@testset "the rows of the 11.0.4 fixes, through a program" begin
    gd = LK.PL_global_data{_FC}()
    ld = LK.PL_local_data{_FC}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13s1104c_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13s1104c_swipl.out"))
    @test !isempty(expected)
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_fc_row(gd, ld, String(name)))" == "$name $answer"
    end
end
