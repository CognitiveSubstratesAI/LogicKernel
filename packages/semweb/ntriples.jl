# UPSTREAM: swipl-devel packages/semweb/ntriples.c @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2013-2022, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF1: the foreign library ntriples: one triple or quad read from a stream. All of ntriples.c, in its order. The
# character classes of turtle_chars.c are in packages/semweb/turtle_chars.jl.
#
# The differences from upstream, cited by number below:
# (1) a `string_buffer` is a `Vector{UInt32}`: discardBuf and growBuffer are Julia's,
#     and a buffer cannot fail to grow.
# (2) the C statics (atoms, functors) do not exist: an atom or functor is made where it is used, so the engine is an
#     argument.
# (3) the out parameter `int *cp` (the look-ahead code) is passed in and returned: a function returns `(result, c)`.
# (4) the fixed-arity predicates are registered as varargs.

# No upstream twin: C's `PL_new_functor(PL_new_atom(name), arity)`.
"The functor `name/arity`."
function _nt_functor(ld::PL_local_data{T}, name::Symbol, arity::Int)::UInt64 where {T}
    return PL_new_functor(ld, mk_sym(T, name), arity)
end

# PORT: ntriples.c WS as TC_WS
const TC_WS = 0x0001                                    # white space
# PORT: ntriples.c EL as TC_EL
const TC_EL = 0x0002                                    # end-of-line
# PORT: ntriples.c DI as TC_DI
const TC_DI = 0x0004                                    # digit
# PORT: ntriples.c LC as TC_LC
const TC_LC = 0x0008
# PORT: ntriples.c UC as TC_UC
const TC_UC = 0x0010
# PORT: ntriples.c IV as TC_IV
const TC_IV = 0x0020                                    # invalid
# PORT: ntriples.c EF as TC_EF
const TC_EF = 0x0080                                    # END-OF-FILE
# PORT: ntriples.c NI as TC_NI
const TC_NI = 0x0100                                    # Not IRI
# PORT: ntriples.c EC as TC_EC
const TC_EC = 0x0200                                    # Local escape

# PORT: ntriples.c char_type0 as nt_char_type0
# DIVERGES: C's `char_type` is a pointer to `char_type0[1]`; here the code `c` is at index `c + 2`.
"The classes of the codes -1..127 (ntriples.c)."
const nt_char_type0 = (
    TC_NI|TC_EF,
    TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI,
    TC_NI, TC_WS|TC_NI, TC_EL|TC_NI, TC_NI, TC_NI, TC_EL|TC_NI, TC_NI, TC_NI,
    TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI,
    TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI,
    TC_NI|TC_WS, TC_EC, TC_NI, TC_EC, TC_EC, TC_EC, TC_EC, TC_EC,
    TC_EC, TC_EC, TC_EC, TC_EC, TC_EC, TC_EC, TC_EC, TC_EC,
    TC_DI, TC_DI, TC_DI, TC_DI, TC_DI, TC_DI, TC_DI, TC_DI,
    TC_DI, TC_DI, 0x0000, TC_EC, TC_NI, TC_EC, TC_NI, TC_EC,
    TC_EC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC,
    TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC,
    TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC,
    TC_UC, TC_UC, TC_UC, 0x0000, TC_NI, 0x0000, TC_NI, TC_EC,
    TC_NI, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC,
    TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC,
    TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC,
    TC_LC, TC_LC, TC_LC, TC_NI, TC_NI, TC_NI, TC_EC, 0x0000
)

# PORT: ntriples.c is_ws as nt_is_ws
"Turtle: `(WS|EL)`; only WS is tested (ntriples.c)."
nt_is_ws(c::Int)::Bool = c < 128 ? (nt_char_type0[c + 2] & TC_WS) != 0 : false

# PORT: ntriples.c is_eol as nt_is_eol
"Whether `c` ends a line (ntriples.c)."
nt_is_eol(c::Int)::Bool = c < 128 ? (nt_char_type0[c + 2] & TC_EL) != 0 : false

