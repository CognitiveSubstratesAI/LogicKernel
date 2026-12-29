# UPSTREAM: swipl-devel packages/nlp/porter_stem.c @ b8570e776407
# CLASS: code
# UPSTREAM NOTICE: none in packages/nlp/porter_stem.c (licence: the package's)
# porter_stem.c: "This is the Porter stemming algorithm, coded up in ANSI C by the author", M.F. Porter; the package is part
# of SWI-Prolog.
#
# S13NLP2: the foreign library porter_stem: porter_stem/2, unaccent_atom/2, tokenize_atom/2, atom_to_stem_list/2. All of
# porter_stem.c. A C `char` is a `UInt8` (every comparison is with ASCII or between two elements); a `char *` is a
# `Vector{UInt8}` edited in place, at the C's 0-based offset plus one. A counted string (`"\04" "sses"`) is the plain
# literal: its count is `ncodeunits`.
# DIVERGES (the file): the stack buffers and `PL_malloc`/`malloc`/`PL_free` have no Julia form (a text is a vector the GC owns); an
# allocation does not fail, so there is no `resource_error(memory)`. `iswspace`, `iswalnum` and `tolower` are the C
# library's, as upstream.

# PORT: porter_stem.c vars
"The word being stemmed: `b[k0]`..`b[k]`; `j` is a general offset into it (porter_stem.c)."
mutable struct vars
    const b::Vector{UInt8}
    k::Int
    k0::Int
    j::Int
end

# PORT: porter_stem.c cons
# SYNC: 10.1.21 3554226
"Is `b[i]` a consonant (porter_stem.c)."
function cons(i::Int, vs::vars)::Bool
    neg = false                                                    # y: cons(i) = !cons(i-1)

    while true
        c = vs.b[i + 1]
        if c == UInt8('a') || c == UInt8('e') || c == UInt8('i') || c == UInt8('o') ||
            c == UInt8('u')
            return neg
        elseif c == UInt8('y')
            i == vs.k0 && return !neg
            neg = !neg
            i -= 1
        else
            return !neg
        end
    end
end

# PORT: porter_stem.c cons_next
# SYNC: 10.1.21 3554226
"`cons(i)`, given that `prev` is `cons(i - 1)`: `cons` for a sequence in linear time (porter_stem.c)."
function cons_next(i::Int, prev::Bool, vs::vars)::Bool
    c = vs.b[i + 1]
    if c == UInt8('a') || c == UInt8('e') || c == UInt8('i') || c == UInt8('o') ||
        c == UInt8('u')
        return false
    elseif c == UInt8('y')
        return i == vs.k0 ? true : !prev
    end
    return true
end

# PORT: porter_stem.c m
# SYNC: 10.1.21 3554226
"The number of consonant sequences between `k0` and `j` (porter_stem.c)."
function m(vs::vars)::Int
    n = 0
    prev = true

    for i in (vs.k0):(vs.j)
        c = cons_next(i, prev, vs)

        c && !prev && (n += 1)                                     # vowel followed by consonant
        prev = c
    end

    return n
end

# PORT: porter_stem.c vowelinstem
# SYNC: 10.1.21 3554226
"Does `k0`..`j` contain a vowel (porter_stem.c)."
function vowelinstem(vs::vars)::Bool
    prev = true

    for i in (vs.k0):(vs.j)
        prev = cons_next(i, prev, vs)
        !prev && return true
    end

    return false
end

# PORT: porter_stem.c doublec
"Do `j`, `j-1` hold a double consonant (porter_stem.c)."
function doublec(j::Int, vs::vars)::Bool
    j < vs.k0 + 1 && return false
    vs.b[j + 1] != vs.b[j] && return false
    return cons(j, vs)
end

# PORT: porter_stem.c cvc
"Has `i-2,i-1,i` the form consonant-vowel-consonant, the last not w, x or y (porter_stem.c)."
function cvc(i::Int, vs::vars)::Bool
    (i < vs.k0 + 2 || !cons(i, vs) || cons(i - 1, vs) || !cons(i - 2, vs)) && return false
    ch = vs.b[i + 1]
    (ch == UInt8('w') || ch == UInt8('x') || ch == UInt8('y')) && return false
    return true
