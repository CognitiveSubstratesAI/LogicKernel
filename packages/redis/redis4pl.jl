# UPSTREAM: swipl-devel packages/redis/redis4pl.c @ 7d9f58d29672
# CLASS: code
# COPYRIGHT: Copyright (c)  2020, SWI-Prolog Solutions b.v.
#
# S13REDIS: the foreign library redis4pl: reading and writing the RESP protocol on a stream. All of redis4pl.c, in its
# order. No server is needed: the predicates work on any stream.
#
# The differences from upstream, cited by number below:
# (1) a `charbuf` is a `Vector{UInt8}`: init_charbuf is `UInt8[]`, free_charbuf and ensure_space_charbuf are Julia's, and
#     a buffer cannot fail to grow.
# (2) the C statics (atoms, functors, `MIN_TAGGED_INTEGER`, `MAX_TAGGED_INTEGER`) do not exist: an atom or functor is
#     made where it is used, the two flags are read in each call. So the engine is an argument.
# (3) the fixed-arity predicates are registered as varargs.

# PORT: redis4pl.c redis_type_kind as REDIS_T_TEXT
const REDIS_T_TEXT = 0
const REDIS_T_TAGGED_INTEGER = 1
const REDIS_T_INTEGER = 2
const REDIS_T_FLOAT = 3
const REDIS_T_RATIONAL = 4
const REDIS_T_NUMBER = 5
const REDIS_T_AUTO = 6
const REDIS_T_PAIRS = 7
const REDIS_T_DICT = 8

# PORT: redis4pl.c redis_type
"The return type asked of a message (redis4pl.c `redis_type`)."
mutable struct redis_type
    kind::Int           # REDIS_T_*
    pltype::Int         # PL_*
    encoding::Int       # REP_*
end

# ORIGINAL: C's `redis_type rt[7]` indexed by pointer arithmetic; `rt` is a vector and a `redis_type *` its index.
# DIVERGES: the array grows where a nested type needs more than its 7 entries.
"The entry `i` (1-based) of the type array `rt`."
function _rt_at(rt::Vector{redis_type}, i::Int)::redis_type
    while length(rt) < i
        push!(rt, redis_type(REDIS_T_TEXT, 0, 0))
    end
    return rt[i]
end

# PORT: redis4pl.c LEN_STREAM as REDIS_LEN_STREAM
const REDIS_LEN_STREAM = -2
# PORT: redis4pl.c MSG_END as REDIS_MSG_END
const REDIS_MSG_END = -2

# ORIGINAL: C's `PL_new_functor(PL_new_atom(name), arity)`.
"The functor `name/arity`."
function _redis_functor(ld::PL_local_data{T}, name::Symbol, arity::Int)::UInt64 where {T}
    return PL_new_functor(ld, mk_sym(T, name), arity)
end

# ORIGINAL: C's `PL_is_functor(t, FUNCTOR_name_arity)`.
"Whether `t` is a term `name/arity`."
function _redis_is_functor(
    ld::PL_local_data{T}, t::term_t, name::Symbol, arity::Int
)::Bool where {T}
    return PL_is_functor(ld, t, mk_sym(T, name), arity)
end

#                    ******************************
#                    *       READ PRIMITIVES      *
#                    ******************************

# PORT: redis4pl.c empty_charbuf
"Make the buffer empty (redis4pl.c)."
function empty_charbuf(cb::Vector{UInt8})::Nothing
    empty!(cb)
    return nothing
end

# PORT: redis4pl.c add_byte_charbuf
# DIVERGES: (1), so never false.
"Add the byte `c` to the buffer (redis4pl.c)."
function add_byte_charbuf(cb::Vector{UInt8}, c::Integer)::Bool
    push!(cb, c % UInt8)
    return true
end

# PORT: redis4pl.c read_line as redis_read_line
# DIVERGES: (1); answers `false` where upstream answers NULL, else the bytes are in `cb`, 0-terminated.
"Read a line into `cb`; false after the error (redis4pl.c)."
function redis_read_line(
    ld::PL_local_data{T}, in::IOSTREAM, cb::Vector{UInt8}
)::Bool where {T}
    while true
        c = Sgetcode(in)

        c == -1 && return (unexpected_eof(ld, in); false)
        if c == Int('\r')
            add_byte_charbuf(cb, 0x00)
            Sgetcode(in) != Int('\n') && return (newline_expected(ld, in); false)
            return true
        end
        if c == Int('\n')
            add_byte_charbuf(cb, 0x00)
            return true
        end

        add_byte_charbuf(cb, c % UInt8)
    end
end

# PORT: redis4pl.c read_number_line
# DIVERGES: (1); `false` for NULL.
"Read a line that holds an integer (or `?`) into `cb`; false after the error (redis4pl.c)."
function read_number_line(
    ld::PL_local_data{T}, in::IOSTREAM, cb::Vector{UInt8}
)::Bool where {T}
    maxlen = 100

    while maxlen > 0
        maxlen -= 1
        c = Sgetcode(in)

        c == -1 && return (unexpected_eof(ld, in); false)
        if c == Int('\r')
            add_byte_charbuf(cb, 0x00)
            Sgetcode(in) != Int('\n') && return (newline_expected(ld, in); false)
            return true
        end
        if c == Int('\n')
            add_byte_charbuf(cb, 0x00)
            return true
        end
        if (c >= Int('0') && c <= Int('9')) ||
            ((c == Int('-') || c == Int('?')) && isempty(cb))
            add_byte_charbuf(cb, c % UInt8)
        else
            protocol_error(ld, in, "integer_expected")
            return false
        end
    end

    protocol_error(ld, in, "integer_maxlen")
    return false
end

#                    ******************************
#                    *            ERRORS          *
#                    ******************************

# PORT: redis4pl.c protocol_error
# If the stream is in error state, the read failed due to an I/O error or an exception raised while waiting for input (e.g.,
# unwind(halt(_)) from halt/1): no protocol error then, so that PL_release_stream() reports the real problem. SYNC 11.0.4: 7d9f58d
"Raise the syntax error `msg` of the stream; false (redis4pl.c)."
function protocol_error(ld::PL_local_data{T}, in::IOSTREAM, msg::String)::Bool where {T}
    Sferror(in) != 0 && return false
    PL_syntax_error(ld, msg, in)
    return false
end

# PORT: redis4pl.c unexpected_eof
"`syntax_error(unexpected_eof)` (redis4pl.c)."
function unexpected_eof(ld::PL_local_data, in::IOSTREAM)::Bool
    return protocol_error(ld, in, "unexpected_eof")
end

