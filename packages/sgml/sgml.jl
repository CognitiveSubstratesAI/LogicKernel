# UPSTREAM: swipl-devel packages/sgml/sgml.c @ 8161f403ecdb
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2017, University of Amsterdam
#
# S13SGMLTOOL (packages/sgml/sgml.c): the standalone program `sgml [-xml] [-s] [-nodefs] [file.dtd] [file]`,
# which parses a document and writes one line per event. The C's globals are the fields of `sgml_program`, which
# is also the parser's client handle; its standard streams are the fields `out` and `err`.

# PORT: sgml.c program as sgml_program
# DIVERGES: the C's globals (program, nerrors, nwarnings, style_messages) and its standard streams are fields. `O` and `E` are the types of
# the two streams, each an `IO` (the C's `FILE *` is one type; Julia's streams are many, and a field of the abstract one has no fixed method).
mutable struct sgml_program{O, E}
    program::String
    nerrors::Int
    nwarnings::Int
    style_messages::Bool
    out::O
    err::E
end

# PORT: sgml.c usage
# DIVERGES: a library function cannot end the process: it returns EXIT_FAILURE and the caller returns it.
function usage(pg::sgml_program)::Int
    print(pg.err, "Usage: ", pg.program, " [-xml] [-s] [-nodefs] [file.dtd] [file]\n\n")
    print(pg.err,
        "\t-xml\tForce XML mode\n" *
        "\t-s\tSilent: only report errors and warnings\n" *
        "\t-style\tWarn about correct but dubious input\n" *
        "\t-nodefs\tDo not include defaulted attributes\n")
    return 1
end

# DIVERGES: the multibyte encoding is UTF-8 whatever the locale; a code point it cannot hold writes nothing.
# PORT: sgml.c wputc
function wputc(c::Integer, f::IO)::Int
    if 0 <= c <= 0x10ffff && !(0xd800 <= c <= 0xdfff)
        write(f, Char(c))
    end

    return Int(c)
end

# The text of a NUL-terminated wide string, as a `%ls` conversion writes it.
# PORT: sgml.c on_entity as _sgml_putws
function _sgml_putws(f::IO, s)::Nothing
    for c in _sgml_wstr(s)
        wputc(c, f)
    end

    return nothing
end

# `c` is the preceding character; the text ends after `e` characters, or at its NUL where `e` is `nothing`.
# PORT: sgml.c print_word
function print_word(
    p::dtd_parser, c::Char, s::ichars, e::Union{Nothing, Int}
)::Nothing
    f = (p.closure::sgml_program).out

    wputc(Int(c), f)
    n = e === nothing ? istrlen(s) : e
    if (p.dtd::dtd).case_sensitive
        for i in 1:n
            wputc(sgml_at(s, i), f)
        end
    else
        for i in 1:n
            wputc(ccall(:towupper, Cuint, (Cuint,), sgml_at(s, i)), f)
        end
    end

    return nothing
end

# PORT: sgml.c wprint_escaped
function wprint_escaped(f::IO, s::ichars, len::Int)::Nothing
    for i in 1:len
        x = sgml_at(s, i)

        if x >= UInt32(' ')
            if x == UInt32('\\')                        # \ --> \\
                wputc(x, f)
            end
            wputc(x, f)
        elseif x == UInt32('\t')
            wputc(x, f)                                 # \t
        elseif x == UInt32('\n')
            print(f, "\\n")                             # \n
        else
            print(f, "\\", string(x; base=8, pad=3))
        end
    end

    return nothing
end

# DIVERGES: the C writes to stdout; the stream is an argument here.
# PORT: sgml.c print_cdata
function print_cdata(f::IO, c::Char, a::sgml_attribute)::Nothing
    wputc(Int(c), f)
    text = a.value_textW
    text === nothing || wprint_escaped(f, text, a.value_number)
    wputc(Int('\n'), f)
    return nothing
end

