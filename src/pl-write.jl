# UPSTREAM: swipl-devel src/pl-write.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-incl.h @ 18168e629eab
# UPSTREAM: swipl-devel src/os/pl-utf8.h @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-fli.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-atom.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value.
# THE WRITER (R1e). Since R1c the NaN helpers the reader needs to read `1.5NaN`: a NaN's payload
# is written as the float whose exponent field is replaced (`NaN_value`), and read back by putting
# the NaN exponent into it (`make_nan`). Since R1d the quoting rules the parser asks of a quoted
# name (`unquoted_atom`: may it be written without quotes? then it is no operator). Since R1e's
# CORE (user, 2026-10-07, decision 1b) the writer itself: the quoting rules with write options, the
# token layer that keeps tokens apart (`needSpace`, `PutOpenToken`, `PutToken`), atoms, strings,
# integers and rationals, `'$VAR'` terms, and `writeTerm2`'s state machine over an explicit stack —
# operators, lists, `{}`, Unicode bracket pairs, canonical compounds — and `PL_write_term`, which
# `term_to_atom/2` and `term_string/2` write with (src/pl-read.jl). Since group F (D-0123), what
# R1e refused (`NotPortedError`) is written as upstream writes it: a cyclic term, factorised to
# `@(Template, Substitutions)` (`writeTopTerm`, `reunify_acyclic_substitutions`; src/pl-prims.jl
# `PL_factorize_term`; decision 4a), `user:portray/1` when it is defined (`callPortray`, through
# `PL_call_predicate`; decision 3a), write_term's `portray_goal` (`put_write_options`) and `attributes(portray)`
# (`writeAttVar`: `'$attvar':portray_attvar/1`, AV10).
# Since R1e's floats, `format_float` (`~h`). Since R1e's write/1 family (the end of this file):
# write/1,2, writeq/1,2, writeln/1,2, print/1,2, write_term/2,3 and their options, nl/0,1, over
# the standard streams (src/os/pl-file.jl); since R1e's canonical write_canonical/1,2
# (`numberVars`). Since WR2: write_term/2,3's `integer_format`/`float_format` (through `do_format`) and
# `blobs(portray)` (`writeAtom`). Since PORT-F4: dicts (`writeDictStart`). Never: attributed variables, blobs other than the reserved symbols.
# Rows of pl-write.c that had no function of their own (LEFTROWS12) have one since MISCGAP1: `writeBlob` (the default blob text
# `<#hex>`; `writeAtom` does not call it, see there), `var_name_ptr` (called by `varName`), `write_wchars` (called by `write_chars`)
# and `mpz_get_str_ex` (called by `writeMPZ`).

# PORT: pl-write.c NaN_value
# DIVERGES: the exponent field is replaced on the bits (`reinterpret`), where upstream writes it
# through a union's bit-fields.
"The float whose digits stand for NaN `f`'s payload: its exponent field 0x3ff (pl-write.c)."
function NaN_value(f::Float64)::Float64
    u = reinterpret(UInt64, f)
    @assert (u >> 52) & 0x7ff == 0x7ff                  # NaN exponent
    return reinterpret(Float64, (u & ~(UInt64(0x7ff) << 52)) | (UInt64(0x3ff) << 52))
end

# PORT: pl-write.c make_nan
# DIVERGES: returns `(status, value)`, where upstream rewrites `*f`; the exponent field as in
# `NaN_value`.
"The NaN whose payload `f` writes (`1.5NaN`): `(NUM_OK, nan)`, or `(NUM_CONSTRANGE, f)` (pl-write.c)."
function make_nan(f::Float64)::Tuple{strnumstat, Float64}
    u = reinterpret(UInt64, f)
    d = reinterpret(Float64, u | (UInt64(0x7ff) << 52))  # NaN exponent
    isnan(d) && return (NUM_OK, d)
    return (NUM_CONSTRANGE, f)                          # 1.0NaN is in fact 1.0Inf
end

# ── formatting a float (pl-write.c), since R1e's floats ─────────────────────────────────────────

# PORT: pl-write.c writeNaN
# DIVERGES: returns the text (upstream fills a buffer and returns its length).
"The text of NaN `f`: its payload's float in `format_float`'s layout, then `NaN` — `1.5NaN` (pl-write.c)."
writeNaN(f::Float64)::String = format_float(NaN_value(f), 3, 'e') * "NaN"

# PORT: pl-write.c writeINF
# DIVERGES: returns the text; the sign is the float's sign bit (`ar_signbit`).
"The text of an infinity: `1.0Inf` or `-1.0Inf` (pl-write.c)."
writeINF(f::Float64)::String = signbit(f) ? "-1.0Inf" : "1.0Inf"

# PORT: pl-write.c format_special_float
# DIVERGES: returns the text, or `nothing` (upstream: its length, 0 for an ordinary float).
"The text of a NaN or an infinity, or `nothing` for a finite float (pl-write.c)."
function format_special_float(f::Float64)::Union{Nothing, String}
    isnan(f) && return writeNaN(f)
    isinf(f) && return writeINF(f)
    return nothing
end

# The shortest digits of `f` that read back as `f`, as dtoa's mode 0 gives them: the digit string
# (no trailing zeros; "0" for zero), the decimal point's position (`decpt`: the value is
# 0.DIGITS × 10^decpt) and the sign. DIVERGES — the DIGIT SOURCE ONLY (user, 2026-10-07): Julia's
# `Base.Ryu.reduce_shortest` (Ryu, shortest round-trip) in place of David Gay's dtoa (pl-dtoa.c),
# both the shortest decimal that rounds back to `f`; the float differential compares them.
function _dtoa_mode0(f::Float64)::Tuple{String, Int, Bool}
    sign = signbit(f)
    f == 0.0 && return ("0", 1, sign)
    sig, e10 = Base.Ryu.reduce_shortest(abs(f))
    s = string(sig)
    return (s, length(s) + Int(e10), sign)
end

# PORT: pl-write.c format_float
# DIVERGES: returns the text (upstream writes into `buf` of `size` and returns the length, the
# caller retrying with a larger buffer); the digits are `_dtoa_mode0`'s (Ryu's, see there).
"""
    format_float(f, N, E) -> String

`f` in fixed point or in exponential notation (`E`: `'e'` or `'E'`) with the fewest digits that
read back as `f` (pl-write.c): `~Nh` of format/2 — the exponential form when the exponent is past
`N` (and before `-N-1`); `N < 0` always exponential. `1.0e+22`, `1.0e-05`, `0.001`, `100.0`.
"""
function format_float(f::Float64, N::Int, E::Char)::String
    sp = format_special_float(f)
    sp === nothing || return sp

    s, decpt, sign = _dtoa_mode0(f)
    o = IOBuffer()
    nd = ncodeunits(s)                              # end-s

    sign && print(o, '-')

    if decpt <= 0                                   # decimal dot before
        e = decpt - 1
        if N < 0 || e < -N - 1
            print(o, s[1], '.')
            nd > 1 ? print(o, SubString(s, 2)) : print(o, '0')
            print(o, E, e < 0 ? "-" * lpad(string(-e), 2, '0') : lpad(string(e), 3, '0'))   # %c%03d
        else
            print(o, "0.")
            for _ in 1:(-decpt)
                print(o, '0')
            end
            print(o, s)
        end
    elseif N >= 0 && nd > decpt                     # decimal dot inside
        print(o, SubString(s, 1, decpt), '.', SubString(s, decpt + 1))
    else                                            # decimal dot after
        d = nd
        trailing = decpt - d
        exp = trailing + d - 1
        if N < 0 || exp >= N + d                    # over precision: use eE
            print(o, s[1], '.')
            d > 1 ? print(o, SubString(s, 2)) : print(o, '0')
            print(o, E, '+', lpad(string(exp), 2, '0'))     # %c+%02d
        else                                        # within precision trail with .0
            print(o, s)
            for _ in d:(decpt - 1)
                print(o, '0')
            end
            print(o, ".0")
        end
    end

    return String(take!(o))
end

# ── quoting (pl-write.c) ────────────────────────────────────────────────────────────────────────

# PORT: pl-write.c AT_LOWER
"atomType(): an atom written as it is: a lowercase identifier (pl-write.c)."
const AT_LOWER = 0
# PORT: pl-write.c AT_QUOTE
"atomType(): an atom that must be quoted (pl-write.c)."
const AT_QUOTE = 1
# PORT: pl-write.c AT_FULLSTOP
"atomType(): the atom `.`, quoted (pl-write.c)."
const AT_FULLSTOP = 2
# PORT: pl-write.c AT_SYMBOL
"atomType(): an atom of symbol characters (pl-write.c)."
const AT_SYMBOL = 3
# PORT: pl-write.c AT_SOLO
"atomType(): a single solo character (pl-write.c)."
const AT_SOLO = 4
# PORT: pl-write.c AT_SPECIAL
"atomType(): `[]` or `{}` (pl-write.c)."
const AT_SPECIAL = 5

# PORT: pl-write.c truePrologFlagNoLD
# DIVERGES: the local data is an argument (upstream's `GET_LD` reaches the calling thread's); a caller that has none
# (`atomType`, `unquoted_text`: their `dot_in_atom` test, see their DIVERGES) cannot call it yet.
"Whether the bit `flag` (a `PLFLAG_*`) of the local data's mask is set: `truePrologFlag` for a caller without `LD` (pl-write.c)."
function truePrologFlagNoLD(ld::PL_local_data, flag::Integer)::Bool
    return truePrologFlag(ld, flag)
end

# The value C's `char` gives a Latin-1 character `c`: x86-64's `char` is signed, so 0x80-0xFF come
# out negative. Upstream still reads a reserved symbol's text as plain `char`
# (`writeReservedSymbol`'s `putQuoted(*s++, …)`, `PutOpenToken(s[0], …)`, `Putc(*s, …)`), and the
# kernel passes the same value there. `atomType` and `writeText` cast to `unsigned char` since
# 765ef01 (the fix of an upstream defect, docs/upstream_reports.md #11) and no longer use this.
# DIVERGES (platform): this follows swipl on x86-64 — the oracle's platform, where `char` is
# signed. swipl's build pins no signedness, so it is the compiler's default per ABI: unsigned on
# Linux aarch64 (AAPCS64), signed on macOS arm64 (Apple's ABI departs here).
_signed_char(c::Int)::Int = c >= 0x80 ? c - 0x100 : c

# PORT: pl-write.c wr_is_symbol
# DIVERGES: the write options' flags, where upstream passes the options (NULL: no flags).
"Is `c` a symbol character for the writer with `flags` (pl-write.c)?"
wr_is_symbol(c::Int, flags::Int)::Bool =
    f_is_prolog_symbol(c) || (c == Int('`') && (flags & PL_WRT_BACKQUOTE_IS_SYMBOL) != 0)

# PORT: pl-write.c wr_is_solo
"May `c` be written as a bare single-character atom (pl-write.c)?"
function wr_is_solo(c::Int, flags::Int)::Bool
    f_is_prolog_solo(c) || return false
    (flags & PL_WRT_PATTERN_SYNTAX_SOLO) != 0 && return f_is_pattern_syntax(c)
    return true
end

# PORT: pl-write.c code_requires_quoted
"Must `c` be quoted when written to `fd` with `flags` (pl-write.c)?"
function code_requires_quoted(c::Int, fd::Union{Nothing, IOSTREAM}, flags::Int)::Bool
    c > 0x7f && (flags & PL_WRT_QUOTE_NON_ASCII) != 0 && return true
    fd !== nothing && Scanrepresent(c, fd) != 0 && return true
    return false
end

# PORT: pl-write.c text_has_combining
# DIVERGES: the text is a String, its characters taken in turn.
"Has the text a character of width 0 at or above U+0300 (a combining mark, a joiner…) (pl-write.c)?"
function text_has_combining(text::String)::Bool
    for ch in text
        c = Int(ch)
        c >= 0x300 && PL_wcwidth(c) == 0 && return true
    end
    return false
end

# PORT: pl-write.c atom_has_combining
# DIVERGES: the atom's text; a wide atom (`isUCSAtom`) is one with a character above 0xFF.
"Has the text atom with text `name` a combining character (pl-write.c)? A Latin-1 atom has none."
atom_has_combining(name::String)::Bool = _is_ucs_text(name) && text_has_combining(name)

# An atom or a string is held wide by upstream (`isUCSAtom`, ENC_WCHAR) when a character of its text
# is above 0xFF, and as ISO Latin-1 otherwise: upstream chooses the storage by that rule.
_is_ucs_text(text::String)::Bool = any(ch -> Int(ch) > 0xff, text)

# PORT: pl-write.c bracketPairAtom
# DIVERGES: returns `(found, open, close)`, where upstream writes them through pointers; the atom's
# text (`sym_text`), a reserved symbol having none (`get_atom_text`). ASCII `()` and `[]` are not
# bracket terms (upstream defect, fixed in b0eadba: `'[]'(a)` was written `[a]`).
"Is `a` a bracket-pair atom `'<open><close>'`, and which are its brackets (pl-write.c)?"
function bracketPairAtom(a::T)::Tuple{Bool, Int, Int} where {T}
    isTextAtom(a) || return (false, 0, 0)
    s = sym_text(a)
    length(s) == 2 || return (false, 0, 0)
    c0 = Int(s[1])
    c1 = Int(s[nextind(s, 1)])
    c0 >= 0x80 || return (false, 0, 0)              # ASCII () and [] are not bracket terms
    cl = f_paren_close(c0)
    if cl != -1 && cl == c1
        return (true, c0, cl)
    end
    return (false, 0, 0)
end

# PORT: pl-write.c atomType
# DIVERGES: the single-byte atom's text (`sym_text`), the stream and the flags of the write options
# (`nothing` and 0 for upstream's NULL options) and the module's `var_prefix` (0 by default;
# upstream's NULL options mean module `user`); `dot_in_atom` off (SWI-7's default); `[]` is a reserved symbol (`ATOM_nil`,
# written by `writeReservedSymbol`), so only `{}` is `AT_SPECIAL` by its text. Every character,
# the first included, goes to `code_requires_quoted` as an unsigned value (upstream defect, fixed
# in 765ef01: `quote_non_ascii(true)` left Latin-1 atoms unquoted).
"How the single-byte atom with text `name` must be written to `fd` with `flags` (pl-write.c `AT_*`)."
function atomType(
    name::String, fd::Union{Nothing, IOSTREAM}, flags::Int, var_prefix::Int=0
)::Int
    n = length(name)
    n == 0 && return AT_QUOTE
    c0 = Int(name[1])
    if f_is_prolog_atom_start(c0) ||
        (var_prefix != 0 && f_is_prolog_var_start(c0) && c0 != var_prefix)
        code_requires_quoted(c0, fd, flags) && return AT_QUOTE
        k = nextind(name, 1)
        left = n - 1
        while left > 0
            c = Int(name[k])
            (f_is_prolog_identifier_continue(c) && !code_requires_quoted(c, fd, flags)) ||
                break
            k = nextind(name, k)
            left -= 1
        end
        return left == 0 ? AT_LOWER : AT_QUOTE
    end
    if wr_is_symbol(c0, flags)
        n == 1 && c0 == Int('.') && return AT_FULLSTOP
        n >= 2 && c0 == Int('/') && name[nextind(name, 1)] == '*' && return AT_QUOTE
        for ch in name
            c = Int(ch)
            (wr_is_symbol(c, flags) && !code_requires_quoted(c, fd, flags)) ||
                return AT_QUOTE
        end
        return AT_SYMBOL
    end
    if n == 1 && c0 != Int('%')                     # % should be quoted!
        wr_is_solo(c0, flags) && return AT_SOLO
    end
    # a == ATOM_nil || a == ATOM_curl: ATOM_nil is SWI-7's `[]`, a reserved symbol, never the
    # text atom `'[]'` (written quoted: probed), so only `{}` is AT_SPECIAL by its text
    name == "{}" && return AT_SPECIAL
    return AT_QUOTE
end

"`atomType` with upstream's NULL options: no stream, no flags (as `unquoted_atom` asks)."
atomType(name::String, var_prefix::Int=0)::Int = atomType(name, nothing, 0, var_prefix)

# PORT: pl-write.c unquoted_text
# DIVERGES: the text is a String, its characters taken in turn (`text_next_char`); `dot_in_atom`
# off (SWI-7's default).
"May the text be written to `fd` with `flags` as an atom without quotes (pl-write.c)?"
function unquoted_text(text::String, fd::Union{Nothing, IOSTREAM}, flags::Int)::Bool
    isempty(text) && return false
    c = Int(text[1])
    i2 = nextind(text, 1)
    if i2 > ncodeunits(text)                        # single character atom
        wr_is_solo(c, flags) && return true
    elseif c >= 0x80                                # '<open><close>' prints like {}
        c2 = Int(text[i2])
        nextind(text, i2) > ncodeunits(text) && f_paren_close(c) == c2 && return true
    end
    if !f_is_prolog_atom_start(c)                   # Sequence of symbol chars
        for ch in text
            (f_is_prolog_symbol(Int(ch)) && !code_requires_quoted(Int(ch), fd, flags)) ||
                return false
        end
        return true
    end
    code_requires_quoted(c, fd, flags) && return false
    k = i2                                          # 1st char is ID_START
    while k <= ncodeunits(text)
        ch = Int(text[k])
        (f_is_prolog_identifier_continue(ch) && !code_requires_quoted(ch, fd, flags)) ||
            return false
        k = nextind(text, k)
    end
    return true
end

# PORT: pl-write.c unquoted_atomW
"May the wide atom with text `name` be written to `fd` with `flags` without quotes (pl-write.c)?"
unquoted_atomW(name::String, fd::Union{Nothing, IOSTREAM}, flags::Int)::Bool =
    unquoted_text(name, fd, flags)

# PORT: pl-write.c unquoted_atom
# DIVERGES: an atom is a wide (`isUCSAtom`) one when its text has a character above 0xFF, where
# upstream asks the atom's storage — which upstream chooses by the same rule; a reserved symbol
# (`[]`) is not a text atom (`PL_BLOB_TEXT`). `var_prefix` is module `user`'s, which the caller
# passes (upstream's `atomType(a, NULL)` reads the global module).
"May the text atom `a` be written without quotes (pl-write.c)?"
function unquoted_atom(a::T, var_prefix::Int=0)::Bool where {T}
    (is_reserved_symbol(a) || is_blob(a)) && return false
    name = sym_text(a)
    _is_ucs_text(name) && return unquoted_atomW(name, nothing, 0)
    return atomType(name, var_prefix) != AT_QUOTE
