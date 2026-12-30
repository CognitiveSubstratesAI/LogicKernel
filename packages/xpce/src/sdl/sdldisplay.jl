# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdldisplay.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: sdldisplay.c ws_create_display
function ws_create_display(id::SDL_DisplayID)::Union{Nothing, DisplayObj}
    ASSERT_SDL_MAIN()
    rect = Ref(SDL_Rect(0, 0, 0, 0))

    if !SDL_GetDisplayBounds(id, rect)
        Cprintf("SDL_GetDisplayBounds(): %s\n", unsafe_string(SDL_GetError()))
        return nothing
    end

    name = SDL_GetDisplayName(id)

    if name != C_NULL
        dname = UTF8ToName(unsafe_string(name))
    else                               # or should we give up?
        Cprintf("SDL_GetDisplayName(): %s\n", unsafe_string(SDL_GetError()))
        dname = UTF8ToName(string("Display ", id % Cint))
    end

    o = newObject(GD.ClassDisplay, dname, new_area_sdldisplay(rect[]))
    o === nothing && return nothing

    dsp = DisplayObj(o)
    ws_open_display(dsp, id)
    if SDL_GetDisplayUsableBounds(id, rect)
        @assign dsp work_area new_area_sdldisplay(rect[])
    else
        Cprintf("SDL_GetDisplayUsableBounds(): %s\n", unsafe_string(SDL_GetError()))
        @assign dsp work_area dsp.area
    end

    return dsp
end
"C writes this `newObject()` out twice."
function new_area_sdldisplay(r::SDL_Rect)::PceAny
    return newObject(
        GD.ClassArea, toInt(Int(r.x)), toInt(Int(r.y)), toInt(Int(r.w)), toInt(Int(r.h))
    )
end

# PORT: sdldisplay.c ws_update_primary_display
@pce function ws_update_primary_display(dm::DisplayManager)::Union{Nothing, DisplayObj}
    pid = SDL_GetPrimaryDisplay()
    primary = nothing
    local cell

    @for_cell cell dm.members begin
        dsp = DisplayObj(cell.value)
        wsd = dsp.ws_ref::Union{Nothing, WsDisplay}
        isprimary = wsd !== nothing && wsd.id == pid && isOff(dsp.removed) ? ON : OFF
        if isDefault(dsp.primary)
            @assign dsp primary isprimary
        elseif dsp.primary != isprimary
            sendPCE(dsp, NAME_primary, isprimary)
        end
        if isOn(isprimary)
            primary = dsp
        end
    end

    return primary
end

# PORT: sdldisplay.c ws_number_displays
@pce function ws_number_displays(dm::DisplayManager)::Nothing
    local cell

    @for_cell cell dm.members begin
        dsp = DisplayObj(cell.value)
        if isDefault(dsp.number)
            i = 1
            while getMemberDisplayManager(dm, toInt(i)) !== nothing
                i += 1
            end
            @assign dsp number toInt(i)
        end
    end
    return nothing
end

# PORT: sdldisplay.c ws_init_displays
function ws_init_displays()::Bool
    count = Ref{Cint}(0)
    displays = SDL_GetDisplays(count)
    dm = TheDisplayManager()

    for i in 1:count[]
        ws_create_display(unsafe_load(displays, i))
    end

    SDL_free(displays)

    primary = ws_update_primary_display(dm)
    if primary !== nothing
        @assign primary number ONE
        ws_number_displays(dm)
    end

    # @display is not a display, but the function ?(@display_manager, current).  It is evaluated on each use, so it refers to
    # the display the user is working on and survives adding and removing displays.  It is created here rather than when the
    # class display is realised, so @display does not exist without a window system.
    if getObjectAssoc(NAME_display) === nothing
        globalObject(NAME_display, GD.ClassObtain, dm, NAME_current)
    end

    return SUCCEED
end

