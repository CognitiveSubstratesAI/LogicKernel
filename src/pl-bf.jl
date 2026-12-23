# allow-new-artifact: a port of the pin's src/pl-bf.c, read in full from the pin for this file
# UPSTREAM: swipl-devel src/pl-bf.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2022, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
#
# BF (pl-bf.c): the allocation hooks of LibBF, the big-float library the C system uses for rationals and floats of any size
# (USE_LIBBF builds; the pin's default build is the GMP arm). The kernel has no libbf: its numbers are Julia's `BigInt` and
# `Rational`. The file carries what pl-bf.c itself holds: the two DEFAULT allocation functions over `Libc`, the `alloc_wrapper`
# record (`MpAllocWrapper`, caller-owned: tools/lint_globals.jl refuses module-level mutable state), the two wrappers that
# call through it (`my_bf_realloc`, `my_bf_free`), `initBF`, which hands them to the context, and `bf_not_implemented`.
# The three fields of libbf's `bf_context_t` that `bf_context_init` sets (libbf.c:196-203) are `bf_context_t`'s here; the
# caches and the NTT state it zeroes belong to the library.

# PORT: pl-bf.c default_realloc
# DIVERGES: `old` (the old size, which the C function ignores) stays in the signature for the `realloc_func` slot of
# upstream's `mp_alloc_wrapper`; pointers are `Ptr{Cvoid}` and the sizes `Int`.
"The default reallocation function: `realloc(ptr, new)` (pl-bf.c; `old` is not used)."
function default_realloc(ptr::Ptr{Cvoid}, old::Int, new::Int)::Ptr{Cvoid}
    return Libc.realloc(ptr, new)
end

# PORT: pl-bf.c default_free
# DIVERGES: `size` stays in the signature for the `free_func` slot of upstream's `mp_alloc_wrapper` (unused, as there).
"The default free function: `free(ptr)` (pl-bf.c; `size` is not used)."
function default_free(ptr::Ptr{Cvoid}, size::Int)::Nothing
    Libc.free(ptr)
    return nothing
end

# (pl-gmp.h `mp_alloc_wrapper`) THE ALLOCATION WRAPPER: the realloc and free functions the big-number layer calls, plus the
# libbf context that `initBF` fills. Upstream's is the global `alloc_wrapper`, initialised with the two defaults.
# DIVERGES: caller-owned record (the hooks of the context hold it, see `initBF`); `bf_context_t` keeps only the three
# fields `bf_context_init` sets; pointers are `Ptr{Cvoid}` and sizes `Int`, as `default_realloc`. The C function pointers are
# Julia function types: the wrapper is parametrised by the types of its two functions, and the context by the types of its
# two hooks, so both calls are static (no foreign code sets or calls them).

"libbf's `my_bf_realloc` as the context holds it: the hook over the wrapper `w` (upstream reads the global `alloc_wrapper`)."
struct BfReallocHook{W}
    w::W
end

"libbf's `my_bf_free` as the context holds it: the hook over the wrapper `w`."
struct BfFreeHook{W}
    w::W
end

"The part of libbf's `bf_context_t` that `bf_context_init` sets: the allocation hooks and their opaque pointer (libbf.h:150-157)."
mutable struct bf_context_t{RH, FH}
    realloc_opaque::Ptr{Cvoid}
    realloc_func::Union{Nothing, RH}
    free_func::Union{Nothing, FH}
    bf_context_t{RH, FH}() where {RH, FH} = new{RH, FH}(C_NULL, nothing, nothing)
end

"The record of pl-bf.c's `alloc_wrapper` (pl-gmp.h `mp_alloc_wrapper`): the two allocation functions and the libbf context."
mutable struct MpAllocWrapper{R, F}
    realloc_func::Union{Nothing, R}
    free_func::Union{Nothing, F}
    bf_context::bf_context_t{
        BfReallocHook{MpAllocWrapper{R, F}}, BfFreeHook{MpAllocWrapper{R, F}}
    }
    function MpAllocWrapper(realloc_func::R, free_func::F) where {R, F}
        W = MpAllocWrapper{R, F}
        return new{R, F}(
            realloc_func, free_func, bf_context_t{BfReallocHook{W}, BfFreeHook{W}}()
        )
    end
