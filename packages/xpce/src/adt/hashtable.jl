# UPSTREAM: swipl-devel packages/xpce/src/adt/hashtable.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class hash_table: an open hash table from any object to any object. USE_PRIMES and O_COUNT are off, as in the C build, so
# printStatisticsHashTable and getShiftsHashTable, with their rows of the class, are not compiled and not here.

"C's `&symbol->name` and `&symbol->value` as the `field` argument of `assignField`: the address of an `Any` that is no slot."
struct symbolfield <: Ref{PceAny}
    s::symbol
    isname::Bool
end
Base.getindex(r::symbolfield)::PceAny = r.isname ? r.s.name : r.s.value
Base.setindex!(r::symbolfield, v) = (r.isname ? (r.s.name = v) : (r.s.value = v); r)

"C's `ht->symbols` where it is read as an array."
@inline symbolsOf(ht::HashTable)::Vector{symbol} = ht.symbols::Vector{symbol}

"C's `alloc(n * sizeof(struct symbol))` with the loop that makes every name and value NULL."
allocSymbols(n::Int)::Vector{symbol} = symbol[symbol(nothing, nothing) for _ in 1:n]

# PORT: hashtable.c assign_symbol_value
@inline function assign_symbol_value(ht::HashTable, s::symbol, value::PceAny)::Nothing
    if ht.refer == NAME_both || ht.refer == NAME_value
        assignField(instance(ht), symbolfield(s, false), value)
    else
        s.value = value
    end
    return nothing
end

# PORT: hashtable.c assign_symbol_name
@inline function assign_symbol_name(ht::HashTable, s::symbol, name::PceAny)::Nothing
    if ht.refer == NAME_both || ht.refer == NAME_name
        assignField(instance(ht), symbolfield(s, true), name)
    else
        s.name = name
    end
    return nothing
end

# PORT: hashtable.c nextBucketSize as nextBucketSize_hashtable
@pce function nextBucketSize_hashtable(n::Int)::Int
    m = 2
    while m < n
        m <<= 1
    end
    return m
end

# PORT: hashtable.c createHashTable
@pce function createHashTable(buckets::PceInt, refer::Name)::HashTable
    ht::HashTable = alloc(structsize(HashTable))

    initHeaderObj(ht, isdefined(GD, :ClassHashTable) ? GD.ClassHashTable : nothing)
    initialiseHashTable(ht, buckets, refer)
    createdObject(ht, NAME_new)

    return ht
end

# PORT: hashtable.c freeHashTable
@pce function freeHashTable(ht::HashTable)::status
    unlinkHashTable(ht)
    unalloc(structsize(HashTable), ht)

    return SUCCEED
end

# PORT: hashtable.c initialiseHashTable
@pce function initialiseHashTable(ht::HashTable, buckets::PceInt, refer::Name)::status
    n = isDefault(buckets) ? 5 : valInt(buckets)

    ht.refer = isDefault(refer) ? NAME_both : refer
    n = nextBucketSize_hashtable(n)
    ht.size = ZERO
    ht.buckets = n
    ht.symbols = allocSymbols(n)

    return SUCCEED
end

# PORT: hashtable.c unlinkHashTable
@pce function unlinkHashTable(ht::HashTable)::status
    if ht.symbols !== nothing
        if ht.refer != NAME_none
            clearHashTable(ht)
        end

        ht.symbols = nothing
    end

    return SUCCEED
end

# load/save format:
#
# <hashtable>		::= <pce-slots> {<symbol>} 'X'
#
# <symbol>		::= 's' <key> <value>
# <key>			::= <any>
# <value>			::= <any>

# PORT: hashtable.c storeHashTable
@pce function storeHashTable(ht::HashTable, file::FileObj)::status
    @TRY storeSlotsObject(ht, file)

    @for_hash_table ht s begin
        storeCharFile(file, Int('s'))
        storeObject(s.name, file)
        storeObject(s.value, file)
    end

    storeCharFile(file, Int('X'))

    return SUCCEED
end

