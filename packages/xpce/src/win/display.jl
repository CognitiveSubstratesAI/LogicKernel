# UPSTREAM: swipl-devel packages/xpce/src/win/display.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Create a display.  The display is not yet opened.

# PORT: display.c initialiseDisplay
@pce function initialiseDisplay(d::DisplayObj, name::Name, a::Area)::status
    dm = TheDisplayManager()

    @assign d name name
    @assign d number DEFAULT
    @assign d primary DEFAULT
    @assign d area a
    @assign d removed OFF
    @assign d frames newObject(GD.ClassChain)
    @assign d inspect_handlers dm.inspect_handlers
    @assign d display_manager dm
    @assign d busy_locks ZERO
    @assign d bell_sound NIL
    obtainClassVariablesObject(d)

    appendDisplayManager(dm, d)

    return SUCCEED
end

# PORT: display.c getConvertDisplay
@pce function getConvertDisplay(class::Class, obj::PceAny)::Union{Nothing, DisplayObj}
    d = getMemberDisplayManager(TheDisplayManager(), obj)
    d !== nothing && return d

    isDefault(obj) && return CurrentDisplay(obj)

    instanceOfObject(obj, GD.ClassVisual) && return getPCE(obj, NAME_display)

    return nothing
end

# PORT: display.c unlinkDisplay
@pce function unlinkDisplay(d::DisplayObj)::status
    if notNil(d.display_manager)       # NIL if ->initialise failed
        deleteDisplayManager(d.display_manager, d)
    end
    ws_close_display(d)

    return SUCCEED
end

# PORT: display.c removedDisplay
"""
A hotplug display was removed.  Its frames move to the display the window system reports for them or else the
primary display.  If there is no other display, d stays as parking place for its frames, so there is always a
display.  ->removed is sent again to removed displays after a display is added and when the last frame leaves a
removed display.  Moving the last frame may re-enter this method and free d, hence the code reference.

A frame that is not yet created is normally not in d.frames, but it does refer to d, so d is not freed at once:
it is disconnected and freeing is left to the reference count.  Such a frame moves to a live display when it is
created.
"""
@pce function removedDisplay(d::DisplayObj)::status
    @assign d removed ON
    live = getPrimaryDisplayManager(d.display_manager)
    if live !== nothing && isOff(live.removed)
        addCodeReference(d)
        ws_rehome_frames_display(d, live)
        if !isFreedObj(d) && emptyChain(d.frames)           # SYNC: packages-xpce 5fb738c6a, after 11.1.3
            deleteDisplayManager(d.display_manager, d)
            ws_close_display(d)
        end
        if !isFreedObj(d)                                   # before dropping our reference
            freeableObj(d)
        end
        delCodeReference(d)
    end

    return SUCCEED
end

# PORT: display.c pollDimensionsDisplay
@pce function pollDimensionsDisplay(d::DisplayObj)::status
    return ws_poll_dimensions_display(d)
end

# PORT: display.c eventQueuedDisplay
@pce function eventQueuedDisplay(d::DisplayObj)::status
    RedrawDisplayManager(d.display_manager)

    return ws_events_queued_display(d)
end

# PORT: display.c dispatchDisplay
@pce function dispatchDisplay(d::DisplayObj)::status
    return dispatchDisplayManager(d.display_manager, DEFAULT, DEFAULT)
end

# PORT: display.c screenSaverDisplay
@pce function screenSaverDisplay(d::DisplayObj, val::BoolObj)::status
    if val == ON
        ws_activate_screen_saver(d)
    else
        ws_deactivate_screen_saver(d)
    end

    return SUCCEED
end

# PORT: display.c screenKeyboardDisplay
@pce function screenKeyboardDisplay(d::DisplayObj, mode::Name)::status
    if isDefault(mode)
        mode = NAME_auto
    end
    ws_set_screen_keyboard(d, mode)
    return SUCCEED
end

# PORT: display.c getHasScreenKeyboardSupportDisplay
@pce function getHasScreenKeyboardSupportDisplay(d::DisplayObj)::BoolObj
    return ws_has_screen_keyboard_support(d) ? ON : OFF
end

