# UPSTREAM: swipl-devel packages/xpce/src/gra/joint.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: joint.c initialiseJoint
@pce function initialiseJoint(
    jt::Joint, x::PceInt, y::PceInt, w::PceInt, h::PceInt, arrows::Name
)::status
    initialiseGraphical(jt, x, y, w, h)

    notDefault(arrows) && arrowsJoint(jt, arrows)

    return SUCCEED
end

# PORT: joint.c copyJoint
@pce function copyJoint(jt1::Joint, jt2::Joint)::status
    copyGraphical(jt1, jt2)

    return setArrowsJoint(jt1, jt2.first_arrow, jt2.second_arrow)
end

# ── arrows ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: joint.c getDefaultArrowJoint
@pce function getDefaultArrowJoint(jt::Joint)::Union{Nothing, Graphical}
    return newObject(GD.ClassArrow)
end

# PORT: joint.c setArrowsJoint
@pce function setArrowsJoint(jt::Joint, first::Graphical, second::Graphical)::status
    isDefault(first) && (first = jt.first_arrow)
    isDefault(second) && (second = jt.second_arrow)

    jt.first_arrow == first && jt.second_arrow == second && return SUCCEED

    @CHANGING_GRAPHICAL jt begin
        @assign jt first_arrow first
        @assign jt second_arrow second
        requestComputeGraphical(jt, DEFAULT)
        changedEntireImageGraphical(jt)
    end

    return SUCCEED
end

# PORT: joint.c firstArrowJoint
@pce function firstArrowJoint(jt::Joint, arrow::Graphical)::status
    return setArrowsJoint(jt, arrow, DEFAULT)
end

# PORT: joint.c secondArrowJoint
@pce function secondArrowJoint(jt::Joint, arrow::Graphical)::status
    return setArrowsJoint(jt, DEFAULT, arrow)
end

# PORT: joint.c initArrowJoint
@pce function initArrowJoint(jt::Joint)::Graphical
    rval = qadGetv(jt, NAME_defaultArrow, 0, PceAny[])
    rval === nothing && (rval = NIL)

    return rval
end

# PORT: joint.c arrowsJoint
@pce function arrowsJoint(jt::Joint, arrows::Name)::status
    if equalName(arrows, NAME_none)
        first = Graphical(NIL)
        second = Graphical(NIL)
    elseif arrows == NAME_first
        first = notNil(jt.first_arrow) ? jt.first_arrow : initArrowJoint(jt)
        second = Graphical(NIL)
    elseif arrows == NAME_second
        first = Graphical(NIL)
        second = notNil(jt.second_arrow) ? jt.second_arrow : initArrowJoint(jt)
    elseif arrows == NAME_both
        first = notNil(jt.first_arrow) ? jt.first_arrow : initArrowJoint(jt)
        second = notNil(jt.second_arrow) ? jt.second_arrow : initArrowJoint(jt)
    else
        return FAIL
    end

    return setArrowsJoint(jt, first, second)
end

# PORT: joint.c getArrowsJoint
@pce function getArrowsJoint(jt::Joint)::Name
    if notNil(jt.first_arrow)
        return notNil(jt.second_arrow) ? NAME_both : NAME_first
    else
        return notNil(jt.second_arrow) ? NAME_second : NAME_none
    end
end

# ── selected ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: joint.c selectedJoint
"The selection blobs of joints often exceed the area.  Enlarge it."
@pce function selectedJoint(jt::Joint, selected::BoolObj)::status
    if jt.selected != selected
        @CHANGING_GRAPHICAL jt begin
            @assign jt selected selected
            requestComputeGraphical(jt, DEFAULT)
            changedEntireImageGraphical(jt)
        end
    end

    return SUCCEED
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: joint.c T_initialise as T_initialise_joint
const T_initialise_joint = [
    "x=[int]", "y=[int]", "width=[int]", "height=[int]", "arrows=[{none,first,second,both}]"
]

# PORT: joint.c var_joint
const var_joint = vardecl[
    SV(
        NAME_firstArrow, "graphical*", IV_GET | IV_STORE, firstArrowJoint,
        NAME_appearance, "Arrow on start-point"
    ),
    SV(
        NAME_secondArrow, "graphical*", IV_GET | IV_STORE, secondArrowJoint,
        NAME_appearance, "Arrow on end-point"
    )
]

# PORT: joint.c send_joint
const send_joint = senddecl[
    SM(
        NAME_initialise, 5, T_initialise_joint, initialiseJoint,
        DEFAULT, "Create joint with bounding-box and arrows"
    ),
    SM(
        NAME_arrows, 1, "arrows={none,first,second,both}", arrowsJoint,
        NAME_appearance, "Default arrows on {none,first,second,both}"
    ),
    SM(NAME_selected, 1, "bool", selectedJoint, NAME_selection, "If @on, I'm selected")
]

# PORT: joint.c get_joint
const get_joint = getdecl[
    GM(
        NAME_arrows, 0, "arrows={none,first,second,both}", nothing, getArrowsJoint,
        NAME_appearance, "Which arrows are defined"
    ),
    GM(
        NAME_defaultArrow, 0, "graphical", nothing, getDefaultArrowJoint,
        NAME_appearance, "Create default arrow for ->arrows"
    )
]

# PORT: joint.c rc_joint
const rc_joint = nothing

# PORT: joint.c joint_termnames
const joint_termnames = Name[NAME_arrows]

# PORT: joint.c joint_decls
const joint_decls = ClassDecl(
    var_joint, send_joint, get_joint, rc_joint, 1, joint_termnames
)

# PORT: joint.c makeClassJoint
@pce function makeClassJoint(class::Class)::status
    return declareClass(class, joint_decls)
end
