# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlframe.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The statics of sdlframe.c, also those inside functions."
mutable struct sdlframe_state
    popups_transparent::Int            # -1: unknown
    reported::PceAny                   # of report_stray_subwindow()
    in_live_resize::Int                # do not recurse
end
const S_sdlframe = sdlframe_state(-1, nothing, 0)

# PORT: sdlframe.c sdl_frame
@pce function sdl_frame(fr::FrameObj, create::Bool)::Union{Nothing, ws_frame}
    f = fr.ws_ref::Union{Nothing, WsFrame}

    if f === nothing && create
        f = ws_frame()
        fr.ws_ref = f
    end

    return f
end

# PORT: sdlframe.c ws_created_frame
"Check if the frame has been created."
@pce function ws_created_frame(fr::FrameObj)::status
    f = sdl_frame(fr, false)

    return f !== nothing && f.ws_window != C_NULL
end

# PORT: sdlframe.c uncreate_window_frame
"""
Uncreate the windows in a frame after we unmap the frame.  We can leave the window backing in place (we could also destroy
it), but we must delete the SDL texture as that is connected to the frame's texture.
"""
@pce function uncreate_window_frame(sw::PceWindow)::Nothing
    ASSERT_SDL_MAIN()
    wsw = sw.ws_ref::Union{Nothing, WsWindow}

    if wsw !== nothing && wsw.texture != C_NULL          # ws_ref is gone if the window was
        SDL_DestroyTexture(wsw.texture)                  # uncreated before the frame
        wsw.texture = C_NULL
    end

    if instanceOfObject(sw, GD.ClassWindowDecorator)
        uncreate_window_frame(WindowDecorator(sw).window)
    end
    if notNil(sw.subwindows) && !emptyChain(sw.subwindows)
        local cell

        @for_cell cell sw.subwindows begin
            uncreate_window_frame(cell.value)
        end
    end
    return nothing
end

# PORT: sdlframe.c uncreate_windows_frame
@pce function uncreate_windows_frame(fr::FrameObj)::Nothing
    local cell

    @for_cell cell fr.members begin
        uncreate_window_frame(cell.value)
    end
    return nothing
end

# PORT: sdlframe.c focus_successor
"""
Which frame gets the keyboard when `fr`, which had it, goes away?

A transient hands it back to the frame it is transient for.  Window managers are supposed to do that themselves, but not all
do: GNOME with focus-follows-mouse leaves the owner visible but without the keyboard after a dialog closes, even if the
pointer is above it.

Otherwise, closing a window is the window system's business: it knows its own focus policy, which on X11 may well be
"whatever the pointer is now over", and an application that raises a window of its own on top of that is fighting the user.
AppKit has no such policy to respect -- it activates the next window of the application itself -- but it does not do so for
the windows SDL creates, and closing the window opened with Command-N leaves the one it was opened from visible but
inactive, with no caret and no keys.  So on MacOS we pick `frame <-next_focus`.
"""
@pce function focus_successor(fr::FrameObj)::Union{Nothing, FrameObj}
    if fr.kind == NAME_transient && instanceOfObject(fr.transient_for, GD.ClassFrame)
        owner = FrameObj(fr.transient_for)

        !onFlag(owner, F_FREED | F_FREEING) && ws_created_frame(owner) && return owner
    end

    @static if Sys.isapple()
        return getNextFocusFrame(fr)
    else
        return nothing
    end
end

# PORT: sdlframe.c ws_pass_on_input_focus
"""
Hand the keyboard to another frame of the same application.

Cocoa reports a new key window while SDL_DestroyWindow() is still running, so SDL already knows whether anything took over;
leave it alone if it did.  Called only for a frame that had the keyboard: the window the user was working in is the one to
give it back to, and closing a background window must raise nothing at all.  `fr` is the frame whose window has just been
destroyed.
"""
@pce function ws_pass_on_input_focus(fr::FrameObj)::Nothing
    SDL_GetKeyboardFocus() != C_NULL && return nothing   # the platform found one after all

    next = focus_successor(fr)
    if next !== nothing
        wfr = next.ws_ref::Union{Nothing, WsFrame}

        if wfr !== nothing && wfr.ws_window != C_NULL
            @DEBUG NAME_keyboard Cprintf(
                "%s went away with the keyboard; passing it to %s\n", pp(fr), pp(next)
            )
            SDL_RaiseWindow(wfr.ws_window)
        end
    end
    return nothing
end

# PORT: sdlframe.c ws_uncreate_frame
"Uncreate or destroy the specified frame."
@pce function ws_uncreate_frame(fr::FrameObj)::Nothing
    f = sdl_frame(fr, false)

    if f !== nothing && f.ws_window != C_NULL
        ASSERT_SDL_MAIN()
        had_focus = SDL_GetKeyboardFocus() == f.ws_window
        deleteChain(GD.ChangedFrames, fr)
        sdl_frame_free_textures(fr)
        SDL_DestroyRenderer(f.ws_renderer)
        SDL_DestroyWindow(f.ws_window)
        fr.ws_ref = nothing
        uncreate_windows_frame(fr)
        had_focus && ws_pass_on_input_focus(fr)
    end

    ws_event_destroyed_target(fr)
    return nothing
end

# PORT: sdlframe.c sdl_parent_window
@pce function sdl_parent_window(
    fr::FrameObj, frp::Union{Nothing, Ref{PceAny}}
)::Ptr{SDL_Window}
    pfr::PceAny = fr.transient_for

    if isNil(pfr)
        pfr = getAttributeObject(fr, NAME_parent)
    end
    if pfr !== nothing && instanceOfObject(pfr, GD.ClassFrame)
        if frp !== nothing
            frp[] = pfr
        end
        pf = sdl_frame(pfr, false)
        pf !== nothing && return pf.ws_window
    end

    return Ptr{SDL_Window}(C_NULL)
end

# PORT: sdlframe.c set_frame_position
"Record the position of the frame's window, given in global coordinates, relative to its display."
@pce function set_frame_position(fr::FrameObj, x::Int, y::Int)::Nothing
    da = fr.display.area
    a = fr.area

    @assign a x toInt(x - valInt(da.x))
    @assign a y toInt(y - valInt(da.y))
    return nothing
end

# PORT: sdlframe.c sync_frame_position
"""
Make <-area of the frame reflect where its window is.  The area is updated on SDL_EVENT_WINDOW_MOVED, but a window placed when
it is created, e.g., centred on the display, need not generate that event.  The position of a popup window is relative to its
parent and is maintained by xpce itself.
"""
@pce function sync_frame_position(fr::FrameObj, win::Ptr{SDL_Window})::Nothing
    x, y = Ref{Cint}(0), Ref{Cint}(0)

    if (SDL_GetWindowFlags(win) & (SDL_WINDOW_POPUP_MENU | SDL_WINDOW_TOOLTIP)) == 0 &&
        SDL_GetWindowPosition(win, x, y)
        set_frame_position(fr, Int(x[]), Int(y[]))
    end
    return nothing
end

# PORT: sdlframe.c sdl_window_screen_position
"""
The position of `win` on the screen.  SDL gives the position of a popup window relative to its parent, so we add the
positions of the parents up to the first that is not a popup.  False if SDL does not know a position, as on Wayland.
"""
function sdl_window_screen_position(win::Ptr{SDL_Window}, x::Ref{Int}, y::Ref{Int})::Bool
    gx = gy = 0

    p = win
    while p != C_NULL
        px, py = Ref{Cint}(0), Ref{Cint}(0)

        SDL_GetWindowPosition(p, px, py) || return false
        gx += px[]
        gy += py[]
        (SDL_GetWindowFlags(p) & (SDL_WINDOW_POPUP_MENU | SDL_WINDOW_TOOLTIP)) == 0 && break
        p = SDL_GetWindowParent(p)
    end

    x[] = gx
    y[] = gy
    return true
end

@static if Sys.isapple()
    # PORT: sdlframe.c constrain_popup
    """
    SDL's popup constraining is disabled on MacOS (see ws_create_frame()), so we must keep popups inside the display
    ourselves.  Popup positions are relative to the parent, so we first translate to global coordinates, clamp against the
    usable bounds of the display holding the popup's origin and translate back.
    """
    function constrain_popup(
        parent::Ptr{SDL_Window}, x::Ref{Int}, y::Ref{Int}, w::Int, h::Int
    )::Nothing
        px, py = Ref(0), Ref(0)

        sdl_window_screen_position(parent, px, py) || return nothing

        gx, gy = x[] + px[], y[] + py[]
        id = SDL_GetDisplayForPoint(Ref(SDL_Point(gx, gy)))
        rect = Ref(SDL_Rect(0, 0, 0, 0))

        (id == 0 || !SDL_GetDisplayUsableBounds(id, rect)) && return nothing
        r = rect[]

        nx, ny = gx, gy
        if nx + w > r.x + r.w
            nx = r.x + r.w - w
        end
        if ny + h > r.y + r.h
            ny = r.y + r.h - h
        end
        if nx < r.x
            nx = Int(r.x)
        end
        if ny < r.y
            ny = Int(r.y)
        end

        @DEBUG NAME_popup if nx != gx || ny != gy
            Cprintf("Constrain popup %dx%d from %d,%d to %d,%d\n", w, h, gx, gy, nx, ny)
        end

        x[] += nx - gx
        y[] += ny - gy
        return nothing
    end
end

