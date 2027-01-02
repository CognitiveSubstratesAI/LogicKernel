# UPSTREAM: swipl-devel src/pl-read.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-read.c (also the backport 7f8024cc, already ported): cell-tag access behind pl-data.h macros, no change of value, order, error or side effect.
# THE READER (R1; decided by the user, 2026-10-07: SWI-7's default syntax only, refused constructs
# an explicit error). Since R1c the SCANNER: the Unicode classifiers over the map (src/pl-umap.jl),
# the raw read of one term's text from a stream (comments dropped, positions kept, `raw_read`), the
# syntax errors with their location, numbers (`str_number`: every base syntax, digit groups,
# `1r3` rationals, floats with `Inf` and `NaN`), escapes and quoted text, the variable table, and
# the tokeniser (`get_token`). Since R1d the PARSER: the term stack, the operator queues and their
# resolution, `complex_term`'s state machine (its suspended levels on a vector of frames), the
# list, bracket and compound readers, `read_term`; and `atom_to_term/3`, `term_to_atom/2`,
# `term_string/2` — since R1e's core, in both directions (the write: src/pl-write.jl
# `PL_write_term`). Since RD1 read_term/2,3, read/1,2 and `$raw_read/1,2` read from a stream (the stream table).

# ── the Unicode classifiers (pl-read.c) ─────────────────────────────────────────────────────────

# PORT: pl-read.c CharTypeA
"The type of ASCII code `c` (`_PL_char_types`) (pl-read.c)."
@inline CharTypeA(c::Int)::Int = Int(_PL_char_types[(c & 0x7f) + 1])

# PORT: pl-read.c pl_cat_is_id_start
"Does the category start an identifier (pl-read.c)?"
pl_cat_is_id_start(cat::u_category)::Bool =
    cat == U_CAT_ID_START_ATOM || cat == U_CAT_ID_START_VARIABLE

# PORT: pl-read.c pl_cat_is_id_continue
"Does the category continue an identifier (pl-read.c)?"
function pl_cat_is_id_continue(cat::u_category)::Bool
    return cat == U_CAT_ID_CONTINUE || cat == U_CAT_ID_START_ATOM ||
           cat == U_CAT_ID_START_VARIABLE || cat == U_CAT_DECIMAL ||
           cat == U_CAT_ID_CONTINUE_SOLO
end

# PORT: pl-read.c pl_cat_is_solo
"Is the category a solo character's (pl-read.c)?"
pl_cat_is_solo(cat::u_category)::Bool =
    cat == U_CAT_SOLO || cat == U_CAT_ID_CONTINUE_SOLO || cat == U_CAT_PATTERN_SYNTAX

# PORT: pl-read.c PlCatW
"The syntax category of code point `c` (pl-read.c)."
@inline PlCatW(c::Int)::u_category = U_CAT_OF(uflagsRaw(c))

# PORT: pl-read.c PlBlankW
"Is `c` layout (pl-read.c)?"
PlBlankW(c::Int)::Bool =
    (c % UInt32) < 0x80 ? CharTypeA(c) == SP : PlCatW(c) == U_CAT_LAYOUT
# PORT: pl-read.c PlUpperW
"Does `c` start a variable (pl-read.c)?"
PlUpperW(c::Int)::Bool =
    (c % UInt32) < 0x80 ? CharTypeA(c) == UC : PlCatW(c) == U_CAT_ID_START_VARIABLE
# PORT: pl-read.c PlIdStartW
"Does `c` start an identifier (pl-read.c)?"
PlIdStartW(c::Int)::Bool =
    if (c % UInt32) < 0x80
        (isLower(c) || isUpper(c) || c == Int('_'))
    else
        pl_cat_is_id_start(PlCatW(c))
    end
# PORT: pl-read.c PlIdContW
"Does `c` continue an identifier (pl-read.c)?"
PlIdContW(c::Int)::Bool =
    (c % UInt32) < 0x80 ? CharTypeA(c) >= UC : pl_cat_is_id_continue(PlCatW(c))
# PORT: pl-read.c PlSymbolW
"Is `c` a symbol character: ASCII only (pl-read.c)?"
PlSymbolW(c::Int)::Bool = (c % UInt32) < 0x80 ? CharTypeA(c) == SY : false
# PORT: pl-read.c PlDecimalW
"Is `c` a decimal digit, in any script (pl-read.c)?"
PlDecimalW(c::Int)::Bool =
    (c % UInt32) < 0x80 ? CharTypeA(c) == DI : PlCatW(c) == U_CAT_DECIMAL
# PORT: pl-read.c PlPunctW
"Is `c` ASCII punctuation (pl-read.c)?"
PlPunctW(c::Int)::Bool = (c % UInt32) < 0x80 ? CharTypeA(c) == PU : false
# PORT: pl-read.c PlSoloW
"Is `c` a solo character (pl-read.c)?"
PlSoloW(c::Int)::Bool = (c % UInt32) < 0x80 ? CharTypeA(c) == SO : pl_cat_is_solo(PlCatW(c))
# PORT: pl-read.c PlInvalidW
"Is `c` no Prolog character at all (pl-read.c)?"
PlInvalidW(c::Int)::Bool = PlCatW(c) == U_CAT_OTHER

# PORT: pl-read.c is_eol_char
"Is `c` one of the seven line terminators (pl-read.c)?"
function is_eol_char(c::Int)::Bool
    return c == Int('\n') || c == 0x0b || c == 0x0c || c == Int('\r') || c == 0x0085 ||
           c == 0x2028 || c == 0x2029
end

# PORT: pl-read.c static_assert as CTYPE_FLAGS_IN_SYNC
# DIVERGES: the check is a module-level `@assert` on the 13 pairs, executed when the module loads (upstream: the C11
# `static_assert` of pl-read.c:329-341, at compile time); the constants are `PL_CTYPE_*` (src/SWI-Prolog.jl) and `UC_*`
# (src/pl-umap.jl), both loaded before this file.
"`true` when the 13 `PL_CTYPE_*` class bits equal the `UC_*` bits of the Unicode map (the pairs `static_assert` compares)."
const CTYPE_FLAGS_IN_SYNC = (
    PL_CTYPE_ALNUM == UC_ALNUM && PL_CTYPE_ALPHA == UC_ALPHA &&
    PL_CTYPE_BLANK == UC_BLANK && PL_CTYPE_CNTRL == UC_CNTRL &&
    PL_CTYPE_DIGIT == UC_DIGIT && PL_CTYPE_EOL == UC_EOL &&
    PL_CTYPE_GRAPH == UC_GRAPH && PL_CTYPE_LOWER == UC_LOWER &&
    PL_CTYPE_PRINT == UC_PRINT && PL_CTYPE_PUNCT == UC_PUNCT &&
    PL_CTYPE_SPACE == UC_SPACE && PL_CTYPE_STERM == UC_STERM &&
    PL_CTYPE_UPPER == UC_UPPER
)
@assert CTYPE_FLAGS_IN_SYNC "PL_CTYPE_* out of sync with UC_* (pl-umap.jl)"

# PORT: pl-read.c PL_ctype_flags
"The POSIX class bits (`PL_CTYPE_*`) of `chr` (pl-read.c)."
PL_ctype_flags(chr::Int)::UInt16 = uctypeFlagsW(chr)

# PORT: pl-read.c PL_wcwidth
"The display width of `chr`: -1 not printable, 0 zero-width, 1 or 2 (pl-read.c)."
PL_wcwidth(chr::Int)::Int = Int((uflagsRaw(chr) >> 4) & 0x3) - 1

# The PL_is_* functions expose the Unicode classifier to foreign code, dispatching on the category of the
# map (pl-umap.jl); the answer is the full Unicode range and independent of the locale (pl-read.c).

# PORT: pl-read.c PL_is_id_start
"Can `chr` start an identifier: an atom or a variable (pl-read.c)?"
PL_is_id_start(chr::Int)::Bool = pl_cat_is_id_start(PlCatW(chr))

# PORT: pl-read.c PL_is_id_continue
"Can `chr` continue an identifier (pl-read.c)?"
PL_is_id_continue(chr::Int)::Bool = pl_cat_is_id_continue(PlCatW(chr))

# PORT: pl-read.c PL_is_uppercase
"Is `chr` a character that starts a variable (an uppercase letter, pl-read.c)?"
PL_is_uppercase(chr::Int)::Bool = PlCatW(chr) == U_CAT_ID_START_VARIABLE

# PORT: pl-read.c PL_is_decimal
"Is `chr` a decimal digit, in any script (pl-read.c)?"
PL_is_decimal(chr::Int)::Bool = PlCatW(chr) == U_CAT_DECIMAL

# PORT: pl-read.c PL_is_layout
"Is `chr` layout (pl-read.c)?"
PL_is_layout(chr::Int)::Bool = PlCatW(chr) == U_CAT_LAYOUT

# PORT: pl-read.c PL_toupper
"The upper-case code point of `chr`, locale-independent (pl-read.c)."
PL_toupper(chr::Int)::Int = pl_toupper(chr)

# PORT: pl-read.c PL_tolower
"The lower-case code point of `chr`, locale-independent (pl-read.c)."
PL_tolower(chr::Int)::Int = pl_tolower(chr)

# PORT: pl-read.c PL_totitle
"The title-case code point of `chr`, locale-independent (pl-read.c)."
PL_totitle(chr::Int)::Int = pl_totitle(chr)

# PORT: pl-read.c decimal_weight
"The value of the decimal digit `code`, in any script (pl-read.c)."
function decimal_weight(code::Int)::Int
    (code >= Int('0') && code <= Int('9')) && return code - Int('0')
    s = 1
    e = length(decimal_bases) + 1
    m = s + (e - s) ÷ 2
    while e > s
        if code < decimal_bases[m]
            e = (e == m ? e - 1 : m)
            m = s + (e - s) ÷ 2
        elseif code > decimal_bases[m] + 10
            s = (s == m ? s + 1 : m)
            m = s + (e - s) ÷ 2
        else
            return code - decimal_bases[m]
        end
    end
    @assert false "decimal_weight: $code is not a decimal digit"
    return -1
end

# PORT: pl-read.c f_is_prolog_var_start
"Can `c` start a variable (pl-read.c)?"
f_is_prolog_var_start(c::Int)::Bool = PlUpperW(c) || c == Int('_')

# PORT: pl-read.c f_is_prolog_atom_start
"Can `c` start an unquoted atom (pl-read.c)?"
f_is_prolog_atom_start(c::Int)::Bool = PlIdStartW(c) && !(PlUpperW(c) || c == Int('_'))

# PORT: pl-read.c f_is_prolog_identifier_continue
"Can `c` continue an identifier (pl-read.c)?"
f_is_prolog_identifier_continue(c::Int)::Bool = PlIdContW(c) || c == Int('_')

# PORT: pl-read.c f_is_prolog_symbol
"Is `c` a symbol character (pl-read.c)?"
f_is_prolog_symbol(c::Int)::Bool = PlSymbolW(c)

# PORT: pl-read.c f_is_prolog_solo
"Is `c` a solo character (pl-read.c)?"
f_is_prolog_solo(c::Int)::Bool = PlSoloW(c)

# PORT: pl-read.c f_is_pattern_syntax
"Is `c` in Unicode's Pattern_Syntax set (pl-read.c)?"
f_is_pattern_syntax(c::Int)::Bool = PlCatW(c) == U_CAT_PATTERN_SYNTAX

# PORT: pl-read.c f_paren_close
"The bracket that closes the opening bracket `chr`, else -1 (pl-read.c)."
function f_paren_close(chr::Int)::Int
    if PlCatW(chr) == U_CAT_BRACKET
        close, is_open = pl_pair_lookup(chr)
        close != 0 && is_open && return close
    end
    return -1
end

# PORT: pl-read.c f_paren_open
"The bracket that the closing bracket `chr` closes, else -1 (pl-read.c)."
function f_paren_open(chr::Int)::Int
    if PlCatW(chr) == U_CAT_BRACKET
        open, is_open = pl_pair_lookup(chr)
        open != 0 && !is_open && return open
    end
    return -1
end

# PORT: pl-read.c f_quote_close
"The quote that closes the opening quote `chr` (an ASCII quote closes itself), else -1 (pl-read.c)."
function f_quote_close(chr::Int)::Int
    (chr == Int('\'') || chr == Int('"') || chr == Int('`')) && return chr
    if PlCatW(chr) == U_CAT_QUOTE
        close, is_open = pl_pair_lookup(chr)
        close != 0 && is_open && return close
    end
    return -1
end

# PORT: pl-read.c f_quote_open
"The quote that the closing quote `chr` closes (an ASCII quote opens itself), else -1 (pl-read.c)."
function f_quote_open(chr::Int)::Int
    (chr == Int('\'') || chr == Int('"') || chr == Int('`')) && return chr
    if PlCatW(chr) == U_CAT_QUOTE
        open, is_open = pl_pair_lookup(chr)
        open != 0 && !is_open && return open
    end
    return -1
end

# PORT: pl-read.c f_is_decimal
"Is `c` a decimal digit, in any script (pl-read.c)?"
f_is_decimal(c::Int)::Bool = PlDecimalW(c)

# PORT: pl-read.c unicode_separator
"Is `c` layout (pl-read.c)?"
unicode_separator(c::Int)::Bool = PlBlankW(c)

# PORT: pl-read.c f_is_quote
"Is `c` one of the three ASCII quotes or a Unicode quotation mark (pl-read.c)?"
f_is_quote(c::Int)::Bool =
    c == Int('\'') || c == Int('"') || c == Int('`') || PlCatW(c) == U_CAT_QUOTE

# PORT: pl-read.c is_bidi_override
"Is `c` a bidi override or isolate, which the reader always refuses (pl-read.c)?"
is_bidi_override(c::Int)::Bool =
    (c >= 0x202A && c <= 0x202E) || (c >= 0x2066 && c <= 0x2069)

# ── the variable table (pl-read.c) ──────────────────────────────────────────────────────────────

# PORT: pl-read.c variable
# DIVERGES: the name is its own byte vector, where upstream points into `var_name_buffer`.
"A variable of the term being read (pl-read.c): its name, its term reference, how often it occurs."
mutable struct variable
    name::Vector{UInt8}             # Name of the variable
    namelen::Int                    # length of the name
    variable::term_t                # Term-reference to the variable
    times::Int                      # Number of occurences
    hash_next::Int                  # Offset for next with same hash
    signature::word                 # Pseudo atom (consVarInfo)
    labeled::Bool                   # Used in X{= : Value}
end

# PORT: pl-read.c var_table
# DIVERGES: the variables are a vector of records, where upstream keeps them, and their names,
# in two growing buffers.
"The variables of the term being read and their hash table (pl-read.c)."
mutable struct var_table
    var_buffer::Vector{variable}    # array of struct variables
    var_hash_size::Int              # #buckets
    var_buckets::Vector{Int}        # hash table
    # ORIGINAL: the records of the reads before, taken again (upstream's variables and names are bytes of two kept buffers)
    var_free::Vector{variable}
end
var_table() = var_table(variable[], 0, Int[], variable[])

# PORT: pl-read.c term_stack
"The terms the parser has read and not yet built into their parent (pl-read.c): term references."
mutable struct term_stack
    terms::Vector{term_t}           # Term handles
    allocated::Int                  # #valid terms allocated
    top::Int                        # #valid terms on the stack
end
term_stack() = term_stack(term_t[], 0, 0)

# PORT: pl-read.c op_entry
# DIVERGES: the operator's name and its block are two fields, where upstream overlays them (`op`,
# a union `isterm` selects); the block is a term reference (0: none) as upstream's; copied (`copy_op_entry`) where upstream
# copies the struct; `token_start` is an index into the read buffer. The term position (`tpos`)
# since LB1, as upstream: a term reference, 0 when positions are not asked for.
"An operator the parser met: its name or block, kind, type and priorities (pl-read.c)."
mutable struct op_entry{T}
    atom::Union{Nothing, T}         # op.atom: Normal operator
    block::term_t                   # op.block: [...] or {...} operator (0: none)
    isblock::Bool                   # [...] or {...} operator
    isterm::Bool                    # Union is a term
    kind::Int                       # kind (OP_PREFIX, ...)
    type::UInt8                     # OP_FX, ...
    left_pri::Int                   # priority at left-hand
    right_pri::Int                  # priority at right hand
    op_pri::Int                     # priority of operator
    tpos::term_t                    # term-position
    token_start::Int                # start of the token for message
end
op_entry{T}() where {T} =
    op_entry{T}(nothing, 0, false, false, 0, 0x00, 0, 0, 0, 0, 0)

# `*d = *e`: upstream copies the struct by value (`queue_side_op`, a frame's `in_op`).
function copy_op_entry!(d::op_entry{T}, e::op_entry{T})::op_entry{T} where {T}
    d.atom = e.atom
    d.block = e.block
    d.isblock = e.isblock
    d.isterm = e.isterm
    d.kind = e.kind
    d.type = e.type
    d.left_pri = e.left_pri
    d.right_pri = e.right_pri
    d.op_pri = e.op_pri
    d.tpos = e.tpos
    d.token_start = e.token_start
    return d
end

# ORIGINAL: `memset(&e, 0, sizeof(e))` for a kept op_entry: the values `op_entry{T}()` gives.
function reset_op_entry!(e::op_entry{T})::op_entry{T} where {T}
    e.atom = nothing
    e.block = 0
    e.isblock = e.isterm = false
    e.kind = 0
    e.type = 0x00
    e.left_pri = e.right_pri = e.op_pri = 0
    e.tpos = 0
    e.token_start = 0
    return e
end

# PORT: pl-read.c out_entry
"An operand on the out queue (pl-read.c): its position and priority; the term is on the term stack."
struct out_entry
    tpos::term_t                    # its term-position (0: none, since LB1)
    pri::Int                        # priority of the term
end

# PORT: pl-read.c op_queues
"The parser's two queues, shared by every level of the term being read (pl-read.c)."
struct op_queues{T}
    out_queue::Vector{out_entry}    # Queued `out' terms
    side_queue::Vector{op_entry{T}} # Operators pushed `aside'
    # ORIGINAL: the records popped off `side_queue`, taken again by the next push (upstream's entries are structs in the buffer)
    side_free::Vector{op_entry{T}}
end
op_queues{T}() where {T} = op_queues{T}(out_entry[], op_entry{T}[], op_entry{T}[])

# PORT: pl-read.c cterm_state
# DIVERGES: a mutable record, copied in place (`copy_cterm_state!`) where upstream copies the struct; upstream's `rd` is an
# argument of the functions that take the state (the record comes before `read_data`, which keeps one).
"The state of one level of `complex_term` (pl-read.c): its entries on the two queues."
mutable struct cterm_state
    out_n::Int                      # entries in out queue
    side_n::Int                     # entries in side queue
    side_p::Int                     # top (index) of side queue
    rmo::Int                        # Operands more than operators
end
cterm_state() = cterm_state(0, 0, 0, 0)

# `*d = *c`: upstream copies the struct by value (a frame's `cstate`).
function copy_cterm_state!(d::cterm_state, c::cterm_state)::cterm_state
    d.out_n = c.out_n
    d.side_n = c.side_n
    d.side_p = c.side_p
    d.rmo = c.rmo
    return d
end

# PORT: pl-read.c pf_kind
"A compound construct `complex_term` reads in a frame of its own (pl-read.c)."
@enum pf_kind::UInt8 begin
    PF_NONE = 0                     # not a compound construct
    PF_COMPOUND                     # f(a1, ...)
    PF_BLOB                         # <type>(...)
    PF_LIST_ELEM                    # [a1, ... : element
    PF_LIST_TAIL                    # [a1|Tail] : after the `|'
    PF_DICT                         # Tag{k:v, ...}
    PF_BRACKET                      # {...}, (...) and e.g. «...»
    PF_QQ                           # {|Type||...|} : the type
end

# PORT: pl-read.c pf_after
"What to do with the term a completed construct produced (pl-read.c)."
@enum pf_after::UInt8 begin
    AF_OPERAND = 0                  # operand of the suspended level
    AF_PREFIX_OP                    # [..]/{..} as prefix operator
    AF_INFIX_OP                     # ... as infix operator
    AF_POSTFIX_OP                   # ... as postfix operator
end

# PORT: pl-read.c reduce_side
"Which side of an operator a reduction is for (pl-read.c)."
@enum reduce_side::UInt8 begin
    REDUCE_LEFT
    REDUCE_RIGHT
end

# PORT: pl-read.c ct_request
# DIVERGES: `stop` is the String of stop characters, `nothing` for the full stop.
"A request from a construct's `_start`/`_resume` function to read a subterm (pl-read.c)."
mutable struct ct_request
    stop::Union{Nothing, String}    # stop at one of these characters
    maxpri::Int                     # max priority of the subterm
    positions::term_t               # subterm_positions of the subterm
end

# PORT: pl-read.c pframe
# DIVERGES: the union's members are fields (since LB1 the positions' too: `compound_pv`,
# `list_pv`). A blob's
# members are `blob_*` (no `unlock`: no reference is taken). A quasi-quotation's members are `qq_result`
# `qq_av` and `qq_pv`.
"A suspended level of `complex_term` (pl-read.c): its arguments, queue state and construct."
mutable struct pframe{T}
    stop::Union{Nothing, String}    # complex_term() arguments
    positions::term_t
    pin::term_t
    cstate::cterm_state             # out/side queue state
    in_op::op_entry{T}              # if after != AF_OPERAND
    maxpri::Int
    red_op::Int                     # AF_POSTFIX_OP: side queue index
    kind::pf_kind                   # pf_kind
    after::pf_after                 # pf_after
    red_side::reduce_side           # AF_POSTFIX_OP: reduce_side
    compound_pv::term_t                     # u.compound.pv: positions: P_HEAD and P_ARG
    compound_functor::Union{Nothing, T}     # u.compound.functor
    compound_arity::Int                     # u.compound.arity
    blob_start::Int                         # u.blob.start: start of the blob text (buffer index)
    blob_argv0::Int                         # u.blob.argv0: term stack index of the args
    blob_name::Union{Nothing, T}            # u.blob.name: the type name
    blob_pos_start::Int                     # u.blob.pos_start
    list_pv::term_t                         # u.list.pv: P_ELEM, P_LIST and P_TAIL
    list_tail::term_t                       # u.list.tail: ref to where the tail goes
    bracket_functor::Union{Nothing, T}      # u.bracket.functor: ATOM_curl or 0
    bracket_open::Int                       # paired: open and close
    bracket_close::Int
    bracket_stop::String                    # UTF-8 of close; see ct_request
    dict_pv::term_t                         # u.dict.pv: positions: P_HEAD, P_ARG and P_VALUE
    dict_pairs::Int                         # u.dict.pairs: the key-value pairs read
    qq_result::term_t                       # u.qq.result: the variable the quotation's result unifies with
    qq_av::term_t                           # u.qq.av: 4 args for quasi_quotation/4
    qq_pv::term_t                           # u.qq.pv: positions: syntax term, its position and the content's
end

# ORIGINAL: a frame for `read_data`'s kept frame stack, filled in place (`push_pframe!`).
pframe{T}() where {T} = pframe{T}(
    nothing, 0, 0, cterm_state(), op_entry{T}(), 0, 0, PF_NONE, AF_OPERAND, REDUCE_LEFT,
    0, nothing, 0, 0, 0, nothing, 0, 0, 0, nothing, 0, 0, "", 0, 0, 0, 0, 0
)

# ── the read data (pl-read.c) ───────────────────────────────────────────────────────────────────

# PORT: pl-read.c token_type
"A token's type (pl-read.c)."
@enum token_type::UInt8 begin
    TK_FUNCTOR = 0          # name of a functor (atom, followed by '(')
    TK_DICT                 # name of a dict class (atom, followed by '{')
    TK_QNAME                # quoted name
    TK_NAME                 # ordinary name
    TK_VCLASS_DICT          # variable name followed by '{'
    TK_VARIABLE             # variable name
    TK_VOID_DICT            # void variable followed by '{'
    TK_VOID                 # void variable
    TK_NUMBER               # integer or float
    TK_STRING               # "string"
    TK_PUNCTUATION          # punctuation character
    TK_FULLSTOP             # Prolog end of clause
    TK_QQ_OPEN              # "{|" of {|Syntax||Quotation|} stuff
    TK_QQ_BAR               # "||" of {|Syntax||Quotation|} stuff
    TK_BLOB                 # <type>( of a blob, see blob/2
end

# PORT: pl-read.c token
# DIVERGES: the value's alternatives are fields, where upstream holds a union; a string's value is
# the term (`term_value`), where upstream holds a term reference; `variable` is the variable's
# index in the variable table.
"The current token (pl-read.c): its type, its character positions and its value."
mutable struct token{T}
    type::token_type                # type of token
    start::Int64                    # start-position
    end_::Int64                     # end-position
    number::number                  # int or float
    atom::Union{Nothing, T}         # atom value
    term_value::Union{Nothing, T}   # term (list or string)
    character::Int                  # a punctuation character (TK_PUNCTUATION)
    variable::Union{Nothing, variable}  # a variable record (TK_VARIABLE)
end
token{T}() where {T} = token{T}(TK_NAME, 0, 0, number(), nothing, nothing, 0, nothing)

# PORT: pl-read.c FASTBUFFERSIZE
"The read buffer's first size (pl-read.c)."
const FASTBUFFERSIZE = 256

# PORT: pl-read.c read_buffer
# DIVERGES: one byte vector `base` with indices, where upstream starts in a 256-byte `fast` array
# and moves to malloc()ed memory (`growToBuffer`).
"The text of the term being read, as read (pl-read.c)."
mutable struct read_buffer
    size::Int                       # current size of read buffer
    base::Vector{UInt8}             # base of read buffer
    here::Int                       # current position in read buffer
    end_::Int                       # end of the valid buffer
    stream::IOSTREAM                # stream we are reading from
end

# PORT: pl-read.c RD_MAGIC
"The read data's magic number (pl-read.c)."
const RD_MAGIC = 0xefebe128

# PORT: pl-read.c read_data
# DIVERGES: positions in the buffer are indices into `_rb.base`; `module_` is the module's index;
# `gd` and `ld` are the database and the engine's local data, which upstream reaches through `GD`
# and `LD`. `qq_id` is the handle Prolog sees of the read data in `'\$quasi_quotation'/3` (upstream: the
# `ReadData` pointer, `PL_POINTER`), 0 until a quasi-quotation is read: see `_qq_register!`. The character conversion
# table is the database's vector, character `c` in slot `c + 2` (`initCharConversion`). `locked` is the atom `need_unlock` records (no code sets it to an atom yet: the
# scanner takes no reference for the caller, so there is none to give back).
"Everything a read of one term needs (pl-read.c `read_data`)."
mutable struct read_data{T} <: AbstractReadData{T}
    here::Int                       # current character
    base::Int                       # base of clause
    end_::Int                       # end of the clause
    token_start::Int                # start of most recent read token
    token::token{T}                 # current token
    _unget::Bool                    # unget_token()
    magic::UInt32                   # RD_MAGIC
    start_of_term::source_location{T}   # Position of start of term
    posp::Int                       # position pointer
    posi::Int                       # position number
    module_::Int                    # Current source module
    flags::UInt32                   # Module syntax flags (M_*)
    var_prefix::Int                 # Variable prefix char (0: none)
    styleCheck::Int                 # style-checking mask
    char_conversion_table::Union{Nothing, Vector{Int}}  # active conversion table (`nothing`: NULL)
    on_error::Symbol                # Handling of syntax errors
    has_exception::Bool             # exception is raised
    exception::term_t               # raised exception
    variables::term_t               # report variables
    varnames::term_t                # Report variables+names
    singles::term_t                 # Report singleton variables
    subtpos::term_t                 # Report Subterm positions
    comments::term_t                # Report comments
    quasi_quotations::term_t        # User option quasi_quotations(QQ)
    qq::term_t                      # Quasi quoted list
    qq_tail::term_t                 # Tail of the quoted stuff
    cycles::Bool                    # Re-establish cycles
    dotlists::Bool                  # read .(a,b) as a list
    unicode_atoms::Sunicode_atoms_t # per-stream/per-call atom-content policy
    strictness::Int                 # Strictness level
    locked::Union{Nothing, T}       # atom locked by the scanner (`nothing`: none; NeedUnlock/Unlock)
    blobs::Symbol                   # How to read <type>(...): :error, :dead or :resolve (blob_mode)
    blob_start::Int                 # Start of the <type>( of a blob (index into the buffer)
    _rb::read_buffer                # keep read characters here
    vt::var_table                   # Data about variables
    term_stack::term_stack          # Stack for creating output term
    op::op_queues{T}                # Operator handling
    # ORIGINAL: the locals of `complex_term` (upstream's are on the C stack and its segmented stack), kept with the read data
    frames::Vector{pframe{T}}       # frame stack
    nframes::Int                    # its depth
    req::ct_request                 # request of the construct being read
    cstate::cterm_state             # queue state of the level
    in_op::op_entry{T}              # operator being read
    end_op::op_entry{T}             # the level's end
    gd::PL_global_data{T}
    ld::PL_local_data{T}
    qq_id::Int                      # the handle of this read data in '\$quasi_quotation'/3 (0: none)
    fast::Vector{UInt8}             # the read buffer of a kept read data (pl-read.c `rb.fast`: a buffer that is not freed)
    nobase::Vector{UInt8}           # ORIGINAL: `rb.base` of a freed read data (empty)
    text::Vector{UInt8}             # ORIGINAL: the text of the quoted item being read (upstream's `tmp_buffer`)
end


# ── the read buffer (pl-read.c) ─────────────────────────────────────────────────────────────────

# PORT: pl-read.c clearBuffer
# DIVERGES: the first buffer is zeroed, where upstream's is an uninitialised array on the C stack.
# Nothing reads it before it is written (since 5f50eb2, the fix of an upstream defect: a syntax
# error raised before anything was read took its text from that array).
"Empty the read buffer (pl-read.c)."
function clearBuffer(rd::read_data)::Nothing
    rb = rd._rb
    if rb.size == 0
        rb.base = zeros(UInt8, FASTBUFFERSIZE)
        rb.size = FASTBUFFERSIZE
    end
    rb.end_ = 1 + rb.size
    rd.base = rb.here = 1
    rd.posp = rd.base
    rd.posi = 0
    return nothing
end

# PORT: pl-read.c growToBuffer
"Double the read buffer and add byte `c` (pl-read.c)."
function growToBuffer(c::Int, rd::read_data)::Nothing
    rb = rd._rb
    resize!(rb.base, rb.size * 2)
    rd.posp = rd.base = 1
    rb.here = 1 + rb.size
    rb.size *= 2
    rb.end_ = 1 + rb.size
    rd.posi = 0
    rb.base[rb.here] = c % UInt8
    rb.here += 1
    return nothing
end

# PORT: pl-read.c addByteToBuffer
"Add byte `c` to the read buffer (pl-read.c)."
@inline function addByteToBuffer(c::Int, rd::read_data)::Nothing
    c &= 0xff
    rb = rd._rb
    if rb.here >= rb.end_
        growToBuffer(c, rd)
    else
        rb.base[rb.here] = c % UInt8
        rb.here += 1
    end
    return nothing
end

# PORT: pl-read.c addToBuffer
"Add character `c` to the read buffer, UTF-8 encoded (pl-read.c)."
function addToBuffer(c::Int, rd::read_data)::Nothing
    if c <= 0x7f
        addByteToBuffer(c, rd)
    else
        buf = UInt8[]
        utf8_put_char(buf, c)
        for b in buf
            addByteToBuffer(Int(b), rd)
        end
    end
    return nothing
end

# PORT: pl-read.c setCurrentSourceLocation
"Record where the term starts: the stream's position less the character just read (pl-read.c)."
function setCurrentSourceLocation(rd::read_data{T})::Nothing where {T}
    s = rd._rb.stream
    rd.start_of_term.file = fileNameStreamLocked(rd.gd, s)   # we hold the stream lock; NULL_ATOM: nothing
    p = s.position
    sp = rd.start_of_term.position
    if p !== nothing
        sp.lineno = p.lineno
        sp.linepos = p.linepos - 1
        sp.charno = p.charno - 1
        # byteno maintained get getchr__()
    else
        sp.lineno = -1
        sp.linepos = -1
        sp.charno = 0
        sp.byteno = 0
    end
    ld = rd.ld                                      # LD->read_source = _PL_rd->start_of_term
    rs = ld.read_source
    rs.file = rd.start_of_term.file
    q = rs.position
    q.byteno = sp.byteno
    q.charno = sp.charno
    q.lineno = sp.lineno
    q.linepos = sp.linepos
    q.esc_state = 0
    return nothing
end

# PORT: pl-read.c getchr__
"The next character of the stream, converted by the active conversion table, its byte position recorded (pl-read.c `getchr`)."
function getchr__(rd::read_data)::Int
    s = rd._rb.stream
    p = s.position
    p !== nothing && (rd.start_of_term.position.byteno = p.byteno)
    c = Sgetcode(s)
    table = rd.char_conversion_table
    if table === nothing || c < 0 || c >= 256
        return c
    end

    return table[c + 2]                             # _PL_rd->char_conversion_table[c]
end

# PORT: pl-read.c getchrq
"The next character of the stream, as is (pl-read.c)."
getchrq(rd::read_data)::Int = Sgetcode(rd._rb.stream)

# `*d = *s` for a stream position: upstream assigns the struct.
function _copy_iopos!(d::IOPOS, s::IOPOS)::Nothing
    d.byteno = s.byteno
    d.charno = s.charno
    d.lineno = s.lineno
    d.linepos = s.linepos
    d.esc_state = s.esc_state
    return nothing
end

# PORT: pl-read.c setErrorLocation
# The pin cbf4e189 plus upstream fix 7f8024cc7 (BP2, a named backport).
# DIVERGES: the offsets are counts of bytes from the buffer's base (upstream: `size_t`), the buffer's
# index `rb.base` being 1.
"""
Prepare for an error on material that started at `pos` in the stream and at offset `start` in the read
buffer, i.e., an unterminated quoted item or block comment: the offset to pass to `rawSyntaxErrorAt`.
For string input the context is the text read with the offset of the item; as blank space is collapsed in
the buffer, for other streams the stream position is used (pl-read.c).
"""
function setErrorLocation(
    pos::Union{Nothing, IOPOS}, start::Int, rd::read_data{T}
)::Int where {T}
    if pos !== nothing
        _copy_iopos!(rd.ld.read_source.position, pos)      # LD->read_source.position = *pos
    end
    isStringStream(rd._rb.stream) && return start + 1   # ptr_to_location() counts chars that end before the error pointer
    if pos !== nothing
        _copy_iopos!(rd.start_of_term.position, pos)       # _PL_rd->start_of_term.position = *pos
    end
    rd._rb.here = 1                                 # rb.here = rb.base
    return 0
end

# PORT: pl-read.c rawSyntaxError1
"A syntax error while reading the raw text: the buffer closed, the error at its end (pl-read.c)."
function rawSyntaxError1(what::String, arg::Union{Nothing, String}, rd::read_data)::Bool
    addToBuffer(0, rd)                              # EOS
    rd.base = 1
    rd.token_start = rd._rb.here - 1
    return errorWarningA1(what, arg, nothing, rd)
