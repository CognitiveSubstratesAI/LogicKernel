# UPSTREAM: swipl-devel src/os/pl-text.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-text.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-atom.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# TEXT (pl-text.c), since R1d: the text a term holds as `PL_get_text` takes it — an atom, a string,
# an integer or a rational, a code or character list — and a stream that reads it (`Sopen_text`):
# what `term_to_atom/2`, `term_string/2` and `atom_to_term/3` read a term from; since T1 (R2) also
# unifying a term with a text (`PL_unify_text`, `PL_unify_text_range`), comparing (`PL_cmp_text`),
# concatenating (`PL_concat_text`), and `CVT_VARNOFAIL`, for atom_length/2, the `x_chars` family and
# atom_concat/3 (src/pl-prims.jl); since TEXTGAP1 also `PL_promote_text`, `PL_demote_text` and
# `textToString`; since LEFTROWS20 `PL_unify_text_units` and `PL_text_unit_offset`; since OS2
# `utf16_text_length` and `wctobuffer`. No code yet: the rest of pl-text.c (`PL_text_recode` is in
# src/pl-string.jl; `PL_free_text`: Julia's GC owns the bytes).
# `ENC_ANSI` texts are read and written through the process locale (`_ansi_code_points`, `wctobuffer`).

# `PL_chars_t` (pl-text.h) is defined in src/pl-fli.jl, the first file in the include order whose signatures name it.

# PORT: pl-text.h PL_init_text
# DIVERGES: a function returning the text (upstream's macro initialises the `PL_chars_t` it is given).
"A text not yet set: no bytes, `ENC_UNKNOWN` (pl-text.h `PL_init_text`)."
PL_init_text()::PL_chars_t = PL_chars_t(UInt8[], 0, ENC_UNKNOWN, false, PL_CHARS_LOCAL)

# PORT: pl-text.h get_text_t
# DIVERGES: an `Int` (the enum's three values are the constants below).
"The type of `PL_get_text`'s result classification (pl-text.h `get_text_t`)."
const get_text_t = Int
"`PL_get_text`'s result: no text, and an exception raised if `CVT_EXCEPTION` asked for one (pl-text.h)."
const GT_FALSE = 0
"`PL_get_text`'s result: the text is set (pl-text.h)."
const GT_TRUE = 1
"`PL_get_text`'s result under `CVT_VARNOFAIL`: the term is a variable, no text and no error (pl-text.h)."
const GT_ISVAR = 2

# ORIGINAL (T1): upstream's `get_text_t` as a function of what the kernel's `PL_get_text` returns.
"`GT_FALSE`, `GT_TRUE` or `GT_ISVAR` for the result `r` of `PL_get_text`."
function get_text_status(r::Union{Nothing, PL_chars_t})::Int
    r === nothing && return GT_FALSE
    return r.encoding === ENC_UNKNOWN ? GT_ISVAR : GT_TRUE
end

# ORIGINAL: the `case_write` branch of pl-text.c `PL_get_text` (the `CVT_WRITE`, `CVT_WRITEQ` and
# `CVT_WRITE_CANONICAL` conversions) as a function of its own, a `try` cannot hold `@goto`'s label.
# DIVERGES: the numbervars frame is ended on an `NV_ERROR`, where upstream's `goto error` leaves it open; a UTF-8 text
# (`REP_UTF8`) is not marked canonical and its length is in characters, as every UTF-8 `PL_chars_t` here.
"The text the term `l` is written as under `flags`' `CVT_WRITE*` (write, writeq or write_canonical's), or `nothing`."
function _get_text_write(
    ld::PL_local_data{T}, l::term_t, flags::UInt32
)::Union{Nothing, PL_chars_t} where {T}
    gd = _query_gd(ld)
    wflags = if (flags & CVT_WRITEQ) != 0
        PL_WRT_QUOTED | PL_WRT_NUMBERVARS
    elseif (flags & CVT_WRITE_CANONICAL) != 0
        PL_WRT_QUOTED | PL_WRT_QUOTE_NON_ASCII | PL_WRT_IGNOREOPS | PL_WRT_VARNAMES |
        PL_WRT_NODOTINATOM | PL_WRT_BRACETERMS
    else
        PL_WRT_NUMBERVARS
    end

    encodings = (flags & REP_UTF8) != 0 ? [ENC_UTF8] : [ENC_ISO_LATIN_1, ENC_WCHAR]
    result = nothing
    savedf = BEGIN_NUMBERVARS(ld, true)
    try
        options = nv_options{T}(
            mk_sym(T, Symbol("\$VAR")),                 # FUNCTOR_isovar1
            0, AV_SKIP,
            is_acyclic_cells(ld, -(l + 1)) ? 1 : 0,      # PL_is_acyclic(l)
            false
        )
        if numberVars(ld, l, options, 0) != NV_ERROR
            for enc in encodings
                bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
                size = Ref(0)
                fd = Sopenmem(ld, bufp, size, "w")
                fd === nothing && error("PL_get_text: Sopenmem")
                fd.encoding = enc
                # (inference barrier, docs/architecture.md "The recursive group")
                if Base.invokelatest(PL_write_term, gd, ld, fd, l, 1200, wflags)::Bool &&
                    Sputcode(0, fd) >= 0 &&                 # Sputcode(EOS, fd)
                    Sflush(fd) >= 0
                    unit = enc === ENC_WCHAR ? 4 : 1        # sizeof(pl_wchar_t)
                    len = size[] ÷ unit - 1                 # without the EOS
                    bytes = (bufp[]::Vector{UInt8})[1:(len * unit)]
                    enc === ENC_UTF8 && (len = length(String(copy(bytes))))
                    result = PL_chars_t(bytes, len, enc, enc !== ENC_UTF8)
                    result.storage =                    # r == text->buf ? PL_CHARS_LOCAL : PL_CHARS_MALLOC
                        if _c_text_size(result) <= PL_CHARS_BUFSIZE
                            PL_CHARS_LOCAL
                        else
                            PL_CHARS_MALLOC
                        end
                    Sclose(fd, ld)
                    break
                end
                Sclose(fd, ld)
                enc === ENC_ISO_LATIN_1 && PL_clear_exception(ld)   # a character it cannot hold: again as ENC_WCHAR
            end
        end
    finally
        END_NUMBERVARS(ld, true, savedf)
    end
    return result
end

# PORT: SWI-Prolog.h PL_STRINGS_MARK
# DIVERGES: a function returning the mark (upstream's macro opens a block with it); as upstream, an error that unwinds past the
# release leaves the entries to the frame's exit.
"The mark `PL_STRINGS_RELEASE` takes the string buffers back to (SWI-Prolog.h)."
PL_STRINGS_MARK(ld::PL_local_data)::Int = PL_mark_string_buffers(ld.fli)

# PORT: SWI-Prolog.h PL_STRINGS_RELEASE
"Release the string buffers taken since `mark` (SWI-Prolog.h)."
PL_STRINGS_RELEASE(ld::PL_local_data, mark::Int)::Nothing =
    PL_release_string_buffers_from_mark(ld.fli, mark)

# PORT: pl-text.h PL_STRINGS_MARK_IF_MALLOC
# DIVERGES: a function; -1 is "no mark" (upstream's macro leaves the variable unset).
"`PL_STRINGS_MARK(ld)` if `flags` has `BUF_MALLOC`, else -1 (pl-text.h)."
PL_STRINGS_MARK_IF_MALLOC(ld::PL_local_data, flags::Integer)::Int =
    (flags & BUF_MALLOC) != 0 ? PL_STRINGS_MARK(ld) : -1

# PORT: pl-text.h PL_STRINGS_RELEASE_IF_MALLOC
"Release the string buffers taken since the `mark` of `PL_STRINGS_MARK_IF_MALLOC`, if it made one (pl-text.h)."
PL_STRINGS_RELEASE_IF_MALLOC(ld::PL_local_data, mark::Int)::Nothing =
    mark < 0 ? nothing : PL_STRINGS_RELEASE(ld, mark)

