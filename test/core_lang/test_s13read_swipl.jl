# ORIGINAL: what src/pl-read.jl did not do as pl-read.c, found by reading it against the C (S13READ).
# test/core_lang/test_s13read_swipl.jl
#   * test_s13read_swipl.pl: each check(Id) compares with the value swipl 10.1.20 gives (with `swipl` on PATH the live run repeats them);
#   * UNVERIFIED on the kernel: gate decides (the swipl side was run, the kernel side was not).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SRD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SRD_PL = joinpath(@__DIR__, "test_s13read_swipl.pl")
const _SRD_IDS = [
    "location", "conversion", "conversion_off", "var_functor", "var_functor_blank",
    "var_functor_off", "dot_op", "dot_op_off",
    "newline_warning", "newline_no_warning", "newline_iso", "newline_error",
    "collected_in_read", "no_room", "tag_errors",
    "clash_place", "block_op_name", "clause_again",
    "raw_location", "latin_name"
]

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

@testset "the reader as swipl's (test_s13read_swipl.pl)" begin
    gd = LK.PL_global_data{_SRD}()
    ld = LK.PL_local_data{_SRD}(gd)
    st, _ = LK.load_file!(gd, ld, _SRD_PL)
    @test st === :ok
    @testset "$id" for id in _SRD_IDS
        @test _srd_check(gd, ld, id)
    end
    @testset "an id without a clause fails: check/1 is called with the id" begin
        @test !_srd_check(gd, ld, "no_such_id")
    end
end

const _SRD_SWIPL =
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

# The row swipl 11.1.0, the reference of the live run, answers otherwise: upstream changed it after that version.
# SYNC: 11.1.3 303707ae1 (asked: 11.1.3 succeeds, 11.1.0 fails)
const _SRD_LATER = ["clause_again"]

if _SRD_SWIPL !== nothing
    @testset "the values of test_s13read_swipl.pl are still swipl's" begin
        ids = join(_SRD_IDS, ",")
        goal = "consult('$_SRD_PL'), forall(member(I, [$ids]), (check(I) -> writeln(ok) ; writeln(no))), halt"
        out = read(
            pipeline(`swipl -q -f none -F none -g $goal`; stdin=devnull, stderr=devnull),
            String
        )
        # (a check that fails writes the value it got on a line before)
        @test filter(in(("ok", "no")), split(chomp(out), '\n')) ==
            [id in _SRD_LATER ? "no" : "ok" for id in _SRD_IDS]
    end
else
    @info "S13READ DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here."
end
