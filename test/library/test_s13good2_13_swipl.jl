# ORIGINAL: chunk 13 of the never-called exports (s13good2_common.jl): inclpr and its interval operations, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

# Rows 52 and 70 have a testset of their own, which pins both answers (audit D-1814 item 3; docs/divergence_audit.md).
# Row 70: ours keeps the two rounding modes of inclpr.c's ia_sum and ia_difference; the reference build computes both
# bounds rounded up and so finds neither root of X*X - 2*X = 0.  DIVERGES: (2) in packages/inclpr/inclpr.jl.
# Row 52: the two answers are equal; a tie of -0.0 and 0.0, whose order ours takes from the reference build.
const _G13_APART = [52, 70]
# swipl 11.1.0's lines
const _G13_REF = Dict(
    52 => "52 {}/1 sols([i(2.0,4.0)-i(0.0,2.0)-det],\"\")",
    70 => "70 {}/1 sols([],\"\")"
)
# the kernel's lines
const _G13_OURS = Dict(
    52 => _G13_REF[52],
    70 => "70 {}/1 sols([i(0.0,5.0e-324)-nondet,i(2.0,2.000000000000001)-det],\"\")"
)

"The lines that swipl 11.1.0 on PATH answers for the rows `_G13_APART`."
function _g13_swipl()::Vector{String}
    pl = joinpath(@__DIR__, "s13good2_rows.pl")
    goal = "user:consult('$pl'), gprepare(13, _), forall(member(I, $_G13_APART), (grow_line(I, L), writeln(L)))"
    return cd(mktempdir()) do
        readlines(
            pipeline(
                `swipl -f none -F none -q -g $goal -t halt`; stdin=devnull, stderr=devnull
            )
        )
    end
end

@testset "S13GOOD3 13: inclpr and its interval operations == swipl" begin
    _g2_check(13; apart=_G13_APART)
end

@testset "S13GOOD5 13: inclpr rows 52 and 70, both answers" begin
    want = readlines(joinpath(@__DIR__, "test_s13good2_13_swipl.out"))
    @test [want[i] for i in _G13_APART] == [_G13_REF[i] for i in _G13_APART]
    gd = LK.PL_global_data{_OA}()
    ld = LK.PL_local_data{_OA}(gd)
    cd(mktempdir()) do
        st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "s13good2_rows.pl"))
        @test st === :ok && ball === nothing
        goal = LK.mk_expr(
            _OA,
            _OA[lk_sym(_OA, :gprepare), _oa_int(_OA, 13), lk_var(_OA, UInt64(1))]
        )
        for _ in LK.query_answers(ld, goal)
            break
        end
        for i in _G13_APART
            @test _oa_row(_OA, ld, i, :grow_line) == _G13_OURS[i]
        end
    end
    if get(ENV, "LOGICKERNEL_NO_SWIPL", "") != "1" && Sys.which("swipl") !== nothing
        @test _g13_swipl() == [_G13_REF[i] for i in _G13_APART]
    else
        @test get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") != "1"
    end
end
