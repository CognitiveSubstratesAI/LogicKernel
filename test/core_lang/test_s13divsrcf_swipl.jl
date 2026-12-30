# ORIGINAL: S13DIVSRCF — the differential rows of the comparison of pl-debug.c (and the files read with it) with the port:
# `prolog_debug/1` reads the topic as ISO Latin-1 text. Expected values: test_s13divsrcf_swipl.out, from swipl 11.1.0
# (test_s13divsrcf_swipl.pl). NOT YET RUN when written.
# TERM TYPES PER CHUNK: ALL — the topic is read from a term reference and the errors are built from it: src/pl-debug.jl, src/pl-error.jl
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _SRCF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# the answer of s13srcf_row(N, R) as text
function srcf_row(gd, ld, n::Int)::String
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_SRCF, :s13srcf_row)), 2, LK.MODULE_user(gd)
    )
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_int64(ld, a, n)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        String(sym_text(lk_answers(ld, a + 1)[1]))
    else
        "no answer"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

@testset "prolog_debug/1 takes ISO Latin-1 text == swipl 11.1.0" begin
    want = readlines(joinpath(@__DIR__, "test_s13divsrcf_swipl.out"))
    gd = LK.PL_global_data{_SRCF}()
    ld = LK.PL_local_data{_SRCF}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13divsrcf_swipl.pl"))
    @test st === :ok
    @test length(want) == 6
    for n in eachindex(want)
        @test (n, srcf_row(gd, ld, n)) == (n, want[n])
    end
end

# `--no-signals` (pl-setup.c initSignals reads the flag `signals`): no OS signal has a record but the alert signal. The expected line:
#   swipl -q -f none -F none --no-signals -g "findall(S, (member(S,[fpe,pipe,alrm,term,hup,xcpu,usr2]), current_signal(S,_,H),
#     H \== default), L), writeq(L), nl" -g halt > test_s13divsrcf_nosig_swipl.out
"Start a database with `args`: what `-g goal` wrote to `user_output`."
function srcf_start(args::Vector{String})::String
    gd = LK.PL_global_data{_SRCF}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_SRCF}(gd)
    out = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
    goal =
        "findall(S, (member(S,[fpe,pipe,alrm,term,hup,xcpu,usr2]), current_signal(S,_,H), " *
        "H \\== default), L), writeq(L), nl"
    @test LK.PL_initialise!(
        gd, ld, vcat(String["swipl", "-f", "none", "-F", "none"], args, ["-g", goal])
    )
    s = LK.Soutput(ld)
    s === nothing || LK.Sflush(s)
    return String(take!(out))
end

@testset "--no-signals gives the OS signals no handler == swipl 11.1.0" begin
    want = read(joinpath(@__DIR__, "test_s13divsrcf_nosig_swipl.out"), String)
    @test srcf_start(["--no-signals"]) == want
end
