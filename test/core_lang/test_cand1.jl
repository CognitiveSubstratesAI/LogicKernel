# ORIGINAL: CAND1's rows — pl-alloc.c `stack_malloc`, `stack_realloc`, `stack_free` (swipl-devel 18168e629eab, pl-alloc.c:1549-1586), written
# in src/pl-alloc.jl over the `tmp_*` blocks of ALLOCGAP2. The functions add to and subtract from `GD->statistics.stack_space` (`ATOMIC_ADD`,
# `ATOMIC_SUB`); the kernel's counter is the caller's `Threads.Atomic{Int}` (first argument). Nothing in swipl's Prolog can call them (the
# only Prolog-visible effect of the counter, `statistics(stack, X)`, has the differential rows ag1-ag4 of test_allocgap2.jl), so the expected
# values are the C text's own, hand-written: each testset names the lines it follows.
# test/core_lang/test_cand1.jl — on every term type (the rows name no term):
#   * stack_malloc (:1549-1557): the counter grows by `tmp_malloc_size(ptr)` (the usable size: the request for a malloc block, the
#     page-rounded size less the 16-byte header for a mapped one), by nothing when there is no memory, and twice by two blocks;
#   * stack_realloc (:1559-1578): `mem == NULL` is `tmp_malloc`; a malloc block that grows or shrinks moves the counter by the difference
#     of the two usable sizes (the `osize > size` arm subtracts, the other adds); a mapped block that shrinks in place, a malloc block that
#     becomes a mapped one; a request for the size it has leaves the counter; a failure answers NULL, leaves the counter and the old block;
#   * stack_free (:1580-1586): the usable size comes off the counter, for a malloc block and a mapped one; `NULL` takes off 0;
#   * eight tasks taking blocks at once: the counter is the sum (ATOMIC_ADD), and every free brings it back to 0.
# Mutation-tested by tools/mutants/CAND1.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _C1_PG = Int(ccall(:jl_getpagesize, Clong, ()))
"`x` rounded up to whole pages."
_c1_up(x::Int) = cld(x, _C1_PG) * _C1_PG
"The usable size of a mapped block of `req` bytes: `req` plus the 16-byte header, in whole pages, less the header (pl-alloc.c tmp_malloc)."
_c1_mapped_size(req::Int) = _c1_up(req + 16) - 16
const _C1_HUGE = typemax(Int) ÷ 2

"Write the byte pattern `i % 251` over the first `n` bytes of the block `p`."
function _c1_fill!(p::Ptr{Cvoid}, n::Int)
    q = Ptr{UInt8}(p)
    for i in 1:n
        unsafe_store!(q, UInt8((i - 1) % 251), i)
    end
    return nothing
end
"Do the first `n` bytes of the block `p` hold the pattern `_c1_fill!` writes?"
function _c1_holds(p::Ptr{Cvoid}, n::Int)::Bool
    q = Ptr{UInt8}(p)
    for i in 1:n
        unsafe_load(q, i) == UInt8((i - 1) % 251) || return false
    end
    return true
end
"The `mmapped` byte of the header of the `tmp_malloc` block `p` (offset 8 before the data)."
_c1_mapped(p::Ptr{Cvoid}) = unsafe_load(Ptr{UInt8}(p - 16 + 8))

@testset "CAND1: stack_malloc adds the usable size of the block (pl-alloc.c:1549-1557)" begin
    c = Threads.Atomic{Int}(0)
    p = LK.stack_malloc(c, 100)                       # a malloc block: usable size = the request
    @test p != C_NULL && _c1_mapped(p) == 0x00
    @test LK.tmp_malloc_size(p) == 100
    @test c[] == 100                                  # ATOMIC_ADD(&GD->statistics.stack_space, tmp_malloc_size(ptr))
    _c1_fill!(p, 100)
    @test _c1_holds(p, 100)

    q = LK.stack_malloc(c, 40000)                     # a mapped block: the counter takes the page-rounded usable size, not the request
    @test q != C_NULL && _c1_mapped(q) == 0x01
    @test LK.tmp_malloc_size(q) == _c1_mapped_size(40000)
    @test LK.tmp_malloc_size(q) != 40000              # the two readings differ here
    @test c[] == 100 + _c1_mapped_size(40000)

    r = LK.stack_malloc(c, 32751)                     # 32751 + 16 = 32767: the last malloc size
    @test r != C_NULL && _c1_mapped(r) == 0x00 &&
        c[] == 100 + _c1_mapped_size(40000) + 32751
    s = LK.stack_malloc(c, 32752)                     # 32752 + 16 = 32768: the first mapped size
    @test s != C_NULL && _c1_mapped(s) == 0x01
    @test c[] == 100 + _c1_mapped_size(40000) + 32751 + _c1_mapped_size(32752)

    before = c[]
    @test LK.stack_malloc(c, _C1_HUGE) == C_NULL      # no memory: `if ( ptr )` is not taken, the counter stays
    @test c[] == before

    z = LK.stack_malloc(c, 0)                         # a block of no bytes: a block (header only), 0 added
    @test z != C_NULL && LK.tmp_malloc_size(z) == 0
    @test c[] == before

    other = Threads.Atomic{Int}(7)                    # the counter is the argument: another one is not touched
    t = LK.stack_malloc(other, 64)
    @test other[] == 71 && c[] == before
    for blk in (p, q, r, s, z, t)
        LK.tmp_free(blk)
    end
end

