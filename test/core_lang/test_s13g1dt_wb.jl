# ORIGINAL: white-box rows on the stack sizes of pl-gc.c (nextStackSizeAbove, nextStackSize, include_spare_stack, grow_stacks,
# f_ensureStackSpace) and pl-incl.h (sizeStackP, usedStackP): the sizes are set by hand and the answer is compared with the number
# the C's formula gives at af9e2e7e (SWI-Prolog 11.1.0), computed by hand. Units: the C's are bytes, the kernel's positions.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gc.jl, src/pl-alloc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

# one prepared engine state for every row; `_s13g1dt!` sets every field the sizes are read from
const _s13g1dt_ld = _rdb(Tuple{_R, Union{Nothing, _R}}[]).ld

"Set the three stacks: sizes `lsz`, `gsz`, `tsz` as `sizeStackP` reads them, `lused`/`gused` as `usedStackP` reads them, an empty trail."
function _s13g1dt!(;
    lsz=4096, gsz=4096, tsz=4096, lused=100, gused=100, minfree=0, defspare=0,
    limit=1 << 24
)
    ld = _s13g1dt_ld
    ld.lTop = lused
    ld.lMax = lsz
    ld.local_spare = 0
    ld.local_def_spare = defspare
    ld.gTop = gused - 1                             # the MARK_MASK word below gBase is one used position
    ld.gblob = 0
    ld.global_size = gsz - LK.STACK_NALLOC_SLACK
    ld.global_spare = 0
    ld.global_def_spare = defspare
    empty!(ld.trail)
    ld.trail_size = tsz - LK.STACK_NALLOC_SLACK
    ld.trail_spare = 0
    ld.trail_def_spare = defspare
    ld.gc.local_policy.min_free = minfree
    ld.gc.global_policy.min_free = minfree
    ld.gc.trail_policy.min_free = minfree
    ld.stacks_limit = limit
    ld.exception_processing = false
    ld.in_print_message = 0
    ld.gc_force = false
    ld.gc.active = 0
    ld.shift_status.blocked = 0
    return ld
end

@testset "S13G1DT sizeStackP, usedStackP (pl-incl.h:2751-2752)" begin
    ld = _s13g1dt!()
    ld.global_size = 1000
    ld.trail_size = 1000
    ld.gTop = 100
    # max - base: the allocator gives 4096 - 16 bytes more than asked (pl-alloc.c tmp_nrealloc), 510 positions
    @test LK._sizeStackP(ld, :global) == 1510
    @test LK._sizeStackP(ld, :trail) == 1510
    # top - base: gTop plus the MARK_MASK word below gBase (pl-setup.c `*gBase++ = MARK_MASK`)
    @test LK._usedStackP(ld, :global) == 101
end

@testset "S13G1DT nextStackSizeAbove (pl-gc.c:5887-5889)" begin
    # size = 2 << MSB(n), at least SMALLSTACK = 32 Kbytes = 4096 positions
    @test LK.nextStackSizeAbove(100) == 4096
    @test LK.nextStackSizeAbove(5000) == 8192
end

@testset "S13G1DT nextStackSize (pl-gc.c:5895-5912)" begin
    # GROW_TRIM: above(used 4000 + min_free 256 + def_spare 200 = 4456) = 8192, below the size 100510
    ld = _s13g1dt!(; gsz=100510, gused=4000, minfree=256, defspare=200)
    @test LK.nextStackSize(ld, :global, LK.GROW_TRIM) == 8192
    # the same use in a stack of 5000: `if ( size > sizeStackP(s) ) size = sizeStackP(s);`
    ld = _s13g1dt!(; gsz=5000, gused=4000, minfree=256, defspare=200)
    @test LK.nextStackSize(ld, :global, LK.GROW_TRIM) == 5000
    # top above max: needed = 6000 + 100 + 256 + 200 + (9000 - 6000) = 9556, above it 16384
    ld = _s13g1dt!(; gsz=6000, gused=9000, minfree=256, defspare=200)
    @test LK.nextStackSize(ld, :global, 100) == 16384
end

@testset "S13G1DT include_spare_stack takes the spare in (pl-gc.c:6221-6224)" begin
    ld = _s13g1dt!(; defspare=200)
    ld.global_spare = 100
    # `*request += s->def_spare - s->spare` = 10 + 100, then `s->max += s->spare; s->spare = 0`
    @test LK.include_spare_stack(ld, :global, 10) == 110
    @test ld.global_spare == 0
end

@testset "S13G1DT grow_stacks over the limit (pl-gc.c:6001-6051)" begin
    # Bytes: limit = 80000, minav = limit/4 = 20000. ulocal = 8*1000 = 8000, uglobal = 8*6000 + 8 = 48008,
    # utrail = 0 + uglobal/6 = 8001: need = 64009, space = 15991 <= minav: STACK_OVERFLOW
    ld = _s13g1dt!(; gsz=8192, lused=1000, gused=6000, limit=10000)
    @test LK.grow_stacks!(ld, 0, 1, 0) == LK.STACK_OVERFLOW
    @test (ld.global_size, ld.trail_size, ld.lMax) == (8192 - 510, 4096 - 510, 4096)
    # ulocal = 800, uglobal = 8*1000 + 8 = 8008, utrail = 8008/6 = 1334: need = 10142, space = 69858 > minav
    # f = 80000/10142: gsize = 63167, tsize = 10522, lsize = 6310 bytes, each ROUNDed up to 4096
    ld = _s13g1dt!(; gused=1000, limit=10000)
    @test LK.grow_stacks!(ld, 0, 1, 0) == LK.BOOLEX_TRUE
    @test ld.global_size == 65536 ÷ 8
    @test ld.trail_size == 12288 ÷ 8
    @test ld.lMax == 8192 ÷ 8
end

@testset "S13G1DT f_ensureStackSpace (pl-gc.c:5314-5362)" begin
    # the global stack of 4096 ends at gMax = 4094 (pl-setup.c: gBase++, gMax--)
    # an exception is processed: the spare is released and the room is there, no growth (pl-gc.c:5319-5325)
    ld = _s13g1dt!(; gused=3801, defspare=200)
    ld.global_spare = 200                           # room 4094 - 200 - 3800 = 94
    ld.exception_processing = true
    @test LK.f_ensureStackSpace(ld, 100, 0) == LK.BOOLEX_TRUE
    @test ld.global_spare == 0
    @test ld.global_size == 4096 - 510
    # no room (4 cells): growStacks(0, gmin, 0), nextStackSize = above(4096 + 100) = 8192
    ld = _s13g1dt!(; gused=4091)
    @test LK.f_ensureStackSpace(ld, 100, 0) == LK.BOOLEX_TRUE
    @test ld.global_size == 8192
    # a blocked shifter grows nothing: the overflow of the stack without room (pl-gc.c:5358-5361)
    ld = _s13g1dt!(; gused=4091)
    ld.shift_status.blocked = 1
    @test LK.f_ensureStackSpace(ld, 100, 0) == LK.GLOBAL_OVERFLOW
    ld = _s13g1dt!()
    ld.shift_status.blocked = 1
    @test LK.f_ensureStackSpace(ld, 0, 5000) == LK.TRAIL_OVERFLOW
end
