# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlwindow.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: sdlwindow.c ws_created_window
"Check if the specified window has been created."
@pce function ws_created_window(sw::PceAny)::status
    if instanceOfObject(sw, GD.ClassFrame)
        return ws_created_frame(FrameObj(sw))
    else
        wsw = PceWindow(sw).ws_ref::Union{Nothing, WsWindow}
        @pceassert instanceOfObject(sw, GD.ClassWindow)
        if wsw !== nothing && wsw.backing != C_NULL
            fr = getFrameWindow(sw, OFF)
            return fr !== nothing && ws_created_frame(fr)
        end
    end

    return FAIL
end

# PORT: sdlwindow.c ws_uncreate_window
"Destroy the native window associated with the specified PceWindow."
@pce function ws_uncreate_window(sw::PceWindow)::Nothing
    wsw = sw.ws_ref::Union{Nothing, WsWindow}

    if wsw !== nothing
        wsw.backing != C_NULL && cairo_surface_destroy(wsw.backing)
        if wsw.texture != C_NULL
            ASSERT_SDL_MAIN()
            SDL_DestroyTexture(wsw.texture)
        end
        wsw.backing, wsw.texture = C_NULL, C_NULL       # C gives the struct back
        sw.ws_ref = nothing
    end

    ws_event_destroyed_target(sw)
    return nothing
end

# PORT: sdlwindow.c initial_background
"""
What a new backing is filled with.  A popup starts transparent: it may have rounded corners, and its window is shown
before the popup has drawn itself.  See draw_popup_frame() in men/menu.c.  The backing of an sdl_window is always
transparent: its layers and background are drawn below it.  See sdl_draw_layers().
"""
@pce function initial_background(sw::PceWindow)::PceAny
    fr = sw.frame

    instanceOfObject(sw, GD.ClassSdlWindow) && return NIL

    notNil(fr) && fr.kind == NAME_popup && ws_rounded_popups(fr) && return NIL

    return sw.background
end

# PORT: sdlwindow.c ws_create_window
"""
Create a native window for the specified PceWindow, optionally as a child of another.  In SDL, native windows are not
window system windows.  They are merely areas that have a Cairo surface attached in which the drawing takes place.  This
implies that their "created" state is independent from a frame.
"""
@pce function ws_create_window(sw::PceWindow, parent::PceAny)::status
    if sw.ws_ref === nothing
        sw.ws_ref = ws_window()
    end
    wsw::ws_window = sw.ws_ref

    wsw.scale = ws_pixel_density_display(sw)
    wsw.w = trunc(Int, valInt(sw.area.w) * wsw.scale)
    wsw.h = trunc(Int, valInt(sw.area.h) * wsw.scale)
    wsw.backing = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, wsw.w, wsw.h)
    @pceassert wsw.backing != C_NULL
    d_init_surface(wsw.backing, initial_background(sw))
    ws_dirty_all_window(sw)

    @DEBUG NAME_sdl Cprintf("ws_create_window(%s)\n", pp(sw))

    return SUCCEED
end

# PORT: sdlwindow.c ws_geometry_window
"""
Called when the geometry of the window is updated.  Current task is to adjust the size of the backing store texture.
"""
@pce function ws_geometry_window(
    sw::PceWindow, x::Int, y::Int, w::Int, h::Int, pen::Int
)::Nothing
    wsw = sw.ws_ref::Union{Nothing, WsWindow}

    if wsw !== nothing && wsw.backing != C_NULL
        scale = Float64(ws_pixel_density_display(sw))

        if wsw.w != w * scale || wsw.h != h * scale
            wsw.scale = scale
            wsw.w = trunc(Int, w * scale)
            wsw.h = trunc(Int, h * scale)
            cairo_surface_destroy(wsw.backing)
            wsw.backing = cairo_image_surface_create(
                CAIRO_FORMAT_ARGB32, max(wsw.w, 1), max(wsw.h, 1)
            )
            @pceassert wsw.backing != C_NULL
            d_init_surface(wsw.backing, initial_background(sw))
            wsw.ndirty = 0             # rectangles refer to the old size
            ws_dirty_all_window(sw)
            if wsw.texture != C_NULL
                ASSERT_SDL_MAIN()
                SDL_DestroyTexture(wsw.texture)
                wsw.texture = C_NULL
            end
            @DEBUG NAME_sdl Cprintf("Resized %s to %dx%d\n", pp(sw), w, h)
            sendPCE(sw, NAME_resize)
            changed_window(
                sw, -valInt(sw.scroll_offset.x), -valInt(sw.scroll_offset.y), w, h, true
            )
            addChain(GD.ChangedWindows, sw)
        end
    end
    return nothing
