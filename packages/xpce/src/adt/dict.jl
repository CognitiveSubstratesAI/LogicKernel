# UPSTREAM: swipl-devel packages/xpce/src/adt/dict.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class dict: an ordered set of dict_items with a key each; a list_browser shows it. The hash table on the keys is made at the
# first use.

# PORT: dict.c HASH_DICT_THRESHOLD
const HASH_DICT_THRESHOLD = 50

# PORT: dict.c initialiseDictv
@pce function initialiseDictv(
    dict::PceDict, argc::Int, argv::AbstractVector{PceAny}
)::status
    @assign dict members newObject(GD.ClassChain)
    @assign dict browser NIL
    @assign dict table NIL

    for i in 1:argc
        appendDict(dict, argv[i])
    end

    return SUCCEED
end

# PORT: dict.c unlinkDict
@pce function unlinkDict(dict::PceDict)::status
    if notNil(dict.browser) && !isFreeingObj(dict.browser)
        sendPCE(dict.browser, NAME_dict, NIL)
    end

    clearDict(dict)

    if notNil(dict.table)
        freeObject(dict.table)
        @assign dict table NIL
    end

    return SUCCEED
end

# ── TABLE ────────────────────────────────────────────────────────────────────────────────────────

# PORT: dict.c getTableDict
@pce function getTableDict(dict::PceDict)::HashTable
    if isNil(dict.table)
        @assign dict table newObject(GD.ClassHashTable)
        @for_cell cell dict.members begin
            di::DictItem = cell.value
            appendHashTable(dict.table, di.key, di)
        end
    end

    return dict.table
end

# ── RENUMBER ─────────────────────────────────────────────────────────────────────────────────────

# PORT: dict.c renumberDict
@pce function renumberDict(dict::PceDict)::status
    index = 0

    @for_cell cell dict.members begin
        di::DictItem = cell.value

        if di.index != toInt(index)
            @assign di index toInt(index)
        end

        index += 1
    end

    return SUCCEED
end

# ── MEMBERSHIP ───────────────────────────────────────────────────────────────────────────────────

# PORT: dict.c getMemberDict
@pce function getMemberDict(dict::PceDict, obj::PceAny)::Union{Nothing, DictItem}
    if instanceOfObject(obj, GD.ClassDictItem)
        di = DictItem(obj)

        if di.dict == dict
            return di
        end

        return nothing
    end

    if instanceOfObject(obj, GD.ClassCharArray)
        obj = toName(obj)
    end

    if notNil(dict.table)
        return getMemberHashTable(dict.table, obj)
    elseif valInt(dict.members.size) > HASH_DICT_THRESHOLD
        return getMemberHashTable(getTableDict(dict), obj)
    else
        @for_cell cell dict.members begin
            di = DictItem(cell.value)

            if di.key == obj
                return di
            end
        end

        return nothing
    end
end

# PORT: dict.c memberDict
@pce function memberDict(dict::PceDict, obj::PceAny)::status
    if getMemberDict(dict, obj) !== nothing
        return SUCCEED
    end

    return FAIL
end

# ── APPEND/DELETE ────────────────────────────────────────────────────────────────────────────────

# PORT: dict.c deleteDict
@pce function deleteDict(dict::PceDict, obj::PceAny)::status
    if !isFreeingObj(dict)
        di = getMemberDict(dict, obj)
        di === nothing && return FAIL

        addCodeReference(dict)
        if notNil(dict.browser) && !isFreeingObj(dict.browser)
            sendPCE(dict.browser, NAME_DeleteItem, di)
        end
        if notNil(dict.table)
            deleteHashTable(dict.table, di.key)
        end
        @assign di dict NIL
        deleteChain(dict.members, di)
        renumberDict(dict)
        delCodeReference(dict)
    end

    return SUCCEED
end

