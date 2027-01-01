# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlevent.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# An SDL_Event is a value here: where C stores into the event it was given, ours goes on with a changed copy.

# ── the window an event is for ──────────────────────────────────────────────────────────────────────────

# PORT: sdlevent.c xy_in_area
@pce function xy_in_area(a::Area, x::Int, y::Int)::Bool
    ax, ay, aw, ah = NormaliseArea(valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h))
    return x >= ax && x <= ax + aw && y >= ay && y <= ay + ah
end

# PORT: sdlevent.c descent_to_window
function descent_to_window(
    target::Ref{PceAny}, sw::PceWindow, x::Ref{Float32}, y::Ref{Float32}
)::Bool
    if xy_in_area(sw.area, trunc(Int, x[]), trunc(Int, y[])) && ws_created_window(sw)
        x[] -= valNum(sw.area.x)
        y[] -= valNum(sw.area.y)
        target[] = sw
        event_window(target, x, y)
        return true
    end

    return false
end

# PORT: sdlevent.c event_window
function event_window(target::Ref{PceAny}, x::Ref{Float32}, y::Ref{Float32})::Nothing
    if instanceOfObject(target[], GD.ClassFrame)
        fr = FrameObj(target[])

        @for_cell cell fr.members begin
            descent_to_window(target, PceWindow(cell.value), x, y) && return nothing
        end
    elseif instanceOfObject(target[], GD.ClassWindowDecorator)
        dm = WindowDecorator(target[])
        descent_to_window(target, PceWindow(dm.window), x, y)
    else
        @pceassert instanceOfObject(target[], GD.ClassWindow)
        sw = PceWindow(target[])
        if notNil(sw.subwindows) && !emptyChain(sw.subwindows)
            # TBD: overlapping windows?
            @for_cell cell sw.subwindows begin
                sub = PceWindow(cell.value)
                me = Ref{Device}(DEFAULT)
                wx, wy = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
                get_absolute_xy_graphical(sub, me, wx, wy)
                @pceassert me[] == sw
                if x[] >= valNum(wx[]) && x[] <= valNum(wx[]) + valNum(sub.area.w) &&
                    y[] >= valNum(wy[]) && y[] <= valNum(wy[]) + valNum(sub.area.h)
                    x[] -= valNum(wx[])
                    y[] -= valNum(wy[])
                    target[] = sub
                    event_window(target, x, y)
                    break
                end
            end
        end
    end
    return nothing
end

# ── buttons and keys ────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlevent.c button_to_name
function button_to_name(press::Bool, button::Integer)::Union{Nothing, Name}
    button == 1 && return press ? NAME_msLeftDown : NAME_msLeftUp
    button == 2 && return press ? NAME_msMiddleDown : NAME_msMiddleUp
    button == 3 && return press ? NAME_msRightDown : NAME_msRightUp
    button == 4 && return press ? NAME_msButton4Down : NAME_msButton4Up
    button == 5 && return press ? NAME_msButton5Down : NAME_msButton5Up

    return nothing
end

# PORT: sdlevent.c ShiftMask
const ShiftMask = SDL_KMOD_LSHIFT | SDL_KMOD_RSHIFT
# PORT: sdlevent.c ControlMask
const ControlMask = SDL_KMOD_LCTRL | SDL_KMOD_RCTRL
# PORT: sdlevent.c MetaMask
const MetaMask = SDL_KMOD_LALT | SDL_KMOD_RALT

# PORT: sdlevent.c state_to_buttons
function state_to_buttons(flags::Integer, mod::Integer)::PceInt
    r = 0

    flags & SDL_BUTTON_LMASK != 0 && (r |= BUTTON_ms_left)
    flags & SDL_BUTTON_MMASK != 0 && (r |= BUTTON_ms_middle)
    flags & SDL_BUTTON_RMASK != 0 && (r |= BUTTON_ms_right)
    flags & SDL_BUTTON_X1MASK != 0 && (r |= BUTTON_ms_button4)
    flags & SDL_BUTTON_X2MASK != 0 && (r |= BUTTON_ms_button5)
    mod & ShiftMask != 0 && (r |= BUTTON_shift)
    mod & ControlMask != 0 && (r |= BUTTON_control)
    mod & MetaMask != 0 && (r |= BUTTON_meta)
    mod & SDL_KMOD_GUI != 0 && (r |= BUTTON_gui)

    return toInt(r)
end

# PORT: sdlevent.c text_input_active
"""
Whether SDL reports text for the keys typed in the window.  If not, as in a window without a focused text_item or editor,
SDL sends no SDL_EVENT_TEXT_INPUT and the key-down itself is all there is.
"""
function text_input_active(wid::Integer)::Bool
    w = SDL_GetWindowFromID(wid)

    return w != C_NULL && SDL_TextInputActive(w)
end

# PORT: sdlevent.c is_printable_key
is_printable_key(key::Integer)::Bool =
    key >= Int(' ') && key != DEL && key & SDLK_SCANCODE_MASK == 0

# PORT: sdlevent.c keycode_to_name
function keycode_to_name(event::SDL_Event)::PceAny
    ev = event_as(SDL_KeyboardEvent, event)
    key = ev.key

    if key >= 32 && key < DEL
        if ev.mod & ControlMask != 0
            # The C0 controls: Control() strips all but the low five bits, which turns `@' into NUL, the letters into
            # 1..26 and the five keys after `Z' into 27..31, giving us ^[, ^\, ^] and friends.  Without these, Ctrl+\
            # reached the client as a backslash and a program on a terminal could never be sent SIGQUIT.

            # SDL reports the unshifted key, but three of the C0 controls live on shifted characters: on a US keyboard ^^
            # is Shift-6 and ^_ is Shift-`-'.  Taking the key as it comes sent a bare `6' or `-', so Control-Shift-`-'
            # never reached the client as ^_, which is what libedit binds undo to.  Ask the keymap what this key
            # produces with the modifiers actually held.
            if (key < Int('@') || key >= DEL) && ev.mod & SDL_KMOD_SHIFT != 0
                shifted = SDL_GetKeyFromScancode(ev.scancode, ev.mod, false)

                if shifted >= Int('@') && shifted < DEL
                    key = shifted
                end
            end

            return key >= Int('@') && key < DEL ? toInt(Control(key)) : toInt(key)
        end
        # Meta is not part of the id: the event's buttons carry it, as they carry the other modifiers.
        ev.mod & (SDL_KMOD_GUI | MetaMask) != 0 && return toInt(key)
    end

    # Without text input, a printable key is the character it types, as the keymap says with the modifiers held: Shift and
    # AltGr give the symbol on the key.  Dead keys and input methods need text input, so they do not compose here.
    if is_printable_key(key) && ev.mod & (ControlMask | SDL_KMOD_GUI) == 0 &&
        !text_input_active(ev.windowID)
        typed = SDL_GetKeyFromScancode(ev.scancode, ev.mod, false)

        is_printable_key(typed) && return toInt(typed)
    end

    key == SDLK_RETURN && return NAME_RET
    key == SDLK_ESCAPE && return NAME_ESC
    key == SDLK_TAB && return NAME_TAB
    key == SDLK_BACKSPACE && return NAME_BS
    key == SDLK_DELETE && return NAME_DEL
    key == SDLK_PAUSE && return NAME_pause
    key == SDLK_HOME && return NAME_cursorHome
    key == SDLK_PAGEUP && return NAME_pageUp
    key == SDLK_END && return NAME_end
    key == SDLK_PAGEDOWN && return NAME_pageDown
    key == SDLK_RIGHT && return NAME_cursorRight
    key == SDLK_LEFT && return NAME_cursorLeft
    key == SDLK_DOWN && return NAME_cursorDown
    key == SDLK_UP && return NAME_cursorUp
    key == SDLK_F1 && return NAME_f1
    key == SDLK_F2 && return NAME_f2
    key == SDLK_F3 && return NAME_f3
    key == SDLK_F4 && return NAME_f4
    key == SDLK_F5 && return NAME_f5
    key == SDLK_F6 && return NAME_f6
    key == SDLK_F7 && return NAME_f7
    key == SDLK_F8 && return NAME_f8
    key == SDLK_F9 && return NAME_f9
    key == SDLK_F10 && return NAME_f10
    key == SDLK_F11 && return NAME_f11
    key == SDLK_F12 && return NAME_f12

    # F13..F24 are on a few full-size keyboards and on the Mac, where the row above the number row runs that
    # far. X11 and the terminfo entries of this world know them, so a client that binds them can be given them
    # (see typedTerminalImage() in src/txt/terminal.c).
    key == SDLK_F13 && return NAME_f13
    key == SDLK_F14 && return NAME_f14
    key == SDLK_F15 && return NAME_f15
    key == SDLK_F16 && return NAME_f16
    key == SDLK_F17 && return NAME_f17
    key == SDLK_F18 && return NAME_f18
    key == SDLK_F19 && return NAME_f19
    key == SDLK_F20 && return NAME_f20
    key == SDLK_F21 && return NAME_f21
    key == SDLK_F22 && return NAME_f22
    key == SDLK_F23 && return NAME_f23
    key == SDLK_F24 && return NAME_f24

    # The named keys: the editing key that is not Delete, and the keys the VT220 and the Sun and HP keyboards
    # after it put beside the alphabet. xpce has had event ids for these all along -- see initial_tree[] in
    # src/evt/event.c -- but nothing produced them, so <-key of an editor or a terminal could name a key the
    # window would never see.
    key == SDLK_INSERT && return NAME_insert
    key == SDLK_PRINTSCREEN && return NAME_print
    (key == SDLK_APPLICATION || key == SDLK_MENU) && return NAME_menu    # the key beside the right Ctrl
    key == SDLK_HELP && return NAME_help
    key == SDLK_FIND && return NAME_find
    key == SDLK_SELECT && return NAME_select
    key == SDLK_EXECUTE && return NAME_execute
    key == SDLK_UNDO && return NAME_undo
    key == SDLK_AGAIN && return NAME_redo
    key == SDLK_CUT && return NAME_cut
    key == SDLK_COPY && return NAME_copy
    key == SDLK_PASTE && return NAME_paste
    (key == SDLK_STOP || key == SDLK_CANCEL) && return NAME_cancel    # both are Sun's L1/Cancel

    # The keypad sends SDLK_KP_* events, with or without numlock. Here we assign the functions. Next, we use
    # the text input distinction to see whether the keypad sends a number or a command. But, what is the
    # correct mapping from keypad numbers to functions? This works on a default US keyboard.
    key == SDLK_KP_8 && return NAME_cursorUp
    key == SDLK_KP_4 && return NAME_cursorLeft
    key == SDLK_KP_6 && return NAME_cursorRight
    key == SDLK_KP_2 && return NAME_cursorDown
    key == SDLK_KP_7 && return NAME_cursorHome
    key == SDLK_KP_1 && return NAME_end
    key == SDLK_KP_9 && return NAME_pageUp
    key == SDLK_KP_3 && return NAME_pageDown
    key == SDLK_KP_0 && return NAME_insert
    key == SDLK_KP_5 && return NAME_begin
    key == SDLK_KP_PERIOD && return NAME_DEL
    key == SDLK_KP_ENTER && return NAME_RET

    return nothing
end

# PORT: sdlevent.c is_cue_alt_key
"""
The Alt key that shows the accelerators of dialog items while it is held.  Elsewhere, the right Alt key is AltGr, which
types characters.  See acceleratorCuesFrame().
"""
function is_cue_alt_key(key::Integer)::Bool
    @static if Sys.isapple()
        return key == SDLK_LALT || key == SDLK_RALT
    else
        return key == SDLK_LALT
    end
end