# PORT: redis4pl.c newline_expected
"`syntax_error(newline_expected)` (redis4pl.c)."
function newline_expected(ld::PL_local_data, in::IOSTREAM)::Bool
    return protocol_error(ld, in, "newline_expected")
end

# PORT: redis4pl.c redis_error
# SYNC: 10.1.21 899d1a6
# DIVERGES: the text is `s[1:len]`.
"""
`redis_error()` returns an error in `msg`. `msg` is 0 if this happens inside a nested term: then it is raised as an
exception (redis4pl.c).
"""
function redis_error(
    ld::PL_local_data{T}, s::Vector{UInt8}, len::Int, msg::term_t
)::Bool where {T}
    q = 0
    while q < len && UInt8('A') <= s[q + 1] <= UInt8('Z')
        s[q + 1] += UInt8('a') - UInt8('A')
        q += 1
    end

    ex = msg != 0 ? msg : PL_new_term_ref(ld)

    code = PL_new_term_ref(ld)
    code == 0 && return false
    text = PL_new_term_ref(ld)
    text == 0 && return false
    PL_unify_chars(ld, code, Int(PL_ATOM), q, s[1:q]) || return false
    if q < len && s[q + 1] == UInt8(' ')
        q += 1
    end

    if PL_unify_chars(ld, text, Int(PL_STRING), len - q, s[(q + 1):len]) &&
        PL_unify_term(
        _query_gd(ld), ld, ex,
        PL_FUNCTOR_CHARS, codeunits("error"), 2,
        PL_FUNCTOR_CHARS, codeunits("redis_error"), 2,
        PL_TERM, code,
        PL_TERM, text,
        PL_VARIABLE
    )
        msg != 0 && return true
        return PL_raise_exception(ld, ex)
    end
    return false
end

#                    ******************************
#                    *         READ MESSAGE       *
#                    ******************************

# PORT: redis4pl.c is_number_kind
"Whether `kind` is one of the numeric kinds (redis4pl.c)."
is_number_kind(kind::Int)::Bool =
    kind >= REDIS_T_TAGGED_INTEGER && kind <= REDIS_T_NUMBER

# ORIGINAL: C's `errno = 0; strtoll(s, &end, 10)` on the 0-terminated line in `cb`.
"The integer at the start of `cb`, the (1-based) index of the first byte after it, and `errno`."
function _redis_strtoll(cb::Vector{UInt8})::Tuple{Int64, Int, Int}
    endp = Ref{Ptr{UInt8}}(C_NULL)
    GC.@preserve cb begin
        p = pointer(cb)
        Libc.errno(0)
        v = ccall(:strtoll, Clonglong, (Ptr{UInt8}, Ptr{Ptr{UInt8}}, Cint), p, endp, 10)
        eno = Libc.errno()
        return (Int64(v), 1 + Int(endp[] - p), Int(eno))
    end
end

# PORT: redis4pl.c read_number
# DIVERGES: answers `(ok, value)`.
"Read an integer line (redis4pl.c)."
function read_number(
    ld::PL_local_data{T}, in::IOSTREAM, cb::Vector{UInt8}
)::Tuple{Bool, Int64} where {T}
    read_number_line(ld, in, cb) || return (false, 0)
    v, e = _redis_strtoll(cb)
    cb[e] != 0x00 && return (newline_expected(ld, in), 0)
    return (true, v)
end

# PORT: redis4pl.c read_length
# DIVERGES: answers `(ok, value)`.
"Read a length line: an integer, or `?` for a streamed value (redis4pl.c)."
function read_length(
    ld::PL_local_data{T}, in::IOSTREAM, cb::Vector{UInt8}
)::Tuple{Bool, Int64} where {T}
    read_number_line(ld, in, cb) || return (false, 0)
    cb[1] == UInt8('?') && return (true, Int64(REDIS_LEN_STREAM))
    v, e = _redis_strtoll(cb)
    cb[e] != 0x00 && return (newline_expected(ld, in), 0)
    return (true, v)
end

# PORT: redis4pl.c read_double
# SYNC: 10.1.21 899d1a6
# DIVERGES: answers `(ok, value)`.
"Read a double line (redis4pl.c)."
function read_double(
    ld::PL_local_data{T}, in::IOSTREAM, cb::Vector{UInt8}
)::Tuple{Bool, Float64} where {T}
    redis_read_line(ld, in, cb) || return (false, 0.0)
    if cb == b"inf\0"
        v = Inf
    elseif cb == b"-inf\0"
        v = -Inf
    else
        v, e, _ = _strtod(cb, 1)
        (e == 1 || _byte(cb, e) != 0) &&
            return (protocol_error(ld, in, "float_expected"), 0.0)
    end
    return (true, v)
end

# PORT: redis4pl.c expect_crlf
"Consume CR LF (or LF); false after the error (redis4pl.c)."
function expect_crlf(ld::PL_local_data, in::IOSTREAM)::Bool
    c = Sgetcode(in)
    if c == Int('\r')
        Sgetcode(in) != Int('\n') && return newline_expected(ld, in)
    elseif c != Int('\n')
        return newline_expected(ld, in)
    end
    return true
end

# PORT: redis4pl.c read_chunk
# DIVERGES: (1).
"Append `len` bytes of `in` to `cb` and consume the line end (redis4pl.c)."
function read_chunk(
    ld::PL_local_data{T}, in::IOSTREAM, cb::Vector{UInt8}, len::Int64
)::Bool where {T}
    i = 0
    while i < len
        c = Sgetc(in)
        c == -1 && return unexpected_eof(ld, in)
        add_byte_charbuf(cb, c % UInt8)
        i += 1
    end
    return expect_crlf(ld, in)
end

# PORT: redis4pl.c read_bulk
"Read a bulk string into `cb`: 0 after an error, 1 read, -1 got nil (redis4pl.c)."
function read_bulk(ld::PL_local_data{T}, in::IOSTREAM, cb::Vector{UInt8})::Int where {T}
    ok, v = read_length(ld, in, cb)
    ok || return 0

    if v == REDIS_LEN_STREAM                # RESP3 Streamed string
        empty_charbuf(cb)
        nbuf = UInt8[]
        while true
            Sgetc(in) != Int(';') && return Int(protocol_error(ld, in, "; expected"))
            empty_charbuf(nbuf)
            nok, chlen = read_number(ld, in, nbuf)
            nok || return 0
            chlen == 0 && return 1
            read_chunk(ld, in, cb, chlen) || return 0
        end
    else
        v == -1 && return -1                # RESP2 nil
        empty_charbuf(cb)
        return Int(read_chunk(ld, in, cb, v))
    end
end