end

# PORT: pl-write.c atomIsVarName
# DIVERGES: the atom's text, a String.
"Is `name` a variable name for the var_prefix `prefix` (0: none) (pl-write.c)?"
function atomIsVarName(name::String, prefix::Int)::Bool
    isempty(name) && return false
    c0 = Int(name[1])
    if prefix != 0
        (c0 != prefix || (prefix != Int('_') && length(name) == 1)) && return false
    elseif !f_is_prolog_var_start(c0)
        return false
    end
    k = nextind(name, 1)
    while k <= ncodeunits(name)
        f_is_prolog_identifier_continue(Int(name[k])) || return false
        k = nextind(name, k)
    end
    return true
end

# PORT: pl-write.c atomIsAnyVarName
"Is `name` a variable name for some var_prefix (pl-write.c)?"
function atomIsAnyVarName(name::String)::Bool
    atomIsVarName(name, 0) && return true
    if length(name) > 1
        c0 = Int(name[1])
        return c0 < 0x80 && f_is_prolog_symbol(c0) && atomIsVarName(name, c0)
    end
    return false
end

# ── the options and the frames (pl-write.c) ─────────────────────────────────────────────────────

# PORT: pl-write.c W_OP_ARG
"writeTerm()'s location of a term: an operator's argument (pl-write.c)."
const W_OP_ARG = 1
# PORT: pl-write.c W_TOP
"writeTerm()'s location of a term: the top term (pl-write.c)."
const W_TOP = 0
# PORT: pl-write.c W_LIST_ARG
"writeTerm()'s location of a term: a list element (pl-write.c)."
const W_LIST_ARG = 0
# PORT: pl-write.c W_LIST_TAIL
"writeTerm()'s location of a term: a list's tail, behind `|` (pl-write.c)."
const W_LIST_TAIL = 0
# PORT: pl-write.c W_COMPOUND_ARG
"writeTerm()'s location of a term: `f(arg)` (pl-write.c)."
const W_COMPOUND_ARG = 0
# PORT: pl-write.c W_KEY
"writeTerm()'s location of a term: a dict key (pl-write.c)."
const W_KEY = 0
# PORT: pl-write.c W_VALUE
"writeTerm()'s location of a term: a dict value (pl-write.c)."
const W_VALUE = 0
# PORT: pl-write.c W_TAG
"writeTerm()'s location of a term: a dict tag (pl-write.c)."
const W_TAG = 0
# PORT: pl-write.c W_BLOCK_OP
"writeTerm()'s location of a term: the block of a `{}` or `[]` block operator (pl-write.c)."
const W_BLOCK_OP = 0
# PORT: pl-write.c W_PREFIX_ARG
"writeTerm()'s location of a term: `f arg` (pl-write.c)."
const W_PREFIX_ARG = W_OP_ARG
# PORT: pl-write.c W_POSTFIX_ARG
"writeTerm()'s location of a term: `arg f` (pl-write.c)."
const W_POSTFIX_ARG = W_OP_ARG
# PORT: pl-write.c W_INFIX_ARG1
"writeTerm()'s location of a term: `arg1 f arg2`'s left argument (pl-write.c)."
const W_INFIX_ARG1 = W_OP_ARG
# PORT: pl-write.c W_INFIX_ARG2
"writeTerm()'s location of a term: `arg1 f arg2`'s right argument (pl-write.c)."
const W_INFIX_ARG2 = W_OP_ARG

# PORT: pl-write.c wf_kind
"What remains of a level of `writeTerm` when its subterm is written (pl-write.c)."
@enum wf_kind begin
    WF_LEAF = 0             # no continuation
    WF_BRACE                # {Term}: the closing `}'
    WF_BRACKET              # «Term»: the closing bracket
    WF_LIST_ELEM            # [...]: after an element
    WF_LIST_TAIL            # [...|Tail]: after the tail
    WF_DOT_HEAD             # '[|]'(H,T): after H
    WF_DOT_TAIL             # '[|]'(H,T): after T
    WF_DICT_TAG             # Tag{...}: after Tag
    WF_DICT_KEY             # after a key
    WF_DICT_VALUE           # after a value
    WF_PREFIX_BLOCK         # after the block of a prefix op
    WF_PREFIX_ARG           # after the arg of a prefix op
    WF_POSTFIX_ARG          # after the arg of a postfix op
    WF_POSTFIX_BLOCK        # after the block of a postfix op
    WF_INFIX_ARG1           # after the left arg of an infix op
    WF_INFIX_BLOCK          # after the block of an infix op
    WF_INFIX_ARG2           # after the right arg of an infix op
    WF_CANON_ARG            # f(...): after an argument
end

# PORT: pl-write.c WF_SUB
"writeTerm2()'s return: write the subterm in `sub` (pl-write.c)."
const WF_SUB = 2

# PORT: pl-write.c wsub
"The subterm `writeTerm` writes next (pl-write.c)."
mutable struct wsub
    t::term_t
    prec::Int
    flags::Int
end

# PORT: pl-write.c wframe
# DIVERGES: the union's members are fields (`bclose`, `list`, `head`, `parens`); the functor is the
# atom's symbol (upstream: an `atom_t`). Since L1d step 7b the level holds TERM REFERENCES, as
# upstream (`t`, `arg`, the list's `list` and `head`), in a foreign frame of the level (`fid`),
# which `writeTerm` closes when the level is done. The dict members of the union (`u.dict.order`,
# `pairs`, `av`) are fields too (`dict_order`, `dict_pairs`, `dict_av`); the order is a `Vector{Int}`
# that `discard_wframe` drops, `nothing` for upstream's NULL.
"A level of `writeTerm`: what remains to be written when its subterm is done (pl-write.c)."
mutable struct wframe{T}
    fid::Int                        # foreign frame of the level
    depth::Int                      # options->depth to restore
    t::term_t                       # the term being written
    arg::term_t                     # work reference of the level
    functor::T
    arity::Int
    n::Int                          # argument or pair index
    op_pri::Int
    op_type::UInt8
    kind::wf_kind
    embrace::Bool                   # emit the closing brace
    bclose::Int                     # WF_BRACKET: closing bracket
    list::term_t                    # WF_LIST_*, WF_DOT_*: remainder of the list
    head::term_t
    parens::Int                     # WF_DOT_*: parens to close
    dict_order::Union{Nothing, Vector{Int}} # WF_DICT_*: the pair indexes in the order written
    dict_pairs::Int                 # WF_DICT_*: the number of pairs
    dict_av::term_t                 # WF_DICT_*: the key (`av+0`) and value (`av+1`) references of the level
end

wframe{T}(z::T) where {T} =
    wframe{T}(0, 0, 0, 0, z, 0, 0, 0, 0x00, WF_LEAF, false, 0, 0, 0, 0, nothing, 0, 0)

# PORT: pl-write.c write_options
# DIVERGES: the writer's database (`gd`: the operator table, `user:portray/1`) and local data (`ld`:
# a term is dereferenced through its bindings) are fields, where upstream reaches them through
# `GET_LD`; `integer_format` and `float_format` are texts and `spacing` a Symbol (`:standard`,
# `:next_argument`), where upstream holds atoms. The text atoms the writer compares a functor with
# (upstream's `ATOM_*`) are their keys, made once per write (`k_*`), and `FUNCTOR_isovar1`'s
# functor word (`isovar_fw`, L1d step 7b: `writeNumberVar` compares the functor cell with it);
# `writeTerm`'s stack (upstream's segstack, a local of each call) is a field, so a write
# allocates it once; a nested call (writeAttributes) stacks its levels above the caller's
# (`fbase`). `portray_goal`, `write_options` and `prec_opt` are term references, 0 for
# none (since group F, D-0123: write_term/2,3's `portray_goal` option, called by `callPortray`).
"The options of a write (pl-write.c)."
mutable struct write_options{T}
    flags::Int                      # PL_WRT_* flags
    max_depth::Int                  # depth limit
    depth::Int                      # current depth
    max_text::Int                   # Limit length for atoms/strings
    truncated::Bool                 # max_depth was exceeded
    integer_format::String          # How to format integers
    float_format::String            # How to format floats
    spacing::Symbol                 # Where to insert spaces
    m::module_t{T}                  # Module for operators (upstream's `module`, a keyword here)
    out::IOSTREAM                   # stream to write to
    portray_goal::term_t            # call/2 activated portray hook
    write_options::term_t           # original write options
    prec_opt::term_t                # term in write options with prec
    attvars::term_t                 # attvars whose attributes we write (upstream fix ace539d7, BP2)
    gd::PL_global_data{T}
    ld::PL_local_data{T}
    frames::Vector{wframe{T}}       # (writeTerm's stack)
    sub::wsub                       # (writeTerm's subterm)
    fbase::Int                      # frames[1:fbase] are the levels of the enclosing writeTerm calls
    k_curl::UInt64                  # ATOM_curl, '{}'
    k_dot::UInt64                   # ATOM_dot, '[|]'
    k_comma::UInt64                 # ATOM_comma
    k_bar::UInt64                   # ATOM_bar
    k_minus::UInt64                 # ATOM_minus
    k_fdot::UInt64                  # '.'
    k_divide::UInt64                # ATOM_divide
    isovar_fw::UInt64               # FUNCTOR_isovar1, '$VAR'/1's functor word
end

# PORT: pl-write.c WRITE_OPTIONS_DEFAULTS as write_options
# DIVERGES: a constructor, given what upstream's callers set after it: the stream, and the module
# (`user`); the database and local data (see `write_options`).
"Write options with upstream's defaults, writing to `out` (pl-write.c `WRITE_OPTIONS_DEFAULTS`)."
function write_options(
    gd::PL_global_data{T}, ld::PL_local_data{T}, out::IOSTREAM
)::write_options{T} where {T}
    return write_options{T}(
        0, 0, 0, -1, false, "~d", "~h", :standard, MODULE_user(gd), out, 0, 0, 0, 0, gd, ld,
        wframe{T}[], wsub(0, 0, 0), 0,
        sym_key(mk_sym(T, Symbol("{}"))), sym_key(mk_sym(T, Symbol("[|]"))),
        sym_key(mk_sym(T, Symbol(","))), sym_key(mk_sym(T, Symbol("|"))),
        sym_key(mk_sym(T, Symbol("-"))), sym_key(mk_sym(T, Symbol("."))),
        sym_key(mk_sym(T, Symbol("/"))),
        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, Symbol("\$VAR"))), 1)
    )
end

# Is a flag of `mask` set in the write options (upstream's `ison(options, mask)`)?
_ison(options::write_options, mask::Int)::Bool = (options.flags & mask) != 0

# Is `a` the text atom whose key is `k` (upstream compares atom handles: `functor == ATOM_…`)?
_is_text_atom_key(a::T, k::UInt64) where {T} = kind(a) === SYM && sym_key(a) == k

# PORT: pl-write.c out_var_prefix
# DIVERGES: no NULL module: the options always carry one (`write_options` sets `user`).
"The var_prefix character of the write's module, 0 for none (pl-write.c)."
out_var_prefix(options::write_options)::Int = options.m.var_prefix

# ── primitive writes (pl-write.c) ───────────────────────────────────────────────────────────────
# The token layer takes the stream, the flags and the var_prefix of the write options, where
# upstream takes the options: what it reads of them (`out`, `flags` and the module's `var_prefix`).
# Upstream's own callers that pass options with only a stream (`{.out = s}`: `separate_number`,
# `writeReservedSymbol`) pass flags 0 and no prefix (0, the default).

# PORT: pl-write.c TRUE_WITH_SPACE
"OK, and a space was emitted before the token (pl-write.c)."
const TRUE_WITH_SPACE = 2

# PORT: pl-write.c Putc
"Write character `c` to `s` (pl-write.c)."
Putc(c::Int, s::IOSTREAM)::Bool = Sputcode(c, s) != EOF

# PORT: pl-write.c PutString
# DIVERGES: the String's bytes, each written as a character (upstream's `unsigned char` loop): its
# callers pass ASCII.
"Write the bytes of `str` to `s` (pl-write.c)."
function PutString(str::String, s::IOSTREAM)::Bool
    for b in codeunits(str)
        Sputcode(Int(b), s) == EOF && return false
    end
    return true
end

# PORT: pl-write.c PutComma
"Write the comma between arguments, with a space for `spacing(next_argument)` (pl-write.c)."
PutComma(options::write_options)::Bool =
    if options.spacing === :next_argument
        PutString(", ", options.out)
    else
        PutString(",", options.out)
    end

# PORT: pl-write.c PutBar
"Write the bar of a list's tail, with a space for `spacing(next_argument)` (pl-write.c)."
PutBar(options::write_options)::Bool =
    if options.spacing === :next_argument
        PutString("| ", options.out)
    else
        PutString("|", options.out)
    end

# PORT: pl-write.c C_PREFIX_SIGN
"`lastc` flag: `-` as a prefix operator (pl-write.c)."
const C_PREFIX_SIGN = 0x00200000
# PORT: pl-write.c C_PREFIX_OP
"`lastc` flag: any prefix operator (pl-write.c)."
const C_PREFIX_OP = 0x00400000
# PORT: pl-write.c C_INFIX_OP
"`lastc` flag: any infix operator (pl-write.c)."
const C_INFIX_OP = 0x00800000
# PORT: pl-write.c C_MASK
"The `lastc` flags' bits (pl-write.c)."
const C_MASK = 0xffe00000

# PORT: pl-write.c isquote
"Is `c` a quote character for a write with `flags` (pl-write.c)?"
function isquote(c::Int, flags::Int)::Bool
    c == Int('"') && return true
    c == Int('\'') && return true
    c == Int('`') && (flags & PL_WRT_BACKQUOTE_IS_SYMBOL) == 0 && return true
    return false
end

# PORT: pl-write.c needSpace
"Must a space go between the last character written to `s` and `c` to keep them two tokens (pl-write.c)?"
function needSpace(c::Int, s::IOSTREAM, flags::Int, prefix::Int=0)::Bool
    if c == EOF
        s.lastc = EOF
        return false
    end
    s.lastc == EOF && return false

    if (s.lastc & C_PREFIX_SIGN) != 0 && (isDigit(c) || f_is_prolog_symbol(c))
        return true
    end
    if (s.lastc & C_PREFIX_OP) != 0 &&
        (c == Int('(') || c == Int('{') ||          # avoid op(...)
        f_is_prolog_symbol(c))                     # avoid not-a: reads as the prefix op, looks infix
        return true
    end
    (s.lastc & C_INFIX_OP) != 0 && c == Int('(') && return false

    s.lastc &= Int(~UInt32(C_MASK))

    if prefix != 0 && s.lastc == prefix && f_is_prolog_identifier_continue(c)    # avoid ?(a,x) -> a?x
        return true
    end

    lastc = s.lastc
    if (f_is_prolog_identifier_continue(lastc) && f_is_prolog_identifier_continue(c)) ||
        (f_is_prolog_symbol(lastc) && f_is_prolog_symbol(c)) ||
        (c == Int('(') && !(isPunctW(lastc) || isBlank(lastc))) ||
        (c == Int('\'') && isDigit(lastc)) ||
        (isquote(c, flags) && lastc == c)
        return true
    end

    return false
end

# PORT: pl-write.c PutOpenToken
"Write a space if `c` would join the last token written to `s`: 0 (error), 1, or `TRUE_WITH_SPACE` (pl-write.c)."
function PutOpenToken(c::Int, s::IOSTREAM, flags::Int, prefix::Int=0)::Int
    if needSpace(c, s, flags, prefix)
        Putc(Int(' '), s) || return 0
        return TRUE_WITH_SPACE
    end
    return 1
end

# PORT: pl-write.c PutToken
"Write the token `str` (ASCII) to `s`, a space before it where needed: 0, 1, or `TRUE_WITH_SPACE` (pl-write.c)."
function PutToken(str::String, s::IOSTREAM, flags::Int, prefix::Int=0)::Int
    if !isempty(str)
        rc = PutOpenToken(Int(codeunit(str, 1)), s, flags, prefix)
        rc == 0 && return 0
        PutString(str, s) || return 0
        return rc
    end
    return 1
end

# PORT: pl-write.c PutStringN
# DIVERGES: a byte vector (upstream's `const char *` and `length`): each byte is written as a character (the
# `unsigned char` loop), so an ISO Latin-1 text above 127 is the code point of that value.
"Write the bytes of `bytes` to `s`, each as a character (pl-write.c)."
function PutStringN(bytes::Vector{UInt8}, s::IOSTREAM)::Bool
    for b in bytes
        Sputcode(Int(b), s) == EOF && return false
    end
    return true
end

# PORT: pl-write.c PutWStringN
# DIVERGES: the text is a `Vector{Cwchar_t}` and `length` the number of its characters from the first (upstream's
# `const wchar_t *` and a count of characters, not `wchar_t` units); `SIZEOF_WCHAR_T` is 4, so `get_wchar` is the
# element itself: no UTF-16 surrogate pair is joined.
"Write the first `length` wide characters of `str` to `s` (pl-write.c)."
function PutWStringN(str::AbstractVector{Cwchar_t}, length::Int, s::IOSTREAM)::Bool
    i = 1
    while length > 0
        length -= 1
        c = Int(str[i])                         # str = get_wchar(str, &c)
        i += 1
        Putc(c, s) || return false
    end
    return true
end

# PORT: pl-write.c wcs_backskip
# DIVERGES: the position is a 1-based index into the text (upstream's `const wchar_t *`) and the result is the index
# `len` characters before it; `SIZEOF_WCHAR_T` is 4, so no UTF-16 trail surrogate is skipped (upstream's `#else` branch).
"The index `len` characters before the index `s` of a wide text (pl-write.c)."
function wcs_backskip(s::Int, len::Int)::Int
    return s - len
end

# PORT: pl-write.c PutTokenN
# DIVERGES: the text is a byte vector, `options->out` and `options->flags` are the arguments (`$put_token/2`
# makes its `write_options` with the stream only, so the flags are 0).
"Write the ISO Latin-1 token `bytes` to `s`, a space before it where needed: 0, 1, or `TRUE_WITH_SPACE` (pl-write.c)."
function PutTokenN(bytes::Vector{UInt8}, s::IOSTREAM, flags::Int)::Int
    if !isempty(bytes)
        rc = PutOpenToken(Int(bytes[1]), s, flags)
        rc == 0 && return 0
        PutStringN(bytes, s) || return 0
        return rc
    end
    return 1
