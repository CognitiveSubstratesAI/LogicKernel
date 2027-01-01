# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlnsmenu.m @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# The Cocoa half of the native MacOS menu bar; the other half is sdlmenubar.jl. XPCE.jl includes the file on MacOS only, after
# sdlnscolour.jl, which has the interface to Objective-C, and as nsstring() the utf8() of this C file; it loads on every system. Written, not verified on the
# system itself. The numbers, layouts and C types are read from the headers sdlnscolour.jl names; the selectors and their types from
# <AppKit/NSMenu.h>, NSMenuItem.h, NSApplication.h, NSEvent.h, NSWindow.h, <Foundation/NSArray.h>, NSString.h and <objc/NSObject.h>.
#
# The three classes are made by the runtime's functions at the first ns_menubar_setup(). Their properties (`mb`, `popup`, `item`) are
# xpce's objects, which are Julia records: they are in the table `payloads` under the address of the Cocoa object, and leave it when
# that is deallocated. New objects are autoreleased here, as the compiler does it for C; the menus of the state are owned.

"The three properties of an XPCEMenuRef; an XPCEMenuDelegate has the first two."
struct menu_payload
    mb::PceAny
    popup::PceAny
    item::PceAny
end

"The globals of sdlnsmenu.m."
mutable struct sdlnsmenu_state
    main_menu::objc_id                 # [NSApp mainMenu]
    app_menu::objc_id                  # the application menu
    window_menu::objc_id               # the Window menu
    menu_target::objc_id
    installed_mb::PceAny               # menu_bar currently shown
    payloads::Dict{objc_id, menu_payload}
end
const S_sdlnsmenu = sdlnsmenu_state(
    C_NULL, C_NULL, C_NULL, C_NULL, nothing, Dict{objc_id, menu_payload}()
)

# ORIGINAL: <AppKit/NSEvent.h>, <objc/runtime.h>, <objc/message.h>
const NSEventModifierFlagShift = UInt(1) << 17  # NSEvent.h:165
const NSEventModifierFlagControl = UInt(1) << 18  # NSEvent.h:166
const NSEventModifierFlagOption = UInt(1) << 19  # NSEvent.h:167
const NSEventModifierFlagCommand = UInt(1) << 20  # NSEvent.h:168
const OBJC_ASSOCIATION_RETAIN = UInt(0x301)  # runtime.h:1641
"What receives a message to `super`."
struct objc_super  # message.h:34
    receiver::objc_id
    super_class::objc_id
end
"""
How the runtime writes the type BOOL: `c`, a signed char, on an Intel Mac; `B`, a bool, on an ARM one (objc.h:61-83, runtime.h:1852,
1865; clang's lib/Basic/TargetInfo.cpp:137 and Targets/AArch64.cpp:1660).
"""
objc_bool_type(arch::Symbol=Sys.ARCH)::String = arch === :x86_64 ? "c" : "B"

# ── messages used more than once ────────────────────────────────────────────────────────────────────────

objc_alloc(class::String)::objc_id = @objc Ptr{Cvoid} objc_getClass(class) "alloc"
objc_autorelease(obj::objc_id)::objc_id = @objc Ptr{Cvoid} obj "autorelease"
"`[[class alloc] init]`; the caller owns it."
new_owned(class::String)::objc_id = @objc Ptr{Cvoid} objc_alloc(class) "init"
"`[[NSMenu alloc] initWithTitle:title]`; the caller owns it."
new_menu(title::String)::objc_id =
    @objc Ptr{Cvoid} objc_alloc("NSMenu") "initWithTitle:" nsstring(title)::Ptr{Cvoid}
"`[[NSMenuItem alloc] initWithTitle:title action:NULL keyEquivalent:@\"\"]`, autoreleased"
function new_item(title::String)::objc_id
    mi = @objc(
        Ptr{Cvoid}, objc_alloc("NSMenuItem"), "initWithTitle:action:keyEquivalent:",
        nsstring(title)::Ptr{Cvoid}, C_NULL::Ptr{Cvoid}, nsstring("")::Ptr{Cvoid}
    )
    return objc_autorelease(mi)
