# ORIGINAL: TAIL3's rows — eight names of swipl-devel 18168e629eab (the pin): pl-ext.c `dupStr`, `dupExtensions`, `rememberExtensions`,
# `cleanupExtensions` (229-296, the extensions chain: src/pl-ext.jl) and pl-bf.c `my_bf_realloc`, `my_bf_free`, `initBF`,
# `bf_not_implemented` (55-80, the LibBF allocation hooks: src/pl-bf.jl). The expected values are the C at the pin, hand-written: both
# groups are internal to the C system (no Prolog predicate reaches them), so each testset names the lines it follows.
# test/core_lang/test_tail3.jl — on every term type (the rows name no term type; the include is the chunk convention):
#   * dupStr: a copy of equal text at another address, the empty string, a multi-byte string, `nothing` for NULL;
#   * dupExtensions: every field copied (name: fresh copy; arity, function, flags: as they are), a tuple and a vector, an empty table;
#   * rememberExtensions: the first cell is head and tail, the second is appended (`tail->next`), the module name is a copy, NULL
#     module, the table is a copy (an alteration of the caller's table does not reach the chain);
#   * cleanupExtensions: the cells' module and table are released, head and tail are NULL, `loaded` is left alone, an empty chain and a
#     second call are the same, the chain is usable again;
#   * my_bf_realloc / my_bf_free: through `alloc_wrapper`'s functions (the old size is passed as 0, `opaque` is not used), and the
#     fallback to `realloc`/`free` when a function is not set (real memory, round trip of a stored byte);
#   * initBF: the hooks of the context go through the wrapper (read at call time), `bf_context_init` leaves the three fields set;
#   * bf_not_implemented: the exact message of pl-bf.c:78, to a stream and to stderr.
# Mutation-tested by tools/mutants/TAIL3.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

_t3_ptr(s::String) = GC.@preserve s UInt(pointer(s))

@testset "dupStr (pl-ext.c:229-238): an equal copy at another address, NULL stays NULL" begin
    # UNVERIFIED on the kernel: gate decides
    s = String(Vector{UInt8}(codeunits("hello")))
    d = LK.dupStr(s)
    @test d == "hello"
    @test d isa String
    @test _t3_ptr(d) != _t3_ptr(s)                      # `PL_malloc(len)` and `memcpy`: not the same memory
    @test LK.dupStr(nothing) === nothing                # `return NULL`
    @test LK.dupStr("") == ""                           # strlen 0: a copy of the empty string
    e = String(Vector{UInt8}(codeunits("café")))
    de = LK.dupStr(e)
    @test de == "café" && ncodeunits(de) == 5 && _t3_ptr(de) != _t3_ptr(e)   # every code unit is copied
end

@testset "dupExtensions (pl-ext.c:241-259): every entry copied, names fresh, the rest as they are" begin
    # UNVERIFIED on the kernel: gate decides
    n1 = String(Vector{UInt8}(codeunits("alpha")))
    n2 = String(Vector{UInt8}(codeunits("beta")))
    t = (LK.PL_extension(n1, 1, identity, 0x01), LK.PL_extension(n2, 3, sin, 0x42))
    d = LK.dupExtensions(t)
    @test d isa Vector{LK.PL_extension}
    @test length(d) == 2
    @test d[1].predicate_name == "alpha" && d[1].arity == 1 &&
        d[1].function_ === identity && d[1].flags == 0x01
    @test d[2].predicate_name == "beta" && d[2].arity == 3 && d[2].function_ === sin &&
        d[2].flags == 0x42
    @test _t3_ptr(d[1].predicate_name) != _t3_ptr(n1) &&
        _t3_ptr(d[2].predicate_name) != _t3_ptr(n2)   # `dupStr(e->predicate_name)`
    # a vector as the table
    v = LK.PL_extension[LK.PL_extension("gamma", 0, cos, 0x00)]
    dv = LK.dupExtensions(v)
    @test length(dv) == 1 && dv[1].predicate_name == "gamma" && dv[1].function_ === cos
    @test dv !== v
    # an empty table: the copy is empty
    @test isempty(LK.dupExtensions(()))
    @test isempty(LK.dupExtensions(LK.PL_extension[]))
