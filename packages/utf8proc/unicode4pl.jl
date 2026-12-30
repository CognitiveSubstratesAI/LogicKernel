# UPSTREAM: swipl-devel packages/utf8proc/unicode4pl.c @ a110320c7181
# CLASS: code
# COPYRIGHT: Copyright (c)  2010-2026, VU University, Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13UTF8: all of unicode4pl.c, in its order. The C library is libutf8proc; here it is the copy that Julia's own runtime carries
# (utf8proc 2.11.3, Unicode 17.0.0): the `utf8proc_*` symbols of libjulia-internal, the ones `Base.Unicode` calls. So every
# `HAVE_UTF8PROC_*` of the package's configure step is true. The `UTF8PROC_*` constants below are those of utf8proc.h.
# DIVERGES (named once here, cited by the functions):
# (1) the engine is an argument (`ld`, `gd`); (2) bound at `_EXT_UNICODE4PL_FIRST + k` (src/pl-ext.jl); (3) the atoms that
# `install` and `unify_symbol` keep are made where they are used (the atom table answers the same atom); (4) the value maps are
# tuples of `code => name` and are searched by the code; a code that the table does not list fails.

# No upstream twin: utf8proc.h's `utf8proc_property_t`, the fields unicode4pl.c reads and the ones between them; the bit fields of the
# 2.11 layout are the two words `comb` and `flags`.
"The property record of one code point (utf8proc.h)."
struct utf8proc_property_t
    category::Int16
    combining_class::Int16
    bidi_class::Int16
    decomp_type::Int16
    decomp_seqindex::UInt16
    casefold_seqindex::UInt16
    uppercase_seqindex::UInt16
    lowercase_seqindex::UInt16
    titlecase_seqindex::UInt16
    comb::UInt16            # comb_index:10, comb_length:5, comb_issecond:1
    flags::UInt16           # bidi_mirrored:1, comp_exclusion:1, ignorable:1, control_boundary:1, charwidth:2, ambiguous_width:1, pad:1, boundclass:6, indic_conjunct_break:2
end

# ORIGINAL: utf8proc.h's function `utf8proc_get_property`; the record is copied out of the library's static table.
"The property record of the code point `uc` (utf8proc)."
function utf8proc_get_property(uc::Int32)::utf8proc_property_t
    p = ccall(:utf8proc_get_property, Ptr{utf8proc_property_t}, (Int32,), uc)
    return unsafe_load(p)
end

# utf8proc.h's option bits
const UTF8PROC_STABLE = 1 << 1
const UTF8PROC_COMPAT = 1 << 2
const UTF8PROC_COMPOSE = 1 << 3
const UTF8PROC_DECOMPOSE = 1 << 4
const UTF8PROC_IGNORE = 1 << 5
const UTF8PROC_REJECTNA = 1 << 6
const UTF8PROC_NLF2LS = 1 << 7
const UTF8PROC_NLF2PS = 1 << 8
const UTF8PROC_NLF2LF = UTF8PROC_NLF2LS | UTF8PROC_NLF2PS
const UTF8PROC_STRIPCC = 1 << 9
const UTF8PROC_CASEFOLD = 1 << 10
const UTF8PROC_CHARBOUND = 1 << 11
const UTF8PROC_LUMP = 1 << 12
const UTF8PROC_STRIPMARK = 1 << 13
# utf8proc.h's error codes
const UTF8PROC_ERROR_NOMEM = -1
const UTF8PROC_ERROR_OVERFLOW = -2
const UTF8PROC_ERROR_INVALIDUTF8 = -3
const UTF8PROC_ERROR_NOTASSIGNED = -4
const UTF8PROC_ERROR_INVALIDOPTS = -5
const UTF8PROC_CATEGORY_CN = 0

# PORT: unicode4pl.c pmap
# DIVERGES: (3), (4); no cached atom.
"One entry of a value map: the utf8proc value and its C name (unicode4pl.c)."
struct pmap
    code::Int
    name::String
end

