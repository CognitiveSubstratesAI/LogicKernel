# UPSTREAM: swipl-devel packages/clib/rlimit.c @ 451560f033f4
# CLASS: code
# COPYRIGHT: Copyright (c)  2002-2014, University of Amsterdam
#
# S13CRLIM (packages/clib/rlimit.c): the foreign half of library(rlimit), `rlimit/3`, registered by
# `install_rlimit` when `use_foreign_library(foreign(rlimit))` runs through `call_shared_object_function/2`
# (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) every `#ifdef RLIMIT_*` branch is taken: Linux and macOS have them all, and the older spelling `RLIMIT_OFILE` is for a system
#       without `RLIMIT_NOFILE`;
#   (2) the predicate uses the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) the constants of <sys/resource.h> are glibc's values for Linux.

# No upstream twin: the C structure the two system calls take.
"`struct rlimit` of <sys/resource.h>."
struct clib_rlimit
    rlim_cur::UInt64
    rlim_max::UInt64
end

# ORIGINAL: the constant of <sys/resource.h>.
"`RLIM_INFINITY` of <sys/resource.h>."
const RLIM_INFINITY = typemax(UInt64)

# ORIGINAL: the `strcmp` ladder of rlimit.c as a table: a resource name and its `RLIMIT_*` value.
"The resource names `rlimit/3` takes and their `RLIMIT_*` values (rlimit.c)."
const _rlimit_resources = (
    ("cpu", Cint(0)),
    ("fsize", Cint(1)),
    ("data", Cint(2)),
    ("stack", Cint(3)),
    ("core", Cint(4)),
    ("rss", Cint(5)),
    ("as", Cint(os_number_ex(:RLIMIT_AS))),
    ("memlock", Cint(os_number_ex(:RLIMIT_MEMLOCK))),
    ("nproc", Cint(os_number_ex(:RLIMIT_NPROC))),
    ("nofile", Cint(os_number_ex(:RLIMIT_NOFILE)))
)

# ORIGINAL: the C string a byte vector holds, for `strcmp`: its bytes up to the first NUL.
"The text of `s` up to its first NUL byte."
function _clib_cstr(s::Vector{UInt8})::String
    n = findfirst(==(0x00), s)
    return String(s[1:(n === nothing ? length(s) : n - 1)])
end

# PORT: rlimit.c pl_rlimit as pl_rlimit3_va
# (PL_register_foreign("rlimit", 3, pl_rlimit, 0))
# DIVERGES: (2) varargs; (4).
"`rlimit(+Resource, -Old, +New)`: unify `Old` with the soft limit of `Resource` and set it to `New` (rlimit.c)."
function pl_rlimit3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    what = PL__t0
    old = PL__t0 + 1
    new = PL__t0 + 2
    resource = Cint(-1)

    s = PL_get_atom_chars(ld, what)
    if s !== nothing
        name = _clib_cstr(s)
        for (n, r) in _rlimit_resources
            name == n && (resource = r)
        end
        if resource < 0
            pl_error(ld, CLIB_ERR_DOMAIN, what, "resource"; pred="rlimit", arity=3)
            return FFALSE
        end
    else
        pl_error(ld, CLIB_ERR_TYPE, what, "atom"; pred="rlimit", arity=3)
        return FFALSE
    end

    rlim = Ref(clib_rlimit(0, 0))
    # if ( getrlimit(resource, &rlim) == 0 )
    if ccall((:getrlimit, LIBC), Cint, (Cint, Ref{clib_rlimit}), resource, rlim) == 0
        cur = rlim[].rlim_cur
        rval = if cur == RLIM_INFINITY
            PL_unify_atom_chars(ld, old, codeunits("unlimited"))
        else
            PL_unify_int64(ld, old, cur % Int64)
        end

        rval || return FFALSE

        n = PL_get_int64(ld, new)
        if n === nothing
            s = PL_get_atom_chars(ld, new)
            if s !== nothing && _clib_cstr(s) == "unlimited"
                n = RLIM_INFINITY % Int64                       # n = RLIM_INFINITY; goto set
            else
                pl_error(
                    ld, CLIB_ERR_TYPE, new, "integer_or_unlimited"; pred="rlimit", arity=3
                )
                return FFALSE
            end
        end
        if cur != n % UInt64                                    # set:
            rlim[] = clib_rlimit(n % UInt64, rlim[].rlim_max)
            # if ( setrlimit(resource, &rlim) != 0 )
            if ccall((:setrlimit, LIBC), Cint, (Cint, Ref{clib_rlimit}), resource, rlim) !=
                0
                pl_error(
                    ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "set", "resource_limit", what;
                    pred="rlimit", arity=3
                )
                return FFALSE
            end
        end
        return FTRUE
    end

    pl_error(
        ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "get", "resource_limit", what;
        pred="rlimit", arity=3
    )
    return FFALSE
end

# PORT: rlimit.c install_rlimit as clib_rlimit_extension
# (the registration table)
# DIVERGES: (2) varargs; (3) a table of the static-extension route: its entry sits in `_FOREIGN_VA` after the
# built-ins (src/pl-ext.jl), not in `_PRED_TABLES`, so `initBuildIns!` does not register it.
"rlimit.c's registration table (`install_rlimit`'s `PL_register_foreign` call)."
const clib_rlimit_extension = (PL_extension("rlimit", 3, pl_rlimit3_va, PL_FA_VARARGS),)

# PORT: rlimit.c install_rlimit
# DIVERGES: (3) the predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_RLIMIT_FIRST + k`), by `bindForeign!` (src/pl-fli.jl), where upstream calls `PL_register_foreign`.
"Register the predicate of library(rlimit) in the module `m` (rlimit.c `install_rlimit`)."
function install_rlimit(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_rlimit_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_RLIMIT_FIRST + k, e.flags)
    end
    return nothing
end