end

# PORT: pl-write.c PutVarPrefix
"Write the var_prefix character of the output module before a variable name that does not start with it (pl-write.c)."
function PutVarPrefix(options::write_options)::Bool
    prefix = out_var_prefix(options)

    PutOpenToken(prefix, options.out, options.flags, prefix) != 0 || return false
    Putc(prefix, options.out) || return false
    options.out.lastc = EOF                     # no space after the prefix

    return true
end

# PORT: pl-write.c PutVarName
"Write the name of an unbound variable, `_123` (pl-write.c)."
function PutVarName(name::String, options::write_options)::Bool
    prefix = out_var_prefix(options)

    if prefix != 0 && (isempty(name) ? 0 : Int(codeunit(name, 1))) != prefix
        PutVarPrefix(options) || return false
    end

    return PutToken(name, options.out, options.flags, out_var_prefix(options)) != 0
end

# PORT: pl-write.c PutElipsis
"Write `…` (`...` where the stream cannot represent it), a space before it if `first` (pl-write.c)."
function PutElipsis(first::Bool, options::write_options)::Bool
    rc = 1
    out = options.out
    if Scanrepresent(Int(0x2026), out) == 0
        if first
            rc = PutOpenToken(Int(0x2026), out, options.flags, out_var_prefix(options))
            rc == 0 && return false
        end
        Sputcode(Int(0x2026), out) == -1 && return false
        return rc != 0
    else
        if first
            rc = PutOpenToken(Int('.'), out, options.flags, out_var_prefix(options))
            rc == 0 && return false
        end
        PutString("...", out) || return false
        return rc != 0
    end
end

# PORT: pl-write.c PutOpenBrace
"Write `(` around a term, a space before it where needed: 0, 1, or `TRUE_WITH_SPACE` (pl-write.c)."
function PutOpenBrace(options::write_options)::Int
    rc = PutOpenToken(Int('('), options.out, options.flags)
    rc == 0 && return 0
    Putc(Int('('), options.out) || return 0
    return rc
end

# PORT: pl-write.c PutCloseBrace
"Write `)` (pl-write.c)."
PutCloseBrace(s::IOSTREAM)::Bool = Putc(Int(')'), s)

# PORT: pl-write.c unicode_quoted_escape
"Must `c` be escaped in a quoted atom or string: its width is undefined (pl-write.c)?"
unicode_quoted_escape(c::Int)::Bool = PL_wcwidth(c) < 0

# PORT: pl-write.c putQuoted
"Write `c` inside a text quoted by `quote`: the number of characters written, or -1 (pl-write.c)."
function putQuoted(c::Int, qc::Int, flags::Int, stream::IOSTREAM)::Int
    if (flags & PL_WRT_CHARESCAPES) != 0
        if !unicode_quoted_escape(c) && c != qc && c != Int('\\') &&
            Scanrepresent(c, stream) == 0
            Putc(c, stream) || return -1
        else
            esc = if c == qc
                string(Char(c))
            elseif c == 7
                "a"
            elseif c == Int('\b')
                "b"
            elseif c == Int('\t')
                "t"
            elseif c == Int('\n')
                "n"
            elseif c == 11
                "v"
            elseif c == Int('\r')
                "r"
            elseif c == Int('\f')
                "f"
            elseif c == Int('\\')
                "\\"
            elseif (flags & PL_WRT_CHARESCAPES_UNICODE) != 0
                # `%04X`, `%08X` of an `int`: a negative one is its two's complement
                h = uppercase(string(c % UInt32; base=16))
                c <= 0xffff ? "u" * lpad(h, 4, '0') : "U" * lpad(h, 8, '0')
            else
                "x" * uppercase(string(c % UInt32; base=16)) * "\\"
            end
            (Putc(Int('\\'), stream) && PutString(esc, stream)) || return -1
            return 1 + ncodeunits(esc)              # `esc` is ASCII
        end
    else
        Putc(c, stream) || return -1
        if c == qc                               # write ''
            Putc(c, stream) || return -1
            return 2
        end
    end
    return 1
end

# PORT: pl-write.c writeAtomText
# DIVERGES: `text` is a vector of `len` elements (`len` in bytes upstream, and for `ENC_WCHAR` times `sizeof(wchar_t)`; -1: up to
# the first 0 element or the vector's end, upstream's `strlen`/`wcslen`), the bytes of the encodings `ENC_ANSI` (Latin-1 here),
# `ENC_ISO_LATIN_1`, `ENC_UTF8`, or for `ENC_WCHAR` a `Vector{Int32}` of wide characters; a `len` past the vector is cut to
# its end (upstream reads past it). Its characters, as `text_next_char` (src/os/pl-stream.jl) reads them, are put into a
# `String` for `unquoted_text` and `text_has_combining` (which take a String); a text with a character that is no code point
# (`VALID_CODE_POINT`) cannot be one, and is written quoted. Another encoding, or one that does not fit the vector's
# element type, is an `ArgumentError` (upstream's `text_next_char` answers -1 without moving: a loop that does not end).
"""
    writeAtomText(s, text, len, enc) -> Int

Write `text` to `s` as an atom, quoted and escaped where that is needed to read it back (the `%As` of `Svfprintf`):
the number of characters written, or -1 (pl-write.c).
"""
function writeAtomText(
    s::IOSTREAM, text::AbstractVector{T}, len::Int, enc::IOENC
)::Int where {T <: Union{UInt8, Int32}}
    flags = PL_WRT_CHARESCAPES
    fits = if T === Int32
        enc == ENC_WCHAR
    else
        enc == ENC_ANSI || enc == ENC_ISO_LATIN_1 || enc == ENC_UTF8
    end
    if !fits
        throw(ArgumentError("writeAtomText: the encoding $enc does not fit text of $T"))
    end
    if len == -1
        z = findfirst(iszero, text)
        len = z === nothing ? length(text) : z - 1
    end
    len = min(len, length(text))
    chars = Int[]
    i = 1
    while i <= len                                  # `p < e`
        i, c = text_next_char(text, i, enc)
        push!(chars, c)
    end
    printed = 0
    if all(VALID_CODE_POINT, chars)
        str = String(Char.(chars))
        if unquoted_text(str, s, flags) && !text_has_combining(str)
            for c in chars
                Putc(c, s) || return -1
                printed += 1
            end
            return printed
        end
    end
    quote_c = Int('\'')
    Putc(quote_c, s) || return -1
    printed += 1
    for c in chars
        n = putQuoted(c, quote_c, flags, s)
        n < 0 && return -1
        printed += n
    end
    Putc(quote_c, s) || return -1
    printed += 1
    return printed
end

# ── atoms, strings and numbers (pl-write.c) ─────────────────────────────────────────────────────

# PORT: pl-write.c write_chars
# DIVERGES: the `n` characters of `cs` from index `from` (a Latin-1 text's bytes are the characters below 256, so one function
# serves both encodings): upstream's `write_chars` is `write_wchars` here.
"Write `n` characters of `cs` from `from`, inside quotes `quote` (0: none) (pl-write.c)."
function write_chars(
    cs::Vector{Char}, from::Int, n::Int, qc::Int, options::write_options
)::Bool
    return write_wchars(cs, from, n, qc, options)
end

# PORT: pl-write.c write_wchars
# DIVERGES: the `n` characters of `cs` from index `from` (upstream's `s` and `len`, `get_wchar` stepping over a UTF-16 pair is a
# `Char` here); written unquoted one by one (`PutWStringN`, `PutStringN`).
"Write `n` wide characters of `cs` from `from`, inside quotes `quote` (0: none) (pl-write.c)."
function write_wchars(
    cs::Vector{Char}, from::Int, n::Int, qc::Int, options::write_options
)::Bool
    for i in from:(from + n - 1)
        if qc != 0
            putQuoted(Int(cs[i]), qc, options.flags, options.out) < 0 && return false
        else
            Putc(Int(cs[i]), options.out) || return false
        end
    end
    return true
end

# PORT: pl-write.c writeText
# DIVERGES: the text is a String, `wide` saying whether upstream holds it as ENC_WCHAR (see
# `_is_ucs_text`); the first character goes to `PutOpenToken` as an unsigned value (upstream
# defect, fixed in 765ef01: `dynamic é` was written `dynamicé` where `char` is signed).
"Write `txt` inside quotes `quote` (0: none), cut to `max_text`: 0, 1, or `TRUE_WITH_SPACE` (pl-write.c)."
function writeText(txt::String, wide::Bool, qc::Int, options::write_options)::Int
    rc = 1
    len = length(txt)
    len == 0 && return 1
    out = options.out
    first = Int(txt[1])                             # (unsigned char)s[0]

    if options.max_text >= 0
        if len > options.max_text
            mt = options.max_text
            sl = min(mt, mt ÷ 2)                    # suffix len
            pl = mt - sl                            # prefix len
            quoted_ellipsis = false
            cs = collect(txt)

            options.truncated = true

            if qc == 0 && _ison(options, PL_WRT_QUOTED)
                quoted_ellipsis = true
                qc = Int('\'')
                rc = PutOpenToken(qc, out, options.flags, out_var_prefix(options))
                (rc != 0 && Putc(qc, out)) || return 0
            end

            if pl > 0
                if qc == 0
                    rc = PutOpenToken(first, out, options.flags, out_var_prefix(options))
                    rc == 0 && return 0
                end
                write_chars(cs, 1, pl, qc, options) || return 0
                PutElipsis(false, options) || return 0
            else
                rc = PutElipsis(true, options) ? 1 : 0
                rc == 0 && return 0
            end
            write_chars(cs, len - sl + 1, sl, qc, options) || return 0
            if rc != 0 && quoted_ellipsis
                Putc(qc, out) || return 0
            end
            return rc
        end
    end

    if qc == 0
        rc = PutOpenToken(first, out, options.flags, out_var_prefix(options))
        rc == 0 && return 0
    end
    for ch in txt
        if qc != 0
            putQuoted(Int(ch), qc, options.flags, out) < 0 && return 0
        else
            Putc(Int(ch), out) || return 0
        end
    end
    return rc
end

# PORT: pl-write.c writeReservedSymbol
# DIVERGES: the symbol's name is its text (`sym_text`), each byte as C's signed `char`.
"Write the reserved symbol `atom`: `[]`, else `C'name'` when quoted (pl-write.c)."
function writeReservedSymbol(fd::IOSTREAM, atom::T, flags::Int)::Bool where {T}
    is_nil(atom) && return PutToken("[]", fd, 0) != 0

    bytes = codeunits(sym_text(atom))
    if (flags & PL_WRT_QUOTED) != 0
        qc = Int('\'')

        if PutOpenToken(Int('C'), fd, 0) != 0 && Putc(Int('C'), fd) && Putc(qc, fd)
            for b in bytes
                putQuoted(_signed_char(Int(b)), qc, flags, fd) < 0 && return false
            end
            return Putc(qc, fd)
        end
    end

    !isempty(bytes) && PutOpenToken(_signed_char(Int(bytes[1])), fd, 0) == 0 && return false
    for b in bytes
        Putc(_signed_char(Int(b)), fd) || return false
    end
    return true
end

# PORT: pl-write.c writeUCSAtom
# DIVERGES: the wide atom's text (the `write_ex` of upstream's `ucs_atom` blob type).
"Write the wide atom with text `name`, quoted where `quoted(true)` needs it (pl-write.c)."
function writeUCSAtom(name::String, options::write_options)::Bool
    if _ison(options, PL_WRT_QUOTED) &&
        (!unquoted_atomW(name, options.out, options.flags) || atom_has_combining(name))
        qc = Int('\'')

        return PutOpenToken(qc, options.out, options.flags, out_var_prefix(options)) != 0 &&
               Putc(qc, options.out) &&
               writeText(name, true, qc, options) != 0 &&
               Putc(qc, options.out)
    else
        return writeText(name, true, 0, options) != 0
    end
end

# PORT: pl-write.c writeBlob
# DIVERGES: the atom is found by its word in `options.gd.atoms`; for a `PL_BLOB_NOCOPY` blob upstream's `%p` of `atom->name` (a
# C pointer) is the blob's word in hex, `0x...`. NOT CALLED by `writeAtom`: a blob made by `mk_blob` has no record in the atom
# table (no payload), and `writeAtom` writes it as `<type>(0x<handle>)` (its DIVERGES); a blob of the atom table with no
# `write` hook has this text.
"Write the blob `a` of the atom table as its payload: `<#` and the bytes in hexadecimal, `>` (pl-write.c)."
function writeBlob(a::UInt64, options::write_options)::Bool
    at = atomValue(options.gd.atoms, a)
    digits = "0123456789abcdef"

    if at.type.flags & PL_BLOB_NOCOPY != 0
        return PutString("<#0x" * string(a; base=16) * ">", options.out)
    end

    PutString("<#", options.out) || return false
    for i in 1:(at.length)
        b = at.name[i]
        Putc(Int(digits[Int(b >> 4) + 1]), options.out) || return false
        Putc(Int(digits[Int(b & 0x0f) + 1]), options.out) || return false
    end

    return PutString(">", options.out)
end

# PORT: pl-fli.c blob_write_usc_atom
# DIVERGES: placed after `writeUCSAtom` and `write_options`, which it calls (pl-fli.jl is loaded before pl-write.jl); the
# context is the `write_options` and the atom its text (as `writeUCSAtom`'s); the answer is 1 or -1 as upstream's callback
# gives it (the `ucs_atom` type's `write_ex`, which the kernel's `PL_blob_t` does not carry).
"The `write_ex` hook of the wide text atoms: 1 where `writeUCSAtom` wrote the atom `name`, else -1 (pl-fli.c)."
function blob_write_usc_atom(name::String, options::write_options)::Int
    rc = writeUCSAtom(name, options)                        # bool rc = writeUCSAtom(a, context)
    return rc ? 1 : -1                                      # return rc ? 1 : -1
end

# PORT: pl-write.c writeAtom
# DIVERGES: an atom is a symbol: a reserved symbol is written by its blob type's `write`
# (`writeReservedSymbol`), a wide text atom by its `write_ex` (`writeUCSAtom`), a single-byte one
# here — so, as upstream, only the last can return `TRUE_WITH_SPACE`. No released blobs, no other
# blob types. `PL_WRT_BLOB_PORTRAY` (write_term/2,3's `blobs(portray)`): a symbol that is no text
# atom (`is_reserved_symbol` or `is_blob`, where upstream tests `PL_BLOB_TEXT`) is offered to
# portray/1 (WR2).
"Write the atom `a`: 0, 1, or `TRUE_WITH_SPACE` (pl-write.c)."
function writeAtom(a::T, options::write_options{T})::Int where {T}
    if _ison(options, PL_WRT_BLOB_PORTRAY) && (is_reserved_symbol(a) || is_blob(a)) &&
        options.gd.halt_cleaning <= CLN_PROLOG && !is_nil(a)
        ld = options.ld
        fid = PL_open_foreign_frame(ld)
        av = PL_new_term_ref(ld)
        PL_put_atom(ld, av, a)
        rc = callPortray(av, 1200, options)
        PL_close_foreign_frame(ld, fid)
        rc == 1 && return 1
        rc == 0 || return 0                         # error
    end

    if is_blob(a)                                   # atom->type->write (a blob type's)
        # MUTEX1: a blob type with a `write` hook (`PL_blob_t.write`) is written by it, raw, and `!Sferror(options->out)` decides, as upstream's
        # `(*atom->type->write)(options->out, a, options->flags) && !Sferror(options->out)`. DIVERGES: the call is static, one `isa`
        # test per hook the kernel has (the gate refuses a runtime dispatch on a function held in a field: JET_DISPATCH_ALLOWED);
        # the hooks are `write_mutexref` (src/pl-mutex.jl), `write_clause_ref`, `write_record_ref` (src/pl-dbref.jl),
        # `write_undo_ref` (src/pl-undo.jl), `write_stream_ref` (src/os/pl-file.jl), `write_thread_handle`,
        # `write_message_queue_ref` (src/pl-thread.jl), `write_locale_ref` (src/os/pl-locale.jl), `write_trie_ref` (src/pl-trie.jl)
        # and `write_closure` (src/pl-wrap.jl); a type's new `write` hook adds its test here.
        hook = atomValue(options.gd.atoms, blob_handle(a)).type.write
        if hook isa typeof(write_mutexref)
            return if (
                write_mutexref(options.ld, options.out, blob_handle(a), options.flags) &&
                Sferror(options.out) == 0
            )
                1
            else
                0
            end
        end
        if hook isa typeof(write_clause_ref)
            return if (
                write_clause_ref(options.ld, options.out, blob_handle(a), options.flags) &&
                Sferror(options.out) == 0
            )
                1
            else
                0
            end
        end
        if hook isa typeof(write_record_ref)
            return if (
                write_record_ref(options.ld, options.out, blob_handle(a), options.flags) &&
                Sferror(options.out) == 0
            )
                1
            else
                0
            end
        end
        if hook isa typeof(write_undo_ref)
            return if (
                write_undo_ref(options.ld, options.out, blob_handle(a), options.flags) &&
                Sferror(options.out) == 0
            )
                1
            else
                0
            end
        end
        if hook isa typeof(write_locale_ref)
            ok = write_locale_ref(options.ld, options.out, blob_handle(a), options.flags)
            return ok && Sferror(options.out) == 0 ? 1 : 0
        end
        if hook isa typeof(write_stream_ref)
            ok = write_stream_ref(options.ld, options.out, blob_handle(a), options.flags)
            return ok && Sferror(options.out) == 0 ? 1 : 0
        end
        if hook isa typeof(write_thread_handle)
            ok = write_thread_handle(options.ld, options.out, blob_handle(a), options.flags)
            return ok && Sferror(options.out) == 0 ? 1 : 0
        end
        if hook isa typeof(write_message_queue_ref)
            ok = write_message_queue_ref(
                options.ld, options.out, blob_handle(a), options.flags
            )
            return ok && Sferror(options.out) == 0 ? 1 : 0
        end
        if hook isa typeof(write_trie_ref)
            ok = write_trie_ref(options.ld, options.out, blob_handle(a), options.flags)
            return ok && Sferror(options.out) == 0 ? 1 : 0
        end
        if hook isa typeof(write_memfile_symbol)    # packages/clib/memfile.jl (S13CMEMF)
            ok = write_memfile_symbol(
                options.ld, options.out, blob_handle(a), options.flags
            )
            return ok && Sferror(options.out) == 0 ? 1 : 0
        end
        if hook isa typeof(write_closure)
            ok = write_closure(options.ld, options.out, blob_handle(a), options.flags)
            return ok && Sferror(options.out) == 0 ? 1 : 0
        end
        # the `unavailable` type's `write` hook (a dead blob of `read_term/2,3`'s `blob(dead)`): `write_unavailable`
        # DIVERGES: a branch here, no per-type hook; the stored text is emitted code point by code point, no token separation.
        if atomValue(options.gd.atoms, blob_handle(a)).type === unavailable_blob
            return if write_unavailable(
                options.gd.atoms, options.out, blob_handle(a), options.flags
            )
                1
            else
                0
            end
        end
        # DIVERGES: no payload and no `write` hook of the type (MUTEX1: a type's hook is called above): `<type>(0x<handle>)`, the shape of a
        # stream's `write` (pl-file.c `write_stream_ref`); upstream's default (`writeBlob`) prints the
        # payload as `<#hex>`.
        return if PutToken(
            "<" * string(blob_type(a)) * ">(0x" * string(blob_handle(a); base=16) * ")",
            options.out,
            0
        ) != 0 &&
            Sferror(options.out) == 0
            1
        else
            0
        end
    end
    if is_reserved_symbol(a)                        # atom->type->write
        return if (
            writeReservedSymbol(options.out, a, options.flags) && Sferror(options.out) == 0
        )
            1
        else
            0
        end
    end
    text = sym_text(a)
    if _is_ucs_text(text)                           # atom->type->write_ex
        return (writeUCSAtom(text, options) && Sferror(options.out) == 0) ? 1 : 0
    end

    if _ison(options, PL_WRT_QUOTED)
        t = atomType(text, options.out, options.flags, out_var_prefix(options))
        # `atom_has_combining`: a single-byte atom has no combining character
        if t == AT_LOWER || t == AT_SYMBOL || t == AT_SOLO || t == AT_SPECIAL
            return writeText(text, false, 0, options)
        else                                        # AT_QUOTE, AT_FULLSTOP
            qc = Int('\'')

            rc = PutOpenToken(qc, options.out, options.flags, out_var_prefix(options))
            (
                rc != 0 && Putc(qc, options.out) &&
                writeText(text, false, qc, options) != 0 &&
                Putc(qc, options.out)
            ) || return 0

            return rc
        end
    else
        return writeText(text, false, 0, options)
    end
