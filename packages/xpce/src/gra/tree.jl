# UPSTREAM: swipl-devel packages/xpce/src/gra/tree.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The changing statics of tree.c."
mutable struct tree_state
    div_h_2::PceAny                    # h/2
    div_w_2::PceAny                    # w/2
end
const S_tree = tree_state(nothing, nothing)

# PORT: tree.c initialiseTree
@pce function initialiseTree(t::Tree, node::Node)::status
    isDefault(node) && (node = Node(NIL))

    initialiseFigure(t)
    @assign t auto_layout ON
    @assign t link newObject(GD.ClassLink, NAME_parent, NAME_son)
    @assign t rootHandlers newObject(GD.ClassChain)
    @assign t leafHandlers newObject(GD.ClassChain)
    @assign t nodeHandlers newObject(GD.ClassChain)
    @assign t collapsedHandlers newObject(GD.ClassChain)

    obtainClassVariablesObject(t)

    if S_tree.div_h_2 === nothing
        S_tree.div_h_2 = newObject(GD.ClassDivide, NAME_h, TWO)
        protectObject(S_tree.div_h_2)
    end

    @assign t sonHandle newObject(
        GD.ClassHandle,
        neg(t.linkGap),
        S_tree.div_h_2,
        NAME_son
    )
    @assign t parentHandle newObject(
        GD.ClassHandle,
        newObject(GD.ClassPlus, NAME_w, t.linkGap),
        S_tree.div_h_2,
        NAME_parent
    )

    @assign t root NIL
    @assign t displayRoot NIL

    notNil(node) && rootTree(t, node, OFF)

    requestComputeTree(t)

    return SUCCEED
end

# PORT: tree.c rootTree
@pce function rootTree(t::Tree, root::Node, relink::BoolObj)::status
    if isNil(root)
        if notNil(t.root)
            setFlag(t, F_FREEING)      # HACK!
            freeObject(t.root)
            clearFlag(t, F_FREEING)
            @assign t root NIL
            @assign t displayRoot NIL
            clearDevice(t, NAME_erase)
        end
    else
        if notNil(t.root)
            if relink == ON
                oldroot = t.root

                addCodeReference(oldroot)
                displayTree(t, root)
                @assign t root root
                @assign t displayRoot root
                @assign root collapsed OFF
                sendPCE(root, NAME_son, oldroot)
                delCodeReference(oldroot)

                return requestComputeTree(t)
            else
                rootTree(t, NIL, OFF)
            end
        end

        displayTree(t, root)
        @assign t root root
        @assign t displayRoot root
    end

    return requestComputeTree(t)
end

# PORT: tree.c unlinkTree
@pce function unlinkTree(t::Tree)::status
    notNil(t.root) && freeObject(t.root)

    return unlinkDevice(t)
end

# PORT: tree.c requestComputeTree
@pce function requestComputeTree(t::Tree)::status
    return requestComputeGraphical(t, DEFAULT)
end

# ── repaint ────────────────────────────────────────────────────────────────────────────

# PORT: tree.c leading_x_tree
@pce function leading_x_tree(t::Tree)::Int
    n = t.displayRoot

    if notNil(n) && t.direction == NAME_list
        img = nothing

        if n.collapsed == ON
            img = getClassVariableValueObject(t, NAME_collapsedImage)
        elseif n.collapsed == OFF
            img = getClassVariableValueObject(t, NAME_expandedImage)
        end

        if img !== nothing && notNil(img)
            lg = div(valInt(t.levelGap), 2)
            iw2 = div(valInt(Image(img).size.w) + 1, 2)

            return lg + iw2
        end
    end

    return 0
end

# PORT: tree.c RedrawAreaNode
@pce function RedrawAreaNode(
    node::Node, cimg::Union{Nothing, Image}, eimg::Union{Nothing, Image}
)::Nothing
    img = node.image
    t = node.tree
    lg = div(valInt(t.levelGap), 2)
    ly = valInt(img.area.y) + div(valInt(img.area.h), 2)
    lx = valInt(img.area.x)
    i = nothing

    if node.collapsed == OFF && eimg !== nothing
        i = eimg
    elseif node.collapsed == ON && cimg !== nothing
        i = cimg
    end

    if i !== nothing || node != t.displayRoot
        r_line(lx - lg, ly, lx, ly)    # line to parent
    end

    if i !== nothing
        iw = valInt(i.size.w)
        ih = valInt(i.size.h)

        r_image(i, 0, 0, lx - lg - div(iw + 1, 2), ly - div(ih + 1, 2), iw, ih)
    end

    if notNil(node.sons) && node.collapsed != ON &&
        (lastnode = getTailChain(node.sons)) !== nothing    # I have sons
        fy = valInt(getBottomSideGraphical(img))
        last = Node(lastnode).image
        ty = valInt(last.area.y) + div(valInt(last.area.h), 2)
        lx = valInt(img.area.x) + lg

        r_line(lx, fy, lx, ty)

        @for_cell cell node.sons begin
            RedrawAreaNode(cell.value, cimg, eimg)
        end
    end