end

# PORT: sdlwindow.c ws_present_window
"""
Get the frame of `sw` on the screen again without redrawing any of its Cairo backing, e.g., because a layer of an
sdl_window changed.
"""
@pce function ws_present_window(sw::PceWindow)::Nothing
    fr = getFrameWindow(sw, OFF)

    if fr !== nothing && ws_created_frame(fr) && isdefined(GD, :ChangedFrames)
        addChain(GD.ChangedFrames, fr)
    end
    return nothing
end

# ── damage ──────────────────────────────────────────────────────────────────────────────────────────────

# A window's `backing` is a Cairo surface that is uploaded into a `texture` of the frame's renderer to get it on the
# screen.  That upload is by far the most expensive step of drawing a frame: it is a copy of the full window through the GL
# driver.  As ordinary updates touch a tiny part of a window we keep track of what a redraw actually changed and upload no
# more than that.  See ws_draw_window() in sdlframe.c.
#
# All rectangles are in device pixels, i.e., they are scaled by <-pixel_density.  We keep at most MAX_DIRTY_RECTS of them
# apart and merge the two that lose the least by being merged if more arrive.

# PORT: sdlwindow.c rect_area
rect_area(r::SDL_Rect)::Int = Int(r.w) * Int(r.h)

# PORT: sdlwindow.c rect_union
"C changes the rectangle `r` points to; here it is the answer."
function rect_union(r::SDL_Rect, a::SDL_Rect)::SDL_Rect
    x2 = max(r.x + r.w, a.x + a.w)
    y2 = max(r.y + r.h, a.y + a.h)

    x = min(r.x, a.x)
    y = min(r.y, a.y)
    return SDL_Rect(x, y, x2 - x, y2 - y)
end

# PORT: sdlwindow.c merge_cost
function merge_cost(a::SDL_Rect, b::SDL_Rect)::Int
    u = rect_union(a, b)
    return rect_area(u) - rect_area(a) - rect_area(b)
end

# PORT: sdlwindow.c ws_dirty_window
"""
Add (x,y,w,h) to the damaged region of `sw`: in device pixels, relative to the window's backing surface.
"""
@pce function ws_dirty_window(sw::PceWindow, x::Int, y::Int, w::Int, h::Int)::Nothing
    wsw = sw.ws_ref::Union{Nothing, WsWindow}

    (wsw === nothing || wsw.backing == C_NULL) && return nothing

    if x < 0                           # clip to the surface
        w += x
        x = 0
    end
    if y < 0
        h += y
        y = 0
    end
    if x + w > wsw.w
        w = wsw.w - x
    end
    if y + h > wsw.h
        h = wsw.h - y
    end
    (w <= 0 || h <= 0) && return nothing

    add_ = SDL_Rect(x, y, w, h)
    dirty = wsw.dirty

    for i in 1:(wsw.ndirty)            # already covered?
        r = dirty[i]

        if add_.x >= r.x && add_.y >= r.y &&
            add_.x + add_.w <= r.x + r.w &&
            add_.y + add_.h <= r.y + r.h
            return nothing
        end
    end

    if wsw.ndirty < MAX_DIRTY_RECTS
        wsw.ndirty += 1
        dirty[wsw.ndirty] = add_
        return nothing
    end
    # full: merge cheapest pair
    bi, bj = 1, 2
    best = merge_cost(dirty[1], dirty[2])

    for i in 1:(wsw.ndirty)
        for j in (i + 1):(wsw.ndirty)
            c = merge_cost(dirty[i], dirty[j])

            if c < best
                best = c
                bi = i
                bj = j
            end
        end
        c = merge_cost(dirty[i], add_)
        if c < best
            best = c
            bi = i
            bj = -1
        end
    end

    if bj == -1                        # merge the new one into dirty[bi]
        dirty[bi] = rect_union(dirty[bi], add_)
    else                               # merge bj into bi and take its slot
        dirty[bi] = rect_union(dirty[bi], dirty[bj])
        dirty[bj] = dirty[wsw.ndirty]
        dirty[wsw.ndirty] = add_
    end
    return nothing