# Popups have rounded corners (see draw_popup_frame() in men/menu.c), for which their window must be transparent outside the
# corners.  That needs a compositor.  MacOS and Wayland always have one.  On X11 we ask whether a compositing manager owns
# _NET_WM_CM_S0.  We have no link to libX11, but SDL has loaded it.  Without a compositor the transparent pixels show black,
# so popups get square corners.  On Windows, SDL's transparent windows show black too (Windows 11 and Wine), so popups are
# square there as well.  Windows 11 rounds their corners itself.

@static if !Sys.isapple() && !Sys.iswindows()
    # PORT: sdlframe.c x11_composited
    function x11_composited(win::Ptr{SDL_Window})::Bool
        dpy = SDL_GetPointerProperty(
            SDL_GetWindowProperties(win), SDL_PROP_WINDOW_X11_DISPLAY_POINTER, C_NULL
        )

        dpy == C_NULL && return false
        dl = Base.Libc.Libdl
        lib = dl.dlopen("libX11.so.6", dl.RTLD_LAZY | dl.RTLD_NOLOAD; throw_error=false)
        lib === nothing && return false

        intern = dl.dlsym(lib, :XInternAtom; throw_error=false)
        owner = dl.dlsym(lib, :XGetSelectionOwner; throw_error=false)

        rc = false
        if intern !== nothing && owner !== nothing
            atom_ = @ccall $intern(
                dpy::Ptr{Cvoid}, "_NET_WM_CM_S0"::Cstring, 0::Cint
            )::Culong
            rc = (@ccall $owner(dpy::Ptr{Cvoid}, atom_::Culong)::Culong) != 0
        end
        dl.dlclose(lib)

        return rc
    end
end

# PORT: sdlframe.c transparent_popups
function transparent_popups(parent::Ptr{SDL_Window})::Bool
    if S_sdlframe.popups_transparent < 0
        @static if Sys.isapple()
            S_sdlframe.popups_transparent = 1
        elseif Sys.iswindows()
            S_sdlframe.popups_transparent = 0
        else
            drv = SDL_GetCurrentVideoDriver()

            if drv != C_NULL && unsafe_string(drv) == "x11"
                S_sdlframe.popups_transparent = x11_composited(parent)
            else
                S_sdlframe.popups_transparent =
                    drv != C_NULL && unsafe_string(drv) == "wayland"
            end
        end
    end

    return S_sdlframe.popups_transparent == 1
end

# PORT: sdlframe.c ws_rounded_popups
"""
True if popup windows are transparent and may have rounded corners and a drop shadow.  If this is not yet known, it is found
out using the SDL window of `fr` (any frame on the display) if it has one.
"""
@pce function ws_rounded_popups(fr::PceAny)::Bool
    if S_sdlframe.popups_transparent < 0 &&
        fr !== nothing && instanceOfObject(fr, GD.ClassFrame) &&
        ws_created_frame(fr)
        wfr = FrameObj(fr).ws_ref::Union{Nothing, WsFrame}

        transparent_popups(wfr.ws_window)
    end

    return S_sdlframe.popups_transparent == 1
end

# PORT: sdlframe.c constrain_to_display
"""
Limit the size of a window to the area of its display.  A frame can ask for any size, e.g., `view ->size` takes characters,
but too large windows exceed the texture size of the renderer and may bring the graphics driver down.  W and H are in SDL window
coordinates, as is the <-area of a display.
"""
@pce function constrain_to_display(d::PceAny, w::Ref{Int}, h::Ref{Int})::Bool
    changed = false

    if d !== nothing && notNil(d) && notDefault(d)
        da = DisplayObj(d).area

        if valInt(da.w) > 0 && w[] > valInt(da.w)
            w[] = valInt(da.w)
            changed = true
        end
        if valInt(da.h) > 0 && h[] > valInt(da.h)
            h[] = valInt(da.h)
            changed = true
        end
    end

    return changed
end

# PORT: sdlframe.c ws_create_frame
"Create the specified frame."
@pce function ws_create_frame(fr::FrameObj)::status
    ASSERT_SDL_MAIN()
    win = Ptr{SDL_Window}(C_NULL)
    pfr = Ref{PceAny}(NIL)
    parent = sdl_parent_window(fr, pfr)
    a = fr.area
    x, y = Ref(valInt(a.x)), Ref(valInt(a.y))
    w, h = Ref(valInt(a.w)), Ref(valInt(a.h))
    focusable = true

    if fr.kind == NAME_popup && parent != C_NULL
        focusable = false
        @static if Sys.isapple()
            constrain_popup(parent, x, y, w[], h[])
        end
        props = SDL_CreateProperties()
        SDL_SetPointerProperty(props, SDL_PROP_WINDOW_CREATE_PARENT_POINTER, parent)
        SDL_SetBooleanProperty(props, SDL_PROP_WINDOW_CREATE_MENU_BOOLEAN, true)
        SDL_SetBooleanProperty(props, SDL_PROP_WINDOW_CREATE_HIDDEN_BOOLEAN, true)
        SDL_SetBooleanProperty(props, SDL_PROP_WINDOW_CREATE_FOCUSABLE_BOOLEAN, false)
        # A popup may have rounded corners: what is outside them is made transparent.  See draw_popup_frame() in men/menu.c.
        SDL_SetBooleanProperty(
            props, SDL_PROP_WINDOW_CREATE_TRANSPARENT_BOOLEAN, transparent_popups(parent)
        )
        @static if Sys.isapple()
            # SDL on MacOS does not handle popup placement correctly on secondary displays
            SDL_SetBooleanProperty(
                props, SDL_PROP_WINDOW_CREATE_CONSTRAIN_POPUP_BOOLEAN, false
            )
        end
        SDL_SetNumberProperty(props, SDL_PROP_WINDOW_CREATE_X_NUMBER, x[])
        SDL_SetNumberProperty(props, SDL_PROP_WINDOW_CREATE_Y_NUMBER, y[])
        SDL_SetNumberProperty(props, SDL_PROP_WINDOW_CREATE_WIDTH_NUMBER, w[])
        SDL_SetNumberProperty(props, SDL_PROP_WINDOW_CREATE_HEIGHT_NUMBER, h[])
        @static if O_HDP != 0
            SDL_SetBooleanProperty(
                props, SDL_PROP_WINDOW_CREATE_HIGH_PIXEL_DENSITY_BOOLEAN, true
            )
        end

        win = SDL_CreateWindowWithProperties(props)
        SDL_DestroyProperties(props)
        @static if Sys.isapple()
            win != C_NULL && SDL_SetWindowPosition(win, x[], y[])
        end
    else
        # O_HDPX is defined nowhere: its two branches are not written
        if constrain_to_display(fr.display, w, h)        # not all backends report the resulting size
            @assign a w toInt(w[])
            @assign a h toInt(h[])
        end
        @DEBUG NAME_sdl Cprintf(
            "Create %s as transient for %p at %d %d %dx%d\n", pp(fr), parent, x[], y[], w[],
            h[]
        )

        props = SDL_CreateProperties()
        SDL_SetStringProperty(
            props, SDL_PROP_WINDOW_CREATE_TITLE_STRING, nameToUTF8(fr.label)
        )
        SDL_SetBooleanProperty(props, SDL_PROP_WINDOW_CREATE_HIDDEN_BOOLEAN, true)
        SDL_SetNumberProperty(props, SDL_PROP_WINDOW_CREATE_WIDTH_NUMBER, w[])
        SDL_SetNumberProperty(props, SDL_PROP_WINDOW_CREATE_HEIGHT_NUMBER, h[])
        SDL_SetBooleanProperty(
            props, SDL_PROP_WINDOW_CREATE_RESIZABLE_BOOLEAN, fr.can_resize == ON
        )
        @static if O_HDP != 0
            SDL_SetBooleanProperty(
                props, SDL_PROP_WINDOW_CREATE_HIGH_PIXEL_DENSITY_BOOLEAN, true
            )
        end
        if parent != C_NULL
            SDL_SetPointerProperty(props, SDL_PROP_WINDOW_CREATE_PARENT_POINTER, parent)
        end

        da = fr.display.area           # work_area is unreliable
        if isOn(fr.placed)
            @static if Sys.iswindows() # SM_CXBORDER 5, SM_CYBORDER 6, SM_CYCAPTION 4
                x[] += @ccall "user32".GetSystemMetrics(5::Cint)::Cint
                y[] += @ccall "user32".GetSystemMetrics(6::Cint)::Cint
                y[] += @ccall "user32".GetSystemMetrics(4::Cint)::Cint
            end
            x[] += valInt(da.x)
            y[] += valInt(da.y)
            @DEBUG NAME_frame Cprintf("%s: passing position %d,%d\n", pp(fr), x[], y[])
        else
            x[] = valInt(da.x) + div(valInt(da.w) - w[], 2)
            y[] = valInt(da.y) + div(valInt(da.h) - h[], 2)
        end
        SDL_SetNumberProperty(props, SDL_PROP_WINDOW_CREATE_X_NUMBER, x[])
        SDL_SetNumberProperty(props, SDL_PROP_WINDOW_CREATE_Y_NUMBER, y[])
        win = SDL_CreateWindowWithProperties(props)
        SDL_DestroyProperties(props)
    end

    if win != C_NULL
        renderer = SDL_CreateRenderer(win, C_NULL)
        @pceassert renderer != C_NULL
        SDL_RenderPresent(renderer)    # Probably temporary

        f = sdl_frame(fr, true)
        f.ws_window = win
        f.ws_renderer = renderer
        f.ws_id = SDL_GetWindowID(win)
        @static if Sys.iswindows()
            f.hwnd = SDL_GetPointerProperty(
                SDL_GetWindowProperties(win), SDL_PROP_WINDOW_WIN32_HWND_POINTER, C_NULL
            )
        end

        @DEBUG NAME_sdl Cprintf("Registered window %p with id %d\n", win, Int(f.ws_id))

        ws_draw_frame(fr)
        SDL_ShowWindow(win)
        focusable && SDL_RaiseWindow(win)

        return SUCCEED
    end

    return errorPce(fr, NAME_xOpen, fr.display)
