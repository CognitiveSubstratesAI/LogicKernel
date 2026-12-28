# UPSTREAM: swipl-devel packages/sgml/parser.c @ 13697a6fbd5b
# UPSTREAM: swipl-devel packages/sgml/parser.h @ 13697a6fbd5b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2020, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
#
# S13SPJ (packages/sgml/parser.c): the SGML/XML parser. The records are in dtd.jl and parser_h.jl. Constants and
# macros come first, then the functions in the C's order.

# ── constants and macros ────────────────────────────────

# PORT: parser.c ZERO_TERM_LEN
const ZERO_TERM_LEN = -1                    # terminated by nul

# (`sgml_attribute_list` is a `Vector{sgml_attribute}` here: `count` is its length, `local` the first capacity.)
# PORT: parser.c FASTATTRIBUTES
const FASTATTRIBUTES = 64

# PORT: parser.c REFS_VIRGIN
const REFS_VIRGIN = -42

# PORT: parser.c includetype as IE_NORMAL
const IE_NORMAL = 0

# PORT: parser.c IE_INCLUDED
const IE_INCLUDED = 1                   # is included

# PORT: parser.c IE_EXCLUDED
const IE_EXCLUDED = 2                   # is excluded

# get_attribute_value()'s `token` bits
# PORT: parser.c DIG_FIRST
const DIG_FIRST = 8                     # any token start with digit?

# PORT: parser.c NAM_FIRST
const NAM_FIRST = 4                     # any token start with non-digit name char?

# PORT: parser.c NAM_LATER
const NAM_LATER = 2                     # any token have non-digit name char later?

# PORT: parser.c ANY_OTHER
const ANY_OTHER = 1                     # any token have illegal character?

# PORT: parser.c YET_EMPTY
const YET_EMPTY = 0

# PORT: parser.c MAX_MESSAGE_LEN
const MAX_MESSAGE_LEN = 1023

# PORT: parser.c MAX_LOCATION_LEN
const MAX_LOCATION_LEN = 500

# PORT: parser.c locbuf
mutable struct locbuf
    start::dtd_srcloc                       # p->startloc
    here::dtd_srcloc                        # p->location
    locbuf() = new(dtd_srcloc(), dtd_srcloc())
end

# parser.c's macro WITH_CLASS(p, c, g) is written out at its six places, as the preprocessor does: `oc = p.event_class`, the class
# `c`, the statements `g`, `p.event_class = oc`. As a function it takes `g` as a closure, whose type inference widens in the recursion
# of open_element, and which puts a local of a function with labels in a box.

# `s + k` of an `ichar *`
@inline _p1_adv(s::ichars, k::Int) = @view s[(k + 1):end]

# PORT: parser.c format_location as _sgml_codes
_sgml_codes(s::String)::Vector{ichar} = ichar[UInt32(c) for c in s]

# ── names, symbols, entities, elements (C lines 37-1199) ────

# (`DEBUG(g)` is `((void)0)`: the calls are left out. O_STATISTICS is not defined, so `STAT(g)` is nothing and
# the counters and `sgml_statistics` are not compiled.)

# The assignment `*d = *s` of a `dtd_srcloc` (all fields, the parent included).
function _p1_srcloc_assign!(d::dtd_srcloc, s::dtd_srcloc)::Nothing
    d.type = s.type
    d.name_file = s.name_file
    d.name_entity = s.name_entity
    d.line = s.line
    d.linepos = s.linepos
    d.charpos = s.charpos
    d.parent = s.parent
    return nothing
end

# PORT: parser.c push_location
function push_location(p::dtd_parser, save::locbuf)::Nothing     # TBD: also handle startloc
    _p1_srcloc_assign!(save.here, p.location)
    _p1_srcloc_assign!(save.start, p.startloc)

    p.location.parent = save.here
    p.startloc.parent = save.start
    return nothing
end

# PORT: parser.c pop_location
function pop_location(p::dtd_parser, saved::locbuf)::Nothing
    _p1_srcloc_assign!(p.location, saved.here)
    _p1_srcloc_assign!(p.startloc, saved.start)
    return nothing
end

# PORT: parser.c _sgml_cplocation
@inline function _sgml_cplocation(d::dtd_srcloc, loc::dtd_srcloc)::Nothing
    d.type = loc.type
    d.name_file = loc.name_file          # the C union `name`: both members here
    d.name_entity = loc.name_entity
    d.line = loc.line
    d.linepos = loc.linepos
    d.charpos = loc.charpos
    return nothing                       # but not the parent!
end

# PORT: parser.c sgml_cplocation
sgml_cplocation(d::dtd_srcloc, loc::dtd_srcloc)::Nothing = _sgml_cplocation(d, loc)

# PORT: parser.c inc_location
function inc_location(l::dtd_srcloc, chr::Int)::Nothing
    if chr == Int('\n')
        l.linepos = 0
        l.line += 1
    elseif chr == Int('\t')
        l.linepos |= 7
    end

    l.linepos += 1
    l.charpos += 1
    return nothing
end

# PORT: parser.c dec_location
function dec_location(l::dtd_srcloc, chr::Int)::Nothing
    if chr == Int('\n')
        l.linepos = 2                    # not good!
        l.line -= 1
    end
    l.linepos -= 1
    l.charpos -= 1
    return nothing
end

# ── classification primitives ────────────────────────────────────────────────────────────────────

# PORT: parser.c HasClass
@inline function HasClass(d::dtd, chr::Int, mask::UInt8)::Bool
    chr = Int(chr % UInt32)             # `wint_t` is unsigned: EOF (-1) is a wide character without a class
    chr <= 0xff && return (((d.charclass::dtd_charclass).class[chr + 1]) & mask) != 0
    return _p1_wide_class(chr, mask)
end

# the `else` branch of HasClass (characters above 0xff)
function _p1_wide_class(chr::Int, mask::UInt8)::Bool
    if mask == sgml_CH_NAME
        return xml_basechar(chr) || xml_digit(chr) || xml_ideographic(chr) ||
               xml_combining_char(chr) ||
               xml_extender(chr)
    elseif mask == sgml_CH_NMSTART
        return xml_basechar(chr) || xml_ideographic(chr)
    elseif mask == sgml_CH_WHITE
        return false                     # only ' ' and '\t'
    elseif mask == sgml_CH_BLANK
        return ccall(:iswspace, Cint, (Cuint,), chr % Cuint) != 0     # iswspace(chr)
    elseif mask == sgml_CH_DIGIT
        return xml_digit(chr)
    elseif mask == sgml_CH_RS || mask == sgml_CH_RE
        return false
    else
        error("parser.c HasClass: assert(0)")
    end
end

# PORT: parser.c isee_func
@inline function isee_func(d::dtd, in::ichars, func::Int)::Union{Nothing, ichars}
    (d.charfunc::dtd_charfunc).func[func + 1] == sgml_at(in, 1) && return _p1_adv(in, 1)
    return nothing
end

# ── symbols ──────────────────────────────────────────────────────────────────────────────────────

# PORT: parser.c new_symbol_table
function new_symbol_table()::dtd_symbol_table
    t = dtd_symbol_table()
    t.size = SYMBOLHASHSIZE
    t.entries = Union{Nothing, dtd_symbol}[nothing for _ in 1:t.size]
    return t
end

# PORT: parser.c free_symbol_table
# DIVERGES: memory is the garbage collector's.
free_symbol_table(t::dtd_symbol_table)::Nothing = nothing

# the chain walk of the three lookups below
function _p1_lookup(
    t::dtd_symbol_table, name::ichars, sensitive::Bool
)::Union{Nothing, dtd_symbol}
    if sensitive
        s = t.entries[istrhash(name, t.size) + 1]
        while s !== nothing
            istreq(s.name, name) && return s
            s = s.next
        end
    else
        s = t.entries[istrcasehash(name, t.size) + 1]
        while s !== nothing
            istrcaseeq(s.name, name) && return s
            s = s.next
        end
    end
    return nothing
end

# PORT: parser.c dtd_find_symbol
dtd_find_symbol(d::dtd, name::ichars)::Union{Nothing, dtd_symbol} =
    _p1_lookup(d.symbols::dtd_symbol_table, name, d.case_sensitive)

# PORT: parser.c dtd_find_entity_symbol
dtd_find_entity_symbol(d::dtd, name::ichars)::Union{Nothing, dtd_symbol} =
    _p1_lookup(d.symbols::dtd_symbol_table, name, d.ent_case_sensitive)

# PORT: parser.c dtd_add_symbol
function dtd_add_symbol(d::dtd, name::ichars)::dtd_symbol
    t = d.symbols::dtd_symbol_table
    k = istrhash(name, t.size)

    s = t.entries[k + 1]
    while s !== nothing
        istreq(s.name, name) && return s
        s = s.next
    end

    s = dtd_symbol()
    s.name = istrdup(name)::Vector{ichar}
    s.next = t.entries[k + 1]
    t.entries[k + 1] = s

    return s
end

# ── entities ─────────────────────────────────────────────────────────────────────────────────────

# PORT: parser.c free_entity_list
# DIVERGES: memory is the garbage collector's.
free_entity_list(e::Union{Nothing, dtd_entity})::Nothing = nothing

# PORT: parser.c find_pentity
function find_pentity(d::dtd, id::dtd_symbol)::Union{Nothing, dtd_entity}
    e = d.pentities
    while e !== nothing
        e.name === id && return e
        e = e.next
    end
    return nothing
end

# PORT: parser.c entity_file_ex
# DIVERGES: memory is the garbage collector's; the answer holds the path and whether it was found through the catalog
# rather than being the system identifier itself, where upstream sets `*catalog`.
"The file of the external entity `e` and whether the catalog gave it (parser.c)."
function entity_file_ex(d::dtd, e::dtd_entity)::Tuple{Union{Nothing, Vector{ichar}}, Bool}
    if e.type == ET_SYSTEM || e.type == ET_PUBLIC
        f = find_in_catalogue(e.catalog_location, (e.name::dtd_symbol).name, e.extid,
            e.exturl,
            IS_XML_DIALECT(d.dialect))

        if f !== nothing                # owned by catalog
            catalog = f !== e.exturl

            if is_absolute_path(f) || is_url(f) || e.baseurl === nothing
                return (istrdup(f), catalog)
            else
                return (localpath(e.baseurl, f), catalog)
            end
        end
    end
    return (nothing, false)
end

# PORT: parser.c entity_file
"The file of the external entity `e` (parser.c)."
entity_file(d::dtd, e::dtd_entity)::Union{Nothing, Vector{ichar}} = entity_file_ex(d, e)[1]

# PORT: parser.c external_entity_allowed
"""
Whether we may access the file of an external entity: it was found through the catalog, the option `system_entities` is
true, the entity was declared in a DTD rather than in the internal subset of a document, or it was declared in a document
that is read from a file, not from a string or stream (parser.c).
"""
function external_entity_allowed(
    p::dtd_parser, e::dtd_entity, file::Vector{ichar}, catalog::Bool
)::Bool
    (catalog || (p.dtd::dtd).system_entities || e.trusted || e.baseurl !== nothing) &&
        return true

    gripe(p, ERC_ET_SYSTEM, file)
    return false
end

# PORT: parser.c external_entity_file
"The file of the external entity `e` if we may access it (parser.c)."
function external_entity_file(p::dtd_parser, e::dtd_entity)::Union{Nothing, Vector{ichar}}
    file, catalog = entity_file_ex(p.dtd::dtd, e)

    file !== nothing && !external_entity_allowed(p, e, file, catalog) && return nothing

    return file
end

# `enter_entity` and `leave_entity` bracket the expansion of an entity value. They detect recursive entities and limit
# the nesting depth. `entity_value` counts the characters of entities that are expanded inside other entities and raises
# an error if this exceeds the `max_entity_expansion` limit.

# PORT: parser.c enter_entity
"Start the expansion of `e`: false for a recursive entity or one nested too deep (parser.c)."
function enter_entity(p::dtd_parser, e::dtd_entity)::Bool
    e.in_use &&
        return gripe(p, ERC_SYNTAX_ERROR, "Recursive entity", (e.name::dtd_symbol).name)
    p.entity_depth >= MAX_ENTITY_DEPTH &&
        return gripe(p, ERC_REPRESENTATION, "entity nesting depth")

    e.in_use = true
    p.entity_depth += 1

    return true
end

# PORT: parser.c leave_entity
"End the expansion of `e` (parser.c)."
function leave_entity(p::dtd_parser, e::dtd_entity)::Nothing
    e.in_use = false
    p.entity_depth -= 1
    return nothing
end

# PORT: parser.c entity_value
# Result: the value and `*len`.
# DIVERGES: when the file cannot be read the length is 0 (the C stores an unset variable).
function entity_value(
    p::dtd_parser, e::dtd_entity
)::Tuple{Union{Nothing, Vector{ichar}}, Int}
    if e.value === nothing
        file = external_entity_file(p, e)
        if file !== nothing
            normalise = e.content == EC_SGML || e.content == EC_CDATA
            r = load_sgml_file_to_charp(file, normalise)
            if r === nothing
                e.length = 0
            else
                e.value = r[1]
                e.length = r[2]
            end
        end
    end

    if e.value !== nothing && p.entity_depth > 0
        p.entity_chars += e.length
        if p.max_entity_expansion != 0 && p.entity_chars > p.max_entity_expansion
            gripe(p, ERC_RESOURCE, "entity expansion")
            return (nothing, e.length)
        end
    end

    return (e.value, e.length)
end

# PORT: parser.c expand_pentities
# Result: TRUE/FALSE and the text written to `out` (without the NUL); `len` is the room.
function expand_pentities(
    p::dtd_parser, in::ichars, ilen::Int, len::Int
)::Tuple{Bool, Vector{ichar}}
    d = p.dtd::dtd
    pero = (d.charfunc::dtd_charfunc).func[CF_PERO + 1]     # %
    ero = (d.charfunc::dtd_charfunc).func[CF_ERO + 1]       # &
    out = ichar[]

    n = ilen == ZERO_TERM_LEN ? istrlen(in) : ilen
    n0 = length(in)                                         # `in < end` is `n0 - length(in) < n`

    while n0 - length(in) < n
        if sgml_at(in, 1) == pero
            s, id = itake_entity_name(p, _p1_adv(in, 1))
            if s !== nothing
                sym = id::dtd_symbol
                e = find_pentity(d, sym)

                in = s
                s2 = isee_func(d, s, CF_ERC)                # ; is not obligatory?
                s2 !== nothing && (in = s2)

                e === nothing &&
                    return (gripe(p, ERC_EXISTENCE, "parameter entity", sym.name), out)

                eval = entity_value(p, e)[1]
                eval === nothing && return (false, out)

                enter_entity(p, e) || return (false, out)
                ok, sub = expand_pentities(p, eval, ZERO_TERM_LEN, len)
                leave_entity(p, e)
                ok || return (false, out)
                l = istrlen(sub)                            # could be better
                append!(out, @view sub[1:l])
                len -= l

                continue
            end
        end

        len -= 1
        if len <= 0
            gripe(p, ERC_REPRESENTATION, "Declaration too long")
            return (false, out)
        end

        if sgml_at(in, 1) == ero && sgml_at(in, 2) == UInt32('#')    # &#
            s, chr = isee_character_entity(d, in)
            if s !== nothing
                if chr == 0
                    gripe(p, ERC_SYNTAX_ERROR, "Illegal character entity", in)
                else
                    push!(out, chr % ichar)
                    in = s
                    continue
                end
            end
        end

        push!(out, sgml_at(in, 1))
        in = _p1_adv(in, 1)
    end

    return (true, out)
end

# PORT: parser.c char_entity_value
function char_entity_value(decl::ichars)::Int
    if sgml_at(decl, 1) == UInt32('#')
        s = _p1_adv(decl, 1)
        hex = sgml_at(s, 1) == UInt32('x') || sgml_at(s, 1) == UInt32('X')     # do octal too?
        w = _sgml_wcs(hex ? _p1_adv(s, 1) : s)
        e = Ref{Ptr{Cwchar_t}}(C_NULL)
        v = Culong(0)
        whole = false
        GC.@preserve w begin
            v = ccall(
                :wcstoul,
                Culong,
                (Ptr{Cwchar_t}, Ptr{Ptr{Cwchar_t}}, Cint),
                w,
                e,
                hex ? 16 : 10
            )
            whole = unsafe_load(e[]) == 0
        end

        if whole
            (v > 0x10ffff || (v >= 0xd800 && v <= 0xdfff)) && return 0             # illegal
            return Int(v)
        elseif istreq(s, _sgml_codes("RS"))
            return Int('\n')
        elseif istreq(s, _sgml_codes("RE"))
            return Int('\r')
        elseif istreq(s, _sgml_codes("TAB"))
            return Int('\t')
        elseif istreq(s, _sgml_codes("SPACE"))
            return Int(' ')
        end
    end

    return -1
end

# PORT: parser.c isee_character_entity
# Result: the rest and `*chr`; `(nothing, 0)` for NULL.
function isee_character_entity(d::dtd, in::ichars)::Tuple{Union{Nothing, ichars}, Int}
    s = isee_func(d, in, CF_ERO)
    if s !== nothing && sgml_at(s, 1) == UInt32('#')
        e = ichar[]                                 # ichar e[32]

        push!(e, sgml_at(s, 1))
        s = _p1_adv(s, 1)
        while length(e) < 31 && HasClass(d, Int(sgml_at(s, 1)), sgml_CH_NAME)
            push!(e, sgml_at(s, 1))
            s = _p1_adv(s, 1)
        end
        isee_func(d, s, CF_ERC) !== nothing && (s = _p1_adv(s, 1))     # skip ;

        push!(e, ichar(0))
        v = char_entity_value(e)
        v >= 0 && return (s, v)
    end

    return (nothing, 0)
end

# PORT: parser.c expand_entities
# Expand entities in a string.  Used to expand CDATA attribute values.
function expand_entities(p::dtd_parser, in::ichars, len::Int, out::ocharbuf)::Bool
    d = p.dtd::dtd
    ero = (d.charfunc::dtd_charfunc).func[CF_ERO + 1]       # &
    n0 = length(in)                                         # `in < end` is `n0 - length(in) < len`

    while n0 - length(in) < len
        if sgml_at(in, 1) == ero
            estart = in                                     # for recovery

            s, chr = isee_character_entity(d, in)
            if s !== nothing
                if chr == 0
                    gripe(p, ERC_SYNTAX_ERROR, "Illegal character entity", in)
                else
                    add_ocharbuf(out, chr)
                end
                in = s
                continue
            end

            if HasClass(d, Int(sgml_at(in, 2)), sgml_CH_NMSTART)
                rest, id = itake_name(p, _p1_adv(in, 1))
                if rest === nothing
                    in = estart                             # goto recover
                else
                    sym = id::dtd_symbol
                    in = rest
                    if isee_func(d, in, CF_ERC) !== nothing ||
                        sgml_at(in, 1) == UInt32('\n')
                        in = _p1_adv(in, 1)
                    end

                    e = sym.entity
                    e === nothing && (e = d.default_entity)
                    if e === nothing
                        gripe(p, ERC_EXISTENCE, "entity", sym.name)
                        in = estart                         # goto recover
                    else
                        eval = entity_value(p, e)[1]
                        if eval === nothing
                            gripe(p, ERC_NO_VALUE, (e.name::dtd_symbol).name)
                            in = estart                     # goto recover
                        else
                            if e.content == EC_SGML
                                enter_entity(p, e) || return false
                                rc = expand_entities(p, eval, istrlen(eval), out)
                                leave_entity(p, e)
                                rc || return false
                            else
                                i = 1
                                while sgml_at(eval, i) != 0
                                    add_ocharbuf(out, Int(sgml_at(eval, i)))
                                    i += 1
                                end
                            end
                            continue
                        end
                    end
                end
            elseif IS_XML_DIALECT(d.dialect)
                gripe(p, ERC_SYNTAX_ERROR, "Illegal entity", estart)
            end
        end

        # recover:
        sgml_at(in, 1) == CR && sgml_at(in, 2) == LF && (in = _p1_adv(in, 1))

        if HasClass(d, Int(sgml_at(in, 1)), sgml_CH_BLANK)
            add_ocharbuf(out, Int(' '))
            in = _p1_adv(in, 1)
        else
            add_ocharbuf(out, Int(sgml_at(in, 1)))
            in = _p1_adv(in, 1)
        end
    end

    terminate_ocharbuf(out)

    return true
end

# ── elements ─────────────────────────────────────────────────────────────────────────────────────

# PORT: parser.c find_element
function find_element(d::dtd, id::dtd_symbol)::dtd_element
    old = id.element
    old === nothing || return old                   # must check

    e = dtd_element()
    e.space_mode = SP_INHERIT
    e.undefined = true
    e.name = id
    id.element = e

    e.next = d.elements
    d.elements = e

    return e
end

# PORT: parser.c new_element_definition
new_element_definition(d::dtd)::dtd_edef = dtd_edef()

# PORT: parser.c def_element
function def_element(d::dtd, id::dtd_symbol)::dtd_element
    e = find_element(d, id)

    if e.structure === nothing
        def = new_element_definition(d)
        def.references = 1
        def.type = C_EMPTY
        e.structure = def
    end

    return e
end

# PORT: parser.c free_name_list
# DIVERGES: memory is the garbage collector's.
free_name_list(nl::Union{Nothing, dtd_name_list})::Nothing = nothing