end

# PORT: tree.c RedrawAreaTree
@pce function RedrawAreaTree(t::Tree, area::Area)::status
    ctx = device_draw_context(nothing, nothing, nothing, nothing)

    bg = RedrawBoxFigure(t, area)
    obg = notNil(bg) ? r_background(bg) : nothing

    if EnterRedrawAreaDevice(t, area, ctx)
        # list-style connection lines
        if t.direction == NAME_list &&
            notNil(t.displayRoot) &&
            notNil(t.displayRoot.collapsed)
            proto = t.link.line

            if proto.pen != ZERO
                old = nothing
                cimg = getClassVariableValueObject(t, NAME_collapsedImage)
                eimg = getClassVariableValueObject(t, NAME_expandedImage)

                r_thickness(valNum(proto.pen))
                r_dash(proto.texture)
                notDefault(proto.colour) && (old = r_colour(proto.colour))

                RedrawAreaNode(t.displayRoot, cimg, eimg)
                old !== nothing && r_colour(old)
            end
        end

        # from class device (the nodes)
        @for_cell cell t.graphicals begin
            gr = Graphical(cell.value)

            gr.displayed == ON && overlapArea(area, gr.area) && RedrawArea(gr, area)
        end

        ExitRedrawAreaDevice(t, area, ctx)
    end

    RedrawAreaGraphical(t, area)       # selection and other generic stuff

    obg !== nothing && r_background(obg)

    return SUCCEED
end

# ── events ─────────────────────────────────────────────────────────────────────────────

# PORT: tree.c getNodeToCollapseOrExpand
"""
When displayed in `list` mode, return the node with a [+] or [-] sign to indicate a
expand/collapse request.
"""
@pce function getNodeToCollapseOrExpand(
    node::Node, x::Int, y::Int, cimg::Union{Nothing, Image}, eimg::Union{Nothing, Image}
)::Union{Nothing, Node}
    img = node.image
    t = node.tree
    lg = div(valInt(t.levelGap), 2)
    i = nothing

    if node.collapsed == OFF && eimg !== nothing
        i = eimg
    elseif node.collapsed == ON && cimg !== nothing
        i = cimg
    end

    if i !== nothing
        ly = valInt(img.area.y) + div(valInt(img.area.h), 2)
        lx = valInt(img.area.x)
        iw = valInt(i.size.w)
        ih = valInt(i.size.h)
        iw2 = div(ih + 1, 2)
        ih2 = div(iw + 1, 2)
        x0 = lx - lg - iw2
        y0 = ly - ih2

        x >= x0 && x <= x0 + iw && y >= y0 && y <= y0 + ih && return node
    end

    if notNil(node.sons) && node.collapsed != ON &&
        getTailChain(node.sons) !== nothing    # I have sons
        @for_cell cell node.sons begin
            n2 = getNodeToCollapseOrExpand(cell.value, x, y, cimg, eimg)
            n2 !== nothing && return n2
        end
    end

    return nothing
end

# PORT: tree.c eventTree
@pce function eventTree(t::Tree, ev::EventObj)::status
    eventDevice(t, ev) && return SUCCEED

    @for_cell cell t.pointed begin
        n = getFindNodeNode(t.displayRoot, cell.value)
        n === nothing && continue

        qadSendv(n, NAME_event, 1, PceAny[ev]) && return SUCCEED
    end

    if t.direction == NAME_list &&
        notNil(t.displayRoot) &&
        isAEvent(ev, NAME_msLeftDown)
        cimg = getClassVariableValueObject(t, NAME_collapsedImage)
        eimg = getClassVariableValueObject(t, NAME_expandedImage)
        x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

        get_xy_event(ev, t, OFF, x, y)

        n = getNodeToCollapseOrExpand(
            t.displayRoot, valInt(x[]), valInt(y[]), cimg, eimg
        )
        if n !== nothing
            sendPCE(n, NAME_collapsed, n.collapsed == ON ? OFF : ON)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: tree.c levelGapTree
