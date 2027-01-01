# UPSTREAM: swipl-devel packages/xpce/src/ker/assoc.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The variables of assoc.c."
mutable struct assoc_state
    host_handles::Int              # # handles
end
const S_assoc = assoc_state(0)

# ── symbols ─────────────────────────────────────────────────────────────────

# PORT: assoc.c newSymbol
@pce function newSymbol(obj::PceAny, name::Union{Nothing, Name})::PceITFSymbol
    return PceITFSymbol(obj, name, hostHandle[nothing for _ in 1:(S_assoc.host_handles)])
end

# ── create, delete ──────────────────────────────────────────────────────────

# PORT: assoc.c deleteAssoc
@pce function deleteAssoc(obj::PceAny)::Nothing
    if isObject(obj) && onFlag(obj, F_ASSOC)
        symbol = getMemberHashTable(GD.ObjectToITFTable, obj)
        if symbol !== nothing
            PceITFSymbol(symbol).object = nothing
            deleteHashTable(GD.ObjectToITFTable, obj)
            clearFlag(obj, F_ASSOC)
        end
    end
end

# PORT: assoc.c newAssoc
@pce function newAssoc(name::Name, obj::PceAny)::Nothing
    old = getObjectAssoc(name)
    if old !== nothing
        deleteAssoc(old)
    end
    deleteAssoc(obj)

    if onFlag(name, F_ITFNAME)
        symbol = PceITFSymbol(getMemberHashTable(GD.NameToITFTable, name))
        symbol.object = obj
        appendHashTable(GD.ObjectToITFTable, obj, symbol)
        setFlag(obj, F_ASSOC)
    else
        symbol = newSymbol(obj, name)

        setFlag(name, F_ITFNAME)
        if isObject(obj)
            setFlag(obj, F_ASSOC)
        end

        appendHashTable(GD.ObjectToITFTable, obj, symbol)
        appendHashTable(GD.NameToITFTable, name, symbol)
    end

    if isObject(obj)
        lockObj(obj)
    end
end

# PORT: assoc.c getObjectAssoc
@pce function getObjectAssoc(name::Name)::PceAny
    if onFlag(name, F_ITFNAME)
        symbol = PceITFSymbol(getMemberHashTable(GD.NameToITFTable, name))
        return symbol.object
    end

    return nothing
end

# PORT: assoc.c getNameAssoc
@pce function getNameAssoc(obj::PceAny)::Union{Nothing, Name}
    if isObject(obj) && onFlag(obj, F_ASSOC)
        symbol = PceITFSymbol(getMemberHashTable(GD.ObjectToITFTable, obj))
        return symbol.name
    end

    return nothing
end

# PORT: assoc.c renameAssoc
@pce function renameAssoc(old::Name, new::Name)::status
    obj = getObjectAssoc(old)

    if obj !== nothing
        newAssoc(new, obj)
        return SUCCEED
    end

    return FAIL
end

# PORT: assoc.c forSomeAssoc
@pce function forSomeAssoc(code::Code)::status
    @for_hash_table GD.ObjectToITFTable s begin
        symbol = PceITFSymbol(s.value)

        if symbol.object !== nothing
            forwardCodev(code, 1, PceAny[symbol.name])
        end
    end
    return SUCCEED
end

# ── specials ────────────────────────────────────────────────────────────────

# PORT: assoc.c initAssoc
@pce function initAssoc(handles::Int)::Nothing
    S_assoc.host_handles = handles

    GD.ObjectToITFTable = createHashTable(toInt(1024), NAME_none)
    GD.NameToITFTable = createHashTable(toInt(1024), NAME_none)

    newAssoc(NAME_ObjectToItfTable, GD.ObjectToITFTable)
    newAssoc(NAME_NameToItfTable, GD.NameToITFTable)

    empty!(GD.HandleToITFTables)   # C: HandleToITFTables[n] of a static array
    for _ in 1:(S_assoc.host_handles)
        push!(GD.HandleToITFTables, createHashTable(toInt(64), NAME_none))
    end
end
