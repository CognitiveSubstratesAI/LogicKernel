# UPSTREAM: swipl-devel packages/xpce/src/evt/eventtree.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: eventtree.c initialiseEventTree
@pce function initialiseEventTree(t::EventTreeObj, n::EventNodeObj)::status
    @assign t root NIL
    @assign t table newObject(GD.ClassHashTable, toInt(101))

    notDefault(n) && rootEventTree(t, n)

    return SUCCEED
end

# PORT: eventtree.c rootEventTree
@pce function rootEventTree(t::EventTreeObj, n::EventNodeObj)::status
    notNil(t.root) && return errorPce(t, NAME_alreadyHasRoot)

    @assign t root n
    @assign n parent t
    addNodeEventTree(t, n)

    return SUCCEED
end

# PORT: eventtree.c addNodeEventTree
@pce function addNodeEventTree(t::EventTreeObj, n::EventNodeObj)::status
    return appendHashTable(t.table, n.value, n)
end

# PORT: eventtree.c getNodeEventTree
@pce function getNodeEventTree(t::EventTreeObj, value::PceAny)::Union{Nothing, EventNodeObj}
    return getMemberHashTable(t.table, value)
end

# ── class declaration ─────────────────────────────────

# PORT: eventtree.c var_eventTree
const var_eventTree = vardecl[
    SV(
        NAME_root, "event_node", IV_GET | IV_STORE, rootEventTree,
        NAME_hierarchy, "Root node of the hierarchy"
    ),
    IV(NAME_table, "hash_table", IV_NONE, NAME_hashing, "Hashtable to find nodes by value")
]

# PORT: eventtree.c send_eventTree
const send_eventTree = senddecl[
    SM(
    NAME_initialise, 1, "root=[event_node]", initialiseEventTree,
    DEFAULT, "Create from root node"
),
]

# PORT: eventtree.c get_eventTree
const get_eventTree = getdecl[
    GM(
    NAME_node, 1, "event_node", "name|int", getNodeEventTree,
    NAME_lookup, "Find a node from it's associated value"
),
]

# PORT: eventtree.c rc_eventTree
const rc_eventTree = nothing

# PORT: eventtree.c eventTree_termnames
const eventTree_termnames = Name[NAME_root]

# PORT: eventtree.c eventTree_decls
const eventTree_decls = ClassDecl(
    var_eventTree, send_eventTree, get_eventTree, rc_eventTree, 1, eventTree_termnames
)

# PORT: eventtree.c makeClassEventTree
@pce function makeClassEventTree(class::Class)::status
    return declareClass(class, eventTree_decls)
end