# PORT: parser.c free_attribute
# DIVERGES: memory is the garbage collector's; only the reference count is kept.
function free_attribute(a::dtd_attr)::Nothing
    a.references == REFS_VIRGIN || (a.references -= 1)
    return nothing
end

# PORT: parser.c free_attribute_list
function free_attribute_list(l::Union{Nothing, dtd_attr_list})::Nothing
    while l !== nothing
        free_attribute(l.attribute::dtd_attr)
        l = l.next
    end
    return nothing
end

# PORT: parser.c free_element_list
# DIVERGES: memory is the garbage collector's.
free_element_list(l::Union{Nothing, dtd_element_list})::Nothing = nothing

# PORT: parser.c free_element_definition
function free_element_definition(def::dtd_edef)::Nothing
    def.references -= 1
    if def.references == 0
        content = def.content
        content === nothing || free_model(content)
        free_element_list(def.included)
        free_element_list(def.excluded)
        free_state_engine(def.initial_state)
    end
    return nothing
end

# PORT: parser.c free_elements
function free_elements(e::Union{Nothing, dtd_element})::Nothing
    while e !== nothing
        def = e.structure
        def === nothing || free_element_definition(def)
        free_attribute_list(e.attributes)
        e = e.next
    end
    return nothing
end

# ── attributes ───────────────────────────────────────────────────────────────────────────────────

# PORT: parser.c find_attribute
function find_attribute(e::dtd_element, name::dtd_symbol)::Union{Nothing, dtd_attr}
    a = e.attributes
    while a !== nothing
        attr = a.attribute::dtd_attr
        attr.name === name && return attr
        a = a.next
    end
    return nothing
end

# ── parse primitives ─────────────────────────────────────────────────────────────────────────────
# Where the C returns NULL the first result is `nothing` (and so is the out argument).

# PORT: parser.c iskip_layout
# DIVERGES: an unterminated comment ends at the end of the text.
function iskip_layout(d::dtd, in::ichars)::ichars
    cmt = (d.charfunc::dtd_charfunc).func[CF_CMT + 1]       # also skips comment

    while sgml_at(in, 1) != 0
        if HasClass(d, Int(sgml_at(in, 1)), sgml_CH_BLANK)
            in = _p1_adv(in, 1)
            continue
        end

        if sgml_at(in, 1) == cmt && sgml_at(in, 2) == cmt
            in = _p1_adv(in, 2)

            while sgml_at(in, 1) != 0
                sgml_at(in, 1) == cmt && sgml_at(in, 2) == cmt && break
                in = _p1_adv(in, 1)
            end
            sgml_at(in, 1) == 0 && return in
            in = _p1_adv(in, 2)
            continue
        end

        return in
    end

    return in
end

# PORT: parser.c isee_identifier
# See whether we are looking at identifier "id". "id" must be lowercase!  Only used for reserved words,
# parsed case-insensitively in both XML and SGML modes.
function isee_identifier(d::dtd, in::ichars, id::String)::Union{Nothing, ichars}
    in = iskip_layout(d, in)

    i = 1                                                    # match
    while i <= ncodeunits(id) && UInt32(codeunit(id, i)) == _sgml_towlower(sgml_at(in, 1))
        i += 1
        in = _p1_adv(in, 1)
    end
    i > ncodeunits(id) && !HasClass(d, Int(sgml_at(in, 1)), sgml_CH_NAME) &&
        return iskip_layout(d, in)

    return nothing
end

# the copy loop of the itake_* name functions: at most MAXNMLEN-1 characters of class CH_NAME into `buf`
function _p1_take_name!(d::dtd, buf::Vector{ichar}, in::ichars, sensitive::Bool)::ichars
    while HasClass(d, Int(sgml_at(in, 1)), sgml_CH_NAME) && length(buf) < MAXNMLEN - 1
        push!(buf, sensitive ? sgml_at(in, 1) : _sgml_towlower(sgml_at(in, 1)))
        in = _p1_adv(in, 1)
    end
    return in
end

# PORT: parser.c itake_name
function itake_name(
    p::dtd_parser, in::ichars
)::Tuple{Union{Nothing, ichars}, Union{Nothing, dtd_symbol}}
    buf = ichar[]
    d = p.dtd::dtd

    in = iskip_layout(d, in)
    HasClass(d, Int(sgml_at(in, 1)), sgml_CH_NMSTART) || return (nothing, nothing)

    in = _p1_take_name!(d, buf, in, d.case_sensitive)

    if length(buf) == MAXNMLEN - 1
        gripe(p, ERC_REPRESENTATION, "NAME too long")
        return (nothing, nothing)
    end

    push!(buf, ichar(0))
    id = dtd_add_symbol(d, buf)

    return (iskip_layout(d, in), id)
end

# PORT: parser.c itake_entity_name
function itake_entity_name(
    p::dtd_parser, in::ichars
)::Tuple{Union{Nothing, ichars}, Union{Nothing, dtd_symbol}}
    buf = ichar[]
    d = p.dtd::dtd

    in = iskip_layout(d, in)
    HasClass(d, Int(sgml_at(in, 1)), sgml_CH_NMSTART) || return (nothing, nothing)

    in = _p1_take_name!(d, buf, in, d.ent_case_sensitive)

    if length(buf) == MAXNMLEN - 1
        gripe(p, ERC_REPRESENTATION, "Entity NAME too long")
        return (nothing, nothing)
    end

    push!(buf, ichar(0))
    id = dtd_add_symbol(d, buf)

    return (in, id)
end

# PORT: parser.c itake_nmtoken
function itake_nmtoken(
    p::dtd_parser, in::ichars
)::Tuple{Union{Nothing, ichars}, Union{Nothing, dtd_symbol}}
    buf = ichar[]
    d = p.dtd::dtd

    in = iskip_layout(d, in)
    HasClass(d, Int(sgml_at(in, 1)), sgml_CH_NAME) || return (nothing, nothing)

    in = _p1_take_name!(d, buf, in, d.case_sensitive)

    if length(buf) == MAXNMLEN - 1
        gripe(p, ERC_REPRESENTATION, "NMTOKEN too long")
        return (nothing, nothing)
    end

    push!(buf, ichar(0))
    id = dtd_add_symbol(d, buf)

    return (iskip_layout(d, in), id)
end

# PORT: parser.c itake_nutoken
function itake_nutoken(
    p::dtd_parser, in::ichars
)::Tuple{Union{Nothing, ichars}, Union{Nothing, dtd_symbol}}
    buf = ichar[]
    d = p.dtd::dtd

    in = iskip_layout(d, in)
    HasClass(d, Int(sgml_at(in, 1)), sgml_CH_DIGIT) || return (nothing, nothing)

    in = _p1_take_name!(d, buf, in, d.case_sensitive)

    if length(buf) == MAXNMLEN - 1
        gripe(p, ERC_REPRESENTATION, "NUTOKEN too long")
        return (nothing, nothing)
    end

    n = length(buf)
    push!(buf, ichar(0))
    n > 8 && gripe(p, ERC_LIMIT, "nutoken length")

    id = dtd_add_symbol(d, buf)

    return (iskip_layout(d, in), id)
end

# PORT: parser.c itake_number
# DIVERGES: NU_TOKEN: a digit string that does not fit in MAXNMLEN is a representation error.
function itake_number(p::dtd_parser, in::ichars, at::dtd_attr)::Union{Nothing, ichars}
    d = p.dtd::dtd

    in = iskip_layout(d, in)

    if d.number_mode == NU_TOKEN
        buf = ichar[]

        while HasClass(d, Int(sgml_at(in, 1)), sgml_CH_DIGIT)
            if length(buf) == MAXNMLEN - 1
                gripe(p, ERC_REPRESENTATION, "Number token too long")
                return nothing
            end
            push!(buf, sgml_at(in, 1))
            in = _p1_adv(in, 1)
        end
        isempty(buf) && return nothing                      # empty
        push!(buf, ichar(0))
        at.att_def_name = dtd_add_symbol(d, buf)

        return iskip_layout(d, in)
    elseif d.number_mode == NU_INTEGER
        w = _sgml_wcs(in)
        e = Ref{Ptr{Cwchar_t}}(C_NULL)
        v = Clong(0)
        k = 0
        err = Cint(0)
        GC.@preserve w begin
            Libc.errno(0)
            v = ccall(:wcstol, Clong, (Ptr{Cwchar_t}, Ptr{Ptr{Cwchar_t}}, Cint), w, e, 10)    # wcstol(in, &end, 10)
            err = Libc.errno()
            k = Int(e[] - pointer(w)) ÷ sizeof(Cwchar_t)
        end
        at.att_def_number = Int(v)
        k > 0 && err != Libc.ERANGE && return iskip_layout(d, _p1_adv(in, k))
    end

    return nothing
end

# PORT: parser.c itake_string
# Get a quoted value.  Result: the rest, `*start` (the string in the input) and `*len`; the data is *not*
# nul terminated.  `(nothing, nothing, 0)` for NULL.
function itake_string(
    d::dtd, in::ichars
)::Tuple{Union{Nothing, ichars}, Union{Nothing, ichars}, Int}
    in = iskip_layout(d, in)

    if isee_func(d, in, CF_LIT) !== nothing || isee_func(d, in, CF_LITA) !== nothing
        q = sgml_at(in, 1)
        in = _p1_adv(in, 1)

        start = in
        while sgml_at(in, 1) != 0 && sgml_at(in, 1) != q
            in = _p1_adv(in, 1)
        end
        if sgml_at(in, 1) != 0
            len = length(start) - length(in)

            return (iskip_layout(d, _p1_adv(in, 1)), start, len)
        end
    end

    return (nothing, nothing, 0)
end

# PORT: parser.c itake_dubbed_string
function itake_dubbed_string(
    d::dtd, in::ichars
)::Tuple{Union{Nothing, ichars}, Union{Nothing, Vector{ichar}}}
    rest, start, len = itake_string(d, in)
    rest === nothing && return (nothing, nothing)

    return (rest, istrndup(start::ichars, len))
end

# PORT: parser.c itake_url
# The argument of a SYSTEM or 2nd argument of a PUBLIC reference.
itake_url(
    d::dtd, in::ichars
)::Tuple{Union{Nothing, ichars}, Union{Nothing, Vector{ichar}}} =
    itake_dubbed_string(d, in)

# PORT: parser.c itake_nmtoken_chars
# Result: the rest and `out` (without the NUL).
# DIVERGES: the characters after a "Name token too long" error are not stored: `out` holds at most `len-1`.
function itake_nmtoken_chars(
    p::dtd_parser, in::ichars, len::Int
)::Tuple{Union{Nothing, ichars}, Union{Nothing, Vector{ichar}}}
    d = p.dtd::dtd
    out = ichar[]

    in = iskip_layout(d, in)
    HasClass(d, Int(sgml_at(in, 1)), sgml_CH_NAME) || return (nothing, nothing)
    while HasClass(d, Int(sgml_at(in, 1)), sgml_CH_NAME)
        len -= 1
        if len <= 0
            gripe(p, ERC_REPRESENTATION, "Name token too long")
            return (nothing, nothing)
        end
        push!(out, d.case_sensitive ? sgml_at(in, 1) : _sgml_towlower(sgml_at(in, 1)))
        in = _p1_adv(in, 1)
    end

    return (iskip_layout(d, in), out)
end

# PORT: parser.c itake_unquoted
# An unquoted attribute value.  Result: the rest and `out` (without the NUL).
function itake_unquoted(p::dtd_parser, in::ichars, len::Int)::Tuple{ichars, Vector{ichar}}
    d = p.dtd::dtd
    end2 = (d.charfunc::dtd_charfunc).func[CF_ETAGO2 + 1]   # /
    out = ichar[]

    # skip leading layout.  Do NOT skip comments! --x-- is a value!
    c = sgml_at(in, 1)
    while HasClass(d, Int(c), sgml_CH_BLANK)
        in = _p1_adv(in, 1)
        c = sgml_at(in, 1)
    end

    # copy the attribute to out[]
    while !HasClass(d, Int(c), sgml_CH_BLANK) && c != 0
        c == end2 && (d.shorttag || (sgml_at(in, 2) == 0 && IS_XML_DIALECT(d.dialect))) &&
            break

        len -= 1
        if len > 0
            push!(out, c)
        elseif len == 0
            gripe(p, ERC_REPRESENTATION, "Attribute too long")
        end
        in = _p1_adv(in, 1)
        c = sgml_at(in, 1)
    end

    # skip trailing layout.  Skipping comments here is technically wrong: tags may not contain comments.

    return (iskip_layout(d, in), out)
end

# ── DTD, declarations, maps, content models (1200-2690) ────

# PORT: parser.c new_dtd
function new_dtd(doctype::Union{Nothing, ichars})::dtd
    d = dtd()
    d.magic = SGML_DTD_MAGIC
    d.implicit = true
    d.dialect = DL_SGML
    if doctype !== nothing
        d.doctype = istrdup(doctype)
    end
    d.symbols = new_symbol_table()
    d.charclass = new_charclass()
    d.charfunc = new_charfunc()
    d.space_mode = SP_SGML
    d.ent_case_sensitive = true        # case-sensitive entities
    d.shorttag = true                  # allow for <tag/value/
    d.system_entities = false          # expand SYSTEM entities
    d.number_mode = NU_TOKEN
    return d
end

# PORT: parser.c free_dtd
function free_dtd(d::dtd)::Nothing
    d.references -= 1
    if d.references == 0
        free_entity_list(d.entities)
        free_entity_list(d.pentities)
        free_notations(d.notations)
        free_shortrefs(d.shortrefs)
        free_elements(d.elements)
        free_symbol_table(d.symbols::dtd_symbol_table)
        d.magic = 0
    end
    return nothing
end

# PORT: parser.c xml_entities
const xml_entities = (
    "lt CDATA \"&#60;\"",              # <
    "gt CDATA \"&#62;\"",              # >
    "amp CDATA \"&#38;\"",             # &
    "apos CDATA \"&#39;\"",            # '
    "quot CDATA \"&#34;\""            # "
)

# PORT: parser.c set_dialect_dtd
function set_dialect_dtd(d::dtd, p0::Union{Nothing, dtd_parser}, dialect::Int)::Bool
    if d.dialect != dialect
        d.dialect = dialect
        if dialect == DL_HTML5 || dialect == DL_SGML || dialect == DL_HTML
            if dialect == DL_HTML5
                d.encoding = SGML_ENC_UTF8
            end
            d.case_sensitive = false
            d.att_case_sensitive = false
            d.space_mode = SP_SGML
            d.shorttag = (dialect == DL_SGML)
        elseif dialect == DL_XHTML5 || dialect == DL_XHTML || dialect == DL_XML ||
            dialect == DL_XMLNS
            d.case_sensitive = true
            d.att_case_sensitive = true
            d.encoding = SGML_ENC_UTF8
            d.space_mode = SP_PRESERVE
            d.shorttag = false

            p = p0 === nothing ? dtd_parser{Nothing}() : typeof(p0)()
            p.dtd = d
            if p0 !== nothing
                p.closure = p0.closure
                p.on_error = p0.on_error
            end

            for el in xml_entities
                process_entity_declaration(p, collect(ichar, el))
            end
        end
    end
    return true
end

# PORT: parser.c set_option_dtd
function set_option_dtd(d::dtd, option::Int, set::Bool)::Bool
    if option == OPT_SHORTTAG
        d.shorttag = set
    elseif option == OPT_CASE_SENSITIVE_ATTRIBUTES
        d.att_case_sensitive = set
    elseif option == OPT_CASE_PRESERVING_ATTRIBUTES
        d.att_case_preserving = set
        d.att_case_sensitive = set
    elseif option == OPT_SYSTEM_ENTITIES
        d.system_entities = set
    elseif option == OPT_KEEP_PREFIX
        d.keep_prefix = set
    end
    return true
end

# PORT: parser.c baseurl
function baseurl(p::dtd_parser)::Union{Nothing, ichars}
    if p.location.type == IN_FILE && p.location.name_file !== nothing
        return p.location.name_file
    end
    return nothing
end

# PORT: parser.c process_entity_value_declaration
function process_entity_value_declaration(
    p::dtd_parser, decl::ichars, e::dtd_entity
)::Union{Nothing, ichars}
    d = p.dtd::dtd

    if e.type == ET_SYSTEM
        s, url = itake_url(d, decl)
        if s !== nothing
            e.exturl = url
            e.baseurl = istrdup(baseurl(p))
            return s
        end
    else
        s, start, len = itake_string(d, decl)
        if s !== nothing
            decl = s

            ok, val = expand_pentities(p, start::ichars, len, MAXSTRINGLEN)
            ok || return nothing

            if e.type == ET_PUBLIC
                e.extid = istrdup(val)
                if isee_func(d, decl, CF_LIT) !== nothing ||
                    isee_func(d, decl, CF_LITA) !== nothing
                    s, url = itake_url(d, decl)
                    if s !== nothing
                        e.exturl = url
                        e.baseurl = istrdup(baseurl(p))
                        decl = s
                    end
                end
                return decl
            elseif e.type == ET_LITERAL
                value = istrdup(val)
                e.value = value
                e.length = istrlen(value)
                return decl
            else
                @assert false
                return nothing
            end
        end
    end

    gripe(p, ERC_SYNTAX_ERROR, "String expected", decl)
    return nothing
end

# The sgml-standard tells us to accept the first definition of an entity,
# silently suppressing any further attempt to redefine the entity.

# PORT: parser.c process_entity_declaration
function process_entity_declaration(p::dtd_parser, decl::ichars)::Bool
    d = p.dtd::dtd
    isdef = false

    s = isee_func(d, decl, CF_PERO)    # parameter entity
    isparam = s !== nothing
    if s !== nothing
        decl = s
    end

    s, id = itake_entity_name(p, decl)
    if s === nothing
        s = isee_identifier(d, decl, "#default")
        s === nothing && return gripe(p, ERC_SYNTAX_ERROR, "Name expected", decl)
        id = dtd_add_symbol(d, collect(ichar, "#DEFAULT"))
        isdef = true
    end
    name = id::dtd_symbol

    if isparam && find_pentity(d, name) !== nothing
        gripe(p, ERC_REDEFINED, "parameter entity", name)
        return true                    # already defined parameter entity
    end
    if name.entity !== nothing
        gripe(p, ERC_REDEFINED, "entity", name)
        return true                    # already defined normal entity
    end

    decl = iskip_layout(d, s)
    e = dtd_entity()
    e.name = name
    e.catalog_location = (isparam ? CAT_PENTITY : CAT_ENTITY)
    e.trusted = p.internal_subset == 0

    if (s = isee_identifier(d, decl, "system")) !== nothing
        e.type = ET_SYSTEM
        e.content = EC_SGML
        decl = s
    elseif (s = isee_identifier(d, decl, "public")) !== nothing
        e.type = ET_PUBLIC
        e.content = EC_SGML
        decl = s
    else
        e.type = ET_LITERAL

        if !isparam
            if (s = isee_identifier(d, decl, "cdata")) !== nothing
                decl = s
                e.content = EC_CDATA
            elseif (s = isee_identifier(d, decl, "sdata")) !== nothing
                decl = s
                e.content = EC_SDATA
            elseif (s = isee_identifier(d, decl, "pi")) !== nothing
                decl = s
                e.content = EC_PI
            elseif (s = isee_identifier(d, decl, "starttag")) !== nothing
                decl = s
                e.content = EC_STARTTAG
            elseif (s = isee_identifier(d, decl, "endtag")) !== nothing
                decl = s
                e.content = EC_ENDTAG
            else
                e.content = EC_SGML
            end
        end
    end

    rest = process_entity_value_declaration(p, decl, e)
    if rest !== nothing
        decl = rest
        if e.type == ET_LITERAL
            func = (d.charfunc::dtd_charfunc).func
            if e.content == EC_STARTTAG
                buf = Vector{ichar}(undef, e.length + 3)
                buf[1] = func[CF_STAGO + 1]
                istrcpy(view(buf, 2:length(buf)), e.value::Vector{ichar})
                e.length += 1
                buf[e.length + 1] = func[CF_STAGC + 1]
                e.length += 1
                buf[e.length + 1] = 0
                e.value = buf
                e.content = EC_SGML
            elseif e.content == EC_ENDTAG
                buf = Vector{ichar}(undef, e.length + 4)
                buf[1] = func[CF_ETAGO1 + 1]
                buf[2] = func[CF_ETAGO2 + 1]
                istrcpy(view(buf, 3:length(buf)), e.value::Vector{ichar})
                e.length += 1
                e.length += 1
                buf[e.length + 1] = func[CF_STAGC + 1]
                e.length += 1
                buf[e.length + 1] = 0
                e.value = buf
                e.content = EC_SGML
            end
        else
            if sgml_at(decl, 1) != 0
                if (s = isee_identifier(d, decl, "cdata")) !== nothing
                    decl = s
                    e.content = EC_CDATA
                elseif (s = isee_identifier(d, decl, "sdata")) !== nothing
                    decl = s
                    e.content = EC_SDATA
                elseif (s = isee_identifier(d, decl, "ndata")) !== nothing
                    decl = s
                    e.content = EC_NDATA
                else
                    return gripe(p, ERC_SYNTAX_ERROR, "Bad datatype declaration", decl)
                end

                s, _ = itake_name(p, decl)    # what is this?
                s === nothing &&
                    return gripe(p, ERC_SYNTAX_ERROR, "Bad notation declaration", decl)
                decl = s
            end
        end

        sgml_at(decl, 1) != 0 &&
            return gripe(p, ERC_SYNTAX_ERROR, "Unexpected end of declaraction", decl)
    end

    if isparam
        e.next = d.pentities
        d.pentities = e
    else
        name.entity = e
        e.next = d.entities
        d.entities = e
    end

    if isdef
        d.default_entity = e
    end

    return true
