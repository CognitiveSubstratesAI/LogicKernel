# UPSTREAM: swipl-devel packages/semweb/turtle.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2009-2024, VU University Amsterdam
# COPYRIGHT: SWI-Prolog solutions b.v.
#
# S13TTL1: the types of the Turtle and TriG reader (turtle.c). The names that the flat module already uses elsewhere carry `ttl_`.
# DIVERGES, for all of turtle.jl and these types:
# (1) a `wchar_t *` is a `Vector{UInt32}` without its terminating zero; where upstream reads up to the zero, the text is
#     cut there (`ttl_wcsdup`). `malloc` cannot fail, so the `memory` resource errors of the C do not exist.
# (2) a `string_buffer` is a `Vector{UInt32}`: discardBuf and growBuffer are Julia's,
#     `wchar_t` is 32
#     bits (no utf16_encode), and `EOS` is a zero in the vector as in C.
# (3) a `resource` has no `fast` buffer (`FAST_URI`); its atom handle is registered and unregistered as in the C.
# (4) the C statics (atoms, functors) do not exist, so the engine is an argument. The `resource_constants` array, whose
#     entries cache an atom of one engine, belongs to the parser state, as do the two marks `LITERAL_TRUE` and `LITERAL_FALSE`
#     that upstream makes from the pointers 1 and 2.
# (5) the blob of a parser holds the number of its record (`ttl_parser_symbol`), where the C's blob is the record.

# PORT: turtle.c resource_type as ttl_resource_type
"A blank node or an IRI (turtle.c)."
@enum ttl_resource_type::UInt8 R_BNODE R_RESOURCE

# PORT: turtle.c object_type as ttl_object_type
"An object is a resource or a literal (turtle.c)."
@enum ttl_object_type::UInt8 O_RESOURCE O_LITERAL

# PORT: turtle.c error_mode as ttl_error_mode
"What a syntax error does (turtle.c)."
@enum ttl_error_mode::UInt8 E_WARNING E_ERROR

# PORT: turtle.c format as ttl_format
"The language being read (turtle.c)."
@enum ttl_format::UInt8 D_AUTO D_TURTLE D_TRIG D_TRIG_NO_GRAPH

# PORT: turtle.c recover_mode as ttl_recover_mode
"Where to re-synchronise after an error (turtle.c)."
@enum ttl_recover_mode::UInt8 R_STATEMENT R_PREDOBJLIST R_OBJLIST

# PORT: turtle.c number_type as ttl_number_type
# DIVERGES: the constants carry `TTL_` (`NUM_INTEGER` is a `NumKind` of the term interface).
"The kind of a number (turtle.c)."
@enum ttl_number_type::UInt8 TTL_NUM_INTEGER TTL_NUM_DECIMAL TTL_NUM_DOUBLE

# PORT: turtle.c resource as ttl_resource
# DIVERGES: (1), (3); the union is three fields.
"A resource: an IRI with its atom once made, or a blank node (turtle.c)."
mutable struct ttl_resource{T}
    type::ttl_resource_type
    constant::Bool                                  # read-only constant
    name::Union{Nothing, Vector{UInt32}}            # Name of the IRI
    handle::Union{Nothing, T}                       # Handle to Prolog atom
    bnode_id::Int
    next::Union{Nothing, ttl_resource{T}}           # Next in free list
end

# PORT: turtle.c object as ttl_object
# DIVERGES: (1); the union is its fields, `len == -1` is `(size_t)-1`.
"The object of a triple (turtle.c)."
mutable struct ttl_object{T}
    type::ttl_object_type
    r::Union{Nothing, ttl_resource{T}}
    len::Int
    string::Union{Nothing, Vector{UInt32}}
    lang::Union{Nothing, Vector{UInt32}}
    datatype::Union{Nothing, ttl_resource{T}}       # C's `type`
end

# PORT: turtle.c hash_cell as ttl_hash_cell
# DIVERGES: (1); the two values are two fields.
"An entry of a `ttl_hash_map` (turtle.c)."
mutable struct ttl_hash_cell
    name::Vector{UInt32}                            # Name of the entry
    next::Union{Nothing, ttl_hash_cell}             # Hash link
    s::Union{Nothing, Vector{UInt32}}               # Value as a string
    bnode_id::Int                                   # Blank node id
end

# PORT: turtle.c hash_map as ttl_hash_map
"A chained hash table keyed by text; `size == 0` is the map that is not yet made (turtle.c)."
mutable struct ttl_hash_map
    count::Int                                      # number of entries in map
    size::Int                                       # Size of entries array
    entries::Vector{Union{Nothing, ttl_hash_cell}}
end

# PORT: turtle.c turtle_state
# DIVERGES: (1), (4); the members of the struct `bnode` are `bnode_*`, and `prefix_end` is the number of characters of the prefix.
"The state of one parser (turtle.c)."
mutable struct turtle_state{T}
    base_uri::Union{Nothing, Vector{UInt32}}        # Base URI for <>
    base_uri_len::Int                               # Length of base uri
    base_uri_base_len::Int                          # Length upto last /
    base_uri_host_len::Int                          # Length upto start of path
    empty_prefix::Union{Nothing, Vector{UInt32}}    # Empty :local
    prefix_map::ttl_hash_map                        # Prefix --> IRI
    blank_node_map::ttl_hash_map                    # Name --> resource
    bnode_id::Int                                   # Blank node identifiers
    bnode_prefix::Union{Nothing, Vector{UInt32}}
    bnode_buffer::Union{Nothing, Vector{UInt32}}
    bnode_prefix_end::Int
    current_subject::Union{Nothing, ttl_resource{T}}
    current_predicate::Union{Nothing, ttl_resource{T}}
    current_graph::Union{Nothing, ttl_resource{T}}
    default_graph::Union{Nothing, ttl_resource{T}}
    free_resources::Union{Nothing, ttl_resource{T}} # Recycle resources
    input::Union{Nothing, IOSTREAM}                 # Our input
    current_char::Int                               # Current character
    recover::ttl_recover_mode                       # R_*: how to recover
    recovered::ttl_recover_mode                     # R_*: how we recovered
    on_error::ttl_error_mode                        # E_*
    format::ttl_format                              # D_*
    error_count::Int                                # Number of syntax errors
    count::Int                                      # Counted triples
    head::term_t                                    # Head of triple list
    tail::term_t                                    # Tail of triple list
    resource_constants::Vector{ttl_resource{T}}
    literal_true::ttl_resource{T}
    literal_false::ttl_resource{T}
end

# PORT: turtle.c PARSER_MAGIC as TTL_PARSER_MAGIC
const TTL_PARSER_MAGIC = 0x536ab5ef

# PORT: turtle.c parser_symbol as ttl_parser_symbol
# DIVERGES: (5) the record is kept in `PL_global_data.turtle_parsers` and the blob holds its number, where the C's blob
# is the `malloc`ed record itself.
"What a `<turtle_parser>` blob names (turtle.c)."
mutable struct ttl_parser_symbol{T} <: AbstractSfilter
    state::Union{Nothing, turtle_state{T}}
    magic::UInt32
end