# PORT: sdlevent.c layout_has_alt_gr
# SYNC 11.0.4: 68d9e942d
"""
Whether the keyboard layout uses the right Alt key as AltGr.  MSDN: for such layouts the shift state of VkKeyScanEx() is 6, because the
right Alt key is converted internally into Ctrl+Alt.  Only Windows asks: elsewhere it is false, so without_altgr_control() changes
nothing, as C's macro there.
"""
function layout_has_alt_gr()::Bool
    @static if Sys.iswindows()
        S = S_sdlevent
        hkl = @ccall "user32".GetKeyboardLayout(0::UInt32)::Ptr{Cvoid}

        if hkl != S.hkl_old
            S.hkl_old = hkl
            S.has_altgr = false

            for ch in 0x0020:0x00ff
                vk = @ccall "user32".VkKeyScanExW(ch::UInt16, hkl::Ptr{Cvoid})::Cshort
                if (vk >> 8) & 0xff == 6                   # HIBYTE()
                    S.has_altgr = true
                    break
                end
            end
            @DEBUG NAME_keyboard Cprintf("has_altgr = %d\n", S.has_altgr)
        end

        return S.has_altgr
    else
        return false
    end
end

# PORT: sdlevent.c without_altgr_control
# SYNC 11.0.4: 68d9e942d
"""
Windows sends AltGr as a left Ctrl press followed by a right Alt press.  SDL drops the fake left Ctrl only if the right Alt message is
already in the queue (SkipAltGrLeftControl()), so now and then the keys typed with AltGr arrive with Control and the editor sees \\C-]
where the user typed `]`.  On a layout with AltGr, take left Ctrl with right Alt for AltGr alone.
"""
function without_altgr_control(mod::SDL_Keymod)::SDL_Keymod
    if mod & SDL_KMOD_LCTRL != 0 && mod & SDL_KMOD_RALT != 0 && layout_has_alt_gr()
        return (mod & ~SDL_KMOD_LCTRL) % SDL_Keymod
    end

    return mod
end

# PORT: sdlevent.c is_alt_numpad_key
# SYNC 11.0.4: 89c77d138
"""
Alt+numpad digits are the Windows way to type a character by its code: Windows sends the text when Alt is released.  The keypad keys
themselves must give no event.  They would arrive as Meta with the cursor keys of the keypad, and a terminal would send its client an
escape sequence for each of them ahead of the character.  (Only asked on Windows, where C defines it.)
"""
function is_alt_numpad_key(ev::SDL_KeyboardEvent)::Bool
    return ev.scancode >= SDL_SCANCODE_KP_1 &&
           ev.scancode <= SDL_SCANCODE_KP_0 &&
           ev.mod & SDL_KMOD_ALT != 0 &&
           ev.mod & (SDL_KMOD_CTRL | SDL_KMOD_GUI) == 0
end

# ── state ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlevent.c KEYBOARD_DELAY
"""
Milliseconds we hold a key-down while waiting to see whether SDL turns it into text input, and equally the window in which a
text input event is taken to belong to the key-down just before it.
"""
const KEYBOARD_DELAY = 10
# PORT: sdlevent.c ms_to_ns
ms_to_ns(ms::Integer)::UInt64 = UInt64(ms) * 1000000

# PORT: sdlevent.c MAX_KEYS_DOWN
const MAX_KEYS_DOWN = 32

# PORT: sdlevent.c key_down
"""
The keys that are down, with the event<-key of their key-down, so the release can be reported as key_up with the same key,
whatever modifiers changed in between.  Only keys that produced an event are here.
"""
mutable struct key_down
    scancode::SDL_Scancode
    key::Union{Nothing, Name}
end

# PORT: sdlevent.c sdl_pointer
"""
The window system state of a pointer device: the implicit grab from a button-down to the matching up and the window that
holds the pointer.  Keyboard and drop events use the state of the last pointer device.
"""
mutable struct sdl_pointer
    device::InputDevice                # the device
    tracking_window::PceAny            # Window or Frame of the down
    tracking_button::Int               # button of tracking_window
    tracking_wid::SDL_WindowID         # SDL window of the down
    down_button::Int                   # button of tracking_wid
    pointer_window::PceAny             # Window holding the pointer
    wheel_dx::Float32                  # scroll since last wheel event
    wheel_dy::Float32
    last_x::Float32                    # position of the last event
    last_y::Float32
    last_wid::SDL_WindowID             # window of last_x, last_y
    # Pens
    pen_state::SDL_PenInputFlags       # last reported state
    pen_axes::Vector{Float32}          # last value of each axis
    pen_x::Float32                     # last position
    pen_y::Float32
    pen_wid::SDL_WindowID              # window of pen_x, pen_y
    # Touch screens
    fingers::Int                       # fingers on the screen
    has_primary::Bool                  # primary finger is down
    primary::SDL_FingerID              # finger for ms_left_*
end
sdl_pointer(d::InputDevice) = sdl_pointer(
    d, NIL, 0, 0, 0, NIL, 0, 0, 0, 0, 0, 0, zeros(Float32, SDL_PEN_AXIS_COUNT), 0, 0, 0,
    0, false, 0
)

# PORT: sdlevent.c MAX_CONSOLES
const MAX_CONSOLES = 16

# PORT: sdlevent.c ConsoleEntry
mutable struct ConsoleEntry
    used::Bool
    kind::ConDrainKind
    handle::waitable_t
end

const MAX_HELD_EVENTS = 16             # the size of C's held_events[]

mutable struct sdlevent_state
    lastmod::SDL_Keymod
    grabbing_window::PceAny
    drop_tracking_window::PceAny       # Window of the last drop_position
    drop_tracking_x::Float32           # its position there
    drop_tracking_y::Float32
    drop_tracking_done::Bool           # drop_complete was delivered
    last_display_id::SDL_DisplayID
    keyboard_timer::UInt32
    keydown_event::SDL_Event
    keyinput_time::UInt64
    menubar_key_time::UInt64           # key-down taken by the MacOS menu
    const keys_down::Vector{key_down}  # C's array with its count
    text_keydown::SDL_KeyboardEvent
    text_keydown_valid::Bool
    const sdl_pointers::Vector{sdl_pointer}
    macOSOptionCharacters::PceAny
    last_time::UInt32                  # of the wheel events, for the debug message
    dxf::Float64                       # of the wheel events before SDL 3.2.12: what is no whole notch yet
    dyf::Float64
    const consoles::Vector{ConsoleEntry}
    input_blocked::Int                 # see sdl_dispatch_without_input()
    const held_events::Vector{SDL_Event}
    const text::Vector{UInt8}          # of ws_test_event(): SDL's text outlives the event
    hkl_old::Ptr{Cvoid}                # of layout_has_alt_gr(): the layout it was asked for
    has_altgr::Bool
end
const S_sdlevent = sdlevent_state(
    SDL_KMOD_NONE, NIL, NIL, 0, 0, false, 0, 0, SDL_Event(), 0, 0, key_down[],
    event_as(SDL_KeyboardEvent, SDL_Event()), false, sdl_pointer[], nothing, 0, 0.0, 0.0,
    [ConsoleEntry(false, 0, NO_WAITABLE) for _ in 1:MAX_CONSOLES], 0, SDL_Event[],
    zeros(UInt8, 8), C_NULL, false
)

# With text input, the key-down of a printable key gives no event: the text input event that follows it does.  Keep the
# key-down (text_keydown), so that text can be paired with its key.

# PORT: sdlevent.c remember_key_down
function remember_key_down(scancode::SDL_Scancode, key::Union{Nothing, Name})::Nothing
    keys_down = S_sdlevent.keys_down
    for k in keys_down
        if k.scancode == scancode
            k.key = key                # auto-repeat, maybe other mods
            return nothing
        end
    end
    if length(keys_down) == MAX_KEYS_DOWN  # lost releases: drop oldest
        popfirst!(keys_down)
    end
    push!(keys_down, key_down(scancode, key))
    return nothing
end

# PORT: sdlevent.c forget_key_down
function forget_key_down(scancode::SDL_Scancode)::Union{Nothing, Name}
    keys_down = S_sdlevent.keys_down
    for i in eachindex(keys_down)
        if keys_down[i].scancode == scancode
            key = keys_down[i].key

            keys_down[i] = keys_down[end]
            pop!(keys_down)
            return key
        end
    end

    return nothing
end

# PORT: sdlevent.c sdl_pointer_state
@pce function sdl_pointer_state(d::InputDevice)::sdl_pointer
    isPointerDevice(d) || (d = lastPointerDevice())

    for sp in S_sdlevent.sdl_pointers
        sp.device == d && return sp
    end

    sp = sdl_pointer(d)
    push!(S_sdlevent.sdl_pointers, sp)

    return sp
end

# PORT: sdlevent.c ws_forget_pointer
"Called if `d` was removed"
@pce function ws_forget_pointer(d::InputDevice)::Nothing
    sdl_pointers = S_sdlevent.sdl_pointers
    for i in eachindex(sdl_pointers)
        sp = sdl_pointers[i]

        if sp.device == d
            set_pointer_window(sp, NIL)
            notNil(sp.tracking_window) && delCodeReference(sp.tracking_window)
            sdl_pointers[i] = sdl_pointers[end]
            pop!(sdl_pointers)
            return nothing
        end
    end
end

# PORT: sdlevent.c tm_keyboard_timeout
"Runs in the timer thread of SDL."
function tm_keyboard_timeout(udata::Ptr{Cvoid}, id::SDL_TimerID, interval::UInt32)::UInt32
    S = S_sdlevent
    S.keyboard_timer = 0

    timestamp = event_as(SDL_KeyboardEvent, S.keydown_event).timestamp
    if S.keyinput_time < timestamp
        SDL_PushEvent(
            Ref(
                event_of(
                    SDL_UserEvent(MY_EVENT_KEYDOWN_TIMEOUT, 0, 0, 0, 0, C_NULL, C_NULL)
                )
            )
        )
        @DEBUG NAME_keyboard Cprintf(
            "%d < %d: Pushed delayed keyboard event\n", Int(S.keyinput_time), Int(timestamp)
        )
    end

    return 0
end

# PORT: sdlevent.c isOptionPrintCharacter
"True if the character should be passed as a printable character rather than a keydown event with a modifier."
function isOptionPrintCharacter(code::Int)::Bool
    S = S_sdlevent
    code >= 32 && code <= 126 && return true

    if S.macOSOptionCharacters === nothing
        S.macOSOptionCharacters = getClassVariableValueClass(
            GD.ClassEvent, NAME_macosOptionCharacters
        )
        if S.macOSOptionCharacters !== nothing
            @DEBUG NAME_keyboard Cprintf(
                "macOSOptionCharacters = %s\n", pp(S.macOSOptionCharacters)
            )
        else
            S.macOSOptionCharacters = NIL
        end
    end

    if notNil(S.macOSOptionCharacters)
        return str_index(StringObj(S.macOSOptionCharacters).data, code) != -1
    end

    return false
end

# PORT: sdlevent.c ws_grabbing_window
function ws_grabbing_window()::Union{Nothing, PceWindow}
    w = S_sdlevent.grabbing_window
    return notNil(w) ? PceWindow(w) : nothing
end

# PORT: sdlevent.c ws_pointer_window
"""
The window the pointer is in, if any.  SDL has one cursor for the whole application, so this is the window that decides
which shape it must have.
"""
function ws_pointer_window()::Union{Nothing, PceWindow}
    pointer_window = sdl_pointer_state(mouse_device()).pointer_window

    if notNil(pointer_window) && instanceOfObject(pointer_window, GD.ClassWindow) &&
        !onFlag(pointer_window, F_FREED | F_FREEING)
        return PceWindow(pointer_window)
    end

    return nothing
end
"DEVICE_mouse; C passes NULL on before there is one, and lastPointerDevice() then makes it."
function mouse_device()::InputDevice
    isdefined(GD, :DEVICE_mouse) || realiseClass(GD.ClassInputDevice)
    return GD.DEVICE_mouse
end

