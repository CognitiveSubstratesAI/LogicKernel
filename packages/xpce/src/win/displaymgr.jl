# UPSTREAM: swipl-devel packages/xpce/src/win/displaymgr.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The static variable `dm` of TheDisplayManager()."
mutable struct displaymgr_state
    dm::Union{Nothing, DisplayManager}
end
const S_displaymgr = displaymgr_state(nothing)

# PORT: displaymgr.c initialiseDisplayManager
@pce function initialiseDisplayManager(dm::DisplayManager)::status
    @assign dm members newObject(GD.ClassChain)
    @assign dm focus_message NIL
    @assign dm system_colours_message NIL
    @assign dm inspect_handlers newObject(GD.ClassChain)
    @assign dm audio_output DEFAULT

    obtainClassVariablesObject(dm)
    protectObject(dm)

    return SUCCEED
end

# PORT: displaymgr.c forwardFocusDisplayManager
"""
Called from inputFocusFrame() when a frame gains keyboard focus. Forwards the frame to
<-focus_message so tools (e.g. the symbol picker) can track the active window without
polling.
"""
@pce function forwardFocusDisplayManager(focus::PceAny)::status
    dm = TheDisplayManager()

    if dm !== nothing && notNil(dm.focus_message)
        forwardCodev(dm.focus_message, 1, PceAny[focus])
    end

    return SUCCEED
end

# PORT: displaymgr.c appendDisplayManager
@pce function appendDisplayManager(dm::DisplayManager, d::DisplayObj)::status
    return appendChain(dm.members, d)
end

# PORT: displaymgr.c inspectHandlerDisplayManager
"""
The inspect handlers are shared by all displays: the chain is also <-inspect_handlers of
each display, so handlers added through any display or through @display apply to all of
them.
"""
@pce function inspectHandlerDisplayManager(dm::DisplayManager, h::Handler)::status
    return addChain(dm.inspect_handlers, h)
end

# PORT: displaymgr.c busyCursorDisplayManager
@pce function busyCursorDisplayManager(
    dm::DisplayManager, c::CursorObj, block::BoolObj
)::status
    local cell

    @for_cell cell dm.members begin
        busyCursorDisplay(cell.value, c, block)
    end

    return SUCCEED
end

# PORT: displaymgr.c getFramesDisplayManager
@pce function getFramesDisplayManager(dm::DisplayManager)::Chain
    frames::Chain = answerObject(GD.ClassChain)
    local dcell, fcell

    @for_cell dcell dm.members begin
        d = DisplayObj(dcell.value)

        @for_cell fcell d.frames begin
            appendChain(frames, fcell.value)
        end
    end

    return frames
end

# PORT: displaymgr.c getMemberDisplayManager
@pce function getMemberDisplayManager(
    dm::DisplayManager, name::PceAny
)::Union{Nothing, DisplayObj}
    local cell

    @for_cell cell dm.members begin
        d = DisplayObj(cell.value)

        (EQ(d.name, name) || EQ(d.number, name)) && return d
    end

    return nothing
end

# PORT: displaymgr.c deleteDisplayManager
@pce function deleteDisplayManager(dm::DisplayManager, d::DisplayObj)::status
    return deleteChain(dm.members, d)
end

# PORT: displaymgr.c getPrimaryDisplayManager
"""
A removed (hotplug) display stays a member while it has frames, and the last display is kept
as a parking place for the frames until a display is added. Removed displays are only used
if there is no other display, so there is always a display, but never a stale one if there
is a live display.
"""
@pce function getPrimaryDisplayManager(dm::DisplayManager)::Union{Nothing, DisplayObj}
    live::Union{Nothing, DisplayObj} = nothing
    local cell

    @for_cell cell dm.members begin
        dsp = DisplayObj(cell.value)

        isOn(dsp.removed) && continue
        isOn(dsp.primary) && return dsp
        live === nothing && (live = dsp)
    end
    live !== nothing && return live

    return getHeadChain(dm.members)
end

# PORT: displaymgr.c getCurrentDisplayManager
@pce function getCurrentDisplayManager(dm::DisplayManager)::Union{Nothing, DisplayObj}
    dsp = ws_last_display_from_event()

    dsp !== nothing && isOff(DisplayObj(dsp).removed) && return dsp

    return getPrimaryDisplayManager(dm)
end

# PORT: displaymgr.c CurrentDisplay
@pce function CurrentDisplay(obj::PceAny)::Union{Nothing, DisplayObj}
    instanceOfObject(obj, GD.ClassDisplay) && return obj
    if instanceOfObject(obj, GD.ClassGraphical)
        dsp = getDisplayGraphical(obj)
        dsp !== nothing && return dsp
    end

    return getCurrentDisplayManager(TheDisplayManager())
