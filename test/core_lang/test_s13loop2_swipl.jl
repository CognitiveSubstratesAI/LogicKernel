# ORIGINAL: S13LOOP2's gate: the arms of pl-vmi.c that left the run loop (I_RESET, I_EXITRESET, I_CALLCONT, shift_common, S_VIRGIN,
# S_WRAP, S_TABLED, S_TRIE_GEN, trie_gen_single), against swipl. No swipl-devel counterpart as a file. I_YIELD's rows are
# test_s13yld_swipl.jl's. test_s13loop2_swipl.pl writes one line per row; test_s13loop2_swipl.out is that log as swipl 10.1.20 writes
# it (`swipl -q -f none -F none -g "run(F),halt"`, stdin /dev/null).
# UNVERIFIED on the kernel: gate decides (the pinned file is swipl's; no row has run on the kernel).
# TERM TYPES PER CHUNK: REFERENCE — the run loop over term references; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _L2_PROGRAM = joinpath(@__DIR__, "test_s13loop2_swipl.pl")
const _L2_PINNED = joinpath(@__DIR__, "test_s13loop2_swipl.out")

"`name(args...)` of module user run once in a query opened with PL_Q_CATCH_EXCEPTION: the status of PL_next_solution."
function _l2_query(gd, ld, name::String, args::Vector{_L2})::Int
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_L2, Symbol(name))), length(args), LK.MODULE_user(gd)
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

_l2_true(rc::Int)::Bool = rc == Int(LK.PL_S_TRUE) || rc == Int(LK.PL_S_LAST)

"A booted database that has consulted the program."
function _l2_db()
    gd = LK.PL_global_data{_L2}()
    ld = LK.PL_local_data{_L2}(gd)
    st, _ = LK.load_file!(gd, ld, _L2_PROGRAM)
    @assert st === :ok
    return gd, ld
end

@testset "the arms outlined from the run loop: every row as swipl's" begin
    pinned = readlines(_L2_PINNED)
    @test length(pinned) == 33
    gd, ld = _l2_db()
    out = joinpath(mktempdir(), "out")
    @test _l2_true(_l2_query(gd, ld, "run", _L2[lk_sym(_L2, Symbol(out))]))
    ours = isfile(out) ? readlines(out) : String[]
    @test length(ours) == length(pinned)
    for i in 1:min(length(ours), length(pinned))
        @test ours[i] == pinned[i]
    end
end

@testset "the pinned log is swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "S13LOOP2 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: one line for each clause of row/3, in its order
        @test [first(split(l, ":")) for l in readlines(_L2_PINNED)] ==
            [m[1] for m in eachmatch(r"^row\((\w+),"m, read(_L2_PROGRAM, String))]
    else
        out = joinpath(mktempdir(), "out")
        goal = "run('" * out * "'),halt"
        run(
            pipeline(
                `$swipl -q -f none -F none -g $goal $_L2_PROGRAM`;
                stdin=devnull, stdout=devnull, stderr=devnull
            )
        )
        @test read(out, String) == read(_L2_PINNED, String)
    end
end
