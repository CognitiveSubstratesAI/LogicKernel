# UPSTREAM: swipl-devel packages/xpce/src/evt/eventnode.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: eventnode.c initialiseEventNode
@pce function initialiseEventNode(
    n::EventNodeObj, value::PceAny, parent::EventNodeObj, summary::StringObj
)::status
    isDefault(parent) && (parent = EventNodeObj(NIL))
    isDefault(summary) && (summary = StringObj(NIL))
    @assign n value value
    @assign n summary summary

    if isName(parent)
        isdefined(GD, :EventTree) || realiseClass(GD.ClassEvent)

        p = getNodeEventTree(GD.EventTree, parent)
        p === nothing && return errorPce(GD.EventTree, NAME_noEvent, parent)
        parent = p
    end

    notNil(parent) && sonEventNode(parent, n)

    return SUCCEED
end

# PORT: eventnode.c sonEventNode
@pce function sonEventNode(n::EventNodeObj, son::EventNodeObj)::status
    notNil(son.parent) && return errorPce(son, NAME_alreadyHasParent)

    if isNil(n.sons)
        @assign n sons newObject(GD.ClassChain)
    end
    appendChain(n.sons, son)
    son.parent = n

    addNodeEventTree(getTreeEventNode(n), son)

    return SUCCEED
end

# PORT: eventnode.c isAEventNode
"""
The parent of the root is the event_tree. C reads on in the tree and its table as if they were nodes, until a word is no
object; `super` is a node, so nothing equal can be found there and the walk ends at the first parent that is no node.
"""
@pce function isAEventNode(sb::EventNodeObj, super::EventNodeObj)::status
    while true
        sb == super && return SUCCEED
        instanceOfObject(sb.parent, GD.ClassEventNode) || return FAIL
        sb = sb.parent
    end
end

# PORT: eventnode.c getTreeEventNode
@pce function getTreeEventNode(n::EventNodeObj)::Union{Nothing, EventTreeObj}
    while instanceOfObject(n.parent, GD.ClassEventNode)
        n = n.parent
    end
    instanceOfObject(n.parent, GD.ClassEventTree) && return EventTreeObj(n.parent)

    return nothing
end

# ── class declaration ─────────────────────────────────

# PORT: eventnode.c T_initialise as T_initialise_eventnode
const T_initialise_eventnode = [
    "value=name", "parent=[name|event_node]*", "summary=[string]*"
]

# PORT: eventnode.c var_eventNode
const var_eventNode = vardecl[
    IV(NAME_value, "event_id", IV_GET, NAME_value, "Value of the node"),
    IV(
        NAME_parent, "event_node|event_tree", IV_GET,
        NAME_hierarchy, "Direct parent of the node"
    ),
    IV(NAME_sons, "chain*", IV_GET, NAME_hierarchy, "Chain of direct sons"),
    IV(NAME_summary, "string*", IV_BOTH, NAME_manual, "What events of this type mean")
]

# PORT: eventnode.c send_eventNode
const send_eventNode = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_eventnode, initialiseEventNode,
        DEFAULT, "Create from value, parent and summary"
    ),
    SM(NAME_son, 1, "event_node", sonEventNode, NAME_edit, "Add a son to the node"),
    SM(
        NAME_isA, 1, "event_node", isAEventNode,
        NAME_test, "Test if node is a subnode of argument"
    )
]

# PORT: eventnode.c get_eventNode
const get_eventNode = getdecl[
    GM(
    NAME_tree, 0, "event_tree", nothing, getTreeEventNode,
    NAME_organisation, "The tree holding this event_node"
),
]

# PORT: eventnode.c rc_eventNode
const rc_eventNode = nothing

# PORT: eventnode.c eventNode_termnames
const eventNode_termnames = Name[NAME_value, NAME_parent]

# PORT: eventnode.c eventNode_decls
const eventNode_decls = ClassDecl(
    var_eventNode, send_eventNode, get_eventNode, rc_eventNode, 2, eventNode_termnames
)

# PORT: eventnode.c makeClassEventNode
@pce function makeClassEventNode(class::Class)::status
    return declareClass(class, eventNode_decls)
end
