# UPSTREAM: swipl-devel packages/xpce/src/msg/create.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: create.c initialiseCreatev
@pce function initialiseCreatev(
    c::Create, class::Class, argc::Int, argv::AbstractVector{PceAny}
)::status
    initialiseFunction(c)

    @assign c c_class class
    if argc > 0
        @assign c arguments newObjectv(GD.ClassCodeVector, argc, argv)
    end

    return SUCCEED
end

# PORT: create.c getArityCreate
@pce function getArityCreate(c::Create)::PceInt
    if isNil(c.arguments)
        return ONE
    else
        return add(c.arguments.size, ONE)
    end
end

# PORT: create.c getArgCreate
@pce function getArgCreate(c::Create, arg::PceInt)::PceAny
    n = valInt(arg)

    if n == 1
        return c.c_class
    else
        (n < 1 || n > valInt(getArityCreate(c))) && return nothing
        return (c.arguments.elements::Vector{PceAny})[n - 1]
    end
end

# PORT: create.c argumentCreate
@pce function argumentCreate(c::Create, n::PceInt, val::PceAny)::status
    valInt(n) < 1 && return FAIL
    if isNil(c.arguments)
        @assign c arguments newObject(GD.ClassVector)
    end

    return elementVector(c.arguments, n, val)
end

# PORT: create.c getArgumentCreate
@pce function getArgumentCreate(c::Create, n::PceInt)::PceAny
    valInt(n) < 1 && return nothing
    isNil(c.arguments) && return nothing

    return getElementVector(c.arguments, n)
end

# PORT: create.c getExecuteCreate
@pce function getExecuteCreate(c::Create)::PceAny
    if !instanceOfObject(c.c_class, GD.ClassClass)
        class = getConvertClass(GD.ClassClass, c.c_class)

        if class === nothing
            errorPce(c, NAME_noClass)           # C's third argument is NULL, the end of the list
            return nothing
        end
        @assign c c_class class
    end

    if isNil(c.arguments)
        return answerObjectv(c.c_class, 0, PceAny[])
    else
        argc = valInt(c.arguments.size)
        argv = Vector{PceAny}(nothing, argc)
        elms = c.arguments.elements

        for n in 1:argc
            argv[n] = expandCodeArgument((elms::Vector{PceAny})[n])
            argv[n] === nothing && return nothing
        end

        return answerObjectv(c.c_class, argc, argv)
    end
end

# ── class create ────────────────────────────────────────────────────────────────────

# PORT: create.c T_initialise as T_initialise_create
const T_initialise_create = ["class=name|class", "argument=any|function ..."]
# PORT: create.c T_argument as T_argument_create
const T_argument_create = ["index=int", "value=any|function"]
# PORT: create.c var_create
const var_create = vardecl[
    IV(NAME_class, "name|class", IV_BOTH, NAME_class, "Class (name) to create instance of"),
    IV(
        NAME_argument,
        "code_vector*",
        IV_BOTH,
        NAME_argument,
        "Arguments used to create instance"
    )
]
# PORT: create.c send_create
const send_create = senddecl[
    SM(
        NAME_initialise,
        2,
        T_initialise_create,
        initialiseCreatev,
        DEFAULT,
        "Create from class (name) and arguments"
    ),
    SM(
        NAME_argument,
        2,
        T_argument_create,
        argumentCreate,
        NAME_argument,
        "Set nth-1 argument"
    )
]
# PORT: create.c get_create
const get_create = getdecl[
    GM(
        NAME_Arg,
        1,
        "any|function",
        "int",
        getArgCreate,
        DEFAULT,
        "Nth-1 argument for term description"
    ),
    GM(
        NAME_Arity, 0, "int", nothing, getArityCreate, DEFAULT, "Arity for term description"
    ),
    GM(
        NAME_Execute,
        0,
        "unchecked",
        nothing,
        getExecuteCreate,
        DEFAULT,
        "Create instance and return it"
    ),
    GM(
        NAME_argument,
        1,
        "value=any|function",
        "index=int",
        getArgumentCreate,
        NAME_argument,
        "Nth-1 argument"
    )
]
# PORT: create.c rc_create
const rc_create = nothing
# PORT: create.c create_decls
const create_decls = @ClassDecl(
    var_create, send_create, get_create, rc_create, ARGC_UNKNOWN, nothing
)

# PORT: create.c makeClassCreate
@pce function makeClassCreate(class::Class)::status
    return declareClass(class, create_decls)
end
