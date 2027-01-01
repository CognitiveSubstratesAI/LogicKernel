# UPSTREAM: swipl-devel packages/xpce/src/box/lbox.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: lbox.c initialiseLBox
@pce function initialiseLBox(lb::LBox, w::PceInt)::status
    isDefault(w) && (w = getClassVariableValueObject(lb, NAME_width))

    obtainClassVariablesObject(lb)
    initialiseDevice(lb)

    @assign lb.area w w

    return SUCCEED
end

# ── COMPUTE ──────────────────────────────────────────────────────────────────────────

# PORT: lbox.c PlaceLBox
@pce function PlaceLBox(
    lp::LBox, gr::Graphical, x::PceInt, y::PceInt, w::PceInt
)::status
    @DEBUG NAME_lbox Cprintf(
        "Placing %s on %s at %d,%d (width = %s)\n",
        pp(gr), pp(lp), valInt(x), valInt(y), pp(w)
    )

    ComputeGraphical(gr)
    if gr.area.x != x || gr.area.y != y || (notDefault(w) && gr.area.w != w)
        setGraphical(gr, x, y, w, DEFAULT)
    end

    return SUCCEED
end

# PORT: lbox.c getLabelItem
@pce function getLabelItem(item::Graphical)::Union{Nothing, Graphical}
    ch = getAllHypersObject(item, OFF)

    if ch !== nothing
        @for_cell cell ch begin
            h = Hyper(cell.value)

            if h.to == item &&
                h.backward_name == NAME_label &&
                instanceOfObject(h.from, GD.ClassGraphical)
                return h.from                              # I'm an item
            end
            h.from == item && h.forward_name == NAME_item && return nothing  # I'm a label
        end
    end

    return NIL                                             # I have no label
end

# PORT: lbox.c computeLBox
@pce function computeLBox(lb::LBox)::status
    if notNil(lb.request_compute)
        lm = valInt(lb.left_margin)
        rm = valInt(lb.right_margin)
        isep = valInt(lb.item_sep)
        lsep = valInt(lb.label_sep)
        cy = valInt(lb.top_sep)
        iw = valInt(lb.area.w) - lm - rm

        iw < 0 && @goto out

        @for_cell cell lb.graphicals begin
            item = Graphical(cell.value)
            label = getLabelItem(item)

            if label !== nothing                           # i.e. I am an item
                if notNil(label)
                    ComputeGraphical(label)

                    PlaceLBox(
                        lb,
                        label,
                        toInt(lm - lsep - valInt(label.area.w)),
                        toInt(cy),
                        lb.label_width
                    )
                    lh = valInt(label.area.h)
                else
                    lh = 0
                end

                PlaceLBox(lb, cell.value, toInt(lm), toInt(cy), toInt(iw))

                cy += max(lh, valInt(item.area.h))
                cy += isep
            end
        end

        cy -= isep                                         # correct for last
        cy += valInt(lb.top_sep)

        if valInt(lb.area.h) != cy
            @CHANGING_GRAPHICAL lb begin
                @assign lb.area h toInt(cy)
            end
        end

        @label out
        @assign lb request_compute NIL
    end

    return SUCCEED
end

# PORT: lbox.c getItemWidthLBox
@pce function getItemWidthLBox(lb::LBox)::PceInt
    iw = valInt(lb.area.w) - valInt(lb.left_margin) - valInt(lb.right_margin)

    iw < 0 && (iw = 0)

    return toInt(iw)
end

# ── GEOMETRY ─────────────────────────────────────────────────────────────────────────

