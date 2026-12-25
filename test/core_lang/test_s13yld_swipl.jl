# ORIGINAL: S13YLD's gate for engine_yield/1 (pl-vmi.c I_YIELD and the resume of pl-wam.c PL_next_solution) in engines, against swipl.
# No swipl-devel counterpart as a file. test_s13yld_swipl.pl logs, per row, every result of engine_next/2 and engine_post/3;
# test_s13yld_swipl.out is that log as swipl 10.1.20 writes it (`swipl -q -f none -F none -g "run(F),halt"`, stdin /dev/null). The
# kernel writes its log the same way; with `swipl` on PATH the live log is compared with the pinned file too.
# UNVERIFIED on the kernel: gate decides (the pinned file is swipl's; no row has run on the kernel).
# TERM TYPES PER CHUNK: REFERENCE — the run loop over term references; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _YL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _YL_PROGRAM = joinpath(@__DIR__, "test_s13yld_swipl.pl")
const _YL_PINNED = joinpath(@__DIR__, "test_s13yld_swipl.out")

"`name(args...)` of module user run once in a query opened with PL_Q_CATCH_EXCEPTION: the status of PL_next_solution."
function _yl_query(gd, ld, name::String, args::Vector{_YL})::Int
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_YL, Symbol(name))), length(args), LK.MODULE_user(gd)
    )
    @assert proc !== nothing "no predicate $name/$(length(args))"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, max(length(args), 1))
    pvm = LK.PutVarMap()
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = Int(LK.PL_next_solution(gd, ld, qid))
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

_yl_true(rc::Int)::Bool = rc == Int(LK.PL_S_TRUE) || rc == Int(LK.PL_S_LAST)

"A booted database that has consulted the program."
function _yl_db()
    gd = LK.PL_global_data{_YL}()
    ld = LK.PL_local_data{_YL}(gd)
    st, _ = LK.load_file!(gd, ld, _YL_PROGRAM)
    @assert st === :ok
    return gd, ld
end

"The log split at its `row(N)` lines: one string per row."
function _yl_rows(text::String)::Vector{String}
    rows = String[]
    for line in split(text, '\n'; keepempty=false)
        startswith(line, "row(") && push!(rows, "")
        @assert !isempty(rows)
        rows[end] *= line * "\n"
    end
    return rows
end

@testset "engine_yield/1 and the resume after it: the log as swipl's, row by row" begin
    pinned = _yl_rows(read(_YL_PINNED, String))
    @test length(pinned) == 15
    gd, ld = _yl_db()
    out = joinpath(mktempdir(), "out")
    @test _yl_true(_yl_query(gd, ld, "run", _YL[lk_sym(_YL, Symbol(out))]))
    ours = isfile(out) ? _yl_rows(read(out, String)) : String[]
    @test length(ours) == length(pinned)
    for i in 1:min(length(ours), length(pinned))
        @test ours[i] == pinned[i]
    end
end

@testset "the pinned log is swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "S13YLD LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: the rows 1 to 15, in order
        @test [first(split(r, "\n")) for r in _yl_rows(read(_YL_PINNED, String))] ==
            ["row($i)" for i in 1:15]
    else
        out = joinpath(mktempdir(), "out")
        goal = "run('" * out * "'),halt"
        run(
            pipeline(
                `$swipl -q -f none -F none -g $goal $_YL_PROGRAM`;
                stdin=devnull, stdout=devnull, stderr=devnull
            )
        )
        @test read(out, String) == read(_YL_PINNED, String)
    end
end