# PORT: redis4pl.c dict_from_pairs
# DIVERGES: the predicate is looked up in each call (no `static`).
"`dict_pairs(Map, _, Pairs)` (redis4pl.c)."
function dict_from_pairs(
    ld::PL_local_data{T}, map::term_t, pairs::term_t
)::Bool where {T}
    av = PL_new_term_refs(ld, 3)
    pred = PL_predicate(ld, "dict_pairs", 3, "system")

    return PL_put_term(ld, av + 0, map) &&
           PL_put_term(ld, av + 2, pairs) &&
           PL_call_predicate(
               _query_gd(ld), ld, nothing, UInt32(PL_Q_PASS_EXCEPTION), pred, av
           )
end

# PORT: redis4pl.c map_length_error
"Unify `error` with `error(domain_error(redis_map_length, Len), _)` (redis4pl.c)."
function map_length_error(
    ld::PL_local_data{T}, error_t::term_t, len::Int64
)::Bool where {T}
    return PL_unify_term(
        _query_gd(ld), ld, error_t,
        PL_FUNCTOR_CHARS, codeunits("error"), 2,
        PL_FUNCTOR_CHARS, codeunits("domain_error"), 2,
        PL_CHARS, codeunits("redis_map_length"),
        PL_INT64, len,
        PL_VARIABLE
    )
end

# ORIGINAL: C's `PL_unify_term(head, PL_FUNCTOR, FUNCTOR_pair2, PL_TERM, k, PL_TERM, v)`.
"Unify `head` with `k-v`."
function _redis_unify_pair(
    ld::PL_local_data{T}, head::term_t, k::term_t, v::term_t
)::Bool where {T}
    return PL_unify_term(
        _query_gd(ld), ld, head, PL_FUNCTOR, _redis_functor(ld, :-, 2),
        PL_TERM, k, PL_TERM, v
    )
end

# PORT: redis4pl.c read_map
# SYNC: 10.1.21 899d1a6
# DIVERGES: `type` is `(rt, ti)`.
"Read a map to a pair list (redis4pl.c)."
function read_map(
    ld::PL_local_data{T}, in::IOSTREAM, cb::Vector{UInt8}, map::term_t, error_t::term_t,
    rt::Vector{redis_type}, ti::Int, from_array::Bool, depth::Int
)::Bool where {T}
    pairs = map
    kind = _rt_at(rt, ti).kind

    if kind == REDIS_T_PAIRS || kind == REDIS_T_DICT
        key_type = ti + 1
        value_type = ti + 4
        kind == REDIS_T_DICT && (pairs = PL_new_term_ref(ld))
    else
        key_type = ti
        value_type = ti
    end

    empty_charbuf(cb)
    ok, v = read_length(ld, in, cb)
    ok || return false

    local rc::Bool
    if v == REDIS_LEN_STREAM
        head = PL_new_term_ref(ld)
        tail = PL_copy_term_ref(ld, pairs)
        pav = PL_new_term_refs(ld, 2)

        while true
            PL_put_variable(ld, pav + 0) || return false
            r = redis_read_stream(ld, in, pav + 0, error_t, term_t(0), rt, key_type, depth)
            r == 0 && return false
            r == REDIS_MSG_END && break
            if PL_unify_list(ld, tail, head, tail) && PL_put_variable(ld, pav + 1)
                r = redis_read_stream(
                    ld, in, pav + 1, error_t, term_t(0), rt, value_type, depth
                )
                if r != 0
                    r == REDIS_MSG_END && return protocol_error(ld, in, "map_length")

                    _redis_unify_pair(ld, head, pav + 0, pav + 1) || return false
                    continue
                end
            end
            return false
        end

        rc = PL_unify_nil(ld, tail)
    else
        if from_array
            rem(v, 2) != 0 && return map_length_error(ld, error_t, v)
            v = div(v, 2)
        end

        head = PL_new_term_ref(ld)
        tail = PL_copy_term_ref(ld, pairs)
        pav = PL_new_term_refs(ld, 2)

        v == -1 && return PL_unify_atom(ld, map, mk_sym(T, :nil))  # Can this happen?

        i = 0
        while i < v
            if !PL_unify_list(ld, tail, head, tail) ||
                !PL_put_variable(ld, pav + 0) ||
                !PL_put_variable(ld, pav + 1) ||
                redis_read_stream(
                    ld, in, pav + 0, error_t, term_t(0), rt, key_type, depth
                ) == 0 ||
                redis_read_stream(
                    ld, in, pav + 1, error_t, term_t(0), rt, value_type, depth
                ) == 0 ||
                !_redis_unify_pair(ld, head, pav + 0, pav + 1)
                return false
            end
            i += 1
        end

        rc = PL_unify_nil(ld, tail)
    end

    if rc && _rt_at(rt, ti).kind == REDIS_T_DICT
        rc = dict_from_pairs(ld, map, pairs)
    end

    return rc
end

# PORT: redis4pl.c read_array
# SYNC: 10.1.21 899d1a6
# DIVERGES: `type` is `(rt, ti)`.
"Read an array to a list (redis4pl.c)."
function read_array(
    ld::PL_local_data{T}, in::IOSTREAM, cb::Vector{UInt8}, array::term_t, error_t::term_t,
    rt::Vector{redis_type}, ti::Int, depth::Int
)::Bool where {T}
    kind = _rt_at(rt, ti).kind
    if kind == REDIS_T_PAIRS || kind == REDIS_T_DICT
        return read_map(ld, in, cb, array, error_t, rt, ti, true, depth)
    end

    empty_charbuf(cb)
    ok, v = read_length(ld, in, cb)
    ok || return false

    if v == REDIS_LEN_STREAM
        head = PL_new_term_ref(ld)
        tail = PL_copy_term_ref(ld, array)
        tmp = PL_new_term_ref(ld)

        while true
            r = redis_read_stream(ld, in, tmp, error_t, term_t(0), rt, ti, depth)
            r == 0 && return false
            r == REDIS_MSG_END && break
            if !PL_unify_list(ld, tail, head, tail) || !PL_unify(ld, head, tmp)
                return false
            end
        end

        return PL_unify_nil(ld, tail)
    else
        head = PL_new_term_ref(ld)
        tail = PL_copy_term_ref(ld, array)

        v == -1 && return PL_unify_atom(ld, array, mk_sym(T, :nil))

        i = 0
        while i < v
            if !PL_unify_list(ld, tail, head, tail) ||
                redis_read_stream(ld, in, head, error_t, term_t(0), rt, ti, depth) == 0
                return false
            end
            i += 1
        end

        return PL_unify_nil(ld, tail)
    end
end

