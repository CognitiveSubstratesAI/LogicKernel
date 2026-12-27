# ORIGINAL: tests of the buffer family of pl-buffer.c (growBuffer, the string-buffer stack) and pl-segstack.c next_chunk_size, coded by BUF1.
# test/core_lang/test_buf1_swipl.jl. Written UNRUN (an edit-only lane): the first run is the queue's.
# EVERY expected value is hand-written, read from the C at the pin (18168e62: src/os/pl-buffer.c:41-308, src/os/pl-buffer.h:36-190,
# src/pl-segstack.c:59-70, src/pl-alloc.c:1290-1400), because swipl cannot answer them: these are C internals of the foreign
# interface (a `char *` block, the stack behind BUF_STACK) that no Prolog predicate reaches. The sizes are computed from the
# page size where the page size decides (tmp_nalloc rounds to whole pages, `Sys.PAGESIZE` read at start), and also pinned for 4096.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — byte buffers of the foreign interface, no term is read
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"Everything `f()` writes to stderr, read back from a file."
function _stderr_of(f)
    path, io = mktemp()
    close(io)
    Base.redirect_stdio(f; stderr=path)
    text = read(path, String)
    rm(path)
    return text
end

"A new thread's local data (no frame, no buffers) and its buffer stores."
function _buf_ld()
    ld = _RDB_unbooted().ld
    return (ld, ld.fli)
end

"A stacked buffer whose entry is stamped with the frame reference `fr` (`findBuffer` itself reads the running frame)."
function _stack_at!(ld, fr::Int)
    b = LK.findBuffer(ld, LK.BUF_STACK)
    LK.currentBuffer(ld.fli.string_buffers).frame = fr
    return b
end

"The pages-rounded size `tmp_nalloc` gives for a request of at least MMAP_THRESHOLD - SA_OFFSET bytes."
_mapped(req) = cld(req + 16, Sys.PAGESIZE) * Sys.PAGESIZE - 16

@testset "next_chunk_size (pl-segstack.c:59-69)" begin
    # no allocated last chunk: 1024, doubled until it holds four units
    @test LK.next_chunk_size(0, 1) == 1024
    @test LK.next_chunk_size(0, 8) == 1024
    @test LK.next_chunk_size(0, 256) == 1024        # 4 * 256 == 1024: not smaller, stays
    @test LK.next_chunk_size(0, 257) == 2048        # 4 * 257 == 1028 > 1024
    @test LK.next_chunk_size(0, 1000) == 4096       # 4000 <= 4096
    @test LK.next_chunk_size(0, 1025) == 8192       # 4100 > 4096
    # an allocated last chunk: twice its size, whatever the unit
    @test LK.next_chunk_size(1024, 1) == 2048
    @test LK.next_chunk_size(4096, 5000) == 8192
end

@testset "Buffer: initial states, initBuffer / discardBuffer / emptyBuffer (pl-buffer.h:158-185)" begin
    b = LK.newBuffer(100)
    @test length(b.data) == 100 && b.top == 0 && LK.isStaticBuffer(b) &&
        !LK.isNullBuffer(b) && !b.mmapped
    n = LK.newNullBuffer(8)
    @test LK.isNullBuffer(n) && !LK.isStaticBuffer(n) && isempty(n.data) &&
        length(n.static_buffer) == 8
    # discard on the static array and on NULL updates nothing
    LK.discardBuffer!(b)
    LK.discardBuffer!(n)
    @test LK.isStaticBuffer(b) && LK.isNullBuffer(n)
    # a heap block: grow, then initBuffer! goes back to the static array (initBuffer! frees no block; Julia's memory is dropped)
    LK.growBuffer!(b, 101)
    @test !LK.isStaticBuffer(b) && length(b.data) == 512
    b.top = 40
    LK.emptyBuffer!(b, 4096)                        # 512 < 4096: the block stays, top is 0
    @test !LK.isStaticBuffer(b) && length(b.data) == 512 && b.top == 0
    b.top = 40
    LK.emptyBuffer!(b, 512)                         # 512 < 512 is false: discarded, back to the static array of 100
    @test LK.isStaticBuffer(b) && length(b.data) == 100 && b.top == 0
    LK.growBuffer!(b, 101)
    LK.discardBuffer!(b)                            # a heap block: no block left
    @test LK.isNullBuffer(b) && b.top == 0
    LK.initBuffer!(b)
    @test LK.isStaticBuffer(b) && length(b.data) == 100 && b.top == 0
    # emptyBuffer on the static array of a small buffer keeps the 512 bytes
    s = LK.newBuffer(LK.SMALL_STATIC_BUFFER_SIZE)
    s.top = 7
    LK.emptyBuffer!(s, 0)
    @test LK.isStaticBuffer(s) && length(s.data) == 512 && s.top == 0
