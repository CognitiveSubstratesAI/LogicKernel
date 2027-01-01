# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlmenubar.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# The XPCE half of the native MacOS menu bar; the Cocoa half is sdlnsmenu.m. As in C the whole file is for MacOS only: the
# other systems have the inline functions of sdlmenubar.h (headers.jl). What Cocoa keeps as `void *` is an object here.

@static if Sys.isapple()
    # PORT: sdlmenubar.c menu_invocation
    mutable struct menu_invocation <: WsStruct
        const mb::MenuBar
        const item::MenuItem
        const popups::Vector{PopupObj} # innermost first
    end

    mutable struct sdlmenubar_state
        installed_menubar::Union{Nothing, MenuBar}     # what Cocoa currently shows
        menubar_setup_done::Bool
        updating::Bool                 # of pce_popup_update()
    end
    const S_sdlmenubar = sdlmenubar_state(nothing, false, false)

    # ── availability ────────────────────────────────────────────────────────────────────────────────────

    # PORT: sdlmenubar.c ws_has_native_menubar
    """
    Native menus need a real Cocoa NSApp.  Under SDL_VIDEODRIVER=dummy, which is what the test suite uses, there is none, so
    we keep drawing the XPCE menu bar and the headless tests see unchanged geometry.
    """
    @pce function ws_has_native_menubar(mb::Union{Nothing, MenuBar})::Bool
        drv = SDL_GetCurrentVideoDriver()

        # not cached: this may be called before the video driver is up
        (drv == C_NULL || unsafe_string(drv) != "cocoa") && return false

        # Per instance, so a subclass can opt out with its own class_variable(native, bool, @off).
        val = if mb !== nothing
            getClassVariableValueObject(mb, NAME_native)
        else
            getClassVariableValueClass(GD.ClassMenuBar, NAME_native)
        end

        return val == ON
    end

    # ── frame -> menu_bar ───────────────────────────────────────────────────────────────────────────────

    # PORT: sdlmenubar.c device_menu_bar
    @pce function device_menu_bar(dev::Device)::Union{Nothing, MenuBar}
        @for_cell cell dev.graphicals begin
            gr = cell.value

            instanceOfObject(gr, GD.ClassMenuBar) && return MenuBar(gr)
            if instanceOfObject(gr, GD.ClassDevice)
                mb = device_menu_bar(gr)

                mb !== nothing && return mb
            end
        end

        return nothing
    end

    # PORT: sdlmenubar.c frame_menu_bar as frame_menu_bar_sdlmenubar
    @pce function frame_menu_bar_sdlmenubar(fr::FrameObj)::Union{Nothing, MenuBar}
        fr.kind != NAME_toplevel && return nothing

        @for_cell cell fr.members begin
            mb = device_menu_bar(cell.value)

            mb !== nothing && return mb
        end

        return nothing
    end

    # ── activation ──────────────────────────────────────────────────────────────────────────────────────

    # PORT: sdlmenubar.c menubar_setup
    function menubar_setup()::Nothing
        if !S_sdlmenubar.menubar_setup_done
            # Same name SDL was given in setPceThread(): `SWI-Prolog' for a bundle, `swipl-win' for epilog, else `swipl'.
            # See sdl.c.
            p = SDL_GetAppMetadataProperty(SDL_PROP_APP_METADATA_NAME_STRING)
            app = p == C_NULL ? "" : unsafe_string(p)

            S_sdlmenubar.menubar_setup_done = true
            ns_menubar_setup(isempty(app) ? "SWI-Prolog" : app)
        end
        return nothing
    end

    # PORT: sdlmenubar.c ws_menubar_activate_frame
    @pce function ws_menubar_activate_frame(fr::FrameObj)::Nothing
        ws_has_native_menubar(nothing) || return nothing

        menubar_setup()

        mb = frame_menu_bar_sdlmenubar(fr)

        if mb != S_sdlmenubar.installed_menubar
            S_sdlmenubar.installed_menubar = mb
            ns_menubar_install(mb)
        end
    end

    # PORT: sdlmenubar.c ws_menubar_changed
    @pce function ws_menubar_changed(mb::MenuBar)::Nothing
        ws_has_native_menubar(mb) && mb == S_sdlmenubar.installed_menubar &&
            ns_menubar_dirty(mb)
    end

    # PORT: sdlmenubar.c ws_menubar_destroyed
    @pce function ws_menubar_destroyed(mb::MenuBar)::Nothing
        if mb == S_sdlmenubar.installed_menubar
            S_sdlmenubar.installed_menubar = nothing
            ws_has_native_menubar(mb) && ns_menubar_forget(mb)
        end
    end

    # ── accelerators ────────────────────────────────────────────────────────────────────────────────────

    # menu_item<-accelerator is a display label and comes in two flavours: hard-coded ASCII such as `Shift-Ctrl-M' or `F5'
    # (epilog.pl), and the Apple glyph form `<cmd><shift>M' produced by key_binding <-accelerator_label
    # (prolog/boot/pce_keybinding.pl).  Accept both and fail silently on anything else.
    #
    # A Control accelerator is offered to MacOS as Command: that is purely additive, as the original Control keystroke still
    # reaches XPCE.  An accelerator that already says Command is passed through unchanged.

    # PORT: sdlmenubar.c modnames
    const modnames = (
        ("\\C-", PCE_MOD_CONTROL),
        ("Ctrl-", PCE_MOD_CONTROL),
        ("Control-", PCE_MOD_CONTROL),
        ("⌃", PCE_MOD_CONTROL),        # UP ARROWHEAD
        ("\\S-", PCE_MOD_SHIFT),
        ("Shift-", PCE_MOD_SHIFT),
        ("⇧", PCE_MOD_SHIFT),          # UPWARDS WHITE ARROW
        ("\\s-", PCE_MOD_COMMAND),
        ("Super-", PCE_MOD_COMMAND),
        ("Cmd-", PCE_MOD_COMMAND),
        ("Command-", PCE_MOD_COMMAND),
        ("⌘", PCE_MOD_COMMAND),        # PLACE OF INTEREST SIGN
        ("Alt-", PCE_MOD_OPTION),
        ("Meta-", PCE_MOD_OPTION),
        ("M-", PCE_MOD_OPTION),
        ("⌥", PCE_MOD_OPTION)         # OPTION KEY
    )

    # PORT: sdlmenubar.c NS_F1_KEY
    "Function keys are NSF1FunctionKey... in the Unicode private use area."
    const NS_F1_KEY = 0xF704

    # PORT: sdlmenubar.c utf8_put
    "Stores `code` as UTF-8 when it fits in `len` bytes with C's 0 after it."
    function utf8_put(out::Ref{String}, len::Int, code::Integer)::Bool
        if code < 0x80
            len < 2 && return false
            out[] = String(UInt8[code])
        elseif code < 0x800
            len < 3 && return false
            out[] = String(UInt8[0xc0 | (code >> 6), 0x80 | (code & 0x3f)])
        else
            len < 4 && return false
            out[] = String(
                UInt8[
                    0xe0 | (code >> 12), 0x80 | ((code >> 6) & 0x3f), 0x80 | (code & 0x3f)
                ]
            )
        end

        return true
    end

    # Named keys.  characterName() writes them between angle brackets, e.g. `<cursor_left>', and
    # key_binding<-accelerator_label turns that into a glyph on MacOS, so accept both.  MacOS spells these in the Unicode
    # private use area and NSMenuItem draws the usual glyph.
    # PORT: sdlmenubar.c fkeys
    const fkeys = (
        ("<cursor_up>", 0xF700),       # NSUpArrowFunctionKey
        ("↑", 0xF700),
        ("<cursor_down>", 0xF701),
        ("↓", 0xF701),
        ("<cursor_left>", 0xF702),
        ("←", 0xF702),
        ("<cursor_right>", 0xF703),
        ("→", 0xF703),
        ("<cursor_home>", 0xF729),     # NSHomeFunctionKey
        ("↖", 0xF729),
        ("<end>", 0xF72B),             # NSEndFunctionKey
        ("↘", 0xF72B),
        ("<page_up>", 0xF72C),
        ("⇞", 0xF72C),
        ("<page_down>", 0xF72D),
        ("⇟", 0xF72D)
    )
    # Both the bare name characterName() writes and the glyph key_binding<-accelerator_label turns it into on MacOS.
    # PORT: sdlmenubar.c named
    const named = (
        ("RET", '\r'), ("Return", '\r'), ("↩", '\r'),
        ("TAB", '\t'), ("Tab", '\t'), ("⇥", '\t'),
        ("SPC", ' '), ("Space", ' '), ("␣", ' '),
        ("BS", '\b'), ("Backspace", '\b'), ("⌫", '\b'),
        ("DEL", '\x7f'), ("Delete", '\x7f'), ("⌦", '\x7f'),
        ("ESC", '\x1b'), ("Escape", '\x1b'), ("⎋", '\x1b')
    )

    # PORT: sdlmenubar.c parse_accelerator
    function parse_accelerator(
        s::Union{Nothing, String}, key::Ref{String}, keylen::Int, modp::Ref{UInt32}
    )::Bool
        mods = UInt32(0)
        fkey = false                   # F1..F12: safe to take bare

        s === nothing && return false

        # "\\ex" is XPCE's own Alt-x mnemonic for a bar it draws itself, where the character is underlined in the label.  It
        # is not a key to offer the window system.  See `menu ->assign_accelerators'.
        startswith(s, "\\e") && return false

        while true                     # strip modifiers
            while startswith(s, "\u2009")      # THIN SPACE
                s = s[4:end]
            end

            i = findfirst(
                m -> startswith(s, m[1]) && ncodeunits(s) > ncodeunits(m[1]), modnames
            )
            i === nothing && break
            mods |= modnames[i][2]
            s = String(SubString(s, ncodeunits(modnames[i][1]) + 1))
        end

        isempty(s) && return false

        done = false
        # function keys
        m = match(r"^[Ff]([0-9]+)\z", s)
        n = m === nothing ? nothing : tryparse(Int, m[1])
        if n !== nothing && 1 <= n <= 12
            utf8_put(key, keylen, NS_F1_KEY + n - 1) || return false
            fkey = true
            done = true
        end

        if !done
            i = findfirst(k -> k[1] == s, fkeys)
            if i !== nothing
                utf8_put(key, keylen, fkeys[i][2]) || return false
                done = true
            end
        end

        if !done && startswith(s, "<")
            m = match(r"^<[Ff]([0-9]+)>\z", s)
            n = m === nothing ? nothing : tryparse(Int, m[1])
            (n !== nothing && 1 <= n <= 12) || return false        # some other named key
            utf8_put(key, keylen, NS_F1_KEY + n - 1) || return false
            fkey = true
            done = true
        end

        if !done
            i = findfirst(k -> k[1] == s, named)
            if i !== nothing
                keylen < 2 && return false
                key[] = string(named[i][2])
                done = true
            end
        end

        if !done && ncodeunits(s) == 1 # a plain character
            keylen < 2 && return false
            key[] = lowercase(s)
            done = true
        end

        if !done
            key[] = ""
            return false               # not understood; no shortcut
        end

        # A Control accelerator is offered to MacOS as Command, which is additive: the Control keystroke still reaches XPCE.
        # But when the accelerator already uses Command the Control is part of the key -- Control-Command-Left is not
        # Command-Left -- so keep both.
        if mods & PCE_MOD_CONTROL != 0 && mods & PCE_MOD_COMMAND == 0
            mods &= ~UInt32(PCE_MOD_CONTROL)
            mods |= PCE_MOD_COMMAND
        end
        # Command means the accelerator is a real XPCE binding we can hand to MacOS: routing it through the menu runs the same
        # command.  A function key is safe to take bare, as it is not text input.
        #
        # Option is NOT safe, even though it is a real binding: on MacOS it is the text composition modifier, so Option-`.' is
        # the character `>=' and Option-`e' a dead acute.  Registering PceEmacs' M-. as a key equivalent made AppKit swallow
        # the keystroke, which left the TEXT_INPUT event carrying `>=' unopposed by a pending key-down and inserted that
        # instead of running find_definition.
        #
        # Anything else -- a bare or merely shifted key -- would be taken from ordinary typing.  All of these are left to
        # XPCE, and the caller shows them as text.
        if mods & PCE_MOD_COMMAND == 0 && !fkey
            key[] = ""                 # we got as far as writing one
            return false
        end

        modp[] = mods
        return true
    end

    # PORT: sdlmenubar.c ws_menubar_key_equivalent
    """
    True when the MacOS menu bar will act on this keystroke itself. SDL's Cocoa backend reports every key event, including the
    ones the main menu has just dispatched as a key equivalent, so without this test both the menu item and the XPCE key
    binding run the command: Command-V pasted twice.  We translate the SDL keystroke the way parse_accelerator() translates a
    menu_item<-accelerator and ask Cocoa whether an enabled item claims it.
    """
    function ws_menubar_key_equivalent(ev::SDL_Event)::Bool
        event = event_as(SDL_KeyboardEvent, ev)
        k, m = event.key, event.mod
        mods = UInt32(0)
        key = Ref("")

        (!S_sdlmenubar.menubar_setup_done || !ws_has_native_menubar(nothing)) &&
            return false

        m & SDL_KMOD_SHIFT != 0 && (mods |= PCE_MOD_SHIFT)
        m & SDL_KMOD_CTRL != 0 && (mods |= PCE_MOD_CONTROL)
        m & SDL_KMOD_ALT != 0 && (mods |= PCE_MOD_OPTION)
        m & SDL_KMOD_GUI != 0 && (mods |= PCE_MOD_COMMAND)

        # Only the accelerators parse_accelerator() hands to MacOS can be claimed, so ordinary typing -- and Option, which is
        # how MacOS composes text -- never walks the menus.
        mods & PCE_MOD_COMMAND == 0 && !(k >= SDLK_F1 && k <= SDLK_F12) && return false

        if k >= Int(' ') && k < DEL
            key[] = lowercase(string(Char(k)))
        elseif k >= SDLK_F1 && k <= SDLK_F12
            utf8_put(key, 8, NS_F1_KEY + (k - SDLK_F1)) || return false
        else
            code = if k == SDLK_RETURN || k == SDLK_KP_ENTER
                0x0d
            elseif k == SDLK_TAB
                0x09
            elseif k == SDLK_BACKSPACE
                0x08
            elseif k == SDLK_ESCAPE
                0x1b
            elseif k == SDLK_DELETE
                0x7f
            elseif k == SDLK_UP
                0xF700
            elseif k == SDLK_DOWN
                0xF701
            elseif k == SDLK_LEFT
                0xF702
            elseif k == SDLK_RIGHT
                0xF703
            elseif k == SDLK_HOME
                0xF729
            elseif k == SDLK_END
                0xF72B
            elseif k == SDLK_PAGEUP
                0xF72C
            elseif k == SDLK_PAGEDOWN
                0xF72D
            else
                return false
            end
            utf8_put(key, 8, code) || return false
        end

        return ns_menubar_owns_key(key[], mods)
    end

    # ── Cocoa callbacks ─────────────────────────────────────────────────────────────────────────────────

    # Everything below is called from sdlnsmenu.m on the SDL main thread.

    # PORT: sdlmenubar.c alive as alive_sdlmenubar
    @pce function alive_sdlmenubar(obj::PceAny, cl::Class)::Bool
        return obj !== nothing && !isNil(obj) && !onFlag(obj, F_FREED | F_FREEING) &&
               instanceOfObject(obj, cl)
    end

    # PORT: sdlmenubar.c label_text as label_text_sdlmenubar
    "The text that C writes into `out`, of at most `len - 1` bytes."
    @pce function label_text_sdlmenubar(label::PceAny, fallback::PceAny, len::Int)::String
        s = ""

        if instanceOfObject(label, GD.ClassCharArray)
            s = charArrayToUTF8(CharArray(label))
        elseif instanceOfObject(fallback, GD.ClassCharArray)
            s = charArrayToUTF8(CharArray(fallback))
        end

        isempty(s) && return "..."     # e.g. an image label
        return ncodeunits(s) < len ? s : String(codeunits(s)[1:(len - 1)])
    end

    # PORT: sdlmenubar.c pce_menubar_popup_count
    @pce function pce_menubar_popup_count(mb::PceAny)::Int
        alive_sdlmenubar(mb, GD.ClassMenuBar) || return 0

        return valInt(getSizeChain(MenuBar(mb).members))
    end

    # PORT: sdlmenubar.c pce_menubar_popup
    @pce function pce_menubar_popup(
        mb::PceAny, i::Int, title::Ref{String}, titlelen::Int, popup::Ref{PceAny},
        is_help::Ref{Bool}
    )::Bool
        alive_sdlmenubar(mb, GD.ClassMenuBar) || return false
        o = getNth0Chain(MenuBar(mb).members, toInt(i))
        alive_sdlmenubar(o, GD.ClassPopup) || return false
        p = PopupObj(o)

        title[] = label_text_sdlmenubar(p.label, p.name, titlelen)
        popup[] = p
        is_help[] = p.name == NAME_help

        return true
    end

    # PORT: sdlmenubar.c menubar_event
    """
    Menu code routinely refers to @event: Epilog builds both the messages and the conditions of its menu bar around
    `@event?receiver?frame'. The drawn menu bar runs them from inside event dispatch, where @event is bound.  We run from
    -menuNeedsUpdate: and from the SDL event queue, so we must bind one ourselves.

    Leaving it unbound is not merely a failed lookup: `@nil <-receiver' raises an XPCE error, and reporting that error writes
    to the Epilog console.  That write blocks once the pty buffer fills, and the pty is drained by the main thread -- which,
    when this runs from a menu delegate, is sitting inside AppKit's menu tracking loop.  The application deadlocks.

    Answer NULL if the menu_bar is not in a window; the caller then runs without a bound event.
    """
    @pce function menubar_event(mb::MenuBar)::Union{Nothing, EventObj}
        sw = getWindowGraphical(mb)

        sw === nothing && return nothing

        return newObject(
            GD.ClassEvent, NAME_msLeftUp, sw, DEFAULT, DEFAULT, DEFAULT, DEFAULT
        )
    end

    # PORT: sdlmenubar.c pce_popup_update
    @pce function pce_popup_update(mb::PceAny, popup::PceAny)::Nothing
        S = S_sdlmenubar
        # guard against re-entry
        (
            S.updating || !alive_sdlmenubar(popup, GD.ClassPopup) ||
            !alive_sdlmenubar(mb, GD.ClassMenuBar)
        ) &&
            return nothing
        m = MenuBar(mb)

        S.updating = true
        pceMTLock()
        mark = markAnswerStack()
        ev = menubar_event(m)
        if ev !== nothing
            addCodeReference(ev)
            @withLocalVars begin       # as showPopupMenuBar() does
                assignVar(GD.EVENT, ev, NAME_local)
                @assign ev receiver m
                sendPCE(popup, NAME_update, m)
            end
            delCodeReference(ev)
            freeableObj(ev)
        else
            sendPCE(popup, NAME_update, m)
        end
        rewindAnswerStack(mark, NIL)
        pceMTUnlock()
        S.updating = false
    end

    # PORT: sdlmenubar.c pce_popup_item_count
    @pce function pce_popup_item_count(popup::PceAny)::Int
        alive_sdlmenubar(popup, GD.ClassPopup) || return 0

        return valInt(getSizeChain(PopupObj(popup).members))
    end

    # PORT: sdlmenubar.c pce_popup_item
    function pce_popup_item(popup::PceAny, i::Int, out::pce_menu_item)::Bool
        alive_sdlmenubar(popup, GD.ClassPopup) || return false
        p = PopupObj(popup)
        o = getNth0Chain(p.members, toInt(i))
        alive_sdlmenubar(o, GD.ClassMenuItem) || return false
        mi = MenuItem(o)

        out.key = out.shortcut = ""
        out.modifiers = 0
        out.submenu = nothing
        out.title = label_text_sdlmenubar(mi.label, mi.value, 256)
        out.enabled = mi.active == ON
        out.checked = p.show_current == ON && mi.selected == ON
        out.separator = mi.end_group == ON
        out.token = mi

        if notNil(mi.popup) && alive_sdlmenubar(mi.popup, GD.ClassPopup)
            out.kind = PCE_MI_SUBMENU
            out.submenu = mi.popup
        else
            out.kind = PCE_MI_NORMAL

            if isName(mi.accelerator)
                acc = nameToUTF8(mi.accelerator)
                key, modifiers = Ref(""), Ref(UInt32(0))

                if parse_accelerator(acc, key, 32, modifiers)
                    out.modifiers = modifiers[]
                else
                    # Not a keystroke MacOS can attach to the item: a two-key sequence such as `^X ^S', or a key we will not
                    # take from the editor.  Show it as text so the binding is still visible.
                    out.shortcut = ncodeunits(acc) < 64 ? acc : String(codeunits(acc)[1:63])
                end
                out.key = key[]
            end
        end

        return true
    end

    # ── execute ─────────────────────────────────────────────────────────────────────────────────────────

    # popup->execute (src/men/popup.c) walks p = p->selected_item, so for a pull-right the parent popup must hold the
    # sub-POPUP and only the innermost popup the menu_item.  The chain comes from Cocoa (see pce_menu_invoke() in
    # sdlnsmenu.h); we cannot walk popup<-context, which menu_item->popup does not set.

    # PORT: sdlmenubar.c pce_menu_invoke
    """
    Called from the Cocoa action.  We may still be inside AppKit's menu tracking loop, so do not run Prolog here: hand the
    invocation to the SDL event queue and let ws_dispatch() execute it.
    """
    function pce_menu_invoke(
        mb::PceAny, popups::Vector{PceAny}, npopups::Int, item::PceAny
    )::Nothing
        if !alive_sdlmenubar(item, GD.ClassMenuItem) ||
            !alive_sdlmenubar(mb, GD.ClassMenuBar) ||
            npopups <= 0 || npopups > PCE_MAX_MENU_DEPTH
            return nothing
        end

        all(p -> alive_sdlmenubar(p, GD.ClassPopup), @view popups[1:npopups]) ||
            return nothing

        inv = menu_invocation(
            MenuBar(mb),
            MenuItem(item),
            PopupObj[PopupObj(p) for p in @view popups[1:npopups]]
        )
        addCodeReference(inv.item)     # all released by ws_menubar_event()
        addCodeReference(inv.mb)
        foreach(addCodeReference, inv.popups)

        ev = Ref(
            event_of(SDL_UserEvent(MY_EVENT_MENU, 0, 0, 0, 0, record_pointer(inv), C_NULL))
        )
        if !SDL_PushEvent(ev)
            delCodeReference(inv.item)
            delCodeReference(inv.mb)
            foreach(delCodeReference, inv.popups)
            forget_record(inv)
        end
        return nothing
    end

    # PORT: sdlmenubar.c pce_menu_quit
    function pce_menu_quit()::Nothing
        # NULL item means Quit
        SDL_PushEvent(
            Ref(event_of(SDL_UserEvent(MY_EVENT_MENU, 0, 0, 0, 0, C_NULL, C_NULL)))
        )
        return nothing
    end

    # PORT: sdlmenubar.c ws_menubar_event
    function ws_menubar_event(ev::SDL_Event)::Bool
        event_type(ev) != MY_EVENT_MENU && return false

        data1 = event_as(SDL_UserEvent, ev).data1

        if data1 == C_NULL             # Quit from the application menu
            hostAction(HOST_HALT)
            return true
        end
        inv = record_of(data1)::menu_invocation

        if alive_sdlmenubar(inv.item, GD.ClassMenuItem) &&
            alive_sdlmenubar(inv.mb, GD.ClassMenuBar)
            top = inv.popups[end]

            pceMTLock()
            mark = markAnswerStack()

            # The popup holding the item selects the item; every popup above it selects the popup below it.
            for (i, p) in enumerate(inv.popups)
                if alive_sdlmenubar(p, GD.ClassPopup)
                    @assign p selected_item (i == 1 ? inv.item : inv.popups[i - 1])
                end
            end

            ev2 = menubar_event(inv.mb)
            if ev2 !== nothing
                addCodeReference(ev2)
                @withLocalVars begin
                    assignVar(GD.EVENT, ev2, NAME_local)
                    @assign ev2 receiver inv.mb
                    sendPCE(top, NAME_execute, inv.mb)
                end
                delCodeReference(ev2)
                freeableObj(ev2)
            else
                sendPCE(top, NAME_execute, inv.mb)
            end

            for p in inv.popups
                onFlag(p, F_FREED | F_FREEING) || @assign p selected_item NIL
            end

            rewindAnswerStack(mark, NIL)
            pceMTUnlock()
        end

        delCodeReference(inv.item)
        delCodeReference(inv.mb)
        foreach(delCodeReference, inv.popups)
        forget_record(inv)

        return true
    end
end
