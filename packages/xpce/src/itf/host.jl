# UPSTREAM: swipl-devel packages/xpce/src/itf/host.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: host.c initialiseHost
@pce function initialiseHost(h::Host, which::Name)::status
    @assign h system which
    @assign h callBack ON
    @assign h language NAME_prolog
    @assign h messages newObject(GD.ClassChain)

    return SUCCEED
end

# PORT: host.c callHostv
@pce function callHostv(
    host::Host, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    for n in 1:argc
        isObject(argv[n]) && addCodeReference(argv[n])
    end

    rval = hostSend(host, selector, argc, argv)

    for n in 1:argc
        isObject(argv[n]) && !isFreedObj(argv[n]) && delCodeReference(argv[n])
    end

    return rval
end

# PORT: host.c getCallHostv
@pce function getCallHostv(
    host::Host, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    for n in 1:argc
        isObject(argv[n]) && addCodeReference(argv[n])
    end

    rval = hostGet(host, selector, argc, argv)

    for n in 1:argc
        isObject(argv[n]) && !isFreedObj(argv[n]) && delCodeReference(argv[n])
    end

    return rval
end

# PORT: host.c catchAllHostv
@pce function catchAllHostv(
    h::Host, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    if h.callBack == ON
        rval = callHostv(h, selector, argc, argv)
        if !rval && GD.PCE.last_error == NAME_noBehaviour
            @assign GD.PCE last_error NIL
        end

        return rval
    else
        av = PceAny[h, selector]
        for ac in 1:argc
            push!(av, argv[ac])
        end

        return appendChain(h.messages, newObjectv(GD.ClassMessage, argc + 2, av))
    end
end

# PORT: host.c getCatchAllHostv
@pce function getCatchAllHostv(
    h::Host, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    if h.callBack == OFF
        errorPce(h, NAME_noCallBack)
        return nothing
    end

    rval = getCallHostv(h, selector, argc, argv)
    if rval === nothing && GD.PCE.last_error == NAME_noBehaviour
        @assign GD.PCE last_error NIL
    end

    return rval
end

# PORT: host.c getMessageHost
@pce function getMessageHost(h::Host)::Union{Nothing, Message}
    oldBack = h.callBack

    @assign h callBack OFF

    while true
        msg = getHeadChain(h.messages)
        if msg !== nothing
            @assign h callBack oldBack

            addCodeReference(msg)
            deleteHeadChain(h.messages)
            delCodeReference(msg)
            pushAnswerObject(msg)

            return msg
        end

        dispatchDisplayManager(TheDisplayManager(), DEFAULT, DEFAULT)
    end
end

# ── class declaration ─────────────────────────────────────────

# PORT: host.c T_name_any_XXX as T_name_any_XXX_host
const T_name_any_XXX_host = ["name", "any|host_data ..."]
# PORT: host.c T_name_unchecked_XXX as T_name_unchecked_XXX_host
const T_name_unchecked_XXX_host = ["name", "unchecked ..."]
# PORT: host.c T_sendCall as T_sendCall_host
const T_sendCall_host = ["name|host_data", "unchecked ..."]

# PORT: host.c var_host
const var_host = vardecl[
    IV(
        NAME_language, "{prolog,lisp,c}", IV_BOTH,
        NAME_host, "Host language pce is connected to"
    ),
    IV(
        NAME_system, "name", IV_BOTH,
        NAME_host, "Identifier name of host language"
    ),
    IV(
        NAME_callBack, "bool", IV_BOTH,
        NAME_callback, "Queue messages or invoke asynchronously"
    ),
    IV(
        NAME_messages, "chain*", IV_GET,
        NAME_callback, "Message queue"
    )
]

# PORT: host.c send_host
const send_host = senddecl[
    SM(
        NAME_initialise, 1, "name=name", initialiseHost,
        DEFAULT, "Create host from name"
    ),
    SM(
        NAME_call, 2, T_sendCall_host, callHostv,
        NAME_callback, "Invoke a host defined send operation"
    ),
    SM(
        NAME_catchAll, 2, T_name_any_XXX_host, catchAllHostv,
        NAME_callback, "Call procedure on host"
    )
]

# PORT: host.c get_host
const get_host = getdecl[
    GM(
        NAME_call, 2, "unchecked", T_name_unchecked_XXX_host, getCallHostv,
        NAME_callback, "Invoke a host defined get_method"
    ),
    GM(
        NAME_catchAll, 2, "any", T_name_any_XXX_host, getCatchAllHostv,
        NAME_callback, "Call function on host"
    ),
    GM(
        NAME_message, 0, "message", nothing, getMessageHost,
        NAME_callback, "Read next message from queue"
    )
]

# PORT: host.c rc_host
const rc_host = nothing

# PORT: host.c host_termnames
const host_termnames = Name[NAME_system]

# PORT: host.c host_decls
const host_decls = ClassDecl(var_host, send_host, get_host, rc_host, 1, host_termnames)

# PORT: host.c makeClassHost
@pce function makeClassHost(class::Class)::status
    declareClass(class, host_decls)
    saveStyleClass(class, NAME_external)

    GD.HOST = globalObject(NAME_host, GD.ClassHost, NAME_unknown)
    protectObject(GD.HOST)

    return SUCCEED
end

# PORT: host.c HostObject
@pce function HostObject()::Union{Nothing, Host}
    isdefined(GD, :HOST) && return GD.HOST

    return findGlobal(NAME_host)
end
