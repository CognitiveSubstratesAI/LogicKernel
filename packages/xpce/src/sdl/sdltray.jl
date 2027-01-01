# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdltray.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Icons in the system tray.  The menu of the icon is built from the popup of the tray_icon.  SDL calls the callback of a menu
# entry from its event processing.  We then push MY_EVENT_TRAY and execute the popup from sdl_tray_event(), as for the native
# MacOS menu bar (see sdlmenubar.c).

# PORT: sdltray.c MAX_DEPTH as MAX_TRAY_DEPTH
const MAX_TRAY_DEPTH = 8               # nesting of sub-popups
# PORT: sdltray.c LABEL_LEN
const LABEL_LEN = 256

# PORT: sdltray.c tray_entry
mutable struct tray_entry <: WsStruct
    const tray::TrayIcon
    const item::MenuItem
    const popups::Vector{PopupObj}     # popup of item first, top last
    const entry::Ptr{SDL_TrayEntry}
end

# PORT: sdltray.c ws_tray
mutable struct ws_tray <: WsStruct
    tray::Ptr{SDL_Tray}
    const entries::Vector{tray_entry}  # C's list has the last one first
end

# PORT: sdltray.c label_text as label_text_sdltray
"The text that C writes into `out`, of at most `len - 1` bytes."
@pce function label_text_sdltray(label::PceAny, fallback::PceAny, len::Int)::String
    s = ""

    if instanceOfObject(label, GD.ClassCharArray)
        s = c_text_sdl(charArrayToUTF8(CharArray(label)))
    elseif instanceOfObject(fallback, GD.ClassCharArray)
        s = c_text_sdl(charArrayToUTF8(CharArray(fallback)))
    end

    isempty(s) && return "..."
    return ncodeunits(s) < len ? s : String(codeunits(s)[1:(len - 1)])
end

# PORT: sdltray.c alive as alive_sdltray
@pce function alive_sdltray(obj::PceAny, cl::Class)::Bool
    return obj !== nothing && notNil(obj) && !onFlag(obj, F_FREED | F_FREEING) &&
           instanceOfObject(obj, cl)
end

# PORT: sdltray.c free_entries
function free_entries(wt::ws_tray)::Nothing
    foreach(forget_record, wt.entries)
    empty!(wt.entries)
    return nothing
end

# PORT: sdltray.c entry_clicked
"Called by SDL; `userdata` is a tray_entry."
function entry_clicked(userdata::Ptr{Cvoid}, entry::Ptr{SDL_TrayEntry})::Cvoid
    te = record_of(userdata)
    te isa tray_entry || return nothing                    # C: memory that is given back
    inv = tray_entry(te.tray, te.item, copy(te.popups), te.entry)      # survives a rebuild

    addCodeReference(inv.tray)
    addCodeReference(inv.item)
    foreach(addCodeReference, inv.popups)

    SDL_PushEvent(
        Ref(event_of(SDL_UserEvent(MY_EVENT_TRAY, 0, 0, 0, 0, record_pointer(inv), C_NULL)))
    )
    return nothing
end

# PORT: sdltray.c build_menu
"Add the items of `p` to `menu`.  `path` holds the popups above `p`, top first."
function build_menu(
    wt::ws_tray, t::TrayIcon, menu::Ptr{SDL_TrayMenu}, p::PopupObj, path::Vector{PopupObj},
    depth::Int
)::Nothing
    @for_cell cell p.members begin
        mi = MenuItem(cell.value)

        label = label_text_sdltray(mi.label, mi.value, LABEL_LEN)
        if notNil(mi.popup) && depth + 1 < MAX_TRAY_DEPTH
            flags = SDL_TRAYENTRY_SUBMENU
            mi.active == OFF && (flags |= SDL_TRAYENTRY_DISABLED)

            e = SDL_InsertTrayEntryAt(menu, -1, label, flags)
            sub = e != C_NULL ? SDL_CreateTraySubmenu(e) : Ptr{SDL_TrayMenu}(C_NULL)

            if sub != C_NULL
                build_menu(wt, t, sub, mi.popup, [path[1:depth]; p], depth + 1)
            end
        else
            if p.multiple_selection == ON
                flags = SDL_TRAYENTRY_CHECKBOX
                mi.selected == ON && (flags |= SDL_TRAYENTRY_CHECKED)
            else
                flags = SDL_TRAYENTRY_BUTTON
            end
            mi.active == OFF && (flags |= SDL_TRAYENTRY_DISABLED)

            e = SDL_InsertTrayEntryAt(menu, -1, label, flags)

            if e != C_NULL
                te = tray_entry(t, mi, [p; reverse(path[1:depth])], e)
                push!(wt.entries, te)
                callback = @cfunction(
                    entry_clicked, Cvoid, (Ptr{Cvoid}, Ptr{SDL_TrayEntry})
                )
                SDL_SetTrayEntryCallback(e, callback, record_pointer(te))
            end
        end

        if mi.end_group == ON && notNil(cell.next)
            SDL_InsertTrayEntryAt(menu, -1, C_NULL, 0)     # separator
        end
    end
    return nothing
