# UPSTREAM: swipl-devel packages/sgml/prolog.c @ 13697a6fbd5b
# UPSTREAM: swipl-devel packages/sgml/prolog.h @ 13697a6fbd5b
# UPSTREAM: swipl-devel packages/sgml/dtd2pl.c @ 13697a6fbd5b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2011, University of Amsterdam
#
# S13SGMLTOOL (packages/sgml/prolog.c): the DTD printed as Prolog facts, and the program dtd2pl around it
# (`dtd2pl [-xml|-sgml] file.dtd`). The C's global `errors` and its standard streams are the fields of
# `dtd2pl_printer`. Every text is written through one stream in one encoding.

# PORT: prolog.h DTD2PL_VERSION
const DTD2PL_VERSION = "0.1, March 2000"

# PORT: prolog.h PL_PRINT_PENTITIES
const PL_PRINT_PENTITIES = 0x001
# PORT: prolog.h PL_PRINT_ENTITIES
const PL_PRINT_ENTITIES = 0x002
# PORT: prolog.h PL_PRINT_ELEMENTS
const PL_PRINT_ELEMENTS = 0x004
# PORT: prolog.h PL_PRINT_ATTRIBUTES
const PL_PRINT_ATTRIBUTES = 0x008
# PORT: prolog.h PL_PRINT_ALL
const PL_PRINT_ALL =
    PL_PRINT_PENTITIES | PL_PRINT_ENTITIES | PL_PRINT_ELEMENTS | PL_PRINT_ATTRIBUTES

# PORT: prolog.c errors as dtd2pl_printer
# DIVERGES: the C's global counter and its standard streams are fields; `O` and `E` are the types of the two streams, each an `IO`.
mutable struct dtd2pl_printer{O, E}
    out::O
    err::E
    errors::Int
end

# The text's characters, read as the bytes of the wide string (`(unsigned char const *)s`): byte `i`, from 0.
# PORT: prolog.c atomType as _dtd2pl_byte
_dtd2pl_byte(s::ichars, i::Int)::UInt32 = (sgml_at(s, (i >> 2) + 1) >> (8 * (i & 3))) & 0xff

# `wcschr(symbols, c) != NULL`; the terminating NUL of `symbols` is found too.
# PORT: prolog.c atomType as _dtd2pl_is_symbol
_dtd2pl_is_symbol(c::UInt32)::Bool = c == 0 || Char(c) in "#\$&*+-./:<=>?@\\^`~"

# Contributed by Richard O'Keefe.  Thanks!  The atom classes are pl-write.c's AT_* (the same values).
# PORT: prolog.c atomType
function atomType(s::ichars, len::Int)::Int
    iswlower_ = c -> ccall(:iswlower, Cint, (Cuint,), c) != 0
    iswalnum_ = c -> ccall(:iswalnum, Cint, (Cuint,), c) != 0
    u = i -> _dtd2pl_byte(s, i)

    if len == 0
        return AT_QUOTE
    elseif len == 1
        c = u(0)
        return if iswlower_(c)
            AT_LOWER
        elseif c == UInt32('.')
            AT_FULLSTOP
        elseif c == UInt32('!')
            AT_SOLO
        elseif c == UInt32(';')
            AT_SOLO
        elseif c == UInt32(',')
            AT_SOLO
        else
            AT_QUOTE
        end
    elseif len == 2
        u(0) == UInt32('[') && u(1) == UInt32(']') && return AT_SPECIAL
        u(0) == UInt32('{') && u(1) == UInt32('}') && return AT_SPECIAL
    end

    i = 0
    if iswlower_(u(0))
        while true
            i += 1
            len -= 1
            (len > 0 && (iswalnum_(u(i)) || u(i) == UInt32('_'))) || break
        end
        return len == 0 ? AT_LOWER : AT_QUOTE
    elseif _dtd2pl_is_symbol(u(0))
        while true
            i += 1
            len -= 1
            (len > 0 && _dtd2pl_is_symbol(u(i))) || break
        end
        return len == 0 ? AT_SYMBOL : AT_QUOTE
    else
        return AT_QUOTE
    end
end

