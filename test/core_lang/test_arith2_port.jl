# ORIGINAL: ARITH2 — the pl-arith.c rows nan15, pushForMark and popForMark (white-box); the expected NaN is swipl 10.1.20's canonical `1.5NaN` (0x7ff8000000000000).
# test/core_lang/test_arith2_port.jl — on every term type (the local data is built over it):
#   * `nan15` reads `1.5NaN` through `str_number` and returns exactly the NaN `const_nan` (`PL_nan`) holds, bit for bit;
#   * `arith_pushForMark` / `arith_popForMark` (evalExpression's term stack, pl-arith.c `pushForMark`/`popForMark`):
#     a location and its reference flag come back as pushed, last in first out, and the stack is left as it was.
using Test, LogicKernel

# TERM TYPES PER CHUNK: ALL — the arithmetic layer rides the term layer: src/pl-arith.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A2T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const LK = LogicKernel

@testset "ARITH2 pl-arith.c rows ($(LK_TERM_IMPL))" begin
    @testset "nan15 = const_nan, bit for bit" begin
        gd = LK.PL_global_data{_A2T}()
        ld = LK.PL_local_data{_A2T}(gd)
        x = LK.nan15(ld)
        @test isnan(x)
        @test reinterpret(UInt64, x) == reinterpret(UInt64, LK.const_nan)
        @test reinterpret(UInt64, x) == reinterpret(UInt64, LK.PL_nan())
        @test reinterpret(UInt64, x) == 0x7ff8000000000000       # swipl: the quiet NaN, positive, no payload
    end

    @testset "pushForMark / popForMark: the pair back, last in first out" begin
        stack = Int[]
        for (p, wr) in ((1, false), (2, true), (1000, true), (123456789, false), (0, true))
            @test LK.arith_pushForMark(stack, p, wr)
        end
        @test length(stack) == 5
        @test LK.arith_popForMark(stack) == (0, true)
        @test LK.arith_popForMark(stack) == (123456789, false)
        @test LK.arith_popForMark(stack) == (1000, true)
        @test LK.arith_popForMark(stack) == (2, true)
        @test LK.arith_popForMark(stack) == (1, false)
        @test isempty(stack)
        # a stack with an earlier occupant keeps it: evalExpression's `sbase`
        stack = [42]
        @test LK.arith_pushForMark(stack, 7, true)
        @test LK.arith_popForMark(stack) == (7, true)
        @test stack == [42]
        # the word is `ptr2word(p)|wr`: the flag is the lowest bit, the location above it
        stack = Int[]
        LK.arith_pushForMark(stack, 5, true)
        LK.arith_pushForMark(stack, 5, false)
        @test stack == [(5 << 1) | 1, 5 << 1]
    end
end