end

# PORT: sdlframe.c wsid_to_frame
"""
Translate a SDL window id into a frame object.  For now this simply walks all frames.  That may actually be good enough,
especially if we would cache the frame that got the last event.
"""
function wsid_to_frame(id::Integer)::Union{Nothing, FrameObj}
    dm = TheDisplayManager()
    local c1, c2

    @for_cell c1 dm.members begin
        d = DisplayObj(c1.value)

        @for_cell c2 d.frames begin
            fr = FrameObj(c2.value)

            if !onFlag(fr, F_FREED | F_FREEING)
                f = sdl_frame(fr, false)
                f !== nothing && f.ws_id == id && return fr
            end
        end
    end

    return nothing
end

# PORT: sdlframe.c frame_displayed
@pce function frame_displayed(fr::FrameObj, val::BoolObj)::Bool
    local cell

    @for_cell cell fr.members begin
        sendPCE(cell.value, NAME_displayed, val)
    end

    return true
end

# PORT: sdlframe.c report_stray_subwindow
"""
Say that `sub` sits in the <-subwindows of `sw` while its <-device chain says otherwise, naming what it does hang under.  A
window that is erased from its device, or moved to one held by another window, should be uncreated and taken out of the chain;
that it was not is a bug in whoever moved it, but the drawing code is the wrong place to die over one.  Reported once per
window: this runs on every repaint.
"""
@pce function report_stray_subwindow(sw::PceWindow, sub::PceWindow, me::PceAny)::Nothing
    S_sdlframe.reported !== nothing && S_sdlframe.reported == sub && return nothing
    S_sdlframe.reported = instance(sub)

    Cprintf(
        "xpce: %s is in the <-subwindows of %s, but its <-device chain ends at %s (<-parent = %s).  Not drawing it.\n",
        pp(sub), pp(sw), pp(me), pp(sub.parent)
    )
    gr = Graphical(sub)
    while notNil(gr.device)
        Cprintf("\t%s is displayed on %s\n", pp(gr), pp(gr.device))
        gr = Graphical(gr.device)
    end
    return nothing
end

# PORT: sdlframe.c ws_window_frame_position_
"""
Find the x,y offset of a window, possibly the frame itself, a direct window, a window inside a decorator or a subwindow of
some other window, relative to the frame.  Answers `false` if `window` is not displayed on `fr`.
"""
@pce function ws_window_frame_position_(
    window::PceAny, fr::FrameObj, ox::Ref{Float32}, oy::Ref{Float32}
)::Bool
    window == instance(fr) && return true
    instanceOfObject(window, GD.ClassFrame) && return false

    if instanceOfObject(window, GD.ClassWindow)
        sw = PceWindow(window)
        if notNil(sw.frame)
            if sw.frame == fr
                ox[] += valNum(sw.area.x)
                oy[] += valNum(sw.area.y)
                return true
            end
            return false
        end

        x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
        if notNil(sw.parent)
            me = Ref{Device}(DEFAULT)
            get_absolute_xy_graphical(sw, me, x, y)
            if me[] != sw.parent
                report_stray_subwindow(sw.parent, sw, me[])
                return false
            end
            ox[] += valNum(x[])
            oy[] += valNum(y[])
            return ws_window_frame_position_(sw.parent, fr, ox, oy)
        end

        if instanceOfObject(sw.device, GD.ClassWindowDecorator)
            ox[] += valNum(sw.area.x)
            oy[] += valNum(sw.area.y)

            return ws_window_frame_position_(sw.device, fr, ox, oy)
        end

        # A pane lives on a device inside another window -- see class tab_frame in library(tab_frame) -- and <-parent only
        # says which window it was created inside, which is nothing until it has been.  Walk the device chain to the window it
        # is drawn in and go on from there.
        if notNil(sw.device)
            me = Ref{Device}(DEFAULT)

            if get_absolute_xy_graphical(sw, me, x, y) &&
                instanceOfObject(me[], GD.ClassWindow)
                ox[] += valNum(x[])
                oy[] += valNum(y[])

                return ws_window_frame_position_(me[], fr, ox, oy)
            end
        end
    end

    Cprintf("ws_window_frame_position(%s) failed\n", pp(window))
    return false
end

# PORT: sdlframe.c ws_window_frame_position
@pce function ws_window_frame_position(window::PceAny, fr::FrameObj, ox::Ref, oy::Ref)::Bool
    x, y = Ref(Float32(ox[])::Float32), Ref(Float32(oy[])::Float32)
    if ws_window_frame_position_(window, fr, x, y)
        ox[] = x[]
        oy[] = y[]
        return true
    end

    return false
end

# PORT: sdlframe.c Area2FRect
Area2FRect(a) = SDL_FRect(valNum(a.x), valNum(a.y), valNum(a.w), valNum(a.h))
# PORT: sdlframe.c AreaSize2FRect
AreaSize2FRect(a) = SDL_FRect(0.0f0, 0.0f0, valNum(a.w), valNum(a.h))
# PORT: sdlframe.c scaleFRect
"C changes `r`; here the scaled rectangle is the answer."
scaleFRect(r::SDL_FRect, scale::Float32) =
    SDL_FRect(r.x * scale, r.y * scale, r.w * scale, r.h * scale)

# PORT: sdlframe.c foffset
struct foffset
    x::Float32
    y::Float32
end

# PORT: sdlframe.c resize_draw_ctx
struct resize_draw_ctx
    frame::FrameObj
    colour::Colour                     # tile.separator_colour
    pen::Float32                       # tile.separator_pen
end

# PORT: sdlframe.c set_draw_colour
@pce function set_draw_colour(wfr::ws_frame, colour::Colour)::Nothing
    c = pceColour2SDL_Color(colour)

    SDL_SetRenderDrawColor(wfr.ws_renderer, c.r, c.g, c.b, c.a)
    return nothing
end

# PORT: sdlframe.c ws_draw_resize_area_frame
"""
Draw a line of tile.separator_pen in the middle of the gap.  The gap itself is filled by ws_draw_frame(), see
gapColourFrame().
"""
function ws_draw_resize_area_frame(dc::resize_draw_ctx, t_, x, y, w, h)::Nothing
    ASSERT_SDL_MAIN()
    t = TileObj(t_)
    wfr::ws_frame = dc.frame.ws_ref
    scale::Float32 = SDL_GetWindowPixelDensity(wfr.ws_window)
    r = separator_rect(
        TileObj(t.super).orientation == NAME_horizontal, dc.pen, scale, x, y, w, h
    )

    set_draw_colour(wfr, dc.colour)
    SDL_RenderFillRect(wfr.ws_renderer, Ref(r))

    return nothing                     # continue
end
"The rectangle C computes in the middle of ws_draw_resize_area_frame()."
function separator_rect(
    horizontal::Bool, dcpen::Float32, scale::Float32, x, y, w, h
)::SDL_FRect
    rintf(v) = round(Float32(v))
    pen = rintf(dcpen * scale)
    if pen < 1
        pen = 1.0f0
    end

    if horizontal
        return SDL_FRect(
            rintf((valNum(x) + valNum(w) / 2.0) * scale - pen / 2),
            rintf(valNum(y) * scale),
            pen, rintf(valNum(h) * scale)
        )
    else
        return SDL_FRect(
            rintf(valNum(x) * scale),
            rintf((valNum(y) + valNum(h) / 2.0) * scale - pen / 2),
            rintf(valNum(w) * scale), pen
        )
    end
end

# PORT: sdlframe.c ws_draw_resize_frame
"The separators in the gaps between the tiles that can be resized"
@pce function ws_draw_resize_frame(fr::FrameObj)::Nothing
    ASSERT_SDL_MAIN()
    tile = getTileFrame(fr)

    if tile !== nothing
        pen = getClassVariableValueObject(tile, NAME_separatorPen)
        colour = getClassVariableValueObject(tile, NAME_separatorColour)

        if pen !== nothing && isInteger(pen) && valNum(pen) > 0
            dc = resize_draw_ctx(
                fr,
                if colour !== nothing && instanceOfObject(colour, GD.ClassColour)
                    Colour(colour)
                else
                    fr.display.foreground
                end,
                valNum(pen)
            )

            forResizeAreaTile(tile, ws_draw_resize_area_frame, dc)
        end
    end
    return nothing
end

# PORT: sdlframe.c subwindow_offset
"""
Where the coordinate system of `sub`, a subwindow of `sw`, starts relative to the origin of `sw`.

get_absolute_xy_graphical() answers the position of `sub` itself, which already includes its <-area.  The routines below add
the area again when they place the window, so take it out here.  The two are the same only while a subwindow sits in the
top-left corner of its device, which is what class window_tab does and class tab_frame (see library(tab_frame)) does not.

Answers `false` if `sub` does not hang under `sw` after all, in which case there is no offset to be had and it must not be
drawn.
"""
@pce function subwindow_offset(
    sw::PceWindow, sub::PceWindow, ox::Ref{Float32}, oy::Ref{Float32}
)::Bool
    me = Ref{Device}(DEFAULT)
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    get_absolute_xy_graphical(sub, me, x, y)
    if me[] != sw
        report_stray_subwindow(sw, sub, me[])
        return false
    end

    ox[] = valInt(x[]) - valInt(sub.area.x)
    oy[] = valInt(y[]) - valInt(sub.area.y)

    return true
