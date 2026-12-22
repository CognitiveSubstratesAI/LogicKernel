# ORIGINAL: tests of the leaf functions of pl-alloc.c coded by ALLOC1 (audit D-1382): newTerm, put_double,
# PL_linger, heapUsed, initAlloc, initTCMalloc, initPTMalloc, initMalloc. Written UNRUN (an edit-only lane): the first run is the queue's.
# The expected values are read from the C at the pin (18168e62, src/pl-alloc.c:835-845, :1009-1030, :1213-1230, :1246-1850):
# these are internal functions swipl cannot be asked about; the Prolog-visible behaviour (the flag `malloc`) is a known difference
# pinned in test/core_lang/test_prolog_flag_swipl.jl.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — `newTerm` and `put_double` build cells of the term layer: src/pl-alloc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))
# `linger_always` and `free_lingering` are tested in test_struct_c.jl (the port on `definition.lingering`)

@testset "newTerm (pl-alloc.c:835) lays out one unbound cell" begin
    db = _RDB()
    ld = db.ld
    top = ld.gTop
    p = LK.newTerm(ld)
    @test ld.gTop == top + 1 && p == top + 1
    @test ld.gstack[p] == LK.word(0)                # setVar
    q = LK.newTerm(ld)
    @test q == p + 1 && ld.gTop == top + 2
end

@testset "put_double (pl-alloc.c:1009): a float term, a NaN canonical" begin
    @test LK.float_value(LK.put_double(_R, 1.5)) === 1.5
    @test LK.float_value(LK.put_double(_R, -0.0)) === -0.0
    @test LK.float_value(LK.put_double(_R, Inf)) === Inf
    canon = reinterpret(UInt64, LK.PL_nan())
    for bits in (0x7ff8000000000000, 0x7ff8000000001234, 0xfff8000000000001)
        d = reinterpret(Float64, bits)
        @test isnan(d)
        @test reinterpret(UInt64, LK.float_value(LK.put_double(_R, d))) == canon
    end
end

@testset "PL_linger / heapUsed / the init functions (pl-alloc.c:1213, 1734, 1246-1850)" begin
    # no Boehm collector at the pin: `return false`; any object
    @test LK.PL_linger(nothing) === false
    @test LK.PL_linger(Ref(1)) === false
    # tcmalloc is not linked, so the C's weak symbols are NULL: the answer is the constant 0
    @test LK.heapUsed() === 0
    @test LK.initAlloc() === nothing
    @test LK.initTCMalloc() === 0 && LK.initTCMalloc() === 0
    @test LK.initPTMalloc() === false && LK.initPTMalloc() === false
    @test LK.initMalloc() === false
end

# ---- ALLOC1, second piece: the string family, equalIndirect and the size arithmetic of the mapped regions ----
# Expected values are read from the C at the pin (src/pl-alloc.c:893-1050, :1303-1336, :1629-1637): internal functions, swipl cannot be
# asked about them. Everything below is hand-written; the kernel holds a string as a `String` term, so the 'B'/'W' kind is told by content.

@testset "globalString / globalWString / getCharsString / getCharsWString (pl-alloc.c:893-990)" begin
    # a byte string: the bytes are Latin-1 characters, read back as the same bytes; no wide reading
    s = LK.globalString(_R, UInt8[0x68, 0x69, 0xe9])
    @test LK.number_kind(s) == LK.NUM_STRING
    @test LK.string_value(s) == "hié"
    @test LK.getCharsString(s) == UInt8[0x68, 0x69, 0xe9]
    @test LK.getCharsWString(s) === nothing

    # the empty string, and a NUL byte (the length is carried, not found by a terminator)
    e = LK.globalString(_R, UInt8[])
    @test LK.string_value(e) == "" && LK.getCharsString(e) == UInt8[]
    z = LK.globalString(_R, UInt8[0x00, 0x41])
    @test LK.string_value(z) == "\0A" && LK.getCharsString(z) == UInt8[0x00, 0x41]

    # a wide string: a code point above 0xff makes it a 'W' string; getCharsString has no bytes (NULL), the wide reading has the code points
    cps = Int[0x68, 0x20ac, 0x1f600]
    w = LK.globalWString(_R, cps)
    @test LK.number_kind(w) == LK.NUM_STRING
    @test LK.string_value(w) == "h€\U1f600"
    @test LK.getCharsString(w) === nothing
    @test LK.getCharsWString(w) == cps

    # globalWString of code points all <= 0xff is the 8-bit ('B') string: the same term as globalString's, read back as bytes
    b8 = LK.globalWString(_R, Int[0x68, 0xe9])
    @test LK.getCharsString(b8) == UInt8[0x68, 0xe9]
    @test LK.getCharsWString(b8) === nothing
    @test LK.equalIndirect(b8, LK.globalString(_R, UInt8[0x68, 0xe9]))

    # 0xff is the largest 'B' character, 0x100 the smallest 'W' one
    @test LK.getCharsString(LK.globalWString(_R, Int[0xff])) == UInt8[0xff]
    @test LK.getCharsWString(LK.globalWString(_R, Int[0x100])) == [0x100]
    @test LK.getCharsString(LK.globalWString(_R, Int[0x100])) === nothing

    # not a string term: upstream reads the words unchecked; here string_value throws
    @test_throws ArgumentError LK.getCharsString(_rg(1))
    @test_throws ArgumentError LK.getCharsWString(_rg(1.5))
