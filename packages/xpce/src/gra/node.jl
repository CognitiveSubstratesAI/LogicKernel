# UPSTREAM: swipl-devel packages/xpce/src/gra/node.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: node.c initialiseNode
@pce function initialiseNode(n::Node, gr::Graphical)::status
    @assign n tree NIL
    @assign n image gr
    @assign n parents newObject(GD.ClassChain)
    @assign n sons newObject(GD.ClassChain)
    @assign n sons_size ZERO
    @assign n my_size ZERO
    @assign n level ZERO
    @assign n computed NIL
    @assign n collapsed OFF
    @assign n displayed ON

    return SUCCEED
end

# PORT: node.c unlinkNode
@pce function unlinkNode(n::Node)::status
    tree = n.tree

    if notNil(tree)
        if tree.displayRoot == n
            if tree.root == n
                @assign tree displayRoot NIL
            else
                @assign tree displayRoot tree.root
            end
        end

        if onFlag(tree, F_FREED | F_FREEING)    # destroying the tree
            @for_chain n.sons son freeObject(son)
            @assign n image NIL

            return SUCCEED
        else                           # just remove this node
            @for_cell cell1 n.parents begin
                @for_cell cell2 n.sons begin
                    relateNode(cell1.value, cell2.value, NIL)
                end
            end

            if n == tree.root
                if emptyChain(n.sons)
                    @assign tree root NIL
                else
                    @assign tree root n.sons.head.value
                end

                tree.displayRoot == n && @assign tree displayRoot tree.root
            elseif n == tree.displayRoot
                tree.displayRoot = n.parents.head.value
            end

            unlinkParentsNode(n)
            unlinkSonsNode(n)
        end

        notNil(n.image) && !isFreedObj(n.image) && sendPCE(n.image, NAME_device, NIL)

        @assign n tree NIL
        @assign n image NIL
    end

    return SUCCEED
end

# PORT: node.c unlinkParentsNode
@pce function unlinkParentsNode(n::Node)::status
    @for_chain n.parents parent unrelate_node(parent, n)
    return SUCCEED
end

# PORT: node.c unlinkSonsNode
@pce function unlinkSonsNode(n::Node)::status
    @for_chain n.sons son unrelate_node(n, son)
    return SUCCEED
end

# PORT: node.c getConvertNode
@pce function getConvertNode(class::Class, gr::Graphical)::Union{Nothing, Node}
    instanceOfObject(gr.device, GD.ClassTree) && return getNodeGraphical(gr)

    return newObject(GD.ClassNode, gr)
end

# PORT: node.c computeLevelNode
@pce function computeLevelNode(n::Node, l::PceInt, force::BoolObj)::status
    if n.computed != NAME_level || force == ON
        @assign n computed NAME_level
        @assign n level l

        n.collapsed == ON && return SUCCEED

        nextLevel = inc(l)             # level + 1
        @for_cell cell n.sons begin
            computeLevelNode(cell.value, nextLevel, force)
        end
    else
        valInt(l) > valInt(n.level) && computeLevelNode(n, l, ON)
    end

    return SUCCEED
end

# PORT: node.c getComputeSizeNode
@pce function getComputeSizeNode(n::Node, l::PceInt)::PceInt
    hor = n.tree.direction != NAME_vertical

    if n.computed == NAME_size ||      # already done
        n.level != l               # to be done in another brance
        return ZERO
    end

    @assign n computed NAME_size
    @assign n my_size getv(n.image, hor ? NAME_height : NAME_width, 0, PceAny[])

    if n.collapsed == ON
        @assign n sons_size ZERO
        return n.my_size
    end

    nextLevel = inc(l)                 # level + 1

    sons_size = 0                      # total size of sons
    @for_cell cell n.sons begin
        if cell != n.sons.head         # not first
            sons_size += valInt(n.tree.neighbourGap)
        end
        sons_size += valInt(getComputeSizeNode(cell.value, nextLevel))
    end

    @assign n sons_size toInt(sons_size)

    if n.tree.direction == NAME_list
        if notNil(n.sons.head)
            return add(add(n.sons_size, n.my_size), n.tree.neighbourGap)
        else
            return n.my_size
        end
    else
        return maxInt(n.sons_size, n.my_size)
    end