end

# PORT: displaymgr.c getWindowOfLastEventDisplayManager
@pce function getWindowOfLastEventDisplayManager(
    dm::DisplayManager
)::Union{Nothing, PceWindow}
    return WindowOfLastEvent()
end

# PORT: displaymgr.c eventQueuedDisplayManager
@pce function eventQueuedDisplayManager(dm::DisplayManager)::status
    local cell

    @for_cell cell dm.members begin
        ws_events_queued_display(cell.value) && return SUCCEED
    end

    return FAIL
end

# PORT: displaymgr.c TestBreakDraw
macro TestBreakDraw(dm)
    return quote
        if $(esc(dm)).test_queue == ON && eventQueuedDisplayManager($(esc(dm)))
            return FAIL
        end
    end
end

# PORT: displaymgr.c redrawDisplayManager
@pce function redrawDisplayManager(dm::DisplayManager)::status
    if isdefined(GD, :ChangedWindows) && !emptyChain(GD.ChangedWindows)
        last = WindowOfLastEvent()

        @TestBreakDraw dm
        last !== nothing && memberChain(GD.ChangedWindows, last) && pceRedrawWindow(last)

        while !emptyChain(GD.ChangedWindows)
            @TestBreakDraw dm
            @for_chain GD.ChangedWindows sw begin
                instanceOfObject(sw, GD.ClassWindowDecorator) || pceRedrawWindow(sw)
            end
            @TestBreakDraw dm
            @for_chain GD.ChangedWindows sw begin
                instanceOfObject(sw, GD.ClassWindowDecorator) && pceRedrawWindow(sw)
            end
        end
    end

    return SUCCEED
end

# Redraw all windows after colours changed their value in place, e.g., after changing the
# value of theme colours. Windows may be nested in other devices, e.g., the tabs of a
# tab_stack, so we walk all devices of each frame using an agenda.
#
# Some applications paint colours into images or compute colours from other colours. A frame
# or graphical whose class defines ->colours_changed is sent this message before it is
# redrawn, so it can update these. The built-in classes do not define it.

# PORT: displaymgr.c notify_colours_changed
@pce function notify_colours_changed(obj::PceAny)::Nothing
    if !isFreeingObj(obj) &&
        getSendMethodClass(classOfObject(obj), NAME_coloursChanged) !== nothing
        sendPCE(obj, NAME_coloursChanged)
    end
end

# PORT: displaymgr.c coloursChangedDisplayManager
@pce function coloursChangedDisplayManager(dm::DisplayManager)::status
    agenda::Chain = answerObject(GD.ClassChain)
    local dcell, fcell, cell

    @for_cell dcell dm.members begin
        d = DisplayObj(dcell.value)

        @for_cell fcell d.frames begin
            appendChain(agenda, fcell.value)
        end
    end

    while (obj = getDeleteHeadChain(agenda)) !== nothing
        notify_colours_changed(obj)
        isFreeingObj(obj) && continue

        if instanceOfObject(obj, GD.ClassFrame)
            @for_cell cell FrameObj(obj).members begin
                appendChain(agenda, cell.value)
            end
            continue
        end

        instanceOfObject(obj, GD.ClassWindow) && redrawWindow(obj, DEFAULT)
        if instanceOfObject(obj, GD.ClassDevice)
            @for_cell cell Device(obj).graphicals begin
                appendChain(agenda, cell.value)
            end
        end
    end
    doneObject(agenda)

    return SUCCEED
end