# PORT: sgml.c print_close
function print_close(p::dtd_parser, e::dtd_element)::Bool
    print_word(p, ')', (e.name::dtd_symbol).name, nothing)
    wputc(Int('\n'), (p.closure::sgml_program).out)

    return true
end

# PORT: sgml.c atdef
struct atdef
    type::Int                                   # AT_*
    name::String                                # name
    islist::Bool                                # list-type
end

# PORT: sgml.c attrs
# The C's table ends in an entry with a NULL name; the length of the tuple ends it here.
const attrs = (
    atdef(AT_CDATA, "CDATA", false),
    atdef(AT_ENTITY, "ENTITY", false),
    atdef(AT_ENTITIES, "ENTITY", true),
    atdef(AT_ID, "ID", false),
    atdef(AT_IDREF, "IDREF", false),
    atdef(AT_IDREFS, "IDREF", true),
    atdef(AT_NAME, "NAME", false),
    atdef(AT_NAMES, "NAME", true),
    atdef(AT_NMTOKEN, "NMTOKEN", false),
    atdef(AT_NMTOKENS, "NMTOKEN", true),
    atdef(AT_NUMBER, "NUMBER", false),
    atdef(AT_NUMBERS, "NUMBER", true),
    atdef(AT_NUTOKEN, "NUTOKEN", false),
    atdef(AT_NUTOKENS, "NUTOKEN", true),
    atdef(AT_NOTATION, "NOTATION", false)
)

# PORT: sgml.c find_attrdef
function find_attrdef(type::Int)::atdef
    for ad in attrs
        ad.type == type && return ad
    end
    return error("find_attrdef: assert(0)")
end

# `istrblank` of sgml.c is the function of the same text in sgml2pl.jl.

# PORT: sgml.c print_open
function print_open(p::dtd_parser, e::dtd_element, argv::Vector{sgml_attribute})::Bool
    f = (p.closure::sgml_program).out

    for a in argv
        def = a.definition::dtd_attr
        print_word(p, 'A', (def.name::dtd_symbol).name, nothing)
        type = def.type
        if type == AT_CDATA
            print(f, " CDATA")
            print_cdata(f, ' ', a)
            continue                            # so we don't get two line breaks
        elseif type == AT_NUMBER
            print(f, " NUMBER ")
            text = a.value_textW
            if text !== nothing
                print_word(p, ' ', text, nothing)
            else
                print(f, a.value_number)
            end
        elseif type == AT_NAMEOF
            print(f, " NAME")
            print_word(p, ' ', a.value_textW::Vector{ichar}, nothing)
        else
            ad = find_attrdef(type)
            val::ichars = a.value_textW::Vector{ichar}

            print(f, " ", ad.name)
            if ad.islist
                while (n = istrblank(val)) !== nothing
                    if length(n) != length(val)
                        print_word(p, ' ', val, length(val) - length(n))
                    end
                    val = @view n[2:end]
                end
            end
            print_word(p, ' ', val, nothing)
        end
        wputc(Int('\n'), f)
    end
    print_word(p, '(', (e.name::dtd_symbol).name, nothing)
    wputc(Int('\n'), f)
    return true
end

# PORT: sgml.c print_data
function print_data(p::dtd_parser, type::Int, len::Int, data::ichars)::Bool
    f = (p.closure::sgml_program).out

    c = if type == EC_CDATA
        '-'
    elseif type == EC_NDATA
        'N'
    elseif type == EC_SDATA
        'S'
    else
        error("print_data: assert(0)")
    end
    wputc(Int(c), f)
    wprint_escaped(f, data, len)
    wputc(Int('\n'), f)
    return true
end

# DIVERGES: the name of the entity goes to the same stream as the other lines, in the same encoding.
# PORT: sgml.c on_entity
function on_entity(p::dtd_parser, e::Union{Nothing, dtd_entity}, chr::Int)::Bool
    f = (p.closure::sgml_program).out

    if e === nothing
        print(f, "&#", chr, ";\n")
    else
        print(f, "&")
        _sgml_putws(f, (e.name::dtd_symbol).name)
        print(f, ";\n")
    end
    return true
