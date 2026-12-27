# ORIGINAL: SEGGAP1's rows — pl-segstack.c (`pushSegStack_`, `pushRecordSegStack`, `popSegStack_`, `topOfSegStack`, `popTopOfSegStack_`,
# `scan_chunk`, `scanSegStack`, `free_segstack_chunks`, `clearSegStack_`, `next_chunk_size`) and the inline functions of pl-segstack.h of
# swipl-devel 18168e629eab, as src/pl-segstack.jl models them (chunks that own their bytes, addresses as `Int`).
# The expected values are READ FROM THE C at the pin (pl-segstack.c:52-290, pl-segstack.h:47-210), by hand: swipl cannot be asked, the
# chunked stack is internal to the C (no predicate exposes it), so no row has an oracle answer. Upstream quirks are PINNED as the C reads
# (each says so): a push never raises `chunk_count`, `clearSegStack_` keeps the closed `top` of a filled static chunk, `topsOfSegStack`
# re-reads `last->previous`, the dynamic-only `clearSegStack_` zeroes `unit_size`.
# NOT TESTED HERE: concurrency (the scan against a push: the file has no concurrent scanner) and `tmp_free` (a dropped chunk).
# Mutation-tested by tools/mutants/SEGGAP1.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — names no term type: the stack holds bytes; the include only lets the runner place the file as it does its siblings
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

_le(x::Int) = collect(reinterpret(UInt8, [x]))
_int(b::Vector{UInt8}) = reinterpret(Int, b)[1]
_cell(s, p) = _int(LK.segstack_read(s, p, 8))
"The chunks of `s`, first to last, by the `next` links."
function _chunks(s)
    out = LK.segchunk[]
    c = s.first
    while c !== nothing
        push!(out, c)
        c = c.next
    end
    return out
end
"Push the units `a:b` (8 bytes each) with the macro `pushSegStack`."
function _fill!(s, a, b)
    for i in a:b
        @test LK.pushSegStack(s, _le(i))
    end
end
"Pop the whole stack with `popSegStack`, the values top first."
function _drain!(s)
    out = Int[]
    buf = zeros(UInt8, 8)
    while LK.popSegStack(s, buf)
        push!(out, _int(buf))
    end
    return out
end
"The values `scanSegStack` hands, in the order of the calls."
function _scan(s)
    out = Int[]
    LK.scanSegStack(s, p -> push!(out, _cell(s, p)))
    return out
end
const _STATIC = LK.SEGCHUNK_HEADER + 16                     # a static first chunk of two 8-byte units
_nalloc(req) =
    req < 32768 - 16 ? req : cld(req + 16, Int(Sys.PAGESIZE)) * Int(Sys.PAGESIZE) - 16

@testset "next_chunk_size / the chunk size (pl-segstack.c:59-68, pl-alloc.c tmp_nalloc)" begin
    # twice the last allocated chunk
    @test LK.next_chunk_size(1024, 8) == 2048
    @test LK.next_chunk_size(5000, 8) == 10000
    @test LK.next_chunk_size(1, 8) == 2
    # no allocated chunk: 1024, doubled while below four units (`size < 4*unit_size`)
    @test LK.next_chunk_size(0, 8) == 1024
    @test LK.next_chunk_size(0, 256) == 1024                # 4*256 = 1024: not below
    @test LK.next_chunk_size(0, 257) == 2048                # 1028 > 1024
    @test LK.next_chunk_size(0, 512) == 2048
    @test LK.next_chunk_size(0, 513) == 4096
    @test LK.next_chunk_size(0, 0) == 1024
    # `tmp_nalloc`: a size below the mmap threshold less the header is kept, else whole pages less the header
    @test LK._chunk_nalloc(1024) == 1024
    @test LK._chunk_nalloc(32751) == 32751
    @test LK._chunk_nalloc(32753) == _nalloc(32753)
    @test LK._chunk_nalloc(32753) != 32753
    @test LK._chunk_nalloc(73696) == _nalloc(73696)
end

