# UPSTREAM: swipl-devel packages/sgml/dtd.h @ 53077a4ec574
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2017, University of Amsterdam
# COPYRIGHT: Vu University Amsterdam
#
# S13SG1 (packages/sgml/dtd.h): the constants and records of a DTD. The library is plain C and knows no Prolog:
# the records are mutable structs and no function takes an engine.
#
# Text: the C's `ichar *` (NUL-terminated wide characters) is `Vector{ichar}` = `Vector{UInt32}`, one code point
# per element, WITHOUT the terminating NUL (the length is the vector's); `NULL` is `nothing`.
#
# DIVERGES (named once here):
#   (1) Julia cannot declare mutually recursive struct types: a record that points back to the element or the
#       symbol is `<name>_of{E}` or `<name>_of{S}`, and `<name>` is the concrete alias after `dtd_element`;
#   (2) a C `enum` is a set of `Int` constants under the C names, a C `int` used as a truth value is `Bool`;
#   (3) a C union is one field per member, named `<union>_<member>`;
#   (4) `CH_*` carry the prefix `sgml_` (packages/clib/uri.jl holds `CH_DIGIT`);
#   (5) a constructor without arguments is the `sgml_calloc` of the C: every field zero, pointers `nothing`.

# PORT: dtd.h CH_WHITE as sgml_CH_WHITE
const sgml_CH_WHITE = 0x01
# PORT: dtd.h CH_LCLETTER as sgml_CH_LCLETTER
const sgml_CH_LCLETTER = 0x02
# PORT: dtd.h CH_UCLETTER as sgml_CH_UCLETTER
const sgml_CH_UCLETTER = 0x04
# PORT: dtd.h CH_CNMSTRT as sgml_CH_CNMSTRT
const sgml_CH_CNMSTRT = 0x08            # may start a name
# PORT: dtd.h CH_CNM as sgml_CH_CNM
const sgml_CH_CNM = 0x10                # may be in a name
# PORT: dtd.h CH_DIGIT as sgml_CH_DIGIT
const sgml_CH_DIGIT = 0x20
# PORT: dtd.h CH_RE as sgml_CH_RE
const sgml_CH_RE = 0x40
# PORT: dtd.h CH_RS as sgml_CH_RS
const sgml_CH_RS = 0x80

# PORT: dtd.h CH_LETTER as sgml_CH_LETTER
const sgml_CH_LETTER = sgml_CH_LCLETTER | sgml_CH_UCLETTER
# PORT: dtd.h CH_NMSTART as sgml_CH_NMSTART
const sgml_CH_NMSTART = sgml_CH_LCLETTER | sgml_CH_UCLETTER | sgml_CH_CNMSTRT
# PORT: dtd.h CH_NAME as sgml_CH_NAME
const sgml_CH_NAME = sgml_CH_NMSTART | sgml_CH_DIGIT | sgml_CH_CNM
# PORT: dtd.h CH_BLANK as sgml_CH_BLANK
const sgml_CH_BLANK = sgml_CH_WHITE | sgml_CH_RE | sgml_CH_RS

# PORT: dtd.h CHR_BLANK
const CHR_BLANK = 0x1                   # SHORTREF 'B'
# PORT: dtd.h CHR_DBLANK
const CHR_DBLANK = 0x2                  # SHORTREF 'BB'

# PORT: dtd.h SGML_DTD_MAGIC
const SGML_DTD_MAGIC = 0x7364573

# PORT: dtd.h charfunc as CF_STAGO
const CF_STAGO = 0
const CF_STAGC = 1
const CF_ETAGO1 = 2
const CF_ETAGO2 = 3
const CF_VI = 4
const CF_NS = 5
const CF_LIT = 6
const CF_LITA = 7
const CF_PERO = 8
const CF_ERO = 9
const CF_ERC = 10
const CF_MDO1 = 11
const CF_MDO2 = 12
const CF_MDC = 13
const CF_PRO1 = 14
const CF_PRO2 = 15
const CF_PRC = 16
const CF_GRPO = 17
const CF_GRPC = 18
const CF_SEQ = 19
const CF_AND = 20
const CF_OR = 21
const CF_OPT = 22
const CF_PLUS = 23
const CF_DSO = 24
const CF_DSC = 25
const CF_REP = 26
const CF_RS = 27
const CF_RE = 28
const CF_CMT = 29
const CF_NG = 30
const CF_ENDTABLE = 31

# PORT: dtd.h dtd_char_encoding as SGML_ENC_ISO_LATIN1
const SGML_ENC_ISO_LATIN1 = 0
const SGML_ENC_UTF8 = 1