# PORT: display.c getScreenKeyboardShownDisplay
@pce function getScreenKeyboardShownDisplay(d::DisplayObj)::BoolObj
    return ws_screen_keyboard_shown(d) ? ON : OFF
end

# PORT: display.c getBellSoundDisplay
"""
The sound ->bell plays: the file of display.bell_sound or else a tone of display.bell_pitch and
display.bell_duration.  We keep the sound of a file in <-bell_sound, so we only load it again if the file
changes.  Making a tone is cheap.
"""
@pce function getBellSoundDisplay(d::DisplayObj)::Union{Nothing, Sound}
    file = getClassVariableValueObject(d, NAME_bellSound)
    s::PceAny = d.bell_sound

    if instanceOfObject(file, GD.ClassFile)
        if notNil(s) && Sound(s).file == file
            return s
        end
        s = newObject(GD.ClassSound, file)
        if s !== nothing
            @assign d bell_sound s
            return s
        end
    end

    pitch = getClassVariableValueObject(d, NAME_bellPitch)
    duration = getClassVariableValueObject(d, NAME_bellDuration)
    p = isInteger(pitch) ? valInt(pitch) : 440
    secs = isNum(duration) ? valNum(duration) : 0.2

    s = newObject(GD.ClassSound)
    s === nothing && return nothing
    @assign d bell_sound s
    sendPCE(s, NAME_tone, toInt(p), CtoReal(secs)) || return nothing

    return s
end

# PORT: display.c bellDisplay
@pce function bellDisplay(d::DisplayObj, vol::PceInt)::status
    if isDefault(vol)
        vol = getClassVariableValueObject(d, NAME_volume)
    end
    s = getBellSoundDisplay(d)
    s === nothing && return FAIL

    return sendPCE(s, NAME_play, toNum(valNum(vol) / 100.0))
end

# PORT: display.c getSizeDisplay
@pce function getSizeDisplay(d::DisplayObj)::Union{Nothing, Size}
    return getSizeArea(d.area)
end

# PORT: display.c getWidthDisplay
@pce function getWidthDisplay(d::DisplayObj)::PceInt
    return d.area.w
end

# PORT: display.c getHeightDisplay
@pce function getHeightDisplay(d::DisplayObj)::PceInt
    return d.area.h
end

# PORT: display.c getDepthDisplay
@pce function getDepthDisplay(d::DisplayObj)::PceInt
    return toInt(ws_depth_display(d))
end

# PORT: display.c getSystemThemeDisplay
@pce function getSystemThemeDisplay(d::DisplayObj)::Union{Nothing, Name}
    return ws_get_system_theme_display(d)
end

# PORT: display.c getThemeDisplay
@pce function getThemeDisplay(d::DisplayObj)::Union{Nothing, Name}
    theme = getClassVariableValueObject(d, NAME_theme)
    if theme !== nothing && notDefault(theme)
        return theme
    end

    return getSystemThemeDisplay(d)
end

# PORT: display.c hasVisibleFramesDisplay
@pce function hasVisibleFramesDisplay(d::DisplayObj, keep_alive::BoolObj)::status
    if notNil(d.frames)
        local cell

        @for_cell cell d.frames begin
            fr = FrameObj(cell.value)
            if !onFlag(fr, F_FREED | F_FREEING)
                if fr.status != NAME_unmapped && fr.status != NAME_hidden &&
                    (keep_alive != ON || getPCE(fr, NAME_keepAlive) == ON)
                    return SUCCEED
                end
            end
        end
    end

    return FAIL
end

# ── selection interface ─────────────────────────────────────────────────────────────────────────────────

# PORT: display.c getSelectionDisplay
@pce function getSelectionDisplay(
    d::DisplayObj, which::Name, target::Name, type::PceType
)::PceAny
    if isDefault(which)
        which = NAME_primary
    end
    if isDefault(target)
        target = NAME_text
    end
    if isDefault(type)
        type = nameToType(target == NAME_image ? NAME_image : NAME_string)
    end

    sel = ws_get_selection(d, which, target)
    sel !== nothing && return checkType(sel, type, NIL)

    return nothing
end

# ── simple selection interface ──────────────────────────────────────────────────────────────────────────