end

@testset "growBuffer (pl-buffer.c:41-72)" begin
    # room already: nothing moves
    b = LK.newBuffer(100)
    b.top = 40
    @test LK.growBuffer!(b, 60)                     # max - top == 60: enough
    @test LK.isStaticBuffer(b) && length(b.data) == 100 && b.top == 40
    # from the static array: the new block is at least 512 and the bytes are copied
    for i in 1:100
        b.static_buffer[i] = UInt8(i)
    end
    @test LK.growBuffer!(b, 61)
    @test !LK.isStaticBuffer(b) && length(b.data) == 512 && b.top == 40 && !b.mmapped
    @test b.data[1:100] == UInt8.(1:100)
    # the block doubles until top + minfree fits: 512 -> 1024 for 40 + 900 (40 + 1000 would give 2048)
    @test LK.growBuffer!(b, 900)
    @test length(b.data) == 1024 && b.top == 40
    @test b.data[1:100] == UInt8.(1:100)            # a grown (non-static) block keeps its bytes
    # a request that fills the doubled size exactly does not double again: 40 + 472 == 512
    e = LK.newBuffer(100)
    e.top = 40
    @test LK.growBuffer!(e, 472)
    @test length(e.data) == 512
    # exactly full is room enough, one more byte is not
    b.top = 24
    @test LK.growBuffer!(b, 1000)
    @test length(b.data) == 1024
    @test LK.growBuffer!(b, 1001)
    @test length(b.data) == 2048
    # a 512 byte static array asked for 513: the doubling starts from 512
    s = LK.newBuffer(LK.SMALL_STATIC_BUFFER_SIZE)
    @test LK.growBuffer!(s, 513)
    @test length(s.data) == 1024 && !LK.isStaticBuffer(s)
    # a static array that already is 1024 or more: sz starts from osz
    t = LK.newBuffer(2048)
    @test LK.growBuffer!(t, 2049)
    @test length(t.data) == 4096
    # below the map threshold nothing is mapped: 16384 + 16 < 32768
    u = LK.newBuffer(100)
    @test LK.growBuffer!(u, 9000)                   # 512 -> 16384
    @test length(u.data) == 16384 && !u.mmapped
    # the request that reaches the threshold is mapped, whole pages less the 16 byte header (tmp_nalloc)
    v = LK.newBuffer(100)
    @test LK.growBuffer!(v, 20000)                  # 512 -> 32768; 32768 + 16 >= 32768
    @test length(v.data) == _mapped(32768) && v.mmapped
    Sys.PAGESIZE == 4096 && @test length(v.data) == 36848
    w = LK.newBuffer(100)
    @test LK.growBuffer!(w, 40000)                  # 512 -> 65536
    @test length(w.data) == _mapped(65536) && w.mmapped
    Sys.PAGESIZE == 4096 && @test length(w.data) == 69616
    # a heap block grown past the threshold becomes mapped (tmp_nrealloc: not mmapped and below -> req; else pages)
    @test LK.growBuffer!(u, 20000)                  # 16384 block, 0 + 20000 > 16384 -> 32768
    @test length(u.data) == _mapped(32768) && u.mmapped
    # a mapped block grown again stays mapped and is rounded to pages
    wlen = length(w.data)
    top = wlen - 1000
    w.top = top
    @test LK.growBuffer!(w, 2000)                   # top + 2000 > the block: twice its size, in pages
    @test length(w.data) == _mapped(2 * wlen)
    @test w.mmapped && w.top == top
    # a heap block below the threshold grown below it is exactly the doubled size
    x = LK.newBuffer(100)
    LK.growBuffer!(x, 101)
    @test length(x.data) == 512
    x.top = 512
    @test LK.growBuffer!(x, 1)
    @test length(x.data) == 1024 && !x.mmapped
