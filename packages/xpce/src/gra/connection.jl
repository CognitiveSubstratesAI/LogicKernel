# UPSTREAM: swipl-devel packages/xpce/src/gra/connection.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"""
The changing statics of connection.c: `default_link` of initialiseConnection(), `in_points`, and `atable` and `done` of
distanceLineToPoint_int().
"""
mutable struct connection_state
    default_link::PceAny
    in_points::Int
    const atable::Vector{Int}
    done::Bool
end
const S_connection = connection_state(NIL, 0, Int[], false)

# PORT: connection.c getStartXLine
@inline getStartXLine(ln)::PceInt = Line(ln).start_x
# PORT: connection.c getStartYLine
@inline getStartYLine(ln)::PceInt = Line(ln).start_y
# PORT: connection.c getEndXLine
@inline getEndXLine(ln)::PceInt = Line(ln).end_x
# PORT: connection.c getEndYLine
@inline getEndYLine(ln)::PceInt = Line(ln).end_y

# PORT: connection.c initialiseConnection
@pce function initialiseConnection(
    c::Connection, from::Graphical, to::Graphical,
    link::Link, from_handle::Name, to_handle::Name
)::status
    @TRY initialiseLine(c, ZERO, ZERO, ZERO, ZERO, DEFAULT)

    if isDefault(link)
        if isNil(S_connection.default_link)
            S_connection.default_link = globalObject(NAME_defaultLink, GD.ClassLink)
        end
        link = Link(S_connection.default_link)
    end

    copyLine(c, link.line)

    @assign c link link
    @assign c from_handle (isDefault(from_handle) ? NIL : from_handle)
    @assign c to_handle (isDefault(to_handle) ? NIL : to_handle)
    @assign c fixed_from (isDefault(from_handle) ? OFF : ON)
    @assign c fixed_to (isDefault(to_handle) ? OFF : ON)

    return relateConnection(c, from, to)
end

# PORT: connection.c unlinkConnection
@pce function unlinkConnection(c::Connection)::status
    notNil(c.from) && detachConnectionGraphical(c.from, c)
    notNil(c.to) && detachConnectionGraphical(c.to, c)

    return unlinkGraphical(c)
end

# PORT: connection.c relateConnection
@pce function relateConnection(c::Connection, from::Graphical, to::Graphical)::status
    if from != c.from && notNil(c.from)
        detachConnectionGraphical(c.from, c)
        @assign c from NIL
    end
    if to != c.to && notNil(c.to)
        detachConnectionGraphical(c.to, c)
        @assign c to NIL
    end

    if notNil(from)
        attachConnectionGraphical(from, c)
        @assign c from from
    end

    if notNil(to)
        attachConnectionGraphical(to, c)
        @assign c to to
    end

    return updateDeviceConnection(c)
end

# PORT: connection.c updateLineConnection
@pce function updateLineConnection(
    c::Connection, x1::PceInt, y1::PceInt, x2::PceInt, y2::PceInt
)::status
    if x1 != getStartXLine(c) || y1 != getStartYLine(c) ||
        x2 != getEndXLine(c) || y2 != getEndYLine(c)
        sendPCE(c, NAME_points, x1, y1, x2, y2)
    end

    return SUCCEED
end

# PORT: connection.c conn_points
# SYNC: 11.1.0 xpce 0b86fe1b5
"cannot connect; as before; moved: the points are in x1, ..."
@enum conn_points NO_POINTS SAME_POINTS POINTS_CHANGED

# PORT: connection.c getConnectionPointsConnection
@pce function getConnectionPointsConnection(
    c::Connection, from::Graphical, to::Graphical,
    x1::Ref{Int}, y1::Ref{Int}, x2::Ref{Int}, y2::Ref{Int}
)::conn_points
    dev = c.device
    hf = Ref{Union{Nothing, Handle}}(nothing)
    ht = Ref{Union{Nothing, Handle}}(nothing)
    hf_ok = false
    ht_ok = false

    notNil(c.from_handle) && (hf[] = getHandleGraphical(from, c.from_handle))
    notNil(c.to_handle) && (ht[] = getHandleGraphical(to, c.to_handle))

    if c.fixed_from == ON && hf[] !== nothing
        x1[] = valInt(getXHandle(hf[], from, dev))
        y1[] = valInt(getYHandle(hf[], from, dev))
        hf_ok = true
    end

    if c.fixed_to == ON && ht[] !== nothing
        x2[] = valInt(getXHandle(ht[], to, dev))
        y2[] = valInt(getYHandle(ht[], to, dev))
        ht_ok = true
    end

    hf_ok && ht_ok && return POINTS_CHANGED             # both fixed and available
    if hf_ok && !ht_ok             # `to_handle' needs to be fixed
        bestConnectionPoint(dev, c.link.to, x1[], y1[], to, ht, x2, y2) || return NO_POINTS
        @assign c to_handle ht[].name
        return POINTS_CHANGED
    end
    if !hf_ok && ht_ok             # `from_handle' needs to be fixed
        bestConnectionPoint(dev, c.link.from, x2[], y2[], from, hf, x1, y1) ||
            return NO_POINTS
        @assign c from_handle hf[].name
        return POINTS_CHANGED
    end

    if hf[] !== nothing && ht[] !== nothing
        if getXHandle(hf[], from, dev) == getStartXLine(c) &&
            getYHandle(hf[], from, dev) == getStartYLine(c) &&
            getXHandle(ht[], to, dev) == getEndXLine(c) &&
            getYHandle(ht[], to, dev) == getEndYLine(c) &&
            hf[].name == c.link.from && ht[].name == c.link.to
            return SAME_POINTS
        end
    end

    cxfrom = valInt(getAbsoluteXGraphical(from, dev)) + div(valInt(from.area.w), 2)
    cyfrom = valInt(getAbsoluteYGraphical(from, dev)) + div(valInt(from.area.h), 2)

    @DEBUG NAME_absolutePosition Cprintf(
        "getConnectionPointsConnection(): dev=%s\n", pp(dev)
    )

    bestConnectionPoint(dev, c.link.to, cxfrom, cyfrom, to, ht, x2, y2) || return NO_POINTS
    bestConnectionPoint(dev, c.link.from, x2[], y2[], from, hf, x1, y1) || return NO_POINTS
    bestConnectionPoint(dev, c.link.to, x1[], y1[], to, ht, x2, y2) || return NO_POINTS

    @assign c from_handle hf[].name
    @assign c to_handle ht[].name

    return POINTS_CHANGED
end

# PORT: connection.c bestConnectionPoint
"""
(JW) Determine the best point to link up with a handle of specified type.  It assumes the connection line starts at
(x, y).  The loops are C's macros FindAHandle and FindBestHandle, each used for both chains of handles.
"""
@pce function bestConnectionPoint(
    dev::Device, kind::Name, x::Int, y::Int, gr::Graphical,
    hp::Ref{Union{Nothing, Handle}}, xp::Ref{Int}, yp::Ref{Int}
)::Bool
    bestx = 0
    besty = 0
    bestd = 10000000
    bestdc = 10000000
    found = FAIL
    hx, hy = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    @DEBUG NAME_handle Cprintf(
        "bestConnectionPoint(%s, %s, %d, %d, %s) --> ", pp(dev), pp(kind), x, y, pp(gr)
    )

    for handles in (gr.handles, classOfObject(gr).handles)
        isNil(handles) && continue
        @for_cell cell_ handles begin                   # FindAHandle
            h = Handle(cell_.value)
            if h.kind == kind
                if !found
                    hp[] = h
                    found = SUCCEED
                else
                    @goto findbest
                end
            end
        end
    end

    if found
        getXYHandle(hp[], gr, dev, hx, hy)

        xp[] = valInt(hx[])
        yp[] = valInt(hy[])

        @DEBUG NAME_handle Cprintf("%s, %d, %d\n", pp(hp[].name), xp[], yp[])
        return SUCCEED
    end

    @label findbest

    cx = valInt(getAbsoluteXGraphical(gr, dev)) + div(valInt(gr.area.w), 2)
    cy = valInt(getAbsoluteYGraphical(gr, dev)) + div(valInt(gr.area.h), 2)

    for handles in (gr.handles, classOfObject(gr).handles)
        isNil(handles) && continue
        @for_cell cell_ handles begin                   # FindBestHandle
            h = Handle(cell_.value)
            h.kind != kind && continue
            getXYHandle(h, gr, dev, hx, hy)
            X = valInt(hx[])
            Y = valInt(hy[])
            dx = Float64(x - X)
            dy = Float64(y - Y)
            D = rdouble(sqrt(dx * dx + dy * dy))
            DC = distanceLineToPoint_int(x, y, X, Y, cx, cy)
            if D + DC < bestd + bestdc || found == FAIL
                bestd = D
                bestdc = DC
                bestx = X
                besty = Y
                hp[] = h
                found = SUCCEED
            end
        end
    end

    if found == FAIL
        @DEBUG NAME_handle Cprintf("FAIL\n")
        return FAIL
    end

    @DEBUG NAME_handle Cprintf("%s, %d, %d\n", pp(hp[].name), bestx, besty)

    xp[] = bestx
    yp[] = besty

    return found
end

# PORT: connection.c updateHideExposeConnection
@pce function updateHideExposeConnection(c::Connection)::status
    ldev = c.device
    isNil(ldev) && return SUCCEED

    if ldev == c.from.device && ldev == c.to.device
        if beforeChain(ldev.graphicals, c.from, c.to)
            exposeGraphical(c, c.to)
        else
            exposeGraphical(c, c.from)
        end
    else
        exposeGraphical(c, DEFAULT)
    end

    return SUCCEED
end

# PORT: connection.c computeConnection
@pce function computeConnection(c::Connection)::status
    if notNil(c.request_compute)
        from = c.from
        to = c.to
        dev = c.device

        if getIsDisplayedGraphical(from, dev) == ON &&
            getIsDisplayedGraphical(to, dev) == ON
            x1, y1, x2, y2 = Ref(0), Ref(0), Ref(0), Ref(0)

            points = getConnectionPointsConnection(c, from, to, x1, y1, x2, y2)
            if points == POINTS_CHANGED
                updateLineConnection(c, toInt(x1[]), toInt(y1[]), toInt(x2[]), toInt(y2[]))
            end
            if points == POINTS_CHANGED || points == SAME_POINTS
                computeLine(c)
                DisplayedGraphical(c, ON)
                @assign c request_compute NIL

                return SUCCEED
            end
        end

        @assign c request_compute NIL
        return DisplayedGraphical(c, OFF)
    end

    return SUCCEED
end

# PORT: connection.c updateDeviceConnection
@pce function updateDeviceConnection(c::Connection)::status
    from = c.from
    to = c.to

    device = isNil(from) || isNil(to) ? nothing : getCommonDeviceGraphical(c.from, c.to)
    device === nothing && return DeviceGraphical(c, NIL)

    DeviceGraphical(c, device)
    return requestComputeGraphical(c, DEFAULT)
end

# PORT: connection.c updateLinkAttributesConnection
@pce function updateLinkAttributesConnection(c::Connection)::status
    proto = c.link.line

    @CHANGING_GRAPHICAL c begin
        @assign c texture proto.texture
        @assign c pen proto.pen
        setArrowsJoint(c, proto.first_arrow, proto.second_arrow)
        changedEntireImageGraphical(c)
    end

    return requestComputeGraphical(c, DEFAULT)
end

# Connections cannot be moved themselves.  The only method understood by a connection that changes it's start and
# end-position is ->points.

# PORT: connection.c pointsConnection
@pce function pointsConnection(
    c::Connection, x1::PceInt, y1::PceInt, x2::PceInt, y2::PceInt
)::status
    S_connection.in_points += 1
    pointsLine(c, x1, y1, x2, y2)
    S_connection.in_points -= 1

    return SUCCEED
end

# PORT: connection.c geometryConnection
@pce function geometryConnection(
    c::Connection, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    S_connection.in_points > 0 && return geometryGraphical(c, x, y, w, h)

    return SUCCEED
end

# PORT: connection.c getOppositeConnection
@pce function getOppositeConnection(
    c::Connection, gr::Graphical
)::Union{Nothing, Graphical}
    c.to == gr && return c.from
    c.from == gr && return c.to

    return nothing
end

# PORT: connection.c eventConnection
@pce function eventConnection(c::Connection, ev::EventObj)::status
    eventGraphical(c, ev) && return SUCCEED

    if c.active != OFF
        recognisers = getAllRecognisersGraphical(c.link.line, OFF)
        recognisers === nothing && return FAIL

        @for_cell cell_ recognisers begin
            qadSendv(cell_.value, NAME_event, 1, PceAny[ev]) && return SUCCEED
        end
    end

    return FAIL
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: connection.c T_initialise as T_initialise_connection
const T_initialise_connection = [
    "from=graphical", "to=graphical", "link=[link]",
    "handle_from=[name]*", "handle_to=[name]*"
]
# PORT: connection.c T_points as T_points_connection
const T_points_connection = [
    "start_x=[int]", "start_y=[int]", "end_x=[int]", "end_y=[int]"
]
# PORT: connection.c T_geometry as T_geometry_connection
const T_geometry_connection = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]
# PORT: connection.c T_relate as T_relate_connection
const T_relate_connection = ["from=graphical*", "to=graphical*"]

# PORT: connection.c var_connection
const var_connection = vardecl[
    IV(NAME_link, "link", IV_GET, NAME_relation, "Generic definition of the link"),
    IV(NAME_from, "graphical*", IV_GET, NAME_relation, "Graphical at `from' side"),
    IV(NAME_to, "graphical*", IV_GET, NAME_relation, "Graphical at `to' side"),
    IV(
        NAME_fromHandle, "name*", IV_GET,
        NAME_relation, "Name of 1st handle link is connected to"
    ),
    IV(
        NAME_toHandle, "name*", IV_GET,
        NAME_relation, "Name of 2nd handle link is connected to"
    ),
    IV(NAME_fixedFrom, "bool", IV_GET, NAME_relation, "From side is fixed"),
    IV(NAME_fixedTo, "bool", IV_GET, NAME_relation, "To side is fixed")
]

# PORT: connection.c send_connection
const send_connection = senddecl[
    SM(NAME_compute, 0, nothing, computeConnection, DEFAULT, "Recompute the line"),
    SM(
        NAME_geometry, 4, T_geometry_connection, geometryConnection,
        DEFAULT, "Do nothing: constrained by connected graphicals"
    ),
    SM(
        NAME_initialise, 5, T_initialise_connection, initialiseConnection,
        DEFAULT, "Create from graphicals, link and handle names"
    ),
    SM(
        NAME_points, 4, T_points_connection, pointsConnection, DEFAULT, "Set X1, Y1, X2, Y2"
    ),
    SM(NAME_unlink, 0, nothing, unlinkConnection, DEFAULT, "Detach from graphicals"),
    SM(
        NAME_relate, 2, T_relate_connection, relateConnection,
        NAME_relation, "Specify the graphicals related"
    ),
    SM(NAME_event, 1, "event", eventConnection, NAME_event, "Process an event"),
    SM(
        NAME_updateLinkAttributes, 0, nothing, updateLinkAttributesConnection,
        NAME_update, "Re-read the link properties"
    )
]

# PORT: connection.c get_connection
const get_connection = getdecl[
    GM(
        NAME_opposite, 1, "graphical", "graphical", getOppositeConnection,
        NAME_relation, "Other side of the connection"
    ),
    GM(
        NAME_idealLength, 0, "0..", nothing, getFailObject,
        NAME_layout, "Ideal length for `graphical->layout'"
    )
]

# PORT: connection.c rc_connection
const rc_connection = nothing

# PORT: connection.c connection_termnames
const connection_termnames = Name[
    NAME_from, NAME_to, NAME_link, NAME_fromHandle, NAME_toHandle
]

# PORT: connection.c connection_decls
const connection_decls = ClassDecl(
    var_connection, send_connection, get_connection, rc_connection, 5, connection_termnames
)

# PORT: connection.c makeClassConnection
@pce function makeClassConnection(class::Class)::status
    declareClass(class, connection_decls)

    cloneStyleClass(class, NAME_relation)
    distanceLineToPoint_int(0, 0, 10, 10, 0, 10)        # initialise

    return SUCCEED
end

# PORT: connection.c STEP
const STEP = 20
# PORT: connection.c ENTRIES
const ENTRIES = 200
# PORT: connection.c EPS
const EPS = Float32(div(ENTRIES, STEP))
# PORT: connection.c EMS
const EMS = ENTRIES * STEP

# PORT: connection.c distanceLineToPoint_int
@pce function distanceLineToPoint_int(
    x1::Int, y1::Int, x2::Int, y2::Int, px::Int, py::Int
)::Int
    dx = x2 - x1
    dy = y2 - y1

    (y1 == y2 || abs(dy) * 16 < abs(dx)) && return abs(y1 - py)
    (x1 == x2 || abs(dx) * 16 < abs(dy)) && return abs(x1 - px)

    if !S_connection.done
        resize!(S_connection.atable, ENTRIES + 1)
        for i in 0:ENTRIES
            S_connection.atable[i + 1] = rfloat(
                Float32(ENTRIES) * sqrt(1.0 + (i / EPS) * (i / EPS))
            )
        end

        S_connection.done = true
    end

    a = div(ENTRIES * dy, dx)
    if a < -EMS
        a = -EMS
    else
        a > EMS && (a = EMS)
    end

    d = div(
        a * (px - x1) + ENTRIES * (y1 - py), S_connection.atable[div(abs(a), STEP) + 1]
    )

    return abs(d)
end