end

# PORT: pl-write.c writeAtomToStream
# DIVERGES: the database and the local data are arguments; the default write options (`WRITE_OPTIONS_DEFAULTS`, module `user`)
# come from the constructor `write_options(gd, ld, out)`.
"Write the text of the atom `atom` to `s`, unquoted (pl-write.c)."
function writeAtomToStream(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM, atom::T
)::Bool where {T}
    options = write_options(gd, ld, s)

    return writeAtom(atom, options) != 0
end

# ORIGINAL: the body of scanLiveBlobs' loop that writes one candidate blob to a memory stream (`Sopenmem`, UTF-8,
# `PL_WRT_QUOTED`: its `write` hook, here `writeAtom`) and compares the bytes with the text read.
"Whether the blob `sym` writes (quoted, UTF-8) as the first `len` bytes of `text`."
function _live_blob_writes_as(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sym::T, text::AbstractVector{UInt8},
    len::Int
)::Bool where {T}
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    outlen = Ref(0)
    s = Sopenmem(ld, bufp, outlen, "w")
    s === nothing && return false
    s.encoding = ENC_UTF8
    options = write_options(gd, ld, s)
    options.flags = PL_WRT_QUOTED
    eq = writeAtom(sym, options) != 0
    Sflush(s)
    b = bufp[]
    eq = eq && b !== nothing && outlen[] == len && view(b, 1:len) == view(text, 1:len)
    return Sclose(s) == 0 && eq
end

# PORT: pl-atom.c scanLiveBlobs
# DIVERGES: placed after `writeAtom` (the `write` hook of every blob type here is a branch of it; pl-atom.jl is loaded
# before it) and takes the database and the engine (the interface symbols of the atoms, `atomSymbol`: an atom that
# has none is no term a program can hold and is skipped, as `current_blob/2` skips it). The "data pointer" of a blob
# (`atom->name`) is its atom word here (the kernel has no C addresses), the number its writer prints
# (`<type>(0x<word>)`). The `btype->write` test is dropped (every type is written by `writeAtom`), and so are
# the atom GC's tests (`ATOM_garbage_collected`, `bump_atom_references`, `PL_unregister_atom`, `atom->name` NULL:
# no atom is released here). The answer is `(found, ambiguous)`.
"""
    scanLiveBlobs(gd, ld, type_name, addr, by_addr, text, len) -> (found, ambiguous)

The blob that writes as the first `len` bytes of `text`, found by scanning the atom table: the candidates are the
atoms whose word is `addr` if `by_addr`, else those of the blob type named `type_name`. `found` is an atom word, or
0 if there is no match or more than one (`ambiguous`) (pl-atom.c).
"""
function scanLiveBlobs(
    gd::PL_global_data{T}, ld::PL_local_data{T}, type_name::String, addr::UInt64,
    by_addr::Bool,
    text::AbstractVector{UInt8}, len::Int
)::Tuple{UInt64, Bool} where {T}
    atoms = ld.atoms
    found = UInt64(0)
    index = 1
    i = MSB(index)
    last = false
    while !last
        upto = 2 << i
        high = atoms.highest
        b = atoms.array[i + 1]
        if upto >= high
            upto = high
            last = true
        end

        if b === nothing
            index = max(index, upto)
        else
            while index < upto
                at = b[index - (1 << i) + 1]
                btype = at.type
                if ATOM_IS_VALID(at.references) && btype !== ATOM_TYPE_INVALID &&
                    (by_addr ? at.atom == addr : btype.name == type_name)
                    sym = atomSymbol(ld.atom_symbols, index)
                    if sym !== nothing && _live_blob_writes_as(gd, ld, sym, text, len)
                        found != 0 && return (UInt64(0), true)      # ambiguous: refuse to guess
                        found = at.atom
                    end
                end
                index += 1
            end
        end
        i += 1
    end
    return (found, false)
end

# PORT: pl-atom.c lookupLiveBlob
# DIVERGES: the database and the engine are arguments, the answer is an atom word (0: none), and the address that
# selects the candidates is the atom word (see `scanLiveBlobs`): the form `<type>(0x<atom word>)` a kernel blob
# writes is the named divergence (upstream prints a C address). The type is the atom word of its name (upstream's
# `atom_t`), read as the text of the atom (`PL_blob_t.name` is a string here).
"""
    lookupLiveBlob(gd, ld, type_name, text, len) -> atom_t

The blob of type `type_name` that writes as `text`, or 0 if there is no match or more than one (pl-atom.c). Used for
`read_term/2,3` with `blob(resolve)`: first the atom whose address is the first argument, else every blob of the type.
"""
function lookupLiveBlob(
    gd::PL_global_data{T}, ld::PL_local_data{T}, type_name::UInt64,
    text::AbstractVector{UInt8}, len::Int
)::UInt64 where {T}
    ta = atomValue(ld.atoms, type_name)
    tname = String(ta.name[1:(ta.length)])
    addr = blob_address(text, len)
    if addr !== nothing
        found, ambiguous = scanLiveBlobs(gd, ld, "", addr, true, text, len)
        (found != 0 || ambiguous) && return found
    end
    return first(scanLiveBlobs(gd, ld, tname, UInt64(0), false, text, len))
end

# ORIGINAL: the VALUE a number's or a string's term reference holds, read once on its word (L1d step
# 7b) — where upstream's `PL_get_number` and `PL_get_text` read the indirect: a value word's value
# (`_value_term`: a tagged integer's term, or the value-table entry, a slot's side value too).
"The number or string term reference `t` holds, as a term (the value read on its word)."
function _wr_value(ld::PL_local_data{T}, t::term_t)::T where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # word w = valHandle(t)
    k == DU_VALUE && return _value_term(ld, w)
    throw(_slot_word_error(w))
end

# PORT: pl-write.c writeString
# DIVERGES: the string's text (`string_value` of its value, `_wr_value`), where upstream asks
# `PL_get_text`.
"Write the string term reference `t` holds: quoted with `\"` (`` ` `` for `back_quotes(string)`) when `quoted(true)` (pl-write.c)."
function writeString(t::term_t, options::write_options{T})::Bool where {T}
    txt = string_value(_wr_value(options.ld, t))
    wide = _is_ucs_text(txt)

    if _ison(options, PL_WRT_QUOTED)
        qc = _ison(options, PL_WRT_BACKQUOTED_STRING) ? Int('`') : Int('"')

        return PutOpenToken(qc, options.out, options.flags, out_var_prefix(options)) != 0 &&
               Putc(qc, options.out) &&
               writeText(txt, wide, qc, options) != 0 &&
               Putc(qc, options.out)
    else
        return writeText(txt, wide, 0, options) != 0
    end
end

# PORT: pl-write.c mpz_get_str_ex
# DIVERGES: the digits are the answer (`nothing` where upstream answers false); `EXCEPTION_GUARDED` catches a `PL_throw` (a stack
# overflow), here the `OutOfMemoryError` of the digits' allocation; any other exception is not swallowed. As upstream, `base` is
# not passed on: the digits are decimal (`mpz_get_str(buf, 10, mpz)`).
"The decimal digits of the integer `mpz`, or `nothing` when producing them ran out of memory (pl-write.c)."
function mpz_get_str_ex(base::Int, mpz::Integer)::Union{Nothing, String}
    try
        return string(mpz; base=10)
    catch e
        e isa OutOfMemoryError || rethrow()
        return nothing
    end
end

# PORT: pl-write.c writeMPZ
# DIVERGES: a Julia `BigInt` (an `Integer`), its decimal digits by `mpz_get_str_ex` (`string`), where upstream asks GMP; no
# buffer, no `AR_CTX`.
"Write the integer `mpz` in decimal as a token (pl-write.c)."
function writeMPZ(mpz::Integer, options::write_options)::Bool
    buf = mpz_get_str_ex(10, mpz)
    buf === nothing && return false
    return PutToken(buf, options.out, options.flags, out_var_prefix(options)) != 0
end

# PORT: pl-write.c separate_number
# DIVERGES: the number's sign, where upstream passes the number (`ar_signbit`), and the format's
# text; options with only the stream, as upstream's.
"Write a space before a number to `s` where its first character would join the last token (pl-write.c)."
function separate_number(s::IOSTREAM, negative::Bool, fmt::String)::Bool
    c = isempty(fmt) ? -1 : Int(fmt[1])

    if !(c >= 0 && c != Int('~'))
        c = negative ? Int('-') : Int('0')
    end

    needSpace(c, s, 0) && return Putc(Int(' '), s)

    return true
end

# PORT: pl-write.c writeNumber
# DIVERGES: with the default formats a number is written as `do_format` writes it, directly: an
# integer's decimal digits (`~d`), a float's `format_float(f, 3, 'e')` (`~h`, since R1e's floats) —
# the hot path, where upstream always calls `do_format`; another format (write_term/2,3's
# `integer_format` and `float_format` options) goes to `do_format` as upstream's does (WR2), its
# text built as `PL_get_text` builds one. The number is its value read on the word (`_wr_value`),
# where upstream asks `PL_get_number`; the module is its index (`options.m.index`).
"Write the number term reference `t0` holds (pl-write.c): an integer, or a rational as `NrD` (`N/D` for `RAT_NATURAL`)."
function writeNumber(t0::term_t, options::write_options{T})::Bool where {T}
    t = _wr_value(options.ld, t0)                   # PL_get_number(t, &n)
    k = number_kind(t)
    if k === NUM_INTEGER
        if options.integer_format != "~d"           # get_atom_text(integer_format, &fmt)
            return _write_number_format(t0, t, options.integer_format, options)
        end
        if integer_is_int64(t)
            v = int64_value(t)
            separate_number(options.out, v < 0, options.integer_format) || return false
            digits = string(v)
        else
            z = bigint_value(t)
            separate_number(options.out, z < 0, options.integer_format) || return false
            digits = string(z)
        end
        return PutString(digits, options.out)       # do_format(out, "~d", 1, t, module)
    elseif k === NUM_RATIONAL
        q = rational_value(t)                       # num/den
        sep = _ison(options, PL_WRT_RAT_NATURAL) ? Int('/') : Int('r')

        writeMPZ(numerator(q), options) || return false
        Sputcode(sep, options.out) == EOF && return false
        options.out.lastc = EOF
        return writeMPZ(denominator(q), options)
    end
    # V_FLOAT: do_format(out, "~h", 1, t, module) — format_float(f, 3, 'e'), its default `~h`
    if options.float_format != "~h"                 # get_atom_text(float_format, &fmt)
        return _write_number_format(t0, t, options.float_format, options)
    end
    f = float_value(t)
    separate_number(options.out, signbit(f), options.float_format) || return false
    return PutString(format_float(f, 3, 'e'), options.out)
end

# ORIGINAL: the non-default-format arm of pl-write.c `writeNumber` (V_INTEGER, V_MPZ, V_FLOAT) as a function of its own.
"Write the number `t` (term reference `t0`) through the format text `fmt` (`separate_number`, then `do_format` with the one argument; pl-write.c `writeNumber`)."
function _write_number_format(
    t0::term_t, t::T, fmt::String, options::write_options{T}
)::Bool where {T}
    negative = if number_kind(t) === NUM_INTEGER
        (integer_is_int64(t) ? int64_value(t) < 0 : bigint_value(t) < 0)
    else
        signbit(float_value(t))
    end
    separate_number(options.out, negative, fmt) || return false
    txt = PL_chars_t(Vector{UInt8}(codeunits(fmt)), length(fmt), ENC_UTF8, false)
    return do_format(options.ld, options.out, txt, 1, t0, options.m.index)
end

# PORT: pl-write.c var_name_ptr
# DIVERGES: `p` is the position of an unbound global cell, already dereferenced (`varName`'s `_deref_loc`), the first cell at
# `gBase` (F3B f3b-2 — by its key before); there is no `(p - lBase)*2+1` branch, as only global cells are unbound here (a slot
# references one); the name is the result, where upstream fills `name`.
"The name `_<number>` an unbound global cell at position `p` is written by (pl-write.c)."
function var_name_ptr(p::Int)::String
    iref = (p - 1) * 2                                      # iref = ((Word)p - (Word)gBase)*2
    return "_" * string(iref)
end

# PORT: pl-write.c varName
# DIVERGES: `var_name_ptr` on the location (L1d step 7b): an unbound cell is named by its POSITION (see `var_name_ptr`).
"The name the unbound variable term reference `t` holds is written by: `_<number>` (pl-write.c)."
function varName(ld::PL_local_data{T}, t::term_t)::String where {T}
    k, _, p = _deref_loc(ld, -(t + 1))                      # Word p = valTermRef(t); deRef(p)
    k == DU_CELL && return var_name_ptr(p)
    k == DU_ATTVAR && return var_name_ptr(p)                # an attvar cell: deRef stops on it (AV5)
    error("varName: not an unbound variable")
end

# PORT: pl-write.c writeAttributes
"Write the attribute list `t` holds as `Name:Value, ...` (pl-write.c `writeAttributes`, :974-997)."
function writeAttributes(
    t::term_t, prec::Int, options::write_options{T}, flags::Int
)::Bool where {T}
    ld = options.ld
    name = PL_new_term_ref(ld)
    value = PL_new_term_ref(ld)
    att = PL_new_term_ref(ld)
    att3 = _functor_att3(ld)
    first = true
    while _wr_is_att3(ld, t, att3)                          # PL_is_functor(t, FUNCTOR_att3)
        _PL_get_arg(ld, 1, t, name)
        _PL_get_arg(ld, 2, t, value)
        _PL_get_arg(ld, 3, t, t)
        (!first && !PutComma(options)) && return false
        PL_cons_functor(ld, att, _err_functor(ld, :(:), 2), name, value) || return false
        writeTerm(att, 999, options, W_COMPOUND_ARG) || return false
        first = false
    end
    (!PL_get_nil(ld, t) && !writeTerm(t, 999, options, W_COMPOUND_ARG)) && return false
    PL_reset_term_refs(ld, name)
    return true
end

# ORIGINAL (AV5): `PL_is_functor(t, FUNCTOR_att3)` on the functor word (`_functor_att3`).
"Whether term reference `t` holds an `att/3` compound."
function _wr_is_att3(ld::PL_local_data{T}, t::term_t, att3::word)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))
    return k == DU_WORD && _is_gcompound(w) && ld.gstack[valPtr(w)] == att3
end

# PORT: pl-write.c writing_attvar
# DIVERGES: the local data is an argument (upstream's `GET_LD`). Added by upstream fix ace539d7 to the pin cbf4e189 (BP2, a
# named backport): whether `av` is in the list `attvars` of the attributed variables whose attributes are being written.
"True if we are writing the attributes of `av`, i.e., `av` is in the list `attvars` (0: none)."
function writing_attvar(ld::PL_local_data, av::term_t, attvars::term_t)::Bool
    attvars == 0 && return false
    l = PL_copy_term_ref(ld, attvars)
    l == 0 && return false
    h = PL_new_term_ref(ld)
    h == 0 && return false
    while PL_get_list(ld, l, h, l)
        PL_compare(ld, h, av) == 0 && return true
    end
    return false
end