# PORT: redis4pl.c type_name
"The name of the kind of `type` (redis4pl.c)."
function type_name(type::redis_type)::String
    k = type.kind
    k == REDIS_T_TAGGED_INTEGER && return "tagged_integer"
    k == REDIS_T_INTEGER && return "integer"
    k == REDIS_T_FLOAT && return "float"
    k == REDIS_T_RATIONAL && return "rational"
    k == REDIS_T_NUMBER && return "number"
    k == REDIS_T_PAIRS && return "pairs"
    k == REDIS_T_DICT && return "dict"
    return "unknown"
end

# PORT: redis4pl.c ntype as REDIS_N_INTEGER
const REDIS_N_INTEGER = 0
const REDIS_N_RATIONAL = 1
const REDIS_N_FLOAT = 2

# PORT: redis4pl.c str_is_number
# DIVERGES: answers the `ntype`, or -1 where upstream answers FALSE; the text is `data[1:len]`.
"Whether the text is a number, and of which kind (redis4pl.c)."
function str_is_number(len::Int, data::Vector{UInt8})::Int
    isnum = false
    signok = true
    has_dot = false
    has_e = false
    israt = false

    for i in 1:len
        c = data[i]
        if (c == UInt8('+') || c == UInt8('-')) && signok
            signok = false
            continue
        end
        if UInt8('0') <= c <= UInt8('9')
            isnum = true
            signok = false
            continue
        end
        if c == UInt8('.') && isnum && !has_dot && !israt
            has_dot = true
            signok = false
            continue
        end
        if (c == UInt8('e') || c == UInt8('E')) && isnum && !has_e && !israt
            has_e = true
            signok = true
            continue
        end
        if c == UInt8('r') && isnum && !has_e && !has_dot && !israt
            israt = true
            continue
        end

        return -1
    end

    isnum || return -1
    israt && return REDIS_N_RATIONAL
    (has_dot || has_e) && return REDIS_N_FLOAT
    return REDIS_N_INTEGER
end

# PORT: redis4pl.c compatible_num
"Whether a number of kind `nt` may be returned as `kind` (redis4pl.c)."
function compatible_num(nt::Int, kind::Int)::Bool
    if kind == REDIS_T_INTEGER || kind == REDIS_T_TAGGED_INTEGER
        return nt == REDIS_N_INTEGER
    elseif kind == REDIS_T_RATIONAL
        return nt == REDIS_N_INTEGER || nt == REDIS_N_RATIONAL
    elseif kind == REDIS_T_FLOAT || kind == REDIS_T_NUMBER
        return true
    end
    error("compatible_num: not a numeric kind: $kind")          # assert(0)
end