# PORT: display.c selectionDisplay
"Text may be put in the primary selection and the clipboard.  An image or graphical only in the clipboard."
@pce function selectionDisplay(d::DisplayObj, which::Name, data::PceAny)::status
    if isDefault(which)
        which = NAME_primary
    end

    instanceOfObject(data, GD.ClassCharArray) && return ws_selection_display(d, which, data)

    return ws_selection_object_display(d, which, data)
end

# PORT: display.c copyDisplay
@pce function copyDisplay(d::DisplayObj, data::PceAny)::status
    rc1 = FAIL

    if instanceOfObject(data, GD.ClassCharArray)
        rc1 = sendPCE(d, NAME_selection, NAME_primary, data)
    end
    rc2 = sendPCE(d, NAME_selection, NAME_clipboard, data)

    return rc1 || rc2
end

# PORT: display.c getPowerStateDisplay
@pce function getPowerStateDisplay(d::DisplayObj)::Name
    return ws_power_display(d, nothing, nothing)
end

# PORT: display.c getBatteryPercentDisplay
@pce function getBatteryPercentDisplay(d::DisplayObj)::PceInt
    pct = Ref{Int}()

    ws_power_display(d, nothing, pct)
    pct[] >= 0 && return toInt(pct[])

    return nothing
end

# PORT: display.c getBatterySecondsDisplay
@pce function getBatterySecondsDisplay(d::DisplayObj)::PceInt
    secs = Ref{Int}()

    ws_power_display(d, secs, nothing)
    secs[] >= 0 && return toInt(secs[])

    return nothing
end

# PORT: display.c getPreferredLocalesDisplay
@pce function getPreferredLocalesDisplay(d::DisplayObj)::Chain
    return ws_preferred_locales_display(d)
end

# PORT: display.c getSelectionTargetsDisplay
@pce function getSelectionTargetsDisplay(d::DisplayObj, which::Name)::Chain
    return ws_selection_targets_display(d, isDefault(which) ? NAME_clipboard : which)
end

# PORT: display.c getPasteDisplay
@pce function getPasteDisplay(d::DisplayObj, which::Name)::PceAny
    if isDefault(which)
        which = NAME_clipboard
    end

    return getSelectionDisplay(d, which, DEFAULT, DEFAULT)
end

# ── confirm, inform ─────────────────────────────────────────────────────────────────────────────────────

# PORT: display.c create_confirmer
@pce function create_confirmer(d::DisplayObj)::status
    getAttributeObject(d, NAME_confirmer) !== nothing && return SUCCEED

    p = newObject(GD.ClassWindow, DEFAULT, DEFAULT, d)
    p === nothing && return FAIL
    m = newObject(GD.ClassText, CtoName(""), NAME_center)
    m === nothing && return FAIL
    h = newObject(GD.ClassText, CtoName(""), NAME_center)
    h === nothing && return FAIL

    sendPCE(m, NAME_font, getClassVariableValueObject(d, NAME_labelFont))
    sendPCE(h, NAME_font, getClassVariableValueObject(d, NAME_valueFont))
    sendPCE(p, NAME_display, m)
    sendPCE(p, NAME_display, h)
    sendPCE(p, NAME_kind, NAME_popup)
    sendPCE(p, NAME_cursor, newObject(GD.ClassCursor, NAME_mouse))
    sendPCE(p, NAME_border, toInt(3))
    sendPCE(p, NAME_pen, toInt(3))
    sendPCE(p, NAME_create)
    sendPCE(getPCE(p, NAME_frame), NAME_border, ONE)

    sendPCE(
        p, NAME_recogniser,
        newObject(
            GD.ClassHandler, NAME_button,
            newObject(GD.ClassMessage, d, NAME_ConfirmPressed, Arg(1))
        )
    )

    attributeObject(d, NAME_SeenDown, OFF)
    attributeObject(d, NAME_confirmer, p)
    attributeObject(p, NAME_helpText, h)
    attributeObject(p, NAME_messageText, m)

    return SUCCEED
end

