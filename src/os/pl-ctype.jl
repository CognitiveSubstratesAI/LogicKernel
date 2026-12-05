# UPSTREAM: swipl-devel src/os/pl-ctype.c @ 18168e629eab
# UPSTREAM: swipl-devel src/os/pl-ctype.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# The character types of ASCII (since R1c): `_PL_char_types`, the reader's table for code points
# below 0x80, and the `is*` macros over it; `isBlankW`, which answers for every code point through
# the Unicode map's classes (src/pl-umap.jl). `char_type/2` and `code_type/2` (CT1b) are written in
# src/os/pl-ctype-pred.jl, which needs the FLI and so loads later, with the case predicates, `normalize_space/2` and
# the locale's encoding (CT1c); `setlocale/3` is in src/pl-sys.jl. `initEncoding` and `initCharTypes` are
# not written (a text stream is UTF-8, src/os/pl-stream.jl; `init_locale` is in pl-ctype-pred.jl, not called at boot);
# `initUnicodeAtoms` is at the end of this file.

# PORT: pl-ctype.h CT
"Control character (pl-ctype.h)."
const CT = 0
# PORT: pl-ctype.h SP
"Space (pl-ctype.h)."
const SP = 1
# PORT: pl-ctype.h SO
"Solo character (pl-ctype.h)."
const SO = 2
# PORT: pl-ctype.h SY
"Symbol character (pl-ctype.h)."
const SY = 3
# PORT: pl-ctype.h PU
"Punctuation character (pl-ctype.h)."
const PU = 4
# PORT: pl-ctype.h DQ
"Double quote (pl-ctype.h)."
const DQ = 5
# PORT: pl-ctype.h SQ
"Single quote (pl-ctype.h)."
const SQ = 6
# PORT: pl-ctype.h BQ
"Back quote (pl-ctype.h)."
const BQ = 7
# PORT: pl-ctype.h UC
"Uppercase character (pl-ctype.h)."
const UC = 8
# PORT: pl-ctype.h LC
"Lowercase character (pl-ctype.h)."
const LC = 9
# PORT: pl-ctype.h DI
"Digit (pl-ctype.h)."
const DI = 10

# PORT: pl-ctype.c _PL_char_types
# DIVERGES: a tuple (frozen: no module-level mutable state), 1-based: the type of code c is
# `_PL_char_types[c + 1]`.
"The character type of each ASCII code, 0..127 (pl-ctype.c)."
const _PL_char_types = (
    #= ^@  ^A  ^B  ^C  ^D  ^E  ^F  ^G  ^H  ^I  ^J  ^K  ^L  ^M  ^N  ^O    0-15 =#
    CT, CT, CT, CT, CT, CT, CT, CT, CT, SP, SP, SP, SP, SP, CT, CT,
    #= ^P  ^Q  ^R  ^S  ^T  ^U  ^V  ^W  ^X  ^Y  ^Z  ^[  ^\  ^]  ^^  ^_   16-31 =#
    CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT, CT,
    #= sp   !   "   #   $   %   &   '   (   )   *   +   ,   -   .   /   32-47 =#
    SP, SO, DQ, SY, SY, SO, SY, SQ, PU, PU, SY, SY, PU, SY, SY, SY,
    #=  0   1   2   3   4   5   6   7   8   9   :   ;   <   =   >   ?   48-63 =#
    DI, DI, DI, DI, DI, DI, DI, DI, DI, DI, SY, SO, SY, SY, SY, SY,
    #=  @   A   B   C   D   E   F   G   H   I   J   K   L   M   N   O   64-79 =#
    SY, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC,
    #=  P   Q   R   S   T   U   V   W   X   Y   Z   [   \   ]   ^   _   80-95 =#
    UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, UC, PU, SY, PU, SY, UC,
    #=  `   a   b   c   d   e   f   g   h   i   j   k   l   m   n   o   96-111 =#
    BQ, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC,
    #=  p   q   r   s   t   u   v   w   x   y   z   {   |   }   ~  ^?   112-127 =#
    LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, LC, PU, PU, PU, SY, CT
)

# The type of an ASCII code `c` (`_PL_char_types[(unsigned)(c)]`); -1 for any other code.
@inline _char_type(c::Int)::Int = (c % UInt32) < 0x80 ? Int(_PL_char_types[c + 1]) : -1