# PORT: sdlevent.c ev_event_grab_window
"""
Hold a code reference while we grab, as we do for the mouse tracking window.  A menu item that destroys its own window --
Epilog's "Halt Prolog" is one -- is executed while its menu bar still holds the grab, and without the reference the object
is unallocated under us and the next event reads freed memory.
"""
@pce function ev_event_grab_window(window::PceAny)::Nothing
    S = S_sdlevent
    window == S.grabbing_window && return nothing

    notNil(S.grabbing_window) && delCodeReference(S.grabbing_window)
    S.grabbing_window = window
    notNil(S.grabbing_window) && addCodeReference(S.grabbing_window)
end

# PORT: sdlevent.c set_drop_tracking_window
"""
A drop sequence belongs to the window the user dragged over.  SDL gives drop_file, drop_text and drop_complete no position of
their own: they carry that of the last drop_position, which every drop_complete resets to (0,0).  Routing them by position is
thus fragile: the files may go to whatever is at the top-left of the frame, and the window showing the drop hint never hears
the drop has completed.  Send them to the window of the last drop_position.

We keep this window after drop_complete.  Using X11, SDL reports XdndLeave, which the source sends before it drops, as
drop_complete.  The data follows as a new sequence drop_begin, drop_file ..., drop_complete without a drop_position.  As SDL
has reset the position by then, we also use the position of the last drop_position.
"""
@pce function set_drop_tracking_window(window::PceAny)::Nothing
    S = S_sdlevent
    window == S.drop_tracking_window && return nothing

    notNil(S.drop_tracking_window) && delCodeReference(S.drop_tracking_window)
    S.drop_tracking_window = window
    notNil(S.drop_tracking_window) && addCodeReference(S.drop_tracking_window)
end

# PORT: sdlevent.c ws_event_destroyed_target
@pce function ws_event_destroyed_target(window::PceAny)::Nothing
    window == S_sdlevent.drop_tracking_window && set_drop_tracking_window(NIL)
    window == S_sdlevent.grabbing_window && ev_event_grab_window(NIL)
    for sp in S_sdlevent.sdl_pointers
        if window == sp.tracking_window
            delCodeReference(sp.tracking_window)
            sp.tracking_window = NIL
        end
        window == sp.pointer_window && set_pointer_window(sp, NIL)
    end
end

# ── enter/leave ─────────────────────────────────────────────────────────────────────────────────────────

# SDL only reports enter/leave for its own (native) windows, which are our frames.  We therefore synthesise `area_enter' and
# `area_exit' for the xpce window that receives the mouse events.  These maintain PceWindow <->has_pointer as well as the
# <->pointed chain of the devices in the window, which is what makes e.g. scroll bars react to the pointer entering and
# leaving them.

# PORT: sdlevent.c post_area_event
@pce function post_area_event(
    window::PceAny, id::Name, x::Float32, y::Float32, buttons::PceAny, device::PceAny
)::Nothing
    onFlag(window, F_FREED | F_FREEING) && return nothing

    @ServiceMode is_service_window(window) begin
        mark = markAnswerStack()       # before creating the event
        ev = answerObject(
            GD.ClassEvent, id, window, toNum(x), toNum(y), buttons, DEFAULT, device
        )
        if ev !== nothing
            addCodeReference(ev)
            postNamedEvent(ev, window, DEFAULT, NAME_postEvent)
            delCodeReference(ev)
            freeableObj(ev)            # see dispatch_event(); SYNC: 11.1.0 xpce e61f2f2e8
        end
        rewindAnswerStack(mark, NIL)
    end
end

# PORT: sdlevent.c set_pointer_window
@pce function set_pointer_window(sp::sdl_pointer, window::PceAny)::Nothing
    notNil(sp.pointer_window) && delCodeReference(sp.pointer_window)
    sp.pointer_window = window
    notNil(window) && addCodeReference(window)     # keep it around while we hold a pointer to it
end

# PORT: sdlevent.c update_pointer_window
"`fx` and `fy` are relative to the frame.  We translate them to each of the two windows involved."
@pce function update_pointer_window(
    sp::sdl_pointer, window::PceAny, frame::FrameObj, fx::Float32, fy::Float32,
    buttons::PceAny
)::Nothing
    old = sp.pointer_window

    if !instanceOfObject(window, GD.ClassWindow)
        window = NIL                   # on the frame, but not in a window
    end
    old == window && return nothing

    addCodeReference(old)              # survives set_pointer_window()
    set_pointer_window(sp, window)     # update before we post: the handlers may generate events

    if notNil(old) && !onFlag(old, F_FREED | F_FREEING)
        ox, oy = Ref(0.0f0), Ref(0.0f0)

        ws_window_frame_position(old, frame, ox, oy)
        post_area_event(old, NAME_areaExit, fx - ox[], fy - oy[], buttons, sp.device)
    end
    delCodeReference(old)

    if notNil(window)
        ox, oy = Ref(0.0f0), Ref(0.0f0)

        ws_window_frame_position(window, frame, ox, oy)
        post_area_event(window, NAME_areaEnter, fx - ox[], fy - oy[], buttons, sp.device)
    end
end

# PORT: sdlevent.c update_drop_tracking_window
"""
A drag moved from the window of the last drop_position to `window'.  SDL only reports leaving the frame (as drop_complete), so
tell the old window the drag left by sending it a drop_complete without files.  This removes e.g. the drop hint of
pce_drop_target.pl.  The window passes the event to the graphical below it, so we must use the last position inside the old
window rather than the current one.  `x' and `y' are relative to `window'.
"""
@pce function update_drop_tracking_window(window::PceAny, x::Float32, y::Float32)::Nothing
    S = S_sdlevent
    old = S.drop_tracking_window
    old_x, old_y = S.drop_tracking_x, S.drop_tracking_y
    done = S.drop_tracking_done        # old already had drop_complete

    S.drop_tracking_x = x
    S.drop_tracking_y = y
    S.drop_tracking_done = false
    old == window && return nothing

    addCodeReference(old)              # survives set_drop_tracking_window()
    set_drop_tracking_window(window)   # update before we post

    if notNil(old) && !done && !onFlag(old, F_FREED | F_FREEING)
        post_area_event(old, NAME_dropComplete, old_x, old_y, ZERO, DEFAULT)
    end
    delCodeReference(old)
end

# PORT: sdlevent.c ws_pointer_left_frame
"Called when the pointer leaves a frame.  SDL does report this one."
@pce function ws_pointer_left_frame(fr::FrameObj)::Nothing
    sp = sdl_pointer_state(mouse_device())

    if notNil(sp.pointer_window) && getFrameWindow(sp.pointer_window, OFF) == fr
        update_pointer_window(sp, NIL, fr, 0.0f0, 0.0f0, ZERO)
    end
end

# PORT: sdlevent.c ws_last_display_from_event
ws_last_display_from_event()::Union{Nothing, DisplayObj} =
    dsp_id_to_display(S_sdlevent.last_display_id)

# PORT: sdlevent.c redirect_to_tracking_frame
"""
A mouse button was pressed in the SDL window `tracking_wid', but the drag or up event is reported for another SDL window
`*wid'.  The xpce window that got the down must see the remainder of the interaction: a gesture that misses its up-event
remains active.  Translate the position using the screen positions of the two SDL windows (unknown on Wayland, where this
gives a wrong position, but still delivers the event to the right window).  This happens on X11 with SDL 3.2, which reports
the up-event of the click that opens a popup for the popup window when it takes the focus.  A menu_bar must see that up-event
at the position of the down to keep the popup open.
"""
function redirect_to_tracking_frame(
    wid::Ref{SDL_WindowID}, tracking_wid::SDL_WindowID, fx::Ref{Float32}, fy::Ref{Float32}
)::Nothing
    from = wid[] != 0 ? SDL_GetWindowFromID(wid[]) : Ptr{SDL_Window}(C_NULL)
    to = SDL_GetWindowFromID(tracking_wid)
    x0, y0, x1, y1 = Ref(0), Ref(0), Ref(0), Ref(0)

    to == C_NULL && return nothing
    if from != C_NULL && sdl_window_screen_position(from, x0, y0) &&
        sdl_window_screen_position(to, x1, y1)
        fx[] += Float32(x0[] - x1[])
        fy[] += Float32(y0[] - y1[])
    end

    @DEBUG NAME_event Cprintf(
        "Redirecting mouse event from SDL window %d to %d\n", Int(wid[]), Int(tracking_wid)
    )
    wid[] = tracking_wid
    return nothing
end

# PORT: sdlevent.c wheel_event
"""
Complete a wheel event for `window'.  `*rotation' holds the whole notches SDL reports, or is NULL.  If `window' has
<-smooth_scroll @on, every SDL wheel event is delivered with the rotation and detail of this event alone.  Otherwise we only
deliver whole notches, and the detail holds the precise scrolling since the last delivered wheel event.  False if there is no
event to deliver.
"""
@pce function wheel_event(
    event::SDL_Event, sp::sdl_pointer, window::PceAny, name::Ref{PceAny},
    rotation::Ref{PceInt}, detail::Ref{PceAny}
)::Bool
    wheel = event_as(SDL_MouseWheelEvent, event)
    flipped = wheel.direction == SDL_MOUSEWHEEL_FLIPPED ? ON : OFF

    if instanceOfObject(window, GD.ClassWindow) && PceWindow(window).smooth_scroll == ON
        px, py = wheel.x, wheel.y

        if py != 0.0f0 && abs(py) >= abs(px)
            name[] = NAME_wheel
            rotation[] = toNum(py * 15.0)
        elseif px != 0.0f0
            name[] = NAME_horizontalWheel
            rotation[] = toNum(px * 15.0)
        else
            return false
        end

        detail[] = answerObject(GD.ClassWheelData, toNum(px), toNum(py), flipped)
    else
        rotation[] === nothing && return false     # not a whole notch
        detail[] = answerObject(
            GD.ClassWheelData, toNum(sp.wheel_dx), toNum(sp.wheel_dy), flipped
        )
    end
    sp.wheel_dx = sp.wheel_dy = 0.0f0

    return true
end

# ── pens ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlevent.c pen_button_to_mouse_button
"""
The tip of a pen is the left button.  The first and second button on its barrel are the right and middle button, as with most
drawing programs.
"""
function pen_button_to_mouse_button(button::Integer)::Int
    button == 1 && return SDL_BUTTON_RIGHT
    button == 2 && return SDL_BUTTON_MIDDLE
    button == 3 && return SDL_BUTTON_X1
    button == 4 && return SDL_BUTTON_X2
    return 0
end

# PORT: sdlevent.c pen_mouse_flags
function pen_mouse_flags(state::SDL_PenInputFlags)::SDL_MouseButtonFlags
    flags = SDL_MouseButtonFlags(0)

    state & SDL_PEN_INPUT_DOWN != 0 && (flags |= SDL_BUTTON_LMASK)
    state & SDL_PEN_INPUT_BUTTON_1 != 0 && (flags |= SDL_BUTTON_RMASK)
    state & SDL_PEN_INPUT_BUTTON_2 != 0 && (flags |= SDL_BUTTON_MMASK)
    state & SDL_PEN_INPUT_BUTTON_3 != 0 && (flags |= SDL_BUTTON_X1MASK)
    state & SDL_PEN_INPUT_BUTTON_4 != 0 && (flags |= SDL_BUTTON_X2MASK)

    return flags
end

# PORT: sdlevent.c pen_position
"Remember the position of a pen event.  The proximity events have no position; they use the last."
function pen_position(sp::sdl_pointer, wid::SDL_WindowID, x::Float32, y::Float32)::Nothing
    sp.pen_wid = wid
    sp.pen_x = x
    sp.pen_y = y
    return nothing
end

# PORT: sdlevent.c pen_detail
function pen_detail(sp::sdl_pointer)::PceAny
    a(axis) = toNum(sp.pen_axes[axis + 1])
    state = sp.pen_state

    return answerObject(
        GD.ClassPenState,
        a(SDL_PEN_AXIS_PRESSURE),
        a(SDL_PEN_AXIS_XTILT),
        a(SDL_PEN_AXIS_YTILT),
        a(SDL_PEN_AXIS_DISTANCE),
        a(SDL_PEN_AXIS_ROTATION),
        a(SDL_PEN_AXIS_SLIDER),
        a(SDL_PEN_AXIS_TANGENTIAL_PRESSURE),
        state & SDL_PEN_INPUT_ERASER_TIP != 0 ? ON : OFF,
        toInt((state >> 1) & 0x1f)    # BUTTON_1 .. BUTTON_5
    )