end

# -- NOTATIONS ---------------------------------------------------------

# PORT: parser.c find_notation
function find_notation(d::dtd, name::dtd_symbol)::Union{Nothing, dtd_notation}
    n = d.notations
    while n !== nothing
        n.name === name && return n
        n = n.next
    end
    return nothing
end

# PORT: parser.c add_notation
function add_notation(d::dtd, not::dtd_notation)::Nothing
    n = d.notations
    if n === nothing
        d.notations = not
        return nothing
    end
    while true
        nx = n.next
        nx === nothing && break
        n = nx
    end
    n.next = not
    return nothing
end

# PORT: parser.c process_notation_declaration
function process_notation_declaration(p::dtd_parser, decl::ichars)::Bool
    d = p.dtd::dtd
    system = nothing
    public = nothing

    s, nname = itake_name(p, decl)
    s === nothing && return gripe(p, ERC_SYNTAX_ERROR, "Notation name expected", decl)
    decl = s
    name = nname::dtd_symbol

    if find_notation(d, name) !== nothing
        gripe(p, ERC_REDEFINED, "notation", name)
        return true
    end

    if (s = isee_identifier(d, decl, "system")) !== nothing
    elseif (s = isee_identifier(d, decl, "public")) !== nothing
        decl = s
        s, public = itake_dubbed_string(d, decl)
        s === nothing &&
            return gripe(p, ERC_SYNTAX_ERROR, "Public identifier expected", decl)
    else
        return gripe(p, ERC_SYNTAX_ERROR, "SYSTEM or PUBLIC expected", decl)
    end

    decl = s
    s, str = itake_dubbed_string(d, decl)
    if s !== nothing
        system = str
        decl = s
    end

    sgml_at(decl, 1) != 0 &&
        return gripe(p, ERC_SYNTAX_ERROR, "Unexpected end of declaraction", decl)

    not = dtd_notation()
    not.name = name
    not.system = system
    not.public = public
    not.next = nothing
    add_notation(d, not)

    return true
end

# PORT: parser.c free_notations
free_notations(n::Union{Nothing, dtd_notation})::Nothing = nothing

# -- SHORTREF ----------------------------------------------------------

# PORT: parser.c free_maps
free_maps(map::Union{Nothing, dtd_map})::Nothing = nothing

# PORT: parser.c free_shortrefs
free_shortrefs(sr::Union{Nothing, dtd_shortref})::Nothing = nothing

# PORT: parser.c shortref_add_map
function shortref_add_map(
    p::dtd_parser, decl::ichars, sr::dtd_shortref
)::Union{Nothing, ichars}
    d = p.dtd::dtd
    from = ichar[]

    s, start, len = itake_string(d, decl)
    if s === nothing
        gripe(p, ERC_SYNTAX_ERROR, "map-string expected", decl)
        return nothing
    end
    decl = s
    text = start::ichars
    s, to = itake_entity_name(p, decl)
    if s === nothing
        gripe(p, ERC_SYNTAX_ERROR, "map-to name expected", decl)
        return nothing
    end
    rest_end = s

    if len == 0
        gripe(p, ERC_SYNTAX_ERROR, "empty map-string", decl)
        return nothing
    end

    # The C pointer walks as an index: re-slicing `decl` in this loop changes its type each time around, a
    # shape on which Julia 1.13.5's optimizer fails and drops the whole inference cycle.
    i = 1
    while len > 0
        if length(from) >= MAXMAPLEN - 1
            gripe(p, ERC_REPRESENTATION, "map-string too long")
            return nothing
        end
        if sgml_at(text, i) == UInt32('B')     # blank
            if sgml_at(text, i + 1) == UInt32('B')
                push!(from, ichar(CHR_DBLANK))
                i += 2
                len -= 2
                continue
            end
            push!(from, ichar(CHR_BLANK))
            i += 1
            len -= 1
        else
            push!(from, sgml_at(text, i))      # any other character
            i += 1
            len -= 1
        end
    end
    push!(from, ichar(0))

    m = dtd_map()
    m.from = istrdup(from)
    m.len = istrlen(from)
    m.to = to

    prev = sr.map
    if prev === nothing
        sr.map = m
    else
        while true
            nx = prev.next
            nx === nothing && break
            prev = nx
        end
        prev.next = m
    end

    return rest_end
end

# PORT: parser.c def_shortref
function def_shortref(p::dtd_parser, name::dtd_symbol)::dtd_shortref
    d = p.dtd::dtd
    last = nothing
    r = d.shortrefs
    while r !== nothing
        r.name === name && return r
        last = r
        r = r.next
    end

    sr = dtd_shortref()
    sr.name = name
    if last === nothing
        d.shortrefs = sr
    else
        last.next = sr
    end

    return sr
end

# Create an array with TRUE in any character that can be the last of the
# shortref map.

# PORT: parser.c compile_map
function compile_map(d::dtd, sr::dtd_shortref)::Nothing
    map = sr.map
    while map !== nothing
        # DIVERGES: an empty map string, or one ending in a character of SHORTMAP_SIZE or above, sets no entry in `ends`; the C indexes outside the array.
        if map.len > 0
            last = Int((map.from::Vector{ichar})[map.len])

            if last == CHR_BLANK || last == CHR_DBLANK
                for i in 0:(SHORTMAP_SIZE - 1)
                    if HasClass(d, i, sgml_CH_BLANK)
                        sr.ends[i + 1] = true
                    end
                end
            end
            if last < SHORTMAP_SIZE
                sr.ends[last + 1] = true
            end
        end
        map = map.next
    end
    return nothing
end

# PORT: parser.c process_shortref_declaration
function process_shortref_declaration(p::dtd_parser, decl::ichars)::Bool
    d = p.dtd::dtd

    ok, buf = expand_pentities(p, decl, ZERO_TERM_LEN, MAXDECL)
    ok || return false
    decl = buf

    s, name = itake_name(p, decl)
    s === nothing && return gripe(p, ERC_SYNTAX_ERROR, "Name expected", decl)
    decl = s

    sr = def_shortref(p, name::dtd_symbol)
    if sr.defined
        gripe(p, ERC_REDEFINED, "shortref", name::dtd_symbol)
        return true
    end

    sr.defined = true

    while true
        decl = iskip_layout(d, decl)
        sgml_at(decl, 1) != 0 || break
        s = shortref_add_map(p, decl, sr)
        s === nothing && break
        decl = s
    end
    compile_map(d, sr)

    sgml_at(decl, 1) != 0 && return gripe(p, ERC_SYNTAX_ERROR, "Map expected", decl)

    return true
end

# Find named name.  The name NULL stands for the #empty map

# PORT: parser.c empty as _find_map_empty
const _find_map_empty = Ref{Union{Nothing, dtd_shortref}}(nothing)

# PORT: parser.c find_map
function find_map(d::dtd, name::Union{Nothing, dtd_symbol})::Union{Nothing, dtd_shortref}
    if name === nothing
        empty = _find_map_empty[]
        if empty === nothing
            empty = dtd_shortref()
            empty.name = dtd_add_symbol(d, collect(ichar, "#EMPTY"))
            empty.defined = true
            _find_map_empty[] = empty
        end
        return empty
    end

    sr = d.shortrefs
    while sr !== nothing
        if sr.name === name
            sr.defined || break
            return sr
        end
        sr = sr.next
    end

    return nothing
end

# PORT: parser.c set_map_element
function set_map_element(e::dtd_element, closure::dtd_shortref)::Nothing
    e.map = closure
    return nothing
end

# PORT: parser.c process_usemap_declaration
function process_usemap_declaration(p::dtd_parser, decl::ichars)::Bool
    d = p.dtd::dtd

    ok, buf = expand_pentities(p, decl, ZERO_TERM_LEN, MAXDECL)
    ok || return false
    decl = buf

    s, name = itake_name(p, decl)
    if s === nothing
        s = isee_identifier(d, decl, "#empty")
        s === nothing && return gripe(p, ERC_SYNTAX_ERROR, "map-name expected", decl)
        name = nothing
    end

    decl = s
    found = find_map(d, name)
    # make undefined map
    map = found === nothing ? def_shortref(p, name::dtd_symbol) : found

    if isee_func(d, decl, CF_GRPO) !== nothing    # (
        model, s = make_model(p, decl)
        if model !== nothing
            for_elements_in_model(model, set_map_element, map)
            free_model(model)
            decl = s::ichars
        else
            return false
        end
    else
        s, ename = itake_name(p, decl)
        if s !== nothing
            e = find_element(d, ename::dtd_symbol)
            e.map = map
            decl = s
        elseif p.environments !== nothing
            if !map.defined
                gripe(p, ERC_EXISTENCE, "map", (name::dtd_symbol).name)
            end

            env = p.environments::sgml_environment
            env.map = map
            p.map = env.map
        else
            return gripe(p, ERC_SYNTAX_ERROR, "element-name expected", decl)
        end
    end

    sgml_at(decl, 1) != 0 && return gripe(p, ERC_SYNTAX_ERROR, "Unparsed", decl)

    return true
end

# PORT: parser.c match_map
# `m` and `e` count from 1, so `m >= map->from` is `m >= 1`.
function match_map(d::dtd, map::dtd_map, buf::ocharbuf)::Int
    data = buf.data
    e = buf.size
    from = map.from::Vector{ichar}
    m = map.len

    while m >= 1
        e < 1 && return 0

        mc = Int(from[m])
        if mc == Int(data[e])
            m -= 1
            e -= 1
            continue
        end
        if mc == CHR_DBLANK
            if e > 1 && HasClass(d, Int(data[e]), sgml_CH_WHITE)
                e -= 1
            else
                return 0
            end
        end
        if mc == CHR_BLANK || mc == CHR_DBLANK    # wblank
            while e > 1 && HasClass(d, Int(data[e]), sgml_CH_WHITE)
                e -= 1
            end
            m -= 1
            continue
        end
        return 0
    end

    return buf.size - e
end

# PORT: parser.c match_shortref
function match_shortref(p::dtd_parser)::Bool
    map = (p.map::dtd_shortref).map

    while map !== nothing
        cdata = p.cdata::ocharbuf
        len = match_map(p.dtd::dtd, map, cdata)
        if len != 0
            cdata.size -= len

            if p.cdata_must_be_empty
                blank = true
                for i in 1:cdata.size
                    if ccall(:iswspace, Cint, (Cuint,), cdata.data[i]) == 0
                        blank = false
                        break
                    end
                end
                p.blank_cdata = blank
            end

            matched = map
            oc = p.event_class          # WITH_CLASS(p, EV_SHORTREF, ...)
            p.event_class = EV_SHORTREF
            sgml_cplocation(p.startloc, p.location)
            p.startloc.charpos -= len
            p.startloc.linepos -= len
            if p.startloc.linepos < 0
                p.startloc.line -= 1
                p.startloc.linepos = 0    # not correct!
            end

            process_entity(p, ((matched.to::dtd_symbol).name))    # TBD: optimise
            p.event_class = oc
            return true
        end
        map = map.next
    end

    return false
end

# -- ELEMENTS ----------------------------------------------------------

# PORT: parser.c add_submodel
function add_submodel(m::dtd_model, sub::dtd_model)::Nothing
    d = m.content_group
    if d === nothing
        m.content_group = sub
        return nothing
    end
    while true
        nx = d.next
        nx === nothing && break
        d = nx
    end
    d.next = sub
    return nothing
end

# Walk along the model, calling f(e, closure) for any element found
# in the model.  Used for <!SHORTREF name model>

# PORT: parser.c for_elements_in_model
function for_elements_in_model(m::dtd_model, f::F, closure::T)::Nothing where {F, T}
    if m.type == MT_SEQ || m.type == MT_AND || m.type == MT_OR
        sub = m.content_group
        while sub !== nothing
            for_elements_in_model(sub, f, closure)
            sub = sub.next
        end
    elseif m.type == MT_ELEMENT
        f(m.content_element::dtd_element, closure)
    end
    return nothing
end

# PORT: parser.c free_model
free_model(m::dtd_model)::Nothing = nothing

# PORT: parser.c make_model
function make_model(
    p::dtd_parser, decl::ichars
)::Tuple{Union{Nothing, dtd_model}, Union{Nothing, ichars}}
    m = dtd_model()
    d = p.dtd::dtd

    decl = iskip_layout(d, decl)

    s = isee_identifier(d, decl, "#pcdata")
    if s !== nothing
        m.type = MT_PCDATA
        m.cardinality = MC_ONE         # actually don't care
        return (m, s)
    end

    s, id = itake_name(p, decl)
    if s !== nothing
        m.type = MT_ELEMENT
        m.content_element = find_element(d, id::dtd_symbol)
        decl = s
    else
        s = isee_func(d, decl, CF_GRPO)
        if s === nothing
            gripe(p, ERC_SYNTAX_ERROR, "Name group expected", decl)
            free_model(m)
            return (nothing, nothing)
        end
        decl = s

        while true
            sub, s = make_model(p, decl)
            sub === nothing && return (nothing, nothing)
            decl = s::ichars
            add_submodel(m, sub)

            mt = MT_UNDEF
            if (s = isee_func(d, decl, CF_OR)) !== nothing
                decl = s
                mt = MT_OR
            elseif (s = isee_func(d, decl, CF_SEQ)) !== nothing
                decl = s
                mt = MT_SEQ
            elseif (s = isee_func(d, decl, CF_AND)) !== nothing
                decl = s
                mt = MT_AND
            elseif (s = isee_func(d, decl, CF_GRPC)) !== nothing
                decl = s
                break
            else
                gripe(p, ERC_SYNTAX_ERROR, "Connector ('|', ',' or '&') expected", decl)
                free_model(m)
                return (nothing, nothing)
            end
            decl = iskip_layout(d, decl)

            if m.type != mt
                if m.type == MT_UNDEF
                    m.type = mt
                else
                    gripe(p, ERC_SYNTAX_ERROR, "Different connector types in model", decl)
                    free_model(m)
                    return (nothing, nothing)
                end
            end
        end
    end

    if (s = isee_func(d, decl, CF_OPT)) !== nothing
        decl = s
        m.cardinality = MC_OPT
    elseif (s = isee_func(d, decl, CF_REP)) !== nothing
        decl = s
        m.cardinality = MC_REP
    elseif (s = isee_func(d, decl, CF_PLUS)) !== nothing
        # ROK: watch out for (x) +(y)
        if isee_func(d, iskip_layout(d, s), CF_GRPO) === nothing
            decl = s
            m.cardinality = MC_PLUS
        end
    else
        m.cardinality = MC_ONE
    end

    if m.type == MT_UNDEF              # simplify (e+), etc.
        sub = m.content_group::dtd_model

        @assert sub.next === nothing
        card = -1
        if sub.cardinality == MC_ONE
            card = m.cardinality
        elseif m.cardinality == MC_ONE
            card = sub.cardinality
        else
            m.type = MT_OR
        end

        if card >= 0
            m.type = sub.type
            m.content_group = sub.content_group
            m.content_element = sub.content_element
            m.next = sub.next
            m.cardinality = card
        end
    end

    return (m, iskip_layout(d, decl))
end

# PORT: parser.c process_model
function process_model(p::dtd_parser, e::dtd_edef, decl::ichars)::Union{Nothing, ichars}
    d = p.dtd::dtd

    decl = iskip_layout(d, decl)
    if (s = isee_identifier(d, decl, "empty")) !== nothing
        e.type = C_EMPTY
        return s
    end
    if (s = isee_identifier(d, decl, "cdata")) !== nothing
        e.type = C_CDATA
        return s
    end
    if (s = isee_identifier(d, decl, "rcdata")) !== nothing
        e.type = C_RCDATA
        return s
    end
    if (s = isee_identifier(d, decl, "any")) !== nothing
        e.type = C_ANY
        return s
    end

    e.type = C_PCDATA
    model, rest = make_model(p, decl)
    e.content = model
    model === nothing && return nothing

    return rest
end

# See a name-group separator.  As long as we haven't decided, this can be
# CF_NG.  If we have decided they must all be the same.

# PORT: parser.c ng as _isee_ngsep_ng
const _isee_ngsep_ng = (CF_SEQ, CF_OR, CF_AND)

# PORT: parser.c isee_ngsep
function isee_ngsep(d::dtd, decl::ichars, sep::Int)::Tuple{Union{Nothing, ichars}, Int}
    s = isee_func(d, decl, sep)
    s !== nothing && return (iskip_layout(d, s), sep)
    if sep == CF_NG                    # undecided
        for n in 1:3
            s = isee_func(d, decl, _isee_ngsep_ng[n])
            s !== nothing && return (iskip_layout(d, s), _isee_ngsep_ng[n])
        end
    end
    return (nothing, sep)
end

# PORT: parser.c itake_namegroup
function itake_namegroup(
    p::dtd_parser, decl::ichars
)::Tuple{Union{Nothing, ichars}, Vector{dtd_symbol}}
    names = dtd_symbol[]
    d = p.dtd::dtd

    s = isee_func(d, decl, CF_GRPO)
    if s !== nothing
        ngs = CF_NG

        while true
            if length(names) >= MAXNAMEGROUP
                gripe(p, ERC_REPRESENTATION, "Too many names in name group")
                return (nothing, names)
            end
            rest, name = itake_name(p, s)
            if rest === nothing
                gripe(p, ERC_SYNTAX_ERROR, "Name expected", s)
                return (nothing, names)
            end
            decl = rest
            push!(names, name::dtd_symbol)
            s, ngs = isee_ngsep(d, decl, ngs)
            if s !== nothing
                decl = iskip_layout(d, s)
                continue
            end
            s = isee_func(d, decl, CF_GRPC)
            if s !== nothing
                decl = s
                return (iskip_layout(d, decl), names)
            end
            gripe(p, ERC_SYNTAX_ERROR, "Bad name-group", decl)
            return (nothing, names)
        end
    end

    return (nothing, names)
end

# PORT: parser.c namelist
# DIVERGES: `size` is the length of `list`.
"The names `add_list_element` collects (parser.c)."
mutable struct namelist
    const list::Vector{dtd_symbol}
    const max::Int
    overflow::Bool
end

# PORT: parser.c add_list_element
function add_list_element(e::dtd_element, closure::namelist)::Nothing
    nl = closure

    if length(nl.list) < nl.max
        push!(nl.list, e.name::dtd_symbol)
    else
        nl.overflow = true
    end
    return nothing
end

# PORT: parser.c itake_el_or_model_element_list
function itake_el_or_model_element_list(p::dtd_parser,
    decl::ichars)::Tuple{Union{Nothing, ichars}, Vector{dtd_symbol}}
    d = p.dtd::dtd
    names = dtd_symbol[]

    if isee_func(d, decl, CF_GRPO) !== nothing
        model, s = make_model(p, decl)
        if model !== nothing
            nl = namelist(names, MAXATTELEM, false)
            for_elements_in_model(model, add_list_element, nl)
            free_model(model)

            if nl.overflow
                gripe(p, ERC_REPRESENTATION, "Too many elements in group")
                return (nothing, names)
            end
            return (s, names)
        else
            return (nothing, names)
        end
    else
        s, name = itake_name(p, decl)
        if s === nothing
            gripe(p, ERC_SYNTAX_ERROR, "Name expected", decl)
            return (nothing, names)
        end
        push!(names, name::dtd_symbol)
        return (s, names)
    end
end

# PORT: parser.c add_element_list
# Returns the head of the list, which the C stores through `l`.
function add_element_list(
    l::Union{Nothing, dtd_element_list}, e::dtd_element
)::dtd_element_list
    n = dtd_element_list()
    n.value = e

    l === nothing && return n
    last = l
    while true
        nx = last.next
        nx === nothing && break
        last = nx
    end
    last.next = n
    return l
end

# PORT: parser.c process_element_declaraction
function process_element_declaraction(p::dtd_parser, decl::ichars)::Bool
    d = p.dtd::dtd

    # expand parameter entities
    ok, buf = expand_pentities(p, decl, ZERO_TERM_LEN, MAXDECL)
    ok || return false
    decl = buf

    s, eid = itake_el_or_model_element_list(p, decl)
    s === nothing && return gripe(p, ERC_SYNTAX_ERROR, "Name or name-group expected", decl)
    decl = s
    en = length(eid)
    en == 0 && return true             # 0 elements

    def = new_element_definition(d)
    for i in 1:en
        find_element(d, eid[i])
        element = eid[i].element::dtd_element
        structure = element.structure
        if structure !== nothing
            if structure.type != C_EMPTY
                gripe(p, ERC_SYNTAX_WARNING, "Redefined element", decl)
            end
            free_element_definition(structure)
        end
        element.structure = def
        element.undefined = false
    end
    def.references = en                # for GC

    # omitted tag declarations (opt)
    seeclose = false
    if (s = isee_identifier(d, decl, "-")) !== nothing
        def.omit_close = false
        seeclose = true
    elseif (s = isee_identifier(d, decl, "o")) !== nothing
        def.omit_open = true
        seeclose = true
    end
    if seeclose
        decl = s::ichars
        if (s = isee_identifier(d, decl, "-")) !== nothing
            def.omit_close = false
        elseif (s = isee_identifier(d, decl, "o")) !== nothing
            for i in 1:en
                def.omit_close = true
            end
        else
            return gripe(p, ERC_SYNTAX_ERROR, "Bad omit-tag declaration", decl)
        end

        decl = s
    end

    # content model
    rest = process_model(p, def, decl)
    rest === nothing && return false
    decl = rest

    # in/excluded elements
    if sgml_at(decl, 1) == UInt32('-') || sgml_at(decl, 1) == UInt32('+')
        excluded = sgml_at(decl, 1) == UInt32('-')

        decl = @view decl[2:end]
        s, ng = itake_namegroup(p, decl)
        if s !== nothing
            decl = s

            for i in 1:length(ng)
                element = find_element(d, ng[i])
                if excluded
                    def.excluded = add_element_list(def.excluded, element)
                else
                    def.included = add_element_list(def.included, element)
                end
            end
        else
            return gripe(p, ERC_SYNTAX_ERROR, "Name group expected", decl)
        end
    end

    sgml_at(decl, 1) != 0 &&
        return gripe(p, ERC_SYNTAX_ERROR, "Unexpected end of declaration", decl)

    return true