end

@testset "addMultipleBuffer (pl-buffer.h:81-92)" begin
    b = LK.newBuffer(8)
    LK.addMultipleBuffer!(b, UInt8[1, 2, 3])
    @test LK.isStaticBuffer(b) && b.top == 3 && b.data[1:3] == UInt8[1, 2, 3]
    LK.addMultipleBuffer!(b, UInt8.(10:19))        # 5 free, 10 wanted: the buffer grows, 3 + 10 bytes kept
    @test !LK.isStaticBuffer(b) && length(b.data) == 512 && b.top == 13
    @test b.data[1:13] == UInt8[1, 2, 3, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]
    LK.addMultipleBuffer!(b, UInt8[])               # nothing added
    @test b.top == 13
    c = LK.newBuffer(8)
    LK.addMultipleBuffer!(c, UInt8.(1:8))           # exactly the free space: no growth
    @test LK.isStaticBuffer(c) && c.top == 8
end

@testset "the string stack: allocation, chunks, reuse (pl-buffer.c:99-143)" begin
    st = LK.newStringStack()
    @test st.top == 0 && st.allocated == 0 && st.tripwire == 0
    @test LK.currentBuffer(st) === nothing
    @test all(isnothing, st.buffers) && length(st.buffers) == LK.MAX_LG_STACKED_STRINGS
    es = [LK.allocStringBuffer(st) for _ in 1:7]
    @test st.top == 7 && st.allocated == 7
    # entry i is in chunk MSB(i), chunk k holds 2^k entries
    @test [length(st.buffers[k]) for k in 1:3] == [1, 2, 4]
    @test all(isnothing, st.buffers[4:end])
    @test all(i -> es[i] === LK._string_stack_entry(st, i), 1:7)
    @test length(unique(objectid, es)) == 7
    @test LK.currentBuffer(st) === es[7]
    # a fresh entry: frame 0, an empty 512 byte static buffer
    @test all(
        e ->
            e.frame == 0 && LK.isStaticBuffer(e.buf) && length(e.buf.data) == 512 &&
            e.buf.top == 0,
        es
    )
    # entries allocated after a pop are the kept ones (top < allocated): the same object, not initBuffer'd again
    es[7].buf.top = 3
    LK.popStringBuffer(st)
    @test st.top == 6 && st.allocated == 7
    @test es[7].buf.top == 0                        # popStringBuffer emptied it
    es[7].buf.top = 5
    again = LK.allocStringBuffer(st)
    @test again === es[7] && st.top == 7 && st.allocated == 7
    @test again.buf.top == 5                        # the kept entry is handed out as it is
    # the next new entry opens chunk 3 (i == 8)
    e8 = LK.allocStringBuffer(st)
    @test st.top == 8 && st.allocated == 8 && length(st.buffers[4]) == 8
    @test e8 === LK._string_stack_entry(st, 8) && LK.isStaticBuffer(e8.buf)
end

