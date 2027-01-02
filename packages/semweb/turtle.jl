# UPSTREAM: swipl-devel packages/semweb/turtle.c @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2009-2024, VU University Amsterdam
# COPYRIGHT: SWI-Prolog solutions b.v.
#
# S13TTL1, S13TTL2: library(semweb/turtle): string buffers, character classes, hash tables, errors, IRIs, resources,
# the parser object, the triples it emits, the readers of names, strings and numbers, and the statement parser. The foreign
# predicates of the parser follow the readers. The forced differences (1) to (5) are in turtle_types.jl.

# No upstream twin: C's `L"..."`.
"The wide characters of `s`."
ttl_wcs(s::String)::Vector{UInt32} = UInt32[UInt32(c) for c in s]

# ORIGINAL: C's `wcslen`.
"The number of characters of `s` before its first zero."
function ttl_wcslen(s::Vector{UInt32})::Int
    z = findfirst(iszero, s)
    return z === nothing ? length(s) : z - 1
end

# PORT: turtle.c my_wcsdup as ttl_wcsdup
"A copy of the text of `s` up to its first zero (turtle.c)."
ttl_wcsdup(s::Vector{UInt32})::Vector{UInt32} = s[1:ttl_wcslen(s)]

# PORT: turtle.c RDF_NS
const RDF_NS = "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
# PORT: turtle.c XSD_NS
const XSD_NS = "http://www.w3.org/2001/XMLSchema#"

# PORT: turtle.c resource_constants as ttl_resource_names
# DIVERGES: (4); this holds the names, `ttl_new_resource_constants` makes the array of one parser.
"The names of the constant resources, in the order of the `*_INDEX` numbers (turtle.c)."
const ttl_resource_names = (
    RDF_NS * "type",                                # RDF_TYPE     0
    RDF_NS * "first",                               # RDF_FIRST    1
    RDF_NS * "rest",                                # RDF_REST     2
    RDF_NS * "nil",                                 # RDF_NIL      3
    XSD_NS * "integer",                             # XSD_INTEGER  4
    XSD_NS * "decimal",                             # XSD_DECIMAL  5
    XSD_NS * "double",                              # XSD_DOUBLE   6
    XSD_NS * "boolean"                              # XSD_BOOLEAN  7
)

# PORT: turtle.c RDF_TYPE_INDEX
const RDF_TYPE_INDEX = 0
# PORT: turtle.c RDF_FIRST_INDEX
const RDF_FIRST_INDEX = 1
# PORT: turtle.c RDF_REST_INDEX
const RDF_REST_INDEX = 2
# PORT: turtle.c RDF_NIL_INDEX
const RDF_NIL_INDEX = 3
# PORT: turtle.c XSD_INTEGER_INDEX
const XSD_INTEGER_INDEX = 4
# PORT: turtle.c XSD_DECIMAL_INDEX
const XSD_DECIMAL_INDEX = 5
# PORT: turtle.c XSD_DOUBLE_INDEX
const XSD_DOUBLE_INDEX = 6
# PORT: turtle.c XSD_BOOLEAN_INDEX
const XSD_BOOLEAN_INDEX = 7

# PORT: turtle.c RES_CONST as ttl_new_resource_constants
"The array of the constant resources of one parser (turtle.c)."
function ttl_new_resource_constants(::Type{T})::Vector{ttl_resource{T}} where {T}
    return ttl_resource{T}[
        ttl_resource{T}(R_RESOURCE, true, ttl_wcs(n), nothing, 0, nothing) for
        n in ttl_resource_names
    ]
end

# PORT: turtle.c RESOURCE as ttl_RESOURCE
"The constant resource of the index `i` (turtle.c)."
function ttl_RESOURCE(ts::turtle_state{T}, i::Int)::ttl_resource{T} where {T}
    return ts.resource_constants[i + 1]
end

#                    ******************************
#                    *            BUFFER          *
#                    ******************************

# PORT: turtle.c string_buffer as ttl_string_buffer
# DIVERGES: (2).
"The text being read (turtle.c)."
const ttl_string_buffer = Vector{UInt32}

# PORT: turtle.c initBuf as ttl_initBuf
"Start with an empty buffer (turtle.c)."
function ttl_initBuf(b::ttl_string_buffer)::Nothing
    empty!(b)
    return nothing
end

# PORT: turtle.c addBuf_wchar as ttl_addBuf_wchar
"Add the `wchar_t` `c` to the buffer (turtle.c)."
function ttl_addBuf_wchar(b::ttl_string_buffer, c::UInt32)::Bool
    push!(b, c)
    return true
end

# PORT: turtle.c bufSize as ttl_bufSize
"The number of characters in the buffer (turtle.c)."
ttl_bufSize(b::ttl_string_buffer)::Int = length(b)

# PORT: turtle.c addBuf as ttl_addBuf
# DIVERGES: (2).
"Add the code `c` to the buffer, truncated to the 32 bits of a `wchar_t` (turtle.c)."
function ttl_addBuf(b::ttl_string_buffer, c::Int)::Bool
    return ttl_addBuf_wchar(b, c % UInt32)
end

# PORT: turtle.c EOS as TTL_EOS
const TTL_EOS = 0

#                    ******************************
#                    *         CHARACTERS         *
#                    ******************************

# The classes of turtle.c's table have the values of ntriples.jl's `TC_*`.

# PORT: turtle.c char_type0 as ttl_char_type0
"The class bits of the codes -1 to 127 (turtle.c)."
const ttl_char_type0 = (
    TC_NI | TC_EF,
    TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI,                          # 00-07
    TC_NI, TC_WS | TC_NI, TC_EL | TC_NI, TC_NI, TC_NI, TC_EL | TC_NI, TC_NI, TC_NI,  # 08-0f
    TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI,                          # 10-17
    TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI, TC_NI,                          # 18-1F
    TC_NI | TC_WS, TC_EC, TC_NI, TC_EC, TC_EC, TC_EC, TC_EC, TC_EC,                  # 20-27
    TC_EC, TC_EC, TC_EC, TC_EC, TC_EC, TC_EC, TC_EC, TC_EC,                          # 28-2F
    TC_DI, TC_DI, TC_DI, TC_DI, TC_DI, TC_DI, TC_DI, TC_DI,                          # 30-37
    TC_DI, TC_DI, 0x0000, TC_EC, TC_NI, TC_EC, TC_NI, TC_EC,                         # 38-3F
    TC_EC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC,                          # 40-47
    TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC,                          # 48-4F
    TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC, TC_UC,                          # 50-57
    TC_UC, TC_UC, TC_UC, 0x0000, TC_NI, 0x0000, TC_NI, TC_EC,                        # 58-5F
    TC_NI, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC,                          # 60-67
    TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC,                          # 68-6F
    TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC, TC_LC,                          # 70-77
    TC_LC, TC_LC, TC_LC, TC_NI, TC_NI, TC_NI, TC_EC, 0x0000                          # 78-7F
)

# PORT: turtle.c char_type as ttl_char_type
"The class bits of `c`, -1 <= c < 128 (turtle.c)."
ttl_char_type(c::Int)::Int = Int(ttl_char_type0[c + 2])

# PORT: turtle.c is_ws as ttl_is_ws
"White space or end of line (turtle.c)."
ttl_is_ws(c::Int)::Bool = c < 128 ? (ttl_char_type(c) & Int(TC_WS | TC_EL)) != 0 : false

# PORT: turtle.c is_eol as ttl_is_eol
"End of line (turtle.c)."
ttl_is_eol(c::Int)::Bool = c < 128 ? (ttl_char_type(c) & Int(TC_EL)) != 0 : false

# PORT: turtle.c is_digit as ttl_is_digit
"A decimal digit (turtle.c)."
ttl_is_digit(c::Int)::Bool = c < 128 ? (ttl_char_type(c) & Int(TC_DI)) != 0 : false

# PORT: turtle.c is_scheme_char as ttl_is_scheme_char
"A letter of an IRI scheme (turtle.c)."
ttl_is_scheme_char(c::Int)::Bool =
    c < 128 ? (ttl_char_type(c) & Int(TC_LC | TC_UC)) != 0 : false

# PORT: turtle.c is_lang_char as ttl_is_lang_char
"A character of a language tag; `minus` counts the sub language hyphens (turtle.c)."
function ttl_is_lang_char(c::Int, minus::Int)::Bool
    if c < 128
        if minus == 0                                   # main language
            return (ttl_char_type(c) & Int(TC_LC | TC_UC)) != 0
        else                                            # sub language
            return (ttl_char_type(c) & Int(TC_LC | TC_UC | TC_DI)) != 0
        end
    end

    return false
end

# PORT: turtle.c is_local_escape as ttl_is_local_escape
"A character that `\\` escapes in a local name (turtle.c)."
ttl_is_local_escape(c::Int)::Bool = c < 128 ? (ttl_char_type(c) & Int(TC_EC)) != 0 : false

# PORT: turtle.c is_iri_char as ttl_is_iri_char
"A character that may stand in an IRIREF (turtle.c)."
ttl_is_iri_char(c::Int)::Bool = c < 128 ? (ttl_char_type(c) & Int(TC_NI)) == 0 : true

# PORT: turtle.c hexd as ttl_hexd
# DIVERGES: the table `hexval0` is ntriples.jl's `nt_hexval0`: the two C tables are the same text.
"The value of the hexadecimal digit `c`, -1 if it is none (turtle.c)."
ttl_hexd(c::Int)::Int = c <= Int('f') ? Int(nt_hexval0[c + 2]) : -1

#                    ******************************
#                    *           HASHES           *
#                    ******************************

# PORT: turtle.c INIT_PREFIX_SIZE
const INIT_PREFIX_SIZE = 64
# PORT: turtle.c INIT_BNODE_SIZE
const INIT_BNODE_SIZE = 64

# PORT: turtle.c init_hash_map as ttl_init_hash_map
"Make the table with `size` chains (turtle.c)."
function ttl_init_hash_map(hm::ttl_hash_map, size::Int)::Bool
    hm.entries = Vector{Union{Nothing, ttl_hash_cell}}(nothing, size)
    hm.count = 0
    hm.size = size
    return true
end

# PORT: turtle.c clear_hash_table as ttl_clear_hash_table
# DIVERGES: (1); `free_hash_cell` is Julia's GC.
"Drop all entries (turtle.c)."
function ttl_clear_hash_table(hm::ttl_hash_map)::Nothing
    hm.entries = Union{Nothing, ttl_hash_cell}[]
    hm.size = 0                                             # works for uninitialized map
    return nothing
end

# PORT: turtle.c wcs_hash as ttl_wcs_hash
"The hash of `name`, as the C `int` (turtle.c)."
function ttl_wcs_hash(name::Vector{UInt32})::Int32
    len = ttl_wcslen(name)
    bytes = Vector{UInt8}(reinterpret(UInt8, name[1:len]))
    return reinterpret(Int32, rdf_murmer_hash(bytes, length(bytes), MURMUR_SEED))
end

# PORT: turtle.c lookup_hash_map as ttl_lookup_hash_map
"The entry of `name`, or `nothing` (turtle.c)."
function ttl_lookup_hash_map(
    hm::ttl_hash_map, name::Vector{UInt32}
)::Union{Nothing, ttl_hash_cell}
    key = Int((ttl_wcs_hash(name) % UInt64) % UInt64(hm.size))  # int % size_t
    s = ttl_wcsdup(name)
    c = hm.entries[key + 1]
    while c !== nothing
        if s == c.name
            return c
        end
        c = c.next
    end

    return nothing
end

# PORT: turtle.c add_hash_map as ttl_add_hash_map
"Put `c` at the head of its chain (turtle.c)."
function ttl_add_hash_map(hm::ttl_hash_map, c::ttl_hash_cell)::Bool
    key = Int((ttl_wcs_hash(c.name) % UInt64) % UInt64(hm.size))
    c.next = hm.entries[key + 1]
    hm.entries[key + 1] = c

    return true
end

# PORT: turtle.c add_string_hash_map as ttl_add_string_hash_map
"Add the entry `name` with the text `value` (turtle.c)."
function ttl_add_string_hash_map(
    hm::ttl_hash_map, name::Vector{UInt32}, value::Vector{UInt32}
)::Bool
    c = ttl_hash_cell(ttl_wcsdup(name), nothing, ttl_wcsdup(value), 0)
    return ttl_add_hash_map(hm, c)
end

#                    ******************************
#                    *            ERROR           *
#                    ******************************

# PORT: turtle.c print_message as ttl_print_message
"""
Report `ex1` with the position of the input: raise `error(ex1, Stream)` when `is_error` and the mode is `error`, else print
it; after an error the input is first skipped to the point the recover mode names. Always false (turtle.c).
"""
function ttl_print_message(
    ld::PL_local_data{T}, ts::turtle_state{T}, ex1::term_t, is_error::Bool
)::Bool where {T}
    PL_exception(ld, 0) != 0 && return false                # pending earlier exception
    ts.error_count += 1
    ex = PL_new_term_refs(ld, 2)
    (ex == 0 || !PL_put_term(ld, ex + 0, ex1)) && return false

    in = ts.input::IOSTREAM                                 # create position term
    pos = in.position
    if pos !== nothing
        linepos = Int(pos.linepos)
        charno = Int(pos.charno)

        if linepos > 0
            linepos -= 1
            charno -= 1
        end
        stream = PL_new_term_ref(ld)
        if stream == 0 ||
            !PL_unify_stream(ld, stream, in) ||
            !PL_unify_term(
                _query_gd(ld), ld, ex + 1,
                PL_FUNCTOR, _nt_functor(ld, :stream, 4),
                PL_TERM, stream,
                PL_INT, Int(pos.lineno),
                PL_INT, linepos,
                PL_INT64, charno
            )
            return false
        end
    end
    # create error(Format, Pos)
    PL_cons_functor_v(ld, ex, _nt_functor(ld, :error, 2), ex) || return false
    if is_error                                             # re-sync after error
        while true
            (!ttl_next(ts) || ts.current_char == -1) && break
            if ts.current_char == Int('.')
                if !ttl_next(ts) || ts.current_char == -1 || ttl_is_ws(ts.current_char)
                    ts.recovered = R_STATEMENT
                    break
                end
            end
            if (
                (
                    ts.current_char == Int(';') &&
                    (ts.recover == R_PREDOBJLIST || ts.recover == R_OBJLIST)
                ) ||
                (ts.current_char == Int(',') && ts.recover == R_OBJLIST)
            ) &&
                ts.on_error == E_WARNING
                ts.recovered = ts.current_char == Int(';') ? R_PREDOBJLIST : R_OBJLIST
                break
            end
        end
    end
    if is_error && ts.on_error == E_ERROR
        return PL_raise_exception(ld, ex)                   # raise exception
    else                                                    # or print message
        print_message2 = PL_predicate(ld, "print_message", 2, "system")
        av = PL_new_term_refs(ld, 2)
        if av != 0 &&
            PL_put_atom(ld, av + 0, mk_sym(T, is_error ? :error : :warning)) &&
            PL_put_term(ld, av + 1, ex)
            PL_call_predicate(
                _query_gd(ld), ld, nothing, PL_Q_PASS_EXCEPTION, print_message2, av
            )
        end
        return false
    end
end

# PORT: turtle.c syntax_message as ttl_syntax_message
"Report `syntax_error(msg)` (turtle.c)."
function ttl_syntax_message(
    ld::PL_local_data{T}, ts::turtle_state{T}, msg::String, is_error::Bool
)::Bool where {T}
    PL_exception(ld, 0) != 0 && return false                # pending earlier exception
    ts.error_count += 1
    ex1 = PL_new_term_ref(ld)
    if ex1 == 0 ||
        !PL_unify_term(
        _query_gd(ld), ld, ex1, PL_FUNCTOR, _nt_functor(ld, :syntax_error, 1),
        PL_CHARS, codeunits(msg)
    )
        return false
    end

    return ttl_print_message(ld, ts, ex1, is_error)