# PORT: pl-text.c PL_get_text
# DIVERGES: returns the text, or `nothing` where upstream returns false (the error raised under
# `CVT_EXCEPTION`, as upstream); an atom's or a string's text is its UTF-8 (see `PL_chars_t`); a
# float's text is `format_float`'s (since R1e's floats). On the WORDS (`valHandle(l)`,
# `_deref_loc`; f3b-5a): the tests on `w` read a leaf — an atom word's symbol, a value word's entry,
# no export — and a cell or a compound has none (`nothing`: it reaches only the list and the error
# paths). `get_text_t` is the result's shape (`GT_FALSE`: `nothing`; `GT_TRUE`: the text; `GT_ISVAR`,
# only under `CVT_VARNOFAIL` (T1): a text still in its `PL_init_text` state, `encoding ===
# ENC_UNKNOWN`, which is what upstream leaves of `text` — `get_text_status` reads the three apart).
# The string buffers `findBuffer(BUF_STACK)` are taken where upstream takes them (S13BUFRING; the bytes: src/os/pl-buffer.jl). The
# write conversions (`CVT_WRITE`, `CVT_WRITEQ`, `CVT_WRITE_CANONICAL`) are `_get_text_write` (WR2).
"""
The text term reference `l` holds, as `flags` (`CVT_*`) allow it (pl-text.c): an atom, a string,
an integer or a rational (`CVT_XINTEGER`: hexadecimal), a code or character list, the name of an
unbound variable (`CVT_VARIABLE`); `nothing` when
it holds none of them, raising the error under `CVT_EXCEPTION`.
"""
function PL_get_text(
    ld::PL_local_data{T}, l::term_t, flags::UInt32
)::Union{Nothing, PL_chars_t} where {T}
    k, x, _ = _deref_loc(ld, -(l + 1))                      # word w = valHandle(l)
    w = if k == DU_WORD                                     # (f3b-5a: the leaf the tests read —
        isAtomW(x) ? _atom_value(ld, x) : nothing           # an atom's symbol; a compound has none
    elseif k == DU_VALUE
        _value_term(ld, x)                                  # a value's entry, no export
    else
        nothing                                             # an unbound cell: none)
    end
    nil = k == DU_WORD && x == ld.atom_nil_w                # isNil(w)

    if w !== nothing && (flags & CVT_ATOM) != 0 && isAtom(w)
        nil && (flags & CVT_LIST) != 0 && @goto case_list
        isTextAtom(w) || @goto maybe_write          # get_atom_text(): a text atom's
        s = sym_text(w)
        return PL_chars_t(Vector{UInt8}(codeunits(s)), length(s), ENC_UTF8, false)
    elseif w !== nothing && (flags & CVT_STRING) != 0 && isString(w)
        s = string_value(w)                         # get_string_text()
        text = PL_chars_t(
            Vector{UInt8}(codeunits(s)), length(s), ENC_UTF8, false, PL_CHARS_PROLOG_STACK
        )
        PL_from_stack_text(ld, text, flags) || return nothing       # no memory
        return text
    elseif w !== nothing && (
        ((flags & CVT_RATIONAL) != 0 && isRational(w)) ||
        ((flags & CVT_INTEGER) != 0 && isInteger(w))
    )
        n = _number_alloc!(ld)                      # number n: of the pool, no BigInt made
        base = (flags & CVT_XINTEGER) == CVT_XINTEGER ? 16 : 10
        get_number(w, n)                            # PL_get_number(l, &n)
        storage = PL_CHARS_LOCAL                    # text->text.t = text->buf
        if n.type === V_MPZ || n.type === V_MPQ
            findBuffer(ld, BUF_STACK)               # Buffer b = findBuffer(BUF_STACK)
            storage = PL_CHARS_STACK
        end
        s = if n.type === V_INTEGER
            string(n.i; base=base)                  # i64toa()
        elseif n.type === V_MPZ
            string(n.mpz; base=base)                # mpz_get_str()
        elseif n.type === V_MPQ
            string(numerator(n.mpq); base=base) * "r" * string(denominator(n.mpq); base=base)
        else
            error("PL_get_text: not an integer or a rational")      # assert(0)
        end
        _number_free!(ld, 1)                        # clearNumber(&n)
        return PL_chars_t(
            Vector{UInt8}(codeunits(s)), length(s), ENC_ISO_LATIN_1, true, storage
        )
    elseif w !== nothing && (flags & CVT_FLOAT) != 0 && isFloat(w)
        s = format_float(float_value(w), 3, 'e')    # format_float(text->buf, …, 3, 'e'): always fits
        return PL_chars_t(
            Vector{UInt8}(codeunits(s)), length(s), ENC_ISO_LATIN_1, true, PL_CHARS_LOCAL
        )
    elseif (flags & CVT_LIST) != 0
        @label case_list
        b, result = codes_or_chars_to_buffer(ld, l, BUF_STACK, false)
        if b !== nothing
            return PL_chars_t(b, length(b), ENC_ISO_LATIN_1, true, PL_CHARS_STACK)
        elseif result.status == CVT_wide
            b, result = codes_or_chars_to_buffer(ld, l, BUF_STACK, true)
            # upstream: ENC_WCHAR, canonical; here UTF-8, so NOT canonical (see `PL_chars_t`)
            b !== nothing && return PL_chars_t(
                b, length(String(copy(b))), ENC_UTF8, false, PL_CHARS_STACK
            )
        end
        (flags & (CVT_WRITE | CVT_WRITE_CANONICAL | CVT_WRITEQ)) != 0 && @goto case_write
        (flags & CVT_VARNOFAIL) != 0 && result.status == CVT_partial &&
            return PL_init_text()  # GT_ISVAR
        if (flags & CVT_EXCEPTION) != 0
            if result.status == CVT_partial
                PL_error(ld, ERR_INSTANTIATION)
                return nothing
            elseif result.status == CVT_nocode || result.status == CVT_nochar
                culprit = PL_new_term_ref(ld)
                culprit == 0 && return nothing
                c = result.culprit                          # its cell's position (`CVT_result`)
                c == 0 && error("PL_get_text: no culprit")  # set with the status
                _slot_from_cell!(ld, culprit + 1, c)        # *valTermRef(culprit) = result.culprit
                type = result.status == CVT_nocode ? :character_code : :character
                PL_error(ld, ERR_TYPE, mk_sym(T, type), culprit)
                return nothing
            end
            # CVT_representation: codes_or_chars_to_buffer() never gives it; CVT_nolist: error
        end
        @goto error
    elseif (flags & CVT_VARIABLE) != 0 && k == DU_CELL          # isVar(w): no attributed variable
        s = varName(ld, l)                                      # varName(l, text->buf)
        return PL_chars_t(
            Vector{UInt8}(codeunits(s)), length(s), ENC_ISO_LATIN_1, true, PL_CHARS_LOCAL
        )
    elseif (flags & (CVT_WRITE | CVT_WRITE_CANONICAL | CVT_WRITEQ)) != 0
        @label case_write
        r = _get_text_write(ld, l, flags)
        r !== nothing && return r
        @goto error
    else
        @goto error
    end

    @label maybe_write
    (flags & (CVT_WRITE | CVT_WRITE_CANONICAL | CVT_WRITEQ)) != 0 && @goto case_write

    @label error
    (k == DU_CELL || k == DU_ATTVAR) && (flags & CVT_VARNOFAIL) != 0 &&
        return PL_init_text()                       # canBind(w): GT_ISVAR
    if (flags & CVT_EXCEPTION) != 0
        expected = if (flags & CVT_LIST) != 0 && (flags & (CVT_ATOM | CVT_NUMBER)) == 0
            :list                                   # List and/or string object
        elseif (flags & CVT_STRING) != 0
            :string
        elseif (flags & CVT_LIST) != 0
            :text
        elseif (flags & CVT_ATOM) != 0 && nil
            :atom                                   # [] \== '[]'
        elseif (flags & CVT_NUMBER) != 0
            :atomic
        else
            :atom
        end
        PL_error(ld, ERR_TYPE, mk_sym(T, expected), l)
    end
    return nothing
end

# PORT: pl-text.c Sopen_text
# DIVERGES: the stream reads the text's own bytes (`Sopen_string`), as upstream's does; `ld`, the calling engine,
# is an argument (upstream takes `LD` from its thread).
"A stream reading the text `txt`, in its encoding (pl-text.c); `nothing` for a mode other than `\"r\"`."
function Sopen_text(
    ld::PL_local_data, txt::PL_chars_t, mode::String
)::Union{Nothing, IOSTREAM}
    if mode != "r"
        Base.Libc.errno(EINVAL)
        return nothing
    end
    # an ENC_UTF8 text's `length` may count characters (`PL_chars_t`): its bytes are the whole vector
    size =
        txt.encoding === ENC_UTF8 ? length(txt.text) : bufsize_text(txt, txt.length)
    stream = Sopen_string(ld, txt.text, size, mode)
    stream === nothing && return nothing
    stream.encoding = txt.encoding
    return stream
end

# PORT: pl-text.h ERR_TEXT_INVALID_CODE_POINT
"`PL_canonicalise_text`'s error: a code point that is not Unicode (pl-text.h)."
const ERR_TEXT_INVALID_CODE_POINT = -5