end

# PORT: sdlframe.c window_group_opacity
"""
How far a window and everything drawn inside it is faded.  A window that has scrollbars or a label is wrapped in a
window_decorator and the two are one thing to the user, so <-opacity of either fades both: library(pane_frame) sets it on the
pane, which is the window inside.  See ws_draw_window().
"""
@pce function window_group_opacity(sw::PceWindow)::Float64
    op = Float64(valNum(sw.opacity))

    if instanceOfObject(sw, GD.ClassWindowDecorator)
        op *= valNum(WindowDecorator(sw).window.opacity)
    end

    return op
end

# PORT: sdlframe.c ws_draw_window
"""
Draw one window of `fr` and the windows it holds.  `off` is where the window sits in the frame, `opacity` the alpha to draw
this window and its children with; see window_group_opacity().
"""
@pce function ws_draw_window(
    fr::FrameObj, sw::PceWindow, off::foffset, opacity::Float64
)::Nothing
    wsw = sw.ws_ref::Union{Nothing, WsWindow}
    wsw === nothing && return nothing
    wfr::ws_frame = fr.ws_ref

    ASSERT_SDL_MAIN()
    a = sw.area

    # A window may be laid out with no room at all: a dialog holding only a menu_bar that is shown natively asks for no
    # height -- see the comment at non_empty_tiles() in src/win/tile.c.  It has nothing to show, and drawing it anyway shows
    # something.
    (valInt(a.w) <= 0 || valInt(a.h) <= 0) && return nothing

    scale::Float32 = SDL_GetWindowPixelDensity(wfr.ws_window)
    at = Area2FRect(a)
    dstrect = Ref(scaleFRect(SDL_FRect(at.x + off.x, at.y + off.y, at.w, at.h), scale))
    @DEBUG NAME_sdl Cprintf(
        "Draw %s in %s %d %d %d %d\n",
        pp(sw), pp(fr), valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h)
    )

    bg = pceColour2SDL_Color(sw.background)

    cairo_surface_flush(wsw.backing)
    width = cairo_image_surface_get_width(wsw.backing)
    height = cairo_image_surface_get_height(wsw.backing)
    stride = cairo_image_surface_get_stride(wsw.backing)
    data = cairo_image_surface_get_data(wsw.backing)

    # Uploading the backing is the expensive part of drawing a frame.  A new texture must be filled completely; an existing one
    # only needs the region the redraw changed.  See ws_dirty_window().
    if wsw.texture == C_NULL
        wsw.texture = SDL_CreateTexture(
            wfr.ws_renderer, SDL_PIXELFORMAT_ARGB8888, SDL_TEXTUREACCESS_STREAMING, width,
            height
        )
        SDL_SetTextureBlendMode(wsw.texture, SDL_BLENDMODE_BLEND)
        SDL_UpdateTexture(wsw.texture, C_NULL, data, stride)
    else
        for i in 1:(wsw.ndirty)
            r = wsw.dirty[i]

            SDL_UpdateTexture(
                wsw.texture, Ref(r), data + Int(r.y) * stride + Int(r.x) * 4, stride
            )
        end
    end
    wsw.ndirty = 0

    if instanceOfObject(sw, GD.ClassSdlWindow)           # GPU layers under Cairo
        sdl_draw_layers(fr, sw, dstrect[], scale, opacity)
    end
    SDL_SetTextureAlphaModFloat(wsw.texture, Float32(opacity))
    SDL_RenderTexture(wfr.ws_renderer, wsw.texture, C_NULL, dstrect)
    if wfr.flash_end_ms != 0 && SDL_GetTicks() < wfr.flash_end_ms
        lum = trunc(Int, 0.299f0 * bg.r + 0.587f0 * bg.g + 0.114f0 * bg.b)
        v = lum > 128 ? 0 : 255        # dark on light, light on dark
        SDL_SetRenderDrawBlendMode(wfr.ws_renderer, SDL_BLENDMODE_BLEND)
        SDL_SetRenderDrawColor(wfr.ws_renderer, v, v, v, 128)
        if wfr.flash_rect.w > 0.0f0
            isect = Ref(SDL_FRect(0, 0, 0, 0))
            if SDL_GetRectIntersectionFloat(dstrect, Ref(wfr.flash_rect), isect)
                SDL_RenderFillRect(wfr.ws_renderer, isect)
            end
        else
            SDL_RenderFillRect(wfr.ws_renderer, dstrect)
        end
        SDL_SetRenderDrawBlendMode(wfr.ws_renderer, SDL_BLENDMODE_NONE)
    end

    if instanceOfObject(sw, GD.ClassWindowDecorator)
        off2 = foffset(off.x + valNum(a.x), off.y + valNum(a.y))
        ws_draw_window(fr, WindowDecorator(sw).window, off2, opacity)
    end
    if notNil(sw.subwindows) && !emptyChain(sw.subwindows)
        local cell

        @for_cell cell sw.subwindows begin
            sub = PceWindow(cell.value)
            sx, sy = Ref(0.0f0), Ref(0.0f0)

            if subwindow_offset(sw, sub, sx, sy)
                suboff = foffset(
                    off.x + Float32(valInt(a.x)) + sx[], off.y + Float32(valInt(a.y)) + sy[]
                )
                @DEBUG NAME_sdl Cprintf(
                    "Drawing subwindow %s of %s at %f,%f\n",
                    pp(sub), pp(sw), Float64(suboff.x), Float64(suboff.y)
                )

                ws_draw_window(fr, sub, suboff, opacity * window_group_opacity(sub))
            end
        end
    end
    return nothing
end

# PORT: sdlframe.c reset_texture_window
"""
The renderer lost the contents of its textures (SDL_EVENT_RENDER_TARGETS_RESET) or the device holding them
(SDL_EVENT_RENDER_DEVICE_RESET).  We normally upload no more than what a redraw changed, so the textures must be thrown away
and filled from the backing surfaces again.
"""
@pce function reset_texture_window(sw::PceWindow)::Nothing
    wsw = sw.ws_ref::Union{Nothing, WsWindow}

    if wsw !== nothing
        if wsw.texture != C_NULL
            ASSERT_SDL_MAIN()
            SDL_DestroyTexture(wsw.texture)
            wsw.texture = C_NULL
        end
        ws_dirty_all_window(sw)
    end

    if instanceOfObject(sw, GD.ClassWindowDecorator)
        reset_texture_window(WindowDecorator(sw).window)
    end
    if notNil(sw.subwindows)
        local cell

        @for_cell cell sw.subwindows begin
            reset_texture_window(cell.value)
        end
    end
    return nothing
end

# PORT: sdlframe.c ws_reset_textures
function ws_reset_textures()::Nothing
    dm = TheDisplayManager()
    local c1, c2, c3

    @for_cell c1 dm.members begin
        d = DisplayObj(c1.value)

        @for_cell c2 d.frames begin
            fr = FrameObj(c2.value)

            if ws_created_frame(fr)
                sdl_frame_free_textures(fr)
                @for_cell c3 fr.members begin
                    reset_texture_window(c3.value)
                end

                ws_draw_frame(fr)
            end
        end
    end
    return nothing
end

# PORT: sdlframe.c render_frame
"Render the frame without presenting it"
@pce function render_frame(fr::FrameObj)::Nothing
    wfr::ws_frame = fr.ws_ref

    @DEBUG NAME_sdl Cprintf("BEGIN ws_draw_frame(%s)\n", pp(fr))
    sdl_render_canvases(fr)            # off-screen first
    if (SDL_GetWindowFlags(wfr.ws_window) & SDL_WINDOW_TRANSPARENT) != 0
        SDL_SetRenderDrawColor(wfr.ws_renderer, 0, 0, 0, 0)
    else
        set_draw_colour(wfr, borderColourFrame(fr))
    end
    SDL_RenderClear(wfr.ws_renderer)
    if (SDL_GetWindowFlags(wfr.ws_window) & SDL_WINDOW_TRANSPARENT) == 0
        x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)      # the gaps inside the border

        if innerAreaFrame(fr, x, y, w, h)
            scale::Float32 = SDL_GetWindowPixelDensity(wfr.ws_window)
            r = SDL_FRect(x[] * scale, y[] * scale, w[] * scale, h[] * scale)

            set_draw_colour(wfr, gapColourFrame(fr))
            SDL_RenderFillRect(wfr.ws_renderer, Ref(r))
        end
    end
    local cell

    @for_cell cell fr.members begin
        sw = PceWindow(cell.value)

        ws_draw_window(fr, sw, foffset(0.0f0, 0.0f0), window_group_opacity(sw))
    end
    ws_draw_resize_frame(fr)
    return nothing
end

# PORT: sdlframe.c ws_draw_frame
@pce function ws_draw_frame(fr::FrameObj)::Bool
    ws_created_frame(fr) || return false

    wfr::ws_frame = fr.ws_ref
    ASSERT_SDL_MAIN()

    ofr = setUpdatingFrame(fr)         # see isUpdatingConsoleStream(); SYNC 11.0.4: d4049f59b
    render_frame(fr)
    SDL_RenderPresent(wfr.ws_renderer)
    if wfr.resized_ns != 0 && wfr.resize_cost_ns == 0      # see defer_resize(); SYNC 11.0.4: b8013101f
        wfr.resize_cost_ns = SDL_GetTicksNS() - wfr.resized_ns + 1
    end
    @DEBUG NAME_sdl Cprintf("END ws_draw_frame(%s)\n", pp(fr))
    setUpdatingFrame(ofr)

    return true
end

