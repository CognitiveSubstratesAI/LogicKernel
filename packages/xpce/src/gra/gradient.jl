# UPSTREAM: swipl-devel packages/xpce/src/gra/gradient.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Class `gradient' - a linear or radial colour gradient usable as a graphical <-fill. The Cairo backend consumes the slots
# directly (see pce_cairo_set_source_fill in sdldraw.c).
#
# Linear:  p0 and p1 are the start and end points of the axis; r0 and r1 are ignored (typically @default).
# Radial:  p0 is the start-circle center and r0 its radius; p1 is the end-circle center and r1 its radius.
#
# `stops' is a chain of `tuple(fraction, colour)' pairs, `fraction' in 0..1. `extend' determines what is painted outside the
# range of the stops: nothing (none), the colour of the nearest stop (pad), or the gradient repeated (repeat) or mirrored
# (reflect).
#
# If `units' is `bounding_box', the points and radii are fractions of the box around the shape being filled, so (0,0) is its
# top-left and (1,1) its bottom-right corner. The gradient then moves and scales with the shape and can be shared by shapes of
# different sizes.

# PORT: gradient.c initialiseGradient
@pce function initialiseGradient(
    g::Gradient, kind::Name, p0::Point, p1::Point,
    r0::Num, r1::Num, stops::Chain, extend::Name, units::Name
)::status
    if kind != NAME_linear && kind != NAME_radial
        return errorPce(g, NAME_unexpectedType, kind)
    end

    @assign g kind kind
    @assign g p0 p0
    @assign g p1 p1
    @assign g r0 (isDefault(r0) ? NIL : r0)
    @assign g r1 (isDefault(r1) ? NIL : r1)
    @assign g stops (isDefault(stops) ? newObject(GD.ClassChain) : stops)
    @assign g extend (isDefault(extend) ? NAME_pad : extend)
    @assign g units (isDefault(units) ? NAME_user : units)

    return SUCCEED
end

# PORT: gradient.c stopsGradient
@pce function stopsGradient(g::Gradient, stops::Chain)::status
    @assign g stops stops
    return SUCCEED
end

# PORT: gradient.c addStopGradient
@pce function addStopGradient(g::Gradient, frac::Num, c::Colour)::status
    t = newObject(GD.ClassTuple, frac, c)
    appendChain(g.stops, t)
    return SUCCEED
end

# PORT: gradient.c initialiseNewSlotGradient
@pce function initialiseNewSlotGradient(g::Gradient, var::Variable)::status
    if var.name == NAME_extend
        @assign g extend NAME_pad
    elseif var.name == NAME_units
        @assign g units NAME_user
    end

    return SUCCEED
end

# ── class declaration ─────────────────────────────────────────────────────────────────

# PORT: gradient.c T_initialise as T_initialise_gradient
const T_initialise_gradient = [
    "kind={linear,radial}",
    "p0=point",
    "p1=point",
    "r0=[num]*",
    "r1=[num]*",
    "stops=[chain]",
    "extend=[{none,pad,repeat,reflect}]",
    "units=[{user,bounding_box}]"
]

# PORT: gradient.c T_addStop as T_addStop_gradient
const T_addStop_gradient = ["fraction=num", "colour=colour"]

# PORT: gradient.c var_gradient
const var_gradient = vardecl[
    IV(NAME_kind, "{linear,radial}", IV_GET, NAME_kind, "Linear or radial gradient"),
    IV(
        NAME_p0, "point", IV_GET,
        NAME_dimension, "Linear start / radial start-circle center"
    ),
    IV(NAME_p1, "point", IV_GET, NAME_dimension, "Linear end / radial end-circle center"),
    IV(
        NAME_r0, "num*", IV_GET,
        NAME_dimension, "Radial start-circle radius (@nil for linear)"
    ),
    IV(
        NAME_r1, "num*", IV_GET,
        NAME_dimension, "Radial end-circle radius (@nil for linear)"
    ),
    SV(
        NAME_stops, "chain", IV_GET | IV_STORE, stopsGradient,
        NAME_appearance, "Chain of tuple(fraction, colour) stops"
    ),
    IV(
        NAME_extend, "{none,pad,repeat,reflect}", IV_BOTH,
        NAME_appearance, "What to paint beyond the first and last stop"
    ),
    IV(
        NAME_units, "{user,bounding_box}", IV_BOTH,
        NAME_dimension, "Coordinates are those of the drawing or 0..1 over the shape"
    )
]

# PORT: gradient.c send_gradient
const send_gradient = senddecl[
    SM(
        NAME_initialise, 8, T_initialise_gradient, initialiseGradient,
        DEFAULT, "Create linear/radial gradient with two points and stops"
    ),
    SM(
        NAME_initialiseNewSlot, 1, "variable", initialiseNewSlotGradient,
        NAME_compatibility, "Initialise <-extend and <-units"
    ),
    SM(
        NAME_addStop, 2, T_addStop_gradient, addStopGradient,
        NAME_appearance, "Append a (fraction, colour) stop"
    )
]

# PORT: gradient.c get_gradient
const get_gradient = nothing

# PORT: gradient.c rc_gradient
const rc_gradient = nothing

# PORT: gradient.c gradient_termnames
const gradient_termnames = Name[NAME_kind]

# PORT: gradient.c gradient_decls
const gradient_decls = ClassDecl(
    var_gradient, send_gradient, get_gradient, rc_gradient, 1, gradient_termnames
)

# PORT: gradient.c makeClassGradient
@pce function makeClassGradient(class::Class)::status
    declareClass(class, gradient_decls)

    return SUCCEED
end