# PORT: pl-text.h ERR_TEXT_ILLEGAL_UTF8
"A result of `PL_canonicalise_text`'s group: the bytes are not UTF-8 (pl-text.h)."
const ERR_TEXT_ILLEGAL_UTF8 = -1

# PORT: pl-text.h ERR_TEXT_ILLEGAL_MULTIBYTE_SEQUENCE
"`PL_canonicalise_text`'s error: bytes that are no character of the locale (pl-text.h)."
const ERR_TEXT_ILLEGAL_MULTIBYTE_SEQUENCE = -3

# ORIGINAL (S13MB1): the `mbrtowc` loop that the `ENC_ANSI` cases of pl-text.c (`PL_canonicalise_text`, `PL_text_recode`,
# `unify_text`) each write out; the bytes are fed one by one, the state keeping a partial sequence. For upstream's error the
# code of `PL_canonicalise_text` (af9e2e7e pl-text.c:1427-1430): `mbrtowc` gives -1 or 0 (a NUL byte), or the text ends inside
# a sequence (-2); the other two callers have one error for all.
"The wide characters of the first `n` bytes of `s` in the process locale, or the `ERR_TEXT_*` code of a sequence that is none."
function _ansi_code_points(s::Vector{UInt8}, n::Int)::Union{Int, Vector{Int}}
    ansi_locale_init()
    mbs = zeros(UInt8, MBSTATE_BYTES)                       # memset(&mbs, 0, sizeof(mbs))
    cps = Int[]
    partial = false
    for i in 1:n
        rc, wc = ansi_mbrtowc(s[i], mbs)
        (rc == -1 || rc == 0) && return ERR_TEXT_ILLEGAL_MULTIBYTE_SEQUENCE
        partial = rc == -2
        partial || push!(cps, wc)
    end
    return partial ? ERR_TEXT_INCOMPLETE_MULTIBYTE_SEQUENCE : cps
end

# PORT: pl-text.c PL_promote_text
# DIVERGES: no storage classes (`PL_CHARS_MALLOC`, `PL_CHARS_LOCAL`, the stack buffer): the promoted text is
# a new byte vector of native 4-byte `pl_wchar_t`s whatever the storage, the three upstream branches agree on
# the result. Every text that is not wide is widened byte by byte, as upstream. The bytes are the first
# `length` of the vector, except for an `ENC_UTF8` text, where they are the whole vector and `length` becomes
# their count: the kernel's `length` of such a text may hold characters (see `PL_chars_t`), upstream's holds
# bytes. Like upstream, `canonical` is left as it is.
"Widen a `text` that is not `ENC_WCHAR` to `ENC_WCHAR` in place, byte by byte (pl-text.c); true."
function PL_promote_text(text::PL_chars_t)::Bool
    if text.encoding !== ENC_WCHAR
        n = text.encoding === ENC_UTF8 ? length(text.text) : text.length
        units = UInt32[UInt32(c) for c in view(text.text, 1:n)]
        text.text = Vector{UInt8}(reinterpret(UInt8, units))
        text.length = n
        text.encoding = ENC_WCHAR
    end
    return true
end

# PORT: pl-text.c PL_promote_text
# DIVERGES: the form with the engine, `findBuffer`'s `GET_LD`: a text upstream holds as `pl_wchar_t` already (`_c_text_wide`) takes
# no string buffer, and a UTF-8 text of the kernel gives its characters, not its bytes.
"Make `text` `ENC_WCHAR` in place, in a string buffer unless it is malloced or fits the local one (pl-text.c); true."
function PL_promote_text(ld::PL_local_data, text::PL_chars_t)::Bool
    text.encoding === ENC_WCHAR && return true
    if !_c_text_wide(text)
        if text.storage == PL_CHARS_MALLOC ||
            (text.storage == PL_CHARS_LOCAL && (text.length + 1) * 4 < PL_CHARS_BUFSIZE)
            # upstream widens in a new malloced block, or in text->buf
        else
            findBuffer(ld, BUF_STACK)
            text.storage = PL_CHARS_STACK
        end
    end
    cps = UInt32.(_text_code_points(text))
    text.text = Vector{UInt8}(reinterpret(UInt8, cps))
    text.length = length(cps)
    text.encoding = ENC_WCHAR
    return true
end

# PORT: pl-text.c PL_demote_text
# DIVERGES: the form without `flags` (the one `PL_canonicalise_text` calls, `flags` 0): false with `text`
# untouched at the first unit above 0xff, no error raised; no storage classes (the result is a new byte
# vector, whatever the storage). `canonical` is set only on success, as upstream. Every text that is not
# `ENC_ISO_LATIN_1` is read as wide, as upstream; where its vector holds fewer than `length` units upstream
# reads past the buffer, here a `BoundsError`.
"Demote the `ENC_WCHAR` `text` to ISO Latin-1 in place; false if a code point is above 0xff (pl-text.c)."
function PL_demote_text(text::PL_chars_t)::Bool
    if text.encoding !== ENC_ISO_LATIN_1
        b = Vector{UInt8}(undef, text.length)
        for i in 0:(text.length - 1)
            c = _wchar_at(text, i)
            c > 0xff && return false                    # reperr
            b[i + 1] = UInt8(c)
        end
        text.text = b
        text.encoding = ENC_ISO_LATIN_1
    end
    text.canonical = true
    return true
end

# PORT: pl-text.c PL_demote_text
# DIVERGES: the form with `flags`: `representation_error(encoding)` under `CVT_EXCEPTION` where the text has a
# code point above 0xff (upstream's `reperr`); the conversion is the method without `flags`, above; a text that is neither malloced
# nor local takes a string buffer, given back on the error.
"Demote `text` as `PL_demote_text(text)` does, raising the representation error if `flags` has `CVT_EXCEPTION`."
function PL_demote_text(
    ld::PL_local_data{T}, text::PL_chars_t, flags::UInt32
)::Bool where {T}
    if text.encoding === ENC_ISO_LATIN_1 || text.storage == PL_CHARS_MALLOC ||
        text.storage == PL_CHARS_LOCAL
        PL_demote_text(text) && return true
    else
        b = findBuffer(ld, BUF_STACK)
        if PL_demote_text(text)
            text.storage = PL_CHARS_STACK
            return true
        end
        unfindBuffer(ld.fli, b, BUF_STACK)
    end
    (flags & CVT_EXCEPTION) != 0 && return text_representation_error(ld, ENC_ISO_LATIN_1)
    return false
end

# PORT: pl-text.c PL_canonicalise_text
# DIVERGES: an `ENC_WCHAR` text is its code points as native 4-byte `pl_wchar_t`s in `text.text`,
# as upstream's buffer is; the demotion of an all-Latin-1 wide text is `PL_demote_text(text)`.
# `default: assert(0)` (`ENC_ASCII`, `ENC_UNKNOWN`) is an `error`; `ENC_UTF16LE`/`BE` decode through `utf16_to_text`; as
# upstream that case leaves `canonical` unset, so a wide result is checked by the next call.
# With `ld` (`findBuffer`'s `GET_LD`) the demotion takes the string buffer upstream's takes; without it none is taken. The storage
# class moves as upstream's, except that of an `ENC_UTF8` text: the kernel's own (`PL_get_text`) is canonical upstream already.
"""
    PL_canonicalise_text(text, ld=nothing) -> true or ERR_TEXT_*

Recode `text` to a canonical encoding (pl-text.c): ISO Latin-1 when every code point is ≤ 0xFF,
else `ENC_WCHAR`.
"""
function PL_canonicalise_text(text::PL_chars_t, ld::L=nothing)::Int where {L}
    if !text.canonical
        enc = text.encoding
        if enc === ENC_OCTET || enc === ENC_ISO_LATIN_1
            text.encoding = ENC_ISO_LATIN_1
            text.canonical = true                       # nothing to do
        elseif enc === ENC_WCHAR
            w = reinterpret(UInt32, view(text.text, 1:(4 * text.length)))
            wide = false
            for c in w
                c > 0xff && (wide = true)
                VALID_CODE_POINT(Int(c)) || return ERR_TEXT_INVALID_CODE_POINT
            end
            if !wide
                if ld === nothing                       # PL_demote_text(text, 0): every unit is <= 0xff
                    PL_demote_text(text)
                else
                    PL_demote_text(ld, text, UInt32(0))
                end
            end
            text.canonical = true
        elseif enc === ENC_UTF8
            b = text.text
            e = length(b)
            s = 1
            while s <= e && b[s] & 0x80 == 0
                s += 1
            end
            if s > e
                text.encoding = ENC_ISO_LATIN_1
                text.length = e
                text.canonical = true
            else
                cps = Int[]
                i = 1
                while i <= e
                    _, i, chr = _PL__utf8_code_point(b, i, e + 1)
                    push!(cps, chr)
                end
                text.length = length(cps)
                if any(>(0xff), cps)
                    text.text = Vector{UInt8}(reinterpret(UInt8, UInt32.(cps)))
                    text.encoding = ENC_WCHAR
                else
                    text.text = UInt8.(cps)
                    text.encoding = ENC_ISO_LATIN_1
                end
                text.canonical = true
            end
        elseif enc === ENC_ANSI
            r_ansi = _ansi_code_points(text.text, text.length)
            r_ansi isa Int && return r_ansi
            if any(>(0xff), r_ansi)                         # wide
                text.text = Vector{UInt8}(reinterpret(UInt8, UInt32.(r_ansi)))
                text.encoding = ENC_WCHAR
                if length(r_ansi) + 1 >= PL_CHARS_BUFSIZE ÷ 4    # else text->buf, the class left as it is
                    text.storage = PL_CHARS_MALLOC
                end
            else
                text.text = UInt8.(r_ansi)
                text.encoding = ENC_ISO_LATIN_1
                text.storage =
                    length(r_ansi) + 1 < PL_CHARS_BUFSIZE ? PL_CHARS_LOCAL : PL_CHARS_MALLOC
            end
            text.length = length(r_ansi)
            text.canonical = true
        elseif enc === ENC_UTF16LE || enc === ENC_UTF16BE
            # `text.length` is in bytes; `utf16_to_text` (src/pl-string.jl) decodes
            r = utf16_to_text(text)
            r isa Int && return r
            text.text = r.text
            text.encoding = r.encoding
            text.length = r.length                          # text->length = len
            text.storage = PL_CHARS_MALLOC
        else
            error("PL_canonicalise_text: unknown encoding")     # default: assert(0)
        end
    end
    return 1                                            # true
