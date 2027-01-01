# UPSTREAM: swipl-devel packages/xpce/src/evt/handlergroup.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: handlergroup.c initialiseHandlerGroupv
@pce function initialiseHandlerGroupv(
    h::HandlerGroup, argc::Int, argv::AbstractVector
)::status
    @assign h members newObject(GD.ClassChain)
    @assign h active ON

    for i in 1:argc
        appendHandlerGroup(h, argv[i])
    end

    return SUCCEED
end

# PORT: handlergroup.c eventHandlerGroup
@pce function eventHandlerGroup(h::HandlerGroup, ev::EventObj)::status
    h.active == OFF && return FAIL

    @for_cell cell h.members begin
        qadSendv(cell.value, NAME_event, 1, PceAny[ev]) && return SUCCEED
    end

    return FAIL
end

# PORT: handlergroup.c appendHandlerGroup
@pce function appendHandlerGroup(h::HandlerGroup, r::Recogniser)::status
    return appendChain(h.members, r)
end

# PORT: handlergroup.c deleteHandlerGroup
@pce function deleteHandlerGroup(h::HandlerGroup, r::Recogniser)::status
    return deleteChain(h.members, r)
end

# PORT: handlergroup.c getArityHandlerGroup
@pce function getArityHandlerGroup(h::HandlerGroup)::PceInt
    return getSizeChain(h.members)
end

# PORT: handlergroup.c getArgHandlerGroup
@pce function getArgHandlerGroup(h::HandlerGroup, n::PceInt)::PceAny
    return getNth1Chain(h.members, n)
end

# ── class declaration ─────────────────────────────────

# PORT: handlergroup.c var_handlerGroup
const var_handlerGroup = vardecl[
    IV(NAME_members, "chain", IV_GET, NAME_list, "Members of the collection"),
]

# PORT: handlergroup.c send_handlerGroup
const send_handlerGroup = senddecl[
    SM(
        NAME_initialise, 1, "member=recogniser ...", initialiseHandlerGroupv,
        DEFAULT, "Create from given recognisers"
    ),
    SM(NAME_event, 1, "event", eventHandlerGroup, NAME_event, "Process an event"),
    SM(NAME_append, 1, "recogniser", appendHandlerGroup, NAME_list, "Append a recogniser"),
    SM(
        NAME_delete, 1, "recogniser", deleteHandlerGroup,
        NAME_list, "Delete first occurrence of recogniser"
    )
]

# PORT: handlergroup.c get_handlerGroup
const get_handlerGroup = getdecl[
    GM(
        NAME_Arg, 1, "recogniser", "int", getArgHandlerGroup,
        DEFAULT, "Nth-1 argument or term description"
    ),
    GM(
        NAME_Arity, 0, "int", nothing, getArityHandlerGroup,
        DEFAULT, "Arity of term description"
    )
]

# PORT: handlergroup.c rc_handlerGroup
const rc_handlerGroup = nothing

# PORT: handlergroup.c handlerGroup_decls
const handlerGroup_decls = ClassDecl(
    var_handlerGroup,
    send_handlerGroup,
    get_handlerGroup,
    rc_handlerGroup,
    ARGC_UNKNOWN,
    nothing
)

# PORT: handlergroup.c makeClassHandlerGroup
@pce function makeClassHandlerGroup(class::Class)::status
    return declareClass(class, handlerGroup_decls)
end