# PORT: display.c ConfirmPressedDisplay
@pce function ConfirmPressedDisplay(d::DisplayObj, ev::EventObj)::status
    if isDownEvent(ev)
        sendPCE(d, NAME_SeenDown, ON)
    elseif isUpEvent(ev)
        if getPCE(d, NAME_SeenDown) == ON
            code = getButtonEvent(ev)

            sendPCE(getPCE(d, NAME_confirmer), NAME_return, code)
        else
            sendPCE(getPCE(d, NAME_confirmer), NAME_grabPointer, OFF) # HACK
            sendPCE(getPCE(d, NAME_confirmer), NAME_grabPointer, ON)
        end
    end

    return SUCCEED
end

# PORT: display.c display_help
@pce function display_help(d::DisplayObj, hlp::StringObj, msg::Name)::PceAny
    create_confirmer(d)
    p = getAttributeObject(d, NAME_confirmer)
    p === nothing && return nothing
    hlp_ = getAttributeObject(p, NAME_helpText)
    hlp_ === nothing && return nothing
    msg_ = getAttributeObject(p, NAME_messageText)
    msg_ === nothing && return nothing
    hlp_text, msg_text = TextObj(hlp_), TextObj(msg_)

    sendPCE(hlp_text, NAME_string, hlp)
    sendPCE(msg_text, NAME_string, msg)
    sendPCE(p, NAME_compute)

    fw = max(valInt(hlp_text.area.w), valInt(msg_text.area.w)) + 40
    fh = valInt(hlp_text.area.h) + valInt(msg_text.area.h) + 50
    getSizeDisplay(d)                  # initialise size argument
    fx = div(valInt(d.area.w) - fw, 2)
    fy = div(valInt(d.area.h) - fh, 2)

    tx = div(fw - 12 - valInt(hlp_text.area.w), 2)
    sendPCE(hlp_text, NAME_set, toInt(tx), toInt(20), DEFAULT, DEFAULT)
    tx = div(fw - 12 - valInt(msg_text.area.w), 2)
    ty = valInt(hlp_text.area.h) + 30
    sendPCE(msg_text, NAME_set, toInt(tx), toInt(ty), DEFAULT, DEFAULT)

    sendPCE(getPCE(p, NAME_frame), NAME_set, toInt(fx), toInt(fy), toInt(fw), toInt(fh))

    sendPCE(d, NAME_SeenDown, OFF)
    sendPCE(p, NAME_show, ON)
    sendPCE(p, NAME_grabPointer, ON)
    rval = getPCE(p, NAME_confirm, DEFAULT, ON)
    sendPCE(p, NAME_grabPointer, OFF)
    sendPCE(p, NAME_show, OFF)

    return rval
end

# PORT: display.c confirmDisplay
@pce function confirmDisplay(
    d::DisplayObj, client::PceAny, title::CharArray, fmt::CharArray, argc::Int,
    argv::AbstractVector{PceAny}
)::status
    av = Vector{PceAny}(undef, argc + 1)

    av[1] = fmt
    for i in 0:(argc - 1)
        av[i + 2] = argv[i + 1]
    end

    message = answerObjectv(GD.ClassString, argc + 1, av)
    message === nothing && return FAIL

    rc = ws_message_box(client, title, message, MBX_CONFIRM)
    if rc == MBX_OK
        return SUCCEED
    elseif rc == MBX_CANCEL
        return FAIL
    else
        msg = CtoName("Press LEFT button to confirm, RIGHT button to cancel")
        button = display_help(d, message, msg)
        button === nothing && return FAIL
        doneObject(message)

        button == NAME_left && return SUCCEED
    end

    return FAIL
end

# PORT: display.c informDisplay
@pce function informDisplay(
    d::DisplayObj, client::PceAny, title::CharArray, fmt::CharArray, argc::Int,
    argv::AbstractVector{PceAny}
)::status
    av = Vector{PceAny}(undef, argc + 1)
    rc = SUCCEED

    av[1] = fmt
    for i in 0:(argc - 1)
        av[i + 2] = argv[i + 1]
    end

    message = answerObjectv(GD.ClassString, argc + 1, av)
    message === nothing && return FAIL

    if ws_message_box(client, title, message, MBX_INFORM) == MBX_NOTHANDLED
        msg = CtoName("Press any button to remove message")
        if display_help(d, message, msg) === nothing
            rc = FAIL
        end
    end
    doneObject(message)

    return rc
