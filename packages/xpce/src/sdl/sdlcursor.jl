# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlcursor.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: sdlcursor.c standard_cursor
struct standard_cursor
    name::String                       # Name of the cursor
    id::Int                            # SDL_SystemCursor
    summary::Union{Nothing, String}    # Description (SDL cursors only)
end

# PORT: sdlcursor.c x11_cursors
"Map old (X11) cursor names to SDL.  C's table, without the row that ends it."
const x11_cursors = standard_cursor[
    standard_cursor("arrow", SDL_SYSTEM_CURSOR_DEFAULT, nothing),
    standard_cursor("mouse", SDL_SYSTEM_CURSOR_DEFAULT, nothing),
    standard_cursor("win_arrow", SDL_SYSTEM_CURSOR_DEFAULT, nothing),
    standard_cursor("top_left_arrow", SDL_SYSTEM_CURSOR_DEFAULT, nothing),
    standard_cursor("cross_reverse", SDL_SYSTEM_CURSOR_DEFAULT, nothing),
    standard_cursor("cross", SDL_SYSTEM_CURSOR_CROSSHAIR, nothing),
    standard_cursor("plus", SDL_SYSTEM_CURSOR_CROSSHAIR, nothing),
    standard_cursor("watch", SDL_SYSTEM_CURSOR_WAIT, nothing),
    standard_cursor("win_wait", SDL_SYSTEM_CURSOR_WAIT, nothing),   # SYNC 11.0.4: 1c31d9584
    standard_cursor("hand2", SDL_SYSTEM_CURSOR_POINTER, nothing),
    standard_cursor("xterm", SDL_SYSTEM_CURSOR_TEXT, nothing),
    standard_cursor("win_ibeam", SDL_SYSTEM_CURSOR_TEXT, nothing),
    standard_cursor("sb_h_double_arrow", SDL_SYSTEM_CURSOR_EW_RESIZE, nothing),
    standard_cursor("win_sizewe", SDL_SYSTEM_CURSOR_EW_RESIZE, nothing),
    standard_cursor("sb_v_double_arrow", SDL_SYSTEM_CURSOR_NS_RESIZE, nothing),
    standard_cursor("win_sizens", SDL_SYSTEM_CURSOR_NS_RESIZE, nothing),
    standard_cursor("bottom_side", SDL_SYSTEM_CURSOR_S_RESIZE, nothing),
    standard_cursor("top_side", SDL_SYSTEM_CURSOR_N_RESIZE, nothing),
    standard_cursor("left_side", SDL_SYSTEM_CURSOR_W_RESIZE, nothing),
    standard_cursor("right_side", SDL_SYSTEM_CURSOR_E_RESIZE, nothing),
    standard_cursor("bottom_right_corner", SDL_SYSTEM_CURSOR_SE_RESIZE, nothing),
    standard_cursor("bottom_left_corner", SDL_SYSTEM_CURSOR_SW_RESIZE, nothing),
    standard_cursor("top_left_corner", SDL_SYSTEM_CURSOR_NW_RESIZE, nothing),
    standard_cursor("top_right_corner", SDL_SYSTEM_CURSOR_NE_RESIZE, nothing)
]

# PORT: sdlcursor.c CURSOR_NONE
const CURSOR_NONE = -1                 # Hide the pointer