# PORT: redis4pl.c is_tagged_integer
# DIVERGES: (2).
"Whether `t` holds an integer in the tagged range (redis4pl.c)."
function is_tagged_integer(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    i = PL_get_int64(ld, t)
    i === nothing && return false
    gd = _query_gd(ld)
    lo = PL_current_prolog_flag(gd, mk_sym(T, :min_tagged_integer), :integer)
    hi = PL_current_prolog_flag(gd, mk_sym(T, :max_tagged_integer), :integer)
    return i >= (lo::Int) && i <= (hi::Int)
end

# PORT: redis4pl.c return_type_error
"Unify `error` with `error(Etype(Type, Text), _)` (redis4pl.c)."
function return_type_error(
    ld::PL_local_data{T}, error_t::term_t, etype::String, type::redis_type, len::Int,
    data::Vector{UInt8}
)::Bool where {T}
    t = PL_new_term_ref(ld)
    return t != 0 &&
           PL_unify_chars(ld, t, Int(PL_STRING) | Int(REP_UTF8), len, data) &&
           PL_unify_term(
               _query_gd(ld), ld, error_t,
               PL_FUNCTOR_CHARS, codeunits("error"), 2,
               PL_FUNCTOR_CHARS, codeunits(etype), 2,
               PL_CHARS, codeunits(type_name(type)),
               PL_TERM, t,
               PL_VARIABLE
           )
end

# PORT: redis4pl.c fixup_number
"Check the number `t` against `type` and unify `message` with it, else `error` with the error (redis4pl.c)."
function fixup_number(
    ld::PL_local_data{T}, t::term_t, message::term_t, error_t::term_t, len::Int,
    data::Vector{UInt8}, type::redis_type
)::Bool where {T}
    error_name = "type_error"
    rc = false

    if type.kind == REDIS_T_INTEGER
        rc = PL_is_integer(ld, t)
    elseif type.kind == REDIS_T_TAGGED_INTEGER
        rc = is_tagged_integer(ld, t)
        !rc && PL_is_integer(ld, t) && (error_name = "domain_error")
    elseif type.kind == REDIS_T_FLOAT
        rc = PL_is_float(ld, t)
        if !rc
            d = PL_get_float(ld, t)
            rc = d !== nothing && PL_put_float(ld, t, d)
        end
    elseif type.kind == REDIS_T_RATIONAL
        rc = PL_is_rational(ld, t)
    elseif type.kind == REDIS_T_NUMBER
        rc = PL_is_number(ld, t)
    else
        error("fixup_number: not a numeric kind: $(type.kind)")    # assert(0)
    end

    if rc
        return PL_unify(ld, message, t)
    else
        return return_type_error(ld, error_t, error_name, type, len, data)
    end
end

# PORT: redis4pl.c unify_bulk
# SYNC: 10.1.21 899d1a6
# DIVERGES: the bulk is `data[1:len]`; `type` is `(rt, ti)`.
"Unify `message` with the bulk string as the type asks (redis4pl.c)."
function unify_bulk(
    ld::PL_local_data{T}, message::term_t, error_t::term_t, len::Int,
    data::Vector{UInt8}, rt::Vector{redis_type}, ti::Int
)::Bool where {T}
    if len > 3 && data[1] == 0x00 && data[3] == 0x00
        if data[2] == UInt8('T')
            t = PL_new_term_ref(ld)
            return t != 0 &&
                   PL_put_term_from_chars(
                       ld, t, UInt32(REP_UTF8 | CVT_EXCEPTION), len - 3, data[4:len]
                   ) &&
                   PL_unify(ld, message, t) &&
                   (PL_reset_term_refs(ld, t); true)
        end
    end

    type = _rt_at(rt, ti)
    if type.kind == REDIS_T_TEXT
        return PL_unify_chars(ld, message, type.pltype | type.encoding, len, data[1:len])
    elseif type.kind == REDIS_T_AUTO
        ntype = _rt_at(rt, ti + 2)
        nt = str_is_number(len, data)

        if nt >= 0 && compatible_num(nt, ntype.kind)
            t = PL_new_term_ref(ld)
            if t != 0 && PL_put_term_from_chars(
                ld, t, UInt32(REP_ISO_LATIN_1 | CVT_EXCEPTION), len, data[1:len]
            )
                if !(ntype.kind == REDIS_T_TAGGED_INTEGER && !is_tagged_integer(ld, t))
                    return fixup_number(ld, t, message, error_t, len, data, ntype)
                end
            else
                return false
            end
        end
        ttype = _rt_at(rt, ti + 1)                                  # as_text:
        return PL_unify_chars(ld, message, ttype.pltype | ttype.encoding, len, data[1:len])
    elseif type.kind >= REDIS_T_TAGGED_INTEGER && type.kind <= REDIS_T_NUMBER
        str_is_number(len, data) < 0 &&
            return return_type_error(ld, error_t, "type_error", type, len, data)

        t = PL_new_term_ref(ld)
        return t != 0 &&
               PL_put_term_from_chars(
                   ld, t, UInt32(REP_ISO_LATIN_1 | CVT_EXCEPTION), len, data[1:len]
               ) &&
               fixup_number(ld, t, message, error_t, len, data, type)
    else
        return return_type_error(ld, error_t, "type_error", type, len, data)
    end
end

# PORT: redis4pl.c unify_big_integer
# SYNC: 10.1.21 899d1a6
# DIVERGES: `s` is the 0-terminated line in a byte vector.
"Unify `message` with the integer `s` holds, an optional `-` followed by digits (redis4pl.c)."
function unify_big_integer(
    ld::PL_local_data{T}, in::IOSTREAM, message::term_t, s::Vector{UInt8}
)::Bool where {T}
    q = 1

    s[q] == UInt8('-') && (q += 1)
    s[q] == 0x00 && return protocol_error(ld, in, "integer_expected")
    while s[q] != 0x00
        UInt8('0') <= s[q] <= UInt8('9') ||
            return protocol_error(ld, in, "integer_expected")
        q += 1
    end

    t = PL_new_term_ref(ld)
    return t != 0 &&
           PL_put_term_from_chars(
               ld, t, UInt32(REP_ISO_LATIN_1 | CVT_EXCEPTION), q - 1, s[1:(q - 1)]
           ) &&
           PL_unify(ld, message, t) &&
           (PL_reset_term_refs(ld, t); true)
end

# PORT: redis4pl.c MAX_NESTING_DEPTH as REDIS_MAX_NESTING_DEPTH
# SYNC: 10.1.21 899d1a6
const REDIS_MAX_NESTING_DEPTH = 256         # max nesting of aggregates

# PORT: redis4pl.c redis_read_stream
# SYNC: 10.1.21 899d1a6
# DIVERGES: answers 0 (FALSE), 1 (TRUE) or `REDIS_MSG_END`; `type` is `(rt, ti)`.
"Read one message of the protocol (redis4pl.c)."
function redis_read_stream(
    ld::PL_local_data{T}, in::IOSTREAM, message::term_t, error_t::term_t, push::term_t,
    rt::Vector{redis_type}, ti::Int, depth::Int
)::Int where {T}
    rc = 1

    depth += 1
    depth > REDIS_MAX_NESTING_DEPTH &&
        return Int(protocol_error(ld, in, "max_nesting_depth"))

    c0 = Sgetcode(in)
    cb = UInt8[]

    if c0 == Int('-')
        if !redis_read_line(ld, in, cb)
            rc = 0
        else
            n = findfirst(==(0x00), cb)::Int - 1    # strlen(s)
            rc = Int(redis_error(ld, cb, n, error_t))
        end
    elseif c0 == Int('!')                           # RESP3 Blob error
        rc = read_bulk(ld, in, cb)
        if rc != 0
            if rc == -1
                rc = Int(protocol_error(ld, in, "nil_error"))
            else
                rc = Int(redis_error(ld, cb, length(cb), error_t))
            end
        end
    elseif c0 == Int('+')
        if !redis_read_line(ld, in, cb)
            rc = 0
        else
            n = findfirst(==(0x00), cb)::Int - 1
            s = cb[1:n]
            for i in eachindex(s)
                UInt8('A') <= s[i] <= UInt8('Z') && (s[i] += 0x20)
            end
            rc = Int(
                PL_unify_term(
                    _query_gd(ld), ld, message,
                    PL_FUNCTOR, _redis_functor(ld, :status, 1), PL_UTF8_CHARS, s
                )
            )
        end
    elseif c0 == Int(':')
        if !read_number_line(ld, in, cb)
            rc = 0
        else
            v, e, eno = _redis_strtoll(cb)
            if e == 1 || cb[e] != 0x00
                rc = Int(protocol_error(ld, in, "integer_expected"))
            elseif eno == Libc.ERANGE
                rc = Int(unify_big_integer(ld, in, message, cb))
            else
                rc = Int(PL_unify_int64(ld, message, v))
            end
        end
    elseif c0 == Int(',')                           # RESP3 double response
        ok, d = read_double(ld, in, cb)
        rc = Int(ok && PL_unify_float(ld, message, d))
    elseif c0 == Int('(')                           # RESP3 Big number
        if !redis_read_line(ld, in, cb)
            rc = 0
        else
            rc = Int(unify_big_integer(ld, in, message, cb))
        end
    elseif c0 == Int('#')                           # RESP3 boolean
        c = Sgetcode(in)
        rc = Int(expect_crlf(ld, in))
        if rc != 0
            if c == Int('t') || c == Int('f')
                rc = Int(PL_unify_bool(ld, message, c == Int('t')))
            else
                rc = Int(protocol_error(ld, in, "boolean_expected"))
            end
        end
    elseif c0 == Int('$')
        rc = read_bulk(ld, in, cb)
        if rc == -1
            rc = Int(PL_unify_atom(ld, message, mk_sym(T, :nil)))
        elseif rc != 0
            rc = Int(unify_bulk(ld, message, error_t, length(cb), cb, rt, ti))
        end
    elseif c0 == Int('=')                           # RESP3 Verbatim string
        rc = read_bulk(ld, in, cb)
        if rc != 0
            if rc == -1
                rc = Int(PL_unify_atom(ld, message, mk_sym(T, :nil)))
            elseif length(cb) < 4 || cb[4] != UInt8(':')
                rc = Int(protocol_error(ld, in, "verbatim_string"))
            else
                data = cb[5:end]
                rc = Int(unify_bulk(ld, message, error_t, length(data), data, rt, ti))
            end
        end
    elseif c0 == Int('~') || c0 == Int('*')         # RESP3 set, Array
        rc = Int(read_array(ld, in, cb, message, error_t, rt, ti, depth))
    elseif c0 == Int('>')                           # RESP3 push
        if push == 0                                # only on toplevel term
            rc = Int(protocol_error(ld, in, "nested_push"))
        else
            t = PL_new_term_ref(ld)
            rc = Int(
                t != 0 &&
                    PL_unify_list(ld, push, t, push) &&
                    read_array(ld, in, cb, t, error_t, rt, ti, depth) &&
                    (PL_reset_term_refs(ld, t); true)
            )
        end
    elseif c0 == Int('|')                           # RESP3 attrib
        attrib = PL_new_term_ref(ld)
        msg = PL_new_term_ref(ld)
        rc = Int(
            read_map(ld, in, cb, attrib, error_t, rt, ti, false, depth) &&
                redis_read_stream(ld, in, msg, error_t, term_t(0), rt, ti, depth) != 0 &&
                PL_unify_term(
                    _query_gd(ld), ld, message,
                    PL_FUNCTOR, _redis_functor(ld, Symbol("\$REDISATTRIB\$"), 2),
                    PL_TERM, attrib, PL_TERM, msg
                )
        )
    elseif c0 == Int('%')                           # RESP3 map
        rc = Int(read_map(ld, in, cb, message, error_t, rt, ti, false, depth))
    elseif c0 == Int('_')                           # RESP3 nil
        rc = Int(expect_crlf(ld, in) && PL_unify_atom(ld, message, mk_sym(T, :nil)))
    elseif c0 == Int('.')
        if push == 0 && expect_crlf(ld, in)
            rc = REDIS_MSG_END
        else
            rc = Int(protocol_error(ld, in, "unexpected_code"))
        end
    elseif c0 == -1
        rc = Int(unexpected_eof(ld, in))
    else
        rc = Int(protocol_error(ld, in, "unexpected_code"))
    end

    return rc
end

# PORT: redis4pl.c AS_TOP as REDIS_AS_TOP
const REDIS_AS_TOP = Int(0x0001)
# PORT: redis4pl.c AS_PAIR_KEY as REDIS_AS_PAIR_KEY
const REDIS_AS_PAIR_KEY = Int(0x0002)
# PORT: redis4pl.c AS_PAIR_VALUE as REDIS_AS_PAIR_VALUE
const REDIS_AS_PAIR_VALUE = Int(0x0004)
# PORT: redis4pl.c AS_AUTO_TEXT as REDIS_AS_AUTO_TEXT
const REDIS_AS_AUTO_TEXT = Int(0x0008)
# PORT: redis4pl.c AS_AUTO_NUMBER as REDIS_AS_AUTO_NUMBER
const REDIS_AS_AUTO_NUMBER = Int(0x0010)

# ORIGINAL: the assignment of kind, pltype and encoding to one entry of the type array.
"Set the entry `i` of `rt`."
function _rt_set(
    rt::Vector{redis_type}, i::Int, kind::Int, pltype::Int, encoding::Int
)::Nothing
    e = _rt_at(rt, i)
    e.kind = kind
    e.pltype = pltype
    e.encoding = encoding
    return nothing
end

# PORT: redis4pl.c get_as_type
# DIVERGES: `type` is `(rt, ti)`.
"Fill the type array from the type term `t` (redis4pl.c)."
function get_as_type(
    ld::PL_local_data{T}, t::term_t, rt::Vector{redis_type}, ti::Int, flags::Int
)::Bool where {T}
    type = _rt_at(rt, ti)
    type.kind = REDIS_T_TEXT
    type.pltype = (flags & REDIS_AS_PAIR_KEY) != 0 ? Int(PL_ATOM) : Int(PL_STRING)
    type.encoding = Int(REP_UTF8)

    na = PL_get_name_arity(ld, t)
    if na !== nothing
        name, arity = na
        is = (s::Symbol) -> _sym_is(name, s)

        if is(:atom)
            type.pltype = Int(PL_ATOM)
        elseif is(:string)
            type.pltype = Int(PL_STRING)
        elseif is(:bytes)
            type.pltype = Int(PL_CODE_LIST)
            type.encoding = Int(REP_ISO_LATIN_1)
        elseif is(:codes)
            type.pltype = Int(PL_CODE_LIST)
        elseif is(:chars)
            type.pltype = Int(PL_CHAR_LIST)
        elseif is(:integer) && arity == 0
            type.kind = REDIS_T_INTEGER
        elseif is(:tagged_integer) && arity == 0
            type.kind = REDIS_T_TAGGED_INTEGER
        elseif is(:float) && arity == 0
            type.kind = REDIS_T_FLOAT
        elseif is(:rational) && arity == 0
            type.kind = REDIS_T_RATIONAL
        elseif is(:number) && arity == 0
            type.kind = REDIS_T_NUMBER
        elseif is(:auto) && (arity == 0 || arity == 2)
            type.kind = REDIS_T_AUTO

            if arity == 0
                _rt_set(rt, ti + 1, REDIS_T_TEXT, Int(PL_ATOM), Int(REP_UTF8))
                _rt_at(rt, ti + 2).kind = REDIS_T_NUMBER
            else
                arg = PL_new_term_ref(ld)

                return PL_get_arg(ld, 1, t, arg) &&
                       get_as_type(ld, arg, rt, ti + 1, REDIS_AS_AUTO_TEXT) &&
                       PL_get_arg(ld, 2, t, arg) &&
                       get_as_type(ld, arg, rt, ti + 2, REDIS_AS_AUTO_NUMBER)
            end
        elseif is(:dict_key) && arity == 0
            type.kind = REDIS_T_AUTO
            _rt_set(rt, ti + 1, REDIS_T_TEXT, Int(PL_ATOM), Int(REP_UTF8))
            _rt_at(rt, ti + 2).kind = REDIS_T_TAGGED_INTEGER
        elseif (is(:pairs) || is(:dict)) && arity == 2 && (flags & REDIS_AS_TOP) != 0
            arg = PL_new_term_ref(ld)

            type.kind = is(:pairs) ? REDIS_T_PAIRS : REDIS_T_DICT
            if !(
                PL_get_arg(ld, 1, t, arg) &&
                get_as_type(ld, arg, rt, ti + 1, REDIS_AS_PAIR_KEY) &&
                PL_get_arg(ld, 2, t, arg) &&
                get_as_type(ld, arg, rt, ti + 4, REDIS_AS_PAIR_VALUE)
            )
                return false
            end
        elseif is(:dict) && arity == 1 && (flags & REDIS_AS_TOP) != 0
            arg = PL_new_term_ref(ld)

            type.kind = REDIS_T_DICT
            _rt_at(rt, ti + 1).kind = REDIS_T_AUTO
            _rt_set(rt, ti + 2, REDIS_T_TEXT, Int(PL_ATOM), Int(REP_UTF8))
            _rt_at(rt, ti + 3).kind = REDIS_T_TAGGED_INTEGER

            if !(
                PL_get_arg(ld, 1, t, arg) &&
                get_as_type(ld, arg, rt, ti + 4, REDIS_AS_PAIR_VALUE)
            )
                return false
            end
        else
            return PL_domain_error(ld, "redis_type", t)
        end

        if ((flags & REDIS_AS_AUTO_NUMBER) != 0 && !is_number_kind(type.kind)) ||
            ((flags & REDIS_AS_AUTO_TEXT) != 0 && type.kind != REDIS_T_TEXT)
            return PL_domain_error(ld, "redis_auto", t)
        end

        if type.kind == REDIS_T_TEXT
            if arity == 1
                a = PL_new_term_ref(ld)

                _PL_get_arg(ld, 1, t, a)
                an = PL_get_atom_ex(ld, a)
                an === nothing && return false

                if _sym_is(an, :bytes)
                    type.encoding = Int(REP_ISO_LATIN_1)
                elseif _sym_is(an, :utf8)
                    type.encoding = Int(REP_UTF8)
                elseif _sym_is(an, :text)
                    type.encoding = Int(REP_MB)
                else
                    return PL_type_error(ld, "encoding", a)
                end
            elseif arity != 0
                return PL_type_error(ld, "redis_type", t)
            end
        end

        return true
    end

    return PL_type_error(ld, "redis_type", t)
end

#=
Type array:

  - type[0] = main type
  - if type[0] = T_PAIRS or T_DICT,
    - type [1] = key type
    - type [4] = value type
  - if type[0] = T_AUTO
    - type [1] = as text
    - type [2] = as number
=#

# PORT: redis4pl.c redis_read_msg as pl_redis_read_msg5_va
# (PL_register_foreign("redis_read_msg", 5, redis_read_msg, 0))
# DIVERGES: (3).
"`redis_read_msg(+Stream, ?Message, -Out, -Error, -Push)` (redis4pl.c)."
function pl_redis_read_msg5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    from = PL__t0
    msgin = PL__t0 + 1
    msgout = PL__t0 + 2
    error_t = PL__t0 + 3
    push = PL__t0 + 4
    rt = redis_type[
        redis_type(REDIS_T_AUTO, 0, 0),
        redis_type(REDIS_T_TEXT, Int(PL_ATOM), Int(REP_UTF8)),
        redis_type(REDIS_T_NUMBER, 0, Int(REP_UTF8))
    ]
    _rt_at(rt, 7)

    if _redis_is_functor(ld, msgin, :as, 2)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 2, msgin, a)
        get_as_type(ld, a, rt, 1, REDIS_AS_TOP) || return FFALSE
        msg = PL_new_term_ref(ld)
        PL_unify_term(
            _query_gd(ld), ld, msgout, PL_FUNCTOR, _redis_functor(ld, :as, 2),
            PL_TERM, msg, PL_TERM, a
        ) || return FFALSE
    else
        msg = msgout
    end

    s = PL_get_stream(ld, from, SIO_INPUT)
    if s !== nothing
        tail = PL_copy_term_ref(ld, push)

        rc =
            redis_read_stream(ld, s, msg, error_t, tail, rt, 1, 0) != 0 &&
            PL_unify_nil(ld, tail)

        if rc || Sferror(s) != 0                        # SYNC 11.0.4: 7d9f58d
            rc = PL_release_stream(ld, s) && rc
        else
            PL_release_stream_noerror(ld, s)
        end

        return rc ? FTRUE : FFALSE
    end

    return FFALSE