# The text of the atom, quoted where its class needs it (`ringallo` is the garbage collector's).
# PORT: prolog.c atom
function atom(text::Union{Nothing, ichars})::String
    w = _sgml_wstr(text)                        # up to the NUL; `(null)` for NULL
    len = length(w)
    type = atomType(w, len)

    if type == AT_QUOTE || type == AT_FULLSTOP
        o = IOBuffer()
        wputc(Int('\''), o)
        for c in w
            if c == UInt32('\n')
                print(o, "\\n")
            elseif c == UInt32('\r')
                print(o, "\\r")
            elseif c == UInt32('\t')
                print(o, "\\t")
            elseif c == UInt32('\'')
                print(o, "\\'")
            else
                wputc(c, o)
            end
        end
        wputc(Int('\''), o)

        return String(take!(o))
    end

    o = IOBuffer()
    for c in w
        wputc(c, o)
    end
    return String(take!(o))
end

# PORT: prolog.c bool
bool(val::Bool)::String = val ? "true" : "false"

# PORT: prolog.c prolog_print_entity
function prolog_print_entity(pr::dtd2pl_printer, which::String, e::dtd_entity)::Nothing
    name = (e.name::dtd_symbol).name
    if e.type == ET_LITERAL
        print(pr.out, which, "(", atom(name), ", ", atom(e.value), ").\n")
    elseif e.type == ET_SYSTEM
        print(pr.out, which, "(", atom(name), ", system(", atom(e.exturl), ")).\n")
    elseif e.type == ET_PUBLIC
        print(pr.out, which, "(", atom(name), ", public(", atom(e.extid), ", ",
            atom(e.exturl), ")).\n")
    end
    return nothing
end

# PORT: prolog.c prolog_print_model
function prolog_print_model(pr::dtd2pl_printer, m::dtd_model)::Nothing
    if m.type == MT_PCDATA
        print(pr.out, "'#pcdata'")
    elseif m.type == MT_ELEMENT
        element = m.content_element::dtd_element
        print(pr.out, atom((element.name::dtd_symbol).name))
    else
        sep = if m.type == MT_AND
            " & "
        elseif m.type == MT_SEQ
            ", "
        elseif m.type == MT_OR
            "|"
        else
            error("prolog_print_model: assert(0)")
        end

        print(pr.out, "(")
        n = 0
        sub = m.content_group
        while sub !== nothing
            n > 0 && print(pr.out, sep)
            n += 1
            prolog_print_model(pr, sub)
            sub = sub.next
        end
        print(pr.out, ")")
    end

    # card:
    if m.cardinality == MC_OPT
        print(pr.out, "?")
    elseif m.cardinality == MC_REP
        print(pr.out, "*")
    elseif m.cardinality == MC_PLUS
        print(pr.out, "+")
    end
    return nothing
end

# PORT: prolog.c prolog_print_content
function prolog_print_content(pr::dtd2pl_printer, e::dtd_element)::Nothing
    def = e.structure::dtd_edef

    if def.type == C_EMPTY
        print(pr.out, "empty")
    elseif def.type == C_CDATA
        print(pr.out, "cdata")
    elseif def.type == C_RCDATA
        print(pr.out, "rcdata")
    elseif def.type == C_ANY
        print(pr.out, "any")
    else
        content = def.content
        if content !== nothing
            print(pr.out, "model(")
            prolog_print_model(pr, content)
            print(pr.out, ")")
        else
            print(pr.out, "[]")
            print(pr.err, "Warning: element ")
            _sgml_putws(pr.err, (e.name::dtd_symbol).name)
            print(pr.err, " has no content model\n")
            pr.errors += 1
        end
    end
    return nothing
end

# `istrblank` of prolog.c is the function of the same text in sgml2pl.jl.

# PORT: prolog.c print_listval
function print_listval(pr::dtd2pl_printer, type::Int, len::Int, text::ichars)::Nothing
    t = istrndup(text, len)

    if type == AT_NUMBERS
        _sgml_putws(pr.out, t)
    else
        print(pr.out, atom(t))
    end
    return nothing
end

