# UPSTREAM: swipl-devel packages/table/order.c @ 377d072b7790
# UPSTREAM: swipl-devel packages/table/order.h @ 377d072b7790
# UPSTREAM: swipl-devel packages/table/table.h @ 377d072b7790
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2015, University of Amsterdam
#
# S13TAB: the record of an order table (order.h `ordtable`). It is here, before src/pl-global.jl, because the table
# registry of order.c (`static OrdTable tables[MAXTABLES]`) is a field of `PL_global_data`.

# PORT: order.c MAXTABLES
# DIVERGES: defined in order.c; here with the record, as the database state makes the registry.
"The number of order tables a database holds (order.c)."
const MAXTABLES = 100

# PORT: order.h ordtable
"An order table (order.h): the collation value of every byte, and the atom that names the table."
mutable struct ordtable{T}
    magic::Int                                      # ORD_MAGIC
    name::Union{Nothing, T}                         # Name of the table
    const ords::Vector{Int32}                       # int ords[256]
end

#                    ******************************
#                    *     RECORDS OF table.c     *
#                    ******************************

# PORT: table.h fieldtag
# DIVERGES: the atoms are interface terms; `ord` is the record or `nothing`.
"One field of a table (table.h `field`)."
mutable struct fieldtag{T}
    name::Union{Nothing, T}                         # name of the field
    index::Int                                      # ordinal number
    type::Int                                       # type of the field
    width::Int                                      # > 0: fixed-width field
    arg::Int                                        # argument in term
    ord::Union{Nothing, ordtable{T}}                # ordering table (if sorted oddly)
    flags::Int                                      # general flags
end

# PORT: table.h tabletag
# DIVERGES: `window` is an offset into `buffer`, not a pointer; the record functor is its name and arity; the Windows
# handles `hfile` and `hmap` are left out.
"A table (table.h `table`)."
mutable struct tabletag{T}
    magic::Int                                      # TABLE_MAGIC
    file::Union{Nothing, T}                         # name of the file
    nfields::Int                                    # fields in the table
    fields::Vector{fieldtag{T}}                     # field description terms
    keyfield::Int                                   # 0-based index of key (or -1)
    record_sep::Int                                 # record separator
    field_sep::Int                                  # field separator
    escape::Int                                     # escape character (-1: none)
    escape_table::Union{Nothing, Vector{UInt8}}     # escape mapping table
    encoding::UInt32                                # REP_*
    record_name::Union{Nothing, T}                  # record_functor: name
    record_arity::Int                               # record_functor: arity
    window::Int                                     # offset of the current window in the buffer
    window_size::Int                                # size of the current window
    opened::Bool
    buffer::Ptr{UInt8}                              # buffer for the file: its mapping
    size::Int                                       # size of the file (-1: not opened)
    fd::Int                                         # file descriptor
    hfile::Ptr{Cvoid}                               # Windows: the handle of the file
    hmap::Ptr{Cvoid}                                # Windows: the handle of its mapping
end

# PORT: table.h fieldquerytag
# DIVERGES: the C union `value` is four fields.
"The query of one field (table.h `queryfield`)."
mutable struct fieldquerytag{T}
    i::Int                                          # value.i
    s::Vector{UInt8}                                # value.s
    f::Float64                                      # value.f
    term::Int                                       # value.term (a term reference)
    length::Int                                     # length of string
    ord::Union{Nothing, ordtable{T}}                # ordering table
    flags::Int
end

# PORT: table.h querytag
"A query on a table (table.h `query`)."
mutable struct querytag{T}
    table::tabletag{T}                              # table to work on
    offset::Int                                     # current working offset
    nvars::Int                                      # number of variable (read) fields
    technique::Int                                  # TECH_*
    const field::Vector{fieldquerytag{T}}           # the fields
end

# ORIGINAL (S13TAB2): upstream hands Prolog the address of the record as an integer and the address of the query as
# the redo context; here each is an index into these two lists, so an integer that names no table is refused.
"The tables made and the queries in progress of one database (library(table))."
struct table_statics{T}
    lock::ReentrantLock
    tables::Vector{Union{Nothing, tabletag{T}}}
    queries::Vector{Union{Nothing, querytag{T}}}
end
table_statics{T}() where {T} = table_statics{T}(
    ReentrantLock(), Union{Nothing, tabletag{T}}[], Union{Nothing, querytag{T}}[]
)
