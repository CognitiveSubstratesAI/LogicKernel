# UPSTREAM: swipl-devel packages/sgml/parser.h @ 13697a6fbd5b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2014, University of Amsterdam
#
# S13SG1 (packages/sgml/parser.h): the constants and records of the parser. The records
# are in their own file because parser.jl mirrors parser.c. UTF8 and XMLNS are defined (sgmldefs.h), XMLBASE is
# not, so `uri_base` is not a field.
#
# DIVERGES (the file): `dtd_parser` holds no function pointers (a Julia function would be an abstractly typed field). It is
# `dtd_parser{C}` over the type of the client handle `closure`; `on_x` is `true` where the C pointer is not
# `NULL`, and the call `(*p->on_x)(p, ...)` is `sgml_on_x(p.closure, p, ...)`, a method the client defines
# for its `C`. The place that tests `on_x` tests the closure too: a parser without a client has `C` = `Nothing` and no methods.

# PORT: parser.h SGML_AT_DEFAULT
const SGML_AT_DEFAULT = 0x1

# PORT: parser.h _sgml_attribute as sgml_attribute
mutable struct sgml_attribute
    value_textW::Union{Nothing, Vector{ichar}}  # UCS textual value
    value_number::Int                           # numeric value/length
    definition::Union{Nothing, dtd_attr}        # DTD definition
    flags::UInt32                               # additional flags
    sgml_attribute() = new(nothing, 0, nothing, 0x00000000)
end

# PORT: parser.h SGML_PARSER_MAGIC
const SGML_PARSER_MAGIC = 0x834ab663

# PORT: parser.h dtdstate as S_PCDATA
const S_PCDATA = 0
const S_UTF8 = 1
const S_CDATA = 2
const S_RCDATA = 3
const S_MSCDATA = 4
const S_EMSCDATA1 = 5
const S_EMSCDATA2 = 6
const S_ECDATA1 = 7
const S_ECDATA2 = 8
const S_EMSC1 = 9
const S_EMSC2 = 10
const S_PI = 11
const S_PI2 = 12
const S_DECL0 = 13
const S_DECL = 14
const S_MDECL0 = 15
const S_STRING = 16
const S_VAL0 = 17
const S_DECLCMT0 = 18
const S_DECLCMT = 19
const S_DECLCMTE0 = 20
const S_CMTO = 21
const S_CMT = 22
const S_CMTE0 = 23
const S_CMTE1 = 24
const S_GROUP = 25
const S_PENT = 26
const S_ENT0 = 27
const S_ENT = 28
const S_ENTCR = 29

# PORT: parser.h dcl_type as DCL_DTD
const DCL_DTD = 0
const DCL_BEGIN = 1
const DCL_END = 2

# PORT: parser.h marktype as MS_IGNORE
const MS_IGNORE = 0
const MS_INCLUDE = 1
const MS_CDATA = 2
const MS_RCDATA = 3

# PORT: parser.h sgml_event_class as EV_EXPLICIT
const EV_EXPLICIT = 0
const EV_OMITTED = 1
const EV_SHORTTAG = 2
const EV_SHORTREF = 3

# PORT: parser.h data_mode as DM_DTD
const DM_DTD = 0
const DM_DATA = 1

# PORT: parser.h xmlnons as NONS_ERROR
const NONS_ERROR = 0
const NONS_QUIET = 1

# PORT: parser.h SGML_PARSER_NODEFS
const SGML_PARSER_NODEFS = 0x01             # don't handle default atts
# PORT: parser.h SGML_PARSER_QUALIFY_ATTS
const SGML_PARSER_QUALIFY_ATTS = 0x02       # qualify attributes in XML mode
# PORT: parser.h SGML_SUB_DOCUMENT
const SGML_SUB_DOCUMENT = 0x1

# PORT: parser.h _dtd_marked as dtd_marked
mutable struct dtd_marked
    keyword::Union{Nothing, dtd_symbol}     # keyword of the marked section
    type::Int                               # processing type (MS_*)
    parent::Union{Nothing, dtd_marked}      # parent marked section
    dtd_marked() = new(nothing, MS_IGNORE, nothing)
end

