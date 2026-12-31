# UPSTREAM: swipl-devel packages/xpce/src/box/rubber.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Rubber levels:
#
#   0  not used (fixed?)
#   1  Spacing
#   2  hfil (left/center/right alignment)
#   3  hfill
#   4  hfilll

# PORT: rubber.c initialiseRubber
@pce function initialiseRubber(
    r::Rubber, level::PceInt, stretch::PceInt, shrink::PceInt, linebreak::Name
)::status
    isDefault(level) && (level = ONE)
    isDefault(stretch) && (stretch = ZERO)                 # resource?
    isDefault(shrink) && (shrink = ZERO)
    isDefault(linebreak) && (linebreak = Name(NIL))

    @assign r stretch stretch
    @assign r shrink shrink
    @assign r linebreak linebreak
    @assign r level level
    @assign r natural DEFAULT

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: rubber.c T_initialise as T_initialise_rubber
const T_initialise_rubber = [
    "level=[1..]", "stretch=[0..]", "shrink=[0..]", "linebreak=[{allow,force}]*"
]

# Instance Variables

# PORT: rubber.c var_rubber
const var_rubber = vardecl[
    IV(NAME_stretch, "0..", IV_GET, NAME_rubber, "Ease to get bigger"),
    IV(NAME_shrink, "0..", IV_GET, NAME_rubber, "Ease to get smaller"),
    IV(
        NAME_level, "1..", IV_GET,
        NAME_rubber, "Level of the rubber (TeX hfil/hfill/hfilll)"
    ),
    IV(NAME_natural, "[int]", IV_BOTH, NAME_dimension, "Natrual size"),
    IV(NAME_minimum, "int*", IV_BOTH, NAME_dimension, "Minimum size"),
    IV(NAME_maximum, "int*", IV_BOTH, NAME_dimension, "Maximum size"),
    IV(
        NAME_linebreak, "{allow,force}*", IV_GET,
        NAME_layout, "Can be use this box as a linebreak"
    )
]

# Send Methods

# PORT: rubber.c send_rubber
const send_rubber = senddecl[
    SM(
    NAME_initialise, 4, T_initialise_rubber, initialiseRubber,
    DEFAULT, "Create rubber from stretch, shrink and linebreak"
)
]

# Get Methods

# PORT: rubber.c get_rubber
const get_rubber = nothing

# Resources

# PORT: rubber.c rc_rubber
const rc_rubber = nothing

# Class Declaration

# PORT: rubber.c rubber_termnames
const rubber_termnames = [NAME_stretch, NAME_shrink]

# PORT: rubber.c rubber_decls
const rubber_decls = ClassDecl(
    var_rubber, send_rubber, get_rubber, rc_rubber, 2, rubber_termnames
)

# PORT: rubber.c makeClassRubber
@pce function makeClassRubber(class::Class)::status
    declareClass(class, rubber_decls)

    globalObject(
        NAME_spaceRubber, GD.ClassRubber, toInt(1), toInt(100), toInt(1), NAME_allow
    )

    return SUCCEED
end