# PORT: dtd.h contenttype as C_CDATA
const C_CDATA = 0
const C_PCDATA = 1
const C_RCDATA = 2
const C_EMPTY = 3
const C_ANY = 4

# PORT: dtd.h modelcard as MC_ONE
const MC_ONE = 0
const MC_OPT = 1
const MC_REP = 2
const MC_PLUS = 3

# PORT: dtd.h modeltype as MT_UNDEF
const MT_UNDEF = 0
const MT_PCDATA = 1
const MT_ELEMENT = 2
const MT_SEQ = 3
const MT_AND = 4
const MT_OR = 5

# PORT: dtd.h attrtype as AT_CDATA
const AT_CDATA = 0
const AT_ENTITY = 1
const AT_ENTITIES = 2
const AT_ID = 3
const AT_IDREF = 4
const AT_IDREFS = 5
const AT_NAME = 6
const AT_NAMES = 7
const AT_NAMEOF = 8
const AT_NMTOKEN = 9
const AT_NMTOKENS = 10
const AT_NOTATION = 11
const AT_NUMBER = 12
const AT_NUMBERS = 13
const AT_NUTOKEN = 14
const AT_NUTOKENS = 15

# PORT: dtd.h attrdef as AT_FIXED
const AT_FIXED = 0
const AT_REQUIRED = 1
const AT_CURRENT = 2
const AT_CONREF = 3
const AT_IMPLIED = 4
const AT_DEFAULT = 5

# PORT: dtd.h entity_type as ET_SYSTEM
const ET_SYSTEM = 0
const ET_PUBLIC = 1
const ET_LITERAL = 2

# PORT: dtd.h data_type as EC_SGML
const EC_SGML = 0
const EC_STARTTAG = 1
const EC_ENDTAG = 2
const EC_CDATA = 3
const EC_SDATA = 4
const EC_NDATA = 5
const EC_PI = 6

# PORT: dtd.h dtd_dialect as DL_SGML
const DL_SGML = 0
const DL_HTML = 1
const DL_HTML5 = 2
const DL_XHTML = 3
const DL_XHTML5 = 4
const DL_XML = 5
const DL_XMLNS = 6

# PORT: dtd.h IS_SGML_DIALECT
IS_SGML_DIALECT(d::Int)::Bool = d <= DL_HTML5
# PORT: dtd.h IS_HTML_DIALECT
IS_HTML_DIALECT(d::Int)::Bool = d >= DL_HTML && d <= DL_XHTML5
# PORT: dtd.h IS_HTML5_DIALECT
IS_HTML5_DIALECT(d::Int)::Bool = d == DL_HTML5 || d == DL_XHTML5
# PORT: dtd.h IS_XML_DIALECT
IS_XML_DIALECT(d::Int)::Bool = d >= DL_XHTML

# PORT: dtd.h dtd_option as OPT_SHORTTAG
const OPT_SHORTTAG = 0
const OPT_CASE_SENSITIVE_ATTRIBUTES = 1
const OPT_CASE_PRESERVING_ATTRIBUTES = 2
const OPT_SYSTEM_ENTITIES = 3
const OPT_KEEP_PREFIX = 4

# PORT: dtd.h dtd_space_mode as SP_PRESERVE
const SP_PRESERVE = 0
const SP_DEFAULT = 1
const SP_REMOVE = 2
const SP_SGML = 3
const SP_INHERIT = 4
const SP_STRICT = 5

# PORT: dtd.h dtd_number_mode as NU_TOKEN
const NU_TOKEN = 0
const NU_INTEGER = 1

# PORT: dtd.h dtd_error_severity as ERS_WARNING
const ERS_WARNING = 0
const ERS_ERROR = 1
const ERS_STYLE = 2

# PORT: dtd.h dtd_error_id as ERC_REPRESENTATION
const ERC_REPRESENTATION = 0
const ERC_RESOURCE = 1
const ERC_LIMIT = 2
const ERC_VALIDATE = 3
const ERC_SYNTAX_ERROR = 4
const ERC_EXISTENCE = 5
const ERC_REDEFINED = 6
const ERC_ET_SYSTEM = 7
const ERC_SYNTAX_WARNING = 8
const ERC_DOMAIN = 9
const ERC_OMITTED_CLOSE = 10
const ERC_OMITTED_OPEN = 11
const ERC_NOT_OPEN = 12
const ERC_NOT_ALLOWED = 13
const ERC_NOT_ALLOWED_PCDATA = 14
const ERC_NO_ATTRIBUTE = 15
const ERC_NO_ATTRIBUTE_VALUE = 16
const ERC_NO_VALUE = 17
const ERC_NO_DOCTYPE = 18
const ERC_NO_CATALOGUE = 19