end
separator_item()::objc_id = @objc Ptr{Cvoid} objc_getClass("NSMenuItem") "separatorItem"
function add_item(menu::objc_id, item::objc_id)::Nothing
    @objc Cvoid menu "addItem:" item::Ptr{Cvoid}
    return nothing
end
function set_submenu(item::objc_id, menu::objc_id)::Nothing
    @objc Cvoid item "setSubmenu:" menu::Ptr{Cvoid}
    return nothing
end
function set_target(item::objc_id, target::objc_id)::Nothing
    @objc Cvoid item "setTarget:" target::Ptr{Cvoid}
    return nothing
end
"The elements of `[menu itemArray]`."
function menu_items(menu::objc_id)::Vector{objc_id}
    array = @objc Ptr{Cvoid} menu "itemArray"
    n = @objc UInt array "count"
    items = objc_id[]
    for i in 1:Int(n)
        push!(items, @objc(Ptr{Cvoid}, array, "objectAtIndex:", (i - 1)::UInt))
    end
    return items
end

"What names the association of a menu with its delegate (C: `&delegate_key`): the address of a selector, which is unique and stays."
delegate_key()::objc_id = sel_getUid("xpce_delegate_key")

# ── the delegate ────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlnsmenu.m menuNeedsUpdate
"""
One delegate per popup.  -menuNeedsUpdate: is the analogue of showPopupMenuBar() in src/men/menubar.c: it runs `popup->update' and then
rebuilds the items.
"""
function menuNeedsUpdate(self::Ptr{Cvoid}, cmd::Ptr{Cvoid}, menu::Ptr{Cvoid})::Cvoid
    d = get(S_sdlnsmenu.payloads, self, nothing)
    d === nothing && return nothing

    pce_popup_update(d.mb, d.popup)
    populate_menu(menu, d.mb, d.popup, 0)
    return nothing
end

"Is the menu item `mi` enabled, with the key equivalent `key` (lower case) and exactly the modifiers `mods`?"
function item_has_key(mi::objc_id, key::objc_id, mods::UInt)::Bool
    enabled = @objc Bool mi "isEnabled"
    enabled || return false
    k = @objc Ptr{Cvoid} mi "keyEquivalent"
    n = @objc UInt k "length"
    n == 0 && return false
    low = @objc Ptr{Cvoid} k "lowercaseString"
    same = @objc Bool low "isEqualToString:" key::Ptr{Cvoid}
    mask = @objc UInt mi "keyEquivalentModifierMask"
    return same && mask == mods
end

# PORT: sdlnsmenu.m hasKeyEquivalent
"""
Implementing this is what keeps AppKit from calling -menuNeedsUpdate: --- and therefore Prolog --- on every single keystroke while it
searches for a key equivalent.  We answer from the items that are already there, which were populated when the menu bar was installed and
are refreshed whenever the menu is opened.
"""
function hasKeyEquivalent(
    self::Ptr{Cvoid}, cmd::Ptr{Cvoid}, menu::Ptr{Cvoid}, event::Ptr{Cvoid},
    target::Ptr{Ptr{Cvoid}},
    action::Ptr{Ptr{Cvoid}}
)::Bool
    chars = @objc Ptr{Cvoid} event "charactersIgnoringModifiers"
    flags = @objc UInt event "modifierFlags"
    mods =
        flags & (
            NSEventModifierFlagShift | NSEventModifierFlagControl |
            NSEventModifierFlagOption | NSEventModifierFlagCommand
        )

    n = @objc UInt chars "length"
    n == 0 && return false
    key = @objc Ptr{Cvoid} chars "lowercaseString"

    for mi in menu_items(menu)
        if item_has_key(mi, key, mods)
            unsafe_store!(target, @objc(Ptr{Cvoid}, mi, "target"))
            unsafe_store!(action, @objc(Ptr{Cvoid}, mi, "action"))
            return true
        end
    end

    return false
end