end

# PORT: porter_stem.c ends
"Does `k0`..`k` end with `s`; if so set `j` (porter_stem.c)."
function ends(s::String, vs::vars)::Bool
    length_ = ncodeunits(s)
    codeunit(s, length_) != vs.b[vs.k + 1] && return false       # tiny speed-up
    length_ > vs.k - vs.k0 + 1 && return false
    for i in 1:length_                                            # memcmp(vs->b+vs->k-length+1, s+1, length)
        vs.b[vs.k - length_ + 1 + i] != codeunit(s, i) && return false
    end
    vs.j = vs.k - length_
    return true
end

# PORT: porter_stem.c setto
"Set `j+1`.. to the characters of `s`, readjusting `k` (porter_stem.c)."
function setto(s::String, vs::vars)::Nothing
    length_ = ncodeunits(s)
    copyto!(vs.b, vs.j + 2, codeunits(s), 1, length_)
    vs.k = vs.j + length_
    return nothing
end

# PORT: porter_stem.c r
"`setto(s)` if `m() > 0` (porter_stem.c)."
function r(s::String, vs::vars)::Nothing
    m(vs) > 0 && setto(s, vs)
    return nothing
end

# PORT: porter_stem.c step1ab
"Get rid of plurals and -ed or -ing (porter_stem.c)."
function step1ab(vs::vars)::Nothing
    if vs.b[vs.k + 1] == UInt8('s')
        if ends("sses", vs)
            vs.k -= 2
        elseif ends("ies", vs)
            setto("i", vs)
        elseif vs.b[vs.k] != UInt8('s')
            vs.k -= 1
        end
    end
    if ends("eed", vs)
        if m(vs) > 0
            vs.k -= 1
        end
    elseif (ends("ed", vs) || ends("ing", vs)) && vowelinstem(vs)
        vs.k = vs.j
        if ends("at", vs)
            setto("ate", vs)
        elseif ends("bl", vs)
            setto("ble", vs)
        elseif ends("iz", vs)
            setto("ize", vs)
        elseif doublec(vs.k, vs)
            vs.k -= 1
            ch = vs.b[vs.k + 1]
            if ch == UInt8('l') || ch == UInt8('s') || ch == UInt8('z')
                vs.k += 1
            end
        elseif m(vs) == 1 && cvc(vs.k, vs)
            setto("e", vs)
        end
    end
    return nothing
end

# PORT: porter_stem.c step1c
"Turn a terminal y to i when there is another vowel in the stem (porter_stem.c)."
function step1c(vs::vars)::Nothing
    if ends("y", vs) && vowelinstem(vs)
        vs.b[vs.k + 1] = UInt8('i')
    end
    return nothing
end

# PORT: porter_stem.c step2
"Map double suffices to single ones (porter_stem.c)."
function step2(vs::vars)::Nothing
    vs.k <= 0 && return nothing
    c = vs.b[vs.k]
    if c == UInt8('a')
        if ends("ational", vs)
            r("ate", vs)
        elseif ends("tional", vs)
            r("tion", vs)
        end
    elseif c == UInt8('c')
        if ends("enci", vs)
            r("ence", vs)
        elseif ends("anci", vs)
            r("ance", vs)
        end
    elseif c == UInt8('e')
        if ends("izer", vs)
            r("ize", vs)
        end
    elseif c == UInt8('l')
        if ends("bli", vs)
            r("ble", vs)
        elseif ends("alli", vs)
            r("al", vs)
        elseif ends("entli", vs)
            r("ent", vs)
        elseif ends("eli", vs)
            r("e", vs)
        elseif ends("ousli", vs)
            r("ous", vs)
        end
    elseif c == UInt8('o')
        if ends("ization", vs)
            r("ize", vs)
        elseif ends("ation", vs)
            r("ate", vs)
        elseif ends("ator", vs)
            r("ate", vs)
        end
    elseif c == UInt8('s')
        if ends("alism", vs)
            r("al", vs)
        elseif ends("iveness", vs)
            r("ive", vs)
        elseif ends("fulness", vs)
            r("ful", vs)
        elseif ends("ousness", vs)
            r("ous", vs)
        end
    elseif c == UInt8('t')
        if ends("aliti", vs)
            r("al", vs)
        elseif ends("iviti", vs)
            r("ive", vs)
        elseif ends("biliti", vs)
            r("ble", vs)
        end
    elseif c == UInt8('g')
        if ends("logi", vs)
            r("log", vs)
        end
    end
    return nothing
