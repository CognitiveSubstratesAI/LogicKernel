# CLASS: test
# ORIGINAL: the C API `sort_r()` of pl-rsort.c (src/pl-rsort.jl). swipl cannot be asked: no predicate reaches `sort_r()` with a comparison
# of the caller's, so every expectation is written by hand from the contract of `qsort_r` (the comparison's result is read by SIGN, the
# context argument reaches every call, the vector is sorted in place) and from the DIVERGES of src/pl-rsort.jl (the sort is stable).
# No term type is used.
using Test, LogicKernel
const LK = LogicKernel

# results far from -1/0/1, so a comparison read by value and not by sign gives another order
_rs_cmp(a::Int, b::Int, sign::Int)::Int = 7 * sign * (a - b)
_rs_key(a::Tuple{Int, Char}, b::Tuple{Int, Char}, ::Nothing)::Int = a[1] - b[1]
function _rs_count(a::Int, b::Int, calls::Vector{Int})::Int
    calls[1] += 1
    return a - b
end

@testset "sort_r (pl-rsort.c)" begin
    v = [3, 1, 2, 5, 4]
    @test LK.sort_r!(v, _rs_cmp, 1) === nothing
    @test v == [1, 2, 3, 4, 5]                    # in place, a negative result puts `a` first

    LK.sort_r!(v, _rs_cmp, -1)                    # the context argument turns the order round
    @test v == [5, 4, 3, 2, 1]

    p = [(2, 'a'), (1, 'b'), (2, 'c'), (1, 'd'), (2, 'e')]
    LK.sort_r!(p, _rs_key, nothing)               # equal elements keep their order
    @test p == [(1, 'b'), (1, 'd'), (2, 'a'), (2, 'c'), (2, 'e')]

    calls = [0]
    w = [2, 1]
    LK.sort_r!(w, _rs_count, calls)               # the context is the caller's own object, not a copy
    @test w == [1, 2]
    @test calls[1] > 0

    e = Int[]
    @test LK.sort_r!(e, _rs_cmp, 1) === nothing
    @test isempty(e)
end