# ── the target ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlnsmenu.m invoke as invoke_sdlnsmenu
function invoke_sdlnsmenu(self::Ptr{Cvoid}, cmd::Ptr{Cvoid}, item::Ptr{Cvoid})::Cvoid
    payloads = S_sdlnsmenu.payloads
    ref = get(payloads, @objc(Ptr{Cvoid}, item, "representedObject"), nothing)
    popups = PceAny[]

    ref === nothing && return nothing

    # Collect the popups from the one holding the item up to the top-level one.  main_menu carries no delegate, which ends the walk.
    m = @objc Ptr{Cvoid} item "menu"
    while m != C_NULL && length(popups) < PCE_MAX_MENU_DEPTH
        at = @ccall libobjc.objc_getAssociatedObject(
            m::Ptr{Cvoid}, delegate_key()::Ptr{Cvoid}
        )::Ptr{Cvoid}
        d = get(payloads, at, nothing)

        d === nothing && break
        push!(popups, d.popup)
        m = @objc Ptr{Cvoid} m "supermenu"
    end

    isempty(popups) || pce_menu_invoke(ref.mb, popups, length(popups), ref.item)
    return nothing
end

# PORT: sdlnsmenu.m quit as quit_sdlnsmenu
function quit_sdlnsmenu(self::Ptr{Cvoid}, cmd::Ptr{Cvoid}, sender::Ptr{Cvoid})::Cvoid
    pce_menu_quit()
    return nothing
end

# PORT: sdlnsmenu.m validateMenuItem
"Menu items are enabled explicitly from menu_item<-active, so keep AppKit's automatic enabling out of it."
validateMenuItem(self::Ptr{Cvoid}, cmd::Ptr{Cvoid}, item::Ptr{Cvoid})::Bool = true

# ── the classes ─────────────────────────────────────────────────────────────────────────────────────────

"-dealloc of the two classes with properties."
function payload_dealloc(self::Ptr{Cvoid}, cmd::Ptr{Cvoid})::Cvoid
    delete!(S_sdlnsmenu.payloads, self)
    super = Ref(objc_super(self, objc_getClass("NSObject")))
    @ccall libobjc.objc_msgSendSuper(super::Ptr{objc_super}, cmd::Ptr{Cvoid})::Cvoid
    return nothing
end

# runtime.h:919, 723, 929
"Makes the subclass `name` of NSObject; each of `defs` is a selector, its function and its type as the runtime writes it."
function make_class(name::String, defs)::Nothing
    class = @ccall libobjc.objc_allocateClassPair(
        objc_getClass("NSObject")::Ptr{Cvoid}, name::Cstring, 0::Csize_t
    )::Ptr{Cvoid}
    for (selector, f, types) in defs
        @ccall libobjc.class_addMethod(
            class::Ptr{Cvoid}, sel_getUid(selector)::Ptr{Cvoid}, f::Ptr{Cvoid},
            types::Cstring
        )::Bool
    end
    @ccall libobjc.objc_registerClassPair(class::Ptr{Cvoid})::Cvoid
    return nothing
end

"The `@interface` and `@implementation` parts of the file."
function make_menu_classes()::Nothing
    dealloc = (
        "dealloc", @cfunction(payload_dealloc, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid})), "v@:"
    )
    update = @cfunction(menuNeedsUpdate, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}))
    has_key = @cfunction(
        hasKeyEquivalent, Bool,
        (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Ptr{Cvoid}}, Ptr{Ptr{Cvoid}})
    )
    run = @cfunction(invoke_sdlnsmenu, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}))
    quit = @cfunction(quit_sdlnsmenu, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}))
    validate = @cfunction(validateMenuItem, Bool, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}))

    make_class("XPCEMenuRef", (dealloc,))
    make_class(
        "XPCEMenuDelegate",
        (
            dealloc,
            ("menuNeedsUpdate:", update, "v@:@"),                  # NSMenu.h:176
            (
                "menu:hasKeyEquivalent:target:action:",
                has_key,
                objc_bool_type() * "@:@@^@^:"
            )     # sdlnsmenu.m:92
        )
    )
    make_class(
        "XPCEMenuTarget",
        (
            ("invoke:", run, "v@:@"),
            ("quit:", quit, "v@:@"),
            ("validateMenuItem:", validate, objc_bool_type() * "@:@")   # NSMenu.h:165
        )
    )
    return nothing
end

# ── building ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlnsmenu.m ns_modifiers
function ns_modifiers(mods::Integer)::UInt
    m = UInt(0)

    mods & PCE_MOD_SHIFT != 0 && (m |= NSEventModifierFlagShift)
    mods & PCE_MOD_CONTROL != 0 && (m |= NSEventModifierFlagControl)
    mods & PCE_MOD_OPTION != 0 && (m |= NSEventModifierFlagOption)
    mods & PCE_MOD_COMMAND != 0 && (m |= NSEventModifierFlagCommand)

    return m