end

# PORT: porter_stem.c step3
"Deal with -ic-, -full, -ness etc. (porter_stem.c)."
function step3(vs::vars)::Nothing
    c = vs.b[vs.k + 1]
    if c == UInt8('e')
        if ends("icate", vs)
            r("ic", vs)
        elseif ends("ative", vs)
            r("", vs)
        elseif ends("alize", vs)
            r("al", vs)
        end
    elseif c == UInt8('i')
        if ends("iciti", vs)
            r("ic", vs)
        end
    elseif c == UInt8('l')
        if ends("ical", vs)
            r("ic", vs)
        elseif ends("ful", vs)
            r("", vs)
        end
    elseif c == UInt8('s')
        if ends("ness", vs)
            r("", vs)
        end
    end
    return nothing
end

# PORT: porter_stem.c step4
"Take off -ant, -ence etc. (porter_stem.c)."
function step4(vs::vars)::Nothing
    vs.k <= 0 && return nothing
    c = vs.b[vs.k]
    if c == UInt8('a')
        ends("al", vs) || return nothing
    elseif c == UInt8('c')
        ends("ance", vs) || ends("ence", vs) || return nothing
    elseif c == UInt8('e')
        ends("er", vs) || return nothing
    elseif c == UInt8('i')
        ends("ic", vs) || return nothing
    elseif c == UInt8('l')
        ends("able", vs) || ends("ible", vs) || return nothing
    elseif c == UInt8('n')
        ends("ant", vs) || ends("ement", vs) || ends("ment", vs) || ends("ent", vs) ||
            return nothing
    elseif c == UInt8('o')
        (
                ends("ion", vs) && vs.j > 0 &&
                (vs.b[vs.j + 1] == UInt8('s') || vs.b[vs.j + 1] == UInt8('t'))
            ) ||
            ends("ou", vs) || return nothing
    elseif c == UInt8('s')
        ends("ism", vs) || return nothing
    elseif c == UInt8('t')
        ends("ate", vs) || ends("iti", vs) || return nothing
    elseif c == UInt8('u')
        ends("ous", vs) || return nothing
    elseif c == UInt8('v')
        ends("ive", vs) || return nothing
    elseif c == UInt8('z')
        ends("ize", vs) || return nothing
    else
        return nothing
    end
    if m(vs) > 1
        vs.k = vs.j
    end
    return nothing
end

# PORT: porter_stem.c step5
"Remove a final -e if `m() > 1`, and change -ll to -l (porter_stem.c)."
function step5(vs::vars)::Nothing
    vs.j = vs.k
    if vs.b[vs.k + 1] == UInt8('e')
        a = m(vs)
        if a > 1 || (a == 1 && !cvc(vs.k - 1, vs))
            vs.k -= 1
        end
    end
    if vs.b[vs.k + 1] == UInt8('l') && doublec(vs.k, vs) && m(vs) > 1
        vs.k -= 1
    end
    return nothing
end

# PORT: porter_stem.c stem
"Stem `p[i]`..`p[j]` in place; the new end offset (porter_stem.c)."
function stem(p::Vector{UInt8}, i::Int, j::Int)::Int
    vs = vars(p, j, i, 0)
    vs.k <= vs.k0 + 1 && return vs.k                               # DEPARTURE
    step1ab(vs)
    step1c(vs)
    step2(vs)
    step3(vs)
    step4(vs)
    step5(vs)
    return vs.k
