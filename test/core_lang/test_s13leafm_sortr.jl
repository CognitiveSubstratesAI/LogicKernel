# ORIGINAL: S13LEAFM — white-box test of pl-rsort.c `sort_r_arg_swap` (src/pl-rsort.jl), the unit of the joined tree's
# test_ones_rows.jl that needs nothing else; test_rsort.jl holds `sort_r` itself. No Prolog goal calls the comparison shim, so
# the expected values are the C at the pin 18168e629eab. At the join test_ones_rows.jl replaces this file. No term type is used.
# NOT RUN when written. Mutants: tools/mutants/S13LEAFM.py.
using Test, LogicKernel
const LK = LogicKernel

@testset "sort_r_arg_swap (pl-rsort.c)" begin
    # pl-rsort.c:`(ss->compar)(aa, bb, ss->arg)`: the comparison gets the two elements first and the context LAST.
    @testset "argument order" begin
        s = LK.sort_r_data(7, (a, b, arg) -> 100a + 10b + arg)
        @test LK.sort_r_arg_swap(s, 1, 2) == 127        # a=1, b=2, arg=7
        @test LK.sort_r_arg_swap(s, 2, 1) == 217
    end
    @testset "the context reaches the comparison" begin
        s = LK.sort_r_data(10, (a, b, arg) -> arg * (a - b))
        @test LK.sort_r_arg_swap(s, 3, 5) == -20
        @test LK.sort_r_arg_swap(s, 5, 3) == 20
        @test LK.sort_r_arg_swap(s, 4, 4) == 0
    end
    @testset "a sort through the shim" begin
        s = LK.sort_r_data(-1, (a, b, arg) -> arg * (a - b))    # arg = -1: descending
        xs = [3, 1, 4, 1, 5, 9, 2, 6]
        sort!(xs; lt=(x, y) -> LK.sort_r_arg_swap(s, x, y) < 0)
        @test xs == [9, 6, 5, 4, 3, 2, 1, 1]
    end
    @testset "the result is an Int" begin
        @test LK.sort_r_arg_swap(LK.sort_r_data(1, (a, b, arg) -> a + b + arg), 1, 1) isa
            Int
    end
end