# PORT: hashtable.c loadHashTable
@pce function loadHashTable(ht::HashTable, fd::IOSTREAM, def::ClassDef)::status
    loadSlotsObject(ht, fd, def)

    buckets = isNil(ht.size) ? 5 : div(valInt(ht.size) * 4, 3) + 4
    buckets = nextBucketSize_hashtable(buckets)
    if isNil(ht.refer) || isOn(ht.refer)
        @assign ht refer NAME_both
    end

    @assign ht size ZERO
    ht.buckets = buckets
    ht.symbols = allocSymbols(buckets)

    while true
        c = Int(Sgetc(fd))

        if c == Int('s')
            key = loadObject(fd)
            @TRY key !== nothing
            value = loadObject(fd)
            @TRY value !== nothing
            if GD.restoreVersion < 8 && instanceOfObject(ht, GD.ClassChainTable)
                appendChainTable(ht, key, value)
            else
                appendHashTable(ht, key, value)
            end
        elseif c == Int('X')
            return SUCCEED
        else
            return errorPce(GD.LoadFile, NAME_illegalCharacter, toInt(c), toInt(Stell(fd)))
        end
    end
end

# PORT: hashtable.c convertOldSlotHashTable
@pce function convertOldSlotHashTable(ht::HashTable, slot::Name, value::PceAny)::status
    if slot == NAME_unique && value == OFF
        errorPce(ht, NAME_loadMessage, CtoString("Migrating to a chain_table"))
        ht.class = GD.ClassChainTable           # Brrrrrr!

        return SUCCEED
    else
        argv = PceAny[slot, value]
        return vm_send(ht, NAME_convertOldSlot, ht.class.super_class, 2, argv)
    end
end

# PORT: hashtable.c checkMemberHashTable
@pce function checkMemberHashTable(ht::HashTable, name::PceAny, value::PceAny)::Int
    hashkey = hashKey(name, ht.buckets)
    shifts = 0

    while true
        s = symbolsOf(ht)[hashkey + 1]
        if s.name == name
            @pceassert s.value == value
            return shifts
        end
        if s.name === nothing
            return Int(FAIL)
        end
        shifts += 1
        if (hashkey += 1) == ht.buckets
            hashkey = 0
        end
    end
end

# PORT: hashtable.c infoHashTable
@pce function infoHashTable(ht::HashTable)::status
    shifts = 0
    members = 0

    for s in symbolsOf(ht)
        if s.name !== nothing
            shifts += checkMemberHashTable(ht, s.name, s.value)
            members += 1
        end
    end

    Cprintf(
        "%s: %d buckets holding %d members, %d shifts\n", pp(ht), ht.buckets, members,
        shifts
    )

    return SUCCEED
end

# PORT: hashtable.c bucketsHashTable
@pce function bucketsHashTable(ht::HashTable, buckets::PceInt)::status
    bs = valInt(buckets)
    old = symbolsOf(ht)
    refer = ht.refer

    bs = maxPCE(bs, div(4 * valInt(ht.size), 3))
    bs = nextBucketSize_hashtable(bs)
    ht.size = ZERO
    ht.buckets = bs
    ht.symbols = allocSymbols(bs)
    ht.refer = NAME_none

    for s in old
        if s.name !== nothing
            appendHashTable(ht, s.name, s.value)
        end
    end

    ht.refer = refer

    return SUCCEED
end

# PORT: hashtable.c appendHashTable
@pce function appendHashTable(ht::HashTable, name::PceAny, value::PceAny)::status
    if 4 * valInt(ht.size) + 5 > 3 * ht.buckets
        bucketsHashTable(ht, toInt(2 * ht.buckets))
    end

    hashkey = hashKey(name, ht.buckets)

    while true
        s = symbolsOf(ht)[hashkey + 1]
        if s.name == name
            assign_symbol_value(ht, s, value)
            return SUCCEED
        end
        if s.name === nothing
            s.name = s.value = NIL
            assign_symbol_name(ht, s, name)
            assign_symbol_value(ht, s, value)
            @assign ht size add(ht.size, ONE)
            return SUCCEED
        end

        if (hashkey += 1) == ht.buckets
            hashkey = 0
        end
    end
end

# PORT: hashtable.c EMPTY
@inline function EMPTY(ht::HashTable, i::Int)::Nothing
    assign_symbol_name(ht, symbolsOf(ht)[i + 1], NIL)
    assign_symbol_value(ht, symbolsOf(ht)[i + 1], NIL)
    s = symbolsOf(ht)[i + 1]
    s.name = s.value = nothing
    return nothing
end

