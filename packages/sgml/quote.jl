# UPSTREAM: swipl-devel packages/sgml/quote.c @ 8161f403ecdb
# CLASS: code
# COPYRIGHT: Copyright (c)  2002-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13SG2 (packages/sgml/quote.c): XML quoting and name tests. `install_xml_quote` is the table
# `sgml_quote_extension`; `install_sgml2pl` (sgml2pl.jl) registers it.
#
# DIVERGES (named once here):
#   (1) the predicates use the `PL_FA_VARARGS` convention where upstream registers flags 0;
#   (2) `charbuf` (`init_buf`, `room_buf`, `add_*_buf`, `free_buf`) is a Julia vector, so no allocation
#       fails and the `ERR_ERRNO` paths are not reached;
#   (3) the two quoting maps are constants where the C builds them at the first call, so
#       `COMPARE_AND_SWAP_PTR` is not ported;
#   (4) `wchar_t` is 32 bits: the `SIZEOF_WCHAR_T == 2` branches are not ported.

const _SGML_CHARSET = 256    # PORT: quote.c CHARSET as _SGML_CHARSET

function _sgml_quote_map(entries::Pair{Char, String}...)::Vector{Union{Nothing, String}}
    m = Vector{Union{Nothing, String}}(nothing, _SGML_CHARSET)
    for (c, s) in entries
        m[Int(c) + 1] = s
    end
    return m
end

# `'` is not escaped: the attribute is taken to be quoted with "" (quote.c, the comment at xml_quote_attribute).
const _SGML_ATTRIBUTE_MAP = _sgml_quote_map(
    '<' => "&lt;", '>' => "&gt;", '&' => "&amp;", '"' => "&quot;"
)
const _SGML_CDATA_MAP = _sgml_quote_map('<' => "&lt;", '>' => "&gt;", '&' => "&amp;")

# PORT: quote.c do_quote
function do_quote(
    ld::PL_local_data{T}, in_::term_t, quoted::term_t, map::Vector{Union{Nothing, String}},
    maxchr::Int
)::Bool where {T}
    inA = PL_get_nchars(ld, in_, UInt32(CVT_ATOMIC))
    inW = nothing
    if inA === nothing
        inW = PL_get_wchars(ld, in_, UInt32(CVT_ATOMIC | CVT_EXCEPTION))
        inW === nothing && return false
    end
    len = inA !== nothing ? inA[1] : length(inW::Vector{UInt32})
    len == 0 && return PL_unify(ld, in_, quoted)
    changes = 0

    if inA !== nothing
        s = inA[2]
        bytes = UInt8[]
        for i in 1:len
            c = s[i]
            m = map[Int(c) + 1]
            if m !== nothing
                append!(bytes, codeunits(m))
                changes += 1
            elseif Int(c) > maxchr
                append!(bytes, codeunits(string("&#", Int(c), ";")))
                changes += 1
            else
                push!(bytes, c)
            end
        end
        return if changes > 0
            PL_unify_atom_nchars(ld, quoted, length(bytes), bytes)
        else
            PL_unify(ld, in_, quoted)
        end
    end

    wide = UInt32[]
    for x in inW::Vector{UInt32}
        c = Int(x)
        m = c <= 0xff ? map[c + 1] : nothing
        if m !== nothing
            for b in codeunits(m)
                push!(wide, UInt32(b))
            end
            changes += 1
        elseif c > maxchr
            for b in codeunits(string("&#", c, ";"))
                push!(wide, UInt32(b))
            end
            changes += 1
        else
            push!(wide, x)
        end
    end
    return if changes > 0
        PL_unify_wchars(ld, quoted, PL_ATOM, length(wide), wide)
    else
        PL_unify(ld, in_, quoted)
    end
end