# PORT: prolog.c prolog_print_attribute
function prolog_print_attribute(pr::dtd2pl_printer, e::dtd_element, at::dtd_attr)::Nothing
    out = pr.out
    print(out, "    attribute(", atom((e.name::dtd_symbol).name), ", ",
        atom((at.name::dtd_symbol).name), ", ")

    type = at.type                              # print type
    if type == AT_CDATA
        print(out, "cdata")
    elseif type == AT_ENTITY
        print(out, "entity")
    elseif type == AT_ENTITIES
        print(out, "entities")
    elseif type == AT_ID
        print(out, "id")
    elseif type == AT_IDREF
        print(out, "idref")
    elseif type == AT_IDREFS
        print(out, "list(idref)")
    elseif type == AT_NAME
        print(out, "name")
    elseif type == AT_NAMES
        print(out, "list(name)")
    elseif type == AT_NMTOKEN
        print(out, "nmtoken")
    elseif type == AT_NMTOKENS
        print(out, "list(nmtoken)")
    elseif type == AT_NOTATION
        print(out, "notation")
    elseif type == AT_NUMBER
        print(out, "number")
    elseif type == AT_NUMBERS
        print(out, "list(number)")
    elseif type == AT_NAMEOF
        print(out, "nameof([")
        n = 0
        nl = at.typeex_nameof
        while nl !== nothing
            n > 0 && print(out, ", ")
            n += 1
            print(out, atom((nl.value::dtd_symbol).name))
            nl = nl.next
        end
        print(out, "])")
    elseif type == AT_NUTOKEN
        print(out, "nutoken")
    elseif type == AT_NUTOKENS
        print(out, "list(nutoken)")
    end

    print(out, ", ")                            # print default
    def = at.def
    if def == AT_REQUIRED
        print(out, "required")
    elseif def == AT_CURRENT
        print(out, "current")
    elseif def == AT_CONREF
        print(out, "conref")
    elseif def == AT_IMPLIED
        print(out, "implied")
    elseif def == AT_DEFAULT || def == AT_FIXED
        print(out, def == AT_DEFAULT ? "default" : "fixed", "(")

        if type == AT_CDATA
            print(out, atom(at.att_def_cdata))
        elseif type == AT_NUMBER
            name = at.att_def_name              # `att_def` is a union: the word the NUMBER default was stored in
            print(out, name === nothing ? at.att_def_number : _sgml_address(name))
        elseif type == AT_NAME || type == AT_NUTOKEN || type == AT_NMTOKEN
            print(out, atom((at.att_def_name::dtd_symbol).name))
        else
            at.islist || error("prolog_print_attribute: assert(0)")
            val::ichars = at.att_def_list::Vector{ichar}
            an = 0

            print(out, "[")
            e_ = istrblank(val)
            while e_ !== nothing
                if length(e_) != length(val)    # else: skip spaces
                    an > 0 && print(out, ", ")
                    an += 1
                    print_listval(pr, type, length(val) - length(e_), val)
                end
                val = @view e_[2:end]
                e_ = istrblank(val)
            end
            an > 0 && print(out, ", ")
            print_listval(pr, type, istrlen(val), val)
            print(out, "]")
        end

        print(out, ")")
    end

    print(out, ").\n")
    return nothing
end

# PORT: prolog.c prolog_print_element
function prolog_print_element(pr::dtd2pl_printer, e::dtd_element, flags::Integer)::Nothing
    name = (e.name::dtd_symbol).name
    nbuf = istrupper(_sgml_wstr(name))          # a copy

    print(pr.out, "\n% Element <")
    _sgml_putws(pr.out, nbuf)
    print(pr.out, ">\n")

    def = e.structure
    if def !== nothing
        print(pr.out, "element(", atom(name), ", omit(", bool(def.omit_open), ", ",
            bool(def.omit_close), "), ")
        prolog_print_content(pr, e)
        print(pr.out, ").\n")

        el = def.excluded
        while el !== nothing
            other = (el.value::dtd_element).name::dtd_symbol
            print(pr.out, "exclude(", atom(name), ", ", atom(other.name), ").\n")
            el = el.next
        end
        el = def.included
        while el !== nothing
            other = (el.value::dtd_element).name::dtd_symbol
            print(pr.out, "include(", atom(name), ", ", atom(other.name), ").\n")
            el = el.next
        end

        if (flags & PL_PRINT_ATTRIBUTES) != 0
            al = e.attributes
            while al !== nothing
                prolog_print_attribute(pr, e, al.attribute::dtd_attr)
                al = al.next
            end
        end
    else
        print(pr.err, "Warning: element ")
        _sgml_putws(pr.err, name)
        print(pr.err, " has no definition\n")
        pr.errors += 1
    end
    return nothing