# ORIGINAL: the `CAT(n)`, `BIDI(n)`, ... macros: a map from the names in the order of their codes, starting at `first`.
"The `pmap` entries of `names`, coded from `first` up."
_pmaps(first::Int, names::NTuple{N, String}) where {N} =
    ntuple(i -> pmap(first + i - 1, names[i]), Val(N))

# PORT: unicode4pl.c category_map
const category_map = _pmaps(
    1,
    (
        "LU", "LL", "LT", "LM", "LO", "MN", "MC", "ME", "ND", "NL", "NO", "PC", "PD", "PS",
        "PE", "PI", "PF", "PO", "SM", "SC", "SK",
        "SO", "ZS", "ZL", "ZP", "CC", "CF", "CS", "CO")
)
# `CAT(CN)` is last in the list and has code 0
# PORT: unicode4pl.c bidi_map
# SYNC: 10.1.21 8fca2af
const bidi_map = _pmaps(
    1,
    (
        "L", "LRE", "LRO", "R", "AL", "RLE", "RLO", "PDF", "EN", "ES", "ET", "AN", "CS",
        "NSM", "BN", "B", "S", "WS", "ON",
        "LRI", "RLI", "FSI", "PDI")
)
# PORT: unicode4pl.c decomp_map
const decomp_map = _pmaps(
    1,
    (
        "FONT", "NOBREAK", "INITIAL", "MEDIAL", "FINAL", "ISOLATED", "CIRCLE", "SUPER",
        "SUB", "VERTICAL", "WIDE", "NARROW", "SMALL",
        "SQUARE", "FRACTION", "COMPAT")
)
# PORT: unicode4pl.c boundclass_map
const boundclass_map = _pmaps(
    0,
    (
        "START", "OTHER", "CR", "LF", "CONTROL", "EXTEND", "L", "V", "T", "LV", "LVT",
        "REGIONAL_INDICATOR", "SPACINGMARK", "PREPEND",
        "ZWJ", "E_BASE", "E_MODIFIER", "GLUE_AFTER_ZWJ", "E_BASE_GAZ",
        "EXTENDED_PICTOGRAPHIC", "E_ZWG")
)
# PORT: unicode4pl.c indic_conjunct_break_map
const indic_conjunct_break_map = _pmaps(0, ("NONE", "LINKER", "CONSONANT", "EXTEND"))

# PORT: unicode4pl.c unify_symbol
# (SYNC: 10.1.21 8fca2af changes the search of the table, which is `findfirst` here)
# DIVERGES: (1), (3), (4). `UNIFY_SYMBOL(t, c, map)` is the call with the map itself.
"Unify `arg` with the atom of the value `code` of `map`; a category also matches its first letter (unicode4pl.c)."
function unify_symbol(
    ld::PL_local_data{T}, arg::term_t, code::Int, map::NTuple{N, pmap}
)::Bool where {T, N}
    code == 0 && map !== indic_conjunct_break_map && return false
    i = findfirst(m -> m.code == code, map)
    i === nothing && return false
    name = map[i].name

    s = if map === category_map
        UInt8[UInt8(name[1]), UInt8(lowercase(name[2]))]
    else
        Vector{UInt8}(lowercase(name))
    end

    PL_unify_atom_chars(ld, arg, s) && return true

    if map === category_map
        a = PL_get_atom_nchars(ld, arg)
        a !== nothing && a[1] == 1 && UInt8(name[1]) == a[2][1] && return true
    end

    return false
end