end

# PORT: node.c computeLayoutNode
@pce function computeLayoutNode(n::Node, l::PceInt, x::PceInt, y::PceInt)::status
    t = n.tree
    gr = n.image
    hor = t.direction != NAME_vertical
    list = t.direction == NAME_list
    size = maxInt(n.my_size, n.sons_size)

    n.displayed == OFF && return SUCCEED

    (n.computed == NAME_layout || n.level != l) && return SUCCEED
    @assign n computed NAME_layout

    x2 = hor || list ? x : add(x, divPCE(sub(size, n.my_size), TWO))
    y2 = !hor || list ? y : add(y, divPCE(sub(size, n.my_size), TWO))

    if gr.device != t || gr.displayed == OFF
        sendPCE(t, NAME_display, gr)
    end
    if gr.area.x != x2 || gr.area.y != y2
        av = PceAny[x2, y2, DEFAULT, DEFAULT]

        qadSendv(gr, NAME_geometry, 4, av)

        if list
            @for_cell cell n.parents begin
                changedLink(cell.value, n)
            end
        end
    end

    n.collapsed == ON && return SUCCEED

    if list
        x2 = add(x2, t.levelGap)
        y2 = add(y2, add(getPCE(gr, NAME_height), t.neighbourGap))
    elseif hor
        x2 = add(x, add(getPCE(gr, NAME_width), t.levelGap))
        if valInt(n.sons_size) > valInt(size)
            y2 = y
        else
            y2 = add(y, divPCE(sub(size, n.sons_size), TWO))
        end
    else
        y2 = add(y, add(getPCE(gr, NAME_height), t.levelGap))
        if valInt(n.sons_size) > valInt(size)
            x2 = x
        else
            x2 = add(x, divPCE(sub(size, n.sons_size), TWO))
        end
    end

    nextLevel = inc(l)

    @for_cell cell n.sons begin
        son = Node(cell.value)

        if son.level == nextLevel && son.computed != NAME_layout
            computeLayoutNode(son, nextLevel, x2, y2)
            if list
                if notNil(son.sons.head)
                    y2 = toInt(
                        valInt(y2) + valInt(son.sons_size) + valInt(son.my_size) +
                        valInt(t.neighbourGap)
                    )
                else
                    y2 = add(y2, son.my_size)
                end

                y2 = add(y2, t.neighbourGap)
            else
                size = maxInt(son.my_size, son.sons_size)
                if hor
                    y2 = add(y2, add(size, t.neighbourGap))
                else
                    x2 = add(x2, add(size, t.neighbourGap))
                end
            end
        end
    end

    return SUCCEED
end

# PORT: node.c initUpdateDisplayedNode
@pce function initUpdateDisplayedNode(n::Node)::Nothing
    @assign n displayed DEFAULT
    @for_cell cell n.sons begin
        initUpdateDisplayedNode(cell.value)
    end
end

# PORT: node.c markDisplayedNode
@pce function markDisplayedNode(n::Node)::Nothing
    @assign n displayed ON
    if n.collapsed != ON
        @for_cell cell n.sons begin
            markDisplayedNode(cell.value)
        end
    end
end

# PORT: node.c updateDisplayedNode
@pce function updateDisplayedNode(n::Node)::status
    isDefault(n.displayed) && @assign n displayed OFF

    if notNil(n.image) && n.image.displayed != n.displayed
        DisplayedGraphical(n.image, n.displayed)
    end

    @for_cell cell n.sons begin
        updateDisplayedNode(cell.value)
    end

    return SUCCEED
end

# PORT: node.c updateDisplayedTree
@pce function updateDisplayedTree(t::Tree)::status
    if notNil(t.root)
        initUpdateDisplayedNode(t.root)
        notNil(t.displayRoot) && markDisplayedNode(t.displayRoot)
        updateDisplayedNode(t.root)
    end

    return SUCCEED
