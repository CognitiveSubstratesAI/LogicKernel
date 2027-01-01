# UPSTREAM: swipl-devel packages/xpce/src/adt/atable.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class atable: a table of vectors with a hash table for every column that is a key (`key`: more than one vector for a
# value, `unique`: one vector for a value).

# PORT: atable.c initialiseAtablev
@pce function initialiseAtablev(t::Atable, names::PceVector, keys::PceVector)::status
    if names.size != keys.size || names.offset != ZERO || keys.offset != ZERO
        return errorPce(t, NAME_badParameterKeyVector, names, keys)
    end

    @assign t names names
    @assign t keys keys

    rehashAtable(t)

    return SUCCEED
end

# PORT: atable.c unlinkAtable
@pce function unlinkAtable(t::Atable)::status
    size = valInt(t.names.size)

    for n in 0:(size - 1)
        ht = (t.tables.elements::Vector{PceAny})[n + 1]

        if notNil(ht)
            freeObject(ht)
        end
    end

    return SUCCEED
end

# PORT: atable.c rehashAtable
@pce function rehashAtable(t::Atable)::status
    size = valInt(t.names.size)
    av = Vector{PceAny}(undef, size)

    for n in 0:(size - 1)
        kind::Name = (t.keys.elements::Vector{PceAny})[n + 1]

        if equalName(kind, NAME_key)
            av[n + 1] = newObject(GD.ClassChainTable)
        elseif equalName(kind, NAME_unique)
            av[n + 1] = newObject(GD.ClassHashTable)
        else
            av[n + 1] = NIL
        end
    end
    @assign t tables newObjectv(GD.ClassVector, size, av)

    return SUCCEED
end

# PORT: atable.c clearAtable
@pce function clearAtable(t::Atable)::status
    size = valInt(t.names.size)

    for n in 0:(size - 1)
        ht = (t.tables.elements::Vector{PceAny})[n + 1]

        if notNil(ht)
            sendPCE(ht, NAME_clear)
        end
    end

    return SUCCEED
end

# PORT: atable.c appendAtable
@pce function appendAtable(t::Atable, v::PceVector)::status
    size = valInt(t.names.size)

    if v.size != t.names.size
        return errorPce(t, NAME_badVectorSize, v, t.names.size)
    end

    for n in 0:(size - 1)
        ht = (t.tables.elements::Vector{PceAny})[n + 1]

        if notNil(ht)
            sendPCE(ht, NAME_append, (v.elements::Vector{PceAny})[n + 1], v)
        end
    end

    return SUCCEED
end

# PORT: atable.c deleteAtable
@pce function deleteAtable(t::Atable, v::PceVector)::status
    size = valInt(t.names.size)

    for n in 0:(size - 1)
        ht = (t.tables.elements::Vector{PceAny})[n + 1]

        if notNil(ht)
            sendPCE(ht, NAME_delete, (v.elements::Vector{PceAny})[n + 1], v)
        end
    end

    return SUCCEED
end

# PORT: atable.c find_table
"The hash table of column `name`; NIL when there is no such column or it is no key."
@pce function find_table(t::Atable, name::Name)::HashTable
    size = valInt(t.names.size)
    elements = t.names.elements

    index = 0
    while index < size && name != (elements::Vector{PceAny})[index + 1]
        index += 1
    end
    if index == size
        return NIL
    end

    return (t.tables.elements::Vector{PceAny})[index + 1]
end

# PORT: atable.c getVectorsAtable
@pce function getVectorsAtable(t::Atable, name::Name, key::PceAny)::PceAny
    ht = find_table(t, name)
    if isNil(ht)
        return nothing
    end

    return getMemberHashTable(ht, key)
end

# PORT: atable.c getMembersATable
@pce function getMembersATable(t::Atable)::Union{Nothing, Chain}
    size = valInt(t.tables.size)
    rval::Chain = answerObject(GD.ClassChain)

    for n in 0:(size - 1)
        if notNil((t.tables.elements::Vector{PceAny})[n + 1])
            ht = HashTable((t.tables.elements::Vector{PceAny})[n + 1])

            if instanceOfObject(ht, GD.ClassChainTable)
                @for_hash_table ht s begin
                    @for_cell cell Chain(s.value) begin
                        appendChain(rval, cell.value)
                    end
                end
            else
                @for_hash_table ht s appendChain(rval, s.value)
            end

            return rval
        end
    end

    return nothing
end

# PORT: atable.c best_hashtable
"""
Which table to search for the pattern `v`: the first `unique` column it has a value for, else the first `key` column, else
any table (`none`, with DEFAULT as value). The table goes to `ht`, the value to `val`.
"""
@pce function best_hashtable(
    t::Atable, v::PceVector, ht::Ref{Union{Nothing, HashTable}}, val::Ref{PceAny}
)::Union{Nothing, Name}
    size = valInt(v.size)
    found::BoolObj = OFF

    if t.names.size != v.size
        errorPce(t, NAME_badVectorSize, v, t.names.size)
        return nothing
    end

    for n in 0:(size - 1)
        if notDefault((v.elements::Vector{PceAny})[n + 1])
            kind::Name = (t.keys.elements::Vector{PceAny})[n + 1]

            if equalName(kind, NAME_unique)
                ht[] = HashTable((t.tables.elements::Vector{PceAny})[n + 1])
                val[] = (v.elements::Vector{PceAny})[n + 1]
                return NAME_unique
            elseif equalName(kind, NAME_key)
                if found == OFF
                    ht[] = HashTable((t.tables.elements::Vector{PceAny})[n + 1])
                    val[] = (v.elements::Vector{PceAny})[n + 1]
                    found = ON
                end
            end
        end
    end

    if found == ON
        return NAME_key
    end

    for n in 0:(size - 1)
        if notNil((t.tables.elements::Vector{PceAny})[n + 1])
            ht[] = HashTable((t.tables.elements::Vector{PceAny})[n + 1])
            val[] = DEFAULT
            return NAME_none
        end
    end

    errorPce(t, NAME_noTable)
    return nothing