end

# PORT: display.c reportDisplay
@pce function reportDisplay(
    d::DisplayObj, kind::Name, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    rc = SUCCEED

    if kind == NAME_error || kind == NAME_inform
        av = Vector{PceAny}(undef, argc + 1)

        av[1] = isDefault(fmt) ? CtoName("") : fmt
        copyArgs(argc, argv, @view av[2:end])
        str = answerObjectv(GD.ClassString, argc + 1, av)
        str === nothing && return FAIL
        if kind == NAME_error
            alertReporteeVisual(d)
        end

        if ws_message_box(DEFAULT, DEFAULT, str, MBX_ERROR) == MBX_NOTHANDLED
            msg = CtoName("Press any button to remove message")
            if display_help(d, str, msg) === nothing
                rc = FAIL
            end
        end
        doneObject(str)
    elseif kind == NAME_warning
        alertReporteeVisual(d)
    end

    return rc
end

# ── busy ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: display.c busyCursorDisplay
@pce function busyCursorDisplay(d::PceAny, c::CursorObj, block_events::BoolObj)::status
    instanceOfObject(d, GD.ClassDisplay) || return SUCCEED
    d = DisplayObj(d)

    if notNil(c)
        @assign d busy_locks add(d.busy_locks, ONE)

        if d.busy_locks == ONE
            local cell

            @for_cell cell d.frames begin
                busyCursorFrame(cell.value, c, block_events)
            end
        end
    else
        @assign d busy_locks sub(d.busy_locks, ONE)

        if valInt(d.busy_locks) < 0
            @assign d busy_locks ZERO
        end

        if d.busy_locks == ZERO
            local cell2

            @for_cell cell2 d.frames begin
                busyCursorFrame(cell2.value, c, block_events)
            end
        end
    end

    return SUCCEED
end

# ── debugging ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: display.c inspectHandlerDisplay
@pce function inspectHandlerDisplay(d::DisplayObj, h::Handler)::status
    return addChain(d.inspect_handlers, h)
end

# PORT: display.c inspectDisplay
@pce function inspectDisplay(d::DisplayObj, gr::Graphical, ev::EventObj)::status
    @for_chain d.inspect_handlers h_ begin
        h = Handler(h_)
        if isAEvent(ev, h.event) && forwardReceiverCode(h.message, gr, gr, ev)
            @DEBUG NAME_inspect Cprintf("Inspect %s succeeded on %s\n", pp(ev.id), pp(h))
            return SUCCEED
        end
    end

    return FAIL
end

# ── visual ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: display.c getContainsDisplay
@pce function getContainsDisplay(d::DisplayObj)::Chain
    return d.frames
end

# PORT: display.c getContainedInDisplay
@pce function getContainedInDisplay(d::DisplayObj)::PceAny
    return d.display_manager
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────

# Type declarations

const T_initialise_display = ["name=name", "area=area"]
const T_busyCursor_display = ["cursor=[cursor]*", "block_input=[bool]"]
const T_inform_display = [
    "for=[visual]", "title=[char_array]", "message=char_array", "any ..."
]
const T_getSelection_display = ["which=[name]", "target=[name]", "type=[type]"]
const T_selection_display = ["which=[name]", "value=char_array|image|graphical"]

# Instance Variables

# PORT: display.c var_display
const var_display = vardecl[
    IV(
        NAME_name, "name", IV_BOTH,
        NAME_name, "Human name of the display"
    ),
    IV(
        NAME_number, "int", IV_GET,
        NAME_name, "Numeric identity for <-geometry"
    ),
    IV(
        NAME_primary, "bool", IV_BOTH,
        NAME_organisation, "@on if this is the primary display"
    ),
    IV(
        NAME_area, "area", IV_GET,
        NAME_dimension, "Area occupied by this display"
    ),
    IV(
        NAME_workArea, "area", IV_GET,
        NAME_dimension, "Area available for applications"
    ),
    IV(
        NAME_removed, "bool", IV_NONE,
        NAME_organisation, "Display is removed, but not yet empty"
    ),
    IV(
        NAME_frames, "chain", IV_GET,
        NAME_organisation, "Frames displayed on this display"
    ),
    IV(
        NAME_inspectHandlers, "chain", IV_GET,
        NAME_event, "Handlers for inspector tools (shared by all displays)"
    ),
    IV(
        NAME_foreground, "colour", IV_BOTH,
        NAME_appearance, "Windows default foreground colour"
    ),
    IV(
        NAME_background, "colour", IV_BOTH,
        NAME_appearance, "Windows default background colour"
    ),
    IV(
        NAME_displayManager, "display_manager", IV_GET,
        NAME_organisation, "The global display manager (@display_manager)"
    ),
    IV(
        NAME_busyLocks, "0..", IV_NONE,
        NAME_event, "Lock count for ->busy_cursor"
    ),
    IV(
        NAME_bellSound, "sound*", IV_NONE,
        NAME_report, "Sound of the last ->bell"
    ),
    IV(
        NAME_wsRef, "alien:WsRef", IV_NONE,
        NAME_windowSystem, "Window-System reference"
    )
]

# Send Methods

# PORT: display.c getCamerasDisplay
@pce function getCamerasDisplay(d::DisplayObj)::Union{Nothing, Chain}
    return ws_cameras()
end

# PORT: display.c getSoundFileExtensionsDisplay
@pce function getSoundFileExtensionsDisplay(d::DisplayObj)::Union{Nothing, Chain}
    return ws_sound_file_extensions()
end

# PORT: display.c getImageSaveFormatsDisplay
@pce function getImageSaveFormatsDisplay(d::DisplayObj)::Union{Nothing, Chain}
    return ws_image_save_formats()
end

# PORT: display.c getAnimationSaveFormatsDisplay
@pce function getAnimationSaveFormatsDisplay(d::DisplayObj)::Union{Nothing, Chain}
    return ws_animation_save_formats()
end

# PORT: display.c getVideoDecodersDisplay
@pce function getVideoDecodersDisplay(d::DisplayObj)::Union{Nothing, Chain}
    return ws_video_codecs(false)
end

# PORT: display.c getVideoEncodersDisplay
@pce function getVideoEncodersDisplay(d::DisplayObj)::Union{Nothing, Chain}
    return ws_video_codecs(true)
end

# PORT: display.c getVideoBackendDisplay
@pce function getVideoBackendDisplay(d::DisplayObj)::PceAny
    return ws_video_backend()
end

const T_sdlTestGamepad_display = [
    "action={attach,detach,button,axis}", "control=[name]", "value=[num]"
]

# PORT: display.c send_display
const send_display = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_display, initialiseDisplay,
        DEFAULT, "Create from name and area"
    ),
    SM(
        NAME_unlink, 0, nothing, unlinkDisplay,
        DEFAULT, "Remove from display_manager"
    ),
    SM(
        NAME_removed, 0, nothing, removedDisplay,
        NAME_oms, "Hotplug display was removed"
    ),
    SM(
        NAME_pollDimensions, 0, nothing, pollDimensionsDisplay,
        NAME_dimension, "Query the OS for possible changes"
    ),
    SM(
        NAME_busyCursor, 2, T_busyCursor_display, busyCursorDisplay,
        NAME_event, "Define (temporary) cursor for all frames on the display"
    ),
    SM(
        NAME_dispatch, 0, nothing, dispatchDisplay,
        NAME_event, "Dispatch events for 1/4th second"
    ),
    SM(
        NAME_eventQueued, 0, nothing, eventQueuedDisplay,
        NAME_event, "Test if there are X-events waiting"
    ),
    SM(
        NAME_inspectHandler, 1, "handler", inspectHandlerDisplay,
        NAME_event, "Register handler for inspect tool"
    ),
    SM(
        NAME_ConfirmPressed, 1, "event", ConfirmPressedDisplay,
        NAME_internal, "Handle confirmer events"
    ),
    SM(
        NAME_bell, 1, "volume=[0..100]", bellDisplay,
        NAME_report, "Play <-bell_sound at volume"
    ),
    SM(
        NAME_confirm, 4, T_inform_display, confirmDisplay,
        NAME_report, "Test if the user confirms string"
    ),
    SM(
        NAME_inform, 4, T_inform_display, informDisplay,
        NAME_report, "Inform the user of something"
    ),
    SM(
        NAME_report, 3, T_report, reportDisplay,
        NAME_report, "Report message using ->inform"
    ),
    SM(
        NAME_selection, 2, T_selection_display, selectionDisplay,
        NAME_selection, "Set the selection to text, an image or a graphical"
    ),
    SM(
        NAME_copy, 1, "char_array|image|graphical", copyDisplay,
        NAME_selection, "Copy to selection and cut_buffer"
    ),
    SM(
        NAME_screenSaver, 1, "bool", screenSaverDisplay,
        NAME_power, "Activate (@on) or deactivate (@off) screensaver"
    ),
    SM(
        NAME_screenKeyboard, 1, "[{auto,on,off}]", screenKeyboardDisplay,
        NAME_event, "Policy for the on-screen keyboard on text-input focus"
    ),
    SM(
        NAME_sdlTestGamepad, 3, T_sdlTestGamepad_display, (@later ws_test_gamepad),
        NAME_test, "Drive a virtual gamepad (testing)"
    ),
    SM(
        NAME_hasVisibleFrames, 1, "keep_alive=[bool]", hasVisibleFramesDisplay,
        NAME_organisation, "True if there is a visible (keep_alive) frame"
    )
]