end

# PORT: redis4pl.c expects_string
# DIVERGES: the bytes are `s[1:len]`.
"Whether the next bytes of `in` are those of `s` (redis4pl.c)."
function expects_string(in::IOSTREAM, len::Int, s::Vector{UInt8})::Bool
    for i in 1:len
        Sgetc(in) != Int(s[i]) && return false
    end
    return true
end

# PORT: redis4pl.c redis_resync as pl_redis_resync2_va
# (PL_register_foreign("$redis_resync", 2, redis_resync, 0))
# DIVERGES: (3).
"`'\$redis_resync'(+Stream, +Magic)`: skip to the bulk string holding `Magic` (redis4pl.c)."
function pl_redis_resync2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    from = PL__t0
    Magic = PL__t0 + 1

    r = PL_get_nchars(ld, Magic, UInt32(CVT_STRING | CVT_INTEGER | CVT_EXCEPTION))
    r === nothing && return FFALSE
    len, magic = r
    slen = Vector{UInt8}(codeunits(string(len, "\r\n")))

    s = PL_get_stream(ld, from, SIO_INPUT)
    if s !== nothing
        rc = false

        while true
            if Sgetc(s) == Int('$') &&
                expects_string(s, length(slen), slen) &&
                expects_string(s, len, magic) &&
                Sgetc(s) == Int('\r') &&
                Sgetc(s) == Int('\n')
                rc = true
                break
            end

            if Sfeof(s) != 0
                rc = unexpected_eof(ld, s)
                break
            end
        end

        if rc || Sferror(s) != 0                        # SYNC 11.0.4: 7d9f58d
            rc = PL_release_stream(ld, s) && rc
        else
            PL_release_stream_noerror(ld, s)
        end

        return rc ? FTRUE : FFALSE
    end

    return FFALSE