end

# ── touch screens ───────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlevent.c finger_position
"SDL reports finger positions normalised to the window.  Get them in pixels: `(x, y, dx, dy)`."
function finger_position(f::SDL_TouchFingerEvent)::NTuple{4, Float32}
    win = SDL_GetWindowFromID(f.windowID)
    w, h = Ref{Cint}(0), Ref{Cint}(0)

    win != C_NULL && SDL_GetWindowSize(win, w, h)
    return (f.x * w[], f.y * h[], f.dx * w[], f.dy * h[])
end

# PORT: sdlevent.c lost_mouse_up
"""
A motion event shows the button pressed in `sp->tracking_wid' is no longer held, but we never saw it going up.  This may
happen if it is released outside our windows.  Turn the motion into the lost up-event such that the gesture that handled the
down terminates.
"""
function lost_mouse_up(sp::sdl_pointer, event::SDL_Event)::SDL_Event
    motion = event_as(SDL_MouseMotionEvent, event)
    (sp.tracking_wid == 0 || motion.state & SDL_BUTTON_MASK(sp.down_button) != 0) &&
        return event

    @DEBUG NAME_event Cprintf("Synthesizing lost up-event for button %d\n", sp.down_button)

    return event_of(
        event_with(
            event_as(SDL_MouseButtonEvent, SDL_Event());
            type=SDL_EVENT_MOUSE_BUTTON_UP, timestamp=motion.timestamp,
            windowID=motion.windowID, which=motion.which,
            button=sp.down_button, down=false, clicks=1, x=motion.x, y=motion.y
        )
    )
end

# ── the event ───────────────────────────────────────────────────────────────────────────────────────────

"C's `event->x.timestamp/1000000`, stored in an unsigned int."
ns_to_ms(ns::UInt64)::UInt = UInt(div(ns, 1000000) % UInt32)