# PORT: unicode4pl.c unicode_property as pl_unicode_property3_va
# DIVERGES: (1), (3).
"'\$unicode_property'(+Code, ?Property, +Quiet): one property of a code point (unicode4pl.c)."
function pl_unicode_property3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    code = PL__t0
    property = PL__t0 + 1
    silent = PL__t0 + 2
    arg = PL_new_term_ref(ld)

    quiet = PL_get_bool_ex(ld, silent)
    quiet === nothing && return FFALSE

    u = PL_get_integer(ld, code)
    if u === nothing
        ws = PL_get_wchars(ld, code, UInt32(CVT_ATOM))
        if ws !== nothing && length(ws) == 1
            u = Int(ws[1])
        else
            PL_type_error(ld, "code", code)
            return FFALSE
        end
    end

    if u < 0 || u > 0x10FFFF
        PL_domain_error(ld, "code", code)
        return FFALSE
    end
    uc = Int32(u)

    p = utf8proc_get_property(uc)
    p.category == 0 && return FFALSE

    na = PL_get_name_arity(ld, property)
    if na === nothing || na[2] != 1
        PL_type_error(ld, "compound", property)
        return FFALSE
    end
    _PL_get_arg(ld, 1, property, arg)
    pname = sym_key(na[1])
    is_name = (s::Symbol) -> pname == sym_key(mk_sym(T, s))

    ok = false
    if is_name(:category)
        ok = unify_symbol(ld, arg, Int(p.category), category_map)
    elseif is_name(:combining_class)
        ok = PL_unify_integer(ld, arg, Int(p.combining_class))
    elseif is_name(:bidi_class)
        ok = unify_symbol(ld, arg, Int(p.bidi_class), bidi_map)
    elseif is_name(:bidi_mirrored)
        ok = PL_unify_bool(ld, arg, (p.flags & 0x0001) != 0)
    elseif is_name(:decomp_type)
        ok = unify_symbol(ld, arg, Int(p.decomp_type), decomp_map)
    elseif is_name(:ignorable)
        ok = PL_unify_bool(ld, arg, (p.flags & 0x0004) != 0)
    elseif is_name(:boundclass)
        ok = unify_symbol(ld, arg, Int((p.flags >> 8) & 0x003f), boundclass_map)
    elseif is_name(:width)
        ok = PL_unify_integer(ld, arg, Int((p.flags >> 4) & 0x0003))
    elseif is_name(:ambiguous_width)
        ok = PL_unify_bool(ld, arg, (p.flags & 0x0040) != 0)
    elseif is_name(:indic_conjunct_break)
        ok = unify_symbol(ld, arg, Int(p.flags >> 14), indic_conjunct_break_map)
    elseif is_name(:uppercase)
        m = ccall(:utf8proc_toupper, Int32, (Int32,), uc)
        ok = m != uc && PL_unify_integer(ld, arg, Int(m))
    elseif is_name(:lowercase)
        m = ccall(:utf8proc_tolower, Int32, (Int32,), uc)
        ok = m != uc && PL_unify_integer(ld, arg, Int(m))
    elseif is_name(:titlecase)
        m = ccall(:utf8proc_totitle, Int32, (Int32,), uc)
        ok = m != uc && PL_unify_integer(ld, arg, Int(m))
    elseif !quiet
        PL_domain_error(ld, "unicode_property", property)
    end
    return ok ? FTRUE : FFALSE
end

#                    ******************************
#                    *           MAPPING          *
#                    ******************************

# PORT: unicode4pl.c map_options
const map_options = (
    PL_option_t(:stable, OPT_BOOL), PL_option_t(:compat, OPT_BOOL),
    PL_option_t(:compose, OPT_BOOL),
    PL_option_t(:decompose, OPT_BOOL), PL_option_t(:ignore, OPT_BOOL),
    PL_option_t(:rejectna, OPT_BOOL),
    PL_option_t(:nlf2ls, OPT_BOOL), PL_option_t(:nlf2ps, OPT_BOOL),
    PL_option_t(:nlf2lf, OPT_BOOL),
    PL_option_t(:stripcc, OPT_BOOL), PL_option_t(:casefold, OPT_BOOL),
    PL_option_t(:charbound, OPT_BOOL),
    PL_option_t(:lump, OPT_BOOL), PL_option_t(:stripmark, OPT_BOOL)
)

# ORIGINAL: the bit of each entry of `map_options`, in its order (the `if ( stable ) m |= UTF8PROC_STABLE;` chain).
const map_option_bits = (
    UTF8PROC_STABLE, UTF8PROC_COMPAT, UTF8PROC_COMPOSE, UTF8PROC_DECOMPOSE, UTF8PROC_IGNORE,
    UTF8PROC_REJECTNA,
    UTF8PROC_NLF2LS, UTF8PROC_NLF2PS, UTF8PROC_NLF2LF, UTF8PROC_STRIPCC, UTF8PROC_CASEFOLD,
    UTF8PROC_CHARBOUND,
    UTF8PROC_LUMP, UTF8PROC_STRIPMARK
)

