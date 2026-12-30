# UPSTREAM: swipl-devel packages/clib/cgi.c @ 451560f033f4
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CCGI (packages/clib/cgi.c): the foreign half of library(cgi), cgi_get_form/1, registered by `install_cgi` when
# `use_foreign_library(foreign(cgi))` runs through `call_shared_object_function/2` (src/pl-load.jl). form.c is
# packages/clib/form.jl.
#
# DIVERGES (named once here, cited by the functions):
#   (1) a C `char *` is a byte view; `ld` is an argument;
#   (2) there is no `PL_unregister_atom` of the name's atom: `PL_new_atom_nchars` gives the reference of its lookup back
#       itself (`_atom_word!`, src/pl-inline.jl);
#   (3) the predicate uses the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (4) the library is reached by the static-extension route, not by a shared object.

# Not a port: C's `isdigit` in the C locale.
"Whether the byte `c` is a decimal digit."
_cgi_isdigit(c::UInt8)::Bool = UInt8('0') <= c <= UInt8('9')

# PORT: cgi.c isnumber
# The exponent branch advances nothing (`*s` is the `e`, which is no digit), as upstream: `1e5` is no number.
"True when the value is `[+-]?digits[.digits]` with at least one digit (cgi.c)."
function isnumber(s::AbstractVector{UInt8})::Bool
    digits = 0
    len = length(s)
    e = len + 1
    i = 1
    if i < e && (s[i] == UInt8('+') || s[i] == UInt8('-'))
        i += 1
    end
    while i < e && _cgi_isdigit(s[i])
        digits += 1
        i += 1
    end
    if i < e && s[i] == UInt8('.')
        i += 1
        while i < e && _cgi_isdigit(s[i])
            digits += 1
            i += 1
        end
    end
    if i < e + 1 && (_form_at(s, i) == UInt8('e') || _form_at(s, i) == UInt8('E')) &&
        _cgi_isdigit(_form_at(s, i + 1))
        while _cgi_isdigit(_form_at(s, i))
            i += 1
        end
    end
    return digits > 0 && i == e
end

# PORT: cgi.c unify_number
"Put the term the number text reads as into `t`; a syntax error of the reader is raised (cgi.c)."
function unify_number(
    ld::PL_local_data{T}, t::term_t, s::AbstractVector{UInt8}
)::Bool where {T}
    return PL_put_term_from_chars(ld, t, REP_UTF8 | CVT_EXCEPTION, length(s), s)
end

# PORT: cgi.c add_to_form
# DIVERGES: (1), (2); `PL_unify_term(head, PL_FUNCTOR, name/1, PL_TERM, val)` is `PL_unify_functor` and
# `PL_unify_arg`.
"Add `Name(Value)` to the list `tail` (cgi.c)."
function add_to_form(
    ld::PL_local_data{T}, name::AbstractVector{UInt8}, value::AbstractVector{UInt8},
    tail::term_t
)::Bool where {T}
    head = PL_new_term_ref(ld)
    val = PL_new_term_ref(ld)
    if isnumber(value)
        rc = unify_number(ld, val, value)
    else
        rc = PL_unify_chars(ld, val, Int(PL_ATOM) | Int(REP_UTF8), length(value), value)
    end
    rc || return false
    PL_unify_list(ld, tail, head, tail) || return false
    aname = PL_new_atom_nchars(ld, length(name), name)
    return PL_unify_functor(ld, head, aname, 1) && PL_unify_arg(ld, 1, head, val)
end

# PORT: cgi.c mp_add_to_form
# DIVERGES: (1), (2), as `add_to_form`; `filename` is not used, as upstream.
"Add the field of a multipart form to the list `tail` (cgi.c)."
function mp_add_to_form(
    ld::PL_local_data{T}, name::AbstractVector{UInt8}, value::AbstractVector{UInt8},
    filename::Union{Nothing, UnitRange{Int}}, tail::term_t
)::Bool where {T}
    return add_to_form(ld, name, value, tail)
end

# PORT: cgi.c pl_cgi_get_form as pl_cgi_get_form1_va
# (PL_register_foreign("cgi_get_form", 1, pl_cgi_get_form, 0))
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (1), (3); the data is a copy, where upstream's multipart walk writes into the environment's own
# `QUERY_STRING`, and has no `free`.
"`cgi_get_form(-Form)`: the fields of the CGI request as a list of `Name(Value)` (cgi.c)."
function pl_cgi_get_form1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    list = PL_copy_term_ref(ld, PL__t0)
    raw = get_raw_form_data(ld)
    raw === nothing && return FFALSE
    data, len = raw

    ct = getenv3("CONTENT_TYPE")
    at = ct === nothing ? nothing : findfirst("boundary=", ct)
    if ct !== nothing && at !== nothing
        eq = findnext('=', ct, first(at))::Int                  # boundary = strchr(boundary, '=')+1
        boundary = Vector{UInt8}(codeunits(ct))[(eq + 1):end]
        rc = break_multipart(ld, data, len, boundary, mp_add_to_form, list)
    else
        rc = break_form_argument(ld, data, add_to_form, list)
    end

    return rc && PL_unify_nil(ld, list) ? FTRUE : FFALSE
end

# ── registration ──────────────────────────────────────────────────────────────────────────────────

# PORT: cgi.c install_cgi as clib_cgi_extension
# DIVERGES: (3) varargs; (4) a table of the static-extension route: its entry sits in `_FOREIGN_VA` after those of
# unix.c (src/pl-ext.jl).
"cgi.c's registration table (`install_cgi`'s `PL_register_foreign` call)."
const clib_cgi_extension = (
    PL_extension("cgi_get_form", 1, pl_cgi_get_form1_va, PL_FA_VARARGS),
)

# PORT: cgi.c install_cgi
# DIVERGES: (4) the predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_CGI_FIRST + k`), by `bindForeign!` (src/pl-fli.jl), where upstream calls `PL_register_foreign`.
"Register the predicate of library(cgi) in the module `m` (cgi.c `install_cgi`)."
function install_cgi(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_cgi_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_CGI_FIRST + k, e.flags)
    end
    return nothing
end
