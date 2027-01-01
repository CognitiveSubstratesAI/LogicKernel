# UPSTREAM: swipl-devel packages/xpce/src/fmt/layoutmgr.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1998-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: layoutmgr.c initialiseLayoutManager
@pce function initialiseLayoutManager(obj::PceAny)::status
    return SUCCEED
end

# PORT: layoutmgr.c unlinkLayoutManager
@pce function unlinkLayoutManager(mgr::LayoutManager)::status
    notNil(mgr.device) && @assign mgr.device layout_manager NIL

    return SUCCEED
end

# PORT: layoutmgr.c attachLayoutManager
@pce function attachLayoutManager(mgr::LayoutManager, dev::Device)::status
    @assign mgr device dev

    return SUCCEED
end

# PORT: layoutmgr.c detachLayoutManager
@pce function detachLayoutManager(mgr::LayoutManager)::status
    notNil(mgr.device) && @assign mgr device NIL

    return SUCCEED
end

# PORT: layoutmgr.c requestComputeLayoutManager
@pce function requestComputeLayoutManager(mgr::LayoutManager, val::PceAny)::status
    if isNil(mgr) ||
        isFreeingObj(mgr) ||                               # not needed
        (notNil(mgr.request_compute) && isDefault(val)) ||
        mgr.request_compute == val
        return SUCCEED
    end

    isDefault(val) && (val = ON)

    @assign mgr request_compute val

    notNil(mgr.device) && requestComputeGraphical(mgr.device, DEFAULT)

    return SUCCEED
end

# PORT: layoutmgr.c computeLayoutManager
@pce function computeLayoutManager(mgr::LayoutManager)::status
    @assign mgr request_compute NIL

    return SUCCEED
end

# PORT: layoutmgr.c ComputeLayoutManager
@pce function ComputeLayoutManager(obj::PceAny)::status
    mgr = LayoutManager(obj)

    notNil(mgr.request_compute) && qadSendv(mgr, NAME_compute, 0, PceAny[])

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# Instance Variables

# PORT: layoutmgr.c var_layoutmgr
const var_layoutmgr = vardecl[
    IV(
        NAME_device, "device*", IV_GET,
        NAME_organisation, "Device on which I manage graphicals"
    ),
    SV(
        NAME_requestCompute, "any*", IV_GET | IV_STORE, requestComputeLayoutManager,
        NAME_compute, "Indicates layout needs to be recomputed"
    )
]

# Send Methods

# PORT: layoutmgr.c send_layoutmgr
const send_layoutmgr = senddecl[
    SM(
        NAME_initialise, 0, nothing, initialiseLayoutManager,
        DEFAULT, "Initialise abstract instance"
    ),
    SM(NAME_unlink, 0, nothing, unlinkLayoutManager, DEFAULT, "Detach from <-device"),
    SM(
        NAME_attach, 1, "graphical", attachLayoutManager,
        NAME_layout, "Attach manager to device"
    ),
    SM(
        NAME_detach, 0, nothing, detachLayoutManager,
        NAME_layout, "Detach manager from current device"
    ),
    SM(
        NAME_compute, 0, nothing, computeLayoutManager,
        NAME_compute, "Recompute the layout (virtual)"
    ),
    SM(
        NAME_computeBoundingBox, 0, nothing, failObject,
        NAME_compute, "Compute the bounding box (virtual)"
    ),
    SM(
        NAME_RedrawArea, 1, "area", succeedObject,
        NAME_redraw, "Paint (background) objects"
    )
]

# Get Methods

# PORT: layoutmgr.c get_layoutmgr
const get_layoutmgr = nothing

# Resources

# PORT: layoutmgr.c rc_layoutmgr
const rc_layoutmgr = nothing

# Class Declaration

# PORT: layoutmgr.c layoutmgr_decls
const layoutmgr_decls = ClassDecl(
    var_layoutmgr, send_layoutmgr, get_layoutmgr, rc_layoutmgr, 0, nothing
)

# PORT: layoutmgr.c makeClassLayoutManager
@pce function makeClassLayoutManager(class::Class)::status
    return declareClass(class, layoutmgr_decls)
end
