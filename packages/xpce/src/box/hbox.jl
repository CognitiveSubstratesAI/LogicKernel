# UPSTREAM: swipl-devel packages/xpce/src/box/hbox.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: hbox.c initialiseHBox
@pce function initialiseHBox(
    hb::HBox, width::PceInt, ascent::PceInt, descent::PceInt, rubber::Rubber
)::status
    isDefault(rubber) && (rubber = Rubber(NIL))            # resource?
    isDefault(width) && (width = ZERO)
    isDefault(ascent) && (ascent = ZERO)
    isDefault(descent) && (descent = ZERO)

    @assign hb width width
    @assign hb ascent ascent
    @assign hb descent descent
    @assign hb rubber rubber

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: hbox.c T_initialise as T_initialise_hbox
const T_initialise_hbox = [
    "width=[int]", "ascent=[int]", "descent=[int]", "rubber=[rubber]*"
]

# Instance Variables

# PORT: hbox.c var_hbox
const var_hbox = vardecl[
    IV(NAME_width, "int", IV_GET, NAME_dimension, "Natural width of content"),
    IV(NAME_ascent, "0..", IV_GET, NAME_dimension, "Height above baseline"),
    IV(NAME_descent, "0..", IV_GET, NAME_dimension, "Depth below baseline"),
    IV(NAME_rubber, "rubber*", IV_GET, NAME_layout, "Stretch/shrinkability")
]

# Send Methods

# PORT: hbox.c send_hbox
const send_hbox = senddecl[
    SM(
    NAME_initialise, 4, T_initialise_hbox, initialiseHBox,
    DEFAULT, "Create hbox from dimensions"
)
]

# Get Methods

# PORT: hbox.c get_hbox
const get_hbox = nothing

# Resources

# PORT: hbox.c rc_hbox
const rc_hbox = nothing

# Class Declaration

# PORT: hbox.c hbox_termnames
const hbox_termnames = [NAME_width, NAME_ascent, NAME_descent, NAME_rubber]

# PORT: hbox.c hbox_decls
const hbox_decls = ClassDecl(var_hbox, send_hbox, get_hbox, rc_hbox, 4, hbox_termnames)

# PORT: hbox.c makeClassHBox
@pce function makeClassHBox(class::Class)::status
    return declareClass(class, hbox_decls)
end