# PORT: displaymgr.c fontsChangedDisplayManager
"""
Fonts changed their size or family in place, e.g., after changing font.scale or
font.pango_families: reload them and recompute and redraw all windows. Everything that shows
text has to recompute its size, and dialogs and frames their layout. A frame or graphical
whose class defines ->fonts_changed is sent this message, so it can drop what it computed
from the font metrics. A graphical gets it after its contents were recomputed, just before
it is recomputed itself. As for ->colours_changed, we walk all devices of each frame using
an agenda.
"""
@pce function fontsChangedDisplayManager(dm::DisplayManager)::status
    agenda::Chain = answerObject(GD.ClassChain)
    graphicals::Chain = answerObject(GD.ClassChain)
    dialogs::Chain = answerObject(GD.ClassChain)
    frames::Chain = answerObject(GD.ClassChain)
    local dcell, fcell, cell

    reloadFonts()

    @for_cell dcell dm.members begin
        d = DisplayObj(dcell.value)

        @for_cell fcell d.frames begin
            appendChain(agenda, fcell.value)
            appendChain(frames, fcell.value)
        end
    end

    while (obj = getDeleteHeadChain(agenda)) !== nothing
        isFreeingObj(obj) && continue

        if instanceOfObject(obj, GD.ClassFrame)
            if getSendMethodClass(classOfObject(obj), NAME_fontsChanged) !== nothing
                sendPCE(obj, NAME_fontsChanged)
            end
            @for_cell cell FrameObj(obj).members begin
                appendChain(agenda, cell.value)
            end
            continue
        end

        if instanceOfObject(obj, GD.ClassGraphical)
            requestComputeGraphical(obj, DEFAULT)
            prependChain(graphicals, obj)  # contents before devices
        end
        instanceOfObject(obj, GD.ClassDialog) && appendChain(dialogs, obj)
        instanceOfObject(obj, GD.ClassWindow) && redrawWindow(obj, DEFAULT)
        if instanceOfObject(obj, GD.ClassDevice)
            @for_cell cell Device(obj).graphicals begin
                appendChain(agenda, cell.value)
            end
        end
    end

    # compute now, contents first, so the layout below uses the new sizes
    while (obj = getDeleteHeadChain(graphicals)) !== nothing
        isFreeingObj(obj) && continue
        if getSendMethodClass(classOfObject(obj), NAME_fontsChanged) !== nothing
            sendPCE(obj, NAME_fontsChanged)
        end
        ComputeGraphical(obj)
    end
    while (obj = getDeleteHeadChain(dialogs)) !== nothing
        isFreeingObj(obj) || sendPCE(obj, NAME_layout)
    end
    while (obj = getDeleteHeadChain(frames)) !== nothing
        !isFreeingObj(obj) && createdFrame(obj) && sendPCE(obj, NAME_resize)
    end

    doneObject(agenda)
    doneObject(graphicals)
    doneObject(dialogs)
    doneObject(frames)

    return SUCCEED
end

# PORT: displaymgr.c systemColoursChangedDisplayManager
"""
Called if the user changed the desktop settings: reload the system colours (sys_*, etc.),
make the theme colours follow them, send <-system_colours_message, which allows the
application to select another theme, and redraw all windows.
"""
@pce function systemColoursChangedDisplayManager(dm::DisplayManager)::status
    changed = ws_reload_system_colours()

    changed > 0 && invalidateThemeColours() # may be derived from system colours

    if notNil(dm.system_colours_message)
        forwardCodev(dm.system_colours_message, 0, PceAny[])
        changed += 1
    end
    changed > 0 && return coloursChangedDisplayManager(dm)

    return SUCCEED
end

# PORT: displaymgr.c RedrawDisplayManager
@pce function RedrawDisplayManager(dm::DisplayManager)::status
    return sendv(dm, NAME_redraw, 0, PceAny[])
end

# PORT: displaymgr.c dispatchDisplayManager
"""
Dispatch events, waiting at most `timeout` seconds for one. @nil waits forever and @default
is 0.25 seconds.
"""
@pce function dispatchDisplayManager(
    dm::DisplayManager, fd::Union{PceAny, IOSTREAM}, timeout::Num
)::status
    return ws_dispatch(fd, timeout)
end

# PORT: displaymgr.c dispatch_events
@pce function dispatch_events(fd::Union{PceAny, IOSTREAM}, timeout::Int)::status
    # timeout in ms
    return dispatchDisplayManager(TheDisplayManager(), fd, toNum(Float64(timeout) / 1000.0))
end

# VISUAL

# PORT: displaymgr.c getContainsDisplayManager
@pce function getContainsDisplayManager(dm::DisplayManager)::Chain
    return dm.members
end

# GLOBAL

# PORT: displaymgr.c TheDisplayManager
@pce function TheDisplayManager()::Union{Nothing, DisplayManager}
    S_displaymgr.dm === nothing && (S_displaymgr.dm = findGlobal(NAME_displayManager))

    return S_displaymgr.dm
end

# PORT: displaymgr.c hasVisibleFramesDisplayManager
@pce function hasVisibleFramesDisplayManager(
    dm::DisplayManager, keep_alive::BoolObj
)::status
    if notNil(dm.members)
        local cell

        @for_cell cell dm.members begin
            dsp = DisplayObj(cell.value)

            if !onFlag(dsp, F_FREED | F_FREEING)
                hasVisibleFramesDisplay(dsp, keep_alive) && return SUCCEED
            end
        end
    end

    return FAIL
end

# PORT: displaymgr.c getAudioOutputDisplayManager
"""
<-audio_output starts the audio subsystem the first time. From then on, SDL reports devices
that are added and removed, which update the slot (see sdl_audio_device_event()).
"""
@pce function getAudioOutputDisplayManager(dm::DisplayManager)::BoolObj
    if isDefault(dm.audio_output)
        @assign dm audio_output (ws_has_audio() ? ON : OFF)
    end

    return dm.audio_output