# PORT: ntriples.c is_lang_char1 as nt_is_lang_char1
"Whether `c` may start a language tag (ntriples.c)."
function nt_is_lang_char1(c::Int)::Bool
    return c < 128 ? (nt_char_type0[c + 2] & (TC_LC | TC_UC)) != 0 : false
end

# PORT: ntriples.c is_lang_char as nt_is_lang_char
"Whether `c` may be in a language tag (ntriples.c)."
function nt_is_lang_char(c::Int)::Bool
    return (c < 128 ? (nt_char_type0[c + 2] & (TC_LC | TC_UC | TC_DI)) != 0 : false) ||
           c == Int('-')
end

# PORT: ntriples.c hexval0 as nt_hexval0
# DIVERGES: as `nt_char_type0`: the code `c` is at index `c + 2`.
"The value of the hexadecimal digit of a code -1..111, -1 if none (ntriples.c)."
const nt_hexval0 = (
    -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, -1, -1, -1, -1, -1, -1,
    -1, 10, 11, 12, 13, 14, 15, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, 10, 11, 12, 13, 14, 15, -1, -1, -1, -1, -1, -1, -1, -1, -1
)

# PORT: ntriples.c hexd as nt_hexd
"The value of the hexadecimal digit `c`, -1 if it is none (ntriples.c)."
nt_hexd(c::Int)::Int = c <= Int('f') ? Int(nt_hexval0[c + 2]) : -1

# PORT: ntriples.c wcis_pn_chars_u
"`PN_CHARS_U` (158s) (ntriples.c)."
function wcis_pn_chars_u(c::Int)::Bool
    return wcis_pn_chars_base(c) || c == Int('_') || c == Int(':')
end

# PORT: ntriples.c wcis_pn_chars_du
"A first character of a blank node label (141s) (ntriples.c)."
function wcis_pn_chars_du(c::Int)::Bool
    return wcis_pn_chars_u(c) || (c >= Int('0') && c <= Int('9'))
end

# PORT: ntriples.c wcis_pn_chars
"`PN_CHARS` (160s) (ntriples.c)."
function wcis_pn_chars(c::Int)::Bool
    return wcis_pn_chars_u(c) || c == Int('-') || (c >= Int('0') && c <= Int('9')) ||
           wcis_pn_chars_extra(c)
end

#                    ******************************
#                    *            ERROR           *
#                    ******************************

# PORT: ntriples.c syntax_error as nt_syntax_error
"""
Raise `error(syntax_error(Msg), stream(S, Line, LinePos, CharNo))` for the stream `in`, after reading the rest of its
line; false (ntriples.c).
"""
function nt_syntax_error(ld::PL_local_data{T}, in::IOSTREAM, msg::String)::Bool where {T}
    ex = PL_new_term_refs(ld, 2)

    PL_unify_term(
        _query_gd(ld), ld, ex + 0, PL_FUNCTOR, _nt_functor(ld, :syntax_error, 1),
        PL_CHARS, codeunits(msg)
    ) || return false

    pos = in.position
    if pos !== nothing
        stream = PL_new_term_ref(ld)
        if stream == 0 ||
            !PL_unify_stream(ld, stream, in) ||
            !PL_unify_term(
                _query_gd(ld), ld, ex + 1,
                PL_FUNCTOR, _nt_functor(ld, :stream, 4),
                PL_TERM, stream,
                PL_INT, pos.lineno,
                PL_INT, pos.linepos - 1,                            # one too late
                PL_INT64, pos.charno - 1
            )
            return false
        end
    end

    if PL_cons_functor_v(ld, ex, _nt_functor(ld, :error, 2), ex)
        c = Sgetcode(in)
        while c != Int('\n') && c != -1
            c = Sgetcode(in)
        end

        PL_raise_exception(ld, ex)
        return false
    end

    return false
end

#                    ******************************
#                    *            BUFFER          *
#                    ******************************

# PORT: ntriples.c string_buffer as nt_string_buffer
# DIVERGES: (1).
"The text being read (ntriples.c)."
const nt_string_buffer = Vector{UInt32}