end

# PORT: pl-read.c rawSyntaxError
"A syntax error while reading the raw text (pl-read.c)."
rawSyntaxError(what::String, rd::read_data)::Bool = rawSyntaxError1(what, nothing, rd)

# ORIGINAL (BP2): pl-read.c `rawSyntaxErrorAt`, a macro upstream fix 7f8024cc7 added to the pin cbf4e189 (a named
# backport): `rawSyntaxError1` with the error pointer `offset` bytes from the buffer's base.
"A syntax error while reading the raw text: the buffer closed, the error `offset` bytes from its start (pl-read.c)."
function rawSyntaxErrorAt(
    what::String, arg::Union{Nothing, String}, offset::Int, rd::read_data
)::Bool
    addToBuffer(0, rd)                              # EOS
    rd.base = 1
    rd.token_start = 1 + offset                     # last_token_start = rb.base+(offset)
    return errorWarningA1(what, arg, nothing, rd)
end

# PORT: pl-read.c raw_read_quoted
"""
Read quoted text that opens with `open` (already read) up to `close`, into the buffer as written:
the quotes, and escapes passed through for `get_token` (pl-read.c). False on an error.
"""
function raw_read_quoted(open::Int, close::Int, rd::read_data)::Bool
    s = rd._rb.stream
    p = s.position
    pos = if p !== nothing
        IOPOS(p.byteno, p.charno - 1, p.lineno, p.linepos - 1, p.esc_state)
    else
        nothing
    end
    start = rd._rb.here - 1                         # size_t start = rb.here - rb.base
    addToBuffer(open, rd)
    c = getchrq(rd)
    eofinstr = false
    while c != EOF && c != close
        if c == Int('\\') && (rd.flags & M_CHARESCAPE) != 0
            addToBuffer(c, rd)
            c = getchrq(rd)
            if c == EOF
                eofinstr = true
                break
            elseif c == Int('u') || c == Int('U')   # \uXXXX, \UXXXXXXXX
                addToBuffer(c, rd)
                c = getchrq(rd)
                continue
            elseif c == Int('x')                    # \xNN\
                addToBuffer(c, rd)
                c = getchrq(rd)
                if c == EOF
                    eofinstr = true
                    break
                end
                if digitValue(16, c) >= 0
                    addToBuffer(c, rd)
                    c = getchrq(rd)
                    while digitValue(16, c) >= 0
                        addToBuffer(c, rd)
                        c = getchrq(rd)
                    end
                end
                if c == EOF
                    eofinstr = true
                    break
                end
                addToBuffer(c, rd)
                c == close && return true
                c = getchrq(rd)
                continue
            elseif c == Int('c')                    # \c<whitespace>*
                addToBuffer(c, rd)
                c = getchrq(rd)
                while PlBlankW(c)
                    addToBuffer(c, rd)
                    c = getchrq(rd)
                end
                (c == EOF || c == close) && break
                continue                            # goto next
            else
                addToBuffer(c, rd)
                if digitValue(8, c) >= 0            # \NNN\
                    c = getchrq(rd)
                    while digitValue(8, c) >= 0
                        addToBuffer(c, rd)
                        c = getchrq(rd)
                    end
                    if c == EOF
                        eofinstr = true
                        break
                    end
                    addToBuffer(c, rd)
                    c == close && return true
                    c = getchrq(rd)
                    continue
                elseif is_eol_char(c)               # \<newline>
                    c = getchrq(rd)
                    if c == EOF
                        eofinstr = true
                        break
                    end
                    addToBuffer(c, rd)
                    c == close && return true
                end
                c = getchrq(rd)
                continue                            # \symbolic-control-char
            end
        end
        addToBuffer(c, rd)
        c = getchrq(rd)
    end
    if c == EOF || eofinstr
        Sferror(s) != 0 && return false
        start = setErrorLocation(pos, start, rd)
        what = UInt8[]
        utf8_put_char(what, open)
        return rawSyntaxErrorAt("end_of_file_in_quoted", String(what), start, rd)
    end
    addToBuffer(c, rd)
    return true
end

# PORT: pl-read.c raw_read_quasi_quotation
"""
Read the raw text of a quasi-quotation's body (pl-read.c), from the second `|` of its `||` to the
`|}` that ends it, as written; false, with `end_of_file_in_quasi_quotation`, at the end of the text.
"""
function raw_read_quasi_quotation(c::Int, rd::read_data)::Bool
    addToBuffer(c, rd)
    while (c = getchrq(rd)) != EOF
        addToBuffer(c, rd)
        if c == Int('}') && rd._rb.base[rd._rb.here - 2] == UInt8('|')
            return true
        end
    end
    return rawSyntaxError("end_of_file_in_quasi_quotation", rd)
end

# PORT: pl-read.c raw_read_identifier
"Add the identifier starting with `c` to the buffer: the character after it (pl-read.c)."
function raw_read_identifier(c::Int, rd::read_data)::Int
    while true
        addToBuffer(c, rd)
        c = getchr__(rd)
        (c != EOF && PlIdContW(c)) || break
    end
    return c
end

# PORT: pl-read.c isStringStream
"Is `s` a string stream (pl-read.c)?"
isStringStream(s::IOSTREAM)::Bool = s.functions == Sstringfunctions

# PORT: pl-read.c backSkipUTF8
# DIVERGES: returns `(index, chr)`, where upstream writes `*chr`.
"The character ending just before index `e` of `b`, not before `start`: its index and code (pl-read.c)."
function backSkipUTF8(b::AbstractVector{UInt8}, start::Int, e::Int)::Tuple{Int, Int}
    s = e - 1
    while s > start && ISUTF8_CB(_byte(b, s))
        s -= 1
    end
    _, chr = utf8_get_char(b, s)
    return (s, chr)
end

# PORT: pl-read.c prev_code
"The code point that ends just before index `s` of the buffer, not before `start` (pl-read.c)."
prev_code(b::AbstractVector{UInt8}, start::Int, s::Int)::Int = backSkipUTF8(b, start, s)[2]

# PORT: pl-read.c backSkipBlanks
"The index after the last non-layout character before index `e`, not before `start` (pl-read.c)."
function backSkipBlanks(b::AbstractVector{UInt8}, start::Int, e::Int)::Int
    while e > start
        s = e - 1
        while s > start && ISUTF8_CB(_byte(b, s))
            s -= 1
        end
        e2, chr = utf8_get_char(b, s)
        @assert e2 == e
        PlBlankW(chr) || return e
        e = s
    end
    return start
end

# The C library's atoi on the digits at `i` of `b` (pl-read.c reads a radix this way).
function _atoi(b::AbstractVector{UInt8}, i::Int)::Int
    v = 0
    while isDigit(_byte(b, i))
        v = v * 10 + (_byte(b, i) - Int('0'))
        i += 1
    end
    return v
end

# PORT: pl-read.c set_start_line
# DIVERGES: a function of the flag it reads and returns, where upstream's macro assigns the local.
"At the term's first character, record where it starts (pl-read.c): the new `something_read`."
@inline function set_start_line(rd::read_data, something_read::Bool)::Bool
    something_read || setCurrentSourceLocation(rd)
    return true
end

# PORT: pl-read.c ensure_space
"Inside a term, add layout `c` unless the text already ends in a blank (pl-read.c)."
@inline function ensure_space(c::Int, rd::read_data, something_read::Bool)::Nothing
    if something_read && (is_eol_char(c) || !isBlank(Int(rd._rb.base[rd._rb.here - 1])))
        addToBuffer(c, rd)
    end
    return nothing
end

# PORT: pl-read.c add_comment
# (18168e62 src/pl-read.c:1626-1661)
# DIVERGES: the text is a byte vector (UTF-8), made a string term as `PL_unify_chars(PL_STRING|REP_UTF8)`
# does; the comment's position and the `-` head are laid out by `_unify_position!`, `PL_unify_term` typed for the reader's positions.
"Append the comment `b` (UTF-8 text) that began at `pos` (`nothing`: unknown) as `Pos-String` to the list `rd.comments` (pl-read.c)."
function add_comment(
    b::Vector{UInt8}, pos::Union{Nothing, IOPOS}, rd::read_data{T}
)::Bool where {T}
    ld = rd.ld
    head = PL_new_term_ref(ld)
    str = PL_new_term_ref(ld)
    (head == 0 || str == 0) && return false
    PL_unify_atomic(ld, str, mk_gnd(T, String(copy(b)))) || return false

    @assert rd.comments != 0
    PL_unify_list(ld, rd.comments, head, rd.comments) || return false
    if pos !== nothing
        sp = PL_new_term_ref(ld)
        _unify_position!(                           # PL_FUNCTOR, FUNCTOR_dstream_position4,
            ld, sp, Symbol("\$stream_position"),    #   PL_INT64 charno, PL_INT lineno, PL_INT linepos, PL_INT 0
            (Int64(pos.charno), Int64(pos.lineno), Int64(pos.linepos), Int64(0)), ()
        ) || return false
        _unify_position!(ld, head, :-, (), (sp, str)) || return false   # PL_FUNCTOR, FUNCTOR_minus2, …, PL_TERM, str
    else
        m = PL_new_term_ref(ld)
        PL_put_atom(ld, m, mk_sym(T, :-))           # PL_ATOM, ATOM_minus
        _unify_position!(ld, head, :-, (), (m, str)) || return false
    end

    PL_reset_term_refs(ld, head)
    return true
end

# PORT: pl-read.c raw_read2
# (18168e62 src/pl-read.c:1664; EOF 1679-1708, `/*` 1709-1805, `%` 1806-1864)
# DIVERGES: the comments of a `comments(C)` read are collected in a byte vector, where upstream
# uses a `tmp_buffer` and `addUTF8Buffer`; the discards of it are the garbage collector's. The
# `quasi_quotations` flag is ON (SWI-7's default, as swipl 10.1.16's), so `||` reads a
# quasi-quotation's raw text, which the parser reads as a quasi-quotation (`read_qq_start`).
"""
Read the text of one term from the stream into the buffer (pl-read.c): layout and comments
dropped (inside the term replaced by blanks, so positions stay right), quoted items kept as written,
up to the full stop. At end of file before a term the text is `end_of_file. `. False on an error.
"""
function raw_read2(rd::read_data{T})::Bool where {T}
    something_read = false
    clearBuffer(rd)                                 # clear input buffer
    rd.strictness = truePrologFlag(rd.ld, PLFLAG_ISO) ? 1 : 0   # _PL_rd->strictness = truePrologFlag(PLFLAG_ISO)
    rd.ld.read_source.position.lineno = -1          # source_line_no = -1
    s = rd._rb.stream
    c = getchr__(rd)
    while true
        # handle_c:
        if c == EOF
            Sferror(s) != 0 && return false
            if Sfpasteof(s) != 0
                ld = rd.ld
                ld.exception_processing = true      # LD->exception.processing = true
                stream = PL_new_term_ref(ld)
                PL_unify_stream_or_alias(ld, stream, s)
                PL_error(
                    ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :input),
                    mk_sym(T, :past_end_of_stream), stream
                )
                return false
            end
            if something_read
                if isStringStream(s)
                    ensure_space(Int(' '), rd, something_read)
                    addToBuffer(Int('.'), rd)
                    ensure_space(Int(' '), rd, something_read)
                    addToBuffer(0, rd)
                    return true
                end
                return rawSyntaxError("end_of_file", rd)
            elseif (rd.flags & M_RDSTRING_TERM) != 0
                return rawSyntaxError("end_of_string", rd)
            else
                something_read = set_start_line(rd, something_read)
                rb = rd._rb
                txt = codeunits("end_of_file. ")
                @assert rb.size >= length(txt) + 1      # clearBuffer: FASTBUFFERSIZE at least
                copyto!(rb.base, 1, txt, 1, length(txt))
                rb.here = 1 + 14
                rb.base[14] = 0x00                  # strcpy's terminator
                return true
            end
        elseif c == Int('/')
            p = s.position
            pos = if p !== nothing
                IOPOS(p.byteno, p.charno - 1, p.lineno, p.linepos - 1, p.esc_state)
            else
                nothing
            end
            c = getchr__(rd)
            if c == Int('*')
                start = rd._rb.here - 1             # size_t start = rb.here - rb.base
                cbuf = UInt8[]                      # the comment's text (UTF-8), if comments are asked for
                collecting = rd.comments != 0          # cbuf != NULL
                if collecting
                    utf8_put_char(cbuf, Int('/'))
                    utf8_put_char(cbuf, Int('*'))
                end
                last = getchr__(rd)
                if last == EOF
                    start = setErrorLocation(pos, start, rd)
                    Sferror(s) != 0 && return false
                    return rawSyntaxErrorAt(
                        "end_of_file_in_block_comment", nothing, start, rd
                    )
                end
                collecting && utf8_put_char(cbuf, last)
                if something_read
                    addToBuffer(Int(' '), rd)       # positions
                    addToBuffer(Int(' '), rd)
                    addToBuffer(is_eol_char(last) ? last : Int(' '), rd)
                end
                level = 1
                while true
                    c = getchr__(rd)
                    collecting && c != EOF && utf8_put_char(cbuf, c)   # (EOF: the buffer is discarded)
                    is_bidi_override(c) && return bidi_override_error(c, rd)
                    if c == EOF
                        start = setErrorLocation(pos, start, rd)
                        Sferror(s) != 0 && return false
                        return rawSyntaxErrorAt(
                            "end_of_file_in_block_comment", nothing, start, rd
                        )
                    elseif c == Int('*')
                        last == Int('/') && (level += 1)
                    elseif c == Int('/')
                        if last == Int('*')
                            level -= 1
                            if level == 0 || rd.strictness != 0
                                collecting && (add_comment(cbuf, pos, rd) || return false)
                                break
                            end
                        end
                    end
                    something_read && addToBuffer(is_eol_char(c) ? c : Int(' '), rd)
                    last = c
                end
                c = Int(' ')
                continue                            # goto handle_c
            else
                something_read = set_start_line(rd, something_read)
                addToBuffer(Int('/'), rd)
                if isSymbolW(c)
                    while c != EOF && isSymbolW(c) &&
                          !(c == Int('`') && (rd.flags & BQ_MASK) != 0)
                        addToBuffer(c, rd)
                        c = getchr__(rd)
                    end
                end
                continue                            # goto handle_c
            end
        elseif c == Int('%')
            something_read && addToBuffer(Int(' '), rd)
            if rd.comments != 0
                p = s.position
                pos = if p !== nothing
                    IOPOS(p.byteno, p.charno - 1, p.lineno, p.linepos - 1, p.esc_state)
                else
                    nothing
                end
                cbuf = UInt8[]
                utf8_put_char(cbuf, Int('%'))
                while true
                    c = getchr__(rd)
                    while c != EOF && !is_eol_char(c)
                        is_bidi_override(c) && return bidi_override_error(c, rd)
                        utf8_put_char(cbuf, c)
                        something_read && addToBuffer(Int(' '), rd)     # record positions
                        c = getchr__(rd)
                    end
                    if is_eol_char(c)
                        c2 = Speekcode(s)
                        if c2 == Int('%')           # a run of %-lines is one comment
                            if something_read
                                addToBuffer(c, rd)
                                addToBuffer(Int(' '), rd)
                            end
                            utf8_put_char(cbuf, c)
                            c = Sgetcode(s)
                            @assert c == c2
                            utf8_put_char(cbuf, c)
                            continue
                        end
                    end
                    break
                end
                add_comment(cbuf, pos, rd) || return false
            else
                c = getchr__(rd)
                while c != EOF && !is_eol_char(c)
                    is_bidi_override(c) && return bidi_override_error(c, rd)
                    something_read && addToBuffer(Int(' '), rd)     # record positions
                    c = getchr__(rd)
                end
            end
            continue                                # goto handle_c: is the newline
        elseif c == Int('\'')
            rb = rd._rb
            sqatom = true
            if rb.here > 1 && isDigit(Int(rb.base[rb.here - 1]))
                bs = rb.here - 1
                bs > 1 && isDigit(Int(rb.base[bs - 1])) && (bs -= 1)
                if bs == 1 || !PlIdContW(prev_code(rb.base, 1, bs))
                    addToBuffer(0, rd)              # temp add trailing 0.
                    rb.here -= 1
                    base = _atoi(rb.base, bs)
                    if base <= 36
                        if base == 0                # 0'<c>
                            addToBuffer(c, rd)
                            c = getchr__(rd)
                            c == EOF && return rawSyntaxError("end_of_file", rd)
                            addToBuffer(c, rd)
                            if c == Int('\\')       # 0'\<c>
                                c = getchr__(rd)
                                c != EOF && addToBuffer(c, rd)
                            elseif c == Int('\'')   # 0''
                                c = getchr__(rd)
                                if c != EOF
                                    if c == Int('\'')
                                        addToBuffer(c, rd)
                                    else
                                        continue    # goto handle_c
                                    end
                                end
                            elseif c == Int('|')    # 0'|| (O_QUASIQUOTATIONS)
                                c = getchr__(rd)
                                if c != EOF
                                    if c == Int('|')
                                        addToBuffer(c, rd)
                                    else
                                        continue    # goto handle_c
                                    end
                                end
                            end
                            sqatom = false          # break
                        else
                            c2 = Speekcode(s)
                            c2 == EOF && return rawSyntaxError("end_of_file", rd)
                            if digitValue(base, c2) >= 0
                                addToBuffer(c, rd)
                                c = Sgetcode(s)
                                addToBuffer(c, rd)
                                sqatom = false      # break
                            end
                        end
                    end
                end
            end
            if sqatom
                something_read = set_start_line(rd, something_read)
                raw_read_quoted(c, c, rd) || return false
            end
        elseif c == Int('"')
            something_read = set_start_line(rd, something_read)
            raw_read_quoted(c, c, rd) || return false
        elseif c == Int('.')
            addToBuffer(c, rd)
            something_read = set_start_line(rd, something_read)
            c = Speekcode(s)
            if isBlankW(c) || c == Int('%') || c == -1
                rd._rb.here - 1 == 1 && return rawSyntaxError("end_of_clause", rd)
                addToBuffer(Int(' '), rd)
                addToBuffer(0, rd)
                return true
            end
            c = getchr__(rd)
            if PlSymbolW(c)
                while c != EOF && PlSymbolW(c) &&
                      !(c == Int('`') && (rd.flags & BQ_MASK) != 0)
                    addToBuffer(c, rd)
                    c = getchr__(rd)
                end
            end
            continue                                # goto handle_c
        elseif c == Int('`') && (rd.flags & BQ_MASK) != 0
            something_read = set_start_line(rd, something_read)
            raw_read_quoted(c, c, rd) || return false
        elseif (c % UInt32) < 0x80
            t = CharTypeA(c)
            if t == SP
                # blank:
                while true
                    if something_read       # positions, \0 --> ' '
                        addToBuffer(c != 0 ? c : Int(' '), rd)
                    else
                        ensure_space(c, rd, something_read)
                    end
                    c = getchr__(rd)
                    (c != EOF && PlBlankW(c)) || break
                end
                continue                            # goto handle_c
            elseif t == SY
                # symbol:
                something_read = set_start_line(rd, something_read)
                while true
                    addToBuffer(c, rd)
                    c = getchr__(rd)
                    c == Int('`') && (rd.flags & BQ_MASK) != 0 && break
                    (c != EOF && PlSymbolW(c)) || break
                end
                continue                            # goto handle_c
            elseif t == LC || t == UC
                something_read = set_start_line(rd, something_read)
                c = raw_read_identifier(c, rd)
                continue                            # goto handle_c
            elseif c == Int('|') && rd._rb.here - 1 >= 1 &&
                rd._rb.base[rd._rb.here - 1] == UInt8('|') &&
                truePrologFlag(rd.ld, PLFLAG_QUASI_QUOTES)
                # detect || from {|Syntax||Quotation|}
                raw_read_quasi_quotation(c, rd) || return false
            else
                addToBuffer(c, rd)
                something_read = set_start_line(rd, something_read)
            end
        else                                        # >= 0x80
            close_cp, is_open = pl_pair_lookup(c)
            if close_cp != 0 && is_open && U_CAT_OF(uflagsRaw(c)) == U_CAT_QUOTE
                something_read = set_start_line(rd, something_read)
                raw_read_quoted(c, close_cp, rd) || return false
            elseif PlIdStartW(c)
                something_read = set_start_line(rd, something_read)
                c = raw_read_identifier(c, rd)
                continue                            # goto handle_c
            elseif PlBlankW(c)
                while true                          # goto blank
                    if something_read
                        addToBuffer(c != 0 ? c : Int(' '), rd)
                    else
                        ensure_space(c, rd, something_read)
                    end
                    c = getchr__(rd)
                    (c != EOF && PlBlankW(c)) || break
                end
                continue
            elseif PlSymbolW(c)
                something_read = set_start_line(rd, something_read)                    # goto symbol (unreachable: ASCII only)
                while true
                    addToBuffer(c, rd)
                    c = getchr__(rd)
                    c == Int('`') && (rd.flags & BQ_MASK) != 0 && break
                    (c != EOF && PlSymbolW(c)) || break
                end
                continue
            else
                addToBuffer(c, rd)
                something_read = set_start_line(rd, something_read)
            end
        end
        c = getchr__(rd)                            # for(;;) { c = getchr(); …
    end
end

# PORT: pl-read.c raw_read
# DIVERGES: returns `(ok, end)`, where upstream writes `*endp`; `ttytab` is `gd.os_tty.tab`.
"""
Read the raw text of one term (pl-read.c): `(ok, end)`, `end` the buffer index after it. A terminal is read in the mode
Prolog found it in (`ttytab`), and put back in its present mode afterwards.
"""
function raw_read(rd::read_data)::Tuple{Bool, Int}
    s = rd._rb.stream
    if (s.flags & SIO_ISATTY) != 0 && Sfileno(s) >= 0
        gd, ld = rd.gd, rd.ld
        tab = ttybuf()

        PushTty(gd, ld, s, tab, TTY_SAVE)           # make sure tty is sane
        PopTty(gd, ld, s, gd.os_tty.tab, false)
        rc = raw_read2(rd)
        PopTty(gd, ld, s, tab, true)
    else
        rc = raw_read2(rd)
    end

    return (rc, rd._rb.here)
end

# ── syntax errors (pl-read.c) ───────────────────────────────────────────────────────────────────
# error(syntax_error(Id), file(Path, Line, LinePos, CharNo))   reading a file
# error(syntax_error(Id), string(String, CharNo))              reading a string
# error(syntax_error(Id), stream(Stream, Line, LinePos, CharNo))

# PORT: pl-read.c str_number_error
"The syntax error's name for a number's status (pl-read.c)."
function str_number_error(rc::strnumstat)::String
    rc == NUM_ERROR && return "illegal_number"
    rc == NUM_OK && return "no_error"
    rc == NUM_FUNDERFLOW && return "float_underflow"
    rc == NUM_FOVERFLOW && return "float_overflow"
    rc == NUM_IOVERFLOW && return "integer_overflow"
    return "numeric constant out of range"
end

# PORT: pl-read.c ptr_to_location
# DIVERGES: returns the location, where upstream writes `*pos`.
"The source location of buffer index `here`: the term's start, moved over the text before it."
function ptr_to_location(here::Int, rd::read_data{T})::source_location{T} where {T}
    st = rd.start_of_term
    p = st.position
    pos = source_location{T}(
        st.file, IOPOS(p.byteno, p.charno, p.lineno, p.linepos, p.esc_state)
    )                                               # *pos = _PL_rd->start_of_term
    b = rd._rb.base
    ll = 0
    s = rd.base
    while true                                      # update line number
        s, c = utf8_get_char(b, s)
        s < here || break
        pos.position.charno += 1
        if is_eol_char(c)
            pos.position.lineno += 1
            ll = s + 1
        end
    end
    if ll != 0                                      # update line position
        s = ll
        pos.position.linepos = 0
    else
        s = rd.base
    end
    while s < here
        ch = _byte(b, s)
        if ch == Int('\b')
            pos.position.linepos > 0 && (pos.position.linepos -= 1)
        elseif ch == Int('\t')
            pos.position.linepos |= 7               # TBD: set tab distance
            pos.position.linepos += 1
        else
            pos.position.linepos += 1
        end
        s += 1
    end
    pos.position.byteno = 0                         # we do not know
    return pos
end

# The read text from the buffer's base to its first 0 byte, as a String.
function _rd_text(rd::read_data)::String
    b = rd._rb.base
    e = rd.base
    while e <= length(b) && b[e] != 0x00
        e += 1
    end
    return String(b[rd.base:(e - 1)])
end

# ORIGINAL (LB7): `PL_unify_stream_or_alias` (src/os/pl-file.jl) for a fresh variable, as the term: the standard stream's name, the
# stream's first alias, else its blob. `unify_location` builds its term whole, where upstream unifies a term reference. The blob is put in a
# new term reference, as upstream's is (`unify_location`, pl-read.c:1138): the atoms made after it take its place in `atoms_unregistering`.
"The term `PL_unify_stream_or_alias` would bind a fresh variable to for `s`: an alias atom or the stream blob."
function _stream_or_alias_term(ld::PL_local_data{T}, s::IOSTREAM)::T where {T}
    i = standardStreamIndexFromStream(ld, s)
    (i >= 0 && i < 3) && return mk_sym(T, standardStreams[i + 1])
    gd = _query_gd(ld)
    # DIVERGES: the alias names are a `Dict`'s; read under L_FILE (pl-file.c:1050-1055)
    taken = PL_LOCK_unheld(gd, L_FILE)
    try
        names = s.context != 0 ? get(gd.stream_alias_names, s.context, nothing) : nothing
        (names !== nothing && !isempty(names)) && return names[1]
    finally
        PL_UNLOCK_taken(gd, L_FILE, taken)
    end
    ctx = getStreamContext(ld, s)
    ref = (s.flags & SIO_INPUT) != 0 ? stream_ref(ctx, 0) : stream_ref(0, ctx)
    a = _stream_blob_term(ld, ref)
    PL_put_atom(ld, PL_new_term_ref(ld), a)                 # stream=PL_new_term_ref(): holds the blob until the term is made
    PL_unregister_atom(ld, a)                               # PL_unify_blob: lookupBlob's reference
    return a
end

# PORT: pl-read.c unify_location
# (swipl-devel cbf4e189, src/pl-read.c:1115-1150)
# DIVERGES: builds the location term, where upstream unifies a term reference with it; the stream of the third branch is the term
# `PL_unify_stream_or_alias` gives (`_stream_or_alias_term`).
"The location term of `pos`: `file(…)`, `string(Text, CharNo)` for a string stream, else `stream(S, Line, LinePos, CharNo)` (pl-read.c)."
function unify_location(pos::source_location{T}, rd::read_data{T})::T where {T}
    f = pos.file
    if f !== nothing                                # reading a file
        return mk_expr(
            T,
            T[mk_sym(T, :file), f, mk_gnd(T, Int(pos.position.lineno)),
                mk_gnd(T, Int(pos.position.linepos)), mk_gnd(T, Int(pos.position.charno))]
        )
    elseif isStringStream(rd._rb.stream)
        charno = pos.position.charno - rd.start_of_term.position.charno
        return mk_expr(
            T, T[mk_sym(T, :string), mk_gnd(T, _rd_text(rd)), mk_gnd(T, Int(charno))]
        )
    end
    return mk_expr(                                 # any stream
        T,
        T[mk_sym(T, :stream), _stream_or_alias_term(rd.ld, rd._rb.stream),
            mk_gnd(T, Int(pos.position.lineno)), mk_gnd(T, Int(pos.position.linepos)),
            mk_gnd(T, Int(pos.position.charno))]
    )
end

# PORT: pl-read.c unify_ptr_location
# DIVERGES: returns the location term, where upstream unifies a term reference with it (see `unify_location`).
"The location term of the buffer index `here` (pl-read.c)."
function unify_ptr_location(here::Int, rd::read_data{T})::T where {T}
    pos = ptr_to_location(here, rd)
    return unify_location(pos, rd)
end

# PORT: pl-read.c makeErrorTerm
# DIVERGES: returns the term, where upstream returns a term reference to it.
# The argument is UTF-8 text (`PL_UTF8_CHARS`; upstream defect, fixed in abdcf74: it was read as
# ISO Latin-1, so a non-ASCII quote's error named its bytes).
"`error(syntax_error(Id), Location)`, the location the last token's start (pl-read.c)."
function makeErrorTerm(
    id_str::String, id_arg::Union{Nothing, String}, id_term::Union{Nothing, T},
    rd::read_data{T}
)::T where {T}
    if id_term === nothing
        id_term = if id_arg !== nothing
            mk_expr(T, T[mk_sym(T, Symbol(id_str)), mk_sym(T, _sym_of_text(id_arg))])  # PL_UTF8_CHARS
        else
            mk_sym(T, Symbol(id_str))
        end
    end
    loc = unify_ptr_location(rd.token_start, rd)
    return mk_expr(
        T, T[mk_sym(T, :error), mk_expr(T, T[mk_sym(T, :syntax_error), id_term]), loc]
    )
end

# ORIGINAL: `makeErrorTerm`'s term in a term reference, which upstream's returns.
"`error(syntax_error(Id), Location)` in a new term reference."
function _error_term_ref(id_str::String, rd::read_data{T})::term_t where {T}
    ex = PL_new_term_ref(rd.ld)
    setSlotValue!(rd.ld, ex + 1, makeErrorTerm(id_str, nothing, nothing, rd))
    return ex
end

# ORIGINAL: upstream's `(ex=makeErrorTerm(...)) && PL_raise_exception(ex)` of the variable-tag errors: the exception is
# raised here and not recorded in the read data, so the option `syntax_errors` does not reach it.
"Raise the syntax error `id_str` at the last token; false, always."
_raise_error_term(id_str::String, rd::read_data)::Bool =
    PL_raise_exception(rd.ld, _error_term_ref(id_str, rd))

# PORT: pl-read.c errorWarningA1
# DIVERGES: the read data holds the error (`has_exception`, its `exception` slot), as upstream's
# does when it has read data; `id_term` is a term (`nothing` for upstream's 0).
"Record a syntax error in the read data; false, always (pl-read.c)."
function errorWarningA1(
    id_str::String, id_arg::Union{Nothing, String}, id_term::Union{Nothing, T},
    rd::read_data{T}
)::Bool where {T}
    Sferror(rd._rb.stream) != 0 && return false     # Stream error; reported elsewhere
    ld = rd.ld
    ld.exception_processing = true                  # allow using spare stack
    ex = makeErrorTerm(id_str, id_arg, id_term, rd)
    rd.has_exception = true
    setSlotValue!(ld, rd.exception + 1, ex)
    return false
end

# PORT: pl-read.c errorWarning
"Record a syntax error in the read data; false, always (pl-read.c)."
errorWarning(id_str::String, id_term::Union{Nothing, T}, rd::read_data{T}) where {T} =
    errorWarningA1(id_str, nothing, id_term, rd)

# PORT: pl-read.c numberError
"Record the syntax error of a number's status (pl-read.c)."
numberError(rc::strnumstat, rd::read_data{T}) where {T} =
    errorWarning(str_number_error(rc), nothing, rd)

# PORT: pl-read.c bidi_override_error
"Record `syntax_error(bidi_override(C))` (pl-read.c)."
bidi_override_error(c::Int, rd::read_data{T}) where {T} =
    errorWarning("", mk_expr(T, T[mk_sym(T, :bidi_override), mk_gnd(T, c)]), rd)

# PORT: pl-read.c check_no_bidi_override
"True if the bytes from `start` to `e` hold no bidi override; else the syntax error (pl-read.c)."
function check_no_bidi_override(start::Int, e::Int, rd::read_data{T})::Bool where {T}
    b = rd._rb.base
    p = start
    while p < e
        p, c = utf8_get_char(b, p)
        is_bidi_override(c) && return bidi_override_error(c, rd)
    end
    return true
end

# PORT: pl-read.c syntaxError
"Record syntax error `what`; false, always (pl-read.c)."
syntaxError(what::String, rd::read_data{T}) where {T} = errorWarning(what, nothing, rd)

# ── skipping (pl-read.c) ────────────────────────────────────────────────────────────────────────

# PORT: pl-read.c utf8_skip_blanks
"The index of the first non-layout character from `inp` (pl-read.c)."
function utf8_skip_blanks(b::AbstractVector{UInt8}, inp::Int)::Int
    while _byte(b, inp) != 0
        s, chr = utf8_get_char(b, inp)
        PlBlankW(chr) || return inp
        inp = s
    end
    return inp
end

# PORT: pl-read.c skipSpaces
"The index of the first non-layout character from `inp` (pl-read.c)."
skipSpaces(b::AbstractVector{UInt8}, inp::Int)::Int = utf8_skip_blanks(b, inp)

# PORT: pl-read.c SkipVarIdCont
"The index after the identifier characters from `inp` (pl-read.c)."
function SkipVarIdCont(b::AbstractVector{UInt8}, inp::Int)::Int
    while _byte(b, inp) != 0
        s, chr = utf8_get_char(b, inp)
        PlIdContW(chr) || return inp
        inp = s
    end
    return inp
end

# PORT: pl-read.c truePrologFlagNoLD as truePrologFlagNoLD_read
# DIVERGES: named `truePrologFlagNoLD_read`: pl-write.c has a function of the same name (src/pl-write.jl `truePrologFlagNoLD`, the same
# body, `truePrologFlag`), and two methods of one signature in one module would overwrite each other. The engine is an argument (upstream's `GET_LD`, which fetches the thread's `LD` for a helper that
# is not handed one). Under a second thread each engine reads its own flag mask, on its own thread; the
# call allocates nothing, so there is nothing for the GC to see.
"Whether the bit `flag` (a `PLFLAG_*`) of the engine's mask is set: `truePrologFlag` for a caller without an `LD` in hand (pl-read.c)."
truePrologFlagNoLD_read(ld::PL_local_data, flag::Integer)::Bool = truePrologFlag(ld, flag)

# PORT: pl-read.c SkipAtomIdCont
# DIVERGES: the engine is an argument (upstream's `truePrologFlagNoLD` (`truePrologFlagNoLD_read` here) fetches it with `GET_LD`), for the
# `allow_dot_in_atom` flag (`PLFLAG_DOT_IN_ATOM`, off by default).
"The index after the identifier characters of an atom from `inp` (pl-read.c); a `.` followed by an identifier character stays in the atom when `allow_dot_in_atom` is set."
function SkipAtomIdCont(b::AbstractVector{UInt8}, inp::Int, ld::PL_local_data)::Int
    while _byte(b, inp) != 0
        s, chr = utf8_get_char(b, inp)
        if !PlIdContW(chr)
            if chr == Int('.') && truePrologFlagNoLD_read(ld, PLFLAG_DOT_IN_ATOM)
                s, chr = utf8_get_char(b, s)
                if PlIdContW(chr)
                    inp = s
                    continue
                end
            end
            return inp
        end
        inp = s
    end
    return inp
end