# PORT: unicode4pl.c get_map_mask
# DIVERGES: returns the mask, or `nothing` where upstream returns false.
"The utf8proc option mask of `t`: an integer, or an option list (unicode4pl.c)."
function get_map_mask(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    mask = PL_get_integer(ld, t)
    mask === nothing || return mask

    values = PL_scan_options(ld, t, OPT_UNKNOWN_ERROR, "unicode_mapping", map_options)
    values === nothing && return nothing

    m = 0
    for (k, bit) in enumerate(map_option_bits)
        values[k] === true && (m |= bit)
    end
    return m
end

# ORIGINAL: the call of `utf8proc_map` and the `free` of its result; `(length or error code, bytes)`.
"`utf8proc_map` of `utf8` with the option mask `mask`."
function _utf8proc_map(utf8::Vector{UInt8}, mask::Int)::Tuple{Int, Vector{UInt8}}
    src = push!(copy(utf8), 0x00)          # NUL terminated, for the NULLTERM bit of an integer mask
    dst = Ref{Ptr{UInt8}}(C_NULL)
    n = ccall(
        :utf8proc_map,
        Cssize_t,
        (Ptr{UInt8}, Cssize_t, Ref{Ptr{UInt8}}, Cint),
        src,
        length(utf8),
        dst,
        mask % Cint
    )
    out = UInt8[]
    if dst[] != C_NULL
        n > 0 && (out = copy(unsafe_wrap(Array, dst[], n)))
        Libc.free(dst[])
    end
    return (Int(n), out)
end

# PORT: unicode4pl.c unicode_map as pl_unicode_map3_va
# SYNC: 10.1.21 8fca2af
# DIVERGES: (1).
"unicode_map(+In, -Out, +Options): map the text `In` with utf8proc (unicode4pl.c)."
function pl_unicode_map3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    inp = PL__t0
    out = PL__t0 + 1
    options = PL__t0 + 2

    mask = get_map_mask(ld, options)
    mask === nothing && return FFALSE
    r = PL_get_nchars(
        ld, inp, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | REP_UTF8)
    )
    r === nothing && return FFALSE
    len_in = r[1]
    utf8_in = r[2][1:len_in]
    if len_in == 0                          # empty atom
        return PL_unify_chars(ld, out, Int(PL_ATOM), 0, utf8_in) ? FTRUE : FFALSE
    end

    len_out, utf8_out = _utf8proc_map(utf8_in, mask)
    if len_out >= 0                         # 0: e.g., all input is ignored
        rc = PL_unify_chars(ld, out, Int(PL_ATOM | REP_UTF8), len_out, utf8_out)
        return rc ? FTRUE : FFALSE
    end
    if len_out == UTF8PROC_ERROR_NOMEM
        PL_resource_error(ld, "memory")
    elseif len_out == UTF8PROC_ERROR_OVERFLOW
        PL_resource_error(ld, "string_length")
    elseif len_out == UTF8PROC_ERROR_INVALIDUTF8 || len_out == UTF8PROC_ERROR_NOTASSIGNED
        PL_domain_error(ld, "unicode_string", inp)
    elseif len_out == UTF8PROC_ERROR_INVALIDOPTS
        PL_domain_error(ld, "unicode_map_options", options)
    else
        PL_domain_error(ld, "unicode_string", inp)
    end
    return FFALSE
end

# PORT: unicode4pl.c unicode_option_mask as pl_unicode_option_mask2_va
# DIVERGES: (1).
"unicode_option_mask(+Options, -Mask) (unicode4pl.c)."
function pl_unicode_option_mask2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    mask = get_map_mask(ld, PL__t0)
    mask === nothing && return FFALSE
    return PL_unify_integer(ld, PL__t0 + 1, mask) ? FTRUE : FFALSE