# PORT: sdlframe.c ws_rendered_image_frame
"""
What the renderer draws for the frame, read back from it.  Unlike <-image, which composites the windows using Cairo, this
shows what goes to the screen, including sdl_layer objects drawn by the GPU.  Used for testing.
"""
@pce function ws_rendered_image_frame(fr::FrameObj)::PceAny
    ws_created_frame(fr) || return nothing

    wfr::ws_frame = fr.ws_ref
    ASSERT_SDL_MAIN()

    render_frame(fr)
    s = SDL_RenderReadPixels(wfr.ws_renderer, C_NULL)
    SDL_RenderPresent(wfr.ws_renderer)
    if s == C_NULL
        errorPce(fr, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))
        return nothing
    end

    image = newObject(GD.ClassImage, NIL, ONE, ONE, NAME_pixmap)
    rc = ws_set_image_pixels(image, s)
    SDL_DestroySurface(s)

    return rc ? image : nothing
end

# PORT: sdlframe.c flash_end_callback
# SYNC: 11.1.0 xpce 0baa5a6df
"Runs in the timer thread of SDL: does not touch the frame here. ws_flash_area_window() took a reference on it."
function flash_end_callback(userdata::Ptr{Cvoid}, id::SDL_TimerID, interval::UInt32)::UInt32
    ev = Ref(event_of(SDL_UserEvent(MY_EVENT_FLASH_END, 0, 0, 0, 0, userdata, C_NULL)))
    SDL_PushEvent(ev)                  # handler releases the reference
    return 0                           # one-shot
end

# PORT: sdlframe.c ws_redraw_changed_frames
function ws_redraw_changed_frames()::Nothing
    if isdefined(GD, :ChangedFrames) && !emptyChain(GD.ChangedFrames)
        local cell

        @for_cell cell GD.ChangedFrames begin
            fr = FrameObj(cell.value)
            @static if Sys.iswindows()
                wfr = fr.ws_ref::Union{Nothing, WsFrame}
                if wfr !== nothing && wfr.hwnd != C_NULL
                    @DEBUG NAME_sdl Cprintf("Invalidate %p\n", wfr.hwnd)
                    @ccall "user32".InvalidateRect(
                        wfr.hwnd::Ptr{Cvoid}, C_NULL::Ptr{Cvoid}, 0::Cint
                    )::Cint
                end
            else
                ws_draw_frame(fr)
            end
            deleteChain(GD.ChangedFrames, fr)
        end
    end
    return nothing
end

# ── live resize ─────────────────────────────────────────────────────────────────────────────────────────

# On MacOS and Windows the OS runs a modal event loop while the user drags a window border (Cocoa's resize tracking loop,
# Win32's WM_ENTERSIZEMOVE loop).  Our main loop is blocked inside SDL_WaitEvent() (see ws_dispatch()) for the whole drag, so
# the SDL_EVENT_WINDOW_RESIZED and SDL_EVENT_WINDOW_EXPOSED events SDL generates from inside that loop are queued but not
# processed: the window only gets its new content after the user releases the mouse.  MacOS meanwhile stretches the last Metal
# drawable and Windows pads with black.  X11 and Wayland have no modal loop, so there resizing is immediate.
#
# SDL_AddEventWatch() callbacks run at SDL_PushEvent() time, i.e., on the main thread from inside the modal loop, which is our
# only chance to react.  SDL meets us half way: while a live resize is in progress it runs a ~60Hz timer calling
# SDL_OnWindowLiveResizeUpdate(), which posts SDL_EVENT_WINDOW_EXPOSED for applications that (like us) do not use the
# SDL_AppIterate() callback API.
#
# Note that events handled here are still added to the queue.  We record the timestamp of the last one we processed in the frame
# so that sdl_live_resize_handled() can drop them when the main loop gets to run again.  Without that, a three second drag ends
# in a replay of some 200 full repaints.

# PORT: sdlframe.c live_resize_event
function live_resize_event(ev::SDL_Event)::Bool
    return event_type(ev) == SDL_EVENT_WINDOW_RESIZED ||
           event_type(ev) == SDL_EVENT_WINDOW_EXPOSED
end

# PORT: sdlframe.c live_resize_watch
# (C compiles it for MacOS and Windows only, where it is used; here it is defined everywhere, for its test)
function live_resize_watch(closure::Ptr{Cvoid}, evp::Ptr{SDL_Event})::Bool
    ev = unsafe_load(evp)

    # (*) The watch runs at SDL_PushEvent() time, so an SDL call made while we are painting -- SDL_SetWindowSize() from a
    # `frame ->size' that a ->compute or a ->_redraw_area asks for, say -- arrives here with a drawing context open on a
    # window.  Laying out and painting from under that context paints the window a second time inside its own redraw, clipped to
    # what the outer one was given, and a window that the layout resizes has the backing store its open context draws into
    # destroyed by ws_geometry_window().  The event stays in the queue, so the main loop deals with it when the paint is done.
    #
    # (**) More generally, the modal loop runs from ws_dispatch(), which waits for events without holding the xpce lock.  If we hold
    # it, the event comes from an SDL call made by xpce itself.  On Wayland, SDL_SetWindowTitle() makes libdecor commit the
    # decoration, which posts window events.  `frame ->label` is sent from the callbacks of a terminal_image that parses the output
    # of its client: painting then paints the terminal halfway through, e.g., showing the caret where it was before the prompt.
    # SYNC: 11.1.0 xpce 30aaf69f2

    if !live_resize_event(ev) ||
        !SDL_IsMainThread() ||     # watches may be called from any thread
        S_sdlframe.in_live_resize != 0 ||
        getRedrawing() ||          # we are painting; see (*)
        (GD.XPCE_mt && pceMTOwnsLock())        # xpce is busy; see (**)
        return true
    end

    S_sdlframe.in_live_resize += 1
    if pceMTTryLock()                  # blocking would freeze the modal loop
        wev = event_as(SDL_WindowEvent, ev)
        fr = wsid_to_frame(wev.windowID)
        wfr = fr !== nothing ? fr.ws_ref::Union{Nothing, WsFrame} : nothing

        if wfr !== nothing && ws_created_frame(fr)
            dm = TheDisplayManager()
            test_queue = dm.test_queue

            mark = markAnswerStack()
            if event_type(ev) == SDL_EVENT_WINDOW_RESIZED
                sdl_frame_event(ev)    # update the area and run the tile layout
            end
            dm.test_queue = OFF        # the queue cannot drain in the modal loop
            RedrawDisplayManager(dm)
            dm.test_queue = test_queue
            if isdefined(GD, :ChangedFrames)
                deleteChain(GD.ChangedFrames, fr)        # paint it here and now, rather
            end
            ws_draw_frame(fr)          # than through WM_PAINT on Windows
            ws_redraw_changed_frames() # other frames, if any
            rewindAnswerStack(mark, NIL)
            wfr.live_ts = wev.timestamp
        end
        pceMTUnlock()
    end
    S_sdlframe.in_live_resize -= 1

    return true                        # ignored for event watches
end

# PORT: sdlframe.c sdl_start_live_resize_watch
# SYNC 11.0.4: d518f940c
"""
Only for the platforms that have a modal loop.  On X11 and Wayland the watch would run from SDL's own event pump in ws_dispatch(),
which runs unlocked.  On Wayland that pump delivers the RESIZED and EXPOSED events of a size change from inside SDL's configure
handler, before SDL acknowledges the size.  We then painted the frame twice (once per event) and the throttle below never applied.
With a slow repaint the compositor's resize stalls ("not responding").
"""
function sdl_start_live_resize_watch()::Nothing
    @static if Sys.isapple() || Sys.iswindows()
        SDL_AddEventWatch(
            @cfunction(live_resize_watch, Bool, (Ptr{Cvoid}, Ptr{SDL_Event})), C_NULL
        )
    end
    return nothing
end

# ── S13X32: sdlframe.c from line 1267 to its end ────────────────────────────────────────────────────────

# PORT: sdlframe.c MainWindow
MainWindow(fr::FrameObj)::PceAny =
    isNil(fr.members.head) ? convert(PceAny, fr) : fr.members.head.value

# PORT: sdlframe.c sdl_live_resize_handled
"""
Did live_resize_watch() already deal with this event?  Called from the normal dispatch loop with the xpce lock held. Answers true if
the event may be discarded.
"""
function sdl_live_resize_handled(ev::SDL_Event)::Bool
    if live_resize_event(ev)
        wev = event_as(SDL_WindowEvent, ev)
        fr = wsid_to_frame(wev.windowID)
        wfr = fr !== nothing ? fr.ws_ref::Union{Nothing, WsFrame} : nothing

        wfr !== nothing && wfr.live_ts != 0 && wev.timestamp <= wfr.live_ts && return true
    end

    return false
end

# ── RESIZE THROTTLE ─────────────────────────────────────────────────────────────────────────────────────

# SYNC 11.0.4: b8013101f, d518f940c
# While the user drags the edge of a window, the window system sends us its new sizes.  X11 sends them without waiting for us, and we
# see the most recent one after a slow repaint.  A Wayland compositor waits for a frame of the size it gave us before it gives us the
# next one (SDL acknowledges only the most recent size, at the next frame callback).  If laying out and painting the window takes
# longer than a frame of the display, every step of the drag thus waits for it, and the window falls behind the pointer.
#
# Therefore, if a size arrives sooner after the previous one we applied than twice the time it took to lay out and paint for that one,
# we leave the frame as it is: SDL sends an exposure along with the size, for which we present the windows as they are (see
# ws_draw_frame()), which gives the compositor its frame at once.  A timer applies the size the window has by then.  A window that is
# cheap to repaint is never deferred; an expensive one follows the pointer at about half of our time.
#
# Not from live_resize_watch(): on Windows and MacOS the timer event would only be handled after the user releases the window edge.