# PORT: ntriples.c initBuf as nt_initBuf
"Start with an empty buffer (ntriples.c)."
function nt_initBuf(b::nt_string_buffer)::Nothing
    empty!(b)
    return nothing
end

# PORT: ntriples.c addBuf_wchar as nt_addBuf_wchar
"Add the `wchar_t` `c` to the buffer (ntriples.c)."
function nt_addBuf_wchar(b::nt_string_buffer, c::UInt32)::Bool
    push!(b, c)
    return true
end

# PORT: ntriples.c bufSize as nt_bufSize
"The number of characters in the buffer (ntriples.c)."
nt_bufSize(b::nt_string_buffer)::Int = length(b)

# PORT: ntriples.c addBuf as nt_addBuf
# DIVERGES: (1); `wchar_t` is 32 bits, so there is no surrogate pair (`utf16_encode`).
"Add the code `c` to the buffer, truncated to the 32 bits of a `wchar_t` (ntriples.c)."
function nt_addBuf(b::nt_string_buffer, c::Int)::Bool
    return nt_addBuf_wchar(b, c % UInt32)
end

#                    ******************************
#                    *           SKIPPING         *
#                    ******************************

# PORT: ntriples.c skip_ws as nt_skip_ws
# DIVERGES: (3).
"Skip white space from the look-ahead `c`; false on a stream error (ntriples.c)."
function nt_skip_ws(in::IOSTREAM, c::Int)::Tuple{Bool, Int}
    while nt_is_ws(c)
        c = Sgetcode(in)
    end

    return Sferror(in) == 0, c
end

# PORT: ntriples.c skip_comment_line
# DIVERGES: (3).
"Skip to the next line that is not empty; false on a stream error (ntriples.c)."
function skip_comment_line(in::IOSTREAM)::Tuple{Bool, Int}
    c = Sgetcode(in)
    while c != -1 && !nt_is_eol(c)
        c = Sgetcode(in)
    end

    while nt_is_eol(c)
        c = Sgetcode(in)
    end

    return Sferror(in) == 0, c
end

# PORT: ntriples.c skip_eol
# DIVERGES: (3).
"Skip white space and the end of the line (ntriples.c)."
function skip_eol(ld::PL_local_data{T}, in::IOSTREAM, c::Int)::Tuple{Bool, Int} where {T}
    ok, c = nt_skip_ws(in, c)
    ok || return false, c

    c == Int('\n') && return true, c
    if c == Int('\r')
        if Speekcode(in) == Int('\n')
            Sgetcode(in)
        end
        return true, c
    end
    c == -1 && return true, c
    c == Int('#') && return skip_comment_line(in)

    return nt_syntax_error(ld, in, "end-of-line expected"), c
end

#                    ******************************
#                    *            READING         *
#                    ******************************

# PORT: ntriples.c ESCAPED_CODE as NT_ESCAPED_CODE
const NT_ESCAPED_CODE = -1

# PORT: ntriples.c read_hex
# DIVERGES: (3).
"Read `len` hexadecimal digits: `(NT_ESCAPED_CODE, code)`, or `(0, cp)` after the syntax error (ntriples.c)."
function read_hex(
    ld::PL_local_data{T}, in::IOSTREAM, cp::Int, len::Int
)::Tuple{Int, Int} where {T}
    c = UInt32(0)                                           # C's `unsigned int`

    while len > 0
        len -= 1
        c2 = Sgetcode(in)

        v0 = nt_hexd(c2)
        if v0 >= 0
            c <<= 4
            c += v0 % UInt32
        else
            return Int(nt_syntax_error(ld, in, "illegal unicode escape")), cp
        end
    end

    c > 0x10ffff && return Int(nt_syntax_error(ld, in, "illegal unicode escape")), cp

    return NT_ESCAPED_CODE, Int(c)
end

