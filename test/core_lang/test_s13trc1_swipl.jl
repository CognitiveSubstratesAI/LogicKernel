# ORIGINAL: a differential of the debugger's ports in the run loop (S13TRC1: `debug_call_continue`, `debug_exit_continue`,
# `debug_unify_continue`, `debug_redo_continue`, the fail port and the two cut ports of pl-vmi.c, `vmi_fopen` of pl-wam.c, all at
# swipl-devel 18168e629eab) against swipl. test_s13trc1_swipl.pl holds the program and the rows; the .out is swipl 10.1.20's own output:
#     swipl -q -f none -F none -g "go_to('test_s13trc1_swipl.out'),halt" test_s13trc1_swipl.pl </dev/null
# Every row compares the answers of a traced goal and the ports seen by prolog_trace_interception/4, with the actions continue, fail,
# retry and ignore. A live swipl run is compared too when `swipl` is on PATH.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _TRC_PL = joinpath(@__DIR__, "test_s13trc1_swipl.pl")
const _TRC_OUT = joinpath(@__DIR__, "test_s13trc1_swipl.out")

"The kernel's lines of `go_to/1`, and the local data the rows ran in."
function trc_kernel_lines(::Type{T})::Tuple{Vector{String}, LK.PL_local_data{T}} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, _ = LK.load_file!(gd, ld, _TRC_PL)
    st === :ok || return ["load: $st"], ld
    out = tempname()
    goal = mk_expr(
        T,
        T[
            lk_sym(T, :(:)), lk_sym(T, :user),
            mk_expr(T, T[lk_sym(T, :go_to), lk_sym(T, Symbol(out))])
        ]
    )
    answers = LK.query_answers(ld, goal; limit=1)
    return isempty(answers) ? ["go_to/1 failed"] : String.(readlines(out)), ld
end

@testset "S13TRC1: the debugger's ports and actions == swipl's" begin
    expected = String.(readlines(_TRC_OUT))
    @test length(expected) == 23
    lines, ld = trc_kernel_lines(_TT)
    @test length(lines) == length(expected)
    for i in 1:min(length(lines), length(expected))
        @test lines[i] == expected[i]
    end
    @test !ld.debugstatus_debugging && !ld.debugstatus_tracing      # each row ends with notrace, nodebug
    @test ((@atomic ld.alerted) & LK.ALERT_DEBUG) == 0                        # updateAlerted followed the flag
    @test LK.live_states(ld) == 0

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "S13TRC1 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked)."
    else
        out = tempname()
        run(
            pipeline(
                `$swipl -q -f none -F none -g "go_to('$out'),halt" $_TRC_PL`;
                stdin=devnull, stderr=devnull
            )
        )
        @test String.(readlines(out)) == expected
    end
end
