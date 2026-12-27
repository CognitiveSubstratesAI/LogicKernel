# ORIGINAL: S13TRC2's gate for what an uncaught exception does at its throw (pl-vmi.c b_throw_debug) and for the exception port of the
# debug-mode unwinding (b_throw_unwind_debug), against swipl. No swipl-devel counterpart as a file.
# test_s13trc2_swipl.pl logs, per row, every error or warning message, every exception port of its predicates and what runs after;
# test_s13trc2_swipl.out is that log as swipl 10.1.20 writes it (`swipl -q -f none -F none -g "run(F),halt"`, stdin /dev/null). The
# kernel writes its log the same way; with `swipl` on PATH the live log is compared with the pinned file too.
# `'$call_no_catch'/1` runs its goal in a PL_Q_NORMAL query (pl-pro.c), `sig_atomic/1` in a PL_Q_PASS_EXCEPTION one. A query with
# PL_Q_CATCH_EXCEPTION is opened from Julia only (hand-written from pl-vmi.c:5058-5062: nothing is printed).
# Row 18 (a deterministic frame's port) needs the debugger's choice point of the call port (branch wip/s13-trc1).
# UNVERIFIED on the kernel: gate decides (the pinned file is swipl's; no row has run on the kernel).
# TERM TYPES PER CHUNK: REFERENCE — the run loop's unwinding over term references; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _TR_PROGRAM = joinpath(@__DIR__, "test_s13trc2_swipl.pl")
const _TR_PINNED = joinpath(@__DIR__, "test_s13trc2_swipl.out")

"`name(args...)` of module user run once in a query opened with PL_Q_CATCH_EXCEPTION: the status of PL_next_solution."
function _tr_query(gd, ld, name::String, args::Vector{_TR})::Int
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_TR, Symbol(name))), length(args), LK.MODULE_user(gd)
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

_tr_true(rc::Int)::Bool = rc == Int(LK.PL_S_TRUE) || rc == Int(LK.PL_S_LAST)

"A booted database that has consulted the program."
function _tr_db()
    gd = LK.PL_global_data{_TR}()
    ld = LK.PL_local_data{_TR}(gd)
    st, _ = LK.load_file!(gd, ld, _TR_PROGRAM)
    @assert st === :ok
    return gd, ld
end

"The log split at its `row(N)` lines: one string per row."
function _tr_rows(text::String)::Vector{String}
    rows = String[]
    for line in split(text, '\n'; keepempty=false)
        startswith(line, "row(") && push!(rows, "")
        @assert !isempty(rows)
        rows[end] *= line * "\n"
    end
    return rows
end

@testset "the uncaught exception's message, the exception port and retry: the log as swipl's, row by row" begin
    pinned = _tr_rows(read(_TR_PINNED, String))
    @test length(pinned) == 18
    gd, ld = _tr_db()
    out = joinpath(mktempdir(), "out")
    @test _tr_true(_tr_query(gd, ld, "run", _TR[lk_sym(_TR, Symbol(out))]))
    ours = isfile(out) ? _tr_rows(read(out, String)) : String[]
    @test length(ours) == length(pinned)
    for i in 1:min(length(ours), length(pinned))
        @test ours[i] == pinned[i]
    end
end

@testset "PL_Q_CATCH_EXCEPTION: the host catches, nothing is printed and no tracer starts" begin
    gd, ld = _tr_db()
    @test _tr_true(_tr_query(gd, ld, "q_setup", _TR[]))
    @test _tr_query(gd, ld, "p_err", _TR[]) == Int(LK.PL_S_EXCEPTION)
    @test _tr_true(_tr_query(gd, ld, "q_quiet", _TR[]))
    @test !ld.debugstatus_debugging
end

@testset "the pinned log is swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "S13TRC2 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: the rows 1 to 18, in order
        @test [first(split(r, "\n")) for r in _tr_rows(read(_TR_PINNED, String))] ==
            ["row($i)" for i in 1:18]
    else
        out = joinpath(mktempdir(), "out")
        goal = "run('" * out * "'),halt"
        run(
            pipeline(
                `$swipl -q -f none -F none -g $goal $_TR_PROGRAM`;
                stdin=devnull, stdout=devnull, stderr=devnull
            )
        )
        @test read(out, String) == read(_TR_PINNED, String)
    end
end