# PORT: quote.c get_max_chr
# DIVERGES: the `bool` and the `maxchr` out-parameter are one result, `nothing` for false.
function get_max_chr(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    a = PL_get_atom(ld, t)
    if a !== nothing
        a == mk_sym(T, :iso_latin_1) && return 0xff % Int
        a == mk_sym(T, :utf8) && return 0x7ffffff % Int
        a == mk_sym(T, :unicode) && return 0x10ffff % Int
        a == mk_sym(T, :ascii) && return 0x7f % Int
        sgml2pl_error(ld, SGML_ERR_DOMAIN, "encoding", t)
        return nothing
    end
    sgml2pl_error(ld, SGML_ERR_TYPE, "atom", t)
    return nothing
end

# PORT: quote.c xml_quote_attribute as pl_xml_quote_attribute_va
"`xml_quote_attribute(+In, -Quoted, +Encoding)` (quote.c)."
function pl_xml_quote_attribute_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    maxchr = get_max_chr(ld, PL__t0 + 2)
    maxchr === nothing && return false
    return do_quote(ld, PL__t0, PL__t0 + 1, _SGML_ATTRIBUTE_MAP, maxchr)
end

# PORT: quote.c xml_quote_cdata as pl_xml_quote_cdata_va
"`xml_quote_cdata(+In, -Quoted, +Encoding)` (quote.c)."
function pl_xml_quote_cdata_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    maxchr = get_max_chr(ld, PL__t0 + 2)
    maxchr === nothing && return false
    return do_quote(ld, PL__t0, PL__t0 + 1, _SGML_CDATA_MAP, maxchr)
end

# PORT: quote.c is_xml_nmstart
function is_xml_nmstart(map::dtd_charclass, c::Int)::Bool
    c <= 0xff && return (map.class[c + 1] & sgml_CH_NMSTART) != 0
    return xml_basechar(c) || xml_ideographic(c)
end

# PORT: quote.c is_xml_chname
function is_xml_chname(map::dtd_charclass, c::Int)::Bool
    c <= 0xff && return (map.class[c + 1] & sgml_CH_NAME) != 0
    return xml_basechar(c) || xml_digit(c) || xml_ideographic(c) || xml_combining_char(c) ||
           xml_extender(c)
end

# The `static dtd_charclass *map` of quote.c, made at the first call.
const _SGML_QUOTE_CLASS = Ref{Union{Nothing, dtd_charclass}}(nothing)

function _sgml_quote_class()::dtd_charclass
    map = _SGML_QUOTE_CLASS[]
    if map === nothing
        map = new_charclass()
        _SGML_QUOTE_CLASS[] = map
    end
    return map
end

# PORT: quote.c xml_name as pl_xml_name_va
"`xml_name(+Atomic, +Encoding)`: `Atomic` is an XML name in `Encoding` (quote.c)."
function pl_xml_name_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    in_ = PL__t0
    maxchr = get_max_chr(ld, PL__t0 + 1)
    maxchr === nothing && return false
    map = _sgml_quote_class()

    inA = PL_get_nchars(ld, in_, UInt32(CVT_ATOMIC))
    if inA !== nothing
        len, ins = inA
        len == 0 && return false
        c = Int(ins[1])
        c > maxchr && return false
        (map.class[c + 1] & sgml_CH_NMSTART) != 0 || return false
        for i in 2:len
            c = Int(ins[i])
            (c > maxchr || (map.class[c + 1] & sgml_CH_NAME) == 0) && return false
        end
        return true
    end

    inW = PL_get_wchars(ld, in_, UInt32(CVT_ATOMIC))
    if inW !== nothing
        isempty(inW) && return false
        c = Int(inW[1])
        (c > maxchr || !is_xml_nmstart(map, c)) && return false
        for i in 2:length(inW)
            c = Int(inW[i])
            (c > maxchr || !is_xml_chname(map, c)) && return false
        end
        return true
    end
    return false
end

# PORT: quote.c iri_xml_namespace
# `p` is the count of characters before the split, `e` the length.
"Split `iri` into a namespace and a local name; `localname == 0` gives the namespace only (quote.c)."
function iri_xml_namespace(
    ld::PL_local_data{T}, iri::term_t, namespace_::term_t, localname::term_t
)::Bool where {T}
    map = _sgml_quote_class()
    a = PL_get_nchars(ld, iri, UInt32(CVT_ATOM | CVT_STRING))
    if a !== nothing
        e, s = a
        p = e
        while p > 0 && (map.class[Int(s[p]) + 1] & sgml_CH_NAME) != 0
            p -= 1
        end
        while p < e && (map.class[Int(s[p + 1]) + 1] & sgml_CH_NMSTART) == 0
            p += 1
        end
        PL_unify_atom_nchars(ld, namespace_, p, view(s, 1:p)) || return false
        localname != 0 && !PL_unify_atom_nchars(ld, localname, e - p, view(s, (p + 1):e)) &&
            return false
        return true
    end

    w = PL_get_wchars(ld, iri, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION))
    w === nothing && return false
    e = length(w)
    p = e
    while p > 0
        is_xml_chname(map, Int(w[p])) || break                                     # get_wchar_r
        p -= 1
    end
    while p < e && !is_xml_nmstart(map, Int(w[p + 1]))
        p += 1
    end
    PL_unify_wchars(ld, namespace_, PL_ATOM, p, view(w, 1:p)) || return false
    localname != 0 && !PL_unify_wchars(ld, localname, PL_ATOM, e - p, view(w, (p + 1):e)) &&
        return false
    return true