end

# PORT: pl-text.c textToAtom
# DIVERGES: the atom table is an argument (`GD->atoms`), and `ld`, for `lookupBlob`, the string buffers and `text_error`: without it
# (a table with no engine) a canonicalisation error returns 0 with no error raised.
"""
    textToAtom(atoms, text, ld=nothing) -> atom_t

The atom of `text` (pl-text.c): canonicalised first, so one text is one atom — a text atom when
every code point is ≤ 0xFF, else a wide one; 0 after the error of a text that cannot be canonicalised.
"""
function textToAtom(atoms::atoms_t, text::PL_chars_t, ld::L=nothing)::UInt64 where {L}
    mark = ld === nothing ? -1 : PL_STRINGS_MARK(ld)
    rc = PL_canonicalise_text(text, ld)
    a = if rc != 1
        ld === nothing || text_error(ld, rc)
        UInt64(0)
    elseif text.encoding === ENC_ISO_LATIN_1
        lookupAtom(atoms, text.text, text.length, ld)
    else
        chars = reinterpret(UInt32, view(text.text, 1:(4 * text.length)))
        lookupUCSAtom(atoms, chars, text.length, ld)
    end
    ld === nothing || PL_STRINGS_RELEASE(ld, mark)
    return a
end

# PORT: pl-text.c textToAtom
# DIVERGES: the form for the term interface: the atom is the term type's symbol of the text, not yet entered in the atom table
# (`_atom_word!` does that where a word is made); `nothing` for upstream's 0.
"The term type's atom of `text`, canonicalised first (pl-text.c); `nothing` after the error of a text that cannot be."
function textToAtom(ld::PL_local_data{T}, text::PL_chars_t)::Union{Nothing, T} where {T}
    mark = PL_STRINGS_MARK(ld)
    rc = PL_canonicalise_text(text, ld)
    a = if rc == 1
        _atom_from_text(T, _text_string(text))
    else
        text_error(ld, rc)
        nothing
    end
    PL_STRINGS_RELEASE(ld, mark)
    return a
end

# PORT: pl-text.c textToLocalAtom
# SYNC: 10.1.21
# Representation: upstream's callers `unify_text` and the reader's tokens hold the term type's symbol of the text here; they come by `_local_atom_word!`
# (src/pl-inline.jl), which records the symbol of the atom made here.
"""
As `textToAtom`, but a new atom is local to the engine `ld` (pl-text.c). The reference does not promote it: the caller must drop it or keep it in data
of this thread.
"""
function textToLocalAtom(ld::PL_local_data, text::PL_chars_t)::UInt64
    mark = PL_STRINGS_MARK(ld)
    rc = PL_canonicalise_text(text, ld)
    a = if rc != 1
        text_error(ld, rc)
        UInt64(0)
    elseif text.encoding === ENC_ISO_LATIN_1
        lookupLocalAtom(ld.atoms, text.text, text.length, ld)
    else
        chars = reinterpret(UInt32, view(text.text, 1:(4 * text.length)))
        lookupLocalUCSAtom(ld.atoms, chars, text.length, ld)
    end
    PL_STRINGS_RELEASE(ld, mark)
    return a
end

# PORT: pl-atom.c is_identifier_text
# DIVERGES: placed here, not in src/pl-atom.jl, because `PL_chars_t` is defined in this file (loaded after
# pl-atom.jl); the units are read as `txt.text`'s bytes (`ENC_ISO_LATIN_1`) or `_wchar_at`'s code points
# (`ENC_WCHAR`), where upstream walks `unsigned char`/`pl_wchar_t` pointers; `assert(0)` is `@assert false`
# (any other encoding), with upstream's `return false` after it unreachable too. Second thread and GC:
# a pure read of the text it is given; nothing shared.
"Is `txt` an identifier: an atom-start character followed by identifier-continue characters (pl-atom.c)?"
function is_identifier_text(txt::PL_chars_t)::Bool
    txt.length == 0 && return false

    if txt.encoding === ENC_ISO_LATIN_1
        f_is_prolog_atom_start(Int(txt.text[1])) || return false
        for i in 2:txt.length
            f_is_prolog_identifier_continue(Int(txt.text[i])) || return false
        end
        return true
    elseif txt.encoding === ENC_WCHAR
        f_is_prolog_atom_start(_wchar_at(txt, 0)) || return false
        for i in 1:(txt.length - 1)
            f_is_prolog_identifier_continue(_wchar_at(txt, i)) || return false
        end
        return true
    else
        @assert false "is_identifier_text: a text that is neither ISO Latin-1 nor ENC_WCHAR"
        return false
    end
end

# ── T1 (R2): unifying with a text, comparing and concatenating texts (pl-text.c) ─────────────────
# A text that `PL_get_text` returns for an atom or a string is UTF-8 and not canonical (`PL_chars_t`);
# the functions that index a text — `PL_cmp_text`, `PL_concat_text`, `PL_unify_text_range` — need the
# canonical one (`PL_canonicalise_text`: ISO Latin-1 bytes, or `ENC_WCHAR`, a native `UInt32` per code
# point in `text.text`), as upstream's `PL_get_text` hands it out.

# PORT: pl-text.h PL_text_length
# DIVERGES: also for an `ENC_UTF8` text, whose `length` holds characters (see `PL_chars_t`); upstream
# asserts a canonical encoding (and counts UTF-16 pairs where `wchar_t` is 2 bytes: not here).
"The length of `text` in code points (pl-text.h)."
@inline PL_text_length(text::PL_chars_t)::Int = text.length

# ORIGINAL (T1): the code point at 0-based unit index `i` of an `ENC_WCHAR` text, whatever its `canonical`.
@inline function _wchar_at(t::PL_chars_t, i::Int)::Int
    return Int(reinterpret(UInt32, view(t.text, (4 * i + 1):(4 * i + 4)))[1])
end

# PORT: pl-text.h text_get_char
# DIVERGES: `i` is a 0-based unit index into the vector `text.text`: a byte for `ENC_ISO_LATIN_1`, four
# bytes for `ENC_WCHAR`.
"The code point at 0-based unit index `i` of the canonical `t` (pl-text.h)."
@inline function text_get_char(t::PL_chars_t, i::Int)::Int
    @assert t.canonical "text_get_char: a text that is not canonical"
    t.encoding === ENC_ISO_LATIN_1 && return Int(t.text[i + 1])
    return _wchar_at(t, i)
end

# PORT: pl-text.c PL_seek_text_from
# DIVERGES: `start` and the result are 0-based unit offsets, -1 for upstream's NULL; a unit is a code point
# (`SIZEOF_WCHAR_T` is 4: no UTF-16 surrogate pairs).
"The offset `offset` code points from the offset `start` of `t`, or -1 when it is outside the text (pl-text.c)."
function PL_seek_text_from(t::PL_chars_t, start::Int, offset::Int)::Int
    offset == 0 && return start
    (t.encoding === ENC_ISO_LATIN_1 || t.encoding === ENC_WCHAR) ||
        error("PL_seek_text_from: not a canonical encoding")        # assert(0)
    s = start + offset
    (s < 0 || s > t.length) && return -1
    return s