# PORT: dict.c appendDict
@pce function appendDict(dict::PceDict, di::DictItem)::status
    if di.dict == dict
        return SUCCEED
    end

    if notNil(di.dict)
        addCodeReference(di)
        deleteDict(di.dict, di)
        delCodeReference(di)
    end

    @assign di dict dict
    @assign di index dict.members.size
    if notNil(dict.table)
        appendHashTable(dict.table, di.key, di)
    end
    appendChain(dict.members, di)

    if notNil(dict.browser)
        sendPCE(dict.browser, NAME_InsertItem, di)
    end

    return SUCCEED
end

# PORT: dict.c membersDict
@pce function membersDict(dict::PceDict, members::Chain)::status
    @TRY sendPCE(dict, NAME_clear)
    @for_cell cell members begin
        @TRY sendPCE(dict, NAME_append, cell.value)
    end

    return SUCCEED
end

# PORT: dict.c insertAfterDict
@pce function insertAfterDict(dict::PceDict, di::DictItem, after::PceAny)::status
    a::PceAny = NIL
    if notNil(after)
        a = getMemberDict(dict, after)
        a === nothing && return FAIL
    end

    if notNil(di.dict)
        addCodeReference(di)
        deleteDict(di.dict, di)
        delCodeReference(di)
    end

    @assign di dict dict
    if notNil(dict.table)
        appendHashTable(dict.table, di.key, di)
    end
    insertAfterChain(dict.members, di, a)
    renumberDict(dict)

    if notNil(dict.browser)
        sendPCE(dict.browser, NAME_InsertItem, di)
    end

    return SUCCEED
end

# PORT: dict.c getFindIndexDict
@pce function getFindIndexDict(dict::PceDict, ln::PceInt)::Union{Nothing, DictItem}
    @for_cell cell dict.members begin
        di = DictItem(cell.value)
        if di.index == ln
            return di
        end
    end
    return nothing
end

# PORT: dict.c getFindPrefixDict
@pce function getFindPrefixDict(
    dict::PceDict, str::StringObj, from::PceInt, ign_case::BoolObj
)::Union{Nothing, DictItem}
    if isDefault(ign_case)
        ign_case = OFF
    end

    cell = getNth0CellChain(dict.members, isDefault(from) ? ZERO : from)
    cell === nothing && return nothing
    while notNil(cell)
        di = DictItem(cell.value)
        label = getTextLabelDictItem(di)

        if label !== nothing
            if ign_case == OFF
                if str_prefix(label.data, str.data)
                    return di
                end
            else
                if str_icase_prefix(label.data, str.data)
                    return di
                end
            end
        end
        cell = cell.next
    end

    return nothing
end

# ── SORTING ──────────────────────────────────────────────────────────────────────────────────────

# PORT: dict.c sort_ignore_case as dict_state
"The statics of dict.c: how `compare_labels` compares."
mutable struct dict_state
    sort_ignore_case::Bool
    sort_ignore_blanks::Bool
    dict_state() = new(false, false)
end
const S_dict = dict_state()

# PORT: dict.c compare_labels
@pce function compare_labels(s1::PceString, s2::PceString)::Int
    if S_dict.sort_ignore_blanks
        t1 = LocalString(s1.s_iswide, s1.s_size)
        t2 = LocalString(s2.s_iswide, s2.s_size)

        str_cpy(t1, s1)
        str_cpy(t2, s2)
        str_strip(t1)
        str_strip(t2)

        if S_dict.sort_ignore_case
            return str_icase_cmp(t1, t2)
        else
            return str_cmp(t1, t2)
        end
    else
        if S_dict.sort_ignore_case
            return str_icase_cmp(s1, s2)
        else
            return str_cmp(s1, s2)
        end
    end
end

# PORT: dict.c compare_dict_items
"""
Labels that are markup are compared without the markup. The text of such a label is a new string that we discard
immediately, as sorting compares many labels. (C is given the addresses of two array elements; here the two items.)
"""
@pce function compare_dict_items(d1::DictItem, d2::DictItem)::Int
    l1 = getLabelDictItem(d1)
    l2 = getLabelDictItem(d2)
    rc = 0

    if l1 !== nothing && l2 !== nothing
        c1::CharArray = textLabel(l1)
        c2::CharArray = textLabel(l2)

        rc = compare_labels(c1.data, c2.data)

        if c1 != l1
            doneObject(c1)
        end
        if c2 != l2
            doneObject(c2)
        end
    end

    return rc