end

# PORT: parser.c add_name_list
# Returns the head of the list, which the C stores through `nl`.
function add_name_list(nl::Union{Nothing, dtd_name_list}, s::dtd_symbol)::dtd_name_list
    n = dtd_name_list()
    n.value = s

    nl === nothing && return n
    last = nl
    while true
        nx = last.next
        nx === nothing && break
        last = nx
    end
    last.next = n
    return nl
end

# PORT: parser.c set_element_properties
function set_element_properties(e::dtd_element, a::dtd_attr)::Nothing
    if istreq((a.name::dtd_symbol).name, collect(ichar, "xml:space"))
        (a.def == AT_FIXED || a.def == AT_DEFAULT) || return nothing

        if a.type == AT_NAMEOF || a.type == AT_NAME || a.type == AT_NMTOKEN
            e.space_mode = istr_to_space_mode((a.att_def_name::dtd_symbol).name)
        elseif a.type == AT_CDATA
            e.space_mode = istr_to_space_mode(a.att_def_cdata::Vector{ichar})
        end
    end
    return nothing
end

# PORT: parser.c add_attribute
function add_attribute(p::dtd_parser, e::dtd_element, a::dtd_attr)::Nothing
    last = nothing
    l = e.attributes
    while l !== nothing
        attribute = l.attribute::dtd_attr
        if attribute.name === a.name
            gripe(p, ERC_REDEFINED, "attribute", a.name::dtd_symbol)
            return nothing             # first wins according to standard
        end
        last = l
        l = l.next
    end

    n = dtd_attr_list()

    n.attribute = a
    a.references += 1
    if last === nothing
        e.attributes = n
    else
        last.next = n
    end
    set_element_properties(e, a)
    return nothing
end

# PORT: parser.c process_attlist_declaraction
function process_attlist_declaraction(p::dtd_parser, decl::ichars)::Bool
    d = p.dtd::dtd

    # expand parameter entities
    ok, expanded = expand_pentities(p, decl, ZERO_TERM_LEN, MAXDECL)
    ok || return false
    decl = iskip_layout(d, expanded)

    rest, eid = itake_el_or_model_element_list(p, decl)
    rest === nothing && return false
    decl = rest
    en = length(eid)

    # fetch attributes
    while sgml_at(decl, 1) != 0
        at = dtd_attr()
        at.references = REFS_VIRGIN

        # name of attribute
        s, aname = itake_name(p, decl)
        if s === nothing
            free_attribute(at)
            return gripe(p, ERC_SYNTAX_ERROR, "Name expected", decl)
        end
        at.name = aname
        decl = s

        # (name1|name2|...) type
        if (s = isee_func(d, decl, CF_GRPO)) !== nothing
            ngs = CF_NG

            at.type = AT_NAMEOF
            decl = s

            while true
                s, nm = itake_nmtoken(p, decl)
                if s === nothing
                    free_attribute(at)
                    return gripe(p, ERC_SYNTAX_ERROR, "Name expected", decl)
                end
                decl = s
                at.typeex_nameof = add_name_list(at.typeex_nameof, nm::dtd_symbol)
                s, ngs = isee_ngsep(d, decl, ngs)
                if s !== nothing
                    decl = s
                    continue
                end
                if (s = isee_func(d, decl, CF_GRPC)) !== nothing
                    decl = s
                    decl = iskip_layout(d, decl)
                    break
                end
                free_attribute(at)
                return gripe(p, ERC_SYNTAX_ERROR, "Illegal name-group", decl)
            end
        elseif (s = isee_identifier(d, decl, "cdata")) !== nothing
            decl = s
            at.type = AT_CDATA
        elseif (s = isee_identifier(d, decl, "entity")) !== nothing
            decl = s
            at.type = AT_ENTITY
        elseif (s = isee_identifier(d, decl, "entities")) !== nothing
            decl = s
            at.type = AT_ENTITIES
            at.islist = true
        elseif (s = isee_identifier(d, decl, "id")) !== nothing
            decl = s
            at.type = AT_ID
        elseif (s = isee_identifier(d, decl, "idref")) !== nothing
            decl = s
            at.type = AT_IDREF
        elseif (s = isee_identifier(d, decl, "idrefs")) !== nothing
            decl = s
            at.type = AT_IDREFS
            at.islist = true
        elseif (s = isee_identifier(d, decl, "name")) !== nothing
            decl = s
            at.type = AT_NAME
        elseif (s = isee_identifier(d, decl, "names")) !== nothing
            decl = s
            at.type = AT_NAMES
            at.islist = true
        elseif (s = isee_identifier(d, decl, "nmtoken")) !== nothing
            decl = s
            at.type = AT_NMTOKEN
        elseif (s = isee_identifier(d, decl, "nmtokens")) !== nothing
            decl = s
            at.type = AT_NMTOKENS
            at.islist = true
        elseif (s = isee_identifier(d, decl, "number")) !== nothing
            decl = s
            at.type = AT_NUMBER
        elseif (s = isee_identifier(d, decl, "numbers")) !== nothing
            decl = s
            at.type = AT_NUMBERS
            at.islist = true
        elseif (s = isee_identifier(d, decl, "nutoken")) !== nothing
            decl = s
            at.type = AT_NUTOKEN
        elseif (s = isee_identifier(d, decl, "nutokens")) !== nothing
            decl = s
            at.type = AT_NUTOKENS
            at.islist = true
        elseif (s = isee_identifier(d, decl, "notation")) !== nothing
            at.type = AT_NOTATION
            decl = s
            s, ng = itake_namegroup(p, decl)
            if s !== nothing
                decl = s

                for i in 1:length(ng)
                    at.typeex_nameof = add_name_list(at.typeex_nameof, ng[i])
                end
            else
                free_attribute(at)
                return gripe(p, ERC_SYNTAX_ERROR, "name-group expected", decl)
            end
        else
            free_attribute(at)
            return gripe(p, ERC_SYNTAX_ERROR, "Attribute-type expected", decl)
        end

        # Attribute Defaults
        if (s = isee_identifier(d, decl, "#fixed")) !== nothing
            decl = s
            at.def = AT_FIXED
        elseif (s = isee_identifier(d, decl, "#required")) !== nothing
            decl = s
            at.def = AT_REQUIRED
        elseif (s = isee_identifier(d, decl, "#current")) !== nothing
            decl = s
            at.def = AT_CURRENT
        elseif (s = isee_identifier(d, decl, "#conref")) !== nothing
            decl = s
            at.def = AT_CONREF
        elseif (s = isee_identifier(d, decl, "#implied")) !== nothing
            decl = s
            at.def = AT_IMPLIED
        else                           # real default
            at.def = AT_DEFAULT
        end

        if at.def == AT_DEFAULT || at.def == AT_FIXED
            stop, start, len = itake_string(d, decl)
            if stop === nothing
                stop, buf = itake_nmtoken_chars(p, decl, MAXSTRINGLEN)
                if stop !== nothing
                    start = buf
                    len = istrlen(buf::Vector{ichar})
                end
            end
            stop === nothing &&
                return gripe(p, ERC_SYNTAX_ERROR, "Bad attribute default", decl)
            value = start::ichars

            # Note: itake_name(), etc. work on nul-terminated strings. The result of
            # itake_string() is a pointer in a nul-terminated string and these
            # functions will stop scanning at the quote anyway, so we can use the
            # length of the parsed data to verify we parsed all of it.

            if at.type == AT_CDATA
                at.att_def_cdata = istrndup(value, len)
            elseif at.type == AT_ENTITY || at.type == AT_NOTATION || at.type == AT_NAME
                s, nm = itake_name(p, value)
                (s === nothing || length(value) - length(s) != len) &&
                    return gripe(p, ERC_DOMAIN, "name", decl)
                at.att_def_name = nm
            elseif at.type == AT_NMTOKEN || at.type == AT_NAMEOF
                s, nm = itake_nmtoken(p, value)
                (s === nothing || length(value) - length(s) != len) &&
                    return gripe(p, ERC_DOMAIN, "nmtoken", decl)
                at.att_def_name = nm
            elseif at.type == AT_NUTOKEN
                s, nm = itake_nutoken(p, value)
                (s === nothing || length(value) - length(s) != len) &&
                    return gripe(p, ERC_DOMAIN, "nutoken", decl)
                at.att_def_name = nm
            elseif at.type == AT_NUMBER
                s = itake_number(p, value, at)
                (s === nothing || length(value) - length(s) != len) &&
                    return gripe(p, ERC_DOMAIN, "number", decl)
            elseif at.type == AT_NAMES || at.type == AT_ENTITIES || at.type == AT_IDREFS ||
                at.type == AT_NMTOKENS || at.type == AT_NUMBERS || at.type == AT_NUTOKENS
                # The list default is copied from the parsed value `start` for a quoted and for an unquoted default alike.
                at.att_def_list = istrndup(value, len)
            else
                free_attribute(at)
                return gripe(p, ERC_REPRESENTATION, "No default for type")
            end

            decl = stop
        end

        # add to list
        at.references = 1                  # keep while adding
        for i in 1:en
            e = def_element(d, eid[i])

            add_attribute(p, e, at)
        end
        free_attribute(at)                 # frees if no element uses it
    end

    return true
end

# ── tags, attributes, declarations (2675-3994) ────

# PORT: parser.c in_or_excluded
function in_or_excluded(
    env::Union{Nothing, sgml_environment}, e::dtd_element_ref
)::Int
    while env !== nothing
        def = (env.element::dtd_element).structure
        if def !== nothing
            el = def.excluded
            while el !== nothing
                el.value === e && return IE_EXCLUDED
                el = el.next
            end
            el = def.included
            while el !== nothing
                el.value === e && return IE_INCLUDED
                el = el.next
            end
        end
        env = env.parent
    end
    return IE_NORMAL
end

# PORT: parser.c complete
function complete(env::sgml_environment)::Bool
    element = env.element::dtd_element
    def = element.structure
    if def !== nothing && !element.undefined && def.type != C_ANY
        same_state(def.final_state, env.state) || return false
    end
    return true
end

# PORT: parser.c validate_completeness
function validate_completeness(p::dtd_parser{C}, env::sgml_environment)::Nothing where {C}
    if !complete(env)
        name = ((env.element::dtd_element).name::dtd_symbol).name
        buf = ichar[UInt32(c) for c in "Incomplete element: <"]
        append!(buf, @view name[1:istrlen(name)])
        push!(buf, UInt32('>'))
        # swprintf() into wchar_t buf[MAXNMLEN+50]: at most MAXNMLEN+48 characters are kept
        length(buf) > MAXNMLEN + 48 && resize!(buf, MAXNMLEN + 48)
        gripe(p, ERC_VALIDATE, buf)     # TBD: expected
    end
    return nothing
end

# PORT: parser.c push_element
function push_element(
    p::dtd_parser{C}, e::dtd_element_ref, callback::Bool
)::Union{Nothing, sgml_environment} where {C}
    if e isa dtd_element                    # e != CDATA_ELEMENT
        env = sgml_environment()

        emit_cdata(p, false)

        d = p.dtd::dtd
        env.element = e
        env.state = make_state_engine(e)
        outer = p.environments
        env.space_mode = outer !== nothing ? outer.space_mode : d.space_mode
        env.parent = outer
        if outer !== nothing
            env.ns_parent = outer.xmlns !== nothing ? outer : outer.ns_parent
        end
        p.environments = env

        if d.shorttag
            env.saved_waiting_for_net = p.waiting_for_net

            if p.event_class == EV_SHORTTAG
                p.waiting_for_net = true
                env.wants_net = true
            else
                env.wants_net = false
                def = e.structure
                if def !== nothing && !def.omit_close
                    p.waiting_for_net = false
                end
            end
        end

        if e.map !== nothing
            env.map = e.map
            p.map = e.map
        elseif env.parent !== nothing
            env.map = (env.parent::sgml_environment).map
            p.map = env.map
        end

        p.first = true
        closure = p.closure
        if callback && p.on_begin_element && closure !== nothing
            atts = sgml_attribute[]
            init_attribute_list(atts)
            if (p.flags & SGML_PARSER_NODEFS) == 0
                add_default_attributes(p, e, atts)
            end

            sgml_on_begin_element(closure, p, e, atts)
            clear_attribute_list(atts)
        end

        def = e.structure
        if def !== nothing
            if def.type == C_CDATA || def.type == C_RCDATA
                p.state = def.type == C_CDATA ? S_CDATA : S_RCDATA
                p.cdata_state = p.state
                name = (e.name::dtd_symbol).name
                p.etag = name
                p.etaglen = istrlen(name)
                sgml_cplocation(p.startcdata, p.location)
            else
                p.cdata_state = S_PCDATA
            end
        end
    end

    return p.environments
end

# PORT: parser.c free_environment
free_environment(env::sgml_environment)::Nothing =
    env.xmlns === nothing ? nothing : xmlns_free(env.xmlns)

#=
Pop the stack, closing all environments until `to'. The close was initiated by pushing the element `e0'.
=#
# PORT: parser.c pop_to
function pop_to(
    p::dtd_parser{C}, to::sgml_environment, e0::Union{Nothing, dtd_element_ref}
)::Bool where {C}
    env = p.environments
    while env !== to
        env = env::sgml_environment
        e = env.element::dtd_element

        validate_completeness(p, env)
        parent = env.parent

        def = e.structure
        if def !== nothing && !def.omit_close
            gripe(p, ERC_OMITTED_CLOSE, (e.name::dtd_symbol).name)
        end

        e0 !== CDATA_ELEMENT && emit_cdata(p, true)

        p.first = false
        p.environments = env
        if (p.dtd::dtd).shorttag
            p.waiting_for_net = env.saved_waiting_for_net
        end

        oc = p.event_class          # WITH_CLASS(p, EV_OMITTED, ...)
        p.event_class = EV_OMITTED
        closure = p.closure
        if p.on_end_element && closure !== nothing
            sgml_on_end_element(closure, p, e)
        end
        p.event_class = oc
        free_environment(env)
        env = parent
    end
    p.environments = to
    p.map = to.map

    return true
end

# PORT: parser.c allow_for
function allow_for(in_::dtd_element, e::dtd_element_ref)::Nothing
    def = in_.structure::dtd_edef

    if def.type == C_EMPTY
        def.type = C_PCDATA
        content = dtd_model()
        content.type = MT_OR
        content.cardinality = MC_REP
        def.content = content
    end
    content = def.content::dtd_model
    @assert content.type == MT_OR

    g = content.content_group

    if e === CDATA_ELEMENT
        while g !== nothing
            g.type == MT_PCDATA && return nothing
            g = g.next
        end
        m = dtd_model()
        m.type = MT_PCDATA
        m.cardinality = MC_ONE          # ignored
        add_submodel(content, m)
    else
        while g !== nothing
            g.type == MT_ELEMENT && g.content_element === e && return nothing
            g = g.next
        end
        m = dtd_model()
        m.type = MT_ELEMENT
        m.cardinality = MC_ONE          # ignored
        m.content_element = e
        add_submodel(content, m)
    end
    return nothing
end

# ORIGINAL: the loop of open_element's omitted opens (parser.c), a function so that no closure assigns its environment
"Opens the first `olen` elements of `oe` below `env`; the innermost environment."
function _open_omitted_path(
    p::dtd_parser, env::sgml_environment, oe::Vector{dtd_element}, olen::Int
)::sgml_environment
    for i in 1:olen
        env.state = make_dtd_transition(env.state, oe[i])
        env = push_element(p, oe[i], true)::sgml_environment
    end
    return env
end

# PORT: parser.c open_element
function open_element(p::dtd_parser{C}, e::dtd_element_ref, warn::Bool)::Bool where {C}
    d = p.dtd::dtd
    outer = p.enforce_outer_element
    if p.environments === nothing && outer !== nothing
        f = outer.element

        if f !== nothing && f !== e
            fdef = f.structure
            if fdef === nothing || !fdef.omit_open
                gripe(p, ERC_OMITTED_OPEN, (f.name::dtd_symbol).name)
            end

            oc = p.event_class          # WITH_CLASS(p, EV_OMITTED, ...)
            p.event_class = EV_OMITTED
            open_element(p, f, true)
            closure = p.closure
            if p.on_begin_element && closure !== nothing
                atts = sgml_attribute[]
                init_attribute_list(atts)
                if (p.flags & SGML_PARSER_NODEFS) == 0
                    add_default_attributes(p, f, atts)
                end

                sgml_on_begin_element(closure, p, f, atts)
                clear_attribute_list(atts)
            end
            p.event_class = oc
        end
    end

    # no DTD available yet
    if p.environments === nothing && d.doctype === nothing && e isa dtd_element
        ename = (e.name::dtd_symbol).name
        file = find_in_catalogue(
            CAT_DOCTYPE, ename, nothing, nothing, IS_XML_DIALECT(d.dialect)
        )

        if file !== nothing && !is_url(file)
            clone = clone_dtd_parser(p)

            gripe(p, ERC_NO_DOCTYPE, ename, file)

            if load_dtd_from_file(clone, file)
                d.doctype = istrdup(ename)
            else
                gripe(p, ERC_EXISTENCE, "file", file)
            end

            free_dtd_parser(clone)
        end
    end

    env = p.environments
    if env !== nothing
        element = env.element::dtd_element

        if element.undefined
            allow_for(element, e)       # <!ELEMENT x - - (model) +(y)>
            push_element(p, e, false)
            return true
        end

        edef = element.structure
        if edef !== nothing && edef.type == C_ANY
            if e isa dtd_element && e.undefined
                gripe(p, ERC_EXISTENCE, "Element", (e.name::dtd_symbol).name)
            end
            push_element(p, e, false)
            return true
        end

        ie = in_or_excluded(env, e)
        if ie == IE_INCLUDED
            push_element(p, e, false)
            return true
        end
        if ie == IE_EXCLUDED && warn
            gripe(p, ERC_NOT_ALLOWED, ((e::dtd_element).name::dtd_symbol).name)
        end
        # IE_EXCLUDED falls through into IE_NORMAL
        while env !== nothing
            new_ = make_dtd_transition(env.state, e)
            if new_ !== nothing
                env.state = new_
                pop_to(p, env, e)
                push_element(p, e, false)
                return true
            else
                oe = dtd_element[]      # omitted open
                olen = find_omitted_path(env.state, e, oe)

                if olen > 0
                    pop_to(p, env, e)
                    outer_env::sgml_environment = env
                    oc = p.event_class          # WITH_CLASS(p, EV_OMITTED, ...)
                    p.event_class = EV_OMITTED
                    cur = _open_omitted_path(p, outer_env, oe, olen)
                    p.event_class = oc
                    cur.state = make_dtd_transition(cur.state, e)
                    push_element(p, e, false)
                    return true
                end
            end

            edef2 = (env.element::dtd_element).structure
            (edef2 === nothing || !edef2.omit_close) && break
            env = env.parent
        end

        if warn
            if e === CDATA_ELEMENT
                gripe(p, ERC_VALIDATE, "#PCDATA not allowed here")
            elseif (e::dtd_element).undefined
                gripe(p, ERC_EXISTENCE, "Element", ((e::dtd_element).name::dtd_symbol).name)
            else
                gripe(p, ERC_NOT_ALLOWED, ((e::dtd_element).name::dtd_symbol).name)
            end
        end
    end

    if warn
        push_element(p, e, false)
        return true
    else
        return false
    end
end

# PORT: parser.c close_element
function close_element(p::dtd_parser{C}, e::dtd_element, conref::Bool)::Bool where {C}
    env = p.environments
    while env !== nothing
        if env.element === e            # element is open
            cur = p.environments::sgml_environment
            while true
                ce = cur.element::dtd_element

                if !(conref && cur === p.environments)
                    validate_completeness(p, cur)
                end
                parent = cur.parent

                p.first = false
                closure = p.closure
                if p.on_end_element && closure !== nothing
                    sgml_on_end_element(closure, p, ce)
                end
                free_environment(cur)
                p.environments = parent

                if ce === e             # closing current element
                    p.map = parent !== nothing ? parent.map : nothing
                    return true
                else                    # omitted close
                    cdef = ce.structure
                    if cdef !== nothing && !cdef.omit_close
                        gripe(p, ERC_OMITTED_CLOSE, (ce.name::dtd_symbol).name)
                    end
                end
                cur = parent::sgml_environment
            end
        end
        env = env.parent
    end

    return gripe(p, ERC_NOT_OPEN, (e.name::dtd_symbol).name)
end

# PORT: parser.c close_current_element
function close_current_element(p::dtd_parser{C})::Bool where {C}
    env = p.environments
    if env !== nothing
        e = env.element::dtd_element

        emit_cdata(p, true)
        return close_element(p, e, false)
    end

    return gripe(p, ERC_SYNTAX_ERROR, "No element to close", "")
