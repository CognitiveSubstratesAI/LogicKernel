# UPSTREAM: swipl-devel packages/xpce/src/fmt/layoutitf.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1998-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: layoutitf.c initialiseLayoutInterface
@pce function initialiseLayoutInterface(obj::PceAny, image::Graphical)::status
    itf = LayoutInterface(obj)

    @assign itf image image

    return qadSendv(image, NAME_layoutInterface, 1, PceAny[obj])
end

# PORT: layoutitf.c unlinkLayoutInterface
@pce function unlinkLayoutInterface(obj::PceAny)::status
    itf = LayoutInterface(obj)

    if notNil(itf.image) && !isFreedObj(itf.image)
        return qadSendv(itf.image, NAME_layoutInterface, 1, PceAny[NIL])
    end

    return SUCCEED
end

# PORT: layoutitf.c getConvertLayoutInterface
@pce function getConvertLayoutInterface(
    context::PceAny, image::Graphical
)::Union{Nothing, LayoutInterface}
    return nothing
end

# PORT: layoutitf.c changedAreaLayoutInterface
@pce function changedAreaLayoutInterface(itf::LayoutInterface)::status
    if notNil(itf.layout_manager) && itf.layout_manager.request_compute != NAME_computing
        return requestComputeLayoutManager(itf.layout_manager, DEFAULT)
    end

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# Instance Variables

# PORT: layoutitf.c var_layoutitf
const var_layoutitf = vardecl[
    IV(NAME_layoutManager, "layout_manager*", IV_GET, NAME_organisation, "My manager"),
    IV(NAME_image, "graphical", IV_GET, NAME_appearance, "Image managed")
]

# Send Methods

# PORT: layoutitf.c send_layoutitf
const send_layoutitf = senddecl[
    SM(
        NAME_initialise, 1, "graphical", initialiseLayoutInterface,
        DEFAULT, "Initialise abstract instance"
    ),
    SM(NAME_unlink, 0, nothing, unlinkLayoutInterface, DEFAULT, "Unlink from <-image")
]

# Get Methods

# PORT: layoutitf.c get_layoutitf
const get_layoutitf = getdecl[
    GM(
    NAME_convert, 1, "layout_interface", "graphical", getConvertLayoutInterface,
    DEFAULT, "Convert graphical object"
)
]

# Resources

# PORT: layoutitf.c rc_layoutitf
const rc_layoutitf = nothing

# Class Declaration

# PORT: layoutitf.c layoutitf_termnames
const layoutitf_termnames = [NAME_image]

# PORT: layoutitf.c layoutitf_decls
const layoutitf_decls = ClassDecl(
    var_layoutitf, send_layoutitf, get_layoutitf, rc_layoutitf, 1, layoutitf_termnames
)

# PORT: layoutitf.c makeClassLayoutInterface
@pce function makeClassLayoutInterface(class::Class)::status
    return declareClass(class, layoutitf_decls)
end
