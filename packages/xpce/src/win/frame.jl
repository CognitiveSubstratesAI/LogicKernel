# UPSTREAM: swipl-devel packages/xpce/src/win/frame.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The static variables of frame.c: `resizingTile`, `ConstantNotReturned` and the cursors of tileResizeEvent()."
mutable struct frame_state
    ConstantNotReturned::PceAny
    resizingTile::TileObj
    hresize::Union{Nothing, CursorObj}
    vresize::Union{Nothing, CursorObj}
    cursor::Union{Nothing, CursorObj}
end
const S_frame = frame_state(nothing, TileObj(NIL), nothing, nothing, nothing)

# PORT: frame.c isOpenFrameStatus
@inline isOpenFrameStatus(s)::Bool = s == NAME_window || s == NAME_fullScreen

# PORT: frame.c initialiseFrame
@pce function initialiseFrame(
    fr::FrameObj, label::Name, kind::Name, display::DisplayObj, app::Application
)::status
    isDefault(kind) && (kind = NAME_toplevel)
    if isDefault(display)
        # There is none if the window system could not be initialised. Say so here: a frame
        # without a display fails on the first thing that looks at its <-display, which is
        # ->create.
        dsp = CurrentDisplay(NIL)
        dsp === nothing && return errorPce(fr, NAME_noDisplay)
        display = DisplayObj(dsp)
    end
    isDefault(label) && (label = CtoName("Untitled"))
    isDefault(app) && (app = Application(NIL))

    @assign fr name getClassNameObject(fr)
    @assign fr label label
    @assign fr display display
    @assign fr area newObject(GD.ClassArea)
    @assign fr placed OFF
    @assign fr members newObject(GD.ClassChain)
    @assign fr kind kind
    @assign fr status NAME_unmapped
    @assign fr can_delete ON
    @assign fr input_focus OFF
    @assign fr sensitive ON
    @assign fr fitting OFF
    @assign fr wm_protocols newObject(GD.ClassSheet)

    obtainClassVariablesObject(fr)
    doneMessageFrame(fr, newObject(GD.ClassMessage, GD.RECEIVER, NAME_wmDelete))

    fr.ws_ref = nothing                    # Window System Reference
    notNil(app) && sendPCE(app, NAME_append, fr)

    return SUCCEED
end

# PORT: frame.c destroyTransientFrame
@pce function destroyTransientFrame(fr::FrameObj)::Nothing
    if isProtectedObj(fr)                  # a special (reusable) frame
        destroyCompleterFrame(fr) && return nothing

        # e.g., the help balloon: keep it
        sendPCE(fr, NAME_transientFor, NIL)
        sendPCE(fr, NAME_show, OFF)

        return nothing
    end

    sendPCE(fr, NAME_destroy)
end

# PORT: frame.c unlinkFrame
"""
(*) Uncreate the members before the frame rather than calling ws_uncreate_frame() directly.
ws_created_window() is false as soon as the frame is uncreated, so uncreateWindow() --
reached below from freeObject() -- would skip ws_uncreate_window() for every member. That
leaks the backing store and, worse, leaves the pointer grab pointing at a window that is
about to be freed.
"""
@pce function unlinkFrame(fr::FrameObj)::status
    isNil(fr.members) && return SUCCEED    # ->initialise failed: nothing to undo

    if fr.status != NAME_unlinking
        local cell

        @assign fr status NAME_unlinking

        @for_cell cell fr.members begin    # suppress any updates
            sw = PceWindow(cell.value)
            @assign sw displayed OFF
        end

        if notNil(fr.transients)
            @for_chain fr.transients sfr destroyTransientFrame(sfr)
        end
        if notNil(fr.transient_for) && notNil(fr.transient_for.transients)
            sendPCE(fr.transient_for, NAME_detachTransient, fr)
        end

        uncreateFrame(fr)                  # (*)
        deleteChain(fr.display.frames, fr)

        notNil(fr.application) && sendPCE(fr.application, NAME_delete, fr)

        @for_chain fr.members sw freeObject(sw)
        unlinkedWindowEvent(fr)
    end

    return SUCCEED
end

# PORT: frame.c getConvertFrame
@pce function getConvertFrame(class::Class, sw::PceWindow)::Union{Nothing, FrameObj}
    return getFrameWindow(sw, DEFAULT)
end

# PORT: frame.c displayFrame
@pce function displayFrame(fr::FrameObj, d::DisplayObj)::status
    if fr.display != d
        odsp = fr.display
        addCodeReference(odsp)          # we may be the last to refer to it (SYNC: packages-xpce 5fb738c6a, after 11.1.3)
        appendChain(d.frames, fr)
        @assign fr display d
        deleteChain(odsp.frames, fr)
        emptyChain(odsp.frames) && isOn(odsp.removed) && sendPCE(odsp, NAME_removed)
        if !isFreedObj(odsp)
            freeableObj(odsp)
        end
        delCodeReference(odsp)
    end

    return SUCCEED
end

# SAVE-LOAD

# PORT: frame.c storeFrame
@pce function storeFrame(fr::FrameObj, file::FileObj)::status
    return storeSlotsObject(fr, file)
end