end

# PORT: pl-text.c PL_seek_text
"The offset of code point `offset` of `t`, or -1 when it is beyond the end (pl-text.c)."
PL_seek_text(t::PL_chars_t, offset::Int)::Int = PL_seek_text_from(t, 0, offset)

# PORT: pl-text.c PL_seek_text_rev
"The offset `offset` code points before the end of `t`, or -1 (pl-text.c)."
PL_seek_text_rev(t::PL_chars_t, offset::Int)::Int = PL_seek_text_from(t, t.length, -offset)

# PORT: pl-text.c PL_cmp_text
# DIVERGES: one loop over `text_get_char` for upstream's four, one per pair of encodings (the same
# comparison: a code point per unit).
"""
Compare `len` code points of `t1` from `o1` with those of `t2` from `o2` (pl-text.c): `CMP_LESS`, `CMP_EQUAL` or
`CMP_GREATER`; a text that ends first is the lesser, an offset outside a text makes it the greater of the two
unless the other is outside too.
"""
function PL_cmp_text(t1::PL_chars_t, o1::Int, t2::PL_chars_t, o2::Int, len::Int)::Int
    s1 = PL_seek_text(t1, o1)
    s2 = PL_seek_text(t2, o2)

    if s1 >= 0 && s2 >= 0
        e1 = PL_seek_text_rev(t1, 0)
        e2 = PL_seek_text_rev(t2, 0)
        s = s1
        q = s2

        while true
            len == 0 && return CMP_EQUAL                    # CMP_LENGTH: len-- == 0
            len -= 1
            s >= e1 && return CMP_LESS
            q >= e2 && return CMP_GREATER
            c1 = text_get_char(t1, s)
            c2 = text_get_char(t2, q)
            s += 1
            q += 1
            c1 != c2 && return c1 > c2 ? CMP_GREATER : CMP_LESS      # CMP_CHARS
        end
    elseif s1 >= 0                                          # s1 && !s2
        return CMP_GREATER
    elseif s2 >= 0                                          # s2 && !s1
        return CMP_LESS
    else
        return CMP_EQUAL
    end
end

# PORT: pl-text.c can_demote
"Whether every code point of the canonical `text` is below 0x100 (pl-text.c)."
function can_demote(text::PL_chars_t)::Bool
    if text.encoding !== ENC_ISO_LATIN_1
        for i in 0:(text.length - 1)
            text_get_char(text, i) > 0xff && return false
        end
    end
    return true
end

# PORT: pl-text.c PL_concat_text
# DIVERGES: the texts are a vector and the result is returned (it cannot fail: no `PL_malloc`); an
# `ENC_WCHAR` text that `can_demote` is copied code point by code point (upstream `memcpy`s its bytes: only
# canonical texts reach it, and a canonical wide text has a code point above 0xFF).
"The canonical text of the canonical texts `text` one after the other (pl-text.c)."
function PL_concat_text(text::Vector{PL_chars_t})::PL_chars_t
    total_length = 0
    latin = true

    for t in text
        if latin && !can_demote(t)
            latin = false
        end
        total_length += t.length
    end

    if latin
        to = Vector{UInt8}(undef, total_length)
        n = 0
        for t in text
            if t.encoding === ENC_ISO_LATIN_1
                copyto!(to, n + 1, t.text, 1, t.length)
                n += t.length
            else
                for i in 0:(t.length - 1)
                    n += 1
                    to[n] = UInt8(text_get_char(t, i))
                end
            end
        end
        return PL_chars_t(to, total_length, ENC_ISO_LATIN_1, true)
    else
        w = Vector{UInt32}(undef, total_length)
        n = 0
        for t in text
            for i in 0:(t.length - 1)
                n += 1
                w[n] = UInt32(text_get_char(t, i))
            end
        end
        return PL_chars_t(
            Vector{UInt8}(reinterpret(UInt8, w)), total_length, ENC_WCHAR, true
        )
    end
end

# PORT: pl-text.c text_error
# DIVERGES: no `text` argument (upstream ignores it); `default: assert(0)` is an `error`.
"Raise the error for `PL_canonicalise_text`'s result `rc`; false (pl-text.c)."
function text_error(ld::PL_local_data{T}, rc::Int)::Bool where {T}
    rc == ERR_TEXT_ILLEGAL_UTF8 &&
        return PL_syntax_error(ld, "illegal_utf8_sequence", nothing)
    rc == ERR_TEXT_ILLEGAL_UTF16 &&
        return PL_syntax_error(ld, "illegal_utf16_sequence", nothing)
    rc == ERR_TEXT_ILLEGAL_MULTIBYTE_SEQUENCE &&
        return PL_syntax_error(ld, "illegal_multibyte_sequence", nothing)
    rc == ERR_TEXT_INCOMPLETE_MULTIBYTE_SEQUENCE &&
        return PL_syntax_error(ld, "incomplete_multibyte_sequence", nothing)
    rc == ERR_TEXT_INVALID_CODE_POINT &&
        return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :code_point))   # PL_representation_error("code_point")
    return error("text_error: unknown code $rc")                # default: assert(0)
end

# PORT: pl-text.c PL_canonicalise_text_ex
"Canonicalise `text`, raising the error of a failure; false then (pl-text.c)."
function PL_canonicalise_text_ex(ld::PL_local_data{T}, text::PL_chars_t)::Bool where {T}
    rc = PL_canonicalise_text(text, ld)
    rc == 1 && return true
    return text_error(ld, rc)
end

# PORT: pl-text.c textToString
# DIVERGES: the string is the term interface's grounded value of the text's characters (`mk_gnd`), where
# upstream builds a global-stack string (`globalString`/`globalWString`); `nothing` where upstream's `w` is 0
# (the canonicalisation error raised by `text_error`).
"The string of the text `text`, canonicalised first (pl-text.c); `nothing` after a raised error."
function textToString(ld::PL_local_data{T}, text::PL_chars_t)::Union{Nothing, T} where {T}
    mark = PL_STRINGS_MARK(ld)
    rc = PL_canonicalise_text(text, ld)
    w = if rc == 1
        mk_gnd(T, _text_string(text))
    else
        text_error(ld, rc)
        nothing
    end
    PL_STRINGS_RELEASE(ld, mark)
    return w
end

# ORIGINAL (S13MB1): the recoding of pl-text.c `PL_mb_text` without its error: the two methods below raise or not.
"Recode `text` to `target` (UTF-8 or the locale's multibyte) in place; the first character it cannot hold, else -1."
function _mb_text_recode(text::PL_chars_t, target::IOENC)::Int
    text.encoding === target && return -1
    cps = _text_code_points(text)
    b = UInt8[]
    if target === ENC_UTF8
        for c in cps
            utf8tobuffer(c, b)                              # utf8tobuffer(*s, b)
        end
    else
        mbs = zeros(UInt8, MBSTATE_BYTES)                   # memset(&mbs, 0, sizeof(mbs))
        for c in cps
            wctobuffer(c, mbs, b) || return c               # norep = c; goto rep_error
        end
        wctobuffer(0, mbs, b)                               # the shift sequence and the NUL
        pop!(b)                                             # sizeOfBuffer(b)-1
    end
    text.length = length(b)                                 # sizeOfBuffer(b)-1: the bytes
    text.text = b
    text.encoding = target
    text.canonical = false
    return -1
end

# PORT: pl-text.c PL_mb_text
# DIVERGES: the form without an `ld` argument: an `ENC_UTF8` text is the kernel's own (`PL_get_text`): left as it is for
# `REP_UTF8`, its `length` in characters, and canonicalised first for ISO Latin-1. Under `CVT_EXCEPTION` the error is
# raised in the calling task's engine (upstream's `PL_error(NULL, ...)` takes it with `GET_LD`); a task attached to none
# has nowhere to raise it and is answered false, where upstream reads a null `LD`.
"Recode the canonical `text` as `flags` names it (`REP_UTF8`, `REP_MB`, else ISO Latin-1); false if it cannot (pl-text.c)."
function PL_mb_text(text::PL_chars_t, flags::UInt32)::Bool
    if (flags & CVT_EXCEPTION) != 0
        engine = PL_current_engine()                        # GET_LD, of PL_error(NULL, ...)
        engine === nothing || return _mb_text_engine(engine, text, flags)
    end
    if (flags & (REP_UTF8 | REP_MB)) == 0                   # target == ENC_ISO_LATIN_1
        text.encoding === ENC_ISO_LATIN_1 && return true
        PL_canonicalise_text(text) == 1 || return false
        text.encoding === ENC_ISO_LATIN_1 && return true
        return PL_demote_text(text)                         # return PL_demote_text(text, flags)
    end
    target = (flags & REP_UTF8) != 0 ? ENC_UTF8 : ENC_ANSI
    return _mb_text_recode(text, target) < 0