@testset "initSegStack (pl-segstack.h:187-208)" begin
    s = LK.initSegStack(8, _STATIC)
    c = s.first
    @test c === s.last && c.next === nothing && c.previous === nothing
    @test !c.allocated && c.size == _STATIC && length(c.data) == 16
    @test s.unit_size == 8 && s.chunk_count == 1
    @test s.base == LK.CHUNK_DATA(c) && s.top == s.base && c.top == s.base
    @test s.max == c.addr + _STATIC
    @test LK.emptySegStack(s)
    @test_throws ErrorException LK.initSegStack(8, LK.SEGCHUNK_HEADER)
    # no first chunk: everything zero (the `memset`)
    z = LK.initSegStack(24, 0)
    @test z.unit_size == 24 && z.chunk_count == 0 && z.first === nothing &&
        z.last === nothing
    @test z.base == 0 && z.top == 0 && z.max == 0
    @test LK.emptySegStack(z)
    @test !LK.segStackHasData(z) && !LK.segStackHasSpace(z, 24)
end

@testset "push and pop across chunks (pl-segstack.c:71-166)" begin
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 2)
    @test length(_chunks(s)) == 1 && LK.segStackHasData(s) && !LK.segStackHasSpace(s, 8)
    _fill!(s, 3, 300)
    ch = _chunks(s)
    # static (2 units), then 1024 (123 units: (1024-40)/8) and 2048 (251): 2 + 123 + 175 = 300
    @test [c.size for c in ch] == [_STATIC, 1024, 2048]
    @test [c.allocated for c in ch] == [false, true, true]
    @test s.first === ch[1] && s.last === ch[3]
    @test ch[3].previous === ch[2] && ch[2].previous === ch[1] && ch[1].previous === nothing
    @test s.base == LK.CHUNK_DATA(ch[3]) && s.max == ch[3].addr + 2048
    # a closed chunk keeps the top it was closed at: full
    @test ch[1].top == LK.CHUNK_DATA(ch[1]) + 16
    @test ch[2].top == LK.CHUNK_DATA(ch[2]) + 123 * 8
    # upstream never counts the new chunks in chunk_count (the init set 1)
    @test s.chunk_count == 1
    # the chunk ranges do not overlap, so "top inside this chunk" is unambiguous
    for i in 1:2
        @test ch[i].addr + ch[i].size < ch[i + 1].addr
    end
    @test _drain!(s) == collect(300:-1:1)
    @test LK.emptySegStack(s) && s.last === ch[1] && ch[1].next === nothing
    @test s.base == LK.CHUNK_DATA(ch[1]) && s.max == ch[1].addr + _STATIC && s.top == s.base
    @test s.chunk_count == 1 - 2                            # popSegStack_ decrements
    @test !LK.popSegStack_(s, nothing)                      # empty: false, nothing changes
    # one more than 2 + 123 + 251 opens the fourth chunk, of twice the last
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 377)
    @test [c.size for c in _chunks(s)] == [_STATIC, 1024, 2048, 4096]
    # the chunk sizes double, and past the mmap threshold are whole pages less the header
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 3946)
    @test [c.size for c in _chunks(s)] ==
        [_STATIC, 1024, 2048, 4096, 8192, 16384, _nalloc(32768)]
    @test _drain!(s) == collect(3946:-1:1)
end