end
MpAllocWrapper() = MpAllocWrapper(default_realloc, default_free)   # `alloc_wrapper = { default_realloc, default_free }`

# (libbf.c:196-203) `bf_context_init`: the body of the call `initBF` makes. Written as a helper without a port marker: the
# C function belongs to libbf.c, whose other functions the kernel does not have.
function bf_context_init!(
    s::bf_context_t{RH, FH}, realloc_func::Union{Nothing, RH},
    free_func::Union{Nothing, FH}, realloc_opaque::Ptr{Cvoid}
)::Nothing where {RH, FH}
    s.realloc_opaque = C_NULL                # memset(s, 0, sizeof(*s))
    s.realloc_func = nothing
    s.free_func = nothing
    s.realloc_func = realloc_func
    s.free_func = free_func
    s.realloc_opaque = realloc_opaque
    return nothing
end

# PORT: pl-bf.c my_bf_realloc
# DIVERGES: the wrapper is a parameter (upstream reads the global `alloc_wrapper`); `opaque` is not used, as there.
"LibBF's reallocation hook: `alloc_wrapper.realloc_func(ptr, 0, size)`, or `realloc(ptr, size)` when it is not set (pl-bf.c)."
function my_bf_realloc(
    w::MpAllocWrapper, opaque::Ptr{Cvoid}, ptr::Ptr{Cvoid}, size::Int
)::Ptr{Cvoid}
    f = w.realloc_func
    if f !== nothing
        return f(ptr, 0, size)::Ptr{Cvoid}
    else
        return Libc.realloc(ptr, size)
    end
end

# PORT: pl-bf.c my_bf_free
# DIVERGES: the wrapper is a parameter (upstream reads the global `alloc_wrapper`); `opaque` is not used, as there.
"LibBF's free hook: `alloc_wrapper.free_func(ptr, size)`, or `free(ptr)` when it is not set (pl-bf.c)."
function my_bf_free(
    w::MpAllocWrapper, opaque::Ptr{Cvoid}, ptr::Ptr{Cvoid}, size::Int
)::Nothing
    f = w.free_func
    if f !== nothing
        f(ptr, size)
    else
        Libc.free(ptr)
    end
    return nothing
end

# PORT: pl-bf.c initBF
# DIVERGES: the two hooks of the context hold the caller-owned wrapper `w` (upstream's `my_bf_realloc` and `my_bf_free` read
# the global `alloc_wrapper`); `bf_context_init!` is the body of libbf's `bf_context_init`.
"Hand the two wrappers to the libbf context of `w`: `bf_context_init(&alloc_wrapper.bf_context, my_bf_realloc, my_bf_free, NULL)` (pl-bf.c)."
function initBF(w::MpAllocWrapper{R, F})::Nothing where {R, F}
    W = MpAllocWrapper{R, F}
    bf_context_init!(
        w.bf_context, BfReallocHook{W}(w), BfFreeHook{W}(w), Ptr{Cvoid}(C_NULL)
    )
    return nothing
end

(h::BfReallocHook)(opaque::Ptr{Cvoid}, ptr::Ptr{Cvoid}, size::Int)::Ptr{Cvoid} =
    my_bf_realloc(h.w, opaque, ptr, size)
(h::BfFreeHook)(opaque::Ptr{Cvoid}, ptr::Ptr{Cvoid}, size::Int)::Nothing =
    my_bf_free(h.w, opaque, ptr, size)

# PORT: pl-bf.c bf_not_implemented
# DIVERGES: `Sdprintf` writes to the stream `Serror`; here the stream is a parameter, and the one-argument method uses `stderr`.
"Report that LibBF does not implement `msg`: write `LibBF: Not implemented: <msg>` and a newline (pl-bf.c)."
function bf_not_implemented(io::IO, msg::String)::Nothing
    print(io, "LibBF: Not implemented: ", msg, "\n")
    return nothing
end
bf_not_implemented(msg::String)::Nothing =
    bf_not_implemented(_std_io(Base.stderr, 2), msg)