# PORT: pl-read.c SkipSymbol
"The index after the symbol characters from `inp` (pl-read.c)."
function SkipSymbol(b::AbstractVector{UInt8}, inp::Int, rd::read_data)::Int
    while _byte(b, inp) != 0
        s, chr = utf8_get_char(b, inp)
        if chr == Int('`') && (rd.flags & BQ_MASK) == 0
            inp = s                                  # ` is a symbol char
            continue
        end
        PlSymbolW(chr) || return inp
        if chr == rd.var_prefix                     # <symbol>?var
            _, c2 = utf8_get_char(b, s)
            PlIdContW(c2) && return inp
        end
        inp = s
    end
    return inp
end

# ── escapes and quoted text (pl-read.c) ─────────────────────────────────────────────────────────

# PORT: pl-read.c ESC_EOS
"`escape_char`: no more data (pl-read.c)."
const ESC_EOS = -1
# PORT: pl-read.c ESC_ERROR
"`escape_char`: an error (pl-read.c)."
const ESC_ERROR = -2

# PORT: pl-read.c escape_char
# DIVERGES: returns `(chr, end)`, where upstream writes `*end`; `rd` is `nothing` for upstream's
# NULL (a `0'\c` character, not quoted text).
"""
Decode the escape after a backslash at index `inp` of `b` (pl-read.c): `(chr, end)`, `chr` the code,
`ESC_EOS` if there is no more data, `ESC_ERROR` on an error (recorded inp `rd`).
"""
function escape_char(
    b::AbstractVector{UInt8}, inp::Int, quote_::Int, rd::Union{Nothing, read_data}
)::Tuple{Int, Int}
    while true                                      # again:
        inp, c = utf8_get_char(b, inp)
        if c == Int('a')
            return (7, inp)                          # 7 is ASCII BELL
        elseif c == Int('b')
            return (Int('\b'), inp)
        elseif c == Int('c')                        # skip \c<blank>*
            if rd !== nothing
                inp = skipSpaces(b, inp)
                e, c = utf8_get_char(b, inp)
                inp = e                              # skip_cont:
                c == Int('\\') && continue          # goto again
                c == quote_ && return (ESC_EOS, inp)  # \c ' --> no output
                return (c, inp)
            end
            return (Int('c'), inp)
        elseif c == Int('\r') || c == 0x0085 || c == 0x2028 || c == 0x2029 || c == Int('\n')
            if c == Int('\r')                       # \\\r\n is the same as \\\n
                in2, c2 = utf8_get_char(b, inp)
                c2 == Int('\n') && (c=c2; inp=in2)
            end
            if rd !== nothing                       # quoted string, _not_ 0'\..
                if rd.strictness == 0
                    errpos = inp
                    skipped = 0
                    e = inp
                    while _byte(b, inp) != 0
                        e, c = utf8_get_char(b, inp)
                        if is_eol_char(c) || !PlBlankW(c)
                            if skipped != 0
                                old_start = rd.token_start

                                rd.token_start = errpos     # last_token_start = errpos
                                rc = _print_read_warning("swi_backslash_newline", rd)
                                rd.token_start = old_start
                                rc || return (ESC_ERROR, inp)
                            end
                            break
                        end
                        skipped += 1
                        inp = e
                    end
                else
                    e, c = utf8_get_char(b, inp)
                end
                inp = e                              # skip_cont:
                c == Int('\\') && continue          # goto again
                c == quote_ && return (ESC_EOS, inp)
                return (c, inp)
            end
            return (Int('\n'), inp)
        elseif c == Int('e')
            return (27, inp)                         # 27 is ESC (\e is a gcc extension)
        elseif c == Int('f')
            return (Int('\f'), inp)
        elseif c == Int('\\') || c == Int('\'') || c == Int('"') || c == Int('`')
            return (c, inp)
        elseif c == Int('n')
            return (Int('\n'), inp)
        elseif c == Int('r')
            return (Int('\r'), inp)
        elseif c == Int('t')
            return (Int('\t'), inp)
        elseif c == Int('s')                        # \s is space (NU-Prolog, Quintus)
            return (Int(' '), inp)
        elseif c == Int('v')
            return (11, inp)                         # 11 is ASCII Vertical Tab
        elseif c == Int('u') || c == Int('U')       # \uXXXX, \UXXXXXXXX
            digits = c == Int('u') ? 4 : 8
            errpos = inp - 1
            chr = 0
            while digits > 0
                digits -= 1
                c = _byte(b, inp)
                inp += 1
                dv = digitValue(16, c)
                if dv >= 0
                    chr = (chr << 4) + dv
                else
                    if rd !== nothing
                        rd.token_start = errpos
                        errorWarning("Illegal \\u or \\U sequence", nothing, rd)
                    end
                    return (ESC_ERROR, inp)
                end
            end
            if !VALID_CODE_POINT(chr)
                if rd !== nothing
                    rd.token_start = errpos
                    errorWarning("Illegal character code", nothing, rd)
                end
                return (ESC_ERROR, inp)
            end
            return (chr, inp)
        else
            base = 0
            if c == Int('x')
                c = _byte(b, inp)
                inp += 1
                if digitValue(16, c) >= 0
                    base = 16                       # goto numchar
                else
                    inp -= 2
                    c = _byte(b, inp)
                    inp += 1                         # goto undef
                end
            elseif c >= Int('0') && c <= Int('7')   # octal number
                base = 8
            end
            if base != 0                            # numchar:
                errpos = inp - 1
                chr = digitValue(base, c)
                c = _byte(b, inp)
                inp += 1
                dv = digitValue(base, c)
                while dv >= 0
                    chr = chr * base + dv
                    c = _byte(b, inp)
                    inp += 1
                    if !VALID_CODE_POINT(chr)
                        if rd !== nothing
                            rd.token_start = errpos
                            errorWarning("Illegal character code", nothing, rd)
                        end
                        return (ESC_ERROR, inp)
                    end
                    dv = digitValue(base, c)
                end
                c != Int('\\') && (inp -= 1)
                return (chr, inp)
            elseif c == quote_
                return (c, inp)
            end
            # undef:
            if rd !== nothing
                rd.token_start = inp - 1
                # *utf8_put_char(tmp, c) = EOS: the character itself (upstream defect, fixed in
                # abdcf74: only the code point's low byte was passed)
                tmp = c == 0 ? "" : string(Char(c))
                errorWarningA1("undefined_char_escape", tmp, nothing, rd)
            end
            return (ESC_ERROR, inp)
        end
    end
end

# PORT: pl-read.c addUTF8Buffer
"Append character `c` to `b`, UTF-8 encoded (pl-read.c)."
addUTF8Buffer(b::Vector{UInt8}, c::Int)::Nothing = utf8_put_char(b, c)

# PORT: pl-read.c get_string
# DIVERGES: returns `(ok, end)`, where upstream writes `*end`.
"""
The text of the quoted item at index `inp` of the read buffer into `buf`, its quote doubled or
escaped, its escapes decoded, up to `ein` (pl-read.c): `(ok, end)`; the error is recorded inp `rd`.
"""
function get_string(inp::Int, ein::Int, buf::Vector{UInt8}, rd::read_data)::Tuple{Bool, Int}
    b = rd._rb.base
    quote_ = _byte(b, inp)
    inp += 1
    c = _byte(b, inp)
    inp += 1
    while true
        # next:
        if c == quote_
            if _byte(b, inp) == quote_
                inp += 1
            else
                break
            end
        elseif c == Int('\\') && (rd.flags & M_CHARESCAPE) != 0
            c, inp = escape_char(b, inp, quote_, rd)
            if c >= 0
                addUTF8Buffer(buf, c)
                c = _byte(b, inp)
                inp += 1
                continue
            elseif c == ESC_ERROR
                return (false, inp)
            else
                break
            end
        elseif c >= 0x80                            # copy UTF-8 sequence
            _, code = utf8_get_char(b, inp - 1)
            is_bidi_override(code) && return (bidi_override_error(code, rd), inp)
            while true
                push!(buf, c % UInt8)
                c = _byte(b, inp)
                inp += 1
                c > 0x80 || break
            end
            continue                                # goto next
        elseif inp > ein
            errorWarning("end_of_file_in_string", nothing, rd)
            return (false, inp)
        end
        push!(buf, c % UInt8)
        c = _byte(b, inp)
        inp += 1
    end
    return (true, inp)
end

# PORT: pl-read.c get_unicode_quoted_string
# DIVERGES: returns `(ok, end)`, where upstream writes `*end`.
"""
The text of a Unicode-quoted item from index `inp` (after its opening quote) up to `close`, into
`buf`, escapes decoded, no doubling of the close (pl-read.c): `(ok, end)`.
"""
function get_unicode_quoted_string(
    inp::Int, close::Int, ein::Int, buf::Vector{UInt8}, rd::read_data
)::Tuple{Bool, Int}
    b = rd._rb.base
    while true
        if inp >= ein
            errorWarning("end_of_file_in_string", nothing, rd)
            return (false, inp)
        end
        inp, c = utf8_get_char(b, inp)
        c == close && break
        if c == Int('\\') && (rd.flags & M_CHARESCAPE) != 0
            c, inp = escape_char(b, inp, 0, rd)
            if c >= 0
                addUTF8Buffer(buf, c)
                continue
            elseif c == ESC_ERROR
                return (false, inp)
            else
                break
            end
        end
        is_bidi_override(c) && return (bidi_override_error(c, rd), inp)
        addUTF8Buffer(buf, c)
    end
    return (true, inp)
end

# PORT: pl-read.c read_unicode_quote_token
"""
The token of a Unicode-quoted item opened by `open` (pl-read.c): `'<open><close>'(Value)`, its
value the text as `double_quotes` makes it, a `TK_STRING`. False on an error.
"""
function read_unicode_quote_token(open::Int, close::Int, rd::read_data{T})::Bool where {T}
    buf = UInt8[]
    ok, e = get_unicode_quoted_string(rd.here, close, rd.end_, buf, rd)
    ok || return false
    rd.here = e
    type = if (rd.flags & DBLQ_STRING) != 0
        :string
    elseif (rd.flags & DBLQ_ATOM) != 0
        :atom
    elseif (rd.flags & DBLQ_CHARS) != 0
        :chars
    else
        :codes
    end
    str = _text_term(rd.gd, buf, type)
    fb = UInt8[]
    utf8_put_char(fb, open)
    utf8_put_char(fb, close)
    tok = rd.token
    tok.term_value = mk_expr(T, T[_atom_from_text(T, String(fb)), str])
    tok.type = TK_STRING
    return true
end

# ── numbers (pl-read.c: scan_decimal, scan_number, str_number and the float helpers) ────────────
# A `cucharp` is a position in a byte buffer: these functions take the buffer and a 1-based index
# and return the moved index beside their result, where upstream moves a pointer through
# `cucharp *`. The buffer reads 0 past its end (`_byte`), as upstream's are 0-terminated.

# PORT: pl-read.c skip_digit_separator
"Skip a digit separator before a digit of `base` at `s`: `(true, next)`, or `(false, s)` (pl-read.c)."
function skip_digit_separator(b::AbstractVector{UInt8}, s::Int, base::Int)::Tuple{Bool, Int}
    p = s
    if _byte(b, p) == Int('_')
        p = skipSpaces(b, p + 1)
    elseif _byte(b, p) == Int(' ') && base <= 10
        p += 1
    end
    digitValue(base, _byte(b, p)) >= 0 && return (true, p)
    return (false, s)
end

# PORT: pl-read.c skip_decimal_separator
"Skip a digit separator before a decimal digit from `zero`: `(true, next)`, or `(false, s)` (pl-read.c)."
function skip_decimal_separator(
    b::AbstractVector{UInt8}, s::Int, zero::Int
)::Tuple{Bool, Int}
    p = s
    if _byte(b, p) == Int('_')
        p = skipSpaces(b, p + 1)
    elseif _byte(b, p) == Int(' ')
        p += 1
    end
    _, c = utf8_get_char(b, p)
    isDecimal(zero, c) && return (true, p)
    return (false, s)
end

# Big integers are converted by `mpz_set_str` (here `tryparse(BigInt, …)`) rather than adding the digits one by one, as the latter is
# quadratic in the number of digits. The digits are copied to a buffer as plain ASCII digits, the digit group separators removed.

# PORT: pl-read.c digit_chars
# SYNC: 11.1.0
"The digit characters, by value, as `mpz_set_str` reads them (pl-read.c)."
const digit_chars = "0123456789abcdefghijklmnopqrstuvwxyz"

# PORT: pl-read.c mpz_from_digits
# SYNC: 11.1.0
# DIVERGES: the digits are a byte vector without the terminating 0 upstream adds; `tryparse` takes the place of
# `mpz_set_str` (both refuse a digit outside the base).
"The big integer of the ASCII digits `b` in `base`, negated if `negative`, into `n` (pl-read.c): `NUM_OK` or `NUM_IOVERFLOW`."
function mpz_from_digits(b::Vector{UInt8}, base::Int, negative::Bool, n::number)::strnumstat
    n.type = V_MPZ
    v = tryparse(BigInt, String(copy(b)); base=base)
    if v === nothing
        clearNumber(n)
        return NUM_IOVERFLOW
    end
    n.mpz = negative ? -v : v
    return NUM_OK
end

# PORT: pl-read.c scan_decimal_mpz
# SYNC: 11.1.0
# DIVERGES: returns `(status, next, grouped)`, where upstream moves `*sp` (only when the status is `NUM_OK`) and
# updates `*grouped`; `grouped` is the flag so far.
"Scan the decimal digits from `zero` at `s` into the big integer `n`: `(status, next, grouped)` (pl-read.c)."
function scan_decimal_mpz(
    b::AbstractVector{UInt8}, s::Int, zero::Int, negative::Bool, n::number, grouped::Bool
)::Tuple{strnumstat, Int, Bool}
    s0 = s
    count = 0
    while true
        sn, c = utf8_get_char(b, s)
        while isDecimal(zero, c)
            s = sn
            count += 1
            sn, c = utf8_get_char(b, s)
        end
        ok, s2 = skip_decimal_separator(b, s, zero)
        ok || break
        s = s2
        grouped = true
    end

    buf = Vector{UInt8}(undef, count)
    o = 0
    s = s0
    while true
        sn, c = utf8_get_char(b, s)
        while isDecimal(zero, c)
            s = sn
            o += 1
            buf[o] = UInt8(digit_chars[c - zero + 1])
            sn, c = utf8_get_char(b, s)
        end
        ok, s2 = skip_decimal_separator(b, s, zero)
        ok || break
        s = s2
    end

    rc = mpz_from_digits(buf, 10, negative, n)
    return (rc, rc == NUM_OK ? s : s0, grouped)
end

# PORT: pl-read.c scan_number_mpz
# SYNC: 11.1.0
# DIVERGES: returns `(status, next)`, where upstream moves `*sp` (only when the status is `NUM_OK`).
"Scan the digits of base `base` at `q` into the big integer `n`: `(status, next)` (pl-read.c)."
function scan_number_mpz(
    bf::AbstractVector{UInt8}, q::Int, negative::Bool, base::Int, n::number
)::Tuple{strnumstat, Int}
    q0 = q
    count = 0
    while true
        while digitValue(base, _byte(bf, q)) >= 0
            q += 1
            count += 1
        end
        ok, q2 = skip_digit_separator(bf, q, base)
        ok || break
        q = q2
    end

    buf = Vector{UInt8}(undef, count)
    o = 0
    q = q0
    while true
        d = digitValue(base, _byte(bf, q))
        while d >= 0
            q += 1
            o += 1
            buf[o] = UInt8(digit_chars[d + 1])
            d = digitValue(base, _byte(bf, q))
        end
        ok, q2 = skip_digit_separator(bf, q, base)
        ok || break
        q = q2
    end

    rc = mpz_from_digits(buf, base, negative, n)
    return (rc, rc == NUM_OK ? q : q0)
end

# PORT: pl-read.c scan_decimal
# DIVERGES: returns `(status, next, grouped)`, where upstream moves `*sp` and writes `*grouped`.
"""
Scan the decimal digits from `zero` at `s` into `n`, an integer (a big one past 64 bits),
negative if `negative`: `(status, next, grouped)`, `grouped` if a digit separator was skipped.
"""
function scan_decimal(
    b::AbstractVector{UInt8}, s::Int, zero::Int, negative::Bool, n::number
)::Tuple{strnumstat, Int, Bool}
    maxi = typemax(Int64) ÷ 10
    maxlastdigit = typemax(Int64) % 10
    mini = typemin(Int64) ÷ 10
    minlastdigit = typemin(Int64) % 10
    t = Int64(0)
    grouped = false
    s0 = s
    sn, c = utf8_get_char(b, s)
    isDecimal(zero, c) || return (NUM_ERROR, s, grouped)
    while true
        sn, c = utf8_get_char(b, s)
        while isDecimal(zero, c)
            if (negative && ((t < mini) || (t == mini && zero - c < minlastdigit))) ||
                (!negative && ((t > maxi) || (t == maxi && c - zero > maxlastdigit)))
                return scan_decimal_mpz(b, s0, zero, negative, n, grouped)
            else
                s = sn
                t = negative ? t * 10 - (c - zero) : t * 10 + (c - zero)
            end
            sn, c = utf8_get_char(b, s)
        end
        ok, s2 = skip_decimal_separator(b, s, zero)
        ok || break
        s = s2
        grouped = true
    end
    n.i = t
    n.type = V_INTEGER
    return (NUM_OK, s, grouped)
end

# PORT: pl-read.c scan_number
# DIVERGES: returns `(status, next)`, where upstream moves `*s`.
"Scan the digits of base `base` at `q` into `n`, negative if `negative`: `(status, next)` (pl-read.c)."
function scan_number(
    bf::AbstractVector{UInt8}, q::Int, negative::Bool, b::Int, n::number
)::Tuple{strnumstat, Int}
    maxi = typemax(Int64) ÷ b
    maxlastdigit = Int(typemax(Int64) % b)
    mini = typemin(Int64) ÷ b
    minlastdigit = Int(typemin(Int64) % b)
    t = Int64(0)
    q0 = q
    digitValue(b, _byte(bf, q)) < 0 && return (NUM_ERROR, q)    # syntax error
    while true
        d = digitValue(b, _byte(bf, q))
        while d >= 0
            if (negative && ((t < mini) || (t == mini && d > minlastdigit))) ||
                (!negative && ((t > maxi) || (t == maxi && d > maxlastdigit)))
                return scan_number_mpz(bf, q0, negative, b, n)
            else
                q += 1
                t = negative ? t * b - d : t * b + d
            end
            d = digitValue(b, _byte(bf, q))
        end
        ok, q2 = skip_digit_separator(bf, q, b)
        ok || break
        q = q2
    end
    n.i = t
    n.type = V_INTEGER
    return (NUM_OK, q)
end

# PORT: pl-read.c float_tag
"The index after `tag` if the text at `inp` is `tag` not followed by an identifier character, else 0."
function float_tag(b::AbstractVector{UInt8}, inp::Int, tag::String)::Int
    t = codeunits(tag)
    k = 1
    while _byte(b, inp) != 0 && k <= length(t) && _byte(b, inp) == Int(t[k])
        inp += 1
        k += 1
    end
    if k > length(t)
        if _byte(b, inp) != 0
            _, c = utf8_get_char(b, inp)
            PlIdContW(c) && return 0
        end
        return inp
    end
    return 0
end

# PORT: pl-read.c starts_1dot
"Does the text at `s` start with `1.` or `-1.` (pl-read.c)?"
function starts_1dot(b::AbstractVector{UInt8}, s::Int)::Bool
    _byte(b, s) == Int('-') && (s += 1)
    return _byte(b, s) == Int('1') && _byte(b, s + 1) == Int('.')
end

# PORT: pl-read.c points_at_decimal
"Is the character at `inp` a digit from `zero` (pl-read.c)?"
function points_at_decimal(b::AbstractVector{UInt8}, inp::Int, zero::Int)::Bool
    _, c = utf8_get_char(b, inp)
    return isDecimal(zero, c)
end

# PORT: pl-read.c skip_decimals
"The index after the digits from `zero` at `inp` (pl-read.c)."
function skip_decimals(b::AbstractVector{UInt8}, inp::Int, zero::Int)::Int
    n, c = utf8_get_char(b, inp)
    while isDecimal(zero, c)
        inp = n
        n, c = utf8_get_char(b, inp)
    end
    return inp
end

# PORT: pl-read.c special_float
# DIVERGES: returns `(status, next)`, where upstream moves `*in`.
"Read `Inf` or `NaN` after a float's digits at `inp`, the float starting at `start` (pl-read.c)."
function special_float(
    b::AbstractVector{UInt8}, inp::Int, start::Int, value::number
)::Tuple{strnumstat, Int}
    s = float_tag(b, inp, "Inf")
    if s != 0
        value.f = _byte(b, start) == Int('-') ? -Inf : Inf
    else
        s = float_tag(b, inp, "NaN")
        if s != 0 && starts_1dot(b, start)
            f, e, _ = strtod(b, start)
            if e == inp
                rc, f = make_nan(f)
                rc != NUM_OK && return (rc, inp)
                value.f = f
            else
                return (NUM_CONSTRANGE, inp)
            end
        else
            return (NUM_ERROR, inp)
        end
    end
    return (NUM_OK, s)
end

# PORT: pl-read.c ascii_to_double
# DIVERGES: returns `(status, value)`, where upstream writes `*dp`; the float flags are `ld`'s. The mode of the flag `float_rounding` is
# set around `strtod`, which is not inlined: its operations stay between the two calls that set the mode.
"The float the ASCII text from `s` to `e` writes, through dtoa.c's strtod (pl-read.c)."
function ascii_to_double(
    ld::PL_local_data{T}, b::AbstractVector{UInt8}, s::Int, e::Int
)::Tuple{strnumstat, Float64} where {T}
    entry = _float_rounding_begin(ld)
    d, es, erange = try
        @noinline strtod(b, s)
    finally
        _float_rounding_end(entry)
    end
    if es == e || (_byte(b, e) == Int('.') && e + 1 == es)
        if erange
            if abs(d) > 1.0
                (ld.arith_f_flags & FLT_OVERFLOW) == 0 && return (NUM_FOVERFLOW, d)
            else
                (ld.arith_f_flags & FLT_UNDERFLOW) == 0 && return (NUM_FOVERFLOW, d)
            end
        end
        return (NUM_OK, d)
    end
    return (NUM_ERROR, d)
end

# PORT: pl-read.c to_double
# DIVERGES: returns `(status, value)`, where upstream writes `*dp`.
"The float the text from `s` to `e` writes, its digits from `zero` (pl-read.c)."
function to_double(
    ld::PL_local_data{T}, b::AbstractVector{UInt8}, s::Int, e::Int, zero::Int
)::Tuple{strnumstat, Float64} where {T}
    zero == Int('0') && return ascii_to_double(ld, b, s, e)
    buf = UInt8[]
    while s < e
        s, c = utf8_get_char(b, s)
        if c >= zero
            @assert c <= zero + 9
            push!(buf, UInt8(c - zero + Int('0')))
        else
            @assert c <= 127
            push!(buf, UInt8(c))
        end
    end
    push!(buf, 0x00)
    return ascii_to_double(ld, buf, 1, length(buf))
end

# PORT: pl-read.c str_number
# DIVERGES: returns `(status, end)`, where upstream writes `*end`; `ld` for the float flags.
"""
Read the number at index `inp` of `b` into `value` (pl-read.c): integers in every base syntax
(`0'c`, `0x…`, `0o…`, `0b…`, `N'digits`), digit groups, rationals (`1r3`; `1/3` with `RAT_NATURAL`
inp `flags`), floats with `Inf` and `NaN`. Returns the status and the index after the number.
"""
function str_number(
    ld::PL_local_data{T}, b::AbstractVector{UInt8}, inp::Int, value::number, flags::UInt32
)::Tuple{strnumstat, Int} where {T}
    negative = false
    start = inp
    if _byte(b, inp) == Int('-')                     # skip optional sign
        negative = true
        inp += 1
    elseif _byte(b, inp) == Int('+')
        inp += 1
    end
    if _byte(b, inp) == Int('0')
        base = 0
        c1 = _byte(b, inp + 1)
        if c1 == Int('\'')                          # 0'<char>
            _byte(b, inp + 2) == 0 && return (NUM_ERROR, inp)      # 0'<EOS>
            if (flags & M_CHARESCAPE) != 0 && _byte(b, inp + 2) == Int('\\')   # 0'\n, etc
                chr, e = escape_char(b, inp + 3, Int('\''), nothing)
                chr < 0 && return (NUM_ERROR, inp)
            else
                e, chr = utf8_get_char(b, inp + 2)
                if chr == Int('\'') && _byte(b, e) == Int('\'')   # handle 0''' as 0''
                    e += 1
                end
            end
            value.i = Int64(chr)
            negative && (value.i = -value.i)        # -0'a is a bit dubious!
            value.type = V_INTEGER
            return (NUM_OK, e)
        elseif c1 == Int('b')
            base = 2
        elseif c1 == Int('x')
            base = 16
        elseif c1 == Int('o')
            base = 8
        end
        if base != 0                                # 0b<binary>, 0x<hex>, 0o<oct>
            inp += 2
            rc, inp = scan_number(b, inp, negative, base, value)
            rc != NUM_OK && return (rc, inp)
            return (NUM_OK, inp)
        end
    end
    zero = Int('0')
    _, c0 = utf8_get_char(b, inp)
    PlDecimalW(c0) && (zero = c0 - decimal_weight(c0))
    rc, inp, grouped = scan_decimal(b, inp, zero, negative, value)
    rc != NUM_OK && return (rc, inp)                 # too large?
    if (
        (_byte(b, inp) == Int('/') && (flags & RAT_NATURAL) != 0) ||
        _byte(b, inp) == Int('r')
    ) &&
        points_at_decimal(b, inp + 1, zero)
        num = number()
        den = number()
        inp += 1
        rc, inp, grouped = scan_decimal(b, inp, zero, false, den)
        if rc != NUM_OK
            clearNumber(value)
            return (rc, inp)                         # too large?
        end
        if den.type == V_INTEGER && den.i == 0
            clearNumber(value)                      # n/0
            return (NUM_ERROR, inp)
        end
        cpNumber(num, value)
        promoteToMPZNumber(num)
        promoteToMPZNumber(den)
        clearNumber(value)
        # `max_rational_size_action` = float rounds as `float_rounding` says: upstream's hardware mode is still the flag's here
        entry = _float_rounding_begin(ld)
        try
            ar_rdiv_mpz(ld, num, den, value)
        finally
            _float_rounding_end(entry)
        end
        return (NUM_OK, inp)
    end
    grouped && return (NUM_OK, inp)
    # base'value number
    if _byte(b, inp) == Int('\'') && zero == Int('0') && value.type == V_INTEGER
        base = value.i
        base < 0 && (base = -base)
        if base <= 36 && base > 1 && digitValue(Int(base), _byte(b, inp + 1)) >= 0
            inp += 1
            rc, inp = scan_number(b, inp, negative, Int(base), value)
            rc == NUM_ERROR && return (rc, inp)      # number too large (upstream: !rc)
            return (NUM_OK, inp)
        end
    end
    # floating point numbers
    if _byte(b, inp) == Int('.') && points_at_decimal(b, inp + 1, zero)
        clearNumber(value)
        value.type = V_FLOAT
        inp = skip_decimals(b, inp + 1, zero)
        rc, s = special_float(b, inp, start, value)
        if rc != NUM_ERROR
            return (rc, rc == NUM_OK ? s : inp)
        end
    end
    c = _byte(b, inp)
    if (c == Int('e') || c == Int('E')) &&
        (
        (isSign(_byte(b, inp + 1)) && points_at_decimal(b, inp + 2, zero)) ||
        points_at_decimal(b, inp + 1, zero)
    )
        clearNumber(value)
        value.type = V_FLOAT
        inp += 1
        isSign(_byte(b, inp)) && (inp += 1)
        inp = skip_decimals(b, inp, zero)
    end
    if value.type == V_FLOAT
        rc, f = to_double(ld, b, start, inp, zero)
        rc != NUM_OK && return (rc, inp)
        value.f = f
        return (NUM_OK, inp)
    end
    return (NUM_OK, inp)
end

# ── the variable table's functions (pl-read.c) ──────────────────────────────────────────────────

# PORT: pl-read.c VAR_INDEX_HASH_OFFSET
"A bucket holds a variable's index plus this; 0 is the empty bucket (pl-read.c)."
const VAR_INDEX_HASH_OFFSET = 1

# PORT: pl-read.c isVarInfo
"Is `w` the word of a variable of the term being read (pl-read.c)?"
isVarInfo(w::word)::Bool = tagex(w) == TAGEX_VARINFO
# PORT: pl-read.c consVarInfo
"The word of the variable with index `i` (pl-read.c)."
consVarInfo(i::Int)::word = consTagged(i, TAGEX_VARINFO)
# PORT: pl-read.c valVarInfo
"The index of the variable the word `w` names (pl-read.c)."
valVarInfo(w::word)::Int = Int(valTagged(w))

# PORT: pl-read.c isVarPrefixSymbol
"Can `c` prefix an anonymous variable's name, as inp `?_` (pl-read.c)?"
isVarPrefixSymbol(c::Int)::Bool = isSymbol(c)

# PORT: pl-read.c isAnonVarNameN
"Is the `len`-byte name at `n` an anonymous variable's: `_`, or a prefix symbol and `_`?"
function isAnonVarNameN(b::AbstractVector{UInt8}, n::Int, len::Int)::Bool
    return (len == 1 && _byte(b, n) == Int('_')) ||
           (len == 2 && _byte(b, n + 1) == Int('_') && isVarPrefixSymbol(_byte(b, n)))
end

# PORT: pl-read.c variableHash
"The hash of a variable's name (pl-read.c)."
variableHash(var::variable)::UInt32 = MurmurHashAligned2(var.name, var.namelen, MURMUR_SEED)

# PORT: pl-read.c linkVariable
"Put `var` in its hash bucket (pl-read.c)."
function linkVariable(var::variable, rd::read_data)::Nothing
    vt = rd.vt
    key = Int(variableHash(var) % UInt32(vt.var_hash_size))
    var.hash_next = vt.var_buckets[key + 1]
    vt.var_buckets[key + 1] = valVarInfo(var.signature) + VAR_INDEX_HASH_OFFSET
    return nothing
end

# PORT: pl-read.c rehashVariables
"Start the hash table at 32 buckets, or double it, and put every variable in it (pl-read.c)."
function rehashVariables(rd::read_data)::Int
    vt = rd.vt
    vt.var_hash_size = vt.var_hash_size == 0 ? 32 : vt.var_hash_size * 2
    vt.var_buckets = zeros(Int, vt.var_hash_size)
    for v in vt.var_buffer
        linkVariable(v, rd)
    end
    return 0
end

# PORT: pl-read.c hashVariable
"Put a new variable in the hash table, growing it when the variables outnumber its buckets."
function hashVariable(var::variable, rd::read_data)::Int
    i = valVarInfo(var.signature)
    i > rd.vt.var_hash_size && return rehashVariables(rd)
    linkVariable(var, rd)
    return 0
end

# PORT: pl-read.c var_from_index
"The variable with index `i` (pl-read.c)."
var_from_index(i::Int, rd::read_data)::variable = rd.vt.var_buffer[i + 1]

# PORT: pl-read.c save_var_name
# DIVERGES: returns the name's own byte vector, where upstream appends the name and an EOS to `var_name_buffer`
# and returns a pointer into it (after shifting the other variables' names when the buffer moved: no buffer, no shift).
"A copy of the `len` bytes at index `name` of the read buffer, for a variable's record (pl-read.c)."
function save_var_name(
    name::Int, len::Int, rd::read_data, to::Vector{UInt8}=UInt8[]
)::Vector{UInt8}
    return copyto!(resize!(to, len), 1, rd._rb.base, name, len)
end

# PORT: pl-read.c varInfo
# DIVERGES: returns `nothing` for upstream's NULL.
"The variable record the word `w` names, or `nothing` (pl-read.c)."
varInfo(w::word, rd::read_data)::Union{Nothing, variable} =
    isVarInfo(w) ? var_from_index(valVarInfo(w), rd) : nothing

# PORT: pl-read.c lookupVariable
"""
The variable named by the `len` bytes at index `name` of the read buffer (pl-read.c): the one
already met, its count incremented, or a new one; `_` is always new.
"""
function lookupVariable(name::Int, len::Int, rd::read_data)::variable
    b = rd._rb.base
    vt = rd.vt
    if !isAnonVarNameN(b, name, len)                # always add _
        if vt.var_hash_size != 0
            key = Int(
                MurmurHashAligned2(view(b, name:(name + len - 1)), len, MURMUR_SEED) %
                UInt32(vt.var_hash_size)
            )
            vi = vt.var_buckets[key + 1]
            while vi != 0
                var = var_from_index(vi - VAR_INDEX_HASH_OFFSET, rd)
                if len == var.namelen && _same_bytes(b, name, var.name, len)
                    var.times += 1
                    return var
                end
                vi = var.hash_next
            end
        else
            for v in vt.var_buffer
                if len == v.namelen && _same_bytes(b, name, v.name, len)
                    v.times += 1
                    return v
                end
            end
        end
    end
    nv = length(vt.var_buffer)
    var = if isempty(vt.var_free)
        variable(save_var_name(name, len, rd), len, 0, 1, 0, consVarInfo(nv), false)
    else                                            # a kept record: every field is written
        v = pop!(vt.var_free)
        v.name = save_var_name(name, len, rd, v.name)
        v.namelen = len
        v.variable = 0
        v.times = 1
        v.hash_next = 0
        v.signature = consVarInfo(nv)
        v.labeled = false
        v
    end
    push!(vt.var_buffer, var)
    nv >= 16 && hashVariable(var, rd)
    return var
end

# Are the `len` bytes at index `i` of `b` those of `name` (upstream's strncmp)?
function _same_bytes(b::AbstractVector{UInt8}, i::Int, name::Vector{UInt8}, len::Int)::Bool
    for k in 1:len
        _byte(b, i + k - 1) == Int(name[k]) || return false
    end
    return true
end


# ── the tokeniser (pl-read.c) ───────────────────────────────────────────────────────────────────

# The atom whose text is `str` (upstream's `textToAtom`). An atom is a Julia `Symbol` in the term
# interface, which cannot hold the character 0; upstream's atoms can (`'a\0\b'` reads as `[97,0,98]`
# in swipl 10.1.20): the character 0 is written `C0 80` in the `Symbol` (NUL-ATOM-1) and decoded by
# `sym_text` / `sym_first_byte`, so the atom reads back as its text. This is the funnel of every
# text-to-atom conversion.
function _atom_from_text(::Type{T}, str::String)::T where {T}
    # DIVERGES (representation, Julia forces it: `Symbol("a\0b")` throws): the `Symbol` carries the
    # character 0 as `C0 80` (term_interface.jl `_sym_encode_text`); invisible at Prolog level, row
    # test/core_text/test_atom_nul_swipl.jl. The path to close: a term type whose atom value is not a
    # `Symbol` (phase 2).
    return mk_sym(T, _sym_of_text(str))
end

