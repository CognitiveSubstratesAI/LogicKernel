# UPSTREAM: swipl-devel packages/xpce/src/msg/block.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: block.c initialiseBlockv
@pce function initialiseBlockv(b::Block, argc::Int, argv::AbstractVector{PceAny})::status
    initialiseCode(b)
    @assign b members newObject(GD.ClassChain)

    n = 1
    while n <= argc
        if instanceOfObject(argv[n], GD.ClassVar)
            if isNil(b.parameters)
                @assign b parameters newObjectv(GD.ClassCodeVector, 1, @view argv[n:n])
            else
                appendVector(b.parameters, 1, @view argv[n:n])
            end
        else
            break
        end
        n += 1
    end

    while n <= argc
        appendChain(b.members, argv[n])
        n += 1
    end

    return SUCCEED
end

# PORT: block.c getArityBlock
@pce function getArityBlock(b::Block)::PceInt
    n = isNil(b.parameters) ? 0 : valInt(getArityVector(b.parameters))
    n += valInt(getArityChain(b.members))

    return toInt(n)
end

# PORT: block.c getArgBlock
@pce function getArgBlock(b::Block, n::PceInt)::PceAny
    if isNil(b.parameters)
        return getArgChain(b.members, n)
    else
        s = valInt(getArityVector(b.parameters))

        if valInt(n) <= s
            return getArgVector(b.parameters, n)
        else
            return getArgChain(b.members, toInt(valInt(n) - s))
        end
    end
end

# ── class block ─────────────────────────────────────────────────────────────────────

# PORT: block.c var_block
const var_block = vardecl[
    IV(
    NAME_parameters,
    "code_vector*",
    IV_BOTH,
    NAME_argument,
    "Vector with formal parameters"
),
]
# PORT: block.c send_block
const send_block = senddecl[
    SM(
        NAME_initialise,
        1,
        "var|code ...",
        initialiseBlockv,
        DEFAULT,
        "Create from parameters and statements"
    ),
    SM(
        NAME_forward,
        1,
        "any ...",
        forwardBlockv,
        NAME_execute,
        "Push <-parameters, @arg1 ... and execute"
    )
]
# PORT: block.c get_block
const get_block = getdecl[
    GM(
        NAME_Arg,
        1,
        "code",
        "int",
        getArgBlock,
        DEFAULT,
        "Nth-1 argument for term description"
    ),
    GM(NAME_Arity, 0, "int", nothing, getArityBlock, DEFAULT, "Arity for term description")
]
# PORT: block.c rc_block
const rc_block = nothing
# PORT: block.c block_decls
const block_decls = @ClassDecl(
    var_block, send_block, get_block, rc_block, ARGC_UNKNOWN, nothing
)

# PORT: block.c makeClassBlock
@pce function makeClassBlock(class::Class)::status
    return declareClass(class, block_decls)
end