end

# ORIGINAL: the function barrier between the task's engine slot (of no one term type) and `PL_mb_text` with the engine. One compiled body for
# every engine (`@nospecialize`), so that the call of the barrier itself is no runtime dispatch.
"`PL_mb_text(ld, text, flags)` for the engine `ld` read from the calling task's slot."
@noinline function _mb_text_engine(
    @nospecialize(ld::AbstractLocalData), text::PL_chars_t, flags::UInt32
)::Bool
    # A dynamic call: a direct one makes inference go through the kernel without the term type.
    return Base.invokelatest(PL_mb_text, ld, text, flags)::Bool
end

# PORT: pl-text.c PL_mb_text
# DIVERGES: the form with the engine: the ISO Latin-1 target demotes the canonical text (`PL_demote_text`; an `ENC_UTF8`
# text of the kernel is canonicalised first), and the representation errors are raised here. The string buffer is taken for
# every recoding upstream does: an `ENC_UTF8` text is ISO Latin-1 or wide there (`PL_chars_t`), so `REP_UTF8` takes one for it too,
# also where the bytes stay as they are; a text this function has recoded to UTF-8 before is not told from it.
"Recode `text` to the target `flags` names (`REP_UTF8`, `REP_MB`, else ISO Latin-1); false if it cannot (pl-text.c)."
function PL_mb_text(ld::PL_local_data{T}, text::PL_chars_t, flags::UInt32)::Bool where {T}
    if (flags & (REP_UTF8 | REP_MB)) == 0                   # target == ENC_ISO_LATIN_1
        text.encoding === ENC_ISO_LATIN_1 && return true
        if text.encoding !== ENC_WCHAR                      # the kernel's UTF-8 text is ISO Latin-1 or wide upstream
            PL_canonicalise_text_ex(ld, text) || return false
            text.encoding === ENC_ISO_LATIN_1 && return true
        end
        findBuffer(ld, BUF_STACK)                           # Buffer b, left to the mark or the frame
        return PL_demote_text(ld, text, flags)
    end
    target = (flags & REP_UTF8) != 0 ? ENC_UTF8 : ENC_ANSI
    text.encoding === target && target !== ENC_UTF8 && return true
    b = findBuffer(ld, BUF_STACK)
    norep = _mb_text_recode(text, target)
    if norep < 0
        text.storage = PL_CHARS_STACK
        return true
    end
    unfindBuffer(ld.fli, b, BUF_STACK)
    if (flags & CVT_EXCEPTION) != 0                         # rep_error:
        msg = string(
            "Cannot represent char U", string(norep; base=16, pad=4),
            " using current locale encoding"
        )
        return PL_error(ld, "", 0, msg, ERR_REPRESENTATION, mk_sym(T, :encoding))
    end
    return false
end

# ORIGINAL (T1): the characters of `text` as a Julia `String` — the bytes the term interface holds an atom or
# a string as (upstream: `textToAtom`/`textToString` store the text itself).
"The `String` of the characters of `text`, in any of its encodings."
function _text_string(text::PL_chars_t)::String
    text.encoding === ENC_UTF8 && return String(copy(text.text))
    s = _ascii_text_string(text)                            # S13HOT2: no array of code points for plain ASCII
    s === nothing || return s
    b = UInt8[]
    sizehint!(b, text.length)
    for c in _text_code_points(text)
        utf8_put_char(b, c)
    end
    return String(b)
end

# ORIGINAL (S13HOT2): a one-byte text of ASCII alone is its own UTF-8, so its bytes are copied once (upstream stores the bytes).
"The `String` of a one-byte `text` whose bytes are all ASCII; `nothing` for any other text."
function _ascii_text_string(text::PL_chars_t)::Union{Nothing, String}
    e = text.encoding
    (e === ENC_ISO_LATIN_1 || e === ENC_OCTET || e === ENC_ASCII) || return nothing
    n = Int(text.length)
    b = text.text
    for i in 1:n
        b[i] < 0x80 || return nothing
    end
    v = Base.StringVector(n)
    copyto!(v, 1, b, 1, n)
    return String(v)
end

# ORIGINAL (T1): the code points of `text`, in order (what `unify_text` walks for a list).
"The code points of `text`, in any of its encodings."
function _text_code_points(text::PL_chars_t)::Vector{Int}
    cps = Int[]
    sizehint!(cps, text.length)
    if text.encoding === ENC_ISO_LATIN_1 || text.encoding === ENC_OCTET ||
        text.encoding === ENC_ASCII                         # one byte a character
        for i in 1:(text.length)
            push!(cps, Int(text.text[i]))
        end
    elseif text.encoding === ENC_WCHAR
        for i in 0:(text.length - 1)
            push!(cps, _wchar_at(text, i))
        end
    elseif text.encoding === ENC_UTF8
        b = text.text
        i = 1
        while i <= length(b)
            i, chr = utf8_get_char(b, i)
            push!(cps, chr)
        end
    else
        # `ENC_UTF16LE`/`BE` and `ENC_ANSI` (`ENC_UNKNOWN`: its `assert(0)`): a copy, canonicalised
        t = PL_chars_t(copy(text.text), text.length, text.encoding, false)
        PL_canonicalise_text(t) == 1 ||
            error("_text_code_points: a $(text.encoding) text that cannot be canonicalised")
        return _text_code_points(t)
    end
    return cps
end

# PORT: pl-text.c unify_text
# DIVERGES: an atom is the term interface's symbol of the text (`textToAtom`), a string its grounded value
# (`textToString`). A list's code points are read off the text first (`_text_code_points`, `_ansi_code_points`), one loop
# for upstream's one per encoding; there is no test of the global space, as no text lives on the global stack. The symbol
# holds no reference (upstream unregisters the one `textToAtom` took).
"""
Unify `term` with `text` made a `type`: `PL_ATOM`, `PL_STRING`, `PL_CODE_LIST` or `PL_CHAR_LIST` (pl-text.c). For
a list, `tail` (a term reference, 0: none) is left holding the list's unbound end instead of `[]`.
"""
function unify_text(
    ld::PL_local_data{T}, term::term_t, tail::term_t, text::PL_chars_t, type::Int
)::Bool where {T}
    if type == PL_ATOM
        a = textToAtom(ld, text)
        a === nothing && return false                               # text_error() raised
        return PL_unify_atom(ld, term, _local_atom!(ld, a))         # SYNC: 11.1.0. a = textToLocalAtom(text)
    elseif type == PL_STRING
        rc = PL_canonicalise_text(text, ld)
        rc == 1 || return text_error(ld, rc)
        w = textToString(ld, text)                                  # canonicalises again: a UTF-16 text is checked here
        w === nothing && return false                               # text_error() raised
        return PL_unify_atomic(ld, term, w)
    elseif type == PL_CODE_LIST || type == PL_CHAR_LIST
        if text.length == 0
            if tail != 0
                PL_put_term(ld, tail, term)
                return true
            else
                return PL_unify_nil(ld, term)
            end
        else
            l = PL_new_term_ref(ld)
            l == 0 && return false
            enc = text.encoding
            cps = if enc === ENC_ANSI
                _ansi_code_points(text.text, text.length)
            elseif enc === ENC_ISO_LATIN_1 || enc === ENC_WCHAR || enc === ENC_UTF8
                _text_code_points(text)
            else
                error("unify_text: a list of a text in $enc")       # default: assert(0)
            end
            cps isa Int && return PL_error(
                ld, "", 0, "cannot represent text in current locale",
                ERR_REPRESENTATION, mk_sym(T, :encoding)
            )
            p0 = p = INIT_SEQ_STRING(ld, length(cps))
            p0 == 0 && return false                                 # the stack is full: resource error raised
            if type == PL_CODE_LIST
                for c in cps
                    p = EXTEND_SEQ_CODES(ld, p, c)
                end
            else
                for c in cps
                    p = EXTEND_SEQ_CHARS(ld, p, c)
                end
            end
            closed = CLOSE_SEQ_STRING(ld, p, p0, tail, term, l)
            PL_reset_term_refs(ld, l)
            return closed
        end
    else
        error("unify_text: unknown type $type")                     # assert(0)
    end