@testset "popStringBuffer: the discard policy and the chunk release (pl-buffer.c:166-212)" begin
    # the size above which a popped entry's block is released: BUFFER_DISCARD_ABOVE >> i (i <= 16)
    st = LK.newStringStack()
    es = [LK.allocStringBuffer(st) for _ in 1:3]
    for i in 1:3
        LK.growBuffer!(es[i].buf, 513)              # a block of 1024 bytes each
        @test length(es[i].buf.data) == 1024
    end
    LK.popStringBuffer(st)                          # i = 3: 4096 >> 3 == 512 <= 1024: discarded
    @test LK.isStaticBuffer(es[3].buf) && es[3].buf.top == 0
    LK.popStringBuffer(st)                          # i = 2: 4096 >> 2 == 1024 <= 1024: discarded
    @test LK.isStaticBuffer(es[2].buf)
    es[1].buf.top = 9
    @test LK.popStringBuffer(st) == 0               # i = 1: 4096 >> 1 == 2048 > 1024: the block stays
    @test !LK.isStaticBuffer(es[1].buf) && length(es[1].buf.data) == 1024 &&
        es[1].buf.top == 0
    @test st.top == 0 && st.allocated == 3
    @test LK.currentBuffer(st) === nothing

    # from the 17th entry the limit is 0: any block goes
    st = LK.newStringStack()
    es = [LK.allocStringBuffer(st) for _ in 1:17]
    LK.growBuffer!(es[17].buf, 513)
    LK.popStringBuffer(st)
    @test LK.isStaticBuffer(es[17].buf)
    @test st.top == 16

    # a power of two above 4 frees its whole chunk and drops `allocated` to the entry below
    st = LK.newStringStack()
    es = [LK.allocStringBuffer(st) for _ in 1:12]
    for _ in 1:4                                    # 12 -> 8
        LK.popStringBuffer(st)
    end
    @test st.top == 8 && st.allocated == 12 && st.buffers[4] !== nothing
    LK.growBuffer!(es[10].buf, 513)                 # a cached entry above top holds a block
    LK.growBuffer!(es[8].buf, 513)                  # and so does the entry at top, the first of the chunk
    @test !LK.isStaticBuffer(es[10].buf) && !LK.isStaticBuffer(es[8].buf)
    @test LK.popStringBuffer(st) == 7
    @test st.top == 7 && st.allocated == 7
    @test st.buffers[4] === nothing && st.buffers[3] !== nothing
    @test LK.isNullBuffer(es[10].buf) && LK.isNullBuffer(es[8].buf)   # discarded by the loop from allocated down to top
    @test LK.currentBuffer(st) === es[7]
    # growing again makes the chunk again, with a new entry
    e8 = LK.allocStringBuffer(st)
    @test st.top == 8 && st.allocated == 8 && length(st.buffers[4]) == 8 && e8 !== es[8]

    # 4 is a power of two but not above 4: only the buffer is emptied, the chunk stays
    st = LK.newStringStack()
    es = [LK.allocStringBuffer(st) for _ in 1:7]
    for _ in 1:3                                    # 7 -> 4
        LK.popStringBuffer(st)
    end
    @test st.top == 4 && st.allocated == 7
    @test LK.popStringBuffer(st) == 3
    @test st.top == 3 && st.allocated == 7 && st.buffers[3] !== nothing
    # pop on an empty stack is an assertion failure
    @test_throws ErrorException LK.popStringBuffer(LK.newStringStack())
end

@testset "the string stack: tripwire (pl-buffer.c:122-142)" begin
    st = LK.newStringStack()
    st.tripwire = 3
    out = _stderr_of() do
        LK.allocStringBuffer(st)
        LK.allocStringBuffer(st)
    end
    @test out == ""                                 # tripwire 3, top 1 and 2
    out = _stderr_of() do
        LK.allocStringBuffer(st)
    end
    @test out == "String stack reached tripwire at 3.  C-Stack:\n"
    # a kept entry reached again fires it too
    LK.popStringBuffer(st)
    out = _stderr_of() do
        LK.allocStringBuffer(st)
    end
    @test out == "String stack reached tripwire at 3.  C-Stack:\n"
    # tripwire 0 (the default) never fires
    st0 = LK.newStringStack()
    @test _stderr_of(() -> LK.allocStringBuffer(st0)) == ""