# PORT: sdlframe.c window_size
function window_size(fr::FrameObj, w::Ref{Cint}, h::Ref{Cint})::Nothing
    wfr::ws_frame = fr.ws_ref

    SDL_GetWindowSize(wfr.ws_window, w, h)                 # O_HDPX is not defined
    return nothing
end

# PORT: sdlframe.c apply_window_size
function apply_window_size(fr::FrameObj)::Bool
    wfr::Union{Nothing, ws_frame} = fr.ws_ref
    w, h = Ref{Cint}(0), Ref{Cint}(0)

    (wfr === nothing || wfr.ws_window == C_NULL) && return true
    window_size(fr, w, h)
    new_w, new_h = Int(w[]), Int(h[])

    if new_w != valInt(fr.area.w) || new_h != valInt(fr.area.h)
        wfr.resized_ns = SDL_GetTicksNS()
        wfr.resize_cost_ns = 0         # set by ws_draw_frame()
        a = fr.area
        @assign a w toInt(new_w)
        @assign a h toInt(new_h)

        sendPCE(fr, NAME_resize)
    end

    return true
end

# PORT: sdlframe.c resize_timer_callback
"Runs in the timer thread of SDL. defer_resize() took a reference on the frame."
function resize_timer_callback(
    userdata::Ptr{Cvoid}, id::SDL_TimerID, interval::UInt32
)::UInt32
    ev = Ref(event_of(SDL_UserEvent(MY_EVENT_RESIZE, 0, 0, 0, 0, userdata, C_NULL)))
    SDL_PushEvent(ev)
    return 0                           # one-shot
end

# PORT: sdlframe.c defer_resize
function defer_resize(fr::FrameObj)::Bool
    wfr::Union{Nothing, ws_frame} = fr.ws_ref

    (wfr === nothing || wfr.resized_ns == 0) && return false
    wfr.resize_timer && return true    # the timer will apply it

    now = SDL_GetTicksNS()
    cost = wfr.resize_cost_ns
    next = wfr.resized_ns + 2 * cost

    (cost == 0 || now >= next) && return false             # not painted yet: nothing to go by

    ms = div(next - now + 999999, 1000000) % UInt32
    addCodeReference(fr)               # released by sdl_deferred_resize()
    callback = @cfunction(resize_timer_callback, UInt32, (Ptr{Cvoid}, SDL_TimerID, UInt32))
    if SDL_AddTimer(ms, callback, object_pointer(fr)) == 0
        delCodeReference(fr)
        return false
    end
    wfr.resize_timer = true
    @DEBUG NAME_sdl Cprintf("%s: deferred resize by %ums\n", pp(fr), ms)

    return true
end

# PORT: sdlframe.c sdl_deferred_resize
"Handle MY_EVENT_RESIZE: apply the size of the window, which is the last one the window system gave us."
@pce function sdl_deferred_resize(obj::PceAny)::Nothing
    if !onFlag(obj, F_FREED | F_FREEING) && instanceOfObject(obj, GD.ClassFrame)
        fr = FrameObj(obj)
        wfr::Union{Nothing, ws_frame} = fr.ws_ref

        if wfr !== nothing
            wfr.resize_timer = false
            pceMTLock()
            apply_window_size(fr)
            pceMTUnlock()
        end
    end
    delCodeReference(obj)
    return nothing
end

# PORT: sdlframe.c sdl_frame_event
"True when processed. See https://wiki.libsdl.org/SDL3/SDL_WindowEvent"
function sdl_frame_event(ev::SDL_Event)::Bool
    type = event_type(ev)
    if type == SDL_EVENT_RENDER_TARGETS_RESET || type == SDL_EVENT_RENDER_DEVICE_RESET
        ws_reset_textures()
        return true
    end

    wev = event_as(SDL_WindowEvent, ev)
    fr = wsid_to_frame(wev.windowID)

    if fr !== nothing
        if type == SDL_EVENT_WINDOW_CLOSE_REQUESTED
            destroyCompleterFrame(fr) && return true       # Wayland closes a popup if the user clicks outside it

            msg = checkType(
                getValueSheet(fr.wm_protocols, NAME_WM_DELETE_WINDOW), GD.TypeCode, fr
            )
            if msg !== nothing
                return forwardReceiverCode(msg, fr, MainWindow(fr))
            else
                return sendPCE(fr, NAME_destroy)
            end
        elseif type == SDL_EVENT_WINDOW_SHOWN
            @DEBUG NAME_sdl Cprintf("Mapped %s\n", pp(fr))
            wfr = fr.ws_ref::Union{Nothing, WsFrame}
            if wfr !== nothing
                did = SDL_GetDisplayForWindow(wfr.ws_window)
                dsp = dsp_id_to_display(did)
                if dsp !== nothing && dsp != fr.display
                    @DEBUG NAME_display Cprintf("Opened %s on %s\n", pp(fr), pp(dsp))
                    @assign fr display dsp
                end
                sync_frame_position(fr, wfr.ws_window)
            end
            return frame_displayed(fr, ON)
        elseif type == SDL_EVENT_WINDOW_HIDDEN
            return true
        elseif type == SDL_EVENT_WINDOW_EXPOSED
            RedrawDisplayManager(TheDisplayManager())
            if isdefined(GD, :ChangedFrames)               # painted here; do not paint it; SYNC 11.0.4: be0404a32
                deleteChain(GD.ChangedFrames, fr)          # again from ws_dispatch()
            end
            return ws_draw_frame(fr)
        elseif type == SDL_EVENT_WINDOW_MOVED
            set_frame_position(fr, Int(wev.data1), Int(wev.data2))
            return true
        elseif type == SDL_EVENT_WINDOW_RESIZED
            # SYNC 11.0.4: b8013101f
            S_sdlframe.in_live_resize == 0 && defer_resize(fr) && return true
            return apply_window_size(fr)
        elseif type == SDL_EVENT_WINDOW_FOCUS_GAINED
            sw = ws_grabbing_window()

            ws_menubar_activate_frame(fr)                  # show this frame's native menu
            if sw !== nothing
                fr2 = getFrameWindow(sw, OFF)

                @DEBUG NAME_keyboard Cprintf(
                    "Input focus on %s (grabbing=%s on %s)\n", pp(fr), pp(sw), pp(fr2)
                )

                if fr2 != fr
                    SDL_StartTextInput((fr.ws_ref::WsFrame).ws_window)
                    return true
                end
            else
                @DEBUG NAME_keyboard Cprintf("Input focus on %s (not grabbing)\n", pp(fr))
            end
            rc = sendPCE(fr, NAME_inputFocus, ON)
            ws_restore_text_input(fr)
            return rc
        elseif type == SDL_EVENT_WINDOW_FOCUS_LOST
            acceleratorCuesFrame(fr, false)                # Alt-Tab: no Alt release
            focusLostCompleterFrame(fr)                    # before: it releases the grab
            sw = ws_grabbing_window()
            @DEBUG NAME_keyboard Cprintf(
                "Input focus lost for %s (grabbing=%s)\n", pp(fr), pp(sw)
            )
            if sw !== nothing && getFrameWindow(sw, OFF) != fr
                SDL_StopTextInput((fr.ws_ref::WsFrame).ws_window)
                return true
            end
            return sendPCE(fr, NAME_inputFocus, OFF)
        elseif type == SDL_EVENT_WINDOW_MOUSE_LEAVE
            ws_pointer_left_frame(fr)
            return true
        elseif type == SDL_EVENT_WINDOW_DISPLAY_CHANGED
            new_display = dsp_id_to_display(wev.data1)
            @DEBUG NAME_display Cprintf("%s moved to %s\n", pp(fr), pp(new_display))
            new_display === nothing && return true         # unknown or removed
            return sendPCE(fr, NAME_display, new_display)
        end
    end

    return false
end

# PORT: sdlframe.c ws_raise_frame
"Raise the specified frame above other windows."
@pce function ws_raise_frame(fr::FrameObj)::Nothing
    wfr = fr.ws_ref::Union{Nothing, WsFrame}
    if wfr !== nothing && wfr.ws_window != C_NULL
        ASSERT_SDL_MAIN()
        SDL_RaiseWindow(wfr.ws_window)
    end
end

# PORT: sdlframe.c ws_frame_has_input_focus
"""
Does the window system consider this frame to have the keyboard?

`frame <-input_focus' is kept up to date from the FOCUS_GAINED and FOCUS_LOST events, which can be missed: they are not sent when the
window that has the focus already had it.  This is the truth to fall back on.
"""
@pce function ws_frame_has_input_focus(fr::FrameObj)::Bool
    wfr = fr.ws_ref::Union{Nothing, WsFrame}

    SDL_IsMainThread() || return false # only the main thread may ask; taking our own word for it is the safe answer

    return wfr !== nothing && wfr.ws_window != C_NULL &&
           SDL_GetKeyboardFocus() == wfr.ws_window
end

# PORT: sdlframe.c ws_frame_cursor
"In SDL, the cursor is global for the application, i.e., it is _not_ set for a window."
@pce function ws_frame_cursor(fr::FrameObj, cursor::PceAny)::Nothing
    ws_busy_cursor() && return nothing # covers every frame

    ws_set_cursor(cursor)              # the frame may have none
end