# PORT: ntriples.c get_iri_code
# DIVERGES: (3).
"The next code of an IRI: `(1, code)`, `(NT_ESCAPED_CODE, code)` or `(0, cp)` after the error (ntriples.c)."
function get_iri_code(
    ld::PL_local_data{T}, in::IOSTREAM, cp::Int
)::Tuple{Int, Int} where {T}
    c = Sgetcode(in)

    if c == Int('\r') || c == Int('\n')
        return Int(nt_syntax_error(ld, in, "newline in uriref")), cp
    elseif c == -1
        return Int(nt_syntax_error(ld, in, "EOF in uriref")), cp
    elseif c == Int('<') || c == Int('"') || c == Int('{') || c == Int('}') ||
        c == Int('|') || c == Int('^') || c == Int('`')
        return Int(nt_syntax_error(ld, in, "Illegal character in uriref")), cp
    elseif c == Int('\\')
        c2 = Sgetcode(in)

        c2 == Int('u') && return read_hex(ld, in, cp, 4)
        c2 == Int('U') && return read_hex(ld, in, cp, 8)
        return Int(nt_syntax_error(ld, in, "illegal escape")), cp
    else
        c > Int(' ') && return 1, c
        return Int(nt_syntax_error(ld, in, "Illegal control character in uriref")), cp
    end
end

# PORT: ntriples.c read_uniref
# DIVERGES: (1), (3).
"Read an IRI after its `<` and unify `subject` with its atom (ntriples.c)."
function read_uniref(
    ld::PL_local_data{T}, in::IOSTREAM, subject::term_t, cp::Int
)::Tuple{Bool, Int} where {T}
    c = -1
    buf = nt_string_buffer()
    nt_initBuf(buf)

    while true
        rc, c = get_iri_code(ld, in, c)
        if rc == 1
            if c == Int('>')
                ok = PL_unify_wchars(ld, subject, Int(PL_ATOM), nt_bufSize(buf), buf)
                return ok, Sgetcode(in)
            else
                nt_addBuf(buf, c) || return false, cp
            end
        elseif rc == NT_ESCAPED_CODE
            nt_addBuf(buf, c) || return false, cp
        else
            return false, cp
        end
    end
end

# PORT: ntriples.c read_node_id
# DIVERGES: (1), (3).
"Read a blank node label after its `_` and unify `subject` with `node(Label)` (ntriples.c)."
function read_node_id(
    ld::PL_local_data{T}, in::IOSTREAM, subject::term_t, cp::Int
)::Tuple{Bool, Int} where {T}
    c = Sgetcode(in)
    c != Int(':') && return nt_syntax_error(ld, in, "invalid nodeID"), cp

    c = Sgetcode(in)
    wcis_pn_chars_du(c) || return nt_syntax_error(ld, in, "invalid nodeID"), cp

    buf = nt_string_buffer()
    nt_initBuf(buf)
    nt_addBuf(buf, c)
    while true
        c = Sgetcode(in)

        if wcis_pn_chars(c)
            nt_addBuf(buf, c)
            continue
        end
        if c == Int('.')
            c2 = Speekcode(in)
            if wcis_pn_chars(c2) || c2 == Int('.')
                nt_addBuf(buf, c)
                continue
            end
        end

        av = PL_new_term_refs(ld, 1)
        rc =
            PL_unify_wchars(ld, av + 0, Int(PL_ATOM), nt_bufSize(buf), buf) &&
            PL_cons_functor_v(ld, subject, _nt_functor(ld, :node, 1), av)

        return rc, c
    end
end