# Get Methods

# PORT: display.c get_display
const get_display = getdecl[
    GM(
        NAME_containedIn, 0, "display_manager", nothing, getContainedInDisplay,
        DEFAULT, "Display manager"
    ),
    GM(
        NAME_contains, 0, "chain", nothing, getContainsDisplay,
        DEFAULT, "Chain with frames contained"
    ),
    GM(
        NAME_convert, 1, "display", "any", getConvertDisplay,
        DEFAULT, "Convert graphical or `host:display[.screen]'"
    ),
    GM(
        NAME_depth, 0, "bits_per_pixel=int", nothing, getDepthDisplay,
        NAME_colour, "Number of bits/pixel"
    ),
    GM(
        NAME_systemTheme, 0, "{light,dark}", nothing, getSystemThemeDisplay,
        NAME_colour, "The OS system theme"
    ),
    GM(
        NAME_theme, 0, "name", nothing, getThemeDisplay,
        NAME_colour, "Use specified or OS theme"
    ),
    GM(
        NAME_height, 0, "int", nothing, getHeightDisplay,
        NAME_dimension, "Height of the display in pixels"
    ),
    GM(
        NAME_size, 0, "size", nothing, getSizeDisplay,
        NAME_dimension, "Size of the display"
    ),
    GM(
        NAME_width, 0, "int", nothing, getWidthDisplay,
        NAME_dimension, "Width of the display in pixels"
    ),
    GM(
        NAME_selection, 3, "any", T_getSelection_display, getSelectionDisplay,
        NAME_selection, "Query value of the primary selection or clipboard"
    ),
    GM(
        NAME_selectionTargets, 1, "chain", "which=[{primary,clipboard}]",
        getSelectionTargetsDisplay,
        NAME_selection, "MIME types of the data in the selection"
    ),
    GM(
        NAME_paste, 1, "string", "which=[{primary,clipboard}]", getPasteDisplay,
        NAME_selection, "Simple interface to get clipboard value"
    ),
    GM(
        NAME_hasScreenKeyboardSupport, 0, "bool", nothing,
        getHasScreenKeyboardSupportDisplay,
        NAME_event, "@on if SDL reports on-screen keyboard support"
    ),
    GM(
        NAME_screenKeyboardShown, 0, "bool", nothing, getScreenKeyboardShownDisplay,
        NAME_event, "@on if the on-screen keyboard is currently shown"
    ),
    GM(
        NAME_inputDevices, 0, "chain", nothing, (@later getInputDevicesDisplay),
        NAME_event, "Chain of known input devices"
    ),
    GM(
        NAME_sdlTestGamepad, 1, "num", "{rumble_low,rumble_high,red,green,blue}",
        (@later ws_test_gamepad_output),
        NAME_test, "Output sent to the virtual gamepad (testing)"
    ),
    GM(
        NAME_powerState, 0, "{unknown,on_battery,no_battery,charging,charged}", nothing,
        getPowerStateDisplay,
        NAME_power, "Whether the system runs on a battery"
    ),
    GM(
        NAME_batteryPercent, 0, "0..100", nothing, getBatteryPercentDisplay,
        NAME_power, "Charge of the battery; fails if unknown"
    ),
    GM(
        NAME_batterySeconds, 0, "int", nothing, getBatterySecondsDisplay,
        NAME_power, "Seconds the battery lasts; fails if unknown"
    ),
    GM(
        NAME_preferredLocales, 0, "chain", nothing, getPreferredLocalesDisplay,
        NAME_language, "The user's preferred locales, e.g., en_US"
    ),
    GM(
        NAME_bellSound, 0, "sound", nothing, getBellSoundDisplay,
        NAME_report, "Sound played by ->bell"
    ),
    GM(
        NAME_soundFileExtensions, 0, "chain", nothing, getSoundFileExtensionsDisplay,
        NAME_sound, "Extensions of the sound files that can be loaded"
    ),
    GM(
        NAME_imageSaveFormats, 0, "chain", nothing, getImageSaveFormatsDisplay,
        NAME_image, "Formats image->save can write"
    ),
    GM(
        NAME_animationSaveFormats, 0, "chain", nothing, getAnimationSaveFormatsDisplay,
        NAME_image, "Formats animation->save can write"
    ),
    GM(
        NAME_videoDecoders, 0, "chain", nothing, getVideoDecodersDisplay,
        NAME_video, "Common codecs class video can play"
    ),
    GM(
        NAME_videoEncoders, 0, "chain", nothing, getVideoEncodersDisplay,
        NAME_video, "Common codecs class video_writer can write"
    ),
    GM(
        NAME_videoBackend, 0, "name*", nothing, getVideoBackendDisplay,
        NAME_video, "Library used for video: ffmpeg, media_foundation, ..."
    ),
    GM(
        NAME_cameras, 0, "chain", nothing, getCamerasDisplay,
        NAME_video, "Names of the available cameras"
    ),
    GM(
        NAME_gamepads, 0, "chain", nothing, (@later getGamepadsDisplay),
        NAME_event, "Connected gamepads; enables gamepad events"
    )
]