end

# ORIGINAL: the lines of populate_menu() that make the title.
"""
An accelerator MacOS cannot own -- a two-key sequence like `^X ^S', or one we will not take from the editor -- is still worth showing.
It goes in the title, after the label.

Not as the key equivalent: AppKit draws only the first character of a multi-character one.  Nor as a right-aligned attributed title: that
sits at a tab stop of ours while AppKit right-aligns the real key equivalents in a column of its own, which gives a menu two columns of
accelerators.
"""
item_title(pmi::pce_menu_item)::String =
    if !isempty(pmi.shortcut) && isempty(pmi.key)
        pmi.title * "   " * pmi.shortcut
    else
        pmi.title
    end

# PORT: sdlnsmenu.m MAX_DEPTH as MAX_DEPTH_sdlnsmenu
const MAX_DEPTH_sdlnsmenu = 8

# ORIGINAL: what populate_menu() and ns_menubar_install() both do: the menu of `popup` with its delegate, filled.
function popup_menu(title::String, mb::PceAny, popup::PceAny, depth::Int)::objc_id
    sub = objc_autorelease(new_menu(title))
    d = objc_autorelease(new_owned("XPCEMenuDelegate"))

    S_sdlnsmenu.payloads[d] = menu_payload(mb, popup, nothing)
    @objc Cvoid sub "setDelegate:" d::Ptr{Cvoid}
    @objc Cvoid sub "setAutoenablesItems:" false::Bool
    # NSMenu holds its delegate weakly; tie the delegate to the menu.
    @ccall libobjc.objc_setAssociatedObject(
        sub::Ptr{Cvoid}, delegate_key()::Ptr{Cvoid}, d::Ptr{Cvoid},
        OBJC_ASSOCIATION_RETAIN::UInt
    )::Cvoid
    # Fill from the current model so key equivalents are live before the menu is ever opened, but do NOT run `popup->update' here: see
    # the comment on ns_menubar_install().
    populate_menu(sub, mb, popup, depth)
    return sub
end

# PORT: sdlnsmenu.m populate_menu
"""
(Re)fill `menu' from `popup'.  The caller has already run `popup->update', so menu_item<-active is current.

A pull-right is filled here rather than left to its own -menuNeedsUpdate:, so that its key equivalents are live before the menu has ever
been opened.  MAX_DEPTH guards against a popup that (directly or indirectly) contains itself.
"""
function populate_menu(menu::objc_id, mb::PceAny, popup::PceAny, depth::Int)::Nothing
    n = pce_popup_item_count(popup)

    @objc Cvoid menu "removeAllItems"

    depth >= MAX_DEPTH_sdlnsmenu && return nothing

    for i in 0:(n - 1)
        pmi = pce_menu_item("", "", "", 0, 0, false, false, false, nothing, nothing)
        pce_popup_item(popup, i, pmi) || continue

        mi = new_item(item_title(pmi))
        state = pmi.checked ? 1 : 0    # NSControlStateValueOn, NSControlStateValueOff: NSCell.h:73
        @objc Cvoid mi "setEnabled:" pmi.enabled::Bool
        @objc Cvoid mi "setState:" state::Int

        if pmi.kind == PCE_MI_SUBMENU
            set_submenu(mi, popup_menu(pmi.title, mb, pmi.submenu, depth + 1))
        else
            ref = objc_autorelease(new_owned("XPCEMenuRef"))

            S_sdlnsmenu.payloads[ref] = menu_payload(mb, popup, pmi.token)
            @objc Cvoid mi "setRepresentedObject:" ref::Ptr{Cvoid}
            set_target(mi, S_sdlnsmenu.menu_target)
            @objc Cvoid mi "setAction:" sel_getUid("invoke:")::Ptr{Cvoid}

            if !isempty(pmi.key)
                @objc Cvoid mi "setKeyEquivalent:" nsstring(pmi.key)::Ptr{Cvoid}
                @objc Cvoid mi "setKeyEquivalentModifierMask:" ns_modifiers(
                    pmi.modifiers
                )::UInt
            end                        # else: in the title
        end

        add_item(menu, mi)

        pmi.separator && add_item(menu, separator_item())
    end
    return nothing
