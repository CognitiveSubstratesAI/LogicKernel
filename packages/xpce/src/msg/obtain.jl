# UPSTREAM: swipl-devel packages/xpce/src/msg/obtain.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# Note: it is highly dubious that the ->execute_method can both be a send and a get method. For the moment we will leave this.

# PORT: obtain.c initialiseObtainv
@pce function initialiseObtainv(
    obt::Obtain, receiver::PceAny, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    @assign obt receiver receiver
    @assign obt selector selector
    if argc != 0
        @assign obt arguments newObjectv(GD.ClassCodeVector, argc, argv)
    end

    getHostContext = GD.TheCallbackFunctions.getHostContext
    if getHostContext !== nothing
        context::PceAny = callField(PceAny, getHostContext, receiver)
        @assign obt context context
    end

    return initialiseFunction(obt)
end

# PORT: obtain.c getArityObtain
@pce function getArityObtain(msg::Obtain)::PceInt
    if isNil(msg.arguments)
        return TWO
    else
        return add(msg.arguments.size, TWO)
    end
end

# PORT: obtain.c getArgObtain
@pce function getArgObtain(msg::Obtain, arg::PceInt)::PceAny
    n = valInt(arg)

    if n == 1
        return msg.receiver
    elseif n == 2
        return msg.selector
    else
        (n < 1 || n > valInt(getArityObtain(msg))) && return nothing
        return (msg.arguments.elements::Vector{PceAny})[n - 2]
    end
end

# PORT: obtain.c getExecuteObtain
@pce function getExecuteObtain(obt::Obtain)::PceAny
    rval::PceAny = nothing
    savedcontext::PceAny = NIL

    setHostContext = GD.TheCallbackFunctions.setHostContext
    if notNil(obt.context) && setHostContext !== nothing
        savedcontext = callField(PceAny, setHostContext, obt.context)
    else
        savedcontext = NIL
    end

    receiver = expandCodeArgument(obt.receiver)
    receiver === nothing && @goto out
    selector = checkSelector(obt.selector)
    selector === nothing && @goto out

    if isNil(obt.arguments)
        rval = getv(receiver, selector, 0, PceAny[])
    else
        argc = valInt(obt.arguments.size)
        argv = Vector{PceAny}(nothing, argc)
        elms = obt.arguments.elements

        for n in 1:argc
            argv[n] = expandCodeArgument((elms::Vector{PceAny})[n])
            argv[n] === nothing && @goto out
        end

        rval = getv(receiver, selector, argc, argv)
    end

    @label out
    if notNil(savedcontext)
        callField(PceAny, setHostContext::Function, savedcontext)
    end

    return rval
end

# ── class ? ─────────────────────────────────────────────────────────────────────────

# PORT: obtain.c T_initialise as T_initialise_obtain
const T_initialise_obtain = [
    "receiver=object|function", "selector=name|function", "argument=any|function ..."
]
# PORT: obtain.c var_obtain
const var_obtain = vardecl[
    IV(
        NAME_receiver, "object|function", IV_NONE, NAME_storage, "Receiver of the operation"
    ),
    IV(NAME_selector, "name|function", IV_NONE, NAME_storage, "Name of the operation"),
    IV(NAME_arguments, "code_vector*", IV_NONE, NAME_storage, "Vector of arguments"),
    IV(NAME_Context, "any*", IV_GET, NAME_storage, "Host context information")
]
# PORT: obtain.c send_obtain
const send_obtain = senddecl[
    SM(
    NAME_initialise,
    3,
    T_initialise_obtain,
    initialiseObtainv,
    DEFAULT,
    "Create from receiver, selector and args"
),
]
# PORT: obtain.c get_obtain
const get_obtain = getdecl[
    GM(
        NAME_Arg,
        1,
        "unchecked",
        "int",
        getArgObtain,
        DEFAULT,
        "Nth-1 argument of term instead of result's"
    ),
    GM(
        NAME_Arity,
        0,
        "int",
        nothing,
        getArityObtain,
        DEFAULT,
        "Arity of term instead of result's"
    ),
    GM(
        NAME_Execute,
        0,
        "unchecked",
        nothing,
        getExecuteObtain,
        DEFAULT,
        "Execute the get-operation"
    )
]
# PORT: obtain.c rc_obtain
const rc_obtain = nothing
# PORT: obtain.c obtain_decls
const obtain_decls = @ClassDecl(
    var_obtain, send_obtain, get_obtain, rc_obtain, ARGC_UNKNOWN, nothing
)

# PORT: obtain.c makeClassObtain
@pce function makeClassObtain(class::Class)::status
    return declareClass(class, obtain_decls)
end
