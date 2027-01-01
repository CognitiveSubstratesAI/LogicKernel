# UPSTREAM: swipl-devel packages/xpce/src/h/syntax.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2017, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: syntax.h syntax_table as SyntaxTable
@NewClass struct SyntaxTable
    name::Name                     # Name of this table
    size::PceInt                   # Size of the table (256)
    sentence_end::PceRegex         # End-Of-Sentence
    paragraph_end::PceRegex        # End-Of-Pargraph
    qq_start::Name                 # Quasi quotation start
    qq_end::Name                   # Quasi quotation end
    language::Name                 # Specific language hooks
    line_comment::Name             # Line comment start
    keywords::PceVector            # ordered set of keywords
    keyword_case_sensitive::BoolObj # Keywords are case sensitive
    table::Union{Nothing, Vector{UInt16}} # Type-flags
    context::Union{Nothing, Vector{UInt8}} # Context info
end

# PORT: syntax.h makeCFlag
makeCFlag(n::Int)::UInt16 = UInt16(1 << (n - 1))
# PORT: syntax.h LC
const LC = makeCFlag(1)         # Lower case letter
# PORT: syntax.h UC
const UC = makeCFlag(2)         # Upper case letter
# PORT: syntax.h DI
const DI = makeCFlag(3)         # Digit
# PORT: syntax.h WS
const WS = makeCFlag(4)         # Word separator (in symbol)
# PORT: syntax.h SY
const SY = makeCFlag(5)         # Other symbol-characters
# PORT: syntax.h OB
const OB = makeCFlag(6)         # Open Brace (context: close)
# PORT: syntax.h CB
const CB = makeCFlag(7)         # Close Brace (context: open)
# PORT: syntax.h EL
const EL = makeCFlag(8)         # Ends Line
# PORT: syntax.h BL
const BL = makeCFlag(9)         # Blank
# PORT: syntax.h QT
const QT = makeCFlag(10)         # String quote (context: escape)
# PORT: syntax.h PU
const PU = makeCFlag(11)         # Punctuation
# PORT: syntax.h EB
const EB = makeCFlag(12)         # End Buffer/string
# PORT: syntax.h CS
const CS = makeCFlag(13)         # Comment-start (context: 2nd char)
# PORT: syntax.h CE
const CE = makeCFlag(14)         # Comment-end (context: 2nd char)
# PORT: syntax.h CT
const CT = makeCFlag(15)         # Control character
# PORT: syntax.h XD
const XD = makeCFlag(16)         # Xdigit
# PORT: syntax.h AN
const AN = LC | UC | DI | WS | SY  # General symbol-character
# PORT: syntax.h streq
streq(s, t)::Bool = s !== nothing && t !== nothing && s == t
# PORT: syntax.h UNICODE_MAX
const UNICODE_MAX = 0x10FFFF
# PORT: syntax.h EOS
const EOS = 0                      # end of string
# PORT: syntax.h ESC
const ESC = 27                     # char escape
# PORT: syntax.h TAB
const TAB = 9                      # tab character
# PORT: syntax.h DEL
const DEL = 127                    # delete character
# PORT: syntax.h Control
Control(x::Integer) = x & 0o37
# PORT: syntax.h isCharCode
isCharCode(c::Integer)::Bool = c >= 0 && c <= UNICODE_MAX
# PORT: syntax.h Is8char
@inline Is8char(c::Integer)::Bool = c & ~255 == 0
# PORT: syntax.h HasSyntax8
@inline HasSyntax8(c::Integer, f::UInt16)::Bool = char_flags[c + 1] & f != 0
# PORT: syntax.h HasSyntax
@inline HasSyntax(c::Integer, f::UInt16)::Bool = Is8char(c) && HasSyntax8(c, f)
# PORT: syntax.h iscsym
iscsym(c::Integer)::Bool = iswalnum(c) || c == UInt8('_')
# PORT: syntax.h isopenbrace
isopenbrace(c::Integer)::Bool = HasSyntax(c, OB)
# PORT: syntax.h isclosebrace
isclosebrace(c::Integer)::Bool = HasSyntax(c, CB)
# PORT: syntax.h isendsline
isendsline(c::Integer)::Bool = HasSyntax(c, EL)
# PORT: syntax.h isquote
isquote(c::Integer)::Bool = HasSyntax(c, QT)
# PORT: syntax.h issymbol
issymbol(c::Integer)::Bool = HasSyntax(c, SY)
# PORT: syntax.h iswordsep
iswordsep(c::Integer)::Bool = HasSyntax(c, WS)
# PORT: syntax.h ischtype
ischtype(c::Integer, tp::UInt16)::Bool = HasSyntax(c, tp)
# PORT: syntax.h ismatching
ismatching(c1::Integer, c2::Integer)::Bool = Is8char(c1) && char_context[c1 + 1] == c2
# PORT: syntax.h isstringescape
isstringescape(q::Integer, e::Integer)::Bool = Is8char(q) && char_context[q + 1] == e
# PORT: syntax.h isblank
isblank(c::Integer)::Bool = c == UInt8(' ') || c == UInt8('\t')
# PORT: syntax.h THasSyntax
@inline THasSyntax(t, c::Integer, f::UInt16)::Bool =
    Is8char(c) && (t.table::Vector{UInt16})[c + 1] & f != 0