end

#=
Get the value for an attribute. If the attribute is quoted:
  * If CDATA, map all blank to space characters, then expand entities
  * If !CDATA expand all entities, canonicalise white space by deleting leading and trailing space and
    squishing multiple space characters to a single (lower for us) case.
itake_string() reads quoted values (and skips layout including comments), itake_unquoted() unquoted ones.
=#
# PORT: parser.c get_attribute_value
function get_attribute_value(
    p::dtd_parser{C}, decl::ichars, att::sgml_attribute
)::Union{Nothing, ichars} where {C}
    d_ = p.dtd::dtd
    token = YET_EMPTY

    att.value_textW = nothing           # UCS text
    att.value_number = 0
    att.flags = 0x00000000

    definition = att.definition::dtd_attr
    end_, start, len = itake_string(d_, decl)

    local buf::Vector{ichar}
    if end_ !== nothing
        out = new_ocharbuf(p.max_memory)
        expand_entities(p, start::ichars, len::Int, out)

        if definition.type == AT_CDATA
            malloc_ocharbuf(out)

            att.value_number = out.size
            att.value_textW = istrndup(out.data, out.size)

            return end_
        else
            buf = out.data[1:out.size]

            # canonicalise blanks
            s = 1
            c = Int(sgml_at(buf, s))
            s += 1
            while c != 0 && HasClass(d_, c, sgml_CH_BLANK)
                c = Int(sgml_at(buf, s))
                s += 1
            end
            d = 1                       # write index, never ahead of the read index
            while c != 0
                token |= if HasClass(d_, c, sgml_CH_DIGIT)
                    DIG_FIRST
                elseif HasClass(d_, c, sgml_CH_NAME)
                    NAM_FIRST
                else
                    ANY_OTHER
                end     # oops!
                if d != 1
                    buf[d] = ichar(' ')
                    d += 1
                end
                fold = !d_.att_case_sensitive
                buf[d] = fold ? _sgml_towlower(c % UInt32) : c % UInt32
                d += 1
                while true
                    c = Int(sgml_at(buf, s))
                    s += 1
                    (c != 0 && !HasClass(d_, c, sgml_CH_BLANK)) || break
                    token |= if HasClass(d_, c, sgml_CH_DIGIT)
                        0
                    elseif HasClass(d_, c, sgml_CH_NAME)
                        NAM_LATER
                    else
                        ANY_OTHER
                    end   # oops!
                    buf[d] = fold ? _sgml_towlower(c % UInt32) : c % UInt32
                    d += 1
                end
                while c != 0 && HasClass(d_, c, sgml_CH_BLANK)
                    c = Int(sgml_at(buf, s))
                    s += 1
                end
            end
            resize!(buf, d - 1)         # *d = '\0'
        end
    else
        end_, taken = itake_unquoted(p, decl, MAXSTRINGLEN)
        end_ === nothing && return nothing
        buf = taken::Vector{ichar}

        s = 1
        c = Int(sgml_at(buf, s))
        s += 1
        if c != 0
            token |= if HasClass(d_, c, sgml_CH_DIGIT)
                DIG_FIRST
            elseif HasClass(d_, c, sgml_CH_NAME)
                NAM_FIRST
            else
                ANY_OTHER
            end           # oops!
            while true
                c = Int(sgml_at(buf, s))
                s += 1
                c != 0 || break
                token |= if HasClass(d_, c, sgml_CH_DIGIT)
                    0
                elseif HasClass(d_, c, sgml_CH_NAME)
                    NAM_LATER
                else
                    ANY_OTHER
                end       # oops!
            end
        end
        if token == YET_EMPTY || (token & ANY_OTHER) != 0
            gripe(p, ERC_SYNTAX_WARNING, "Attribute value requires quotes", buf)
        end
        if !d_.att_case_sensitive && definition.type != AT_CDATA
            istrlower(buf)
        end
    end

    type = definition.type
    if type == AT_NUMBER                # number
        if token != DIG_FIRST
            gripe(p, ERC_SYNTAX_WARNING, "NUMBER expected", decl)
        elseif d_.number_mode == NU_INTEGER
            number = istrtol(buf)
            number === nothing || (att.value_number = number)
        else
            att.value_textW = istrdup(buf)
            att.value_number = istrlen(buf)
        end
        return end_
    elseif type == AT_CDATA             # CDATA attribute
        att.value_textW = istrdup(buf)
        att.value_number = istrlen(buf)
        return end_
    elseif type == AT_ID || type == AT_IDREF || type == AT_NAME || type == AT_NOTATION
        if token == YET_EMPTY || (token & (DIG_FIRST | ANY_OTHER)) != 0
            gripe(p, ERC_SYNTAX_WARNING, "NAME expected", decl)
        end
    elseif type == AT_NAMEOF || type == AT_NMTOKEN     # one of these names, name-token
        if token == YET_EMPTY || (token & ANY_OTHER) != 0
            gripe(p, ERC_SYNTAX_WARNING, "NMTOKEN expected", decl)
        end
        if definition.type == AT_NAMEOF
            passed = false              # the C's `goto passed`
            nl = definition.typeex_nameof
            while nl !== nothing
                name = (nl.value::dtd_symbol).name
                if d_.att_case_preserving
                    passed = istrcaseeq(name, buf)
                else
                    passed = istreq(name, buf)
                end
                passed && break
                nl = nl.next
            end
            passed || gripe(p, ERC_SYNTAX_WARNING, "unexpected value", decl)
        end
    elseif type == AT_NUTOKEN           # number token
        if (token & (NAM_FIRST | ANY_OTHER)) != 0
            gripe(p, ERC_SYNTAX_WARNING, "NUTOKEN expected", decl)
        end
    elseif type == AT_ENTITY            # entity-name
        if token == YET_EMPTY || (token & (DIG_FIRST | ANY_OTHER)) != 0
            gripe(p, ERC_SYNTAX_WARNING, "entity NAME expected", decl)
        end
    elseif type == AT_NAMES || type == AT_IDREFS       # list of names / identifier references
        if token == YET_EMPTY || (token & (DIG_FIRST | ANY_OTHER)) != 0
            gripe(p, ERC_SYNTAX_WARNING, "NAMES expected", decl)
        end
    elseif type == AT_ENTITIES          # entity-name list
        if token == YET_EMPTY || (token & (DIG_FIRST | ANY_OTHER)) != 0
            gripe(p, ERC_SYNTAX_WARNING, "entity NAMES expected", decl)
        end
    elseif type == AT_NMTOKENS          # name-token list
        if token == YET_EMPTY || (token & ANY_OTHER) != 0
            gripe(p, ERC_SYNTAX_WARNING, "NMTOKENS expected", decl)
        end
    elseif type == AT_NUMBERS           # number list
        if token != DIG_FIRST
            gripe(p, ERC_SYNTAX_WARNING, "NUMBERS expected", decl)
        end
    elseif type == AT_NUTOKENS
        if (token & (NAM_FIRST | ANY_OTHER)) != 0
            gripe(p, ERC_SYNTAX_WARNING, "NUTOKENS expected", decl)
        end
    else
        @assert false
        return nothing
    end

    # passed:
    att.value_textW = istrdup(buf)      # TBD: more validation
    att.value_number = istrlen(buf)

    return end_
end

# PORT: parser.c process_attributes
function process_attributes(p::dtd_parser{C}, e::dtd_element, decl::Union{Nothing, ichars},
    atts::Vector{sgml_attribute})::Union{Nothing, ichars} where {C}
    d = p.dtd::dtd

    decl = iskip_layout(d, decl::ichars)
    while decl !== nothing && sgml_at(decl, 1) != 0
        s, id = itake_nmtoken(p, decl)
        s === nothing && return decl
        nm = id::dtd_symbol
        decl = s

        s = isee_func(d, decl, CF_VI)
        if s !== nothing                # name=
            if !HasClass(d, Int(sgml_at(nm.name, 1)), sgml_CH_NMSTART)
                gripe(p, ERC_SYNTAX_WARNING, "Illegal start of attribute-name", decl)
            end

            decl = s
            a = find_attribute(e, nm)
            if a === nothing
                a = dtd_attr()
                a.name = nm
                a.type = AT_CDATA
                a.def = AT_IMPLIED
                add_attribute(p, e, a)

                if !e.undefined &&
                    !(
                        IS_XML_DIALECT(d.dialect) &&
                        (
                            istreq(_sgml_codes("xmlns"), nm.name) ||
                            istrprefix(_sgml_codes("xmlns:"), nm.name)
                        )
                    ) &&
                    !(
                        IS_HTML5_DIALECT(d.dialect) &&
                        istrprefix(_sgml_codes("data-"), nm.name)
                    )
                    gripe(p, ERC_NO_ATTRIBUTE, (e.name::dtd_symbol).name, nm.name)
                end
            end
            ap = new_attribute(atts)
            ap.definition = a
            decl = get_attribute_value(p, decl, ap)
            decl !== nothing && continue
            pop!(atts)                  # atts->count--
        elseif e.structure !== nothing  # value shorthand
            found = false               # the C's `goto next`
            al = e.attributes
            while al !== nothing && !found
                a2 = al.attribute::dtd_attr

                if a2.type == AT_NAMEOF || a2.type == AT_NOTATION
                    nl = a2.typeex_nameof
                    while nl !== nothing
                        if nl.value === nm
                            if IS_XML_DIALECT(d.dialect)
                                gripe(
                                    p,
                                    ERC_SYNTAX_WARNING,
                                    "Value short-hand in XML mode",
                                    decl
                                )
                            end
                            ap = new_attribute(atts)
                            ap.flags = 0x00000000
                            ap.definition = a2
                            ap.value_textW = istrdup(nm.name)
                            ap.value_number = istrlen(nm.name)
                            found = true
                            break
                        end
                        nl = nl.next
                    end
                end
                al = al.next
            end
            found && continue
            gripe(p, ERC_NO_ATTRIBUTE_VALUE, (e.name::dtd_symbol).name, nm.name)
            decl = s                    # s is NULL here: the loop ends and NULL is returned
        else
            gripe(p, ERC_SYNTAX_ERROR, "Bad attribute", decl)
            decl = s
        end
    end

    return decl
end

# PORT: parser.c add_default_attributes
function add_default_attributes(
    p::dtd_parser{C}, e::dtd_element_ref, atts::Vector{sgml_attribute}
)::Bool where {C}
    e === CDATA_ELEMENT && return true

    al = e.attributes
    while al !== nothing
        a = al.attribute::dtd_attr
        al = al.next

        # AT_REQUIRED (TBD: check if present), AT_CURRENT (TBD: register in DTD and reuse), AT_CONREF and
        # AT_IMPLIED add nothing
        (a.def == AT_FIXED || a.def == AT_DEFAULT) || continue

        present = false
        for ap in atts
            if ap.definition === a
                present = true
                break
            end
        end
        present && continue

        ap = new_attribute(atts)
        ap.definition = a
        ap.value_textW = nothing
        ap.value_number = 0
        ap.flags = SGML_AT_DEFAULT

        if a.type == AT_CDATA
            text = a.att_def_cdata::Vector{ichar}
            ap.value_textW = text
            ap.value_number = istrlen(text)
        elseif a.type == AT_NUMBER
            if (p.dtd::dtd).number_mode == NU_TOKEN
                text = (a.att_def_name::dtd_symbol).name
                ap.value_textW = text
                ap.value_number = istrlen(text)
            else
                ap.value_number = a.att_def_number
            end
        else
            text =
                a.islist ? a.att_def_list::Vector{ichar} : (a.att_def_name::dtd_symbol).name
            ap.value_textW = text
            ap.value_number = istrlen(text)
        end
    end

    return true
end

# PORT: parser.c free_attribute_values
free_attribute_values(atts::Vector{sgml_attribute})::Nothing = nothing

# PORT: parser.c clear_attribute_list
clear_attribute_list(atts::Vector{sgml_attribute})::Nothing = (empty!(atts); nothing)

# PORT: parser.c init_attribute_list
init_attribute_list(atts::Vector{sgml_attribute})::Nothing = (empty!(atts); nothing)

# PORT: parser.c new_attribute
function new_attribute(atts::Vector{sgml_attribute})::sgml_attribute
    a = sgml_attribute()
    push!(atts, a)
    return a
end

# PORT: parser.c process_begin_element
function process_begin_element(p::dtd_parser{C}, decl::ichars)::Bool where {C}
    d = p.dtd::dtd

    s, id = itake_name(p, decl)
    if s !== nothing
        atts = sgml_attribute[]
        e = find_element(d, id::dtd_symbol)
        empty = false
        conref = false
        rc = true

        if e.structure === nothing
            e.undefined = true
            def_element(d, id::dtd_symbol)
            def = e.structure::dtd_edef
            def.type = C_EMPTY
        end

        open_element(p, e, true)

        decl = s
        init_attribute_list(atts)
        s = process_attributes(p, e, decl, atts)
        if s !== nothing
            decl = s
        end

        if IS_XML_DIALECT(d.dialect)
            s = isee_func(d, decl, CF_ETAGO2)
            if s !== nothing
                empty = true            # XML <tag/>
                decl = s
            end
            if d.dialect == DL_XMLNS
                update_xmlns(p, e, atts)
            end
            update_space_mode(p, e, atts)
        else                            # SGML, HTML
            s = isee_func(d, decl, CF_ETAGO2)
            if s !== nothing
                if !IS_HTML_DIALECT(d.dialect)
                    gripe(p, ERC_SYNTAX_WARNING, "Empty tag (<../>) in SGML mode", decl)
                end

                empty = true            # HTML5 <tag/>
                decl = s
            end

            for a in atts
                if (a.definition::dtd_attr).def == AT_CONREF
                    empty = true
                    conref = true
                end
            end
        end
        if sgml_at(decl, 1) != 0
            gripe(p, ERC_SYNTAX_ERROR, "Bad attribute list", decl)
        end

        if (p.flags & SGML_PARSER_NODEFS) == 0
            add_default_attributes(p, e, atts)
        end

        edef = e.structure
        if empty || (
            IS_SGML_DIALECT(d.dialect) && edef !== nothing && edef.type == C_EMPTY &&
            !e.undefined
        )
            p.empty_element = e
        else
            p.empty_element = nothing
        end

        closure = p.closure
        if p.on_begin_element && closure !== nothing
            rc = sgml_on_begin_element(closure, p, e, atts)::Bool
        end

        clear_attribute_list(atts)

        if p.empty_element !== nothing
            p.empty_element = nothing
            close_element(p, e, conref)
            if conref                   # might be S_CDATA due to declared content
                p.state = S_PCDATA
                p.cdata_state = S_PCDATA
            end
        end

        return rc
    end

    return gripe(p, ERC_SYNTAX_ERROR, "Bad open-element tag", decl)
end

# PORT: parser.c process_end_element
function process_end_element(p::dtd_parser{C}, decl::ichars)::Bool where {C}
    d = p.dtd::dtd

    emit_cdata(p, true)
    s, id = itake_name(p, decl)
    if s !== nothing && sgml_at(s, 1) == 0
        return close_element(p, find_element(d, id::dtd_symbol), false)
    end

    if d.shorttag && sgml_at(decl, 1) == 0     # </>: close current element
        return close_current_element(p)
    end

    return gripe(p, ERC_SYNTAX_ERROR, "Bad close-element tag", decl)
end

#=
We've seen a / of a shorttag element. Close this one.
=#
# PORT: parser.c process_net
function process_net(p::dtd_parser{C})::Bool where {C}
    prepare_cdata(p)
    env = p.environments
    while env !== nothing
        if env.wants_net
            pop_to(p, env, nothing)     # close parents
            validate_completeness(p, env)
            parent = env.parent

            emit_cdata(p, true)
            p.first = false

            closure = p.closure
            if p.on_end_element && closure !== nothing
                element = env.element::dtd_element
                oc = p.event_class          # WITH_CLASS(p, EV_SHORTTAG, ...)
                p.event_class = EV_SHORTTAG
                sgml_on_end_element(closure, p, element)
                p.event_class = oc
            end

            free_environment(env)
            p.environments = parent
            p.map = parent !== nothing ? parent.map : nothing

            return true
        end
        env = env.parent
    end

    return false
end

# <!DOCTYPE ...>
# `decl0` is the declaration from its `!` on; `decl` and every "rest" derived from it are suffixes of `decl0`.
# PORT: parser.c process_doctype
function process_doctype(p::dtd_parser{C}, decl::ichars, decl0::ichars)::Bool where {C}
    d = p.dtd::dtd
    et = nothing

    s, taken = itake_name(p, decl)
    s === nothing && return gripe(p, ERC_SYNTAX_ERROR, "Name expected", decl)
    id = taken::dtd_symbol
    decl = s

    to_local = false                    # the C's `goto local`: <!DOCTYPE type [ ...
    s = isee_identifier(d, decl, "system")
    if s !== nothing
        et = dtd_entity()
        et.type = ET_SYSTEM
        decl = s
    else
        s = isee_identifier(d, decl, "public")
        if s !== nothing
            et = dtd_entity()
            et.type = ET_PUBLIC
            decl = s
        elseif isee_func(d, decl, CF_DSO) !== nothing
            to_local = true
        end
    end

    if !to_local
        if et !== nothing
            et.name = id
            et.catalog_location = CAT_DOCTYPE
            s = process_entity_value_declaration(p, decl, et)
            s === nothing && return false
            decl = s
        end

        if d.doctype === nothing        # i.e. anonymous DTD
            doctype = istrdup(id.name)  # Fill it
            d.doctype = doctype
            if et !== nothing
                file, catalog = entity_file_ex(d, et)
                if file !== nothing &&
                    !(catalog || d.system_entities || baseurl(p) !== nothing)
                    gripe(p, ERC_ET_SYSTEM, file)   # only for documents from files
                    file = nothing
                    free_entity_list(et)
                    et = nothing
                    to_local = true                 # goto local
                end
            else
                file = istrdup(
                    find_in_catalogue(CAT_DOCTYPE, doctype, nothing, nothing,
                        IS_XML_DIALECT(d.dialect))
                )
            end

            if to_local
                nothing
            elseif file === nothing
                gripe(p, ERC_EXISTENCE, "DTD", doctype)
            elseif !is_url(file)
                clone = clone_dtd_parser(p)

                if !load_dtd_from_file(clone, file)
                    gripe(p, ERC_EXISTENCE, "file", file)
                end
                free_dtd_parser(clone)
            end
        end

        et !== nothing && free_entity_list(et)
    end

    # local:
    s = isee_func(d, decl, CF_DSO)      # [...]
    if s !== nothing
        grouplevel = 1
        oldmode = p.dmode
        oldstate = p.state
        olddecode = p.utf8_decode
        saved_ibuf = p.buffer

        oldloc = locbuf()
        push_location(p, oldloc)
        # try to find start-location. fails if there is comment before the []!
        sgml_cplocation(p.location, p.startloc)
        inc_location(p.location, Int('<'))
        for q in 1:(length(decl0) - length(s))
            inc_location(p.location, Int(sgml_at(decl0, q)))
        end
        p.dmode = DM_DTD
        p.state = S_PCDATA
        p.buffer = new_icharbuf(p.max_memory)
        p.utf8_decode = false
        p.internal_subset += 1
        d.internal_subset = true

        i = 1
        while sgml_at(s, i) != 0
            rest = @view s[i:end]
            if isee_func(d, rest, CF_LIT) !== nothing ||      # skip quoted strings
                isee_func(d, rest, CF_LITA) !== nothing
                q = sgml_at(s, i)

                putchar_dtd_parser(p, Int(sgml_at(s, i)))     # pass open quote
                i += 1

                while sgml_at(s, i) != 0 && sgml_at(s, i) != q
                    putchar_dtd_parser(p, Int(sgml_at(s, i)))
                    i += 1
                end

                if sgml_at(s, i) == q                         # pass closing quote
                    putchar_dtd_parser(p, Int(sgml_at(s, i)))
                end
                # DIVERGES: an unterminated literal ends the scan at the terminator; nothing is read past it.
                sgml_at(s, i) == 0 && break
                i += 1
                continue
            end

            if isee_func(d, rest, CF_DSO) !== nothing
                grouplevel += 1
            elseif isee_func(d, rest, CF_DSC) !== nothing
                grouplevel -= 1
                grouplevel == 0 && break
            end
            putchar_dtd_parser(p, Int(sgml_at(s, i)))
            i += 1
        end
        (p.dtd::dtd).implicit = false
        p.internal_subset -= 1

        p.state = oldstate
        p.dmode = oldmode
        p.utf8_decode = olddecode
        p.buffer = saved_ibuf
        pop_location(p, oldloc)
    end

    p.enforce_outer_element = id        # make this the outer element

    return true
end

# PORT: parser.c init_decoding
function init_decoding(p::dtd_parser{C})::Nothing where {C}
    d = p.dtd::dtd

    decode = d.encoding == SGML_ENC_UTF8 && p.encoded

    if p.utf8_decode != decode
        p.utf8_decode = decode
    end
    return nothing
end

# strcasecmp() with C locale
# PORT: parser.c posix_strcasecmp
function posix_strcasecmp(s1::String, s2::String)::Int
    a = codeunits(s1)
    b = codeunits(s2)
    i = 1
    while i <= length(a) && i <= length(b) && a[i] != 0x00 && b[i] != 0x00
        c1 = Int(a[i])
        c2 = Int(b[i])

        if c1 >= Int('A') && c1 <= Int('Z')
            c1 += Int('a') - Int('A')
        end
        if c2 >= Int('A') && c2 <= Int('Z')
            c2 += Int('a') - Int('A')
        end

        c1 != c2 && return c1 - c2
        i += 1
    end

    return (i <= length(a) ? Int(a[i]) : 0) - (i <= length(b) ? Int(b[i]) : 0)