end

@testset "equalIndirect (pl-alloc.c:1038): header and data" begin
    @test LK.equalIndirect(
        LK.globalString(_R, UInt8[0x61]), LK.globalString(_R, UInt8[0x61])
    )
    @test !LK.equalIndirect(
        LK.globalString(_R, UInt8[0x61]), LK.globalString(_R, UInt8[0x62])
    )
    @test !LK.equalIndirect(
        LK.globalString(_R, UInt8[0x61]), LK.globalString(_R, UInt8[0x61, 0x61])
    )
    # two floats of the same value, and two NaNs: put_double makes the NaN canonical, so the data are equal
    @test LK.equalIndirect(LK.put_double(_R, 2.5), LK.put_double(_R, 2.5))
    @test !LK.equalIndirect(LK.put_double(_R, 2.5), LK.put_double(_R, -2.5))
    @test LK.equalIndirect(
        LK.put_double(_R, NaN), LK.put_double(_R, reinterpret(Float64, 0x7ff8000000001234))
    )
    # an integer and a float of the same value differ (different headers): SWI's identity, `1` and `1.0` are not the same term
    @test !LK.equalIndirect(_rg(1), _rg(1.0))
    @test !LK.equalIndirect(_rg(1.0), _rg(1))
end

@testset "pgsize / roundpgsize / tmp_nalloc / tmp_nrealloc / stack_nalloc / stack_nrealloc (pl-alloc.c:1303-1336, 1629-1637)" begin
    p = LK.pgsize()
    @test p == Int(Sys.PAGESIZE) && p >= 4096 && count_ones(p) == 1
    @test LK.MMAP_THRESHOLD == 32768
    # offsetof(map_region, data): `size_t size` (8), `bool mmapped` padded to the alignment of `double data[1]` (8): data at 16
    @test LK.SA_OFFSET == 16

    # roundpgsize: whole pages, a full page stays
    @test LK.roundpgsize(0) == 0
    @test LK.roundpgsize(1) == p && LK.roundpgsize(p - 1) == p && LK.roundpgsize(p) == p
    @test LK.roundpgsize(p + 1) == 2p && LK.roundpgsize(3p) == 3p

    # tmp_nalloc: below MMAP_THRESHOLD - SA_OFFSET the request itself; from there the whole pages that hold it and the header, less the header
    lim = LK.MMAP_THRESHOLD - LK.SA_OFFSET
    @test LK.tmp_nalloc(0) == 0 && LK.tmp_nalloc(1) == 1 &&
        LK.tmp_nalloc(lim - 1) == lim - 1
    for req in (lim, lim + 1, 40000, 100000)
        expect = cld(req + 16, p) * p - 16
        @test LK.tmp_nalloc(req) == expect
        @test (req + 16) <= expect + 16 < req + 16 + p        # holds the request, less than one page of slack
    end

    # tmp_nrealloc: no block is tmp_nalloc; a block not mapped stays small below the threshold; a mapped one is always page-rounded
    for req in (0, 100, lim - 1, lim, 40000)
        @test LK.tmp_nrealloc(nothing, req) == LK.tmp_nalloc(req)
    end
    @test LK.tmp_nrealloc(false, 100) == 100
    @test LK.tmp_nrealloc(false, lim - 1) == lim - 1
    @test LK.tmp_nrealloc(false, lim) == cld(lim + 16, p) * p - 16
    @test LK.tmp_nrealloc(true, 100) == cld(100 + 16, p) * p - 16
    @test LK.tmp_nrealloc(true, lim - 1) == cld(lim - 1 + 16, p) * p - 16
    @test LK.tmp_nrealloc(true, 40000) == cld(40000 + 16, p) * p - 16

    # the stack_ functions are the tmp_ ones
    for req in (0, 100, lim, 40000)
        @test LK.stack_nalloc(req) == LK.tmp_nalloc(req)
        for m in (nothing, false, true)
            @test LK.stack_nrealloc(m, req) == LK.tmp_nrealloc(m, req)
        end
    end
end