end

# PORT: turtle.c syntax_warning as ttl_syntax_warning
"A syntax warning (turtle.c)."
function ttl_syntax_warning(
    ld::PL_local_data{T}, ts::turtle_state{T}, msg::String
)::Bool where {T}
    return ttl_syntax_message(ld, ts, msg, false)
end

# PORT: turtle.c syntax_error as ttl_syntax_error
"A syntax error (turtle.c)."
function ttl_syntax_error(
    ld::PL_local_data{T}, ts::turtle_state{T}, msg::String
)::Bool where {T}
    return ttl_syntax_message(ld, ts, msg, true)
end

#                    ******************************
#                    *             IRI            *
#                    ******************************

# PORT: turtle.c MAX_SAVEP
const MAX_SAVEP = 100

# PORT: turtle.c EOP as ttl_EOP
"The end of the path part: the zero, `#` or `?` (turtle.c)."
ttl_EOP(c::UInt32)::Bool = c == 0x00000000 || c == UInt32('#') || c == UInt32('?')

# PORT: turtle.c cpAfterPath as ttl_cpAfterPath
"Move the text from the index `i` of `path`, zero included, to the index `o` (turtle.c)."
function ttl_cpAfterPath(path::Vector{UInt32}, o::Int, i::Int)::Nothing
    while path[i] != 0
        path[o] = path[i]
        o += 1
        i += 1
    end
    path[o] = TTL_EOS % UInt32
    return nothing
end

# PORT: turtle.c url_skip_to_path as ttl_url_skip_to_path
"The index in `s` (zero terminated or not) where the path of the IRI starts (turtle.c)."
function ttl_url_skip_to_path(s::Vector{UInt32})::Int
    n = ttl_wcslen(s)
    at = (k::Int) -> k <= n ? s[k] : 0x00000000
    i = 1

    while at(i) != 0 && at(i) != UInt32(':')                # skip scheme
        i += 1
    end
    if at(i) == UInt32(':') && at(i + 1) == UInt32('/') && at(i + 2) == UInt32('/')
        i += 3
    end
    while at(i) != 0 && at(i) != UInt32('/')                # skip authority
        i += 1
    end
    return i
end

# PORT: turtle.c canonicaliseResourcePath as ttl_canonicaliseResourcePath
# DIVERGES: the pointers are indices into `path`; `goto again` is the inner loop.
"Remove `.`, `..` and repeated `/` from the path of the zero terminated IRI `path`, in place (turtle.c)."
function ttl_canonicaliseResourcePath(path::Vector{UInt32})::Vector{UInt32}
    sl = UInt32('/')
    dot = UInt32('.')
    save_buf = zeros(Int, MAX_SAVEP)
    savep = 0

    i = ttl_url_skip_to_path(path)
    path[i] == 0 && return path

    o = start = i                                           # start of path
    while path[i] == sl && path[i + 1] == dot && path[i + 2] == dot && path[i + 3] == sl
        i += 3
    end
    while path[i] == dot && path[i + 1] == sl
        i += 2
    end
    if path[i] == sl
        path[o] = sl
        o += 1
    end

    while path[i] != 0
        if path[i] == sl
            while true                                      # again:
                if path[i] != 0
                    while path[i + 1] == sl                 # delete multiple /
                        i += 1
                    end
                    if path[i + 1] == dot
                        if path[i + 2] == sl                # delete /./
                            i += 2
                            continue
                        end
                        if ttl_EOP(path[i + 2])             # delete trailing /.
                            ttl_cpAfterPath(path, o, i + 2)
                            return path
                        end
                        if path[i + 2] == dot && (path[i + 3] == sl || ttl_EOP(path[i + 3]))
                            if savep > 0                    # delete /foo/../
                                o = save_buf[savep]
                                savep -= 1
                                i += 3
                                if ttl_EOP(path[i]) && o > start + 1
                                    ttl_cpAfterPath(path, o - 1, i)     # delete trailing /
                                    return path
                                end
                                continue
                            elseif path[start] == sl && o == start + 1
                                i += 3
                                continue
                            end
                        end
                    end
                end
                break
            end
            if path[i] != 0
                i += 1
            end
            if o > 1 && path[o - 1] != sl
                path[o] = sl
                o += 1
            end
            if savep < MAX_SAVEP - 1
                savep += 1
                save_buf[savep] = o
            end
        else
            path[o] = path[i]
            o += 1
            i += 1
        end
    end
    path[o] = path[i]

    return path
end

#                    ******************************
#                    *          SKIPPING          *
#                    ******************************

# PORT: turtle.c skip_ws_no_comment as ttl_skip_ws_no_comment
"Skip white space; false on a stream error (turtle.c)."
function ttl_skip_ws_no_comment(ts::turtle_state)::Bool
    in = ts.input::IOSTREAM
    c = ts.current_char

    while ttl_is_ws(c)
        c = Sgetcode(in)
    end
    ts.current_char = c

    return Sferror(in) == 0
end

# PORT: turtle.c skip_comment_line as ttl_skip_comment_line
"Skip the rest of a comment line and the ends of line; false on a stream error (turtle.c)."
function ttl_skip_comment_line(ts::turtle_state)::Bool
    in = ts.input::IOSTREAM
    c = Sgetcode(in)

    while c != -1 && !ttl_is_eol(c)
        c = Sgetcode(in)
    end
    while ttl_is_eol(c)
        c = Sgetcode(in)
    end
    ts.current_char = c

    return Sferror(in) == 0
end

# PORT: turtle.c skip_ws as ttl_skip_ws
"Skip zero or more white space and `#` comments (turtle.c)."
function ttl_skip_ws(ts::turtle_state)::Bool
    while true
        if ttl_skip_ws_no_comment(ts)
            if ts.current_char == Int('#')
                ttl_skip_comment_line(ts) && continue

                return false
            end

            return true
        end

        return false
    end
end

# PORT: turtle.c next as ttl_next
"Read the next code into `current_char`; false on a stream error (turtle.c)."
function ttl_next(ts::turtle_state)::Bool
    in = ts.input::IOSTREAM
    ts.current_char = Sgetcode(in)
    return Sferror(in) == 0
end

#                    ******************************
#                    *          RESOURCES         *
#                    ******************************

# PORT: turtle.c alloc_resource as ttl_alloc_resource
"A resource from the free list, or a new one (turtle.c)."
function ttl_alloc_resource(ts::turtle_state{T})::ttl_resource{T} where {T}
    r = ts.free_resources
    if r !== nothing
        ts.free_resources = r.next
        return r
    end
    return ttl_resource{T}(R_RESOURCE, false, nothing, nothing, 0, nothing)
end

# PORT: turtle.c set_uri_resource as ttl_set_uri_resource
"Make `r` the IRI `iri` (turtle.c)."
function ttl_set_uri_resource(
    r::ttl_resource{T}, iri::Vector{UInt32}
)::ttl_resource{T} where {T}
    r.type = R_RESOURCE
    r.handle = nothing
    r.name = ttl_wcsdup(iri)
    return r
end

# PORT: turtle.c new_resource as ttl_new_resource
"A resource for the IRI `iri` (turtle.c)."
function ttl_new_resource(
    ts::turtle_state{T}, iri::Vector{UInt32}
)::ttl_resource{T} where {T}
    return ttl_set_uri_resource(ttl_alloc_resource(ts), iri)
end

# PORT: turtle.c set_atom_resource as ttl_set_atom_resource
# DIVERGES: the port keeps one reference for the graph it holds; the C differs.
"Give `r` the atom `handle`, with one reference; the reference of the earlier atom is given back (turtle.c)."
function ttl_set_atom_resource(
    ld::PL_local_data{T}, r::ttl_resource{T}, handle::T
)::Bool where {T}
    h = r.handle
    if h !== nothing
        h === handle && return true
        PL_unregister_atom(ld, h::T)
    end
    PL_register_atom(ld, handle)
    r.handle = handle
    return true
end

# PORT: turtle.c atom_resource as ttl_atom_resource
# DIVERGES: the type is set here, so turtle_graph/2 answers the graph.
"A resource for the atom `handle`, which it registers (turtle.c)."
function ttl_atom_resource(
    ld::PL_local_data{T}, ts::turtle_state{T}, handle::T
)::ttl_resource{T} where {T}
    r = ttl_alloc_resource(ts)
    r.type = R_RESOURCE
    PL_register_atom(ld, handle)
    r.handle = handle
    r.name = nothing
    return r
end

# PORT: turtle.c new_bnode_from_id as ttl_new_bnode_from_id
"The blank node `id` (turtle.c)."
function ttl_new_bnode_from_id(ts::turtle_state{T}, id::Int)::ttl_resource{T} where {T}
    r = ttl_alloc_resource(ts)
    r.type = R_BNODE
    r.bnode_id = id
    return r
end

# PORT: turtle.c new_bnode as ttl_new_bnode
"A fresh blank node (turtle.c)."
function ttl_new_bnode(ts::turtle_state{T})::ttl_resource{T} where {T}
    ts.bnode_id += 1
    return ttl_new_bnode_from_id(ts, ts.bnode_id)
end

# PORT: turtle.c clear_handle_resource as ttl_clear_handle_resource
# DIVERGES: the handle is cleared here, where the C leaves it until the record is written again.
"Unregister the atom of `r`, unless `r` is a constant (turtle.c)."
function ttl_clear_handle_resource(
    ld::PL_local_data{T}, r::ttl_resource{T}
)::Nothing where {T}
    h = r.handle
    if !r.constant && h !== nothing
        PL_unregister_atom(ld, h::T)
        r.handle = nothing
    end
    return nothing
end

# PORT: turtle.c clear_resource as ttl_clear_resource
"Release what `r` holds (turtle.c)."
function ttl_clear_resource(ld::PL_local_data{T}, r::ttl_resource{T})::Nothing where {T}
    if !r.constant && r.type == R_RESOURCE
        r.name = nothing
        ttl_clear_handle_resource(ld, r)
    end
    return nothing
end

# PORT: turtle.c free_resource as ttl_free_resource
"Put `r` on the free list, unless it is a constant (turtle.c)."
function ttl_free_resource(
    ld::PL_local_data{T}, ts::turtle_state{T}, r::ttl_resource{T}
)::Nothing where {T}
    if !r.constant
        ttl_clear_resource(ld, r)
        r.next = ts.free_resources
        ts.free_resources = r
    end
    return nothing
end

# PORT: turtle.c free_resources as ttl_free_resources
"Drop the free list (turtle.c)."
function ttl_free_resources(ts::turtle_state)::Nothing
    ts.free_resources = nothing
    return nothing
end

# PORT: turtle.c turtle_existence_error as ttl_existence_error
# DIVERGES: the name (`turtle_` is the prefix of the foreign predicates).
"Report `existence_error(what, t)` (turtle.c)."
function ttl_existence_error(
    ld::PL_local_data{T}, ts::turtle_state{T}, what::String, t::term_t
)::Bool where {T}
    ex1 = PL_new_term_ref(ld)
    if ex1 != 0 && PL_unify_term(
        _query_gd(ld), ld, ex1,
        PL_FUNCTOR, _nt_functor(ld, :existence_error, 2),
        PL_CHARS, codeunits(what),
        PL_TERM, t
    )
        return ttl_print_message(ld, ts, ex1, true)
    end
    return false
end

# PORT: turtle.c resolve_iri as ttl_resolve_iri
"""
The resource of `prefix:local`; a `nothing` prefix is the empty one, a `nothing` local is the prefix alone. An unknown prefix
reports an existence error and gives `nothing` (turtle.c).
"""
function ttl_resolve_iri(
    ld::PL_local_data{T}, ts::turtle_state{T},
    prefix::Union{Nothing, Vector{UInt32}}, local_::Union{Nothing, Vector{UInt32}}
)::Union{Nothing, ttl_resource{T}} where {T}
    local prefix_iri::Vector{UInt32}

    if prefix !== nothing
        c = ttl_lookup_hash_map(ts.prefix_map, prefix)
        if c !== nothing
            prefix_iri = c.s::Vector{UInt32}
        else
            t = PL_new_term_ref(ld)
            name = ttl_wcsdup(prefix)
            if PL_unify_wchars(ld, t, Int(PL_ATOM), length(name), name)
                ttl_existence_error(ld, ts, "turtle_prefix", t)
            end
            return nothing
        end
    elseif ts.empty_prefix !== nothing
        prefix_iri = ts.empty_prefix::Vector{UInt32}
    else
        t = PL_new_term_ref(ld)
        if PL_unify_wchars(ld, t, Int(PL_ATOM), 0, UInt32[])
            ttl_existence_error(ld, ts, "turtle_prefix", t)
        end
        return nothing
    end

    if local_ !== nothing
        r = ttl_alloc_resource(ts)
        r.type = R_RESOURCE
        r.name = vcat(prefix_iri, ttl_wcsdup(local_))
        r.handle = nothing
        return r
    else
        return ttl_new_resource(ts, prefix_iri)
    end
end

# PORT: turtle.c make_absolute_resource as ttl_make_absolute_resource
"The resource of the IRI `uri`, resolved against the base IRI (turtle.c)."
function ttl_make_absolute_resource(
    ts::turtle_state{T}, uri::Vector{UInt32}
)::ttl_resource{T} where {T}
    text = ttl_wcsdup(uri)
    base = ts.base_uri

    if isempty(text)                                        # <>
        return ttl_new_resource(ts, base === nothing ? UInt32[] : base)
    end
    if ttl_is_scheme_char(Int(text[1]))                     # absolute uri
        s = 2
        while s <= length(text) && ttl_is_scheme_char(Int(text[s]))
            s += 1
        end
        s <= length(text) && text[s] == UInt32(':') && return ttl_new_resource(ts, text)
    end

    plen = if text[1] == UInt32('#')                        # relative to file
        ts.base_uri_len
    elseif text[1] == UInt32('/')                           # relative to host
        ts.base_uri_host_len
    else
        ts.base_uri_base_len
    end

    r = ttl_alloc_resource(ts)
    name = base === nothing ? UInt32[] : base[1:plen]
    append!(name, text)
    push!(name, 0x00000000)
    ttl_canonicaliseResourcePath(name)
    r.type = R_RESOURCE
    r.name = ttl_wcsdup(name)
    r.handle = nothing
    return r
end

#                    ******************************
#                    *        PARSER OBJECT       *
#                    ******************************

# PORT: turtle.c new_turtle_parser as ttl_new_turtle_parser
# DIVERGES: the zeroed `malloc` is the constructor.
"A parser reading `s`, its first character read; `nothing` with a resource error when that fails (turtle.c)."
function ttl_new_turtle_parser(
    ld::PL_local_data{T}, s::IOSTREAM
)::Union{Nothing, turtle_state{T}} where {T}
    map0 = () -> ttl_hash_map(0, 0, Union{Nothing, ttl_hash_cell}[])
    mark = () -> ttl_resource{T}(R_RESOURCE, true, nothing, nothing, 0, nothing)
    ts = turtle_state{T}(
        nothing, 0, 0, 0, nothing, map0(), map0(), 0, nothing, nothing, 0,
        nothing, nothing, nothing, nothing, nothing, s, 0, R_STATEMENT, R_STATEMENT,
        E_WARNING, D_AUTO, 0, 0, 0, 0, ttl_new_resource_constants(T), mark(), mark()
    )

    if ttl_init_hash_map(ts.prefix_map, INIT_PREFIX_SIZE) && ttl_next(ts)  # read first character
        return ts
    end
    ttl_clear_turtle_parser(ld, ts)
    PL_resource_error(ld, "memory")
    return nothing
end

