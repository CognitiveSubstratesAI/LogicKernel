# UPSTREAM: swipl-devel packages/xpce/src/msg/function.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: function.c initialiseFunction
@pce function initialiseFunction(f::PceFunction)::status
    setFlag(f, F_ACTIVE | F_NOTANY)

    return initialiseCode(f)
end

# PORT: function.c getConvertFunction
@pce function getConvertFunction(class::Class, q::QuoteFunction)::PceFunction
    return q.function
end

# ── forwarding ──────────────────────────────────────────────────────────────────────

# PORT: function.c getForwardFunctionv
@pce function getForwardFunctionv(
    f::PceFunction, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    rval::PceAny = nothing

    @withArgs argc argv begin
        rval = getExecuteFunction(f)
    end

    return rval
end

# Forwarding with push of @receiver
#
# The test of `if ( RECEIVER->value != receiver )' is dubious: we should check whether the message actually is send to
# @receiver

# PORT: function.c getForwardReceiverFunctionv
@pce function getForwardReceiverFunctionv(
    f::PceFunction, receiver::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    if getValueVar(GD.RECEIVER) != receiver
        rclass = classOfObject(receiver)
        rval::PceAny = nothing

        @withReceiver receiver rclass begin
            rval = getForwardFunctionv(f, argc, argv)
        end

        return rval
    else
        return getForwardFunctionv(f, argc, argv)
    end
end

# ── arglist function invocation ─────────────────────────────────────────────────────

# PORT: function.c getForwardReceiverFunction
Base.@constprop :none Base.@nospecializeinfer function getForwardReceiverFunction(
    @nospecialize(f), @nospecialize(receiver), @nospecialize(args...)
)::PceAny
    argv = eav_args(args)
    argc = length(argv)
    @pceassert argc <= VA_PCE_MAX_ARGS

    return getForwardReceiverFunctionv(f, receiver, argc, argv)
end

# PORT: function.c getNoExecuteFunction
@pce function getNoExecuteFunction(f::PceFunction)::PceAny
    errorPce(f, NAME_cannotExecute)

    return nothing
end

# PORT: function.c getSendMethodFunction
@pce function getSendMethodFunction(f::PceFunction, selector::Name)::PceAny
    b = getMemberHashTable(classOfObject(f).send_table, selector)
    if b !== nothing && notNil(b) && isAClass(Behaviour(b).context, GD.ClassFunction)
        return b
    end

    return nothing
end

# PORT: function.c getGetMethodFunction
@pce function getGetMethodFunction(f::PceFunction, selector::Name)::PceAny
    b = getMemberHashTable(classOfObject(f).get_table, selector)
    if b !== nothing && notNil(b) && isAClass(Behaviour(b).context, GD.ClassFunction)
        return b
    end

    return nothing
end

# ── class function ──────────────────────────────────────────────────────────────────

# PORT: function.c T_Error as T_Error_function
const T_Error_function = ["error=error", "context=any ..."]
# PORT: function.c T_convertLoadedObject as T_convertLoadedObject_function
const T_convertLoadedObject_function = ["int", "int"]
# PORT: function.c T_sendSuper as T_sendSuper_function
const T_sendSuper_function = ["selector=name", "argument=unchecked ..."]
# PORT: function.c T_check as T_check_function
const T_check_function = ["recursive=[bool]", "checked=[hash_table]", "silent=[bool]"]
# PORT: function.c var_function
const var_function = nothing
# PORT: function.c send_function
const send_function = senddecl[
    SM(
        NAME_Check,
        3,
        T_check_function,
        CheckObject,
        DEFAULT,
        "Check obtainer instead of result"
    ),
    SM(NAME_Free, 0, nothing, freeObject, DEFAULT, "Free obtainer instead of result"),
    SM(
        NAME_Inspect,
        1,
        "bool",
        inspectObject,
        DEFAULT,
        "Inspect obtainer instead of result"
    ),
    SM(
        NAME_InstanceOf,
        1,
        "class",
        instanceOfObject,
        DEFAULT,
        "Test class of obtainer instead of result"
    ),
    SM(
        NAME_convertLoadedObject,
        2,
        T_convertLoadedObject_function,
        convertLoadedObjectObject,
        DEFAULT,
        "Called by File <-object if conversion might be required"
    ),
    SM(NAME_initialise, 0, nothing, initialiseFunction, DEFAULT, "Initialise function"),
    SM(
        NAME_initialiseNewSlot,
        1,
        "variable",
        initialiseNewSlotProgramObject,
        DEFAULT,
        "Initialise <-dflags"
    ),
    SM(
        NAME_SameReference,
        1,
        "to=any|function",
        sameReferenceObject,
        NAME_function,
        "Test equivalence instead of result"
    ),
    SM(
        NAME_sendSuper,
        2,
        T_sendSuper_function,
        sendSuperObject,
        NAME_programming,
        "Send using method of super-class"
    ),
    SM(
        NAME_NameReference,
        1,
        "name*",
        nameReferenceObject,
        NAME_reference,
        "Change named (atomic) reference"
    ),
    SM(NAME_Error, 2, T_Error_function, errorObjectv, NAME_report, "Initiate an error")
]
# PORT: function.c get_function
const get_function = getdecl[
    GM(
        NAME_Arg,
        1,
        "unchecked",
        "int",
        getArgObject,
        DEFAULT,
        "Nth-1 argument of term instead of result's"
    ),
    GM(
        NAME_Arity,
        0,
        "int",
        nothing,
        getArityObject,
        DEFAULT,
        "Arity of term instead of result's"
    ),
    GM(
        NAME_Class,
        0,
        "class",
        nothing,
        getClassObject,
        DEFAULT,
        "Class instead of result's"
    ),
    GM(
        NAME_ClassName,
        0,
        "name",
        nothing,
        getClassNameObject,
        DEFAULT,
        "Class name instead of result's"
    ),
    GM(
        NAME_Flags, 0, "name", nothing, getFlagsObject, DEFAULT, "Flags instead of result's"
    ),
    GM(
        NAME_Inspect,
        0,
        "bool",
        nothing,
        getInspectObject,
        DEFAULT,
        "Inspect instead of result's"
    ),
    GM(
        NAME_ManId,
        0,
        "name",
        nothing,
        getManIdObject,
        DEFAULT,
        "Manual identifier instead of result's"
    ),
    GM(
        NAME_References,
        0,
        "int",
        nothing,
        getReferencesObject,
        DEFAULT,
        "Reference count instead of result's"
    ),
    GM(
        NAME_Slot,
        1,
        "any",
        "name|int",
        getSlotObject,
        DEFAULT,
        "Slot value instead of result's"
    ),
    GM(
        NAME_convert,
        1,
        "function",
        "quote=quote_function",
        getConvertFunction,
        DEFAULT,
        "Convert quoted function to quoted value"
    ),
    GM(
        NAME_functor,
        0,
        "name",
        nothing,
        getFunctorObject,
        DEFAULT,
        "Functor of term instead of result's"
    ),
    GM(
        NAME_storageReference,
        0,
        "any",
        nothing,
        getFailObject,
        DEFAULT,
        "Description name for ->save_in_file"
    ),
    GM(
        NAME_Execute,
        0,
        "unchecked",
        nothing,
        getNoExecuteFunction,
        NAME_execute,
        "Execute and return value"
    ),
    GM(
        NAME_Forward,
        1,
        "unchecked",
        "any ...",
        getForwardFunctionv,
        NAME_execute,
        "Push @arg1, ...; execute and return value"
    ),
    GM(
        NAME_execute,
        0,
        "unchecked",
        nothing,
        getExecuteFunction,
        NAME_execute,
        "Execute the function object (yielding value)"
    ),
    GM(
        NAME_forward,
        1,
        "unchecked",
        "any ...",
        getForwardFunctionv,
        NAME_execute,
        "Push @arg1, ...; execute and return value"
    )
]
# PORT: function.c rc_function
const rc_function = nothing
# PORT: function.c function_decls
const function_decls = @ClassDecl(
    var_function, send_function, get_function, rc_function, 0, nothing
)

# PORT: function.c makeClassFunction
@pce function makeClassFunction(class::Class)::status
    return declareClass(class, function_decls)
end