end

# PORT: porter_stem.c unaccent_lower
# SYNC: 10.1.21 3554226
"The first `len` bytes of `in_` without accents and in lower case, with their number (porter_stem.c)."
function unaccent_lower(in_::Vector{UInt8}, len::Int)::Tuple{Vector{UInt8}, Int}
    s = Vector{UInt8}(undef, 1024)
    l, _ = unaccent(in_, len, s, length(s))

    if l > length(s)
        s = Vector{UInt8}(undef, l)
        unaccent(in_, len, s, l)
    end
    for i in 1:l
        s[i] = ccall(:tolower, Cint, (Cint,), s[i]) % UInt8
    end

    return s, l
end

# PORT: porter_stem.c stem_chars
# SYNC: 10.1.21 3554226
"Stem the first `len` bytes of `s` in place: the new length. Words that do not fit a C `int` are not stemmed (porter_stem.c)."
function stem_chars(s::Vector{UInt8}, len::Int)::Int
    (len == 0 || len > typemax(Int32)) && return len

    return stem(s, 0, len - 1) + 1
end

# PORT: porter_stem.c pl_stem as pl_stem2_va
# (PL_register_foreign("porter_stem", 2, pl_stem, 0))
# SYNC: 10.1.21 3554226
# DIVERGES: varargs.
"`porter_stem(+In, -Stem)` (porter_stem.c)."
function pl_stem2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    t_in = PL__t0
    t_stem = PL__t0 + 1

    word = PL_get_nchars(ld, t_in, CVT_ALL | CVT_EXCEPTION)
    if word === nothing
        PL_is_number(ld, t_in) && return PL_unify(ld, t_in, t_stem) ? FTRUE : FFALSE
        return FFALSE
    end
    len, f = word

    s, l = unaccent_lower(f, len)
    return PL_unify_atom_nchars(ld, t_stem, stem_chars(s, l), s) ? FTRUE : FFALSE
end

# PORT: porter_stem.c unaccent_def
"The replacement of each ISO Latin-1 character from 192 on; `nothing` where there is none (porter_stem.c)."
const unaccent_def = (
    "A", "A", "A", "A", "A", "A", "AE", "C",
    "E", "E", "E", "E", "I", "I", "I", "I",
    "D", "N", "O", "O", "O", "O", "O", nothing,
    nothing, "U", "U", "U", "U", "Y", nothing, "ss",
    "a", "a", "a", "a", "a", "a", "ae", "c",
    "e", "e", "e", "e", "i", "i", "i", "i",
    "d", "n", "o", "o", "o", "o", "o", nothing,
    nothing, "u", "u", "u", "u", "y", nothing, "y"
)

# PORT: porter_stem.c unaccent
# SYNC: 10.1.21 3554226
# DIVERGES: `in` is a Julia keyword: `in_`. The number of replaced characters is returned, not written to `*changes`.
"Copy `in_` without accents into `out`, at most `size_` bytes: the length of the result, which does not fit if it is more than `size_`, and the number of replaced characters (porter_stem.c)."
function unaccent(
    in_::Vector{UInt8}, len::Int, out::Vector{UInt8}, size_::Int
)::Tuple{Int, Int}
    to = 0
    changes = 0

    for i in 1:len
        c = Int(in_[i])
        m_ = c < 192 ? nothing : unaccent_def[c - 192 + 1]
        if m_ === nothing
            if to < size_
                out[to + 1] = c % UInt8
            end
            to += 1
        else
            changes += 1
            for u in codeunits(m_)
                if to < size_
                    out[to + 1] = u
                end
                to += 1
            end
        end
    end

    return to, changes
end