@pce function levelGapTree(t::Tree, i::PceInt)::status
    i == t.levelGap && return SUCCEED

    @assign t levelGap i
    requestComputeTree(t)

    return SUCCEED
end

# PORT: tree.c displayTree
@pce function displayTree(t::Tree, n::Node)::status
    if n.tree != t
        notNil(n.tree) && return errorPce(t, NAME_alreadyShown, n, n.tree)

        sendPCE(n.image, NAME_handle, t.sonHandle)
        sendPCE(n.image, NAME_handle, t.parentHandle)

        @assign n tree t
        @for_cell cell n.parents begin
            relateImageNode(cell.value, n)
        end
        @for_cell cell n.sons begin
            displayTree(t, cell.value)
        end
    end

    return SUCCEED
end

# PORT: tree.c neighbourGapTree
@pce function neighbourGapTree(t::Tree, i::PceInt)::status
    i == t.neighbourGap && return SUCCEED

    @assign t neighbourGap i
    requestComputeTree(t)

    return SUCCEED
end

# PORT: tree.c linkGapTree
@pce function linkGapTree(t::Tree, i::PceInt)::status
    i == t.linkGap && return SUCCEED

    @assign t linkGap i
    updateHandlesTree(t)
    requestComputeTree(t)

    return SUCCEED
end

# PORT: tree.c computeBoundingBoxFigureTree
@pce function computeBoundingBoxFigureTree(t::Tree)::status
    if t.badBoundingBox == ON
        a = t.area
        ox, oy, ow, oh = a.x, a.y, a.w, a.h
        ex = leading_x_tree(t)

        computeBoundingBoxDevice(t)

        t.border != ZERO && increaseArea(t.area, t.border)
        if ex != 0
            @assign a x toInt(valInt(a.x) - ex)
            @assign a w toInt(valInt(a.w) + 2 * ex)
        end

        if ox != a.x || oy != a.y || ow != a.w || oh != a.h
            changedAreaGraphical(t, ox, oy, ow, oh)
        end
    end

    return SUCCEED
end

# PORT: tree.c computeFigureTree
@pce function computeFigureTree(t::Tree)::status
    if notNil(t.request_compute)
        if t.pen != ZERO || notNil(t.background)
            @CHANGING_GRAPHICAL t begin
                computeGraphicalsDevice(t)
                computeBoundingBoxFigureTree(t)
            end
        else
            computeGraphicalsDevice(t)
            computeBoundingBoxFigureTree(t)
        end

        @assign t request_compute NIL
    end

    return SUCCEED
end

# PORT: tree.c computeTree
@pce function computeTree(t::Tree)::status
    if notNil(t.request_compute)
        if t.auto_layout == ON
            old = t.request_compute

            @assign t request_compute NIL    # hack ...
            sendPCE(t, NAME_layout)
            @assign t request_compute old
        end

        computeFigureTree(t)
    end

    return SUCCEED
end

# PORT: tree.c layoutTree
@pce function layoutTree(t::Tree)::status
    isNil(t.displayRoot) && return SUCCEED

    ex = leading_x_tree(t)

    if sendPCE(t.displayRoot, NAME_computeLevel, ZERO) &&
        getPCE(t.displayRoot, NAME_computeSize, ZERO) !== nothing &&
        sendPCE(t.displayRoot, NAME_computeLayout, ZERO, toInt(ex), ZERO)
        return SUCCEED
    end

    return FAIL
end

# PORT: tree.c autoLayoutTree
@pce function autoLayoutTree(t::Tree, val::BoolObj)::status
    if t.auto_layout != val
        @assign t auto_layout val
        val == ON && sendPCE(t, NAME_layout)
    end

    return SUCCEED
end

# PORT: tree.c directionTree
@pce function directionTree(t::Tree, dir::Name)::status
    t.direction == dir && return SUCCEED

    @assign t direction dir
    updateHandlesTree(t)
    requestComputeTree(t)

    return SUCCEED
end