end

# DIVERGES: the whole document type name is written in the first comment line and in the module line, through the one stream.
# PORT: prolog.c prolog_print_dtd
function prolog_print_dtd(
    d::dtd, flags::Integer; out::IO=stdout, err::IO=stderr
)::Bool
    pr = dtd2pl_printer(out, err, 0)

    d.doctype === nothing && print(err, "DTD has no document type\n")

    now = Ref{Int}(0)
    ccall(:time, Int, (Ref{Int},), now)

    if flags == 0
        flags = PL_PRINT_ALL
    end

    doctype = IOBuffer()
    _sgml_putws(doctype, d.doctype)
    doctype_s = String(take!(doctype))

    print(out, "/*  This file represents the SGML DOCTYPE \"", doctype_s, "\"\n")
    print(out, "    converted using dtd2pl version ", DTD2PL_VERSION, "\n")
    print(out, "    Conversion date: ",
        unsafe_string(ccall(:ctime, Ptr{UInt8}, (Ref{Int},), now)), "\n\n")
    print(out, "    dtd2pl is written by Jan Wielemaker\n")
    print(out, "    E-mail: jan@swi.psy.uva.nl\n")
    print(out, "*/\n\n")

    print(out, ":- module(", doctype_s, "_dtd, []).\n\n")
    print(out, ":- op(100, xf,  ?).\n")
    print(out, ":- op(100, xf,  +).\n")
    print(out, ":- op(100, xf,  *).\n")
    print(out, ":- op(200, xfy, &).\n")

    print(out, "\n")
    print(out, ":- discontiguous\n")
    print(out, "\tattribute/4,\n")
    print(out, "\telement/3,\n")
    print(out, "\texclude/2,\n")
    print(out, "\tinclude/2.\n")

    if (flags & PL_PRINT_PENTITIES) != 0
        print(out, "\n")
        et = d.pentities
        while et !== nothing
            prolog_print_entity(pr, "parameter_entity", et)
            et = et.next
        end
    end

    if (flags & PL_PRINT_ENTITIES) != 0
        print(out, "\n")
        et = d.entities
        while et !== nothing
            prolog_print_entity(pr, "entity", et)
            et = et.next
        end
    end

    if (flags & PL_PRINT_ELEMENTS) != 0
        print(out, "\n")
        e = d.elements
        while e !== nothing
            prolog_print_element(pr, e, flags)
            e = e.next
        end
    end

    if pr.errors != 0
        print(err, "Warning: DTD contained ", pr.errors, " errors\n")
        return false
    end

    return true
end

# DIVERGES: a library function cannot end the process: it returns the exit status. The program's name is an
# argument of `usage` (the C's global `program`).
# PORT: dtd2pl.c usage as dtd2pl_usage
function dtd2pl_usage(program::String, err::IO)::Nothing
    print(err, "Usage: ", program, " [-xml|sgml] file.dtd\n")
    return nothing
end

# `argv[1]` is the program, as `argv[0]` in C; `init_ring` is the garbage collector's.
# PORT: dtd2pl.c main as dtd2pl_main
function dtd2pl_main(argv::Vector{String}; out::IO=stdout, err::IO=stderr)::Int
    dialect = DL_SGML
    program = argv[1]
    args = argv[2:end]

    while !isempty(args) && startswith(args[1], "-")
        if args[1] == "-xml"
            dialect = DL_XML
        elseif args[1] == "-sgml"
            dialect = DL_SGML
        else
            dtd2pl_usage(program, err)
            return 1
        end
        popfirst!(args)
    end

    if length(args) == 1
        ws = mb2wc(args[1])
        ws === nothing && return 1              # `perror("mbstowcs")`
        d = file_to_dtd(ws, _sgml_codes("test"), dialect)

        if d !== nothing
            prolog_print_dtd(d, PL_PRINT_ALL & ~PL_PRINT_PENTITIES; out=out, err=err)
            return 0
        end
    end

    dtd2pl_usage(program, err)
    return 1
end