# PORT: sdlevent.c CtoEvent
function CtoEvent(event::SDL_Event)::Union{Nothing, EventObj}
    ASSERT_SDL_MAIN()
    S = S_sdlevent
    time = UInt(0)
    local name::PceAny = nothing
    local detail::PceAny = NIL         # ev->detail
    local rotation::PceInt = nothing   # wheel events
    local keydown::Union{Nothing, SDL_KeyboardEvent} = nothing     # key-down of a key event
    local keyup::Union{Nothing, Name} = nothing                    # event<-key of a key_up
    press = 0                          # button that went down
    release = 0                        # button that went up
    moved = false                      # pointer may have moved
    wid = SDL_WindowID(0)
    tracking_wid = SDL_WindowID(0)     # frame of the down event
    local window::PceAny               # ev->window

    sdl_call_event(event) && return nothing                # support in_pce_thread/1
    sdl_display_event(event) && return nothing             # display events (add/delete/change)
    sdl_gamepad_hotplug_event(event) && return nothing     # gamepad added/removed
    sdl_audio_event(event) && return nothing               # sounds, recorders and cameras
    sdl_camera_event(event) && return nothing              # camera permission and removal
    sdl_tray_event(event) && return nothing                # tray menu entry clicked
    sdl_frame_event(event) && return nothing               # window events (close/open/size/...)
    sdl_timer_event(event) && return nothing               # Timer event
    sdl_stream_event(event) && return nothing              # I/O stream event
    ws_menubar_event(event) && return nothing              # Native (MacOS) menu selection
    if event_type(event) == MY_EVENT_RESIZE                # SYNC 11.0.4: b8013101f
        fr = object_of(event_as(SDL_UserEvent, event).data1)
        fr !== nothing && sdl_deferred_resize(fr)          # nothing: memory that is given back in C
        return nothing
    end
    if event_type(event) == MY_EVENT_FLASH_END
        fr = object_of(event_as(SDL_UserEvent, event).data1)
        fr === nothing && return nothing                   # C: memory that is given back
        if !onFlag(fr, F_FREED | F_FREEING) && instanceOfObject(fr, GD.ClassFrame)
            wfr = FrameObj(fr).ws_ref::Union{Nothing, WsFrame}
            if wfr !== nothing && wfr.flash_end_ms <= SDL_GetTicks()       # SYNC: 11.1.0 xpce 0baa5a6df
                wfr.flash_end_ms = 0   # not when a newer flash is running
                pceMTLock()
                ws_draw_frame(fr)
                pceMTUnlock()
            end
        end
        delCodeReference(fr)
        return nothing
    end
    mouse_x, mouse_y = Ref{Cfloat}(0), Ref{Cfloat}(0)
    mouse_flags = SDL_GetMouseState(mouse_x, mouse_y)
    fx, fy = mouse_x[], mouse_y[]

    mouse_device()                     # creates @mouse_device
    local device::PceAny = DEFAULT     # keyboard or last pointer
    type = event_type(event)
    if type == SDL_EVENT_MOUSE_BUTTON_DOWN || type == SDL_EVENT_MOUSE_BUTTON_UP ||
        type == SDL_EVENT_MOUSE_MOTION || type == SDL_EVENT_MOUSE_WHEEL
        # We disabled SDL's emulation (see sdl.c), but be safe
        which = event_as(SDL_MouseMotionEvent, event).which
        (which == SDL_PEN_MOUSEID || which == SDL_TOUCH_MOUSEID) && return nothing
        device = GD.DEVICE_mouse
    elseif type == SDL_EVENT_GAMEPAD_BUTTON_DOWN || type == SDL_EVENT_GAMEPAD_BUTTON_UP ||
        type == SDL_EVENT_GAMEPAD_AXIS_MOTION
        focus = SDL_GetKeyboardFocus()
        focus == C_NULL && return nothing      # we are not in the foreground
        rdevice, rname, rdetail = Ref{PceAny}(device),
        Ref{PceAny}(name),
        Ref{PceAny}(detail)
        rtime = Ref(time)

        sdl_gamepad_input_event(event, rdevice, rname, rdetail, rtime) || return nothing
        device, name, detail, time = rdevice[], rname[], rdetail[], rtime[]
        wid = SDL_GetWindowID(focus)
    elseif type == SDL_EVENT_PINCH_BEGIN ||    # a trackpad gesture
        type == SDL_EVENT_PINCH_UPDATE || type == SDL_EVENT_PINCH_END
        device = GD.DEVICE_mouse
    elseif type == SDL_EVENT_PEN_PROXIMITY_IN ||       # all have `which` at the
        type == SDL_EVENT_PEN_PROXIMITY_OUT ||     # same offset
        type == SDL_EVENT_PEN_DOWN || type == SDL_EVENT_PEN_UP ||
        type == SDL_EVENT_PEN_MOTION ||
        type == SDL_EVENT_PEN_BUTTON_DOWN || type == SDL_EVENT_PEN_BUTTON_UP ||
        type == SDL_EVENT_PEN_AXIS
        device = findInputDevice(
            NAME_pen, Int(event_as(SDL_PenProximityEvent, event).which), nothing
        )
        device === nothing && return nothing
    elseif type == SDL_EVENT_FINGER_DOWN || type == SDL_EVENT_FINGER_UP ||
        type == SDL_EVENT_FINGER_MOTION ||
        type == SDL_EVENT_FINGER_CANCELED
        id = event_as(SDL_TouchFingerEvent, event).touchID

        (id == SDL_PEN_TOUCHID || id == SDL_MOUSE_TOUCHID) && return nothing   # emulated; see sdl.c
        s = SDL_GetTouchDeviceName(id)
        device = findInputDevice(
            NAME_touch, id % Int, s == C_NULL ? nothing : unsafe_string(s)
        )
        device === nothing && return nothing
    end
    sp = sdl_pointer_state(isDefault(device) ? lastPointerDevice() : InputDevice(device))

    if type == SDL_EVENT_MOUSE_MOTION
        event = lost_mouse_up(sp, event)
        type = event_type(event)
    end

    if type == SDL_EVENT_MOUSE_BUTTON_DOWN || type == SDL_EVENT_MOUSE_BUTTON_UP
        button = event_as(SDL_MouseButtonEvent, event)
        if type == SDL_EVENT_MOUSE_BUTTON_DOWN
            sp.tracking_wid = button.windowID
            sp.down_button = button.button
        else
            # https://wiki.libsdl.org/SDL3/SDL_MouseButtonEvent
            if button.windowID == 0    # Seems to happen on MacOS
                button = event_with(button; windowID=sp.tracking_wid)
                event = event_of(button)
            end
            tracking_wid = sp.tracking_wid
            sp.tracking_wid = 0
        end
        if button.down
            press = Int(button.button)
        else
            release = Int(button.button)
        end
        moved = true
        fx = button.x                  # these are floats
        fy = button.y
        wid = button.windowID
        time = ns_to_ms(button.timestamp)
        name = button_to_name(button.down, button.button)
        name === nothing && return nothing
    elseif type == SDL_EVENT_MOUSE_MOTION
        # https://wiki.libsdl.org/SDL3/SDL_MouseMotionEvent
        motion = event_as(SDL_MouseMotionEvent, event)
        moved = true
        fx = motion.x                  # these are floats
        fy = motion.y
        wid = motion.windowID
        time = ns_to_ms(motion.timestamp)
        mouse_flags = motion.state
        if mouse_flags & (SDL_BUTTON_LMASK | SDL_BUTTON_MMASK | SDL_BUTTON_RMASK) != 0
            tracking_wid = sp.tracking_wid
        end

        name = if mouse_flags & SDL_BUTTON_LMASK != 0
            NAME_msLeftDrag
        elseif mouse_flags & SDL_BUTTON_MMASK != 0
            NAME_msMiddleDrag
        elseif mouse_flags & SDL_BUTTON_RMASK != 0
            NAME_msRightDrag
        else
            NAME_locMove
        end
    elseif type == SDL_EVENT_MOUSE_WHEEL
        wheel = event_as(SDL_MouseWheelEvent, event)
        wid = wheel.windowID
        time = ns_to_ms(wheel.timestamp)
        fx = wheel.mouse_x
        fy = wheel.mouse_y
        sp.wheel_dx += wheel.x         # see the detail below
        sp.wheel_dy += wheel.y
        dx = dy = 0
        if SDL_VERSION_ATLEAST(3, 2, 12)
            dx = Int(wheel.integer_x)
            dy = Int(wheel.integer_y)
        else
            S.dxf += wheel.x
            S.dyf += wheel.y
            if S.dxf >= 1.0 || S.dxf <= -1.0
                dx = unsafe_trunc(Int, S.dxf)
                S.dxf -= dx
            end
            if S.dyf >= 1.0 || S.dyf <= -1.0
                dy = unsafe_trunc(Int, S.dyf)
                S.dyf -= dy
            end
        end

        @DEBUG NAME_wheel Cprintf(
            "Mouse wheel event.  fx=%.6f, fy=%.6f, ix=%d, iy=%d, dt=%dms%s\n",
            Float64(wheel.x), Float64(wheel.y), dx, dy, Int(time) - Int(S.last_time),
            wheel.direction == SDL_MOUSEWHEEL_FLIPPED ? " (flipped)" : ""
        )
        # An xpce event scrolls in one direction.  If a trackpad scrolls diagonally, we use the dominant direction.
        # Whether we deliver an event that is not a whole notch depends on the window.  See smooth_wheel_event().
        if dy != 0 && abs(dy) >= abs(dx)
            name = NAME_wheel
            rotation = toInt(dy * 15)
        elseif dx != 0
            name = NAME_horizontalWheel
            rotation = toInt(dx * 15)
        else
            name = NAME_wheel          # a fraction of a notch
        end
        S.last_time = time
    elseif type == SDL_EVENT_PEN_PROXIMITY_IN || type == SDL_EVENT_PEN_PROXIMITY_OUT
        # https://wiki.libsdl.org/SDL3/CategoryPen
        proximity = event_as(SDL_PenProximityEvent, event)
        wid = proximity.windowID != 0 ? proximity.windowID : sp.pen_wid
        fx = sp.pen_x
        fy = sp.pen_y
        time = ns_to_ms(proximity.timestamp)
        if SDL_VERSION_ATLEAST(3, 4, 16)
            sp.pen_state = proximity.pen_state
        elseif type == SDL_EVENT_PEN_PROXIMITY_OUT     # no pen_state in proximity events
            sp.pen_state = 0
        end
        mouse_flags = pen_mouse_flags(sp.pen_state)
        name =
            type == SDL_EVENT_PEN_PROXIMITY_IN ? NAME_penProximityIn : NAME_penProximityOut
    elseif type == SDL_EVENT_PEN_DOWN || type == SDL_EVENT_PEN_UP
        touch = event_as(SDL_PenTouchEvent, event)
        pen_position(sp, touch.windowID, touch.x, touch.y)
        wid = touch.windowID
        fx = touch.x
        fy = touch.y
        time = ns_to_ms(touch.timestamp)
        sp.pen_state = touch.pen_state
        touch.eraser && (sp.pen_state |= SDL_PEN_INPUT_ERASER_TIP)
        if touch.down
            sp.pen_state |= SDL_PEN_INPUT_DOWN
            sp.tracking_wid = wid
            press = Int(SDL_BUTTON_LEFT)
        else
            sp.pen_state &= ~SDL_PEN_INPUT_DOWN
            tracking_wid = sp.tracking_wid
            sp.tracking_wid = 0
            release = Int(SDL_BUTTON_LEFT)
        end
        mouse_flags = pen_mouse_flags(sp.pen_state)
        name = button_to_name(touch.down, SDL_BUTTON_LEFT)
        moved = true
    elseif type == SDL_EVENT_PEN_BUTTON_DOWN || type == SDL_EVENT_PEN_BUTTON_UP
        pbutton = event_as(SDL_PenButtonEvent, event)
        button = pen_button_to_mouse_button(pbutton.button)

        button == 0 && return nothing
        pen_position(sp, pbutton.windowID, pbutton.x, pbutton.y)
        wid = pbutton.windowID
        fx = pbutton.x
        fy = pbutton.y
        time = ns_to_ms(pbutton.timestamp)
        sp.pen_state = pbutton.pen_state
        bit = SDL_PEN_INPUT_BUTTON_1 << (pbutton.button - 1)
        if pbutton.down
            sp.pen_state |= bit
            sp.tracking_wid = wid
            press = button
        else
            sp.pen_state &= ~bit
            tracking_wid = sp.tracking_wid
            sp.tracking_wid = 0
            release = button
        end
        mouse_flags = pen_mouse_flags(sp.pen_state)
        name = button_to_name(pbutton.down, button)
        moved = true
    elseif type == SDL_EVENT_PEN_MOTION
        pmotion = event_as(SDL_PenMotionEvent, event)
        pen_position(sp, pmotion.windowID, pmotion.x, pmotion.y)
        wid = pmotion.windowID
        fx = pmotion.x
        fy = pmotion.y
        time = ns_to_ms(pmotion.timestamp)
        sp.pen_state = pmotion.pen_state
        mouse_flags = pen_mouse_flags(sp.pen_state)
        mouse_flags != 0 && (tracking_wid = sp.tracking_wid)
        name = if mouse_flags & SDL_BUTTON_LMASK != 0
            NAME_msLeftDrag
        elseif mouse_flags & SDL_BUTTON_RMASK != 0
            NAME_msRightDrag
        elseif mouse_flags & SDL_BUTTON_MMASK != 0
            NAME_msMiddleDrag
        else
            NAME_locMove
        end
        moved = true
    elseif type == SDL_EVENT_PEN_AXIS
        paxis = event_as(SDL_PenAxisEvent, event)
        pen_position(sp, paxis.windowID, paxis.x, paxis.y)
        wid = paxis.windowID
        fx = paxis.x
        fy = paxis.y
        time = ns_to_ms(paxis.timestamp)
        sp.pen_state = paxis.pen_state
        mouse_flags = pen_mouse_flags(sp.pen_state)
        mouse_flags != 0 && (tracking_wid = sp.tracking_wid)
        paxis.axis < SDL_PEN_AXIS_COUNT && (sp.pen_axes[paxis.axis + 1] = paxis.value)
        name = NAME_penAxis
    elseif type == SDL_EVENT_FINGER_DOWN || type == SDL_EVENT_FINGER_UP ||
        type == SDL_EVENT_FINGER_MOTION ||
        type == SDL_EVENT_FINGER_CANCELED
        # https://wiki.libsdl.org/SDL3/SDL_TouchFingerEvent
        f = event_as(SDL_TouchFingerEvent, event)

        fx, fy, fdx, fdy = finger_position(f)
        wid = f.windowID
        time = ns_to_ms(f.timestamp)

        if type == SDL_EVENT_FINGER_DOWN
            primary = sp.fingers == 0
            sp.fingers += 1
            if primary
                sp.has_primary = true
                sp.primary = f.fingerID
            end
        else
            primary = sp.has_primary && sp.primary == f.fingerID
        end

        if primary
            if type == SDL_EVENT_FINGER_DOWN
                sp.tracking_wid = wid
                press = Int(SDL_BUTTON_LEFT)
                name = NAME_msLeftDown
            elseif type == SDL_EVENT_FINGER_MOTION
                tracking_wid = sp.tracking_wid
                name = NAME_msLeftDrag
            else                       # up or canceled
                tracking_wid = sp.tracking_wid
                sp.tracking_wid = 0
                sp.has_primary = false
                release = Int(SDL_BUTTON_LEFT)
                name = NAME_msLeftUp
            end
            moved = true
        else
            name = if type == SDL_EVENT_FINGER_DOWN
                NAME_touchDown
            elseif type == SDL_EVENT_FINGER_MOTION
                NAME_touchMotion
            elseif type == SDL_EVENT_FINGER_UP
                NAME_touchUp
            else
                NAME_touchCancel
            end
        end
        if type == SDL_EVENT_FINGER_UP || type == SDL_EVENT_FINGER_CANCELED
            sp.fingers > 0 && (sp.fingers -= 1)
        end
        mouse_flags =
            sp.has_primary || press != 0 ? SDL_BUTTON_LMASK : SDL_MouseButtonFlags(0)
        detail = answerObject(
            GD.ClassTouchPoint, toNum(Float64(f.fingerID)), toNum(f.pressure), toNum(fdx),
            toNum(fdy)
        )
    elseif type == SDL_EVENT_GAMEPAD_BUTTON_DOWN ||        # see the device switch
        type == SDL_EVENT_GAMEPAD_BUTTON_UP || type == SDL_EVENT_GAMEPAD_AXIS_MOTION
        nothing
    elseif type == SDL_EVENT_PINCH_BEGIN || type == SDL_EVENT_PINCH_UPDATE ||
        type == SDL_EVENT_PINCH_END
        # https://wiki.libsdl.org/SDL3/SDL_PinchFingerEvent.  This has no position.  Use that of the last mouse event in
        # this window, or the position of the mouse from SDL_GetMouseState().
        pinch = event_as(SDL_PinchFingerEvent, event)
        wid = pinch.windowID
        time = ns_to_ms(pinch.timestamp)
        if wid == sp.last_wid          # sp is that of the mouse
            fx = sp.last_x
            fy = sp.last_y
        end
        name = if type == SDL_EVENT_PINCH_BEGIN
            NAME_pinchBegin
        elseif type == SDL_EVENT_PINCH_UPDATE
            NAME_pinchUpdate
        else
            NAME_pinchEnd
        end
        detail = answerObject(GD.ClassPinchData, toNum(pinch.scale))
    elseif type == SDL_EVENT_KEYMAP_CHANGED
        # https://wiki.libsdl.org/SDL3/SDL_KeyboardEvent
        @DEBUG NAME_keyboard Cprintf("Got SDL_EVENT_KEYMAP_CHANGED\n")
        return nothing
    elseif type == SDL_EVENT_KEY_UP
        key = event_as(SDL_KeyboardEvent, event)
        S.lastmod = without_altgr_control(key.mod)
        is_cue_alt_key(key.key) && acceleratorCuesFrame(wsid_to_frame(key.windowID), false)
        keyup = forget_key_down(key.scancode)
        keyup === nothing && return nothing            # no event for its key-down
        wid = key.windowID
        time = ns_to_ms(key.timestamp)
        name = NAME_keyUp
    elseif type == SDL_EVENT_TEXT_INPUT
        # https://wiki.libsdl.org/SDL3/SDL_TextInputEvent
        text = event_as(SDL_TextInputEvent, event)
        u = push!(Vector{UInt8}(unsafe_string(text.text)), 0x00)
        codepoint, next = utf8_get_char(u, 1)
        if u[next] != 0
            Cprintf("SDL_EVENT_TEXT_INPUT: multi-char input not yet supported\n")
        end

        @DEBUG NAME_keyboard Cprintf(
            "SDL_EVENT_TEXT_INPUT: %d (\"%s\") at %d\n", codepoint,
            unsafe_string(text.text), Int(text.timestamp)
        )

        # A key-down the MacOS menu bar claimed is not delayed, so there is no timer and the test below would let its
        # text through.  MacOS composes text from Option, so an Option accelerator would insert a character on top of
        # running the menu item.  Drop the text that belongs to the claimed key-down.
        if S.keyboard_timer == 0 && S.menubar_key_time != 0 &&
            text.timestamp >= S.menubar_key_time &&
            text.timestamp - S.menubar_key_time < ms_to_ns(KEYBOARD_DELAY)
            @DEBUG NAME_keyboard Cprintf(
                "Dropping text input for a keystroke claimed by the native menu bar\n"
            )
            S.menubar_key_time = 0
            return nothing
        end

        if S.keyboard_timer != 0
            isOptionPrintCharacter(codepoint) || return nothing    # process as key-down
            SDL_RemoveTimer(S.keyboard_timer)
            S.keyboard_timer = 0
            S.keyinput_time = text.timestamp
            keydown = event_as(SDL_KeyboardEvent, S.keydown_event) # the text is of this key
        end

        if keydown === nothing && S.text_keydown_valid &&
            text.timestamp >= S.text_keydown.timestamp &&
            text.timestamp - S.text_keydown.timestamp < ms_to_ns(KEYBOARD_DELAY)
            keydown = S.text_keydown   # the text is of this key
        end
        S.text_keydown_valid = false

        # Do not signal the meta-key(s) used to create text input
        S.lastmod = without_altgr_control(S.lastmod)
        S.lastmod &= ~SDL_KMOD_RALT
        @static if Sys.isapple()
            S.lastmod &= ~SDL_KMOD_LALT
        end
        wid = text.windowID
        time = ns_to_ms(text.timestamp)
        name = toInt(codepoint)
    elseif type == SDL_EVENT_DROP_BEGIN || type == SDL_EVENT_DROP_FILE ||
        type == SDL_EVENT_DROP_TEXT ||
        type == SDL_EVENT_DROP_POSITION || type == SDL_EVENT_DROP_COMPLETE
        # https://wiki.libsdl.org/SDL3/SDL_DropEvent
        name = if type == SDL_EVENT_DROP_BEGIN
            NAME_dropBegin
        elseif type == SDL_EVENT_DROP_FILE
            NAME_dropFile
        elseif type == SDL_EVENT_DROP_TEXT
            NAME_dropText
        elseif type == SDL_EVENT_DROP_POSITION
            NAME_dropPosition
        else
            NAME_dropComplete
        end
        drop = event_as(SDL_DropEvent, event)
        fx = drop.x
        fy = drop.y
        wid = drop.windowID
        time = ns_to_ms(drop.timestamp)
        local path::PceAny = DEFAULT
        local dropped::PceAny = DEFAULT
        local source::PceAny = DEFAULT

        if drop.data != C_NULL && type == SDL_EVENT_DROP_TEXT
            dropped = CtoString(unsafe_string(drop.data))
        elseif drop.data != C_NULL && type == SDL_EVENT_DROP_FILE
            path = CtoName(unsafe_string(drop.data))
        end
        drop.source != C_NULL && (source = CtoName(unsafe_string(drop.source)))
        detail = answerObject(GD.ClassDropData, path, dropped, source)
        @DEBUG NAME_event Cprintf(
            "Drop event %s on SDL window-id=%d: %s\n", pp(name), Int(wid),
            drop.data != C_NULL ? unsafe_string(drop.data) : "(none)"
        )
    elseif type == SDL_EVENT_KEY_DOWN || type == MY_EVENT_KEYDOWN_TIMEOUT
        if type == SDL_EVENT_KEY_DOWN
            key = event_as(SDL_KeyboardEvent, event)
            isdown = SDL_KMOD_LCTRL | SDL_KMOD_RCTRL | SDL_KMOD_GUI
            @static if !Sys.isapple()
                isdown |= SDL_KMOD_LALT
            else
                # SDL forgets the modifiers when a window loses the focus and learns them again only when they change.
                # Option held while the focus moves to a new window -- from M-x into its prompt -- then arrives without
                # SDL_KMOD_ALT, the key-down is not held back and the text MacOS composed from Option is typed.
                if key.mod & SDL_KMOD_ALT == 0 &&
                    ns_current_modifiers() & PCE_MOD_OPTION != 0
                    key = event_with(key; mod=key.mod | SDL_KMOD_LALT)
                    event = event_of(key)
                end
            end

            mod = without_altgr_control(key.mod)
            if mod != key.mod
                key = event_with(key; mod=mod)
                event = event_of(key)
            end
            S.lastmod = key.mod
            if is_cue_alt_key(key.key)
                acceleratorCuesFrame(wsid_to_frame(key.windowID), true)
                return nothing
            end
            if Sys.iswindows() && is_alt_numpad_key(key)
                @DEBUG NAME_keyboard Cprintf(
                    "Ignoring Alt+numpad key, scancode=%d\n", Int(key.scancode)
                )
                return nothing
            end
            S.menubar_key_time = 0
            S.text_keydown_valid = false
            if ws_menubar_key_equivalent(event)
                @DEBUG NAME_keyboard Cprintf(
                    "Keystroke claimed by the native menu bar.  Mod=0x%x, key=0x%x\n",
                    Int(key.mod), Int(key.key)
                )
                S.menubar_key_time = key.timestamp
                return nothing         # MacOS runs the menu item itself
            end
            name = keycode_to_name(event)
            if name === nothing
                S.text_keydown = key   # text input may follow
                S.text_keydown_valid = true
                @DEBUG NAME_keyboard Cprintf(
                    "Ignoring keydown.  Mod=0x%x, scancode=%d, key=0x%x\n",
                    Int(key.mod), Int(key.scancode), Int(key.key)
                )
                return nothing
            end

            if key.mod & isdown == 0 && text_input_active(key.windowID)    # else: no text will follow
                S.keydown_event = event
                S.keyinput_time = 0
                callback = @cfunction(
                    tm_keyboard_timeout, UInt32, (Ptr{Cvoid}, SDL_TimerID, UInt32)
                )
                S.keyboard_timer = SDL_AddTimer(KEYBOARD_DELAY, callback, C_NULL)
                @DEBUG NAME_keyboard Cprintf(
                    "Delaying keyboard down event at %d\n", Int(key.timestamp)
                )
                return nothing
            end
        else
            event = S.keydown_event
        end
        # C's label immediate_down_event
        delayed = type == MY_EVENT_KEYDOWN_TIMEOUT
        type = event_type(event)
        keydown = event_as(SDL_KeyboardEvent, event)
        wid = keydown.windowID
        time = ns_to_ms(keydown.timestamp)
        name = keycode_to_name(event)
        @DEBUG NAME_keyboard Cprintf(
            "SDL_EVENT_KEY_DOWN: %s at %d%s\n", pp(name), Int(keydown.timestamp),
            delayed ? " (delayed)" : ""
        )
    else
        return nothing                 # for now
    end

    if moved
        sp.last_x = fx
        sp.last_y = fy
        sp.last_wid = wid
    end
    if tracking_wid != 0 && wid != tracking_wid
        rwid, rfx, rfy = Ref(wid), Ref(fx), Ref(fy)
        redirect_to_tracking_frame(rwid, tracking_wid, rfx, rfy)
        wid, fx, fy = rwid[], rfx[], rfy[]
    end

    frame = wsid_to_frame(wid)         # ev->frame
    @DEBUG NAME_event if name != NAME_locMove
        Cprintf(
            "Event %s on %s at %1f,%1f, SDL window-id=%d\n",
            pp(name),
            pp(frame),
            Float64(fx),
            Float64(fy),
            Int(wid)
        )
    end
    frame === nothing && return nothing

    setLastEventTime(time)

    scale = 1.0f0                      # O_HDPX is not defined

    if name != NAME_locMove
        wfr = sdl_frame(frame, false)
        S.last_display_id = SDL_GetDisplayForWindow(wfr.ws_window)
    end

    x, y = Ref{Float32}(fx * scale), Ref{Float32}(fy * scale)
    frame_x, frame_y = x[], y[]        # for update_pointer_window()
    drop_tracked = false
    if type == SDL_EVENT_DROP_BEGIN || type == SDL_EVENT_DROP_FILE ||
        type == SDL_EVENT_DROP_TEXT ||
        type == SDL_EVENT_DROP_COMPLETE
        if notNil(S.drop_tracking_window)
            ox, oy = Ref(0.0f0), Ref(0.0f0)

            if !onFlag(S.drop_tracking_window, F_FREED | F_FREEING) &&
                ws_created_window(S.drop_tracking_window) &&
                ws_window_frame_position(S.drop_tracking_window, frame, ox, oy)
                window = S.drop_tracking_window
                x[] = S.drop_tracking_x
                y[] = S.drop_tracking_y
                drop_tracked = true
            end
            if !drop_tracked
                set_drop_tracking_window(NIL)
            elseif type == SDL_EVENT_DROP_COMPLETE
                S.drop_tracking_done = true    # see set_drop_tracking_window()
            end
        end
    end

    if !drop_tracked && isNil(sp.tracking_window) && notNil(S.grabbing_window) &&
        onFlag(S.grabbing_window, F_FREED | F_FREEING)
        @DEBUG NAME_event Cprintf(             # the grabber destroyed itself
            "Grabbing window %s lost\n", pp(S.grabbing_window)
        )
        ev_event_grab_window(NIL)              # C: goto not_grabbing
    end

    if drop_tracked
        nothing                        # window, x and y are set above
    elseif notNil(sp.tracking_window)
        if onFlag(sp.tracking_window, F_FREED | F_FREEING) ||
            !ws_created_window(sp.tracking_window)
            Cprintf("Mouse tracking window (%s) is lost?\n", pp(sp.tracking_window))
            delCodeReference(sp.tracking_window)
            sp.tracking_window = NIL
            return nothing
        end

        ox, oy = Ref(0.0f0), Ref(0.0f0)
        if ws_window_frame_position(sp.tracking_window, frame, ox, oy)
            window = sp.tracking_window
            x[] -= ox[]
            y[] -= oy[]
        else
            target = Ref{PceAny}(frame)
            event_window(target, x, y)
            window = target[]
        end
        if release != 0 && sp.tracking_button == release
            delCodeReference(sp.tracking_window)
            sp.tracking_window = NIL
        end
    elseif notNil(S.grabbing_window)
        ox, oy = Ref(0.0f0), Ref(0.0f0)
        if ws_window_frame_position(S.grabbing_window, frame, ox, oy)      # grabbing window on same frame
            x[] -= ox[]
            y[] -= oy[]
        end
        window = S.grabbing_window
    else
        target = Ref{PceAny}(frame)
        event_window(target, x, y)
        window = target[]
        if press != 0
            sp.tracking_window = window
            sp.tracking_button = press
            addCodeReference(sp.tracking_window)
        end
    end

    if type == SDL_EVENT_MOUSE_WHEEL
        rname, rrotation, rdetail = Ref{PceAny}(name),
        Ref{PceInt}(rotation),
        Ref{PceAny}(detail)
        wheel_event(event, sp, window, rname, rrotation, rdetail) || return nothing
        name, rotation, detail = rname[], rrotation[], rdetail[]
    end

    if notDefault(device) && InputDevice(device).kind == NAME_gamepad      # like keys, gamepad input goes to the focus
        sw = getKeyboardFocusFrame(frame)
        ox, oy = Ref(0.0f0), Ref(0.0f0)

        if sw !== nothing && ws_window_frame_position(sw, frame, ox, oy)
            window = sw
            x[] = frame_x - ox[]
            y[] = frame_y - oy[]
        else
            window = frame
            x[] = frame_x
            y[] = frame_y
        end
    end

    type == SDL_EVENT_DROP_POSITION && update_drop_tracking_window(window, x[], y[])

    # For pointer events, read modifiers live: cached lastmod can be stale because event->key.mod on KEY_UP is not always
    # reliable (we have observed a phantom RSHIFT bit set on LSHIFT release with SDL3 on Linux, which then leaked into the
    # next mouse click).  For other events keep lastmod, which the TEXT_INPUT path masks to suppress AltGr.
    mod_for_event = isDefault(device) ? S.lastmod : SDL_GetModState()

    buttons = state_to_buttons(mouse_flags, mod_for_event)

    if moved                           # pointer moved to another window?
        update_pointer_window(sp, window, frame, frame_x, frame_y, buttons)
    elseif type == SDL_EVENT_PEN_PROXIMITY_OUT
        update_pointer_window(sp, NIL, frame, frame_x, frame_y, buttons)
    end
    if notDefault(device) && InputDevice(device).kind == NAME_pen
        detail = pen_detail(sp)
    end

    answer = answerObject(
        GD.ClassEvent, name, window, toNum(x[]), toNum(y[]), buttons,
        DEFAULT,                       # time: see setLastEventTime()
        device
    )
    if answer === nothing
        Cprintf("Failed to create event with id %s\n", pp(name))
        return nothing
    end

    ev = EventObj(answer)
    setFrameEvent(ev, frame)
    rotation !== nothing && @assign ev rotation rotation
    if keyup !== nothing
        detail = answerObject(GD.ClassKeyData, keyup, OFF)
    elseif keydown !== nothing && isAEvent(ev, NAME_keyboard)
        key_name = characterName(ev)

        remember_key_down(keydown.scancode, key_name)
        detail = answerObject(GD.ClassKeyData, key_name, keydown.repeat ? ON : OFF)
    end
    notNil(detail) && @assign ev detail detail

    return ev