# PORT: dtd.h input_type as IN_NONE
const IN_NONE = 0
const IN_FILE = 1
const IN_ENTITY = 2

# PORT: dtd.h _dtd_srcloc as dtd_srcloc
"A source location (dtd.h `dtd_srcloc`)."
mutable struct dtd_srcloc
    type::Int                                   # type of input (IN_*)
    name_file::Union{Nothing, Vector{ichar}}    # name of the file
    name_entity::Union{Nothing, Vector{ichar}}  # name of entity
    line::Int                                   # 1-based Line no
    linepos::Int                                # 1-based char
    charpos::Int                                # 0-based file char
    parent::Union{Nothing, dtd_srcloc}          # parent location
    dtd_srcloc() = new(IN_NONE, nothing, nothing, 0, 0, 0, nothing)
end

# PORT: dtd.h _dtd_error as dtd_error
"An error record (dtd.h `dtd_error`)."
mutable struct dtd_error
    id::Int                                     # ERC_* identifier
    minor::Int                                  # Minor code
    severity::Int                               # ERS_* severity
    location::Union{Nothing, dtd_srcloc}        # location of the error
    plain_message::Union{Nothing, Vector{ichar}}  # Clean message
    message::Union{Nothing, Vector{ichar}}      # complete message (Warning: file:line: <plain>)
    argv::Vector{Union{Nothing, Vector{ichar}}}  # context arguments, two
    dtd_error() =
        new(ERC_REPRESENTATION, ERC_REPRESENTATION, ERS_WARNING, nothing, nothing, nothing,
            Union{Nothing, Vector{ichar}}[nothing, nothing])
end

# PORT: dtd.h _dtd_entity as dtd_entity_of
mutable struct dtd_entity_of{S}
    name::Union{Nothing, S}                     # its name (a symbol)
    type::Int                                   # ET_*
    content::Int                                # EC_*
    catalog_location::Int                       # what catalog to use for lookup
    length::Int                                 # size of literal value
    value::Union{Nothing, Vector{ichar}}        # literal value
    extid::Union{Nothing, Vector{ichar}}        # external identifier
    exturl::Union{Nothing, Vector{ichar}}       # url to fetch from
    baseurl::Union{Nothing, Vector{ichar}}      # base url for exturl
    in_use::Bool                                # being expanded
    trusted::Bool                               # not from an internal subset
    next::Union{Nothing, dtd_entity_of{S}}      # list-link
    dtd_entity_of{S}() where {S} =
        new{S}(
            nothing, ET_SYSTEM, EC_SGML, 0, 0, nothing, nothing, nothing, nothing, false,
            false, nothing
        )
end

# PORT: dtd.h _dtd_symbol as dtd_symbol_of
mutable struct dtd_symbol_of{E}
    name::Vector{ichar}                         # name of the atom
    next::Union{Nothing, dtd_symbol_of{E}}      # next in atom list
    element::Union{Nothing, E}                  # connected element (if any)
    entity::Union{Nothing, dtd_entity_of{dtd_symbol_of{E}}}  # connected entity (if any)
    dtd_symbol_of{E}() where {E} = new{E}(ichar[], nothing, nothing, nothing)
end

# PORT: dtd.h _dtd_notation as dtd_notation_of
mutable struct dtd_notation_of{S}
    name::Union{Nothing, S}                     # name of the notation
    type::Int                                   # ET_{PUBLIC|SYSTEM}
    public::Union{Nothing, Vector{ichar}}       # public id
    system::Union{Nothing, Vector{ichar}}       # file with info
    next::Union{Nothing, dtd_notation_of{S}}    # list-link
    dtd_notation_of{S}() where {S} = new{S}(nothing, ET_SYSTEM, nothing, nothing, nothing)
end

# PORT: dtd.h _dtd_element_list as dtd_element_list_of
mutable struct dtd_element_list_of{E}
    value::Union{Nothing, E}                        # element
    next::Union{Nothing, dtd_element_list_of{E}}    # next in list
    dtd_element_list_of{E}() where {E} = new{E}(nothing, nothing)
end