# PORT: sdlcursor.c sdl_cursors
"Native SDL names, in menu order.  C's table, without the row that ends it."
const sdl_cursors = standard_cursor[
    standard_cursor("default", SDL_SYSTEM_CURSOR_DEFAULT, "Normal pointer"),
    standard_cursor(
        "pointer", SDL_SYSTEM_CURSOR_POINTER, "Pointing hand, e.g., for a link"
    ),
    standard_cursor("text", SDL_SYSTEM_CURSOR_TEXT, "Text insertion (I-beam)"),
    standard_cursor(
        "crosshair", SDL_SYSTEM_CURSOR_CROSSHAIR, "Crosshair for precise selection"
    ),
    standard_cursor("move", SDL_SYSTEM_CURSOR_MOVE, "Move something"),
    standard_cursor("wait", SDL_SYSTEM_CURSOR_WAIT, "Busy"),
    standard_cursor("progress", SDL_SYSTEM_CURSOR_PROGRESS, "Busy in the background"),
    standard_cursor("not_allowed", SDL_SYSTEM_CURSOR_NOT_ALLOWED, "Operation not allowed"),
    standard_cursor("ew_resize", SDL_SYSTEM_CURSOR_EW_RESIZE, "Resize horizontally"),
    standard_cursor("ns_resize", SDL_SYSTEM_CURSOR_NS_RESIZE, "Resize vertically"),
    standard_cursor("nwse_resize", SDL_SYSTEM_CURSOR_NWSE_RESIZE, "Resize diagonally (\\)"),
    standard_cursor("nesw_resize", SDL_SYSTEM_CURSOR_NESW_RESIZE, "Resize diagonally (/)"),
    standard_cursor("n_resize", SDL_SYSTEM_CURSOR_N_RESIZE, "Resize at the top"),
    standard_cursor("e_resize", SDL_SYSTEM_CURSOR_E_RESIZE, "Resize at the right"),
    standard_cursor("s_resize", SDL_SYSTEM_CURSOR_S_RESIZE, "Resize at the bottom"),
    standard_cursor("w_resize", SDL_SYSTEM_CURSOR_W_RESIZE, "Resize at the left"),
    standard_cursor(
        "ne_resize", SDL_SYSTEM_CURSOR_NE_RESIZE, "Resize at the top-right corner"
    ),
    standard_cursor(
        "nw_resize", SDL_SYSTEM_CURSOR_NW_RESIZE, "Resize at the top-left corner"
    ),
    standard_cursor(
        "se_resize", SDL_SYSTEM_CURSOR_SE_RESIZE, "Resize at the bottom-right corner"
    ),
    standard_cursor(
        "sw_resize", SDL_SYSTEM_CURSOR_SW_RESIZE, "Resize at the bottom-left corner"
    ),
    standard_cursor(
        "none", CURSOR_NONE, "No pointer, e.g., for a game played with the keyboard"
    )
]

"""
The statics of sdlcursor.c.  display ->busy_cursor names one cursor for all the frames at once.  SDL has a single cursor for the
application, so hold it here and leave the per-window cursor alone while it is set: updateCursorWindow() runs after every event and
would otherwise take it straight off again.
"""
mutable struct sdlcursor_state
    cursorNames::PceAny                # Sheet
    busy_cursor::Ptr{SDL_Cursor}
    const animated_cursors::Vector{CursorObj}      # with an SDL animated cursor
end
const S_sdlcursor = sdlcursor_state(NIL, C_NULL, CursorObj[])

# PORT: sdlcursor.c ws_busy_cursor
ws_busy_cursor()::Bool = S_sdlcursor.busy_cursor != C_NULL

# PORT: sdlcursor.c restore_cursor
"""
Put the normal cursor back when the busy period ends.  We cannot leave that to updateCursorWindow() after the next event: the event
that started the busy period is often the last one for a while (a key that makes the debugger continue, for example), and it is the
window under the pointer that decides the shape, which need not be the window that got the event.  The cursor would keep the busy
shape until the user moves the mouse.
"""
function restore_cursor()::Nothing
    sw = ws_pointer_window()

    @DEBUG NAME_cursor Cprintf(
        "Busy cursor done; restoring from %s\n",
        sw !== nothing ? pp(sw) : "(no pointer window)"
    )

    if sw !== nothing && ws_created_window(sw)
        updateCursorWindow(sw)
    else                               # pointer not in one of our
        ws_set_cursor(nothing)         # windows
    end
    return nothing
end

# PORT: sdlcursor.c is_hidden_cursor
@pce function is_hidden_cursor(c::PceAny)::Bool
    return c !== nothing && notNil(c) && notDefault(c) && isNil(CursorObj(c).image) &&
           ws_cursor_font_index(CursorObj(c).name) == toInt(CURSOR_NONE)
end