# The atom whose text is the `len` UTF-8 bytes at index `s` of `b` (upstream's `textToAtom`), for a letter or symbol token. It is interned
# from the buffer itself, so an atom that exists costs no allocation, as upstream's `lookupAtom` of the token. Such a token holds no
# character 0 (the buffer's 0 ends it), so `_sym_of_text`'s escape has nothing to do (`jl_symbol_n` throws on a 0).
function _text_atom(::Type{T}, b::Vector{UInt8}, s::Int, len::Int)::T where {T}
    checkbounds(b, s:(s + len - 1))
    GC.@preserve b return mk_sym(
        T, ccall(:jl_symbol_n, Ref{Symbol}, (Ptr{UInt8}, Int), pointer(b, s), len)
    )
end

# A String of a copy of `bytes`, which stay the caller's: one allocation.
_bytes_string(bytes::Vector{UInt8})::String = String(view(bytes, 1:length(bytes)))

# The names of the atoms of the characters 1 to 127 (a tuple: it cannot change).
const _ASCII_SYMBOLS = ntuple(i -> Symbol(Char(i)), 127)

# The name of the atom of the one character `c` (upstream's `codeToAtom`'s table): no allocation for an ASCII one.
_code_symbol(c::Int)::Symbol = 1 <= c <= 127 ? _ASCII_SYMBOLS[c] : Symbol(Char(c))

# The text `bytes` (UTF-8) as the term `PL_unify_text` makes of it for `type`: a string, an atom,
# a list of codes or a list of one-character atoms.
function _text_term(gd::PL_global_data{T}, bytes::Vector{UInt8}, type::Symbol)::T where {T}
    str = _bytes_string(bytes)
    type === :string && return mk_gnd(T, str)
    type === :atom && return _atom_from_text(T, str)
    l = gd.atom_nil
    for ch in reverse(collect(str))
        e = type === :codes ? mk_gnd(T, Int(ch)) : _atom_from_text(T, string(ch))
        l = mk_expr(T, T[gd.atom_dot, e, l])
    end
    return l
end

# PORT: pl-read.c ptr_to_pos
"The character position of buffer index `p`, counted from the term's start (pl-read.c)."
function ptr_to_pos(p::Int, rd::read_data)::Int
    b = rd._rb.base
    if p < rd.posp                                  # (no caller passes upstream's NULL)
        rd.posp = rd.base
        rd.posi = 0
    end
    i = rd.posi
    s = rd.posp
    while s < p
        s = utf8_skip_char(b, s)
        i += 1
    end
    rd.posp = p
    rd.posi = i
    return i
end

# PORT: pl-read.c backskip_utf8
"The index of the character that ends just before index `s` (pl-read.c)."
function backskip_utf8(b::AbstractVector{UInt8}, s::Int)::Int
    s -= 1
    while ISUTF8_CB(_byte(b, s))
        s -= 1
    end
    return s
end

# PORT: pl-read.c blob_syntax_available
"Is `<type>(…)` claimable as a blob in the read module (pl-read.c)? Not when `<` is a prefix operator there: `<a>(f)` is then `>(<(a),f)`."
function blob_syntax_available(rd::read_data{T})::Bool where {T}
    gd = rd.gd
    ok, _, _ = currentOperator(gd, gd.modules[rd.module_], mk_sym(T, :<), OP_PREFIX)    # ATOM_smaller
    return !ok
end

# PORT: pl-read.c blob_name_char
"May `c` be part of the type name between the brackets of `<type>(…)` (pl-read.c)?"
blob_name_char(c::Int)::Bool =
    PlIdContW(c) || c == Int('-') || c == Int('.') || c == Int(':') || c == Int('$')

# PORT: pl-read.c scan_blob_name
# DIVERGES: returns `(position of the "(", the type name atom)` or `nothing`, where upstream returns
# the pointer and fills `name`; no atom lock (`PL_new_atom_mbchars`, `rd->locked`: no reference is taken). The caller
# records `rd->blob_start` (get_token).
"""
`in` is just after the `<`: when the text is `<name>(` return the position of `(` and the atom
`name`, else `nothing` (pl-read.c).
"""
function scan_blob_name(
    ::Type{T}, b::Vector{UInt8}, in::Int
)::Union{Nothing, Tuple{Int, T}} where {T}
    e = in
    while true
        next, c = utf8_get_char(b, e)
        c == Int('>') && break
        blob_name_char(c) || return nothing         # (also catches the end of the text)
        e = next
    end
    (e == in || _byte(b, e + 1) != Int('(')) && return nothing   # `<>`, or `>` not followed by `(`
    return (e + 1, _atom_from_text(T, String(b[in:(e - 1)])))
end


# PORT: pl-read.c atom_text_has_non_ascii
"Does the UTF-8 text of `len` bytes at index `s` of `b` carry any byte at or above 0x80? (pl-read.c)"
function atom_text_has_non_ascii(b::AbstractVector{UInt8}, s::Int, len::Int)::Bool
    for i in s:(s + len - 1)
        b[i] >= 0x80 && return true
    end
    return false
end

# PORT: pl-read.c atom_text_to_nfc
# SYNC: 11.1.0
# DIVERGES: the text is the argument and the answer, where upstream rewrites `txt`; the hook makes a new string, so there is no second call with
# memory of its own (`*mem`) for a normal form that is longer. The C hook refuses a text that is no UTF-8; the kernel's raises there,
# so the test comes first.
"The atom text `text` in NFC; `text` itself without a hook, when it is ASCII, or when it cannot be normalised (pl-read.c)."
function atom_text_to_nfc(gd::PL_global_data{T}, text::String)::String where {T}
    hook = gd.atoms.normalize_hook
    (hook === nothing || isascii(text) || !isvalid(text)) && return text
    return hook(text)::String
end

# PORT: pl-read.c atom_text_not_in_nfc
# SYNC: 10.1.21 f9fb44f91: with a hook every text with a non-ASCII byte is compared with its normal form, also one without a
# combining mark (U+0958, U+212B).
# DIVERGES: the database is an argument (`GD->atoms.normalize_hook` is `gd.atoms.normalize_hook`, `nothing` for NULL), and the hook
# takes the text and answers its normal form where upstream's rewrites a buffer in place and answers 0 for success (the kernel's
# cannot fail, so upstream's `!= 0` branch, pl-read.c:955-958, and the OOM answer, pl-read.c:952, have no code). Without a hook
# (none installed yet: the first `nfc` request installs it, `ensure_unicode_normalize_hook`) a combining mark (a code point at
# or above U+0300 with `wcwidth < 1`) answers "not in NFC", as the pin does (pl-read.c:964-968).
"Is the UTF-8 text of `len` bytes at index `s` of `b` definitely not in NFC? (pl-read.c)"
function atom_text_not_in_nfc(
    gd::PL_global_data{T}, b::AbstractVector{UInt8}, s::Int, len::Int
)::Bool where {T}
    atom_text_has_non_ascii(b, s, len) || return false

    hook = gd.atoms.normalize_hook
    if hook !== nothing                             # if ( GD->atoms.normalize_hook )
        str = String(b[s:(s + len - 1)])
        return (hook(str)::String) != str           # (size != len) || memcmp(buf, bytes, len) != 0
    end

    p = s
    e = s + len
    any_combining = false
    while p < e
        p, c = utf8_get_char(b, p)
        if c >= 0x300 && PL_wcwidth(c) < 1
            any_combining = true
            break
        end
    end
    # No precise hook available; treat the combining-mark presence as "not in NFC" (pl-read.c:964-968)
    return any_combining
end

# PORT: pl-read.c get_token
# DIVERGES: a string token's value is the term (`term_value`), where upstream holds a term
# reference; a variable token's is the variable's index. A blob (`<type>(…)`) is claimed only with the `blobs` read
# option and `rd.blob_start` is recorded. Since ENC1: the `charset` style check (`checkASCII`) and the
# `unicode_atoms` policies (accept, nfc, error, reject; the NFC normaliser is Julia's). The `quasi_quotations` flag is
# `truePrologFlag(rd.ld, PLFLAG_QUASI_QUOTES)` (since R2 F1a; ON, SWI-7's default, until then without the
# test): `{|` is TK_QQ_OPEN and `||` TK_QQ_BAR.
"""
The next token of the raw text (pl-read.c), or `nothing` after a syntax error (recorded inp `rd`).
`must_be_op`: an operator is expected here, so `-` before a digit is not a sign.
"""
function get_token(must_be_op::Bool, rd::read_data{T})::Union{Nothing, token{T}} where {T}
    tok = rd.token
    if rd._unget
        rd._unget = false
        return tok
    end
    b = rd._rb.base
    rd.here = skipSpaces(b, rd.here)
    start = rd.token_start = rd.here
    tok.start = rd.start_of_term.position.charno + ptr_to_pos(rd.token_start, rd)
    rd.here, c = utf8_get_char(b, rd.here)
    if is_bidi_override(c)
        bidi_override_error(c, rd)
        return nothing
    end
    cls = -1                                        # the ASCII case to take
    if c >= 0x80
        cat = PlCatW(c)
        if cat == U_CAT_ID_START_VARIABLE
            cls = UC                                # goto upper
        elseif cat == U_CAT_ID_START_ATOM
            cls = LC                                # goto lower
        elseif cat == U_CAT_BRACKET
            close, is_open = pl_pair_lookup(c)
            if close != 0 && is_open                # '<open><close>' atom, like {}
                e = skipSpaces(b, rd.here)
                e2, c2 = utf8_get_char(b, e)
                if c2 == close
                    rd.here = e2                    # consume the close
                    buf = UInt8[]
                    utf8_put_char(buf, c)
                    utf8_put_char(buf, close)
                    tok.atom = _local_atom!(rd.ld, _atom_from_text(T, _bytes_string(buf))) # textToLocalAtom(&txt)
                    tok.type = _byte(b, rd.here) == Int('(') ? TK_FUNCTOR : TK_NAME
                    @goto out
                end
            end
            tok.character = c
            tok.type = TK_PUNCTUATION
            @goto out
        elseif cat == U_CAT_QUOTE
            mate, is_open = pl_pair_lookup(c)
            if mate != 0 && is_open
                read_unicode_quote_token(c, mate, rd) || return nothing
                @goto out
            end
            tok.character = c                       # Stray quote close at top level
            tok.type = TK_PUNCTUATION
            @goto out
        elseif cat == U_CAT_SOLO || cat == U_CAT_ID_CONTINUE_SOLO ||
            cat == U_CAT_PATTERN_SYNTAX
            cls = SO                                # goto case_solo
        else
            syntaxError("illegal_character", rd)
            return nothing
        end
    else
        cls = CharTypeA(c)
    end

    if cls == UC && rd.var_prefix != 0 && c != rd.var_prefix
        cls = LC                                    # goto lower
    end
    if cls == LC                                    # lower:
        rd.here = SkipAtomIdCont(b, rd.here, rd.ld)
        check_no_bidi_override(start, rd.here, rd) || return nothing
        @goto symbol
    elseif cls == UC                                # upper: variable:
        @label variable
        rd.here = SkipVarIdCont(b, rd.here)
        check_no_bidi_override(start, rd.here, rd) || return nothing
        if (rd.styleCheck & CHARSET_CHECK) != 0
            _check_name_ASCII(start, "variable", rd) ||
                return nothing
        end
        _byte(b, rd.here) == Int('(') && truePrologFlag(rd.ld, ALLOW_VARNAME_FUNCTOR) &&
            @goto functor
        if isAnonVarNameN(b, start, rd.here - start) && rd.variables == 0     # report them
            tok.type = _byte(b, rd.here) == Int('{') ? TK_VOID_DICT : TK_VOID
        else
            tok.variable = lookupVariable(start, rd.here - start, rd)
            tok.type = _byte(b, rd.here) == Int('{') ? TK_VCLASS_DICT : TK_VARIABLE
        end
        @goto out
    elseif cls == DI                                # case_digit:
        @label case_digit
        rc, e = str_number(rd.ld, b, backskip_utf8(b, rd.here), tok.number, rd.flags)
        if rc == NUM_OK
            rd.here = e                             # as upstream's `*end`, written only for a number
            tok.type = TK_NUMBER
            @goto out
        end
        numberError(rc, rd)
        return nothing
    elseif cls == SO                                # case_solo:
        tok.atom = mk_sym(T, _code_symbol(c))           # codeToAtom(c)
        tok.type = _byte(b, rd.here) == Int('(') ? TK_FUNCTOR : TK_NAME
        @goto out
    elseif cls == SY || (cls == BQ && (rd.flags & BQ_MASK) == 0)    # case_symbol:
        if c == rd.var_prefix                       # e.g., ?var
            _, c2 = utf8_get_char(b, rd.here)
            PlIdContW(c2) && @goto variable
        end
        if c == Int('<') && !must_be_op && rd.blobs !== :error && blob_syntax_available(rd)
            blob = scan_blob_name(T, b, rd.here)      # <type>(...): a blob
            if blob !== nothing
                rd.blob_start = start               # the text of a dead blob starts at the `<`
                rd.here = blob[1]                   # points at the `(`
                tok.atom = blob[2]
                tok.type = TK_BLOB
                @goto out
            end
        end
        rd.here = SkipSymbol(b, rd.here, rd)
        check_no_bidi_override(start, rd.here, rd) || return nothing
        if rd.here == start + 1
            if c == Int('-') && !must_be_op && isDigit(_byte(b, rd.here))    # -number
                @goto case_digit
            end
            if c == Int('.') && _byte(b, rd.here) != 0
                _, c2 = utf8_get_char(b, rd.here)
                if PlBlankW(c2)                     # .<blank>
                    tok.type = TK_FULLSTOP
                    @goto out
                end
            end
        end
        @goto symbol
    elseif cls == PU
        # (O_QUASIQUOTATIONS)
        if c == Int('{') && _byte(b, rd.here) == Int('|') &&
            truePrologFlag(rd.ld, PLFLAG_QUASI_QUOTES)
            rd.here += 1
            tok.type = TK_QQ_OPEN
            @goto out
        end
        if c == Int('{') || c == Int('[')           # FALLTHROUGH from '{'
            rd.here = skipSpaces(b, rd.here)
            if _byte(b, rd.here) == matchingBracket(c)
                rd.here += 1
                tok.atom = c == Int('{') ? mk_sym(T, Symbol("{}")) : rd.gd.atom_nil
                tok.type = _byte(b, rd.here) == Int('(') ? TK_FUNCTOR : TK_NAME
                @goto out
            end
        end
        # case '|', reached from '{' and '[' too (upstream's fallthrough)
        if (c == Int('{') || c == Int('[') || c == Int('|')) &&
            _byte(b, rd.here) == Int('|') && truePrologFlag(rd.ld, PLFLAG_QUASI_QUOTES)
            rd.here += 1
            tok.type = TK_QQ_BAR
            @goto out
        end
        tok.character = c
        tok.type = TK_PUNCTUATION
        @goto out
    elseif cls == SQ
        buf = empty!(rd.text)
        ok, e = get_string(rd.here - 1, rd.end_, buf, rd)
        ok || return nothing
        rd.here = e
        tok.atom = _local_atom!(rd.ld, _atom_from_text(T, _bytes_string(buf))) # textToLocalAtom(&txt)
        nx = _byte(b, rd.here)
        tok.type = if nx == Int('(')
            TK_FUNCTOR
        elseif nx == Int('{')
            TK_DICT
        else
            TK_QNAME
        end
        @goto out
    elseif cls == DQ
        buf = empty!(rd.text)
        ok, e = get_string(rd.here - 1, rd.end_, buf, rd)
        ok || return nothing
        rd.here = e
        type = if (rd.flags & DBLQ_STRING) != 0
            :string
        elseif (rd.flags & DBLQ_ATOM) != 0
            :atom
        elseif (rd.flags & DBLQ_CHARS) != 0
            :chars
        else
            :codes
        end
        tok.term_value = _text_term(rd.gd, buf, type)
        tok.type = TK_STRING
        @goto out
    elseif cls == BQ                                # case_bq: (BQ_MASK set)
        type = if (rd.flags & BQ_STRING) != 0
            :string
        elseif (rd.flags & BQ_CODES) != 0
            :codes
        else
            :chars
        end
        buf = empty!(rd.text)
        ok, e = get_string(rd.here - 1, rd.end_, buf, rd)
        ok || return nothing
        rd.here = e
        tok.term_value = _text_term(rd.gd, buf, type)
        tok.type = TK_STRING
        @goto out
    elseif cls == CT
        syntaxError("illegal_character", rd)
        return nothing
    end
    sysError(rd.gd, "read/1: tokeniser internal error")
    return nothing

    @label symbol
    if (rd.styleCheck & CHARSET_CHECK) != 0
        _check_name_ASCII(start, "atom", rd) || return nothing
    end

    @label functor                                  # functor: (lower)
    # switch (_PL_rd->unicode_atoms): NFC with `GD->atoms.normalize_hook` set normalises the text (pl-read.c:3812), NFC without keeps it
    nfc_hook = rd.unicode_atoms == S_UATOMS_NFC ? rd.gd.atoms.normalize_hook : nothing
    if nfc_hook !== nothing                         # GD->atoms.normalize_hook(start, &txt.length)
        nfc = atom_text_to_nfc(rd.gd, String(b[start:(rd.here - 1)]))
        tok.atom = _local_atom!(rd.ld, _atom_from_text(T, nfc))     # textToLocalAtom(&txt)
    else
        if rd.unicode_atoms == S_UATOMS_ERROR       # switch (_PL_rd->unicode_atoms); ACCEPT keeps the text
            if atom_text_not_in_nfc(rd.gd, b, start, rd.here - start)
                errorWarning("non_nfc_atom", nothing, rd)
                return nothing
            end
        elseif rd.unicode_atoms == S_UATOMS_REJECT
            if atom_text_has_non_ascii(b, start, rd.here - start)
                errorWarning("non_ascii_atom", nothing, rd)
                return nothing
            end
        end
        tok.atom = _local_atom!(rd.ld, _text_atom(T, b, start, rd.here - start))
    end
    nx = _byte(b, rd.here)
    tok.type = if nx == Int('(')
        TK_FUNCTOR
    elseif nx == Int('{')
        TK_DICT
    else
        TK_NAME
    end

    @label out
    tok.end_ = rd.start_of_term.position.charno + ptr_to_pos(rd.here, rd)
    return tok
end

# PORT: pl-read.c init_read_data
# DIVERGES: returns the read data, where upstream initialises a caller's struct; the module is
# `MODULE_parse` (the source module while loading, else the typein module; `read_clause` sets the source module: `set_module_read_data`).
"Fresh read data for reading from stream `inp` (pl-read.c)."
function init_read_data(
    gd::PL_global_data{T}, ld::PL_local_data{T}, inp::IOSTREAM
)::read_data{T} where {T}
    m = gd.modules[MODULE_parse(ld)]                # MODULE_parse
    spare = ld.spare_reads
    isempty(spare) ||
        return _reuse_read_data!(pop!(spare)::read_data{T}, gd, ld, inp, m)
    rd = read_data{T}(
        0, 0, 0, 0, token{T}(), false, RD_MAGIC,
        source_location{T}(nothing, IOPOS()), 0, 0,
        m.index, m.flags, m.var_prefix, ld.debugstatus_styleCheck,    # module, syntax flags, var_prefix, style
        truePrologFlag(ld, PLFLAG_CHARCONVERSION) ? gd.char_conversion_table : nothing,
        :error, false, PL_new_term_ref(ld),         # on_error, has_exception, exception
        0, 0, 0, 0, 0,                              # variables, varnames, singles, subtpos, comments
        0, 0, 0,                                    # quasi_quotations, qq, qq_tail
        false, false, inp.unicode_atoms, 0,          # cycles, dotlists, unicode_atoms, strictness
        nothing,                                    # locked
        :error, 0,                                  # blobs (RD_BLOB_ERROR), blob_start
        read_buffer(0, UInt8[], 0, 0, inp), var_table(), term_stack(), op_queues{T}(),
        pframe{T}[], 0, ct_request(nothing, 0, 0), cterm_state(), op_entry{T}(),
        op_entry{T}(),
        gd, ld, 0, UInt8[], UInt8[], UInt8[]
    )
    init_term_stack(rd)
    return rd
end

# ORIGINAL: `init_read_data` for a read data the engine kept (`free_read_data`): every field gets the value the constructor gives it, and the
# token, its number, the read buffer, the variable table, the term stack and the two queues are the ones of the read before. Upstream's
# read data is a struct on the C stack with inline buffers, so a read allocates none of them there.
function _reuse_read_data!(
    rd::read_data{T}, gd::PL_global_data{T}, ld::PL_local_data{T}, inp::IOSTREAM,
    m::module_t{T}
)::read_data{T} where {T}
    rd.here = rd.base = rd.end_ = rd.token_start = 0
    tok = rd.token
    tok.type = TK_NAME
    tok.start = tok.end_ = 0
    tok.number.type = V_INTEGER
    tok.number.i = 0
    tok.number.f = 0.0
    tok.character = 0
    rd._unget = false
    rd.magic = RD_MAGIC
    st = rd.start_of_term
    st.file = nothing
    sp = st.position
    sp.byteno = sp.charno = sp.lineno = sp.linepos = sp.esc_state = 0
    rd.posp = rd.posi = 0
    rd.module_ = m.index
    rd.flags = m.flags
    rd.var_prefix = m.var_prefix
    rd.styleCheck = ld.debugstatus_styleCheck
    rd.char_conversion_table =
        truePrologFlag(ld, PLFLAG_CHARCONVERSION) ? gd.char_conversion_table : nothing
    rd.on_error = :error
    rd.has_exception = false
    rd.exception = PL_new_term_ref(ld)
    rd.variables = rd.varnames = rd.singles = rd.subtpos = rd.comments = 0
    rd.quasi_quotations = rd.qq = rd.qq_tail = 0
    rd.cycles = rd.dotlists = false
    rd.unicode_atoms = inp.unicode_atoms
    rd.strictness = 0
    rd.locked = nothing
    rd.blobs = :error
    rd.blob_start = 0
    rd._rb.base = rd.fast
    rd._rb.size = length(rd.fast)
    rd._rb.here = rd._rb.end_ = 0
    rd._rb.stream = inp
    rd.gd = gd
    rd.qq_id = 0
    init_term_stack(rd)
    return rd
end

# A read data whose buffer grew past this many bytes is not kept: the term was large, and its buffers go back to the collector, as
# upstream frees what left the `fast` array. No vector of a read data holds more entries than the buffer holds bytes.
const MAX_SPARE_BUFFER = 4096
# At most this many read data an engine keeps: reads nest (term_expansion, a quasi quotation, a read inside portray).
const MAX_SPARE_READS = 4

# A kept read data holds at most this many spare frames and operator records: a deeply nested term gives the rest back.
const MAX_SPARE_FRAMES = 32

# ORIGINAL: `discardSegStack`/`discardBuffer` for a pool of records that is kept.
function _shrink_spare!(v::Vector)::Nothing
    if length(v) > MAX_SPARE_FRAMES
        resize!(v, MAX_SPARE_FRAMES)
        sizehint!(v, MAX_SPARE_FRAMES)
    end
    return nothing
end

# PORT: pl-read.c free_read_data
# DIVERGES: nothing is freed (Julia's garbage collector); a read data of a small term is kept for the engine's next read
# (`ld.spare_reads`, `_reuse_read_data!`), and the buffers
# are put back to the state a second use starts from. One that is not kept has an empty read buffer of size 0
# (upstream frees `rdbase` unless it is the `fast` array), the variable table (`var_buffer`, `var_name_buffer`, the hash and its
# buckets), the two operator queues, and the term stack (upstream's `clear_term_stack`, here `init_term_stack`).
"Release the buffers of the read data `rd` once the read is done (pl-read.c)."
function free_read_data(rd::read_data)::Nothing
    rb = rd._rb
    spare = rd.ld.spare_reads
    # `magic` is 0 in a kept one, so a second free of the same read data does not keep it twice
    keep =
        rd.magic == RD_MAGIC && rb.size <= MAX_SPARE_BUFFER &&
        length(spare) < MAX_SPARE_READS
    keep && (rd.fast = rb.base)                     # a kept read data holds on to its buffer (`rb.fast`)
    rb.base = empty!(rd.nobase)                     # if( rdbase && rdbase != rb.fast ) PL_free(rdbase)
    rb.size = 0
    rb.here = 0
    rb.end_ = 0
    a = rd.locked
    if a !== nothing                                # if ( _PL_rd->locked ) PL_unregister_atom(_PL_rd->locked)
        rd.locked = nothing
        PL_unregister_atom(rd.ld, a)
    end
    vt = rd.vt
    append!(vt.var_free, vt.var_buffer)
    empty!(vt.var_buffer)                           # discardBuffer(&var_name_buffer), discardBuffer(&var_buffer)
    _shrink_spare!(vt.var_free)
    vt.var_hash_size = 0                            # if( var_hash_size ) PL_free(var_buckets)
    empty!(vt.var_buckets)
    empty!(rd.op.out_queue)                         # discardBuffer(&_PL_rd->op.out_queue)
    empty!(rd.op.side_queue)                        # discardBuffer(&_PL_rd->op.side_queue)
    _shrink_spare!(rd.op.side_free)
    _shrink_spare!(rd.frames)
    rd.nframes = 0
    if keep
        rd.magic = 0
        rd.token.atom = rd.token.term_value = nothing
        rd.token.variable = nothing
        push!(spare, rd)
    end
    init_term_stack(rd)                             # clear_term_stack(_PL_rd)
    _qq_unregister!(rd)                             # the read data is gone: so is its handle (`_QQ_LIVE`)
    return nothing
end


# ── the term stack (pl-read.c) ──────────────────────────────────────────────────────────────────

# PORT: pl-read.c init_term_stack
"Empty the term stack (pl-read.c)."
function init_term_stack(rd::read_data)::Nothing
    ts = rd.term_stack
    empty!(ts.terms)
    ts.allocated = 0
    ts.top = 0
    return nothing
end

# PORT: pl-read.c clear_term_stack
# DIVERGES: the counters are reset too: the entries' term references end with the buffer upstream, no entry is valid here either.
"Free the term stack's entries (pl-read.c)."
function clear_term_stack(rd::read_data)::Nothing
    ts = rd.term_stack
    empty!(ts.terms)
    ts.allocated = 0
    ts.top = 0
    return nothing
end

# PORT: pl-read.c alloc_term
"A new entry on top of the term stack: a term reference holding a variable (pl-read.c); or 0."
function alloc_term(rd::read_data)::term_t
    ts = rd.term_stack
    if ts.top < ts.allocated
        ts.top += 1
        t = ts.terms[ts.top]
        PL_put_variable(rd.ld, t)
    else
        t = PL_new_term_ref(rd.ld)
        push!(ts.terms, t)
        ts.allocated += 1
        ts.top = ts.allocated
    end
    return t
end

# PORT: pl-read.c term_av
# DIVERGES: the index into `terms` of entry `top + n` (`term_av(-1)`: the top entry), where upstream returns a pointer to it.
"The index of the term stack's entry `n` from the top: `term_av(-2)` for the top-most two terms (pl-read.c)."
term_av(n::Int, rd::read_data)::Int = rd.term_stack.top + n + 1

# PORT: pl-read.c truncate_term_stack
# DIVERGES: `top` is an entry's index (`term_av`), where upstream passes a pointer to it.
"Drop the term stack's entries from index `top` up (pl-read.c)."
function truncate_term_stack(top::Int, rd::read_data)::Nothing
    rd.term_stack.top = top - 1
    return nothing
end

# ORIGINAL: `printMessage(ATOM_warning, PL_TERM, makeErrorTerm(...))` of the reader's two warnings.
"Print the syntax error `id_str` at the last token as a warning (`printMessage`'s result)."
function _print_read_warning(id_str::String, rd::read_data)::Bool
    ex = _error_term_ref(id_str, rd)
    return printMessage(rd.ld, :warning, ex)
end

# ORIGINAL: the reader's call of `checkASCII` on the name from `start` to `rd.here`.
"`checkASCII` of the unquoted name read from index `start` (pl-read.c)."
function _check_name_ASCII(start::Int, type::String, rd::read_data)::Bool
    name = view(rd._rb.base, start:(rd.here - 1))
    all(<(0x80), name) && return true
    return checkASCII(rd.ld, name, type)
end

# PORT: pl-read.c setHandle as _setHandle!
# DIVERGES: the WORD of the term `w` is stored (an atom's, a tagged or a value-table word; no compound reaches it), always on the
# global side (`_word_of!`), never a side value of the local stack: `readValHandle!` copies the slot's word into a global cell.
"Make term reference `h` hold the term `w` (pl-read.c)."
function _setHandle!(h::term_t, w::T, rd::read_data{T})::Nothing where {T}
    _setHandle_w!(h, _word_of!(rd.ld, w), rd)
    return nothing
end

# PORT: pl-read.c setHandle as _setHandle_w!
"Make term reference `h` hold the word `w` (pl-read.c `setHandle(h, w)`)."
function _setHandle_w!(h::term_t, w::word, rd::read_data)::Nothing
    rd.ld.slots[h + 1] = w                          # *valTermRef(h) = w
    return nothing
end

# ── term building (pl-read.c) ───────────────────────────────────────────────────────────────────

# PORT: pl-read.c readValHandle
# SYNC: 10.1.21 25ebf765d
# DIVERGES: `argp` is a position of the global stack.
"Place the word of term reference `term` into global cell `argp`, a variable's as the variable, and clear `term` (pl-read.c)."
function readValHandle!(term::term_t, argp::Int, rd::read_data)::Nothing
    ld = rd.ld
    w = ld.slots[term + 1]                          # *valTermRef(term)
    var = varInfo(w, rd)
    if var !== nothing
        if var.variable == 0                        # new variable
            var.variable = PL_new_term_ref(ld)      # PL_new_term_ref_noshift()
            @assert var.variable != 0
            ld.gstack[argp] = word(0)               # setVar(*argp)
            ld.slots[var.variable + 1] = makeRefG(argp)   # *valTermRef(var->variable) = makeRefG(argp)
        else                                        # reference to existing var
            gen_assign(ld, argp, ld.slots[var.variable + 1])
        end
    else
        gen_assign(ld, argp, w)                     # plain value
    end
    ld.slots[term + 1] = word(0)                    # setVar(*valTermRef(term))
    return nothing
end

# PORT: pl-read.c readValHandleConst
# DIVERGES: returns the word, where upstream writes it to `*argp`.
"Take the constant term reference `term` holds (an atom, a small integer), and clear `term` (pl-read.c)."
function readValHandleConst!(term::term_t, rd::read_data)::word
    ld = rd.ld
    w = ld.slots[term + 1]
    @assert isConst(w)
    ld.slots[term + 1] = word(0)                    # setVar(*valTermRef(term))
    return w
end

# PORT: pl-read.c ensureSpaceForTermRefs
# DIVERGES: `n` counts positions (`ensureLocalSpace`), not bytes.
"Room for `n` more term references (pl-read.c)."
ensureSpaceForTermRefs(ld::PL_local_data, n::Int)::Bool = ensureLocalSpace(ld, n)

# ORIGINAL: the word of the term reference `term` for a place that is no global cell (another term reference): a variable of the term
# being read gets a cell of its own first, as `read_term` gives one to a single variable. The caller has asked for the cell's room.
"Take the word of term reference `term`, a variable's as the reference to its cell, and clear `term`."
function _ts_link_word!(term::term_t, rd::read_data)::word
    c = allocGlobalCells!(rd.ld, 1)
    readValHandle!(term, c, rd)
    w = rd.ld.gstack[c]
    return isVar(w) ? makeRefG(c) : w
end

# PORT: pl-read.c build_term
# `arity` 0 is SWI-7's `f()`, a compound with no arguments. On the CELLS (L1e e6): laid out at gTop.
"Replace the top `arity` terms of the term stack by `atom` applied to them (pl-read.c)."
function build_term(atom::T, arity::Int, rd::read_data{T})::Bool where {T}
    ld = rd.ld
    functor = lookupVolatileFunctor(ld, _atom_word!(ld, atom), arity)     # SYNC: 10.1.21
    (
        ensureGlobalSpace(ld, arity + 1, ALLOW_GC | ALLOW_SHIFT, :build_term) &&  # G1-GC safe point: build_term
        ensureSpaceForTermRefs(ld, arity)
    ) || return false
    argp = _alloc_compound!(ld, functor, arity)     # argp = gTop; gTop += 1+arity; *argp++ = functor
    w = consPtr(argp, TAG_COMPOUND | STG_GLOBAL)
    if arity > 0
        terms = rd.term_stack.terms
        argv = term_av(-arity, rd)
        for k in 0:(arity - 1)
            readValHandle!(terms[argv + k], argp + 1 + k, rd)
        end
        _setHandle_w!(terms[argv], w, rd)
        truncate_term_stack(argv + 1, rd)
    else
        t = alloc_term(rd)
        _setHandle_w!(t, w, rd)
    end
    return true
end

# PORT: pl-read.c build_labeled_subterm
# DIVERGES (forced): the value of the pair may be a variable of the term being read, whose word is no term outside the reader: it gets
# its cell first (`_ts_link_word!`), where upstream unifies the word or places it in a local cell. The result is `-1` (no label), `0`
# (false: the error is raised) or `1`.
"Build a term from `X{= : Value}` (pl-read.c): the variable `X` labels `Value`; -1 when the pairs are no label."
function build_labeled_subterm(pairs::Int, rd::read_data{T})::Int where {T}
    ld = rd.ld
    terms = rd.term_stack.terms
    if pairs == 1
        argv = term_av(-3, rd)

        if ld.slots[terms[argv + 1] + 1] == _atom_word!(ld, mk_sym(T, Symbol("=")))   # *valTermRef(argv[1]) == ATOM_equals
            w = ld.slots[terms[argv] + 1]
            var = varInfo(w, rd)

            (
                ensureGlobalSpace(ld, 1, ALLOW_GC | ALLOW_SHIFT, :build_labeled_subterm) &&  # G1-GC safe point: build_labeled_subterm
                ensureSpaceForTermRefs(ld, 1)
            ) || return 0

            if var === nothing                      # `_`
                _setHandle_w!(terms[argv], _ts_link_word!(terms[argv + 2], rd), rd)   # readValHandle(argv[2], valTermRef(argv[0]))
            else
                if var.variable != 0
                    if PL_is_attvar(ld, var.variable)
                        return Int(_raise_error_term("label_on_attvar", rd))
                    end
                    if var.labeled
                        return Int(_raise_error_term("duplicate_label_value", rd))
                    end
                    _setHandle_w!(terms[argv + 2], _ts_link_word!(terms[argv + 2], rd), rd)
                    PL_unify(ld, var.variable, terms[argv + 2]) || return 0
                else
                    var.variable = PL_new_term_ref(ld)
                    gvar = allocGlobalCells!(ld, 1)
                    readValHandle!(terms[argv + 2], gvar, rd)
                    _setHandle_w!(var.variable, makeRefG(gvar), rd)
                end
                var.labeled = true
                _setHandle_w!(terms[argv], ld.slots[var.variable + 1], rd)
            end

            truncate_term_stack(argv + 1, rd)
            return 1
        end
    end

    return -1
end