end

# PORT: atable.c matchingVectors
@pce function matchingVectors(k::PceVector, v::PceVector)::status
    size = valInt(k.size)

    if k.size != v.size
        return FAIL
    end
    for n in 1:size
        if notDefault((k.elements::Vector{PceAny})[n]) &&
            (k.elements::Vector{PceAny})[n] != (v.elements::Vector{PceAny})[n]
            return FAIL
        end
    end

    return SUCCEED
end

# PORT: atable.c getMatchATable
@pce function getMatchATable(t::Atable, v::PceVector)::Union{Nothing, Chain}
    htp = Ref{Union{Nothing, HashTable}}(nothing)
    valp = Ref{PceAny}(nothing)

    match = best_hashtable(t, v, htp, valp)
    match === nothing && return nothing
    ht::HashTable = htp[]
    val = valp[]
    if match == NAME_unique
        vm::PceVector = getMemberHashTable(ht, val)

        if matchingVectors(v, vm)
            return newObject(GD.ClassChain, vm)
        else
            return nothing
        end
    elseif match == NAME_key
        rval::Union{Nothing, Chain} = nothing

        @pceassert instanceOfObject(ht, GD.ClassChainTable)
        ch = getMemberHashTable(ht, val)
        ch === nothing && return nothing
        @for_cell cell Chain(ch) begin
            if matchingVectors(v, cell.value)
                if rval !== nothing
                    appendChain(rval, cell.value)
                else
                    rval = newObject(GD.ClassChain, cell.value)
                end
            end
        end

        return rval
    else                                               # match == NAME_none
        rval = nothing

        if instanceOfObject(ht, GD.ClassChainTable)
            @for_hash_table ht s begin
                @for_cell cell Chain(s.value) begin
                    if matchingVectors(v, cell.value)
                        if rval !== nothing
                            appendChain(rval, cell.value)
                        else
                            rval = newObject(GD.ClassChain, cell.value)
                        end
                    end
                end
            end
        else
            @for_hash_table ht s begin
                @pceassert instanceOfObject(s.value, GD.ClassVector)
                if matchingVectors(v, s.value)
                    if rval !== nothing
                        appendChain(rval, s.value)
                    else
                        rval = newObject(GD.ClassChain, s.value)
                    end
                end
            end
        end
        return rval
    end
end

# ── CLASS DECLARATION ─────────────────────────────────────────────────────────────────────────────

# PORT: atable.c T_vectors as T_vectors_atable
const T_vectors_atable = String["column=name", "value=any"]

# PORT: atable.c T_initialise as T_initialise_atable
const T_initialise_atable = String["names=vector", "keys=vector"]

# PORT: atable.c var_atable
const var_atable = vardecl[
    IV(NAME_keys, "vector", IV_GET, NAME_hashing, "Vector to determine key columns"),
    IV(NAME_names, "vector", IV_GET, NAME_name, "Vector to determine column names"),
    IV(NAME_tables, "vector", IV_GET, NAME_storage, "Hashtables for key entries")
]

# PORT: atable.c send_atable
const send_atable = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_atable, initialiseAtablev,
        DEFAULT, "Create table, given names and keys"
    ),
    SM(NAME_unlink, 0, nothing, unlinkAtable, DEFAULT, "Clear the tables"),
    SM(NAME_append, 1, "association=vector", appendAtable, NAME_add, "Add association"),
    SM(
        NAME_clear, 0, nothing, clearAtable,
        NAME_delete, "Remove all vectors from the table"
    ),
    SM(
        NAME_delete, 1, "association=vector", deleteAtable,
        NAME_delete, "Delete association"
    )
]

# PORT: atable.c get_atable
const get_atable = getdecl[
    GM(
        NAME_match, 1, "associations=chain", "pattern=vector", getMatchATable,
        NAME_lookup, "New chain with vectors matching arg-1"
    ),
    GM(
        NAME_members, 0, "chain", nothing, getMembersATable,
        NAME_lookup, "New chain with all member-vectors"
    ),
    GM(
        NAME_vectors, 2, "chain|vector", T_vectors_atable, getVectorsAtable,
        NAME_lookup, "Chain with vectors matching named field"
    )
]

# PORT: atable.c rc_atable
const rc_atable = nothing

# PORT: atable.c atable_termnames
const atable_termnames = Name[NAME_names, NAME_keys]

# PORT: atable.c atable_decls
const atable_decls = ClassDecl(
    var_atable, send_atable, get_atable, rc_atable, 2, atable_termnames
)

# PORT: atable.c makeClassAtable
@pce function makeClassAtable(class::Class)::status
    return declareClass(class, atable_decls)
end