# PORT: pl-ctype.h isControl
"Is `c` an ASCII control character (pl-ctype.h)?"
isControl(c::Int)::Bool = _char_type(c) == CT
# PORT: pl-ctype.h isBlank
"Is `c` ASCII layout (pl-ctype.h)?"
isBlank(c::Int)::Bool = _char_type(c) == SP
# PORT: pl-ctype.h isGraph
"Is `c` a visible ASCII character (pl-ctype.h)?"
isGraph(c::Int)::Bool = _char_type(c) > SP
# PORT: pl-ctype.h isDigit
"Is `c` an ASCII digit (pl-ctype.h)?"
isDigit(c::Int)::Bool = _char_type(c) == DI
# PORT: pl-ctype.h isLower
"Is `c` an ASCII lowercase letter (pl-ctype.h)?"
isLower(c::Int)::Bool = _char_type(c) == LC
# PORT: pl-ctype.h isUpper
"Is `c` an ASCII uppercase letter or `_` (pl-ctype.h)?"
isUpper(c::Int)::Bool = _char_type(c) == UC
# PORT: pl-ctype.h isSymbol
"Is `c` an ASCII symbol character (pl-ctype.h)?"
isSymbol(c::Int)::Bool = _char_type(c) == SY
# PORT: pl-ctype.h isPunct
"Is `c` ASCII punctuation (pl-ctype.h)?"
isPunct(c::Int)::Bool = _char_type(c) == PU
# PORT: pl-ctype.h isSolo
"Is `c` an ASCII solo character (pl-ctype.h)?"
isSolo(c::Int)::Bool = _char_type(c) == SO
# PORT: pl-ctype.h isAlpha
"Is `c` an ASCII letter, digit or `_` (pl-ctype.h)?"
isAlpha(c::Int)::Bool = _char_type(c) >= UC
# PORT: pl-ctype.h isLetter
"Is `c` an ASCII letter (pl-ctype.h)?"
isLetter(c::Int)::Bool = isLower(c) || isUpper(c)
# PORT: pl-ctype.h isSign
"Is `c` a sign, `-` or `+` (pl-ctype.h)?"
isSign(c::Int)::Bool = c == Int('-') || c == Int('+')
# PORT: pl-ctype.h isDecimal
"Is `c` one of the ten digits from `zero` (pl-ctype.h)?"
isDecimal(zero::Int, c::Int)::Bool = c >= zero && c <= zero + 9

# PORT: pl-ctype.h toLower
# (DWIM1: pl-dwim.c's `makeLower`)
"The lowercase letter of the uppercase ASCII letter `c`: `c + 'a' - 'A'` (pl-ctype.h)."
toLower(c::Int)::Int = c + Int('a') - Int('A')
# PORT: pl-ctype.h makeLower
"`c` as a lowercase ASCII letter when it is an uppercase one, else `c` (pl-ctype.h)."
makeLower(c::Int)::Int = (c >= Int('A') && c <= Int('Z')) ? toLower(c) : c

# PORT: pl-ctype.h matchingBracket
"The bracket that closes `c` (`[`, `{` or `(`), else 0 (pl-ctype.h)."
matchingBracket(c::Int)::Int =
    if c == Int('[')
        Int(']')
    elseif c == Int('{')
        Int('}')
    elseif c == Int('(')
        Int(')')
    else
        0
    end

# PORT: pl-ctype.h isBlankW
"Is `c` layout: ASCII by the table, any other code point by its Unicode class (pl-ctype.h)."
isBlankW(c::Int)::Bool =
    (c % UInt32) < 0x80 ? _char_type(c) == SP : (PL_ctype_flags(c) & PL_CTYPE_SPACE) != 0
# PORT: pl-ctype.h isDigitW
"Is `c` an ASCII digit (pl-ctype.h: deliberately ASCII only)?"
isDigitW(c::Int)::Bool = (c % UInt32) < 0x80 ? _char_type(c) == DI : false
# PORT: pl-ctype.h isSymbolW
"Is `c` an ASCII symbol character (pl-ctype.h: deliberately ASCII only)?"
isSymbolW(c::Int)::Bool = (c % UInt32) < 0x80 ? _char_type(c) == SY : false
# PORT: pl-ctype.h isPunctW
"Is `c` ASCII punctuation (pl-ctype.h: deliberately ASCII only)?"
isPunctW(c::Int)::Bool = (c % UInt32) < 0x80 ? _char_type(c) == PU : false

# ── the locale categories of setlocale/3 (pl-ctype.c) ───────────────────────────────────────────────────────
# ORIGINAL (CT1a): the values of `<locale.h>`'s `LC_*` on glibc (bits/locale.h: `__LC_CTYPE` …), as the kernel runs on
# Linux (`LIBC`, src/os/pl-os.jl). setlocale/3 itself, which reads this table, sits in src/pl-sys.jl: it needs the
# FLI, which is loaded after this file.
const LC_CTYPE = Cint(0)
const LC_NUMERIC = Cint(1)
const LC_TIME = Cint(2)
const LC_COLLATE = Cint(3)
const LC_MONETARY = Cint(4)
const LC_MESSAGES = Cint(5)
const LC_ALL = Cint(6)

# PORT: pl-ctype.c lccat
"A locale category and its Prolog name (pl-ctype.c `lccat`)."
struct lccat
    category::Cint
    name::String
end

# PORT: pl-ctype.c lccats
# DIVERGES: a tuple (frozen); a loop over it ends at its last entry, where upstream's ends at the `{0, NULL}` entry.
"The categories setlocale/3 accepts, in upstream's order (pl-ctype.c)."
const lccats = (
    lccat(LC_ALL, "all"),
    lccat(LC_COLLATE, "collate"),
    lccat(LC_CTYPE, "ctype"),
    lccat(LC_MESSAGES, "messages"),
    lccat(LC_MONETARY, "monetary"),
    lccat(LC_NUMERIC, "numeric"),
    lccat(LC_TIME, "time")
)