end

# CLASS DECLARATION

# Instance Variables

# PORT: displaymgr.c var_displayManager
const var_displayManager = vardecl[
    IV(NAME_members, "chain", IV_GET, NAME_display, "Available displays"),
    IV(NAME_testQueue, "bool", IV_BOTH, NAME_event, "Test queue in event-loop"),
    IV(
        NAME_focusMessage, "code*", IV_BOTH,
        NAME_event, "Sent with the frame that gained keyboard focus"
    ),
    IV(
        NAME_systemColoursMessage, "code*", IV_BOTH,
        NAME_colour, "Sent after reloading the system colours"
    ),
    IV(
        NAME_inspectHandlers, "chain", IV_GET,
        NAME_event, "Handlers to support inspector tools (all displays)"
    ),
    IV(
        NAME_audioOutput, "[bool]", IV_NONE,
        NAME_sound, "@on if there is a device to play sound on"
    )
]

# Type declarations

# PORT: displaymgr.c T_busyCursor as T_busyCursor_displaymgr
const T_busyCursor_displaymgr = ["cursor=[cursor]*", "block_input=[bool]"]

# Send Methods

# PORT: displaymgr.c send_displayManager
const send_displayManager = senddecl[
    SM(
        NAME_initialise, 0, nothing, initialiseDisplayManager,
        DEFAULT, "Create the display manager"
    ),
    SM(
        NAME_append, 1, "display", appendDisplayManager,
        NAME_display, "Attach a new display to the manager"
    ),
    SM(
        NAME_redraw, 0, nothing, redrawDisplayManager,
        NAME_event, "Flush all pending changes to the screen"
    ),
    SM(
        NAME_hasVisibleFrames, 1, "keep_alive=[bool]", hasVisibleFramesDisplayManager,
        NAME_organisation, "True if there is a visible (keep_alive) frame"
    ),
    SM(
        NAME_systemColoursChanged, 0, nothing, systemColoursChangedDisplayManager,
        NAME_colour, "Reload the system colours and redraw"
    ),
    SM(
        NAME_fontsChanged, 0, nothing, fontsChangedDisplayManager,
        NAME_font, "Reload fonts, recompute and redraw all windows"
    ),
    SM(
        NAME_coloursChanged, 0, nothing, coloursChangedDisplayManager,
        NAME_colour, "Tell frames and graphicals colours changed and redraw"
    ),
    SM(
        NAME_inspectHandler, 1, "handler", inspectHandlerDisplayManager,
        NAME_event, "Register handler for inspector tools"
    ),
    SM(
        NAME_busyCursor, 2, T_busyCursor_displaymgr, busyCursorDisplayManager,
        NAME_event, "Define (temporary) cursor for all frames on all displays"
    )
]

# Get Methods

# PORT: displaymgr.c get_displayManager
const get_displayManager = getdecl[
    GM(
        NAME_contains, 0, "chain", nothing, getContainsDisplayManager,
        DEFAULT, "Contained displays"
    ),
    GM(
        NAME_primary, 0, "display", nothing, getPrimaryDisplayManager,
        NAME_display, "Get the primary display"
    ),
    GM(
        NAME_current, 0, "display", nothing, getCurrentDisplayManager,
        NAME_current, "Get the current display"
    ),
    GM(
        NAME_member, 1, "display", "name|1..", getMemberDisplayManager,
        NAME_display, "Find display from name or number"
    ),
    GM(
        NAME_frames, 0, "chain", nothing, getFramesDisplayManager,
        NAME_organisation, "New chain with the frames of all displays"
    ),
    GM(
        NAME_windowOfLastEvent, 0, "window", nothing, getWindowOfLastEventDisplayManager,
        NAME_event, "Find window that received last event"
    ),
    GM(
        NAME_audioOutput, 0, "bool", nothing, getAudioOutputDisplayManager,
        NAME_sound, "@on if there is a device to play sound on"
    )
]

# Resources

# PORT: displaymgr.c rc_displayManager
const rc_displayManager = classvardecl[
    RC(NAME_testQueue, "bool", UXWIN("@off", "@on"), nothing)
]

# PORT: displaymgr.c displayManager_decls
const displayManager_decls = ClassDecl(
    var_displayManager, send_displayManager, get_displayManager, rc_displayManager,
    0, nothing
)


# PORT: displaymgr.c makeClassDisplayManager
@pce function makeClassDisplayManager(class::Class)::status
    declareClass(class, displayManager_decls)

    globalObject(NAME_displayManager, GD.ClassDisplayManager)
    GD.DispatchEvents = dispatch_events

    return SUCCEED
end