end

# ── key equivalents ─────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlnsmenu.m menu_owns_key
"""
SDL hands us every key event, including the ones MacOS has just dispatched to a menu item as a key equivalent: SDL's Cocoa backend
reports the key from -sendEvent: whether or not the main menu consumed it.  Without this test both paths run the command, which is why
Command-V pasted twice.  We answer from the items rather than from -performKeyEquivalent:, which would run the item a third time.
"""
function menu_owns_key(menu::objc_id, key::objc_id, mods::UInt, depth::Int)::Bool
    depth >= MAX_DEPTH_sdlnsmenu && return false

    for mi in menu_items(menu)
        sub = @objc Ptr{Cvoid} mi "submenu"

        sub != C_NULL && menu_owns_key(sub, key, mods, depth + 1) && return true
        item_has_key(mi, key, mods) && return true
    end

    return false
end

# PORT: sdlnsmenu.m ns_menubar_owns_key
function ns_menubar_owns_key(key::String, mods::Integer)::Bool
    main = S_sdlnsmenu.main_menu
    (main == C_NULL || isempty(key)) && return false

    return autoreleasepool() do
        k = @objc Ptr{Cvoid} nsstring(key) "lowercaseString"

        menu_owns_key(main, k, ns_modifiers(mods), 0)
    end
end

# ── the app menu ────────────────────────────────────────────────────────────────────────────────────────

"`[menu addItemWithTitle:title action:action keyEquivalent:key]`"
function add_titled(menu::objc_id, title::String, action::String, key::String)::objc_id
    return @objc(
        Ptr{Cvoid}, menu, "addItemWithTitle:action:keyEquivalent:",
        nsstring(title)::Ptr{Cvoid}, sel_getUid(action)::Ptr{Cvoid},
        nsstring(key)::Ptr{Cvoid}
    )
end

# PORT: sdlnsmenu.m build_app_menu
function build_app_menu(appname::String)::Nothing
    S = S_sdlnsmenu
    name = isvalid(appname) ? appname : ""
    app = ns_app()

    menu = S.app_menu = new_menu(name)
    @objc Cvoid menu "setAutoenablesItems:" false::Bool

    set_target(add_titled(menu, "About $name", "orderFrontStandardAboutPanel:", ""), app)

    add_item(menu, separator_item())

    set_target(add_titled(menu, "Hide $name", "hide:", "h"), app)

    mi = add_titled(menu, "Hide Others", "hideOtherApplications:", "h")
    mask = NSEventModifierFlagCommand | NSEventModifierFlagOption
    @objc Cvoid mi "setKeyEquivalentModifierMask:" mask::UInt
    set_target(mi, app)

    set_target(add_titled(menu, "Show All", "unhideAllApplications:", ""), app)

    add_item(menu, separator_item())

    set_target(add_titled(menu, "Quit $name", "quit:", "q"), S.menu_target)
    return nothing
end

# PORT: sdlnsmenu.m build_window_menu
"""
The standard Window menu.  AppKit appends the window list.  Up to at least macOS 12, -setWindowsMenu: indexes into the menu it is given
and asserts (NSMenu -itemAtIndex: with index -1) if it is empty.

No key equivalents: Command-M is not ours to take from the editor. The actions go to the key window through the responder chain.
"""
function build_window_menu()::Nothing
    menu = S_sdlnsmenu.window_menu = new_menu("Window")

    add_titled(menu, "Minimize", "performMiniaturize:", "")
    add_titled(menu, "Zoom", "performZoom:", "")
    add_item(menu, separator_item())
    add_titled(menu, "Bring All to Front", "arrangeInFront:", "")
    return nothing
end

# ORIGINAL: the Window item, which ns_menubar_setup() and ns_menubar_install() both add.
function add_window_item()::Nothing
    witem = new_item("Window")
    set_submenu(witem, S_sdlnsmenu.window_menu)
    return add_item(S_sdlnsmenu.main_menu, witem)
end

