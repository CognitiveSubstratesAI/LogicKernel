# ORIGINAL: S13X00B's test of the memory of xpce's objects (packages/xpce/src/ker/alloc.c, alloc.h, and validAddress/isAddress of
# h/kernel.h). The expected values are worked out from the C, the line is named where it is not plain. xpce objects hold no terms, so
# there is no term type to choose.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
const H = XPCE.S_alloc

@testset "roundAlloc (alloc.h)" begin
    @test X.ALLOCSIZE_alloc == 65000
    @test X.ALLOCFAST == 1024
    # at most two words: two words; else the next multiple of 8
    @test X.roundAlloc.([0, 1, 16, 17, 24, 25, 1001]) == [16, 16, 16, 24, 24, 32, 1008]
end

@testset "pceInitAlloc" begin
    H.allocbytes = 77
    H.wastedbytes = 5
    X.pceInitAlloc()
    # alloc(sizeof(intptr_t)) after the counters are 0
    @test H.allocbytes == 8
    @test H.wastedbytes == 0
    @test H.allocTop - H.allocBase == 8
end

@testset "alloc, unalloc" begin
    X.pceInitAlloc()
    size = X.structsize(X.Area)
    @test size == 56                        # header 3 words, x y w h
    a = X.alloc(size)
    @test a isa X.instance
    @test length(a.slots) == 4 && all(isnothing, a.slots)
    @test a.flags == 0 && a.references == 0
    @test H.allocbytes == 8 + 56
    @test a.address % 16 == 0
    @test H.allocTop == a.address + 56

    b = X.alloc(size)
    @test b.address >= a.address + 56 && b.address % 16 == 0
    @test H.allocbytes == 8 + 2 * 56
    @test X.objectAt(a.address) === a
    @test X.objectAt(b.address) === b
    @test X.objectAt(a.address + 8) === nothing

    # an object number and back (kernel.h: PointerToInt, longToPointer)
    @test X.longToPointer(Int(X.PointerToCInt(a))) === a
    @test X.IntToPointer(X.PointerToInt(b)) === b

    top, base = H.allocTop, H.allocBase
    X.unalloc(size, a)
    @test H.allocbytes == 8 + 56
    @test X.objectAt(a.address) === nothing
    @test X.objectAt(b.address) === b
    # free() leaves allocBase and allocTop
    @test H.allocTop == top && H.allocBase == base
    @test X.isAddress(a)
    # a view is the object
    X.unalloc(size, X.Area(b))
    @test X.objectAt(b.address) === nothing
    @test H.allocbytes == 8
    # free(NULL)
    X.unalloc(8, nothing)
    @test H.allocbytes == 0

    @test length(X.alloc(24).slots) == 0
    @test length(X.alloc(25).slots) == 1
    @test length(X.alloc(32).slots) == 1
    c, d = X.alloc(0), X.alloc(0)
    @test c.address != d.address
end

@testset "allocRange, validAddress, isAddress" begin
    X.pceInitAlloc()
    a = X.alloc(56)
    @test X.validAddress(a) && X.isAddress(a)
    @test X.validAddress(H.allocBase) && !X.validAddress(H.allocBase - 1)
    @test X.validAddress(H.allocTop - 1) && !X.validAddress(H.allocTop)
    @test X.validAddress(a.address + 4) && !X.isAddress(a.address + 4)
    @test X.isAddress(a.address + 8)
    @test !X.validAddress(nothing) && !X.isAddress(nothing)
    # a number whose bits lie in the range: its lowest bit is set
    n = X.TaggedNum(a.address | 1)
    @test X.validAddress(n) && !X.isAddress(n)
    @test !X.validAddress(X.toInt(5))

    # a static object lies below all others: Base moves, Top stays
    top = H.allocTop
    @test X.NIL.address < H.allocBase
    @test !X.isAddress(X.NIL)
    X.allocRange(X.NIL, X.structsize(X.Constant))
    @test H.allocBase == X.NIL.address
    @test H.allocTop == top
    @test X.isAddress(X.NIL)
    @test X.objectAt(X.NIL.address) === X.NIL
end

@testset "texts and the wasted core" begin
    X.pceInitAlloc()
    # strlen(s) + 1 bytes
    @test X.save_string("abc") == "abc"
    @test H.allocbytes == 8 + 4
    @test X.save_string("é") == "é"
    @test H.allocbytes == 8 + 4 + 3

    pce = X.Pce(X.alloc(X.structsize(X.Pce)))
    @test X.listWastedCorePce(pce, X.ON) === true
    @test X.listWastedCorePce(pce, X.DEFAULT) === true
end