# PORT: sdldisplay.c dsp_id_to_display
function dsp_id_to_display(id::Integer)::Union{Nothing, DisplayObj}
    dm = TheDisplayManager()
    local cell

    @for_cell cell dm.members begin
        d = DisplayObj(cell.value)
        wsd = d.ws_ref::Union{Nothing, WsDisplay}

        wsd !== nothing && wsd.id == id && isOff(d.removed) && return d
    end

    return nothing
end

# PORT: sdldisplay.c update_area as update_area_sdldisplay
@pce function update_area_sdldisplay(a::Area, rect::SDL_Rect)::Nothing
    @assign a x toInt(Int(rect.x))
    @assign a y toInt(Int(rect.y))
    @assign a w toInt(Int(rect.w))
    @assign a h toInt(Int(rect.h))
    return nothing
end

# PORT: sdldisplay.c ws_poll_dimensions_display
@pce function ws_poll_dimensions_display(dsp::DisplayObj)::status
    wsd = dsp.ws_ref::Union{Nothing, WsDisplay}

    if wsd !== nothing && isOff(dsp.removed)
        ASSERT_SDL_MAIN()
        id = wsd.id
        rect = Ref(SDL_Rect(0, 0, 0, 0))
        SDL_GetDisplayBounds(id, rect)
        update_area_sdldisplay(dsp.area, rect[])
        SDL_GetDisplayUsableBounds(id, rect)
        update_area_sdldisplay(dsp.work_area, rect[])
    end

    return true
end

# PORT: sdldisplay.c sdl_display_event
function sdl_display_event(ev::SDL_Event)::Bool
    type = event_type(ev)

    if type == SDL_EVENT_DISPLAY_ADDED
        id = event_as(SDL_DisplayEvent, ev).displayID
        dsp = ws_create_display(id)
        if dsp !== nothing
            dm = TheDisplayManager()

            ws_update_primary_display(dm)
            @DEBUG NAME_display Cprintf("Added display %s\n", pp(dsp))
            @for_chain dm.members d begin                # move parked frames, free empty
                if isOn(DisplayObj(d).removed)
                    sendPCE(d, NAME_removed)
                end
            end
            ws_number_displays(dm)
        end
        return true
    elseif type == SDL_EVENT_DISPLAY_REMOVED
        id = event_as(SDL_DisplayEvent, ev).displayID
        dsp = dsp_id_to_display(id)
        @DEBUG NAME_display Cprintf("Removed display %s\n", pp(dsp))
        if dsp !== nothing
            sendPCE(dsp, NAME_removed)
            ws_update_primary_display(TheDisplayManager())
        end
        return true
    elseif type == SDL_EVENT_DISPLAY_MOVED
        id = event_as(SDL_DisplayEvent, ev).displayID
        dsp = dsp_id_to_display(id)
        @DEBUG NAME_display Cprintf("Moved display %s\n", pp(dsp))
        dsp !== nothing && ws_poll_dimensions_display(dsp)
        return true
    elseif type == SDL_EVENT_SYSTEM_THEME_CHANGED
        @DEBUG NAME_colour Cprintf("System theme changed\n")
        sendPCE(TheDisplayManager(), NAME_systemColoursChanged)
        return true
    end

    return false
end

# PORT: sdldisplay.c ws_depth_display
"Retrieve the color depth (bits per pixel) of the display."
@pce function ws_depth_display(d::DisplayObj)::Int
    return 32                          # 8-bit RGBA
end

# PORT: sdldisplay.c ws_activate_screen_saver
"Activate the screen saver on the display."
@pce function ws_activate_screen_saver(d::DisplayObj)::Nothing
    SDL_EnableScreenSaver()
    return nothing
end

# PORT: sdldisplay.c ws_has_screen_keyboard_support
"Whether SDL reports that the running session can show an on-screen keyboard."
@pce function ws_has_screen_keyboard_support(d::DisplayObj)::Bool
    ASSERT_SDL_MAIN()
    return SDL_HasScreenKeyboardSupport()
end