# ── entries ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlnsmenu.m ns_menubar_setup
function ns_menubar_setup(appname::String)::Nothing
    S = S_sdlnsmenu
    S.main_menu != C_NULL && return nothing

    autoreleasepool() do
        make_menu_classes()
        S.menu_target = new_owned("XPCEMenuTarget")

        build_app_menu(appname)
        build_window_menu()

        main = S.main_menu = new_menu("")
        @objc Cvoid main "setAutoenablesItems:" false::Bool

        appitem = new_item("")
        set_submenu(appitem, S.app_menu)
        add_item(main, appitem)

        # The Window menu goes into the main menu before it is registered. ns_menubar_install() rebuilds this item in place.
        add_window_item()

        app = ns_app()
        @objc Cvoid app "setMainMenu:" main::Ptr{Cvoid}
        @objc Cvoid app "setWindowsMenu:" S.window_menu::Ptr{Cvoid}
    end
    return nothing
end

# PORT: sdlnsmenu.m ns_menubar_install
"""
Populate the whole bar by READING the XPCE model only.  We must not run `popup->update' here: this is called from
SDL_EVENT_WINDOW_FOCUS_GAINED, i.e. from inside event dispatch while a frame is being opened and other threads are mid-handshake.
Epilog's Debug and Settings conditions reach terminal_prolog_flag/4 -> call_in_thread/3, which waits on the toplevel thread while that
thread may itself be waiting on this one through in_pce_thread_sync/1 -- a circular wait that beachballs the application.

Conditions are therefore evaluated only in -menuNeedsUpdate:, when the user actually opens a menu.  That is the same moment at which
showPopupMenuBar() runs them for the drawn menu bar.
"""
function ns_menubar_install(mb)::Nothing
    main = S_sdlnsmenu.main_menu
    main == C_NULL && return nothing

    bar::PceAny = mb
    autoreleasepool() do
        help_item::objc_id = C_NULL
        help::objc_id = C_NULL

        S_sdlnsmenu.installed_mb = bar

        # Drop everything except the application menu at index 0.
        while @objc(Int, main, "numberOfItems") > 1
            @objc Cvoid main "removeItemAtIndex:" 1::Int
        end

        n = bar === nothing ? 0 : pce_menubar_popup_count(bar)
        for i in 0:(n - 1)
            title, popup, is_help = Ref(""), Ref{PceAny}(nothing), Ref(false)

            pce_menubar_popup(bar, i, title, 256, popup, is_help) || continue

            sub = popup_menu(title[], bar, popup[], 0)
            mi = new_item(title[])
            set_submenu(mi, sub)

            if is_help[]
                help_item, help = mi, sub
            else
                add_item(main, mi)
            end
        end

        add_window_item()              # Window before Help

        help_item != C_NULL && add_item(main, help_item)
        @objc Cvoid ns_app() "setHelpMenu:" help::Ptr{Cvoid}
    end
    return nothing
end

# PORT: sdlnsmenu.m ns_menubar_dirty
@pce function ns_menubar_dirty(mb::PceAny)::Nothing
    mb !== nothing && mb == S_sdlnsmenu.installed_mb && ns_menubar_install(mb)
    return nothing
end

# PORT: sdlnsmenu.m ns_menubar_forget
@pce function ns_menubar_forget(mb::PceAny)::Nothing
    mb !== nothing && mb == S_sdlnsmenu.installed_mb && ns_menubar_install(nothing)
    return nothing
end

# ── modifiers ───────────────────────────────────────────────────────────────────────────────────────────

# ORIGINAL: ns_current_modifiers() without the question to AppKit.
function pce_modifiers(f::UInt)::Int
    mods = 0

    f & NSEventModifierFlagShift != 0 && (mods |= PCE_MOD_SHIFT)
    f & NSEventModifierFlagControl != 0 && (mods |= PCE_MOD_CONTROL)
    f & NSEventModifierFlagOption != 0 && (mods |= PCE_MOD_OPTION)
    f & NSEventModifierFlagCommand != 0 && (mods |= PCE_MOD_COMMAND)

    return mods
end

# PORT: sdlnsmenu.m ns_current_modifiers
"""
+modifierFlags is the state of the keys now, not as SDL remembers it.  SDL misses a modifier that went down while another window had the
focus.
"""
function ns_current_modifiers()::Int
    f = @objc UInt objc_getClass("NSEvent") "modifierFlags"
    return pce_modifiers(f)
end