# PORT: ntriples.c read_lan
# DIVERGES: (1), (3).
"Read a language tag after its `@` and unify `lan` with its atom (ntriples.c)."
function read_lan(
    ld::PL_local_data{T}, in::IOSTREAM, lan::term_t, cp::Int
)::Tuple{Bool, Int} where {T}
    c = Sgetcode(in)
    ok, c = nt_skip_ws(in, c)
    ok || return false, cp
    nt_is_lang_char1(c) ||
        return nt_syntax_error(ld, in, "language tag must start with a-zA-Z"), cp

    buf = nt_string_buffer()
    nt_initBuf(buf)
    nt_addBuf(buf, c)
    while true
        c = Sgetcode(in)
        nt_is_lang_char(c) || break
        nt_addBuf(buf, c)
    end
    while c == Int('-')
        nt_addBuf(buf, c)
        c = Sgetcode(in)
        nt_is_lang_char(c) || return nt_syntax_error(ld, in, "Illegal language tag"), cp
        nt_addBuf(buf, c)
        while true
            c = Sgetcode(in)
            nt_is_lang_char(c) || break
            nt_addBuf(buf, c)
        end
    end

    rc = PL_unify_wchars(ld, lan, Int(PL_ATOM), nt_bufSize(buf), buf)

    return rc, c
end

# PORT: ntriples.c read_subject
"Read a subject: an IRI or a blank node (ntriples.c)."
function read_subject(
    ld::PL_local_data{T}, in::IOSTREAM, subject::term_t, c::Int
)::Tuple{Bool, Int} where {T}
    c == Int('<') && return read_uniref(ld, in, subject, c)
    c == Int('_') && return read_node_id(ld, in, subject, c)
    return nt_syntax_error(ld, in, "subject expected"), c
end

# PORT: ntriples.c read_predicate
"Read a predicate: an IRI (ntriples.c)."
function read_predicate(
    ld::PL_local_data{T}, in::IOSTREAM, predicate::term_t, c::Int
)::Tuple{Bool, Int} where {T}
    c == Int('<') && return read_uniref(ld, in, predicate, c)
    return nt_syntax_error(ld, in, "predicate expected"), c
end

# PORT: ntriples.c read_graph
"Read a graph name: an IRI (ntriples.c)."
function read_graph(
    ld::PL_local_data{T}, in::IOSTREAM, graph::term_t, c::Int
)::Tuple{Bool, Int} where {T}
    c == Int('<') && return read_uniref(ld, in, graph, c)
    return nt_syntax_error(ld, in, "graph expected"), c
end

# PORT: ntriples.c wrap_literal
"`lit` becomes `literal(lit)` (ntriples.c)."
function wrap_literal(ld::PL_local_data{T}, lit::term_t)::Bool where {T}
    return PL_cons_functor_v(ld, lit, _nt_functor(ld, :literal, 1), lit)
end

# PORT: ntriples.c get_string_code
# DIVERGES: (3).
"The next code of a string: `(1, code)`, `(NT_ESCAPED_CODE, code)` or `(0, cp)` after the error (ntriples.c)."
function get_string_code(
    ld::PL_local_data{T}, in::IOSTREAM, cp::Int
)::Tuple{Int, Int} where {T}
    c = Sgetcode(in)

    if c == Int('\r') || c == Int('\n')
        return Int(nt_syntax_error(ld, in, "newline in string")), cp
    elseif c == Int('\\')
        c2 = Sgetcode(in)

        c2 == Int('b') && return NT_ESCAPED_CODE, Int('\b')
        c2 == Int('t') && return NT_ESCAPED_CODE, Int('\t')
        c2 == Int('f') && return NT_ESCAPED_CODE, Int('\f')
        c2 == Int('n') && return NT_ESCAPED_CODE, Int('\n')
        c2 == Int('r') && return NT_ESCAPED_CODE, Int('\r')
        c2 == Int('"') && return NT_ESCAPED_CODE, Int('"')
        c2 == Int('\'') && return NT_ESCAPED_CODE, Int('\'')
        c2 == Int('\\') && return NT_ESCAPED_CODE, Int('\\')
        c2 == Int('u') && return read_hex(ld, in, cp, 4)
        c2 == Int('U') && return read_hex(ld, in, cp, 8)
        return Int(nt_syntax_error(ld, in, "illegal escape")), cp
    else
        return 1, c
    end
end

