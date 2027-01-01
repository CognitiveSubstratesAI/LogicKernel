# UPSTREAM: swipl-devel packages/xpce/src/msg/code.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: code.c initialiseCode
@pce function initialiseCode(c::Code)::status
    return initialiseProgramObject(c)
end

# PORT: code.c getConvertCode
@pce function getConvertCode(class::Class, q::QuoteFunction)::PceFunction
    return q.function
end

# PORT: code.c debugClassCode
@pce function debugClassCode(c::Code, cls::Name)::status
    if cls == NAME_user
        clearDFlag(c, D_SERVICE)
    else
        setDFlag(c, D_SERVICE)
    end

    return SUCCEED
end

# PORT: code.c getDebugClassCode
@pce function getDebugClassCode(c::Code)::Name
    if onDFlag(c, D_SERVICE)
        return NAME_service
    else
        return NAME_user
    end
end

# PORT: code.c forwardVarsCodev
@pce function forwardVarsCodev(
    c::Code, argc::Int, argv::AbstractVector{PceAny}
)::status
    rval::status = FAIL
    errors = 0

    @withLocalVars begin
        for i in 1:argc
            a = Assignment(argv[i])
            value = expandCodeArgument(a.value)

            if value !== nothing
                assignVar(a.var, value, NAME_local)
                if a.var == GD.RECEIVER && isObject(value)
                    assignVar(GD.RECEIVER_CLASS, classOfObject(value), NAME_local)
                end
            else
                errors += 1
                break
            end
        end

        rval = errors != 0 ? FAIL : executeCode(c)
    end

    return rval
end

# Forwarding with push of @receiver
#
# The test of `if ( RECEIVER->value != receiver )' is dubious: we should check whether the message actually is send to
# @receiver
#
# TBD: Seems we can throw away all the sendSuperObject() and related stuff using the XPCE 5 message passing code and only keep
# @receiver for messages in dialog items.