end

# PORT: node.c moveAfterNode
@pce function moveAfterNode(n::Node, n2::Node)::status
    if isDefault(n2) || isNil(n2)
        head = getHeadChain(n.parents)

        if isObject(head)
            parent = Node(head)

            if isNil(n2)               # @nil: move to the start
                rval = moveAfterChain(parent.sons, n, DEFAULT)
            else                       # @default: move to the end
                tail = getTailChain(parent.sons)

                if tail !== nothing && tail != n
                    rval = moveAfterChain(parent.sons, n, tail)
                elseif tail !== nothing && tail == n
                    return SUCCEED     # is already the last
                else
                    rval = FAIL
                end
            end

            rval && requestComputeTree(n.tree)

            return rval
        end

        return FAIL
    end

    @for_cell cell n.parents begin
        parent = Node(cell.value)

        if memberChain(n2.parents, parent)
            rval = moveAfterChain(parent.sons, n, n2)
            rval && requestComputeTree(n.tree)

            return rval
        end
    end

    return FAIL
end

# PORT: node.c moveBeforeNode
@pce function moveBeforeNode(n::Node, n2::Node)::status
    @for_cell cell n.parents begin
        parent = Node(cell.value)

        if memberChain(n2.parents, parent)
            rval = moveBeforeChain(parent.sons, n, n2)
            rval && requestComputeTree(n.tree)

            return rval
        end
    end

    return FAIL
end

# PORT: node.c moveNode
"`n2` becomes a son of `n`."
@pce function moveNode(n::Node, n2::Node)::status
    if n.tree != n2.tree ||
        isNil(n.tree) ||
        n == n2 ||
        isSonNode(n2, n)
        return FAIL
    end

    memberChain(n.sons, n2) && return SUCCEED

    unlinkParentsNode(n2)
    relateNode(n, n2, NIL)
    requestComputeTree(n.tree)

    return SUCCEED
end

# PORT: node.c sonNode
"Make `n2` a son of `n`."
@pce function sonNode(n::Node, n2::Node, before::Node)::status
    notNil(n2.tree) && n2.tree != n.tree &&
        return errorPce(n, NAME_alreadyShown, n2, n2.tree)

    memberChain(n.sons, n2) && return SUCCEED

    (isParentNode(n, n2) || n2 == n) && return errorPce(n, NAME_wouldBeCyclic)

    relateNode(n, n2, before)

    if notNil(n.tree)
        isNil(n2.tree) && displayTree(n.tree, n2)

        requestComputeTree(n.tree)
    end

    return SUCCEED
end

# PORT: node.c imageNode
"Change image of node."
@pce function imageNode(n::Node, gr::Graphical)::status
    if isNil(n.tree)
        @assign n image gr
    else
        if notNil(n.image)
            dev = n.image.device
            disp = n.image.displayed

            unrelateImagesNode(n)
            sendPCE(n.image, NAME_destroy)
            @assign n image gr
            if notNil(dev) && disp == ON
                sendPCE(dev, NAME_display, gr)
            else
                sendPCE(gr, NAME_device, dev)
            end
        end

        sendPCE(gr, NAME_handle, n.tree.sonHandle)
        sendPCE(gr, NAME_handle, n.tree.parentHandle)
        relateImagesNode(n)

        requestComputeTree(n.tree)
    end

    return SUCCEED
end

# PORT: node.c delete_tree_node
"""
Delete an entire subtree, but leave all nodes that still have a link to the root node of the
tree in the tree. Used in unrelateNode().
"""
@pce function delete_tree_node(n::Node)::status
    tree = n.tree

    isParentNode(n, tree.root) && return SUCCEED    # has some other path

    @for_cell cell n.sons begin
        son = cell.value

        unrelate_node(n, son)
        delete_tree_node(son)
    end
    sendPCE(n, NAME_destroy)

    return SUCCEED
end

# PORT: node.c deleteTreeNode
@pce function deleteTreeNode(n::Node)::status
    @for_cell cell n.parents begin
        unrelate_node(cell.value, n)
    end

    return delete_tree_node(n)