end

# PORT: dict.c insertDict
@pce function insertDict(dict::PceDict, di::DictItem)::status
    codesort = false

    # not sorted or empty: just append
    if isNil(dict.sort_by) || dict.members.size == ZERO
        return appendDict(dict, di)
    end

    # delete from possible old dict
    if notNil(di.dict)
        addCodeReference(di)
        deleteDict(di.dict, di)
        delCodeReference(di)
    end

    # find out sorting rules
    if isDefault(dict.sort_by)
        S_dict.sort_ignore_case = false
        S_dict.sort_ignore_blanks = false
    else
        GD.qsortCompareCode = dict.sort_by
        codesort = true
    end

    # after the last: use append
    di2 = DictItem(getTailChain(dict.members))
    cmp = codesort ? qsortCompareObjects(di, di2) : compare_dict_items(di, di2)
    if cmp >= 0
        return appendDict(dict, di)
    end

    # associate with the dict
    @assign di dict dict
    if notNil(dict.table)
        appendHashTable(dict.table, di.key, di)
    end

    # find its place
    @for_cell cell dict.members begin
        di2 = DictItem(cell.value)

        cmp = codesort ? qsortCompareObjects(di, di2) : compare_dict_items(di, di2)
        if cmp < 0
            dict.members.current = cell
            insertChain(dict.members, di)
            break
        end
    end

    renumberDict(dict)

    if notNil(dict.browser)
        sendPCE(dict.browser, NAME_InsertItem, di)
    end

    return SUCCEED
end

# PORT: dict.c sortDict
"C's `qsort` is `sort!` with MergeSort and this order, as in `sortChain` (adt/chain.jl)."
@pce function sortDict(
    dict::PceDict, code_or_ign_case::PceAny, ign_blanks::BoolObj, reverse::BoolObj
)::status
    codesort = false
    oldrev = GD.qsortReverse

    if valInt(dict.members.size) <= 1
        return SUCCEED
    end

    sortcode::PceAny = code_or_ign_case
    if !instanceOfObject(sortcode, GD.ClassCode) && isDefault(code_or_ign_case)
        sortcode = dict.sort_by
    end
    if instanceOfObject(sortcode, GD.ClassCode)
        GD.qsortCompareCode = Code(sortcode)
        codesort = true
    else
        if isDefault(code_or_ign_case)
            code_or_ign_case = getClassVariableValueObject(dict, NAME_sortIgnoreCase)
        end
        if isDefault(ign_blanks)
            ign_blanks = getClassVariableValueObject(dict, NAME_sortIgnoreBlanks)
        end

        S_dict.sort_ignore_case = (code_or_ign_case == ON)
        S_dict.sort_ignore_blanks = (ign_blanks == ON)
    end

    count = valInt(dict.members.size)
    items = Vector{DictItem}(undef, count)
    i = 0
    @for_cell cell dict.members begin
        items[i + 1] = DictItem(cell.value)
        i += 1
    end

    GD.qsortReverse = (reverse == ON)
    if codesort
        sort!(items; alg=MergeSort, lt=(a, b) -> qsortCompareObjects(b, a) > 0)
    else
        sort!(items; alg=MergeSort, lt=(a, b) -> compare_dict_items(b, a) > 0)
    end
    GD.qsortReverse = oldrev

    # see whether something changed
    i = 0
    cell = dict.members.head
    while i < count
        if cell.value != items[i + 1]
            break
        end
        i += 1
        cell = cell.next
    end
    if i == count                                      # no change
        return SUCCEED
    end

    if notNil(dict.browser)
        sendPCE(dict.browser, NAME_Clear)
    end

    old = dict.members                                 # reference count
    lockObject(old, ON)
    @assign dict members newObject(GD.ClassChain)

    if notNil(dict.table)
        clearHashTable(dict.table)
        @assign dict table NIL
    end

    for item in items
        @assign item dict NIL
        appendDict(dict, item)
    end

    freeObject(old)

    return SUCCEED