end

# xml_set_encoding() is the public interface to set the encoding for the parser.
# PORT: parser.c xml_set_encoding
function xml_set_encoding(p::dtd_parser{C}, enc::String)::Bool where {C}
    d = p.dtd::dtd

    if posix_strcasecmp(enc, "iso-8859-1") == 0
        d.encoding = SGML_ENC_ISO_LATIN1
    elseif posix_strcasecmp(enc, "us-ascii") == 0
        d.encoding = SGML_ENC_ISO_LATIN1        # doesn't make a difference
    elseif posix_strcasecmp(enc, "utf-8") == 0
        d.encoding = SGML_ENC_UTF8
    else
        return false
    end

    init_decoding(p)
    return true
end

# set_encoding() sets the encoding from the encoding="..." field of the XML header.
# PORT: parser.c set_encoding
function set_encoding(p::dtd_parser{C}, enc::ichars)::Nothing where {C}
    buf = UInt8[]                       # char buf[32]: 31 characters and the NUL
    ok = true
    i = 1
    while (c = sgml_at(enc, i)) != 0
        if c < 128 && length(buf) < 31
            push!(buf, c % UInt8)
            i += 1
        else
            ok = false                  # goto error
            break
        end
    end

    if !ok || !xml_set_encoding(p, String(buf))
        gripe(p, ERC_EXISTENCE, "character encoding", enc)
    end
    return nothing
end

# Process <? ... ?>. Should deal with character encoding for XML documents.
# PORT: parser.c process_pi
function process_pi(p::dtd_parser{C}, decl::ichars)::Bool where {C}
    d = p.dtd::dtd

    s = isee_identifier(d, decl, "xml")         # <?xml version="1.0"?>
    if s !== nothing
        decl = s

        if d.dialect == DL_SGML
            set_dialect_dtd(d, p, DL_XML)
        elseif d.dialect == DL_HTML
            set_dialect_dtd(d, p, DL_XHTML)
        elseif d.dialect == DL_HTML5
            set_dialect_dtd(d, p, DL_XHTML5)
        end

        while sgml_at(decl, 1) != 0
            s, id = itake_name(p, decl)
            if s !== nothing
                s = isee_func(d, s, CF_VI)      # =
            end
            if s !== nothing
                nm = id::dtd_symbol
                end_, start, len = itake_string(d, s)

                if end_ === nothing
                    end_, chars = itake_nmtoken_chars(p, s, MAXSTRINGLEN)
                    if end_ !== nothing
                        start = chars::Vector{ichar}
                        len = istrlen(chars::Vector{ichar})
                    end
                end

                if end_ !== nothing
                    decl = end_

                    if istrcaseeq(nm.name, _sgml_codes("encoding"))
                        if len < 31             # ichar tmp[32]
                            set_encoding(p, istrndup(start::ichars, len::Int))
                        else
                            gripe(p, ERC_SYNTAX_ERROR, "Unterminated encoding?", decl)
                        end
                    end

                    continue
                end
            end

            gripe(p, ERC_SYNTAX_ERROR, "Illegal XML parameter", decl)
            break
        end

        return true
    end

    closure = p.closure
    if p.on_pi && closure !== nothing
        sgml_on_pi(closure, p, decl)
    end

    return false                                # Warn?
end

# PORT: parser.c process_sgml_declaration
function process_sgml_declaration(p::dtd_parser{C}, decl::ichars)::Bool where {C}
    return gripe(p, ERC_SYNTAX_WARNING, "Ignored <!SGML ...> declaration", nothing)
end

# PORT: parser.c process_declaration
function process_declaration(p::dtd_parser{C}, decl::ichars)::Bool where {C}
    d = p.dtd::dtd

    if p.dmode != DM_DTD
        s = isee_func(d, decl, CF_ETAGO2)       # </ ... >
        if s !== nothing
            return process_end_element(p, s)
        elseif HasClass(d, Int(sgml_at(decl, 1)), sgml_CH_NAME)     # <letter
            return process_begin_element(p, decl)
        end
    end

    s = isee_func(d, decl, CF_MDO2)             # <! ... >
    if s !== nothing
        decl0 = decl                            # the C's `decl-1` below
        decl = s

        closure = p.closure
        if p.on_decl && closure !== nothing
            sgml_on_decl(closure, p, decl)
        end

        if (s = isee_identifier(d, decl, "entity")) !== nothing
            process_entity_declaration(p, s)
        elseif (s = isee_identifier(d, decl, "element")) !== nothing
            process_element_declaraction(p, s)
        elseif (s = isee_identifier(d, decl, "attlist")) !== nothing
            process_attlist_declaraction(p, s)
        elseif (s = isee_identifier(d, decl, "notation")) !== nothing
            process_notation_declaration(p, s)
        elseif (s = isee_identifier(d, decl, "shortref")) !== nothing
            process_shortref_declaration(p, s)
        elseif (s = isee_identifier(d, decl, "usemap")) !== nothing
            process_usemap_declaration(p, s)
        elseif (s = isee_identifier(d, decl, "sgml")) !== nothing
            process_sgml_declaration(p, s)
        elseif (s = isee_identifier(d, decl, "doctype")) !== nothing
            if p.dmode != DM_DTD && !p.ignore_doctype
                process_doctype(p, s, decl0)
            end
        else
            rest = iskip_layout(d, decl)

            if rest !== nothing && sgml_at(rest, 1) != 0
                gripe(p, ERC_SYNTAX_ERROR, "Invalid declaration", rest)
            end
        end

        return true
    end

    return gripe(p, ERC_SYNTAX_ERROR, "Invalid declaration", decl)
end

# ── parser objects ────────────────────────────────────────────────────────────────

# PORT: parser.c set_file_dtd_parser
function set_file_dtd_parser(
    p::dtd_parser, type::Int, name::Union{Nothing, ichars}
)::Nothing
    p.location.type = type
    p.location.name_file =
        (name === nothing || name isa Vector{ichar}) ? name : Vector{ichar}(name)
    p.location.name_entity = nothing    # the C's union `name`
    p.location.line = 1
    p.location.linepos = 0
    p.location.charpos = 0
    return nothing
end

# PORT: parser.c set_src_dtd_parser
function set_src_dtd_parser(p::dtd_parser, type::Int, name::Union{Nothing, ichars})::Nothing
    p.location.type = type
    p.location.name_entity =
        (name === nothing || name isa Vector{ichar}) ? name : Vector{ichar}(name)
    p.location.name_file = nothing      # the C's union `name`
    p.location.line = 1
    p.location.linepos = 0
    p.location.charpos = 0
    return nothing
end

# PORT: parser.c set_mode_dtd_parser
function set_mode_dtd_parser(p::dtd_parser, m::Int)::Nothing
    p.dmode = m                         # DM_DTD or DM_DATA
    p.state = S_PCDATA
    p.blank_cdata = true
    return nothing
end

# DIVERGES: the type of the client handle is a parameter of the parser, so it is the first argument here.
# PORT: parser.c new_dtd_parser
function new_dtd_parser(::Type{C}, d::Union{Nothing, dtd})::dtd_parser{C} where {C}
    p = dtd_parser{C}()

    d2 = d === nothing ? new_dtd(nothing) : d
    d2.references += 1

    p.magic = Int(SGML_PARSER_MAGIC)
    p.dtd = d2
    p.max_entity_expansion = MAX_ENTITY_EXPANSION
    p.state = S_PCDATA
    p.mark_state = MS_INCLUDE
    p.dmode = DM_DTD
    p.encoded = true                    # encoded octet stream
    p.buffer = new_icharbuf(0)
    p.cdata = new_ocharbuf(0)
    p.event_class = EV_EXPLICIT
    set_src_dtd_parser(p, IN_NONE, nothing)

    return p
end

# PORT: parser.c clone_dtd_parser as _sgml_copy_srcloc
# A location is a member of the parser in the C: the clone gets its own copy.
function _sgml_copy_srcloc(l::dtd_srcloc)::dtd_srcloc
    c = dtd_srcloc()
    c.type = l.type
    c.name_file = l.name_file
    c.name_entity = l.name_entity
    c.line = l.line
    c.linepos = l.linepos
    c.charpos = l.charpos
    c.parent = l.parent
    return c
end

# PORT: parser.c clone_dtd_parser
function clone_dtd_parser(p::dtd_parser{C})::dtd_parser{C} where {C}
    clone = dtd_parser{C}()

    for i in 1:fieldcount(dtd_parser{C})            # *clone = *p
        setfield!(clone, i, getfield(p, i))
    end
    clone.location = _sgml_copy_srcloc(p.location)
    clone.startloc = _sgml_copy_srcloc(p.startloc)
    clone.startcdata = _sgml_copy_srcloc(p.startcdata)
    (clone.dtd::dtd).references += 1
    clone.environments = nothing
    clone.marked = nothing
    clone.etag = nothing
    clone.grouplevel = 0
    clone.state = S_PCDATA
    clone.mark_state = MS_INCLUDE
    clone.dmode = DM_DTD
    clone.buffer = new_icharbuf(clone.max_memory)
    clone.cdata = new_ocharbuf(clone.max_memory)

    return clone
end

# PORT: parser.c free_dtd_parser
function free_dtd_parser(p::dtd_parser)::Nothing
    xmlns_free(p.xmlns)
    free_dtd(p.dtd::dtd)
    _sgml_forget_parser(p)                              # the handle, if a call-back unified one (sgml2pl.jl)
    return nothing
end

# PORT: parser.c process_chars
function process_chars(p::dtd_parser{C}, in_::Int, name::ichars, s::ichars)::Bool where {C}
    old = locbuf()

    push_location(p, old)
    set_src_dtd_parser(p, in_, name)
    empty_icharbuf(p.buffer::icharbuf)              # dubious
    i = 1
    while sgml_at(s, i) != 0
        putchar_dtd_parser(p, Int(sgml_at(s, i)))
        i += 1
    end
    pop_location(p, old)

    return true
end

# PORT: parser.c process_include
function process_include(p::dtd_parser{C}, entity_name::ichars)::Bool where {C}
    d = p.dtd::dtd

    id = dtd_find_entity_symbol(d, entity_name)
    if id !== nothing
        pe = find_pentity(d, id)
        if pe !== nothing
            file, catalog = entity_file_ex(d, pe)
            if file !== nothing
                rc = true

                if external_entity_allowed(p, pe, file, catalog)
                    rc = sgml_process_file(p, file, SGML_SUB_DOCUMENT)
                end

                return rc
            else
                text, _ = entity_value(p, pe)

                if text === nothing
                    return gripe(p, ERC_NO_VALUE, (pe.name::dtd_symbol).name)
                end

                enter_entity(p, pe) || return false
                rc = process_chars(p, IN_ENTITY, entity_name, text)
                leave_entity(p, pe)

                return rc
            end
        end
    end

    return gripe(p, ERC_EXISTENCE, "parameter entity", entity_name)
end

# ── marked sections ───────────────────────────────────────────────────────────────

# Process <![ KEYWORD [ : switches ->mark_state according to KEYWORD. Processes the rest in normal
# S_PCDATA style, which pops the mark-stack on seeing ]]>
#
# PORT: parser.c process_marked_section
function process_marked_section(p::dtd_parser{C})::Nothing where {C}
    d = p.dtd::dtd
    buffer = p.buffer::icharbuf
    ok = false
    buf = ichar[]

    decl = isee_func(d, buffer.data, CF_MDO2)                       # !
    if decl !== nothing
        decl2 = isee_func(d, decl, CF_DSO)                          # [
        if decl2 !== nothing
            ok, buf = expand_pentities(p, decl2, ZERO_TERM_LEN, MAXDECL)
        end
    end

    if ok
        s, kwd = itake_name(p, buf)
        if s !== nothing && kwd !== nothing && isee_func(d, s, CF_DSO) !== nothing  # [
            m = dtd_marked()

            m.keyword = kwd                                         # push on the stack
            m.parent = p.marked
            p.marked = m

            if istrcaseeq(kwd.name, _sgml_codes("IGNORE"))
                m.type = MS_IGNORE
            elseif istrcaseeq(kwd.name, _sgml_codes("INCLUDE"))
                m.type = MS_INCLUDE
            elseif istrcaseeq(kwd.name, _sgml_codes("TEMP"))
                m.type = MS_INCLUDE
            elseif istrcaseeq(kwd.name, _sgml_codes("CDATA"))
                m.type = MS_CDATA
            elseif istrcaseeq(kwd.name, _sgml_codes("RCDATA"))
                m.type = MS_RCDATA
            else
                m.type = MS_INCLUDE                                 # default
            end

            empty_icharbuf(buffer)
            if m.type == MS_CDATA
                p.state = S_MSCDATA
            else
                p.state = S_PCDATA
            end
            if p.mark_state != MS_IGNORE
                p.mark_state = m.type
            end
        end
    else
        decl = isee_func(d, buffer.data, CF_MDO2)                   # !
        if decl !== nothing && isee_func(d, decl, CF_DSO) === nothing   # [
            p.state = S_GROUP
            p.grouplevel = 1
        end
    end
    return nothing
end

# PORT: parser.c pop_marked_section
function pop_marked_section(p::dtd_parser)::Nothing
    m = p.marked

    if m !== nothing
        p.marked = m.parent
        parent = p.marked
        p.mark_state = parent !== nothing ? parent.type : MS_INCLUDE
    end
    return nothing
end

# ── space modes and cdata ─────────────────────────────────────────────────────────

# PORT: parser.c istr_to_space_mode
function istr_to_space_mode(val::ichars)::Int
    istreq(val, _sgml_codes("default")) && return SP_DEFAULT
    istreq(val, _sgml_codes("preserve")) && return SP_PRESERVE
    istreq(val, _sgml_codes("sgml")) && return SP_SGML
    istreq(val, _sgml_codes("remove")) && return SP_REMOVE

    return SP_INHERIT                   # interpret as error
end

# PORT: parser.c update_space_mode
function update_space_mode(
    p::dtd_parser, e::dtd_element, atts::Vector{sgml_attribute}
)::Nothing
    for a in atts
        definition = a.definition::dtd_attr
        name = (definition.name::dtd_symbol).name
        value = a.value_textW

        if istreq(name, _sgml_codes("xml:space")) && definition.type == AT_CDATA &&
            value !== nothing
            m = istr_to_space_mode(value)

            if m != SP_INHERIT
                (p.environments::sgml_environment).space_mode = m
            else
                gripe(p, ERC_EXISTENCE, "xml:space-mode", value)
            end

            return nothing
        end
    end

    if e.space_mode != SP_INHERIT
        (p.environments::sgml_environment).space_mode = e.space_mode
    end
    return nothing
end

# PORT: parser.c empty_cdata
function empty_cdata(p::dtd_parser)::Nothing
    if p.dmode == DM_DATA
        empty_ocharbuf(p.cdata::ocharbuf)
        p.blank_cdata = true
        p.cdata_must_be_empty = false
    end
    return nothing
end

# PORT: parser.c cb_cdata
function cb_cdata(p::dtd_parser, buf::ocharbuf, offset::Int, size::Int)::Nothing
    closure = p.closure
    if p.on_data && closure !== nothing
        sgml_on_data(
            closure, p, EC_CDATA, size, view(buf.data, (offset + 1):length(buf.data))
        )
    end
    return nothing
end

# PORT: parser.c emit_cdata
function emit_cdata(p::dtd_parser{C}, last::Bool)::Bool where {C}
    d = p.dtd::dtd
    locsafe = locbuf()
    cdata = p.cdata::ocharbuf
    offset = 0
    size = cdata.size

    if size == 0
        return true                     # empty or done
    end

    push_location(p, locsafe)
    sgml_cplocation(p.location, p.startloc)         # start of markup
    sgml_cplocation(p.startloc, p.startcdata)       # real start of CDATA

    env = p.environments
    if env !== nothing
        if env.space_mode == SP_SGML || env.space_mode == SP_DEFAULT
            if p.first
                c = Int(fetch_ocharbuf(cdata, offset))

                if HasClass(d, c, sgml_CH_RE)
                    inc_location(p.startloc, c)
                    offset += 1
                    size -= 1
                    c = Int(fetch_ocharbuf(cdata, offset))
                end

                if HasClass(d, c, sgml_CH_RS)
                    inc_location(p.startloc, c)
                    offset += 1
                    size -= 1
                end
            end
            if last && size > 0
                c = Int(fetch_ocharbuf(cdata, offset + size - 1))

                if HasClass(d, c, sgml_CH_RS)
                    dec_location(p.location, c)
                    size -= 1
                    poke_ocharbuf(cdata, offset + size, 0)
                    if size > 0
                        c = Int(fetch_ocharbuf(cdata, offset + size - 1))
                    else
                        c = 0           # HasClass(CH_RE) must fail
                    end
                end
                if HasClass(d, c, sgml_CH_RE)
                    dec_location(p.location, c)
                    size -= 1
                    poke_ocharbuf(cdata, offset + size, 0)
                end
            end
            if env.space_mode == SP_DEFAULT
                o = 0
                i = 0

                while i < size
                    c = Int(fetch_ocharbuf(cdata, offset + i))

                    if HasClass(d, c, sgml_CH_BLANK)
                        i += 1
                        while i < size && HasClass(
                            d, Int(fetch_ocharbuf(cdata, offset + i)), sgml_CH_BLANK
                        )
                            i += 1
                        end
                        poke_ocharbuf(cdata, o, Int(' '))
                        o += 1
                        continue
                    end
                    poke_ocharbuf(cdata, o, c)
                    o += 1
                    i += 1
                end
                poke_ocharbuf(cdata, o, 0)
                offset = 0              # wrote new output from offset=0
                size = o
            end
        elseif env.space_mode == SP_REMOVE
            o = 0
            i = 0
            end_ = 0

            while i < size
                c = Int(fetch_ocharbuf(cdata, offset + i))

                if HasClass(d, c, sgml_CH_BLANK)
                    inc_location(p.startloc, c)
                else
                    break
                end
                i += 1
            end

            if i < size
                while i < size
                    c = Int(fetch_ocharbuf(cdata, offset + i))

                    if HasClass(d, c, sgml_CH_BLANK)
                        i += 1
                        while i < size && HasClass(
                            d, Int(fetch_ocharbuf(cdata, offset + i)), sgml_CH_BLANK
                        )
                            i += 1
                        end
                        poke_ocharbuf(cdata, o, Int(' '))
                        o += 1
                        continue
                    end
                    poke_ocharbuf(cdata, o, c)
                    o += 1
                    end_ = o
                    i += 1
                end
            end
            # TBD: adjust end
            poke_ocharbuf(cdata, end_, 0)
            size = end_
        elseif env.space_mode == SP_INHERIT
            @assert false
            return false
        end
    end

    if size == 0
        pop_location(p, locsafe)
        empty_cdata(p)

        return true
    end

    @assert size > 0

    env = p.environments
    if !p.blank_cdata
        if p.cdata_must_be_empty
            gripe(p, ERC_NOT_ALLOWED_PCDATA, cdata)     # TBD: now passes buffer!
        end
        cb_cdata(p, cdata, offset, size)
    elseif env !== nothing
        # If an element is not in the DTD we must assume mixed content and emit spaces
        new_ = make_dtd_transition(env.state, CDATA_ELEMENT)
        if new_ !== nothing
            env.state = new_
            cb_cdata(p, cdata, offset, size)
        elseif (env.element::dtd_element).undefined &&
            (env.space_mode == SP_PRESERVE || env.space_mode == SP_STRICT)
            cb_cdata(p, cdata, offset, size)
        end
    end

    pop_location(p, locsafe)

    empty_cdata(p)

    return true
end

# PORT: parser.c prepare_cdata
function prepare_cdata(p::dtd_parser{C})::Bool where {C}
    cdata = p.cdata::ocharbuf
    if cdata.size == 0
        return true
    end

    terminate_ocharbuf(cdata)

    if p.mark_state == MS_INCLUDE
        d = p.dtd::dtd

        env = p.environments
        if env !== nothing              # needed for <img> <img>
            e = env.element::dtd_element
            structure = e.structure

            if structure !== nothing && structure.type == C_EMPTY && !e.undefined
                close_element(p, e, false)
            end
        end

        if p.blank_cdata == true
            blank = true

            for i in 0:(cdata.size - 1)
                c = Int(fetch_ocharbuf(cdata, i))

                if !HasClass(d, c, sgml_CH_BLANK)
                    blank = false
                    break
                end
            end

            p.blank_cdata = blank
            if !blank
                if p.dmode == DM_DTD
                    gripe(p, ERC_SYNTAX_ERROR, "CDATA in DTD", cdata.data)
                else
                    open_element(p, CDATA_ELEMENT, true)
                end
            end
        end
    end

    return true
end

# PORT: parser.c process_cdata
function process_cdata(p::dtd_parser{C}, last::Bool)::Bool where {C}
    prepare_cdata(p)

    return emit_cdata(p, last)
end

# ── entities ──────────────────────────────────────────────────────────────────────