end

# PORT: node.c deleteNode
"""
Delete a node from a tree.  All sons of this node are connected to all parents of this node.
If the node is the root node of the tree it can only be deleted if it has exactly ONE son,
which then becomes the parent.
"""
@pce function deleteNode(n::Node)::status
    return freeObject(n)
end

# PORT: node.c swapTreeNode
"Swap the positions of two entire subtrees."
@pce function swapTreeNode(n::Node, n2::Node)::status
    if n.tree != n2.tree ||
        isNil(n.tree) ||
        isSonNode(n, n2) ||
        isSonNode(n2, n)
        return FAIL
    end

    intersection = getIntersectionChain(n.parents, n2.parents)
    @TRY intersection !== nothing

    @for_cell cell intersection begin
        parent = Node(cell.value)
        swapChain(parent.sons, n, n2)
    end

    swap_parents(n, n2, intersection)
    swap_parents(n2, n, intersection)

    tmp = n2.parents                   # swap the parent chains. Do not
    n2.parents = n.parents             # use assign as `tmp' will drop out
    n.parents = tmp                    # ref. counts is not affected

    freeObject(intersection)
    requestComputeTree(n.tree)

    return SUCCEED
end

# PORT: node.c swap_parents
"""
Swap the son links of the parents of `n` to point to `n2`. Parents in `intersection` are
already swapped.
"""
@pce function swap_parents(n::Node, n2::Node, intersection::Chain)::Nothing
    @for_cell cell n.parents begin
        parent = Node(cell.value)
        memberChain(intersection, parent) && continue
        @for_cell cell2 parent.sons begin
            if cell2.value == n
                unrelateImageNode(parent, n)
                relateImageNode(parent, n2)
                cell2.value = n2       # do not use assign here as the son
                break                  # might drop. Will be corrected
            end                        # in second pass anyway
        end
    end
end

# PORT: node.c sortSonsNode
@pce function sortSonsNode(parent::Node, cmp::Code)::status
    if notNil(parent.sons)
        sortChain(parent.sons, cmp, OFF)

        return requestComputeTree(parent.tree)
    end

    return SUCCEED
end

# PORT: node.c swapNode
"Swap images of two nodes."
@pce function swapNode(n::Node, n2::Node)::status
    (n.tree != n2.tree || isNil(n.tree)) && return FAIL

    unrelateImagesNode(n)
    unrelateImagesNode(n2)

    gr = n.image
    @assign n image n2.image
    @assign n2 image gr

    relateImagesNode(n)
    relateImagesNode(n2)
    requestComputeTree(n.tree)

    return SUCCEED
end

# PORT: node.c relateNode
@pce function relateNode(n::Node, n2::Node, before::Node)::status
    if isNil(before) || isDefault(before)
        appendChain(n.sons, n2)
    else
        insertBeforeChain(n.sons, n2, before)
    end
    appendChain(n2.parents, n)
    notNil(n.tree) && relateImageNode(n, n2)

    return SUCCEED
end

# PORT: node.c relateImageNode
@pce function relateImageNode(n::Node, n2::Node)::status
    if !connectedGraphical(n.image, n2.image, DEFAULT, DEFAULT, DEFAULT)
        connectGraphical(n.image, n2.image, n.tree.link, DEFAULT, DEFAULT)
    end

    return SUCCEED
end

# PORT: node.c unrelate_node
@pce function unrelate_node(n::Node, n2::Node)::status
    addCodeReference(n)
    addCodeReference(n2)

    if deleteChain(n.sons, n2) && deleteChain(n2.parents, n)
        unrelateImageNode(n, n2)
        rval = SUCCEED
    else
        rval = FAIL
    end

    delCodeReference(n)
    delCodeReference(n2)

    return rval
end