# PORT: sdlframe.c ws_enable_text_input
"Enable/disable the (virtual) keyboard for the window in which gr is displayed."
@pce function ws_enable_text_input(gr::Graphical, enable::BoolObj)::status
    fr = getFrameGraphical(gr)
    if fr !== nothing
        wfr = fr.ws_ref::Union{Nothing, WsFrame}

        if wfr !== nothing && wfr.ws_window != C_NULL
            ASSERT_SDL_MAIN()
            @DEBUG NAME_keyboard Cprintf(
                "ws_enable_text_input() %s -> %s: %s\n", pp(gr), pp(fr), pp(enable)
            )
            wfr.text_input = isOn(enable)                  # what we must restore below
            if isOn(enable)
                return SDL_StartTextInput(wfr.ws_window)
            else
                return SDL_StopTextInput(wfr.ws_window)
            end
        end
    end

    return false
end

# PORT: sdlframe.c ws_restore_text_input
"""
Put the platform text input state back to what xpce last asked for.

Called when the frame regains the keyboard.  `frame ->input_focus' is edge triggered: a frame that already believes it has the focus
runs neither ->input_focus nor, through it, ws_enable_text_input(), so nothing re-issues SDL_StartTextInput().  FOCUS_LOST above does
stop text input while a window of _another_ frame holds a grab, leaving xpce's idea of the focus alone on purpose.  If that grab is
gone when the focus returns -- a confirmer, a popup or a completer that closed while we were away -- the frame is left looking
focussed, caret and all, while SDL sends no SDL_EVENT_TEXT_INPUT for it: typing printable characters does nothing, and only taking the
focus away and back (which does change ->input_focus) revives it.
"""
@pce function ws_restore_text_input(fr::FrameObj)::Nothing
    wfr = fr.ws_ref::Union{Nothing, WsFrame}

    if wfr !== nothing && wfr.ws_window != C_NULL
        ASSERT_SDL_MAIN()
        if wfr.text_input != SDL_TextInputActive(wfr.ws_window)
            @DEBUG NAME_keyboard Cprintf(
                "ws_restore_text_input() %s: %s\n", pp(fr), wfr.text_input ? "on" : "off"
            )
            if wfr.text_input
                SDL_StartTextInput(wfr.ws_window)
            else
                SDL_StopTextInput(wfr.ws_window)
            end
        end
    end
end

# PORT: sdlframe.c ws_frame_bb
"Retrieve the bounding box of the specified frame."
@pce function ws_frame_bb(
    fr::FrameObj, x::Ref{Int}, y::Ref{Int}, w::Ref{Int}, h::Ref{Int}
)::status
    x[] = valInt(fr.area.x)
    y[] = valInt(fr.area.y)
    w[] = valInt(fr.area.w)
    h[] = valInt(fr.area.h)

    return true
end

# PORT: sdlframe.c MIN_VISIBLE
const MIN_VISIBLE = 32                 # pixels that must be visible
# PORT: sdlframe.c WIN_NOMOVE
const WIN_NOMOVE = 0x1
# PORT: sdlframe.c WIN_NOSIZE
const WIN_NOSIZE = 0x2

"""
C's `sscanf(s, fmt, ...)` for the formats of ws_x_geometry_frame(): a `Char` is a character of the format, a `Ref{Int}` is `%d` and a
`Ref{String}` is `%[+-]`. Answers the number of conversions; what was converted before a mismatch is stored, as in C.
"""
function geometry_scan(s::String, items...)::Int
    b = codeunits(s)
    len = length(b)
    i, n = 1, 0
    for item in items
        if item isa Char
            i <= len && b[i] == UInt8(item) || return n
            i += 1
        elseif item isa Ref{Int}
            while i <= len && (b[i] == 0x20 || 0x09 <= b[i] <= 0x0d)
                i += 1
            end
            from = i
            i <= len && (b[i] == UInt8('+') || b[i] == UInt8('-')) && (i += 1)
            digits = i
            v = 0
            while i <= len && UInt8('0') <= b[i] <= UInt8('9')
                v = 10v + Int(b[i] - UInt8('0'))
                i += 1
            end
            i == digits && return n
            item[] = (b[from] == UInt8('-') ? -v : v) % Int32
            n += 1
        else
            from = i
            while i <= len && (b[i] == UInt8('+') || b[i] == UInt8('-'))
                i += 1
            end
            i == from && return n
            item[] = String(b[from:(i - 1)])
            n += 1
        end
    end
    return n
end

# PORT: sdlframe.c ws_x_geometry_frame
"""
Set the geometry of the frame using a specification string.  This is used by e.g. class `persistent_frame` for restoring the size and
position of a frame.  As SDL does not allow restoring the position, most of this is worthless and overly complicated.  We keep it for
now.  Eventually we should simplify this and modernise the interface.
"""
@pce function ws_x_geometry_frame(fr::FrameObj, spec::Name, dsp::PceAny)::Nothing
    s = strName(spec)
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    rw0, rh0 = Ref(0), Ref(0)
    flags = 0
    signx, signy = Ref(""), Ref("")
    ok = false
    offX = 0                           # window manager frame offset
    minus(sign, i) = length(sign[]) >= i && sign[][i] == '-'

    if isDefault(dsp)
        e = findfirst('@', s)
        n = Ref(0)

        if e !== nothing
            geometry_scan(s[nextind(s, e):end], n)         # atoi()
        else
            n[] = 1
        end

        dsp = convert(PceAny, getMemberDisplayManager(TheDisplayManager(), toInt(n[])))
        if dsp === nothing
            dsp = convert(PceAny, fr.display)
        end
    end

    a = DisplayObj(dsp).area           # work-area seems unreliable
    dw = valInt(a.w)
    dh = valInt(a.h)

    ws_frame_bb(fr, rx, ry, rw0, rh0) || return nothing
    w0, h0 = rw0[], rh0[]

    rx[] -= valInt(a.x)                # relative to display origin
    ry[] -= valInt(a.y)
    @DEBUG NAME_geometry Cprintf(
        "%s at %d,%d,%d,%d on %s\n", pp(fr), rx[], ry[], w0, h0, pp(dsp)
    )

    rw[] = w0
    rh[] = h0
    eh = rh[] - valInt(fr.area.h)      # height of decorations

    count = geometry_scan(s, rw, 'x', rh, signx, rx, signy, ry)
    if count == 2
        flags |= WIN_NOMOVE
        ok = true
    elseif count == 6
        minus(signx, 2) && (rx[] = -rx[])
        minus(signy, 2) && (ry[] = -ry[])
        minus(signx, 1) && (rx[] = dw - rx[] - rw[] - offX)
        minus(signy, 1) && (ry[] = dh - ry[] - rh[] - eh)  # why not offY
        ok = true
    else                               # [<Sign>]X<Sign>Y
        scanned = geometry_scan(s, signx, rx, signy, ry) == 4
        if !scanned
            signx[] = "+" * signx[][nextind(signx[], 0, min(2, length(signx[]) + 1)):end]
            scanned = geometry_scan(s, rx, signy, ry) == 3
        end

        if scanned
            @DEBUG NAME_frame Cprintf(
                "signx = %s, x = %d, signy = %s,y = %d, w0 = %d, h0 = %d\n", signx[], rx[],
                signy[], ry[], w0, h0
            )

            flags |= WIN_NOSIZE
            minus(signx, 2) && (rx[] = -rx[])
            minus(signy, 2) && (ry[] = -ry[])
            minus(signx, 1) && (rx[] = dw - rx[] - w0 - offX)
            minus(signy, 1) && (ry[] = dh - ry[] - h0 - eh)
            ok = true
        end
    end

    if ok
        if ry[] < 1                    # above the screen
            ry[] = 1
        elseif ry[] > dh - MIN_VISIBLE # below the screen
            ry[] = dh - MIN_VISIBLE
        end
        if rx[] < 1                    # left of the screen
            rx[] = 1
        elseif rx[] > dw - MIN_VISIBLE # right of the screen
            rx[] = dw - MIN_VISIBLE
        end
    end

    local X::PceInt = DEFAULT
    local Y::PceInt = DEFAULT
    local W::PceInt = DEFAULT
    local H::PceInt = DEFAULT
    if flags & WIN_NOMOVE == 0
        X = toInt(rx[])
        Y = toInt(ry[])
        @assign fr placed ON
    end
    if flags & WIN_NOSIZE == 0
        W = toInt(rw[])
        H = toInt(rh[])
    end

    sendPCE(fr, NAME_set, X, Y, W, H, dsp)
end

# PORT: sdlframe.c ws_geometry_frame
"""
Set the geometry of the frame using explicit coordinates and dimensions. `dsp` is the display object representing the target monitor.
"""
@pce function ws_geometry_frame(
    fr::FrameObj, x::PceInt, y::PceInt, w::PceInt, h::PceInt, dsp::PceAny
)::status
    wsf = fr.ws_ref::Union{Nothing, WsFrame}

    if wsf !== nothing
        if notDefault(w) || notDefault(h)
            iw = Ref(isDefault(w) ? valInt(fr.area.w) : valInt(w))
            ih = Ref(isDefault(h) ? valInt(fr.area.h) : valInt(h))

            # O_HDPX is not defined
            constrain_to_display(notDefault(dsp) ? dsp : fr.display, iw, ih)
            @DEBUG NAME_set Cprintf("SDL_SetWindowSize(%s, %d, %d)\n", pp(fr), iw[], ih[])
            ASSERT_SDL_MAIN()
            if !SDL_SetWindowSize(wsf.ws_window, iw[], ih[])
                Cprintf(
                    "Could not set size of %s: %s\n", pp(fr), unsafe_string(SDL_GetError())
                )
            end
        end

        if notDefault(x) || notDefault(y)
            ix = Ref(isDefault(x) ? valInt(fr.area.x) : valInt(x))
            iy = Ref(isDefault(y) ? valInt(fr.area.y) : valInt(y))

            if notDefault(dsp)
                d = DisplayObj(dsp)
                ix[] += valInt(d.area.x)
                iy[] += valInt(d.area.y)
            end
            @static if Sys.isapple()
                parent = if fr.kind == NAME_popup
                    sdl_parent_window(fr, nothing)
                else
                    Ptr{SDL_Window}(C_NULL)
                end
                if parent != C_NULL
                    iw = isDefault(w) ? valInt(fr.area.w) : valInt(w)
                    ih = isDefault(h) ? valInt(fr.area.h) : valInt(h)
                    constrain_popup(parent, ix, iy, iw, ih)
                end
            end

            @DEBUG NAME_set Cprintf(
                "SDL_SetWindowPosition(%s, %d, %d)\n", pp(fr), ix[], iy[]
            )
            ASSERT_SDL_MAIN()
            if !SDL_SetWindowPosition(wsf.ws_window, ix[], iy[])
                @DEBUG NAME_set Cprintf(
                    "Could not set position of %s: %s\n",
                    pp(fr),
                    unsafe_string(SDL_GetError())
                )
            end
        end
    end

    return true
