# UPSTREAM: swipl-devel packages/clib/mallocinfo.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2015-2021, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CRLIM (packages/clib/mallocinfo.c): the foreign half of library(mallocinfo), '$mallinfo'/1 and
# '$malloc_info'/1, registered by `install_mallocinfo` when `use_foreign_library(foreign(mallocinfo))` runs
# through `call_shared_object_function/2` (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) Linux with glibc only: `HAVE_MALLINFO2`, `HAVE_OPEN_MEMSTREAM` and `HAVE_MALLOC_INFO` are taken as set;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object.
# The figures are those of the C allocator of the Julia process; Julia's own heap is not in them.

# No upstream twin: the C structure `mallinfo2(3)` returns (<malloc.h>).
"`struct mallinfo2` of <malloc.h>."
struct clib_mallinfo2
    arena::Csize_t
    ordblks::Csize_t
    smblks::Csize_t
    hblks::Csize_t
    hblkhd::Csize_t
    usmblks::Csize_t
    fsmblks::Csize_t
    uordblks::Csize_t
    fordblks::Csize_t
    keepcost::Csize_t
end

# PORT: mallocinfo.c addNameInteger
# DIVERGES: the functor `=/2` is looked up in each call (upstream: a static set by the install function).
"Unify the next element of `list` with `name = val`, advancing `list` (mallocinfo.c)."
function addNameInteger(
    ld::PL_local_data{T}, list::term_t, name::String, val::Int
)::Bool where {T}
    head = PL_new_term_ref(ld)

    PL_unify_list(ld, list, head, list) || return false
    f = PL_new_functor(ld, mk_sym(T, :(=)), 2)
    PL_unify_term(
        _query_gd(ld), ld, head, PL_FUNCTOR, f, PL_CHARS, codeunits(name), PL_INTPTR, val
    ) || return false

    PL_reset_term_refs(ld, head)

    return true
end

# PORT: mallocinfo.c pl_malinfo as pl_malinfo1_va
# (PL_register_foreign("$mallinfo", 1, pl_malinfo, 0))
# DIVERGES: (1); (2) varargs.
"`'\$mallinfo'(-Stats)`: the list `Name = Value` of the figures of `mallinfo2(3)` (mallocinfo.c)."
function pl_malinfo1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tail = PL_copy_term_ref(ld, PL__t0)
    info = ccall((:mallinfo2, LIBC), clib_mallinfo2, ())

    addNameInteger(ld, tail, "arena", info.arena % Int)
    addNameInteger(ld, tail, "ordblks", info.ordblks % Int)
    addNameInteger(ld, tail, "hblks", info.hblks % Int)
    addNameInteger(ld, tail, "hblkhd", info.hblkhd % Int)
    addNameInteger(ld, tail, "uordblks", info.uordblks % Int)
    addNameInteger(ld, tail, "fordblks", info.fordblks % Int)
    addNameInteger(ld, tail, "keepcost", info.keepcost % Int)

    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: mallocinfo.c pl_malloc_info as pl_malloc_info1_va
# (PL_register_foreign("$malloc_info", 1, pl_malloc_info, 0))
# DIVERGES: (1); (2) varargs; the buffer of the stream is freed after its copy.
"`'\$malloc_info'(-XML)`: the string `malloc_info(3)` writes (mallocinfo.c)."
function pl_malloc_info1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    info = PL__t0
    data = Ref{Ptr{UInt8}}(C_NULL)
    len = Ref{Csize_t}(0)

    GC.@preserve data len begin                                 # the stream writes both until fclose()
        fp = ccall(
            (:open_memstream, LIBC), Ptr{Cvoid}, (Ref{Ptr{UInt8}}, Ref{Csize_t}), data, len
        )
        if fp != C_NULL
            # SYNC: 10.1.21 (packages-clib 5ff56f1): the stream is closed and the buffer freed on every path
            ok = ccall((:malloc_info, LIBC), Cint, (Cint, Ptr{Cvoid}), 0, fp) == 0
            ok = ccall((:fclose, LIBC), Cint, (Ptr{Cvoid},), fp) == 0 && ok
            n = Int(len[])
            xml = ok ? copy(unsafe_wrap(Vector{UInt8}, data[], n)) : UInt8[]
            ccall((:free, LIBC), Cvoid, (Ptr{UInt8},), data[])
            ok || return FFALSE
            return PL_unify_chars(ld, info, Int(PL_STRING), n, xml) ? FTRUE : FFALSE
        end
    end

    pl_error(
        ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "open", "memstream", 0;
        pred="malloc_info", arity=1
    )
    return FFALSE
end

# PORT: mallocinfo.c install_mallocinfo as clib_mallocinfo_extension
# (the registration table, in upstream's order)
# DIVERGES: (1); (2) varargs; (3) a table of the static-extension route: its entries sit in `_FOREIGN_VA` after
# the built-ins (src/pl-ext.jl), not in `_PRED_TABLES`, so `initBuildIns!` does not register them.
"mallocinfo.c's registration table (`install_mallocinfo`'s `PL_register_foreign` calls)."
const clib_mallocinfo_extension = (
    PL_extension("\$mallinfo", 1, pl_malinfo1_va, PL_FA_VARARGS),
    PL_extension("\$malloc_info", 1, pl_malloc_info1_va, PL_FA_VARARGS)
)

# PORT: mallocinfo.c install_mallocinfo
# DIVERGES: (3) each predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_MALLOCINFO_FIRST + k`), by `bindForeign!` (src/pl-fli.jl), where upstream calls `PL_register_foreign`.
"Register the predicates of library(mallocinfo) in the module `m` (mallocinfo.c `install_mallocinfo`)."
function install_mallocinfo(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_mallocinfo_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_MALLOCINFO_FIRST + k, e.flags
        )
    end
    return nothing
end