end

# ── dispatching ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlevent.c dispatch_event
@pce function dispatch_event(ev::EventObj)::Bool
    local target::PceAny = ev.window
    rc = false

    @DEBUG NAME_event if ev.id != NAME_locMove
        Cprintf(
            "Dispatching %s (%s at %.1f,%.1f) to %s\n", pp(ev), pp(ev.id), valNum(ev.x),
            valNum(ev.y), pp(target)
        )
    end

    if onFlag(target, F_FREED | F_FREEING)
        Cprintf("Event %s on %s; ignored\n", pp(ev.id), pp(target))
        ws_event_destroyed_target(target)
        return false
    end

    # SYNC: 11.1.0 xpce e61f2f2e8
    # Posting the event may take it off the answer stack: a window keeps it in <-current_event while it handles it, and assigning it to a
    # slot makes it an ordinary object.  When the window lets go of it, our code reference keeps it alive, and dropping a code reference
    # frees nothing.  So we must free it ourselves, unless something else holds on to it.
    @ServiceMode is_service_window(target) begin
        addCodeReference(ev)
        rc = postNamedEvent(ev, target, DEFAULT, NAME_postEvent)
        delCodeReference(ev)
        freeableObj(ev)
    end

    return rc
end

# PORT: sdlevent.c sdl_post_device_event
"""
Tell the application that device `d` was added or removed.  Post a `id` event to the window with the keyboard focus of each
frame.
"""
@pce function sdl_post_device_event(id::Name, d::InputDevice)::Nothing
    dm = TheDisplayManager()

    @for_cell dcell dm.members begin
        dsp = DisplayObj(dcell.value)

        @for_cell fcell dsp.frames begin
            fr = FrameObj(fcell.value)

            (onFlag(fr, F_FREED | F_FREEING) || !ws_created_frame(fr)) && continue

            local target::PceAny = getKeyboardFocusFrame(fr)

            target === nothing && (target = fr)
            mark = markAnswerStack()
            ev = answerObject(
                GD.ClassEvent, id, target, DEFAULT, DEFAULT, DEFAULT, DEFAULT, d
            )
            ev !== nothing && dispatch_event(ev)
            rewindAnswerStack(mark, NIL)
        end
    end