# PORT: porter_stem.c pl_unaccent as pl_unaccent2_va
# (PL_register_foreign("unaccent_atom", 2, pl_unaccent, 0))
# SYNC: 10.1.21 3554226
# DIVERGES: varargs.
"`unaccent_atom(+From, -To)` (porter_stem.c)."
function pl_unaccent2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    from = PL__t0
    to = PL__t0 + 1

    r_ = PL_get_nchars(ld, from, CVT_ALL | CVT_EXCEPTION)
    r_ === nothing && return FFALSE
    fl, f = r_

    buf = Vector{UInt8}(undef, 1024)
    len, changes = unaccent(f, fl, buf, length(buf))
    if changes == 0
        return PL_unify(ld, to, from) ? FTRUE : FFALSE
    elseif len <= length(buf)
        return PL_unify_atom_nchars(ld, to, len, buf) ? FTRUE : FFALSE
    end
    t = Vector{UInt8}(undef, len)
    unaccent(f, fl, t, len)
    return PL_unify_atom_nchars(ld, to, len, t) ? FTRUE : FFALSE
end

#*******************************
#           TOKENISE           *
#*******************************

# PORT: porter_stem.c TOK_INT
"Token types (porter_stem.c `toktype`)."
const TOK_INT = 0
# PORT: porter_stem.c TOK_FLOAT
const TOK_FLOAT = 1
# PORT: porter_stem.c TOK_WORD
const TOK_WORD = 2
# PORT: porter_stem.c TOK_PUNCT
const TOK_PUNCT = 3
# PORT: porter_stem.c TOK_UNKNOWN
const TOK_UNKNOWN = 4

# PORT: porter_stem.c issign
"Is `c` a sign (porter_stem.c)."
issign(c::Union{UInt8, UInt32})::Bool = c == 0x2d || c == 0x2b

# PORT: porter_stem.c isdigit as porter_isdigit
# (the macro replaces the C library's; here `isdigit` is Base's, so it has the package's prefix)
"Is `c` an ASCII digit (porter_stem.c)."
porter_isdigit(c::Union{UInt8, UInt32})::Bool = 0x30 <= c <= 0x39

# PORT: porter_stem.c list
"The list being built: its `head`, its open `tail` and a scratch term (porter_stem.c)."
struct list
    head::term_t
    tail::term_t
    tmp::term_t
end


# PORT: porter_stem.c tokenizeA
# DIVERGES: `call` gets the token as its own vector, not a pointer into the text.
"Split `in_` into tokens and give each to `call`; false when `call` fails (porter_stem.c)."
function tokenizeA(
    ld::PL_local_data{T}, in_::Vector{UInt8}, len::Int, call::F, closure::list
)::Bool where {T, F}
    p = 1
    while p <= len
        while p <= len && ccall(:iswspace, Cint, (Cuint,), in_[p]) != 0          # skip blanks
            p += 1
        end
        p > len && break

        st = p                                                     # start token
        type = TOK_UNKNOWN

        if in_[p] == 0x2d && len - p + 1 > 1 && porter_isdigit(in_[p + 1])
            p += 2
            type = TOK_INT
        elseif porter_isdigit(in_[p])
            p += 1
            type = TOK_INT
        end

        if type == TOK_INT
            while p <= len && porter_isdigit(in_[p])
                p += 1
            end
            if p + 1 <= len && in_[p] == 0x2e && porter_isdigit(in_[p + 1])
                p += 2
                type = TOK_FLOAT
                while p <= len && porter_isdigit(in_[p])
                    p += 1
                end
            end
            if p + 1 <= len &&
                (in_[p] == 0x65 || in_[p] == 0x45) &&
                (
                    porter_isdigit(in_[p + 1]) ||
                    (p + 2 <= len && issign(in_[p + 1]) && porter_isdigit(in_[p + 2]))
                )
                p += 2
                type = TOK_FLOAT
                while p <= len && porter_isdigit(in_[p])
                    p += 1
                end
            end

            if !call(ld, in_[st:(p - 1)], p - st, type, closure)
                PL_exception(ld, 0) != 0 && return false
                while p <= len && ccall(:iswalnum, Cint, (Cuint,), in_[p]) != 0
                    p += 1
                end
                call(ld, in_[st:(p - 1)], p - st, TOK_WORD, closure) || return false
            end
        elseif ccall(:iswalnum, Cint, (Cuint,), in_[p]) != 0
            while p <= len && ccall(:iswalnum, Cint, (Cuint,), in_[p]) != 0
                p += 1
            end
            call(ld, in_[st:(p - 1)], p - st, TOK_WORD, closure) || return false
        else
            p += 1
            call(ld, in_[st:st], 1, TOK_PUNCT, closure) || return false
        end
    end

    return true
