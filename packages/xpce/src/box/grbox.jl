# UPSTREAM: swipl-devel packages/xpce/src/box/grbox.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: grbox.c initialiseGrBox
"`align` is left, right or @nil."
@pce function initialiseGrBox(
    grb::GrBox, gr::Graphical, align::PceAny, rubber::Rubber
)::status
    if isDefault(align)
        if hasGetMethodObject(gr, NAME_ascent)
            align = NAME_baseline
        else
            align = NAME_center
        end
    end
    isDefault(rubber) && (rubber = Rubber(NIL))

    @assign grb graphical gr
    @assign grb alignment align
    @assign grb rubber rubber

    ComputeGraphical(gr)
    @assign grb width gr.area.w
    computeAscentDescentGrBox(grb)

    return SUCCEED
end

# ── COMPUTE ──────────────────────────────────────────────────────────────────────────

# PORT: grbox.c computeGrBox
@pce function computeGrBox(grb::GrBox)::status
    gr = grb.graphical

    ComputeGraphical(gr)
    if isNil(grb.rubber) || (grb.rubber.stretch == ZERO && grb.rubber.shrink == ZERO)
        @DEBUG NAME_grbox Cprintf(
            "%s width %d --> %d\n", pp(grb), valInt(grb.width), valInt(gr.area.w)
        )
        @assign grb width gr.area.w                        # TBD
    else
        @DEBUG NAME_grbox Cprintf(
            "%s IGNORING width %d --> %d\n", pp(grb), valInt(grb.width), valInt(gr.area.w)
        )
    end
    computeAscentDescentGrBox(grb)

    return SUCCEED
end

# PORT: grbox.c computeAscentDescentGrBox
"Succeeds if the ascent or the descent changed."
@pce function computeAscentDescentGrBox(grb::GrBox)::status
    gr = grb.graphical

    ComputeGraphical(gr)
    h = valInt(gr.area.h)

    if grb.alignment == NAME_baseline
        val = getPCE(gr, NAME_ascent)
        ascent = val !== nothing ? trunc(Int, valNum(val)) : 0
    elseif grb.alignment == NAME_top
        ascent = 0
    elseif grb.alignment == NAME_bottom
        ascent = h
    else
        ascent = h ÷ 2
    end

    descent = h - ascent
    if grb.ascent != toInt(ascent) || grb.descent != toInt(descent)
        @assign grb ascent toInt(ascent)
        @assign grb descent toInt(descent)

        return SUCCEED                                     # changed
    else
        return FAIL                                        # no change
    end
end

# PORT: grbox.c alignmentGrBox
@pce function alignmentGrBox(grb::GrBox, alignment::PceAny)::status
    if grb.alignment != alignment
        @assign grb alignment alignment
        computeAscentDescentGrBox(grb)
    end

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: grbox.c T_initialise as T_initialise_grbox
const T_initialise_grbox = [
    "graphical=graphical", "alignment=[{baseline,top,center,bottom,left,right}]",
    "rubber=[rubber]*"
]

# Instance Variables

# PORT: grbox.c var_grbox
const var_grbox = vardecl[
    IV(NAME_graphical, "graphical", IV_GET, NAME_content, "Represented graphical object"),
    SV(
        NAME_alignment, "{baseline,top,center,bottom,left,right}", IV_GET | IV_STORE,
        alignmentGrBox,
        NAME_layout, "Alignment in paragraph"
    )
]

# Send Methods

# PORT: grbox.c send_grbox
const send_grbox = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_grbox, initialiseGrBox,
        DEFAULT, "Create grbox from graphical, alignment and rubber"
    ),
    SM(
        NAME_compute, 0, nothing, computeGrBox,
        NAME_update, "Compute <-graphical and update dimensions"
    )
]

# Get Methods

# PORT: grbox.c get_grbox
const get_grbox = nothing

# Resources

# PORT: grbox.c rc_grbox
const rc_grbox = nothing

# Class Declaration

# PORT: grbox.c grbox_termnames
const grbox_termnames = [NAME_graphical]

# PORT: grbox.c grbox_decls
const grbox_decls = ClassDecl(
    var_grbox, send_grbox, get_grbox, rc_grbox, 1, grbox_termnames
)

# PORT: grbox.c makeClassGrBox
@pce function makeClassGrBox(class::Class)::status
    declareClass(class, grbox_decls)
    delegateClass(class, NAME_graphical)

    return SUCCEED
end