# PORT: node.c unrelateNode
@pce function unrelateNode(n::Node, n2::Node)::status
    rval = SUCCEED

    isNil(n.tree) && return SUCCEED    # cannot be related yet

    if memberChain(n.sons, n2)
        unrelate_node(n, n2)
        delete_tree_node(n2)           # throw away unconnected subtree
    elseif memberChain(n2.sons, n)
        unrelate_node(n2, n)
        delete_tree_node(n)
    else
        rval = FAIL
    end

    requestComputeTree(n.tree)

    return rval
end

# PORT: node.c unrelateImageNode
@pce function unrelateImageNode(n::Node, n2::Node)::status    # parent, son
    disconnectGraphical(n.image, n2.image, n.tree.link, DEFAULT, DEFAULT)
    changedLink(n, n2)

    return SUCCEED
end

# PORT: node.c unrelateImagesNode
@pce function unrelateImagesNode(n::Node)::status
    @for_cell cell n.sons begin
        unrelateImageNode(n, cell.value)
    end
    @for_cell cell n.parents begin
        unrelateImageNode(cell.value, n)
    end

    return SUCCEED
end

# PORT: node.c changedLink
@pce function changedLink(n::Node, n2::Node)::Nothing    # parent, son
    t = n.tree
    list = t.direction == NAME_list

    if list
        lg = valInt(t.levelGap)
        lx = valInt(n.image.area.x) + div(lg, 2)
        fy = valInt(getBottomSideGraphical(n.image))
        ty = valInt(n2.image.area.y) + div(valInt(n2.image.area.h), 2)

        changedImageGraphical(
            t, toInt(lx - 5), toInt(fy), toInt(7 + div(lg, 2)), toInt(3 + ty - fy)
        )
    end
end

# PORT: node.c isSonNode
@pce function isSonNode(n::Node, n2::Node)::status
    @for_cell cell n.sons begin
        @DONE isSonNode2(cell.value, n2)
    end

    return FAIL
end

# PORT: node.c isSonNode2
@pce function isSonNode2(n::Node, n2::Node)::status
    n == n2 && return SUCCEED
    @for_cell cell n.sons begin
        @DONE isSonNode2(cell.value, n2)
    end

    return FAIL
end

# PORT: node.c isParentNode
"Is `n2` a parent of `n`?"
@pce function isParentNode(n::Node, n2::Node)::status
    @for_cell cell n.parents begin
        @DONE isParentNode2(cell.value, n2)
    end

    return FAIL
end

# PORT: node.c isParentNode2
@pce function isParentNode2(n::Node, n2::Node)::status
    n == n2 && return SUCCEED
    @for_cell cell n.parents begin
        @DONE isParentNode2(cell.value, n2)
    end

    return FAIL
end

# PORT: node.c zoomNode
@pce function zoomNode(n::Node)::status
    return zoomTree(n.tree, n)
end

# PORT: node.c unzoomNode
@pce function unzoomNode(n::Node)::status
    return unzoomTree(n.tree)
end

# PORT: node.c collapsedNode
@pce function collapsedNode(n::Node, val::BoolObj)::status
    if n.collapsed != val
        if isNil(n.tree)
            @assign n collapsed val
        else
            update = n.collapsed == ON || val == ON

            if !update && n.tree.direction == NAME_list &&
                n == n.tree.displayRoot && isNil(n.collapsed)
                update = true
            end

            @assign n collapsed val

            if update
                updateDisplayedTree(n.tree)
                requestComputeTree(n.tree)
            end

            # TBD: compute the area
            n.tree.direction == NAME_list && changedEntireImageGraphical(n.tree)
        end
    end

    return SUCCEED
end

# PORT: node.c relateImagesNode
@pce function relateImagesNode(n::Node)::status
    @for_cell cell n.parents begin
        relateImageNode(cell.value, n)
    end
    @for_cell cell n.sons begin
        relateImageNode(n, cell.value)
    end

    return SUCCEED
end

# PORT: node.c forAllNode
@pce function forAllNode(n::Node, msg::Code)::status
    @for_cell cell n.sons begin
        @TRY forAllNode(cell.value, msg)
    end
    @TRY forwardCode(msg, n)

    return SUCCEED
end