# PORT: tree.c updateHandlesTree
@pce function updateHandlesTree(t::Tree)::status
    if equalName(t.direction, NAME_horizontal)
        sendPCE(
            t.parentHandle, NAME_xPosition,
            newObject(GD.ClassPlus, NAME_w, t.linkGap)
        )
        sendPCE(t.parentHandle, NAME_yPosition, S_tree.div_h_2)
        sendPCE(t.sonHandle, NAME_xPosition, neg(t.linkGap))
        sendPCE(t.sonHandle, NAME_yPosition, S_tree.div_h_2)
        sendPCE(t.parentHandle, NAME_kind, NAME_parent)
        sendPCE(t.sonHandle, NAME_kind, NAME_son)
    elseif equalName(t.direction, NAME_vertical)
        if S_tree.div_w_2 === nothing
            S_tree.div_w_2 = newObject(GD.ClassDivide, NAME_w, TWO)
            protectObject(S_tree.div_w_2)
        end

        sendPCE(t.parentHandle, NAME_xPosition, S_tree.div_w_2)
        sendPCE(
            t.parentHandle, NAME_yPosition,
            newObject(GD.ClassPlus, NAME_h, t.linkGap)
        )
        sendPCE(t.sonHandle, NAME_xPosition, S_tree.div_w_2)
        sendPCE(t.sonHandle, NAME_yPosition, neg(t.linkGap))
        sendPCE(t.parentHandle, NAME_kind, NAME_parent)
        sendPCE(t.sonHandle, NAME_kind, NAME_son)
    else
        sendPCE(t.parentHandle, NAME_kind, NAME_none)
        sendPCE(t.sonHandle, NAME_kind, NAME_none)
    end

    return SUCCEED
end

# PORT: tree.c unzoomTree
@pce function unzoomTree(t::Tree)::status
    return zoomTree(t, t.root)
end

# PORT: tree.c zoomTree
@pce function zoomTree(t::Tree, n::Node)::status
    n.tree != t && return FAIL

    t.displayRoot == n && return SUCCEED

    @assign t displayRoot n
    updateDisplayedTree(t)
    requestComputeTree(t)

    return SUCCEED
end

# PORT: tree.c rootHandlerTree
@pce function rootHandlerTree(t::Tree, h::Handler)::status
    return prependChain(t.rootHandlers, h)
end

# PORT: tree.c leafHandlerTree
@pce function leafHandlerTree(t::Tree, h::Handler)::status
    return prependChain(t.leafHandlers, h)
end

# PORT: tree.c nodeHandlerTree
@pce function nodeHandlerTree(t::Tree, h::Handler)::status
    return prependChain(t.nodeHandlers, h)
end

# PORT: tree.c collapsedHandlerTree
@pce function collapsedHandlerTree(t::Tree, h::Handler)::status
    return prependChain(t.collapsedHandlers, h)
end

# PORT: tree.c forAllTree
@pce function forAllTree(t::Tree, msg::Code)::status
    notNil(t.root) && return forAllNode(t.root, msg)

    return SUCCEED
end

# PORT: tree.c forSomeTree
@pce function forSomeTree(t::Tree, msg::Code)::status
    notNil(t.root) && return forSomeNode(t.root, msg)

    return SUCCEED
end

# ── visual ─────────────────────────────────────────────────────────────────────────────

# PORT: tree.c add_nodes_tree
@pce function add_nodes_tree(n::Node, ch::Chain)::Nothing
    if notNil(n)
        appendChain(ch, n)

        @for_cell cell n.sons begin
            add_nodes_tree(cell.value, ch)
        end
    end
end

# PORT: tree.c getContainsTree
@pce function getContainsTree(t::Tree)::Chain
    ch = Chain(answerObject(GD.ClassChain))

    add_nodes_tree(t.root, ch)
    return ch
end

# ── class declaration ──────────────────────────────────────────────────────────────────

# Type declarations

# PORT: tree.c T_root as T_root_tree
const T_root_tree = ["root=node*", "relink=[bool]"]

# Instance Variables