end

# PORT: sdlevent.c resetDispatch
"""
Reset the internal event dispatching state.

This function clears any pending events and resets the dispatching mechanism to its initial state. It is typically called
before starting a new event loop or when reinitializing the event system.
"""
resetDispatch()::Nothing = nothing

# Registry of consoles whose pending input ws_discard_input() drops when a modal/confirmer is active.  There is at most one
# stdin console (registered by the host on init when stdin is a terminal) plus zero or more Epilog terminal consoles
# (registered by terminal.c when a pty pair is created).  Lookup is rare (only on discard), so a small linear-search array is
# sufficient.

# PORT: sdlevent.c pceRegisterConsole
function pceRegisterConsole(handle::waitable_t, kind::ConDrainKind)::Bool
    for c in S_sdlevent.consoles
        if !c.used
            c.used = true
            c.kind = kind
            c.handle = handle
            return true
        end
    end
    return false
end

# PORT: sdlevent.c pceUnregisterConsole
function pceUnregisterConsole(handle::waitable_t)::Bool
    for c in S_sdlevent.consoles
        if c.used && c.handle == handle
            c.used = false
            return true
        end
    end
    return false
end

# PORT: sdlevent.c hold_user_input
function hold_user_input(ev::SDL_Event)::Bool
    type = event_type(ev)
    if type == SDL_EVENT_MOUSE_BUTTON_UP
        held_events = S_sdlevent.held_events
        length(held_events) < MAX_HELD_EVENTS && push!(held_events, ev)
        return true
    end
    return type in (
        SDL_EVENT_MOUSE_BUTTON_DOWN,
        SDL_EVENT_MOUSE_MOTION,
        SDL_EVENT_MOUSE_WHEEL,
        SDL_EVENT_KEY_DOWN,
        SDL_EVENT_KEY_UP,
        SDL_EVENT_TEXT_INPUT,
        SDL_EVENT_TEXT_EDITING,
        SDL_EVENT_TEXT_EDITING_CANDIDATES,
        SDL_EVENT_DROP_BEGIN,
        SDL_EVENT_DROP_FILE,
        SDL_EVENT_DROP_TEXT,
        SDL_EVENT_DROP_POSITION,
        SDL_EVENT_DROP_COMPLETE,
        SDL_EVENT_GAMEPAD_BUTTON_DOWN,
        SDL_EVENT_GAMEPAD_BUTTON_UP,
        SDL_EVENT_GAMEPAD_AXIS_MOTION
    )
end

# PORT: sdlevent.c dispatch_sdl_event
"""
Turn an SDL event into an xpce event and post it, holding the xpce lock.  ws_dispatch() itself runs unlocked, so that other
threads can use xpce while we wait for the next event, but making the event and posting it touch the object base and must be
serialised.  The lock is recursive, so the handlers that claim it themselves (timers, streams, the menu bar) are unaffected,
and the callback into Prolog releases it for the duration of the call (see pceMTUnlockAll()).
"""
function dispatch_sdl_event(ev::SDL_Event)::Nothing
    S_sdlevent.input_blocked != 0 && hold_user_input(ev) && return nothing

    pceMTLock()
    if !sdl_live_resize_handled(ev)    # already done from the modal loop
        mark = markAnswerStack()       # CtoEvent() creates answer objects
        event = CtoEvent(ev)
        event !== nothing && dispatch_event(event)
        rewindAnswerStack(mark, NIL)
    end
    pceMTUnlock()
    return nothing
end

# ── polling keys ────────────────────────────────────────────────────────────────────────────────────────

# Is a key held down?  This is for applications such as games that poll the keyboard rather than following key and key_up
# events.  `key` is a name of a key event (cursor_left, RET, f1, ...), a single character or the name SDL uses for the key
# (e.g., `Left Shift`).  Returns false if the key is unknown.

# PORT: sdlevent.c named_keys
const named_keys = (
    ("RET", SDLK_RETURN),
    ("ESC", SDLK_ESCAPE),
    ("TAB", SDLK_TAB),
    ("BS", SDLK_BACKSPACE),
    ("DEL", SDLK_DELETE),
    ("pause", SDLK_PAUSE),
    ("insert", SDLK_INSERT),
    ("cursor_home", SDLK_HOME),
    ("end", SDLK_END),
    ("page_up", SDLK_PAGEUP),
    ("page_down", SDLK_PAGEDOWN),
    ("cursor_left", SDLK_LEFT),
    ("cursor_right", SDLK_RIGHT),
    ("cursor_up", SDLK_UP),
    ("cursor_down", SDLK_DOWN),
    ("space", SDLK_SPACE)
)

# PORT: sdlevent.c key_scancode
function key_scancode(name::String)::SDL_Scancode
    for (n, key) in named_keys
        n == name && return SDL_GetScancodeFromKey(key, C_NULL)
    end

    m = match(r"^f\s*([+-]?[0-9]+)\z", name)           # sscanf(name, "f%d%c", &fn, &c) == 1
    fn = m === nothing ? nothing : tryparse(Int, m[1])
    if fn !== nothing && fn >= 1 && fn <= 24
        return fn <= 12 ? SDL_SCANCODE_F1 + (fn - 1) : SDL_SCANCODE_F13 + (fn - 13)
    end

    if ncodeunits(name) == 1           # a character: use the layout
        k = codeunit(name, 1)
        UInt8('A') <= k <= UInt8('Z') && (k += 0x20)

        return SDL_GetScancodeFromKey(k, C_NULL)
    end

    return SDL_GetScancodeFromName(name)               # SDL_SCANCODE_UNKNOWN if none
end

# PORT: sdlevent.c ws_key_down
@pce function ws_key_down(key::Name, down::Ref{Bool})::Bool
    sc = key_scancode(strName(key))
    count = Ref{Cint}(0)

    sc == SDL_SCANCODE_UNKNOWN && return false
    state = SDL_GetKeyboardState(count)
    down[] = sc < count[] && unsafe_load(state, sc + 1)

    return true
end

# ── testing support ─────────────────────────────────────────────────────────────────────────────────────

# For testing input that cannot be generated otherwise, e.g., pens and touch screens: build an SDL event of `type` for `fr`
# from the attributes of `fields` (named as the fields of the SDL event structure; missing fields are 0) and process it as if
# SDL reported it.  Positions are relative to the frame, except for the finger events, whose x and y are normalised to 0..1,
# as in SDL.

# PORT: sdlevent.c field
# SYNC: 11.1.0 xpce 55372cd92
@pce function field(fields::Sheet, name::String)::Float32
    v = getValueSheet(fields, CtoName(name))

    v == ON && return 1.0f0
    n = v === nothing ? nothing : convertToNum(v)
    n !== nothing && return Float32(valNum(n))

    return 0.0f0
end

# PORT: sdlevent.c test_event_types
"The rows of the pinch events are there from SDL 3.4: see ws_test_event()."
const test_event_types = (
    ("mouse_motion", SDL_EVENT_MOUSE_MOTION),
    ("mouse_button_down", SDL_EVENT_MOUSE_BUTTON_DOWN),
    ("mouse_button_up", SDL_EVENT_MOUSE_BUTTON_UP),
    ("mouse_wheel", SDL_EVENT_MOUSE_WHEEL),
    ("pen_proximity_in", SDL_EVENT_PEN_PROXIMITY_IN),
    ("pen_proximity_out", SDL_EVENT_PEN_PROXIMITY_OUT),
    ("pen_down", SDL_EVENT_PEN_DOWN),
    ("pen_up", SDL_EVENT_PEN_UP),
    ("pen_motion", SDL_EVENT_PEN_MOTION),
    ("pen_button_down", SDL_EVENT_PEN_BUTTON_DOWN),
    ("pen_button_up", SDL_EVENT_PEN_BUTTON_UP),
    ("pen_axis", SDL_EVENT_PEN_AXIS),
    ("finger_down", SDL_EVENT_FINGER_DOWN),
    ("finger_up", SDL_EVENT_FINGER_UP),
    ("finger_motion", SDL_EVENT_FINGER_MOTION),
    ("finger_canceled", SDL_EVENT_FINGER_CANCELED),
    ("pinch_begin", SDL_EVENT_PINCH_BEGIN),
    ("pinch_update", SDL_EVENT_PINCH_UPDATE),
    ("pinch_end", SDL_EVENT_PINCH_END),
    ("key_down", SDL_EVENT_KEY_DOWN),
    ("key_up", SDL_EVENT_KEY_UP),
    ("text_input", SDL_EVENT_TEXT_INPUT)
)

