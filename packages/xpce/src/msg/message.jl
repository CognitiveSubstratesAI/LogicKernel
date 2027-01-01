# UPSTREAM: swipl-devel packages/xpce/src/msg/message.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: message.c initialiseMessagev
@pce function initialiseMessagev(
    msg::Message, rec::PceAny, sel::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    @assign msg receiver rec
    @assign msg selector sel
    @assign msg arg_count toInt(argc)

    if argc == 0
    elseif argc == 1
        @assign msg arguments argv[1]
    else
        @assign msg arguments newObjectv(GD.ClassCodeVector, argc, argv)
    end

    getHostContext = GD.TheCallbackFunctions.getHostContext
    if getHostContext !== nothing
        context::PceAny = callField(PceAny, getHostContext, rec)
        @assign msg context context
    end

    return initialiseCode(msg)
end

# PORT: message.c getArityMessage
@pce function getArityMessage(msg::Message)::PceInt
    return add(TWO, msg.arg_count)
end

# PORT: message.c getArgMessage
@pce function getArgMessage(msg::Message, arg::PceInt)::PceAny
    n = valInt(arg)

    if n == 1
        return msg.receiver
    elseif n == 2
        return msg.selector
    else
        (n < 1 || n > valInt(getArityMessage(msg))) && return nothing
        if msg.arg_count == ONE
            return msg.arguments
        else
            return (PceVector(msg.arguments).elements::Vector{PceAny})[n - 2]
        end
    end
end

# PORT: message.c argumentMessage
@pce function argumentMessage(msg::Message, n::PceInt, val::PceAny)::status
    i = valInt(n)

    (i < 1 || i > valInt(getArityMessage(msg))) && return FAIL
    if msg.arg_count == ONE
        @assign msg arguments val
    end

    return elementVector(PceVector(msg.arguments), n, val)
end

# PORT: message.c getArgumentMessage
@pce function getArgumentMessage(msg::Message, n::PceInt)::PceAny
    i = valInt(n)

    (i < 1 || i > valInt(getArityMessage(msg))) && return nothing
    msg.arg_count == ONE && return msg.arguments
    return (PceVector(msg.arguments).elements::Vector{PceAny})[i]
end

# PORT: message.c ExecuteMessage
@pce function ExecuteMessage(msg::Message)::status
    savedcontext::PceAny = NIL
    rval::status = FAIL

    setHostContext = GD.TheCallbackFunctions.setHostContext
    if notNil(msg.context) && setHostContext !== nothing
        savedcontext = callField(PceAny, setHostContext, msg.context)
    else
        savedcontext = NIL
    end

    receiver = expandCodeArgument(msg.receiver)
    receiver === nothing && @goto out
    selector = checkSelector(msg.selector)
    selector === nothing && @goto out

    if msg.arg_count == ZERO
        return sendv(receiver, selector, 0, PceAny[])
    elseif msg.arg_count == ONE
        arg = expandCodeArgument(msg.arguments)
        arg === nothing && @goto out
        rval = sendv(receiver, selector, 1, PceAny[arg])
    else
        arguments = PceVector(msg.arguments)
        argc = valInt(arguments.size)
        argv = Vector{PceAny}(nothing, argc)
        elms = arguments.elements

        for n in 1:argc
            argv[n] = expandCodeArgument((elms::Vector{PceAny})[n])
            argv[n] === nothing && @goto out
        end

        rval = sendv(receiver, selector, argc, argv)
    end

    @label out
    if notNil(savedcontext)
        callField(PceAny, setHostContext::Function, savedcontext)
    end

    return rval
end

# ── class message ───────────────────────────────────────────────────────────────────

# PORT: message.c T_argument as T_argument_message
const T_argument_message = ["index=int", "value=any|function"]
# PORT: message.c T_initialise as T_initialise_message
const T_initialise_message = [
    "receiver=object|function", "selector=name|function", "argument=any|function ..."
]
# PORT: message.c var_message
const var_message = vardecl[
    IV(
        NAME_receiver, "object|function", IV_BOTH, NAME_storage, "Receiver of the operation"
    ),
    IV(NAME_selector, "name|function", IV_BOTH, NAME_storage, "Name of the operation"),
    IV(NAME_argCount, "0..", IV_GET, NAME_storage, "Argument-count"),
    IV(
        NAME_arguments,
        "code_vector|any|function*",
        IV_GET,
        NAME_storage,
        "Vector of arguments"
    ),
    IV(NAME_context, "any*", IV_GET, NAME_storage, "Host context information")
]
# PORT: message.c send_message
const send_message = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteMessage, DEFAULT, "Send the message"),
    SM(
        NAME_initialise,
        3,
        T_initialise_message,
        initialiseMessagev,
        DEFAULT,
        "Create from receiver, selector and args"
    ),
    SM(
        NAME_argument,
        2,
        T_argument_message,
        argumentMessage,
        NAME_argument,
        "Set nth-1 argument"
    )
]
# PORT: message.c get_message
const get_message = getdecl[
    GM(
        NAME_Arg,
        1,
        "any|function",
        "int",
        getArgMessage,
        DEFAULT,
        "Nth-1 argument for term description"
    ),
    GM(
        NAME_Arity,
        0,
        "int",
        nothing,
        getArityMessage,
        DEFAULT,
        "Arity for term description"
    ),
    GM(
        NAME_argument,
        1,
        "value=any|function",
        "index=int",
        getArgumentMessage,
        NAME_argument,
        "Nth-1 argument"
    )
]
# PORT: message.c rc_message
const rc_message = nothing
# PORT: message.c message_decls
const message_decls = @ClassDecl(
    var_message, send_message, get_message, rc_message, ARGC_UNKNOWN, nothing
)

# PORT: message.c makeClassMessage
@pce function makeClassMessage(class::Class)::status
    return declareClass(class, message_decls)
end