@testset "pushSegStack_ / popSegStack_ bytes and addresses (pl-segstack.c:71-166)" begin
    s = LK.initSegStack(8, _STATIC)
    a1 = LK.pushSegStack_(s, _le(11))
    a2 = LK.pushSegStack_(s, _le(22))
    @test a1 == LK.CHUNK_DATA(s.first) && a2 == a1 + 8
    @test _cell(s, a1) == 11 && _cell(s, a2) == 22
    a3 = LK.pushSegStack_(s, _le(33))                       # opens a chunk: the address is its data
    @test a3 == LK.CHUNK_DATA(s.last) && s.last !== s.first && _cell(s, a3) == 33
    @test LK.segstack_read(s, a1, 8) == _le(11)             # an older chunk is still read
    # data NULL: the unit is not written, the address is
    a4 = LK.pushSegStack_(s, nothing)
    @test a4 == a3 + 8 && s.top == a4 + 8
    # popSegStack_ with NULL drops the unit and answers true
    @test LK.popSegStack_(s, nothing) && s.top == a4
    buf = zeros(UInt8, 8)
    @test LK.popSegStack_(s, buf) && _int(buf) == 33
    @test LK.popSegStack_(s, buf) && _int(buf) == 22        # past a chunk: the empty one is dropped, the previous one is read
    @test s.last === s.first && s.first.next === nothing
    @test LK.popSegStack_(s, buf) && _int(buf) == 11
    @test !LK.popSegStack_(s, buf) && _int(buf) == 11       # empty: false and `buf` untouched
    # a unit of 300 bytes, no static chunk: 1024 is below four units (1200), so 2048, of (2048-40)/300 = 6 units
    s = LK.initSegStack(300, 0)
    u(i) = fill(UInt8(i), 300)
    for i in 1:7
        @test LK.pushSegStack_(s, u(i)) != 0
    end
    @test [c.size for c in _chunks(s)] == [2048, 4096]
    @test LK.segstack_read(s, LK.topOfSegStack(s), 300) == u(7)
    # an address or a size outside a chunk is an error, a short source is an error
    @test_throws ErrorException LK.segstack_read(s, 1, 8)
    @test_throws ErrorException LK.segstack_read(s, s.last.addr + s.last.size, 1)
    @test_throws ErrorException LK.segstack_read(s, LK.CHUNK_DATA(s.last), s.last.size)
    @test_throws ErrorException LK.pushSegStack_(s, zeros(UInt8, 10))
end

@testset "pushRecordSegStack (pl-segstack.c:114-127)" begin
    s = LK.initSegStack(8, _STATIC)
    @test LK.pushRecordSegStack(s, 111) && LK.pushRecordSegStack(s, 222)
    @test length(_chunks(s)) == 1 && s.top == s.max         # the first two go in place, no new chunk
    @test LK.pushRecordSegStack(s, 333)                     # no room: pushSegStack_
    @test length(_chunks(s)) == 2 && _cell(s, LK.topOfSegStack(s)) == 333
    @test _drain!(s) == [333, 222, 111]
    # `top + 8 <= max` with no chunk at all (top = max = 0): false, so a chunk is opened
    z = LK.initSegStack(8, 0)
    @test LK.pushRecordSegStack(z, 5) && length(_chunks(z)) == 1 &&
        _cell(z, LK.topOfSegStack(z)) == 5
    # the last 8 bytes of a chunk are used (`<=`)
    d = LK.initSegStack(8, 0)
    @test LK.pushRecordSegStack(d, 1)
    while d.top + 8 <= d.max
        @test LK.pushRecordSegStack(d, 9)
    end
    @test length(_chunks(d)) == 1 && d.top <= d.max && d.max - d.top < 8
    # SEGGAP1-32 (`<` for `<=`): with 8-byte units `pushSegStack_` puts a record that ends at `max` in place too, so a stack of 4-byte
    # units shows which branch ran: the C (`stack->top + sizeof(r) <= stack->max`, pl-segstack.c pushRecordSegStack) stores all 8 bytes
    # and leaves `top == max`; the mutant goes to `pushSegStack_`, which stores one unit and leaves `top == max - 4`.
    e = LK.initSegStack(4, LK.SEGCHUNK_HEADER + 16)
    @test LK.pushRecordSegStack(e, 1) && LK.pushRecordSegStack(e, 2)
    @test e.top == e.max && length(_chunks(e)) == 1 && _cell(e, e.max - 8) == 2
end