# PORT: frame.c loadFrame
@pce function loadFrame(fr::FrameObj, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(fr, fd, def)

    @assign fr input_focus OFF

    if isOpenFrameStatus(fr.status)
        @assign fr status NAME_unmapped
        restoreMessage(
            newObject(GD.ClassMessage, fr, NAME_open, getPCE(fr.area, NAME_position))
        )
    end

    return SUCCEED
end

# PORT: frame.c convertOldSlotFrame
@pce function convertOldSlotFrame(fr::FrameObj, var::Name, value::PceAny)::status
    if var == NAME_show
        @assign fr status (value == ON ? NAME_open : NAME_hidden)
    end

    return SUCCEED
end

# OPEN/CREATE

# PORT: frame.c SdlWaitConfirmFrame
@pce function SdlWaitConfirmFrame(fr::FrameObj)::status
    ASSERT_SDL_MAIN()
    addCodeReference(fr)
    while offFlag(fr, F_FREED | F_FREEING) &&
          fr.return_value == S_frame.ConstantNotReturned
        dispatchDisplay(fr.display)
        ws_discard_input("Confirmer running")
    end
    rc = offFlag(fr, F_FREED | F_FREEING)
    delCodeReference(fr)
    return rc
end

# PORT: frame.c getWaitConfirmFrame
@pce function getWaitConfirmFrame(fr::FrameObj)::PceAny
    @assign fr return_value S_frame.ConstantNotReturned

    if SDL_IsMainThread()
        rc = SdlWaitConfirmFrame(fr)
    else
        rc = wait_host(true, fr, NAME_SdlWaitConfirm)
    end

    if rc
        rval = fr.return_value

        if isObject(rval)
            addCodeReference(rval)
            @assign fr return_value S_frame.ConstantNotReturned
            pushAnswerObject(rval)
            delCodeReference(rval)
        else
            @assign fr return_value S_frame.ConstantNotReturned
        end

        return rval
    end

    return nothing
end

# PORT: frame.c getConfirmFrame
@pce function getConfirmFrame(fr::FrameObj, pos::Point, grab::BoolObj)::PceAny
    (openFrame(fr, pos, DEFAULT, grab) && exposeFrame(fr)) || return nothing

    busyCursorDisplay(fr.display, NIL, DEFAULT)
    return getWaitConfirmFrame(fr)
end

# PORT: frame.c getConfirmCenteredFrame
@pce function getConfirmCenteredFrame(
    fr::FrameObj, where_::PceAny, grab::BoolObj, dsp::DisplayObj
)::PceAny
    sendPCE(fr, NAME_create) || return nothing

    if isDefault(where_) && notNil(fr.transient_for)
        where_ = fr.transient_for
    end
    @DEBUG NAME_confirm Cprintf("%s <-confirm_centered(%s)\n", pp(fr), pp(where_))
    if instanceOfObject(where_, GD.ClassFrame)
        rfr = FrameObj(where_)
        ox = div(valInt(rfr.area.w) - valInt(fr.area.w), 2)
        oy = div(valInt(rfr.area.h) - valInt(fr.area.h), 2)
        ox += valInt(rfr.area.x)           # SDL pos sometimes seems relative to parent
        oy += valInt(rfr.area.y)

        @assign fr.area x toInt(ox)
        @assign fr.area y toInt(oy)
        sendPCE(fr, NAME_transientFor, rfr)
    end

    return getConfirmFrame(fr, DEFAULT, grab)
end

# PORT: frame.c returnFrame
@pce function returnFrame(fr::FrameObj, obj::PceAny)::status
    @assign fr return_value obj

    return SUCCEED
end

# PORT: frame.c openFrame
@pce function openFrame(fr::FrameObj, pos::Point, dsp::DisplayObj, grab::BoolObj)::status
    w = DEFAULT
    h = DEFAULT

    isDefault(pos) && isOpenFrameStatus(fr.status) && return SUCCEED
    ensureLiveDisplayFrame(fr)                  # before computing the position (SYNC: packages-xpce 5fb738c6a, after 11.1.3)

    if notDefault(pos)
        @assign fr placed ON
    end

    if notDefault(pos)
        x = pos.x
        y = pos.y
        setFrame(fr, x, y, w, h, DEFAULT)
    elseif notNil(fr.geometry)
        ws_x_geometry_frame(fr, fr.geometry, DEFAULT)
    end

    if !createdFrame(fr)
        @DEBUG NAME_frame Cprintf("Creating %s\n", pp(fr))
        @TRY sendPCE(fr, NAME_create)
    end

    if !isOpenFrameStatus(fr.status)
        return sdl_send(fr, NAME_status, false, NAME_window)
    end

    return SUCCEED
end

# PORT: frame.c openCenteredFrame
@pce function openCenteredFrame(
    fr::FrameObj, pos::Point, dsp::DisplayObj, grab::BoolObj
)::status
    x = Ref(0)
    y = Ref(0)

    @TRY sendPCE(fr, NAME_create)
    get_position_from_center_frame(fr, dsp, pos, x, y)
    ensure_on_display(fr, DEFAULT, x, y)
    p2 = Point(answerObject(GD.ClassPoint, toInt(x[]), toInt(y[])))
    rval = openFrame(fr, p2, dsp, grab)
    doneObject(p2)

    return rval
end

# PORT: frame.c resizeFrame
@pce function resizeFrame(fr::FrameObj)::status
    a = fr.area
    t = getTileFrame(fr)

    t !== nothing && sendPCE(t, NAME_layout, ZERO, ZERO, a.w, a.h)

    return SUCCEED
end

# WM_PROTOCOLS

# PORT: frame.c wmProtocolFrame
@pce function wmProtocolFrame(fr::FrameObj, name::Name, msg::Code)::status
    return valueSheet(fr.wm_protocols, name, msg)
end

# PORT: frame.c deleteWmProtocolFrame
@pce function deleteWmProtocolFrame(fr::FrameObj, name::Name)::status
    deleteSheet(fr.wm_protocols, name)

    return SUCCEED
end

# PORT: frame.c wmDeleteFrame
@pce function wmDeleteFrame(fr::FrameObj)::status
    fr.can_delete == OFF && return FAIL

    if fr.confirm_done == ON
        @TRY sendPCE(
            fr.display, NAME_confirm, fr, DEFAULT, CtoName("Delete window ``%s''"), fr.label
        )
    end

    return sendPCE(fr, NAME_destroy)
end

# PORT: frame.c doneMessageFrame
@pce function doneMessageFrame(fr::FrameObj, msg::Code)::status
    return wmProtocolFrame(fr, NAME_WM_DELETE_WINDOW, msg)
end

# PORT: frame.c saveMessageFrame
@pce function saveMessageFrame(fr::FrameObj, msg::Code)::status
    return wmProtocolFrame(fr, NAME_WM_SAVE_YOURSELF, msg)
end

# PORT: frame.c mappedFrame
@pce function mappedFrame(fr::FrameObj, val::BoolObj)::status
    stat = val == ON ? NAME_window : NAME_hidden

    informTransientsFramev(fr, NAME_status, 1, PceAny[stat])

    return SUCCEED
end

# PORT: frame.c createdFrame
"""
Create a frame. In the pre-SDL days, this would create the system windows without showing
them. In SDL, windows are no longer system windows and we only create the SDL window when it
is visible. Creating a frame now implies realizing the embedded windows and the layout. The
actual mapping is done by statusFrame().
"""
@pce function createdFrame(fr::FrameObj)::status
    return fr.status != NAME_unmapped
end

# ORIGINAL: upstream's own function of this name in frame.c after our target (packages-xpce 5fb738c6a, after 11.1.3), taken with the repair it belongs to.
# SYNC: packages-xpce 5fb738c6a, after 11.1.3
"The display of a frame that is not yet created may have been removed; see removedDisplay()."
@pce function ensureLiveDisplayFrame(fr::FrameObj)::Nothing
    if !createdFrame(fr) && isOn(fr.display.removed)
        d = CurrentDisplay(NIL)
        if d !== nothing
            @assign fr display d
        end
    end
    return nothing
end

# PORT: frame.c createFrame
@pce function createFrame(fr::FrameObj)::status
    local cell

    createdFrame(fr) && return SUCCEED

    ensureLiveDisplayFrame(fr)                  # SYNC: packages-xpce 5fb738c6a, after 11.1.3
    obtainClassVariablesObject(fr)
    if !memberChain(fr.display.frames, fr)      # ->display may have added it
        appendChain(fr.display.frames, fr)
    end

    @TRY sendPCE(fr, NAME_fit)

    @assign fr status NAME_hidden

    @for_cell cell fr.members begin
        sendPCE(cell.value, NAME_create)
    end

    isName(fr.geometry) && geometryFrame(fr, fr.geometry, DEFAULT)

    @for_cell cell fr.members begin
        updateCursorWindow(cell.value)
        qadSendv(cell.value, NAME_resize, 0, PceAny[])
    end
    sendPCE(fr, NAME_updateTileAdjusters)

    return SUCCEED
end

# PORT: frame.c uncreateFrame
@pce function uncreateFrame(fr::FrameObj)::status
    local cell

    @for_cell cell fr.members begin
        sendPCE(cell.value, NAME_uncreate)
    end

    ws_uncreate_frame(fr)

    return SUCCEED
end

# PORT: frame.c fitFrame
@pce function fitFrame(fr::FrameObj)::status
    local cell
    t = fr.fitting == ON ? nothing : getTileFrame(fr)

    if t === nothing
        setFrame(fr, DEFAULT, DEFAULT, toInt(100), toInt(100), DEFAULT)
        return SUCCEED
    end

    @assign fr fitting ON
    enforceTile(t, OFF)

    @for_cell cell fr.members begin
        sendPCE(cell.value, NAME_ComputeDesiredSize)
    end

    enforceTile(t, ON)

    border = mul(t.border_root, TWO)
    @assign fr.area w ZERO                 # ensure ->resize
    setFrame(
        fr, DEFAULT, DEFAULT, add(t.idealWidth, border), add(t.idealHeight, border), DEFAULT
    )

    @assign fr fitting OFF

    return SUCCEED
end

# PORT: frame.c statusFrame
@pce function statusFrame(fr::FrameObj, stat::Name)::status
    if stat != NAME_unmapped && !createdFrame(fr)
        @TRY sendPCE(fr, NAME_create)
    end

    stat == NAME_open && (stat = NAME_window)

    if fr.status != stat
        opened = isOpenFrameStatus(stat) && !isOpenFrameStatus(fr.status)

        ws_status_frame(fr, stat)
        @assign fr status stat

        opened && resizeFrame(fr)
    end

    return SUCCEED
end

# PORT: frame.c frame_is_upto_date
@pce function frame_is_upto_date(fr::FrameObj)::status
    local cell

    fr.status == NAME_hidden && return FAIL

    @for_cell cell fr.members begin
        sw = PceWindow(cell.value)

        isdefined(GD, :ChangedWindows) && memberChain(GD.ChangedWindows, sw) && return FAIL
    end

    return SUCCEED
end

# PORT: frame.c SdlWaitFrame
@pce function SdlWaitFrame(fr::FrameObj)::status
    ASSERT_SDL_MAIN()
    if fr.status == NAME_unmapped
        @TRY sendPCE(fr, NAME_open)
    end

    while !frame_is_upto_date(fr)
        dispatchDisplay(fr.display) && ws_discard_input("Waiting for frame to open")
    end

    isOpenFrameStatus(fr.status) && return SUCCEED

    return FAIL                            # error?
end

# PORT: frame.c waitFrame
@pce function waitFrame(fr::FrameObj)::status
    isOpenFrameStatus(fr.status) && return SUCCEED

    if SDL_IsMainThread()
        return SdlWaitFrame(fr)
    else
        return wait_host(true, fr, NAME_SdlWait)
    end
end

# PORT: frame.c showFrame
@pce function showFrame(fr::FrameObj, val::BoolObj)::status
    if val == ON
        if isOpenFrameStatus(fr.status)
            return SUCCEED
        else
            return statusFrame(fr, NAME_window)
        end
    else
        return statusFrame(fr, NAME_hidden)
    end
end

# PORT: frame.c getShowFrame
@pce function getShowFrame(fr::FrameObj)::BoolObj
    return isOpenFrameStatus(fr.status) ? ON : OFF
end

# HIDE/EXPOSE

# PORT: frame.c exposeFrame
@pce function exposeFrame(fr::FrameObj)::status
    sdl_send(fr, NAME_SdlExpose, false)

    return SUCCEED
end

# PORT: frame.c SdlExposeFrame
@pce function SdlExposeFrame(fr::FrameObj)::status
    showFrame(fr, ON)
    ws_raise_frame(fr)

    return SUCCEED
end

# PORT: frame.c exposedFrame
@pce function exposedFrame(fr::FrameObj)::status
    moveAfterChain(fr.display.frames, fr, DEFAULT)
    informTransientsFramev(fr, NAME_expose, 0, PceAny[])

    return SUCCEED
end

# PORT: frame.c hiddenFrame
@pce function hiddenFrame(fr::FrameObj)::status
    moveAfterChain(fr.display.frames, fr, getTailChain(fr.display.frames))
    informTransientsFramev(fr, NAME_hide, 0, PceAny[])

    return SUCCEED
end

# AREA MANAGENENT

# PORT: frame.c get_position_from_center_frame
"""
Get XY coordinate of frame if its center must be at pos. If Pos is DEFAULT it is centered in
the given display. If the monitor is default too, we deduce the most recent monitor from the
event.
"""
@pce function get_position_from_center_frame(
    fr::FrameObj, d::DisplayObj, pos::Point, x::Ref{Int}, y::Ref{Int}
)::Bool
    if isDefault(pos)
        cd = CurrentDisplay(fr)
        if cd !== nothing
            a = DisplayObj(cd).area

            x[] = div(valInt(a.w), 2)
            y[] = div(valInt(a.h), 2)
        else
            x[] = y[] = 0
        end
    else
        x[] = valInt(pos.x)
        y[] = valInt(pos.y)
    end

    x[] -= div(valInt(fr.area.w), 2)
    y[] -= div(valInt(fr.area.h), 2)

    return true
end

# PORT: frame.c ensure_on_display
@pce function ensure_on_display(
    fr::FrameObj, dsp::DisplayObj, x::Ref{Int}, y::Ref{Int}
)::Nothing
    isDefault(dsp) && (dsp = CurrentDisplay(fr))
    a = dsp.area

    rm = valInt(a.x) + valInt(a.w)
    bm = valInt(a.y) + valInt(a.h)

    if x[] + valInt(fr.area.w) > rm
        x[] -= x[] + valInt(fr.area.w) - rm
    end
    if y[] + valInt(fr.area.h) > bm
        y[] -= y[] + valInt(fr.area.h) - bm
    end

    x[] < valInt(dsp.area.x) && (x[] = valInt(dsp.area.x))
    y[] < valInt(dsp.area.y) && (y[] = valInt(dsp.area.y))
end

# PORT: frame.c getSizeFrame
@pce function getSizeFrame(fr::FrameObj)::Union{Nothing, Size}
    return getSizeArea(fr.area)
end

# PORT: frame.c getKeepAliveFrame
"Subclasses refine this, e.g., to keep the application alive while they hold a terminal or unsaved data."
@pce function getKeepAliveFrame(fr::FrameObj)::BoolObj
    return fr.keep_alive
end

# PORT: frame.c getPositionFrame
@pce function getPositionFrame(fr::FrameObj)::Union{Nothing, Point}
    return getPositionArea(fr.area)
end

# PORT: frame.c getGeometryFrame
@pce function getGeometryFrame(fr::FrameObj)::Union{Nothing, Name}
    rx, ry, rww, rwh = Ref(0), Ref(0), Ref(0), Ref(0)

    if ws_frame_bb(fr, rx, ry, rww, rwh)   # outer area
        x, y, ww, wh = rx[], ry[], rww[], rwh[]
        xn = false
        yn = false
        d = fr.display
        a = d.area                         # work area seems unreliable

        cw = valInt(fr.area.w)             # Client area
        ch = valInt(fr.area.h)

        mx = my = 0
        mw = valInt(a.w)
        mh = valInt(a.h)

        if x - mx > ((mx + mw) - (x + ww)) * 2 # over 2/3th
            x = (mx + mw) - (x + ww)
            xn = true
        else
            x -= mx
        end
        if y - my > ((my + mh) - (y + wh)) * 2
            y = (my + mh) - (y + wh)
            yn = true
        else
            y -= my
        end

        buf = fr.can_resize != OFF ? string(cw, "x", ch) : ""
        buf *= string(xn ? "-" : "+", x, yn ? "-" : "+", y)
        d.number != ONE && (buf *= string("@", valInt(d.number)))

        return CtoName(buf)
    end

    return nothing
end

# PORT: frame.c getImageFrame
@pce function getImageFrame(fr::FrameObj)::Union{Nothing, Image}
    createdFrame(fr) && return ws_image_of_frame(fr)

    errorPce(fr, NAME_mustBeCreatedBefore, NAME_image)
    return nothing
end

# PORT: frame.c getSdlTestImageFrame
@pce function getSdlTestImageFrame(fr::FrameObj)::Union{Nothing, Image}
    createdFrame(fr) && return ws_rendered_image_frame(fr)

    errorPce(fr, NAME_mustBeCreatedBefore, NAME_sdlTestImage)
    return nothing
end

# PORT: frame.c geometryFrame
@pce function geometryFrame(fr::FrameObj, spec::Name, dsp::DisplayObj)::status
    @assign fr geometry spec
    ws_x_geometry_frame(fr, spec, dsp)

    return SUCCEED
end

# PORT: frame.c setFrame
@pce function setFrame(
    fr::FrameObj, x::PceInt, y::PceInt, w::PceInt, h::PceInt, dsp::DisplayObj
)::status
    a = fr.area

    if ws_created_frame(fr)
        setArea(a, x, y, DEFAULT, DEFAULT)
        sdl_send(fr, NAME_SdlSet, false, x, y, w, h, dsp)
    else
        if notDefault(dsp) && dsp != fr.display
            @assign fr display dsp
        end
        if notDefault(x) || notDefault(y)
            @assign fr placed ON
        end
        setArea(a, x, y, w, h)
        if valInt(a.w) <= 0                # Window systems don't like that
            @assign a w ONE
        end
        if valInt(a.h) <= 0
            @assign a h ONE
        end
    end

    return SUCCEED
end

# PORT: frame.c SdlSetFrame
@pce function SdlSetFrame(
    fr::FrameObj, x::PceInt, y::PceInt, w::PceInt, h::PceInt, dsp::DisplayObj
)::status
    return ws_geometry_frame(fr, x, y, w, h, dsp)
end

# PORT: frame.c xFrame
@pce function xFrame(fr::FrameObj, x::PceInt)::status
    return setFrame(fr, x, DEFAULT, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: frame.c yFrame
@pce function yFrame(fr::FrameObj, y::PceInt)::status
    return setFrame(fr, DEFAULT, y, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: frame.c widthFrame
@pce function widthFrame(fr::FrameObj, w::PceInt)::status
    return setFrame(fr, DEFAULT, DEFAULT, w, DEFAULT, DEFAULT)
end

# PORT: frame.c heightFrame
@pce function heightFrame(fr::FrameObj, h::PceInt)::status
    return setFrame(fr, DEFAULT, DEFAULT, DEFAULT, h, DEFAULT)
end

# PORT: frame.c sizeFrame
@pce function sizeFrame(fr::FrameObj, sz::Size)::status
    return setFrame(fr, DEFAULT, DEFAULT, sz.w, sz.h, DEFAULT)
end

# PORT: frame.c positionFrame
@pce function positionFrame(fr::FrameObj, pos::Point)::status
    return setFrame(fr, pos.x, pos.y, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: frame.c centerFrame
@pce function centerFrame(fr::FrameObj, pos::Point, dsp::DisplayObj)::status
    x = Ref(0)
    y = Ref(0)

    get_position_from_center_frame(fr, dsp, pos, x, y)
    return setFrame(fr, toInt(x[]), toInt(y[]), DEFAULT, DEFAULT, DEFAULT)
end

# PORT: frame.c areaFrame
@pce function areaFrame(fr::FrameObj, area::Area)::status
    return setFrame(fr, area.x, area.y, area.w, area.h, DEFAULT)
end

# PORT: frame.c showLabelFrame
@pce function showLabelFrame(fr::FrameObj, val::BoolObj)::status
    return kindFrame(fr, val == ON ? NAME_toplevel : NAME_transient)
end

# PORT: frame.c redrawGapsFrame
"Called by `tile ->gap_colour`."
@pce function redrawGapsFrame(fr::FrameObj)::Nothing
    if ws_created_frame(fr) && isdefined(GD, :ChangedFrames)
        local cell

        addChain(GD.ChangedFrames, fr)
        @for_cell cell fr.members begin    # they may show the frame's
            sendPCE(cell.value, NAME_redraw) # background, e.g., tile_gap
        end
    end
end

# CURSORS

# PORT: frame.c busyCursorFrame
@pce function busyCursorFrame(fr::FrameObj, c::CursorObj, block_events::BoolObj)::status
    createdFrame(fr) && ws_busy_cursor_frame(fr, c)

    return SUCCEED
end

# PORT: frame.c resetFrame
@pce function resetFrame(fr::FrameObj)::status
    busyCursorFrame(fr, NIL, DEFAULT)
    @assign fr fitting OFF

    return resetVisual(fr)
end

# ICONS

# PORT: frame.c closedFrame
@pce function closedFrame(fr::FrameObj, val::BoolObj)::status
    if val == ON
        if isOpenFrameStatus(fr.status)
            return SUCCEED
        else
            return statusFrame(fr, NAME_window)
        end
    else
        return statusFrame(fr, NAME_iconic)
    end
end

# PORT: frame.c getClosedFrame
@pce function getClosedFrame(fr::FrameObj)::BoolObj
    return fr.status == NAME_iconic ? ON : OFF
end

# MISCELENEOUS

# PORT: frame.c bellFrame
@pce function bellFrame(fr::FrameObj, volume::PceInt)::status
    return bellDisplay(fr.display, volume)
end

# PORT: frame.c gapColourFrame
"""
What is visible between the windows is the `tile <-gap_colour` of the root tile and around
them its `tile <-border_colour`. The border is `tile <-border_root` wide; see
innerAreaFrame().
"""
@pce function gapColourFrame(fr::FrameObj)::Colour
    t = getTileFrame(fr)

    t !== nothing && return t.gap_colour

    return newObject(GD.ClassColour, CtoName("ui_tile_gap"))
end

# PORT: frame.c borderColourFrame
@pce function borderColourFrame(fr::FrameObj)::Colour
    t = getTileFrame(fr)

    t !== nothing && return t.border_colour

    return newObject(GD.ClassColour, CtoName("ui_tile_border"))
end

# PORT: frame.c innerAreaFrame
"The area inside the border around the root tile, in the coordinates of the frame. Fails if there is no tile."
@pce function innerAreaFrame(
    fr::FrameObj, x::Ref{Int}, y::Ref{Int}, w::Ref{Int}, h::Ref{Int}
)::Bool
    t = getTileFrame(fr)

    t === nothing && return false

    b = valInt(t.border_root)
    x[] = valInt(t.area.x) + b
    y[] = valInt(t.area.y) + b
    w[] = valInt(t.area.w) - 2 * b
    h[] = valInt(t.area.h) - 2 * b

    return w[] > 0 && h[] > 0
end

# PORT: frame.c getTileFrame
@pce function getTileFrame(fr::FrameObj)::Union{Nothing, TileObj}
    if notNil(fr.members.head)
        sw = PceWindow(getHeadChain(fr.members))

        return getRootTile(sw.tile)
    end

    return nothing
end

# PORT: frame.c labelFrame
@pce function labelFrame(fr::FrameObj, label::Name)::status
    @assign fr label label
    ws_created_frame(fr) && sdl_send(fr, NAME_SdlSetLabel, false)

    return SUCCEED
end

# PORT: frame.c SdlSetLabelFrame
@pce function SdlSetLabelFrame(fr::FrameObj)::status
    ws_set_label_frame(fr)

    return SUCCEED
end

# PORT: frame.c appendFrame
@pce function appendFrame(fr::FrameObj, sw::PceWindow)::status
    manager = tileManagerWindow(sw)

    if manager !== nothing && manager != instance(fr)
        sendPCE(manager, NAME_detachWindow, sw) # take it from its old owner
    end

    return frameWindow(sw, fr)
end

# ->attach_window and ->detach_window are the frame's half of the protocol that makes
# `window ->below' and friends work regardless of who manages a tile hierarchy. See tile
# <-manager and relateWindow(). The other implementation is class tab_frame in
# library(tab_frame).

# PORT: frame.c attachWindowFrame
@pce function attachWindowFrame(fr::FrameObj, sw::PceWindow)::status
    return frameWindow(sw, fr)
end

# PORT: frame.c detachWindowFrame
@pce function detachWindowFrame(fr::FrameObj, sw::PceWindow)::status
    # A window that carries scrollbars or a label is a member of mine through its decorator,
    # and is displayed on that decorator. Letting go of it must take the decorator out of
    # whatever holds it, and must not take the window out of its own decorator.
    while notNil(sw.decoration)
        sw = sw.decoration
    end

    DeviceGraphical(sw, NIL)

    createdWindow(sw) && sw.frame == fr && return sendPCE(fr, NAME_delete, sw)

    return SUCCEED
end

# PORT: frame.c getMembersFrame
@pce function getMembersFrame(fr::FrameObj)::Chain
    rval::Chain = answerObject(GD.ClassChain)
    local cell

    @for_cell cell fr.members begin
        if instanceOfObject(cell.value, GD.ClassWindowDecorator)
            wd = WindowDecorator(cell.value)
            appendChain(rval, wd.window)
        else
            appendChain(rval, cell.value)
        end
    end

    return rval
end

# PORT: frame.c AppendFrame
@pce function AppendFrame(fr::FrameObj, sw::PceWindow)::status
    appendChain(fr.members, sw)

    notNil(sw.tile) && setManagerTile(sw.tile, fr) # see tile <-manager

    if createdFrame(fr)
        @TRY sendPCE(sw, NAME_create)

        if getClassVariableValueObject(fr, NAME_fitAfterAppend) == ON
            sendPCE(fr, NAME_fit)
        else
            sendPCE(fr, NAME_resize)
        end

        isOpenFrameStatus(fr.status) && sendPCE(sw, NAME_displayed, ON)
    end

    return SUCCEED
end

# PORT: frame.c DeleteFrame
@pce function DeleteFrame(fr::FrameObj, sw::PceWindow)::status
    if instanceOfObject(sw.device, GD.ClassWindowDecorator)
        return DeleteFrame(fr, PceWindow(sw.device))
    end

    sw.frame != fr && return errorPce(fr, NAME_noMember, sw)

    addCodeReference(fr)
    # ->uncreate while sw is still a member: ws_created_window() needs the frame to release
    # the window
    createdFrame(fr) && sendPCE(sw, NAME_uncreate)
    deleteChain(fr.members, sw)
    @assign sw frame NIL                   # may kill the frame

    if !isFreedObj(fr) && createdFrame(fr)
        unrelateTile(sw.tile)
        if getClassVariableValueObject(fr, NAME_fitAfterAppend) == ON
            sendPCE(fr, NAME_fit)
        else
            sendPCE(fr, NAME_resize)
        end
    end
    if notNil(sw.tile) && managerTile(sw.tile) == instance(fr)
        root = getRootTile(sw.tile)
        @assign root manager NIL
    end
    delCodeReference(fr)

    return SUCCEED
end

# PORT: frame.c deleteFrame
@pce function deleteFrame(fr::FrameObj, sw::PceWindow)::status
    return DeleteFrame(fr, sw)
end

# PORT: frame.c getMemberFrame
@pce function getMemberFrame(fr::FrameObj, name::Name)::Union{Nothing, PceWindow}
    local cell

    @for_cell cell fr.members begin
        w = getUserWindow(cell.value)

        w.name == name && return w
    end

    return nothing
end

# PORT: frame.c getFrameFrame
@pce function getFrameFrame(fr::FrameObj)::FrameObj
    return fr
end

# PORT: frame.c getPointerWindowFrame
@pce function getPointerWindowFrame(fr::FrameObj)::Union{Nothing, PceWindow}
    local cell

    @for_cell cell fr.members begin
        sw = PceWindow(cell.value)

        if instanceOfObject(sw, GD.ClassWindowDecorator)
            dw = WindowDecorator(sw)

            sw = dw.window
            sw.has_pointer == ON && return sw
        end
        sw.has_pointer == ON && return sw
    end

    return nothing
end

# PORT: frame.c applicationFrame
@pce function applicationFrame(fr::FrameObj, app::Application)::status
    if fr.application != app
        if notNil(app)
            return sendPCE(app, NAME_append, fr)
        elseif notNil(fr.application)
            return sendPCE(fr.application, NAME_delete, fr)
        end
    end

    return SUCCEED
end

# EVENT HANDLING

# PORT: frame.c focusFollowsMouseFrame
"""
Does this frame move the keyboard focus to the window under the pointer? If not (the
default), only ->keyboard_focus, i.e., normally a click in a window, moves the focus.
"""
@pce function focusFollowsMouseFrame(fr::FrameObj)::Bool
    return getClassVariableValueObject(fr, NAME_focusFollowsMouse) == ON
end

# PORT: frame.c keyboardFocusFrame
@pce function keyboardFocusFrame(fr::FrameObj, sw::PceWindow)::status
    if instanceOfObject(sw, GD.ClassWindowDecorator)
        dw = WindowDecorator(sw)

        sw = dw.window
    end

    if getHyperedObject(fr, NAME_keyboardFocus, DEFAULT) != instance(sw)
        freeHypersObject(fr, NAME_keyboardFocus, DEFAULT)
        if instanceOfObject(sw, GD.ClassWindow)
            newObject(GD.ClassHyper, fr, sw, NAME_keyboardFocus, NAME_KeyboardFocus)
        end
    end

    # A click that lands here says the window system gave us the keyboard, whatever we last
    # heard. FOCUS_GAINED is not sent again to a window that already had the focus, so a
    # frame that came to believe it has none stays that way -- and then a click moves the
    # focus between its panes without activating any of them.
    if fr.input_focus != ON && ws_frame_has_input_focus(fr)
        sendPCE(fr, NAME_inputFocus, ON)
    end

    if fr.input_focus == ON
        iw = instanceOfObject(sw, GD.ClassWindow) ? sw : getPointerWindowFrame(fr)

        iw !== nothing && sendPCE(fr, NAME_inputWindow, iw)
    end

    return SUCCEED
end

# PORT: frame.c getKeyboardFocusFrame
"""
Find the window for redirecting keyboard strokes. If there is an explicit focus, this is
easy. Otherwise, use the window that holds the input focus, the window that has a
keyboard-focus or the window that has a focus (in this order).

Consulting <-input_window before scanning the members is what keeps a frame with multiple
windows consistent: ->input_window is set when the pointer enters a window (see
postEventWindow()) and is what draws the active caret. Without it, a frame with e.g. two
terminals sends the keys to the first member that has a keyboard focus, regardless of the
window the user selected.
"""
@pce function getKeyboardFocusFrame(fr::FrameObj)::Union{Nothing, PceWindow}
    local cell

    sw = getHyperedObject(fr, NAME_keyboardFocus, DEFAULT)
    sw !== nothing && return PceWindow(sw)

    sw = getHyperedObject(fr, NAME_inputWindow, DEFAULT)
    if sw !== nothing
        instanceOfObject(sw, GD.ClassWindowDecorator) && return WindowDecorator(sw).window

        return PceWindow(sw)
    end

    if getSizeChain(fr.members) == ONE
        sw = getHeadChain(fr.members)

        instanceOfObject(sw, GD.ClassWindowDecorator) && return WindowDecorator(sw).window
    end

    @for_cell cell fr.members begin
        sw2 = PceWindow(cell.value)

        if instanceOfObject(sw2, GD.ClassWindowDecorator)
            dw = WindowDecorator(sw2)

            sw2 = dw.window
        end
        (notNil(sw2.focus) || notNil(sw2.keyboard_focus)) && return sw2
    end

    return sw
end

# PORT: frame.c releaseFocusFrame
"""
->release_focus: window

Let go of a window that is leaving me. A window can change frame without ever changing its
`frame` slot: a pane lives on a device -- see class tab_frame -- so its <-frame is whatever
frame the device tree it hangs in ends up in, and dragging it into another window's tab is
enough to change that.

Two things then have to be undone here, or the window is lost to both frames. I would go on
naming it my keyboard focus, so keys typed in me are forwarded to a window that is somewhere
else. And it would keep the ->input_focus it had: that is edge triggered, so a window still
holding `@on` is never armed again.
"""
@pce function releaseFocusFrame(fr::FrameObj, sw::PceWindow)::status
    if instanceOfObject(sw, GD.ClassWindowDecorator)
        dw = WindowDecorator(sw)

        sw = dw.window
    end
    instanceOfObject(sw, GD.ClassWindow) || return SUCCEED

    if getHyperedObject(fr, NAME_keyboardFocus, DEFAULT) == instance(sw)
        freeHypersObject(fr, NAME_keyboardFocus, DEFAULT)
    end
    if getHyperedObject(fr, NAME_inputWindow, DEFAULT) == instance(sw)
        freeHypersObject(fr, NAME_inputWindow, DEFAULT)
    end

    sendPCE(sw, NAME_inputFocus, OFF)

    return SUCCEED
end

# PORT: frame.c inputWindowFrame
@pce function inputWindowFrame(fr::FrameObj, iw::PceWindow)::status
    ow = getHyperedObject(fr, NAME_inputWindow, DEFAULT)

    if ow == instance(iw)                  # no change; do not duplicate
        fr.input_focus == ON && notNil(iw) && sendPCE(iw, NAME_inputFocus, ON)
        return SUCCEED
    end

    if ow !== nothing
        sendPCE(ow, NAME_inputFocus, OFF)
        freeHypersObject(fr, NAME_inputWindow, DEFAULT)
    end

    if fr.input_focus == ON && notNil(iw)
        newObject(GD.ClassHyper, fr, iw, NAME_inputWindow)
        sendPCE(iw, NAME_inputFocus, ON)
    end

    return SUCCEED
end

# PORT: frame.c inputFocusFrame
@pce function inputFocusFrame(fr::FrameObj, val::BoolObj)::status
    @DEBUG NAME_keyboard Cprintf(
        "inputFocusFrame(%s, %s->%s)\n", pp(fr), pp(fr.input_focus), pp(val)
    )

    if fr.input_focus != val
        @assign fr input_focus val

        if val == ON
            iw = getKeyboardFocusFrame(fr)
            iw !== nothing && inputWindowFrame(fr, iw)

            forwardFocusDisplayManager(fr)
        else
            local cell
            ow = getHyperedObject(fr, NAME_inputWindow, DEFAULT)

            # The window holding the focus need not be a member of mine. A pane lives on a
            # device somewhere in my tree (see class pane_frame), and the branch above did
            # not find it by scanning members either: it asked <-keyboard_focus. Scanning
            # members here therefore misses it, and the pane goes on claiming the keyboard
            # while the window system has given it to another window. The hyper is left in
            # place: it is how I find the pane again when the focus comes back (see
            # getKeyboardFocusFrame()).
            ow !== nothing && sendPCE(ow, NAME_inputFocus, OFF)

            @for_cell cell fr.members begin
                sendPCE(cell.value, NAME_inputFocus, OFF)
            end
        end
    end

    return SUCCEED
end

# PORT: frame.c redrawFrame
@pce function redrawFrame(fr::FrameObj, a::Area)::status
    return SUCCEED
end

# SUBTILE LAYOUT

# PORT: frame.c updateTileAdjustersFrame
"""
This used to update small adjuster widgets. Now it merely establishes the can_resize
attribute of all subtiles.
"""
@pce function updateTileAdjustersFrame(fr::FrameObj, t::TileObj)::status
    if isDefault(t)
        root = getTileFrame(fr)
        root === nothing && return SUCCEED # no tiles, nothing to do
        t = root
    end

    if notNil(t)
        notNil(t.super) && getCanResizeTile(t)

        if notNil(t.members)
            local cell

            @for_cell cell t.members begin
                updateTileAdjustersFrame(fr, cell.value)
            end
        end
    end

    return SUCCEED
end

# MODAL

# PORT: frame.c blockedByModalFrame
@pce function blockedByModalFrame(fr::Union{Nothing, FrameObj})::Union{Nothing, FrameObj}
    local cell

    fr === nothing && return nothing

    if notNil(fr.application)
        @for_cell cell fr.application.modal begin
            fr2 = FrameObj(cell.value)

            fr == fr2 && break
            isOpenFrameStatus(fr2.status) && return fr2
        end
    end

    if notNil(fr.transients)
        @for_cell cell fr.transients begin
            fr2 = FrameObj(cell.value)

            @DEBUG NAME_transient Cprintf(
                "blockedByModalFrame(%s) checking %s\n", pp(fr), pp(fr2)
            )

            if fr2.modal == NAME_transient && isOpenFrameStatus(fr2.status)
                @DEBUG NAME_transient Cprintf("\tBlocked on %s\n", pp(fr2))
                return fr2
            end
        end
    end

    return nothing
end

# FOCUS ORDER

# PORT: frame.c getNextFocusFrame
"""
<-next_focus: which frame is to be offered the keyboard when `fr` gives it up? The most
recently used other frame of the same application: `pane_frame ->input_focus' keeps
<-application's members in that order by sending `application ->first' every time a frame is
activated. A frame that belongs to no application falls back on the frames of its display,
where the order says nothing, but where there is normally only one candidate anyway.

Only a toplevel qualifies. A transient hands the keyboard back to the owner it declared (see
focus_successor() in sdlframe.c), and a popup must never hold it at all.

This answers a question; it does not move the focus. It is used where a platform leaves the
question unanswered; see ws_pass_on_input_focus() in sdlframe.c.
"""
@pce function getNextFocusFrame(fr::FrameObj)::Union{Nothing, FrameObj}
    candidates::Chain = NIL
    local cell

    if notNil(fr.application)
        candidates = fr.application.members
    elseif notNil(fr.display)
        candidates = fr.display.frames
    end

    isNil(candidates) && return nothing

    @for_cell cell candidates begin
        fr2 = FrameObj(cell.value)

        if fr2 != fr && fr2.kind == NAME_toplevel && isOpenFrameStatus(fr2.status)
            return fr2
        end
    end

    return nothing
end

# PORT: frame.c tileResizeEvent
@pce function tileResizeEvent(ev::EventObj)::status
    if ev.window == ev.frame
        if ev.id == NAME_locMove || ev.id == NAME_msLeftDown
            tile = getTileFrame(ev.frame)

            if tile !== nothing
                pt = Point(tempObject(GD.ClassPoint, ev.x, ev.y))
                sub_ = getSubTileToResizeTile(tile, pt)

                considerPreserveObject(pt)
                if sub_ !== nothing
                    if S_frame.hresize === nothing
                        S_frame.hresize = getClassVariableValueObject(
                            ev.frame, NAME_horizontalResizeCursor
                        )
                    end
                    if S_frame.vresize === nothing
                        S_frame.vresize = getClassVariableValueObject(
                            ev.frame, NAME_verticalResizeCursor
                        )
                    end

                    if sub_.super.orientation == NAME_vertical
                        S_frame.cursor = S_frame.vresize
                    else
                        S_frame.cursor = S_frame.hresize
                    end

                    ws_frame_cursor(ev.frame, S_frame.cursor)
                    if ev.id == NAME_msLeftDown
                        @DEBUG NAME_tile Cprintf("Start resizing %s\n", pp(sub_))
                        S_frame.resizingTile = sub_
                    end
                    @DEBUG NAME_tile Cprintf(
                        "Resize for %s (%s) at %d,%d; cursor = %s\n",
                        pp(sub_), pp(sub_.super.orientation),
                        valInt(sub_.area.x), valInt(sub_.area.y),
                        pp(S_frame.cursor)
                    )
                    return SUCCEED
                end
            end
        elseif notNil(S_frame.resizingTile) &&
            (ev.id == NAME_msLeftDrag || ev.id == NAME_msLeftUp)
            sub_ = S_frame.resizingTile

            if sub_.super.orientation == NAME_vertical
                h = valFloor(ev.y) - valInt(sub_.area.y)
                sendPCE(sub_, NAME_height, toInt(h))
            else
                w = valFloor(ev.x) - valInt(sub_.area.x)
                sendPCE(sub_, NAME_width, toInt(w))
            end

            if ev.id == NAME_msLeftUp
                rebalanceTile(getRootTile(sub_)) # keep the new proportions when the frame is resized
                S_frame.resizingTile = NIL
            end
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: frame.c postEventFrame
@pce function postEventFrame(fr::FrameObj, ev::EventObj)::status
    return qadSendv(fr, NAME_event, 1, PceAny[ev])
end

# PORT: frame.c frame_menu_bar as frame_menu_bar_frame
"""
The first menu_bar drawn by xpce in a window of `fr`, also looking in the windows displayed
inside its windows.
"""
@pce function frame_menu_bar_frame(fr::FrameObj)::Union{Nothing, MenuBar}
    agenda::Chain = answerObject(GD.ClassChain)
    found::Union{Nothing, MenuBar} = nothing
    local cell

    @for_cell cell fr.members begin
        appendChain(agenda, cell.value)
    end

    while found === nothing
        dev = getDeleteHeadChain(agenda)
        dev === nothing && break

        @for_cell cell Device(dev).graphicals begin
            gr = Graphical(cell.value)

            if instanceOfObject(gr, GD.ClassMenuBar)
                mb = MenuBar(gr)

                if gr.displayed == ON && mb.active == ON && !ws_has_native_menubar(mb)
                    found = mb
                    break
                end
            elseif instanceOfObject(gr, GD.ClassDevice)
                appendChain(agenda, gr)
            end
        end
    end

    doneObject(agenda)

    return found
end

# PORT: frame.c menuBarKeyFrame
"""
The key that opens the menu bar, F10 by default, is handled before the window with the
keyboard focus sees it, as Gnome does. The class variable frame.menu_bar_key changes it;
@nil disables it, e.g. for a terminal whose programs use F10. Next, ->shortcut gets the key;
it fails by default, and a subclass uses it e.g. to switch tabs. Called by eventFrame() and
eventWindow().
"""
@pce function menuBarKeyFrame(fr::FrameObj, ev::EventObj)::status
    key = getClassVariableValueObject(fr, NAME_menuBarKey)

    modifiers = BUTTON_control | BUTTON_meta | BUTTON_gui | BUTTON_shift
    if key !== nothing && ev.id == key && valInt(ev.buttons) & modifiers == 0
        mb = frame_menu_bar_frame(fr)
        mb !== nothing && return sendPCE(mb, NAME_key, CtoName("<f10>"))
    end

    sendPCE(fr, NAME_shortcut, ev) && return SUCCEED

    return FAIL
end

# PORT: frame.c shortcutFrame
@pce function shortcutFrame(fr::FrameObj, ev::EventObj)::status
    return FAIL
end

# PORT: frame.c frame_keyboard_event
"""
Keyboard events that the frame handles before the window with the keyboard focus: those for
a window of the frame that holds a pointer grab, i.e., that operates a popup, and the menu
bar key.
"""
@pce function frame_keyboard_event(fr::FrameObj, ev::EventObj, rc::Ref{Bool})::Bool
    gw = ws_grabbing_window()

    if gw !== nothing && !isFreedObj(gw) && instanceOfObject(gw, GD.ClassWindow) &&
        notNil(PceWindow(gw).focus) && getFrameWindow(gw, OFF) == fr
        rc[] = postNamedEvent(ev, Graphical(gw), DEFAULT, NAME_postEvent)
        return true
    end

    if menuBarKeyFrame(fr, ev)
        rc[] = SUCCEED
        return true
    end

    return false
end

# PORT: frame.c eventFrame
@pce function eventFrame(fr::FrameObj, ev::EventObj)::status
    local bfr::Union{Nothing, FrameObj}

    if isAEvent(ev, NAME_keyboard)
        bfr = blockedByModalFrame(fr)
        bfr !== nothing && @goto blocked

        rc = Ref(false)
        frame_keyboard_event(fr, ev, rc) && return rc[]

        sw = getKeyboardFocusFrame(fr)
        if sw !== nothing
            @DEBUG NAME_keyboard Cprintf(
                "%s: forward %s to focussed %s\n", pp(fr), pp(ev.id), pp(sw)
            )
            return postNamedEvent(ev, Graphical(sw), DEFAULT, NAME_postEvent)
        end

        return sendPCE(fr, NAME_typed, ev)
    end

    if ev.id == NAME_keyUp                 # to the focus, as the key-down
        if blockedByModalFrame(fr) === nothing
            sw = getKeyboardFocusFrame(fr)
            if sw !== nothing
                return postNamedEvent(ev, Graphical(sw), DEFAULT, NAME_postEvent)
            end
        end
        return FAIL
    end

    tileResizeEvent(ev)

    if isDownEvent(ev)
        bfr = blockedByModalFrame(fr)
        bfr !== nothing && @goto blocked
    end

    return FAIL

    @label blocked
    @DEBUG NAME_modal Cprintf(
        "%s: forwarding %s to modal frame %s\n", pp(fr), pp(ev), pp(bfr)
    )
    sendPCE(bfr, NAME_expose)
    sendPCE(bfr, NAME_event, ev)
    return FAIL
end

# PORT: frame.c cursorFrame
@pce function cursorFrame(fr::FrameObj, cursor::CursorObj)::status
    ws_frame_cursor(fr, cursor)

    return SUCCEED
end

# PORT: frame.c modalFrame
@pce function modalFrame(fr::FrameObj, how::Name)::status
    @assign fr modal how

    if notNil(fr.application) &&
        memberChain(fr.application.modal, fr) &&
        how != NAME_application
        deleteChain(fr.application.modal, fr)
    else
        if how == NAME_application && notNil(fr.application)
            sendPCE(fr.application, NAME_modal, fr)
        end
    end

    return SUCCEED
end

# PORT: frame.c typedFrame
@pce function typedFrame(fr::FrameObj, id::PceAny)::status
    @for_chain fr.members sw begin
        sendPCE(sw, NAME_typed, id) && return SUCCEED
    end

    return FAIL
end

# FRAME KINDS

# PORT: frame.c kindFrame
@pce function kindFrame(fr::FrameObj, kind::Name)::status
    if fr.kind != kind
        createdFrame(fr) && return errorPce(fr, NAME_noChangeAfterOpen)

        if kind == NAME_transient
            @assign fr can_resize OFF
        end

        @assign fr kind kind
    end

    return SUCCEED
end

# PORT: frame.c transientForFrame
@pce function transientForFrame(fr::FrameObj, fr2::FrameObj)::status
    if fr.transient_for != fr2
        createdFrame(fr) || kindFrame(fr, NAME_transient)

        if notNil(fr.transient_for) && notNil(fr.transient_for.transients)
            sendPCE(fr.transient_for, NAME_detachTransient, fr)
        end

        @assign fr transient_for fr2
        notNil(fr2) && sendPCE(fr2, NAME_attachTransient, fr)
    end

    return SUCCEED
end

# PORT: frame.c attachTransientFrame
@pce function attachTransientFrame(fr::FrameObj, tr::FrameObj)::status
    if isNil(fr.transients)
        @assign fr transients newObject(GD.ClassChain, tr)
    else
        addChain(fr.transients, tr)
    end

    return SUCCEED
end

# PORT: frame.c detachTransientFrame
@pce function detachTransientFrame(fr::FrameObj, tr::FrameObj)::status
    notNil(fr.transients) && return deleteChain(fr.transients, tr)

    return FAIL
end

# PORT: frame.c informTransientsFramev
@pce function informTransientsFramev(
    fr::FrameObj, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    if notNil(fr.transients)
        @for_chain fr.transients sfr sendv(sfr, selector, argc, argv)
    end

    return SUCCEED
end

# CATCH-ALL

# PORT: frame.c getCatchAllFramev
@pce function getCatchAllFramev(fr::FrameObj, name::Name)::PceAny
    base = getDeleteSuffixName(name, NAME_Member)
    base !== nothing && return getMemberFrame(fr, base)

    errorPce(fr, NAME_noBehaviour, CtoName("<-"), name)
    return nothing
end

# VISUAL

# PORT: frame.c reportFrame
@pce function reportFrame(
    fr::FrameObj, kind::Name, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    av = Vector{PceAny}(undef, argc + 2)

    av[1] = kind
    av[2] = fmt
    copyArgs(argc, argv, @view av[3:end])

    reporter = getv(fr, NAME_reportTo, 0, PceAny[])
    if reporter !== nothing && reporter != instance(fr.display)
        return sendv(reporter, NAME_report, argc + 2, av)
    end

    @for_chain fr.members window begin
        rv = getValueVar(GD.REPORTEE)
        if !(notNil(rv) && memberChain(rv, window)) &&
            sendv(window, NAME_report, argc + 2, av)
            return SUCCEED
        end
    end

    if notNil(fr.transient_for) && sendv(fr.transient_for, NAME_report, argc + 2, av)
        return SUCCEED
    end

    return reportVisual(fr, kind, fmt, argc, argv)
end

# PORT: frame.c getContainedInFrame
@pce function getContainedInFrame(fr::FrameObj)::DisplayObj
    return fr.display
end

# PORT: frame.c getContainsFrame
@pce function getContainsFrame(fr::FrameObj)::Chain
    return fr.members
end

# SDL FILE DIALOGUE

# PORT: frame.c MAX_FILE_PATTERNS
const MAX_FILE_PATTERNS = 25

"SDL3's struct of that name: a pattern as `pl;prolog` and what the dialog calls it."
mutable struct SDL_DialogFileFilter
    name::String
    pattern::String
end

"The words of that struct, as C has them. They point into the strings, which the context keeps."
struct SDL_DialogFileFilter_C
    name::Cstring
    pattern::Cstring
end
SDL_DialogFileFilter_C(f::SDL_DialogFileFilter) =
    SDL_DialogFileFilter_C(
        Base.unsafe_convert(Cstring, f.name), Base.unsafe_convert(Cstring, f.pattern)
    )

# PORT: frame.c open_file_context
mutable struct open_file_context <: WsStruct
    frame::FrameObj
    filters::Vector{SDL_DialogFileFilter}  # MAX_FILE_PATTERNS of them
    nfilters::Int
    allow_many::Bool
end
function open_file_context(frame::FrameObj, allow_many::Bool)
    filters = [SDL_DialogFileFilter("", "") for _ in 1:MAX_FILE_PATTERNS]
    return open_file_context(frame, filters, 0, allow_many)
end

# PORT: frame.c getFileFilters
@pce function getFileFilters(from::PceAny, ctx::open_file_context)::status
    ctx.nfilters = 0
    if instanceOfObject(from, GD.ClassChain)
        local cell

        @for_cell cell Chain(from) begin
            if instanceOfObject(cell.value, GD.ClassTuple)
                t = PceTuple(cell.value)

                if ctx.nfilters == MAX_FILE_PATTERNS
                    return errorPce(from, NAME_tooManyFilters)
                end

                if instanceOfObject(t.first, GD.ClassCharArray)
                    ctx.filters[ctx.nfilters + 1].name = charArrayToUTF8(t.first)

                    if instanceOfObject(t.second, GD.ClassCharArray)
                        ctx.filters[ctx.nfilters + 1].pattern = charArrayToUTF8(t.second)
                    elseif instanceOfObject(t.second, GD.ClassChain)
                        s = StringObj(tempObject(GD.ClassString))
                        local ext

                        @for_cell ext Chain(t.second) begin
                            if instanceOfObject(ext.value, GD.ClassCharArray)
                                if s.data.s_size != 0
                                    sep = CtoScratchCharArray(";")

                                    str_insert_string(s, DEFAULT, sep.data)
                                    doneScratchCharArray(sep)
                                end
                                str_insert_string(s, DEFAULT, CharArray(ext.value).data)
                            else
                                considerPreserveObject(s)
                                return errorPce(
                                    ext.value, NAME_unexpectedType, GD.TypeCharArray
                                )
                            end
                        end
                        patterns = StringToName(s.data)
                        ctx.filters[ctx.nfilters + 1].pattern = nameToUTF8(patterns)
                        considerPreserveObject(s)
                    else
                        return errorPce(
                            cell.value, NAME_unexpectedType, CtoType("char_array|chain")
                        )
                    end
                    ctx.nfilters += 1
                else
                    return errorPce(t.first, NAME_unexpectedType, GD.TypeCharArray)
                end
            else
                return errorPce(cell.value, NAME_unexpectedType, CtoType("tuple"))
            end
        end

        return SUCCEED
    elseif isDefault(from)
        return SUCCEED
    else
        return FAIL                        # should not happen
    end
end

# PORT: frame.c utf8_to_canonical_file
@pce function utf8_to_canonical_file(in_::String)::Union{Nothing, Name}
    @static if Sys.iswindows()             # O_XOS
        file = _xos_canonical_filename(in_)

        file !== nothing && return UTF8ToName(file)
        return nothing
    else
        return UTF8ToName(in_)
    end
end

# PORT: frame.c open_file_callback
"""
`filelist` is `nothing` for C's NULL and else the names without the NULL at the end. SDL calls the method below, which has C's
arguments.
"""
@pce function open_file_callback(
    udata::open_file_context, filelist::Union{Nothing, Vector{String}}, filter::Int
)::Nothing
    ctx = udata
    fr = ctx.frame

    if filelist === nothing
        err = unsafe_string(SDL_GetError())
        @static if Sys.iswindows()
            # SDL 3.4 introduced IFileDialog (modern Windows file dialog). When it fails
            # before showing (e.g., unable to set up COM), SDL calls this callback with NULL
            # and then falls back to the legacy GetOpenFileName/GetSaveFileName dialog,
            # which calls this callback a second time with the actual result. The pre-Show
            # failure is identified by the "dialogg: " prefix (a typo present in SDL 3.4.x).
            # Ignore it to let the fallback dialog's callback come through. The caller is
            # still blocked in getWaitConfirmFrame() so ctx remains valid.
            startswith(err, "dialogg:") && return nothing # wait for legacy dialog callback
        end
        @assign fr return_value CtoString(err) # error
    elseif isempty(filelist) || isempty(filelist[1]) # SDL 3.2 zenity: cancel is [""]
        @assign fr return_value OFF        # cancelled
    elseif !ctx.allow_many
        fn = utf8_to_canonical_file(filelist[1])

        if fn !== nothing
            @assign fr return_value fn
        else
            @assign fr return_value CtoString("File name too long")
        end
    else
        ch::Chain = newObject(GD.ClassChain)

        for file in filelist
            fn = utf8_to_canonical_file(file)

            if fn !== nothing
                appendChain(ch, fn)
            else
                @assign fr return_value CtoString("File name too long")
                sdl_alert()
                return nothing
            end
        end
        @assign fr return_value ch
    end
    sdl_alert()
end

function open_file_callback(
    udata::Ptr{Cvoid}, filelist::Ptr{Cstring}, filter::Cint
)::Nothing
    files = nothing
    if filelist != C_NULL
        files = String[]
        while (file = unsafe_load(filelist, length(files) + 1)) != C_NULL
            push!(files, unsafe_string(file))
        end
    end
    return open_file_callback(record_of(udata)::open_file_context, files, Int(filter))
end
"`open_file_callback` as SDL takes it."
c_open_file_callback()::Ptr{Cvoid} =
    @cfunction(open_file_callback, Cvoid, (Ptr{Cvoid}, Ptr{Cstring}, Cint))

# PORT: frame.c getOpenFileFrame
@pce function getOpenFileFrame(
    fr::FrameObj, filters::Chain, default_location::CharArray, allow_many::BoolObj
)::PceAny
    wsf = sdl_frame(fr, false)

    if wsf !== nothing && wsf.ws_window != C_NULL
        ctx = open_file_context(fr, allow_many == ON)

        getFileFilters(filters, ctx) || return nothing

        def::Union{Nothing, String} = nothing
        if notDefault(default_location)
            @static if Sys.iswindows()     # O_XOS
                def = _xos_os_filename(charArrayToUTF8(default_location))
                def === nothing && return nothing
            else
                def = charArrayToUTF8(default_location)
            end
        end

        c_filters = [SDL_DialogFileFilter_C(flt) for flt in ctx.filters[1:ctx.nfilters]]
        rval = GC.@preserve ctx c_filters try
            SDL_ShowOpenFileDialog(
                c_open_file_callback(), record_pointer(ctx),
                wsf.ws_window,
                ctx.nfilters > 0 ? pointer(c_filters) : C_NULL, ctx.nfilters,
                something(def, C_NULL),
                allow_many == ON
            )

            getWaitConfirmFrame(fr)
        finally
            forget_record(ctx)
        end

        (rval === nothing || rval == OFF) && return nothing
        if instanceOfObject(rval, GD.ClassString)
            errorPce(fr, NAME_SDLFileDialog, rval)
            return nothing
        end
        return rval
    end
    return nothing                         # error?
end

# PORT: frame.c getOpenDirectoryFrame
"Use the dialog of the desktop to ask for a directory."
@pce function getOpenDirectoryFrame(fr::FrameObj, default_location::CharArray)::PceAny
    wsf = sdl_frame(fr, false)

    if wsf !== nothing && wsf.ws_window != C_NULL
        ctx = open_file_context(fr, false)

        rval = try
            SDL_ShowOpenFolderDialog(
                c_open_file_callback(), record_pointer(ctx),
                wsf.ws_window,
                if isDefault(default_location)
                    C_NULL
                else
                    charArrayToUTF8(default_location)
                end,
                false
            )

            getWaitConfirmFrame(fr)
        finally
            forget_record(ctx)
        end

        (rval === nothing || rval == OFF) && return nothing
        if instanceOfObject(rval, GD.ClassString)
            errorPce(fr, NAME_SDLFileDialog, rval)
            return nothing
        end
        return rval
    end
    return nothing
end

# PORT: frame.c getSaveFileFrame
@pce function getSaveFileFrame(
    fr::FrameObj, filters::Chain, default_location::CharArray
)::PceAny
    wsf = sdl_frame(fr, false)

    if wsf !== nothing && wsf.ws_window != C_NULL
        ctx = open_file_context(fr, false)

        getFileFilters(filters, ctx) || return nothing

        c_filters = [SDL_DialogFileFilter_C(flt) for flt in ctx.filters[1:ctx.nfilters]]
        rval = GC.@preserve ctx c_filters try
            SDL_ShowSaveFileDialog(
                c_open_file_callback(), record_pointer(ctx),
                wsf.ws_window,
                ctx.nfilters > 0 ? pointer(c_filters) : C_NULL, ctx.nfilters,
                isDefault(default_location) ? C_NULL : charArrayToUTF8(default_location)
            )

            getWaitConfirmFrame(fr)
        finally
            forget_record(ctx)
        end

        (rval === nothing || rval == OFF) && return nothing
        if instanceOfObject(rval, GD.ClassString)
            errorPce(fr, NAME_SDLFileDialog, rval)
            return nothing
        end
        return rval
    end
    return nothing                         # error?
end

# CLASS DECLARATION

# Type declarations

# PORT: frame.c T_openCentered as T_openCentered_frame
const T_openCentered_frame = ["center=[point|frame]", "display=[display]", "grab=[bool]"]

# PORT: frame.c T_busyCursor as T_busyCursor_frame
const T_busyCursor_frame = ["cursor=[cursor]*", "block_input=[bool]"]

# PORT: frame.c T_initialise as T_initialise_frame
const T_initialise_frame = [
    "label=[name]", "kind=[{toplevel,transient,popup}]", "display=[display]",
    "application=[application]"
]

# PORT: frame.c T_open as T_open_frame
const T_open_frame = ["position=[point]", "display=[display]", "grab=[bool]"]

# PORT: frame.c T_wmProtocol as T_wmProtocol_frame
const T_wmProtocol_frame = ["protocol=name", "action=code"]

# PORT: frame.c T_convertOldSlot as T_convertOldSlot_frame
const T_convertOldSlot_frame = ["slot=name", "value=any"]

# PORT: frame.c T_set as T_set_frame
const T_set_frame = [
    "x=[int]", "y=[int]", "width=[int]", "height=[int]", "display=[display]"
]

# PORT: frame.c T_center as T_center_frame
const T_center_frame = ["center=[point]", "display=[display]"]

# PORT: frame.c T_geometry as T_geometry_frame
const T_geometry_frame = ["geometry=name", "display=[display]"]

# PORT: frame.c T_openFile as T_openFile_frame
const T_openFile_frame = ["filters=[chain]", "default=[char_array]", "allow_many=[bool]"]

# PORT: frame.c T_saveFile as T_saveFile_frame
const T_saveFile_frame = ["filters=[chain]", "default=[char_array]"]

# Instance Variables

# PORT: frame.c var_frame
const var_frame = vardecl[
    IV(NAME_name, "name", IV_BOTH, NAME_name, "Name of the frame"),
    IV(NAME_label, "name", IV_GET, NAME_label, "Label of the frame"),
    SV(
        NAME_application, "application*", IV_GET | IV_STORE, applicationFrame,
        NAME_organisation, "Application the frame belongs too"
    ),
    IV(NAME_display, "display", IV_BOTH, NAME_organisation, "Display the frame resides on"),
    SV(
        NAME_area, "area", IV_GET | IV_STORE, areaFrame,
        NAME_area, "Area of the opened frame on the display"
    ),
    IV(NAME_geometry, "name*", IV_NONE, NAME_area, "X11-style geometry specification"),
    IV(
        NAME_placed, "bool", IV_GET,
        NAME_area, "If @on, desired position is set explicitly"
    ),
    IV(NAME_members, "chain", IV_NONE, NAME_organisation, "Windows in the frame"),
    SV(
        NAME_kind, "{toplevel,transient,popup}", IV_GET | IV_STORE, kindFrame,
        NAME_appearance, "Tool, support or popup"
    ),
    SV(
        NAME_transientFor, "frame*", IV_GET | IV_STORE, transientForFrame,
        NAME_transient, "Frame I'm transient for (i.e. support for)"
    ),
    IV(
        NAME_transients, "chain*", IV_GET,
        NAME_transient, "Back pointer for transient frames"
    ),
    SV(
        NAME_modal, "{application,transient}*", IV_GET | IV_STORE, modalFrame,
        NAME_modal, "Operate as modal window"
    ),
    IV(NAME_returnValue, "unchecked", IV_NONE, NAME_modal, "Bin for value of ->return"),
    SV(
        NAME_inputFocus, "bool", IV_GET | IV_STORE, inputFocusFrame,
        NAME_event, "Frame has focus for keyboard events"
    ),
    IV(NAME_sensitive, "bool", IV_BOTH, NAME_event, "@on: window accepts user input"),
    IV(
        NAME_status, "{unlinking,unmapped,hidden,iconic,window,full_screen}", IV_GET,
        NAME_visibility, "Current visibility of the frame"
    ),
    IV(NAME_canDelete, "bool", IV_BOTH, NAME_permission, "Frame can be deleted by user"),
    IV(NAME_canResize, "bool", IV_BOTH, NAME_permission, "Frame can be resized by user"),
    IV(
        NAME_confirmDone, "bool", IV_BOTH,
        NAME_permission, "Ask confirmation on user-delete"
    ),
    IV(
        NAME_keepAlive, "bool", IV_SEND,
        NAME_organisation, "@on: application must not end while I am visible"
    ),
    IV(NAME_fitting, "bool", IV_BOTH, NAME_internal, "We are running ->fit"),
    IV(NAME_wmProtocols, "sheet", IV_GET, NAME_windowManager, "Protocol-name --> message"),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_windowSystem, "Window-System reference")
]

# PORT: frame.c T_sdlTestEvent as T_sdlTestEvent_frame
const T_sdlTestEvent_frame = ["type=name", "fields=sheet"]

# Send Methods

# PORT: frame.c send_frame
const send_frame = senddecl[
    SM(
        NAME_convertOldSlot, 2, T_convertOldSlot_frame, convertOldSlotFrame,
        DEFAULT, "Convert old `show' slot"
    ),
    SM(
        NAME_initialise, 4, T_initialise_frame, initialiseFrame,
        DEFAULT, "Create from label, kind and display"
    ),
    SM(
        NAME_display, 1, "display", displayFrame,
        NAME_organisation, "The display of the frame has changed"
    ),
    SM(NAME_reset, 0, nothing, resetFrame, DEFAULT, "Remove ->busy_cursor"),
    SM(
        NAME_unlink, 0, nothing, unlinkFrame,
        DEFAULT, "Destroy windows and the related window-system window"
    ),
    SM(
        NAME_status, 1, "{unmapped,hidden,iconic,window,full_screen,open}", statusFrame,
        DEFAULT, "Current visibility of the frame"
    ),
    SM(
        NAME_shortcut, 1, "event", shortcutFrame,
        NAME_accelerator, "Handle a key before the window with the focus"
    ),
    SM(
        NAME_typed, 1, "event|event_id", typedFrame,
        NAME_accelerator, "Dispatch over available windows"
    ),
    SM(
        NAME_showLabel, 1, "show=bool", showLabelFrame,
        NAME_appearance, "If @off, sets <->kind to `transient'"
    ),
    SM(
        NAME_center, 2, T_center_frame, centerFrame,
        NAME_area, "Move the frame to make point its center"
    ),
    SM(NAME_height, 1, "height=int", heightFrame, NAME_area, "Set height of frame"),
    SM(
        NAME_move, 1, "position=point", positionFrame,
        NAME_area, "Move the frame on the display"
    ),
    SM(
        NAME_position, 1, "position=point", positionFrame,
        NAME_area, "Move the frame on the display"
    ),
    SM(NAME_set, 5, T_set_frame, setFrame, NAME_area, "Set XYWH of frame on display"),
    SM(
        NAME_SdlSet, 5, T_set_frame, SdlSetFrame,
        NAME_area, "Update open frame position and size"
    ),
    SM(NAME_size, 1, "size=size", sizeFrame, NAME_area, "Resize the frame"),
    SM(NAME_width, 1, "width=int", widthFrame, NAME_area, "Set width of frame"),
    SM(NAME_x, 1, "x=int", xFrame, NAME_area, "Set X-coordinate of frame"),
    SM(NAME_y, 1, "y=int", yFrame, NAME_area, "Set Y-coordinate of frame"),
    SM(
        NAME_geometry, 2, T_geometry_frame, geometryFrame,
        NAME_area, "X11-style geometry specification"
    ),
    SM(
        NAME_busyCursor, 2, T_busyCursor_frame, busyCursorFrame,
        NAME_event, "Define (temporary) cursor for all windows in the frame"
    ),
    SM(
        NAME_inputWindow, 1, "window", inputWindowFrame,
        NAME_focus, "Input is directed to this window"
    ),
    SM(
        NAME_releaseFocus, 1, "window", releaseFocusFrame,
        NAME_event, "Let go of a window that is leaving me"
    ),
    SM(
        NAME_keyboardFocus, 1, "[window]*", keyboardFocusFrame,
        NAME_focus, "Redirect (default) keyboard input here"
    ),
    SM(NAME_closed, 1, "open=bool", closedFrame, NAME_icon, "Open/iconify frame"),
    SM(NAME_label, 1, "label=name", labelFrame, NAME_label, "Set label of the frame"),
    SM(
        NAME_SdlSetLabel, 0, nothing, SdlSetLabelFrame,
        NAME_thread, "Update the label of an open frame"
    ),
    SM(
        NAME_fit, 0, nothing, fitFrame,
        NAME_layout, "Recompute windows and resize the frame"
    ),
    SM(
        NAME_resize, 0, nothing, resizeFrame,
        NAME_layout, "Recompute layout of sub-windows"
    ),
    SM(NAME_return, 1, "unchecked", returnFrame, NAME_modal, "Return after a <-confirm"),
    SM(
        NAME_create, 0, nothing, createFrame,
        NAME_open, "Establish window-system counterpart"
    ),
    SM(
        NAME_Create, 0, nothing, createFrame,
        NAME_open, "Establish window-system counterpart (internal)"
    ),
    SM(NAME_mapped, 1, "bool", mappedFrame, NAME_open, "Inform transients using ->show"),
    SM(NAME_open, 3, T_open_frame, openFrame, NAME_open, "->create and map on the display"),
    SM(
        NAME_openCentered, 3, T_openCentered_frame, openCenteredFrame,
        NAME_open, "Open centered around point"
    ),
    SM(
        NAME_uncreate, 0, nothing, uncreateFrame,
        NAME_open, "Destroy window-system counterpart"
    ),
    SM(NAME_wait, 0, nothing, waitFrame, NAME_open, "Wait till <-status is `open'"),
    SM(
        NAME_SdlWait, 0, nothing, SdlWaitFrame,
        NAME_open, "SDL main thread helper for frame->wait"
    ),
    SM(
        NAME_SdlWaitConfirm, 0, nothing, SdlWaitConfirmFrame,
        NAME_open, "SDL main thread helper for frame<-confirm"
    ),
    SM(
        NAME_append, 1, "subwindow=window", appendFrame,
        NAME_organisation, "Append a window to the frame"
    ),
    SM(
        NAME_attachWindow, 1, "window", attachWindowFrame,
        NAME_tile, "Take a window into my tile hierarchy"
    ),
    SM(
        NAME_detachWindow, 1, "window", detachWindowFrame,
        NAME_tile, "Release a window from my tile hierarchy"
    ),
    SM(
        NAME_delete, 1, "member:window", deleteFrame,
        NAME_organisation, "Delete window from the frame"
    ),
    SM(NAME_bell, 1, "volume=[int]", bellFrame, NAME_report, "Ring the bell on display"),
    SM(
        NAME_report, 3, T_report, reportFrame,
        NAME_report, "Report message (send to <-members)"
    ),
    SM(
        NAME_expose, 0, nothing, exposeFrame,
        NAME_stacking, "Put frame above all others on the display"
    ),
    SM(
        NAME_SdlExpose, 0, nothing, SdlExposeFrame,
        NAME_stacking, "SDL Thread support message"
    ),
    SM(
        NAME_exposed, 0, nothing, exposedFrame,
        NAME_stacking, "Inform transient windows to expose"
    ),
    SM(
        NAME_hidden, 0, nothing, hiddenFrame,
        NAME_stacking, "Inform transient windows to hide"
    ),
    SM(
        NAME_show, 1, "show=bool", showFrame,
        NAME_visibility, "(Un)show the frame on the display"
    ),
    SM(
        NAME_deleteWmProtocol, 1, "protocol=name", deleteWmProtocolFrame,
        NAME_windowManager, "Delete window manager protocol"
    ),
    SM(
        NAME_doneMessage, 1, "action=code", doneMessageFrame,
        NAME_windowManager, "Trap window manager WM_DELETE_WINDOW"
    ),
    SM(
        NAME_saveMessage, 1, "action=code", saveMessageFrame,
        NAME_windowManager, "Trap window manager WM_SAVE_YOURSELF"
    ),
    SM(
        NAME_wmDelete, 0, nothing, wmDeleteFrame,
        NAME_windowManager, "Default handling for WM_DELETE_WINDOW"
    ),
    SM(
        NAME_wmProtocol, 2, T_wmProtocol_frame, wmProtocolFrame,
        NAME_windowManager, "Register window manager protocol"
    ),
    SM(NAME_event, 1, "event", eventFrame, NAME_event, "Handle event on frame-background"),
    SM(
        NAME_postEvent, 1, "event", postEventFrame,
        NAME_event, "Handle keyboard event on frame-background (fail)"
    ),
    SM(
        NAME_cursor, 1, "[cursor]", cursorFrame,
        NAME_event, "Define the cursor for the frame-background"
    ),
    SM(
        NAME_redraw, 1, "[area]", redrawFrame,
        NAME_redraw, "Redraw subwindow adjust buttons"
    ),
    SM(
        NAME_updateTileAdjusters, 1, "[tile]", updateTileAdjustersFrame,
        NAME_tile, "Update display and location of tile-adjusters"
    ),
    SM(
        NAME_sdlTestEvent, 2, T_sdlTestEvent_frame, @later(ws_test_event),
        NAME_test, "Process an SDL event built from the sheet (testing)"
    ),
    SM(
        NAME_attachTransient, 1, "frame", attachTransientFrame,
        NAME_transient, "A frame is attached as a transient for me"
    ),
    SM(
        NAME_detachTransient, 1, "frame", detachTransientFrame,
        NAME_transient, "A frame is detached as a transient for me"
    )
]

# Get Methods

# PORT: frame.c get_frame
const get_frame = getdecl[
    GM(
        NAME_containedIn, 0, "display", nothing, getContainedInFrame,
        DEFAULT, "Display that contains me"
    ),
    GM(
        NAME_contains, 0, "chain", nothing, getContainsFrame,
        DEFAULT, "Chain with windows contained"
    ),
    GM(NAME_convert, 1, "frame", "window", getConvertFrame, DEFAULT, "Frame of the window"),
    GM(
        NAME_geometry, 0, "name", nothing, getGeometryFrame,
        NAME_area, "X-geometry specification"
    ),
    GM(
        NAME_position, 0, "point", nothing, getPositionFrame,
        NAME_area, "Position on the display"
    ),
    GM(NAME_size, 0, "size", nothing, getSizeFrame, NAME_area, "Size on the display"),
    GM(
        NAME_keepAlive, 0, "bool", nothing, getKeepAliveFrame,
        NAME_organisation, "@on if the application must not end while I am visible"
    ),
    GM(
        NAME_image, 0, "image", nothing, getImageFrame,
        NAME_conversion, "Image with the pixels of the frame"
    ),
    GM(
        NAME_sdlTestImage, 0, "image", nothing, getSdlTestImageFrame,
        NAME_test, "Image of what the renderer draws (testing)"
    ),
    GM(
        NAME_keyboardFocus, 0, "window", nothing, getKeyboardFocusFrame,
        NAME_focus, "Window for default keyboard input"
    ),
    GM(
        NAME_nextFocus, 0, "frame", nothing, getNextFocusFrame,
        NAME_focus, "Frame to be offered the keyboard when I give it up"
    ),
    GM(
        NAME_closed, 0, "bool", nothing, getClosedFrame,
        NAME_icon, "Open (@off) or iconic (@on)"
    ),
    GM(
        NAME_tile, 0, "tile", nothing, getTileFrame,
        NAME_layout, "Find tile managing object"
    ),
    GM(
        NAME_confirm, 2, "return_value=any", T_open_frame, getConfirmFrame,
        NAME_modal, "Start sub-eventloop until ->return"
    ),
    GM(
        NAME_confirmCentered, 3, "return_value=any", T_openCentered_frame,
        getConfirmCenteredFrame,
        NAME_modal, "As <-confirm, but centered around point"
    ),
    GM(
        NAME_catchAll, 1, "window", "window_name=name", getCatchAllFramev,
        NAME_organisation, "Get named window"
    ),
    GM(NAME_frame, 0, "frame", nothing, getFrameFrame, NAME_organisation, "Returns itself"),
    GM(
        NAME_member, 1, "window", "name", getMemberFrame,
        NAME_organisation, "Find member window by name"
    ),
    GM(
        NAME_members, 0, "chain", nothing, getMembersFrame,
        NAME_organisation, "New chain holding all member windows"
    ),
    GM(
        NAME_show, 0, "bool", nothing, getShowFrame,
        NAME_visibility, "@on iff <-status = open; @off otherwise"
    ),
    GM(
        NAME_openFile, 3, "name|chain", T_openFile_frame, getOpenFileFrame,
        NAME_dialog, "Use OS dialog to prompt for a file for reading"
    ),
    GM(
        NAME_saveFile, 2, "name", T_saveFile_frame, getSaveFileFrame,
        NAME_dialog, "Use OS dialog to prompt for a file for writing"
    ),
    GM(
        NAME_openDirectory, 1, "name", "default=[char_array]", getOpenDirectoryFrame,
        NAME_dialog, "Use OS dialog to prompt for a directory"
    )
]

# Resources

# PORT: frame.c rc_frame
const rc_frame = classvardecl[
    RC(
        NAME_menuBarKey, "name*", "f10",
        "Key that opens the first menu of the menu_bar (@nil: none)"
    ),
    # SYNC 11.0.4: 1c31d9584
    RC(
        NAME_busyCursor, "cursor*", "wait",
        "Default cursor displayed by ->busy_cursor"
    ),
    RC(NAME_confirmDone, "bool", "@off", "Show confirmer on `Delete'"),
    RC(NAME_keepAlive, "bool", "@off", "Keep the application alive while visible"),
    RC(NAME_geometry, "name*", "@nil", "Position/size of the frame"),
    RC(NAME_iconLabel, "name*", "@nil", "Label displayed in the icon"),
    RC(NAME_canResize, "bool", "@on", "Window can be resized by user"),
    RC(
        NAME_horizontalResizeCursor, "cursor", "ew_resize",
        "Cursor for horizontally resizing tile"
    ),
    RC(
        NAME_verticalResizeCursor, "cursor", "ns_resize",
        "Cursor for vertically resizing tile"
    ),
    RC(
        NAME_fitAfterAppend, "bool", "@off",
        "Automatically ->fit the frame after a subwindow was added"
    ),
    RC(
        NAME_focusFollowsMouse, "bool", "@off",
        "Move the keyboard focus to the window under the pointer"
    ),
    RC(NAME_decorateTransient, "bool", "@on", "Decorate transient windows (if possible)")
]

# Class Declaration

# PORT: frame.c frame_termnames
const frame_termnames = [NAME_label, NAME_kind, NAME_display]

# PORT: frame.c frame_decls
const frame_decls = ClassDecl(
    var_frame, send_frame, get_frame, rc_frame, 3, frame_termnames
)


# PORT: frame.c makeClassFrame
@pce function makeClassFrame(class::Class)::status
    declareClass(class, frame_decls)
    setLoadStoreFunctionClass(class, SendFunc(loadFrame), SendFunc(storeFrame))

    S_frame.ConstantNotReturned = globalObject(
        NAME_NotReturned, GD.ClassConstant,
        NAME_NotReturned,
        CtoString("Used for `frame <-confirm'")
    )

    return SUCCEED
end