# PORT: pl-read.c build_attvar
# DIVERGES: a global position for upstream's `Word`. Reached only when the module's var_tag flag is `attvar` (rows rm10-rm23 of
# test_read_dict_swipl.jl), which `setVarTagFlag` (src/os/pl-prologflag.jl) sets.
"Build an attributed variable from the data collected for a dict whose tag is a variable (pl-read.c)."
function build_attvar(pairs::Int, rd::read_data{T})::Bool where {T}
    ld = rd.ld
    terms = rd.term_stack.terms
    rc = build_labeled_subterm(pairs, rd)
    rc >= 0 && return rc != 0                       # X{= : Value} or error

    pairs == 0 && return true                       # X{}: The variable is already at argv[0]

    arity = pairs * 2 + 1
    argv = term_av(-arity, rd)
    w = ld.slots[terms[argv] + 1]
    var = varInfo(w, rd)

    # put_attr() needs max 5 cells global and 2 trail; first needs 2 more; also the variable itself and a cell for the value
    # ensureStackSpace(1+2+pairs*6, pairs*2): its global half (the trail grows on demand)
    (
        ensureGlobalSpace(ld, 1 + 2 + pairs * 6, ALLOW_GC, :build_attvar) &&  # G1-GC safe point: build_attvar
        ensureSpaceForTermRefs(ld, 2 + arity)
    ) || return false

    if var !== nothing
        if var.variable != 0
            if var.labeled
                return _raise_error_term("attvar_on_label", rd)
            end
            attvar_term = var.variable
        else
            attvar_term = PL_new_term_ref(ld)
            attvar = alloc_attvar(ld)
            ld.slots[attvar_term + 1] = makeRefG(attvar)
            var.variable = attvar_term
        end
    else                                            # `_`
        attvar_term = PL_new_term_ref(ld)
        attvar = alloc_attvar(ld)
        ld.slots[attvar_term + 1] = makeRefG(attvar)
    end

    atom_equals = _atom_word!(ld, mk_sym(T, Symbol("=")))
    for i in 0:(pairs - 1)
        name = readValHandleConst!(terms[argv + 1 + 2 * i], rd)    # readValHandleConst(argv[i*2+1], &name)
        value = allocGlobalCells!(ld, 1)
        readValHandle!(terms[argv + 2 + 2 * i], value, rd)

        if name == atom_equals
            return _raise_error_term("label_on_attvar", rd)
        else
            _, _, av = _deref_loc(ld, -(attvar_term + 1))
            found, vp = find_attr(ld, av, name)
            if found
                if compareStandard_cells(ld, value, vp, true) != CMP_EQUAL
                    ld.exception_term != 0 && return false
                    return _raise_error_term("duplicate_attribute", rd)
                end
            end

            ok = put_attr(ld, av, name, _deref_loc(ld, value))
            @assert ok
        end
    end

    _setHandle_w!(terms[argv], ld.slots[attvar_term + 1], rd)
    truncate_term_stack(argv + 1, rd)
    return true
end

# PORT: pl-read.c build_dict
# DIVERGES: the data is the term stack: `tag, key1, value1, ...` from `term_av(-arity)`; `indexes` is a vector (no `index_buf`), holding pair indexes from 0.
"Build a dict from the `pairs` pairs and the tag on the term stack, and push it back (pl-read.c)."
function build_dict(pairs::Int, rd::read_data{T})::Bool where {T}
    ld = rd.ld
    terms = rd.term_stack.terms
    arity = pairs * 2 + 1
    argv = term_av(-arity, rd)
    tag = word(0)

    vartag = rd.flags & VARTAG_MASK
    if vartag != 0
        w = ld.slots[terms[argv] + 1]
        if isVar(w) || varInfo(w, rd) !== nothing   # anonymous (_), or a variable
            if vartag == VARTAG_ERROR
                return _raise_error_term("var_tag", rd)
            elseif vartag == VARTAG_ATTVAR
                return build_attvar(pairs, rd)
            end
            if vartag == VARTAG_WARNING
                _print_read_warning("warning_var_tag", rd) || return false
            end
            # VARTAG_WARNING falls through to VARTAG_DYNDICT
            _atom_word!(ld, mk_sym(T, Symbol("#")))     # records the symbol of `dyndict` (text `#`) for readers
            tag = ATOM_dyndict
        end
    end

    indexes = collect(0:(pairs - 1))
    dupl = dict_order_term_refs(ld, terms, argv + 1, indexes, pairs)
    if dupl != 0
        kw = ld.slots[terms[argv + 1 + indexes[dupl + 1] * 2] + 1]
        key = isAtomW(kw) ? _atom_value(ld, kw) : _value_term(ld, kw)
        return errorWarningA1(
            "duplicate_key", nothing, mk_expr(T, T[mk_sym(T, :duplicate_key), key]), rd
        )
    end

    (
        ensureGlobalSpace(ld, pairs * 2 + 2, ALLOW_GC | ALLOW_SHIFT, :build_dict) &&  # G1-GC safe point: build_dict
        ensureSpaceForTermRefs(ld, arity)
    ) || return false
    argp = _alloc_compound!(ld, dict_functor(ld, pairs), arity)    # argp = gTop; *argp++ = dict_functor(pairs)
    w = consPtr(argp, TAG_COMPOUND | STG_GLOBAL)
    if tag != 0
        ld.gstack[argp + 1] = tag
    else
        readValHandle!(terms[argv], argp + 1, rd)          # the tag
    end

    for i in 0:(pairs - 1)
        p = indexes[i + 1]
        readValHandle!(terms[argv + p * 2 + 2], argp + 2 + 2 * i, rd)  # value
        readValHandle!(terms[argv + p * 2 + 1], argp + 3 + 2 * i, rd)  # key
    end

    _setHandle_w!(terms[argv], w, rd)
    truncate_term_stack(argv + 1, rd)
    return true
end

# ── the operator queues (pl-read.c) ─────────────────────────────────────────────────────────────

# PORT: pl-read.c queue_side_op
# DIVERGES: a copy of `new` is pushed, as upstream copies the struct.
"Push the operator `new` on the side queue (pl-read.c)."
function queue_side_op(new::op_entry{T}, rd::read_data{T})::Nothing where {T}
    free = rd.op.side_free
    e = isempty(free) ? op_entry{T}() : pop!(free)
    push!(rd.op.side_queue, copy_op_entry!(e, new))
    return nothing
end

# PORT: pl-read.c side_op
"The side queue's entry `i`, counted from 0 (pl-read.c)."
side_op(i::Int, rd::read_data{T}) where {T} = rd.op.side_queue[i + 1]

# PORT: pl-read.c pop_side_op
"Pop the side queue's top entry (pl-read.c)."
function pop_side_op(rd::read_data)::Nothing
    push!(rd.op.side_free, pop!(rd.op.side_queue))
    return nothing
end

# PORT: pl-read.c side_p0
"The index of the side queue's top entry, counted from 0 (pl-read.c): -1 when it is empty."
side_p0(rd::read_data)::Int = length(rd.op.side_queue) - 1

# PORT: pl-read.c queue_out_op
"Push an operand of priority `pri` and term position `tpos` (0: none) on the out queue (pl-read.c)."
function queue_out_op(pri::Int, tpos::term_t, rd::read_data)::Nothing
    push!(rd.op.out_queue, out_entry(tpos, pri))   # e.tpos = tpos; e.pri = pri
    return nothing
end

# PORT: pl-read.c out_op
# DIVERGES: the index of the entry `i` from the top (`out_op(-1)`: the top entry), where upstream
# returns a pointer.
"The index of the out queue's entry `i` from its top (pl-read.c)."
out_op(i::Int, rd::read_data)::Int = length(rd.op.out_queue) + i + 1

# PORT: pl-read.c pop_out_op
"Pop the out queue's top entry (pl-read.c)."
function pop_out_op(rd::read_data)::Nothing
    pop!(rd.op.out_queue)
    return nothing
end

# ── term positions (pl-read.c), since LB1 ───────────────────────────────────────────────────────
# The position terms are built as upstream builds them: term references in the read's foreign frame
# (read_term's), bound as each token and construct is read, the end of a construct written into its
# term when the construct ends (`set_range_position`).

# ORIGINAL: `PL_unify_term(t, PL_FUNCTOR, F, …)` for the reader's position terms, typed (`PL_unify_term`,
# src/pl-fli.jl, takes tagged arguments of any type). Their arguments are integers (`PL_INT64`, `PL_INT`, `PL_SWORD`)
# followed by terms (`PL_TERM`): the compound is laid out on the
# cells as `PL_cons_functor` lays one — an integer's word as `_gnd_word!` makes it, a variable an
# unbound cell, a term linked from its reference (`_cell_link!`) — and unified with `t`.
"Unify term reference `t` with the position term `name(ints…, refs…)` (upstream's `PL_unify_term`)."
function _unify_position!(
    ld::PL_local_data{T}, t::term_t, name::Symbol, ints::NTuple{N, Int64},
    refs::NTuple{M, term_t}
)::Bool where {T, N, M}
    r = PL_new_term_ref(ld)
    r == 0 && return false
    ensureGlobalSpace(ld, N + M + 1, ALLOW_GC, :unify_position) || return false   # PL_unify_functor: ensureGlobalSpace(needed, ALLOW_GC)   # G1-GC safe point: unify_position
    p = _alloc_compound!(ld, _err_functor(ld, name, N + M), N + M)   # its cells unbound
    for i in 1:N
        v = ints[i]
        ld.gstack[p + i] = _gnd_word!(ld, mk_gnd(T, v))     # PL_INT64, v
    end
    for j in 1:M
        _cell_link!(ld, p + N + j, refs[j] + 1)    # PL_TERM, refs[j]
    end
    ld.slots[r + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)
    return PL_unify(ld, t, r)
end

# ORIGINAL: `PL_unify_term`'s argument `PL_LIST, N, PL_TERM, a1, …` — a new term reference holding
# the list of the terms `refs` reference.
"A new term reference holding the list of the terms the references `refs` hold; 0 when there is no room for it."
function _position_list(ld::PL_local_data{T}, refs::NTuple{N, term_t})::term_t where {T, N}
    ensureGlobalSpace(ld, 3 * N, ALLOW_GC, :position_list) || return 0   # PL_unify_list: ensureGlobalSpace(3, ALLOW_GC), N times   # G1-GC safe point: position_list
    l = PL_new_term_ref(ld)
    l == 0 && return 0
    PL_put_nil(ld, l)
    for i in N:-1:1
        PL_cons_list(ld, l, refs[i], l) || return 0
    end
    return l
end

# PORT: pl-read.c get_int_arg
"Argument `n` (from 1) of the position term reference `t` holds, an integer (pl-read.c)."
function get_int_arg(ld::PL_local_data{T}, t::term_t, n::Int)::Int where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))              # Word p = valTermRef(t); deRef(p)
    @assert k == DU_WORD && _is_gcompound(w) "get_int_arg: no position term"
    return Int(valInt(ld.gstack[valPtr(w) + n]))    # valInt(argTerm(*p, n-1))
end

# PORT: pl-read.c opPos
# DIVERGES: `args` is the index of the operator's first operand on the out queue, where upstream
# passes a pointer to it; the local data is the read data's.
"""
The term position of the operator term `op` makes of its operands from index `args` of the out
queue (pl-read.c): `term_position(From, To, FFrom, FTo, ArgsPos)` in a new term reference; 0 when
`op` has none (positions are not asked for).
"""
function opPos(op::op_entry{T}, args::Int, rd::read_data{T})::term_t where {T}
    op.tpos == 0 && return 0
    ld = rd.ld
    q = rd.op.out_queue
    fs = get_int_arg(ld, op.tpos, 1)
    fe = get_int_arg(ld, op.tpos, 2)
    r = PL_new_term_ref(ld)
    r == 0 && return 0

    if op.kind == OP_INFIX
        s = get_int_arg(ld, q[args].tpos, 1)
        e = get_int_arg(ld, q[args + 1].tpos, 2)

        if !op.isblock
            l = _position_list(ld, (q[args].tpos, q[args + 1].tpos))
            l == 0 && return 0
            _unify_position!(ld, r, :term_position, (s, e, fs, fe), (l,)) || return 0
        else
            l = _position_list(ld, (op.tpos, q[args].tpos, q[args + 1].tpos))
            l == 0 && return 0
            _unify_position!(ld, r, :term_position, (s, e, 0, 0), (l,)) || return 0
        end
    else
        if op.kind == OP_PREFIX
            s = fs
            e = get_int_arg(ld, q[args].tpos, 2)
        else
            s = get_int_arg(ld, q[args].tpos, 1)
            e = fe
        end

        if !op.isblock
            l = _position_list(ld, (q[args].tpos,))
            l == 0 && return 0
            _unify_position!(ld, r, :term_position, (s, e, fs, fe), (l,)) || return 0
        else
            l = _position_list(ld, (op.tpos, q[args].tpos))
            l == 0 && return 0
            _unify_position!(ld, r, :term_position, (s, e, 0, 0), (l,)) || return 0
        end
    end

    return r
end

# PORT: pl-read.c op_name
"The name of the operator `e` (pl-read.c): its atom, or its block's name (`[...]`: `[]`)."
function op_name(e::op_entry{T}, rd::read_data{T})::T where {T}
    if !e.isterm
        a = e.atom
        a === nothing && error("read/1: an operator without a name")    # (never: name_token)
        return a
    end
    na = PL_get_name_arity(rd.ld, e.block)          # PL_get_name_arity(e->op.block, &name, NULL)
    na === nothing && return rd.gd.atom_nil         # assert(0), off in a release build: the block `[]` comes here
    sym_key(na[1]) == sym_key(rd.gd.atom_dot) && return rd.gd.atom_nil  # ATOM_dot
    return na[1]
end

# PORT: pl-read.c build_op_term
"Build the term of operator `op` from its operands on the term stack (pl-read.c)."
function build_op_term(op::op_entry{T}, rd::read_data{T})::Bool where {T}
    arity = op.kind == OP_INFIX ? 2 : 1
    PL_new_term_ref(rd.ld) == 0 && return false     # tmp
    e = out_op(-arity, rd)
    if !op.isblock
        build_term(op_name(op, rd), arity, rd) || return false
    else
        term = alloc_term(rd)
        av = term_av(-(arity + 1), rd)
        terms = rd.term_stack.terms
        for i in arity:-1:1
            terms[av + i] = terms[av + i - 1]
        end
        terms[av] = term
        PL_put_term(rd.ld, term, op.block)
        build_term(op_name(op, rd), arity + 1, rd) || return false
    end
    q = rd.op.out_queue
    tpos = q[e].tpos                                # (an entry is immutable: e->tpos kept…)
    if op.tpos != 0                                 # …unless op->tpos: e->tpos = opPos(op, e)
        tpos = opPos(op, e, rd)
        tpos == 0 && return false
    end
    q[e] = out_entry(tpos, op.op_pri)               # e->pri = op->op_pri
    resize!(q, e)                                   # out_queue.top = e+1
    return true
end

# ── the parser (pl-read.c) ──────────────────────────────────────────────────────────────────────

# PORT: pl-read.c CTR_SUB
"A construct's request to read the subterm in its `ct_request` (pl-read.c)."
const CTR_SUB = 2

# PORT: pl-read.c discard_pframe
# DIVERGES: there is no `unlock` flag and no atom lock (Julia's garbage collector). A compound frame drops its reference to
# the functor, the counterpart of upstream's `PL_unregister_atom(f->u.compound.functor)` (done only if `unlock`); a blob frame
# holds no atom here (its `blob_*` members are plain values), so `PF_BLOB` and every other kind do nothing, as upstream's `default`.
"Release what a frame still on the stack holds, as the read fails (pl-read.c)."
function discard_pframe(f::pframe)::Nothing
    if f.kind == PF_COMPOUND
        f.compound_functor = nothing                # PL_unregister_atom(f->u.compound.functor)
    end
    return nothing
end

# PORT: pl-read.c read_blob_arg
"Request a blob's next argument (pl-read.c): up to `,` or `)`, priority 999, no positions."
function read_blob_arg(f::pframe, req::ct_request)::Int
    req.stop = ",)"
    req.maxpri = 999
    req.positions = 0
    return CTR_SUB
end

# PORT: pl-read.c isOp
# DIVERGES: the module is the read data's index into `gd`'s table.
"Is `e`'s name an operator of `kind` (pl-read.c)? Then its type and priorities are set in `e`."
function isOp(e::op_entry{T}, kind::Int, rd::read_data{T})::Bool where {T}
    gd = rd.gd
    ok, type, pri16 = currentOperator(gd, gd.modules[rd.module_], op_name(e, rd), kind)
    ok || return false
    pri = Int(pri16)
    e.type = type
    e.kind = kind
    e.op_pri = pri

    if type == OP_FX
        e.left_pri = 0
        e.right_pri = pri - 1
    elseif type == OP_FY
        e.left_pri = 0
        e.right_pri = pri
    elseif type == OP_XF
        e.left_pri = pri - 1
        e.right_pri = 0
    elseif type == OP_YF
        e.left_pri = pri
        e.right_pri = 0
    elseif type == OP_XFX
        e.left_pri = pri - 1
        e.right_pri = pri - 1
    elseif type == OP_XFY
        e.left_pri = pri - 1
        e.right_pri = pri
    elseif type == OP_YFX
        e.left_pri = pri
        e.right_pri = pri - 1
    end
    return true
end

# PORT: pl-read.c PopOp as PopOp!
"Pop the side queue's top operator, which is this level's (pl-read.c `PopOp`)."
function PopOp!(cstate::cterm_state, rd::read_data)::Nothing
    pop_side_op(rd)
    cstate.side_n -= 1
    cstate.side_p -= 1
    return nothing
end

# PORT: pl-read.c modify_op
"""
Where two operands would follow each other, take the side queue's top operator as an atom
(a prefix one) or as a postfix one (an infix one that is also postfix) (pl-read.c).
"""
function modify_op(cstate::cterm_state, cpri::Int, rd::read_data{T})::Bool where {T}
    if cstate.side_n > 0 && cstate.rmo == 0 && cpri > side_op(cstate.side_p, rd).right_pri
        op = side_op(cstate.side_p, rd)
        if op.kind == OP_PREFIX
            cstate.rmo += 1
            tmp = alloc_term(rd)
            tmp == 0 && return false
            if op.isblock
                PL_put_term(rd.ld, tmp, op.block)
            else
                _setHandle!(tmp, op_name(op, rd), rd)   # PL_put_atom(tmp, op->op.atom)
            end
            queue_out_op(0, op.tpos, rd)
            cstate.out_n += 1
            PopOp!(cstate, rd)
        elseif op.kind == OP_INFIX && cstate.out_n > 0 && isOp(op, OP_POSTFIX, rd)
            cstate.rmo += 1
            build_op_term(op, rd) || return false
            PopOp!(cstate, rd)
        end
    end
    return true
end

# ORIGINAL: `strlen(stringAtom(a))` for the atom with the text `name`: the atom's stored text is ISO Latin-1, one byte a character, or,
# with a wider character, the `wchar_t`s, whose first zero byte ends the C string within the first character.
"The length upstream's `strlen` gives for the stored text of the atom `name`."
function _strlen_stringAtom(name::String)::Int
    n = 0
    if all(<=('\uff'), name)
        for c in name
            c == '\0' && break
            n += 1
        end
    else
        w = UInt32(first(name))
        while (w >> (8 * n)) & 0xff != 0
            n += 1
        end
    end
    return n
end

# PORT: pl-read.c bad_operator
# DIVERGES: `out` is the index of the operator's first operand on the out queue.
"Raise `operator_clash` at the operator `op` (pl-read.c); false, always."
function bad_operator(out::Int, op::op_entry{T}, rd::read_data{T})::Bool where {T}
    opname = sym_text(op_name(op, rd))              # stringOp(op)
    rd.token_start = op.token_start
    if op.kind == OP_INFIX
        if op.left_pri < rd.op.out_queue[out].pri
            # t = out[0].term
        else
            rd.token_start += _strlen_stringAtom(opname)    # t = out[1].term
        end
    elseif op.kind == OP_PREFIX
        rd.token_start += _strlen_stringAtom(opname)
    end
    return syntaxError("operator_clash", rd)
end

# PORT: pl-read.c can_reduce
"""
Can the operator `op` be reduced with its operands (pl-read.c): 1 if so, 0 if not, -1 for a
syntax error (`operator_clash`: it cannot, and the context `cpri` is the outermost one).
"""
function can_reduce(op::op_entry{T}, cpri::Int, out_n::Int, rd::read_data{T})::Int where {T}
    arity = op.kind == OP_INFIX ? 2 : 1
    e = out_op(-arity, rd)
    q = rd.op.out_queue
    rc = false
    if arity <= out_n
        if op.kind == OP_PREFIX
            rc = op.right_pri >= q[e].pri
        elseif op.kind == OP_POSTFIX
            rc = op.left_pri >= q[e].pri
        elseif op.kind == OP_INFIX
            rc = op.left_pri >= q[e].pri && op.right_pri >= q[e + 1].pri
        else
            @assert false "can_reduce: an operator of no kind"
            rc = false
        end
    else
        return 0
    end

    if rc == false && cpri == OP_MAXPRIORITY + 1
        bad_operator(e, op, rd)
        return -1
    end
    return rc ? 1 : 0
end

# PORT: pl-read.c must_reduce
"Must the side operator `sop` be reduced before `fop` takes its `side` (pl-read.c)?"
function must_reduce(sop::op_entry{T}, fop::op_entry{T}, side::reduce_side)::Bool where {T}
    cpri = side == REDUCE_LEFT ? fop.left_pri : fop.right_pri
    if cpri == sop.op_pri
        # Deal with `fy 2 yf`, `1 xfy 2 yfx 3`, etc.
        if (
            (sop.kind == OP_PREFIX || sop.kind == OP_INFIX) && sop.op_pri == sop.right_pri
        ) &&
            ((fop.kind == OP_POSTFIX || fop.kind == OP_INFIX) && fop.op_pri == fop.left_pri)
            return false
        end
    end
    return cpri >= sop.op_pri
end

# PORT: pl-read.c reduce_one_op
"Reduce the side queue's top operator if `op`'s `side` requires it (pl-read.c): 1, 0, or -1 on an error."
function reduce_one_op(
    cstate::cterm_state, op::op_entry{T}, side::reduce_side, rd::read_data{T}
)::Int where {T}
    cpri = side == REDUCE_LEFT ? op.left_pri : op.right_pri
    if cstate.out_n > 0 && cstate.side_n > 0
        sop = side_op(cstate.side_p, rd)
        if must_reduce(sop, op, side)
            rc = can_reduce(sop, cpri, cstate.out_n, rd)
            if rc > 0
                build_op_term(sop, rd) || return -1
                sop.kind == OP_INFIX && (cstate.out_n -= 1)
                PopOp!(cstate, rd)
            end
            return rc
        end
    end
    return 0
end

# PORT: pl-read.c reduce_op
"Reduce the side queue as far as the left side of `op` requires (pl-read.c); false on an error."
function reduce_op(
    cstate::cterm_state, op::op_entry{T}, rd::read_data{T}
)::Bool where {T}
    rc = reduce_one_op(cstate, op, REDUCE_LEFT, rd)
    while rc == 1
        rc = reduce_one_op(cstate, op, REDUCE_LEFT, rd)
    end
    return rc == 0                                  # false --> true, -1 --> false
end

# The atom value of a name token (upstream reads the union: never empty for these tokens).
function _token_atom(token::token{T})::T where {T}
    a = token.atom
    a === nothing && error("read/1: a name token without its atom")
    return a
end

# The variable record of a variable token (upstream reads the union: never empty for these tokens).
function _token_variable(token::token)::variable
    v = token.variable
    v === nothing && error("read/1: a variable token without its record")
    return v
end

# PORT: pl-read.c is_name_token
"""
May `token` be an operator's name (pl-read.c): 1 if so, 0 if not, -1 for a syntax error
(`cannot_start_term`, or `|` where an operand must come: `quoted_punctuation`).
"""
function is_name_token(token::token{T}, must_be_op::Bool, rd::read_data{T})::Int where {T}
    t = token.type
    if t == TK_NAME
        return 1
    elseif t == TK_QNAME
        # `unquoted_atom` reads module `user`'s var_prefix, not the read module's, and the flag allow_dot_in_atom
        return if rd.gd.options.traditional ||
            !unquoted_atom(
            _token_atom(token), MODULE_user(rd.gd).var_prefix,
            truePrologFlag(rd.ld, PLFLAG_DOT_IN_ATOM)
        )
            1
        else
            0
        end
    elseif t == TK_FUNCTOR || t == TK_DICT
        return must_be_op ? 1 : 0
    elseif t == TK_PUNCTUATION
        c = token.character
        if c == Int('[') || c == Int('{')
            return 1
        elseif c == Int('(')
            return 0
        elseif c == Int(')') || c == Int('}') || c == Int(']')
            errorWarning("cannot_start_term", nothing, rd)
            return -1
        elseif c == Int('|')
            if !must_be_op
                errorWarning("quoted_punctuation", nothing, rd)
                return -1
            end
            return 1
        end
        return 1
    end
    return 0
end

# PORT: pl-read.c name_token
"The atom a name token stands for (pl-read.c); `[` and `{` make `e` a block operator."
function name_token(
    token::token{T}, e::Union{Nothing, op_entry{T}}, rd::read_data{T}
)::T where {T}
    t = token.type
    if t == TK_PUNCTUATION
        c = token.character
        if c == Int('[')
            e !== nothing && (e.isblock = true)
            return rd.gd.atom_nil                   # ATOM_nil
        elseif c == Int('{')
            e !== nothing && (e.isblock = true)
            return mk_sym(T, Symbol("{}"))          # ATOM_curl
        end
        return mk_sym(T, _code_symbol(c))           # codeToAtom()
    elseif t == TK_FULLSTOP
        return mk_sym(T, Symbol("."))               # codeToAtom('.'): ATOM_dot can be [|]
    end
    return _token_atom(token)
end

# PORT: pl-read.c new_position
# SYNC: 11.1.0 9158cafe2
# DIVERGES: the functor is its name and arity, as `PL_unify_functor`'s; the answer is the compound's position on the global stack (argument
# `i` is the cell after it by `i`), 0 for upstream's NULL. The room is asked for here with `ALLOW_GC` (`PL_unify_functor` leaves the
# collection to its caller, docs/g1gc_safe_points.md).
"""
    new_position(ld, positions, name, arity) -> position or 0

Bind the variable `positions` to a new term `name/arity` and return where its arguments, all unbound, are; 0 if there is not enough
memory (pl-read.c). Filling the arguments directly is a lot cheaper than unifying with a term. This is safe because `positions` is
always a fresh variable: `complex_term` creates a new term reference for each token and unifies it with the caller's position term when
the level is done. The caller must fill the arguments before anything else can allocate on the global stack.
"""
function new_position(
    ld::PL_local_data{T}, positions::term_t, name::Symbol, arity::Int
)::Int where {T}
    ensureGlobalSpace(ld, 1 + arity, ALLOW_GC, :new_position) || return 0   # PL_unify_functor: ensureGlobalSpace(needed, ALLOW_GC)   # G1-GC safe point: new_position
    PL_unify_functor(ld, positions, mk_sym(T, name), arity) || return 0

    k, w, _ = _deref_loc(ld, -(positions + 1))      # p = valTermRef(positions); deRef(p)
    @assert k == DU_WORD && _is_gcompound(w) "new_position: no position term"

    return valPtr(w)                                # argTermP(*p, 0) - 1
end

# PORT: pl-read.c unify_range_position
# SYNC: 11.1.0 9158cafe2
# DIVERGES: the functor is its name, its arity 2.
"If `positions` is not 0, bind it to `name(start, end_)` (pl-read.c)."
function unify_range_position(
    ld::PL_local_data{T}, positions::term_t, name::Symbol, start::Int64, end_::Int64
)::Bool where {T}
    positions == 0 && return true
    argp = new_position(ld, positions, name, 2)
    argp == 0 && return false
    ld.gstack[argp + 1] = consInt(start)            # argp[0] = consInt(start)
    ld.gstack[argp + 2] = consInt(end_)             # argp[1] = consInt(end)

    return true
end

# PORT: pl-read.c unify_atomic_position
# SYNC: 11.1.0 9158cafe2
"Unify `positions` (0: none) with `From-To`, the character range of `token` (pl-read.c)."
function unify_atomic_position(
    ld::PL_local_data{T}, positions::term_t, token::token{T}
)::Bool where {T}
    return unify_range_position(ld, positions, :-, token.start, token.end_)    # FUNCTOR_minus2
end

# PORT: pl-read.c unify_string_position
# SYNC: 11.1.0 9158cafe2
"Unify `positions` (0: none) with `string_position(From, To)`, the range of `token` (pl-read.c)."
function unify_string_position(
    ld::PL_local_data{T}, positions::term_t, token::token{T}
)::Bool where {T}
    return unify_range_position(ld, positions, :string_position, token.start, token.end_)
end

# PORT: pl-read.c prepare_op
# DIVERGES: returns the result and the construct to read (`*kind`); no atom locks (`Unlock`: no
# atom GC).
"""
Take `token` as the name of the operator `in_op` (pl-read.c); a block operator (`[...]`, `{...}`)
starts reading its block: the construct to read is returned with the result. `pin` (0: none) gets
the operator's position.
"""
function prepare_op(
    in_op::op_entry{T}, token::token{T}, pin::term_t, rd::read_data{T}
)::Tuple{Int, pf_kind} where {T}
    in_op.isblock && return simple_term(token, pin, rd)
    return (unify_atomic_position(rd.ld, pin, token) ? 1 : 0, PF_NONE)    # *kind = PF_NONE
end

# PORT: pl-read.c finish_block_op
"Take the block just read off the term stack as the operator `in_op`'s name (pl-read.c)."
function finish_block_op(in_op::op_entry{T}, rd::read_data{T})::Nothing where {T}
    top = term_av(-1, rd)
    ld = rd.ld
    in_op.block = PL_new_term_ref(ld)
    in_op.isterm = true
    PL_put_term(ld, in_op.block, rd.term_stack.terms[top])
    truncate_term_stack(top, rd)
    return nothing
end

# PORT: pl-read.c stop_matches_codepoint
"Is `code` one of the characters of `stop` (pl-read.c)?"
function stop_matches_codepoint(stop::String, code::Int)::Bool
    for c in stop
        Int(c) == code && return true
    end
    return false
end

# ORIGINAL: `pushSegStack` on the read data's kept frame stack: the frame above the top, made on first use, with the members
# of its construct cleared. The caller sets the arguments and the queue state.
function push_pframe!(rd::read_data{T})::pframe{T} where {T}
    n = rd.nframes + 1
    n > length(rd.frames) && push!(rd.frames, pframe{T}())
    f = rd.frames[n]
    rd.nframes = n
    f.compound_pv = 0
    f.compound_functor = nothing
    f.compound_arity = 0
    f.blob_start = f.blob_argv0 = 0
    f.blob_name = nothing
    f.blob_pos_start = 0
    f.list_pv = f.list_tail = 0
    f.bracket_functor = nothing
    f.bracket_open = f.bracket_close = 0
    f.bracket_stop = ""
    f.dict_pv = 0
    f.dict_pairs = 0
    f.qq_result = f.qq_av = f.qq_pv = 0
    return f
end