# PORT: parser.c process_entity
function process_entity(p::dtd_parser{C}, name::ichars)::Bool where {C}
    if sgml_at(name, 1) == UInt32('#')              # #charcode: character entity
        v = char_entity_value(name)

        if v <= 0
            return gripe(p, ERC_SYNTAX_ERROR, "Bad character entity", name)
        end

        add_ocharbuf(p.cdata::ocharbuf, v)
    else
        d = p.dtd::dtd

        id = dtd_find_entity_symbol(d, name)
        e = id === nothing ? nothing : id.entity
        if e === nothing
            if d.default_entity === nothing
                return gripe(p, ERC_EXISTENCE, "entity", name)
            end
            e = d.default_entity
        end
        e = e::dtd_entity

        if e.value === nothing && e.content == EC_SGML
            file = entity_file(d, e)
            if file !== nothing
                rc = true
                if d.system_entities
                    empty_icharbuf(p.buffer::icharbuf)      # dubious
                    rc = sgml_process_file(p, file, SGML_SUB_DOCUMENT)
                else
                    gripe(p, ERC_ET_SYSTEM, file)
                end
                return rc
            end
        end

        text, len = entity_value(p, e)
        if text === nothing
            return gripe(p, ERC_NO_VALUE, (e.name::dtd_symbol).name)
        end

        if e.content == EC_SGML || e.content == EC_CDATA
            s, chr = isee_character_entity(d, text)
            if s !== nothing && sgml_at(s, 1) == 0
                if chr == 0
                    return gripe(p, ERC_SYNTAX_ERROR, "Illegal character entity", text)
                end

                if p.blank_cdata == true && !HasClass(d, chr, sgml_CH_BLANK)
                    p.cdata_must_be_empty = !open_element(p, CDATA_ELEMENT, false)
                    p.blank_cdata = false
                end

                add_ocharbuf(p.cdata::ocharbuf, chr)
                return true
            end
            if e.content == EC_SGML
                oldloc = locbuf()
                decode = p.utf8_decode

                enter_entity(p, e) || return false
                push_location(p, oldloc)
                p.utf8_decode = false
                set_src_dtd_parser(p, IN_ENTITY, (e.name::dtd_symbol).name)
                empty_icharbuf(p.buffer::icharbuf)          # dubious
                i = 1
                while sgml_at(text, i) != 0
                    putchar_dtd_parser(p, Int(sgml_at(text, i)))
                    i += 1
                end
                p.utf8_decode = decode
                pop_location(p, oldloc)
                leave_entity(p, e)
            elseif sgml_at(text, 1) != 0
                if p.blank_cdata == true
                    p.cdata_must_be_empty = !open_element(p, CDATA_ELEMENT, false)
                    p.blank_cdata = false
                end

                i = 1
                while sgml_at(text, i) != 0
                    add_ocharbuf(p.cdata::ocharbuf, Int(sgml_at(text, i)))
                    i += 1
                end
            end
        elseif e.content == EC_SDATA || e.content == EC_NDATA
            process_cdata(p, false)
            closure = p.closure
            if p.on_data && closure !== nothing
                sgml_on_data(closure, p, e.content, len, text)
            end
        elseif e.content == EC_PI
            process_cdata(p, false)
            closure = p.closure
            if p.on_pi && closure !== nothing
                sgml_on_pi(closure, p, text)
            end
        end                             # EC_STARTTAG, EC_ENDTAG: nothing (`#if 0` in the C)

        return true
    end

    return true
end

# ── documents ─────────────────────────────────────────────────────────────────────

# Deal with end of input.  We should give a proper error message depending on the state and the
# start-location of the error.
#
# PORT: parser.c end_document_dtd_parser
function end_document_dtd_parser(p::dtd_parser{C})::Bool where {C}
    state = p.state

    if state == S_RCDATA || state == S_CDATA || state == S_PCDATA
        rval = true
    elseif state == S_CMT || state == S_CMTE0 || state == S_CMTE1 || state == S_DECLCMT0 ||
        state == S_DECLCMT || state == S_DECLCMTE0
        rval = gripe(p, ERC_SYNTAX_ERROR, "Unexpected end-of-file in comment", "")
    elseif state == S_ECDATA1 || state == S_ECDATA2 || state == S_EMSC1 ||
        state == S_EMSC2 ||
        state == S_DECL0 || state == S_DECL || state == S_MDECL0 || state == S_STRING ||
        state == S_CMTO ||
        state == S_GROUP || state == S_PENT || state == S_ENT || state == S_ENT0
        rval = gripe(p, ERC_SYNTAX_ERROR, "Unexpected end-of-file", "")
    elseif state == S_UTF8
        rval = gripe(p, ERC_SYNTAX_ERROR, "Unexpected end-of-file in UTF-8 sequence", "")
    elseif state == S_MSCDATA || state == S_EMSCDATA1 || state == S_EMSCDATA2
        rval = gripe(
            p, ERC_SYNTAX_ERROR, "Unexpected end-of-file in CDATA marked section", ""
        )
    elseif state == S_PI || state == S_PI2
        rval = gripe(
            p, ERC_SYNTAX_ERROR, "Unexpected end-of-file in processing instruction", ""
        )
    else
        rval = gripe(p, ERC_SYNTAX_ERROR, "Unexpected end-of-file in ???", "")
    end

    if p.dmode == DM_DATA
        cdata = p.cdata::ocharbuf

        if cdata.size > 0 && fetch_ocharbuf(cdata, cdata.size - 1) == CR
            del_ocharbuf(cdata)
        end

        process_cdata(p, true)

        env = p.environments
        if env !== nothing
            while env.parent !== nothing
                env = env.parent::sgml_environment
            end

            pop_to(p, env, CDATA_ELEMENT)
            e = env.element::dtd_element
            structure = e.structure
            if structure !== nothing && !structure.omit_close
                gripe(p, ERC_OMITTED_CLOSE, (e.name::dtd_symbol).name)
            end
            close_element(p, e, false)
        end
    end

    return rval
end

# PORT: parser.c begin_document_dtd_parser
function begin_document_dtd_parser(p::dtd_parser{C})::Bool where {C}
    init_decoding(p)
    p.entity_chars = 0

    return true
end

# PORT: parser.c reset_document_dtd_parser
function reset_document_dtd_parser(p::dtd_parser{C})::Nothing where {C}
    env = p.environments
    if env !== nothing
        while env !== nothing
            parent = env.parent

            free_environment(env)
            env = parent
        end

        p.environments = nothing
    end

    while p.marked !== nothing
        pop_marked_section(p)
    end

    empty_icharbuf(p.buffer::icharbuf)
    empty_ocharbuf(p.cdata::ocharbuf)

    p.mark_state = MS_INCLUDE
    p.state = S_PCDATA
    p.grouplevel = 0
    p.blank_cdata = true
    p.event_class = EV_EXPLICIT
    p.dmode = DM_DATA

    begin_document_dtd_parser(p)
    return nothing
end

# ── the state machine ─────────────────────────────────────────────────────────────

# PORT: parser.c process_utf8
function process_utf8(p::dtd_parser, chr::Int)::Nothing
    bytes = 1
    mask = 0x20

    while (chr & mask) != 0
        bytes += 1
        mask >>= 1
    end
    mask -= 1                           # 0x20 --> 0x1f

    p.utf8_saved_state = p.state        # state to return to
    p.state = S_UTF8
    p.utf8_char = chr & mask
    p.utf8_left = bytes
    p.utf8_min = bytes == 1 ? 0x80 : 1 << (5 * bytes + 1)    # else overlong
    return nothing
end

# add_cdata() adds a character to the output data. It also maps \r\n onto a single \n for Windows
# newline conventions.
#
# PORT: parser.c add_cdata
function add_cdata(p::dtd_parser{C}, chr::Int)::Nothing where {C}
    if p.mark_state == MS_INCLUDE
        buf = p.cdata::ocharbuf

        if p.blank_cdata == true && !HasClass(p.dtd::dtd, chr, sgml_CH_BLANK)
            p.cdata_must_be_empty = !open_element(p, CDATA_ELEMENT, false)
            p.blank_cdata = false
        end

        env = p.environments
        if chr == Int('\n') && env !== nothing && env.space_mode != SP_STRICT
            sz = buf.size               # insert missing CR

            if sz == 0 || fetch_ocharbuf(buf, sz - 1) != CR
                add_cdata(p, Int(CR))
            end
        end

        add_ocharbuf(buf, chr)

        map = p.map
        # DIVERGES: EOF (-1) ends no short reference; the C has no entry for it in `ends`.
        if map !== nothing && 0 <= chr <= 0xff && map.ends[chr + 1] != 0 &&
            match_shortref(p)
            return nothing
        end

        # dubious.  Should we do that here or in space-handling?
        env = p.environments
        if chr == Int('\n') && env !== nothing && env.space_mode != SP_STRICT
            sz = buf.size

            if sz > 1 && fetch_ocharbuf(buf, sz - 1) == LF &&
                fetch_ocharbuf(buf, sz - 2) == CR
                poke_ocharbuf(buf, sz - 2, Int(LF))
                buf.size -= 1
            end
        end
    end
    return nothing
end

# PORT: parser.c shrink_ocharbuf
"Drop the last `n` characters of `buf` (parser.c)."
function shrink_ocharbuf(buf::ocharbuf, n::Int)::Nothing
    if buf.size >= n
        buf.size -= n
    else
        buf.size = 0
    end
    return nothing
end

# PORT: parser.c add_verbatim_cdata
function add_verbatim_cdata(p::dtd_parser{C}, chr::Int)::Nothing where {C}
    if p.mark_state != MS_IGNORE
        buf = p.cdata::ocharbuf

        if p.blank_cdata == true && !HasClass(p.dtd::dtd, chr, sgml_CH_BLANK)
            p.cdata_must_be_empty = !open_element(p, CDATA_ELEMENT, false)
            p.blank_cdata = false
        end

        if chr == Int('\n') && buf.size > 0 &&
            fetch_ocharbuf(buf, buf.size - 1) == UInt32('\r')
            buf.size -= 1
        end

        add_ocharbuf(buf, chr)
    end
    return nothing
end

# We discovered illegal markup and now process it as normal CDATA
#
# PORT: parser.c recover_parser
function recover_parser(p::dtd_parser{C})::Nothing where {C}
    buffer = p.buffer::icharbuf

    terminate_icharbuf(buffer)
    add_cdata(p, p.saved)
    s = buffer.data
    i = 1
    while sgml_at(s, i) != 0
        add_cdata(p, Int(sgml_at(s, i)))
        i += 1
    end
    p.state = S_PCDATA
    return nothing
end

# PORT: parser.c setlocation
@inline function setlocation(d::dtd_srcloc, loc::dtd_srcloc, line::Int, lpos::Int)::Nothing
    d.line = line
    d.linepos = lpos
    d.charpos = loc.charpos - 1
    d.type = loc.type
    d.name_file = loc.name_file         # the C's union `name`
    d.name_entity = loc.name_entity
    return nothing
end

# PORT: parser.c putchar_dtd_parser as _sgml_cf
@inline _sgml_cf(f::Vector{ichar}, i::Int)::Int = Int(f[i + 1])

# PORT: parser.c putchar_dtd_parser
function putchar_dtd_parser(p::dtd_parser{C}, chr::Int)::Bool where {C}
    d = p.dtd::dtd
    f = (d.charfunc::dtd_charfunc).func
    line = p.location.line
    lpos = p.location.linepos
    buffer = p.buffer::icharbuf

    p.location.charpos += 1             # TBD: actually `bytepos'

    if buffer.limit_reached
        return gripe(p, ERC_RESOURCE, "input buffer")
    end
    if (p.cdata::ocharbuf).limit_reached
        return gripe(p, ERC_RESOURCE, "CDATA buffer")
    end

    if p.state == S_UTF8 && (chr & 0xc0) != 0x80
        gripe(p, ERC_SYNTAX_ERROR, "Bad UTF-8 sequence", "")   # drop sequence; process chr
        p.state = p.utf8_saved_state
    end
    if p.state == S_UTF8
        p.utf8_char <<= 6
        p.utf8_char |= (chr & ~0xc0)
        p.utf8_left -= 1
        if p.utf8_left == 0
            chr = p.utf8_char
            p.state = p.utf8_saved_state
            if chr < p.utf8_min || chr > 0x10ffff || (chr >= 0xd800 && chr <= 0xdfff)
                gripe(p, ERC_SYNTAX_ERROR, "Illegal UTF-8 code point", "")
                chr = Int(0xfffd)
            end
        else
            return true
        end
    elseif ISUTF8_MB(chr) && p.utf8_decode
        process_utf8(p, chr)
        return true
    end

    if _sgml_cf(f, CF_RS) == chr
        p.location.line += 1
        p.location.linepos = 0
    else
        if _sgml_cf(f, CF_RE) == chr
            p.location.linepos = 0
        else
            p.location.linepos += 1
        end
    end

    @label reprocess
    if p.state == S_PCDATA
        if _sgml_cf(f, CF_MDO1) == chr          # <
            setlocation(p.startloc, p.location, line, lpos)
            p.state = S_DECL0
            empty_icharbuf(buffer)
            return true
        end
        if p.dmode == DM_DTD
            if _sgml_cf(f, CF_PERO) == chr      # %
                setlocation(p.startloc, p.location, line, lpos)
                p.state = S_PENT
                return true
            end
        else
            if _sgml_cf(f, CF_ERO) == chr       # &
                setlocation(p.startloc, p.location, line, lpos)
                p.state = S_ENT0
                return true
            end
        end

        if p.marked !== nothing && _sgml_cf(f, CF_DSC) == chr   # ] in marked section
            empty_icharbuf(buffer)
            p.state = S_EMSC1
            p.saved = chr               # for recovery
            return true
        end

        if p.waiting_for_net && _sgml_cf(f, CF_ETAGO2) == chr   # shorttag
            p.waiting_for_net = false
            setlocation(p.startloc, p.location, line, lpos)
            process_net(p)
            return true
        end

        # Real character data
        if (p.cdata::ocharbuf).size == 0
            setlocation(p.startcdata, p.location, line, lpos)
        end

        add_cdata(p, chr)
        return true
    elseif p.state == S_ECDATA2         # Seen </ in CDATA/RCDATA
        if _sgml_cf(f, CF_MDC) == chr && p.etaglen == buffer.size &&
            istrncaseeq(buffer.data, p.etag::Vector{ichar}, p.etaglen)
            cdata = p.cdata::ocharbuf
            shrink_ocharbuf(cdata, p.etaglen + 2)               # 2 for </
            terminate_ocharbuf(cdata)
            terminate_icharbuf(buffer)
            if p.mark_state == MS_INCLUDE
                process_cdata(p, true)
                process_end_element(p, buffer.data)
                empty_cdata(p)
            end
            empty_icharbuf(buffer)
            p.cdata_state = p.state = S_PCDATA
        else
            add_verbatim_cdata(p, chr)
            if p.etaglen < buffer.size || !HasClass(d, chr, sgml_CH_NAME)
                empty_icharbuf(buffer)                          # mismatch
                p.state = p.cdata_state
            else
                add_icharbuf(buffer, chr)
            end
        end
        return true
    elseif p.state == S_ECDATA1         # seen < in CDATA
        add_verbatim_cdata(p, chr)
        if _sgml_cf(f, CF_ETAGO2) == chr                        # /
            empty_icharbuf(buffer)
            p.state = S_ECDATA2
        elseif _sgml_cf(f, CF_ETAGO1) != chr                    # <: do not change state
            p.state = p.cdata_state
        end
        return true
    elseif p.state == S_RCDATA || p.state == S_CDATA
        if p.state == S_RCDATA && _sgml_cf(f, CF_ERO) == chr    # &
            setlocation(p.startloc, p.location, line, lpos)
            p.state = S_ENT0
            return true
        end
        add_verbatim_cdata(p, chr)

        if _sgml_cf(f, CF_MDO1) == chr                          # <
            setlocation(p.startloc, p.location, line, lpos)
            p.state = S_ECDATA1
        end

        # / in CDATA shorttag element
        if p.waiting_for_net && _sgml_cf(f, CF_ETAGO2) == chr
            setlocation(p.startloc, p.location, line, lpos)
            cdata = p.cdata::ocharbuf
            cdata.size -= 1
            terminate_ocharbuf(cdata)
            terminate_icharbuf(buffer)
            if p.mark_state == MS_INCLUDE
                process_cdata(p, true)
                process_net(p)
                empty_cdata(p)
            end
            empty_icharbuf(buffer)
            p.cdata_state = p.state = S_PCDATA
        end

        return true
    elseif p.state == S_MSCDATA
        add_verbatim_cdata(p, chr)
        if _sgml_cf(f, CF_DSC) == chr                           # ]
            p.state = S_EMSCDATA1
        end
        return true
    elseif p.state == S_EMSCDATA1
        add_verbatim_cdata(p, chr)
        if _sgml_cf(f, CF_DSC) == chr                           # ]]
            p.state = S_EMSCDATA2
        else
            p.state = S_MSCDATA
        end
        return true
    elseif p.state == S_EMSCDATA2
        add_verbatim_cdata(p, chr)
        if _sgml_cf(f, CF_MDC) == chr                           # ]]>
            p.mark_state != MS_IGNORE &&
                shrink_ocharbuf(p.cdata::ocharbuf, 3)           # Delete chars for ]]
            pop_marked_section(p)
            p.state = S_PCDATA
        elseif _sgml_cf(f, CF_DSC) != chr                       # if ]]], stay in this state
            p.state = S_MSCDATA
        end
        return true
    elseif p.state == S_EMSC1
        if _sgml_cf(f, CF_DSC) == chr                           # ]] in marked section
            p.state = S_EMSC2
            return true
        else
            add_icharbuf(buffer, chr)
            recover_parser(p)
            return true
        end
    elseif p.state == S_EMSC2
        if _sgml_cf(f, CF_MDC) == chr                           # ]]> in marked section
            pop_marked_section(p)
            p.state = S_PCDATA
            return true
        else
            add_icharbuf(buffer, chr)
            recover_parser(p)
            return true
        end
    elseif p.state == S_PENT            # %parameter entity;
        if _sgml_cf(f, CF_ERC) == chr
            p.state = S_PCDATA
            terminate_icharbuf(buffer)
            if p.mark_state == MS_INCLUDE
                process_include(p, buffer.data)
            end
            empty_icharbuf(buffer)
            return true
        end
        if HasClass(d, chr, sgml_CH_NAME)
            add_icharbuf(buffer, chr)
            return true
        end

        terminate_icharbuf(buffer)
        return gripe(p, ERC_SYNTAX_ERROR, "Illegal parameter entity", buffer.data)
    elseif p.state == S_ENT0            # Seen &
        if chr == Int('#') || HasClass(d, chr, sgml_CH_NAME)
            empty_icharbuf(buffer)
            add_icharbuf(buffer, chr)
            p.state = S_ENT
        else
            if IS_XML_DIALECT(d.dialect)
                gripe(
                    p, ERC_SYNTAX_ERROR, "Illegal entity", ichar[UInt32('&'), chr % UInt32]
                )
            end

            add_cdata(p, _sgml_cf(f, CF_ERO))
            p.state = p.cdata_state
            @goto reprocess
        end

        return true
    elseif p.state == S_ENT             # &entity;
        if HasClass(d, chr, sgml_CH_NAME)
            add_icharbuf(buffer, chr)
            return true
        end

        terminate_icharbuf(buffer)
        p.state = p.cdata_state
        if p.mark_state == MS_INCLUDE
            process_entity(p, buffer.data)
        end
        empty_icharbuf(buffer)

        if chr == CR
            p.state = S_ENTCR
        elseif _sgml_cf(f, CF_ERC) != chr && chr != Int('\n')
            @goto reprocess
        end

        return true
    elseif p.state == S_ENTCR           # seen &entCR, eat the LF
        p.state = p.cdata_state
        if chr != LF
            @goto reprocess
        end

        return true
    elseif p.state == S_DECL0           # Seen <
        if _sgml_cf(f, CF_ETAGO2) == chr                        # </
            add_icharbuf(buffer, chr)
            p.state = S_DECL
        elseif HasClass(d, chr, sgml_CH_NAME)                   # <letter
            add_icharbuf(buffer, chr)
            p.state = S_DECL
        elseif _sgml_cf(f, CF_MDO2) == chr                      # <!
            p.state = S_MDECL0
        elseif _sgml_cf(f, CF_PRO2) == chr                      # <?
            p.state = S_PI
        else                                                    # recover
            add_cdata(p, _sgml_cf(f, CF_MDO1))
            add_cdata(p, chr)
            p.state = S_PCDATA
        end

        return true
    elseif p.state == S_MDECL0          # Seen <!
        if _sgml_cf(f, CF_CMT) == chr                           # <!-
            p.state = S_CMTO
            return true
        end
        add_icharbuf(buffer, _sgml_cf(f, CF_MDO2))
        add_icharbuf(buffer, chr)
        p.state = S_DECL
        return true
    elseif p.state == S_DECL            # <...>
        @label s_decl
        if _sgml_cf(f, CF_MDC) == chr                           # >
            prepare_cdata(p)
            p.state = S_PCDATA
            terminate_icharbuf(buffer)
            if p.mark_state == MS_INCLUDE
                process_declaration(p, buffer.data)
            end
            empty_icharbuf(buffer)
            return true
        end
        if d.shorttag && _sgml_cf(f, CF_ETAGO2) == chr && buffer.size > 0
            prepare_cdata(p)
            p.state = S_PCDATA
            terminate_icharbuf(buffer)
            if p.mark_state == MS_INCLUDE
                oc = p.event_class          # WITH_CLASS(p, EV_SHORTTAG, ...)
                p.event_class = EV_SHORTTAG
                process_declaration(p, (p.buffer::icharbuf).data)
                p.event_class = oc
            end
            empty_icharbuf(buffer)
            p.waiting_for_net = true
            return true
        end

        add_icharbuf(buffer, chr)

        if _sgml_cf(f, CF_VI) == chr && Int(buffer.data[1]) != _sgml_cf(f, CF_MDO2)     # =
            p.state = S_VAL0
        elseif _sgml_cf(f, CF_LIT) == chr                       # "
            if Int(buffer.data[1]) != _sgml_cf(f, CF_MDO2)
                terminate_icharbuf(buffer)
                gripe(p, ERC_SYNTAX_WARNING, "Quote inside value", buffer.data)
            else
                p.state = S_STRING
                p.saved = chr
                p.lit_saved_state = S_DECL
            end
        elseif _sgml_cf(f, CF_LITA) == chr                      # '
            if Int(buffer.data[1]) != _sgml_cf(f, CF_MDO2)
                terminate_icharbuf(buffer)
                gripe(p, ERC_SYNTAX_WARNING, "Quote inside value", buffer.data)
            else
                p.state = S_STRING
                p.saved = chr
                p.lit_saved_state = S_DECL
                return true
            end
        elseif _sgml_cf(f, CF_CMT) == chr &&                    # -
            Int(buffer.data[1]) == _sgml_cf(f, CF_MDO2)      # Started <!
            p.state = S_DECLCMT0
        elseif _sgml_cf(f, CF_DSO) == chr                       # [: marked section
            terminate_icharbuf(buffer)

            process_marked_section(p)
        end

        return true
    elseif p.state == S_VAL0
        if _sgml_cf(f, CF_LIT) == chr                           # "
            add_icharbuf(buffer, chr)
            p.state = S_STRING
            p.saved = chr
            p.lit_saved_state = S_DECL
        elseif _sgml_cf(f, CF_LITA) == chr                      # '
            add_icharbuf(buffer, chr)
            p.state = S_STRING
            p.saved = chr
            p.lit_saved_state = S_DECL
            return true
        else
            if HasClass(d, chr, sgml_CH_BLANK)
                add_icharbuf(buffer, chr)
            else
                if IS_XML_DIALECT(d.dialect)
                    terminate_icharbuf(buffer)
                    gripe(
                        p,
                        ERC_SYNTAX_WARNING,
                        "Unquoted attribute in XML is not allowed",
                        buffer.data
                    )
                end
                p.state = S_DECL

                @goto s_decl
            end
        end

        return true
    elseif p.state == S_DECLCMT0        # <...-
        if _sgml_cf(f, CF_CMT) == chr
            buffer.size -= 1
            p.state = S_DECLCMT
        else
            add_icharbuf(buffer, chr)
            p.state = S_DECL
        end
        return true
    elseif p.state == S_DECLCMT         # <...--..
        if _sgml_cf(f, CF_CMT) == chr
            p.state = S_DECLCMTE0
        end
        return true
    elseif p.state == S_DECLCMTE0       # <...--..-
        if _sgml_cf(f, CF_CMT) == chr
            p.state = S_DECL
        else
            p.state = S_DECLCMT
        end
        return true
    elseif p.state == S_PI
        add_icharbuf(buffer, chr)
        if _sgml_cf(f, CF_PRO2) == chr                          # <? ... ?
            p.state = S_PI2
        end
        if _sgml_cf(f, CF_PRC) == chr                           # no ? is ok too (XML/SGML)
            @goto pi
        end
        return true
    elseif p.state == S_PI2
        if _sgml_cf(f, CF_PRC) == chr
            @label pi
            process_cdata(p, false)
            p.state = S_PCDATA
            buffer.size -= 1
            terminate_icharbuf(buffer)
            if p.mark_state == MS_INCLUDE
                process_pi(p, buffer.data)
            end
            empty_icharbuf(buffer)
            return true
        end
        add_icharbuf(buffer, chr)
        p.state = S_PI
        return true
    elseif p.state == S_STRING
        add_icharbuf(buffer, chr)
        if chr == p.saved
            p.state = p.lit_saved_state
        end
        return true
    elseif p.state == S_CMTO            # Seen <!-
        if _sgml_cf(f, CF_CMT) == chr                           # -
            p.state = S_CMT
            return true
        else
            add_cdata(p, _sgml_cf(f, CF_MDO1))
            add_cdata(p, _sgml_cf(f, CF_MDO2))
            add_cdata(p, _sgml_cf(f, CF_CMT))
            add_cdata(p, chr)
            p.state = S_PCDATA
            return true
        end
    elseif p.state == S_CMT
        if _sgml_cf(f, CF_CMT) == chr
            p.state = S_CMTE0                                   # <!--...-
        end
        return true
    elseif p.state == S_CMTE0           # <!--... --
        if _sgml_cf(f, CF_CMT) == chr
            p.state = S_CMTE1
        else
            p.state = S_CMT
        end
        return true
    elseif p.state == S_CMTE1           # <!--...-- seen
        if _sgml_cf(f, CF_MDC) == chr                           # >
            closure = p.closure
            if p.on_decl && closure !== nothing
                sgml_on_decl(closure, p, ichar[])
            end
            p.state = S_PCDATA
        else
            if IS_XML_DIALECT(d.dialect)
                gripe(p, ERC_SYNTAX_ERROR, "Illegal comment", "")
            end
            if _sgml_cf(f, CF_CMT) != chr
                p.state = S_CMT
            end
        end
        return true
    elseif p.state == S_GROUP           # [...] in declaration
        add_icharbuf(buffer, chr)
        if _sgml_cf(f, CF_DSO) == chr
            p.grouplevel += 1
        elseif _sgml_cf(f, CF_DSC) == chr
            p.grouplevel -= 1
            if p.grouplevel == 0
                p.state = S_DECL
            end
        elseif _sgml_cf(f, CF_LIT) == chr                       # "
            p.state = S_STRING
            p.saved = chr
            p.lit_saved_state = S_GROUP
        elseif _sgml_cf(f, CF_LITA) == chr                      # '
            p.state = S_STRING
            p.saved = chr
            p.lit_saved_state = S_GROUP
            return true
        end
        return true
    else                                # S_UTF8 too
        @assert false
        return false
    end
