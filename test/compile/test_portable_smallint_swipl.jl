# ORIGINAL: the integer ranges pl-comp.c chooses instructions by — PLMINTAGGEDINT/PLMAXTAGGEDINT (pl-incl.h) against a live swipl's tagged-integer flags, and is_portable_smallint (pl-comp.c) under the portable_vmi flag; upstream has no unit for them.
# test/compile/test_portable_smallint_swipl.jl — Q1's instruction-choice helper (user, 2026-10-03):
# the term interface gives a number's SEMANTIC kind and value; whether an integer becomes an inline
# operand (H_SMALLINT, A_ADD_FC) is upstream's own `is_portable_smallint`, separately.
using Test, LogicKernel
using LogicKernel:
    is_portable_smallint, PLMINTAGGEDINT, PLMAXTAGGEDINT, PL_local_data, PL_global_data,
    truePrologFlag, clearPrologFlagMask!, PLFLAG_PORTABLE_VMI

@testset "is_portable_smallint (pl-comp.c)" begin
    ld = PL_local_data{DefaultTerm}(PL_global_data{DefaultTerm}())
    @test truePrologFlag(ld, PLFLAG_PORTABLE_VMI)      # swipl's default, checked live below
    i32lo, i32hi = Int64(typemin(Int32)), Int64(typemax(Int32))
    # portable_vmi = true: tagged AND within int32, so the code runs on 32-bit VMs too
    for (i, want) in
        ((0, true), (-1, true), (i32hi, true), (i32lo, true), (i32hi + 1, false),
        (i32lo - 1, false), (PLMAXTAGGEDINT, false), (PLMINTAGGEDINT, false))
        @test is_portable_smallint(ld, i) == want
    end
    # portable_vmi = false: any tagged integer
    clearPrologFlagMask!(ld, PLFLAG_PORTABLE_VMI)
    @test is_portable_smallint(ld, PLMAXTAGGEDINT) &&
        is_portable_smallint(ld, PLMINTAGGEDINT)
    @test is_portable_smallint(ld, i32hi + 1)
    @test !is_portable_smallint(ld, PLMAXTAGGEDINT + 1) &&
        !is_portable_smallint(ld, PLMINTAGGEDINT - 1)
    @test !is_portable_smallint(ld, typemax(Int64)) &&
        !is_portable_smallint(ld, typemin(Int64))
end

# is_portable_constant (pl-comp.c at af9e2e7e, lines 267-288): an atom, or a tagged integer whose WORD survives
# `(word)(sword)(int32_t)(uint32_t)w == w` under portable_vmi. The word is `i << 8 | TAG_INTEGER` (LMASK_BITS 8,
# bb4ccf71), so the bound is -2^23 <= i < 2^23, NOT the ±2^24 of 10.1.20 (7 mask bits) and NOT
# PLMINTAGGEDINT32 (that stays ±2^24). Expected values: python3, `w = (i << 8 | 3) mod 2^64`, int32 round trip.
# TERM TYPES PER CHUNK: ALL — is_portable_constant on every term type: src/pl-comp.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using LogicKernel:
    is_portable_constant, PLMINTAGGEDINT32, PLMAXTAGGEDINT32, mk_nil, mk_expr
const _PCB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "is_portable_constant: the word of the integer must survive int32 (pl-comp.c)" begin
    ld = PL_local_data{_PCB}(PL_global_data{_PCB}())
    g(v) = lk_gnd(_PCB, v)
    @test truePrologFlag(ld, PLFLAG_PORTABLE_VMI)
    # an atom and [] are portable, whatever the flag; a float, a string, a compound and a big integer never
    @test is_portable_constant(ld, lk_sym(_PCB, :a))
    @test is_portable_constant(ld, mk_nil(_PCB))
    @test !is_portable_constant(ld, g(1.5)) && !is_portable_constant(ld, g("s"))
    fa = mk_expr(_PCB, _PCB[lk_sym(_PCB, :f), lk_sym(_PCB, :a)])
    @test !is_portable_constant(ld, fa)
    @test !is_portable_constant(ld, g(big(2)^70))
    # portable_vmi = true: the edges of -2^23 <= i < 2^23, and the 7-mask-bit edges of 10.1.20 that moved
    for (i, want) in
        ((0, true), (1, true), (-1, true), (2^23 - 1, true), (2^23, false), (-2^23, true),
        (-2^23 - 1, false), (2^24 - 1, false), (2^24, false), (-2^24, false),
        (-2^24 - 1, false), (2^31, false), (2^55 - 1, false), (-2^55, false))
        @test is_portable_constant(ld, g(i)) == want
    end
    # the tagged-integer range of the 32-bit code is not the bound: PLMINTAGGEDINT32 = -2^24 is still the flag's range
    @test PLMINTAGGEDINT32 == -2^24 && PLMAXTAGGEDINT32 == 2^24 - 1
    @test !is_portable_constant(ld, g(Int64(PLMAXTAGGEDINT32)))
    @test !is_portable_constant(ld, g(Int64(PLMINTAGGEDINT32)))
    # portable_vmi = false: every tagged integer (swipl returns true past the `if`), none outside the tagged range
    clearPrologFlagMask!(ld, PLFLAG_PORTABLE_VMI)
    for i in (2^23, 2^24, -2^24, 2^31, -2^31 - 1, 2^55 - 1, -2^55)
        @test is_portable_constant(ld, g(i))
    end
    @test !is_portable_constant(ld, g(2^55)) && !is_portable_constant(ld, g(-2^55 - 1))
    @test is_portable_constant(ld, lk_sym(_PCB, :a)) && !is_portable_constant(ld, g(1.5))
end

const _PSWIPL = (get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl"))
const _PSWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"

if _PSWIPL !== nothing
    @testset "the tagged range and the portable_vmi default are swipl's" begin
        out = read(
            `swipl -g "current_prolog_flag(min_tagged_integer,N), current_prolog_flag(max_tagged_integer,M), current_prolog_flag(portable_vmi,P), format('~w ~w ~w~n',[N,M,P])" -t halt`,
            String
        )
        lo, hi, pv = split(strip(out))
        # TAG1G (audit D-1501 item 2; guard comes out in the pin-move step): the branch expects swipl's af9e2e7e range, min -2^55 =
        # -36028797018963968 and max 2^55-1 = 36028797018963967; swipl 10.1.20 (the pin 18168e629eab) answers min -72057594037927936 and
        # max 72057594037927935 (+-2^56). Skipped, with the reason logged, while the live range is not the branch's.
        if !lk_range_edge_skip(@__FILE__, "min_tagged_integer, max_tagged_integer")
            @test parse(Int64, lo) == PLMINTAGGEDINT
            @test parse(Int64, hi) == PLMAXTAGGEDINT
        end
        @test pv == "true" &&
            truePrologFlag(
            PL_local_data{DefaultTerm}(PL_global_data{DefaultTerm}()), PLFLAG_PORTABLE_VMI
        )
    end
elseif _PSWIPL_REQUIRED
    error(
        "LOGICKERNEL_REQUIRE_SWIPL=1 but `swipl` is not on PATH — the tagged-range check would be skipped"
    )
else
    @info "UPSTREAM DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI's analysis job."
    @testset "swipl check skipped only where it is not required" begin
        @test !_PSWIPL_REQUIRED
    end
end