# PORT: code.c userForwardReceiverCodev
@pce function userForwardReceiverCodev(
    c::Code, receiver::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::status
    rclass = classOfObject(receiver)
    rval::status = FAIL

    @withReceiver receiver rclass begin
        rval = forwardCodev(c, argc, argv)
    end

    return rval
end

# PORT: code.c forwardReceiverCodev
@pce function forwardReceiverCodev(
    c::Code, receiver::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::status
    if getValueVar(GD.RECEIVER) != receiver
        return userForwardReceiverCodev(c, receiver, argc, argv)
    else
        return forwardCodev(c, argc, argv)
    end
end

# ── vector based forwarding ─────────────────────────────────────────────────────────

# PORT: code.c forwardVectorCodev
# DIVERGES: joinArgs (ker/object.jl) checks the positions of the vector: a negative shift is a BoundsError.
@pce function forwardVectorCodev(
    c::Code, argc::Int, argv::AbstractVector{PceAny}
)::status
    argc == 0 && @goto usage

    if argc >= 2 && isInteger(argv[argc])
        v = argv[argc - 1]
        shift = valInt(argv[argc])
        args = argc - 2
    else
        v = argv[argc]
        shift = 0
        args = argc - 1
    end

    if !instanceOfObject(v, GD.ClassVector)
        @goto usage
    else
        vec = PceVector(v)
        argn = args + valInt(vec.size) - shift
        av = joinArgs(args, argv, vec, shift, argn)

        return forwardCodev(c, argn, av)
    end

    @label usage
    return errorPce(c, NAME_badVectorUsage)
end

# ── arglist code invocation ─────────────────────────────────────────────────────────

# PORT: code.c forwardCode
Base.@constprop :none Base.@nospecializeinfer function forwardCode(
    @nospecialize(c), @nospecialize(args...)
)::status
    argv = eav_args(args)
    argc = length(argv)
    @pceassert argc <= VA_PCE_MAX_ARGS

    return forwardCodev(c, argc, argv)
end

# PORT: code.c forwardReceiverCode
Base.@constprop :none Base.@nospecializeinfer function forwardReceiverCode(
    @nospecialize(c), @nospecialize(rec), @nospecialize(args...)
)::status
    argv = eav_args(args)
    argc = length(argv)
    @pceassert argc <= VA_PCE_MAX_ARGS

    return forwardReceiverCodev(c, rec, argc, argv)
end

# PORT: code.c ExecuteCode
@pce function ExecuteCode(c::Code)::status
    cl = classOfObject(c)

    FixGetFunctionClass(cl, NAME_Execute)
    fp = cl.get_function
    if fp !== nothing
        rval::status = FAIL

        if onDFlag(c, D_SERVICE)
            @ServiceMode PCE_EXEC_SERVICE begin
                rval = callGet(fp, PceFunction(c)) !== nothing ? SUCCEED : FAIL
            end
        else
            rval = callGet(fp, PceFunction(c)) !== nothing ? SUCCEED : FAIL
        end

        return rval
    end

    return errorPce(c, NAME_cannotExecute)
end

# PORT: code.c getExecuteCode
@pce function getExecuteCode(c::Code)::PceAny
    errorPce(c, NAME_noFunction)

    return nothing
end

# PORT: code.c createCodeVectorv
@pce function createCodeVectorv(argc::Int, argv::AbstractVector{PceAny})::PceVector
    v = PceVector(alloc(structsize(PceVector)))

    initHeaderObj(v, GD.ClassCodeVector)
    v.offset = ZERO
    v.size = toInt(argc)
    v.allocated = v.size
    v.elements = Vector{PceAny}(nothing, argc)

    for n in 1:argc
        (v.elements::Vector{PceAny})[n] = argv[n]
        if isObject(argv[n]) && !isProtectedObj(argv[n])
            addRefObj(argv[n])
        end
    end

    clearCreatingObj(v)

    return v
end

# PORT: code.c getConvertCodeVector
@pce function getConvertCodeVector(ctx::PceAny, in_::PceAny)::Union{Nothing, PceVector}
    in_ == GD.name_nil && return createCodeVectorv(0, PceAny[])

    return nothing
end

# PORT: code.c unlinkCodeVector
@pce function unlinkCodeVector(v::PceVector)::status
    argv = v.elements
    if argv !== nothing
        size = valInt(v.size)

        for n in 1:size
            if isObject(argv[n]) && !isProtectedObj(argv[n])
                delRefObj(argv[n])
            end
        end

        v.elements = nothing
    end

    return SUCCEED
end

# PORT: code.c doneCodeVector
@pce function doneCodeVector(v::PceVector)::Nothing
    if isVirginObj(v)
        unlinkCodeVector(v)
        unalloc(structsize(PceVector), v)
    end
end

# ── class code_vector ───────────────────────────────────────────────────────────────

# PORT: code.c T_element as T_element_code
const T_element_code = ["index=int", "value=any|function"]
# PORT: code.c T_fill as T_fill_code
const T_fill_code = ["value=any|function", "from=[int]", "to=[int]"]
# PORT: code.c var_codeVector
const var_codeVector = nothing
# PORT: code.c send_codeVector
const send_codeVector = senddecl[
    SM(NAME_append, 1, "value=any|function ...", appendVector, DEFAULT, nothing),
    SM(NAME_element, 2, T_element_code, elementVector, DEFAULT, nothing),
    SM(NAME_fill, 3, T_fill_code, fillVector, DEFAULT, nothing),
    SM(NAME_initialise, 1, "element=any|function ...", initialiseVectorv, DEFAULT, nothing),
    SM(NAME_unlink, 0, nothing, unlinkCodeVector, DEFAULT, nothing)
]
# PORT: code.c get_codeVector
const get_codeVector = getdecl[
    GM(
    NAME_convert,
    1,
    "code_vector",
    "any",
    getConvertCodeVector,
    DEFAULT,
    "Convert [] into empty code-vector"
),
]
# PORT: code.c rc_codeVector
const rc_codeVector = nothing
# PORT: code.c codeVector_decls
const codeVector_decls = @ClassDecl(
    var_codeVector, send_codeVector, get_codeVector, rc_codeVector, ARGC_INHERIT, nothing
)

# PORT: code.c makeClassCodeVector
@pce function makeClassCodeVector(class::Class)::status
    declareClass(class, codeVector_decls)
    @assign class un_answer OFF
    @assign class summary CtoString("Argument vector")

    return SUCCEED
end

# ── class code ──────────────────────────────────────────────────────────────────────

# PORT: code.c T_fwdrec as T_fwdrec_code
const T_fwdrec_code = ["receiver=any", "any ..."]
# PORT: code.c var_code
const var_code = nothing
# PORT: code.c send_code
const send_code = senddecl[
    SM(NAME_execute, 0, nothing, executeCode, NAME_execute, "Execute code"),
    SM(
        NAME_forward,
        1,
        "any ...",
        forwardCodev,
        NAME_execute,
        "Push @arg1, ... and execute"
    ),
    SM(
        NAME_forwardVars,
        1,
        "assign ...",
        forwardVarsCodev,
        NAME_execute,
        "Push vars and execute"
    ),
    SM(
        NAME_forwardVector,
        1,
        "any ...",
        forwardVectorCodev,
        NAME_execute,
        "Push @arg1, ... from a vector and execute"
    ),
    SM(
        NAME_forwardReceiver,
        2,
        T_fwdrec_code,
        userForwardReceiverCodev,
        NAME_execute,
        "Push @receiver, @arg1, ... and execute"
    ),
    SM(
        NAME_Execute,
        0,
        nothing,
        ExecuteCode,
        NAME_internal,
        "Execute the code object (redefined)"
    ),
    SM(
        NAME_debugClass,
        1,
        "{user,service}",
        debugClassCode,
        NAME_debugging,
        "Specify debug-capabilities"
    )
]
# PORT: code.c get_code
const get_code = getdecl[
    GM(
        NAME_Execute,
        0,
        "unchecked",
        nothing,
        getExecuteCode,
        NAME_internal,
        "Execute the function object (error)"
    ),
    GM(
        NAME_convert,
        1,
        "function",
        "quote=quote_function",
        getConvertCode,
        DEFAULT,
        "Convert quoted function to value quoted"
    ),
    GM(
        NAME_debugClass,
        0,
        "{user,service}",
        nothing,
        getDebugClassCode,
        NAME_debugging,
        "Specify debug-capabilities"
    )
]
# PORT: code.c rc_code
const rc_code = nothing
# PORT: code.c code_decls
const code_decls = @ClassDecl(var_code, send_code, get_code, rc_code, 0, nothing)

# PORT: code.c makeClassCode
@pce function makeClassCode(class::Class)::status
    declareClass(class, code_decls)
    cloneStyleClass(class, NAME_none)
    @assign class un_answer OFF

    return SUCCEED
end