end

#                    ******************************
#                    *             WRITE          *
#                    ******************************

# Command is cmd(arg, ...), where arg is one of `Term as Type` or must be converted into a string.

# PORT: redis4pl.c redis_write_one
# DIVERGES: no `PL_STRINGS_MARK`: the text is a copy.
"Write `t` as one bulk string (redis4pl.c)."
function redis_write_one(
    ld::PL_local_data{T}, out::IOSTREAM, t::term_t, flags::UInt32
)::Bool where {T}
    r = PL_get_nchars(ld, t, flags | UInt32(REP_UTF8 | CVT_EXCEPTION))
    r === nothing && return false
    len, s = r
    return Sfprintf(out, "\$%zd\r\n", len) >= 0 &&
           Sfwrite(s, 1, 1, len, out) == len &&
           Sfprintf(out, "\r\n") >= 0
end

# PORT: redis4pl.c redis_write_typed
# DIVERGES: no `PL_STRINGS_MARK`: the text is a copy.
"Write `t` as a bulk string that starts with the type mark `\\0 type \\0` (redis4pl.c)."
function redis_write_typed(
    ld::PL_local_data{T}, out::IOSTREAM, t::term_t, type::Char, flags::UInt32
)::Bool where {T}
    r = PL_get_nchars(ld, t, flags | UInt32(REP_UTF8 | CVT_EXCEPTION))
    r === nothing && return false
    len, s = r
    return Sfprintf(out, "\$%zd\r\n%c%c%c", len + 3, 0, Int(type), 0) >= 0 &&
           Sfwrite(s, 1, 1, len, out) == len &&
           Sfprintf(out, "\r\n") >= 0
