# UPSTREAM: swipl-devel packages/xpce/src/gra/link.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: link.c initialiseLink
@pce function initialiseLink(
    link::Link, from::Name, to::Name, line::Line, cl::Class
)::status
    isDefault(from) && (from = NAME_link)

    @assign link from from
    @assign link to (isDefault(to) ? from : to)
    @assign link line (isDefault(line) ? newObject(GD.ClassLine) : line)
    @assign link connection_class cl

    return SUCCEED
end

# ── connection ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: link.c getConnectionLink
"Lazy binding: fixes save/load!"
@pce function getConnectionLink(
    link::Link, gr::Graphical, gr2::Graphical, from::Name, to::Name
)::Union{Nothing, Connection}
    if !instanceOfObject(link.connection_class, GD.ClassClass)
        @assign link connection_class GD.ClassConnection
    end

    return newObject(link.connection_class, gr, gr2, link, from, to)
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: link.c T_connection as T_connection_link
const T_connection_link = [
    "from=graphical", "to=graphical", "from_handle=[name]", "to_handle=[name]"
]
# PORT: link.c T_initialise as T_initialise_link
const T_initialise_link = [
    "handle_kind1=[name]", "handle_kind2=[name]", "line=[line]", "connection_class=[class]"
]

# PORT: link.c var_link
const var_link = vardecl[
    IV(NAME_line, "line", IV_GET, NAME_appearance, "Line (with pen, arrows, etc.)"),
    IV(NAME_from, "name", IV_BOTH, NAME_relation, "Name of valid handles at `from' side"),
    IV(NAME_to, "name", IV_BOTH, NAME_relation, "Name of valid handles at `to' side"),
    IV(
        NAME_connectionClass, "[class]", IV_BOTH,
        NAME_relation, "Class used by <-connection"
    )
]

# PORT: link.c send_link
const send_link = senddecl[
    SM(
    NAME_initialise, 4, T_initialise_link, initialiseLink,
    DEFAULT, "Create from handle names, line"
),
]

# PORT: link.c get_link
const get_link = getdecl[
    GM(
    NAME_connection, 4, "connection", T_connection_link, getConnectionLink,
    NAME_relation, "Instantiate the link by creating a connection"
),
]

# PORT: link.c rc_link
const rc_link = nothing

# PORT: link.c link_termnames
const link_termnames = Name[NAME_from, NAME_to, NAME_line]

# PORT: link.c link_decls
const link_decls = ClassDecl(var_link, send_link, get_link, rc_link, 3, link_termnames)

# PORT: link.c makeClassLink
@pce function makeClassLink(class::Class)::status
    declareClass(class, link_decls)
    delegateClass(class, NAME_line)

    return SUCCEED
end