# PORT: hashtable.c deleteHashTable
@pce function deleteHashTable(ht::HashTable, name::PceAny)::status
    i = hashKey(name, ht.buckets)

    while symbolsOf(ht)[i + 1].name !== nothing && symbolsOf(ht)[i + 1].name != name
        if (i += 1) == ht.buckets
            i = 0
        end
    end
    if symbolsOf(ht)[i + 1].name === nothing
        return FAIL                             # not in table
    end

    @assign ht size sub(ht.size, ONE)

    EMPTY(ht, i)                                # R1
    j = i

    while true
        if (i += 1) == ht.buckets               # R2
            i = 0
        end

        si = symbolsOf(ht)[i + 1]
        if si.name === nothing
            return SUCCEED
        end

        r = hashKey(si.name, ht.buckets)
        if (i >= r && r > j) || (r > j && j > i) || (j > i && i >= r)
            continue
        end

        sj = symbolsOf(ht)[j + 1]
        sj.name = si.name
        sj.value = si.value
        si.name = si.value = nothing
        j = i
    end
end

# PORT: hashtable.c clearHashTable
@pce function clearHashTable(ht::HashTable)::status
    for s in symbolsOf(ht)
        assign_symbol_name(ht, s, NIL)
        assign_symbol_value(ht, s, NIL)
        s.name = s.value = nothing
    end

    ht.size = ZERO

    return SUCCEED
end

#		 *******************************
#		 *      ACCESS TO C-SLOTS      *
#		 *******************************

# PORT: hashtable.c emptyHashTable
@pce function emptyHashTable(ht::HashTable)::status
    return ht.size == ZERO ? SUCCEED : FAIL
end

# PORT: hashtable.c getBucketsHashTable
@pce function getBucketsHashTable(ht::HashTable)::PceInt
    return toInt(ht.buckets)
end

#		 *******************************
#		 *             FOR             *
#		 *******************************

"C's copy of the used symbols that the safe loops run over."
copySymbols(ht::HashTable)::Vector{symbol} =
    symbol[symbol(s.name, s.value) for s in symbolsOf(ht) if s.name !== nothing]

# PORT: hashtable.c forAllHashTable
@pce function forAllHashTable(ht::HashTable, code::Code, safe::BoolObj)::status
    if safe == OFF
        for s in symbolsOf(ht)
            if s.name !== nothing
                @TRY forwardCode(code, s.name, s.value)
            end
        end
    else
        for q in copySymbols(ht)
            if (nonObject(q.name) || !isFreedObj(q.name)) &&
                (nonObject(q.value) || !isFreedObj(q.value))
                @TRY forwardCode(code, q.name, q.value)
            end
        end
    end

    return SUCCEED
end

# PORT: hashtable.c forSomeHashTable
@pce function forSomeHashTable(ht::HashTable, code::Code, safe::BoolObj)::status
    if safe == OFF
        for s in symbolsOf(ht)
            if s.name !== nothing
                forwardCode(code, s.name, s.value)
            end
        end
    else
        for q in copySymbols(ht)
            if (nonObject(q.name) || !isFreedObj(q.name)) &&
                (nonObject(q.value) || !isFreedObj(q.value))
                forwardCode(code, q.name, q.value)
            end
        end
    end

    return SUCCEED
end

# PORT: hashtable.c getFindKeyHashTable
@pce function getFindKeyHashTable(ht::HashTable, code::Code)::PceAny
    for s in symbolsOf(ht)
        if s.name !== nothing
            if forwardCode(code, s.name, s.value)
                return s.name
            end
        end
    end

    return nothing
end

# PORT: hashtable.c getFindValueHashTable
@pce function getFindValueHashTable(ht::HashTable, code::Code)::PceAny
    for s in symbolsOf(ht)
        if s.name !== nothing
            if forwardCode(code, s.name, s.value)
                return s.value
            end
        end
    end

    return nothing
end

# PORT: hashtable.c memberHashTable
"""
->_member: <-member types its key as `any', which excludes host data.  This one takes anything, so it can be asked about an
arbitrary object.
"""
@pce function memberHashTable(ht::HashTable, key::PceAny)::status
    return getMemberHashTable(ht, key) !== nothing ? SUCCEED : FAIL
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: hashtable.c T_actionAcode_safeADboolD as T_actionAcode_safeADboolD_hashtable
const T_actionAcode_safeADboolD_hashtable = String["action=code", "safe=[bool]"]

