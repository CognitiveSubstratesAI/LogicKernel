# UPSTREAM: swipl-devel packages/sgml/xmlns.c @ 13697a6fbd5b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2023, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13SG1 (packages/sgml/xmlns.c): the functions that need only the records. S13SP1: `xmlns_push`,
# `update_xmlns`, `xmlns_resolve_attribute` and `xmlns_resolve_element`, which call `dtd_add_symbol`
# and `gripe` of parser.c (parser.jl).

# PORT: xmlns.c xmlns_free
# DIVERGES: memory is the garbage collector's.
xmlns_free(list::Union{Nothing, xmlns})::Nothing = nothing

# PORT: xmlns.c xmlns_find
"The binding of the prefix `ns` (`nothing`: the default name space): the environments first (xmlns.c)."
function xmlns_find(p::dtd_parser, ns::Union{Nothing, dtd_symbol})::Union{Nothing, xmlns}
    env = p.environments
    while env !== nothing
        n = env.xmlns
        while n !== nothing
            n.name === ns && return n
            n = n.next
        end
        env = env.ns_parent                             # skip envs without xmlns
    end
    n = p.xmlns
    while n !== nothing
        n.name === ns && return n
        n = n.next
    end
    return nothing
end

# PORT: xmlns.c isxmlns
# DIVERGES: the pointer into `s` is a view of it.
function isxmlns(s::ichars, nschr::UInt32)::Union{Nothing, ichars}
    if sgml_at(s, 1) == UInt32('x') && sgml_at(s, 2) == UInt32('m') &&
        sgml_at(s, 3) == UInt32('l') &&
        sgml_at(s, 4) == UInt32('n') && sgml_at(s, 5) == UInt32('s')
        sgml_at(s, 6) == 0 && return @view s[6:end]         # implicit
        sgml_at(s, 6) == nschr && return @view s[7:end]
    end
    return nothing
end

# PORT: xmlns.c xmlns_push
function xmlns_push(p::dtd_parser, ns::ichars, url::ichars)::xmlns
    env = p.environments
    d = p.dtd::dtd
    n = sgml_at(ns, 1) != 0 ? dtd_add_symbol(d, ns) : nothing
    u = dtd_add_symbol(d, url)                  # TBD: ochar/ichar
    x = xmlns()

    x.name = n
    x.url = u

    if env !== nothing
        closure = p.closure
        if p.on_xmlns && closure !== nothing
            sgml_on_xmlns(closure, p, n, u)
        end

        x.next = env.xmlns
        env.xmlns = x
    else
        x.next = p.xmlns
        p.xmlns = x
    end

    return x
end

# PORT: xmlns.c update_xmlns
# `natts` is `length(atts)`.
function update_xmlns(p::dtd_parser, e::dtd_element, atts::Vector{sgml_attribute})::Nothing
    nschr = Int(((p.dtd::dtd).charfunc::dtd_charfunc).func[CF_NS + 1])      # :

    al = e.attributes
    while al !== nothing
        a = al.attribute::dtd_attr
        name = isxmlns((a.name::dtd_symbol).name, nschr % UInt32)   # TBD: flag when processing DTD
        if name !== nothing && a.type == AT_CDATA &&
            (a.def == AT_FIXED || a.def == AT_DEFAULT)
            xmlns_push(p, name, a.att_def_cdata::Vector{ichar})
        end
        al = al.next
    end

    for att in atts
        definition = att.definition::dtd_attr
        name = isxmlns((definition.name::dtd_symbol).name, nschr % UInt32)
        if name !== nothing && definition.type == AT_CDATA
            text = att.value_textW
            text === nothing || xmlns_push(p, name, text)
        end
    end
    return nothing
end

# the `if ( ns->url->name[0] ) *url = ns->url->name; else *url = NULL;` of the two resolve functions
function _xmlns_url(ns::xmlns)::Union{Nothing, Vector{ichar}}
    url = (ns.url::dtd_symbol).name
    return sgml_at(url, 1) != 0 ? url : nothing
end

# PORT: xmlns.c xmlns_resolve_attribute
# Result: TRUE/FALSE, `*local`, `*url`, `*prefix`.
# DIVERGES: the prefix buffer grows with the name; without an open environment there is no namespace of
# the element to qualify an attribute with (`url` is nothing).
function xmlns_resolve_attribute(
    p::dtd_parser, id::dtd_symbol
)::Tuple{Bool, ichars, Union{Nothing, Vector{ichar}}, Union{Nothing, Vector{ichar}}}
    d = p.dtd::dtd
    nschr = (d.charfunc::dtd_charfunc).func[CF_NS + 1]              # :
    buf = ichar[]
    name = id.name

    i = 1
    while sgml_at(name, i) != 0
        if sgml_at(name, i) == nschr
            push!(buf, ichar(0))
            localname = @view name[(i + 1):end]
            n = dtd_add_symbol(d, buf)

            if istrprefix(ichar['x', 'm', 'l', 0], buf)             # XML reserved namespaces
                return (true, localname, n.name, nothing)
            end
            ns = xmlns_find(p, n)
            ns !== nothing && return (true, localname, _xmlns_url(ns), n.name)
            # undefined namespace
            p.xml_no_ns == NONS_QUIET && return (true, localname, n.name, nothing)
            gripe(p, ERC_EXISTENCE, "namespace", n.name)
            return (false, localname, n.name, nothing)
        end
        push!(buf, sgml_at(name, i))
        i += 1
    end

    localname = @view name[1:end]
    url = nothing                                                   # no default namespace is defined

    if (p.flags & SGML_PARSER_QUALIFY_ATTS) != 0
        env = p.environments
        if env !== nothing
            ns = env.thisns
            ns === nothing || (url = _xmlns_url(ns))
        end
    end

    return (true, localname, url, nothing)
end

# PORT: xmlns.c xmlns_resolve_element
# Result: TRUE/FALSE, `*local`, `*url`, `*prefix`.
# DIVERGES: the prefix buffer grows with the name.
function xmlns_resolve_element(
    p::dtd_parser
)::Tuple{
    Bool,
    Union{Nothing, ichars},
    Union{Nothing, Vector{ichar}},
    Union{Nothing, Vector{ichar}}
}
    e = p.environments
    e === nothing && return (false, nothing, nothing, nothing)

    id = (e.element::dtd_element).name::dtd_symbol
    d = p.dtd::dtd
    nschr = (d.charfunc::dtd_charfunc).func[CF_NS + 1]              # :
    buf = ichar[]
    name = id.name

    i = 1
    while sgml_at(name, i) != 0
        if sgml_at(name, i) == nschr                                # explicit namespace
            push!(buf, ichar(0))
            localname = @view name[(i + 1):end]
            n = dtd_add_symbol(d, buf)
            prefix = n.name
            ns = xmlns_find(p, n)
            if ns !== nothing
                url = _xmlns_url(ns)
                e.thisns = ns                                       # default for attributes
                return (true, localname, url, prefix)
            end
            # undefined namespace
            e.thisns = xmlns_push(p, n.name, n.name)                # define implicitly
            p.xml_no_ns == NONS_QUIET && return (true, localname, n.name, prefix)
            gripe(p, ERC_EXISTENCE, "namespace", n.name)
            return (false, localname, n.name, prefix)
        end
        push!(buf, sgml_at(name, i))
        i += 1
    end

    localname = @view name[1:end]
    url = nothing                                                   # no default namespace is defined
    ns = xmlns_find(p, nothing)
    if ns !== nothing
        url = _xmlns_url(ns)
    end
    e.thisns = ns

    return (true, localname, url, nothing)
end