# PORT: sdldisplay.c ws_screen_keyboard_shown
"""
Whether the on-screen keyboard is currently shown.  SDL3 reports this per window; in practice the OSK is session-global, so
we ask any open frame on the display.
"""
@pce function ws_screen_keyboard_shown(d::DisplayObj)::Bool
    ASSERT_SDL_MAIN()
    local cell

    @for_cell cell d.frames begin
        wfr = FrameObj(cell.value).ws_ref::Union{Nothing, WsFrame}
        if wfr !== nothing && wfr.ws_window != C_NULL
            return SDL_ScreenKeyboardShown(wfr.ws_window)
        end
    end
    return false
end

# PORT: sdldisplay.c ws_set_screen_keyboard
"""
Set the SDL hint that decides whether SDL_StartTextInput() should request the on-screen keyboard.  `auto` (SDL default)
shows the OSK only when no physical keyboard is detected; `on`/`off` force the corresponding behaviour.
"""
@pce function ws_set_screen_keyboard(d::DisplayObj, mode::Name)::Nothing
    ASSERT_SDL_MAIN()
    v = "auto"
    if mode == NAME_on
        v = "1"
    elseif mode == NAME_off
        v = "0"
    end
    SDL_SetHint(SDL_HINT_ENABLE_SCREEN_KEYBOARD, v)
    return nothing
end

# PORT: sdldisplay.c ws_deactivate_screen_saver
"Deactivate the screen saver on the display."
@pce function ws_deactivate_screen_saver(d::DisplayObj)::Nothing
    SDL_DisableScreenSaver()
    return nothing
end

# PORT: sdldisplay.c ws_open_display
"Open the display, establishing a connection for graphical operations."
@pce function ws_open_display(d::DisplayObj, id::SDL_DisplayID)::Nothing
    ASSERT_SDL_MAIN()
    wsd = ws_display()
    d.ws_ref = wsd
    flags = SDL_WINDOW_HIDDEN

    @static if O_HDP != 0
        flags |= SDL_WINDOW_HIGH_PIXEL_DENSITY
    end

    wsd.id = id
    wsd.hidden_window = SDL_CreateWindow("xpce hidden window", 64, 64, flags)
    wsd.hidden_renderer = SDL_CreateRenderer(wsd.hidden_window, C_NULL)
    wsd.hidden_surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, 64, 64)
    wsd.hidden_cairo = cairo_create(wsd.hidden_surface)
    wsd.scale = SDL_GetWindowPixelDensity(wsd.hidden_window)
    cairo_scale(wsd.hidden_cairo, wsd.scale, wsd.scale)
    return nothing
end

# PORT: sdldisplay.c ws_rehome_frames_display
"""
Move the frames of the removed display d to the display SDL reports for their window.  This is what SDL compares with to
decide on SDL_EVENT_WINDOW_DISPLAY_CHANGED, so if the window system moves the window later we are told.  Frames without a
window or on an unknown display go to fallback.
"""
@pce function ws_rehome_frames_display(d::DisplayObj, fallback::DisplayObj)::Nothing
    ASSERT_SDL_MAIN()

    @for_chain d.frames fr begin
        wfr = FrameObj(fr).ws_ref::Union{Nothing, WsFrame}
        to = nothing

        if wfr !== nothing && wfr.ws_window != C_NULL
            to = dsp_id_to_display(SDL_GetDisplayForWindow(wfr.ws_window))
        end
        if to === nothing
            to = fallback
        end
        @DEBUG NAME_display Cprintf("Moving %s from %s to %s\n", pp(fr), pp(d), pp(to))
        sendPCE(fr, NAME_display, to)
    end
    return nothing
end

# PORT: sdldisplay.c ws_close_display
"Close the SDL resources for a display"
@pce function ws_close_display(d::DisplayObj)::Nothing
    wsd = d.ws_ref::Union{Nothing, WsDisplay}

    if wsd !== nothing
        ASSERT_SDL_MAIN()
        d.ws_ref = nothing
        SDL_DestroyRenderer(wsd.hidden_renderer)
        SDL_DestroyWindow(wsd.hidden_window)
        cairo_destroy(wsd.hidden_cairo)
        cairo_surface_destroy(wsd.hidden_surface)
    end
    return nothing