end

# PORT: dict.c sortByDict
@pce function sortByDict(dict::PceDict, code::Code)::status
    @assign dict sort_by code
    if notNil(code)
        return sendPCE(dict, NAME_sort)
    end

    return SUCCEED
end

# PORT: dict.c getMatchDict
@pce function getMatchDict(dict::PceDict, name::CharArray)::Union{Nothing, Chain}
    matching::Chain = answerObject(GD.ClassChain)

    @for_cell cell dict.members begin
        di = DictItem(cell.value)
        label = getTextLabelDictItem(di)

        if label !== nothing && str_sub(label.data, name.data)
            appendChain(matching, di)
        end
    end

    return matching
end

# PORT: dict.c clearDict
@pce function clearDict(dict::PceDict)::status
    if dict.members.size == ZERO
        return SUCCEED
    end

    if notNil(dict.browser) && !isFreeingObj(dict.browser)
        sendPCE(dict.browser, NAME_Clear)
    end

    if notNil(dict.table)
        clearHashTable(dict.table)
        @assign dict table NIL
    end
    @for_cell cell dict.members begin
        di = DictItem(cell.value)
        @assign di dict NIL
    end
    clearChain(dict.members)

    return SUCCEED
end

# PORT: dict.c forAllDict
@pce function forAllDict(d::PceDict, code::Code, safe::BoolObj)::status
    return forAllChain(d.members, code, safe)
end

# PORT: dict.c forSomeDict
@pce function forSomeDict(d::PceDict, code::Code, safe::BoolObj)::status
    return forSomeChain(d.members, code, safe)
end

# PORT: dict.c getFindDict
@pce function getFindDict(d::PceDict, code::Code)::PceAny
    return getFindChain(d.members, code)
end

# PORT: dict.c getFindAllDict
@pce function getFindAllDict(d::PceDict, code::Code)::Union{Nothing, Chain}
    return getFindAllChain(d.members, code)
end

# PORT: dict.c getBrowserDict
@pce function getBrowserDict(d::PceDict)::PceAny
    if notNil(d.browser)
        lb = ListBrowser(d.browser)

        if instanceOfObject(lb.device, GD.ClassBrowser)
            return lb.device
        else
            return lb
        end
    end

    return nothing
end

# ── VISUAL ───────────────────────────────────────────────────────────────────────────────────────

# PORT: dict.c getContainsDict
@pce function getContainsDict(d::PceDict)::Chain
    return d.members
end

# ── CLASS DECLARATION ─────────────────────────────────────────────────────────────────────────────

# PORT: dict.c T_sort as T_sort_dict
const T_sort_dict = String["[bool|code|function]", "ignore_blanks=[bool]", "reverse=[bool]"]

# PORT: dict.c T_actionAcode_safeADboolD as T_actionAcode_safeADboolD_dict
const T_actionAcode_safeADboolD_dict = String["action=code", "safe=[bool]"]

# PORT: dict.c T_insertAfter as T_insertAfter_dict
const T_insertAfter_dict = String["after=dict_item", "item=any|dict_item*"]

# PORT: dict.c T_findPrefix as T_findPrefix_dict
const T_findPrefix_dict = String["for=string", "from=[int]", "no_exact_case=[bool]"]

# PORT: dict.c var_dict
const var_dict = vardecl[
    IV(
        NAME_browser, "list_browser*", IV_NONE,
        NAME_visualisation, "Associated browser (visualisation)"
    ),
    IV(NAME_members, "chain", IV_GET, NAME_organisation, "Objects in the dictionary"),
    IV(NAME_table, "hash_table*", IV_NONE, NAME_hashing, "Hashtable for access on key"),
    SV(
        NAME_sortBy, "[code]*", IV_GET|IV_STORE, sortByDict,
        NAME_order, "Sorting rule to apply"
    )
]