end

# PORT: sdlframe.c ws_busy_cursor_frame
"Set a busy cursor for the specified frame."
@pce function ws_busy_cursor_frame(fr::FrameObj, c::PceAny)::Nothing
    if isDefault(c)
        c = getClassVariableValueObject(fr, NAME_busyCursor)
    end

    ws_set_busy_cursor(c)
end

# PORT: sdlframe.c ws_status_frame
"Set the status of the specified frame: one of `unmapped`, `hidden`, `iconic`, `window` or `full_screen`"
@pce function ws_status_frame(fr::FrameObj, status::Name)::Nothing
    if status == NAME_unmapped || status == NAME_hidden
        ws_uncreate_frame(fr)
    elseif status == NAME_window || status == NAME_fullScreen
        if ws_created_frame(fr)
            wfr = fr.ws_ref::Union{Nothing, WsFrame}
            ASSERT_SDL_MAIN()
            SDL_SetWindowFullscreen(wfr.ws_window, status == NAME_fullScreen)
        else
            @assign fr status status
            ws_create_frame(fr)
        end
    end
end

# PORT: sdlframe.c ws_set_label_frame
"Set the label for the specified frame."
@pce function ws_set_label_frame(fr::FrameObj)::Nothing
    wfr = fr.ws_ref::Union{Nothing, WsFrame}
    if wfr !== nothing && wfr.ws_window != C_NULL
        ASSERT_SDL_MAIN()
        SDL_SetWindowTitle(wfr.ws_window, nameToUTF8(fr.label))
    end
end

# PORT: sdlframe.c composite_window_to_cairo
"""
Recursively composite a window's cairo backing onto a target cairo context.  Mirrors the layout logic of ws_draw_window(), handling
WindowDecorator and subwindows. `ox` and `oy` are the accumulated offset in logical coords (from parent), `scale` is the pixel density
multiplier.
"""
@pce function composite_window_to_cairo(
    cr::Ptr{cairo_t}, sw::PceWindow, ox::Float32, oy::Float32, scale::Float32,
    opacity::Float64
)::Nothing
    wsw = sw.ws_ref::Union{Nothing, WsWindow}
    (wsw === nothing || wsw.backing == C_NULL) && return nothing
    (valInt(sw.area.w) <= 0 || valInt(sw.area.h) <= 0) && return nothing   # nothing to show: see ws_draw_window()

    wx = (ox + Float32(valInt(sw.area.x))) * scale
    wy = (oy + Float32(valInt(sw.area.y))) * scale
    if instanceOfObject(sw, GD.ClassSdlWindow)
        sdl_cairo_layers(cr, SdlWindow(sw), wx, wy, scale, opacity)
    end
    cairo_surface_flush(wsw.backing)
    cairo_set_source_surface(cr, wsw.backing, wx, wy)
    cairo_paint_with_alpha(cr, opacity)

    if instanceOfObject(sw, GD.ClassWindowDecorator)
        dw = WindowDecorator(sw)
        composite_window_to_cairo(
            cr, dw.window, Float32(ox + valNum(sw.area.x)), Float32(oy + valNum(sw.area.y)),
            scale, opacity
        )
    end
    if notNil(sw.subwindows) && !emptyChain(sw.subwindows)
        @for_cell cell sw.subwindows begin
            sub = PceWindow(cell.value)
            sx, sy = Ref{Float32}(0), Ref{Float32}(0)

            subwindow_offset(sw, sub, sx, sy) || continue
            composite_window_to_cairo(
                cr, sub, Float32(ox + valNum(sw.area.x) + sx[]),
                Float32(oy + valNum(sw.area.y) + sy[]),
                scale, opacity * window_group_opacity(sub)
            )
        end
    end
end

# PORT: sdlframe.c pixel_image_start
"""
A cairo surface of `pw' x `ph' device pixels to composite an image of a frame or of a window onto, filled with `background'.  The two
<-image methods differ only in what they put on it and how big it is; pixel_image_start() and pixel_image_finish() are the rest.

Answers the context to draw on, or NULL if the surface could not be created.  `surf' is set to the surface it draws on, which
pixel_image_finish() hands to the Image.
"""
@pce function pixel_image_start(
    surf::Ref{Ptr{cairo_surface_t}}, pw::Int, ph::Int, background::PceAny
)::Ptr{cairo_t}
    s = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, pw, ph)

    s == C_NULL && return C_NULL

    d_init_surface(s, background)
    cr = cairo_create(s)
    if cr == C_NULL
        cairo_surface_destroy(s)
        return C_NULL
    end

    surf[] = s
    return cr
end

# PORT: sdlframe.c pixel_image_finish
"""
Wrap the surface drawn by pixel_image_start() in an xpce Image, which takes it over.  Destroys the context either way. Answers NULL if
the Image could not be created.
"""
function pixel_image_finish(
    surf::Ptr{cairo_surface_t}, cr::Ptr{cairo_t}, pw::Int, ph::Int
)::Union{Nothing, Image}
    cairo_destroy(cr)

    o = newObject(GD.ClassImage, NIL)
    if o === nothing
        cairo_surface_destroy(surf)
        return nothing
    end
    image = Image(o)
    size = image.size
    @assign image kind NAME_pixmap
    @assign size w toInt(pw)
    @assign size h toInt(ph)
    image.ws_ref = WsPointer{cairo_surface_t}(surf)

    return image
end

# PORT: sdlframe.c ws_image_of_frame
"""
Retrieve the image representation of the specified frame.  Composites all window backing cairo surfaces onto a new frame-size cairo
surface and wraps it in an xpce Image object. Answers NULL on failure.
"""
@pce function ws_image_of_frame(fr::FrameObj)::Union{Nothing, Image}
    ws_created_frame(fr) || return nothing

    wfr = fr.ws_ref::Union{Nothing, WsFrame}
    scale = Float32(SDL_GetWindowPixelDensity(wfr.ws_window))
    fw = trunc(Int, Float32(valInt(fr.area.w)) * scale)
    fh = trunc(Int, Float32(valInt(fr.area.h)) * scale)

    surf = Ref{Ptr{cairo_surface_t}}(C_NULL)
    cr = pixel_image_start(surf, fw, fh, borderColourFrame(fr))
    cr == C_NULL && return nothing

    ix, iy, iw, ih = Ref(0), Ref(0), Ref(0), Ref(0)        # the gaps inside the border
    if innerAreaFrame(fr, ix, iy, iw, ih)
        c = pceColour2SDL_Color(gapColourFrame(fr))

        cairo_set_source_rgba(cr, c.r / 255.0, c.g / 255.0, c.b / 255.0, c.a / 255.0)
        cairo_rectangle(cr, ix[] * scale, iy[] * scale, iw[] * scale, ih[] * scale)
        cairo_fill(cr)
    end

    @for_cell cell fr.members begin
        member = PceWindow(cell.value)

        composite_window_to_cairo(
            cr, member, 0.0f0, 0.0f0, scale, window_group_opacity(member)
        )
    end

    return pixel_image_finish(surf[], cr, fw, fh)
end

# PORT: sdlframe.c ws_image_of_window
"""
Retrieve the image representation of the specified window: the same pixels <-image of its frame holds for it, on a surface of the
window's own size and with the window at its origin.  A window decorator and any subwindows come along, as they do for the frame.
Answers NULL on failure.
"""
@pce function ws_image_of_window(sw::PceWindow)::Union{Nothing, Image}
    ws_created_window(sw) || return nothing
    fr = getFrameWindow(sw, OFF)
    (fr === nothing || !ws_created_frame(fr)) && return nothing

    wfr = fr.ws_ref::Union{Nothing, WsFrame}
    scale = Float32(SDL_GetWindowPixelDensity(wfr.ws_window))
    ww = trunc(Int, Float32(valInt(sw.area.w)) * scale)
    wh = trunc(Int, Float32(valInt(sw.area.h)) * scale)

    surf = Ref{Ptr{cairo_surface_t}}(C_NULL)
    cr = pixel_image_start(surf, ww, wh, sw.background)
    cr == C_NULL && return nothing

    # composite_window_to_cairo() places the window at its position in the frame; the offset below takes that back out, so the
    # window lands on the origin of a surface of its own size.
    composite_window_to_cairo(             # an image of a window is not faded
        cr, sw, -Float32(valInt(sw.area.x)), -Float32(valInt(sw.area.y)), scale, 1.0
    )

    return pixel_image_finish(surf[], cr, ww, wh)
end