# PORT: pl-write.c writeAttVar
# The pin cbf4e189 plus upstream fix ace539d7 (BP2, a named backport): an attributed variable met while its own
# attributes are written is written as its name; the foreign frame is closed if writing the attributes fails.
# DIVERGES: `attributes(portray)` calls `'$attvar':portray_attvar/1` (boot/attvar.pl, AV10) with the procedure looked up in
# `$attvar` at each call — `lookupProcedure`, as `_PL_predicate` does the first time — where upstream caches it in
# `GD->procedures.portray_attvar1`; `Scurout` is the current-output slot of the standard streams (src/os/pl-file.jl), as in `callPortray`.
"Write the attributed variable term reference `av` holds: its name, then `{...}` per the `attributes` option (pl-write.c)."
function writeAttVar(av::term_t, options::write_options{T})::Bool where {T}
    ld = options.ld
    PutVarName(varName(ld, av), options) || return false   # TRY(PutVarName(varName(av, buf), options))
    if _ison(options, PL_WRT_ATTVAR_DOTS)
        return Putc(Int('{'), options.out) && PutElipsis(false, options) &&
               Putc(Int('}'), options.out)
    elseif _ison(options, PL_WRT_ATTVAR_WRITE)
        fid = PL_open_foreign_frame(ld)
        fid == 0 && return false
        outer = options.attvars
        rc = writing_attvar(ld, av, outer)
        if rc
            PL_close_foreign_frame(ld, fid)                 # cycle: name only
            return true
        end

        a = PL_new_term_ref(ld)
        attvars = PL_new_term_ref(ld)
        if a != 0 && attvars != 0 && PL_get_attr(ld, av, a) &&
            (outer != 0 ? PL_put_term(ld, attvars, outer) : PL_put_nil(ld, attvars)) &&
            PL_cons_list(ld, attvars, av, attvars)
            options.attvars = attvars
            rc =
                Putc(Int('{'), options.out) && writeAttributes(a, 1200, options, W_TOP) &&
                Putc(Int('}'), options.out)
            options.attvars = outer
        end
        PL_close_foreign_frame(ld, fid)
        return rc
    elseif _ison(options, PL_WRT_ATTVAR_PORTRAY) && options.gd.halt_cleaning <= CLN_PROLOG
        gd = options.gd
        pred = lookupProcedure(                      # _PL_predicate("portray_attvar", 1, "$attvar", …)
            mk_sym(T, :portray_attvar), 1, lookupModule(gd, mk_sym(T, Symbol("\$attvar")))
        )

        enterPortray(ld) || return false
        wstate = saveWakeup(ld, true)
        wstate === nothing && return false
        old = Scurout(ld)
        ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = options.out    # Scurout = options->out
        rc = PL_call_predicate(
            gd, ld, nothing, PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION, pred, av
        )
        if !rc && PL_exception(ld, 0) == 0
            rc = true
        end
        ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = old            # Scurout = old
        restoreWakeup(ld, wstate)
        leavePortray(ld)
        return rc
    end
    return true                                             # succeed
end

# PORT: pl-write.c writePrimitive
# DIVERGES: A grounded value SWI has no type for
# (`NUM_OTHER`, kernel-only) has no text: refused (`NotPortedError`).
"Write the variable, atom, number or string term reference `t` holds (pl-write.c)."
function writePrimitive(t::term_t, options::write_options{T})::Bool where {T}
    ld = options.ld
    PL_is_attvar(ld, t) && return writeAttVar(t, options)  # if ( PL_is_attvar(t) ) (AV5)
    PL_is_variable(ld, t) && return PutVarName(varName(ld, t), options)

    a = PL_get_atom(ld, t)
    a === nothing || return writeAtom(a, options) != 0

    PL_is_number(ld, t) && return writeNumber(t, options)   # beware of automatic conversion

    PL_is_string(ld, t) && return writeString(t, options)

    throw(
        NotPortedError{T}(
            _wr_value(ld, t), "writing a grounded value SWI has no type for", "never"
        )
    )
end

# PORT: pl-write.c writeNumberVar
# DIVERGES: on the WORDS (L1d step 7b): the functor cell's position compared with the frame's mark
# as `fr->mark.globaltop >= f` — upstream's `fr->mark.globaltop > f` on addresses (an exclusive top)
# is ours on positions (gTop is the LAST used cell, inclusive); the argument's value read on its
# word (an atom's symbol, a value's term: no export). The
# atom `quoted(false)` writes is written with the write's options, its flag cleared and restored,
# where upstream writes it with a copy (`o2`) — so `truncated` is restored too.
"Write `'\$VAR'(N)` term reference `t` holds as a variable name: 1 (written), 0 (not such a term), -1 (error) (pl-write.c)."
function writeNumberVar(t::term_t, options::write_options{T})::Int where {T}
    ld = options.ld
    k, w, _ = _deref_loc(ld, -(t + 1))              # Word p = valTermRef(t); deRef(p)

    (k == DU_WORD && _is_gcompound(w)) || return 0  # if ( !isTerm(*p) ) return false
    f = valPtr(w)                                   # f = valueTerm(*p)

    ld.gstack[f] == options.isovar_fw || return 0   # f->definition != FUNCTOR_isovar1

    if ld.var_names_numbervars_frame != 0
        fr = fliFrameOfFid(ld, ld.var_names_numbervars_frame)

        if !_ison(options, PL_WRT_NUMBERVARS) && ld.fliframes[fr].mark.globaltop >= f
            return 0                                # older $VAR term
        end
    end

    k, w, _ = _deref_loc(ld, f + 1)                 # p = &f->arguments[0]; deRef(p)
    k == DU_CELL && return 0
    k == DU_ATTVAR && return 0                      # '$VAR'(Attvar): not an integer or atom (AV5)
    (k == DU_WORD && _is_gcompound(w)) && return 0
    p = k == DU_VALUE ? _value_term(ld, w) : _atom_value(ld, w)   # an atom's symbol, a value's term

    if isTaggedInt(p)
        n = int64_value(p)
        buf = if n < 0
            "S_" * string(-n)
        else
            i = Int(n % 26)
            j = n ÷ 26
            j == 0 ? string(Char(i + Int('A'))) : string(Char(i + Int('A'))) * string(j)
        end

        out_var_prefix(options) != 0 && !PutVarPrefix(options) && return -1
        return if PutToken(buf, options.out, options.flags, out_var_prefix(options)) != 0
            1
        else
            -1
        end
    end

    if isTextAtom(p)
        name = sym_text(p)
        prefix = out_var_prefix(options)
        std = atomIsVarName(name, 0)
        plain = atomIsVarName(name, prefix) || (!std && atomIsAnyVarName(name))   # e.g. ?x

        if plain || (prefix != 0 && std)
            flags, truncated = options.flags, options.truncated
            options.flags &= ~PL_WRT_QUOTED
            if !plain && !PutVarPrefix(options)
                options.flags = flags
                return -1
            end
            rc = writeAtom(p, options)
            options.flags, options.truncated = flags, truncated

            return rc != 0 ? 1 : -1
        end
    end

    return 0
end

# ── portray (pl-write.c) ────────────────────────────────────────────────────────────────────────

# PORT: pl-incl.h MAX_PORTRAY_NESTING
"Max recursion in portray (pl-incl.h)."
const MAX_PORTRAY_NESTING = 100

# PORT: pl-write.c put_write_options
# DIVERGES: returns `(rc, write_options, prec_opt)` — the new list and its `priority/1`'s argument —
# where upstream sets them in the options: pl_write_term3 builds the options once the stream is
# known (see there), so it keeps them until then.
"""
    put_write_options(ld, opts_in) -> (ok, newlist, precopt)

The write options list `opts_in` holds without its `priority/1` items and with one `priority(P)`
added at its end, `P` a fresh variable (`precopt`), for `portray_goal`'s call (pl-write.c).
"""
function put_write_options(
    ld::PL_local_data{T}, opts_in::term_t
)::Tuple{Bool, term_t, term_t} where {T}
    newlist = PL_new_term_ref(ld)
    precopt = PL_new_term_ref(ld)
    fid = PL_open_foreign_frame(ld)
    head = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, opts_in)
    newhead = PL_new_term_ref(ld)
    newtail = PL_copy_term_ref(ld, newlist)
    rc = true

    while rc && PL_get_list(ld, tail, head, tail)
        if !PL_is_functor(ld, head, mk_sym(T, :priority), 1)
            rc = (
                PL_unify_list(ld, newtail, newhead, newtail) && PL_unify(ld, newhead, head)
            )
        end
    end

    if rc
        rc = (
            PL_unify_list(ld, newtail, head, newtail) &&
            PL_unify_functor(ld, head, mk_sym(T, :priority), 1) &&
            _PL_get_arg(ld, 1, head, precopt) &&
            PL_unify_nil(ld, newtail)
        )
    end

    PL_close_foreign_frame(ld, fid)
    return (rc, rc ? newlist : 0, rc ? precopt : 0)
end

# PORT: pl-write.c enterPortray
"Enter a portray call: false after raising `resource_error(portray_nesting)` past `MAX_PORTRAY_NESTING` (pl-write.c)."
function enterPortray(ld::PL_local_data{T})::Bool where {T}
    if ld.IO_portray_nesting >= MAX_PORTRAY_NESTING
        return PL_resource_error(ld, "portray_nesting")
    end
    ld.IO_portray_nesting += 1
    return true
end

# PORT: pl-write.c leavePortray
"Leave a portray call (pl-write.c)."
function leavePortray(ld::PL_local_data{T})::Nothing where {T}
    ld.IO_portray_nesting -= 1
    return nothing
end

# PORT: pl-write.c callPortray
# DIVERGES: the procedures are looked up in `user` at each call — `lookupProcedure`, as
# `_PL_predicate` does the first time — where upstream caches them in `GD->procedures`. `Scurout`
# is the current-output slot of the standard streams (src/os/pl-file.jl).
"Call `user:portray/1`, or the `portray_goal` through `call/3`, on term reference `arg`: 1 (it wrote it), 0 (not defined, or it failed), -1 (error) (pl-write.c)."
function callPortray(arg::term_t, prec::Int, options::write_options{T})::Int where {T}
    gd = options.gd
    gd.halt_cleaning > CLN_PROLOG && return 0        # avoid dangerous callbacks
    if options.portray_goal != 0
        pred = lookupProcedure(mk_sym(T, :call), 3, MODULE_user(gd))   # _PL_predicate("call", 3, "user", …)
    else
        pred = lookupProcedure(mk_sym(T, :portray), 1, MODULE_user(gd))    # _PL_predicate("portray", 1, "user", …)
        _impl_any_defined(pred.definition) || return 0
    end

    ld = options.ld
    old = Scurout(ld)

    enterPortray(ld) || return -1
    wstate = saveWakeup(ld, true)
    wstate === nothing && return -1
    ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = options.out    # Scurout = options->out
    if options.portray_goal != 0
        av = PL_new_term_refs(ld, 3)

        PL_put_term(ld, av + 0, options.portray_goal)
        PL_put_term(ld, av + 1, arg)
        PL_unify_integer(ld, options.prec_opt, prec)
        PL_put_term(ld, av + 2, options.write_options)
    else
        av = arg
    end
    rval =
        if PL_call_predicate(gd, ld, nothing, PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION, pred, av)
            1
        else
            0
        end
    if rval == 0 && PL_exception(ld, 0) != 0
        rval = -1
    end
    ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = old             # Scurout = old
    restoreWakeup(ld, wstate)
    leavePortray(ld)

    return rval
end

# PORT: pl-write.c isBlockOp
# DIVERGES: the write options, for the local data and the atoms' keys (upstream: `GET_LD`, `ATOM_*`).
"Is term reference `t`, named `functor`, a block operator term: `[](List, …)` or `{}({…}, …)`, its first argument left in `arg` (pl-write.c)?"
function isBlockOp(
    t::term_t, arg::term_t, functor::T, options::write_options{T}
)::Bool where {T}
    ld = options.ld
    if is_nil(functor) || _is_text_atom_key(functor, options.k_curl)
        _PL_get_arg(ld, 1, t, arg)
        if (is_nil(functor) && PL_is_pair(ld, arg)) ||
            (
            _is_text_atom_key(functor, options.k_curl) &&
            PL_is_functor(ld, arg, mk_sym(T, Symbol("{}")), 1)
        )
            return true
        end
    end
    return false
end

# ── write a subterm (pl-write.c) ────────────────────────────────────────────────────────────────

# PORT: pl-write.c sub_term
"Ask `writeTerm` to write term reference `t` next and resume the level `f` as `kind` after it: `WF_SUB` (pl-write.c)."
function sub_term(
    f::wframe{T}, kind::wf_kind, sub::wsub, t::term_t, prec::Int, flags::Int
)::Int where {T}
    f.kind = kind
    sub.t = t
    sub.prec = prec
    sub.flags = flags

    return WF_SUB
end

# ── lists (pl-write.c) ──────────────────────────────────────────────────────────────────────────

# PORT: pl-write.c writeDotListHead
"Write `'[|]'(` (`.(` for `dotlists(true)`) and ask for the head of the list cell (pl-write.c)."
function writeDotListHead(
    options::write_options{T}, f::wframe{T}, sub::wsub
)::Int where {T}
    head = f.head
    l = f.list

    PL_get_list(options.ld, l, head, l)
    if _ison(options, PL_WRT_DOTLISTS)
        PutToken(".", options.out, options.flags, out_var_prefix(options)) != 0 || return 0
    else
        writeAtom(mk_sym(T, Symbol("[|]")), options) != 0 || return 0   # ATOM_dot
    end

    Putc(Int('('), options.out) || return 0

    return sub_term(f, WF_DOT_HEAD, sub, head, 999, W_COMPOUND_ARG)
end

# PORT: pl-write.c writeListStart
"Start the list term reference `list` holds: `[` and its first element, or the dotted notation (pl-write.c)."
function writeListStart(
    list::term_t, options::write_options{T}, f::wframe{T}, sub::wsub
)::Int where {T}
    ld = options.ld
    head = PL_new_term_ref(ld)
    l = PL_copy_term_ref(ld, list)

    f.head = head
    f.list = l
    f.parens = 0

    if (options.flags & (PL_WRT_DOTLISTS | PL_WRT_NO_LISTS)) == 0
        Putc(Int('['), options.out) || return 0
        PL_get_list(ld, l, head, l)

        return sub_term(f, WF_LIST_ELEM, sub, head, 999, W_LIST_ARG)
    end

    return writeDotListHead(options, f, sub)
end

# PORT: pl-write.c writeListElemDone
"After a list element: `]`, `|Tail`, or `,` and the next element (pl-write.c)."
function writeListElemDone(
    options::write_options{T}, f::wframe{T}, sub::wsub
)::Int where {T}
    ld = options.ld
    head = f.head
    l = f.list

    PL_get_nil(ld, l) && return Putc(Int(']'), options.out) ? 1 : 0

    options.depth += 1
    if options.depth >= options.max_depth && options.max_depth != 0
        options.truncated = true
        return if (
            Putc(Int('|'), options.out) && PutElipsis(false, options) &&
            Putc(Int(']'), options.out)
        )
            1
        else
            0
        end
    end

    if !PL_is_functor(ld, l, mk_sym(T, LIST_CONS_NAME), 2)     # FUNCTOR_dot2
        Putc(Int('|'), options.out) || return 0

        return sub_term(f, WF_LIST_TAIL, sub, l, 999, W_LIST_TAIL)
    end

    PutComma(options) || return 0
    PL_get_list(ld, l, head, l)

    return sub_term(f, WF_LIST_ELEM, sub, head, 999, W_LIST_ARG)
end

# PORT: pl-write.c writeCloseParens
"Close the dotted notation's parentheses (pl-write.c)."
function writeCloseParens(options::write_options, f::wframe)::Bool
    parens = f.parens

    while parens > 0
        parens -= 1
        Putc(Int(')'), options.out) || return false
    end

    return true
end

# PORT: pl-write.c writeDotHeadDone
"After the head of a dotted list cell: `,` and the tail (pl-write.c)."
function writeDotHeadDone(
    options::write_options{T}, f::wframe{T}, sub::wsub
)::Int where {T}
    ld = options.ld
    l = f.list

    PutComma(options) || return 0
    f.parens += 1

    if PL_get_nil(ld, l)
        PutToken("[]", options.out, options.flags, out_var_prefix(options)) != 0 || return 0

        return writeCloseParens(options, f) ? 1 : 0
    end

    options.depth += 1
    if options.depth >= options.max_depth && options.max_depth != 0
        options.truncated = true
        PutElipsis(true, options) || return 0

        return writeCloseParens(options, f) ? 1 : 0
    end

    if !PL_is_functor(ld, l, mk_sym(T, LIST_CONS_NAME), 2)     # FUNCTOR_dot2
        return sub_term(f, WF_DOT_TAIL, sub, l, 999, W_COMPOUND_ARG)
    end

    return writeDotListHead(options, f, sub)
end

# ── operators (pl-write.c) ──────────────────────────────────────────────────────────────────────

# PORT: pl-write.c writeDictKey
# DIVERGES: `u.dict.order`, `pairs` and `av` are the frame's `dict_order`, `dict_pairs` and `dict_av`; `pl_dict_pair` takes
# the local data from the options. `writeDictStart` sets a level to the dict kinds and `writeTermResume` reaches it.
"After a dict's tag or a pair: the closing `}` when all pairs are written, else ask for the next key (pl-write.c)."
function writeDictKey(options::write_options{T}, f::wframe{T}, sub::wsub)::Int where {T}
    if f.n >= f.dict_pairs
        return Putc(Int('}'), options.out) ? 1 : 0
    end

    pl_dict_pair(options.ld, f.t, f.dict_order, f.n, f.dict_av)

    return sub_term(f, WF_DICT_KEY, sub, f.dict_av + 0, 1200, W_KEY)
end

# PORT: pl-write.c writeDictStart
# DIVERGES: the order of the pairs is the vector `pl_dict_sort_indexes` returns (no `malloc`, so no `PL_no_memory`).
"Start the dict term reference `t` holds: ask for its tag, then `{` and the pairs in key order follow (pl-write.c)."
function writeDictStart(
    t::term_t, options::write_options{T}, f::wframe{T}, sub::wsub
)::Int where {T}
    ld = options.ld
    pairs = pl_dict_pairs(ld, t)

    f.kind = WF_DICT_TAG
    f.dict_pairs = pairs
    f.dict_order = pl_dict_sort_indexes(ld, t, pairs)
    f.n = 0

    av = PL_new_term_refs(ld, 2)
    av == 0 && return 0
    f.dict_av = av
    class = PL_new_term_ref(ld)
    class == 0 && return 0
    _PL_get_arg(ld, 1, t, class) || return 0

    return sub_term(f, WF_DICT_TAG, sub, class, 1200, W_TAG)
end

# PORT: pl-write.c writePrefixArg
"Ask for the argument of a prefix operator (pl-write.c)."
function writePrefixArg(
    options::write_options{T}, f::wframe{T}, sub::wsub
)::Int where {T}
    # +/-(Number) : avoid parsing as number
    options.out.lastc |= C_PREFIX_OP
    if _is_text_atom_key(f.functor, options.k_minus)
        options.out.lastc |= C_PREFIX_SIGN
    end

    _PL_get_arg(options.ld, f.arity, f.t, f.arg)

    return sub_term(
        f, WF_PREFIX_ARG, sub, f.arg, f.op_type == OP_FX ? f.op_pri - 1 : f.op_pri,
        W_PREFIX_ARG
    )