# PORT: sdlcursor.c ws_set_cursor
"""
Make c the cursor of the application.  nothing, @nil and @default mean the default cursor.  The cursor `none` hides the pointer.
"""
@pce function ws_set_cursor(c::PceAny)::Nothing
    ASSERT_SDL_MAIN()

    if is_hidden_cursor(c)
        SDL_HideCursor()
    else
        sc = pceCursor2SDL_Cursor(c)

        SDL_SetCursor(sc != C_NULL ? sc : SDL_GetDefaultCursor())
        SDL_ShowCursor()
    end
    return nothing
end

# PORT: sdlcursor.c ws_set_busy_cursor
@pce function ws_set_busy_cursor(c::PceAny)::Nothing
    if c === nothing || isNil(c) || isDefault(c)          # isDefault: unresolved
        if S_sdlcursor.busy_cursor != C_NULL
            S_sdlcursor.busy_cursor = C_NULL
            restore_cursor()
        end
    else
        sc = pceCursor2SDL_Cursor(c)

        if sc != C_NULL
            ASSERT_SDL_MAIN()
            S_sdlcursor.busy_cursor = sc
            SDL_SetCursor(sc)
            SDL_ShowCursor()
        end
    end
    return nothing
end

# PORT: sdlcursor.c ws_init_cursor_font
"Fill the sheet @cursor_names with the predefined cursors."
function ws_init_cursor_font()::Nothing
    names = globalObject(NAME_cursorNames, GD.ClassSheet)
    S_sdlcursor.cursorNames = names

    for sc in sdl_cursors
        valueSheet(names, CtoName(sc.name), toInt(sc.id))
    end
    for sc in x11_cursors
        valueSheet(names, CtoName(sc.name), toInt(sc.id))
    end
    return nothing
end

# PORT: sdlcursor.c find_cursor
function find_cursor(
    table::Vector{standard_cursor}, s::String
)::Union{Nothing, standard_cursor}
    for sc in table
        sc.name == s && return sc
    end

    return nothing
end

# PORT: sdlcursor.c ws_cursor_summary
"""
The description of a predefined cursor.  For an old X11 name this is the description of the standard cursor it maps to.  nothing if
`name` is not a predefined cursor.
"""
@pce function ws_cursor_summary(name::Name)::Union{Nothing, String}
    s = strName(name)

    (sc = find_cursor(sdl_cursors, s)) !== nothing && return sc.summary
    if (sc = find_cursor(x11_cursors, s)) !== nothing
        for n in sdl_cursors
            n.id == sc.id && return n.summary
        end
    end

    return nothing
end

# PORT: sdlcursor.c ws_cursor_kind
"""
Tell where a predefined cursor comes from: `standard` for a native SDL cursor, `x11` for a name kept for compatibility with the X11
cursor font, or nothing if `name` is not a predefined cursor.
"""
@pce function ws_cursor_kind(name::Name)::Union{Nothing, Name}
    s = strName(name)

    find_cursor(x11_cursors, s) !== nothing && return NAME_x11
    find_cursor(sdl_cursors, s) !== nothing && return NAME_standard

    return nothing
end

# PORT: sdlcursor.c ws_cursor_font_index
"The id of a predefined cursor; an unknown name writes a message and has that of the default cursor."
@pce function ws_cursor_font_index(name::Name)::PceInt
    idx = getValueSheet(S_sdlcursor.cursorNames, name)
    if idx === nothing
        Cprintf("Unknown cursor %s\n", pp(name))
        return toInt(SDL_SYSTEM_CURSOR_DEFAULT)
    end

    return idx
end

# PORT: sdlcursor.c register_animated_cursor
# SYNC: 11.1.0 xpce 42d2e6910
"""
If the video driver cannot animate cursors (e.g., the dummy driver), SDL animates the cursor using a cursor per frame, and SDL_Quit() is not
to destroy such a cursor together with its frames: ws_destroy_animated_cursors() destroys them before SDL_Quit(). SDL before 3.4 has no
animated cursors: nothing to do.
"""
@pce function register_animated_cursor(c::CursorObj)::Nothing
    SDL_VERSION_ATLEAST(3, 4, 0) && push!(S_sdlcursor.animated_cursors, c)
    return nothing
end