# PORT: node.c forSomeNode
@pce function forSomeNode(n::Node, msg::Code)::status
    @for_cell cell n.sons begin
        forSomeNode(cell.value, msg)
    end
    forwardCode(msg, n)

    return SUCCEED
end

# PORT: node.c getFindNodeNode
@pce function getFindNodeNode(n::Node, gr::Graphical)::Union{Nothing, Node}
    n.image == gr && return n

    @for_cell cell n.sons begin
        n2 = getFindNodeNode(cell.value, gr)
        n2 !== nothing && return n2
    end

    return nothing
end

# PORT: node.c getFindNode
@pce function getFindNode(n::Node, msg::Code)::Union{Nothing, Node}
    forwardCode(msg, n) && return n

    @for_cell cell n.sons begin
        n2 = getFindNode(cell.value, msg)
        n2 !== nothing && return n2
    end

    return nothing
end

# ── event ──────────────────────────────────────────────────────────────────────────────

# PORT: node.c eventNode
@pce function eventNode(n::Node, ev::EventObj)::status
    t = n.tree

    isNil(t) && return FAIL

    if n.collapsed == ON
        @for_cell cell t.collapsedHandlers begin
            postEvent(ev, n.image, cell.value) && return SUCCEED
        end
    end
    if emptyChain(n.sons)
        @for_cell cell t.leafHandlers begin
            postEvent(ev, n.image, cell.value) && return SUCCEED
        end
    end
    if n.tree.displayRoot == n
        @for_cell cell t.rootHandlers begin
            postEvent(ev, n.image, cell.value) && return SUCCEED
        end
    end
    @for_cell cell t.nodeHandlers begin
        postEvent(ev, n.image, cell.value) && return SUCCEED
    end

    return FAIL
end

# ── visual ─────────────────────────────────────────────────────────────────────────────

# PORT: node.c getContainsNode
@pce function getContainsNode(n::Node)::Chain
    return answerObject(GD.ClassChain, n.image)
end

# PORT: node.c getContainedInNode
@pce function getContainedInNode(n::Node)::PceAny
    notNil(n.tree) && return n.tree

    return nothing
end

# ── class declaration ──────────────────────────────────────────────────────────────────

# Type declarations

# PORT: node.c T_computeLevel as T_computeLevel_node
const T_computeLevel_node = ["int", "[bool]"]

# PORT: node.c T_computeLayout as T_computeLayout_node
const T_computeLayout_node = ["int", "int", "int"]

# PORT: node.c T_son as T_son_node
const T_son_node = ["son=node", "before=[node]*"]

# Instance Variables

# PORT: node.c var_node
const var_node = vardecl[
    SV(
        NAME_image, "graphical", IV_GET | IV_STORE, imageNode,
        NAME_appearance, "Graphical image of the node"
    ),
    IV(NAME_tree, "tree", IV_GET, NAME_organisation, "Tree the node is in"),
    IV(NAME_level, "int", IV_GET, NAME_hierarchy, "Distance from the root"),
    IV(NAME_sons, "chain", IV_GET, NAME_hierarchy, "Sub nodes of this node"),
    IV(NAME_parents, "chain", IV_GET, NAME_hierarchy, "Parent nodes of this node"),
    SV(
        NAME_collapsed, "bool*", IV_GET | IV_STORE, collapsedNode,
        NAME_scroll, "Sub nodes are invisible"
    ),
    IV(
        NAME_displayed, "[bool]", IV_GET,
        NAME_scroll, "Node is visible (@default used by update)"
    ),
    IV(NAME_sonsSize, "int", IV_NONE, NAME_update, "Height of the combined sons"),
    IV(NAME_mySize, "int", IV_NONE, NAME_update, "Height of myself"),
    IV(
        NAME_computed, "{level,size,layout}*", IV_NONE,
        NAME_update, "Stage of the layout process"
    )
]

# Send Methods

