# UPSTREAM: swipl-devel packages/xpce/src/adt/chaintable.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class chain_table: a hash table whose values are chains.

# PORT: chaintable.c appendChainTable
@pce function appendChainTable(ct::ChainTable, name::PceAny, value::PceAny)::status
    ch = getMemberHashTable(ct, name)

    if ch !== nothing
        appendChain(ch, value)
    else
        appendHashTable(ct, name, newObject(GD.ClassChain, value))
    end

    return SUCCEED
end

# PORT: chaintable.c addChainTable
@pce function addChainTable(ct::ChainTable, name::PceAny, value::PceAny)::status
    ch = getMemberHashTable(ct, name)

    if ch !== nothing
        addChain(ch, value)
    else
        appendHashTable(ct, name, newObject(GD.ClassChain, value))
    end

    return SUCCEED
end

# PORT: chaintable.c prependChainTable
@pce function prependChainTable(ct::ChainTable, name::PceAny, value::PceAny)::status
    ch = getMemberHashTable(ct, name)

    if ch !== nothing
        prependChain(ch, value)
    else
        appendHashTable(ct, name, newObject(GD.ClassChain, value))
    end

    return SUCCEED
end

# PORT: chaintable.c deleteChainTable
@pce function deleteChainTable(ct::ChainTable, name::PceAny, value::PceAny)::status
    if isDefault(value)
        return deleteHashTable(ct, name)
    end

    ch = getMemberHashTable(ct, name)
    if ch !== nothing
        @TRY deleteChain(ch, value)
        if emptyChain(ch)
            deleteHashTable(ct, name)
        end

        return SUCCEED
    end

    return FAIL
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: chaintable.c T_delete as T_delete_chaintable
const T_delete_chaintable = String["key=any", "value=[any]"]

# PORT: chaintable.c T_keyAany_valueAany as T_keyAany_valueAany_chaintable
const T_keyAany_valueAany_chaintable = String["key=any", "value=any"]

# PORT: chaintable.c var_chainTable
const var_chainTable = nothing

# PORT: chaintable.c send_chainTable
const send_chainTable = senddecl[
    SM(NAME_append, 2, T_keyAany_valueAany_chaintable, appendChainTable,
        DEFAULT, "Append association to table"),
    SM(NAME_add, 2, T_keyAany_valueAany_chaintable, addChainTable,
        NAME_add, "Add association to table"),
    SM(NAME_prepend, 2, T_keyAany_valueAany_chaintable, prependChainTable,
        NAME_add, "Prepend association to table"),
    SM(NAME_delete, 2, T_delete_chaintable, deleteChainTable,
        NAME_delete, "Delete all matching symbols")
]

# PORT: chaintable.c get_chainTable
const get_chainTable = nothing

# PORT: chaintable.c rc_chainTable
const rc_chainTable = nothing

# PORT: chaintable.c chainTable_termnames
const chainTable_termnames = Name[NAME_buckets]

# PORT: chaintable.c chainTable_decls
const chainTable_decls = @ClassDecl var_chainTable send_chainTable get_chainTable rc_chainTable 1 chainTable_termnames

# PORT: chaintable.c makeClassChainTable
@pce function makeClassChainTable(class::Class)::status
    return declareClass(class, chainTable_decls)
end