@testset "CAND1: stack_realloc moves the counter by the difference of the usable sizes (pl-alloc.c:1559-1578)" begin
    c = Threads.Atomic{Int}(0)
    p = LK.stack_realloc(c, C_NULL, 50)               # `else ptr = tmp_malloc(size)`: osize is tmp_malloc_size(NULL) = 0
    @test p != C_NULL && _c1_mapped(p) == 0x00 && LK.tmp_malloc_size(p) == 50
    @test c[] == 50
    _c1_fill!(p, 50)

    q = LK.stack_realloc(c, p, 80)                    # malloc -> malloc, grows: osize 50 < size 80, `ATOMIC_ADD(size - osize)`
    @test q != C_NULL && LK.tmp_malloc_size(q) == 80
    @test _c1_holds(q, 50)                            # tmp_realloc keeps the prefix
    @test c[] == 80

    r = LK.stack_realloc(c, q, 20)                    # shrinks: osize 80 > size 20, `ATOMIC_SUB(osize - size)`
    @test r != C_NULL && LK.tmp_malloc_size(r) == 20 && _c1_holds(r, 20)
    @test c[] == 20

    r2 = LK.stack_realloc(c, r, 20)                   # the same size: the else arm adds 0
    @test r2 != C_NULL && LK.tmp_malloc_size(r2) == 20 && c[] == 20
    LK.stack_free(c, r2)
    @test c[] == 0

    p = LK.stack_malloc(c, 50)                        # malloc -> mapped: the usable size moves by more than the request
    _c1_fill!(p, 50)
    q = LK.stack_realloc(c, p, 50000)
    @test q != C_NULL && _c1_mapped(q) == 0x01 &&
        LK.tmp_malloc_size(q) == _c1_mapped_size(50000)
    @test _c1_holds(q, 50)
    @test c[] == _c1_mapped_size(50000)
    @test c[] != 50000                                # the new usable size, not the request

    r = LK.stack_realloc(c, q, 40000)                 # mapped, shrinks in place: the tail is unmapped
    @test r == q && _c1_mapped(r) == 0x01 && LK.tmp_malloc_size(r) == _c1_mapped_size(40000)
    @test c[] == _c1_mapped_size(40000)

    big = LK.stack_realloc(c, r, 100000)              # mapped, grows: `ra = tmp_malloc(req)` with `req` already page-rounded and holding the header
    @test big != C_NULL && _c1_mapped(big) == 0x01
    @test LK.tmp_malloc_size(big) == _c1_up(100000 + 16) + _C1_PG - 16   # tmp_malloc adds the header again: one page more
    @test c[] == _c1_up(100000 + 16) + _C1_PG - 16
    LK.stack_free(c, big)
    @test c[] == 0

    p = LK.stack_malloc(c, 40000)                     # a small request on a mapped block keeps it mapped, one page
    _c1_fill!(p, 100)
    q = LK.stack_realloc(c, p, 100)
    @test q == p && _c1_mapped(q) == 0x01 && LK.tmp_malloc_size(q) == _c1_mapped_size(100)
    @test c[] == _c1_mapped_size(100)
    @test _c1_holds(q, 100)
    LK.stack_free(c, q)
    @test c[] == 0

    p = LK.stack_malloc(c, 50)                        # failures: NULL, the counter and the old block as they were
    _c1_fill!(p, 50)
    @test LK.stack_realloc(c, p, _C1_HUGE) == C_NULL
    @test c[] == 50 && _c1_holds(p, 50) && LK.tmp_malloc_size(p) == 50
    LK.stack_free(c, p)
    p = LK.stack_malloc(c, 40000)
    n0 = c[]
    @test LK.stack_realloc(c, p, _C1_HUGE) == C_NULL
    @test c[] == n0 && LK.tmp_malloc_size(p) == _c1_mapped_size(40000)
    LK.stack_free(c, p)
    @test c[] == 0
    @test LK.stack_realloc(c, C_NULL, _C1_HUGE) == C_NULL   # no block and no memory: still nothing counted
    @test c[] == 0
end

@testset "CAND1: stack_free takes the usable size off the counter (pl-alloc.c:1580-1586)" begin
    c = Threads.Atomic{Int}(0)
    p = LK.stack_malloc(c, 100)
    q = LK.stack_malloc(c, 40000)
    @test c[] == 100 + _c1_mapped_size(40000)
    @test LK.stack_free(c, p) === nothing             # `ATOMIC_SUB(&GD->statistics.stack_space, size)`, then tmp_free
    @test c[] == _c1_mapped_size(40000)
    @test LK.stack_free(c, q) === nothing             # a mapped block: the page-rounded usable size comes off
    @test c[] == 0

    c2 = Threads.Atomic{Int}(5)
    @test LK.stack_free(c2, C_NULL) === nothing       # tmp_malloc_size(NULL) = 0, tmp_free(NULL) does nothing
    @test c2[] == 5

    r = LK.stack_malloc(c, 64)                        # the memory is usable until it is freed, and again after a new take
    _c1_fill!(r, 64)
    @test _c1_holds(r, 64)
    LK.stack_free(c, r)
    r = LK.stack_malloc(c, 64)
    @test r != C_NULL && c[] == 64
    LK.stack_free(c, r)
    @test c[] == 0
end

@testset "CAND1: tasks taking and giving back stack blocks at once (ATOMIC_ADD, ATOMIC_SUB)" begin
    c = Threads.Atomic{Int}(0)
    tasks = [Threads.@spawn(LK.stack_malloc(c, 64)) for _ in 1:8]
    ptrs = fetch.(tasks)
    @test all(!=(C_NULL), ptrs) && length(unique(ptrs)) == 8
    @test c[] == 8 * 64
    frees = [Threads.@spawn(LK.stack_free(c, p)) for p in ptrs]
    @test all(f -> fetch(f) === nothing, frees)
    @test c[] == 0
end