# PORT: pl-read.c complex_term
# DIVERGES: the segstack is a vector of frames; returns upstream's codes as an Int — 1 (true) or
# 0 (false): no stack-overflow codes (`ensureGlobalSpace` raises the overflow itself);
# no atom locks to release (`discard_pframe`). A blob frame holds the members `blob_*`, which need no release.
"""
Read a term up to a character of `stop` (`nothing`: up to the full stop) with priority at most
`maxpri`, resolving its operators, and leave it on the term stack (pl-read.c); `positions` (0:
none) is unified with its subterm positions. A state machine: a construct (a compound, a list, a
bracketed term) suspends the level in a frame, so nesting costs no Julia stack. 1 on success, 0
with the syntax error in `rd` (or where `positions` does not unify).
"""
function complex_term(
    stop::Union{Nothing, String}, maxpri::Int, positions::term_t, rd::read_data{T}
)::Int where {T}
    # the read data's own records, as the C's are locals of one frame: `complex_term` does not nest on one read data
    rd.nframes = 0                                  # initSegStack(&stack, ...)
    req = rd.req
    pin = 0
    in_op = reset_op_entry!(rd.in_op)
    end_op = reset_op_entry!(rd.end_op)
    cstate = rd.cstate
    kind = PF_NONE
    after = AF_OPERAND
    red_op = -1                                     # postfix: side queue index
    red_side = REDUCE_LEFT
    rc = 0
    token = rd.token

    @label new_level                                # start reading a (sub) term
    if rd.strictness == 0
        maxpri = OP_MAXPRIORITY + 1
    end
    end_op.left_pri = maxpri
    cstate.out_n = 0
    cstate.side_n = 0
    cstate.side_p = side_p0(rd)
    cstate.rmo = 0
    in_op.left_pri = 0
    in_op.right_pri = 0

    @label next_token
    pin = positions != 0 ? PL_new_term_ref(rd.ld) : 0

    tk = get_token(cstate.rmo == 1, rd)
    tk === nothing && @goto failed
    token = tk

    if cstate.out_n != 0 || cstate.side_n != 0      # Check for end of term
        if token.type == TK_FULLSTOP
            stop === nothing && @goto level_done
        elseif token.type == TK_PUNCTUATION
            stop !== nothing && stop_matches_codepoint(stop, token.character) &&
                @goto level_done
        elseif token.type == TK_QQ_BAR
            stop !== nothing && first(stop) == '|' && @goto level_done
        end
    end

    rc = is_name_token(token, cstate.rmo == 1, rd)
    if rc == 1
        in_op.isblock = false
        in_op.isterm = false
        in_op.atom = name_token(token, in_op, rd)
        in_op.tpos = pin
        in_op.token_start = rd.token_start

        if cstate.rmo == 0 && isOp(in_op, OP_PREFIX, rd)
            rc, kind = prepare_op(in_op, token, pin, rd)
            rc != 1 && @goto failed_rc
            if kind != PF_NONE
                after = AF_PREFIX_OP
                @goto start_frame
            end
            @label prefix_op
            queue_side_op(in_op, rd)                # PushOp()
            cstate.side_n += 1
            cstate.side_p += 1
            @goto next_token
        end
        if isOp(in_op, OP_INFIX, rd)
            modify_op(cstate, in_op.left_pri, rd) || @goto failed
            if cstate.rmo == 1
                reduce_op(cstate, in_op, rd) || @goto failed
                cstate.rmo -= 1
                rc, kind = prepare_op(in_op, token, pin, rd)
                rc != 1 && @goto failed_rc
                if kind != PF_NONE
                    after = AF_INFIX_OP
                    @goto start_frame
                end
                @label infix_op
                queue_side_op(in_op, rd)            # PushOp()
                cstate.side_n += 1
                cstate.side_p += 1
                @goto next_token
            end
        end
        if isOp(in_op, OP_POSTFIX, rd)
            modify_op(cstate, in_op.left_pri, rd) || @goto failed
            if cstate.rmo == 1
                red_op = -1                         # index; the queue may be moved
                red_side = REDUCE_LEFT

                reduce_op(cstate, in_op, rd) || @goto failed

                if cstate.side_n > 0
                    prev = side_op(cstate.side_p, rd)
                    if prev.kind == OP_PREFIX || prev.kind == OP_INFIX
                        red_op = cstate.side_p
                        red_side = REDUCE_RIGHT
                    end
                end

                rc, kind = prepare_op(in_op, token, pin, rd)
                rc != 1 && @goto failed_rc
                if kind != PF_NONE
                    after = AF_POSTFIX_OP
                    @goto start_frame
                end
                @label postfix_op
                queue_side_op(in_op, rd)            # PushOp()
                cstate.side_n += 1
                cstate.side_p += 1
                if reduce_one_op(
                    cstate, red_op < 0 ? end_op : side_op(red_op, rd), red_side, rd
                ) == -1
                    @goto failed
                end
                @goto next_token
            end
        end
    elseif rc < 0
        @goto failed
    end

    if cstate.rmo == 1
        errorWarning("operator_expected", nothing, rd)      # ctSyntaxError()
        @goto failed
    end

    # Read `simple' term
    rc, kind = simple_term(token, pin, rd)
    rc != 1 && @goto failed_rc
    if kind != PF_NONE                              # a compound construct
        after = AF_OPERAND
        @goto start_frame
    end

    @label operand                                  # term is on the term stack
    if cstate.rmo != 0
        errorWarning("operator_expected", nothing, rd)      # ctSyntaxError()
        @goto failed
    end
    cstate.rmo += 1
    queue_out_op(0, pin, rd)
    cstate.out_n += 1
    @goto next_token

    @label start_frame                              # suspend and read `kind'
    f = push_pframe!(rd)                            # pushSegStack(&stack, ...)
    f.stop = stop
    f.positions = positions
    f.pin = pin
    copy_cterm_state!(f.cstate, cstate)
    copy_op_entry!(f.in_op, in_op)
    f.maxpri = maxpri
    f.red_op = red_op
    f.kind = kind
    f.after = after
    f.red_side = red_side
    rc = start_pframe(f, token, req, rd)
    rc == CTR_SUB && @goto sub_term
    rc != 1 && @goto failed_rc
    @goto frame_done

    @label sub_term                                 # read the subterm in `req'
    stop = req.stop
    maxpri = req.maxpri
    positions = req.positions
    @goto new_level

    @label frame_done                               # construct is on the term stack
    if rd.nframes == 0
        @assert false "complex_term: no frame to pop"
        @goto failed
    end
    frame = rd.frames[rd.nframes]                   # popSegStack(): the frame stays as it is until the next push
    rd.nframes -= 1
    stop = frame.stop
    maxpri = frame.maxpri
    positions = frame.positions
    pin = frame.pin
    copy_cterm_state!(cstate, frame.cstate)
    end_op.left_pri = maxpri

    frame.after == AF_OPERAND && @goto operand

    copy_op_entry!(in_op, frame.in_op)              # [..]/{..} used as operator
    finish_block_op(in_op, rd)
    frame.after == AF_PREFIX_OP && @goto prefix_op
    frame.after == AF_INFIX_OP && @goto infix_op
    red_op = frame.red_op
    red_side = frame.red_side
    @goto postfix_op

    @label level_done                               # complete the current level
    rd._unget = true                                # unget_token(): the full-stop or punctuation
    modify_op(cstate, maxpri, rd) || @goto failed
    reduce_op(cstate, end_op, rd) || @goto failed

    if cstate.out_n == 1 && cstate.side_n == 0      # simple term
        e = out_op(-1, rd)
        if positions != 0
            rc = PL_unify(rd.ld, positions, rd.op.out_queue[e].tpos) ? 1 : 0
            rc != 1 && @goto failed_rc
        end
        pop_out_op(rd)                              # PopOut()
        cstate.out_n -= 1
    elseif cstate.out_n == 0 && cstate.side_n == 1  # single operator
        op = side_op(cstate.side_p, rd)
        term = alloc_term(rd)
        if !op.isblock
            _setHandle!(term, op_name(op, rd), rd)  # PL_put_atom(term, op->op.atom)
        else
            PL_put_term(rd.ld, term, op.block)
        end

        if positions != 0
            rc = PL_unify(rd.ld, positions, op.tpos) ? 1 : 0
            rc != 1 && @goto failed_rc
        end

        PopOp!(cstate, rd)
    elseif cstate.side_n == 1 && !side_op(0, rd).isblock &&
        (
            sym_key(op_name(side_op(0, rd), rd)) == sym_key(mk_sym(T, Symbol(","))) ||
            sym_key(op_name(side_op(0, rd), rd)) == sym_key(mk_sym(T, Symbol(";")))
        )
        # (as upstream: the queue's entry 0, then this level's top for the error)
        rd.ld.exception_processing = true
        ex = mk_expr(
            T,
            T[mk_sym(T, :punct), op_name(side_op(cstate.side_p, rd), rd),
                name_token(token, nothing, rd)]
        )
        errorWarning("", ex, rd)
        @goto failed
    else
        errorWarning("operator_balance", nothing, rd)       # ctSyntaxError()
        @goto failed
    end

    # term is on the term stack
    rd.nframes == 0 && return 1                     # we completed the whole term

    rc = resume_pframe(rd.frames[rd.nframes], req, rd)
    rc == CTR_SUB && @goto sub_term
    rc != 1 && @goto failed_rc
    @goto frame_done

    @label failed
    rc = 0
    @label failed_rc
    while rd.nframes > 0                            # while( popSegStack(&stack, &frame, pframe) )
        discard_pframe(rd.frames[rd.nframes])
        rd.nframes -= 1
    end
    return rc
end

# PORT: pl-read.c set_range_position
"""
Write `start` and `end_` (each unless negative) into the first two arguments of the position term
`positions` holds (pl-read.c): a construct's end, known when it ends. In place, as upstream: the
arguments are the construct's own cells, unbound until then.
"""
function set_range_position(
    ld::PL_local_data{T}, positions::term_t, start::Int64, end_::Int64
)::Nothing where {T}
    k, w, _ = _deref_loc(ld, -(positions + 1))      # Word p = valTermRef(positions); deRef(p)
    @assert k == DU_WORD && _is_gcompound(w) "set_range_position: no position term"
    p = valPtr(w)                                   # p = argTermP(*p, 0): p + 1 is argument 1
    start >= 0 && (ld.gstack[p + 1] = consInt(start))      # p[0] = consInt(start)
    end_ >= 0 && (ld.gstack[p + 2] = consInt(end_))         # p[1] = consInt(end)
    return nothing
end

# PORT: pl-read.c end_range
# DIVERGES: the local data is an argument (upstream: `DECL_LD`).
"The end position `positions` holds, the second argument of its position term (pl-read.c)."
end_range(ld::PL_local_data, positions::term_t)::Int = get_int_arg(ld, positions, 2)   # valInt(argTerm(*p,1))

# ── the constructs: lists, brackets, compounds (pl-read.c) ──────────────────────────────────────

# PORT: pl-read.c read_list_elem
"Request a list element (pl-read.c); with positions, its position is the next of `P_LIST`."
function read_list_elem(f::pframe{T}, req::ct_request, rd::read_data{T})::Int where {T}
    pv = f.list_pv

    if pv != 0 && !PL_unify_list(rd.ld, pv + 1, pv, pv + 1)    # P_LIST, P_ELEM, P_LIST
        return 0
    end

    f.kind = PF_LIST_ELEM
    req.stop = ",|]"
    req.maxpri = 999
    req.positions = pv                              # P_ELEM
    return CTR_SUB
end

# PORT: pl-read.c read_list_start
# SYNC: 11.1.0 9158cafe2
"Start reading a list at its `[` (pl-read.c); with positions, `list_position(From, _, Elems, Tail)`."
function read_list_start(
    f::pframe{T}, token::token{T}, req::ct_request, rd::read_data{T}
)::Int where {T}
    ld = rd.ld
    tail = PL_new_term_ref(ld)
    tail == 0 && return 0
    if f.pin != 0
        pv = PL_new_term_refs(ld, 3)                # list_position(S,_E,Elems,Tail)
        pv == 0 && return 0
        argp = new_position(ld, f.pin, :list_position, 4)
        argp == 0 && return 0
        ld.gstack[argp + 1] = consInt(token.start)  # argp[0] = consInt(token->start)
        ld.slots[pv + 1 + 1] = makeRefG(argp + 3)   # setHandle(P_LIST, makeRefG(&argp[2]))
        ld.slots[pv + 2 + 1] = makeRefG(argp + 4)   # setHandle(P_TAIL, makeRefG(&argp[3]))
    else
        pv = 0
    end

    term = alloc_term(rd)
    PL_put_term(ld, tail, term) || return 0         # both references to one new global cell
    f.list_pv = pv
    f.list_tail = tail
    return read_list_elem(f, req, rd)
end

# PORT: pl-read.c read_list_resume_elem
# SYNC: 10.1.21 25ebf765d
"Take the element just read; then `]` ends the list, `|` requests its tail, `,` another element (pl-read.c)."
function read_list_resume_elem(
    f::pframe{T}, req::ct_request, rd::read_data{T}
)::Int where {T}
    ld = rd.ld
    (
        ensureSpaceForTermRefs(ld, 2) &&
        ensureGlobalSpace(ld, 3, ALLOW_GC, :read_list_resume_elem)  # G1-GC safe point: read_list_resume_elem
    ) || return 0
    argp = _alloc_compound!(ld, ld.functor_dot2, 2)     # argp = gTop; gTop += 3; *argp++ = FUNCTOR_dot2
    gen_assign(
        ld, unRef(ld.slots[f.list_tail + 1]), consPtr(argp, TAG_COMPOUND | STG_GLOBAL)
    )  # gen_assign(unRef(*valTermRef(tail)), …)
    tmp = term_av(-1, rd)
    readValHandle!(rd.term_stack.terms[tmp], argp + 1, rd)
    truncate_term_stack(tmp, rd)
    _setHandle_w!(f.list_tail, makeRefG(argp + 2), rd)

    tk = get_token(false, rd)
    tk === nothing && return 0

    pv = f.list_pv
    c = tk.character
    if c == Int(']')
        if pv != 0
            set_range_position(ld, f.pin, -1, tk.end_)
            (
                PL_unify_nil(ld, pv + 1) &&                         # P_LIST
                PL_unify_atom(ld, pv + 2, mk_sym(T, :none))         # P_TAIL, ATOM_none
            ) || return 0
        end
        return PL_unify_nil(ld, f.list_tail) ? 1 : 0
    elseif c == Int('|')
        f.kind = PF_LIST_TAIL
        req.stop = ",|]"
        req.maxpri = 999
        req.positions = pv != 0 ? pv + 2 : 0            # P_TAIL
        return CTR_SUB
    end
    return read_list_elem(f, req, rd)               # `,'
end

# PORT: pl-read.c read_list_resume_tail
"Take the tail just read and end the list at its `]` (pl-read.c): `,` or `|` there is `list_rest`."
function read_list_resume_tail(f::pframe{T}, rd::read_data{T})::Int where {T}
    tmp = term_av(-1, rd)
    readValHandle!(rd.term_stack.terms[tmp], unRef(rd.ld.slots[f.list_tail + 1]), rd)   # argp = unRef(*valTermRef(tail))
    truncate_term_stack(tmp, rd)
    tk = get_token(false, rd)                       # discard ']'
    tk === nothing && return 0
    if tk.character == Int(',') || tk.character == Int('|')
        return Int(syntaxError("list_rest", rd))
    end
    pv = f.list_pv
    if pv != 0
        set_range_position(rd.ld, f.pin, -1, tk.end_)
        PL_unify_nil(rd.ld, pv + 1) || return 0     # P_LIST
    end
    return 1
end

# PORT: pl-read.c read_bracket_start
# SYNC: 11.1.0 9158cafe2
"""
Start reading `(Term)`, `{Term}` or a Unicode bracket pair's `«Term»` (pl-read.c): with positions,
`parentheses_term_position(From, _, ArgPos)` or `brace_term_position(From, _, ArgPos)`.
"""
function read_bracket_start(
    f::pframe{T}, token::token{T}, req::ct_request, rd::read_data{T}
)::Int where {T}
    c = token.character
    fpos = :brace_term_position                     # FUNCTOR_brace_term_position3
    f.bracket_functor = nothing
    f.bracket_open = 0
    f.bracket_close = 0

    if c == Int('(')
        fpos = :parentheses_term_position           # FUNCTOR_parentheses_term_position3
        req.stop = ")"
    elseif c == Int('{')
        f.bracket_functor = mk_sym(T, Symbol("{}"))     # ATOM_curl
        req.stop = "}"
    else                                            # Unicode bracket/quote pair
        close, _ = pl_pair_lookup(c)
        close == 0 && return Int(syntaxError("illegal_character", rd))
        f.bracket_open = c
        f.bracket_close = close
        f.bracket_stop = string(Char(close))        # UTF-8 of the closing delimiter
        req.stop = f.bracket_stop
    end

    if f.pin != 0
        ld = rd.ld
        pa = PL_new_term_ref(ld)                    # fpos(S,_E,Arg)
        pa == 0 && return 0
        argp = new_position(ld, f.pin, fpos, 3)
        argp == 0 && return 0
        ld.gstack[argp + 1] = consInt(token.start)  # argp[0] = consInt(token->start)
        ld.slots[pa + 1] = makeRefG(argp + 3)       # setHandle(pa, makeRefG(&argp[2]))
    else
        pa = 0
    end

    req.maxpri = OP_MAXPRIORITY + 1
    req.positions = pa
    return CTR_SUB
end

# PORT: pl-read.c read_bracket_resume
"End a bracketed term at its close: `{Term}` is `'{}'(Term)`, `«Term»` is `'«»'(Term)` (pl-read.c)."
function read_bracket_resume(f::pframe{T}, rd::read_data{T})::Int where {T}
    tk = get_token(false, rd)                       # skip ')', '}' or the close
    tk === nothing && return 0
    f.pin != 0 && set_range_position(rd.ld, f.pin, -1, tk.end_)

    fn = f.bracket_functor
    fn !== nothing && return build_term(fn, 1, rd) ? 1 : 0     # {Term}

    if f.bracket_open != 0                          # «Term»
        functor = _atom_from_text(T, string(Char(f.bracket_open), Char(f.bracket_close)))
        return build_term(functor, 1, rd) ? 1 : 0
    end
    return 1                                        # (Term)
end

# PORT: pl-read.c read_compound_end
# DIVERGES: no atom locks (`unlock`).
"Build the compound read (pl-read.c); with positions, its end is `token`'s, its argument list closed."
function read_compound_end(f::pframe{T}, token::token{T}, rd::read_data{T})::Int where {T}
    pv = f.compound_pv
    if pv != 0
        set_range_position(rd.ld, f.pin, -1, token.end_)
        PL_unify_nil(rd.ld, pv + 1) || return 0     # P_ARG
    end

    functor = f.compound_functor
    functor === nothing && error("read/1: a compound without its name")
    if rd.dotlists && sym_key(functor) == sym_key(mk_sym(T, Symbol(".")))
        functor = rd.gd.atom_dot                    # ATOM_dot: the abstract cons name
    end
    return build_term(functor, f.compound_arity, rd) ? 1 : 0
end

# PORT: pl-read.c read_compound_arg
"Request a compound's argument (pl-read.c); with positions, its position is the next of `P_ARG`."
function read_compound_arg(f::pframe{T}, req::ct_request, rd::read_data{T})::Int where {T}
    pv = f.compound_pv

    if pv != 0 && !PL_unify_list(rd.ld, pv + 1, pv, pv + 1)    # P_ARG, P_HEAD, P_ARG
        return 0
    end

    req.stop = ",)"
    req.maxpri = 999
    req.positions = pv                              # P_HEAD
    return CTR_SUB
end

# PORT: pl-read.c read_compound_start
# SYNC: 11.1.0 9158cafe2
# DIVERGES: no atom locks (`unlock`, `rd->locked`).
"""
Start reading `f(…)` at its name: `f()` ends at once (pl-read.c). With positions,
`term_position(From, _, FFrom, FTo, ArgsPos)`.
"""
function read_compound_start(
    f::pframe{T}, token::token{T}, req::ct_request, rd::read_data{T}
)::Int where {T}
    if f.pin != 0
        ld = rd.ld
        pv = PL_new_term_refs(ld, 2)                # term_position(S,_E,FS,FE,Args)
        pv == 0 && return 0
        argp = new_position(ld, f.pin, :term_position, 5)
        argp == 0 && return 0
        ld.gstack[argp + 1] = consInt(token.start)  # argp[0] = consInt(token->start)
        ld.gstack[argp + 3] = consInt(token.start)  # argp[2] = consInt(token->start)
        ld.gstack[argp + 4] = consInt(token.end_)   # argp[3] = consInt(token->end)
        ld.slots[pv + 1 + 1] = makeRefG(argp + 5)   # setHandle(P_ARG, makeRefG(&argp[4]))
    else
        pv = 0
    end

    f.compound_pv = pv
    f.compound_functor = _token_atom(token)
    f.compound_arity = 0

    get_token(false, rd) === nothing && return 0    # gets '('
    tk = get_token(false, rd)                       # first token
    tk === nothing && return 0

    if tk.type == TK_PUNCTUATION && tk.character == Int(')')
        return read_compound_end(f, tk, rd)
    end

    rd._unget = true                                # unget_token()
    return read_compound_arg(f, req, rd)
end

# PORT: pl-read.c read_compound_resume
"Count the argument just read; then `)` ends the compound, `,` requests another (pl-read.c)."
function read_compound_resume(
    f::pframe{T}, req::ct_request, rd::read_data{T}
)::Int where {T}
    f.compound_arity += 1
    tk = get_token(false, rd)                       # `,' or `)'
    tk === nothing && return 0
    tk.character == Int(')') && return read_compound_end(f, tk, rd)
    return read_compound_arg(f, req, rd)
end

# <type>(Arg, ...) is read into a blob that has no foreign object behind it (pl-read.c): the arguments are
# read as ordinary terms and discarded, what is kept is the source text, so that writing the result
# reproduces the input. Parsing them locates the closing bracket (quotes, comments, nesting) and rejects
# text a blob's write callback never produced.

# PORT: pl-read.c read_blob_end
# SYNC: 11.1.0 9158cafe2
# DIVERGES: no lock on the type's name (`unlock`: a token's atom is a symbol here, which owns no reference); the text is the buffer's bytes from the `<` up
# to the position after the `)` (`rdhere - start`). With `blob(resolve)`, `newDeadBlob` asks `lookupLiveBlob` (src/pl-write.jl:
# the live blob that writes as the text) first and makes a dead blob when it finds none.
"Build the dead blob of the text read, replacing the arguments on the term stack (pl-read.c)."
function read_blob_end(f::pframe{T}, token::token{T}, rd::read_data{T})::Int where {T}
    name = f.blob_name
    name === nothing && error("read/1: a blob without its type name")
    ld = rd.ld
    rd.term_stack.top = f.blob_argv0                # discard the arguments

    t = alloc_term(rd)
    b = rd._rb.base
    len = rd.here - f.blob_start
    text = b[(f.blob_start):(rd.here - 1)]
    gd = rd.gd
    w = newDeadBlob(
        ld.atoms, _atom_word!(ld, name), text, len, rd.blobs === :resolve,
        (tn, tx, l) -> lookupLiveBlob(gd, ld, tn, tx, l)
    )
    _setHandle!(t, _blob_term!(ld.atoms, ld.atom_symbols, T, w), rd)   # PL_put_atom(t, blob)
    PL_unregister_atom(ld.atoms, w, ld)             # PL_unregister_atom(blob): the reference of newDeadBlob

    return unify_range_position(ld, f.pin, :-, f.blob_pos_start, token.end_) ? 1 : 0
end

# PORT: pl-read.c read_blob_start
# DIVERGES: no atom lock (`unlock`, `rd->locked`).
"Start reading `<type>(…)` at its name: `<type>()` ends at once (pl-read.c)."
function read_blob_start(
    f::pframe{T}, token::token{T}, req::ct_request, rd::read_data{T}
)::Int where {T}
    f.blob_start = rd.blob_start
    f.blob_name = _token_atom(token)
    f.blob_pos_start = token.start
    f.blob_argv0 = rd.term_stack.top

    get_token(false, rd) === nothing && return 0    # gets '('
    tk = get_token(false, rd)                       # first token
    tk === nothing && return 0

    if tk.type == TK_PUNCTUATION && tk.character == Int(')')
        return read_blob_end(f, tk, rd)
    end

    rd._unget = true                                # unget_token()
    return read_blob_arg(f, req)
end

# PORT: pl-read.c read_blob_resume
"After a blob's argument: `)` ends the blob, `,` requests another (pl-read.c)."
function read_blob_resume(f::pframe{T}, req::ct_request, rd::read_data{T})::Int where {T}
    tk = get_token(false, rd)                       # `,' or `)'
    tk === nothing && return 0
    tk.character == Int(')') && return read_blob_end(f, tk, rd)
    return read_blob_arg(f, req)
end

# PORT: pl-read.c is_key_token
# DIVERGES: a token's atom is a field (`atom`), where upstream reads the value union; see `_key_atom`.
"Can `token` be a dict key, or the `:` after it (pl-read.c): a name, a quoted name, a functor or dict name, or a punctuation character other than the paired brackets, `|` and `,`."
function is_key_token(token::token, rd::read_data)::Bool
    t = token.type
    if t == TK_NAME || t == TK_QNAME || t == TK_FUNCTOR || t == TK_DICT
        return true
    elseif t == TK_PUNCTUATION
        c = token.character
        return !(
            c == Int('[') || c == Int('{') || c == Int('(') || c == Int(')') ||
            c == Int('}') || c == Int(']') || c == Int('|') || c == Int(',')
        )
    end
    return false
end

# ORIGINAL: `token->value.atom` of a token `is_key_token` accepts. A punctuation token has no atom
# field here (upstream reads its character through the union): its atom is the character's, the
# atom upstream's `codeToAtom` makes.
function _key_atom(token::token{T})::T where {T}
    token.type == TK_PUNCTUATION && return mk_sym(T, Symbol(Char(token.character)))
    return _token_atom(token)
end

# read_dict_*() reads <class>{key:value, ...} into a dict as defined in pl-dict.c
# (pl-read.c; P_HEAD, P_ARG and P_VALUE are `pv`, `pv + 1` and `pv + 2`)

# PORT: pl-read.c read_dict_end
# DIVERGES: the errors of `build_dict` go through the read data (`errorWarning`), a representation-only
# difference accepted by D-0365 item 3. Run by the gate: test_read_dict_swipl.jl.
"End the dict at its `}`: close its key-value positions and build it (pl-read.c)."
function read_dict_end(f::pframe{T}, token::token{T}, rd::read_data{T})::Int where {T}
    pv = f.dict_pv

    if pv != 0
        set_range_position(rd.ld, f.pin, -1, token.end_)
        PL_unify_nil(rd.ld, pv + 1) || return 0     # P_ARG
    end

    return build_dict(f.dict_pairs, rd) ? 1 : 0
end

# PORT: pl-read.c read_dict_key
# DIVERGES: `get_token` returns the one shared token here as upstream does, so `key` and `sep` are the same
# object: its fields are read before `sep` is fetched (`kstart`, `kend`, as upstream); no atom locks. Run by the gate: test_read_dict_swipl.jl.
"""
Read `Key:` and request the value (pl-read.c). With positions, `key_value_position(From, _, SepFrom,
SepTo, Key, KStart-KEnd, ValuePos)` is the next element of `P_ARG`.
"""
function read_dict_key(f::pframe{T}, req::ct_request, rd::read_data{T})::Int where {T}
    ld = rd.ld
    pv = f.dict_pv

    if pv != 0 && !PL_unify_list(ld, pv + 1, pv, pv + 1)    # P_ARG, P_HEAD, P_ARG
        return 0
    end

    key = get_token(false, rd)
    key === nothing && return 0

    local key_term::term_t
    if is_key_token(key, rd)
        key_term = alloc_term(rd)
        _setHandle!(key_term, _key_atom(key), rd)   # PL_put_atom(key_term, key->value.atom)
    elseif key.type == TK_NUMBER
        n = key.number
        if n.type == V_INTEGER && valInt(consInt(n.i)) == n.i
            key_term = alloc_term(rd)
            _setHandle_w!(key_term, consInt(n.i), rd)   # PL_put_int64(key_term, n->value.i)
        else
            return Int(syntaxError("key_domain", rd))   # representation error?
        end
    else
        return Int(syntaxError("key_expected", rd))
    end

    kstart = key.start
    kend = key.end_
    sep = get_token(false, rd)
    sep === nothing && return 0

    if !is_key_token(sep, rd) || sym_key(_key_atom(sep)) != sym_key(mk_sym(T, :(:)))
        return Int(syntaxError("colon_expected", rd))
    end

    if pv != 0
        PL_put_variable(ld, pv + 2)                 # P_VALUE

        # key_value_position(start, end, sep-start, sep-end, key, key-pos, value-pos)
        # (laid out on the cells as `_unify_position!` does, for `PL_unify_term`)
        r = PL_new_term_ref(ld)
        r == 0 && return 0
        ensureGlobalSpace(ld, 8 + 3, ALLOW_GC, :read_dict_key) || return 0   # PL_unify_functor, for each compound   # G1-GC safe point: read_dict_key
        p = _alloc_compound!(ld, _err_functor(ld, :key_value_position, 7), 7)
        ld.gstack[p + 1] = _gnd_word!(ld, mk_gnd(T, kstart))        # PL_INT64, kstart: whole term
        # p + 2 stays unbound                                       # PL_VARIABLE
        ld.gstack[p + 3] = _gnd_word!(ld, mk_gnd(T, sep.start))     # PL_INT64, sep->start: `:` start
        ld.gstack[p + 4] = _gnd_word!(ld, mk_gnd(T, sep.end_))      # PL_INT64, sep->end: `:` end
        _cell_link!(ld, p + 5, key_term + 1)                        # PL_TERM, key_term
        q = _alloc_compound!(ld, _err_functor(ld, :-, 2), 2)        # PL_FUNCTOR, FUNCTOR_minus2
        ld.gstack[q + 1] = _gnd_word!(ld, mk_gnd(T, kstart))        # PL_INT64, kstart
        ld.gstack[q + 2] = _gnd_word!(ld, mk_gnd(T, kend))          # PL_INT64, kend
        ld.gstack[p + 6] = consPtr(q, TAG_COMPOUND | STG_GLOBAL)
        _cell_link!(ld, p + 7, pv + 2 + 1)                          # PL_TERM, P_VALUE
        ld.slots[r + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)
        PL_unify(ld, pv, r) || return 0             # P_HEAD
    end

    req.stop = ",}"
    req.maxpri = 999
    req.positions = pv != 0 ? pv + 2 : 0            # P_VALUE
    return CTR_SUB
end

# PORT: pl-read.c read_dict_start
# SYNC: 11.1.0 9158cafe2
# DIVERGES: no atom locks. Run by the gate: test_read_dict_swipl.jl.
"""
Start reading `Tag{…}` at its class token (pl-read.c): push the class, skip the `{`; `{}` ends at once.
With positions, `dict_position(From, _, ClassFrom, ClassTo, KeyValuePositions)`.
"""
function read_dict_start(
    f::pframe{T}, token::token{T}, req::ct_request, rd::read_data{T}
)::Int where {T}
    ld = rd.ld
    if f.pin != 0
        pv = PL_new_term_refs(ld, 3)                # dict_position(S,_E,TS,TE,KVs)
        pv == 0 && return 0
        argp = new_position(ld, f.pin, :dict_position, 5)
        argp == 0 && return 0
        ld.gstack[argp + 1] = consInt(token.start)  # argp[0] = consInt(token->start): whole term
        ld.gstack[argp + 3] = consInt(token.start)  # argp[2] = consInt(token->start): class position
        ld.gstack[argp + 4] = consInt(token.end_)   # argp[3] = consInt(token->end): key-value pairs
        ld.slots[pv + 1 + 1] = makeRefG(argp + 5)   # setHandle(P_ARG, makeRefG(&argp[4]))
    else
        pv = 0
    end

    # Push the class
    t = token.type
    if t == TK_DICT
        term = alloc_term(rd)
        _setHandle!(term, _token_atom(token), rd)   # PL_put_atom(term, token->value.atom)
    elseif t == TK_VCLASS_DICT
        term = alloc_term(rd)
        _setHandle_w!(term, _token_variable(token).signature, rd)
    elseif t == TK_VOID_DICT
        alloc_term(rd)
    end

    f.dict_pv = pv
    f.dict_pairs = 0

    tstart = get_token(false, rd)                   # Skip '{'
    tstart === nothing && return 0

    # process the key-values
    if tstart.type == TK_NAME &&
        sym_key(_token_atom(tstart)) == sym_key(mk_sym(T, Symbol("{}")))
        return read_dict_end(f, tstart, rd)
    end

    return read_dict_key(f, req, rd)
end

# PORT: pl-read.c read_dict_resume
"Count the pair just read; with positions, close its end; then `,` requests another key, `}` ends the dict (pl-read.c)."
function read_dict_resume(f::pframe{T}, req::ct_request, rd::read_data{T})::Int where {T}
    pv = f.dict_pv

    if pv != 0
        vend = end_range(rd.ld, pv + 2)             # P_VALUE
        set_range_position(rd.ld, pv, -1, vend)     # P_HEAD
    end

    f.dict_pairs += 1
    tk = get_token(false, rd)                       # `,' or `}'
    tk === nothing && return 0
    tk.character == Int(',') && return read_dict_key(f, req, rd)

    return read_dict_end(f, tk, rd)
end

# ── quasi-quotations (pl-read.c) ────────────────────────────────────────────────────────────────

# ORIGINAL: the read data that are live, by the handle `'$quasi_quotation'(Handle, Start, Length)` carries.
# Upstream hands Prolog the `ReadData` pointer (`PL_POINTER`) and `'$qq_open'/2` checks its `magic`; here the
# handle is the pointer integer of a number, which `'$qq_open'/2` looks up. The entry is removed with the read data
# (`_qq_unregister!`, from `free_read_data`, or from `read_term` when an exception of Julia leaves it), so a quotation
# kept after the read (the `quasi_quotations(QQ)` option) names no read context: `existence_error(read_context, …)`.
# (A module-level table, guarded by `_QQ_LOCK`: the read data's type is parametric in the term type, which no field of the
# database or the engine's data can name, and `Any` is not allowed in src: test_type_discipline.jl.)
const _QQ_LIVE = Dict{Int, read_data}()
const _QQ_LOCK = ReentrantLock()
const _QQ_NEXT = Ref(0)

# ORIGINAL: give `rd` its handle (once).
"The handle of the read data `rd` in `'\$quasi_quotation'/3`; made on the first call."
function _qq_register!(rd::read_data)::Int
    if rd.qq_id == 0
        lock(_QQ_LOCK) do
            _QQ_NEXT[] += 1
            rd.qq_id = _QQ_NEXT[]
            _QQ_LIVE[rd.qq_id] = rd
        end
    end
    return rd.qq_id
end

# ORIGINAL: the read data of the term type `T` that the handle `h` names, if it is still live.
"The live read data of term type `T` the handle `h` of `'\$quasi_quotation'/3` names, or `nothing` (see `_QQ_LIVE`)."
function _qq_lookup(::Type{T}, h::Int)::Union{Nothing, read_data{T}} where {T}
    rd = lock(() -> get(_QQ_LIVE, h, nothing), _QQ_LOCK)
    rd isa read_data{T} && return rd
    return nothing
end

# ORIGINAL: end the handle of `rd`, if it has one.
"Forget the handle of the read data `rd` (see `_QQ_LIVE`)."
function _qq_unregister!(rd::read_data)::Nothing
    if rd.qq_id != 0
        lock(() -> delete!(_QQ_LIVE, rd.qq_id), _QQ_LOCK)
        rd.qq_id = 0
    end
    return nothing
end

# ORIGINAL: `PL_put_term(t, entry)` of an entry of the term stack that may be a variable of the term being read: it gets its cell first
# (upstream copies its word, which is no term outside the reader).
"Make term reference `t` hold the term the term-stack entry `entry` holds; false when there is no room for a variable."
function _ts_put_term!(t::term_t, entry::term_t, rd::read_data)::Bool
    ld = rd.ld
    if isVarInfo(ld.slots[entry + 1])
        ensureGlobalSpace(ld, 1) || return false
        _setHandle_w!(entry, _ts_link_word!(entry, rd), rd)
    end
    return PL_put_term(ld, t, entry)
end

# PORT: pl-read.c get_quasi_quotation
# DIVERGES: the text starts at `rd.here` and `rd.here` moves behind the `|}`, where upstream passes `&rdhere`; the
# handle `'$quasi_quotation'(Handle, Start, Length)` carries the read data's `qq_id` (`_QQ_LIVE`). The `|` of the `|}` must be
# in the text: `{|S||}` has no end (row qh18 of test_quasi_quotation_swipl.jl).
"""
Unify `t` with the text of the quasi-quotation that starts at `rd.here` — up to the `|}` that ends it, which
`rd.here` moves behind (pl-read.c): the list of its character codes with the `quasi_quotations` option, else
`'\$quasi_quotation'(Handle, Start, Length)`. False, with `end_of_file_in_quasi_quotation`, if none ends it.
"""
function get_quasi_quotation(t::term_t, rd::read_data{T})::Bool where {T}
    ld = rd.ld
    b = rd._rb.base
    start = rd.here
    ein = rd.end_
    i = start + 1                                   # SYNC: 10.1.21: the `|` before `start` opens the text
    while i < ein                                   # SYNC: 11.1.3 1f6b38377: the `}` is in the clause
        if _byte(b, i) == Int('}') && _byte(b, i - 1) == Int('|')
            rd.here = i + 1                         # after }
            bar = i - 1                             # before |

            if rd.quasi_quotations != 0             # option; must return strings
                bytes = bar > start ? b[start:(bar - 1)] : UInt8[]
                txt = PL_chars_t(bytes, length(String(copy(bytes))), ENC_UTF8, false)
                return PL_unify_text(ld, t, 0, txt, PL_CODE_LIST)
            else
                return PL_unify_term(
                    rd.gd, ld, t,
                    PL_FUNCTOR, _err_functor(ld, Symbol("\$quasi_quotation"), 3),   # FUNCTOR_dquasi_quotation3
                    PL_POINTER, _qq_register!(rd),
                    PL_INTPTR, start - rd.base,
                    PL_INTPTR, bar - start
                )
            end
        end
        i += 1
    end

    return errorWarning("end_of_file_in_quasi_quotation", nothing, rd)
end