end

# PORT: pl-write.c writePostfixOp
"After the argument of a postfix operator: the operator, or ask for its block (pl-write.c)."
function writePostfixOp(
    options::write_options{T}, f::wframe{T}, sub::wsub
)::Int where {T}
    ld = options.ld
    if f.arity == 1
        writeAtom(f.functor, options) != 0 || return 0
    else
        if _is_text_atom_key(f.functor, options.k_curl) &&
            (PL_is_atom(ld, f.arg) || PL_is_variable(ld, f.arg))
            Putc(Int(' '), options.out) || return 0
        end
        _PL_get_arg(ld, 1, f.t, f.arg)

        return sub_term(f, WF_POSTFIX_BLOCK, sub, f.arg, 1200, W_BLOCK_OP)
    end

    return f.embrace ? (PutCloseBrace(options.out) ? 1 : 0) : 1
end

# PORT: pl-write.c writeInfixArg2
"Ask for the right argument of an infix operator (pl-write.c)."
function writeInfixArg2(
    options::write_options{T}, f::wframe{T}, sub::wsub
)::Int where {T}
    _PL_get_arg(options.ld, f.arity, f.t, f.arg)

    return sub_term(
        f, WF_INFIX_ARG2, sub, f.arg,
        f.op_type == OP_XFX || f.op_type == OP_YFX ? f.op_pri - 1 : f.op_pri, W_INFIX_ARG2
    )
end

# PORT: pl-write.c writeInfixOp
"After the left argument of an infix operator: the operator, or ask for its block (pl-write.c)."
function writeInfixOp(options::write_options{T}, f::wframe{T}, sub::wsub)::Int where {T}
    ld = options.ld
    out = options.out

    if f.arity == 2
        if _is_text_atom_key(f.functor, options.k_comma)
            PutComma(options) || return 0
        elseif _is_text_atom_key(f.functor, options.k_bar)
            PutBar(options) || return 0
        elseif _is_text_atom_key(f.functor, options.k_fdot)
            PutToken(".", out, options.flags, out_var_prefix(options)) != 0 || return 0
        elseif _is_text_atom_key(f.functor, options.k_divide) &&
            _ison(options, PL_WRT_RAT_NATURAL) &&
            PL_is_integer(ld, f.arg) &&
            _PL_get_arg(ld, 1, f.t, f.arg) &&
            PL_is_number(ld, f.arg)
            PutString(" / ", out) || return 0
        else
            rc = writeAtom(f.functor, options)
            rc == 0 && return 0
            if rc == TRUE_WITH_SPACE
                Putc(Int(' '), out) || return 0
            end
        end
        out.lastc |= C_INFIX_OP
    else                                            # block operator
        _PL_get_arg(ld, 1, f.t, f.arg)

        return sub_term(f, WF_INFIX_BLOCK, sub, f.arg, 1200, W_BLOCK_OP)
    end

    return writeInfixArg2(options, f, sub)
end

# ── canonical (pl-write.c) ──────────────────────────────────────────────────────────────────────

# PORT: pl-write.c writeCanonArg
"The next argument of `f(...)`, after a comma, or the closing `)` (pl-write.c)."
function writeCanonArg(options::write_options{T}, f::wframe{T}, sub::wsub)::Int where {T}
    f.n >= f.arity && return Putc(Int(')'), options.out) ? 1 : 0

    f.n > 0 && !PutComma(options) && return 0
    _PL_get_arg(options.ld, f.n + 1, f.t, f.arg)
    f.n += 1

    return sub_term(f, WF_CANON_ARG, sub, f.arg, 999, W_COMPOUND_ARG)
end

# ── write a term (pl-write.c) ───────────────────────────────────────────────────────────────────

# PORT: pl-write.c writeTerm2
# DIVERGES: an atom that is an operator, written between parentheses as an operator's argument,
# returns false if a write fails, where upstream goes on to write it as a compound of no arguments
# into the failed stream (false all the same). A compound with no symbol head (`$expr/n`) is
# written `'$expr'(Child, …)` (`PL_get_name_arity`'s DIVERGES). The dict branch leaves
# the comparison of the functor with `ATOM_dict` to `PL_is_dict` (its `is_dict_functor`: `dict`/odd), after `isodd(arity)`.
"""
Write the term term reference `t` holds at priority `prec` completely (1; 0 on error), or up to
its first subterm, filling `f` and `sub` (`WF_SUB`) (pl-write.c).
"""
function writeTerm2(
    t::term_t, prec::Int, options::write_options{T}, flags::Int, f::wframe{T}, sub::wsub
)::Int where {T}
    ld = options.ld
    out = options.out

    if !PL_is_variable(ld, t) && _ison(options, PL_WRT_PORTRAY)
        rc = callPortray(t, prec, options)
        rc == 1 && return 1
        rc == 0 || return 0                         # error
    end

    a = PL_get_atom(ld, t)
    if a !== nothing
        if (flags & W_OP_ARG) != 0 && priorityOperator(options.gd, options.m, a) > 0
            return if (
                PutOpenBrace(options) != 0 && writeAtom(a, options) != 0 &&
                PutCloseBrace(out)
            )
                1
            else
                0
            end
        else
            return writeAtom(a, options) != 0 ? 1 : 0
        end
    end

    na = PL_get_name_arity(ld, t)
    na === nothing && return writePrimitive(t, options) ? 1 : 0
    functor, arity = na

    if _ison(options, PL_WRT_NUMBERVARS | PL_WRT_VARNAMES)
        rc = writeNumberVar(t, options)
        rc == -1 && return 0
        rc == 1 && return 1
    end

    f.t = t
    f.functor = functor
    f.arity = arity
    f.n = 0
    f.embrace = false

    # handle {a,b,c}
    if !_ison(options, PL_WRT_BRACETERMS) && _is_text_atom_key(functor, options.k_curl) &&
        arity == 1
        arg = PL_new_term_ref(ld)
        if arg != 0 && _PL_get_arg(ld, 1, t, arg) &&
            PutToken("{", out, options.flags, out_var_prefix(options)) != 0
            return sub_term(f, WF_BRACE, sub, arg, 1200, W_TOP)
        end

        return 0
    end

    # handle Unicode <open>X<close>
    if !_ison(options, PL_WRT_BRACETERMS) && arity == 1
        found, bopen, bclose = bracketPairAtom(functor)
        if found
            arg = PL_new_term_ref(ld)
            if arg != 0 && _PL_get_arg(ld, 1, t, arg) &&
                PutOpenToken(bopen, out, options.flags, out_var_prefix(options)) != 0 &&
                Putc(bopen, out)
                f.bclose = bclose

                return sub_term(f, WF_BRACKET, sub, arg, 1200, W_TOP)
            end

            return 0
        end
    end

    # handle lists
    _is_text_atom_key(functor, options.k_dot) && arity == 2 &&
        return writeListStart(t, options, f, sub)

    # handle dicts
    !_ison(options, PL_WRT_NODICT) && isodd(arity) && PL_is_dict(ld, t) &&
        return writeDictStart(t, options, f, sub)

    # operators
    if !_ison(options, PL_WRT_IGNOREOPS) ||
        (
        _is_text_atom_key(functor, options.k_comma) && arity == 2 &&
        _ison(options, PL_WRT_INFIX_COMMA)
    )
        arg = PL_new_term_ref(ld)
        arg == 0 && return 0

        if arity == 1 || (arity == 2 && isBlockOp(t, arg, functor, options))
            # op <term>
            found, op_type, op_pri = currentOperator(
                options.gd, options.m, functor, OP_PREFIX
            )
            if found
                f.arg = PL_new_term_ref(ld)
                f.op_type = op_type
                f.op_pri = Int(op_pri)
                f.embrace = op_pri > prec

                f.embrace && PutOpenBrace(options) == 0 && return 0
                if arity == 1
                    writeAtom(functor, options) != 0 || return 0
                else
                    _PL_get_arg(ld, 1, t, f.arg)

                    return sub_term(f, WF_PREFIX_BLOCK, sub, f.arg, 1200, W_BLOCK_OP)
                end

                return writePrefixArg(options, f, sub)
            end

            # <term> op
            found, op_type, op_pri = currentOperator(
                options.gd, options.m, functor, OP_POSTFIX
            )
            if found
                f.arg = PL_new_term_ref(ld)
                f.op_type = op_type
                f.op_pri = Int(op_pri)
                f.embrace = op_pri > prec

                f.embrace && PutOpenBrace(options) == 0 && return 0
                _PL_get_arg(ld, arity, t, f.arg)

                return sub_term(
                    f, WF_POSTFIX_ARG, sub, f.arg,
                    op_type == OP_XF ? f.op_pri - 1 : f.op_pri,
                    W_POSTFIX_ARG
                )
            end
        elseif arity == 2 || (arity == 3 && isBlockOp(t, arg, functor, options))
            # <term> op <term>
            found, op_type, op_pri = currentOperator(
                options.gd, options.m, functor, OP_INFIX
            )
            if found
                f.arg = arg
                f.op_type = op_type
                f.op_pri = Int(op_pri)
                f.embrace = op_pri > prec

                f.embrace && PutOpenBrace(options) == 0 && return 0
                _PL_get_arg(ld, arity - 1, t, arg)

                return sub_term(
                    f, WF_INFIX_ARG1, sub, arg,
                    op_type == OP_XFX || op_type == OP_XFY ? f.op_pri - 1 : f.op_pri,
                    W_INFIX_ARG1
                )
            end
        end
    end

    # functor(<args> ...)
    f.arg = PL_new_term_ref(ld)

    (writeAtom(functor, options) != 0 && Putc(Int('('), out)) || return 0

    return writeCanonArg(options, f, sub)
end

# PORT: pl-write.c writeTermResume
"Continue the level `f` after its subterm is written; as `writeTerm2` returns (pl-write.c)."
function writeTermResume(
    options::write_options{T}, f::wframe{T}, sub::wsub
)::Int where {T}
    out = options.out
    k = f.kind

    k == WF_BRACE && return Putc(Int('}'), out) ? 1 : 0
    k == WF_BRACKET && return Putc(f.bclose, out) ? 1 : 0
    k == WF_LIST_ELEM && return writeListElemDone(options, f, sub)
    k == WF_LIST_TAIL && return Putc(Int(']'), out) ? 1 : 0
    k == WF_DOT_HEAD && return writeDotHeadDone(options, f, sub)
    k == WF_DOT_TAIL && return writeCloseParens(options, f) ? 1 : 0
    if k == WF_DICT_TAG
        Putc(Int('{'), out) || return 0

        return writeDictKey(options, f, sub)
    end
    if k == WF_DICT_KEY
        PutToken(":", out, options.flags, out_var_prefix(options)) != 0 || return 0

        return sub_term(f, WF_DICT_VALUE, sub, f.dict_av + 1, 999, W_VALUE)
    end
    if k == WF_DICT_VALUE
        f.n += 1
        f.n < f.dict_pairs && !PutComma(options) && return 0

        return writeDictKey(options, f, sub)
    end
    k == WF_PREFIX_BLOCK && return writePrefixArg(options, f, sub)
    k == WF_POSTFIX_ARG && return writePostfixOp(options, f, sub)
    k == WF_INFIX_ARG1 && return writeInfixOp(options, f, sub)
    k == WF_INFIX_BLOCK && return writeInfixArg2(options, f, sub)
    if k == WF_PREFIX_ARG || k == WF_POSTFIX_BLOCK || k == WF_INFIX_ARG2   # the operator is complete
        return f.embrace ? (PutCloseBrace(out) ? 1 : 0) : 1
    end
    k == WF_CANON_ARG && return writeCanonArg(options, f, sub)

    # WF_LEAF
    error("writeTermResume: a level of kind $k")    # assert(0)
end

# PORT: pl-write.c discard_wframe
# DIVERGES: the order of a dict level is dropped by setting it to `nothing` (upstream's `free` and NULL); `writeTerm`
# does not call it: a frame of the pool is reset when reused, so a dict level's order is dropped then.
"Release the resources of a frame that is removed from the stack (pl-write.c)."
function discard_wframe(f::wframe{T})::Nothing where {T}
    k = f.kind
    if k == WF_DICT_TAG || k == WF_DICT_KEY || k == WF_DICT_VALUE
        if f.dict_order !== nothing
            f.dict_order = nothing
        end
    end

    return nothing
end

# PORT: pl-write.c writeTerm
# DIVERGES: the stack is the options' frame pool, a level's frame reused once it is popped (upstream
# pushes a copy of a local frame onto a segstack, which cannot fail here: no `PL_no_memory`); a
# call nested in a level (writeAttributes) uses the pool above that level (`options.fbase`), as
# upstream's segstack is a local of each call; no
# `discard_wframe` (see there: a dict level's order is dropped when its frame is reused); no signals (`PL_handle_signals`).
"Write the term term reference `t` holds at priority `prec`, depth by depth on an explicit stack — no recursion (pl-write.c)."
function writeTerm(
    t::term_t, prec::Int, options::write_options{T}, flags::Int
)::Bool where {T}
    ld = options.ld
    frames = options.frames
    sub = options.sub
    base = options.fbase                            # the enclosing calls' levels: frames[1:base]
    sp = 0                                          # the levels pushed: frames[base+1:base+sp]

    @label new_level
    if base + sp + 1 > length(frames)
        push!(frames, wframe{T}(mk_nil(T)))
    end
    frame = frames[base + sp + 1]
    frame.kind = WF_LEAF
    frame.depth = options.depth
    frame.fid = PL_open_foreign_frame(ld)
    if frame.fid == 0
        rc = 0
        @goto unwind
    end

    options.depth += 1
    if options.depth > options.max_depth && options.max_depth != 0
        options.truncated = true
        PutOpenToken(Int('.'), options.out, options.flags, out_var_prefix(options))
        rc = PutElipsis(true, options) ? 1 : 0
    else
        options.fbase = base + sp + 1               # a nested writeTerm stacks above this level
        rc = writeTerm2(t, prec, options, flags, frame, sub)
        options.fbase = base
    end
    if rc == WF_SUB
        sp += 1                                     # pushSegStack(&stack, frame, wframe)
        t = sub.t
        prec = sub.prec
        flags = sub.flags

        @goto new_level
    end

    options.depth = frame.depth                     # the level is complete
    PL_close_foreign_frame(ld, frame.fid)
    rc == 0 && @goto unwind

    while true                                      # resume the enclosing levels
        sp == 0 && return true

        fp = frames[base + sp]
        options.fbase = base + sp
        rc = writeTermResume(options, fp, sub)
        options.fbase = base
        if rc == WF_SUB
            t = sub.t
            prec = sub.prec
            flags = sub.flags

            @goto new_level
        end

        options.depth = fp.depth
        PL_close_foreign_frame(ld, fp.fid)
        sp -= 1                                     # popSegStack(&stack, &frame, wframe)
        rc == 0 && @goto unwind
    end

    @label unwind
    while sp > 0
        options.depth = frames[base + sp].depth
        PL_close_foreign_frame(ld, frames[base + sp].fid)
        sp -= 1
    end

    return false
end

# ── cycles and the top level (pl-write.c) ───────────────────────────────────────────────────────

# PORT: pl-write.c reunify_acyclic_substitutions
# DIVERGES: `'$VAR'(N)` is made with `PL_unify_functor` and `PL_unify_integer` on its argument
# (upstream's `PL_unify_term`); `PL_var_occurs_in` raises no overflow (src/pl-prims.jl).
"""
Of the `Var = Value` list `substitutions` holds, put those whose `Var` occurs in its `Value` (a
cycle) into the list `cycles` — `Var` numbered `'\$VAR'(-1)`, `'\$VAR'(-2)`… under numbervars,
written `S_1`, `S_2`… — and unify the others, so they are written in place (pl-write.c).
"""
function reunify_acyclic_substitutions(
    substitutions::term_t, cycles::term_t, options::write_options{T}
)::Bool where {T}
    ld = options.ld
    count = 0

    s_tail = PL_copy_term_ref(ld, substitutions)
    c_tail = PL_copy_term_ref(ld, cycles)
    s_head = PL_new_term_ref(ld)
    c_head = PL_new_term_ref(ld)
    var = PL_new_term_ref(ld)
    value = PL_new_term_ref(ld)
    n = PL_new_term_ref(ld)

    while PL_get_list(ld, s_tail, s_head, s_tail)
        _PL_get_arg(ld, 1, s_head, var)
        _PL_get_arg(ld, 2, s_head, value)

        if PL_var_occurs_in(ld, var, value)
            if (options.flags & PL_WRT_NUMBERVARS) != 0
                count -= 1
                (
                    PL_unify_functor(ld, var, mk_sym(T, Symbol("\$VAR")), 1) &&  # FUNCTOR_isovar1
                    _PL_get_arg(ld, 1, var, n) && PL_unify_integer(ld, n, count)  # PL_INTPTR, --count
                ) || return false
            end

            (PL_unify_list(ld, c_tail, c_head, c_tail) && PL_unify(ld, c_head, s_head)) ||
                return false
        elseif PL_exception(ld, 0) == 0
            PL_unify(ld, var, value) || return false
        else
            return false
        end
    end

    return PL_unify_nil(ld, c_tail)
end

# PORT: pl-write.c writeTopTerm
# DIVERGES: `PL_is_acyclic` on the cells (L1d step 3); `@(Template, Substitutions)` made with
# `PL_unify_functor` and `PL_unify_arg` (upstream's `PL_unify_term`). No stream lock (`Slock`).
# Since group F (D-0123) a cyclic term is written as upstream writes it, factorised
# (`PL_factorize_term`, src/pl-prims.jl); until then refused (`NotPortedError`, decision 4a).
"Write the term `term` references at priority `prec` (pl-write.c)."
function writeTopTerm(term::term_t, prec::Int, options::write_options{T})::Bool where {T}
    ld = options.ld

    if _ison(options, PL_WRT_PARTIAL) && prec != 999 && prec != 1200
        wflags = W_OP_ARG
    else
        wflags = W_TOP
    end

    if ((options.flags & PL_WRT_NO_CYCLES) == 0 && options.max_depth != 0) ||
        is_acyclic_cells(ld, -(term + 1))
        rc = writeTerm(term, prec, options, wflags)
    else
        if _ison(options, PL_WRT_NO_CYCLES)
            return PL_error(ld, ERR_DOMAIN, mk_sym(T, :cyclic_term), term)
        end

        fid = PL_open_foreign_frame(ld)
        fid == 0 && return false
        template = PL_new_term_ref(ld)
        substitutions = PL_new_term_ref(ld)
        cycles = PL_new_term_ref(ld)
        at_term = PL_new_term_ref(ld)
        (
            PL_factorize_term(ld, term, template, substitutions) &&
            reunify_acyclic_substitutions(substitutions, cycles, options) &&
            PL_unify_functor(ld, at_term, mk_sym(T, Symbol("@")), 2) &&   # FUNCTOR_at_sign2
            PL_unify_arg(ld, 1, at_term, template) &&
            PL_unify_arg(ld, 2, at_term, cycles)
        ) || return false
        rc = writeTerm(at_term, prec, options, wflags)
        PL_discard_foreign_frame(ld, fid)
    end

    return rc