end

# PORT: sdldisplay.c ws_pixel_density_display
@pce function ws_pixel_density_display(obj::PceAny)::Float32
    dsp = CurrentDisplay(obj)

    if dsp !== nothing && dsp.ws_ref !== nothing
        return (dsp.ws_ref::WsDisplay).scale
    else
        ASSERT_SDL_MAIN()
        display_id = SDL_GetPrimaryDisplay()
        return SDL_GetDisplayContentScale(display_id)
    end
end

# PORT: sdldisplay.c ws_events_queued_display
"Check if there are events queued on the display."
@pce function ws_events_queued_display(d::DisplayObj)::status
    # may be called from any thread
    return SDL_HasEvents(0, MY_EVENT_HIGHEST)
end

# PORT: sdldisplay.c ws_selection_display
@pce function ws_selection_display(d::DisplayObj, which::Name, data::CharArray)::status
    ASSERT_SDL_MAIN()
    u8 = charArrayToUTF8(data)

    if which == NAME_primary
        rc = SDL_SetPrimarySelectionText(u8)
    elseif which == NAME_clipboard
        rc = SDL_SetClipboardText(u8)
    else
        rc = false
    end

    @DEBUG NAME_selection Cprintf(
        "ws_selection_display: \"%s\", %s -> %d\n", u8, pp(which), Int(rc)
    )

    return rc
end

# ── power & locale ──────────────────────────────────────────────────────────────────────────────────────

# PORT: sdldisplay.c ws_power_display
"Power state of the system.  `seconds` and `percent` are -1 if they are unknown."
@pce function ws_power_display(
    d::DisplayObj, seconds::Union{Nothing, Ref{Int}}, percent::Union{Nothing, Ref{Int}}
)::Name
    secs, pct = Ref{Cint}(-1), Ref{Cint}(-1)
    st = SDL_GetPowerInfo(secs, pct)

    if seconds !== nothing
        seconds[] = secs[]
    end
    if percent !== nothing
        percent[] = pct[]
    end

    if st == SDL_POWERSTATE_ON_BATTERY
        return NAME_onBattery
    elseif st == SDL_POWERSTATE_NO_BATTERY
        return NAME_noBattery
    elseif st == SDL_POWERSTATE_CHARGING
        return NAME_charging
    elseif st == SDL_POWERSTATE_CHARGED
        return NAME_charged
    else
        return NAME_unknown
    end
end

# PORT: sdldisplay.c ws_preferred_locales_display
"The user's preferred locales, most preferred first, as names such as en_US or nl."
@pce function ws_preferred_locales_display(d::DisplayObj)::Chain
    ch = answerObject(GD.ClassChain)
    count = Ref{Cint}(0)
    locales = SDL_GetPreferredLocales(count)

    if locales != C_NULL
        for i in 1:count[]
            appendChain(ch, CtoName(locale_name(unsafe_load(unsafe_load(locales, i)))))
        end
        SDL_free(locales)
    end

    return ch
end
"C prints this into a buffer of 64 bytes, inside the loop."
function locale_name(l::SDL_Locale)::String
    text = unsafe_string(l.language)
    if l.country != C_NULL
        text = string(text, "_", unsafe_string(l.country))
    end
    return ncodeunits(text) > 63 ? String(codeunits(text)[1:63]) : text
end

# ── clipboard data ──────────────────────────────────────────────────────────────────────────────────────

# Put an image or a graphical on the clipboard.  We prepare all formats now, as SDL may ask for them later, while processing
# events.  A graphical is offered as SVG and PNG, an image as PNG.

# PORT: sdldisplay.c MAX_CLIP_ITEMS
const MAX_CLIP_ITEMS = 2

