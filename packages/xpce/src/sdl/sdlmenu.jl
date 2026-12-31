# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlmenu.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

mutable struct sdlmenu_state
    c_field::PceAny
    c_accent::PceAny
    c_separator::PceAny
    c_pressed::PceAny
    c_grey::PceAny                     # the static of ws_3d_grey()
end
const S_sdlmenu = sdlmenu_state(nothing, nothing, nothing, nothing, nothing)

# PORT: sdlmenu.c theme_colour
"A colour of the theme, so it follows a change of theme. `cache` names the field of S_sdlmenu that keeps it."
function theme_colour(cache::Symbol, name::String)::Colour
    c = getfield(S_sdlmenu, cache)
    if c === nothing
        c = newObject(GD.ClassColour, CtoKeyword(name))
        setproperty!(S_sdlmenu, cache, c)
        lockObject(c, ON)
    end

    return Colour(c)
end

# PORT: sdlmenu.c ws_3d_grey
"""
Colour for greyed out (inactive) text and marks: the theme colour `ui_inactive`, so it follows a change of theme.
"""
ws_3d_grey()::Colour = theme_colour(:c_grey, "ui_inactive")

# ── textitem ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlmenu.c entry_chevron
"Draw a chevron of width `cw` centred in the box x,y,w,h, pointing down or up"
function entry_chevron(x::Real, y::Real, w::Real, h::Real, cw::Real, down::Bool)::Nothing
    ch = cw / 2.0
    cx = x + (w - cw) / 2.0
    cy = y + (h - ch) / 2.0
    dpts = [fpoint(cx, cy), fpoint(cx + cw / 2.0, cy + ch), fpoint(cx + cw, cy)]
    upts = [fpoint(cx, cy + ch), fpoint(cx + cw / 2.0, cy), fpoint(cx + cw, cy + ch)]
    pen = r_thickness(1.5)

    r_dash(NAME_none)
    r_polygon(down ? dpts : upts, 3, 0)
    r_thickness(pen)
    return nothing
end

# PORT: sdlmenu.c ws_entry_field
"""
ws_entry_field() is used by classes that need to create an editable field of specified dimensions. If the field happens to be
not editable now, this is indicated by `editable'.

The field is a flat rounded box.  An editable field is filled with the theme colour `ui_window_background`; its border is
`ui_separator`, or a wider `ui_accent` border if it has the keyboard focus.  The combo box and stepper buttons are chevrons in
the `bw` pixels at the right of the field.
"""
@pce function ws_entry_field(
    gr::Graphical, x::Int, y::Int, w::Int, h::Int, bw::Int, flags::Int
)::status
    editable = flags & TEXTFIELD_EDITABLE != 0
    focus = editable && hasInputFocusDialogItem(gr)
    fill = editable ? theme_colour(:c_field, "ui_window_background") : NIL
    old = r_colour(
        if focus
            theme_colour(:c_accent, "ui_accent")
        else
            theme_colour(:c_separator, "ui_separator")
        end
    )

    r_thickness(focus ? 2 : 1)
    r_dash(NAME_none)
    if gr.active == OFF                # drawn in <-inactive_colour: fade
        r_push_group()
        r_smooth_box(x, y, w, h, FIELD_RADIUS, fill)
        r_pop_group_with_alpha(INACTIVE_ALPHA)
    else
        r_smooth_box(x, y, w, h, FIELD_RADIUS, fill)
    end
    r_thickness(1)
    r_colour(editable ? old : ws_3d_grey())

    if flags & TEXTFIELD_COMBO != 0
        entry_chevron(x + w - bw, y, bw, h, 8.4, flags & TEXTFIELD_COMBO_DOWN == 0)
    end
    if flags & TEXTFIELD_STEPPER != 0
        cw = Float64(bw)
        bh = h / 2.0
        bx = x + w - cw

        if flags & (TEXTFIELD_INCREMENT | TEXTFIELD_DECREMENT) != 0
            by = flags & TEXTFIELD_INCREMENT != 0 ? y + 2 : y + bh

            r_fill(bx, by, cw - 2, bh - 2, theme_colour(:c_pressed, "ui_button_pressed"))
        end
        entry_chevron(bx, y + 1, cw, bh, 7, false)
        entry_chevron(bx, y + bh - 1, cw, bh, 7, true)
    end

    r_colour(old)
    return SUCCEED
end

# ── message box ─────────────────────────────────────────────────────────────────────────────────────────

# SDL_ShowMessageBox() blocks the calling thread until the user closes the box.  On Wayland it runs zenity as a separate
# process, so if the main thread makes the call, no events are processed, the windows are not redrawn and the compositor may
# report the application as not responding.  We therefore run it in a helper thread while the main thread keeps dispatching
# events (see sdl_dispatch_without_input()).