# PORT: dtd.h _dtd_name_list as dtd_name_list_of
mutable struct dtd_name_list_of{S}
    value::Union{Nothing, S}
    next::Union{Nothing, dtd_name_list_of{S}}
    dtd_name_list_of{S}() where {S} = new{S}(nothing, nothing)
end

# PORT: dtd.h _dtd_attr as dtd_attr_of
mutable struct dtd_attr_of{S}
    name::Union{Nothing, S}                     # name of attribute
    type::Int                                   # type (AT_*)
    def::Int                                    # AT_REQUIRED/AT_IMPLIED
    islist::Bool                                # attribute is a list
    typeex_nameof::Union{Nothing, dtd_name_list_of{S}}  # (name1|name2|...)
    att_def_cdata::Union{Nothing, Vector{ichar}}        # default for CDATA
    att_def_list::Union{Nothing, Vector{ichar}}         # text for list-data
    att_def_name::Union{Nothing, S}             # AT_NAME or AT_NAMEOF
    att_def_number::Int                         # AT_NUMBER
    references::Int                             # reference count
    dtd_attr_of{S}() where {S} =
        new{S}(nothing, AT_CDATA, AT_FIXED, false, nothing, nothing, nothing, nothing, 0, 0)
end

# PORT: dtd.h _dtd_attr_list as dtd_attr_list_of
mutable struct dtd_attr_list_of{S}
    attribute::Union{Nothing, dtd_attr_of{S}}
    next::Union{Nothing, dtd_attr_list_of{S}}
    dtd_attr_list_of{S}() where {S} = new{S}(nothing, nothing)
end

# PORT: dtd.h _dtd_model as dtd_model_of
mutable struct dtd_model_of{E}
    type::Int                                       # MT_*
    cardinality::Int                                # MC_*
    content_group::Union{Nothing, dtd_model_of{E}}  # ,/|/& group
    content_element::Union{Nothing, E}              # element
    next::Union{Nothing, dtd_model_of{E}}           # next in list (for groups)
    dtd_model_of{E}() where {E} = new{E}(MT_UNDEF, MC_ONE, nothing, nothing, nothing)
end

# PORT: dtd.h _dtd_edef as dtd_edef_of
mutable struct dtd_edef_of{E}
    type::Int                                       # EMPTY, MIXED, ... (C_*)
    omit_open::Bool                                 # allow omitted open tag?
    omit_close::Bool                                # allow omitted close tag?
    content::Union{Nothing, dtd_model_of{E}}        # the content model
    included::Union{Nothing, dtd_element_list_of{E}}    # +(namegroup)
    excluded::Union{Nothing, dtd_element_list_of{E}}    # -(namegroup)
    initial_state::Union{Nothing, dtd_state_of{E, dtd_model_of{E}}}  # Initial state in state engine
    final_state::Union{Nothing, dtd_state_of{E, dtd_model_of{E}}}    # Final state in state engine
    references::Int                                 # elements using this def
    dtd_edef_of{E}() where {E} =
        new{E}(C_CDATA, false, false, nothing, nothing, nothing, nothing, nothing, 0)
end

# PORT: dtd.h _dtd_map as dtd_map_of
mutable struct dtd_map_of{S}
    from::Union{Nothing, Vector{ichar}}             # mapped text
    len::Int                                        # length of mapped text
    to::Union{Nothing, S}                           # name of symbol mapped onto
    next::Union{Nothing, dtd_map_of{S}}             # next in shortref map
    dtd_map_of{S}() where {S} = new{S}(nothing, 0, nothing, nothing)
end

# PORT: dtd.h _dtd_shortref as dtd_shortref_of
mutable struct dtd_shortref_of{S}
    name::Union{Nothing, S}                         # name of SHORTREF map
    map::Union{Nothing, dtd_map_of{S}}              # implemented map
    ends::Vector{UInt8}                             # ending-characters in map, SHORTMAP_SIZE
    defined::Bool                                   # has been defined
    next::Union{Nothing, dtd_shortref_of{S}}        # next declared shortref
    dtd_shortref_of{S}() where {S} =
        new{S}(nothing, nothing, zeros(UInt8, SHORTMAP_SIZE), false, nothing)
end

# PORT: dtd.h _dtd_element as dtd_element
"An element of a DTD (dtd.h `dtd_element`)."
mutable struct dtd_element
    name::Union{Nothing, dtd_symbol_of{dtd_element}}                # its name
    structure::Union{Nothing, dtd_edef_of{dtd_element}}             # content structure of the element
    attributes::Union{Nothing, dtd_attr_list_of{dtd_symbol_of{dtd_element}}}  # defined attributes
    space_mode::Int                                                 # How to handle white-space (SP_*)
    map::Union{Nothing, dtd_shortref_of{dtd_symbol_of{dtd_element}}}    # SHORTREF map
    undefined::Bool                                                 # Only implicitely defined
    next::Union{Nothing, dtd_element}                               # in DTD'e element list
    dtd_element() = new(nothing, nothing, nothing, SP_PRESERVE, nothing, false, nothing)