end

# PORT: quote.c iri_xml_namespace as pl_iri_xml_namespace3_va
"`iri_xml_namespace(+IRI, -Namespace, -LocalName)` (quote.c)."
function pl_iri_xml_namespace3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return iri_xml_namespace(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
end

# PORT: quote.c iri_xml_namespace2 as pl_iri_xml_namespace2_va
"`iri_xml_namespace(+IRI, -Namespace)` (quote.c)."
function pl_iri_xml_namespace2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return iri_xml_namespace(ld, PL__t0, PL__t0 + 1, 0)
end

# The `pl_xml_basechar` family of quote.c: `PL_get_char_ex(t, &c, FALSE) && test(c)`.
@inline function _sgml_char_test(
    ld::PL_local_data{T}, t::term_t, test::F
)::Bool where {T, F}
    c = PL_get_char_ex(ld, t, false)
    return c !== nothing && test(c)
end

# PORT: quote.c pl_xml_basechar as pl_xml_basechar_va
"`xml_basechar(+Char)` (quote.c)."
function pl_xml_basechar_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _sgml_char_test(ld, PL__t0, xml_basechar)
end

# PORT: quote.c pl_xml_ideographic as pl_xml_ideographic_va
"`xml_ideographic(+Char)` (quote.c)."
function pl_xml_ideographic_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _sgml_char_test(ld, PL__t0, xml_ideographic)
end

# PORT: quote.c pl_xml_combining_char as pl_xml_combining_char_va
"`xml_combining_char(+Char)` (quote.c)."
function pl_xml_combining_char_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _sgml_char_test(ld, PL__t0, xml_combining_char)
end

# PORT: quote.c pl_xml_digit as pl_xml_digit_va
"`xml_digit(+Char)` (quote.c)."
function pl_xml_digit_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _sgml_char_test(ld, PL__t0, xml_digit)
end

# PORT: quote.c pl_xml_extender as pl_xml_extender_va
"`xml_extender(+Char)` (quote.c)."
function pl_xml_extender_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return _sgml_char_test(ld, PL__t0, xml_extender)
end

# PORT: quote.c install_xml_quote as sgml_quote_extension
# DIVERGES: a table; the `ATOM_*` it creates are made where they are compared.
"quote.c's registration table (`install_xml_quote`'s `PL_register_foreign` calls)."
const sgml_quote_extension = (
    PL_extension("xml_quote_attribute", 3, pl_xml_quote_attribute_va, PL_FA_VARARGS),
    PL_extension("xml_quote_cdata", 3, pl_xml_quote_cdata_va, PL_FA_VARARGS),
    PL_extension("xml_name", 2, pl_xml_name_va, PL_FA_VARARGS),
    PL_extension("xml_basechar", 1, pl_xml_basechar_va, PL_FA_VARARGS),
    PL_extension("xml_ideographic", 1, pl_xml_ideographic_va, PL_FA_VARARGS),
    PL_extension("xml_combining_char", 1, pl_xml_combining_char_va, PL_FA_VARARGS),
    PL_extension("xml_digit", 1, pl_xml_digit_va, PL_FA_VARARGS),
    PL_extension("xml_extender", 1, pl_xml_extender_va, PL_FA_VARARGS),
    PL_extension("iri_xml_namespace", 3, pl_iri_xml_namespace3_va, PL_FA_VARARGS),
    PL_extension("iri_xml_namespace", 2, pl_iri_xml_namespace2_va, PL_FA_VARARGS)
)