# PORT: sdldisplay.c clip_item
mutable struct clip_item
    mime::String
    data::Vector{UInt8}
    size::Int
end

# PORT: sdldisplay.c clip_data
"C's array of MAX_CLIP_ITEMS with its count is a vector."
mutable struct clip_data
    items::Vector{clip_item}
end

"What SDL holds a pointer to, until it calls clip_cleanup(): C's malloc()ed memory."
mutable struct sdldisplay_state
    clips::IdDict{Ptr{Cvoid}, clip_data}
end
const S_sdldisplay = sdldisplay_state(IdDict{Ptr{Cvoid}, clip_data}())

# PORT: sdldisplay.c clip_provide
function clip_provide(userdata::Ptr{Cvoid}, mime::Cstring, size::Ptr{Csize_t})::Ptr{Cvoid}
    cd = S_sdldisplay.clips[userdata]
    wanted = unsafe_string(mime)

    for item in cd.items
        if item.mime == wanted
            unsafe_store!(size, item.size)
            return pointer(item.data)
        end
    end

    unsafe_store!(size, 0)
    return C_NULL
end

# PORT: sdldisplay.c clip_cleanup
function clip_cleanup(userdata::Ptr{Cvoid})::Cvoid
    delete!(S_sdldisplay.clips, userdata)
    return nothing
end

# PORT: sdldisplay.c graphical_image
@pce function graphical_image(gr::Graphical)::PceAny
    ComputeGraphical(gr)
    img = newObject(GD.ClassImage, NIL, gr.area.w, gr.area.h, NAME_pixmap)

    if img !== nothing && sendPCE(img, NAME_drawIn, gr, answerObject(GD.ClassPoint))
        return img
    end

    return nothing
end

# PORT: sdldisplay.c ws_selection_object_display
@pce function ws_selection_object_display(d::DisplayObj, which::Name, obj::PceAny)::status
    ASSERT_SDL_MAIN()

    which != NAME_clipboard && return FAIL               # SDL: primary is only text
    cd = clip_data(clip_item[])

    if instanceOfObject(obj, GD.ClassImage)
        img = obj
    else
        svg = d_buffer()

        if svgBufferGraphical(obj, svg)
            push!(cd.items, clip_item("image/svg+xml", svg.data, svg.size))
        end
        img = graphical_image(obj)
    end

    if img !== nothing
        data, size = Ref(UInt8[]), Ref(0)

        if ws_image_to_png(img, data, size)
            push!(cd.items, clip_item("image/png", data[], size[]))
        end
        if img != obj
            doneObject(img)
        end
    end

    isempty(cd.items) && return FAIL

    userdata = pointer_from_objref(cd)
    S_sdldisplay.clips[userdata] = cd
    mimes = [item.mime for item in cd.items]
    provide = @cfunction(clip_provide, Ptr{Cvoid}, (Ptr{Cvoid}, Cstring, Ptr{Csize_t}))
    cleanup = @cfunction(clip_cleanup, Cvoid, (Ptr{Cvoid},))

    return GC.@preserve mimes begin
        types = Cstring[Base.unsafe_convert(Cstring, m) for m in mimes]
        SDL_SetClipboardData(provide, cleanup, userdata, types, length(types))
    end
end

# PORT: sdldisplay.c ws_selection_targets_display
@pce function ws_selection_targets_display(d::DisplayObj, which::Name)::Chain
    ASSERT_SDL_MAIN()
    ch = answerObject(GD.ClassChain)

    if which == NAME_clipboard
        count = Ref{Csize_t}(0)
        types = SDL_GetClipboardMimeTypes(count)

        if types != C_NULL
            for i in 1:Int(count[])
                appendChain(ch, CtoName(unsafe_string(unsafe_load(types, i))))
            end
            SDL_free(types)
        end
    elseif which == NAME_primary && SDL_HasPrimarySelectionText()
        appendChain(ch, CtoName("text/plain;charset=utf-8"))
    end

    return ch