end

# The concrete records under their C names (DIVERGES (1)).
const dtd_symbol = dtd_symbol_of{dtd_element}
const dtd_entity = dtd_entity_of{dtd_symbol}
const dtd_notation = dtd_notation_of{dtd_symbol}
const dtd_element_list = dtd_element_list_of{dtd_element}
const dtd_name_list = dtd_name_list_of{dtd_symbol}
const dtd_attr = dtd_attr_of{dtd_symbol}
const dtd_attr_list = dtd_attr_list_of{dtd_symbol}
const dtd_model = dtd_model_of{dtd_element}
const dtd_edef = dtd_edef_of{dtd_element}
const dtd_map = dtd_map_of{dtd_symbol}
const dtd_shortref = dtd_shortref_of{dtd_symbol}
const dtd_state = dtd_state_of{dtd_element, dtd_model}
const transition = state_transition_of{dtd_element, dtd_state}
const dtd_model_list = dtd_model_list_of{dtd_model}
const expander = expander_of{dtd_state, dtd_model}

# PORT: dtd.h _dtd_symbol_table as dtd_symbol_table
mutable struct dtd_symbol_table
    size::Int                                       # Allocated size
    entries::Vector{Union{Nothing, dtd_symbol}}     # Entries
    dtd_symbol_table() = new(0, Union{Nothing, dtd_symbol}[])
end

# PORT: dtd.h _dtd_charclass as dtd_charclass
mutable struct dtd_charclass
    class::Vector{UInt8}                            # ichar --> class-mask, INPUT_CHARSET_SIZE
    dtd_charclass() = new(zeros(UInt8, INPUT_CHARSET_SIZE))
end

# PORT: dtd.h _dtd_charfunc as dtd_charfunc
# DIVERGES: the array is 1-based: the character of `CF_x` is `func[CF_x + 1]`.
mutable struct dtd_charfunc
    func::Vector{ichar}                             # CF_ --> ichar, CF_ENDTABLE
    dtd_charfunc() = new(zeros(ichar, CF_ENDTABLE))
end

# PORT: dtd.h _dtd as dtd
"A document type definition (dtd.h `dtd`)."
mutable struct dtd
    magic::Int                                      # SGML_DTD_MAGIC
    implicit::Bool                                  # There is no DTD
    internal_subset::Bool                           # Modified by a document
    dialect::Int                                    # DL_*
    case_sensitive::Bool                            # Tags are case-sensitive
    ent_case_sensitive::Bool                        # Entities are case-sensitive
    att_case_sensitive::Bool                        # Att values are case-sensitive
    att_case_preserving::Bool                       # Preserve attribute value case
    doctype::Union{Nothing, Vector{ichar}}          # defined document type
    symbols::Union{Nothing, dtd_symbol_table}       # symbol-table
    pentities::Union{Nothing, dtd_entity}           # defined parameter entities
    entities::Union{Nothing, dtd_entity}            # defined entities
    default_entity::Union{Nothing, dtd_entity}      # default-entity (if any)
    notations::Union{Nothing, dtd_notation}         # Declared notations
    shortrefs::Union{Nothing, dtd_shortref}         # SHORTREF declarations
    elements::Union{Nothing, dtd_element}           # defined elements
    charfunc::Union{Nothing, dtd_charfunc}          # CF_ --> ichar
    charclass::Union{Nothing, dtd_charclass}        # ichar -> CH_-mask
    encoding::Int                                   # document encoding (SGML_ENC_*)
    space_mode::Int                                 # Default for handling white-space
    number_mode::Int                                # How to treat number attributes
    shorttag::Bool                                  # support SHORTTAG
    system_entities::Bool                           # expand SYSTEM entities
    keep_prefix::Bool                               # keep namespace prefixes
    references::Int                                 # destruction reference count
    dtd() =
        new(0, false, false, DL_SGML, false, false, false, false, nothing, nothing, nothing,
            nothing, nothing,
            nothing, nothing, nothing, nothing, nothing, SGML_ENC_ISO_LATIN1, SP_PRESERVE,
            NU_TOKEN, false,
            false, false, 0)
end