end

# PORT: sgml.c on_pi
function on_pi(p::dtd_parser, pi_::ichars)::Bool
    f = (p.closure::sgml_program).out

    wputc(Int('?'), f)
    wprint_escaped(f, pi_, istrlen(pi_))
    return true
end

# PORT: sgml.c file_location
function file_location(l::dtd_srcloc)::dtd_srcloc
    while l.parent !== nothing && l.type != IN_FILE
        l = l.parent::dtd_srcloc
    end
    return l
end

# DIVERGES: without a file name the C passes three arguments for six conversions; we write the three it has
# (the line, the column and the message).
# PORT: sgml.c on_error
function on_error(p::dtd_parser, error_::dtd_error)::Bool
    pg = p.closure::sgml_program
    l = file_location(error_.location::dtd_srcloc)

    d = (p.dtd::dtd).dialect
    dialect = if d == DL_SGML
        "sgml"
    elseif d == DL_XML
        "xml"
    else
        "xmlns"
    end

    local severity::String
    if error_.severity == ERS_STYLE
        severity = "Style"
        pg.style_messages || return true
    elseif error_.severity == ERS_WARNING
        severity = "Warning"
        pg.nwarnings += 1
    else
        severity = "Error"
        pg.nerrors += 1
    end

    f = pg.err
    print(f, pg.program, ": (", dialect, " mode) ", severity, ": ")
    name = l.name_file === nothing ? l.name_entity : l.name_file    # the C's union `name`
    if name !== nothing
        _sgml_putws(f, name)
        print(f, ":")
    end
    print(f, l.line, ":", l.linepos, " ")
    _sgml_putws(f, error_.plain_message)
    print(f, "\n")

    return true
end

# The C stores the addresses of the functions above in the parser; here the flag says the call-back is set and
# the methods `sgml_on_x` below are what the parser calls.
# PORT: sgml.c set_functions
function set_functions(p::dtd_parser{<:sgml_program}, output::Bool)::Nothing
    if output
        p.on_end_element = true
        p.on_begin_element = true
        p.on_data = true
        p.on_entity = true
        p.on_pi = true
    end
    p.on_error = true
    return nothing
end

# PORT: sgml.c set_functions as sgml_on_end_element
sgml_on_end_element(::sgml_program, p::dtd_parser{<:sgml_program}, e::dtd_element) =
    print_close(p, e)
# PORT: sgml.c set_functions as sgml_on_begin_element
sgml_on_begin_element(::sgml_program, p::dtd_parser{<:sgml_program}, e::dtd_element,
    atts::Vector{sgml_attribute})::Bool = print_open(p, e, atts)
# PORT: sgml.c set_functions as sgml_on_data
sgml_on_data(
    ::sgml_program, p::dtd_parser{<:sgml_program}, type::Int, len::Int, data::ichars
) =
    print_data(p, type, len, data)
# PORT: sgml.c set_functions as sgml_on_entity
sgml_on_entity(::sgml_program, p::dtd_parser{<:sgml_program}, e::Union{Nothing, dtd_entity},
    chr::Int) = on_entity(p, e, chr)
# PORT: sgml.c set_functions as sgml_on_pi
sgml_on_pi(::sgml_program, p::dtd_parser{<:sgml_program}, pi_::ichars)::Bool = on_pi(p, pi_)
# PORT: sgml.c set_functions as sgml_on_error
sgml_on_error(::sgml_program, p::dtd_parser{<:sgml_program}, error_::dtd_error) =
    on_error(p, error_)
# DIVERGES: `set_functions` leaves `on_decl` and `on_xmlns` NULL, so neither is called for this client; the parser's calls are
# compiled for it all the same and need a method.
# PORT: sgml.c set_functions as sgml_on_decl
sgml_on_decl(::sgml_program, p::dtd_parser{<:sgml_program}, decl::ichars)::Bool = true
# PORT: sgml.c set_functions as sgml_on_xmlns
sgml_on_xmlns(::sgml_program, p::dtd_parser{<:sgml_program}, ns::Union{Nothing, dtd_symbol},
    url::dtd_symbol)::Bool = true