end


# PORT: porter_stem.c tokenizeW
# DIVERGES: `call` gets the token as its own vector, not a pointer into the text.
"Split `in_` into tokens and give each to `call`; false when `call` fails (porter_stem.c)."
function tokenizeW(
    ld::PL_local_data{T}, in_::Vector{UInt32}, len::Int, call::F, closure::list
)::Bool where {T, F}
    p = 1
    while p <= len
        while p <= len && ccall(:iswspace, Cint, (Cuint,), in_[p]) != 0          # skip blanks
            p += 1
        end
        p > len && break

        st = p                                                     # start token
        type = TOK_UNKNOWN

        if in_[p] == 0x2d && len - p + 1 > 1 && porter_isdigit(in_[p + 1])
            p += 2
            type = TOK_INT
        elseif porter_isdigit(in_[p])
            p += 1
            type = TOK_INT
        end

        if type == TOK_INT
            while p <= len && porter_isdigit(in_[p])
                p += 1
            end
            if p + 1 <= len && in_[p] == 0x2e && porter_isdigit(in_[p + 1])
                p += 2
                type = TOK_FLOAT
                while p <= len && porter_isdigit(in_[p])
                    p += 1
                end
            end
            if p + 1 <= len &&
                (in_[p] == 0x65 || in_[p] == 0x45) &&
                (
                    porter_isdigit(in_[p + 1]) ||
                    (p + 2 <= len && issign(in_[p + 1]) && porter_isdigit(in_[p + 2]))
                )
                p += 2
                type = TOK_FLOAT
                while p <= len && porter_isdigit(in_[p])
                    p += 1
                end
            end

            if !call(ld, in_[st:(p - 1)], p - st, type, closure)
                PL_exception(ld, 0) != 0 && return false
                while p <= len && ccall(:iswalnum, Cint, (Cuint,), in_[p]) != 0
                    p += 1
                end
                call(ld, in_[st:(p - 1)], p - st, TOK_WORD, closure) || return false
            end
        elseif ccall(:iswalnum, Cint, (Cuint,), in_[p]) != 0
            while p <= len && ccall(:iswalnum, Cint, (Cuint,), in_[p]) != 0
                p += 1
            end
            call(ld, in_[st:(p - 1)], p - st, TOK_WORD, closure) || return false
        else
            p += 1
            call(ld, in_[st:st], 1, TOK_PUNCT, closure) || return false
        end
    end

    return true
end


# PORT: porter_stem.c unify_tokenA
"Add the token `s` to the list `l`: a number read from it, or an atom (porter_stem.c)."
function unify_tokenA(
    ld::PL_local_data{T}, s::Vector{UInt8}, len::Int, type::Int, l::list
)::Bool where {T}
    if type == TOK_INT || type == TOK_FLOAT
        PL_chars_to_term(ld, s[1:len], l.tmp) || return false
    else
        PL_put_atom_nchars(ld, l.tmp, len, s) || return false
    end

    return PL_unify_list(ld, l.tail, l.head, l.tail) && PL_unify(ld, l.head, l.tmp)
end