end

@testset "rememberExtensions (pl-ext.c:262-276): the first cell is head and tail, the next is appended, the table is a copy" begin
    # UNVERIFIED on the kernel: gate decides
    chain = LK.ExtensionChain()
    @test chain.head === nothing && chain.tail === nothing && chain.loaded == false      # the C globals start NULL / false
    tab1 = LK.PL_extension[LK.PL_extension("p", 1, identity, 0x00)]
    LK.rememberExtensions(chain, "mod1", tab1)
    c1 = chain.head
    @test c1 !== nothing && chain.tail === c1                                           # `ext_head = ext_tail = cell`
    @test c1.module_ == "mod1" && c1.next === nothing
    @test length(c1.extensions) == 1 && c1.extensions[1].predicate_name == "p"
    # the second table: `ext_tail->next = cell; ext_tail = cell`; the module is NULL
    tab2 = (LK.PL_extension("q", 2, sin, 0x04), LK.PL_extension("r", 0, cos, 0x00))
    LK.rememberExtensions(chain, nothing, tab2)
    c2 = chain.tail
    @test c2 !== c1 && chain.head === c1 && c1.next === c2 && c2.next === nothing
    @test c2.module_ === nothing
    @test [x.predicate_name for x in c2.extensions] == ["q", "r"]
    # a third, to see the order kept
    LK.rememberExtensions(chain, "mod3", LK.PL_extension[])
    c3 = chain.tail
    @test c3 !== c2 && c2.next === c3 && c1.next === c2 && chain.head === c1
    @test isempty(c3.extensions) && c3.module_ == "mod3"
    # the cell holds a COPY: an alteration of the caller's table and a new name string do not reach the chain
    tab1[1] = LK.PL_extension("altered", 9, cos, 0x7f)
    @test c1.extensions[1].predicate_name == "p" && c1.extensions[1].arity == 1
    m = String(Vector{UInt8}(codeunits("fresh")))
    LK.rememberExtensions(chain, m, LK.PL_extension[])
    @test chain.tail.module_ == "fresh" && _t3_ptr(chain.tail.module_) != _t3_ptr(m)
    @test chain.loaded == false                                                          # remembering does not set `extensions_loaded`
end

@testset "cleanupExtensions (pl-ext.c:279-300): the cells are released, head and tail are NULL, `loaded` is left alone" begin
    # UNVERIFIED on the kernel: gate decides
    chain = LK.ExtensionChain()
    LK.cleanupExtensions(chain)                                                          # an empty chain: nothing to free
    @test chain.head === nothing && chain.tail === nothing
    LK.rememberExtensions(chain, "m1", (LK.PL_extension("a", 0, identity, 0x00),))
    LK.rememberExtensions(chain, nothing, (LK.PL_extension("b", 1, identity, 0x00),))
    LK.rememberExtensions(chain, "m3", (LK.PL_extension("c", 2, identity, 0x00),))
    cells = [chain.head, chain.head.next, chain.head.next.next]
    chain.loaded = true                                                                  # `extensions_loaded` is not touched
    LK.cleanupExtensions(chain)
    @test chain.head === nothing && chain.tail === nothing                               # `ext_head = ext_tail = NULL`
    @test chain.loaded == true
    @test all(c -> c.module_ === nothing && c.extensions === nothing, cells)             # `PL_free(c->module)`, the names and the table
    # a second call is the same
    LK.cleanupExtensions(chain)
    @test chain.head === nothing && chain.tail === nothing
    # the chain is usable again: the first new cell is head and tail
    LK.rememberExtensions(chain, "again", (LK.PL_extension("d", 0, identity, 0x00),))
    @test chain.head !== nothing && chain.head === chain.tail &&
        chain.head.module_ == "again"
    @test !(chain.head in cells)
end

_t3_realloc(calls) =
    (ptr, old, new) -> (push!(calls, (ptr, old, new)); Ptr{Cvoid}(UInt(0x1234)))