end

"The bytes the clipboard holds as `mime`, or `nothing`; C keeps SDL's memory and frees it after use."
function clipboard_bytes(mime::String)::Union{Nothing, Vector{UInt8}}
    SDL_HasClipboardData(mime) || return nothing
    size = Ref{Csize_t}(0)
    data = SDL_GetClipboardData(mime, size)
    data == C_NULL && return nothing
    bytes = copy(unsafe_wrap(Array, Ptr{UInt8}(data), Int(size[])))
    SDL_free(data)
    return bytes
end

# PORT: sdldisplay.c clipboard_image
"Get an image from the clipboard: PNG or any other image format of SDL_image the clipboard holds."
function clipboard_image()::PceAny
    for m in ("image/png", "image/jpeg", "image/bmp", "image/gif", "image/webp")
        data = clipboard_bytes(m)

        if data !== nothing
            img = answerObject(GD.ClassImage, NIL)
            ws_image_from_data(img, data, length(data)) && return img
        end
    end

    return nothing
end

# PORT: sdldisplay.c clipboard_svg
function clipboard_svg()::Union{Nothing, StringObj}
    data = clipboard_bytes("image/svg+xml")
    data === nothing && return nothing

    n = something(findfirst(iszero, data), length(data) + 1) - 1  # C's text ends at a 0
    return UTF8ToString(String(data[1:n]))
end

# PORT: sdldisplay.c ws_get_selection
"""
Retrieve the current selection for the specified type and target.  `which` is NAME_clipboard or NAME_primary, `target` the
target format, normally NAME_text.
"""
@pce function ws_get_selection(d::DisplayObj, which::Name, target::Name)::PceAny
    ASSERT_SDL_MAIN()
    which == NAME_clipboard && target == NAME_image && return clipboard_image()
    which == NAME_clipboard && target == NAME_svg && return clipboard_svg()
    if target == NAME_text || target == NAME_utf8_string
        text = Cstring(C_NULL)

        if which == NAME_clipboard
            text = SDL_GetClipboardText()
            @static if Sys.isapple()
                # SDL asks the pasteboard for the MIME type text/plain;charset=utf-8, which MacOS 10.15 does not map to a UTI it
                # holds, so the text of other applications reads as "" (SDL issue #13737).  A tag without a '/' is passed to
                # the pasteboard as a UTI.
                if text != C_NULL && isempty(unsafe_string(text))
                    data = SDL_GetClipboardData("public.utf8-plain-text", C_NULL)

                    if data != C_NULL
                        SDL_free(convert(Ptr{Cvoid}, text))
                        text = convert(Cstring, data)
                    end
                end
            end
        elseif which == NAME_primary
            text = SDL_GetPrimarySelectionText()
        end

        if text != C_NULL
            s = unsafe_string(text)
            @static if Sys.iswindows() # SDL3 returns lines separated by \r\n
                s = replace(s, "\r\n" => "\n")
            end

            SDL_free(convert(Ptr{Cvoid}, text))
            return UTF8ToString(s)
        end
    end

    Cprintf("ws_get_selection(%s, %s, %s): not supported\n", pp(d), pp(which), pp(target))
    return nothing
end

# PORT: sdldisplay.c ws_get_system_theme_display
@pce function ws_get_system_theme_display(d::DisplayObj)::Union{Nothing, Name}
    ASSERT_SDL_MAIN()
    theme = SDL_GetSystemTheme()

    @static if Sys.iswindows()
        if theme != SDL_SYSTEM_THEME_DARK && ws_dark_system_colours()
            theme = SDL_SYSTEM_THEME_DARK
        end
    end

    if theme == SDL_SYSTEM_THEME_UNKNOWN
        return nothing
    elseif theme == SDL_SYSTEM_THEME_LIGHT
        return NAME_light
    elseif theme == SDL_SYSTEM_THEME_DARK
        return NAME_dark
    end

    return nothing
end
