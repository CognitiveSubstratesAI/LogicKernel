# UPSTREAM: swipl-devel packages/xpce/src/ker/inline.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# The time-critical functions of general use. C compiles this file on its own and includes it once more, as `static inline`,
# in the files that define INLINE_UTILITIES; Julia needs one definition. C's counters (`COUNT`) are compiled out (O_COUNT is 0).

# ── object manipulations ────────────────────────────────────────────────────────────────

# PORT: inline.c instanceOfObject
@pce function instanceOfObject(obj::PceAny, super::Class)::status
    if isObject(obj)
        class = classOfObject(obj)

        return class == super || (
            class.tree_index >= super.tree_index && class.tree_index < super.neighbour_index
        )
    end

    return FAIL
end

# PORT: inline.c objectIsInstanceOf
@pce function objectIsInstanceOf(obj::PceAny, super::Class)::status
    class = classOfObject(obj)

    return class == super || (
        class.tree_index >= super.tree_index && class.tree_index < super.neighbour_index
    )
end

# C also asks `isAddress(obj)`, whether the bits can be the address of an object: a record always is one.
# PORT: inline.c isProperObject
@pce function isProperObject(obj::PceAny)::status
    return isObject(obj) && hasObjectMagic(obj)
end

# ── hashtables ──────────────────────────────────────────────────────────────────────────

# PORT: inline.c getMemberHashTable
@pce function getMemberHashTable(ht::HashTable, name::PceAny)::PceAny
    hashkey = hashKey(name, ht.buckets)
    symbols = ht.symbols::Vector{symbol}

    while true
        s = symbols[hashkey + 1]
        if s.name === name
            return s.value
        end
        if s.name === nothing
            return nothing
        end
        if (hashkey += 1) == ht.buckets
            hashkey = 0
        end
    end
end

# ── references from code ────────────────────────────────────────────────────────────────

# PORT: inline.c unallocObject
@pce function unallocObject(obj::PceAny)::Nothing
    unalloc(valInt(classOfObject(obj).instance_size), obj)
end

# PORT: inline.c addCodeReference
@pce function addCodeReference(obj::PceAny)::Nothing
    i = instance(obj)

    i.references += ONE_CODE_REF
end

# PORT: inline.c delCodeReference
@pce function delCodeReference(obj::PceAny)::Nothing
    i = instance(obj)

    i.references -= ONE_CODE_REF
    checkDeferredUnalloc(i)
end

# ── code ────────────────────────────────────────────────────────────────────────────────

# PORT: inline.c executeCode
@pce function executeCode(c::Code)::status
    cl = classOfObject(c)
    local rval::status

    addCodeReference(c)
    FixSendFunctionClass(cl, NAME_Execute)
    func = cl.send_function::SendFunc
    if onDFlag(c, D_SERVICE)
        @ServiceMode PCE_EXEC_SERVICE rval = callSend(func, c)
    else
        rval = callSend(func, c)
    end
    delCodeReference(instance(c))              # the record: a view would be boxed here

    return rval
end

# PORT: inline.c forwardBlockv
@pce function forwardBlockv(b::Block, argc::Int, argv::AbstractVector{PceAny})::status
    local rval::status

    if isNil(b.parameters)
        @withArgs argc argv rval = executeCode(Code(b))
    else
        @withLocalVars begin
            vars = b.parameters.elements
            nvars = valInt(b.parameters.size)

            for i in 0:(argc - 1)
                if i < nvars
                    assignVar(vars[i + 1], argv[i + 1], DEFAULT)
                else
                    assignVar(Arg(i - nvars + 1), argv[i + 1], DEFAULT)
                end
            end
            rval = executeCode(Code(b))
        end
    end

    return rval
end

# PORT: inline.c forwardCodev
@pce function forwardCodev(c::Code, argc::Int, argv::AbstractVector{PceAny})::status
    local rval::status

    # if ( instanceOfObject(c, ClassBlock) )
    if isdefined(GD, :ClassBlock) && c.class == GD.ClassBlock
        return forwardBlockv(Block(c), argc, argv)
    end

    @withArgs argc argv rval = executeCode(c)

    return rval
end

# ── functions ───────────────────────────────────────────────────────────────────────────

# PORT: inline.c getExecuteFunction
@pce function getExecuteFunction(f::PceFunction)::PceAny
    cl = classOfObject(f)
    local rval::PceAny

    addCodeReference(f)
    FixGetFunctionClass(cl, NAME_Execute)
    func = cl.get_function::GetFunc
    if onDFlag(f, D_SERVICE)
        @ServiceMode PCE_EXEC_SERVICE rval = callGet(func, f)
    else
        rval = callGet(func, f)
    end
    delCodeReference(instance(f))              # the record: a view would be boxed here

    return rval
end

# PORT: inline.c expandCodeArgument
@pce function expandCodeArgument(arg::PceAny)::PceAny
    if isFunction(arg)
        return getExecuteFunction(arg)
    end

    return arg
end

# ── classes ─────────────────────────────────────────────────────────────────────────────

# PORT: inline.c RealiseClass
@inline RealiseClass(class::Class) = (class.realised != ON && realiseClass(class); nothing)

# PORT: inline.c getSendMethodClass
@pce function getSendMethodClass(class::Class, name::Name)::PceAny
    RealiseClass(class)
    rval = getMemberHashTable(class.send_table, name)
    if rval === nothing
        rval = getResolveSendMethodClass(class, name)
    end

    if notNil(rval)
        return rval
    end

    return nothing
end

# PORT: inline.c getGetMethodClass
@pce function getGetMethodClass(class::Class, name::Name)::PceAny
    RealiseClass(class)
    rval = getMemberHashTable(class.get_table, name)
    if rval === nothing
        rval = getResolveGetMethodClass(class, name)
    end

    if notNil(rval)
        return rval
    end

    return nothing
end

# ── types ───────────────────────────────────────────────────────────────────────────────

# PORT: inline.c checkType
@pce function checkType(val::PceAny, t::PceType, ctx::PceAny)::PceAny
    if validateType(t, val, ctx)
        return val
    end

    return getTranslateType(t, val, ctx)
end

# PORT: inline.c checkSelector
@pce function checkSelector(sel::PceAny)::Union{Nothing, Name}
    if isName(sel)
        return Name(sel)
    end

    return checkType(sel, GD.TypeName, NIL)
end
