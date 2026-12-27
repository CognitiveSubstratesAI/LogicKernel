# UPSTREAM: swipl-devel packages/clib/syslog.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2013-2015, VU University Amsterdam
#
# S13CRLIM (packages/clib/syslog.c): the foreign half of library(syslog), '$openlog'/3, syslog/2 and
# '$closelog'/0, registered by `install_syslog` when `use_foreign_library(foreign(syslog))` runs through
# `call_shared_object_function/2` (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) Linux only: the `LOG_PERROR`, `LOG_AUTHPRIV` and `LOG_FTP` branches are always there;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) the constants of <syslog.h> are glibc's values.

# No upstream twin: the `streq` ladder of syslog.c's `get_option` as a table: an option name and its `LOG_*` bit.
"The options of `openlog/3` and their `LOG_*` bits (syslog.c)."
const _syslog_options = (
    ("cons", 0x02),
    ("ndelay", 0x08),
    ("nowait", 0x10),
    ("odelay", 0x04),
    ("perror", 0x20),
    ("pid", 0x01)
)

# ORIGINAL: the `streq` ladder of syslog.c's `get_facility` as a table: a name and its facility number
# (`LOG_*` is the number shifted left by 3).
"The facilities of `openlog/3` and their numbers (syslog.c)."
const _syslog_facilities = (
    ("auth", 4), ("authpriv", 10), ("cron", 9), ("daemon", 3), ("ftp", 11), ("kern", 0),
    ("local0", 16), ("local1", 17), ("local2", 18), ("local3", 19), ("local4", 20),
    ("local5", 21), ("local6", 22), ("local7", 23), ("lpr", 6), ("mail", 2), ("news", 7),
    ("syslog", 5), ("user", 1), ("uucp", 8)
)

# ORIGINAL: the `streq` ladder of syslog.c's `get_priority`; the index less one is the `LOG_*` value.
"The priorities of `syslog/2`, from `LOG_EMERG` (0) to `LOG_DEBUG` (7) (syslog.c)."
const _syslog_priorities = (
    "emerg", "alert", "crit", "err", "warning", "notice", "info", "debug"
)