# PORT: sdlcursor.c unregister_animated_cursor
@pce function unregister_animated_cursor(c::CursorObj)::Nothing
    cursors = S_sdlcursor.animated_cursors
    i = findfirst(==(c), cursors)
    if i !== nothing
        last_ = pop!(cursors)
        i <= length(cursors) && (cursors[i] = last_)
    end
    return nothing
end

# PORT: sdlcursor.c ws_destroy_animated_cursors
function ws_destroy_animated_cursors()::Nothing
    while !isempty(S_sdlcursor.animated_cursors)
        c = pop!(S_sdlcursor.animated_cursors)

        SDL_DestroyCursor(ws_pointer(SDL_Cursor, c.ws_ref))
        c.ws_ref = nothing
    end
    return nothing
end

# PORT: sdlcursor.c animated_cursor
"""
An animated cursor.  As bitmap->play, we show frames that ask for 10 milliseconds or less for 100 milliseconds; for SDL 0 means
forever.  SDL before 3.4 has no animated cursors; use the first frame.
"""
@pce function animated_cursor(c::CursorObj, a::Animation)::Ptr{SDL_Cursor}
    n = valInt(a.frames.size)
    frames = SDL_CursorFrameInfo[]
    cursor = Ptr{SDL_Cursor}(C_NULL)

    if !SDL_VERSION_ATLEAST(3, 4, 0)
        if n > 0
            surf = pceImage2SDL_Surface(getElementVector(a.frames, ONE))

            if surf != C_NULL
                cursor = SDL_CreateColorCursor(
                    surf, valInt(c.hot_spot.x), valInt(c.hot_spot.y)
                )
                SDL_DestroySurface(surf)
            end
        end

        return cursor
    end

    for i in 0:(n - 1)
        img = getElementVector(a.frames, toInt(i + 1))
        delay = getElementVector(a.delays, toInt(i + 1))
        ms = isInteger(delay) ? valInt(delay) : 0

        surface = pceImage2SDL_Surface(img)
        surface == C_NULL && break
        push!(frames, SDL_CursorFrameInfo(surface, (ms <= 10 ? 100 : ms) % UInt32))
    end
    if length(frames) == n
        cursor = SDL_CreateAnimatedCursor(
            frames, n, valInt(c.hot_spot.x), valInt(c.hot_spot.y)
        )
    end
    for frame in frames
        SDL_DestroySurface(frame.surface)
    end

    return cursor
end

# PORT: sdlcursor.c ws_create_cursor
"Create a native cursor resource for a CursorObj, unless it has one."
@pce function ws_create_cursor(c::CursorObj, d::PceAny)::status
    keep(cursor) =
        (c.ws_ref=cursor == C_NULL ? nothing : WsPointer{SDL_Cursor}(cursor); nothing)

    if c.ws_ref === nothing
        if instanceOfObject(c.image, GD.ClassAnimation)
            ASSERT_SDL_MAIN()
            keep(animated_cursor(c, c.image))
            c.ws_ref !== nothing && register_animated_cursor(c)
        elseif isNil(c.image)
            idx = ws_cursor_font_index(c.name)
            idx == toInt(CURSOR_NONE) && return SUCCEED   # see ws_set_cursor()
            ASSERT_SDL_MAIN()
            keep(SDL_CreateSystemCursor(valInt(idx)))
        else
            sdl_surf = pceImage2SDL_Surface(c.image)
            ASSERT_SDL_MAIN()
            keep(
                SDL_CreateColorCursor(sdl_surf, valInt(c.hot_spot.x), valInt(c.hot_spot.y))
            )
            # SDL surface is owned by cursor
        end
    end

    return SUCCEED
end

# PORT: sdlcursor.c ws_destroy_cursor
"Destroy the native cursor resource of a CursorObj."
@pce function ws_destroy_cursor(c::CursorObj, d::PceAny)::Nothing
    if c.ws_ref !== nothing
        ASSERT_SDL_MAIN()
        unregister_animated_cursor(c)
        SDL_DestroyCursor(ws_pointer(SDL_Cursor, c.ws_ref))
        c.ws_ref = nothing
    end
    return nothing
end