@testset "topOfSegStack, popTopOfSegStack_ (pl-segstack.c:168-215, pl-segstack.h:163-183)" begin
    s = LK.initSegStack(8, _STATIC)
    @test LK.topOfSegStack(s) == 0                          # nothing there
    @test LK.topOfSegStack(LK.initSegStack(8, 0)) == 0
    _fill!(s, 1, 3)                                         # 1, 2 in the static chunk, 3 opens a chunk
    @test _cell(s, LK.topOfSegStack(s)) == 3
    @test LK.quickPopTopOfSegStack(s)                       # the 3 goes without discarding the chunk
    @test s.top == s.base && length(_chunks(s)) == 2
    @test !LK.quickPopTopOfSegStack(s)                      # at its base: that would discard the chunk
    @test s.top == s.base
    @test !LK.emptySegStack(s)                              # top == base, but a chunk lies before this one
    # the top is then the last unit of the previous chunk: `chunk->top - unit_size`
    @test _cell(s, LK.topOfSegStack(s)) == 2
    @test LK.topOfSegStack(s) == s.first.top - 8
    LK.popTopOfSegStack(s)                                  # quick fails, popTopOfSegStack_ discards the chunk and drops the 2
    @test length(_chunks(s)) == 1 && s.last === s.first && s.first.next === nothing
    @test s.base == LK.CHUNK_DATA(s.first) && s.max == s.first.addr + _STATIC
    @test s.chunk_count == 0
    @test s.top == s.first.top - 8 && _cell(s, LK.topOfSegStack(s)) == 1
    LK.popTopOfSegStack(s)                                  # quick
    @test LK.emptySegStack(s) && LK.topOfSegStack(s) == 0
    @test_throws ErrorException LK.popTopOfSegStack_(s)     # assert(0): nothing to pop
    # SEGGAP1-45 (`>` for `>=`): a chunk with exactly one unit drops it in place (pl-segstack.c popTopOfSegStack_:
    # `stack->top >= stack->base + stack->unit_size`); the mutant looks for a previous chunk, finds none and raises.
    o = LK.initSegStack(8, _STATIC)
    _fill!(o, 1, 1)
    LK.popTopOfSegStack_(o)
    @test o.top == o.base && LK.emptySegStack(o)
    # a static chunk of exactly one unit: the previous chunk's closed top is one unit above its data (the `>=` of the assert)
    s = LK.initSegStack(8, LK.SEGCHUNK_HEADER + 8)
    _fill!(s, 1, 2)
    @test LK.quickPopTopOfSegStack(s)
    @test s.first.top == LK.CHUNK_DATA(s.first) + 8 && _cell(s, LK.topOfSegStack(s)) == 1
    # several chunks at once: popTopOfSegStack_ loops until a unit is dropped
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 300)
    for i in 300:-1:1
        @test _cell(s, LK.topOfSegStack(s)) == i
        LK.popTopOfSegStack(s)
    end
    @test LK.emptySegStack(s) && LK.topOfSegStack(s) == 0
    # a previous chunk whose closed top is below one unit of data fails the assert
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 3)
    @test LK.quickPopTopOfSegStack(s)
    s.first.top = LK.CHUNK_DATA(s.first)
    @test_throws ErrorException LK.topOfSegStack(s)
end

@testset "popSegStack / pushSegStack macros (pl-segstack.h:88-105)" begin
    s = LK.initSegStack(8, _STATIC)
    @test !LK.popSegStack(s, zeros(UInt8, 8))               # empty: no chunk to go back to
    _fill!(s, 1, 4)
    buf = zeros(UInt8, 8)
    @test LK.popSegStack(s, buf) && _int(buf) == 4          # in the chunk
    @test LK.popSegStack(s, buf) && _int(buf) == 3
    @test LK.popSegStack(s, buf) && _int(buf) == 2          # at the base: popSegStack_ goes back a chunk
    @test LK.popSegStack(s, buf) && _int(buf) == 1
    @test !LK.popSegStack(s, buf) && _int(buf) == 1
    @test length(_chunks(s)) == 1
    # the no-chunk stack opens one at its first push
    z = LK.initSegStack(8, 0)
    @test !LK.popSegStack(z, buf)
    @test LK.pushSegStack(z, _le(7)) && z.last !== nothing && _drain!(z) == [7]
end

