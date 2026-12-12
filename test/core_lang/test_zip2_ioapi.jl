# ORIGINAL: direct calls of pl-zip.c's minizip file functions (`zopen64_file` ... `zclone_mem`, pl-zip.c 235-449), `zset_time`, `zipper_file` and
# `initZip` (src/pl-zip.jl, step ZIP2). No swipl differential: these are the callbacks minizip's `unzOpen2_64` and `zipOpen2_64` are handed over a
# file, a Prolog stream and a memory region, and swipl has no predicate that reaches one without a zip reader, so every expected value is written by
# hand from the C text of the pin (src/pl-zip.c @ 18168e629eab), the reason given at each row. The kernel's zip predicates, whose differential is
# test/core_lang/test_zip1_swipl.jl, never reach them (no zipper can be made).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the term layer, through the local data `zclose_stream` raises its errors on: src/pl-zip.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ZT = lk_term_type(Union{Int64, Float64, String})

const _ZBYTES = collect(UInt8, 0x01:0x0a)              # ten bytes, 1..10

@testset "ZIP2: a memory region: zopen64_mem, zread_mem, zwrite_mem, ztell64_mem" begin
    m = LK.mem_stream(copy(_ZBYTES), 0, 10, 4)
    # pl-zip.c: zopen64_mem sets `here` to `start` and answers the stream itself
    @test LK.zopen64_mem(nothing, m, LK.ZLIB_FILEFUNC_MODE_READ) === m
    @test m.here == 0
    # pl-zip.c: `assert(!(mode&ZLIB_FILEFUNC_MODE_CREATE))`
    @test_throws AssertionError LK.zopen64_mem(nothing, m, LK.ZLIB_FILEFUNC_MODE_CREATE)
    # a short read: `copy = size`, `here` moves by it
    buf = zeros(UInt8, 6)
    @test LK.zread_mem(nothing, m, buf, UInt64(4)) === UInt64(4)
    @test buf == UInt8[1, 2, 3, 4, 0, 0]
    @test LK.ztell64_mem(nothing, m) === UInt64(4)
    # a read past the end: `here + size > end` copies `end - here`
    @test LK.zread_mem(nothing, m, buf, UInt64(100)) === UInt64(6)
    @test buf == UInt8[5, 6, 7, 8, 9, 10]
    @test LK.ztell64_mem(nothing, m) === UInt64(10)
    # at the end: nothing is copied, the buffer is not touched
    @test LK.zread_mem(nothing, m, buf, UInt64(3)) === UInt64(0)
    @test buf == UInt8[5, 6, 7, 8, 9, 10]
    @test LK.ztell64_mem(nothing, m) === UInt64(10)
    # a read of exactly the rest: not past the end, the whole `size`
    LK.zopen64_mem(nothing, m, LK.ZLIB_FILEFUNC_MODE_READ)
    @test LK.zread_mem(nothing, m, zeros(UInt8, 10), UInt64(10)) === UInt64(10)
    @test m.here == 10
    @test LK.zread_mem(nothing, m, zeros(UInt8, 1), UInt64(0)) === UInt64(0)
    # a region that starts inside its vector: the offsets count from `start`, and `zopen64_mem` rewinds to it
    r = LK.mem_stream(copy(_ZBYTES), 2, 8, 9)
    LK.zopen64_mem(nothing, r, LK.ZLIB_FILEFUNC_MODE_READ)
    @test r.here == 2
    @test LK.ztell64_mem(nothing, r) === UInt64(0)
    buf = zeros(UInt8, 10)
    @test LK.zread_mem(nothing, r, buf, UInt64(10)) === UInt64(6)
    @test buf[1:6] == UInt8[3, 4, 5, 6, 7, 8] && all(==(0x00), buf[7:10])
    @test LK.ztell64_mem(nothing, r) === UInt64(6)
    # pl-zip.c: zwrite_mem sets errno to EACCES and answers (uLong)-1; the region is not touched
    d = copy(_ZBYTES)
    w = LK.mem_stream(d, 0, 10, 3)
    Base.Libc.errno(0)
    @test LK.zwrite_mem(nothing, w, UInt8[0xff, 0xff], UInt64(2)) === typemax(UInt64)
    @test Base.Libc.errno() == 13                      # EACCES, errno.h
    @test d == _ZBYTES && w.here == 3
end