end

# PORT: pl-write.c PL_write_term
# DIVERGES: the database and local data are arguments; no stream acquire and release (the stream
# table, R2): the stream's error state is the verdict's, as `PL_release_stream` gives it.
"""
Write the term `term` references to `s` at priority `precedence` with the `PL_WRT_*` `flags`
(pl-write.c): `term_to_atom/2` writes with `PL_WRT_QUOTED`.
"""
function PL_write_term(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM, term::term_t, precedence::Int,
    flags::Int
)::Bool where {T}
    options = write_options(gd, ld, s)

    options.flags = flags & ~PL_WRT_NEWLINE
    options.m = MODULE_user(gd)

    if (flags & (PL_WRT_CHARESCAPES | PL_WRT_NO_CHARESCAPES)) == 0
        if (options.m.flags & M_CHARESCAPE) != 0
            options.flags |= PL_WRT_CHARESCAPES
        end
    end

    PutOpenToken(EOF, s, options.flags, out_var_prefix(options))             # reset this
    rc = writeTopTerm(term, precedence, options)
    if rc && (flags & PL_WRT_NEWLINE) != 0
        rc = Putc(Int('\n'), s)
    end
    rc = Sferror(s) == 0 && rc                      # PL_release_stream(s) && rc

    return rc
end

# ── nl/0,1 (pl-write.c), since R1e's write/1 family ────────────────────────────────────────────

# PORT: pl-write.c pl_nl
"Write a newline to the output stream term reference `stream` names (0: the current output) (pl-write.c)."
function pl_nl(ld::PL_local_data{T}, stream::term_t)::Bool where {T}
    s = getTextOutputStream(ld, stream)
    if s !== nothing
        Sputcode(Int('\n'), s)
        return streamStatus(ld, s)
    end

    return false
end

# PORT: pl-write.c nl as pl_nl1_va
# (PRED_IMPL("nl", 1, nl, PL_FA_ISO))
function pl_nl1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    return pl_nl(ld, A1) ? FTRUE : FFALSE
end

# PORT: pl-write.c nl as pl_nl0_va
# (PRED_IMPL("nl", 0, nl, PL_FA_ISO))
function pl_nl0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_nl(ld, 0) ? FTRUE : FFALSE
end

# ── write_term/2,3 (pl-write.c), since R1e's write/1 family ────────────────────────────────────

# PORT: pl-write.c writeAttributeMask
# DIVERGES: the mask, 0 for none (upstream's `int`), of the atom `a`.
"The `PL_WRT_ATTVAR_*` flag the `attributes` option's atom names, or 0 (pl-write.c)."
function writeAttributeMask(ld::PL_local_data{T}, a::T)::Int where {T}
    k = sym_key(a)
    k == sym_key(mk_sym(T, :ignore)) && return PL_WRT_ATTVAR_IGNORE
    k == sym_key(mk_sym(T, :dots)) && return PL_WRT_ATTVAR_DOTS
    k == sym_key(mk_sym(T, :write)) && return PL_WRT_ATTVAR_WRITE
    k == sym_key(mk_sym(T, :portray)) && return PL_WRT_ATTVAR_PORTRAY
    return 0
end

# PORT: pl-write.c writeBlobMask
"The `PL_WRT_BLOB_*` flag the `blobs` option's atom names: 0 (`default`), the portray flag, or -1 (pl-write.c)."
function writeBlobMask(ld::PL_local_data{T}, a::T)::Int where {T}
    k = sym_key(a)
    k == sym_key(mk_sym(T, :default)) && return 0
    k == sym_key(mk_sym(T, :portray)) && return PL_WRT_BLOB_PORTRAY
    return -1
end

# PORT: pl-write.c write_term_options
"write_term/2,3's options, in upstream's order (pl-write.c)."
const write_term_options = (
    PL_option_t(:quoted, OPT_BOOL),
    PL_option_t(:quote_non_ascii, OPT_BOOL),
    PL_option_t(:pattern_syntax_solo, OPT_BOOL),
    PL_option_t(:ignore_ops, OPT_BOOL),
    PL_option_t(:portable, OPT_BOOL),
    PL_option_t(:dotlists, OPT_BOOL),
    PL_option_t(:brace_terms, OPT_BOOL),
    PL_option_t(:numbervars, OPT_BOOL),
    PL_option_t(:portray, OPT_BOOL),
    PL_option_t(:portrayed, OPT_BOOL),
    PL_option_t(:portray_goal, OPT_TERM),
    PL_option_t(:character_escapes, OPT_BOOL),
    PL_option_t(:character_escapes_unicode, OPT_BOOL),
    PL_option_t(:max_depth, OPT_INT),
    PL_option_t(:max_text, OPT_INT),
    PL_option_t(:truncated, OPT_TERM),
    PL_option_t(:module, OPT_ATOM),
    PL_option_t(:back_quotes, OPT_ATOM),
    PL_option_t(:attributes, OPT_ATOM),
    PL_option_t(:priority, OPT_INT),
    PL_option_t(:partial, OPT_BOOL),
    PL_option_t(:spacing, OPT_ATOM),
    PL_option_t(:blobs, OPT_ATOM),
    PL_option_t(:cycles, OPT_BOOL),
    PL_option_t(:variable_names, OPT_TERM),
    PL_option_t(:nl, OPT_BOOL),
    PL_option_t(:fullstop, OPT_BOOL),
    PL_option_t(:no_lists, OPT_BOOL),
    PL_option_t(:integer_format, OPT_ATOM),
    PL_option_t(:float_format, OPT_ATOM)
)

# PORT: pl-incl.h BEGIN_NUMBERVARS
# DIVERGES: a function returning the frame to restore (upstream's macro keeps it in a local).
"Open the numbervars frame when `save`: the frame it replaces, to give `END_NUMBERVARS` (pl-incl.h)."
function BEGIN_NUMBERVARS(ld::PL_local_data, save::Bool)::Int
    save || return 0
    savedf = ld.var_names_numbervars_frame
    ld.var_names_numbervars_frame = PL_open_foreign_frame(ld)
    return savedf
end

# PORT: pl-incl.h END_NUMBERVARS
"Discard the numbervars frame — undoing its bindings — and restore `savedf` (pl-incl.h)."
function END_NUMBERVARS(ld::PL_local_data, save::Bool, savedf::Int)::Nothing
    if save
        PL_discard_foreign_frame(ld, ld.var_names_numbervars_frame)
        ld.var_names_numbervars_frame = savedf
    end
    return nothing
end

# PORT: pl-write.c bind_varnames
"Bind each variable of the `Name = Var` list term reference `names` holds to `'\$VAR'(Name)` (pl-write.c)."
function bind_varnames(ld::PL_local_data{T}, names::term_t)::Bool where {T}
    check_cycle_after = 1000

    tail = PL_copy_term_ref(ld, names)
    head = PL_new_term_ref(ld)
    var = PL_new_term_ref(ld)
    namet = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)

    while PL_get_list_ex(ld, tail, head, tail)
        if PL_is_functor(ld, head, mk_sym(T, :(=)), 2)
            _PL_get_arg(ld, 2, head, var)
            _PL_get_arg(ld, 1, head, namet)

            name = PL_get_atom_ex(ld, namet)
            name === nothing && return false
            if !atomIsAnyVarName(sym_text(name))
                return PL_domain_error(ld, "variable_name", namet)
            end

            if PL_is_variable(ld, var)
                setSlotValue!(ld, tmp + 1, mk_expr(T, T[mk_sym(T, Symbol("\$VAR")), name]))
                PL_unify(ld, var, tmp) || return false      # PL_unify_term(var, FUNCTOR_isovar1, …)
            end
        else
            return PL_type_error(ld, "variable_assignment", head)
        end

        check_cycle_after -= 1
        if check_cycle_after == 0 && lengthList(ld, tail, false) == -1
            return PL_type_error(ld, "list", head)
        end
    end

    return PL_get_nil_ex(ld, tail)
end

# PORT: pl-write.c pl_write_term3
# DIVERGES: the write options are built once the stream is known (upstream fills them as it goes):
# `portray_goal`'s goal, its options list and priority variable are kept until then (since group F,
# D-0123; until then refused: calling Prolog needed V9); the module's flags are the kernel's (`user`, or the one `module`
# names, else `user`); no quoted-stream representation flag is lost (`SIO_REPPL`/`SIO_REPPLU` set
# and restored, as upstream).
"""
Write the term `term` references to the stream `stream` names (0: the current output) with the
write_term/2,3 options list `opts` holds (pl-write.c).
"""
function pl_write_term3(
    ld::PL_local_data{T}, stream::term_t, term::term_t, opts::term_t
)::Bool where {T}
    gd = _query_gd(ld)

    vals = PL_scan_options(ld, opts, 0, "write_option", write_term_options)
    vals === nothing && return false

    quoted = something(vals[1], false)::Bool
    quote_non_ascii = something(vals[2], false)::Bool
    pattern_syntax_solo = something(vals[3], false)::Bool
    ignore_ops = something(vals[4], false)::Bool
    portable = something(vals[5], false)::Bool
    dotlists = something(vals[6], false)::Bool
    braceterms = vals[7] === nothing ? -1 : Int(vals[7]::Bool)
    numbervars = vals[8] === nothing ? -1 : Int(vals[8]::Bool)
    portray = false                                 # portray and portrayed write one variable
    vals[9] === nothing || (portray = vals[9]::Bool)
    vals[10] === nothing || (portray = vals[10]::Bool)
    gportray = something(vals[11], 0)::Int
    charescape = vals[12] === nothing ? -1 : Int(vals[12]::Bool)
    charescape_unicode = vals[13] === nothing ? -1 : Int(vals[13]::Bool)
    max_depth = something(vals[14], 0)::Int
    max_text = something(vals[15], -1)::Int
    truncated = something(vals[16], 0)::Int
    mname = vals[17] === nothing ? mk_sym(T, :user) : vals[17]::T
    bq = vals[18]
    attr = vals[19]
    priority = something(vals[20], 1200)::Int
    partial = something(vals[21], false)::Bool
    spacing = vals[22] === nothing ? :standard : _sym_of_text(sym_text(vals[22]::T))
    blobs = vals[23]
    cycles = something(vals[24], true)::Bool
    varnames = something(vals[25], 0)::Int
    nl = something(vals[26], false)::Bool
    fullstop = something(vals[27], false)::Bool
    no_lists = something(vals[28], false)::Bool
    integer_format = vals[29] === nothing ? "~d" : sym_text(vals[29]::T)
    float_format = vals[30] === nothing ? "~h" : sym_text(vals[30]::T)

    flags = 0
    if attr === nothing
        flags |= ld.prolog_flag_write_attributes
    else
        mask = writeAttributeMask(ld, attr::T)
        mask == 0 && return PL_error(ld, ERR_DOMAIN, mk_sym(T, :write_option), opts)
        flags |= mask
    end
    if blobs !== nothing
        mask = writeBlobMask(ld, blobs::T)
        mask < 0 && return PL_error(ld, ERR_DOMAIN, mk_sym(T, :write_option), opts)
        flags |= mask
    end
    if priority < 0 || priority > OP_MAXPRIORITY
        t = PL_new_term_ref(ld)
        setSlotValue!(ld, t + 1, mk_gnd(T, priority))           # PL_put_integer(t, priority)
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :operator_priority), t)
    end
    if spacing !== :standard && spacing !== :next_argument
        t = PL_new_term_ref(ld)
        setSlotValue!(ld, t + 1, vals[22]::T)                   # PL_put_atom(t, options.spacing)
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :spacing), t)
    end

    m = isCurrentModule(gd.modules, mname)
    m === nothing && (m = MODULE_user(gd))
    if charescape == 1 || (charescape == -1 && (m.flags & M_CHARESCAPE) != 0)
        flags |= PL_WRT_CHARESCAPES
    end
    if charescape_unicode == 1 ||
        (charescape_unicode == -1 && truePrologFlag(ld, PLFLAG_CHARESCAPE_UNICODE))
        flags |= PL_WRT_CHARESCAPES_UNICODE
    end
    (m.flags & RAT_NATURAL) != 0 && (flags |= PL_WRT_RAT_NATURAL)
    pg_options, pg_prec = 0, 0
    if gportray != 0
        ok, pg_options, pg_prec = put_write_options(ld, opts)
        (ok && PL_qualify(gd, ld, gportray, gportray)) || return false
        if (flags & PL_WRT_BLOB_PORTRAY) == 0       # isoff(&options, PL_WRT_BLOB_PORTRAY)
            portray = true
        end
    end
    if numbervars == -1
        numbervars = portray ? 1 : 0
    end

    quoted && (flags |= PL_WRT_QUOTED)
    quote_non_ascii && (flags |= PL_WRT_QUOTE_NON_ASCII)
    pattern_syntax_solo && (flags |= PL_WRT_PATTERN_SYNTAX_SOLO)
    ignore_ops && (flags |= PL_WRT_IGNOREOPS | PL_WRT_BRACETERMS)
    portable && (flags |= PL_WRT_PORTABLE)
    dotlists && (flags |= PL_WRT_DOTLISTS)
    braceterms == 0 && (flags |= PL_WRT_BRACETERMS)
    braceterms == 1 && (flags &= ~PL_WRT_BRACETERMS)
    numbervars == 1 && (flags |= PL_WRT_NUMBERVARS)
    portray && (flags |= PL_WRT_PORTRAY)
    cycles || (flags |= PL_WRT_NO_CYCLES)
    no_lists && (flags |= PL_WRT_NO_LISTS)
    partial && (flags |= PL_WRT_PARTIAL)

    # Set backquote handling flags
    mflags = m.flags
    if bq !== nothing
        f = setBackQuotes(ld, bq::T, mflags)
        f === nothing && return false
        mflags = f
    end
    if (mflags & BQ_STRING) != 0
        flags |= PL_WRT_BACKQUOTED_STRING
    elseif mflags == 0
        flags |= PL_WRT_BACKQUOTE_IS_SYMBOL
    end

    s = nothing
    rc = false
    savedf = BEGIN_NUMBERVARS(ld, varnames != 0)
    try
        if varnames != 0
            rc = bind_varnames(ld, varnames)
            rc || return false                          # goto out
            flags |= PL_WRT_VARNAMES
        end
        s = getTextOutputStream(ld, stream)
        s === nothing && return false                   # goto out

        options = write_options(gd, ld, s)
        options.flags = flags
        options.max_depth = max_depth
        options.max_text = max_text
        options.spacing = spacing
        options.integer_format = integer_format
        options.float_format = float_format
        options.m = m
        options.portray_goal = gportray                 # options.portray_goal = gportray
        options.write_options = pg_options
        options.prec_opt = pg_prec

        partial || PutOpenToken(EOF, s, options.flags, out_var_prefix(options)) # reset this
        if (options.flags & PL_WRT_QUOTED) != 0 && (s.flags & (SIO_REPPL | SIO_REPPLU)) == 0
            flag = truePrologFlag(ld, PLFLAG_CHARESCAPE_UNICODE) ? SIO_REPPLU : SIO_REPPL
            s.flags |= flag
            rc = writeTopTerm(term, priority, options)
            s.flags &= ~flag
        else
            rc = writeTopTerm(term, priority, options)
        end

        if rc && fullstop
            rc =
                PutToken(".", s, options.flags, out_var_prefix(options)) != 0 &&
                Putc(nl ? Int('\n') : Int(' '), s)
        elseif nl
            rc = Putc(Int('\n'), s)
        end

        if rc && truncated != 0
            rc = PL_unify_bool_ex(ld, truncated, options.truncated)
        end
    finally
        END_NUMBERVARS(ld, varnames != 0, savedf)        # out:
    end

    return (s === nothing || streamStatus(ld, s)) && rc
end

# PORT: pl-write.c write_term as pl_write_term2_va
# (PRED_IMPL("write_term", 2, write_term2, PL_FA_TRANSPARENT|PL_FA_ISO))
function pl_write_term2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return pl_write_term3(ld, 0, A1, A2) ? FTRUE : FFALSE
end

# PORT: pl-write.c write_term as pl_write_term3_va
# (PRED_IMPL("write_term", 3, write_term3, PL_FA_TRANSPARENT|PL_FA_ISO))
function pl_write_term3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    return pl_write_term3(ld, A1, A2, A3) ? FTRUE : FFALSE
end

# ── write/1,2, writeq/1,2, writeln/1,2, print/1,2 (pl-write.c), since R1e's write/1 family ─────

# PORT: pl-write.c do_write2
# DIVERGES: no stream release (no locks).
"Write the term `term` references to the stream `stream` names (0: the current output) with `flags` (pl-write.c)."
function do_write2(
    ld::PL_local_data{T}, stream::term_t, term::term_t, flags::Int, canonical::Bool
)::foreign_t where {T}
    gd = _query_gd(ld)
    s = getTextOutputStream(ld, stream)

    if s !== nothing
        options = write_options(gd, ld, s)

        options.flags = flags
        if !canonical
            options.flags |= ld.prolog_flag_write_attributes
        end
        options.m = MODULE_user(gd)
        (options.m.flags & M_CHARESCAPE) != 0 && (options.flags |= PL_WRT_CHARESCAPES)
        (options.m.flags & BQ_STRING) != 0 && (options.flags |= PL_WRT_BACKQUOTED_STRING)
        (options.m.flags & RAT_NATURAL) != 0 && (options.flags |= PL_WRT_RAT_NATURAL)

        PutOpenToken(EOF, s, options.flags, out_var_prefix(options))          # reset this
        rc = writeTopTerm(term, 1200, options)
        if rc && (flags & PL_WRT_NEWLINE) != 0
            rc = Putc(Int('\n'), s)
        end

        return streamStatus(ld, s) && rc ? FTRUE : FFALSE
    end

    return FFALSE