@testset "scanSegStack, scan_chunk (pl-segstack.c:237-263)" begin
    s = LK.initSegStack(8, _STATIC)
    @test _scan(s) == Int[]                                 # the static chunk with nothing in it
    @test _scan(LK.initSegStack(8, 0)) == Int[]             # no chunk
    _fill!(s, 1, 1)
    @test _scan(s) == [1]
    _fill!(s, 2, 5)                                         # 1, 2 static; 3, 4, 5 in a chunk
    @test _scan(s) == [5, 4, 3, 2, 1]                       # last to first, over the chunks
    LK.popTopOfSegStack(s)
    @test _scan(s) == [4, 3, 2, 1]
    _fill!(s, 5, 400)
    @test _scan(s) == collect(400:-1:1)
    # the scan hands ADDRESSES: each is in some chunk and holds the unit
    seen = Int[]
    LK.scanSegStack(s, p -> push!(seen, p))
    @test length(seen) == 400 && allunique(seen) && _cell(s, seen[1]) == 400
    # `top` that is not in the last chunk (an asynchronous push moved on): the last chunk's closed `top` is used. Close it by hand at two
    # units (its cells 3 and 4), so that the two readings of `top` differ: the closed top gives 4, 3; a `top` inside the chunk gives what is below it
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 5)
    @test _scan(s) == [5, 4, 3, 2, 1]
    s.last.top = LK.CHUNK_DATA(s.last) + 16
    @test _scan(s) == [5, 4, 3, 2, 1]                       # `top` is inside the chunk
    s.top = 0
    @test _scan(s) == [4, 3, 2, 1]
    s.top = s.last.addr + s.last.size + 100                 # past the chunk
    @test _scan(s) == [4, 3, 2, 1]
    s.top = s.last.addr                                     # the chunk's own address is not inside it (`>`)
    @test _scan(s) == [4, 3, 2, 1]
    s.top = s.last.addr + 1                                 # inside, with no unit above its data
    @test _scan(s) == [2, 1]
    # `top` at the very end of the chunk is inside it (`<=`): all the chunk's cells up to it, then the previous chunk's two
    s.top = s.last.addr + s.last.size
    @test length(_scan(s)) == (s.last.size - LK.SEGCHUNK_HEADER) ÷ 8 + 2
    # `base` not the last chunk's data (the stack has moved to the previous chunk): the previous chunks only, by their closed tops
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 5)
    s.base = LK.CHUNK_DATA(s.first)
    @test _scan(s) == [2, 1]
    # scan_chunk itself: from `top` down to `base`, one unit at a time, nothing below `base + unit`
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 2)
    got = Int[]
    base = LK.CHUNK_DATA(s.first)
    LK.scan_chunk(s, base + 16, base, p -> push!(got, _cell(s, p)))
    @test got == [2, 1]
    # a `top` that is not a whole number of units above `base`: units are taken while `top >= base + unit_size`
    n(top) = (c=Ref(0); LK.scan_chunk(s, top, base, p -> (c[] += 1)); c[])
    @test n(base + 16) == 2
    @test n(base + 15) == 1
    @test n(base + 8) == 1
    @test n(base + 7) == 0
    @test n(base) == 0
end

