# ORIGINAL: S13LEAFM — white-box test of pl-bf.c (src/pl-bf.jl), LibBF's allocation hooks: the three units of the joined
# tree's test_tail3.jl that need nothing else. No Prolog goal reaches the hooks, so the expected values are the C at the
# pin 18168e629eab (each unit names its lines). At the join test_tail3.jl replaces this file. NOT RUN when written.
# Term-free: pointers, sizes and text only. Mutants: tools/mutants/S13LEAFM.py.
using Test, LogicKernel
const LK = LogicKernel

_s13b_realloc(calls) =
    (ptr, old, new) -> (push!(calls, (ptr, old, new)); Ptr{Cvoid}(UInt(0x1234)))
_s13b_free(frees) = (ptr, size) -> (push!(frees, (ptr, size)); nothing)

@testset "my_bf_realloc / my_bf_free (pl-bf.c:55-68): through alloc_wrapper's functions, else realloc/free" begin
    w0 = LK.MpAllocWrapper()
    @test w0.realloc_func === LK.default_realloc && w0.free_func === LK.default_free    # `alloc_wrapper = { default_realloc, default_free }`
    # a set function: called with (ptr, 0, size): the OLD size is 0, `opaque` is not used
    calls = Tuple{Ptr{Cvoid}, Int, Int}[]
    frees = Tuple{Ptr{Cvoid}, Int}[]
    w = LK.MpAllocWrapper(_s13b_realloc(calls), _s13b_free(frees))
    # S13LEAFM-realloc-test-flipped / -free-test-flipped: a mutant takes the `realloc(ptr, size)` / `free(ptr)` branch although a
    # function is set. The pointers are real blocks, so it does so and the process goes on, and the answer is not the set
    # function's (and `calls` / `frees` stay empty). They are not freed here: under a mutant they already are.
    a = Libc.malloc(8)
    r = LK.my_bf_realloc(w, Ptr{Cvoid}(UInt(0x77)), a, 24)
    @test r == Ptr{Cvoid}(UInt(0x1234))
    @test calls == [(a, 0, 24)]
    b = Libc.malloc(8)
    @test LK.my_bf_free(w, Ptr{Cvoid}(UInt(0x77)), b, 48) === nothing
    @test frees == [(b, 48)]
    @test length(calls) == 1                                                             # free did not call the realloc function
    # no function set: `realloc(ptr, size)` and `free(ptr)` on real memory
    w.realloc_func = nothing
    w.free_func = nothing
    p = LK.my_bf_realloc(w, C_NULL, Ptr{Cvoid}(C_NULL), 16)                              # realloc(NULL, 16) allocates
    @test p != C_NULL
    # S13LEAFM-realloc-fallback-null: the mutant answers NULL; the assertions above and below fail, the accesses are skipped
    for k in (p == C_NULL ? (1:0) : 0:3)
        unsafe_store!(Ptr{UInt8}(p), UInt8(0x2a + k), k + 1)
    end
    p2 = LK.my_bf_realloc(w, C_NULL, p, 4096)                                            # grows; the contents are kept
    @test p2 != C_NULL
    @test p2 != C_NULL &&
        [unsafe_load(Ptr{UInt8}(p2), k + 1) for k in 0:3] == UInt8[0x2a, 0x2b, 0x2c, 0x2d]
    @test LK.my_bf_free(w, C_NULL, p2, 4096) === nothing                                 # free(ptr)
    @test length(frees) == 1                                                             # the unset function was not called
    # the default functions, reached through the wrapper as constructed
    w2 = LK.MpAllocWrapper()
    q = LK.my_bf_realloc(w2, C_NULL, Ptr{Cvoid}(C_NULL), 8)
    @test q != C_NULL
    q == C_NULL || unsafe_store!(Ptr{UInt8}(q), 0x07)
    @test q != C_NULL && unsafe_load(Ptr{UInt8}(q)) == 0x07
    @test LK.my_bf_free(w2, C_NULL, q, 8) === nothing
end

@testset "initBF (pl-bf.c:70-73): the context's hooks go through the wrapper; bf_context_init sets the three fields" begin
    w = LK.MpAllocWrapper()
    ctx = w.bf_context
    @test ctx.realloc_func === nothing && ctx.free_func === nothing &&
        ctx.realloc_opaque == C_NULL   # `memset(s, 0, ...)` state
    ctx.realloc_opaque = Ptr{Cvoid}(UInt(0x5))                                           # a stale opaque: bf_context_init resets it to NULL
    @test LK.initBF(w) === nothing
    @test ctx.realloc_func isa LK.BfReallocHook && ctx.free_func isa LK.BfFreeHook
    @test ctx.realloc_opaque == C_NULL
    # the hook is `my_bf_realloc(opaque, ptr, size)`: the wrapper's function is read when it is called
    calls = Tuple{Ptr{Cvoid}, Int, Int}[]
    frees = Tuple{Ptr{Cvoid}, Int}[]
    wc = LK.MpAllocWrapper(
        _s13b_realloc(Tuple{Ptr{Cvoid}, Int, Int}[]), _s13b_free(Tuple{Ptr{Cvoid}, Int}[])
    )
    @test LK.initBF(wc) === nothing
    cc = wc.bf_context
    wc.realloc_func = _s13b_realloc(calls)                                                 # set AFTER initBF
    wc.free_func = _s13b_free(frees)
    a = Libc.malloc(8)                     # real blocks, as above
    @test cc.realloc_func(cc.realloc_opaque, a, 32) == Ptr{Cvoid}(UInt(0x1234))
    @test calls == [(a, 0, 32)]
    b = Libc.malloc(8)
    @test cc.free_func(cc.realloc_opaque, b, 64) === nothing
    @test frees == [(b, 64)]
    # unset in the wrapper afterwards: the same hooks fall back to realloc/free
    wc.realloc_func = nothing
    wc.free_func = nothing
    p = cc.realloc_func(cc.realloc_opaque, Ptr{Cvoid}(C_NULL), 32)
    @test p != C_NULL
    cc.free_func(cc.realloc_opaque, p, 32)
    @test length(calls) == 1 && length(frees) == 1
    # two wrappers do not share state (upstream's single global is the caller-owned record here)
    wb = LK.MpAllocWrapper()
    LK.initBF(wb)
    @test wb.bf_context !== ctx
    @test wb.bf_context.realloc_func !== ctx.realloc_func
end

@testset "bf_not_implemented (pl-bf.c:75-79): `LibBF: Not implemented: %s\\n`" begin
    io = IOBuffer()
    @test LK.bf_not_implemented(io, "mpz_import for SIZE != 1") === nothing              # the text of bf_gmp.c:816
    @test String(take!(io)) == "LibBF: Not implemented: mpz_import for SIZE != 1\n"
    LK.bf_not_implemented(io, "")
    @test String(take!(io)) == "LibBF: Not implemented: \n"
    # the one-argument method writes to the standard error stream
    out = mktemp() do path, f
        redirect_stderr(f) do
            LK.bf_not_implemented("gmp_snprintf")
        end
        flush(f)
        read(path, String)
    end
    @test out == "LibBF: Not implemented: gmp_snprintf\n"
end