end

# PORT: pl-write.c pl_write2
"write/2: write the term `term` references to the stream `stream` names (pl-write.c)."
pl_write2(ld::PL_local_data{T}, stream::term_t, term::term_t) where {T} =
    do_write2(ld, stream, term, PL_WRT_NUMBERVARS, false)

# PORT: pl-write.c pl_writeln2
"writeln/2: as write/2, then a newline (pl-write.c)."
pl_writeln2(ld::PL_local_data{T}, stream::term_t, term::term_t) where {T} =
    do_write2(ld, stream, term, PL_WRT_NUMBERVARS | PL_WRT_NEWLINE, false)

# PORT: pl-write.c pl_writeq2
"writeq/2: write the term `term` references, quoted, to the stream `stream` names (pl-write.c)."
pl_writeq2(ld::PL_local_data{T}, stream::term_t, term::term_t) where {T} =
    do_write2(ld, stream, term, PL_WRT_QUOTED | PL_WRT_NUMBERVARS, false)

# The `print_write_options` flag's default value: `[portray(true), quoted(true), numbervars(true)]`
# (boot/toplevel.pl `init_debug_flags`). The kernel has no boot/toplevel.pl: print/2 reads the flag table
# (a `create_prolog_flag/3` or `set_prolog_flag/2` of the flag is seen) and takes this value where the table has none.
function _print_write_options(::Type{T})::T where {T}
    l = mk_nil(T)
    for name in (:numbervars, :quoted, :portray)             # from the end
        opt = mk_expr(T, T[mk_sym(T, name), mk_sym(T, Symbol("true"))])
        l = mk_expr(T, T[mk_sym(T, LIST_CONS_NAME), opt, l])
    end
    return l
end

# PORT: pl-write.c pl_print2
# DIVERGES: the `print_write_options` flag has its default (`_print_write_options`) where the table has none,
# so print/2 is write_term/3 with it (upstream falls back to `do_write2` without the flag).
"print/2: write the term `term` references as the `print_write_options` flag says (pl-write.c)."
function pl_print2(ld::PL_local_data{T}, stream::term_t, term::term_t)::foreign_t where {T}
    fid = PL_open_foreign_frame(ld)
    opts = PL_new_term_ref(ld)

    gd = ld.GD
    if gd === nothing ||
        !PL_current_prolog_flag(gd, ld, mk_sym(T, :print_write_options), opts)
        setSlotValue!(ld, opts + 1, _print_write_options(T))    # (the flag's default)
    end
    rc = pl_write_term3(ld, stream, term, opts)

    PL_discard_foreign_frame(ld, fid)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-write.c pl_write_canonical2
# DIVERGES: `singletons` is `PL_is_acyclic`'s verdict as upstream (a cyclic term is then written
# factorised by `writeTopTerm` since group F, D-0123; until then refused, decision 4a); the
# numbering is undone with the numbervars frame.
"write_canonical/2: the term `term` references, variables numbered, quoted, operators ignored (pl-write.c)."
function pl_write_canonical2(
    ld::PL_local_data{T}, stream::term_t, term::term_t
)::foreign_t where {T}
    savedf = BEGIN_NUMBERVARS(ld, true)
    rc = FFALSE
    try
        options = nv_options{T}(
            mk_sym(T, Symbol("\$VAR")),              # FUNCTOR_isovar1
            0, AV_SKIP,
            is_acyclic_cells(ld, -(term + 1)) ? 1 : 0,   # PL_is_acyclic(term), on the cells (L1d)
            false
        )

        if numberVars(ld, term, options, 0) != NV_ERROR
            rc = do_write2(
                ld, stream, term,
                PL_WRT_QUOTED | PL_WRT_QUOTE_NON_ASCII | PL_WRT_PATTERN_SYNTAX_SOLO |
                PL_WRT_IGNOREOPS | PL_WRT_VARNAMES | PL_WRT_NODOTINATOM | PL_WRT_BRACETERMS,
                true
            )
        end
    finally
        END_NUMBERVARS(ld, true, savedf)
    end

    return rc
end

# PORT: pl-write.c pl_write_canonical
"write_canonical/1: write_canonical/2 to the current output (pl-write.c)."
pl_write_canonical(ld::PL_local_data{T}, term::term_t) where {T} =
    pl_write_canonical2(ld, 0, term)

# PORT: pl-write.c pl_write
"write/1: write the term `term` references to the current output (pl-write.c)."
pl_write(ld::PL_local_data{T}, term::term_t) where {T} = pl_write2(ld, 0, term)

# PORT: pl-write.c pl_writeq
"writeq/1: write the term `term` references, quoted, to the current output (pl-write.c)."
pl_writeq(ld::PL_local_data{T}, term::term_t) where {T} = pl_writeq2(ld, 0, term)

# PORT: pl-write.c pl_print
"print/1: print/2 to the current output (pl-write.c)."
pl_print(ld::PL_local_data{T}, term::term_t) where {T} = pl_print2(ld, 0, term)

# PORT: pl-write.c pl_writeln
"writeln/1: write/1, then a newline (pl-write.c)."
pl_writeln(ld::PL_local_data{T}, term::term_t) where {T} =
    do_write2(ld, 0, term, PL_WRT_NUMBERVARS | PL_WRT_NEWLINE, false)

# ── write_size/4 (pl-write.c:3283-3380), since LB5 ─────────────────────────────────────────────

# PORT: pl-write.c limit_size_stream
# DIVERGES: `SIZEOF_WCHAR_T` is 4, so no `lead` field (upstream's pending UTF-16 lead surrogate). `write_size` does not
# make one yet: the kernel's stream layer has no custom write function (OWNER S2b, see `write_size`); the type and its
# two functions are the port of the table's content, driven directly.
"The stream `write_size/4` measures with: the limits, the widest line and the position reached (pl-write.c)."
mutable struct limit_size_stream
    stream::Union{Nothing, IOSTREAM}    # Limited stream
    max_width::Int64                    # Max line pos
    max_height::Int64                   # Max line count
    width::Int64                        # Max width reached
    position::IOPOS                     # Current position
end

# PORT: pl-write.c Swrite_lss
# DIVERGES: the buffer is `mem` from `from`, `size` bytes of wide characters (a stream's own write function gets the same
# triple, `S_write`), each four bytes in the host's order, as upstream casts `buf` to `wchar_t *`; `SIZEOF_WCHAR_T` is 4, so
# no UTF-16 lead is stashed. A limit passed returns -1 without `errno = EINVAL` (a failed write of a function set passes no
# errno, see `S_write`).
"Update the position of `lss` over the wide characters in `size` bytes of `mem` from `from`: `size`, or -1 past a limit (pl-write.c)."
function Swrite_lss(lss::limit_size_stream, mem::Vector{UInt8}, from::Int, size::Int)::Int
    @assert size % 4 == 0           # assert(size % sizeof(wchar_t) == 0)
    i = from
    stop = from + size

    while i < stop
        w =
            UInt32(mem[i]) | (UInt32(mem[i + 1]) << 8) | (UInt32(mem[i + 2]) << 16) |
            (UInt32(mem[i + 3]) << 24)
        chr = Int(reinterpret(Int32, w))                # int chr = *data++
        i += 4

        Supdatepos(lss.position, chr)
        if lss.position.linepos > lss.width
            lss.width = lss.position.linepos
        end
    end

    # Height is 0 when nothing was written, otherwise lineno + 1 (newlines seen plus the current line).
    height = (lss.width > 0 || lss.position.lineno > 0) ? lss.position.lineno + 1 : 0
    if lss.width > lss.max_width || height > lss.max_height
        return -1
    end

    return size
end

# PORT: pl-write.c Sclose_lss
"Close the limit stream: nothing to release, 0 (pl-write.c)."
function Sclose_lss(lss::limit_size_stream)::Int
    return 0
end

# PORT: pl-write.c writeReleasedBlob
# DIVERGES: the kernel has no `PL_free_blob`, so no blob is released (a blob's type name is always known: `blob_type`, see
# `pl_blob_released1_va`): nothing in `writeAtom` calls it. Called with a blob it writes `<type>(freed)` for that blob's
# type, as upstream does for the type of a released one; with an atom that is no blob, `blob_type` throws `ArgumentError`.
"Write `<Type>(freed)` for the blob `a`, whose data was released, to `options.out` (pl-write.c)."
function writeReleasedBlob(a::T, options::write_options{T})::Bool where {T}
    PutString("<", options.out) || return false
    PutString(String(blob_type(a)), options.out) || return false
    return PutString(">(freed)", options.out)
end

# PORT: pl-write.c write_length_options
"write_size/4's options, in upstream's order (pl-write.c)."
const write_length_options = (
    PL_option_t(:max_width, OPT_INT64), PL_option_t(:max_height, OPT_INT64)
)

# PORT: pl-write.c write_size
# DIVERGES: representation only. Upstream writes to a stream of its own (`limit_size_stream`, its
# function set `Swrite_lss`) that tracks the position of every character and fails the write with
# EINVAL once the width or height passes the limit (pl-write.c:3283-3340, :3366-3376). The kernel's
# stream layer has no custom write function (its function sets are the memory, string and OS-file
# ones), so the term is written into a memory stream (`tellString`, as format's call-backs do) and
# measured afterwards: the UTF-8 text is walked with `Supdatepos` over a fresh `IOPOS`, the same
# update upstream applies, and the limits are checked once, after the write. The answer is the same;
# the difference is only that output exceeding a limit is produced in full before the call fails (it
# differs for output that would exhaust memory), and that the I/O-error exception upstream clears
# (`PL_clear_exception`) is never raised.
# OWNER: S2b (stream-layer custom functions; docs/architecture.md section S2b, evidence/R2/status_board.md): a
# function set with its own `S_write`, as `Swrite_lss` (pl-write.c:3293-3350, installed by the `lss_functions` table at
# :3352-3357), needs a function set that is a stream's own.
# What the kernel does now: write into a memory stream, measure afterwards, fail after the write. What upstream does:
# `write_size` (pl-write.c:3366-3430) writes into a `limit_size_stream`, checks the limits in `Swrite_lss` per buffer
# and breaks the write with `errno = EINVAL` (:3338). S2b removes this DIVERGES.
"""
write_size(+Term, -Width, -Height, +Options): `Width` and `Height` of the text `write_term(Term, Options)`
produces; fails when `max_width(W)` or `max_height(H)` of `Options` is passed (pl-write.c).
"""
function write_size(
    ld::PL_local_data{T}, A1::term_t, A2::term_t, A3::term_t, A4::term_t
)::Bool where {T}
    lims = PL_scan_options(ld, A4, 0, "write_length_option", write_length_options)
    lims === nothing && return false
    max_width = something(lims[1], typemax(Int64))::Int
    max_height = something(lims[2], typemax(Int64))::Int

    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    oldmask = ld.prolog_flag_mask                          # (*) upstream's oldmask
    rc = false
    tellString(ld, bufp, sizep, ENC_UTF8)
    try
        clearPrologFlagMask!(ld, PLFLAG_ISO)
        rc = pl_write_term3(ld, 0, A1, A4)
    finally
        ld.prolog_flag_mask = oldmask
        toldString(ld)
    end
    rc || return false

    pos = IOPOS()
    width = 0
    if sizep[] > 0
        text = bufp[]::Vector{UInt8}
        for ch in String(text[1:sizep[]])
            Supdatepos(pos, Int(ch))
            pos.linepos > width && (width = pos.linepos)
        end
    end
    height = (width > 0 || pos.lineno > 0) ? pos.lineno + 1 : 0
    (width > max_width || height > max_height) && return false
    return PL_unify_int64(ld, A2, width) && PL_unify_int64(ld, A3, height)
end

# PORT: pl-write.c write_size as pl_write_size4_va
# (PRED_IMPL("write_size", 4, write_size, PL_FA_TRANSPARENT))
function pl_write_size4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    return write_size(ld, A1, A2, A3, A4) ? FTRUE : FFALSE
end

# PORT: pl-write.c put_token
# DIVERGES: `PL_get_stream_handle` is `term_stream_handle(SH_ERRORS|SH_ALIAS)` (no `SH_NOPAIR`: `get_stream_handle`
# refuses a stream pair by name); `PL_get_nchars(A2, …, CVT_ATOM|CVT_STRING|CVT_EXCEPTION)` is `PL_get_text` and
# `PL_canonicalise_text_ex`, then the refusal of a wide text, `representation_error(encoding)` for ISO Latin-1 as
# upstream's `PL_mb_text`; `PL_release_stream` is `streamStatus` (an error on the stream is raised, an unbuffered stream is written out).
"`\$put_token(+Stream, +Token)`: write the atom or string `Token` as a token: a space first where it would join the last one (pl-write.c)."
function put_token(ld::PL_local_data{T}, A1::term_t, A2::term_t)::Bool where {T}
    out = term_stream_handle(ld, A1, SH_ERRORS | SH_ALIAS)          # PL_get_stream_handle(A1, &out)
    out === nothing && return false
    txt = PL_get_text(ld, A2, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)
    txt === nothing && return false
    PL_canonicalise_text_ex(ld, txt) || return false
    txt.encoding === ENC_WCHAR && return text_representation_error(ld, ENC_ISO_LATIN_1)

    if PutTokenN(txt.text, out, 0) != 0
        return streamStatus(ld, out)                                # PL_release_stream(out)
    end

    streamStatus(ld, out)                                           # PL_release_stream(out)
    return false
end

# PORT: pl-write.c $put_token as pl_put_token2_va
# (PRED_IMPL("$put_token", 2, put_token, 0))
function pl_put_token2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return put_token(ld, A1, A2) ? FTRUE : FFALSE
end

# PORT: pl-write.c needs_quotes
# DIVERGES: `PL_get_atom_ex` is the kernel's (pl-error.jl): the atom, or `nothing` with the type error raised.
"`\$needs_quotes(+Atom)`: true when `quoted(true)` would write the atom in quotes (pl-write.c)."
function needs_quotes(ld::PL_local_data{T}, A1::term_t)::Bool where {T}
    a = PL_get_atom_ex(ld, A1)
    a === nothing && return false
    return !unquoted_atom(a, MODULE_user(_query_gd(ld)).var_prefix)
end

# PORT: pl-write.c $needs_quotes as pl_needs_quotes1_va
# (PRED_IMPL("$needs_quotes", 1, needs_quotes, 0))
function pl_needs_quotes1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return needs_quotes(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-write.c put_quoted_options
"`\$put_quoted/4`'s options (pl-write.c)."
const put_quoted_options = (PL_option_t(:character_escapes_unicode, OPT_BOOL),)

# PORT: pl-write.c put_quoted_codes
# DIVERGES: `PL_scan_options` answers the values (`nothing` for an option not given: upstream's -1); `PL_get_stream_handle` is
# `term_stream_handle(SH_ERRORS|SH_ALIAS)` and `PL_release_stream` is `streamStatus` (see `put_token`); `PL_get_char_ex(A2, &quote,
# false)` is `PL_get_char` (its DIVERGES: the same error); `PL_get_wchars(A3, …, CVT_LIST|CVT_STRING|CVT_EXCEPTION)` is `PL_get_text`
# and `PL_canonicalise_text_ex`, the code at each index `text_code_at`. As upstream, the stream is released only when every
# character was written.
"`\$put_quoted(+Stream, +Quote, +Codes, +Options)`: write `Codes` in the escaped character syntax, without the quotes (pl-write.c)."
function put_quoted_codes(
    ld::PL_local_data{T}, A1::term_t, A2::term_t, A3::term_t, A4::term_t
)::Bool where {T}
    flags = PL_WRT_CHARESCAPES
    rc = true

    vals = PL_scan_options(ld, A4, 0, "write_option", put_quoted_options)
    vals === nothing && return false
    charescape_unicode = vals[1] === nothing ? -1 : Int(vals[1]::Bool)

    if charescape_unicode == 1 ||
        (charescape_unicode == -1 && truePrologFlag(ld, PLFLAG_CHARESCAPE_UNICODE))
        flags |= PL_WRT_CHARESCAPES_UNICODE
    end

    out = term_stream_handle(ld, A1, SH_ERRORS | SH_ALIAS)          # PL_get_stream_handle(A1, &out)
    out === nothing && return false
    quote_ = PL_get_char(ld, A2, false)                             # PL_get_char_ex(A2, &quote, false)
    quote_ === nothing && return false
    txt = PL_get_text(ld, A3, CVT_LIST | CVT_STRING | CVT_EXCEPTION)
    txt === nothing && return false
    PL_canonicalise_text_ex(ld, txt) || return false

    len = PL_text_length(txt)
    i = 0
    while rc && i < len
        rc = putQuoted(text_code_at(txt, i)::Int, quote_, flags, out) >= 0
        i += 1
    end

    rc && (rc = streamStatus(ld, out))                              # PL_release_stream(out)

    return rc
end

# PORT: pl-write.c $put_quoted as pl_put_quoted_codes4_va
# (PRED_IMPL("$put_quoted", 4, put_quoted_codes, 0))
function pl_put_quoted_codes4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    return put_quoted_codes(ld, A1, A2, A3, A4) ? FTRUE : FFALSE
end

# PORT: pl-write.c BeginPredDefs as PL_predicates_from_write
# DIVERGES: the entries of the predicates the kernel has ported, in upstream's order
# (write:3423-3432).
"pl-write.c's registration table (`BeginPredDefs(write)`): the ported entries."
const PL_predicates_from_write = (
    PL_extension(
        "write_term", 2, pl_write_term2_va, PL_FA_TRANSPARENT | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(
        "write_term", 3, pl_write_term3_va, PL_FA_TRANSPARENT | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension("nl", 0, pl_nl0_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("nl", 1, pl_nl1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("\$put_token", 2, pl_put_token2_va, PL_FA_VARARGS),
    PL_extension("\$put_quoted", 4, pl_put_quoted_codes4_va, PL_FA_VARARGS),
    PL_extension("\$needs_quotes", 1, pl_needs_quotes1_va, PL_FA_VARARGS),
    PL_extension("write_size", 4, pl_write_size4_va, PL_FA_TRANSPARENT | PL_FA_VARARGS)
)