end

# PORT: pl-text.c PL_unify_text
"Unify `term` with `text` made a `type`, as `unify_text` does (pl-text.c)."
function PL_unify_text(
    ld::PL_local_data{T}, term::term_t, tail::term_t, text::PL_chars_t, type::Int
)::Bool where {T}
    mark = PL_STRINGS_MARK(ld)
    rc = unify_text(ld, term, tail, text, type)
    PL_STRINGS_RELEASE(ld, mark)
    return rc
end

# PORT: pl-text.c unify_text_between
# DIVERGES: `from` and `upto` are 0-based unit offsets; the sub-text is a copy of its units.
"Unify `term` with the units `from` up to `upto` of the canonical `text`, made a `type` (pl-text.c)."
function unify_text_between(
    ld::PL_local_data{T}, term::term_t, text::PL_chars_t, from::Int, upto::Int, type::Int
)::Bool where {T}
    len = upto - from

    if len == 1 && type == PL_ATOM && upto > from
        return PL_unify_atom(ld, term, codeToAtom(T, text_get_char(text, from)))
    end

    sub = if text.encoding === ENC_ISO_LATIN_1
        PL_chars_t(text.text[(from + 1):upto], len, ENC_ISO_LATIN_1, true)
    else
        PL_chars_t(text.text[(4 * from + 1):(4 * upto)], len, ENC_WCHAR, false)
    end
    return PL_unify_text(ld, term, 0, sub, type)
end

# PORT: pl-text.c PL_unify_text_range
"Unify `term` with `len` code points of the canonical `text` from `offset`, made a `type`; false when out of range (pl-text.c)."
function PL_unify_text_range(
    ld::PL_local_data{T}, term::term_t, text::PL_chars_t, offset::Int, len::Int, type::Int
)::Bool where {T}
    from = PL_seek_text(text, offset)
    upto = from >= 0 ? PL_seek_text_from(text, from, len) : -1
    @assert text.canonical "PL_unify_text_range: a text that is not canonical"

    (from < 0 || upto < 0) && return false                              # offset > length
    return unify_text_between(ld, term, text, from, upto, type)
end

# PORT: pl-text.c PL_unify_text_units
# DIVERGES: `offset` and `len` are Int where upstream's are `size_t`: a negative one is false (upstream's would be a huge
# unsigned value that fails the length test); the units are the 0-based unit offsets of `unify_text_between`.
"Unify `term` with `len` units of the canonical `text` from unit `offset`, made a `type`; false when out of range (pl-text.c)."
function PL_unify_text_units(
    ld::PL_local_data{T}, term::term_t, text::PL_chars_t, offset::Int, len::Int, type::Int
)::Bool where {T}
    @assert text.canonical "PL_unify_text_units: a text that is not canonical"
    (offset < 0 || len < 0) && return false
    offset + len > text.length && return false
    return unify_text_between(ld, term, text, offset, offset + len, type)
end

# PORT: pl-text.c PL_text_unit_offset
# DIVERGES: -1 for upstream's `(size_t)-1`; `PL_seek_text` answers the 0-based unit offset itself (upstream's pointer minus the
# text's base, in units).
"The unit offset of the code point `index` of `text`, or -1 when `index` is beyond the end (it may be the length) (pl-text.c)."
function PL_text_unit_offset(text::PL_chars_t, index::Int)::Int
    p = PL_seek_text(text, index)
    p < 0 && return -1                                          # if ( !p ) return (size_t)-1
    return p
end

# PORT: pl-text.c PL_free_text
# DIVERGES: MEMORY: nothing to free (`PL_CHARS_MALLOC` storage is Julia's GC's); the text is left as it is.
"Release `text`'s malloc'ed bytes (pl-text.c): Julia's GC owns them, so nothing happens."
PL_free_text(::PL_chars_t)::Nothing = nothing

# PORT: pl-text.c PL_save_text
# DIVERGES: `ld` is an argument (`findBuffer`'s `GET_LD`). `BUF_MALLOC` copies the bytes, as upstream: the caller may write to them
# (an atom's text is the atom's own vector). A move to a string buffer takes the entry and leaves the bytes where they are
# (src/os/pl-buffer.jl); upstream's only failure is malloc's.
"Make `text` outlive the call that made it: its own copy under `BUF_MALLOC`, else in a string buffer if it is local (pl-text.c); true."
function PL_save_text(ld::PL_local_data, text::PL_chars_t, flags::Integer)::Bool
    if (flags & BUF_MALLOC) != 0 && text.storage != PL_CHARS_MALLOC
        text.text = copy(text.text)                             # PL_malloc(bl), memcpy(new, text->text.t, bl)
        text.storage = PL_CHARS_MALLOC
    elseif text.storage == PL_CHARS_LOCAL
        findBuffer(ld, BUF_STACK)                               # addMultipleBuffer(b, text->text.t, bl, char)
        text.storage = PL_CHARS_STACK
    elseif text.storage == PL_CHARS_MALLOC
        findBuffer(ld, BUF_STACK)
        PL_free_text(text)
        text.storage = PL_CHARS_STACK
    end
    return true
end

# ORIGINAL: whether upstream holds the text as `pl_wchar_t`: `ENC_WCHAR`, or a UTF-8 text of the kernel (`PL_chars_t`) with a
# character above 0xff (its first byte is then above 0xc3; continuation bytes are below 0xc0).
"Whether upstream's `PL_chars_t` of `text` would be wide."
function _c_text_wide(text::PL_chars_t)::Bool
    text.encoding === ENC_WCHAR && return true
    text.encoding === ENC_UTF8 || return false
    return length(text.text) != text.length && any(>(0xc3), text.text)
end

# ORIGINAL: `bufsize_text(text, text->length+1)` of upstream's `text` (`bufsize_text` below reads our encoding).
"The bytes, with the terminating zero, upstream's `text` takes."
_c_text_size(text::PL_chars_t)::Int = (text.length + 1) * (_c_text_wide(text) ? 4 : 1)

# PORT: pl-text.c PL_from_stack_text
# DIVERGES: `ld` is an argument. The bytes are never on the global stack (`PL_get_text` copies a string's): the storage class moves,
# and a text that does not fit `text->buf` takes its string buffer.
"Move `text` off the global stack unless `flags` has `BUF_ALLOW_STACK`: a short one is local, else in a string buffer (pl-text.c); true."
function PL_from_stack_text(ld::PL_local_data, text::PL_chars_t, flags::Integer)::Bool
    if (flags & BUF_ALLOW_STACK) == 0 && text.storage == PL_CHARS_PROLOG_STACK
        if _c_text_size(text) < PL_CHARS_BUFSIZE            # bl < sizeof(text->buf)
            text.storage = PL_CHARS_LOCAL
        else
            findBuffer(ld, BUF_STACK)                       # addMultipleBuffer(b, text->text.t, bl, char)
            text.storage = PL_CHARS_STACK
        end
    end
    return true
end

# PORT: pl-text.c utf16_text_length
# DIVERGES: upstream compiles it where `SIZEOF_WCHAR_T == 2` (Windows); this port's `ENC_WCHAR` text is four bytes a unit
# (`PL_chars_t`), so nothing calls it. It reads `text.length` units of 16 bits, little endian, from `text.text`: the layout
# that text has where it is used. A lead surrogate takes the unit after it with it, even when the text ends there (`s++`
# past `e`, as upstream does).
"The number of code points in the UTF-16 text `text`: a surrogate pair counts once (pl-text.c)."
function utf16_text_length(text::PL_chars_t)::Int
    @assert text.encoding === ENC_WCHAR "utf16_text_length: not an ENC_WCHAR text"

    s = 0
    count = 0
    while s < text.length
        c = Int(text.text[2 * s + 1]) | (Int(text.text[2 * s + 2]) << 8)
        s += 1
        count += 1
        IS_UTF16_LEAD(c) && (s += 1)
    end
    return count
end

# PORT: pl-text.c wctobuffer
# DIVERGES: `mbs` is the `mbstate_t`'s bytes; the locale is taken from the environment first (`ansi_locale_init`).
"Append the multibyte sequence of `c` in the process locale to `buf`; false if it cannot be represented (pl-text.c)."
function wctobuffer(c::Int, mbs::Vector{UInt8}, buf::Vector{UInt8})::Bool
    ansi_locale_init()
    n0 = length(buf)                                        # char b[PL_MB_LEN_MAX]: the room is the end of `buf`
    resize!(buf, n0 + PL_MB_LEN_MAX)
    n = GC.@preserve buf ansi_wcrtomb(c, mbs, pointer(buf, n0 + 1))
    resize!(buf, n0 + max(n, 0))
    return n >= 0                                           # false: cannot represent