# PORT: syntax.h THasSyntaxEx
@inline THasSyntaxEx(t, c::Integer, f::UInt16, func::F) where {F} =
    Is8char(c) ? t.table[c + 1] & f != 0 : Bool(func(Int(c)))
# PORT: syntax.h tislower
tislower(t, c::Integer)::Bool = THasSyntax(t, c, LC)
# PORT: syntax.h tisupper
tisupper(t, c::Integer)::Bool = THasSyntax(t, c, UC)
# PORT: syntax.h tisdigit
tisdigit(t, c::Integer)::Bool = THasSyntaxEx(t, c, DI, hostIsDigit)
# PORT: syntax.h tisopenbrace
tisopenbrace(t, c::Integer)::Bool = THasSyntax(t, c, OB)
# PORT: syntax.h tisclosebrace
tisclosebrace(t, c::Integer)::Bool = THasSyntax(t, c, CB)
# PORT: syntax.h tisendsline
tisendsline(t, c::Integer)::Bool = THasSyntaxEx(t, c, EL, hostIsEndsline)
# PORT: syntax.h tisblank
tisblank(t, c::Integer)::Bool = THasSyntax(t, c, BL)
# PORT: syntax.h tislayout
tislayout(t, c::Integer)::Bool = THasSyntaxEx(t, c, BL | EL, hostIsLayout)
# PORT: syntax.h tisquote
tisquote(t, c::Integer)::Bool = THasSyntax(t, c, QT)
# PORT: syntax.h tissymbol
tissymbol(t, c::Integer)::Bool = THasSyntax(t, c, SY)
# PORT: syntax.h tiswordsep
tiswordsep(t, c::Integer)::Bool = THasSyntax(t, c, WS)
# PORT: syntax.h tisprint
tisprint(t, c::Integer)::Bool = !THasSyntax(t, c, CT)
# PORT: syntax.h tisalnum
tisalnum(t, c::Integer)::Bool = THasSyntaxEx(t, c, AN, hostIsWordChar)
# PORT: syntax.h tisletter
tisletter(t, c::Integer)::Bool = THasSyntaxEx(t, c, LC | UC, hostIsLetter)
# PORT: syntax.h tiscsym
tiscsym(t, c::Integer)::Bool = tisalnum(t, c) || c == UInt8('_')
# PORT: syntax.h tischtype
tischtype(t, c::Integer, tp::UInt16)::Bool = THasSyntax(t, c, tp)
# PORT: syntax.h tismatching
tismatching(t, c1::Integer, c2::Integer)::Bool =
    Is8char(c1) && (t.context::Vector{UInt8})[c1 + 1] == c2
# PORT: syntax.h tisstringescape
tisstringescape(t, q::Integer, e::Integer)::Bool =
    Is8char(q) && (t.context::Vector{UInt8})[q + 1] == e
# PORT: syntax.h tiscommentstart
tiscommentstart(t, c::Integer)::Bool =
    THasSyntax(t, c, CS) && (t.context::Vector{UInt8})[c + 1] == 0
# PORT: syntax.h tiscommentend
tiscommentend(t, c::Integer)::Bool =
    THasSyntax(t, c, CE) && (t.context::Vector{UInt8})[c + 1] == 0
# PORT: syntax.h tiscommentstart1
tiscommentstart1(t, c::Integer)::Bool =
    THasSyntax(t, c, CS) && (t.context::Vector{UInt8})[c + 1] & 1 != 0
# PORT: syntax.h tiscommentend1
tiscommentend1(t, c::Integer)::Bool =
    THasSyntax(t, c, CE) && (t.context::Vector{UInt8})[c + 1] & 4 != 0
# PORT: syntax.h tiscommentstart2
tiscommentstart2(t, c::Integer)::Bool =
    THasSyntax(t, c, CS) && (t.context::Vector{UInt8})[c + 1] & 2 != 0
# PORT: syntax.h tiscommentend2
tiscommentend2(t, c::Integer)::Bool =
    THasSyntax(t, c, CE) && (t.context::Vector{UInt8})[c + 1] & 8 != 0
# PORT: syntax.h syntax as syntax_t
"The host language's symbols, `GD.syntax` (C: `GLOBAL struct {…} syntax`)."
mutable struct syntax_t
    uppercase::Bool                # keywords mapped to uppercase
    word_separator::Int            # current word separator
end