end

# PORT: sdlwindow.c ws_dirty_all_window
"Mark the entire window as damaged."
@pce function ws_dirty_all_window(sw::PceWindow)::Nothing
    wsw = sw.ws_ref::Union{Nothing, WsWindow}

    if wsw !== nothing && wsw.backing != C_NULL
        wsw.ndirty = 1
        wsw.dirty[1] = SDL_Rect(0, 0, wsw.w, wsw.h)
    end
    return nothing
end

# PORT: sdlwindow.c ws_grab_pointer_window
"Grab or release the pointer (mouse) input for the specified window."
@pce function ws_grab_pointer_window(sw::PceWindow, val::BoolObj)::Nothing
    if val == ON
        fr = getFrameWindow(sw, OFF)

        if fr !== nothing && fr.ws_ref !== nothing      # only grab for a realised frame
            ev_event_grab_window(sw)
        end
    else
        # Release unconditionally.  The frame may already be on its way out, and the old test left the grab in place if it was.
        ev_event_grab_window(NIL)
    end
    return nothing
end

# PORT: sdlwindow.c ws_flash_area_window
"Flash a specific rectangular area within the window for `msecs` milliseconds."
@pce function ws_flash_area_window(
    sw::PceWindow, x::Int, y::Int, w::Int, h::Int, msecs::Int
)::Nothing
    fr = getFrameWindow(sw, OFF)
    wfr = fr !== nothing ? fr.ws_ref::Union{Nothing, WsFrame} : nothing
    (wfr === nothing || wfr.ws_window == C_NULL) && return nothing
    ASSERT_SDL_MAIN()
    scale::Float32 = SDL_GetWindowPixelDensity(wfr.ws_window)
    ox, oy = Ref(0.0f0), Ref(0.0f0)
    ws_window_frame_position(sw, fr, ox, oy)
    wfr.flash_rect = SDL_FRect((ox[] + x) * scale, (oy[] + y) * scale, w * scale, h * scale)
    wfr.flash_end_ms = SDL_GetTicks() + (msecs % UInt64)
    callback = @cfunction(flash_end_callback, UInt32, (Ptr{Cvoid}, SDL_TimerID, UInt32))
    addCodeReference(fr)               # released by MY_EVENT_FLASH_END; SYNC: 11.1.0 xpce 0baa5a6df
    SDL_AddTimer(msecs % UInt32, callback, object_pointer(fr)) == 0 && delCodeReference(fr)
    ws_draw_frame(fr)
    return nothing
end

# PORT: sdlwindow.c ws_flash_window
"Flash the entire window for a given duration."
@pce function ws_flash_window(sw::PceWindow, msecs::Int)::Nothing
    ws_flash_area_window(sw, 0, 0, valInt(sw.area.w), valInt(sw.area.h), msecs)
    return nothing
end

# PORT: sdlwindow.c ws_move_pointer
"Move the pointer (mouse cursor) to a specific location within the window."
@pce function ws_move_pointer(sw::PceWindow, x::Int, y::Int)::Nothing
    fr = getFrameWindow(sw, OFF)
    wfr = fr !== nothing ? fr.ws_ref::Union{Nothing, WsFrame} : nothing
    ox, oy = Ref(0.0f0), Ref(0.0f0)

    if wfr !== nothing && wfr.ws_window != C_NULL &&
        ws_window_frame_position(sw, fr, ox, oy)
        ASSERT_SDL_MAIN()
        SDL_WarpMouseInWindow(wfr.ws_window, ox[] + x, oy[] + y)
    end
    return nothing
end

# PORT: sdlwindow.c ws_window_cursor
"""
Set the cursor shape for the specified window. In SDL, the cursor is global for the application, i.e., it is _not_ set for
a window.
"""
@pce function ws_window_cursor(sw::PceWindow, cursor::CursorObj)::Nothing
    ws_busy_cursor() && return nothing # covers every window

    ws_set_cursor(cursor)              # the window may have none
    return nothing
end