# PORT: hashtable.c T_append as T_append_hashtable
const T_append_hashtable = String["key=any", "value=any"]

# PORT: hashtable.c T_Append as T_Append_hashtable
const T_Append_hashtable = String["key=any|function", "value=any|function"]

# PORT: hashtable.c T_convertOldSlot as T_convertOldSlot_hashtable
const T_convertOldSlot_hashtable = String["name", "any"]

# PORT: hashtable.c T_initialise as T_initialise_hashtable
const T_initialise_hashtable = String["buckets=[int]", "refer=[{none,name,value,both}]"]

# PORT: hashtable.c var_hashTable
const var_hashTable = vardecl[
    IV(NAME_refer, "{none,name,value,both}", IV_NONE,
        NAME_oms, "Determines which fields create references (internal)"),
    IV(NAME_size, "int", IV_GET,
        NAME_cardinality, "Number of symbols in table"),
    IV(NAME_buckets, "alien:int", IV_NONE,
        NAME_cardinality, "Number of buckets in the table"),
    IV(NAME_symbols, "alien:Symbol", IV_NONE,
        NAME_storage, "Array of symbols")
]

# PORT: hashtable.c send_hashTable
const send_hashTable = senddecl[
    SM(NAME_initialise, 2, T_initialise_hashtable, initialiseHashTable,
        DEFAULT, "Create from buckets and reference mode"),
    SM(NAME_unlink, 0, nothing, unlinkHashTable,
        DEFAULT, "Clear table"),
    SM(NAME_append, 2, T_append_hashtable, appendHashTable,
        NAME_add, "Append association to table"),
    SM(NAME_Append, 2, T_Append_hashtable, appendHashTable,
        NAME_add, "Append association to table (accept functions)"),
    SM(NAME_convertOldSlot, 2, T_convertOldSlot_hashtable, convertOldSlotHashTable,
        NAME_compatibility, "File <-object conversion"),
    SM(NAME_clear, 0, nothing, clearHashTable,
        NAME_delete, "Delete all entries"),
    SM(NAME_delete, 1, "key=any", deleteHashTable,
        NAME_delete, "Delete all matching symbol"),
    SM(NAME_forAll, 2, T_actionAcode_safeADboolD_hashtable, forAllHashTable,
        NAME_iterate, "Run code on all values; demand acceptance ([safe])"),
    SM(NAME_forSome, 2, T_actionAcode_safeADboolD_hashtable, forSomeHashTable,
        NAME_iterate, "Run code on all values ([safe])"),
    SM(NAME_info, 0, nothing, infoHashTable,
        NAME_statistics, "Check consistency and print statistics"),
    SM(NAME_buckets, 1, "int", bucketsHashTable,
        NAME_storage, "Number of buckets in the table"),
    SM(NAME_empty, 0, nothing, emptyHashTable,
        NAME_test, "Test if hash_table has no elements"),
    SM(NAME_Member, 1, "key=unchecked", memberHashTable,
        NAME_test, "Test if key is in the table, whatever it is")
]

# PORT: hashtable.c get_hashTable
const get_hashTable = getdecl[
    GM(NAME_member, 1, "value=any", "key=any", getMemberHashTable,
        NAME_lookup, "Get associated value"),
    GM(NAME_findKey, 1, "key=any", "test=code", getFindKeyHashTable,
        NAME_search, "Find key accepted by code"),
    GM(NAME_findValue, 1, "value=any", "test=code", getFindValueHashTable,
        NAME_search, "Find value accepted by code"),
    GM(NAME_buckets, 0, "buckets=int", nothing, getBucketsHashTable,
        NAME_storage, "Number of buckets in the table")
]

# PORT: hashtable.c rc_hashTable
const rc_hashTable = nothing

# PORT: hashtable.c hashTable_termnames
const hashTable_termnames = Name[NAME_buckets]

# PORT: hashtable.c hashTable_decls
const hashTable_decls = @ClassDecl var_hashTable send_hashTable get_hashTable rc_hashTable 1 hashTable_termnames

# PORT: hashtable.c makeClassHashTable
@pce function makeClassHashTable(class::Class)::status
    declareClass(class, hashTable_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadHashTable), SendFunc(storeHashTable))

    return SUCCEED
end
