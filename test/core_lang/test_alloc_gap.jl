# ORIGINAL: ALLOCGAP1's rows — pl-alloc.c `PL_malloc`, `PL_malloc_atomic`, `PL_malloc_uncollectable`, `PL_malloc_atomic_uncollectable`,
# `PL_malloc_unmanaged`, `PL_malloc_atomic_unmanaged`, `PL_realloc`, `PL_free` and `globalIndirectFromCode` of swipl-devel 18168e629eab.
# At the pin the six allocators are `malloc` with `outOfCore()` on NULL (pl-alloc.h:42-49: no Boehm collector), `PL_realloc` is `realloc`
# and `PL_free` is `free`; the kernel's `outOfCore` ends the process (`fatal_text`, test/fatal_seam.jl). The expected behaviour
# of the C functions is libc's (malloc/realloc/free contract), so the rows are WHITE-BOX on the block the functions answer.
# test/core_lang/test_alloc_gap.jl — on every term type:
#   * each of the six allocators: a non-NULL block, writable and readable over its whole `size`, freed with `PL_free`;
#   * an impossible size (`typemax(Int)`) ends the process for each of the six and for `PL_realloc` (the `outOfCore` path), and the
#     heap stays usable (a later `PL_malloc` answers a block; a block a failed `PL_realloc` was given is still intact);
#   * `PL_realloc`: grow and shrink keep the prefix, `C_NULL` as the block is a plain allocation;
#   * `PL_free(C_NULL)` is a no-op;
#   * `globalIndirectFromCode`: a float, a string and a small-integer literal read back through the term interface, the position after the
#     operand is answered, a float or string adds a box (`gTop` grows) and a small integer does not, the operand index selects the literal.
# NOT TESTED HERE: that `PL_free` releases the memory (libc's own contract, not observable from Julia without a hook): `tools/mutants/ALLOCGAP1.py`
# declares the dropped-free mutant equivalent.
# Mutation-tested by tools/mutants/ALLOCGAP1.py.
# # UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
include(joinpath(@__DIR__, "rules_common.jl"))

const _AG_ALLOCATORS = (
    :PL_malloc => LK.PL_malloc,
    :PL_malloc_atomic => LK.PL_malloc_atomic,
    :PL_malloc_uncollectable => LK.PL_malloc_uncollectable,
    :PL_malloc_atomic_uncollectable => LK.PL_malloc_atomic_uncollectable,
    :PL_malloc_unmanaged => LK.PL_malloc_unmanaged,
    :PL_malloc_atomic_unmanaged => LK.PL_malloc_atomic_unmanaged
)

"Write the byte pattern `i % 251` over the first `n` bytes of the block `p`."
function _ag_fill!(p::Ptr{Cvoid}, n::Int)
    q = Ptr{UInt8}(p)
    for i in 1:n
        unsafe_store!(q, UInt8((i - 1) % 251), i)
    end
    return nothing
end

"Whether the first `n` bytes of the block `p` hold the pattern `_ag_fill!` wrote."
function _ag_intact(p::Ptr{Cvoid}, n::Int)::Bool
    q = Ptr{UInt8}(p)
    for i in 1:n
        unsafe_load(q, i) == UInt8((i - 1) % 251) || return false
    end
    return true
end

@testset "$(name): a usable writable block of its whole size, freed with PL_free" for (
        name, f
    ) in _AG_ALLOCATORS

    for size in (1, 8, 64, 4096)
        p = f(size)
        @test p isa Ptr{Cvoid}
        @test p != C_NULL
        _ag_fill!(p, size)                                  # the whole block is writable ...
        @test _ag_intact(p, size)                           # ... and reads back
        @test LK.PL_free(p) === nothing
    end
    p1 = f(32)
    p2 = f(32)
    @test p1 != p2                                          # two live blocks are two blocks
    _ag_fill!(p1, 32)
    _ag_fill!(p2, 32)
    @test _ag_intact(p1, 32) && _ag_intact(p2, 32)
    LK.PL_free(p1)
    LK.PL_free(p2)
end