# PORT: tree.c var_tree
const var_tree = vardecl[
    IV(NAME_root, "node*", IV_GET, NAME_nodes, "Root-node of the tree"),
    IV(NAME_displayRoot, "node*", IV_GET, NAME_scroll, "Root of visible subtree"),
    SV(
        NAME_autoLayout, "bool", IV_GET | IV_STORE, autoLayoutTree,
        NAME_layout, "Enforce automatic layout?"
    ),
    SV(
        NAME_levelGap, "int", IV_GET | IV_STORE, levelGapTree,
        NAME_layout, "Distance between levels"
    ),
    SV(
        NAME_neighbourGap, "int", IV_GET | IV_STORE, neighbourGapTree,
        NAME_layout, "Distance between neighbours"
    ),
    SV(
        NAME_linkGap, "int", IV_GET | IV_STORE, linkGapTree,
        NAME_layout, "Distance between line and image"
    ),
    SV(
        NAME_direction, "{horizontal,vertical,list}", IV_GET | IV_STORE, directionTree,
        NAME_layout, "Layout of the tree"
    ),
    IV(NAME_link, "link", IV_GET, NAME_layout, "Generic connection between graphicals"),
    IV(NAME_parentHandle, "handle", IV_GET, NAME_relation, "Connection point to parent"),
    IV(NAME_sonHandle, "handle", IV_GET, NAME_relation, "Connection point to sons"),
    IV(NAME_rootHandlers, "chain", IV_GET, NAME_event, "Event handlers for root"),
    IV(NAME_leafHandlers, "chain", IV_GET, NAME_event, "Event handlers for leafs"),
    IV(
        NAME_nodeHandlers, "chain", IV_GET,
        NAME_event, "Event handlers for any type of node"
    ),
    IV(
        NAME_collapsedHandlers, "chain", IV_GET,
        NAME_event, "Event handlers for collapsed nodes"
    )
]

# Send Methods

# PORT: tree.c send_tree
const send_tree = senddecl[
    SM(NAME_compute, 0, nothing, computeTree, DEFAULT, "Recompute the tree layout"),
    SM(NAME_event, 1, "event", eventTree, DEFAULT, "Process an event"),
    SM(
        NAME_initialise, 1, "root=[node]*", initialiseTree,
        DEFAULT, "Create a tree from a root node"
    ),
    SM(NAME_unlink, 0, nothing, unlinkTree, DEFAULT, "Removes all the nodes"),
    SM(
        NAME_collapsedHandler, 1, "recogniser", collapsedHandlerTree,
        NAME_event, "Add recogniser for collapsed node"
    ),
    SM(
        NAME_leafHandler, 1, "recogniser", leafHandlerTree,
        NAME_event, "Add recogniser for leaf node"
    ),
    SM(
        NAME_nodeHandler, 1, "recogniser", nodeHandlerTree,
        NAME_event, "Add recogniser for any node node"
    ),
    SM(
        NAME_rootHandler, 1, "recogniser", rootHandlerTree,
        NAME_event, "Add recogniser for root node"
    ),
    SM(
        NAME_forAll, 1, "code", forAllTree,
        NAME_iterate, "Run code on all nodes (demand acceptance)"
    ),
    SM(NAME_forSome, 1, "code", forSomeTree, NAME_iterate, "Run code on all nodes"),
    SM(NAME_root, 2, T_root_tree, rootTree, NAME_nodes, "Set root node"),
    SM(
        NAME_unzoom, 0, nothing, unzoomTree,
        NAME_scroll, "Make the visible root the real root"
    ),
    SM(NAME_zoom, 1, "node", zoomTree, NAME_scroll, "Zoom to a particular node"),
    SM(NAME_layout, 0, nothing, layoutTree, NAME_update, "Recompute layout")
]

# Get Methods

# PORT: tree.c get_tree
const get_tree = getdecl[
    GM(
    NAME_contains, 0, "chain", nothing, getContainsTree,
    DEFAULT, "New chain with nodes I manage"
),
]

# Resources

# PORT: tree.c rc_tree
const rc_tree = classvardecl[
    RC(NAME_direction, "name", "horizontal", "Default style {horizontal,vertical,list}"),
    RC(NAME_levelGap, "int", "12.5mm", "Gap between levels"),
    RC(NAME_linkGap, "int", "0.5mm", "Gap between link-line and image"),
    RC(NAME_neighbourGap, "int", "0", "Gap between neighbours"),
    RC(
        NAME_expandedImage, "image*", "@tree_expanded_image",
        "Image left of node if it is expanded <-direction: list"
    ),
    RC(
        NAME_collapsedImage, "image*", "@tree_collapsed_image",
        "Image left of node if it is collapsed <-direction: list"
    )
]

# Class Declaration

# PORT: tree.c tree_termnames
const tree_termnames = [NAME_root]

# PORT: tree.c tree_decls
const tree_decls = ClassDecl(var_tree, send_tree, get_tree, rc_tree, 1, tree_termnames)


# PORT: tree.c makeClassTree
@pce function makeClassTree(class::Class)::status
    declareClass(class, tree_decls)
    delegateClass(class, NAME_root)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaTree))

    return SUCCEED
end