# PORT: lbox.c geometryLBox
@pce function geometryLBox(
    lb::LBox, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(w) && w != lb.area.w
        @CHANGING_GRAPHICAL lb begin
            @assign lb.area w w
            @assign lb request_compute DEFAULT
            computeLBox(lb)
        end
    end

    return geometryDevice(lb, x, y, DEFAULT, DEFAULT)
end

# ── ITEM ─────────────────────────────────────────────────────────────────────────────

# PORT: lbox.c appendLBox
@pce function appendLBox(lb::LBox, label::Graphical, item::Graphical)::status
    l::PceAny = isDefault(label) ? getPCE(lb, NAME_newLabel) : label
    i::PceAny = isDefault(item) ? getPCE(lb, NAME_newItem) : item

    i !== nothing && (i = checkType(i, GD.TypeGraphical, lb))
    if i !== nothing
        l !== nothing && (l = checkType(l, GD.TypeGraphical, lb))
        if l !== nothing
            sendPCE(lb, NAME_display, l)
            sendPCE(lb, NAME_display, i)
            newObject(GD.ClassChainHyper, l, i, NAME_item, NAME_label)
        else
            sendPCE(lb, NAME_display, i)
        end

        return SUCCEED
    end

    return FAIL                                            # error?
end

# PORT: lbox.c getNewLabelLBox
@pce function getNewLabelLBox(lb::LBox)::Union{Nothing, Graphical}
    return nothing
end

# PORT: lbox.c getNewItemLBox
@pce function getNewItemLBox(lb::LBox)::Union{Nothing, Graphical}
    return answerObject(GD.ClassParBox, getItemWidthLBox(lb))
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: lbox.c T_append as T_append_lbox
const T_append_lbox = ["label=[graphical]", "item=[graphical]"]

# PORT: lbox.c T_geometry as T_geometry_lbox
const T_geometry_lbox = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# Instance Variables

# PORT: lbox.c var_lbox
const var_lbox = vardecl[
    IV(NAME_leftMargin, "0..", IV_GET, NAME_layout, "Distance left of paragraphs"),
    IV(NAME_rightMargin, "0..", IV_GET, NAME_layout, "Distance right of paragraphs"),
    IV(NAME_topSep, "0..", IV_GET, NAME_layout, "Vertical skip around environment"),
    IV(NAME_itemSep, "0..", IV_GET, NAME_layout, "Vertical skip between items"),
    IV(
        NAME_labelSep, "0..", IV_GET,
        NAME_layout, "Horizontal skip from label to paragraph"
    ),
    IV(NAME_labelWidth, "[0..]", IV_GET, NAME_layout, "Width of label-box")
]

# Send Methods

# PORT: lbox.c send_lbox
const send_lbox = senddecl[
    SM(
        NAME_initialise, 1, "width=[0..]", initialiseLBox,
        DEFAULT, "Create lbox of specified width"
    ),
    SM(NAME_compute, 0, nothing, computeLBox, DEFAULT, "Recompute layout"),
    SM(NAME_geometry, 4, T_geometry_lbox, geometryLBox, DEFAULT, "Change lbox width"),
    SM(NAME_append, 2, T_append_lbox, appendLBox, DEFAULT, "Append label and item")
]

# Get Methods

# PORT: lbox.c get_lbox
const get_lbox = getdecl[
    GM(
        NAME_newLabel, 0, "graphical*", nothing, getNewLabelLBox,
        NAME_organisation, "Create label for new item"
    ),
    GM(
        NAME_newItem, 0, "graphical*", nothing, getNewItemLBox,
        NAME_organisation, "Create new item body"
    ),
    GM(
        NAME_itemWidth, 0, "int", nothing, getItemWidthLBox,
        NAME_layout, "Width of an item"
    )
]

# Resources

# PORT: lbox.c rc_lbox
const rc_lbox = classvardecl[
    RC(NAME_leftMargin, nothing, "40", nothing),
    RC(NAME_rightMargin, nothing, "20", nothing),
    RC(NAME_topSep, nothing, "5", nothing),
    RC(NAME_itemSep, nothing, "10", nothing),
    RC(NAME_labelSep, nothing, "5", nothing),
    RC(NAME_labelWidth, nothing, "@default", nothing),
    RC(NAME_width, "0..", "0", "Default initial width")
]

# Class Declaration

# PORT: lbox.c lbox_decls
const lbox_decls = ClassDecl(var_lbox, send_lbox, get_lbox, rc_lbox, 0, nothing)

# PORT: lbox.c makeClassLBox
@pce function makeClassLBox(class::Class)::status
    return declareClass(class, lbox_decls)
end