# PORT: pl-read.c is_quasi_quotation_syntax
# DIVERGES: the culprit of the error term is exported (`export_cells`), where upstream's term holds the reference.
"""
Is the term `type` reference `type` holds the name of a quasi-quotation syntax (pl-read.c)? With the
`quasi_quotations` option any callable term is; else the predicate `Name/4` visible in the term's module has
the `quasi_quotation_syntax` attribute. False, with `unknown_quasi_quotation_syntax(Type, Module)` or
`invalid_quasi_quotation_syntax(Type)` in `rd`, if not.
"""
function is_quasi_quotation_syntax(type::term_t, rd::read_data{T})::Bool where {T}
    ld = rd.ld
    gd = rd.gd
    plain = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, type, rd.module_, plain)
    ok || return false

    na = PL_get_name_arity(ld, plain)
    if na !== nothing
        name = na[1]
        if rd.quasi_quotations != 0
            return true
        else
            m = gd.modules[mi]
            proc = resolveProcedure(gd, name, 4, m)
            (proc.definition.flags & P_QUASI_QUOTATION_SYNTAX) != 0 && return true

            culprit = export_cells(ld, cell_export{T}(), -(type + 1))
            ex = mk_expr(T, T[mk_sym(T, :unknown_quasi_quotation_syntax), culprit, m.atom])
            return errorWarning("", ex, rd)
        end
    else
        culprit = export_cells(ld, cell_export{T}(), -(type + 1))
        ex = mk_expr(T, T[mk_sym(T, :invalid_quasi_quotation_syntax), culprit])
        return errorWarning("", ex, rd)
    end
end

# PORT: pl-read.c parse_quasi_quotations
# DIVERGES: the exception `'$parse_quasi_quotations'/2` raises is read through `callProlog`'s `ex` reference.
"""
Close the list of quasi-quotations read and, without the `quasi_quotations` option, call
`'\$parse_quasi_quotations'(List, Module)` in `system` (pl-read.c); with the option, unify the option's term
with `[]` when no quotation was read. False if the call fails or raises: the exception is in `rd`.
"""
function parse_quasi_quotations(rd::read_data{T})::Bool where {T}
    ld = rd.ld
    gd = rd.gd
    if rd.qq_tail != 0
        PL_unify_nil(ld, rd.qq_tail) || return false

        if rd.quasi_quotations == 0
            av = PL_new_term_refs(ld, 2)
            if av != 0 &&
                PL_put_term(ld, av, rd.qq) &&
                PL_put_atom(ld, av + 1, gd.modules[rd.module_].atom) &&
                PL_cons_functor_v(
                    ld, av, _err_functor(ld, Symbol("\$parse_quasi_quotations"), 2), av
                )
                ex = Ref(0)
                rc = callProlog(
                    gd, ld, MODULE_system(gd).index, av, PL_Q_CATCH_EXCEPTION, ex
                )
                rc && return true
                if ex[] != 0
                    PL_put_term(ld, rd.exception, ex[])
                    rd.has_exception = true
                end
            end
            return false
        else
            return true
        end
    elseif rd.quasi_quotations != 0                 # user option, but no quotes
        return PL_unify_nil(ld, rd.quasi_quotations)
    else
        return true
    end
end

# PORT: pl-read.c read_qq_start
# SYNC: 11.1.0 9158cafe2
"""
Start reading `{|Syntax||Quotation|}` at its `{|` token (pl-read.c): push the result's entry, make the list of
quotations if this is the first, and request the `Syntax` up to the `||`. With positions,
`quasi_quotation_position(From, To, SyntaxTerm, SyntaxPos, ContentPos)`.
"""
function read_qq_start(
    f::pframe{T}, token::token{T}, req::ct_request, rd::read_data{T}
)::Int where {T}
    ld = rd.ld
    result = alloc_term(rd)

    # prepare (if we are the first in term)
    if rd.varnames == 0
        rd.varnames = PL_new_term_ref(ld)
    end
    if rd.qq == 0
        if rd.quasi_quotations != 0
            rd.qq = rd.quasi_quotations
        else
            rd.qq = PL_new_term_ref(ld)
            rd.qq == 0 && return 0
        end

        rd.qq_tail = PL_copy_term_ref(ld, rd.qq)
        rd.qq_tail == 0 && return 0
    end

    # allocate for quasi_quotation/4
    av = PL_new_term_refs(ld, 4)
    av == 0 && return 0

    if f.pin != 0
        pv = PL_new_term_refs(ld, 3)                # quasi_quotation_position(S,_E,Type,TypePos,CPos)
        pv == 0 && return 0
        argp = new_position(ld, f.pin, :quasi_quotation_position, 5)
        argp == 0 && return 0
        ld.gstack[argp + 1] = consInt(token.start)  # argp[0] = consInt(token->start)
        ld.slots[pv + 1] = makeRefG(argp + 3)       # setHandle(pv+0, makeRefG(&argp[2]))
        ld.slots[pv + 1 + 1] = makeRefG(argp + 4)   # setHandle(pv+1, makeRefG(&argp[3]))
        ld.slots[pv + 2 + 1] = makeRefG(argp + 5)   # setHandle(pv+2, makeRefG(&argp[4]))
    else
        pv = 0
    end

    f.qq_result = result
    f.qq_av = av
    f.qq_pv = pv
    # push type
    req.stop = "|"
    req.maxpri = OP_MAXPRIORITY + 1
    req.positions = pv != 0 ? pv + 1 : 0

    return CTR_SUB
end

# PORT: pl-read.c read_qq_resume
# SYNC: 11.1.0 9158cafe2
"""
Continue `{|Syntax||Quotation|}` after its `Syntax` (pl-read.c): the `||`, the check of the syntax, the quotation's
text, and the `quasi_quotation(Syntax, Text, VarNames, Result)` added to the list of the term's quotations.
"""
function read_qq_resume(f::pframe{T}, rd::read_data{T})::Int where {T}
    ld = rd.ld
    av = f.qq_av
    pv = f.qq_pv

    token = get_token(false, rd)                    # get the '|'
    token === nothing && return 0
    if token.type != TK_QQ_BAR
        syntaxError("double_bar_expected", rd)
        return 0
    end

    argv = term_av(-1, rd)
    _ts_put_term!(av, rd.term_stack.terms[argv], rd) || return 0    # Arg 0: the type
    truncate_term_stack(argv, rd)
    is_quasi_quotation_syntax(av, rd) || return 0
    # Arg 1: the content
    get_quasi_quotation(av + 1, rd) || return 0

    if pv != 0
        qqend = rd.start_of_term.position.charno + ptr_to_pos(rd.here, rd)

        PL_unify(ld, pv, av) || return 0
        set_range_position(ld, f.pin, Int64(-1), Int64(qqend))
        unify_range_position(ld, pv + 2, :-, token.end_, Int64(qqend - 2)) || return 0  # end of | token, end minus "|}"
    end

    PL_put_term(ld, av + 2, rd.varnames)            # Arg 2: the var dictionary
    PL_unify(ld, av + 3, f.qq_result) || return 0   # Arg 3: the result

    PL_cons_functor_v(ld, av, _err_functor(ld, :quasi_quotation, 4), av) || return 0

    t = PL_new_term_ref(ld)
    (t != 0 && PL_unify_list(ld, rd.qq_tail, t, rd.qq_tail) && PL_unify(ld, t, av)) ||
        return 0

    return 1
end

# PORT: pl-read.c simple_term
# DIVERGES: returns the result and the construct to read (`*kind`); no atom locks.
"""
Read the term `token` starts, other than an operator expression (pl-read.c): an atomic term or a
variable is left on the term stack (construct `PF_NONE`), its position unified with `positions`
(0: none); a compound construct is returned for `complex_term` to read. `(0, …)` with the syntax
error in `rd`.
"""
function simple_term(
    token::token{T}, positions::term_t, rd::read_data{T}
)::Tuple{Int, pf_kind} where {T}
    ld = rd.ld
    t = token.type
    if t == TK_FULLSTOP
        return (Int(syntaxError("end_of_clause", rd)), PF_NONE)
    elseif t == TK_VOID
        alloc_term(rd)                              # nothing to do; term is already a variable
        return (unify_atomic_position(ld, positions, token) ? 1 : 0, PF_NONE)
    elseif t == TK_VARIABLE
        term = alloc_term(rd)
        _setHandle_w!(term, _token_variable(token).signature, rd)
        return (unify_atomic_position(ld, positions, token) ? 1 : 0, PF_NONE)
    elseif t == TK_NAME || t == TK_QNAME
        term = alloc_term(rd)
        _setHandle!(term, _token_atom(token), rd)   # PL_put_atom(term, token->value.atom)
        return (unify_atomic_position(ld, positions, token) ? 1 : 0, PF_NONE)
    elseif t == TK_NUMBER
        term = alloc_term(rd)
        _setHandle!(term, put_number(T, token.number), rd)  # _PL_put_number()
        clearNumber(token.number)
        return (unify_atomic_position(ld, positions, token) ? 1 : 0, PF_NONE)
    elseif t == TK_STRING
        term = alloc_term(rd)
        v = token.term_value
        v === nothing && error("read/1: a string token without its term")
        _setHandle!(term, v, rd)                    # PL_put_term(term, token->value.term)
        return (unify_string_position(ld, positions, token) ? 1 : 0, PF_NONE)
    elseif t == TK_FUNCTOR
        return (1, PF_COMPOUND)
    elseif t == TK_BLOB
        return (1, PF_BLOB)
    elseif t == TK_DICT || t == TK_VCLASS_DICT || t == TK_VOID_DICT
        return (1, PF_DICT)
    elseif t == TK_PUNCTUATION
        c = token.character
        if c == Int('(') || c == Int('{')
            return (1, PF_BRACKET)
        elseif c == Int('[')
            return (1, PF_LIST_ELEM)
        elseif c == Int(',')
            return (Int(errorWarning("quoted_punctuation", nothing, rd)), PF_NONE)
        end
        close, is_open = pl_pair_lookup(c)
        close != 0 && is_open && return (1, PF_BRACKET)
        term = alloc_term(rd)
        _setHandle!(term, mk_sym(T, _code_symbol(c)), rd)  # PL_put_atom(term, codeToAtom(c))
        return (unify_atomic_position(ld, positions, token) ? 1 : 0, PF_NONE)
    elseif t == TK_QQ_OPEN
        return (1, PF_QQ)
    elseif t == TK_QQ_BAR
        return (Int(syntaxError("double_bar_outside_quasiquotation", rd)), PF_NONE)
    end
    sysError(ld, "read/1: Illegal token type ($(Int(t)))")
    return (0, PF_NONE)
end

# PORT: pl-read.c start_pframe
# DIVERGES: a blob (`<type>(…)`, `read_blob_start`), a dict (`Tag{…}`, `read_dict_start`) and a quasi-quotation
# (`{|Syntax||Quotation|}`, `read_qq_start`) are read as upstream reads them.
"Start reading the construct `f.kind` (pl-read.c): `CTR_SUB` for a subterm, 1 if complete, 0 on an error."
function start_pframe(
    f::pframe{T}, token::token{T}, req::ct_request, rd::read_data{T}
)::Int where {T}
    k = f.kind
    if k == PF_COMPOUND
        return read_compound_start(f, token, req, rd)
    elseif k == PF_LIST_ELEM
        return read_list_start(f, token, req, rd)
    elseif k == PF_BRACKET
        return read_bracket_start(f, token, req, rd)
    elseif k == PF_BLOB
        return read_blob_start(f, token, req, rd)
    elseif k == PF_DICT
        return read_dict_start(f, token, req, rd)
    elseif k == PF_QQ
        return read_qq_start(f, token, req, rd)
    end
    @assert false "start_pframe: no construct"
    return 0
end

# PORT: pl-read.c resume_pframe
"Continue the construct `f.kind` after its subterm (pl-read.c): `CTR_SUB`, 1 if complete, 0 on an error."
function resume_pframe(f::pframe{T}, req::ct_request, rd::read_data{T})::Int where {T}
    k = f.kind
    if k == PF_COMPOUND
        return read_compound_resume(f, req, rd)
    elseif k == PF_LIST_ELEM
        return read_list_resume_elem(f, req, rd)
    elseif k == PF_LIST_TAIL
        return read_list_resume_tail(f, rd)
    elseif k == PF_BRACKET
        return read_bracket_resume(f, rd)
    elseif k == PF_BLOB
        return read_blob_resume(f, req, rd)
    elseif k == PF_DICT
        return read_dict_resume(f, req, rd)
    elseif k == PF_QQ
        return read_qq_resume(f, rd)
    end
    @assert false "resume_pframe: a construct that was refused at its start"
    return 0
end

# ── reading a term (pl-read.c) ──────────────────────────────────────────────────────────────────

# PORT: pl-read.c isAnonVarName
"Is the variable name `n` an anonymous variable's (pl-read.c)?"
isAnonVarName(n::Vector{UInt8})::Bool = isAnonVarNameN(n, 1, length(n))

# PORT: pl-read.c bind_variable_names
# (L1e e6: cell by cell through the FLI, as upstream — its writers are on the cells since e3)
"Unify the `variable_names` term with `[Name = Var, …]` of the named variables read (pl-read.c)."
function bind_variable_names(rd::read_data{T})::Bool where {T}
    ld = rd.ld
    list = PL_copy_term_ref(ld, rd.varnames)
    head = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    for var in rd.vt.var_buffer                     # FOR_VARS(var)
        if !isAnonVarName(var.name)
            (
                PL_unify_list(ld, list, head, list) &&
                PL_unify_functor(ld, head, mk_sym(T, :(=)), 2) &&
                _PL_get_arg(ld, 1, head, a) &&
                PL_unify_atom(      # PL_unify_text
                    ld, a, _local_atom!(ld, _atom_from_text(T, String(copy(var.name))))
                ) &&
                _PL_get_arg(ld, 2, head, a) &&
                PL_unify(ld, a, var.variable)
            ) || return false
        end
    end
    return PL_unify_nil(ld, list)
end

# PORT: pl-read.c bind_variables
# (L1e e6: cell by cell through the FLI, as upstream)
"Unify the `variables` term with the list of the variables read (pl-read.c)."
function bind_variables(rd::read_data{T})::Bool where {T}
    ld = rd.ld
    list = PL_copy_term_ref(ld, rd.variables)
    head = PL_new_term_ref(ld)
    for var in rd.vt.var_buffer                     # FOR_VARS(var)
        (PL_unify_list(ld, list, head, list) && PL_unify(ld, head, var.variable)) ||
            return false
    end
    return PL_unify_nil(ld, list)
end

# PORT: pl-read.c instantiate_template
# DIVERGES: the local data is an argument (upstream: `DECL_LD`); `PL_error`'s message and expected
# type as its kernel method takes them (an empty predicate: the running frame's).
"""
    instantiate_template(ld, term, at_term) -> Bool

Unify `term` with the template of the `@(Template, Substitutions)` term `at_term` holds, then each
`Var = Value` of the substitutions list: the term `cycles(true)` reads (pl-read.c). Raises
`type_error(list, S)` or `type_error(equal, E)` ("invalid template") on a malformed list.
"""
function instantiate_template(
    ld::PL_local_data{T}, term::term_t, at_term::term_t
)::Bool where {T}
    template = PL_new_term_ref(ld)
    substitutions = PL_new_term_ref(ld)
    head = PL_new_term_ref(ld)
    var = PL_new_term_ref(ld)
    value = PL_new_term_ref(ld)

    _PL_get_arg(ld, 1, at_term, template)
    _PL_get_arg(ld, 2, at_term, substitutions)
    PL_unify(ld, term, template) || return false
    if !PL_is_list(ld, substitutions)
        return PL_error(
            ld, "", 0, "invalid template", ERR_TYPE, mk_sym(T, :list), substitutions
        )
    end
    while PL_get_list(ld, substitutions, head, substitutions)
        if PL_is_functor(ld, head, mk_sym(T, :(=)), 2)              # FUNCTOR_equals2
            _PL_get_arg(ld, 1, head, var)
            _PL_get_arg(ld, 2, head, value)
            PL_unify(ld, var, value) || return false
        else
            return PL_error(
                ld, "", 0, "invalid template", ERR_TYPE, mk_sym(T, :equal), head
            )
        end
    end

    return true
end

# PORT: pl-read.c read_term
# DIVERGES: no overflow codes (`raiseStackOverflow`: raised where they arise); the handle of the read data (`_qq_register!`) ends
# with the read. `cycles(true)` builds the cyclic term from
# `@(Template, Substitutions)` (`instantiate_template`) since group F (D-0123); until then the
# option was accepted and did nothing (R1e decision 4a).
"""
Read one term from the read data's stream and unify it with term reference `term` (pl-read.c):
the raw text, the term up to the full stop, then the variable names. False on a syntax error,
which `rd.has_exception` and `rd.exception` hold.
"""
function read_term(term::term_t, rd::read_data{T})::Bool where {T}
    ld = rd.ld
    rc = false
    ok, e = raw_read(rd)
    ok || return false
    rd.end_ = e

    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false

    try
        rd.here = rd.base
        rd.strictness = truePrologFlag(ld, PLFLAG_ISO) ? 1 : 0     # rd->strictness = truePrologFlag(PLFLAG_ISO)

        rc2 = complex_term(nothing, OP_MAXPRIORITY + 1, rd.subtpos, rd)
        rc2 != 1 && @goto out                           # rc = raiseStackOverflow(rc2)

        @assert rd.term_stack.top == 1
        result = term_av(-1, rd)
        r0 = rd.term_stack.terms[result]                # result[0]
        if varInfo(ld.slots[r0 + 1], rd) !== nothing    # reading a single variable
            ensureGlobalSpace(ld, 1) || @goto out       # Word v = allocGlobal(1)
            ensureSpaceForTermRefs(ld, 1) || @goto out
            v = allocGlobalCells!(ld, 1)
            readValHandle!(r0, v, rd)
            _setHandle_w!(r0, makeRefG(v), rd)          # *p = makeRefG(v)
        end

        tk = get_token(false, rd)
        tk === nothing && @goto out
        if tk.type != TK_FULLSTOP
            errorWarning("end_of_clause_expected", nothing, rd)
            @goto out
        end

        if rd.cycles && PL_is_functor(ld, r0, mk_sym(T, Symbol("@")), 2)  # FUNCTOR_at_sign2
            rc = instantiate_template(ld, term, r0)
        else
            rc = PL_unify(ld, term, r0)                 # PL_unify(term, result[0])
        end

        truncate_term_stack(result, rd)
        rc || @goto out
        if rd.varnames != 0
            rc = bind_variable_names(rd)
            rc || @goto out
        end
        rc = parse_quasi_quotations(rd)
        rc || @goto out
        if rd.variables != 0
            rc = bind_variables(rd)
            rc || @goto out
        end
        if rd.singles != 0
            rc = check_singletons(term, rd)
            rc || @goto out
        end

        rc = true

        @label out
        PL_close_foreign_frame(ld, fid)
        return rc
    catch                                           # (no C code: a longjmp leaves the read data as it is)
        _qq_unregister!(rd)
        rethrow()
    end
end

# ── singletons and read_clause (pl-read.c), since R1f ───────────────────────────────────────────

# `rd.singles` when the singletons are only REPORTED: upstream stores `true` (1) in the term_t field;
# here -1, which no term reference is.
const _SINGLES_REPORT = -1

# PORT: pl-read.c MAX_SINGLETONS
"The most singletons reported for one term (pl-read.c)."
const MAX_SINGLETONS = 256

# PORT: pl-read.c IS_SINGLETON
"`is_singleton`'s question: a singleton to warn about (pl-read.c)."
const IS_SINGLETON = 0
# PORT: pl-read.c LIST_SINGLETONS
"`is_singleton`'s question: any singleton (pl-read.c)."
const LIST_SINGLETONS = 1
# PORT: pl-read.c IS_MULTITON
"`is_singleton`'s question: a `_X` variable used more than once (pl-read.c)."
const IS_MULTITON = 2

# PORT: pl-read.c var_name_body
# DIVERGES: the name's bytes; returns the body's start index (2 past a prefix symbol, else 1).
"Where a variable name's body starts: past a var_prefix symbol such as `?` (pl-read.c)."
var_name_body(name::AbstractVector{UInt8})::Int =
    (length(name) >= 2 && (Int(name[1]) % UInt32) < 0x80 && PlSymbolW(Int(name[1]))) ? 2 : 1

# The byte at `i` of a C string `name`, 0 past its end.
_cbyte(name::AbstractVector{UInt8}, i::Int)::Int = i <= length(name) ? Int(name[i]) : 0

# PORT: pl-read.c warn_singleton
# DIVERGES: the name's bytes (UTF-8).
"Should a singleton variable named `name` be reported (pl-read.c)? `_` and `__x` never are."
function warn_singleton(name::AbstractVector{UInt8})::Bool
    b = var_name_body(name)
    prefixed = b != 1
    _cbyte(name, b) != Int('_') && return true      # not _*: always warn
    _cbyte(name, b + 1) == Int('_') && return false # __*: never warn
    if _cbyte(name, b + 1) != 0                     # _a: warn
        _, c = utf8_get_char(name, b + 1)
        isDigitW(c) && return false
        !prefixed && !PlUpperW(c) && return true
    end
    return false
end

# PORT: pl-read.c warn_multiton
# DIVERGES: the name's bytes (UTF-8).
"Should a variable named `name` used more than once be reported (pl-read.c)?"
function warn_multiton(name::AbstractVector{UInt8})::Bool
    if !warn_singleton(name)
        b = var_name_body(name)
        prefixed = b != 1
        if _cbyte(name, b) == Int('_') && _cbyte(name, b + 1) != 0
            _, c = utf8_get_char(name, b + 1)
            isDigitW(c) && return false             # _<digit>: never warn
            !prefixed && !PlUpperW(c) && return false   # _<lower>: never warn
        end
        return true
    end
    return false
end

# PORT: pl-read.c atom_is_named_var
# DIVERGES: the name's bytes (UTF-8), as `warn_singleton`'s, where upstream has one branch for an
# ISO Latin-1 name (`char *`) and one for a wide one: `latin1` says which of the two it would take.
"""
What a variable named `name` is to the style checks (pl-read.c): 1 a properly named variable, 0
neutral (`_<digit>`), -1 anonymous (`_<Upper>`, `__<lower>`, `_`).
"""
function atom_is_named_var(name::AbstractVector{UInt8})::Int       # see warn_singleton()
    b = var_name_body(name)
    prefixed = b != 1
    _cbyte(name, b) != Int('_') && return 1
    if _cbyte(name, b + 1) != 0
        _cbyte(name, b + 1) == Int('_') && return -1
        _, c = utf8_get_char(name, b + 1)
        isDigitW(c) && return 0
        latin1 = all(<=(0xc3), name)                # PL_atom_nchars(name, NULL) answers: no byte leads a wider character
        # `s[1]` is a (signed) char there: a letter above 0x7f is negative as an int, never an upper-case one
        upper = !(latin1 && c >= 0x80) && PlUpperW(c)
        !prefixed && !upper && return 1
    end
    return -1
end

# PORT: pl-read.c is_singleton
"""
Is `var` a singleton (or multiton) of the kind `type` asks (pl-read.c)? A quasi-quotation may have put the
variable into its result: the list of quotations is scanned, and a variable found in one counts as used again.
"""
function is_singleton(var::variable, type::Int, rd::read_data)::Bool
    name = view(var.name, 1:(var.namelen))
    if var.times == 1
        if (type == IS_SINGLETON && warn_singleton(name)) ||
            type == LIST_SINGLETONS ||
            (type == IS_MULTITON && warn_multiton(name))
            if rd.qq != 0
                ld = rd.ld
                tail = PL_copy_term_ref(ld, rd.qq)
                head = PL_new_term_ref(ld)
                result = PL_new_term_ref(ld)

                # FIXME (upstream): PL_var_occurs_in() may raise an exception
                while PL_get_list(ld, tail, head, tail)
                    if _PL_get_arg(ld, 4, head, result) &&
                        PL_var_occurs_in(ld, var.variable, result)
                        var.times += 1              # avoid a second scan
                        break
                    end
                end
            end
        end
    end

    if type == IS_SINGLETON
        return var.times == 1 && warn_singleton(name)
    elseif type == LIST_SINGLETONS
        return var.times == 1
    end
    return var.times > 1 && warn_multiton(name)
end

# PORT: pl-read.c singletonWarning
# DIVERGES: the names are Julia strings, each atom unified by `PL_unify_atom` of its text (upstream: `PL_unify_chars(h, REP_UTF8|PL_ATOM, …)`).
"Report `which(Term, Names)` — `singletons` or `multitons` — as a warning (pl-read.c)."
function singletonWarning(
    term::term_t, which::String, vars::Vector{String}, rd::read_data{T}
)::Bool where {T}
    ld = rd.ld
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        rc = true
        l = PL_new_term_ref(ld)
        a = PL_copy_term_ref(ld, l)
        h = PL_new_term_ref(ld)
        for v in vars
            rc = PL_unify_list(ld, a, h, a)
            rc || break
            rc = PL_unify_atom(ld, h, _local_atom!(ld, _atom_from_text(T, v)))      # PL_unify_chars
            rc || break
        end
        rc =
            rc && PL_unify_nil(ld, a) &&
            printMessage(ld, :warning, _message_term(ld, Symbol(which), term, l))
        PL_discard_foreign_frame(ld, fid)
        return rc
    end
    return false
end

# PORT: pl-read.c check_singletons
# DIVERGES: `rd.singles` is `_SINGLES_REPORT` where upstream's is `true`; `PL_unify_term` is written out.
"Unify `rd.singles` with the list `Name = Var` of the singletons, or report them (and, with `MULTITON_CHECK`, the multitons) (pl-read.c)."
function check_singletons(term::term_t, rd::read_data{T})::Bool where {T}
    ld = rd.ld
    if rd.singles != _SINGLES_REPORT                # returns <name> = var bindings (L1e e6: on cells)
        list = PL_copy_term_ref(ld, rd.singles)
        head = PL_new_term_ref(ld)
        a = PL_new_term_ref(ld)
        for var in rd.vt.var_buffer                 # FOR_VARS(var)
            if is_singleton(var, LIST_SINGLETONS, rd)
                (
                    PL_unify_list(ld, list, head, list) &&
                    PL_unify_functor(ld, head, mk_sym(T, :(=)), 2) &&   # PL_unify_term(head, FUNCTOR_equals2,
                    _PL_get_arg(ld, 1, head, a) &&                       #   PL_UTF8_CHARS, var->name,
                    PL_unify_atom(
                        ld, a, _local_atom!(ld, _atom_from_text(T, String(copy(var.name))))
                    ) &&
                    _PL_get_arg(ld, 2, head, a) &&                       #   PL_TERM, var->variable)
                    PL_unify(ld, a, var.variable)
                ) || return false
            end
        end
        return PL_unify_nil(ld, list)
    end
    singletons = nothing                            # just report; the list is made at the first name
    for var in rd.vt.var_buffer                     # FOR_VARS(var): singletons
        if is_singleton(var, IS_SINGLETON, rd)
            singletons === nothing && (singletons = String[])
            length(singletons) < MAX_SINGLETONS &&
                push!(singletons, String(var.name[1:var.namelen]))
        end
    end
    if singletons !== nothing
        singletonWarning(term, "singletons", singletons, rd) || return false
    end
    if (rd.styleCheck & MULTITON_CHECK) != 0
        singletons === nothing || empty!(singletons)    # multiple _X*
        for var in rd.vt.var_buffer
            if is_singleton(var, IS_MULTITON, rd)
                singletons === nothing && (singletons = String[])
                length(singletons) < MAX_SINGLETONS &&
                    push!(singletons, String(var.name[1:var.namelen]))
            end
        end
        if singletons !== nothing && !isempty(singletons)
            singletonWarning(term, "multitons", singletons, rd) || return false
        end
    end
    return true
end

# PORT: pl-read.c reportReadError
# DIVERGES: the message goes to `printMessage`.
"Handle the syntax error just read as `on_error` says: raise it, or report it; true to read on (pl-read.c)."
function reportReadError(rd::read_data{T})::Bool where {T}
    ld = rd.ld
    rd.on_error === :error && return PL_raise_exception(ld, rd.exception)
    if rd.on_error !== :quiet
        printMessage(ld, :error, rd.exception)     # printMessage(ATOM_error, PL_TERM, rd->exception)
    end
    PL_clear_exception(ld)

    rd.on_error === :dec10 && return true

    return false
end

# PORT: pl-read.c set_module_read_data
# DIVERGES: the module is an index into the database's table.
"Read in module `m`: its syntax flags and its `var_prefix` (pl-read.c)."
function set_module_read_data(rd::read_data{T}, m::Int)::Nothing where {T}
    rd.module_ = m
    rd.flags = rd.gd.modules[m].flags
    rd.var_prefix = rd.gd.modules[m].var_prefix     # _PL_rd->module->var_prefix
    return nothing
end

# PORT: pl-read.c need_unlock
# DIVERGES: `a` is the atom or `nothing` (upstream's 0, which `read_term` and `read_clause` pass to clear the lock).
"Record that the atom `a` is locked until `unlock` (pl-read.c); `nothing` records none."
function need_unlock(a::Union{Nothing, T}, rd::read_data{T})::Nothing where {T}
    rd.locked = a
    return nothing
end

# PORT: pl-read.c unlock as unlock_atom
# DIVERGES: renamed (`unlock` is Base's, used by the kernel's locks); the local data is the one `rd` holds.
# The caller of `need_unlock` must own a reference on the atom, which this drops: upstream's comes from the token's lookup.
"Release the lock on `a` when it is the locked atom (pl-read.c)."
function unlock_atom(a::T, rd::read_data{T})::Nothing where {T}
    if rd.locked === a
        rd.locked = nothing
        PL_unregister_atom(rd.ld, a)
    end
    return nothing
end

# PORT: pl-read.c unify_read_term_position
# DIVERGES: the local data is an argument (upstream: `DECL_LD`); `source_*_no` are the position
# of `ld.read_source`, as upstream's macros read `LD->read_source` (pl-global.h).
"""
Unify `tpos` (0: none) with `'\$stream_position'(CharNo, LineNo, LinePos, ByteNo)`, where the term
read last starts (pl-read.c); true, unifying nothing, when the stream keeps no line number.
"""
function unify_read_term_position(ld::PL_local_data{T}, tpos::term_t)::Bool where {T}
    p = ld.read_source.position
    if tpos != 0 && p.lineno > 0                    # source_line_no > 0
        return _unify_position!(                    # PL_FUNCTOR, FUNCTOR_dstream_position4,
            ld, tpos, Symbol("\$stream_position"), #   PL_INT64, source_char_no,
            (Int64(p.charno), Int64(p.lineno), Int64(p.linepos), Int64(p.byteno)), ()
        )                                           #   PL_INT ×2, PL_INT64, source_byte_no
    end
    return true
end

# PORT: pl-read.c read_clause_options
"read_clause/3's options, in upstream's order (pl-read.c)."
const read_clause_options = (
    PL_option_t(:variable_names, OPT_TERM),
    PL_option_t(:term_position, OPT_TERM),
    PL_option_t(:subterm_positions, OPT_TERM),
    PL_option_t(:process_comment, OPT_BOOL),
    PL_option_t(:comments, OPT_TERM),
    PL_option_t(:syntax_errors, OPT_ATOM),
    PL_option_t(:unicode_atoms, OPT_ATOM),
    PL_option_t(:blob, OPT_ATOM),
    PL_option_t(:var_prefix, OPT_TERM)
)

# PORT: pl-read.c callCommentHook
# (18168e62 src/pl-read.c:6828-6862)
# DIVERGES: the hook is the procedure itself (looked up by `read_clause`), the database and the local data are arguments; the foreign
# frame is discarded also when the term references could not be made, where upstream leaves it open.
"""
Call `prolog:comment_hook(Comments, TermPos, Term, VarNames)` (pl-read.c); `varnames` (0: not asked for) is
`[]` for the hook then. False when the hook raised an exception, which stays pending (`PL_Q_PASS_EXCEPTION`).
"""
function callCommentHook(
    gd::PL_global_data{T}, ld::PL_local_data{T}, comment_hook::Procedure{T},
    comments::term_t, tpos::term_t, term::term_t, varnames::term_t
)::Bool where {T}
    rc = true
    fid = PL_open_foreign_frame(ld)
    av = fid == 0 ? 0 : PL_new_term_refs(ld, 4)
    if fid != 0 && av != 0
        PL_put_term(ld, av + 0, comments)
        PL_put_term(ld, av + 1, tpos)
        PL_put_term(ld, av + 2, term)
        if varnames != 0
            PL_put_term(ld, av + 3, varnames)
        else
            PL_put_nil(ld, av + 3)
        end

        qid = PL_open_query(
            gd, ld, nothing, PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION, comment_hook, av
        )
        if qid != 0
            if PL_next_solution(gd, ld, qid) == 0 && PL_exception(ld, qid) != 0
                rc = false
            end
            PL_close_query(ld, qid)
        end

        PL_discard_foreign_frame(ld, fid)
    else
        fid != 0 && PL_discard_foreign_frame(ld, fid)
        rc = false
    end

    return rc
end

# PORT: pl-read.c read_clause
# (18168e62 src/pl-read.c:6871-6954)
# DIVERGES: of the read options (`PL_scan_options`), `variable_names` and `syntax_errors` are
# honoured (since R1g), `term_position` and `subterm_positions` since LB1, `comments`, `var_prefix` and
# `process_comment` (the hook `prolog:comment_hook/4`, looked up at each call: upstream caches the procedure, and boot/init.pl declares it multifile, which `read_clause` does here) since RD2a; the
# `unicode_atoms` is honoured since ENC1 (the NFC normaliser is Julia's `Unicode.normalize`; `ensure_unicode_normalize_hook` installs it);
# `blob(Mode)` is accepted as read_term's (`atom_to_blob_mode_ex`). The foreign frame is closed before returning,
# where upstream leaves it to its caller's.
"""
Read a clause from `s` into term reference `term`, as consulting a file does (pl-read.c): in the
source module, its singletons reported, a syntax error reported and the next clause read.
"""
function read_clause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM, term::term_t, options::term_t
)::Bool where {T}
    comment_hook = lookupProcedure(                 # _PL_predicate("comment_hook", 4, "prolog", …)
        mk_sym(T, :comment_hook), 4, lookupModule(gd, mk_sym(T, :prolog))
    )
    comment_hook.definition.flags |= P_MULTIFILE   # boot/init.pl: `:- multifile prolog:comment_hook/4` (no boot file here)
    process_comment = _impl_any_defined(comment_hook.definition)

    syntax_errors = :dec10                          # ATOM_dec10
    tpos = 0
    comments = 0
    opt_comments = 0
    varprefix = 0
    opt_unicode_atoms = nothing

    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false

    while true                                      # retry:
        # SYNC: 11.1.3 303707ae1 (the rewind invalidates them)
        tpos = comments = opt_comments = varprefix = 0
        rd = init_read_data(gd, ld, s)

        if options != 0
            vals = PL_scan_options(ld, options, 0, "read_option", read_clause_options)
            if vals === nothing
                PL_close_foreign_frame(ld, fid)
                return false
            end
            rd.varnames = something(vals[1], 0)::Int
            vals[2] === nothing || (tpos = vals[2]::Int)
            rd.subtpos = something(vals[3], 0)::Int
            vals[4] === nothing || (process_comment = vals[4]::Bool)
            opt_comments = something(vals[5], 0)::Int
            vals[6] === nothing || (syntax_errors = _sym_of_text(_atom_name(vals[6]::T)))   # a blob is none of the names
            opt_unicode_atoms = vals[7]
            opt_blobs = vals[8]
            varprefix = something(vals[9], 0)::Int

            if opt_blobs !== nothing && !atom_to_blob_mode_ex(ld, rd, opt_blobs::T)
                PL_close_foreign_frame(ld, fid)
                return false
            end
        end

        if opt_unicode_atoms !== nothing
            mode = atom_to_unicode_atoms_ex(ld, opt_unicode_atoms::T, true)
            if mode === nothing
                PL_close_foreign_frame(ld, fid)
                return false
            end
            rd.unicode_atoms = mode
        elseif rd.unicode_atoms == S_UATOMS_NFC && !ensure_unicode_normalize_hook(ld, true)
            PL_close_foreign_frame(ld, fid)
            return false
        end

        if opt_comments != 0
            comments = PL_new_term_ref(ld)
        elseif process_comment
            tpos == 0 && (tpos = PL_new_term_ref(ld))
            comments = PL_new_term_ref(ld)
        end

        set_module_read_data(rd, ld.modules_source)
        if varprefix != 0
            c = get_var_prefix_ex(ld, varprefix)    # !get_var_prefix_ex(varprefix, &rd.var_prefix)
            if c === nothing
                PL_close_foreign_frame(ld, fid)
                return false
            end
            rd.var_prefix = c
        end
        comments != 0 && (rd.comments = PL_copy_term_ref(ld, comments))
        rd.on_error = syntax_errors
        rd.singles = (rd.styleCheck & SINGLETON_CHECK) != 0 ? _SINGLES_REPORT : 0
        rval = read_term(term, rd)
        rval && tpos != 0 && (rval = unify_read_term_position(ld, tpos))
        if rval
            if rd.comments != 0
                rval = PL_unify_nil(ld, rd.comments)
                if rval
                    if opt_comments != 0
                        rval = PL_unify(ld, opt_comments, comments)
                    elseif !PL_get_nil(ld, comments)
                        rval = callCommentHook(
                            gd, ld, comment_hook, comments, tpos, term, rd.varnames
                        )
                    end
                end
            end
        elseif rd.has_exception && reportReadError(rd)
            ld.exception_processing = false
            PL_rewind_foreign_frame(ld, fid)
            free_read_data(rd)
            continue                                # goto retry
        end
        PL_close_foreign_frame(ld, fid)
        free_read_data(rd)
        return rval
    end