# PORT: sdlevent.c ws_test_event
@pce function ws_test_event(fr::FrameObj, type::Name, fields::Sheet)::status
    wfr = sdl_frame(fr, false)

    (wfr === nothing || wfr.ws_window == C_NULL) && return FAIL
    i = findfirst(test_event_types) do t
        t[1] == strName(type) &&
            (!startswith(t[1], "pinch_") || SDL_VERSION_ATLEAST(3, 4, 0))
    end
    i === nothing && return errorPce(fr, NAME_unexpectedType, type)
    t = test_event_types[i][2]

    windowID = SDL_GetWindowID(wfr.ws_window)
    timestamp = SDL_GetTicksNS()

    F(name) = field(fields, name)
    # Device ids are unsigned, but SDL's special ids are negative, e.g., SDL_PEN_MOUSEID is (SDL_MouseID)-2.  Converting a
    # negative float directly to an unsigned integer is undefined: it gives 0 on ARM64.
    ID(name) = unsafe_trunc(Int64, F(name))
    flags(name) = unsafe_trunc(UInt32, F(name))
    zero_event(T) = event_with(event_as(T, SDL_Event()); type=t, timestamp, windowID)

    ev = if t == SDL_EVENT_MOUSE_MOTION
        event_with(
            zero_event(SDL_MouseMotionEvent); which=ID("which") % SDL_MouseID,
            state=flags("state"), x=F("x"), y=F("y")
        )
    elseif t == SDL_EVENT_MOUSE_BUTTON_DOWN || t == SDL_EVENT_MOUSE_BUTTON_UP
        event_with(
            zero_event(SDL_MouseButtonEvent);
            which=ID("which") % SDL_MouseID, button=flags("button") % UInt8,
            down=t == SDL_EVENT_MOUSE_BUTTON_DOWN,
            clicks=1, x=F("x"), y=F("y")
        )
    elseif t == SDL_EVENT_MOUSE_WHEEL
        event_with(
            zero_event(SDL_MouseWheelEvent);
            which=ID("which") % SDL_MouseID, x=F("dx"), y=F("dy"),
            integer_x=unsafe_trunc(Int32, F("integer_x")),
            integer_y=unsafe_trunc(Int32, F("integer_y")),
            mouse_x=F("x"), mouse_y=F("y"),
            direction=if F("flipped") != 0
                SDL_MOUSEWHEEL_FLIPPED
            else
                SDL_MOUSEWHEEL_NORMAL
            end
        )
    elseif t == SDL_EVENT_PEN_PROXIMITY_IN || t == SDL_EVENT_PEN_PROXIMITY_OUT
        event_with(zero_event(SDL_PenProximityEvent); which=ID("which") % SDL_PenID)
    elseif t == SDL_EVENT_PEN_DOWN || t == SDL_EVENT_PEN_UP
        event_with(
            zero_event(SDL_PenTouchEvent);
            which=ID("which") % SDL_PenID, pen_state=flags("state"), x=F("x"), y=F("y"),
            eraser=F("eraser") != 0.0f0,
            down=t == SDL_EVENT_PEN_DOWN
        )
    elseif t == SDL_EVENT_PEN_MOTION
        event_with(
            zero_event(SDL_PenMotionEvent); which=ID("which") % SDL_PenID,
            pen_state=flags("state"), x=F("x"), y=F("y")
        )
    elseif t == SDL_EVENT_PEN_BUTTON_DOWN || t == SDL_EVENT_PEN_BUTTON_UP
        event_with(
            zero_event(SDL_PenButtonEvent);
            which=ID("which") % SDL_PenID, pen_state=flags("state"), x=F("x"), y=F("y"),
            button=flags("button") % UInt8, down=t == SDL_EVENT_PEN_BUTTON_DOWN
        )
    elseif t == SDL_EVENT_PEN_AXIS
        event_with(
            zero_event(SDL_PenAxisEvent);
            which=ID("which") % SDL_PenID, pen_state=flags("state"), x=F("x"), y=F("y"),
            axis=unsafe_trunc(SDL_PenAxis, F("axis")), value=F("value")
        )
    elseif t == SDL_EVENT_FINGER_DOWN || t == SDL_EVENT_FINGER_UP ||
        t == SDL_EVENT_FINGER_MOTION ||
        t == SDL_EVENT_FINGER_CANCELED
        event_with(
            zero_event(SDL_TouchFingerEvent);
            touchID=ID("touch_id") % UInt64, fingerID=ID("finger_id") % UInt64,
            x=F("x"), y=F("y"), dx=F("dx"),
            dy=F("dy"), pressure=F("pressure")
        )
    elseif t == SDL_EVENT_PINCH_BEGIN || t == SDL_EVENT_PINCH_UPDATE ||
        t == SDL_EVENT_PINCH_END
        event_with(zero_event(SDL_PinchFingerEvent); scale=F("scale"))
    elseif t == SDL_EVENT_KEY_DOWN || t == SDL_EVENT_KEY_UP
        event_with(
            zero_event(SDL_KeyboardEvent);
            scancode=unsafe_trunc(SDL_Scancode, F("scancode")), key=flags("key"),
            mod=flags("mod") % SDL_Keymod,
            down=t == SDL_EVENT_KEY_DOWN, repeat=F("repeat") != 0.0f0
        )
    elseif t == SDL_EVENT_TEXT_INPUT
        text = S_sdlevent.text         # SDL's text outlives the event
        text[utf8_put_char(text, 1, unsafe_trunc(Int, F("char")))] = 0x00
        event_with(zero_event(SDL_TextInputEvent); text=Cstring(pointer(text)))
    else
        return FAIL
    end

    dispatch_sdl_event(event_of(ev))
    return SUCCEED
end

# ── waiting for events ──────────────────────────────────────────────────────────────────────────────────

# PORT: sdlevent.c dispatch_ready_event
function dispatch_ready_event()::Bool
    ASSERT_SDL_MAIN()
    ev = Ref(SDL_Event())

    if SDL_PollEvent(ev)
        dispatch_sdl_event(ev[])
        return true
    end

    return false
end

@static if Sys.iswindows()
    # PORT: sdlevent.c win_wait_for_handle
    function win_wait_for_handle(hConsole::Ptr{Cvoid}, tmo::Int)::Bool
        hConsole == C_NULL && return true

        while true
            rc = @ccall gc_safe = true "user32".MsgWaitForMultipleObjects(
                1::UInt32, Ref(hConsole)::Ptr{Ptr{Cvoid}},
                false::Cint,           # wait for either event
                (tmo % UInt32)::UInt32,
                0x04ff::UInt32        # QS_ALLINPUT
            )::UInt32

            if rc == WAIT_OBJECT_0 + 1
                msg = zeros(UInt64, 6) # MSG: 48 bytes

                while (@ccall "user32".PeekMessageW(
                    msg::Ptr{UInt64}, C_NULL::Ptr{Cvoid}, 0::UInt32, 0::UInt32, 1::UInt32      # PM_REMOVE
                )::Cint) != 0
                    @ccall "user32".TranslateMessage(msg::Ptr{UInt64})::Cint
                    @ccall "user32".DispatchMessageW(msg::Ptr{UInt64})::Int
                end
                return false
            elseif rc == WAIT_OBJECT_0
                return true
            else
                @DEBUG NAME_stream Cprintf("MsgWaitForMultipleObjects(): 0x%x\n", Int(rc))
            end
        end
    end
end

# PORT: sdlevent.c timeout_ms
"""
The timeout of ws_dispatch() is a num in seconds.  Return it in milliseconds: @nil or a negative value waits forever (-1) and
@default is 0.25 seconds.
"""
@pce function timeout_ms(timeout::Num)::Int
    isNil(timeout) && return -1
    if isNum(timeout)
        v = valNum(timeout)

        return v < 0.0 ? -1 : trunc(Int, v * 1000.0)
    end

    return 250
end

# PORT: sdlevent.c ws_dispatch
"""
Dispatch events from the event queue, waiting at most `timeout` for one; `input` is watched too.  True if an event was
processed, false on timeout.
"""
@pce function ws_dispatch(input::Union{PceAny, IOSTREAM}, timeout::Num)::status
    fd = NO_WAITABLE

    if input isa IOSTREAM
        fd = convert(
            waitable_t, @static Sys.iswindows() ? Swinhandle(input) : Sfileno(input)
        )
    end

    tmo = timeout_ms(timeout)

    if SDL_IsMainThread()
        dispatch_ready_event() && return SUCCEED

        if pceMTTryLock()
            RedrawDisplayManager(TheDisplayManager())
            ws_redraw_changed_frames()
            pceMTUnlock()
        end

        dispatch_ready_event() && return SUCCEED

        transient = nothing
        if fd != NO_WAITABLE
            transient = add_fd_to_watch(fd, FD_READY_DISPATCH, nothing)
        end

        ev = Ref(SDL_Event())
        rc = tmo == -1 ? SDL_WaitEvent(ev) : SDL_WaitEventTimeout(ev, tmo)

        if rc
            user = event_as(SDL_UserEvent, ev[])
            if event_type(ev[]) == MY_EVENT_FD_READY && user.code == FD_READY_DISPATCH
                watch = watch_of(user.data1)
                cmp_and_set_watch(watch, WATCH_PENDING, WATCH_PROCESSING)
                transient !== nothing && remove_fd_watch(transient)
                return SUCCEED
            end

            dispatch_sdl_event(ev[])
        end

        transient !== nothing && remove_fd_watch(transient)

        considerLocStillEvent()

        return rc
    else                               # SDL not yet initialised
        to = timeout_ms(timeout)

        @static if Sys.iswindows()
            return win_wait_for_handle(fd, to)
        else
            fds = Ref(pollfd(fd, POLLIN, 0))

            ready = @ccall gc_safe = true poll(fds::Ptr{pollfd}, 1::Culong, to::Cint)::Cint
            return ready > 0
        end
    end
end

# PORT: sdlevent.c input_on_fd
"True if there is input in `fd`, a file descriptor on POSIX systems and a HANDLE on Windows."
function input_on_fd(fd::waitable_t)::Bool
    @static if Sys.iswindows()
        return (@ccall "kernel32".WaitForSingleObject(fd::Ptr{Cvoid}, 0::UInt32)::UInt32) ==
               WAIT_OBJECT_0
    else
        fds = Ref(pollfd(fd, POLLIN, 0))

        return (@ccall poll(fds::Ptr{pollfd}, 1::Culong, 0::Cint)::Cint) != 0
    end
end

# <termios.h>
const TCIFLUSH = Sys.isapple() ? 1 : 0

# PORT: sdlevent.c ws_discard_input
"""
Discard any pending input events on all registered consoles.

Called when a modal/confirmer is up so that keystrokes the user typed at a terminal (intended for the program but unwanted by
the modal) do not leak through after the modal closes.  Uses tcflush() on POSIX tty/pty fds and FlushConsoleInputBuffer() on
Windows console handles; both drop pending bytes without consuming them, so this never races with a Prolog engine reading the
same fd.  `msg` gives the reason for discarding input.
"""
function ws_discard_input(msg::String)::Nothing
    announced = false

    for c in S_sdlevent.consoles
        (!c.used || !input_on_fd(c.handle)) && continue

        if !announced
            Cprintf("%s; discarding input ...", msg)
            announced = true
        end

        @static if Sys.iswindows()
            if c.kind == CON_DRAIN_WIN_CONSOLE
                @ccall "kernel32".FlushConsoleInputBuffer(c.handle::Ptr{Cvoid})::Cint
            end
        else
            if c.kind == CON_DRAIN_TCFLUSH
                @ccall tcflush(c.handle::Cint, TCIFLUSH::Cint)::Cint
            end
        end                            # CON_DRAIN_NONE: nothing
    end

    announced && Cprintf("ok\n")
    return nothing
end

# PORT: sdlevent.c ws_event_in_subwindow
"""
Find a target window when the pointer has left the window that grabbed the pointer.  This is used for drag and drop as
well as for example the Visual Hierarchy tool to find the target window.  If root is @default, find the frame, else find the
window inside the frame that is below the pointer.
"""
@pce function ws_event_in_subwindow(ev::EventObj, root::PceAny)::PceAny
    if isDefault(root)
        return ev.frame
    elseif instanceOfObject(root, GD.ClassFrame)
        window = Ref{PceAny}(root)
        x = Ref{Float32}(valNum(ev.x))
        y = Ref{Float32}(valNum(ev.y))

        if instanceOfObject(ev.window, GD.ClassWindow)
            ox, oy = Ref(0.0f0), Ref(0.0f0)
            if ws_window_frame_position(ev.window, root, ox, oy)
                x[] += ox[]
                y[] += oy[]
            end
        end

        event_window(window, x, y)
        return window[]
    else
        return nothing
    end
end

# PORT: sdlevent.c ws_wait_for_key
"True if a key event was received within `maxwait` milliseconds; C's function always answers 0."
ws_wait_for_key(maxwait::Int)::Bool = false

# PORT: sdlevent.c sdl_alert
function sdl_alert()::Nothing
    SDL_PushEvent(Ref(event_of(SDL_UserEvent(MY_EVENT_ALERT, 0, 0, 0, 0, C_NULL, C_NULL))))
    return nothing
end

# PORT: sdlevent.c sdl_dispatch_without_input
"""
Keep the event loop running in the main thread until done(closure) returns true, while user input is not delivered.  This is
used while another thread runs a blocking native dialog: windows keep redrawing and timers and streams keep being served, but
the application cannot be operated behind the dialog's back.  Keyboard, text, wheel, motion, button-press and drop events are
discarded.  Button releases are held and re-queued afterwards, so a gesture that started the dialog still sees its release.
The code that makes done() true must call sdl_alert() to wake us up.
"""
function sdl_dispatch_without_input(done::F, closure)::Nothing where {F}
    ASSERT_SDL_MAIN()
    S = S_sdlevent

    S.input_blocked += 1
    while !done(closure)
        ws_dispatch(nothing, DEFAULT)
    end
    S.input_blocked -= 1
    if S.input_blocked == 0
        for ev in S.held_events
            SDL_PushEvent(Ref(ev))
        end
        empty!(S.held_events)
    end
    return nothing
end