# PORT: node.c send_node
const send_node = senddecl[
    SM(
        NAME_initialise, 1, "image=graphical", initialiseNode,
        DEFAULT, "Create from graphical"
    ),
    SM(NAME_unlink, 0, nothing, unlinkNode, DEFAULT, "Unlink from tree"),
    SM(NAME_delete, 0, nothing, deleteNode, NAME_edit, "Delete, reconnect sons to parents"),
    SM(
        NAME_deleteTree, 0, nothing, deleteTreeNode,
        NAME_edit, "Delete node and all subnodes"
    ),
    SM(NAME_move, 1, "node", moveNode, NAME_edit, "Move argument to become a son of me"),
    SM(
        NAME_moveAfter, 1, "[node]*", moveAfterNode,
        NAME_edit, "Move node to be just after (below) arg"
    ),
    SM(
        NAME_moveBefore, 1, "node", moveBeforeNode,
        NAME_edit, "Move node to be just before (above) arg"
    ),
    SM(NAME_son, 2, T_son_node, sonNode, NAME_edit, "Add a new child-node"),
    SM(NAME_swap, 1, "node", swapNode, NAME_edit, "Swap images of two nodes"),
    SM(
        NAME_swapTree, 1, "node", swapTreeNode,
        NAME_edit, "Swap positions of two entire trees"
    ),
    SM(
        NAME_sortSons, 1, "code", sortSonsNode,
        NAME_order, "Sort sons using code and recompute"
    ),
    SM(
        NAME_unrelate, 1, "node", unrelateNode,
        NAME_edit, "Delete (direct) relation to argument"
    ),
    SM(
        NAME_isParent, 1, "node", isParentNode,
        NAME_hierarchy, "Test if node is a parent (recursively)"
    ),
    SM(
        NAME_isSon, 1, "node", isSonNode,
        NAME_hierarchy, "Test if node is a son (recursively)"
    ),
    SM(
        NAME_computeLevel, 2, T_computeLevel_node, computeLevelNode,
        NAME_internal, "Recursively assign each node a <-level"
    ),
    SM(
        NAME_forAll, 1, "code", forAllNode,
        NAME_iterate, "Run code on all sons; demand acceptance"
    ),
    SM(NAME_forSome, 1, "code", forSomeNode, NAME_iterate, "Run code on all sons"),
    SM(NAME_unzoom, 0, nothing, unzoomNode, NAME_scroll, "Unzoom tree back to its root"),
    SM(NAME_zoom, 0, nothing, zoomNode, NAME_scroll, "Zoom the tree to this node"),
    SM(
        NAME_computeLayout, 3, T_computeLayout_node, computeLayoutNode,
        NAME_update, "Recursively place each node (level, x, y)"
    ),
    SM(NAME_event, 1, "event", eventNode, NAME_event, "Process central tree recognisers")
]

# Get Methods

# PORT: node.c get_node
const get_node = getdecl[
    GM(
        NAME_containedIn, 0, "tree", nothing, getContainedInNode,
        DEFAULT, "Visual I'm contained in (tree)"
    ),
    GM(
        NAME_contains, 0, "chain", nothing, getContainsNode,
        DEFAULT, "New chain with visuals I manage (holding <-image)"
    ),
    GM(
        NAME_convert, 1, "node", "graphical", getConvertNode,
        DEFAULT, "Convert graphical object"
    ),
    GM(
        NAME_find, 1, "node", "code", getFindNode,
        NAME_iterate, "Find node that accepts code"
    ),
    GM(
        NAME_findNode, 1, "node", "graphical", getFindNodeNode,
        NAME_iterate, "Find node that has ->image graphical"
    ),
    GM(
        NAME_computeSize, 1, "int", "int", getComputeSizeNode,
        NAME_update, "Recursively compute the sub-tree-size (level)"
    )
]

# Resources

# PORT: node.c rc_node
const rc_node = nothing

# Class Declaration

# PORT: node.c node_termnames
const node_termnames = [NAME_image]

# PORT: node.c node_decls
const node_decls = ClassDecl(var_node, send_node, get_node, rc_node, 1, node_termnames)


# PORT: node.c makeClassNode
@pce function makeClassNode(class::Class)::status
    declareClass(class, node_decls)
    delegateClass(class, NAME_image)

    return SUCCEED
end