# PORT: ntriples.c read_literal
# DIVERGES: (1), (3).
"Read a literal after its opening quote and unify `literal` with `literal(..)` (ntriples.c)."
function read_literal(
    ld::PL_local_data{T}, in::IOSTREAM, literal::term_t, cp::Int
)::Tuple{Bool, Int} where {T}
    c = -1
    buf = nt_string_buffer()
    nt_initBuf(buf)

    while true
        rc, c = get_string_code(ld, in, c)
        if rc == 1
            if c == Int('"')
                c = Sgetcode(in)

                ok, c = nt_skip_ws(in, c)
                ok || return false, cp

                if c == Int('@')
                    av = PL_new_term_refs(ld, 2)

                    ok, cp = read_lan(ld, in, av + 0, cp)
                    ok || return false, cp
                    ok =
                        PL_unify_wchars(ld, av + 1, Int(PL_ATOM), nt_bufSize(buf), buf) &&
                        PL_cons_functor_v(ld, literal, _nt_functor(ld, :lang, 2), av) &&
                        wrap_literal(ld, literal)
                    return ok, cp
                elseif c == Int('^')
                    c = Sgetcode(in)

                    c == Int('^') || return nt_syntax_error(ld, in, "^ expected"), cp
                    av = PL_new_term_refs(ld, 2)

                    c = Sgetcode(in)
                    ok, c = nt_skip_ws(in, c)
                    ok || return false, cp
                    c == Int('<') ||
                        return nt_syntax_error(ld, in, "datatype uriref expected"), cp
                    ok, cp = read_uniref(ld, in, av + 0, cp)
                    ok || return false, cp
                    ok =
                        PL_unify_wchars(ld, av + 1, Int(PL_ATOM), nt_bufSize(buf), buf) &&
                        PL_cons_functor_v(ld, literal, _nt_functor(ld, :type, 2), av) &&
                        wrap_literal(ld, literal)
                    return ok, cp
                else
                    ok =
                        PL_unify_wchars(ld, literal, Int(PL_ATOM), nt_bufSize(buf), buf) &&
                        wrap_literal(ld, literal)
                    return ok, c
                end
            elseif c == -1
                return nt_syntax_error(ld, in, "EOF in string"), cp
            elseif c == Int('\n') || c == Int('\r')
                return nt_syntax_error(ld, in, "newline in string"), cp
            else
                nt_addBuf(buf, c) || return false, cp
            end
        elseif rc == NT_ESCAPED_CODE
            nt_addBuf(buf, c) || return false, cp
        else
            return false, cp
        end
    end
end

# PORT: ntriples.c read_object
"Read an object: an IRI, a blank node or a literal (ntriples.c)."
function read_object(
    ld::PL_local_data{T}, in::IOSTREAM, object::term_t, c::Int
)::Tuple{Bool, Int} where {T}
    c == Int('<') && return read_uniref(ld, in, object, c)
    c == Int('_') && return read_node_id(ld, in, object, c)
    c == Int('"') && return read_literal(ld, in, object, c)
    return nt_syntax_error(ld, in, "object expected"), c
end

# PORT: ntriples.c check_full_stop
# DIVERGES: (3).
"The `.` that ends a tuple (ntriples.c)."
function check_full_stop(
    ld::PL_local_data{T}, in::IOSTREAM, c::Int
)::Tuple{Bool, Int} where {T}
    c == Int('.') && return true, Sgetcode(in)

    return nt_syntax_error(ld, in, "fullstop (.) expected"), c
end

