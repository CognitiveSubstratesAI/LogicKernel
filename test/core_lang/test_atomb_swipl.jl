# ORIGINAL: white-box cases of `exitAtoms` (src/pl-atom.jl, ATOMB); upstream has no unit test of it (it prints the hash statistics of a debug build at halt: `DEBUG(MSG_HASH_STAT, PL_on_halt(exitAtoms, NULL))`), so each case is hand-written from the C of pl-atom.c at swipl-devel 18168e629eab, with its reason
# test/core_lang/test_atomb_swipl.jl — ATOMB: exitAtoms (pl-atom.c).
#   * the line is the C format `"hashstat: %d lookupAtom() calls used %d strcmp() calls\n"` with the two counts, read
#     off pl-atom.c by hand (swipl cannot be asked: the hook exists only in a debug build, `O_DEBUG`);
#   * the function returns 0 and prints exactly once, whatever `status` is (`(void)status`);
#   * no case reads a term and no engine is built; the term-type header below is the chunk's convention;
#   * UNVERIFIED on the kernel: gate decides (written without a Julia run): every kernel answer.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ABT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"`(result, lines)`: what `exitAtoms` returns and what it prints for `status`, `lookups` and `cmps`."
function _ab_exit(status::Int, lookups::Int, cmps::Int)
    lines = String[]
    rc = LK.exitAtoms(s -> push!(lines, s), status, lookups, cmps)
    return (rc, lines)
end

@testset "exitAtoms: one hashstat line with the two counts, returns 0 (pl-atom.c)" begin
    rc, lines = _ab_exit(0, 12, 34)
    @test rc == 0
    @test lines == ["hashstat: 12 lookupAtom() calls used 34 strcmp() calls\n"]

    rc, lines = _ab_exit(0, 0, 0)                          # a table nothing was looked up in
    @test rc == 0
    @test lines == ["hashstat: 0 lookupAtom() calls used 0 strcmp() calls\n"]
end

@testset "exitAtoms: the exit status is not read (pl-atom.c `(void)status`)" begin
    for status in (0, 1, 2, -1, 255)
        @test _ab_exit(status, 7, 9) ==
            (0, ["hashstat: 7 lookupAtom() calls used 9 strcmp() calls\n"])
    end
end

@testset "exitAtoms: the counts are printed in the order lookups, then cmps (pl-atom.c)" begin
    _, lines = _ab_exit(0, 1, 2)
    @test lines == ["hashstat: 1 lookupAtom() calls used 2 strcmp() calls\n"]
    _, lines = _ab_exit(0, 2, 1)
    @test lines == ["hashstat: 2 lookupAtom() calls used 1 strcmp() calls\n"]
    # a count past the 32-bit `int` of the C is printed whole (the kernel's counter is an Int)
    _, lines = _ab_exit(0, typemax(Int32) + 1, 0)
    @test lines == ["hashstat: 2147483648 lookupAtom() calls used 0 strcmp() calls\n"]
end