# PORT: turtle.c clear_turtle_parser as ttl_clear_turtle_parser
"Release the stream and all that the parser holds; a second call does nothing (turtle.c)."
function ttl_clear_turtle_parser(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    in = ts.input
    rc = in === nothing ? true : PL_release_stream(ld, in)

    ttl_set_subject(ld, ts, nothing, nothing)
    ttl_set_predicate(ld, ts, nothing, nothing)
    ttl_set_graph(ld, ts, nothing, nothing)
    ttl_set_default_graph(ld, ts, nothing, nothing)
    ttl_free_resources(ts)
    ttl_clear_hash_table(ts.prefix_map)
    ttl_clear_hash_table(ts.blank_node_map)

    ts.base_uri = ts.empty_prefix = ts.bnode_prefix = ts.bnode_buffer = nothing     # memset
    ts.base_uri_len = ts.base_uri_base_len = ts.base_uri_host_len = 0
    ts.bnode_id = ts.bnode_prefix_end = ts.current_char = 0
    ts.input = nothing
    ts.recover = ts.recovered = R_STATEMENT
    ts.on_error = E_WARNING
    ts.format = D_AUTO
    ts.error_count = ts.count = 0
    ts.head = ts.tail = 0
    ts.prefix_map.count = ts.blank_node_map.count = 0
    return rc
end

# PORT: turtle.c free_turtle_parser as ttl_free_turtle_parser
"Clear the parser; Julia's GC frees it (turtle.c)."
function ttl_free_turtle_parser(
    ld::PL_local_data{T}, ts::turtle_state{T}
)::Nothing where {T}
    ttl_clear_turtle_parser(ld, ts)
    return nothing
end

# PORT: turtle.c set_subject as ttl_set_subject
# DIVERGES: the out parameter `resource **old` is a `Ref`.
"Make `r` the subject; with `old === nothing` the earlier one is freed, else `old` takes it (turtle.c)."
function ttl_set_subject(
    ld::PL_local_data{T}, ts::turtle_state{T}, r::Union{Nothing, ttl_resource{T}},
    old::Union{Nothing, Base.RefValue{Union{Nothing, ttl_resource{T}}}}
)::Bool where {T}
    if old !== nothing
        old[] = ts.current_subject
    else
        cur = ts.current_subject
        cur !== nothing && ttl_free_resource(ld, ts, cur)
    end
    ts.current_subject = r
    return true
end

# PORT: turtle.c set_anon_subject as ttl_set_anon_subject
"Make a fresh blank node the subject (turtle.c)."
function ttl_set_anon_subject(
    ld::PL_local_data{T}, ts::turtle_state{T},
    old::Union{Nothing, Base.RefValue{Union{Nothing, ttl_resource{T}}}}
)::Bool where {T}
    r = ttl_new_bnode(ts)
    ttl_set_subject(ld, ts, r, old)
    return true
end

# PORT: turtle.c set_predicate as ttl_set_predicate
"Make `r` the predicate, as `ttl_set_subject` (turtle.c)."
function ttl_set_predicate(
    ld::PL_local_data{T}, ts::turtle_state{T}, r::Union{Nothing, ttl_resource{T}},
    old::Union{Nothing, Base.RefValue{Union{Nothing, ttl_resource{T}}}}
)::Bool where {T}
    if old !== nothing
        old[] = ts.current_predicate
    else
        cur = ts.current_predicate
        cur !== nothing && ttl_free_resource(ld, ts, cur)
    end
    ts.current_predicate = r
    return true
end

# PORT: turtle.c set_format as ttl_set_format
"Change the language; TriG makes the current graph the default one (turtle.c)."
function ttl_set_format(ts::turtle_state, fmt::ttl_format)::Bool
    if ts.format != fmt
        if fmt == D_TRIG
            ts.default_graph = ts.current_graph
            ts.current_graph = nothing
        elseif fmt != D_TRIG_NO_GRAPH && fmt != D_TURTLE
            @assert false
        end
        ts.format = fmt
    end
    return true
end

# PORT: turtle.c set_graph as ttl_set_graph
"Make `r` the graph; the default graph is not freed (turtle.c)."
function ttl_set_graph(
    ld::PL_local_data{T}, ts::turtle_state{T}, r::Union{Nothing, ttl_resource{T}},
    old::Union{Nothing, Base.RefValue{Union{Nothing, ttl_resource{T}}}}
)::Bool where {T}
    if old !== nothing
        old[] = ts.current_graph
    else
        cur = ts.current_graph
        cur !== nothing && cur !== ts.default_graph && ttl_free_resource(ld, ts, cur)
    end
    ts.current_graph = r
    return true
end

# PORT: turtle.c set_default_graph as ttl_set_default_graph
"Make `r` the default graph (turtle.c)."
function ttl_set_default_graph(
    ld::PL_local_data{T}, ts::turtle_state{T}, r::Union{Nothing, ttl_resource{T}},
    old::Union{Nothing, Base.RefValue{Union{Nothing, ttl_resource{T}}}}
)::Bool where {T}
    if old !== nothing
        old[] = ts.default_graph
    else
        cur = ts.default_graph
        cur !== nothing && ttl_free_resource(ld, ts, cur)
    end
    ts.default_graph = r
    return true
end

# PORT: turtle.c set_empty_prefix as ttl_set_empty_prefix
"Make the IRI of `r` the prefix of `:local` (turtle.c)."
function ttl_set_empty_prefix(ts::turtle_state{T}, r::ttl_resource{T})::Bool where {T}
    @assert r.type == R_RESOURCE
    ts.empty_prefix = ttl_wcsdup(r.name::Vector{UInt32})
    return true
end

# PORT: turtle.c init_base_uri as ttl_init_base_uri
"Record the lengths of the parts of the base IRI (turtle.c)."
function ttl_init_base_uri(ts::turtle_state)::Bool
    base = ts.base_uri::Vector{UInt32}
    ts.base_uri_len = ttl_wcslen(base)
    s = ts.base_uri_len
    while s > 0 && base[s] != UInt32('/')
        s -= 1
    end
    ts.base_uri_base_len = s
    ts.base_uri_host_len = ttl_url_skip_to_path(base) - 1
    return true
end

# PORT: turtle.c set_base_uri as ttl_set_base_uri
"Make the IRI of `r` the base (turtle.c)."
function ttl_set_base_uri(ts::turtle_state{T}, r::ttl_resource{T})::Bool where {T}
    @assert r.type == R_RESOURCE
    ts.base_uri = ttl_wcsdup(r.name::Vector{UInt32})
    return ttl_init_base_uri(ts)
end

# PORT: turtle.c set_prefix as ttl_set_prefix
"Bind `prefix` to the IRI of `r` (turtle.c)."
function ttl_set_prefix(
    ts::turtle_state{T}, prefix::Vector{UInt32}, r::ttl_resource{T}
)::Bool where {T}
    @assert r.type == R_RESOURCE
    c = ttl_lookup_hash_map(ts.prefix_map, prefix)
    if c !== nothing
        c.s = ttl_wcsdup(r.name::Vector{UInt32})
        return true
    else
        return ttl_add_string_hash_map(ts.prefix_map, prefix, r.name::Vector{UInt32})
    end
end

#                    ******************************
#                    *           TRIPLES          *
#                    ******************************

# ORIGINAL: C's `char buf[256]` of `got_triple`, written by `SsnprintfX` and read back by the `%s` of `Sdprintf`: the text is
# written as UTF-8, cut after 255 bytes, and `%s` prints each byte as one Latin-1 character.
"`fm` with `args` written in a buffer of 256 bytes, as `Sdprintf`'s `%s` reads it."
function _ttl_name_buf(fm::String, args::SvaArg...)::String
    buf = zeros(UInt8, 256)
    SsnprintfX(buf, 256, fm, args...)
    return String(Char[Char(buf[i]) for i in 1:(findfirst(iszero, buf)::Int - 1)])
end

# ORIGINAL: C's `wchar_t *` as `Svfprintf` takes it; `nothing` is NULL.
"The wide characters `s` as an argument of `%Ws`."
_ttl_wcs(s::Vector{UInt32})::Vector{Int32} = Int32[c % Int32 for c in s]
_ttl_wcs(::Nothing)::Nothing = nothing

# PORT: turtle.c r_name as ttl_r_name
# DIVERGES: the text of the buffer is returned, not the buffer of the caller.
"`<iri>` or `bnode(N)`, for the debug print (turtle.c)."
function ttl_r_name(r::ttl_resource)::String
    r.type == R_BNODE && return _ttl_name_buf("bnode(%ld)", Int64(r.bnode_id))
    return _ttl_name_buf("<%Ws>", _ttl_wcs(r.name))
end

# PORT: turtle.c o_name as ttl_o_name
# DIVERGES: as `ttl_r_name`; the datatype is printed by its IRI. C passes the struct `type->v.r` where `%Ws` takes a pointer,
# which is undefined: the pinned build prints "(null)" there.
"The object as Turtle writes it, for the debug print (turtle.c)."
function ttl_o_name(o::ttl_object)::String
    o.type == O_RESOURCE && return ttl_r_name(o.r::ttl_resource)
    str = _ttl_wcs(o.string)
    o.lang !== nothing && return _ttl_name_buf("\"%Ws\"@%Ws", str, _ttl_wcs(o.lang))
    dt = o.datatype
    dt !== nothing && return _ttl_name_buf("\"%Ws\"^^<%Ws>", str, _ttl_wcs(dt.name))
    return _ttl_name_buf("\"%Ws\"", str)
end

# PORT: turtle.c put_resource as ttl_put_resource
"Put the atom, or the blank node, of `r` in `t` (turtle.c)."
function ttl_put_resource(
    ld::PL_local_data{T}, ts::turtle_state{T}, t::term_t, r::ttl_resource{T}
)::Bool where {T}
    if r.type == R_RESOURCE
        h = r.handle
        if h === nothing
            name = r.name::Vector{UInt32}
            h = PL_new_atom_wchars(ld, length(name), name)
            h === nothing && return PL_representation_error(ld, "code_point")
            PL_register_atom(ld, h::T)                      # (PL_new_atom_wchars' reference)
            r.handle = h
        end
        return PL_put_atom(ld, t, h::T)
    else
        prefix = ts.bnode_prefix
        if prefix !== nothing
            if ts.bnode_buffer === nothing
                ts.bnode_prefix_end = ttl_wcslen(prefix)
                ts.bnode_buffer = prefix[1:ts.bnode_prefix_end]
            end
            buffer = ts.bnode_buffer::Vector{UInt32}
            resize!(buffer, ts.bnode_prefix_end)            # swprintf at prefix_end
            append!(buffer, ttl_wcs(string(r.bnode_id)))
            PL_put_variable(ld, t)
            return PL_unify_wchars(ld, t, Int(PL_ATOM), length(buffer), buffer)
        else
            return PL_put_int64(ld, t, r.bnode_id) &&
                   PL_cons_functor_v(ld, t, _nt_functor(ld, :node, 1), t)
        end
    end
end

# PORT: turtle.c put_object as ttl_put_object
"Put the object `o` in `t` (turtle.c)."
function ttl_put_object(
    ld::PL_local_data{T}, ts::turtle_state{T}, t::term_t, o::ttl_object{T}
)::Bool where {T}
    o.type == O_RESOURCE && return ttl_put_resource(ld, ts, t, o.r::ttl_resource{T})

    str = o.string::Vector{UInt32}
    len = o.len == -1 ? ttl_wcslen(str) : o.len
    lang = o.lang
    dt = o.datatype
    if lang !== nothing
        av = PL_new_term_refs(ld, 2)
        if !PL_unify_wchars(ld, av + 0, Int(PL_ATOM), ttl_wcslen(lang), lang) ||
            !PL_unify_wchars(ld, av + 1, Int(PL_ATOM), len, str) ||
            !PL_cons_functor_v(ld, t, _nt_functor(ld, :lang, 2), av)
            return false
        end
    elseif dt !== nothing
        av = PL_new_term_refs(ld, 2)
        if !ttl_put_resource(ld, ts, av + 0, dt) ||
            !PL_unify_wchars(ld, av + 1, Int(PL_ATOM), len, str) ||
            !PL_cons_functor_v(ld, t, _nt_functor(ld, :type, 2), av)
            return false
        end
    else
        PL_put_variable(ld, t)
        PL_unify_wchars(ld, t, Int(PL_ATOM), len, str) || return false
    end

    return PL_cons_functor_v(ld, t, _nt_functor(ld, :literal, 1), t)
end

# PORT: turtle.c put_graph as ttl_put_graph
"Put the graph, as `Graph:Line` when the input counts positions, in `g`; `g` stays unbound without one (turtle.c)."
function ttl_put_graph(
    ld::PL_local_data{T}, ts::turtle_state{T}, g::term_t
)::Bool where {T}
    cg = ts.current_graph
    cg === nothing && return true
    ttl_put_resource(ld, ts, g, cg) || return false
    pos = (ts.input::IOSTREAM).position
    pos === nothing && return true

    line = PL_new_term_ref(ld)
    rc =
        line != 0 && PL_put_int64(ld, line, Int(pos.lineno)) &&
        PL_cons_functor(ld, g, _nt_functor(ld, Symbol(":"), 2), g, line)
    rc && PL_reset_term_refs(ld, line)
    return rc
end

# PORT: turtle.c got_triple as ttl_got_triple
"Add one `rdf/3` or `rdf/4` term to the list; with no list the triple is printed (turtle.c)."
function ttl_got_triple(
    ld::PL_local_data{T}, ts::turtle_state{T},
    s::ttl_resource{T}, p::ttl_resource{T}, o::ttl_object{T}
)::Bool where {T}
    first_triple = ts.count == 0
    ts.count += 1
    if first_triple && ts.format == D_AUTO
        ttl_set_format(ts, D_TURTLE)
    end

    if ts.tail != 0
        av = PL_new_term_refs(ld, 4)
        rdff = _nt_functor(ld, :rdf, ts.current_graph !== nothing ? 4 : 3)
        if ttl_put_resource(ld, ts, av + 0, s) &&
            ttl_put_resource(ld, ts, av + 1, p) &&
            ttl_put_object(ld, ts, av + 2, o) &&
            ttl_put_graph(ld, ts, av + 3) &&
            PL_cons_functor_v(ld, av + 0, rdff, av) &&
            PL_unify_list(ld, ts.tail, ts.head, ts.tail) &&
            PL_unify(ld, ts.head, av + 0)
            PL_reset_term_refs(ld, av + 0)
            return true
        end
        return false
    end

    _qlf_Sdprintf!(                                             # Sdprintf("Got %s %s %s\n", ...)
        ld, string("Got ", ttl_r_name(s), " ", ttl_r_name(p), " ", ttl_o_name(o), "\n")
    )
    return true
end

# PORT: turtle.c got_resource_triple as ttl_got_resource_triple
"A triple of the current subject and predicate with the resource `r` (turtle.c)."
function ttl_got_resource_triple(
    ld::PL_local_data{T}, ts::turtle_state{T}, r::ttl_resource{T}
)::Bool where {T}
    o = ttl_object{T}(O_RESOURCE, r, 0, nothing, nothing, nothing)
    return ttl_got_triple(
        ld, ts, ts.current_subject::ttl_resource{T},
        ts.current_predicate::ttl_resource{T}, o
    )
end

# PORT: turtle.c got_anon_triple as ttl_got_anon_triple
"A triple whose object is a fresh blank node (turtle.c)."
function ttl_got_anon_triple(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    ts.bnode_id += 1
    anon = ttl_resource{T}(R_BNODE, false, nothing, nothing, ts.bnode_id, nothing)
    return ttl_got_resource_triple(ld, ts, anon)
end

# PORT: turtle.c got_next_triple as ttl_got_next_triple
"The `rdf:rest` triple from the list cell `prev` to `nxt` (turtle.c)."
function ttl_got_next_triple(
    ld::PL_local_data{T}, ts::turtle_state{T}, prev::ttl_resource{T}, nxt::ttl_resource{T}
)::Bool where {T}
    o = ttl_object{T}(O_RESOURCE, nxt, 0, nothing, nothing, nothing)
    return ttl_got_triple(ld, ts, prev, ttl_RESOURCE(ts, RDF_REST_INDEX), o)
end

# PORT: turtle.c got_literal_triple as ttl_got_literal_triple
"A triple of the current subject and predicate with the literal `o` (turtle.c)."
function ttl_got_literal_triple(
    ld::PL_local_data{T}, ts::turtle_state{T}, o::ttl_object{T}
)::Bool where {T}
    return ttl_got_triple(
        ld, ts, ts.current_subject::ttl_resource{T},
        ts.current_predicate::ttl_resource{T}, o
    )
end

# PORT: turtle.c got_lang_triple as ttl_got_lang_triple
"A language tagged literal (turtle.c)."
function ttl_got_lang_triple(
    ld::PL_local_data{T}, ts::turtle_state{T}, len::Int,
    text::Vector{UInt32}, lang::Vector{UInt32}
)::Bool where {T}
    o = ttl_object{T}(O_LITERAL, nothing, len, text, lang, nothing)
    return ttl_got_literal_triple(ld, ts, o)
end

# PORT: turtle.c got_typed_triple as ttl_got_typed_triple
"A typed literal (turtle.c)."
function ttl_got_typed_triple(
    ld::PL_local_data{T}, ts::turtle_state{T}, len::Int,
    text::Vector{UInt32}, type::ttl_resource{T}
)::Bool where {T}
    o = ttl_object{T}(O_LITERAL, nothing, len, text, nothing, type)
    return ttl_got_literal_triple(ld, ts, o)
end

# PORT: turtle.c got_plain_triple as ttl_got_plain_triple
"A plain literal (turtle.c)."
function ttl_got_plain_triple(
    ld::PL_local_data{T}, ts::turtle_state{T}, len::Int, text::Vector{UInt32}
)::Bool where {T}
    o = ttl_object{T}(O_LITERAL, nothing, len, text, nothing, nothing)
    return ttl_got_literal_triple(ld, ts, o)
end

# PORT: turtle.c numeric_type as ttl_numeric_type
"The XSD datatype of a number (turtle.c)."
function ttl_numeric_type(
    ts::turtle_state{T}, type::ttl_number_type
)::ttl_resource{T} where {T}
    type == TTL_NUM_INTEGER && return ttl_RESOURCE(ts, XSD_INTEGER_INDEX)
    type == TTL_NUM_DECIMAL && return ttl_RESOURCE(ts, XSD_DECIMAL_INDEX)
    return ttl_RESOURCE(ts, XSD_DOUBLE_INDEX)
end

# PORT: turtle.c got_numeric_triple as ttl_got_numeric_triple
"A number, written as `text` (turtle.c)."
function ttl_got_numeric_triple(
    ld::PL_local_data{T}, ts::turtle_state{T}, text::Vector{UInt32}, type::ttl_number_type
)::Bool where {T}
    o = ttl_object{T}(O_LITERAL, nothing, -1, text, nothing, ttl_numeric_type(ts, type))
    return ttl_got_literal_triple(ld, ts, o)
end

# PORT: turtle.c got_boolean_triple as ttl_got_boolean_triple
"The literal `true` or `false` (turtle.c)."
function ttl_got_boolean_triple(
    ld::PL_local_data{T}, ts::turtle_state{T}, istrue::Bool
)::Bool where {T}
    o = ttl_object{T}(
        O_LITERAL, nothing, -1, ttl_wcs(istrue ? "true" : "false"), nothing,
        ttl_RESOURCE(ts, XSD_BOOLEAN_INDEX)
    )
    return ttl_got_literal_triple(ld, ts, o)
end

#                    ******************************
#                    *      NAMES AND IRIS        *
#                    ******************************

# PORT: turtle.c wcis_pn_chars_u as ttl_wcis_pn_chars_u
# DIVERGES: the name (ntriples.c has its own, which also takes `:`).
"`PN_CHARS_U` (164s) (turtle.c)."
ttl_wcis_pn_chars_u(c::Int)::Bool = wcis_pn_chars_base(c) || c == Int('_')

# PORT: turtle.c wcis_pn_chars as ttl_wcis_pn_chars
"`PN_CHARS` (turtle.c)."
ttl_wcis_pn_chars(c::Int)::Bool = ttl_wcis_pn_chars_u(c) || wcis_pn_chars_extra(c)

# PORT: turtle.c read_hex as ttl_read_hex
# DIVERGES: the out parameter `int *cp` is returned: `(result, cp)`.
"Read `count` hexadecimal digits (turtle.c)."
function ttl_read_hex(
    ld::PL_local_data{T}, ts::turtle_state{T}, count::Int, cp::Int
)::Tuple{Bool, Int} where {T}
    c = UInt32(0)                                           # C's `unsigned int`

    while count > 0
        count -= 1
        if ttl_next(ts)
            v = ttl_hexd(ts.current_char)
            if v >= 0
                c = UInt32(16) * c + v % UInt32
            else
                return ttl_syntax_error(ld, ts, "Illegal UCHAR"), cp
            end
        else
            return false, cp
        end
    end

    c > 0x10ffff && return ttl_syntax_error(ld, ts, "Illegal UCHAR"), cp

    return true, Int(c)
end

# PORT: turtle.c read_uchar as ttl_read_uchar
# DIVERGES: as `ttl_read_hex`.
"Read the escape after a `\\` in an IRIREF (turtle.c)."
function ttl_read_uchar(
    ld::PL_local_data{T}, ts::turtle_state{T}, cp::Int
)::Tuple{Bool, Int} where {T}
    if ttl_next(ts)
        ts.current_char == Int('u') && return ttl_read_hex(ld, ts, 4, cp)
        ts.current_char == Int('U') && return ttl_read_hex(ld, ts, 8, cp)
        return ttl_syntax_error(ld, ts, "Illegal \\-escape"), cp
    end
    return false, cp
end

# PORT: turtle.c starts_plx as ttl_starts_plx
"The first character of a `PLX` (turtle.c)."
ttl_starts_plx(c::Int)::Bool = c == Int('%') || c == Int('\\')

# PORT: turtle.c read_plx as ttl_read_plx
"Read a `%XX` or a local escape into `b` (turtle.c)."
function ttl_read_plx(
    ld::PL_local_data{T}, ts::turtle_state{T}, b::ttl_string_buffer
)::Bool where {T}
    if ts.current_char == Int('%')
        h1 = 0
        h2 = 0
        if ttl_next(ts) && (h1=ts.current_char; ttl_hexd(h1) >= 0) &&
            ttl_next(ts) && (h2=ts.current_char; ttl_hexd(h2) >= 0)
            ttl_addBuf(b, Int('%'))
            ttl_addBuf(b, h1)
            ttl_addBuf(b, h2)
            return true
        end
        return ttl_syntax_error(ld, ts, "Illegal %XX escape")
    elseif ts.current_char == Int('\\')
        if ttl_next(ts) && ttl_is_local_escape(ts.current_char)
            ttl_addBuf(b, ts.current_char)
            return true
        end
        return ttl_syntax_error(ld, ts, "Illegal \\-escape in local name")
    end

    return false
end

# PORT: turtle.c read_iri_ref as ttl_read_iri_ref
"Read the rest of `<...>`, the `<` being the current character (turtle.c)."
function ttl_read_iri_ref(
    ld::PL_local_data{T}, ts::turtle_state{T}
)::Union{Nothing, ttl_resource{T}} where {T}
    b = ttl_string_buffer()

    while true
        ttl_next(ts) || return nothing
        c = ts.current_char

        if ttl_is_iri_char(c)
            ttl_addBuf(b, c)
        elseif c == Int('>')
            ttl_next(ts)
            ttl_addBuf(b, TTL_EOS)
            return ttl_make_absolute_resource(ts, b)
        elseif c == Int('\\')
            ok, c = ttl_read_uchar(ld, ts, c)
            ok || return nothing
            ttl_addBuf(b, c)
        else
            ttl_syntax_error(ld, ts, "Illegal IRIREF")
            return nothing
        end
    end
end

# PORT: turtle.c read_pn_prefix as ttl_read_pn_prefix
"Read a `PN_PREFIX` into `b`, zero terminated (turtle.c)."
function ttl_read_pn_prefix(
    ld::PL_local_data{T}, ts::turtle_state{T}, b::ttl_string_buffer
)::Bool where {T}
    if wcis_pn_chars_base(ts.current_char)
        ttl_initBuf(b)
        ttl_addBuf(b, ts.current_char)
    else
        return ttl_syntax_error(ld, ts, "PN_PREFIX expected")
    end
    while true
        if ttl_next(ts)
            if ttl_wcis_pn_chars(ts.current_char)
                ttl_addBuf(b, ts.current_char)
                continue
            end
            if ts.current_char == Int('.')
                c = Speekcode(ts.input::IOSTREAM)
                if ttl_wcis_pn_chars(c) || c == Int('.')
                    ttl_addBuf(b, ts.current_char)
                    continue
                end
            end
            ttl_addBuf(b, TTL_EOS)
            return true
        else
            return false
        end
    end
end

# PORT: turtle.c pn_local_start as ttl_pn_local_start
"The first character of a `PN_LOCAL` (turtle.c)."
function ttl_pn_local_start(c::Int)::Bool
    return ttl_wcis_pn_chars_u(c) || c == Int(':') || ttl_is_digit(c)
end

# PORT: turtle.c read_pn_local as ttl_read_pn_local
"Read a `PN_LOCAL` into `b`, zero terminated (turtle.c)."
function ttl_read_pn_local(
    ld::PL_local_data{T}, ts::turtle_state{T}, b::ttl_string_buffer
)::Bool where {T}
    if ttl_pn_local_start(ts.current_char)
        ttl_initBuf(b)
        ttl_addBuf(b, ts.current_char)
    elseif ttl_starts_plx(ts.current_char)
        ttl_initBuf(b)
        ttl_read_plx(ld, ts, b) || return false
    else
        return ttl_syntax_error(ld, ts, "PN_LOCAL expected")
    end
    while true
        if ttl_next(ts)
            if ttl_wcis_pn_chars(ts.current_char) || ts.current_char == Int(':')
                ttl_addBuf(b, ts.current_char)
                continue
            end
            if ttl_starts_plx(ts.current_char)
                ttl_read_plx(ld, ts, b) || return false
                continue
            end
            if ts.current_char == Int('.')
                c = Speekcode(ts.input::IOSTREAM)
                if ttl_wcis_pn_chars(c) || c == Int(':') || c == Int('.') || c == Int('%')
                    ttl_addBuf(b, ts.current_char)
                    continue
                end
            end
            ttl_addBuf(b, TTL_EOS)
            return true
        else
            return false
        end
    end
end

# PORT: turtle.c read_blank_node_label as ttl_read_blank_node_label
"Read the rest of `_:name`; one name gives one blank node (turtle.c)."
function ttl_read_blank_node_label(
    ld::PL_local_data{T}, ts::turtle_state{T}
)::Union{Nothing, ttl_resource{T}} where {T}
    ttl_next(ts) || return nothing
    if ts.current_char != Int(':')
        ttl_syntax_error(ld, ts, "Expected \":\" after \"_\"")
        return nothing
    end
    ttl_next(ts) || return nothing
    if ttl_wcis_pn_chars_u(ts.current_char) || ttl_is_digit(ts.current_char)
        name = ttl_string_buffer()
        ttl_addBuf(name, ts.current_char)
        while true
            ttl_next(ts) || return nothing
            if ttl_wcis_pn_chars(ts.current_char)
                ttl_addBuf(name, ts.current_char)
                continue
            end
            if ts.current_char == Int('.')
                pc = Speekcode(ts.input::IOSTREAM)
                if ttl_wcis_pn_chars(pc) || pc == Int('.')
                    ttl_addBuf(name, ts.current_char)
                    continue
                end
            end
            ttl_addBuf(name, TTL_EOS)
            break
        end
        if ts.blank_node_map.size == 0                      # lazy creation of bnode map
            ttl_init_hash_map(ts.blank_node_map, INIT_BNODE_SIZE) || return nothing
        end
        c = ttl_lookup_hash_map(ts.blank_node_map, name)
        if c !== nothing
            return ttl_new_bnode_from_id(ts, c.bnode_id)
        else
            r = ttl_new_bnode(ts)
            cell = ttl_hash_cell(ttl_wcsdup(name), nothing, nothing, r.bnode_id)
            ttl_add_hash_map(ts.blank_node_map, cell)
            return r
        end
    else
        ttl_syntax_error(ld, ts, "Blank node identifier expected")
        return nothing
    end
end

# PORT: turtle.c IRI_VERB
const IRI_VERB = 0x1
# PORT: turtle.c IRI_BOOL
const IRI_BOOL = 0x2

# PORT: turtle.c read_iri as ttl_read_iri
# DIVERGES: (4); `LITERAL_TRUE` and `LITERAL_FALSE` are `ts.literal_true` and `ts.literal_false`.
"Read an IRI or prefixed name; with `IRI_VERB` also `a`, with `IRI_BOOL` also `true` and `false` (turtle.c)."
function ttl_read_iri(
    ld::PL_local_data{T}, ts::turtle_state{T}, flags::Int
)::Union{Nothing, ttl_resource{T}} where {T}
    ttl_skip_ws(ts) || return nothing
    if ts.current_char == Int('<')
        return ttl_read_iri_ref(ld, ts)
    elseif ts.current_char == Int(':')
        ttl_next(ts) || return nothing
        if ttl_pn_local_start(ts.current_char) || ttl_starts_plx(ts.current_char)
            pn_local = ttl_string_buffer()
            if ttl_read_pn_local(ld, ts, pn_local)
                return ttl_resolve_iri(ld, ts, nothing, pn_local)
            end
        else
            return ttl_resolve_iri(ld, ts, nothing, nothing)
        end
        return nothing
    else
        pn_prefix = ttl_string_buffer()
        if ttl_read_pn_prefix(ld, ts, pn_prefix)
            r::Union{Nothing, ttl_resource{T}} = nothing
            if ts.current_char == Int(':')
                if !ttl_next(ts)
                    r = nothing
                elseif ttl_pn_local_start(ts.current_char) ||
                    ttl_starts_plx(ts.current_char)
                    pn_local = ttl_string_buffer()
                    if ttl_read_pn_local(ld, ts, pn_local)
                        r = ttl_resolve_iri(ld, ts, pn_prefix, pn_local)
                    end
                else
                    r = ttl_resolve_iri(ld, ts, pn_prefix, nothing)
                end
            elseif (flags & Int(IRI_VERB)) != 0 && ttl_wcsdup(pn_prefix) == ttl_wcs("a")
                r = ttl_RESOURCE(ts, RDF_TYPE_INDEX)
            elseif (flags & Int(IRI_BOOL)) != 0
                if ttl_wcsdup(pn_prefix) == ttl_wcs("true")
                    r = ts.literal_true
                elseif ttl_wcsdup(pn_prefix) == ttl_wcs("false")
                    r = ts.literal_false
                end
            end
            r === nothing && ttl_syntax_error(ld, ts, "Expected \":\"")
            return r
        end
        return nothing
    end
end

# PORT: turtle.c read_verb as ttl_read_verb
# DIVERGES: the macro `RECOVER` is written out.
"""
Read a predicate and make it the current one. If it cannot be read, the input is advanced to the next `;` or end of statement
(turtle.c).
"""
function ttl_read_verb(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    while true
        or_ = ts.recover                                    # RECOVER(R_PREDOBJLIST, ...)
        ts.recover = R_PREDOBJLIST
        ts.recovered = R_STATEMENT
        r = ttl_read_iri(ld, ts, Int(IRI_VERB))
        ts.recover = or_
        r !== nothing && return ttl_set_predicate(ld, ts, r, nothing)
        ts.recovered == R_PREDOBJLIST && ttl_next(ts) && continue
        break
    end

    return false
end

#                    ******************************
#                    *   STRINGS AND NUMBERS      *
#                    ******************************

# PORT: turtle.c read_echar_or_uchar as ttl_read_echar_or_uchar
# DIVERGES: as `ttl_read_hex`.
"Read the escape after a `\\` in a string (turtle.c)."
function ttl_read_echar_or_uchar(
    ld::PL_local_data{T}, ts::turtle_state{T}, cp::Int
)::Tuple{Bool, Int} where {T}
    if ttl_next(ts)
        c = ts.current_char
        c == Int('t') && return true, Int('\t')
        c == Int('b') && return true, Int('\b')
        c == Int('n') && return true, Int('\n')
        c == Int('r') && return true, Int('\r')
        c == Int('f') && return true, Int('\f')
        c == Int('\\') && return true, Int('\\')
        c == Int('"') && return true, Int('"')
        c == Int('\'') && return true, Int('\'')
        c == Int('u') && return ttl_read_hex(ld, ts, 4, cp)
        c == Int('U') && return ttl_read_hex(ld, ts, 8, cp)
        return ttl_syntax_error(ld, ts, "Illegal \\-escape in string"), cp
    end
    return false, cp
end

# PORT: turtle.c read_short_string as ttl_read_short_string
"Read the rest of a string quoted by one `q`, then the next character (turtle.c)."
function ttl_read_short_string(
    ld::PL_local_data{T}, ts::turtle_state{T}, q::Int, text::ttl_string_buffer
)::Bool where {T}
    while true
        c = ts.current_char
        if c == Int('\n') || c == Int('\r')
            return ttl_syntax_error(ld, ts, "Unexpected newline in short string")
        elseif c == -1
            return ttl_syntax_error(ld, ts, "End-of-file in short string")
        elseif c == Int('\\')
            ok, e = ttl_read_echar_or_uchar(ld, ts, 0)
            ok || return false
            ttl_addBuf(text, e)
        elseif c == q
            ttl_addBuf(text, TTL_EOS)
            return ttl_next(ts)
        else
            ttl_addBuf(text, c)
        end
        ttl_next(ts) || break
    end

    return false
end

# PORT: turtle.c read_long_string as ttl_read_long_string
# DIVERGES: `goto retry` is a `continue` that does not read on.
"Read the rest of a string quoted by three `q`, then the next character (turtle.c)."
function ttl_read_long_string(
    ld::PL_local_data{T}, ts::turtle_state{T}, q::Int, text::ttl_string_buffer
)::Bool where {T}
    while true
        c = ts.current_char                                 # retry:
        if c == Int('\\')
            ok, e = ttl_read_echar_or_uchar(ld, ts, 0)
            ok || return false
            ttl_addBuf(text, e)
        elseif c == -1
            return ttl_syntax_error(ld, ts, "End-of-file in long string")
        elseif c == q                                       # one
            ttl_next(ts) || return false
            if ts.current_char == q                         # two
                ttl_next(ts) || return false
                if ts.current_char == q                     # three
                    ttl_addBuf(text, TTL_EOS)
                    return ttl_next(ts)
                else
                    ttl_addBuf(text, q)
                    ttl_addBuf(text, q)
                end
            else
                ttl_addBuf(text, q)
            end
            continue                                        # goto retry
        else
            ttl_addBuf(text, c)
        end
        ttl_next(ts) || break
    end

    return false
end

# PORT: turtle.c read_lang as ttl_read_lang
"Read a language tag into `b`, zero terminated (turtle.c)."
function ttl_read_lang(
    ld::PL_local_data{T}, ts::turtle_state{T}, b::ttl_string_buffer
)::Bool where {T}
    minus = 0
    fminus = true

    ttl_initBuf(b)
    while true
        if ttl_is_lang_char(ts.current_char, minus)
            ttl_addBuf(b, ts.current_char)
            fminus = false
        elseif ts.current_char == Int('-') && !fminus
            ttl_addBuf(b, ts.current_char)
            minus += 1
            fminus = true
        elseif !fminus
            ttl_addBuf(b, TTL_EOS)
            return true
        else
            return ttl_syntax_error(ld, ts, "LANGTAG expected")
        end
        ttl_next(ts) || return false
    end
end

# PORT: turtle.c read_string as ttl_read_string
"Read a Turtle string, the current character being its quote; stops with the character after it read (turtle.c)."
function ttl_read_string(
    ld::PL_local_data{T}, ts::turtle_state{T}, text::ttl_string_buffer
)::Bool where {T}
    q = ts.current_char

    ttl_next(ts) || return false
    ttl_initBuf(text)
    if ts.current_char == q
        if Speekcode(ts.input::IOSTREAM) == q
            ttl_next(ts)
            return ttl_next(ts) && ttl_read_long_string(ld, ts, q, text)
        else
            ttl_addBuf(text, TTL_EOS)                       # empty '' or ""
            return ttl_next(ts)
        end
    else
        return ttl_read_short_string(ld, ts, q, text)
    end
end

# PORT: turtle.c read_digits as ttl_read_digits
"Add the digits to `b` and count them; -1 on a stream error (turtle.c)."
function ttl_read_digits(ts::turtle_state, b::ttl_string_buffer)::Int
    count = 0

    while true
        if ttl_is_digit(ts.current_char)
            ttl_addBuf(b, ts.current_char)
            count += 1
        else
            return count
        end
        ttl_next(ts) || return -1
    end
end

# PORT: turtle.c read_exponent as ttl_read_exponent
"Read the exponent, the end of a number (turtle.c)."
function ttl_read_exponent(ts::turtle_state, num::ttl_string_buffer)::Bool
    ttl_addBuf(num, ts.current_char)                        # add [eE]
    ttl_next(ts) || return false                            # skip [eE]
    if (ts.current_char == Int('-') || ts.current_char == Int('+')) &&
        ttl_is_digit(Speekcode(ts.input::IOSTREAM))
        ttl_addBuf(num, ts.current_char)
        ttl_next(ts)
    end
    rc = ttl_read_digits(ts, num)
    if rc > 0
        ttl_addBuf(num, TTL_EOS)
        return true
    end
    return false
end

# PORT: turtle.c read_number as ttl_read_number
# DIVERGES: the out parameter `number_type *numtype` is returned: `(result, numtype)`.
"Read an integer, decimal or double into `num`, zero terminated (turtle.c)."
function ttl_read_number(
    ts::turtle_state, num::ttl_string_buffer
)::Tuple{Bool, ttl_number_type}
    numtype = TTL_NUM_INTEGER

    ttl_initBuf(num)
    if ts.current_char == Int('-') || ts.current_char == Int('+')
        ttl_addBuf(num, ts.current_char)
        ttl_next(ts) || return false, numtype
    end
    # +-
    rc = ttl_read_digits(ts, num)
    rc < 0 && return false, numtype
    # +-[0-9]*
    if ts.current_char == Int('.')
        c = Speekcode(ts.input::IOSTREAM)
        if !ttl_is_digit(c) && c != Int('e') && c != Int('E')
            rc == 0 && return false, numtype                # lone ., +., -.
            ttl_addBuf(num, TTL_EOS)                        # goto done
            return true, numtype
        end
        numtype = TTL_NUM_DECIMAL
        ttl_addBuf(num, Int('.'))
        ttl_next(ts) || return false, numtype
        ttl_read_digits(ts, num) < 0 && return false, numtype
        if ts.current_char == Int('e') || ts.current_char == Int('E')
            numtype = TTL_NUM_DOUBLE
            return ttl_read_exponent(ts, num), numtype
        end
        ttl_addBuf(num, TTL_EOS)                            # done:
        return true, numtype
    elseif ts.current_char == Int('e') || ts.current_char == Int('E')
        numtype = TTL_NUM_DOUBLE
        return ttl_read_exponent(ts, num), numtype
    else
        ttl_addBuf(num, TTL_EOS)
        return true, numtype
    end
end

# PORT: turtle.c my_wcscasecmp as ttl_my_wcscasecmp
# ORIGINAL: C compiles it only where the C library has no `wcscasecmp`.
"Compare two wide texts ignoring case; a missing character reads as the terminating zero (turtle.c)."
function ttl_my_wcscasecmp(s1::Vector{UInt32}, s2::Vector{UInt32})::Int
    s1 === s2 && return 0

    i = 1
    while true
        n1 = i <= length(s1) ? Int(lowercase(Char(s1[i]))) : 0
        n2 = i <= length(s2) ? Int(lowercase(Char(s2[i]))) : 0
        i += 1
        (n1 == 0 || n1 != n2) && return n1 - n2
    end
end

#                    ******************************
#                    *   COLLECTIONS AND LISTS    *
#                    ******************************

# PORT: turtle.c read_collection as ttl_read_collection
"Read `( object ... )`, the `(` being the current character; the resource of the list, or `nothing` (turtle.c)."
function ttl_read_collection(
    ld::PL_local_data{T}, ts::turtle_state{T}
)::Union{Nothing, ttl_resource{T}} where {T}
    olds = Ref{Union{Nothing, ttl_resource{T}}}(nothing)
    oldp = Ref{Union{Nothing, ttl_resource{T}}}(nothing)
    collection::Union{Nothing, ttl_resource{T}} = nothing

    (ttl_next(ts) && ttl_skip_ws(ts)) || return nothing

    while true
        if ts.current_char == Int(')')
            ttl_next(ts) || break                           # goto error_out

            if collection !== nothing
                prevr = Ref{Union{Nothing, ttl_resource{T}}}(nothing)
                ttl_set_subject(ld, ts, olds[], prevr)
                ttl_set_predicate(ld, ts, oldp[], nothing)
                prev = prevr[]::ttl_resource{T}
                rc = ttl_got_next_triple(ld, ts, prev, ttl_RESOURCE(ts, RDF_NIL_INDEX))
                (!rc || prev !== collection) && ttl_free_resource(ld, ts, prev)

                return rc ? collection : nothing
            else
                return ttl_RESOURCE(ts, RDF_NIL_INDEX)
            end
        end

        if collection !== nothing
            prevr = Ref{Union{Nothing, ttl_resource{T}}}(nothing)
            ttl_set_anon_subject(ld, ts, prevr) || break
            prev = prevr[]::ttl_resource{T}
            ttl_got_next_triple(ld, ts, prev, ts.current_subject::ttl_resource{T}) || break
            prev !== collection && ttl_free_resource(ld, ts, prev)
        else
            (
                ttl_set_anon_subject(ld, ts, olds) &&
                ttl_set_predicate(
                    ld, ts, ttl_RESOURCE(ts, RDF_FIRST_INDEX), oldp
                )
            ) || return nothing
            collection = ts.current_subject
        end

        (ttl_read_object(ld, ts) && ttl_skip_ws(ts)) || break
    end

    if collection !== nothing                               # error_out:
        ttl_set_subject(ld, ts, olds[], nothing)                # restore
        ttl_set_predicate(ld, ts, oldp[], nothing)
    end
    return nothing
end

# PORT: turtle.c read_blank_node_property_list as ttl_read_blank_node_property_list
"Process `[ predicate_object_list ]`, the first `[` being eaten already (turtle.c)."
function ttl_read_blank_node_property_list(
    ld::PL_local_data{T}, ts::turtle_state{T}
)::Union{Nothing, ttl_resource{T}} where {T}
    olds = Ref{Union{Nothing, ttl_resource{T}}}(nothing)
    bnode = Ref{Union{Nothing, ttl_resource{T}}}(nothing)
    oldp = Ref{Union{Nothing, ttl_resource{T}}}(nothing)

    rc =
        ttl_set_anon_subject(ld, ts, olds) &&
        ttl_set_predicate(ld, ts, nothing, oldp) &&
        ttl_read_predicate_object_list(ld, ts, "]")
    ttl_set_subject(ld, ts, olds[], bnode)
    ttl_set_predicate(ld, ts, oldp[], nothing)

    rc && ts.current_char == Int(']') && ttl_next(ts) && return bnode[]

    rc && ttl_syntax_error(ld, ts, "Expected \"]\"")

    return nothing
end

#                    ******************************
#                    *      STATEMENT PARSER      *
#                    ******************************

# PORT: turtle.c read_object as ttl_read_object
"Read one object and emit the triple (or triples) of the current subject and predicate (turtle.c)."
function ttl_read_object(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    ttl_skip_ws(ts) || return false

    c = ts.current_char
    if c == Int('<')
        iri = ttl_read_iri_ref(ld, ts)
        return iri !== nothing && ttl_object_resource(ld, ts, iri)
    elseif c == Int('[')
        (ttl_next(ts) && ttl_skip_ws(ts)) || return false
        ts.current_char == Int(']') && return ttl_next(ts) && ttl_got_anon_triple(ld, ts)
        bnode = ttl_read_blank_node_property_list(ld, ts)
        return bnode !== nothing && ttl_object_resource(ld, ts, bnode)
    elseif c == Int('(')
        list = ttl_read_collection(ld, ts)
        return list !== nothing && ttl_object_resource(ld, ts, list)
    elseif c == Int('_')
        label = ttl_read_blank_node_label(ld, ts)
        return label !== nothing && ttl_object_resource(ld, ts, label)
    end

    number = false
    if c == Int('.')                                        # Decimal
        ttl_is_digit(Speekcode(ts.input::IOSTREAM)) ||
            return ttl_syntax_error(ld, ts, "Unexpected \".\" (missing object)")
        number = true                                       # FALLTHROUGH
    elseif c == Int('+') || c == Int('-')                   # Signed INTEGER|DECIMAL|DOUBLE
        number = true
    end

    if !number && c != Int('"') && c != Int('\'')           # default
        if ttl_is_digit(c)
            number = true                                   # goto case_number
        else
            r = ttl_read_iri(ld, ts, Int(IRI_BOOL))
            r === nothing && return false
            if r === ts.literal_true || r === ts.literal_false
                return ttl_got_boolean_triple(ld, ts, r === ts.literal_true)
            end
            return ttl_object_resource(ld, ts, r)
        end
    end

    if number                                               # case_number:
        num = ttl_string_buffer()
        ok, numtype = ttl_read_number(ts, num)
        ok && return ttl_got_numeric_triple(ld, ts, num, numtype)
        # FALLTHROUGH
    end

    return ttl_read_string_object(ld, ts)
end

# ORIGINAL: C's `rc = got_resource_triple(ts, r); free_resource(ts, r); return rc;`.
"Emit the triple with object `r`, then free `r`."
function ttl_object_resource(
    ld::PL_local_data{T}, ts::turtle_state{T}, r::ttl_resource{T}
)::Bool where {T}
    rc = ttl_got_resource_triple(ld, ts, r)
    ttl_free_resource(ld, ts, r)
    return rc
end

# ORIGINAL: the `case '"': case '\''` branch of `read_object`.
"A string object, with its optional language or datatype."
function ttl_read_string_object(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    text = ttl_string_buffer()

    ttl_read_string(ld, ts, text) || return false
    ttl_skip_ws(ts) || return false

    if ts.current_char == Int('@')
        lang = ttl_string_buffer()
        rc = ttl_next(ts) && ttl_skip_ws(ts) && ttl_read_lang(ld, ts, lang)
        if rc
            rc = ttl_got_lang_triple(ld, ts, ttl_bufSize(text) - 1, text, lang)
        end
        return rc
    elseif ts.current_char == Int('^')
        if ttl_next(ts) && ts.current_char == Int('^')
            if ttl_next(ts) && ttl_skip_ws(ts)
                r = ttl_read_iri(ld, ts, 0)
                if r !== nothing
                    rc = ttl_got_typed_triple(ld, ts, ttl_bufSize(text) - 1, text, r)
                    ttl_free_resource(ld, ts, r)
                    return rc
                end
            end
            return false
        end
        return ttl_syntax_error(ld, ts, "Invalid literal, expected ^")
    end

    return ttl_got_plain_triple(ld, ts, ttl_bufSize(text) - 1, text)
end

# PORT: turtle.c read_object_list as ttl_read_object_list
# DIVERGES: the macro `RECOVER` is written out.
"Read `object (\",\" object)*` (turtle.c)."
function ttl_read_object_list(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    while true
        or_ = ts.recover                                    # RECOVER(R_OBJLIST, ...)
        ts.recover = R_OBJLIST
        ts.recovered = R_STATEMENT
        rc = ttl_read_object(ld, ts)
        ts.recover = or_

        ttl_skip_ws(ts) || return false

        if ts.current_char == Int(',')
            ttl_next(ts) && continue
            return false
        end
        ts.current_char == Int(';') && return true

        return rc
    end
end

# PORT: turtle.c read_predicate_object_list as ttl_read_predicate_object_list
"Read verbs with their object lists; `end_` are the characters that may follow a last `;` (turtle.c)."
function ttl_read_predicate_object_list(
    ld::PL_local_data{T}, ts::turtle_state{T}, end_::String
)::Bool where {T}
    while true
        (ttl_read_verb(ld, ts) && ttl_read_object_list(ld, ts) && ttl_skip_ws(ts)) ||
            return false

        if ts.current_char == Int(';')
            while true                                      # empty:
                (ttl_next(ts) && ttl_skip_ws(ts)) || return false
                if ts.current_char <= 256                   # strchr(end, c), c as a char
                    b = ts.current_char % UInt8
                    (b == 0x00 || b in codeunits(end_)) && return true
                end
                ts.current_char == Int(';') || break
            end
            continue
        end

        return true
    end
end

# PORT: turtle.c read_directive_name as ttl_read_directive_name
"Read the name of a directive into `b`, zero terminated (turtle.c)."
function ttl_read_directive_name(
    ld::PL_local_data{T}, ts::turtle_state{T}, b::ttl_string_buffer
)::Bool where {T}
    ttl_initBuf(b)

    wcis_pn_chars_base(ts.current_char) ||
        return ttl_syntax_error(ld, ts, "Directive name expected")
    ttl_addBuf(b, ts.current_char)

    while true
        ttl_next(ts) || return false
        if ttl_wcis_pn_chars(ts.current_char)
            ttl_addBuf(b, ts.current_char)
        else
            ttl_addBuf(b, TTL_EOS)
            return true
        end
    end
end

# PORT: turtle.c read_end_of_clause as ttl_read_end_of_clause
"Read the `.` that ends a statement, followed by white space or the end of the input (turtle.c)."
function ttl_read_end_of_clause(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    ttl_skip_ws(ts) && ts.current_char == Int('.') && ttl_next(ts) &&
        (ts.current_char == -1 || ttl_is_ws(ts.current_char)) && return true

    return ttl_syntax_error(ld, ts, "End of statement expected")
end

# PORT: turtle.c prefix_directive as ttl_prefix_directive
"Read what follows `@prefix` or `PREFIX` (turtle.c)."
function ttl_prefix_directive(
    ld::PL_local_data{T}, ts::turtle_state{T}, needs_end_of_statement::Bool
)::Bool where {T}
    if ts.current_char == Int(':')
        if ttl_next(ts) && ttl_skip_ws(ts)
            r = ttl_read_iri_ref(ld, ts)
            if r !== nothing
                if !needs_end_of_statement || ttl_read_end_of_clause(ld, ts)
                    rc = ttl_set_empty_prefix(ts, r)
                    ttl_free_resource(ld, ts, r)
                    return rc
                end
                ttl_free_resource(ld, ts, r)
            end
        end
    else
        pn_prefix = ttl_string_buffer()
        if ttl_read_pn_prefix(ld, ts, pn_prefix)
            if ts.current_char == Int(':')
                if ttl_next(ts) && ttl_skip_ws(ts)
                    r = ttl_read_iri_ref(ld, ts)
                    if r !== nothing
                        rc =
                            (!needs_end_of_statement || ttl_read_end_of_clause(ld, ts)) &&
                            ttl_set_prefix(ts, ttl_wcsdup(pn_prefix), r)
                        ttl_free_resource(ld, ts, r)
                        return rc
                    end
                end
            else
                return ttl_syntax_error(ld, ts, "Expected \":\"")
            end
        end
    end

    return ttl_syntax_error(ld, ts, "Invalid @prefix directive")
end

# PORT: turtle.c directive as ttl_directive
"Read what follows `@`: `base` or `prefix` (turtle.c)."
function ttl_directive(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    b = ttl_string_buffer()

    if ttl_read_directive_name(ld, ts, b)
        ttl_skip_ws(ts) || return false

        name = ttl_wcsdup(b)
        if name == ttl_wcs("base")
            r = ttl_read_iri_ref(ld, ts)
            rc = r !== nothing && ttl_read_end_of_clause(ld, ts) && ttl_set_base_uri(ts, r)
            r !== nothing && ttl_free_resource(ld, ts, r)
            rc && return true

            return ttl_syntax_error(ld, ts, "Invalid @base directive")
        elseif name == ttl_wcs("prefix")
            return ttl_prefix_directive(ld, ts, true)
        else
            return ttl_syntax_error(ld, ts, "Unknown directive")
        end
    end

    return ttl_syntax_error(ld, ts, "Invalid directive")
end

# PORT: turtle.c sparql_base_directive as ttl_sparql_base_directive
"Read what follows the SPARQL `BASE` keyword (turtle.c)."
function ttl_sparql_base_directive(
    ld::PL_local_data{T}, ts::turtle_state{T}
)::Bool where {T}
    if ttl_skip_ws(ts)
        r = ttl_read_iri_ref(ld, ts)
        if r !== nothing
            rc = ttl_set_base_uri(ts, r)
            ttl_free_resource(ld, ts, r)
            return rc
        end
    end
    return false
end

# PORT: turtle.c sparql_prefix_directive as ttl_sparql_prefix_directive
"Read what follows the SPARQL `PREFIX` keyword (turtle.c)."
function ttl_sparql_prefix_directive(
    ld::PL_local_data{T}, ts::turtle_state{T}
)::Bool where {T}
    return ttl_skip_ws(ts) && ttl_prefix_directive(ld, ts, false)
end

# PORT: turtle.c final_predicate_object_list as ttl_final_predicate_object_list
"Read the predicates and objects of the subject `statement` has read, and what ends them (turtle.c)."
function ttl_final_predicate_object_list(
    ld::PL_local_data{T}, ts::turtle_state{T}
)::Bool where {T}
    end_ = ts.format == D_TRIG && ts.current_graph !== nothing ? "}." : "."

    ttl_read_predicate_object_list(ld, ts, end_) || return false

    ts.current_char == Int('}') && ts.format == D_TRIG && ts.current_graph !== nothing &&
        return true

    return ttl_read_end_of_clause(ld, ts)
end

# PORT: turtle.c starts_graph as ttl_starts_graph
"1 if a graph body starts here (`{` or `= {`), 0 if not, -1 on an error (turtle.c)."
function ttl_starts_graph(ld::PL_local_data{T}, ts::turtle_state{T})::Int where {T}
    if ts.current_char == Int('=')
        (ttl_next(ts) && ttl_skip_ws(ts)) || return -1     # input error
        ts.current_char == Int('{') && return 1
        ttl_syntax_error(ld, ts, "TriG: Expected \"{\" after \"=\"")
        return -1
    end

    return ts.current_char == Int('{') ? 1 : 0
end

# PORT: turtle.c NO_GRAPH as ttl_NO_GRAPH
# DIVERGES: a C macro that returns from its caller; here the caller writes `graph_keyword_seen && return ttl_NO_GRAPH(...)`.
"The error for a `GRAPH` keyword that no graph follows (turtle.c)."
function ttl_NO_GRAPH(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    return ttl_syntax_error(ld, ts, "graph IRI expected after GRAPH keyword")
end

# PORT: turtle.c graph_or_final_predicate_object_list as ttl_graph_or_final_predicate_object_list
# DIVERGES: `int *must_be_graph` is a value: its one caller returns without reading it again.
"After an IRI or blank node `r` that may name a graph or be a subject (turtle.c)."
function ttl_graph_or_final_predicate_object_list(
    ld::PL_local_data{T}, ts::turtle_state{T}, r::ttl_resource{T}, graph_keyword_seen::Bool
)::Bool where {T}
    if !ttl_skip_ws(ts)
        graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
        return false
    end

    rc = ttl_starts_graph(ld, ts)
    if rc == 1
        if ts.format == D_AUTO || ts.format == D_TRIG
            ts.format == D_AUTO && ttl_set_format(ts, D_TRIG)
            if ts.current_graph === nothing
                ttl_set_graph(ld, ts, r, nothing)
                return ttl_next(ts) && ttl_statement(ld, ts)
            end
            return ttl_syntax_error(
                ld, ts, "TriG: Unexpected \"{\" (nested graphs are not allowed)"
            )
        end
        if ts.format == D_TURTLE
            ttl_syntax_warning(
                ld, ts,
                "Unexpected \"<graph> {\" in Turtle format (assuming TriG, ignoring graphs)"
            )
            ttl_set_format(ts, D_TRIG_NO_GRAPH)
        end
        ttl_free_resource(ld, ts, r)                            # discard graph name
        return ttl_next(ts) && ttl_statement(ld, ts)
    elseif rc == 0
        ttl_set_subject(ld, ts, r, nothing)

        graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
        return ttl_final_predicate_object_list(ld, ts)
    end

    return false                                            # error from starts_graph()
end

# PORT: turtle.c statement as ttl_statement
# DIVERGES: `goto retry` is a loop.
"Read one statement (a directive, a graph delimiter or the triples of a subject); true also at the end of input (turtle.c)."
function ttl_statement(ld::PL_local_data{T}, ts::turtle_state{T})::Bool where {T}
    graph_keyword_seen = false

    while true                                              # retry:
        ttl_skip_ws(ts) || return false

        c = ts.current_char
        if c == Int('@')                                    # directive
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            return ttl_next(ts) && ttl_directive(ld, ts)
        elseif c == Int('}')
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            if ts.format == D_TRIG
                ttl_set_graph(ld, ts, nothing, nothing)
                return ttl_next(ts)                         # return } as empty triple set
            elseif ts.format == D_TRIG_NO_GRAPH
                return ttl_next(ts)
            end
            return ttl_syntax_error(ld, ts, "Unexpected \"}\" in Turtle format")
        elseif c == Int('{')
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            if ts.format == D_AUTO || ts.format == D_TRIG
                ts.format == D_AUTO && ttl_set_format(ts, D_TRIG)
                if ts.current_graph === nothing
                    ttl_next(ts) || return false
                    ttl_set_graph(ld, ts, ts.default_graph, nothing)
                    continue
                end
                return ttl_syntax_error(
                    ld, ts, "TriG: Unexpected \"{\" (nested graphs are not allowed)"
                )
            end
            if ts.format == D_TURTLE
                ttl_syntax_warning(
                    ld, ts,
                    "Unexpected \"{\" in Turtle format (assuming TriG, ignoring graphs)"
                )
                ttl_set_format(ts, D_TRIG_NO_GRAPH)
            end
            ttl_next(ts) || return false
            continue
        elseif c == Int('<')
            iri = ttl_read_iri_ref(ld, ts)
            return iri !== nothing &&
                   ttl_graph_or_final_predicate_object_list(ld, ts, iri, graph_keyword_seen)
        elseif c == Int('[')
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            (ttl_next(ts) && ttl_skip_ws(ts)) || return false
            if ts.current_char == Int(']')
                ttl_set_anon_subject(ld, ts, nothing) || return false
                return ttl_next(ts) && ttl_final_predicate_object_list(ld, ts)
            end
            bnode = ttl_read_blank_node_property_list(ld, ts)
            if bnode !== nothing
                ttl_skip_ws(ts) || return false
                ts.current_char == Int('.') && return ttl_read_end_of_clause(ld, ts)
                ttl_set_subject(ld, ts, bnode, nothing)
                return ttl_final_predicate_object_list(ld, ts)
            end
            return ttl_syntax_error(ld, ts, "Illegal subject (expected \"]\")")
        elseif c == Int('(')
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            list = ttl_read_collection(ld, ts)
            if list !== nothing
                ttl_set_subject(ld, ts, list, nothing)
                return ttl_final_predicate_object_list(ld, ts)
            end
            return false
        elseif c == Int('_')
            label = ttl_read_blank_node_label(ld, ts)
            return label !== nothing &&
                   ttl_graph_or_final_predicate_object_list(
                ld, ts, label, graph_keyword_seen
            )
        elseif c == Int(':')
            ttl_next(ts) || return false

            if ttl_pn_local_start(ts.current_char) || ttl_starts_plx(ts.current_char)
                pn_local = ttl_string_buffer()
                if ttl_read_pn_local(ld, ts, pn_local)
                    r = ttl_resolve_iri(ld, ts, nothing, pn_local)
                    r !== nothing && return ttl_graph_or_final_predicate_object_list(
                        ld, ts, r, graph_keyword_seen
                    )
                end
            else
                r = ttl_resolve_iri(ld, ts, nothing, nothing)
                r !== nothing && return ttl_graph_or_final_predicate_object_list(
                    ld, ts, r, graph_keyword_seen
                )
            end

            return false
        elseif c == -1
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            return true                                     # End of file
        end

        pn_prefix = ttl_string_buffer()                     # default:
        ttl_read_pn_prefix(ld, ts, pn_prefix) || return false
        if ttl_my_wcscasecmp(pn_prefix, ttl_wcs("BASE")) == 0
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            return ttl_sparql_base_directive(ld, ts)
        end
        if ttl_my_wcscasecmp(pn_prefix, ttl_wcs("PREFIX")) == 0
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            return ttl_sparql_prefix_directive(ld, ts)
        end
        if ttl_my_wcscasecmp(pn_prefix, ttl_wcs("GRAPH")) == 0 &&
            ts.current_char != Int(':')
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            if ts.format == D_TURTLE
                ttl_syntax_warning(
                    ld, ts,
                    "Unexpected \"GRAPH\" in Turtle format (assuming TriG, ignoring graphs)"
                )
                ttl_set_format(ts, D_TRIG_NO_GRAPH)
            elseif ts.format == D_AUTO
                ttl_set_format(ts, D_TRIG)
            end
            ttl_next(ts) || return false
            graph_keyword_seen = true

            continue
        end

        if ts.current_char == Int(':')
            ttl_next(ts) || return false

            if ttl_pn_local_start(ts.current_char) || ttl_starts_plx(ts.current_char)
                pn_local = ttl_string_buffer()
                if ttl_read_pn_local(ld, ts, pn_local)
                    r = ttl_resolve_iri(ld, ts, pn_prefix, pn_local)
                    r !== nothing && return ttl_graph_or_final_predicate_object_list(
                        ld, ts, r, graph_keyword_seen
                    )
                end
            else
                r = ttl_resolve_iri(ld, ts, pn_prefix, nothing)
                r !== nothing && return ttl_graph_or_final_predicate_object_list(
                    ld, ts, r, graph_keyword_seen
                )
            end
        else
            graph_keyword_seen && return ttl_NO_GRAPH(ld, ts)
            return ttl_syntax_error(ld, ts, "Expected \":\"")
        end

        return false
    end
end

#                    ******************************
#                    *           SYMBOL           *
#                    ******************************

# ORIGINAL: upstream's `PL_blob_data(symbol, NULL, NULL)` of a parser blob: the number in its bytes, (5).
"The number in the bytes `b` of a parser blob."
function ttl_parser_number(b::Vector{UInt8})::Int
    n = 0
    for i in 1:8
        n = (n << 8) | Int(b[i])
    end
    return n
end

# ORIGINAL: the same read for the hooks, which get the atom word.
"The number of the parser blob atom `aref`."
function ttl_parser_number_of_atom(gd::PL_global_data{T}, aref::word)::Int where {T}
    return ttl_parser_number(PL_blob_data(gd.atoms, aref)[1]::Vector{UInt8})
end

# PORT: turtle.c acquire_parser as ttl_acquire_parser
"The `acquire` hook does nothing (turtle.c)."
ttl_acquire_parser(data::D, aref::word) where {D} = nothing

# PORT: turtle.c release_parser as ttl_release_parser
# DIVERGES: (5): the record is dropped from the database.
"The `release` hook (turtle.c)."
function ttl_release_parser(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    n = ttl_parser_number_of_atom(gd, aref)
    r = gd.turtle_parsers[n]
    if r !== nothing
        ps = r::ttl_parser_symbol{T}
        state = ps.state
        state === nothing || ttl_free_turtle_parser(ld, state)
        gd.turtle_parsers[n] = nothing
    end
    return true
end

# PORT: turtle.c compare_parsers as ttl_compare_parsers
# DIVERGES: (5): the order of the numbers, where the C compares addresses; its second test is `psb < psa`, the same as
# the first, so the smaller of two gives 0. That is kept.
"The `compare` hook (turtle.c)."
function ttl_compare_parsers(ld::PL_local_data{T}, a::word, b::word)::Int where {T}
    gd = _query_gd(ld)
    psa = ttl_parser_number_of_atom(gd, a)
    psb = ttl_parser_number_of_atom(gd, b)
    return if psa > psb
        1
    elseif psb < psa
        -1
    else
        0
    end
end

# PORT: turtle.c write_parser as ttl_write_parser
# DIVERGES: (5): `%p` prints the number.
"The `write` hook: `<turtle_parser>(0x...)` (turtle.c)."
function ttl_write_parser(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    n = ttl_parser_number_of_atom(_query_gd(ld), aref)
    return Sfprintf(s, "<turtle_parser>(%p)", n) >= 0
end

# PORT: turtle.c turtle_blob
# DIVERGES: (5); `PL_BLOB_NOCOPY` is not set, the blob holds a number.
"The blob type of a parser (turtle.c `turtle_blob`)."
const turtle_blob = PL_blob_t(
    UInt32(0), "turtle_parser", ttl_release_parser, ttl_compare_parsers, ttl_write_parser,
    ttl_acquire_parser, nothing, nothing
)

# PORT: turtle.c get_turtle_parser as ttl_get_turtle_parser
# DIVERGES: the state is returned, `nothing` for the C's `FALSE`.
"The parser of the blob in `t`; `nothing`, without an error, if `t` holds no parser (turtle.c)."
function ttl_get_turtle_parser(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, turtle_state{T}} where {T}
    r = PL_get_blob(ld, t)
    if r !== nothing && r[3] === turtle_blob
        data = _query_gd(ld).turtle_parsers[ttl_parser_number(r[1])]
        if data !== nothing
            ps = data::ttl_parser_symbol{T}
            @assert ps.magic == TTL_PARSER_MAGIC
            ps.state === nothing || return ps.state
        end
        PL_permission_error(ld, "access", "destroyed_turtle_parser", t)
        return nothing
    end
    return nothing
end

# PORT: turtle.c unify_turtle_parser as ttl_unify_turtle_parser
# DIVERGES: (5); no `memory` error.
"Unify `parser` with a new blob of the parser `ts` (turtle.c)."
function ttl_unify_turtle_parser(
    ld::PL_local_data{T}, parser::term_t, ts::turtle_state{T}
)::Bool where {T}
    gd = _query_gd(ld)
    n = registry_add!(gd.turtle_parsers, ttl_parser_symbol{T}(ts, TTL_PARSER_MAGIC))    # its own number: other threads add too
    bytes = collect(reinterpret(UInt8, UInt64[hton(UInt64(n))]))
    return PL_unify_blob(ld, parser, bytes, length(bytes), turtle_blob)
end

#                    ******************************
#                    *         PREDICATES         *
#                    ******************************

# PORT: turtle.c turtle_parser_options as ttl_turtle_parser_options
const ttl_turtle_parser_options = (
    PL_option_t(:base_uri, OPT_TERM),
    PL_option_t(:anon_prefix, OPT_TERM),
    PL_option_t(:graph, OPT_TERM),
    PL_option_t(:format, OPT_TERM),
    PL_option_t(:on_error, OPT_TERM)
)

# PORT: turtle.c create_turtle_parser as pl_create_turtle_parser3_va
"`create_turtle_parser(-Parser, +Stream, +Options)` (turtle.c)."
function pl_create_turtle_parser3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    parser = PL__t0
    stream = PL_get_stream(ld, PL__t0 + 1, SIO_INPUT)
    stream === nothing && return FFALSE
    ts = ttl_new_turtle_parser(ld, stream)
    ts === nothing && return FFALSE

    vals = PL_scan_options(
        ld, PL__t0 + 2, 0, "turtle_option", ttl_turtle_parser_options
    )
    vals === nothing && return FFALSE

    if vals[1] !== nothing                                      # base_uri
        b = PL_get_wchars(ld, vals[1]::Int, CVT_ATOM | CVT_EXCEPTION, false)
        b === nothing && return FFALSE
        r = ttl_new_resource(ts, b)
        ttl_set_base_uri(ts, r) || return FFALSE
        ttl_free_resource(ld, ts, r)
    end
    if vals[2] !== nothing                                      # anon_prefix
        anon_prefix = vals[2]::Int
        if PL_is_functor(ld, anon_prefix, mk_sym(T, :node), 1)
            ts.bnode_prefix = nothing
        else
            prefix = PL_get_wchars(ld, anon_prefix, CVT_ATOM | CVT_EXCEPTION, false)
            prefix === nothing && return FFALSE
            ts.bnode_prefix = ttl_wcsdup(prefix)
        end
    end
    if vals[3] !== nothing                                      # graph
        g = PL_get_atom_ex(ld, vals[3]::Int)
        g === nothing && return FFALSE
        ttl_set_graph(ld, ts, ttl_atom_resource(ld, ts, g), nothing) || return FFALSE
    end
    if vals[4] !== nothing                                      # format
        format = vals[4]::Int
        d = PL_get_atom_ex(ld, format)
        d === nothing && return FFALSE
        if sym_key(d) == sym_key(mk_sym(T, :turtle))
            ts.format = D_TURTLE
        elseif sym_key(d) == sym_key(mk_sym(T, :trig))
            ts.format = D_TRIG
        elseif sym_key(d) == sym_key(mk_sym(T, :auto))
            ts.format = D_AUTO
        else
            PL_domain_error(ld, "format_option", format)
            return FFALSE
        end
    end
    if vals[5] !== nothing                                      # on_error
        on_error = vals[5]::Int
        mode = PL_get_atom_ex(ld, on_error)
        mode === nothing && return FFALSE
        if sym_key(mode) == sym_key(mk_sym(T, :error))
            ts.on_error = E_ERROR
        elseif sym_key(mode) == sym_key(mk_sym(T, :warning))
            ts.on_error = E_WARNING
        else
            PL_domain_error(ld, "on_error_option", on_error)
            return FFALSE
        end
    end

    if ts.format == D_TRIG && ts.current_graph !== nothing
        ts.default_graph = ts.current_graph
        ts.current_graph = nothing
    end

    ttl_unify_turtle_parser(ld, parser, ts) && return FTRUE
    ttl_free_turtle_parser(ld, ts)
    return FFALSE
end

# PORT: turtle.c destroy_turtle_parser as pl_destroy_turtle_parser1_va
"`turtle_destroy_parser(+Parser)` (turtle.c)."
function pl_destroy_turtle_parser1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = ttl_get_turtle_parser(ld, PL__t0)
    ts === nothing && return FFALSE
    return ttl_clear_turtle_parser(ld, ts) ? FTRUE : FFALSE
end

# PORT: turtle.c turtle_parse_options as ttl_turtle_parse_options
const ttl_turtle_parse_options = (
    PL_option_t(:parse, OPT_TERM), PL_option_t(:count, OPT_TERM)
)

# PORT: turtle.c turtle_parse as pl_turtle_parse3_va
# DIVERGES: a destroyed parser has no input; we raise the `permission_error` the C has for a parser
# without a state.
"`turtle_parse(+Parser, -Triples, +Options)` (turtle.c)."
function pl_turtle_parse3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = ttl_get_turtle_parser(ld, PL__t0)
    ts === nothing && return FFALSE
    tail = PL_copy_term_ref(ld, PL__t0 + 1)
    count = term_t(0)
    parse_document = true

    vals = PL_scan_options(
        ld, PL__t0 + 2, 0, "turtle_option", ttl_turtle_parse_options
    )
    vals === nothing && return FFALSE
    vals[2] === nothing || (count = vals[2]::Int)
    if vals[1] !== nothing
        parse = vals[1]::Int
        what = PL_get_atom_ex(ld, parse)
        what === nothing && return FFALSE
        if sym_key(what) == sym_key(mk_sym(T, :statement))
            parse_document = false
        elseif sym_key(what) == sym_key(mk_sym(T, :document))
            parse_document = true
        else
            PL_domain_error(ld, "parse_option", parse)
            return FFALSE
        end
    end

    in = ts.input
    if in === nothing
        PL_permission_error(ld, "access", "destroyed_turtle_parser", PL__t0)
        return FFALSE
    end

    if count == 0
        ts.head = PL_new_term_ref(ld)
        ts.tail = tail
    end

    if parse_document
        while true
            ttl_statement(ld, ts)
            PL_exception(ld, 0) != 0 && return FFALSE
            Sfeof(in) == 0 || break
        end
    else
        ttl_statement(ld, ts)
        PL_exception(ld, 0) != 0 && return FFALSE
    end

    ts.head = term_t(0)
    ts.tail = term_t(0)

    if count != 0 && !PL_unify_int64(ld, count, Int64(ts.count))
        return FFALSE
    end

    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: turtle.c turtle_graph as pl_turtle_graph2_va
"`turtle_graph(+Parser, -Graph)`: the current graph of the parser (turtle.c)."
function pl_turtle_graph2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = ttl_get_turtle_parser(ld, PL__t0)
    ts === nothing && return FFALSE
    g = ts.current_graph
    if g !== nothing
        tmp = PL_new_term_ref(ld)
        if ttl_put_resource(ld, ts, tmp, g)
            return PL_unify(ld, PL__t0 + 1, tmp) ? FTRUE : FFALSE
        end
    end
    return FFALSE
end

# PORT: turtle.c turtle_set_graph as pl_turtle_set_graph2_va
"`turtle_set_graph(+Parser, +Graph)`: set the current graph of the parser (turtle.c)."
function pl_turtle_set_graph2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = ttl_get_turtle_parser(ld, PL__t0)
    ts === nothing && return FFALSE
    g = PL_get_atom_ex(ld, PL__t0 + 1)
    g === nothing && return FFALSE
    r = ts.current_graph
    r === nothing || return ttl_set_atom_resource(ld, r, g) ? FTRUE : FFALSE
    ts.current_graph = ttl_atom_resource(ld, ts, g)
    return FTRUE
end

# PORT: turtle.c turtle_prefixes as pl_turtle_prefixes2_va
"`turtle_prefixes(+Parser, -Pairs)`: the prefixes as `Prefix-IRI` pairs (turtle.c)."
function pl_turtle_prefixes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = ttl_get_turtle_parser(ld, PL__t0)
    ts === nothing && return FFALSE
    tail = PL_copy_term_ref(ld, PL__t0 + 1)
    head = PL_new_term_ref(ld)
    pair = PL_new_functor(ld, mk_sym(T, :-), 2)

    for i in 1:(ts.prefix_map.size)
        c = ts.prefix_map.entries[i]
        while c !== nothing
            value = c.s::Vector{UInt32}
            PL_unify_list(ld, tail, head, tail) &&
            PL_unify_term(
                _query_gd(ld), ld, head, PL_FUNCTOR, pair,
                PL_NWCHARS, ttl_wcslen(c.name), c.name,
                PL_NWCHARS, ttl_wcslen(value), value
            ) ||
                return FFALSE
            c = c.next
        end
    end

    empty = ts.empty_prefix                             # @prefix : <...> (SYNC: 11.1.3 ad017be)
    if empty !== nothing
        PL_unify_list(ld, tail, head, tail) &&
        PL_unify_term(
            _query_gd(ld), ld, head, PL_FUNCTOR, pair,
            PL_NWCHARS, 0, UInt32[0],
            PL_NWCHARS, ttl_wcslen(empty), empty
        ) ||
            return FFALSE
    end

    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: turtle.c turtle_base as pl_turtle_base2_va
"`turtle_base(+Parser, -Base)`: the base IRI (turtle.c)."
function pl_turtle_base2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = ttl_get_turtle_parser(ld, PL__t0)
    ts === nothing && return FFALSE
    b = ts.base_uri
    b === nothing && return FFALSE
    return PL_unify_wchars(ld, PL__t0 + 1, PL_ATOM, ttl_wcslen(b), b) ? FTRUE : FFALSE
end

# PORT: turtle.c turtle_error_count as pl_turtle_error_count2_va
"`turtle_error_count(+Parser, -Count)` (turtle.c)."
function pl_turtle_error_count2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = ttl_get_turtle_parser(ld, PL__t0)
    ts === nothing && return FFALSE
    return PL_unify_int64(ld, PL__t0 + 1, Int64(ts.error_count)) ? FTRUE : FFALSE
end

# PORT: turtle.c turtle_format as pl_turtle_format2_va
"`turtle_format(+Parser, -Format)`: `auto`, `turtle` or `trig` (turtle.c)."
function pl_turtle_format2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ts = ttl_get_turtle_parser(ld, PL__t0)
    ts === nothing && return FFALSE
    a = if ts.format == D_AUTO
        :auto
    elseif ts.format == D_TURTLE
        :turtle
    else
        :trig
    end
    return PL_unify_atom(ld, PL__t0 + 1, mk_sym(T, a)) ? FTRUE : FFALSE
end

#                    ******************************
#                    *        WRITE SUPPORT       *
#                    ******************************

# The narrow readers give ISO Latin-1 bytes; upstream's `s[0]&0xff` is the byte.
# DIVERGES, for `ttl_skip_plx`, `ttl_is_pn_local`: the bytes are unsigned, so `ttl_hexd` never gets the negative
# value a `char` above 127 is.

# PORT: turtle.c skip_plx as ttl_skip_plx
# DIVERGES: returns the index after the escape, 0 for `NULL`; `e` is one past the last index.
"The index after the `%XX` at `s[i]`, or 0 (turtle.c)."
function ttl_skip_plx(s::Vector{UInt8}, i::Int, e::Int)::Int
    if i + 3 < e && s[i] == UInt8('%') && ttl_hexd(Int(s[i + 1])) >= 0 &&
        ttl_hexd(Int(s[i + 2])) >= 0
        return i + 3
    end
    return 0
end

# PORT: turtle.c is_pn_local as ttl_is_pn_local
# DIVERGES: the text is `s[from:from+len-1]`. A byte that starts no `PLX` keeps its position, where C sets `s` to NULL and
# goes on to its `.` test; a `.` never gets there, as it is a local escape.
"True if the `len` bytes of `s` from `from` are a `PN_LOCAL` (turtle.c)."
function ttl_is_pn_local(s::Vector{UInt8}, from::Int, len::Int)::Bool
    len > 0 || return true
    e = from + len
    i = from
    c = Int(s[i])

    if ttl_pn_local_start(c) || ttl_is_local_escape(c)
        i += 1
    else
        i = ttl_skip_plx(s, i, e)
        i == 0 && return false
    end

    while i < e
        c = Int(s[i])

        if ttl_wcis_pn_chars(c) || c == Int(':') || ttl_is_local_escape(c)
            i += 1
            continue
        end
        j = ttl_skip_plx(s, i, e)
        if j != 0
            i = j
            continue
        end
        if c == Int('.') && i + 1 < e
            c = Int(s[i + 1])
            if ttl_wcis_pn_chars(c) || c == Int(':') || c == Int('.') || c == Int('%')
                i += 1
                continue
            end
        end
        return false
    end
    return true
end

# PORT: turtle.c wskip_plx as ttl_wskip_plx
# DIVERGES: as `ttl_skip_plx`.
"The index after the `%XX` at `s[i]` of a wide text, or 0 (turtle.c)."
function ttl_wskip_plx(s::Vector{UInt32}, i::Int, e::Int)::Int
    if i + 3 < e && s[i] == UInt32('%') && ttl_hexd(Int(s[i + 1])) >= 0 &&
        ttl_hexd(Int(s[i + 2])) >= 0
        return i + 3
    end
    return 0
end

# PORT: turtle.c wis_pn_local as ttl_wis_pn_local
# DIVERGES: as `ttl_is_pn_local`.
"True if the `len` wide characters of `s` from `from` are a `PN_LOCAL` (turtle.c)."
function ttl_wis_pn_local(s::Vector{UInt32}, from::Int, len::Int)::Bool
    len > 0 || return true
    e = from + len
    i = from
    c = Int(s[i])

    if ttl_pn_local_start(c) || ttl_is_local_escape(c)
        i += 1
    else
        i = ttl_wskip_plx(s, i, e)
        i == 0 && return false
    end

    while i < e
        c = Int(s[i])

        if ttl_wcis_pn_chars(c) || c == Int(':') || ttl_is_local_escape(c)
            i += 1
            continue
        end
        j = ttl_wskip_plx(s, i, e)
        if j != 0
            i = j
            continue
        end
        if c == Int('.') && i + 1 < e
            c = Int(s[i + 1])
            if ttl_wcis_pn_chars(c) || c == Int(':') || c == Int('.') || c == Int('%')
                i += 1
                continue
            end
        end
        return false
    end
    return true
end

# PORT: turtle.c turtle_pn_local as pl_turtle_pn_local1_va
"`turtle_pn_local(+Atom)`: the atom is a valid Turtle local name (turtle.c)."
function pl_turtle_pn_local1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    narrow = PL_get_nchars(ld, PL__t0, CVT_ATOM)
    if narrow !== nothing
        s = narrow[2]
        return ttl_is_pn_local(s, 1, narrow[1]) ? FTRUE : FFALSE
    end
    w = PL_get_wchars(ld, PL__t0, CVT_ATOM | CVT_EXCEPTION)
    w === nothing && return FFALSE
    return ttl_wis_pn_local(w, 1, length(w)) ? FTRUE : FFALSE
end

# PORT: turtle.c iri_turtle_prefix as pl_iri_turtle_prefix2_va
# DIVERGES: the empty IRI fails here before any byte is read.
"`iri_turtle_prefix(+IRI, -Prefix)`: the part of the IRI before its last `/` or `#` (turtle.c)."
function pl_iri_turtle_prefix2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    prefix = PL__t0 + 1
    narrow = PL_get_nchars(ld, PL__t0, CVT_ATOM)
    if narrow !== nothing
        len, s = narrow
        len > 0 || return FFALSE
        e = len
        while e > 1 && s[e] != UInt8('/') && s[e] != UInt8('#')
            e -= 1
        end
        if e <= len && (s[e] == UInt8('/') || s[e] == UInt8('#'))
            e += 1
        end
        if ttl_is_pn_local(s, e, len + 1 - e)
            return PL_unify_atom_nchars(ld, prefix, e - 1, s) ? FTRUE : FFALSE
        end
        return FFALSE
    end
    w = PL_get_wchars(ld, PL__t0, CVT_ATOM | CVT_EXCEPTION)
    w === nothing && return FFALSE
    n = length(w)
    n > 0 || return FFALSE
    k = n
    while k > 1 && w[k] != UInt32('/') && w[k] != UInt32('#')
        k -= 1
    end
    if k <= n && (w[k] == UInt32('/') || w[k] == UInt32('#'))
        k += 1
    end
    if ttl_wis_pn_local(w, k, n + 1 - k)
        return PL_unify_wchars(ld, prefix, PL_ATOM, k - 1, w) ? FTRUE : FFALSE
    end
    return FFALSE
end

#                    ******************************
#                    *           WRITING          *
#                    ******************************

# PORT: turtle.c ttl_put_uesc
"Write the code of `c` with the `uesc` format of turtle.c."
function ttl_put_uesc(s::IOSTREAM, c::Int)::Int
    c <= 0xffff && return Sfprintf(s, "\\u%04x", c)
    return Sfprintf(s, "\\U%08x", c)
end

# PORT: turtle.c ttl_put_character
"Write one character, escaped where the stream or Turtle needs it (turtle.c)."
function ttl_put_character(ld::PL_local_data{T}, s::IOSTREAM, c::Int)::Int where {T}
    c >= 32 && c <= 126 && return Sputcode(c, s)
    c <= 31 && return ttl_put_uesc(s, c)
    if c >= 127 && c < 0x10ffff
        s.encoding == ENC_ASCII && return ttl_put_uesc(s, c)
        s.encoding == ENC_ISO_LATIN_1 && c > 255 && return ttl_put_uesc(s, c)
        return Sputcode(c, s)
    end

    PL_representation_error(ld, "turtle_character")
    return -1
end

# PORT: turtle.c ttl_put_echaracter
"As `ttl_put_character`, with `\\t`, `\\n` and `\\r` (turtle.c)."
function ttl_put_echaracter(ld::PL_local_data{T}, s::IOSTREAM, c::Int)::Int where {T}
    c2 = 0
    if c == Int('\t')
        c2 = Int('t')
    elseif c == Int('\n')
        c2 = Int('n')
    elseif c == Int('\r')
        c2 = Int('r')
    else
        return ttl_put_character(ld, s, c)
    end

    rc = Sputcode(Int('\\'), s)
    rc < 0 && return rc
    return Sputcode(c2, s)
end

# PORT: turtle.c ttl_put_scharacter
"A character of a quoted string: `\"` and `\\` are escaped too (turtle.c)."
function ttl_put_scharacter(ld::PL_local_data{T}, s::IOSTREAM, c::Int)::Int where {T}
    if c == Int('"') || c == Int('\\')
        rc = Sputcode(Int('\\'), s)
        rc < 0 && return rc
        return Sputcode(c, s)
    end
    return ttl_put_echaracter(ld, s, c)
end

# PORT: turtle.c write_long_q as ttl_write_long_q
"Write `\"\"\"` (turtle.c)."
function ttl_write_long_q(out::IOSTREAM)::Nothing
    Sputcode(Int('"'), out)
    Sputcode(Int('"'), out)
    Sputcode(Int('"'), out)
    return nothing
end

# ORIGINAL: the two equal loops of turtle_write_quoted_string over `char` and over `pl_wchar_t`; false is `goto error`.
"Write the characters `text` as a Turtle string, long or short."
function ttl_write_quoted_text(
    ld::PL_local_data{T}, out::IOSTREAM, text::AbstractVector{U}, write_long::Bool
)::Bool where {T, U <: Unsigned}
    e = length(text)
    if write_long
        ttl_write_long_q(out)
        for i in 1:e
            c = Int(text[i])
            if c == Int('"') && (
                (i + 1 <= e && text[i + 1] != U('"')) ||
                (i + 2 <= e && text[i + 2] != U('"'))
            )
                Sputcode(Int('"'), out) < 0 && return false     # StryPutcode
            elseif c == Int('\n') || c == Int('\r')
                Sputcode(c, out) < 0 && return false
            elseif ttl_put_scharacter(ld, out, c) < 0
                return false
            end
        end
        ttl_write_long_q(out)
    else
        Sputcode(Int('"'), out) < 0 && return false
        for i in 1:e
            ttl_put_scharacter(ld, out, Int(text[i])) < 0 && return false
        end
        Sputcode(Int('"'), out) < 0 && return false
    end
    return true
end

# PORT: turtle.c turtle_write_quoted_string as pl_turtle_write_quoted_string3_va
"`turtle_write_quoted_string(+Stream, +Value, ?WriteLong)` (turtle.c)."
function pl_turtle_write_quoted_string3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    stream_t = PL__t0
    value = PL__t0 + 1
    wlong = PL__t0 + 2
    write_long::Union{Nothing, Bool} = nothing                  # -1

    vwlong = PL_is_variable(ld, wlong)
    if !vwlong
        write_long = PL_get_bool_ex(ld, wlong)
        write_long === nothing && return FFALSE
    end
    out = PL_get_stream_handle(ld, stream_t)
    out === nothing && return FFALSE

    narrow = PL_get_nchars(ld, value, CVT_ATOM | CVT_STRING)
    wide = if narrow === nothing
        PL_get_wchars(ld, value, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)
    else
        nothing
    end
    if narrow === nothing && wide === nothing                   # error:
        PL_release_stream(ld, out)
        return FFALSE
    end

    if write_long === nothing
        write_long = if narrow === nothing
            any(c -> c == UInt32('\r') || c == UInt32('\n'), wide::Vector{UInt32})
        else
            any(c -> c == UInt8('\r') || c == UInt8('\n'), view(narrow[2], 1:(narrow[1])))
        end
    end
    long = write_long::Bool
    if vwlong && !PL_unify_bool(ld, wlong, long)
        PL_release_stream(ld, out)
        return FFALSE
    end

    ok = if narrow === nothing
        ttl_write_quoted_text(ld, out, wide::Vector{UInt32}, long)
    else
        ttl_write_quoted_text(ld, out, view(narrow[2], 1:(narrow[1])), long)
    end
    if !ok                                                      # error:
        PL_release_stream(ld, out)
        return FFALSE
    end
    return PL_release_stream(ld, out) ? FTRUE : FFALSE
end

# PORT: turtle.c ttl_put_ucharacter
"A character of an IRI: those not allowed in one are written `%XX` (turtle.c)."
function ttl_put_ucharacter(ld::PL_local_data{T}, s::IOSTREAM, c::Int)::Int where {T}
    if c in (
        Int('>'), Int('<'), Int('\\'), Int('^'), Int('|'), Int('{'), Int('}'), Int('"'),
        Int('`'), Int(' ')
    )
        rc = Sfprintf(s, "%%%02x", c)
        rc < 0 && return rc
        return 0
    end
    return ttl_put_character(ld, s, c)
end

# ORIGINAL: the two equal loops of turtle_write_uri; false is `goto error`.
"Write the characters `text` between `<` and `>`."
function ttl_write_uri_text(
    ld::PL_local_data{T}, out::IOSTREAM, text::AbstractVector{U}
)::Bool where {T, U <: Unsigned}
    Sputcode(Int('<'), out) < 0 && return false
    for c in text
        ttl_put_ucharacter(ld, out, Int(c)) < 0 && return false
    end
    return Sputcode(Int('>'), out) >= 0
end

# PORT: turtle.c turtle_write_uri as pl_turtle_write_uri2_va
"`turtle_write_uri(+Stream, +URI)` (turtle.c)."
function pl_turtle_write_uri2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    out = PL_get_stream_handle(ld, PL__t0)
    out === nothing && return FFALSE

    narrow = PL_get_nchars(ld, PL__t0 + 1, CVT_ATOM | CVT_STRING)
    ok = false
    if narrow !== nothing
        ok = ttl_write_uri_text(ld, out, view(narrow[2], 1:(narrow[1])))
    else
        w = PL_get_wchars(ld, PL__t0 + 1, CVT_ATOM | CVT_EXCEPTION)
        ok = w !== nothing && ttl_write_uri_text(ld, out, w)
    end
    if !ok                                                      # error:
        PL_release_stream(ld, out)
        return FFALSE
    end
    return PL_release_stream(ld, out) ? FTRUE : FFALSE
end

# PORT: turtle.c wr_is_local_escape as ttl_wr_is_local_escape
"A local escape that is written with a `\\` (turtle.c)."
function ttl_wr_is_local_escape(c::Int)::Bool
    return ttl_is_local_escape(c) && !(c == Int('_') || c == Int('-') || c == Int('%'))
end

# ORIGINAL: the two equal loops of turtle_write_pn_local; false is `goto error`.
# `strchr(":.%", w[1])` compares the low byte of the next character, and finds the zero that ends the set.
"Write the characters `text` as a `PN_LOCAL`."
function ttl_write_pn_local_text(
    out::IOSTREAM, text::AbstractVector{U}
)::Bool where {U <: Unsigned}
    e = length(text)
    e > 0 || return true
    c = Int(text[1])

    if !ttl_pn_local_start(c)
        Sputcode(Int('\\'), out) < 0 && return false
    end
    Sputcode(c, out) < 0 && return false

    for i in 2:e
        c = Int(text[i])
        if c == Int('.') && i + 1 <= e &&
            !((text[i + 1] % UInt8) in (UInt8(':'), UInt8('.'), UInt8('%'), 0x00))
            Sputcode(c, out) < 0 && return false
        else
            if ttl_wr_is_local_escape(c)
                Sputcode(Int('\\'), out) < 0 && return false
            end
            Sputcode(c, out) < 0 && return false
        end
    end
    return true
end

# PORT: turtle.c turtle_write_pn_local as pl_turtle_write_pn_local2_va
"`turtle_write_pn_local(+Stream, +LocalName)` (turtle.c)."
function pl_turtle_write_pn_local2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    out = PL_get_stream_handle(ld, PL__t0)
    out === nothing && return FFALSE

    narrow = PL_get_nchars(ld, PL__t0 + 1, CVT_ATOM | CVT_STRING)
    ok = false
    if narrow !== nothing
        ok = ttl_write_pn_local_text(out, view(narrow[2], 1:(narrow[1])))
    else
        w = PL_get_wchars(ld, PL__t0 + 1, CVT_ATOM | CVT_EXCEPTION)
        ok = w !== nothing && ttl_write_pn_local_text(out, w)
    end
    if !ok                                                      # error:
        PL_release_stream(ld, out)
        return FFALSE
    end
    return PL_release_stream(ld, out) ? FTRUE : FFALSE
end

# PORT: turtle.c install_turtle as turtle_extension
# (PL_register_foreign of the fourteen predicates, flags 0)
"turtle.c's registration table."
const turtle_extension = (
    PL_extension("create_turtle_parser", 3, pl_create_turtle_parser3_va, PL_FA_VARARGS),
    PL_extension("destroy_turtle_parser", 1, pl_destroy_turtle_parser1_va, PL_FA_VARARGS),
    PL_extension("turtle_parse", 3, pl_turtle_parse3_va, PL_FA_VARARGS),
    PL_extension("turtle_prefixes", 2, pl_turtle_prefixes2_va, PL_FA_VARARGS),
    PL_extension("turtle_base", 2, pl_turtle_base2_va, PL_FA_VARARGS),
    PL_extension("turtle_error_count", 2, pl_turtle_error_count2_va, PL_FA_VARARGS),
    PL_extension("turtle_set_graph", 2, pl_turtle_set_graph2_va, PL_FA_VARARGS),
    PL_extension("turtle_graph", 2, pl_turtle_graph2_va, PL_FA_VARARGS),
    PL_extension("turtle_format", 2, pl_turtle_format2_va, PL_FA_VARARGS),
    PL_extension("turtle_pn_local", 1, pl_turtle_pn_local1_va, PL_FA_VARARGS),
    PL_extension("iri_turtle_prefix", 2, pl_iri_turtle_prefix2_va, PL_FA_VARARGS),
    PL_extension("turtle_write_uri", 2, pl_turtle_write_uri2_va, PL_FA_VARARGS),
    PL_extension(
        "turtle_write_pn_local", 2, pl_turtle_write_pn_local2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "turtle_write_quoted_string", 3, pl_turtle_write_quoted_string3_va, PL_FA_VARARGS
    )
)

# PORT: turtle.c install_turtle
# DIVERGES: (4): the atoms and functors are not made here; binds each predicate into `m` at `_EXT_TURTLE_FIRST + k`
# (src/pl-ext.jl).
"Register the predicates of turtle.c in the module `m` (turtle.c `install_turtle`)."
function install_turtle(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    PL_register_blob_type(gd.atoms, turtle_blob)
    for (k, e) in enumerate(turtle_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_TURTLE_FIRST + k, e.flags
        )
    end
    return nothing
end