# PORT: porter_stem.c unify_tokenW
"As [`unify_tokenA`](@ref), for wide text (porter_stem.c)."
function unify_tokenW(
    ld::PL_local_data{T}, s::Vector{UInt32}, len::Int, type::Int, l::list
)::Bool where {T}
    if type == TOK_INT || type == TOK_FLOAT
        a = UInt8[s[i] % UInt8 for i in 1:len]
        PL_chars_to_term(ld, a, l.tmp) || return false
    else
        (PL_put_variable(ld, l.tmp) && PL_unify_wchars(ld, l.tmp, PL_ATOM, len, s)) ||
            return false
    end

    return PL_unify_list(ld, l.tail, l.head, l.tail) && PL_unify(ld, l.head, l.tmp)
end

# PORT: porter_stem.c pl_tokenize as pl_tokenize2_va
# (PL_register_foreign("tokenize_atom", 2, pl_tokenize, 0))
# DIVERGES: varargs.
"`tokenize_atom(+Text, -Tokens)` (porter_stem.c)."
function pl_tokenize2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    text = PL__t0
    tokens = PL__t0 + 1

    tail = PL_copy_term_ref(ld, tokens)
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)
    l = list(head, tail, tmp)

    s = PL_get_nchars(ld, text, CVT_ALL)
    if s !== nothing
        tokenizeA(ld, s[2], s[1], unify_tokenA, l) || return FFALSE
    else
        ws = PL_get_wchars(ld, text, CVT_ALL | CVT_EXCEPTION)
        ws === nothing && return FFALSE
        tokenizeW(ld, ws, length(ws), unify_tokenW, l) || return FFALSE
    end

    return PL_unify_nil(ld, l.tail) ? FTRUE : FFALSE
end

# PORT: porter_stem.c unify_stem
# SYNC: 10.1.21 3554226
"Add the stem of the token `s` to the list `l`; punctuation is skipped (porter_stem.c)."
function unify_stem(
    ld::PL_local_data{T}, s::Vector{UInt8}, len::Int, type::Int, l_::list
)::Bool where {T}
    type == TOK_PUNCT && return true
    (type == TOK_INT || type == TOK_FLOAT) && return unify_tokenA(ld, s, len, type, l_)

    if PL_unify_list(ld, l_.tail, l_.head, l_.tail)
        buf, l = unaccent_lower(s, len)
        return PL_unify_atom_nchars(ld, l_.head, stem_chars(buf, l), buf)
    end

    return false
end

# PORT: porter_stem.c pl_atom_to_stem_list as pl_atom_to_stem_list2_va
# (PL_register_foreign("atom_to_stem_list", 2, pl_atom_to_stem_list, 0))
# DIVERGES: varargs.
"`atom_to_stem_list(+Text, -Stems)` (porter_stem.c)."
function pl_atom_to_stem_list2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    text = PL__t0
    stems = PL__t0 + 1

    s = PL_get_nchars(ld, text, CVT_ALL)
    s === nothing && return FFALSE

    tail = PL_copy_term_ref(ld, stems)
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)
    l = list(head, tail, tmp)

    tokenizeA(ld, s[2], s[1], unify_stem, l) || return FFALSE

    return PL_unify_nil(ld, l.tail) ? FTRUE : FFALSE
end

# PORT: porter_stem.c install_porter_stem as nlp_porter_extension
"porter_stem.c's registration table."
const nlp_porter_extension = (
    PL_extension("porter_stem", 2, pl_stem2_va, PL_FA_VARARGS),
    PL_extension("unaccent_atom", 2, pl_unaccent2_va, PL_FA_VARARGS),
    PL_extension("tokenize_atom", 2, pl_tokenize2_va, PL_FA_VARARGS),
    PL_extension("atom_to_stem_list", 2, pl_atom_to_stem_list2_va, PL_FA_VARARGS)
)

# PORT: porter_stem.c install_porter_stem
# DIVERGES: binds the predicates into `m_` at `_EXT_PORTER_FIRST + k` (src/pl-ext.jl).
"Register the predicates of porter_stem.c in the module `m_` (porter_stem.c `install_porter_stem`)."
function install_porter_stem(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m_::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(nlp_porter_extension)
        bindForeign!(gd, ld, m_, e.predicate_name, e.arity, _EXT_PORTER_FIRST + k, e.flags)
    end
    return nothing
end