# Resources

# PORT: display.c rc_display
const rc_display = classvardecl[
    RC(
        NAME_theme, "[name]", "@default",
        "SWI-Prolog theme library to load"
    ),
    RC(
        NAME_background, "colour", "ui_window_background",
        "Default background for windows"
    ),
    RC(
        NAME_foreground, "colour", "ui_window_foreground",
        "Default foreground for windows"
    ),
    RC(
        NAME_labelFont, "font", "label",
        "Label font for confirm/inform"
    ),
    RC(
        NAME_valueFont, "font", "normal",
        "Text font for confirm/inform"
    ),
    RC(
        NAME_nativeFileDialog, "bool", "@on",
        "@on: library(find_file) uses the file dialog of the desktop"
    ),
    RC(
        NAME_volume, "0..100", "20",
        "Default volume of ->bell"
    ),
    RC(
        NAME_bellPitch, "20..20000", "440",
        "Frequency of ->bell in Hz"
    ),
    RC(
        NAME_bellDuration, "num", "0.2",
        "Length of ->bell in seconds"
    ),
    RC(
        NAME_bellSound, "file*", "@nil",
        "Sound file ->bell plays instead of a tone"
    )
]

# Class Declaration

const display_termnames = [NAME_name]

# PORT: display.c display_decls
const display_decls = ClassDecl(
    var_display, send_display, get_display, rc_display,
    1, display_termnames
)

# PORT: display.c makeClassDisplay
@pce function makeClassDisplay(class::Class)::status
    declareClass(class, display_decls)
    saveStyleClass(class, NAME_external)
    cloneStyleClass(class, NAME_none)

    # @colour_display is always true now
    globalObject(NAME_colourDisplay, GD.ClassAnd)

    return SUCCEED
end