# ── the class tests and the digit and bracket maps of pl-ctype.c (PORT-Q2) ──────────────────────────────────
# These are the small functions of pl-ctype.c that need nothing but the character tables and the Unicode map; they were
# written in src/os/pl-ctype-pred.jl (CT1b) and sit here, in the file that mirrors pl-ctype.c's path. `f_paren_close`,
# `f_paren_open`, `PL_wcwidth`, `f_is_decimal` and `decimal_weight` are defined in src/pl-read.jl, which loads later:
# a call resolves them when it runs.

# PORT: pl-ctype.c mkctype
# DIVERGES: the class tests `f_is_alnum` … `f_is_upper` that upstream's `mkctype(name, mask)` lines generate are
# written out, each with its docstring, in src/os/pl-ctype-pred.jl; this macro has the same expansion
# (`(PL_ctype_flags(chr) & mask) != 0`) and test/core_text/test_ctype_class_a_swipl.jl compares it with them.
"`@mkctype(name, mask)` (pl-ctype.c): defines `f_is_<name>(chr)`, true when the Unicode flags of `chr` meet `mask`."
macro mkctype(name, mask)
    fname = Symbol(:f_is_, name)
    return esc(
        quote
            function $fname(chr::Int)::Bool
                return (Int(PL_ctype_flags(chr)) & Int($mask)) != 0
            end
        end
    )
end

# PORT: pl-ctype.c f_is_ascii
"Is `chr` an ASCII code (pl-ctype.c)?"
f_is_ascii(chr::Int)::Bool = chr >= 0 && chr < 128

# PORT: pl-ctype.c fiscsym
"Is `chr` a C identifier character: ASCII letter, digit or `_` (pl-ctype.c)?"
fiscsym(chr::Int)::Bool = isAlpha(chr) || chr == Int('_')

# PORT: pl-ctype.c fiscsymf
"Can `chr` start a C identifier: an ASCII letter or `_` (pl-ctype.c)?"
fiscsymf(chr::Int)::Bool = isLetter(chr) || chr == Int('_')

# PORT: pl-ctype.c iseof
"Is `chr` end of file (pl-ctype.c)?"
iseof(chr::Int)::Bool = chr == -1

# PORT: pl-ctype.c isnl
"Is `chr` a newline (pl-ctype.c)?"
isnl(chr::Int)::Bool = chr == Int('\n')

# PORT: pl-ctype.c fparen
"The bracket that closes `chr`, else -1 (pl-ctype.c)."
fparen(chr::Int)::Int = f_paren_close(chr)

# PORT: pl-ctype.c rparen
"The bracket that `chr` closes, else -1 (pl-ctype.c)."
rparen(chr::Int)::Int = f_paren_open(chr)

# PORT: pl-ctype.c fwidth
"The display width of `chr` (pl-ctype.c)."
fwidth(chr::Int)::Int = PL_wcwidth(chr)

# PORT: pl-ctype.c fdigit
"The weight of the ASCII digit `chr`, else -1 (pl-ctype.c; `chr <= 0xff && isdigit(chr)`)."
fdigit(chr::Int)::Int = (chr >= Int('0') && chr <= Int('9')) ? chr - Int('0') : -1

# PORT: pl-ctype.c rdigit
"The ASCII digit with weight `d`, else -1 (pl-ctype.c)."
rdigit(d::Int)::Int = (d >= 0 && d <= 9) ? d + Int('0') : -1

# PORT: pl-ctype.c ff_decimal
"The weight of the decimal digit `chr`, in any script, else -1 (pl-ctype.c)."
ff_decimal(chr::Int)::Int = f_is_decimal(chr) ? decimal_weight(chr) : -1

# PORT: pl-ctype.c fxdigit
"The weight of the hexadecimal digit `chr`, else -1 (pl-ctype.c)."
function fxdigit(chr::Int)::Int
    chr > 0xff && return -1
    (chr >= Int('0') && chr <= Int('9')) && return chr - Int('0')
    (chr >= Int('a') && chr <= Int('f')) && return chr - Int('a') + 10
    (chr >= Int('A') && chr <= Int('F')) && return chr - Int('A') + 10
    return -1
end

# PORT: pl-ctype.c rxdigit
"The lowercase hexadecimal digit with weight `d`, else -1 (pl-ctype.c)."
function rxdigit(d::Int)::Int
    (d >= 0 && d <= 9) && return d + Int('0')
    (d >= 10 && d <= 15) && return d - 10 + Int('a')
    return -1
end

# PORT: pl-ctype.c initUnicodeAtoms
# DIVERGES: the local data has no `unicode_atoms` field (the flag of that name is `accept` and cannot be set,
# src/os/pl-prologflag.jl), so the answer is the default upstream returns without local data (`S_UATOMS_ACCEPT`);
# `HAS_LD` always holds here.
"The default atom-content policy of a new stream (pl-ctype.c)."
initUnicodeAtoms()::Sunicode_atoms_t = S_UATOMS_ACCEPT