end

#                    ******************************
#                    *          GRAPHEMES         *
#                    ******************************

# PORT: unicode4pl.c text_to_graphemes
# DIVERGES: (1); `utf8` is the byte vector.
"Forward mode: each grapheme cluster of `utf8` as an element of the list `graphemes` (unicode4pl.c)."
function text_to_graphemes(
    ld::PL_local_data{T}, utf8::Vector{UInt8}, graphemes::term_t, out_type::Int
)::Bool where {T}
    len = length(utf8)
    tail = PL_copy_term_ref(ld, graphemes)
    head = PL_new_term_ref(ld)
    s = 0
    cluster_start = 0
    prev_cp = Int32(0)
    state = Ref{Int32}(0)
    first = true
    cp = Ref{Int32}(0)

    while s < len
        r = GC.@preserve utf8 ccall(
            :utf8proc_iterate, Cssize_t, (Ptr{UInt8}, Cssize_t, Ref{Int32}),
            pointer(utf8) + s, len - s, cp)
        if r < 0
            PL_domain_error(ld, "utf8_string", graphemes)
            return false
        end

        if !first && ccall(
            :utf8proc_grapheme_break_stateful,
            Bool,
            (Int32, Int32, Ref{Int32}),
            prev_cp,
            cp[],
            state
        )
            clen = s - cluster_start
            (
                PL_unify_list(ld, tail, head, tail) &&
                PL_unify_chars(
                    ld, head, out_type | Int(REP_UTF8), clen, utf8[(cluster_start + 1):s]
                )
            ) || return false
            cluster_start = s
        end

        prev_cp = cp[]
        s += r
        first = false
    end

    if cluster_start < len
        clen = len - cluster_start
        (
            PL_unify_list(ld, tail, head, tail) &&
            PL_unify_chars(
                ld, head, out_type | Int(REP_UTF8), clen, utf8[(cluster_start + 1):len]
            )
        ) || return false
    end

    return PL_unify_nil(ld, tail)
end

# PORT: unicode4pl.c graphemes_to_text
# DIVERGES: (1); the buffer is a Julia vector.
"Reverse mode: the elements of the list `graphemes`, concatenated, as `text` (unicode4pl.c)."
function graphemes_to_text(
    ld::PL_local_data{T}, text::term_t, graphemes::term_t, out_type::Int
)::Bool where {T}
    tail = PL_copy_term_ref(ld, graphemes)
    head = PL_new_term_ref(ld)
    buf = UInt8[]
    rc = true

    while rc && PL_get_list(ld, tail, head, tail)
        r = PL_get_nchars(
            ld, head, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | REP_UTF8 | CVT_EXCEPTION)
        )
        if r === nothing
            rc = false
            break
        end
        append!(buf, view(r[2], 1:r[1]))
    end

    if rc && !PL_get_nil_ex(ld, tail)
        rc = false
    end

    if rc
        rc = PL_unify_chars(ld, text, out_type | Int(REP_UTF8), length(buf), buf)
    end

    return rc
end

# PORT: unicode4pl.c text_graphemes
# DIVERGES: (1).
"Split `text` into graphemes, or join `graphemes` when `text` is no atom or string (unicode4pl.c)."
function text_graphemes(
    ld::PL_local_data{T}, text::term_t, graphemes::term_t, out_type::Int
)::Bool where {T}
    r = PL_get_nchars(ld, text, UInt32(CVT_ATOM | CVT_STRING | REP_UTF8 | BUF_STACK))
    r === nothing || return text_to_graphemes(ld, r[2][1:r[1]], graphemes, out_type)

    return graphemes_to_text(ld, text, graphemes, out_type)
end

# PORT: unicode4pl.c pl_atom_graphemes as pl_atom_graphemes2_va
"atom_graphemes(?Atom, ?Graphemes) (unicode4pl.c)."
function pl_atom_graphemes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return text_graphemes(ld, PL__t0, PL__t0 + 1, Int(PL_ATOM)) ? FTRUE : FFALSE
end