end

@testset "the string stack: the 2^20 - 1 limit (pl-buffer.c:101-120)" begin
    st = LK.newStringStack()
    st.allocated = (1 << 20) - 2
    st.top = st.allocated
    e = LK.allocNewStringBuffer(st)                 # entry 2^20 - 1 is the last of chunk 19
    @test st.allocated == (1 << 20) - 1 && st.top == st.allocated
    @test length(st.buffers[20]) == 1 << 19 && LK.isStaticBuffer(e.buf)
    @test fatal_text(() -> LK.allocNewStringBuffer(st)) == "Too many stacked strings"
end

@testset "findBuffer, buffer_string, unfindBuffer (pl-buffer.c:215-275)" begin
    ld, fb = _buf_ld()
    @test LK.isNullBuffer(fb.discardable) && length(fb.discardable.static_buffer) == 8
    # BUF_DISCARDABLE: the one buffer, initBuffer'd the first time, then emptied
    b = LK.findBuffer(ld, LK.BUF_DISCARDABLE)
    @test b === fb.discardable && LK.isStaticBuffer(b) && length(b.data) == 8 && b.top == 0
    @test fb.string_buffers.top == 0
    b.top = 5
    @test LK.findBuffer(ld, LK.BUF_DISCARDABLE) === b
    @test b.top == 0 && LK.isStaticBuffer(b)
    # a block of 4096 or more is released when emptied, a smaller one is kept
    LK.growBuffer!(b, 5000)                         # 512 -> 8192
    @test length(b.data) == 8192
    LK.findBuffer(ld, LK.BUF_DISCARDABLE)
    @test LK.isStaticBuffer(b) && length(b.data) == 8
    LK.growBuffer!(b, 600)                          # 512 -> 1024
    b.top = 3
    LK.findBuffer(ld, LK.BUF_DISCARDABLE)
    @test !LK.isStaticBuffer(b) && length(b.data) == 1024 && b.top == 0
    # BUF_STACK: a new entry of the string stack, stamped with the frame
    s1 = LK.findBuffer(ld, LK.BUF_STACK)
    @test fb.string_buffers.top == 1 && LK.currentBuffer(fb.string_buffers).buf === s1
    @test LK.currentBuffer(fb.string_buffers).frame == 0    # no environment frame
    s2 = LK.findBuffer(ld, LK.BUF_STACK | 0x1)   # other flag bits do not matter
    @test fb.string_buffers.top == 2 && s2 !== s1 && s2 !== fb.discardable
    @test LK.currentBuffer(fb.string_buffers).frame == 0
    # unfindBuffer: the top buffer is popped, another is refused with a message, a discardable is not handled
    out = _stderr_of() do
        @test LK.unfindBuffer(fb, s1, LK.BUF_STACK)         # not the top one
    end
    @test out == "OOPS: unfindBuffer(): not top buffer\n"
    @test fb.string_buffers.top == 2
    out = _stderr_of() do
        @test LK.unfindBuffer(fb, s2, LK.BUF_STACK)
    end
    @test out == "" && fb.string_buffers.top == 1
    @test !LK.unfindBuffer(fb, fb.discardable, LK.BUF_DISCARDABLE)
    @test fb.string_buffers.top == 1
    out = _stderr_of() do
        @test LK.unfindBuffer(fb, s1, LK.BUF_STACK)
        @test LK.unfindBuffer(fb, s1, LK.BUF_STACK)         # the stack is empty now
    end
    @test out == "OOPS: unfindBuffer(): not top buffer\n" && fb.string_buffers.top == 0
    # buffer_string: the bytes and a NUL, in the stack's buffer or the discardable one
    ld, fb = _buf_ld()
    bs = LK.buffer_string(ld, Vector{UInt8}("hello"), LK.BUF_STACK)
    @test bs.top == 6 && bs.data[1:bs.top] == UInt8[0x68, 0x65, 0x6c, 0x6c, 0x6f, 0x00]
    @test LK.currentBuffer(fb.string_buffers).buf === bs &&
        LK.currentBuffer(fb.string_buffers).frame == 0
    bd = LK.buffer_string(ld, Vector{UInt8}("abc"), LK.BUF_DISCARDABLE)
    @test bd === fb.discardable && bd.top == 4 &&
        bd.data[1:4] == UInt8[0x61, 0x62, 0x63, 0x00]
    @test fb.string_buffers.top == 1
    long = fill(0x78, 600)
    bl = LK.buffer_string(ld, long, LK.BUF_STACK)        # more than the 512 byte entry holds
    @test bl.top == 601 && bl.data[1:600] == long && bl.data[601] == 0x00 &&
        length(bl.data) == 1024
    bz = LK.buffer_string(ld, UInt8[], LK.BUF_DISCARDABLE)
    @test bz.top == 1 && bz.data[1] == 0x00