# PORT: syslog.c get_option
# DIVERGES: returns the option bits, or `nothing` where upstream returns false.
"The `LOG_*` option bits of the option list `t`, or `nothing` with an exception (syslog.c)."
function get_option(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    tail = PL_copy_term_ref(ld, t)
    head = PL_new_term_ref(ld)
    option = 0

    while PL_get_list_ex(ld, tail, head, tail)
        s = PL_get_chars(ld, head, UInt32(CVT_ATOM | CVT_EXCEPTION))
        s === nothing && return nothing
        name = _clib_cstr(s)
        bit = 0
        for (n, b) in _syslog_options
            name == n && (bit = Int(b))
        end
        if bit == 0
            PL_domain_error(ld, "syslog_option", head)
            return nothing
        end
        option |= bit
    end

    return PL_get_nil_ex(ld, tail) ? option : nothing
end

# PORT: syslog.c get_facility
# DIVERGES: returns the facility, or `nothing` where upstream returns false.
"The `LOG_*` facility the atom `t` names, or `nothing` with an exception (syslog.c)."
function get_facility(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    s = PL_get_chars(ld, t, UInt32(CVT_ATOM | CVT_EXCEPTION))
    s === nothing && return nothing
    name = _clib_cstr(s)
    for (n, f) in _syslog_facilities
        name == n && return f << 3
    end
    PL_domain_error(ld, "syslog_facility", t)
    return nothing
end

# PORT: syslog.c get_priority
# DIVERGES: returns the priority, or `nothing` where upstream returns false.
"The `LOG_*` priority the atom `t` names, or `nothing` with an exception (syslog.c)."
function get_priority(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    s = PL_get_chars(ld, t, UInt32(CVT_ATOM | CVT_EXCEPTION))
    s === nothing && return nothing
    name = _clib_cstr(s)
    for (i, n) in enumerate(_syslog_priorities)
        name == n && return i - 1
    end
    PL_domain_error(ld, "syslog_priority", t)
    return nothing
end

# ORIGINAL: `pl_openlog`'s static variable `old_ident`; openlog(3) keeps a reference and is the process's, not a database's.
# The identifier openlog(3) refers to, freed when another one replaces it (a comment: a docstring would keep a second binding to the value).
const openlog_old_ident = Ref{Ptr{UInt8}}(C_NULL)

# PORT: syslog.c pl_openlog as pl_openlog3_va
# (PL_register_foreign("$openlog", 3, pl_openlog, 0))
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (2) varargs.
"`'\$openlog'(+Ident, +Options, +Facility)`: open the connection to the system logger (syslog.c)."
function pl_openlog3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ident = PL_get_chars(ld, PL__t0, UInt32(CVT_ATOM | REP_MB | CVT_EXCEPTION))
    ident === nothing && return FFALSE
    option = get_option(ld, PL__t0 + 1)
    option === nothing && return FFALSE
    facility = get_facility(ld, PL__t0 + 2)
    facility === nothing && return FFALSE
    # openlog(strdup(ident), option, facility);
    dup = ccall((:strdup, LIBC), Ptr{UInt8}, (Ptr{UInt8},), vcat(ident, 0x00))
    dup == C_NULL && return PL_resource_error(ld, "memory") ? FTRUE : FFALSE
    ccall((:openlog, LIBC), Cvoid, (Ptr{UInt8}, Cint, Cint), dup, option, facility)
    old = openlog_old_ident[]
    old != C_NULL && ccall((:free, LIBC), Cvoid, (Ptr{UInt8},), old)
    openlog_old_ident[] = dup
    return FTRUE
end

# PORT: syslog.c pl_syslog as pl_syslog2_va
# (PL_register_foreign("syslog", 2, pl_syslog, 0))
# DIVERGES: (2) varargs.
"`syslog(+Priority, +Message)`: write `Message` to the system log (syslog.c)."
function pl_syslog2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    p = get_priority(ld, PL__t0)
    p === nothing && return FFALSE
    msg = PL_get_chars(
        ld, PL__t0 + 1,
        UInt32(CVT_ALL | CVT_VARIABLE | CVT_WRITE | REP_MB | CVT_EXCEPTION)
    )
    msg === nothing && return FFALSE
    # syslog(p, "%s", msg);
    ccall(
        (:syslog, LIBC), Cvoid, (Cint, Ptr{UInt8}, Ptr{UInt8}...), p,
        UInt8[0x25, 0x73, 0x00],
        vcat(msg, 0x00)
    )
    return FTRUE
end

# PORT: syslog.c pl_closelog as pl_closelog0_va
# (PL_register_foreign("$closelog", 0, pl_closelog, 0))
# DIVERGES: (2) varargs.
"`'\$closelog'`: close the connection to the system logger (syslog.c)."
function pl_closelog0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ccall((:closelog, LIBC), Cvoid, ())
    return FTRUE
end

# PORT: syslog.c install_syslog as clib_syslog_extension
# (the registration table, in upstream's order)
# DIVERGES: (2) varargs; (3) a table of the static-extension route: its entries sit in `_FOREIGN_VA` after the
# built-ins (src/pl-ext.jl), not in `_PRED_TABLES`, so `initBuildIns!` does not register them.
"syslog.c's registration table (`install_syslog`'s `PL_register_foreign` calls)."
const clib_syslog_extension = (
    PL_extension("\$openlog", 3, pl_openlog3_va, PL_FA_VARARGS),
    PL_extension("syslog", 2, pl_syslog2_va, PL_FA_VARARGS),
    PL_extension("\$closelog", 0, pl_closelog0_va, PL_FA_VARARGS)
)

# PORT: syslog.c install_syslog
# DIVERGES: (3) each predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_SYSLOG_FIRST + k`), by `bindForeign!` (src/pl-fli.jl), where upstream calls `PL_register_foreign`.
"Register the predicates of library(syslog) in the module `m` (syslog.c `install_syslog`)."
function install_syslog(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_syslog_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_SYSLOG_FIRST + k, e.flags)
    end
    return nothing
end