# PORT: unicode4pl.c pl_string_graphemes as pl_string_graphemes2_va
"string_graphemes(?String, ?Graphemes) (unicode4pl.c)."
function pl_string_graphemes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return text_graphemes(ld, PL__t0, PL__t0 + 1, Int(PL_STRING)) ? FTRUE : FFALSE
end

#                    ******************************
#                    *    VERSION AND VALIDITY    *
#                    ******************************

# PORT: unicode4pl.c unicode_version as pl_unicode_version1_va
# DIVERGES: (1).
"unicode_version(-Version): the Unicode version of the bound utf8proc (unicode4pl.c)."
function pl_unicode_version1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    v = unsafe_string(ccall(:utf8proc_unicode_version, Cstring, ()))
    return PL_unify_atom_chars(ld, PL__t0, Vector{UInt8}(v)) ? FTRUE : FFALSE
end

# PORT: unicode4pl.c unicode_codepoint_valid as pl_unicode_codepoint_valid1_va
# DIVERGES: (1).
"unicode_codepoint_valid(+Code): a code point with an assigned category (unicode4pl.c)."
function pl_unicode_codepoint_valid1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    u = PL_get_integer(ld, PL__t0)
    if u === nothing
        PL_type_error(ld, "integer", PL__t0)
        return FFALSE
    end
    uc = Int32(u)

    ccall(:utf8proc_codepoint_valid, Bool, (Int32,), uc) || return FFALSE

    p = utf8proc_get_property(uc)
    return p.category != UTF8PROC_CATEGORY_CN ? FTRUE : FFALSE
end

#                    ******************************
#                    *        INSTALLATION        *
#                    ******************************

# ORIGINAL: the `PL_register_foreign` calls of `install_unicode4pl`, as a table.
const unicode4pl_extension = (
    PL_extension("\$unicode_property", 3, pl_unicode_property3_va, PL_FA_VARARGS),
    PL_extension("unicode_map", 3, pl_unicode_map3_va, PL_FA_VARARGS),
    PL_extension("unicode_option_mask", 2, pl_unicode_option_mask2_va, PL_FA_VARARGS),
    PL_extension("atom_graphemes", 2, pl_atom_graphemes2_va, PL_FA_VARARGS),
    PL_extension("string_graphemes", 2, pl_string_graphemes2_va, PL_FA_VARARGS),
    PL_extension("unicode_version", 1, pl_unicode_version1_va, PL_FA_VARARGS),
    PL_extension(
        "unicode_codepoint_valid", 1, pl_unicode_codepoint_valid1_va, PL_FA_VARARGS
    )
)

# PORT: unicode4pl.c utf8proc_normalize_cb
# The kernel has one hook type: the hook is its `_normalize_hook` (src/pl-atom.jl), NFC of the same library (utf8proc,
# `STABLE|COMPOSE`), which returns a new string where the C writes into `out` and answers -1 on an error.
const utf8proc_normalize_cb = _normalize_hook

# PORT: unicode4pl.c install_unicode4pl
# (SYNC: 10.1.21 2e5d937, e6db83e: `utf8proc_normalize_cb` may give a text longer than its input; `_normalize_hook` returns a
# new string, so its length was never bounded by the input's)
# DIVERGES: (2), (3).
# C's static `old_hook` is a field of the database's atom table (`unicode4pl_old_hook`).
"Register the predicates of unicode4pl.c in the module `m`, and the atom normalisation hook."
function install_unicode4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(unicode4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_UNICODE4PL_FIRST + k, e.flags
        )
    end
    gd.atoms.unicode4pl_old_hook = PL_atom_normalize_hook(gd, ld, utf8proc_normalize_cb)
    return nothing
end

# PORT: unicode4pl.c uninstall_unicode4pl
# DIVERGES: the database and the engine are arguments; nothing unloads a static extension, so the kernel does not call it.
"Put back the atom normalisation hook that `install_unicode4pl` replaced (unicode4pl.c)."
function uninstall_unicode4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    PL_atom_normalize_hook(gd, ld, gd.atoms.unicode4pl_old_hook)
    return nothing
end