end

# ── top level: files ──────────────────────────────────────────────────────────────

# PORT: parser.c load_dtd_from_file as _sgml_fclose
_sgml_fclose(fd::Ptr{Cvoid})::Nothing = (ccall(:fclose, Cint, (Ptr{Cvoid},), fd); nothing)

# PORT: parser.c load_dtd_from_file
function load_dtd_from_file(p::dtd_parser{C}, file::ichars)::Bool where {C}
    oldmode = p.dmode
    oldstate = p.state
    oldloc = locbuf()

    push_location(p, oldloc)
    p.dmode = DM_DTD
    p.state = S_PCDATA
    empty_icharbuf(p.buffer::icharbuf)              # dubious
    set_file_dtd_parser(p, IN_FILE, file)

    fd = wfopen(file, "rb")
    if fd != C_NULL
        chr = _sgml_getc(fd)
        while chr != -1
            putchar_dtd_parser(p, chr)
            chr = _sgml_getc(fd)
        end

        _sgml_fclose(fd)

        (p.dtd::dtd).implicit = false
        rval = true
    else
        rval = false
    end

    pop_location(p, oldloc)
    p.dmode = oldmode
    p.state = oldstate

    return rval
end

# PORT: parser.c file_to_dtd
function file_to_dtd(
    file::ichars, doctype::Union{Nothing, ichars}, dialect::Int
)::Union{Nothing, dtd}
    p = new_dtd_parser(Nothing, new_dtd(doctype))

    set_dialect_dtd(p.dtd::dtd, nothing, dialect)

    if load_dtd_from_file(p, file)
        d = p.dtd::dtd

        d.references += 1               # avoid deletion
        free_dtd_parser(p)
        return d
    else
        free_dtd_parser(p)

        return nothing
    end
end

# SGML sees a file as
#
# [<LF>]Line 1<CR>
#  <LF> Line 2<CR>
#
# I.e. the newline appearing just before the end-of-file should be ignored. In addition, Unix-style
# files are mapped to CR-LF. Thanks to Richard O'Keefe.
#
# PORT: parser.c sgml_process_stream
function sgml_process_stream(
    p::dtd_parser{C}, fd::Ptr{Cvoid}, flags::Integer
)::Bool where {C}
    p0 = _sgml_getc(fd)
    p0 == -1 && return true
    p1 = _sgml_getc(fd)
    if p1 == -1
        putchar_dtd_parser(p, p0)
        return end_document_dtd_parser(p)
    end

    while true
        p2 = _sgml_getc(fd)

        if p2 == -1
            putchar_dtd_parser(p, p0)
            if p1 != LF
                putchar_dtd_parser(p, p1)
            elseif p0 != CR
                putchar_dtd_parser(p, Int(CR))
            end

            if (flags & SGML_SUB_DOCUMENT) != 0
                return true
            else
                return end_document_dtd_parser(p)
            end
        end

        putchar_dtd_parser(p, p0)
        p0 = p1
        p1 = p2
    end
end

# PORT: parser.c sgml_process_file
function sgml_process_file(p::dtd_parser{C}, file::ichars, flags::Integer)::Bool where {C}
    oldloc = locbuf()

    push_location(p, oldloc)
    set_file_dtd_parser(p, IN_FILE, file)
    if (flags & SGML_SUB_DOCUMENT) == 0
        set_mode_dtd_parser(p, DM_DATA)
    end

    fd = wfopen(file, "rb")
    if fd != C_NULL
        rval = sgml_process_stream(p, fd, flags)
        _sgml_fclose(fd)
    else
        rval = false
    end

    pop_location(p, oldloc)

    return rval
end

# ── messages ──────────────────────────────────────────────────────────────────────

# PORT: parser.c gripe as _sgml_gripe_arg
const _sgml_gripe_arg = Union{
    Nothing, Int, String, ichars, Vector{UInt8}, ocharbuf, dtd_symbol
}

# PORT: parser.c gripe as _sgml_wstr
# The text a `%ls` conversion of the argument writes: up to the first NUL.
function _sgml_wstr(x::_sgml_gripe_arg)::Vector{ichar}
    if x isa String
        return _sgml_codes(x)
    elseif x isa ocharbuf
        return _sgml_wstr(x.data)
    elseif x isa dtd_symbol
        return _sgml_wstr(x.name)
    elseif x isa Vector{UInt32}
        return x[1:istrlen(x)]
    elseif x isa SubArray{UInt32, 1, Vector{UInt32}, Tuple{UnitRange{Int}}, true}
        return x[1:istrlen(x)]
    elseif x isa Vector{UInt8}
        w = utf8towcs(x)
        return w[1:istrlen(w)]
    elseif x isa Int
        return ichar[x % UInt32]
    end
    return _sgml_codes("(null)")
end

# PORT: parser.c format_location as _sgml_swprintf
# Append `text` to `out`, never making it longer than `maxlen`.
function _sgml_swprintf(out::Vector{ichar}, maxlen::Int, text::ichars...)::Nothing
    for t in text
        for i in 1:istrlen(t)
            length(out) < maxlen || return nothing
            push!(out, t[i])
        end
    end
    return nothing
end

# PORT: parser.c format_location
function format_location(len::Int, l::Union{Nothing, dtd_srcloc})::Vector{ichar}
    first = true
    s = ichar[]
    maxlen = len - 2                    # `e` is the last element; `s` stays below it

    @assert len > 0
    if l === nothing || l.type == IN_NONE || len == 0
        return s
    end

    while l !== nothing && l.type != IN_NONE
        if !first
            _sgml_swprintf(s, maxlen, _sgml_codes(" (from "))
        end

        if l.type == IN_FILE
            _sgml_swprintf(
                s,
                maxlen,
                _sgml_wstr(l.name_file),
                _sgml_codes(string(":", l.line, ":", l.linepos))
            )
        elseif l.type == IN_ENTITY
            _sgml_swprintf(s, maxlen, _sgml_codes("&"), _sgml_wstr(l.name_entity),
                _sgml_codes(string(";", l.line, ":", l.linepos)))
        end

        if !first && length(s) < maxlen
            push!(s, UInt32(')'))
        end

        l = l.parent
        first = false
    end

    length(s) < maxlen && push!(s, UInt32(':'))
    length(s) < maxlen && push!(s, UInt32(' '))

    return s
end

# PORT: parser.c format_message
function format_message(e::dtd_error)::Nothing
    buf = ichar[]
    maxlen = MAX_MESSAGE_LEN - 1

    if e.severity == ERS_ERROR
        append!(buf, _sgml_codes("Error: "))
    elseif e.severity == ERS_WARNING
        append!(buf, _sgml_codes("Warning: "))
    end

    append!(buf, format_location(MAX_LOCATION_LEN, e.location))
    prefix_len = length(buf)

    a0 = _sgml_wstr(e.argv[1])
    a1 = _sgml_wstr(e.argv[2])
    if e.id == ERC_REPRESENTATION
        _sgml_swprintf(buf, maxlen, _sgml_codes("Cannot represent due to "), a0)
    elseif e.id == ERC_RESOURCE
        _sgml_swprintf(
            buf, maxlen, _sgml_codes("Insufficient "), a0, _sgml_codes(" resources")
        )
    elseif e.id == ERC_LIMIT
        _sgml_swprintf(buf, maxlen, a0, _sgml_codes(" limit exceeded"))
    elseif e.id == ERC_ET_SYSTEM
        _sgml_swprintf(buf, maxlen, _sgml_codes("SYSTEM entity "), a0,
            _sgml_codes(" not allowed.  Use system_entities(true)"))
    elseif e.id == ERC_VALIDATE
        _sgml_swprintf(buf, maxlen, a0)
    elseif e.id == ERC_SYNTAX_ERROR
        _sgml_swprintf(buf, maxlen, a0)
    elseif e.id == ERC_EXISTENCE
        _sgml_swprintf(
            buf, maxlen, a0, _sgml_codes(" \""), a1, _sgml_codes("\" does not exist")
        )
    elseif e.id == ERC_REDEFINED
        _sgml_swprintf(
            buf,
            maxlen,
            _sgml_codes("Redefined "),
            a0,
            _sgml_codes(" \""),
            a1,
            _sgml_codes("\"")
        )
    end

    e.message = buf
    e.plain_message = buf[(prefix_len + 1):end]
    return nothing
end

# PORT: parser.c gripe as _sgml_percent_s
# NO_DOCTYPE writes its wide-string file name with `%s`: the bytes of the string up to the first 0 byte.
function _sgml_percent_s(w::Vector{ichar})::Vector{ichar}
    bytes = UInt8[]
    for b in reinterpret(UInt8, w)
        b == 0x00 && break
        push!(bytes, b)
    end
    push!(bytes, 0x00)
    out = utf8towcs(bytes)
    return out[1:istrlen(out)]
end

# PORT: parser.c gripe
function gripe(p::Union{Nothing, dtd_parser}, e::Int, args::Vararg{_sgml_gripe_arg})::Bool
    buf = ichar[]
    maxbuf = MAX_MESSAGE_LEN - 1
    error = dtd_error()
    dtdmode = false

    error.minor = e                     # detailed error code

    if p !== nothing
        error.location = p.location
        if p.dmode == DM_DTD
            dtdmode = true
        end
    else
        error.location = nothing
    end

    if e == ERC_REPRESENTATION || e == ERC_RESOURCE
        error.severity = ERS_ERROR
        error.argv[1] = _sgml_wstr(args[1])
    elseif e == ERC_LIMIT || e == ERC_ET_SYSTEM
        error.severity = ERS_WARNING
        error.argv[1] = _sgml_wstr(args[1])
    elseif e == ERC_SYNTAX_ERROR || e == ERC_SYNTAX_WARNING
        m = _sgml_wstr(args[1])
        s = length(args) >= 2 ? args[2] : nothing

        if s !== nothing && !isempty(_sgml_wstr(s))
            _sgml_swprintf(buf, maxbuf, m, _sgml_codes(", found \""),
                str_summary(_sgml_wstr(s), 25),
                _sgml_codes("\""))
            error.argv[1] = buf
        else
            error.argv[1] = m
        end

        error.severity = (e == ERC_SYNTAX_WARNING ? ERS_WARNING : ERS_ERROR)
        e = ERC_SYNTAX_ERROR
    elseif e == ERC_DOMAIN
        expected = _sgml_wstr(args[1])
        found = str_summary(_sgml_wstr(args[2]), 25)

        _sgml_swprintf(buf, maxbuf, _sgml_codes("Expected type "), expected,
            _sgml_codes(", found \""), found,
            _sgml_codes("\""))
        error.argv[1] = buf
        error.severity = ERS_ERROR
        e = (dtdmode ? ERC_SYNTAX_ERROR : ERC_VALIDATE)
    elseif e == ERC_REDEFINED
        error.argv[1] = _sgml_wstr(args[1])     # type
        error.argv[2] = _sgml_wstr(args[2])     # name
        error.severity = ERS_STYLE
    elseif e == ERC_EXISTENCE
        error.argv[1] = _sgml_wstr(args[1])     # type
        error.argv[2] = _sgml_wstr(args[2])     # name
        error.severity = ERS_ERROR
    elseif e == ERC_VALIDATE
        error.argv[1] = _sgml_wstr(args[1])     # message
        error.severity = ERS_WARNING
    elseif e == ERC_OMITTED_CLOSE || e == ERC_OMITTED_OPEN || e == ERC_NOT_OPEN ||
        e == ERC_NOT_ALLOWED ||
        e == ERC_NOT_ALLOWED_PCDATA
        element = _sgml_wstr(args[1])           # element, or the cdata buffer

        if e == ERC_OMITTED_CLOSE
            _sgml_swprintf(
                buf,
                maxbuf,
                _sgml_codes("Inserted omitted end-tag for \""),
                element,
                _sgml_codes("\"")
            )
        elseif e == ERC_OMITTED_OPEN
            _sgml_swprintf(buf, maxbuf, _sgml_codes("Inserted omitted start-tag for \""),
                element,
                _sgml_codes("\""))
        elseif e == ERC_NOT_OPEN
            _sgml_swprintf(buf, maxbuf, _sgml_codes("Ignored end-tag for \""), element,
                _sgml_codes("\" which is not open"))
        elseif e == ERC_NOT_ALLOWED
            _sgml_swprintf(
                buf,
                maxbuf,
                _sgml_codes("Element \""),
                element,
                _sgml_codes("\" not allowed here")
            )
        else
            _sgml_swprintf(buf, maxbuf, _sgml_codes("#PCDATA (\""),
                str_summary(element, 25),
                _sgml_codes("\") not allowed here"))
        end
        error.argv[1] = buf
        error.severity = ERS_WARNING
        e = ERC_VALIDATE
    elseif e == ERC_NO_ATTRIBUTE || e == ERC_NO_ATTRIBUTE_VALUE
        elem = _sgml_wstr(args[1])              # element
        attr = _sgml_wstr(args[2])              # attribute, or attribute value

        _sgml_swprintf(buf, maxbuf, _sgml_codes("Element \""), elem,
            _sgml_codes(
                if e == ERC_NO_ATTRIBUTE
                    "\" has no attribute \""
                else
                    "\" has no attribute with value \""
                end
            ), attr, _sgml_codes("\""))
        error.argv[1] = buf
        error.severity = ERS_WARNING

        e = ERC_VALIDATE
    elseif e == ERC_NO_VALUE
        error.argv[1] = _sgml_codes("entity value")
        error.argv[2] = _sgml_wstr(args[1])     # entity

        error.severity = ERS_ERROR
        e = ERC_EXISTENCE
    elseif e == ERC_NO_DOCTYPE
        doctype = _sgml_wstr(args[1])           # element
        file = _sgml_wstr(args[2])              # DTD file

        _sgml_swprintf(buf, maxbuf, _sgml_codes("No <!DOCTYPE ...>, assuming \""), doctype,
            _sgml_codes("\" from DTD file \""), _sgml_percent_s(file), _sgml_codes("\""))
        error.argv[1] = buf
        error.severity = ERS_WARNING

        e = ERC_VALIDATE
    elseif e == ERC_NO_CATALOGUE
        error.argv[1] = _sgml_codes("catalogue file")
        error.argv[2] = _sgml_wstr(args[1])     # catalogue file (a `char *`)
        error.severity = ERS_WARNING
        e = ERC_EXISTENCE
    end

    error.id = e
    format_message(error)

    closure = p === nothing ? nothing : p.closure
    if p !== nothing && p.on_error && closure !== nothing
        sgml_on_error(closure, p, error)
    else
        msg = error.message
        msg === nothing || println(
            _std_io(Base.stderr, 2), "SGML: ", String(Char[Char(c) for c in msg])
        )
    end

    return false
end

# ── client call-backs ─────────────────────────────────────────────────────────────

# PORT: parser.h _dtd_parser as sgml_on_begin_element
function sgml_on_begin_element end
# PORT: parser.h _dtd_parser as sgml_on_end_element
function sgml_on_end_element end
# PORT: parser.h _dtd_parser as sgml_on_data
function sgml_on_data end
# PORT: parser.h _dtd_parser as sgml_on_entity
function sgml_on_entity end
# PORT: parser.h _dtd_parser as sgml_on_pi
function sgml_on_pi end
# PORT: parser.h _dtd_parser as sgml_on_error
function sgml_on_error end
# PORT: parser.h _dtd_parser as sgml_on_decl
function sgml_on_decl end
# PORT: parser.h _dtd_parser as sgml_on_xmlns
function sgml_on_xmlns end