@static if !Sys.isapple() && !Sys.iswindows()      # C's MESSAGE_BOX_THREAD
    # PORT: sdlmenu.c message_box_job
    mutable struct message_box_job <: WsStruct
        const data::Base.RefValue{SDL_MessageBoxData}
        const buttonid::Base.RefValue{Cint}
        rc::Bool
        @atomic done::Int
    end

    # PORT: sdlmenu.c message_box_thread
    function message_box_thread(closure::Ptr{Cvoid})::Cint
        job = record_of(closure)::message_box_job

        job.rc = SDL_ShowMessageBox(job.data, job.buttonid)
        @atomic job.done = 1
        sdl_alert()

        return 0
    end

    # PORT: sdlmenu.c message_box_done
    message_box_done(job::message_box_job)::Bool = (@atomic job.done) != 0

    # PORT: sdlmenu.c wayland_driver
    function wayland_driver()::Bool
        driver = SDL_GetCurrentVideoDriver()

        return driver != C_NULL && unsafe_string(driver) == "wayland"
    end
end

# PORT: sdlmenu.c show_message_box
function show_message_box(
    data::Base.RefValue{SDL_MessageBoxData}, buttonid::Base.RefValue{Cint}
)::Bool
    @static if !Sys.isapple() && !Sys.iswindows()
        if SDL_IsMainThread() && wayland_driver()
            job = message_box_job(data, Ref(buttonid[]), false, 0)
            thread = SDL_CreateThread(
                @cfunction(message_box_thread, Cint, (Ptr{Cvoid},)), "message-box",
                record_pointer(job)
            )

            if thread != C_NULL
                sdl_dispatch_without_input(message_box_done, job)
                SDL_WaitThread(thread, C_NULL)
                forget_record(job)
                buttonid[] = job.buttonid[]
                return job.rc
            end
            forget_record(job)
        end
    end

    return SDL_ShowMessageBox(data, buttonid)
end

"What C reads through a `char *`: the text up to its first zero character (a Cstring made of a String refuses one)."
c_text_sdl(s::String)::String = String(first(eachsplit(s, '\0')))

# PORT: sdlmenu.c ws_message_box
"""
Show a message box with the specified message. `flags` is MBX_INFORM, MBX_ERROR or MBX_CONFIRM. The answer is MBX_OK,
MBX_CANCEL or MBX_NOTHANDLED; the latter is returned if the system message box fails.
"""
@pce function ws_message_box(
    client::PceAny, title::CharArray, msg::CharArray, flags::Int
)::Int
    message = c_text_sdl(stringToUTF8(msg.data, nothing))
    title_s = c_text_sdl(
        notDefault(title) ? stringToUTF8(title.data, nothing) : "SWI-Prolog"
    )
    ok, cancel = "OK", "Cancel"
    window = Ptr{SDL_Window}(C_NULL)

    fr = getFrameVisual(client)
    @DEBUG NAME_inform Cprintf("client: %s; frame: %s\n", pp(client), pp(fr))
    if fr !== nothing
        f = sdl_frame(fr, false)
        f !== nothing && (window = f.ws_window)
    end

    GC.@preserve message title_s ok cancel begin
        c(s) = Base.unsafe_convert(Cstring, s)
        btns = SDL_MessageBoxButtonData[]
        boxflags = SDL_MESSAGEBOX_BUTTONS_LEFT_TO_RIGHT
        if flags == MBX_INFORM
            boxflags |= SDL_MESSAGEBOX_INFORMATION
            push!(btns, SDL_MessageBoxButtonData(0, MBX_OK, c(ok)))
        elseif flags == MBX_ERROR
            boxflags |= SDL_MESSAGEBOX_INFORMATION
            push!(btns, SDL_MessageBoxButtonData(0, MBX_OK, c(ok)))
        elseif flags == MBX_CONFIRM
            boxflags |= SDL_MESSAGEBOX_WARNING
            push!(btns, SDL_MessageBoxButtonData(0, MBX_OK, c(ok)))
            push!(btns, SDL_MessageBoxButtonData(0, MBX_CANCEL, c(cancel)))
        end

        buttonid = Ref{Cint}(MBX_NOTHANDLED)
        rc = GC.@preserve btns show_message_box(
            Ref(
                SDL_MessageBoxData(
                    boxflags,
                    window,
                    c(title_s),
                    c(message),
                    length(btns),
                    pointer(btns),
                    C_NULL
                )
            ),
            buttonid
        )
    end

    return rc ? Int(buttonid[]) : MBX_NOTHANDLED
end