end

# PORT: sdltray.c create_sdl_tray
function create_sdl_tray(t::TrayIcon)::Ptr{SDL_Tray}
    icon = pceImage2SDL_Surface(t.image)
    tooltip = notNil(t.tooltip) ? charArrayToUTF8(t.tooltip) : C_NULL
    tray = SDL_CreateTray(icon, tooltip)

    icon != C_NULL && SDL_DestroySurface(icon)

    return tray
end

# PORT: sdltray.c build_tray_menu
function build_tray_menu(wt::ws_tray, t::TrayIcon)::status
    if notNil(t.popup)
        menu = SDL_CreateTrayMenu(wt.tray)

        menu == C_NULL &&
            return errorPce(t, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))
        build_menu(wt, t, menu, t.popup, PopupObj[], 0)
    end

    return SUCCEED
end

# PORT: sdltray.c ws_tray_menu
"""
Rebuild the menu.  The GTK implementation of SDL 3.4 does not survive removing the entries of a menu with a submenu, so we
create a new tray.
"""
@pce function ws_tray_menu(t::TrayIcon)::status
    wt = t.ws_ref::Union{Nothing, ws_tray}

    wt === nothing && return FAIL
    tray = create_sdl_tray(t)
    tray == C_NULL &&
        return errorPce(t, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))

    SDL_DestroyTray(wt.tray)
    free_entries(wt)
    wt.tray = tray

    return build_tray_menu(wt, t)
end

# PORT: sdltray.c ws_create_tray
@pce function ws_create_tray(t::TrayIcon)::status
    tray = create_sdl_tray(t)

    tray == C_NULL &&
        return errorPce(t, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))

    wt = ws_tray(tray, tray_entry[])
    t.ws_ref = wt

    return build_tray_menu(wt, t)
end

# PORT: sdltray.c ws_destroy_tray
@pce function ws_destroy_tray(t::TrayIcon)::Nothing
    wt = t.ws_ref::Union{Nothing, ws_tray}

    if wt !== nothing
        SDL_DestroyTray(wt.tray)
        free_entries(wt)
        t.ws_ref = nothing
    end
end

# PORT: sdltray.c ws_tray_image
@pce function ws_tray_image(t::TrayIcon)::status
    wt = t.ws_ref::Union{Nothing, ws_tray}

    wt === nothing && return FAIL
    icon = pceImage2SDL_Surface(t.image)
    icon == C_NULL && return FAIL
    SDL_SetTrayIcon(wt.tray, icon)
    SDL_DestroySurface(icon)

    return SUCCEED
end

# PORT: sdltray.c ws_tray_tooltip
@pce function ws_tray_tooltip(t::TrayIcon)::status
    wt = t.ws_ref::Union{Nothing, ws_tray}

    wt === nothing && return FAIL
    SDL_SetTrayTooltip(wt.tray, notNil(t.tooltip) ? charArrayToUTF8(t.tooltip) : C_NULL)

    return SUCCEED
end

# PORT: sdltray.c ws_tray_test_click
@pce function ws_tray_test_click(t::TrayIcon, label::CharArray)::status
    wt = t.ws_ref::Union{Nothing, ws_tray}
    l = c_text_sdl(charArrayToUTF8(label))

    wt === nothing && return FAIL
    for te in Iterators.reverse(wt.entries)
        el = SDL_GetTrayEntryLabel(te.entry)

        if el != C_NULL && unsafe_string(el) == l
            SDL_ClickTrayEntry(te.entry)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: sdltray.c sdl_tray_event
"""
Execute a clicked entry.  The popup holding the item selects the item and every popup above it the popup below it, so
->execute of the top popup runs the right message.
"""
function sdl_tray_event(event::SDL_Event)::Bool
    event_type(event) != MY_EVENT_TRAY && return false

    inv = record_of(event_as(SDL_UserEvent, event).data1)::tray_entry

    if alive_sdltray(inv.item, GD.ClassMenuItem) &&
        alive_sdltray(inv.tray, GD.ClassTrayIcon)
        top = inv.popups[end]

        pceMTLock()
        mark = markAnswerStack()
        for (i, p) in enumerate(inv.popups)
            if alive_sdltray(p, GD.ClassPopup)
                @assign p selected_item (i == 1 ? inv.item : inv.popups[i - 1])
            end
        end
        alive_sdltray(top, GD.ClassPopup) && sendPCE(top, NAME_execute, inv.tray)
        for p in inv.popups
            alive_sdltray(p, GD.ClassPopup) && @assign p selected_item NIL
        end
        rewindAnswerStack(mark, NIL)
        pceMTUnlock()
    end

    delCodeReference(inv.tray)
    delCodeReference(inv.item)
    foreach(delCodeReference, inv.popups)
    forget_record(inv)

    return true
end