end

@testset "mark / release (pl-buffer.c:278-309)" begin
    ld, fb = _buf_ld()
    @test LK.PL_mark_string_buffers(fb) == 0
    LK.findBuffer(ld, LK.BUF_STACK)
    LK.findBuffer(ld, LK.BUF_STACK)
    mark = LK.PL_mark_string_buffers(fb)
    @test mark == 2
    for _ in 1:5
        LK.findBuffer(ld, LK.BUF_STACK)
    end
    @test fb.string_buffers.top == 7
    LK.PL_release_string_buffers_from_mark(fb, mark)
    @test fb.string_buffers.top == 2 && fb.string_buffers.allocated == 7
    LK.PL_release_string_buffers_from_mark(fb, 5)   # a mark above top: nothing to do
    @test fb.string_buffers.top == 2
    LK.PL_release_string_buffers_from_mark(fb, 0)
    @test fb.string_buffers.top == 0
    # release_string_buffers_from_frame: every entry taken at or above the frame, from the top, until one below it
    ld, fb = _buf_ld()
    for fr in (10, 20, 30)
        _stack_at!(ld, fr)
    end
    LK.release_string_buffers_from_frame(fb, 31)    # nothing at or above 31
    @test fb.string_buffers.top == 3
    LK.release_string_buffers_from_frame(fb, 30)    # frame >= offset: 30 goes (equal counts)
    @test fb.string_buffers.top == 2
    LK.release_string_buffers_from_frame(fb, 15)    # 20 goes, 10 stays
    @test fb.string_buffers.top == 1
    LK.release_string_buffers_from_frame(fb, 0)
    @test fb.string_buffers.top == 0
    LK.release_string_buffers_from_frame(fb, 0)     # an empty stack: nothing
    @test fb.string_buffers.top == 0
    # an entry taken at frame 0 (no environment frame) goes only for an offset of 0
    LK.findBuffer(ld, LK.BUF_STACK)
    LK.release_string_buffers_from_frame(fb, 1)
    @test fb.string_buffers.top == 1
end

@testset "discardStringStack (pl-buffer.c:79-98)" begin
    st = LK.newStringStack()
    es = [LK.allocStringBuffer(st) for _ in 1:5]
    LK.growBuffer!(es[4].buf, 513)
    LK.growBuffer!(es[1].buf, 513)
    LK.discardStringStack(st)
    @test LK.isNullBuffer(es[4].buf) && LK.isNullBuffer(es[1].buf)  # heap blocks released
    @test all(i -> LK.isStaticBuffer(es[i].buf), (2, 3, 5))         # a static array is not freed
    @test all(isnothing, st.buffers)                                # every chunk freed
    @test st.top == 5 && st.allocated == 5                          # upstream leaves the counts
end