@testset "$(name): an impossible size ends the process (outOfCore) and the heap stays usable" for (
        name, f
    ) in _AG_ALLOCATORS

    @test startswith(fatal_text(() -> f(typemax(Int))), "Could not allocate memory: ")
    p = LK.PL_malloc(64)                                    # the failure left the heap as it was
    @test p != C_NULL
    _ag_fill!(p, 64)
    @test _ag_intact(p, 64)
    LK.PL_free(p)
end

@testset "PL_realloc: grow and shrink keep the prefix, C_NULL is a plain allocation" begin
    p = LK.PL_malloc(16)
    _ag_fill!(p, 16)
    g = LK.PL_realloc(p, 4096)                              # grow: the prefix survives in the answered block
    @test g isa Ptr{Cvoid} && g != C_NULL
    @test _ag_intact(g, 16)
    _ag_fill!(g, 4096)                                      # the whole new size is writable
    @test _ag_intact(g, 4096)
    s = LK.PL_realloc(g, 8)                                 # shrink: the first bytes survive
    @test s != C_NULL
    @test _ag_intact(s, 8)
    LK.PL_free(s)

    n = LK.PL_realloc(Ptr{Cvoid}(C_NULL), 128)              # realloc(NULL, n) is malloc(n)
    @test n isa Ptr{Cvoid} && n != C_NULL
    _ag_fill!(n, 128)
    @test _ag_intact(n, 128)
    LK.PL_free(n)

    q = LK.PL_malloc(32)                                    # a failed grow throws, and leaves the block it was given intact
    _ag_fill!(q, 32)
    @test startswith(
        fatal_text(() -> LK.PL_realloc(q, typemax(Int))), "Could not allocate memory: "
    )
    @test _ag_intact(q, 32)
    LK.PL_free(q)
    @test startswith(
        fatal_text(() -> LK.PL_realloc(Ptr{Cvoid}(C_NULL), typemax(Int))),
        "Could not allocate memory: "
    )
end

@testset "PL_free(C_NULL) is a no-op" begin
    @test LK.PL_free(Ptr{Cvoid}(C_NULL)) === nothing
    p = LK.PL_malloc(8)                                     # the heap is unharmed by it
    @test p != C_NULL
    LK.PL_free(p)
end

# the operand of the literal instructions: ONE code word, an index into the clause's literal vector `PCl`
@testset "globalIndirectFromCode: float, string and small-integer literals" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    PCl = _R[_rg(2.5), _rg("indirect"), _rg(42)]
    PCc = LK.code[1, 2, 3]
    for (pc, lit) in ((1, PCl[1]), (2, PCl[2]), (3, PCl[3]))
        g0 = ld.gTop
        w, pc2 = LK.globalIndirectFromCode(ld, PCc, PCl, pc)
        @test pc2 == pc + 1                                 # *PC = retval.code: the position after the operand
        g1 = ld.gTop                                        # read before the term reference, whose variable is a global cell here
        r = LK.PL_new_term_ref(ld)
        ld.slots[r + 1] = w
        @test gnd_equal(lk_answer(ld, r), lit)              # the word reads back as the literal
        if pc == 3
            @test LK.isTaggedIntW(w)                        # a small integer: its tagged word ...
            @test g1 == g0                                  # ... and no box
        else
            @test !LK.isTaggedIntW(w)
            @test g1 > g0                                   # an indirect: a box on the global stack
        end
    end
end

@testset "globalIndirectFromCode: the operand index selects the literal" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    PCl = _R[_rg(1.5), _rg(2.5), _rg(3.5), _rg("a"), _rg("b")]
    PCc = LK.code[4, 2, 5, 1, 3]                            # the operands, not the literals' own order
    for pc in 1:5
        w, pc2 = LK.globalIndirectFromCode(ld, PCc, PCl, pc)
        @test pc2 == pc + 1
        r = LK.PL_new_term_ref(ld)
        ld.slots[r + 1] = w
        @test gnd_equal(lk_answer(ld, r), PCl[Int(PCc[pc])])
    end
    # the operand is read at PC, not at the start: a code vector with a lead-in word
    PCd = LK.code[0, 3]
    w, pc2 = LK.globalIndirectFromCode(ld, PCd, PCl, 2)
    r = LK.PL_new_term_ref(ld)
    ld.slots[r + 1] = w
    @test pc2 == 3
    @test gnd_equal(lk_answer(ld, r), PCl[3])
end