# PORT: ntriples.c read_ntuple
# DIVERGES: C's labels `next` and `again` are loops.
"""
Read the next tuple of the stream `from` into `triple`: `triple/3` (`arity` 3), `quad/4` (4), either (0), or
`end_of_file` (ntriples.c).
"""
function read_ntuple(
    ld::PL_local_data{T}, from::term_t, triple::term_t, arity::Int
)::Bool where {T}
    in = PL_get_stream(ld, from, SIO_INPUT)
    in === nothing && return false

    c = Sgetcode(in)
    rc = false
    while true                                              # next:
        rc, c = nt_skip_ws(in, c)

        if rc
            if c == Int('#')
                ok, c = skip_comment_line(in)
                ok && continue
            elseif c == -1
                rc = PL_unify_atom(ld, triple, mk_sym(T, :end_of_file))
            elseif c < 128 && (nt_char_type0[c + 2] & TC_EL) != 0
                ok, c = skip_eol(ld, in, c)
                if ok
                    c = Sgetcode(in)
                    continue
                else
                    return false                            # as the C, this path returns directly
                end
            else
                av = PL_new_term_refs(ld, 5)                # room for quad

                rc, c = read_subject(ld, in, av + 1, c)
                if rc
                    rc, c = nt_skip_ws(in, c)
                end
                if rc
                    rc, c = read_predicate(ld, in, av + 2, c)
                end
                if rc
                    rc, c = nt_skip_ws(in, c)
                end
                if rc
                    rc, c = read_object(ld, in, av + 3, c)
                end
                if rc
                    rc, c = nt_skip_ws(in, c)
                end

                if rc
                    while arity != 3 && arity != 4          # again:
                        arity = c == Int('<') ? 4 : 3
                    end
                    if arity == 3
                        rc, c = check_full_stop(ld, in, c)
                        if rc
                            rc, c = skip_eol(ld, in, c)
                        end
                    else
                        rc, c = read_graph(ld, in, av + 4, c)
                        if rc
                            rc, c = nt_skip_ws(in, c)
                        end
                        if rc
                            rc, c = check_full_stop(ld, in, c)
                        end
                        if rc
                            rc, c = skip_eol(ld, in, c)
                        end
                    end
                end

                if rc
                    f = arity == 3 ? _nt_functor(ld, :triple, 3) : _nt_functor(ld, :quad, 4)

                    rc =
                        PL_cons_functor_v(ld, av + 0, f, av + 1) &&
                        PL_unify(ld, triple, av + 0)
                end
            end
        end
        break
    end

    return PL_release_stream(ld, in) && rc
end

# PORT: ntriples.c read_ntriple as pl_read_ntriple2_va
# (PL_register_foreign("read_ntriple", 2, read_ntriple, 0))
# DIVERGES: (4).
"`read_ntriple(+Stream, -Triple)` (ntriples.c)."
function pl_read_ntriple2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return read_ntuple(ld, PL__t0, PL__t0 + 1, 3) ? FTRUE : FFALSE
end

# PORT: ntriples.c read_nquad as pl_read_nquad2_va
# (PL_register_foreign("read_nquad", 2, read_nquad, 0))
# DIVERGES: (4).
"`read_nquad(+Stream, -Quad)` (ntriples.c)."
function pl_read_nquad2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return read_ntuple(ld, PL__t0, PL__t0 + 1, 4) ? FTRUE : FFALSE
end

# PORT: ntriples.c read_ntuple2 as pl_read_ntuple2_va
# (PL_register_foreign("read_ntuple", 2, read_ntuple2, 0))
# DIVERGES: (4).
"`read_ntuple(+Stream, -Tuple)` (ntriples.c)."
function pl_read_ntuple2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return read_ntuple(ld, PL__t0, PL__t0 + 1, 0) ? FTRUE : FFALSE
end

#                    ******************************
#                    *            INSTALL         *
#                    ******************************

# PORT: ntriples.c install_ntriples as ntriples_extension
# (PL_register_foreign of the three predicates, flags 0)
"ntriples.c's registration table."
const ntriples_extension = (
    PL_extension("read_ntriple", 2, pl_read_ntriple2_va, PL_FA_VARARGS),
    PL_extension("read_nquad", 2, pl_read_nquad2_va, PL_FA_VARARGS),
    PL_extension("read_ntuple", 2, pl_read_ntuple2_va, PL_FA_VARARGS)
)

# PORT: ntriples.c install_ntriples
# DIVERGES: (2), (4): binds each predicate into `m` at `_EXT_NTRIPLES_FIRST + k` (src/pl-ext.jl).
"Register the predicates of ntriples.c in the module `m` (ntriples.c `install_ntriples`)."
function install_ntriples(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(ntriples_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_NTRIPLES_FIRST + k, e.flags
        )
    end
    return nothing
end