end

# PORT: pl-read.c read_clause as pl_read_clause3_va
# (PRED_IMPL("read_clause", 3, read_clause, 0))
# DIVERGES: `PL_release_stream` is `streamStatus`; the stream is a standard stream's alias (`getTextInputStream`: the stream table,
# R2).
"`read_clause(+Stream, -Clause, +Options)` (pl-read.c): read a clause as consulting a file does."
function pl_read_clause3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)

    s = getTextInputStream(ld, A1)
    s === nothing && return FFALSE
    rc = read_clause(gd, ld, s, A2, A3)
    Sferror(s) != 0 && return streamStatus(ld, s) ? FTRUE : FFALSE

    streamStatus(ld, s)                             # PL_release_stream(s)
    return rc ? FTRUE : FFALSE
end

# ── term <-> atom (pl-read.c) ───────────────────────────────────────────────────────────────────

# PORT: pl-read.c atom_to_term
# DIVERGES: the memory stream's buffer starts empty and grows (upstream's starts as 1024 bytes on
# the C stack); the text is made an atom or a string as `_text_term` makes it (`PL_unify_text`);
# `LD->read_source` is saved and put back as upstream does.
"""
`atom_to_term/3`, `term_to_atom/2` and `term_string/2`'s common part (pl-read.c): read the term
the text `atom` holds into `term`, binding `bindings` (0: none) to its variables' names.
"""
function atom_to_term(
    ld::PL_local_data{T}, atom::term_t, term::term_t, bindings::term_t, text_type::Int
)::Bool where {T}
    gd = _query_gd(ld)
    if bindings == 0 && PL_is_variable(ld, atom)   # term_to_atom(+, -)
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        bufsize = Ref(0)

        wstream = Sopenmem(ld, bufp, bufsize, "w")
        wstream === nothing && error("atom_to_term: Sopenmem")
        wstream.encoding = ENC_UTF8
        wrval = PL_write_term(gd, ld, wstream, term, 1200, PL_WRT_QUOTED)
        if wrval
            Sflush(wstream)

            b = bufp[]
            bytes = (b === nothing || bufsize[] == 0) ? UInt8[] : b[1:bufsize[]]
            t = _text_term(gd, bytes, text_type == PL_ATOM ? :atom : :string)
            text_type == PL_ATOM && _local_atom_word!(ld, t)
            wrval = PL_unify_atomic(ld, atom, t)    # PL_unify_text(atom, 0, &txt, text_type)
        end

        Sclose(wstream, ld)

        return wrval
    end

    txt = PL_get_text(ld, atom, CVT_ALL | CVT_EXCEPTION)
    txt === nothing && return false
    oldsrc = copy_source_location(ld.read_source)   # source_location oldsrc = LD->read_source
    stream = Sopen_text(ld, txt, "r")
    stream === nothing && error("atom_to_term: Sopen_text")

    rd = init_read_data(gd, ld, stream)
    if bindings != 0 && (PL_is_variable(ld, bindings) || PL_is_list(ld, bindings))
        rd.varnames = bindings
    elseif bindings != 0
        return PL_error(ld, ERR_TYPE, mk_sym(T, :list), bindings)
    end
    rd.flags |= M_RDSTRING_TERM                     # set(&rd, M_RDSTRING_TERM)

    rval = read_term(term, rd)
    if !rval && rd.has_exception
        rval = PL_raise_exception(ld, rd.exception)
    end
    free_read_data(rd)
    Sclose(stream, ld)
    copy_source_location!(ld.read_source, oldsrc)    # LD->read_source = oldsrc

    return rval
end

# PORT: pl-read.c atom_to_term as pl_atom_to_term3_va
# (PRED_IMPL("atom_to_term", 3, atom_to_term, 0))
"`atom_to_term(+Text, -Term, -Bindings)` (pl-read.c)."
function pl_atom_to_term3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    return atom_to_term(ld, A1, A2, A3, PL_ATOM) ? FTRUE : FFALSE
end

# PORT: pl-read.c term_to_atom as pl_term_to_atom2_va
# (PRED_IMPL("term_to_atom", 2, term_to_atom, 0))
"`term_to_atom(?Term, ?Atom)` (pl-read.c): the term read from the text, or written as an atom."
function pl_term_to_atom2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return atom_to_term(ld, A2, A1, 0, PL_ATOM) ? FTRUE : FFALSE
end

# PORT: pl-read.c term_string as pl_term_string2_va
# (PRED_IMPL("term_string", 2, term_string, 0))
"`term_string(?Term, ?String)` (pl-read.c): the term read from the text, or written as a string."
function pl_term_string2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return atom_to_term(ld, A2, A1, 0, PL_STRING) ? FTRUE : FFALSE
end

# PORT: pl-read.c read_term_options
"read_term/2,3's and read_term_from_atom/3's options, in upstream's order (pl-read.c)."
const read_term_options = (
    PL_option_t(:variable_names, OPT_TERM),
    PL_option_t(:variables, OPT_TERM),
    PL_option_t(:singletons, OPT_TERM),
    PL_option_t(:term_position, OPT_TERM),
    PL_option_t(:subterm_positions, OPT_TERM),
    PL_option_t(:character_escapes, OPT_BOOL),
    PL_option_t(:var_prefix, OPT_TERM),
    PL_option_t(:double_quotes, OPT_ATOM),
    PL_option_t(:module, OPT_ATOM),
    PL_option_t(:syntax_errors, OPT_ATOM),
    PL_option_t(:back_quotes, OPT_ATOM),
    PL_option_t(:comments, OPT_TERM),
    PL_option_t(:quasi_quotations, OPT_TERM),
    PL_option_t(:cycles, OPT_STDBOOL),
    PL_option_t(:dotlists, OPT_STDBOOL),
    PL_option_t(:unicode_atoms, OPT_ATOM),
    PL_option_t(:blob, OPT_ATOM)
)

# PORT: pl-read.c atom_to_blob_mode_ex
# DIVERGES: stores the mode in `rd.blobs` (a Symbol), where upstream writes the enum through a pointer.
# `dead` and `resolve` make the tokeniser claim `<type>(…)`, which `read_blob_end` reads as a dead blob, with
# `resolve` as the live blob that writes as the text (`lookupLiveBlob`) if there is one.
"""
Validate the atom `a` as `blob(Mode)` and store the mode in `rd` (pl-read.c); `domain_error(blob, a)`
and `false` for another atom.
"""
function atom_to_blob_mode_ex(
    ld::PL_local_data{T}, rd::read_data{T}, a::T
)::Bool where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :error))              # ATOM_error
        rd.blobs = :error
    elseif k == sym_key(mk_sym(T, :dead))           # ATOM_dead
        rd.blobs = :dead
    elseif k == sym_key(mk_sym(T, :resolve))        # ATOM_resolve
        rd.blobs = :resolve
    else
        v = PL_new_term_ref(ld)
        return PL_put_atom(ld, v, a) && PL_error(ld, ERR_DOMAIN, mk_sym(T, :blob), v)
    end
    return true
end

# PORT: pl-read.c read_term_from_stream
# DIVERGES: `blob(dead|resolve)` is accepted, `<type>(…)` is then read as a blob (`read_blob_end`).
# `unicode_atoms` is honoured since ENC1 (the NFC normaliser is Julia's,
# `ensure_unicode_normalize_hook` installs it), `quasi_quotations` since QQREAD.
# `term_position` and `subterm_positions` are honoured since LB1, `comments` and `var_prefix` since RD2a.
# The module is the kernel's table's; a syntax error is reported through `printMessage` (`reportReadError`); the retry on a
# `dec10` error re-reads from the same stream, as upstream. `free_read_data` is called also when the stream has an error (upstream
# returns without it): the read data's handle ends there.
"Read a term from `s` into term reference `term` with the read options list `options` holds (pl-read.c)."
function read_term_from_stream(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM, term::term_t, options::term_t
)::Bool where {T}
    fid = PL_open_foreign_frame(ld)

    @label retry
    rd = init_read_data(gd, ld, s)

    vals = PL_scan_options(ld, options, 0, "read_option", read_term_options)
    vals === nothing && return false

    rd.varnames = something(vals[1], 0)::Int
    rd.variables = something(vals[2], 0)::Int
    rd.singles = something(vals[3], 0)::Int
    tpos = something(vals[4], 0)::Int
    rd.subtpos = something(vals[5], 0)::Int
    charescapes = vals[6] === nothing ? -1 : Int(vals[6]::Bool)
    varprefix = something(vals[7], 0)::Int
    dq = vals[8]
    mname = vals[9]
    vals[10] === nothing || (rd.on_error = _sym_of_text(_atom_name(vals[10]::T)))    # a blob is none of the names
    bq = vals[11]
    tcomments = something(vals[12], 0)::Int
    qq = something(vals[13], 0)::Int
    vals[14] === nothing || (rd.cycles = vals[14]::Bool)
    vals[15] === nothing || (rd.dotlists = vals[15]::Bool)
    opt_unicode_atoms = vals[16]
    opt_blobs = vals[17]

    rd.quasi_quotations = qq                        # _PL_rd->quasi_quotations = qq
    opt_blobs !== nothing && !atom_to_blob_mode_ex(ld, rd, opt_blobs::T) && return false

    if mname !== nothing
        m = isCurrentModule(gd.modules, mname::T)
        m === nothing && (m = MODULE_user(gd))
        set_module_read_data(rd, m.index)            # rd.module = …; set_module_read_data
    end

    if charescapes != -1
        if charescapes == 1
            rd.flags |= M_CHARESCAPE                # set(&rd, M_CHARESCAPE)
        else
            rd.flags &= ~M_CHARESCAPE
        end
    end
    if varprefix != 0
        c = get_var_prefix_ex(ld, varprefix)        # !get_var_prefix_ex(varprefix, &rd.var_prefix)
        c === nothing && return false
        rd.var_prefix = c
    end
    if opt_unicode_atoms !== nothing
        mode = atom_to_unicode_atoms_ex(ld, opt_unicode_atoms::T, true)
        mode === nothing && return false
        rd.unicode_atoms = mode
    elseif rd.unicode_atoms == S_UATOMS_NFC && !ensure_unicode_normalize_hook(ld, true)
        return false
    end
    if dq !== nothing
        f = setDoubleQuotes(ld, dq::T, rd.flags)
        f === nothing && return false
        rd.flags = f
    end
    if bq !== nothing
        f = setBackQuotes(ld, bq::T, rd.flags)
        f === nothing && return false
        rd.flags = f
    end
    if rd.singles != 0
        w = PL_get_atom(ld, rd.singles)
        if w !== nothing && sym_key(w) == sym_key(mk_sym(T, :warning))
            rd.singles = _SINGLES_REPORT            # rd.singles = true
        end
    end

    tcomments != 0 && (rd.comments = PL_copy_term_ref(ld, tcomments))
    rd.subtpos != 0 && (s.position = s.posbuf)     # s->position = &s->posbuf

    rval = read_term(term, rd)
    if Sferror(s) != 0
        free_read_data(rd)
        return false
    end

    if rval
        tpos != 0 && (rval = unify_read_term_position(ld, tpos))
        if rval && tcomments != 0
            PL_unify_nil(ld, rd.comments) || (rval = false)
        end
    else
        if rd.has_exception && reportReadError(rd)
            PL_rewind_foreign_frame(ld, fid)
            free_read_data(rd)
            @goto retry
        end
    end

    free_read_data(rd)

    return rval
end

# ── text to term for foreign code (pl-read.c: PL_put_term_from_chars and its two callers) ──────────

# PORT: pl-read.c checkASCII
# DIVERGES: the message is printed through `printMessage` with the term `non_ascii(Name, Type)`, the name a
# text of ISO Latin-1 characters (`PL_NCHARS`) and the type an atom (`PL_CHARS`). `name` and `len` are one byte vector (the
# reader passes a view of its buffer).
"""
Is every byte of `name` below 128 (pl-read.c `checkASCII`)? If one is not, print the warning `non_ascii(Name, Type)`
and return what printing returned.
"""
function checkASCII(
    ld::PL_local_data{T}, name::AbstractVector{UInt8}, type::String
)::Bool where {T}
    for c in name
        if c >= 0x80
            n = PL_new_term_ref(ld)
            ty = PL_new_term_ref(ld)
            # PL_NCHARS: the bytes are ISO Latin-1 characters
            PL_put_atom(ld, n, _atom_from_text(T, String(Char.(name))))
            PL_put_atom(ld, ty, _atom_from_text(T, type))
            return printMessage(ld, :warning, _message_term(ld, :non_ascii, n, ty))
        end
    end
    return true
end

# PORT: pl-read.c PL_put_term_from_chars
# DIVERGES: the text is a byte vector (`len` -1: up to its first zero byte, or all of it; a count above its length is cut to it); `PL_put_number`
# is `_PL_put_number` (the same for this kernel, pl-fli.jl); the number shortcut reads a copy of the text with an EOS added.
"""
Put the term the text `s` (`len` bytes, encoding by `flags`: `REP_UTF8`, `REP_MB`, else ISO Latin-1) reads as into `t`
(pl-read.c). A number is taken without the reader. On a syntax error the exception goes to `t`
(`CVT_EXCEPTION` in `flags`: raised instead) and the answer is false.
"""
function PL_put_term_from_chars(
    ld::PL_local_data{T}, t::term_t, flags::UInt32, len::Int, s::AbstractVector{UInt8}
)::Bool where {T}
    gd = _query_gd(ld)
    if len == -1
        z = findfirst(==(0x00), s)
        len = z === nothing ? length(s) : z - 1     # strlen(s)
    else
        len = min(len, length(s))
    end

    if len >= 1 &&
        ((0x30 <= s[1] <= 0x39) || s[1] == UInt8('-')) &&
        (0x30 <= s[len] <= 0x39)
        ns = UInt8[view(s, 1:len); 0x00]
        n = number()
        rc, e = str_number(ld, ns, 1, n, UInt32(0))
        isnum = rc == NUM_OK && e == len + 1
        if isnum
            r = _PL_put_number(ld, t, n)
            clearNumber(n)
            return r
        end
        clearNumber(n)
    end

    stream = Sopen_string(ld, UInt8[view(s, 1:len);], len, "r")
    stream === nothing && return false
    stream.encoding = if (flags & REP_UTF8) != 0
        ENC_UTF8
    else
        ((flags & REP_MB) != 0 ? ENC_ANSI : ENC_ISO_LATIN_1)
    end
    oldsrc = copy_source_location(ld.read_source)   # source_location oldsrc = LD->read_source

    rd = init_read_data(gd, ld, stream)
    PL_put_variable(ld, t)
    rval = read_term(t, rd)
    if !rval && rd.has_exception
        if (flags & CVT_EXCEPTION) != 0
            rval = PL_raise_exception(ld, rd.exception)
        else
            PL_put_term(ld, t, rd.exception)
        end
    end
    free_read_data(rd)
    Sclose(stream, ld)
    copy_source_location!(ld.read_source, oldsrc)

    return rval
end

# PORT: pl-read.c PL_chars_to_term
"Put the term the ISO Latin-1 text `s` reads as into `t` (pl-read.c): `PL_put_term_from_chars(t, REP_ISO_LATIN_1, -1, s)`."
function PL_chars_to_term(
    ld::PL_local_data{T}, s::AbstractVector{UInt8}, t::term_t
)::Bool where {T}
    return PL_put_term_from_chars(ld, t, REP_ISO_LATIN_1, -1, s)
end

# PORT: pl-read.c PL_wchars_to_term
# DIVERGES: `s` is a vector of wide characters (`pl_wchar_t`s), read up to its first zero (`wcslen`), as `PL_new_atom_wchars`';
# `PL_free_text` is Julia's GC.
"Put the term the wide text `s` reads as into `t` (pl-read.c); a syntax error puts the exception in `t`."
function PL_wchars_to_term(
    ld::PL_local_data{T}, s::AbstractVector{UInt32}, t::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    text = _wchars_text(-1, s)                          # text.text.w = s; text.length = wcslen(s); ENC_WCHAR
    stream = Sopen_text(ld, text, "r")
    stream === nothing && return false
    oldsrc = copy_source_location(ld.read_source)   # source_location oldsrc = LD->read_source
    rd = init_read_data(gd, ld, stream)
    PL_put_variable(ld, t)
    rc = read_term(t, rd)
    if !rc && rd.has_exception
        PL_put_term(ld, t, rd.exception)
    end
    free_read_data(rd)
    Sclose(stream, ld)
    copy_source_location!(ld.read_source, oldsrc)
    return rc
end

# PORT: pl-read.c read_term_from_atom as pl_read_term_from_atom3_va
# (PRED_IMPL("read_term_from_atom", 3, read_term_from_atom, 0))
# DIVERGES: `CVT_LIST` is accepted as upstream (a code or character list); `BUF_STACK` is nothing.
"`read_term_from_atom(+Text, -Term, +Options)` (pl-read.c)."
function pl_read_term_from_atom3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)

    txt = PL_get_text(ld, A1, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    txt === nothing && return FFALSE

    oldsrc = copy_source_location(ld.read_source)   # source_location oldsrc = LD->read_source
    stream = Sopen_text(ld, txt, "r")
    rc = if stream !== nothing
        r = read_term_from_stream(gd, ld, stream, A2, A3)
        Sclose(stream, ld)
        r
    else
        false
    end

    copy_source_location!(ld.read_source, oldsrc)

    return rc ? FTRUE : FFALSE
end

# ── read_term/2,3, read/1,2, $raw_read/1,2, $is_named_var/1 (pl-read.c; RD1) ─────────────────────

# PORT: pl-read.c read_term as pl_read_term3_va
# (PRED_IMPL("read_term", 3, read_term, PL_FA_ISO)) — pl-read.c:7108-7124
# DIVERGES: `PL_release_stream` is `streamStatus`.
"`read_term(+Stream, -Term, +Options)` (pl-read.c): read a term from `Stream` with the read options."
function pl_read_term3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)

    s = getTextInputStream(ld, A1)
    s === nothing && return FFALSE
    read_term_from_stream(gd, ld, s, A2, A3) &&
        return streamStatus(ld, s) ? FTRUE : FFALSE   # PL_release_stream(s)
    Sferror(s) != 0 && return streamStatus(ld, s) ? FTRUE : FFALSE
    streamStatus(ld, s)                             # PL_release_stream(s)
    return FFALSE
end

# PORT: pl-read.c read_term as pl_read_term2_va
# (PRED_IMPL("read_term", 2, read_term, PL_FA_ISO)) — pl-read.c:7129-7145
"`read_term(-Term, +Options)` (pl-read.c): `read_term/3` on the current input."
function pl_read_term2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)

    s = getTextInputStream(ld, 0)
    s === nothing && return FFALSE
    read_term_from_stream(gd, ld, s, A1, A2) &&
        return streamStatus(ld, s) ? FTRUE : FFALSE   # PL_release_stream(s)
    Sferror(s) != 0 && return streamStatus(ld, s) ? FTRUE : FFALSE
    streamStatus(ld, s)                             # PL_release_stream(s)
    return FFALSE
end

# PORT: pl-read.c is_named_var as pl_is_named_var1_va
# (PRED_IMPL("$is_named_var", 1, is_named_var, 0)) — pl-read.c:537-545
"`\$is_named_var(+Name)` (pl-read.c): `Name` is an atom that names a variable the style checks treat as a named one."
function pl_is_named_var1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_atom_ex(ld, PL__t0)
    name === nothing && return FFALSE
    is_blob(name) && return FTRUE                           # its data starts with no `_`
    return atom_is_named_var(codeunits(sym_text(name))) == 1 ? FTRUE : FFALSE
end

# ── char conversion (pl-read.c CHAR-CONVERSION) ────────────────────────────────────────────────────

# PORT: pl-read.c initCharConversion
# DIVERGES: upstream fills the C static `char_table[257]` (`char_conversion_table = &char_table[1]`, so that index -1, EOF,
# is a slot too); here the table is the vector `GD->char_conversion_table` that `setupProlog` hands to the database's
# constructor (module-level mutable state is refused, tools/lint_globals.jl), filled and returned. The conversion of
# character `c` (-1 ..= 255) is in slot `c + 2`.
"Fill the 257-slot char-conversion `table` with the identity for the characters -1 .. 255 and return it (pl-read.c)."
function initCharConversion(table::Vector{Int})::Vector{Int}
    for i in -1:255
        table[i + 2] = i
    end
    return table
end

# PORT: pl-read.c pl_char_conversion
# (pl-ext.c:120, `FRG("char_conversion", 2, pl_char_conversion, ISO)`)
# DIVERGES: the table has 256 entries and a code above 255 is accepted and ignored here: the
# reader (pl-read.c `getchr__`: `c < 0 || c >= 256` returns `c` unchanged) never consults it.
"`char_conversion(+In, +Out)` (pl-read.c): set the conversion of character `In` to `Out`."
function pl_char_conversion(
    ld::PL_local_data{T}, t_in::term_t, t_out::term_t
)::foreign_t where {T}
    cin = PL_get_char(ld, t_in, false)
    cin === nothing && return FFALSE
    cout = PL_get_char(ld, t_out, false)
    cout === nothing && return FFALSE

    if 0 <= cin <= 255
        _query_gd(ld).char_conversion_table[cin + 2] = cout
    end
    return FTRUE
end

# PORT: pl-read.c pl_current_char_conversion
# (pl-ext.c:121, `FRG("current_char_conversion", 2, pl_current_char_conversion, NDET|ISO)`; the context is the next
# character to try, `ForeignRedoInt(ctx+1)`)
# DIVERGES: an `In` above 255, outside the table, answers itself; see `pl_char_conversion`.
"`current_char_conversion(?In, ?Out)` (pl-read.c): `Out` is the conversion of `In`; enumerates the characters 0 .. 255 when `In` is unbound."
function pl_current_char_conversion(
    ld::PL_local_data{T}, t_in::term_t, t_out::term_t, h::control_t{T}
)::foreign_t where {T}
    table = _query_gd(ld).char_conversion_table
    ctl = PL_foreign_control(h)
    ctx = 0
    if ctl == FRG_FIRST_CALL
        if !PL_is_variable(ld, t_in)
            cin = PL_get_char(ld, t_in, false)
            cin === nothing && return FFALSE
            conv = 0 <= cin <= 255 ? table[cin + 2] : cin
            return PL_unify_char(ld, t_out, conv, :char) ? FTRUE : FFALSE
        end
    elseif ctl == FRG_REDO
        ctx = PL_foreign_context(h)                         # (int)ForeignContextInt(h)
    else                                                    # FRG_CUTTED
        return FTRUE
    end

    fid = PL_open_foreign_frame(ld)
    fid == 0 && return FFALSE

    while ctx < 256
        if PL_unify_char(ld, t_in, ctx, :char) &&
            PL_unify_char(ld, t_out, table[ctx + 2], :char)
            return PL_retry(ctx + 1)                        # ForeignRedoInt(ctx+1)
        end
        PL_rewind_foreign_frame(ld, fid)
        ctx += 1
    end
    return FFALSE
end

# PORT: pl-read.c pl_raw_read2
# (pl-ext.c:118, `FRG("$raw_read", 2, pl_raw_read2, 0)`; the `a1, a2` convention, pl-read.c:6652-6706)
# DIVERGES: the atom is made from the buffer's bytes as `_text_term` makes
# it (`PL_unify_text(term, 0, &txt, PL_ATOM)` on UTF-8 text); the buffer is not written (`*top = EOS`): the text is
# the slice up to `top`.
"`\$raw_read(+Stream, -Raw)` (pl-read.c): the text of the next term, as an atom, without the full stop and its layout."
function pl_raw_read2(ld::PL_local_data{T}, from::term_t, term::term_t)::foreign_t where {T}
    gd = _query_gd(ld)

    in = getTextInputStream(ld, from)
    in === nothing && return FFALSE

    rd = init_read_data(gd, ld, in)
    ok, e = raw_read(rd)
    if !ok
        if Sferror(in) != 0
            rval = streamStatus(ld, in)
        else
            rval = PL_raise_exception(ld, rd.exception)
            streamStatus(ld, in)                    # PL_release_stream(in)
        end
        free_read_data(rd)
        return rval ? FTRUE : FFALSE
    end
    streamStatus(ld, in)                            # else PL_release_stream(in)

    b = rd._rb.base                                 # strip the input from blanks
    s = rd.base
    top = backSkipBlanks(b, s, e - 1)
    t2, chr = backSkipUTF8(b, s, top)
    if chr == Int('.')
        top = backSkipBlanks(b, s, t2)
    end
    # watch for "0' ."
    if top < e && top - 2 >= s && _byte(b, top - 1) == Int('\'') &&
        _byte(b, top - 2) == Int('0')
        top += 1
    end
    s = skipSpaces(b, s)

    a = _local_atom!(ld, _text_term(gd, b[s:(top - 1)], :atom))
    rval = PL_unify_atomic(ld, term, a)             # PL_unify_text(term, 0, &txt, PL_ATOM)
    free_read_data(rd)
    return rval ? FTRUE : FFALSE
end

# PORT: pl-read.c pl_raw_read
# (pl-ext.c:117, `FRG("$raw_read", 1, pl_raw_read, 0)`; pl-read.c:6708-6710)
"`\$raw_read(-Raw)` (pl-read.c): `\$raw_read/2` on the current input."
pl_raw_read(ld::PL_local_data{T}, term::term_t) where {T} = pl_raw_read2(ld, 0, term)

# PORT: pl-read.c pl_read2
# (pl-ext.c:175, `FRG("read", 2, pl_read2, ISO)`; the `a1, a2` convention, pl-read.c:6713-6736)
"`read(+Stream, -Term)` (pl-read.c): read a term from `Stream`."
function pl_read2(ld::PL_local_data{T}, from::term_t, term::term_t)::foreign_t where {T}
    gd = _query_gd(ld)

    s = getTextInputStream(ld, from)
    s === nothing && return FFALSE

    rd = init_read_data(gd, ld, s)
    rval = read_term(term, rd)
    if rd.has_exception
        rval = PL_raise_exception(ld, rd.exception)
    end
    free_read_data(rd)

    Sferror(s) != 0 && return streamStatus(ld, s) ? FTRUE : FFALSE
    streamStatus(ld, s)                             # else PL_release_stream(s)

    return rval ? FTRUE : FFALSE
end

# PORT: pl-read.c pl_read
# (pl-ext.c:116, `FRG("read", 1, pl_read, ISO)`; pl-read.c:6738-6741)
"`read(-Term)` (pl-read.c): `read/2` on the current input."
pl_read(ld::PL_local_data{T}, term::term_t) where {T} = pl_read2(ld, 0, term)

# PORT: pl-read.c $code_class as pl_code_class2_va
# (PRED_IMPL("$code_class", 2, code_class, 0)) — pl-read.c:7422-7457
# DIVERGES: upstream's `if ( !VALID_CODE_POINT(code) ) PL_error(NULL, 0, NULL, ERR_TYPE, ATOM_character, A1);` discards the
# result and goes on; `PL_get_char_ex` has already refused an invalid code point (`type_error(character_code, _)`), so the
# check cannot fire and is not kept. The category is read as the atom's text (`PL_atom_chars`).
"`\$code_class(+Code, +Category)`: `Code` is a member of the character class `Category` the reader uses (pl-read.c)."
function pl_code_class2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    code = PL_get_char_ex(ld, A1, false)
    code === nothing && return FFALSE
    class = PL_get_atom_ex(ld, A2)
    class === nothing && return FFALSE

    c = _atom_name(class)                                   # PL_atom_chars(class); a blob names no class
    if c == "layout"
        rc = PlBlankW(code)
    elseif c == "symbol"
        rc = PlSymbolW(code)
    elseif c == "solo"
        rc = PlSoloW(code)
    elseif c == "punct"
        rc = PlPunctW(code)
    elseif c == "upper"
        rc = PlUpperW(code)
    elseif c == "id_start"
        rc = PlIdStartW(code)
    elseif c == "id_continue"
        rc = PlIdContW(code)
    elseif c == "invalid"
        rc = PlInvalidW(code)
    else
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :category), A2) ? FTRUE : FFALSE
    end

    return rc ? FTRUE : FFALSE
end

# PORT: pl-read.c $qq_open as pl_qq_open2_va
# (PRED_IMPL("$qq_open", 2, qq_open, 0); 18168e62 src/pl-read.c:2446)
# DIVERGES: the first argument of `'$quasi_quotation'(Handle, Start, Length)` is the pointer integer of the read data's
# number (`_QQ_LIVE`), not of its address, so a handle that names no read data (a quotation kept after its read) is
# `existence_error(read_context, A1)`; the stream reads a COPY of the
# bytes (Julia's GC owns them; `Sopenmem` mode `"rF"` as `open_string/2`). A forged `Start` or `Length` that leaves the read
# buffer ends where the buffer ends: upstream reads the memory behind it, whatever that holds (rows qk05, qk06).
"""
`\$qq_open(+QQRange, -Stream)` (pl-read.c): open the text of a quasi-quotation, `QQRange` a term
`'\$quasi_quotation'(Handle, Start, Length)`, as a UTF-8 stream whose position is that of the text in the source.
"""
function pl_qq_open2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)

    if PL_is_functor(ld, A1, mk_sym(T, Symbol("\$quasi_quotation")), 3)
        arg = PL_new_term_ref(ld)

        if _PL_get_arg(ld, 1, A1, arg)
            ptr = PL_get_pointer_ex(ld, arg)
            ptr === nothing && return FFALSE
            _PL_get_arg(ld, 2, A1, arg)
            start = PL_get_size_ex(ld, arg)
            start === nothing && return FFALSE
            _PL_get_arg(ld, 3, A1, arg)
            len = PL_get_size_ex(ld, arg)
            len === nothing && return FFALSE

            rd = _qq_lookup(T, ptr)
            if rd !== nothing && rd.magic == RD_MAGIC
                b = rd._rb.base
                e = length(b) + 1                   # the first byte behind the buffer
                s_start = start < e - rd.base ? rd.base + start : e     # char *s_start = (char*)rdbase+start
                len = min(len, e - s_start)
                bufp = Ref{Union{Nothing, Vector{UInt8}}}(b[s_start:(s_start + len - 1)])
                s = Sopenmem(ld, bufp, Ref(len), "rF")
                if s !== nothing
                    s.encoding = ENC_UTF8
                    pos = ptr_to_location(s_start, rd)
                    pos.file === nothing || setFileNameStream(ld, gd, s, pos.file)
                    if pos.position.lineno > 0
                        s.position = s.posbuf
                        s.posbuf.byteno = pos.position.byteno
                        s.posbuf.charno = pos.position.charno
                        s.posbuf.lineno = pos.position.lineno
                        s.posbuf.linepos = pos.position.linepos
                        s.posbuf.esc_state = pos.position.esc_state
                    end

                    return PL_unify_stream(ld, A2, s) ? FTRUE : FFALSE  # (upstream leaves the stream open when this fails)
                end
            else
                PL_error(ld, ERR_EXISTENCE, mk_sym(T, :read_context), A1)
            end
        end
    else
        PL_error(ld, ERR_TYPE, mk_sym(T, :read_context), A1)
    end

    return FFALSE
end

# PORT: pl-read.c BeginPredDefs as PL_predicates_from_read
# DIVERGES: the entries of the predicates the kernel has ported, in upstream's order
# (read:7443-7456 at cbf4e189); read_clause/3 since LB1; read_term/3,2 and `$is_named_var/1` since RD1; `$code_class/2` since LEFTROWS3.
# `read/1,2` and `$raw_read/1,2` are pl-ext.c's FRG entries (`foreigns`, src/pl-ext.jl; pl-ext.c:116-118, 175).
# LEFT TO A LATER STEP, in the audit's hands (RD1 handoff): none of this list is open since QQREAD (`\$qq_open/2`).
# `char_conversion/2` and `current_char_conversion/2` are pl-ext.c's FRG entries too (`foreigns`, pl-ext.c:120-121); since
# READ2 their table is `GD->char_conversion_table`, which the reader applies under the flag `char_conversion` (`getchr__`).
"pl-read.c's registration table (`BeginPredDefs(read)`): the ported entries."
const PL_predicates_from_read = (
    PL_extension("read_term", 3, pl_read_term3_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("read_term", 2, pl_read_term2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("read_clause", 3, pl_read_clause3_va, PL_FA_VARARGS),
    PL_extension("read_term_from_atom", 3, pl_read_term_from_atom3_va, PL_FA_VARARGS),
    PL_extension("atom_to_term", 3, pl_atom_to_term3_va, PL_FA_VARARGS),
    PL_extension("term_to_atom", 2, pl_term_to_atom2_va, PL_FA_VARARGS),
    PL_extension("term_string", 2, pl_term_string2_va, PL_FA_VARARGS),
    PL_extension("\$code_class", 2, pl_code_class2_va, PL_FA_VARARGS),
    PL_extension("\$is_named_var", 1, pl_is_named_var1_va, PL_FA_VARARGS),
    PL_extension("\$qq_open", 2, pl_qq_open2_va, PL_FA_VARARGS)
)