# PORT: parser.h _sgml_environment as sgml_environment
mutable struct sgml_environment
    element::Union{Nothing, dtd_element}        # element that opened the env
    state::Union{Nothing, dtd_state}            # State we are in
    xmlns::Union{Nothing, xmlns}                # XML namespace
    thisns::Union{Nothing, xmlns}               # Name space of element
    ns_parent::Union{Nothing, sgml_environment} # Nearest ancestor with xmlns
    space_mode::Int                             # How to handle blanks (SP_*)
    map::Union{Nothing, dtd_shortref}           # SHORTREF map
    parent::Union{Nothing, sgml_environment}    # Parent environment
    wants_net::Bool                             # I want a net
    saved_waiting_for_net::Bool                 # saved value of waiting for net
    sgml_environment() =
        new(
            nothing,
            nothing,
            nothing,
            nothing,
            nothing,
            SP_PRESERVE,
            nothing,
            nothing,
            false,
            false
        )
end

# PORT: parser.h _dtd_parser as dtd_parser
"The state of one parser (parser.h `dtd_parser`); `C` is the type of the client handle."
mutable struct dtd_parser{C}
    magic::Int                                  # SGML_PARSER_MAGIC
    dtd::Union{Nothing, dtd}                    # DTD we are building
    state::Int                                  # current state (S_*)
    cdata_state::Int                            # S_CDATA/S_RCDATA
    marked::Union{Nothing, dtd_marked}          # marked section stack
    mark_state::Int                             # processing mode (MS_*)
    empty_element::Union{Nothing, dtd_element}  # empty of <tag/> seen
    environments::Union{Nothing, sgml_environment}  # Open environments
    dmode::Int                                  # How to handle characters (DM_*)
    first::Bool                                 # Just seen <tag>
    waiting_for_net::Bool                       # waiting for / in <shorttag/mode/
    max_memory::Int                             # maximum buffer size
    entity_chars::Int                           # chars from nested entity expansion
    max_entity_expansion::Int                   # limit for entity_chars
    entity_depth::Int                           # nesting of entity expansion
    internal_subset::Int                        # processing <!DOCTYPE x [...]>
    ignore_doctype::Bool                        # ignore doctype declarations
    buffer::Union{Nothing, icharbuf}            # buffer for temp data
    cdata::Union{Nothing, ocharbuf}             # collected character data
    blank_cdata::Bool                           # CDATA is all blank
    cdata_must_be_empty::Bool                   # Only shortrefs allowed here
    etag::Union{Nothing, Vector{ichar}}         # name of end-tag in CDATA
    etaglen::Int                                # length of end-tag
    grouplevel::Int                             # [..] level in declaration
    saved::Int                                  # saved character
    lit_saved_state::Int                        # literal saved-state
    encoded::Bool                               # TRUE for binary input
    map::Union{Nothing, dtd_shortref}           # SHORTREF map
    utf8_decode::Bool                           # decode UTF-8 sequences?
    utf8_char::Int                              # building character
    utf8_left::Int                              # bytes left
    utf8_min::Int                               # least code that needs them
    utf8_saved_state::Int                       # state from which we come
    location::dtd_srcloc                        # Current location
    startloc::dtd_srcloc                        # Start of last markup
    startcdata::dtd_srcloc                      # Start of last cdata
    enforce_outer_element::Union{Nothing, dtd_symbol}   # Outer element to look for
    event_class::Int                            # EV_*
    xml_no_ns::Int                              # What if namespace does not exist? (NONS_*)
    xmlns::Union{Nothing, xmlns}                # Outer xmlns declaration

    closure::Union{Nothing, C}                  # client handle
    on_begin_element::Bool                      # start an element
    on_end_element::Bool                        # end an element
    on_data::Bool                               # process cdata
    on_entity::Bool                             # unprocessed entity
    on_pi::Bool                                 # processing instruction
    on_error::Bool                              # handle error
    on_decl::Bool                               # handle declarations
    on_xmlns::Bool                              # handle new namespace
    flags::UInt32                               # misc flags
    cdata_rep::Int                              # representation for cdata
    att_rep::Int                                # representation for attribute values
    dtd_parser{C}() where {C} =
        new{C}(0, nothing, S_PCDATA, S_PCDATA, nothing, MS_IGNORE, nothing, nothing,
            DM_DTD, false, false, 0, 0, 0, 0, 0, false, nothing, nothing, false, false,
            nothing, 0, 0,
            0, S_PCDATA, false,
            nothing, false, 0, 0, 0, S_PCDATA, dtd_srcloc(), dtd_srcloc(), dtd_srcloc(),
            nothing, EV_EXPLICIT,
            NONS_ERROR, nothing, nothing, false, false, false, false, false, false, false,
            false, 0x00000000, 0, 0)
end