# DIVERGES: the string is Julia's (already decoded); for an empty one the C reports `mbstowcs` and exits, we
# return `nothing` and the caller returns 1.
# PORT: sgml.c mb2wc
function mb2wc(s::AbstractString)::Union{Nothing, Vector{ichar}}
    isempty(s) && return nothing
    return _sgml_codes(String(s))
end

# `argv[1]` is the program, as `argv[0]` in C. The C casts narrow strings to `ichar *` for its comparisons of
# the extension and for the name "html"; we compare and pass the text itself.
# DIVERGES: a library function cannot end the process: it returns the exit status.
# PORT: sgml.c main as sgml_main
function sgml_main(argv::Vector{String}; out::IO=stdout, err::IO=stderr)::Int
    xml = false
    output = true
    nodefs = false                              # include defaulted attributes

    slash = findfirst('/', argv[1])
    pg = sgml_program(
        slash === nothing ? argv[1] : argv[1][nextind(argv[1], slash):end], 0, 0, false,
        out, err)
    if pg.program == "xml"
        xml = true
    end

    args = argv[2:end]                          # `shift`

    while !isempty(args) && startswith(args[1], "-")
        if args[1] == "-xml"
            xml = true
        elseif args[1] == "-s"
            output = false
        elseif args[1] == "-nodefs"
            nodefs = true
        elseif args[1] == "-style"
            pg.style_messages = true
        else
            return usage(pg)
        end
        popfirst!(args)
    end

    P = typeof(pg)                              # the client handle of this run's parser
    local p::dtd_parser{P}
    if !isempty(args)
        file = args[1]
        sl = findfirst('/', file)
        dot = findfirst('.', file)
        ext = dot === nothing || (sl !== nothing && sl > dot) ? "." : file[dot:end]
        iext = _sgml_codes(String(ext))

        if istrcaseeq(iext, _sgml_codes(".dtd"))
            doctype = mb2wc(file[1:prevind(file, dot::Int)])
            wfile = mb2wc(file)
            (doctype === nothing || wfile === nothing) && return 1

            p = new_dtd_parser(P, new_dtd(doctype))
            p.closure = pg
            load_dtd_from_file(p, wfile)
            popfirst!(args)
        elseif istrcaseeq(iext, _sgml_codes(".html")) ||
            istrcaseeq(iext, _sgml_codes(".htm"))
            p = new_dtd_parser(P, new_dtd(_sgml_codes("html")))
            p.closure = pg
            load_dtd_from_file(p, _sgml_codes("html.dtd"))
        elseif xml || istrcaseeq(iext, _sgml_codes(".xml"))
            d = new_dtd(nothing)

            set_dialect_dtd(d, nothing, DL_XML)
            p = new_dtd_parser(P, d)
        else
            p = new_dtd_parser(P, new_dtd(nothing))
        end
    else
        p = new_dtd_parser(P, new_dtd(nothing))
    end
    p.closure = pg

    if nodefs
        p.flags |= SGML_PARSER_NODEFS
    end

    if length(args) == 1
        set_functions(p, output)
        wfile = mb2wc(args[1])
        wfile === nothing && return 1
        sgml_process_file(p, wfile, 0)
        free_dtd_parser(p)
        if output && pg.nerrors == 0
            print(out, "C\n")
        end
        return 0
    elseif isempty(args)
        set_functions(p, output)
        set_file_dtd_parser(p, IN_FILE, _sgml_codes("stdin"))
        set_mode_dtd_parser(p, DM_DATA)
        stdin_ = ccall(:fdopen, Ptr{Cvoid}, (Cint, Cstring), 0, "rb")     # C `stdin`
        sgml_process_stream(p, stdin_, 0)
        free_dtd_parser(p)
        if output && pg.nerrors == 0 && pg.nwarnings == 0
            print(out, "C\n")
        end
        return 0
    else
        return usage(pg)
    end
end