end

# ORIGINAL (Y1): upstream hands a C string to its callers (`PL_get_nchars` with `REP_FN`/`REP_UTF8`); the
# kernel's callers want a Julia `String`. The text of `txt` in UTF-8: an ISO Latin-1 text recoded.
"The text `txt` holds as a `String` (UTF-8); an ISO Latin-1 text is recoded, a wide text is refused."
function text_string(txt::PL_chars_t)::String
    if txt.encoding === ENC_UTF8
        return String(copy(txt.text))
    elseif txt.encoding === ENC_ISO_LATIN_1 || txt.encoding === ENC_OCTET
        return String(Char[Char(b) for b in txt.text])
    end
    throw(ArgumentError("text_string: a text in $(txt.encoding) is not converted"))
end

# `is_identifier_text` (pl-atom.c, used by extend_alternatives below) is defined above, next to `textToAtom`.
# PORT: pl-atom.c extend_alternatives
# DIVERGES: returns the matching atom records (upstream fills `altv` and `*altn`), sorted by `compareMatch`; `nothing` for
# upstream's `false` (an interrupt: `PL_handle_signals() < 0`). `qsort` is not stable: records equal for `strcmp` may come
# in another order than here (a stable sort). `prefix` must be canonical (upstream's `PL_get_text` result is).
"The atoms with text prefix `prefix` that are completion candidates, at most `ALT_MAX`, sorted by name; `nothing` on an interrupt (pl-atom.c)."
function extend_alternatives(
    ld::PL_local_data, prefix::PL_chars_t
)::Union{Nothing, Vector{atom}}
    atoms = ld.atoms
    altv = atom[]
    for index in 1:((@atomic atoms.highest) - 1)
        a = fetchAtomArray(atoms, index)
        if index % 256 == 0 && PL_handle_signals(ld) < 0
            return nothing                                   # interrupted
        end
        if ATOM_IS_VALID(@atomic a.references) && global_atom(atoms, a)
            hit = get_atom_ptr_text(a)
            if hit !== nothing &&
                hit.length < ALT_SIZ &&
                PL_cmp_text(prefix, 0, hit, 0, prefix.length) == CMP_EQUAL &&
                is_identifier_text(hit)
                push!(altv, a)
                length(altv) >= ALT_MAX && break             # goto out
            end
        end
    end
    sort!(altv; lt=(x, y) -> compareMatch(x, y) < 0, alg=MergeSort)    # qsort(altv, *altn, ..., compareMatch)
    return altv
end

# The buffer and byte-order helpers of pl-text.c.
# The C `Buffer` is a `Vector{UInt8}` (the bytes `addBuffer(b, x, char)` appends), a C output `char *` too.
# STILL WITHOUT CODE here: `utf16_text_length` (compiled only under `SIZEOF_WCHAR_T == 2`, Windows; the kernel's `ENC_WCHAR` is
# 4-byte).

# PORT: pl-text.c bufsize_text
"The size in bytes of `len` characters of `text`'s encoding: one byte a unit, four for `ENC_WCHAR` (pl-text.c)."
function bufsize_text(text::PL_chars_t, len::Int)::Int
    enc = text.encoding
    if enc === ENC_ISO_LATIN_1 ||
        enc === ENC_ASCII ||
        enc === ENC_UTF8 ||
        enc === ENC_UTF16BE ||
        enc === ENC_UTF16LE ||
        enc === ENC_ANSI
        unit = 1                                            # sizeof(char)
    elseif enc === ENC_WCHAR
        unit = 4                                            # sizeof(pl_wchar_t)
    else
        error("bufsize_text: unknown encoding")             # default: assert(0)
    end
    return len * unit
end

# PORT: pl-text.c globalSpaceRequirement
"The number of words a string cell of the canonical `text` takes on the global stack, header and footer included (pl-text.c)."
function globalSpaceRequirement(text::PL_chars_t)::Int
    if text.encoding === ENC_ISO_LATIN_1
        len = text.length + 1
    else
        len = (text.length + 1) * 4                         # (length+1)*sizeof(pl_wchar_t)
    end
    return 2 + (len + 8) ÷ 8                                # 2 + (len+sizeof(word))/sizeof(word)
end

# PORT: pl-text.c ui64toa
# DIVERGES: appends the digits to the byte vector `out` and returns it (upstream writes them to a `char *`, adds a NUL and
# returns the pointer to the END: here the end of `out`). The base is checked (`@assert`: 2 to 16, the digits of upstream's
# `digits[]`).
"Append the digits of `val` in `base` (2 to 16, lower case) to `out` and return `out` (pl-text.c)."
function ui64toa(val::UInt64, out::Vector{UInt8}, base::Int)::Vector{UInt8}
    @assert 2 <= base <= 16 "ui64toa: base $base"
    digits = b"0123456789abcdef"
    tmp = UInt8[]
    while true
        r = Int(val % UInt64(base))                         # int rem = (int)(val % base)
        push!(tmp, digits[r + 1])                           # *--ptr = digits[rem]
        val = val ÷ UInt64(base)
        val == 0 && break                                   # while ( val )
    end
    append!(out, Iterators.reverse(tmp))
    return out
end

# PORT: pl-text.c i64toa
# DIVERGES: as `ui64toa`: the digits are appended to `out`, which is returned.
"Append `val` in `base` to `out`, with a `-` for a negative one (pl-text.c)."
function i64toa(val::Int64, out::Vector{UInt8}, base::Int)::Vector{UInt8}
    if val < 0
        push!(out, UInt8('-'))
        val = reinterpret(Int64, -reinterpret(UInt64, val))     # val = -(uint64_t)val
    end
    return ui64toa(reinterpret(UInt64, val), out, base)
end

# PORT: pl-text.c flip_shorts as flip_shorts!
# DIVERGES: the byte vector and the 1-based index of the first byte are arguments (upstream: a pointer). As upstream, a
# `len` that is odd reads and writes one byte past the range (a `BoundsError` at the end of `s`).
"Swap the two bytes of every 16-bit unit of the `len` bytes of `s` from index `start`, in place (pl-text.c)."
function flip_shorts!(s::Vector{UInt8}, start::Int, len::Int)::Nothing
    i = start
    e = start + len
    while i < e
        t = s[i]
        s[i] = s[i + 1]
        s[i + 1] = t
        i += 2
    end
    return nothing
end

# PORT: pl-text.c native_byte_order
"Whether the UTF-16 encoding `enc` has the byte order of this machine (pl-text.c)."
function native_byte_order(enc::IOENC)::Bool
    ENDIAN_BOM == 0x04030201 && return enc === ENC_UTF16LE  # ifndef WORDS_BIGENDIAN
    return enc === ENC_UTF16BE
end

# PORT: pl-text.c utf8tobuffer
"Append the code point `c` as UTF-8 to the byte buffer `buf` (pl-text.c)."
function utf8tobuffer(c::Int, buf::Vector{UInt8})::Nothing
    if c <= 0x7f
        push!(buf, c % UInt8)                               # addBuffer(buf, (char)c, char)
    else
        utf8_put_char(buf, c)                               # utf8_put_char(b, c), then each byte
    end
    return nothing
end

# PORT: pl-text.c addUTF16Buffer_unit
# DIVERGES: the unsigned short is appended as its two bytes in the machine's order (`addBuffer(b, x, unsigned short)`).
"Append the 16-bit unit `c` to `b` in the byte order of the UTF-16 encoding `enc` (pl-text.c)."
function addUTF16Buffer_unit(b::Vector{UInt8}, c::Int, enc::IOENC)::Nothing
    s = c % UInt16                                          # (unsigned short)c
    native_byte_order(enc) || (s = bswap(s))                # swap.c[0] and swap.c[1] swapped
    lo = (s & 0x00ff) % UInt8
    hi = (s >> 8) % UInt8
    if ENDIAN_BOM == 0x04030201
        push!(b, lo)
        push!(b, hi)
    else
        push!(b, hi)
        push!(b, lo)
    end
    return nothing
end

# PORT: pl-text.c addUTF16Buffer
"Append the code point `c` to `b` as one UTF-16 unit, or as a surrogate pair above 0xffff, in `enc`'s byte order (pl-text.c)."
function addUTF16Buffer(b::Vector{UInt8}, c::Int, enc::IOENC)::Nothing
    if c > 0xffff
        l, t = utf16_encode(c)
        addUTF16Buffer_unit(b, l, enc)
        addUTF16Buffer_unit(b, t, enc)
    else
        addUTF16Buffer_unit(b, c, enc)
    end
    return nothing
end