_t3_free(frees) = (ptr, size) -> (push!(frees, (ptr, size)); nothing)

@testset "my_bf_realloc / my_bf_free (pl-bf.c:55-68): through alloc_wrapper's functions, else realloc/free" begin
    # UNVERIFIED on the kernel: gate decides
    w0 = LK.MpAllocWrapper()
    @test w0.realloc_func === LK.default_realloc && w0.free_func === LK.default_free    # `alloc_wrapper = { default_realloc, default_free }`
    # a set function: called with (ptr, 0, size): the OLD size is 0, `opaque` is not used
    calls = Tuple{Ptr{Cvoid}, Int, Int}[]
    frees = Tuple{Ptr{Cvoid}, Int}[]
    w = LK.MpAllocWrapper(_t3_realloc(calls), _t3_free(frees))
    r = LK.my_bf_realloc(w, Ptr{Cvoid}(UInt(0x77)), Ptr{Cvoid}(UInt(0x10)), 24)
    @test r == Ptr{Cvoid}(UInt(0x1234))
    @test calls == [(Ptr{Cvoid}(UInt(0x10)), 0, 24)]
    @test LK.my_bf_free(w, Ptr{Cvoid}(UInt(0x77)), Ptr{Cvoid}(UInt(0x20)), 48) === nothing
    @test frees == [(Ptr{Cvoid}(UInt(0x20)), 48)]
    @test length(calls) == 1                                                             # free did not call the realloc function
    # no function set: `realloc(ptr, size)` and `free(ptr)` on real memory
    w.realloc_func = nothing
    w.free_func = nothing
    p = LK.my_bf_realloc(w, C_NULL, Ptr{Cvoid}(C_NULL), 16)                              # realloc(NULL, 16) allocates
    @test p != C_NULL
    for k in 0:3
        unsafe_store!(Ptr{UInt8}(p), UInt8(0x2a + k), k + 1)
    end
    p2 = LK.my_bf_realloc(w, C_NULL, p, 4096)                                            # grows; the contents are kept
    @test p2 != C_NULL
    @test [unsafe_load(Ptr{UInt8}(p2), k + 1) for k in 0:3] == UInt8[0x2a, 0x2b, 0x2c, 0x2d]
    @test LK.my_bf_free(w, C_NULL, p2, 4096) === nothing                                 # free(ptr)
    @test length(frees) == 1                                                             # the unset function was not called
    # the default functions, reached through the wrapper as constructed
    w2 = LK.MpAllocWrapper()
    q = LK.my_bf_realloc(w2, C_NULL, Ptr{Cvoid}(C_NULL), 8)
    @test q != C_NULL
    unsafe_store!(Ptr{UInt8}(q), 0x07)
    @test unsafe_load(Ptr{UInt8}(q)) == 0x07
    @test LK.my_bf_free(w2, C_NULL, q, 8) === nothing
end

@testset "initBF (pl-bf.c:70-73): the context's hooks go through the wrapper; bf_context_init sets the three fields" begin
    # UNVERIFIED on the kernel: gate decides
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
        _t3_realloc(Tuple{Ptr{Cvoid}, Int, Int}[]), _t3_free(Tuple{Ptr{Cvoid}, Int}[])
    )
    @test LK.initBF(wc) === nothing
    cc = wc.bf_context
    wc.realloc_func = _t3_realloc(calls)                                                 # set AFTER initBF
    wc.free_func = _t3_free(frees)
    @test cc.realloc_func(cc.realloc_opaque, Ptr{Cvoid}(UInt(0x30)), 32) ==
        Ptr{Cvoid}(UInt(0x1234))
    @test calls == [(Ptr{Cvoid}(UInt(0x30)), 0, 32)]
    @test cc.free_func(cc.realloc_opaque, Ptr{Cvoid}(UInt(0x40)), 64) === nothing
    @test frees == [(Ptr{Cvoid}(UInt(0x40)), 64)]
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
    # UNVERIFIED on the kernel: gate decides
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