end

# PORT: redis4pl.c redis_write_key
# DIVERGES: (1); no `PL_STRINGS_MARK`: each text is a copy.
"Write the key `a:b:...` as one bulk string; a part that is not text writes the whole term (redis4pl.c)."
function redis_write_key(
    ld::PL_local_data{T}, out::IOSTREAM, key::term_t
)::Bool where {T}
    a1 = PL_new_term_ref(ld)
    t = PL_copy_term_ref(ld, key)
    cb = UInt8[]
    rc = 1
    flags = UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_INTEGER)

    while true
        _PL_get_arg(ld, 1, t, a1)
        _PL_get_arg(ld, 2, t, t)

        r = PL_get_nchars(ld, a1, flags)
        if r === nothing
            rc = 0
        else
            len, s = r
            append!(cb, view(s, 1:len))
            add_byte_charbuf(cb, UInt8(':'))
        end
        rc != 1 && break
        _redis_is_functor(ld, t, :(:), 2) || break
    end

    if rc == 1
        r = PL_get_nchars(ld, t, flags)
        if r === nothing
            rc = 0
        else
            len, s = r
            append!(cb, view(s, 1:len))
        end

        if rc == 1
            len = length(cb)
            if !(
                Sfprintf(out, "\$%zd\r\n", len) >= 0 &&
                Sfwrite(cb, 1, 1, len, out) == len &&
                Sfprintf(out, "\r\n") >= 0
            )
                rc = -1
            end
        end
    end

    if rc == 0                                      # out:
        rc = Int(redis_write_one(ld, out, key, UInt32(CVT_WRITE)))
    elseif rc == -1
        rc = 0
    end

    return rc != 0
end

# PORT: redis4pl.c redis_write_stream
"Write the command `message` as an array of bulk strings (redis4pl.c)."
function redis_write_stream(
    ld::PL_local_data{T}, out::IOSTREAM, message::term_t
)::Bool where {T}
    na = PL_get_name_arity(ld, message)
    if na !== nothing
        name, arity = na
        arg = PL_new_term_ref(ld)

        Sfprintf(out, "*%zd\r\n", arity + 1) < 0 && return false
        PL_put_atom(ld, arg, name)
        if redis_write_one(ld, out, arg, UInt32(CVT_ATOM))
            for i in 1:arity
                _PL_get_arg(ld, i, message, arg)

                if PL_is_atomic(ld, arg)
                    redis_write_one(ld, out, arg, UInt32(CVT_ATOMIC)) || return false
                elseif _redis_is_functor(ld, arg, :(:), 2)
                    redis_write_key(ld, out, arg) || return false
                elseif _redis_is_functor(ld, arg, :as, 2)
                    ta = PL_new_term_ref(ld)
                    tn = if ta != 0 && PL_get_arg(ld, 2, arg, ta)
                        PL_get_name_arity(ld, ta)
                    else
                        nothing
                    end
                    if tn !== nothing && PL_get_arg(ld, 1, arg, arg)
                        if _sym_is(tn[1], :prolog) && tn[2] == 0
                            redis_write_typed(
                                ld, out, arg, 'T', UInt32(CVT_WRITE_CANONICAL)
                            ) || return false
                        else
                            return PL_domain_error(ld, "redis_type", ta)
                        end
                    else
                        return false
                    end
                elseif _redis_is_functor(ld, arg, :prolog, 1)
                    _PL_get_arg(ld, 1, arg, arg)
                    redis_write_typed(ld, out, arg, 'T', UInt32(CVT_WRITE_CANONICAL)) ||
                        return false
                else
                    redis_write_one(ld, out, arg, UInt32(CVT_WRITE)) || return false
                end
            end

            return true
        end
    end

    return PL_type_error(ld, "redis_message", message)
end

# PORT: redis4pl.c write_msg
"Write `message` on the stream `into`, flushing it when `flush` (redis4pl.c)."
function write_msg(
    ld::PL_local_data{T}, into::term_t, message::term_t, flush::Bool
)::Bool where {T}
    out = PL_get_stream(ld, into, SIO_OUTPUT)
    if out !== nothing
        rc = redis_write_stream(ld, out, message)

        rc && flush && (rc = Sflush(out) == 0)

        if Sferror(out) != 0
            rc = PL_release_stream(ld, out)
        else
            PL_release_stream_noerror(ld, out)
        end

        return rc
    end

    return false
end

# PORT: redis4pl.c redis_write_msg as pl_redis_write_msg2_va
# (PL_register_foreign("redis_write_msg", 2, redis_write_msg, 0))
# DIVERGES: (3).
"`redis_write_msg(+Stream, +Message)` (redis4pl.c)."
function pl_redis_write_msg2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return write_msg(ld, PL__t0, PL__t0 + 1, true) ? FTRUE : FFALSE
end

# PORT: redis4pl.c redis_write_msg_no_flush as pl_redis_write_msg_no_flush2_va
# (PL_register_foreign("redis_write_msg_no_flush", 2, redis_write_msg_no_flush, 0))
# DIVERGES: (3).
"`redis_write_msg_no_flush(+Stream, +Message)` (redis4pl.c)."
function pl_redis_write_msg_no_flush2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return write_msg(ld, PL__t0, PL__t0 + 1, false) ? FTRUE : FFALSE
end

#                    ******************************
#                    *           REGISTER         *
#                    ******************************

# PORT: redis4pl.c install_redis4pl as redis4pl_extension
# (PL_register_foreign of the four predicates, flags 0)
"redis4pl.c's registration table."
const redis4pl_extension = (
    PL_extension("redis_read_msg", 5, pl_redis_read_msg5_va, PL_FA_VARARGS),
    PL_extension("redis_write_msg", 2, pl_redis_write_msg2_va, PL_FA_VARARGS),
    PL_extension(
        "redis_write_msg_no_flush", 2, pl_redis_write_msg_no_flush2_va, PL_FA_VARARGS
    ),
    PL_extension("\$redis_resync", 2, pl_redis_resync2_va, PL_FA_VARARGS)
)

# PORT: redis4pl.c install_redis4pl
# DIVERGES: (2), (3): binds each predicate into `m` at `_EXT_REDIS4PL_FIRST + k` (src/pl-ext.jl).
"Register the predicates of redis4pl.c in the module `m` (redis4pl.c `install_redis4pl`)."
function install_redis4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(redis4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_REDIS4PL_FIRST + k, e.flags
        )
    end
    return nothing
end