# PORT: dict.c send_dict
const send_dict = senddecl[
    SM(
        NAME_initialise, 1, "member=dict_item ...", initialiseDictv,
        DEFAULT, "Create a dict and append the arguments"
    ),
    SM(
        NAME_unlink, 0, nothing, unlinkDict,
        DEFAULT, "Destroy hash-table and unlink from browser"
    ),
    SM(
        NAME_append, 1, "item=dict_item", appendDict,
        NAME_add, "Append dict_item at the end"
    ),
    SM(
        NAME_insert, 1, "item=dict_item", insertDict,
        NAME_add, "Insert dict_item according to <-sort_by"
    ),
    SM(
        NAME_insertAfter, 2, T_insertAfter_dict, insertAfterDict,
        NAME_add, "Insert item after 2nd (or prepend)"
    ),
    SM(NAME_clear, 0, nothing, clearDict, NAME_delete, "Delete all members"),
    SM(
        NAME_delete, 1, "any|dict_item", deleteDict,
        NAME_delete, "Delete dict_item or name"
    ),
    SM(
        NAME_forAll, 2, T_actionAcode_safeADboolD_dict, forAllDict,
        NAME_iterate, "Run code on all dict_items, demand acceptance ([safe])"
    ),
    SM(
        NAME_forSome, 2, T_actionAcode_safeADboolD_dict, forSomeDict,
        NAME_iterate, "Run code on all dict_items ([safe])"
    ),
    SM(NAME_sort, 3, T_sort_dict, sortDict, NAME_order, "Sort contents"),
    SM(
        NAME_member, 1, "any|dict_item", memberDict,
        NAME_set, "Test if dict_item or name is member"
    ),
    SM(
        NAME_members, 1, "chain", membersDict,
        NAME_set, "->clear and ->append elements of chain"
    )
]

# PORT: dict.c get_dict
const get_dict = getdecl[
    GM(
        NAME_containedIn, 0, "list_browser|browser", nothing, getBrowserDict,
        DEFAULT, "Equivalent to <-browser"
    ),
    GM(
        NAME_contains, 0, "chain", nothing, getContainsDict,
        DEFAULT, "Equivalent to <-members"
    ),
    GM(
        NAME_table, 0, "hash_table", nothing, getTableDict,
        NAME_hashing, "Return hash-table key --> dict_item"
    ),
    GM(
        NAME_member, 1, "dict_item", "any|dict_item", getMemberDict,
        NAME_lookup, "Find dict_item from <-key"
    ),
    GM(
        NAME_find, 1, "dict_item", "test=code", getFindDict,
        NAME_search, "First dict_item accepted by code"
    ),
    GM(
        NAME_findAll, 1, "chain", "test=code", getFindAllDict,
        NAME_search, "New chain with dict_items accepted"
    ),
    GM(
        NAME_findPrefix, 3, "dict_item", T_findPrefix_dict, getFindPrefixDict,
        NAME_search, "First item from index int that matches"
    ),
    GM(
        NAME_match, 1, "chain", "char_array", getMatchDict,
        NAME_search, "New chain with items that match argument"
    ),
    GM(
        NAME_browser, 0, "list_browser|browser", nothing, getBrowserDict,
        NAME_visualisation, "ListBrowser or Browser associated"
    )
]

# PORT: dict.c rc_dict
const rc_dict = classvardecl[
    RC(NAME_sortIgnoreBlanks, "bool", "@off", "@on: ignore leading blanks when sorting"),
    RC(NAME_sortIgnoreCase, "bool", "@off", "@on: ignore case when sorting")
]

# PORT: dict.c dict_decls
const dict_decls = ClassDecl(var_dict, send_dict, get_dict, rc_dict, 0, nothing)

# PORT: dict.c makeClassDict
@pce function makeClassDict(class::Class)::status
    declareClass(class, dict_decls)
    saveStyleVariableClass(class, NAME_table, NAME_nil)

    return SUCCEED
end