@testset "clearSegStack_, free_segstack_chunks, discardSegStack (pl-segstack.c:265-296, pl-segstack.h:119-137)" begin
    # a static first chunk that was filled and closed: it keeps its closed top (as the C reads), the dynamic chunks go
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 300)
    ch = _chunks(s)
    LK.clearSegStack(s)
    @test s.first === ch[1] && s.last === ch[1] && ch[1].next === nothing
    @test s.chunk_count == 1 && s.unit_size == 8
    @test s.base == ch[1].top && s.top == ch[1].top && s.base == LK.CHUNK_DATA(ch[1]) + 16
    @test s.max == ch[1].addr + _STATIC
    @test LK.emptySegStack(s)
    @test all(c -> c.next === nothing && c.previous === nothing, ch[2:3])   # free_segstack_chunks
    # no room in what is left: the next push opens a chunk
    @test LK.pushSegStack(s, _le(42)) && length(_chunks(s)) == 2 &&
        _cell(s, LK.topOfSegStack(s)) == 42
    # a static chunk never closed: the stack is back at its data, and the next push goes there
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 1)
    LK.clearSegStack_(s)
    @test s.top == s.base == LK.CHUNK_DATA(s.first) && LK.emptySegStack(s)
    @test LK.pushSegStack_(s, _le(5)) == LK.CHUNK_DATA(s.first) && length(_chunks(s)) == 1
    # all dynamic chunks: the stack is zeroed, `unit_size` too (the memset)
    s = LK.initSegStack(8, 0)
    _fill!(s, 1, 200)
    ch = _chunks(s)
    @test length(ch) == 2
    LK.clearSegStack_(s)
    @test s.unit_size == 0 && s.chunk_count == 0 && s.first === nothing &&
        s.last === nothing
    @test s.base == 0 && s.top == 0 && s.max == 0
    @test !LK.segStackHasSpace(s, 0) && !LK.segStackHasData(s)
    @test all(c -> c.next === nothing && c.previous === nothing, ch)
    # clearSegStack with no chunk does nothing (the stack keeps its unit size); clearSegStack_ reads `first`
    z = LK.initSegStack(8, 0)
    LK.clearSegStack(z)
    @test z.unit_size == 8
    @test_throws TypeError LK.clearSegStack_(z)
    # free_segstack_chunks: every chunk from `c` on, in order; NULL is nothing
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 300)
    ch = _chunks(s)
    LK.free_segstack_chunks(ch[2])
    @test all(c -> c.next === nothing && c.previous === nothing, ch[2:3])
    @test ch[1].next === ch[2]                              # the chunk before is not touched
    @test LK.free_segstack_chunks(nothing) === nothing
    # discardSegStack: a static first chunk stays (its dynamic ones are freed), an all-dynamic stack is freed whole
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 300)
    ch = _chunks(s)
    LK.discardSegStack(s)
    @test ch[1].next === ch[2] &&
        all(c -> c.next === nothing && c.previous === nothing, ch[2:3])
    s = LK.initSegStack(8, 0)
    _fill!(s, 1, 200)
    ch = _chunks(s)
    LK.discardSegStack(s)
    @test all(c -> c.next === nothing && c.previous === nothing, ch)
    LK.discardSegStack(LK.initSegStack(8, 0))               # nothing to do
    s = LK.initSegStack(8, _STATIC)
    LK.discardSegStack(s)                                   # only the static chunk: c->next is NULL
    @test s.first.next === nothing
end

@testset "topsOfSegStack (pl-segstack.h:141-161)" begin
    # SEGGAP1-90 (`count >= 0` for `count > 0`): the mutant goes to the previous chunk after the last unit asked for, and on a stack
    # with a previous chunk it then loops for ever. So the first call is on a stack with ONE chunk, where the mutant raises at once; it
    # is outside `@test`, so that the raise ends this testset before the calls that would not return.
    u = LK.initSegStack(8, _STATIC)
    _fill!(u, 1, 1)
    one = LK.topsOfSegStack(u, 1)
    @test one == [u.top - 8]
    s = LK.initSegStack(8, _STATIC)
    _fill!(s, 1, 5)                                         # 1, 2 static; 3, 4, 5 in a chunk
    vals(n) = [_cell(s, p) for p in LK.topsOfSegStack(s, n)]
    @test LK.topsOfSegStack(s, 0) == Int[]
    @test vals(1) == [5]
    @test vals(2) == [5, 4]
    @test vals(3) == [5, 4, 3]
    @test vals(4) == [5, 4, 3, 2]                           # into the previous chunk, by its closed top
    @test vals(5) == [5, 4, 3, 2, 1]
    # upstream re-reads `stack->last->previous` at each step: asking for more than there is reads the previous chunk again (pinned)
    @test vals(7) == [5, 4, 3, 2, 1, 2, 1]
    @test LK.topsOfSegStack(s, 3) == [s.top - 8, s.top - 16, s.top - 24]
    # a stack with no previous chunk and too few units: an error here (undefined upstream)
    t = LK.initSegStack(8, _STATIC)
    _fill!(t, 1, 1)
    @test_throws ErrorException LK.topsOfSegStack(t, 2)
end

@testset "segchunk / segstack layout (pl-segstack.h:47-68)" begin
    @test LK.SEGCHUNK_HEADER == 40
    @test fieldnames(LK.segstack)[1:2] == (:unit_size, :chunk_count)
    @test LK.CHUNK_DATA(LK.initSegStack(8, _STATIC).first) ==
        LK.initSegStack(8, _STATIC).first.addr + 40
    @test LK.segStackHasData(LK.initSegStack(8, _STATIC)) == false
    @test LK.segStackHasSpace(LK.initSegStack(8, _STATIC), 16)
    @test !LK.segStackHasSpace(LK.initSegStack(8, _STATIC), 17)
end
