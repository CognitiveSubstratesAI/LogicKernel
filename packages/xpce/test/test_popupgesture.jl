# ORIGINAL: evt/popupgesture.c: which popup is opened, when it stays up, and how the keyboard works it. Expected values are
# worked out from the C.
include("bare_events.jl")

const Popup_ = bareclass(28, 29)
const Button_ = bareclass(24, 25)
const Function_ = bareclass(50, 51)
X.GD.ClassPopup = Popup_
X.GD.ClassButton = Button_
X.GD.ClassFunction = Function_
const STAYUP = Ref{Any}(nothing)
replace_function(
    :attributeObject, (o, name, v) -> (name == X.NAME_Stayup && (STAYUP[] = v); true)
)
define_function(:getAttributeObject, (o, name) -> STAYUP[])
define_function(:deleteAttributeObject, (o, name) -> (STAYUP[]=nothing; true))
const HELD = Ref(0)                                          # the time from the press to the release
define_function(:getClickTimeEvent, ev -> int(HELD[]))
define_function(:getWindowGraphical, gr -> window)
replace_function(:grabPointerWindow)
replace_function(:focusWindow)
define_function(:tempObject, (class, x, y) -> point(X.valInt(x), X.valInt(y)))
define_function(:considerPreserveObject, o -> nothing)
define_function(:emptyChain, c -> c.size == int(0))
define_function(:characterName, ev -> X.NAME_return)
define_function(:nameToType, name -> name)
define_function(:checkType, (v, type, ctx) -> v)
replace_function(:previewMenu)
const RESULT = Ref{Any}(nothing)
replace_function(:getForwardReceiverFunction, (args...) -> RESULT[])
replace_function(:cancelGesture)
const EMULATED = Ref(false)
define_function(:isPopupEvent, ev -> EMULATED[] || ev.id == X.NAME_msRightDown)
const POST = Ref{Any}((ev, gr, rec) -> true)
replace_function(:postEvent, (args...) -> POST[](args...))

popup(; slots...) = bare(
    X.PopupObj, Popup_;
    active=X.ON, members=chain(X.ONE), context=X.NIL, displayed=X.OFF,
    value_width=int(0),
    selected_item=X.NIL, preview=X.NIL, slots...
)
popup_gesture(; slots...) = gesture(
    X.PopupGesture;
    button=X.NAME_right, popup=X.NIL, current=X.NIL, context=X.NIL,
    max_drag_distance=X.NIL, slots...
)
names_sent() = [s[2] for s in said()]
const held = (window, X.NIL, X.NIL, X.NIL, X.NIL)            # the focus is given back

@testset "which popup" begin
    g = popup_gesture()
    ev = event(X.NAME_msRightDown)
    mine, theirs = popup(), popup(; context=int(7))
    @test X.initialisePopupGesture(g, X.DEFAULT, X.DEFAULT, X.DEFAULT) && X.isNil(g.popup)
    calls()
    @test !X.updatePopupGesture(g, ev) && isempty(calls())     # the receiver has none
    GET[] = (o, name) -> X.rawptr(theirs)
    @test X.updatePopupGesture(g, ev) && g.current == theirs && g.context == int(7)
    @test calls() == [(:sendPCE, theirs, X.NAME_update, int(7))]
    @test X.initialisePopupGesture(g, mine, X.DEFAULT, X.DEFAULT) && g.popup == mine
    g.context = X.NIL
    @test X.updatePopupGesture(g, ev) && g.current == mine && g.context == X.TWO                 # the master
    calls()
    mine.active = X.OFF
    @test !X.verifyPopupGesture(g, ev) && names_sent() == [X.NAME_update, X.NAME_cancel]
    mine.active, mine.members = X.ON, chain()
    @test !X.verifyPopupGesture(g, ev) && names_sent() == [X.NAME_update, X.NAME_cancel]

    code = bare(X.PopupObj, Function_)                         # the popup is computed
    g.popup = code
    @test !X.updatePopupGesture(g, ev)
    @test calls() == [(:getForwardReceiverFunction, code, X.TWO, X.TWO, ev)]
    RESULT[] = X.rawptr(theirs)
    @test X.updatePopupGesture(g, ev) && g.current == theirs
    calls()
    @test X.cancelPopupGesture(g, ev) && X.isNil(g.current) && X.isNil(g.context)
    @test calls() == [(:cancelGesture, g, ev)]
end

@testset "open" begin
    p = popup()
    g = popup_gesture(; current=p)
    ev = event(X.NAME_msRightDown)
    AT[] = (3, 4)
    calls()
    @test X.initiatePopupGesture(g, ev)
    seen = calls()
    @test seen[1][2:4] == (p, X.NAME_open, receiver) && xy(seen[1][5]) == (3, 4) &&
        length(seen[1]) == 5
    @test seen[2] == (:postEvent, ev, p, X.DEFAULT)
    g.max_drag_distance = int(5)
    @test X.initiatePopupGesture(g, ev) && isempty(calls())    # opened by the release
    g.max_drag_distance = X.NIL
    button = bare(X.Button, Button_; popup=p, area=area(1, 2, 100, 30))
    @test X.initiatePopupGesture(g, event(X.NAME_msRightDown; on=button))
    seen = said()                                              # below the button, as wide
    @test seen[1] == (p, X.NAME_valueWidth, int(100)) && xy(seen[2][4]) == (0, 30)
    @test seen[2][5:end] == (X.OFF, X.OFF, X.ON)
    p.value_width = int(100)
    @test X.initiatePopupGesture(g, event(X.NAME_msRightDown; on=button)) &&
        names_sent() == [X.NAME_open]
    button.popup = popup()                                     # another popup: at the pointer
    @test X.initiatePopupGesture(g, event(X.NAME_msRightDown; on=button)) &&
        xy(only(said())[4]) == (3, 4)
end

@testset "release" begin
    p = popup()
    g = popup_gesture(; current=p, status=X.NAME_active)
    up = event(X.NAME_msRightUp)
    stay = [(:attributeObject, g, X.NAME_Stayup, X.ON), (:grabPointerWindow, window, X.ON),
        (:focusWindow, window, receiver, g, X.DEFAULT, X.NIL)]
    calls()
    @test X.eventPopupGesture(g, up)                           # not open yet
    seen = calls()
    @test seen[1][3] == X.NAME_open && seen[2:end] == stay
    p.displayed = X.ON
    STAYUP[] = nothing
    HELD[] = 399
    @test X.eventPopupGesture(g, up) && calls() == stay        # a short click
    @test X.eventPopupGesture(g, up) && calls() == [(:sendPCE, g, X.NAME_terminate)]             # the second one
    STAYUP[] = nothing
    HELD[] = 400
    SEND[] = (args...) -> (g.current=X.NIL; true)
    @test X.eventPopupGesture(g, up)
    @test calls() == [
        (:sendPCE, g, X.NAME_terminate),
        (:grabPointerWindow, window, X.OFF),
        (:focusWindow, held...)
    ]
    @test g.status == X.NAME_inactive
    SEND[] = (args...) -> true
end

@testset "terminate and drag" begin
    p = popup(; displayed=X.ON)
    g = popup_gesture(; current=p, context=int(7))
    ev = event(X.NAME_msRightUp)
    calls()
    @test X.terminatePopupGesture(g, ev) && calls() == [(:postEvent, ev, p, X.DEFAULT)] &&
        g.current == p
    POST[] = (args...) -> (p.displayed=X.OFF; true)
    @test X.terminatePopupGesture(g, ev) && X.isNil(g.current) && X.isNil(g.context)
    @test calls() == [
        (:postEvent, ev, p, X.DEFAULT), (:grabPointerWindow, window, X.OFF),
        (:sendPCE, p, X.NAME_execute, int(7)), (:focusWindow, held...)
    ]
    @test X.terminatePopupGesture(g, ev) && isempty(calls())
    POST[] = (args...) -> false

    drag = event(X.NAME_msRightDrag)
    g.current = p
    DISTANCE[] = 6
    @test !X.dragPopupGesture(g, drag) && isempty(calls())
    g.max_drag_distance = int(6)
    @test !X.dragPopupGesture(g, drag) && isempty(calls())
    g.max_drag_distance = int(5)
    @test !X.dragPopupGesture(g, drag) && calls() == [(:sendPCE, g, X.NAME_cancel, drag)]
    p.displayed = X.ON
    @test !X.dragPopupGesture(g, drag) && calls() == [(:postEvent, drag, p, X.DEFAULT)]
    POST[] = (args...) -> true
    @test X.dragPopupGesture(g, drag)
end

@testset "the keyboard" begin
    p = popup(; displayed=X.ON)
    g = popup_gesture(; current=p, context=int(7), status=X.NAME_active)
    key = event(int(13))
    calls()
    @test X.eventPopupGesture(g, key) && calls() == [(:postEvent, key, p, X.DEFAULT)] &&
        g.current == p
    for chosen in (X.NIL, X.ONE)                               # Escape, and Return on an item
        p.displayed, p.selected_item = X.ON, chosen
        g.current, g.context, g.status = p, int(7), X.NAME_active
        STAYUP[] = X.ON
        POST[] = (args...) -> (p.displayed=X.OFF; false)
        calls()
        @test X.eventPopupGesture(g, key) && X.isNil(g.current) && X.isNil(g.context)
        @test g.status == X.NAME_inactive && STAYUP[] === nothing
        seen = calls()
        @test seen[2:3] == [(:grabPointerWindow, window, X.OFF), (:focusWindow, held...)]
        @test seen[4:end] ==
            (X.isNil(chosen) ? [] : [(:sendPCE, p, X.NAME_execute, int(7))])
    end
    # not open: an accelerator
    g.popup = p
    g.context, g.status = X.NIL, X.NAME_active
    calls()
    @test X.eventPopupGesture(g, key) && X.isNil(g.current) && g.status == X.NAME_active
    @test said() == [
        (p, X.NAME_update, X.TWO),
        (p, X.NAME_key, X.NAME_return),
        (p, X.NAME_execute, X.TWO)
    ]
    SEND[] = (o, sel, args...) -> sel != X.NAME_key
    @test !X.eventPopupGesture(g, key) && last(said()) == (g, X.NAME_cancel, key) &&
        g.current == p
    SEND[] = (args...) -> true
end

@testset "another click for the right one" begin
    allow = bare(
        X.Modifier,
        Other_;
        shift=X.DEFAULT,
        control=X.NAME_down,
        meta=X.DEFAULT,
        gui=X.DEFAULT
    )
    X.GD.MODIFIER_control = allow
    # Shift is free, as for a gesture that does not ask for it (popupgesture.c:112-125 of 11.0.4, 09ba5b65b)
    any_shift = bare(
        X.Modifier, Other_; shift=X.DEFAULT, control=X.NAME_down, meta=X.NAME_up
    )
    X.S_popupgesture.any_shift = any_shift
    g = popup_gesture()
    m = g.modifier
    ev = event(X.NAME_msLeftDown; buttons=X.BUTTON_ms_left | X.BUTTON_control)
    calls()
    @test !X.dispatchPopupGesture(g, ev)
    EMULATED[] = true
    SEND[] = function (o, sel, args...)
        sel == X.NAME_verify && @test g.button == X.NAME_left &&
            g.modifier == any_shift
        return true
    end
    @test X.dispatchPopupGesture(g, ev) && g.button == X.NAME_right && g.modifier == m
    @test names_sent() == [X.NAME_verify, X.NAME_initiate, X.NAME_focus]
    g.status = X.NAME_inactive
    for s in (:shift, :meta, :gui)                             # one that wants a modifier is not emulated
        setproperty!(m, s, X.NAME_down)
        @test !X.dispatchPopupGesture(g, ev) && isempty(said())
        setproperty!(m, s, X.DEFAULT)
    end
    @test X.emulatedPopupModifier(m) == any_shift
    m.shift = X.NAME_up
    @test X.emulatedPopupModifier(m) == allow
    m.shift = X.DEFAULT
    EMULATED[] = false
    SEND[] = (args...) -> true

    # any button on the mark of a button
    X.GD.GESTURE_popup = g
    @test X.popupGesture() == g
    seen = Ref{Any}(nothing)
    SEND[] = (args...) -> (seen[]=g.button; false)
    @test !X.postPopupGestureEvent(ev) && seen[] == X.NAME_left && g.button == X.NAME_right
    @test said() == [(g, X.NAME_event, ev)]
    SEND[] = (args...) -> true
end

@testset "opened by the keyboard" begin
    off = bare(X.MenuItem, Other_; active=X.OFF)
    on = bare(X.MenuItem, Other_; active=X.ON)
    p = popup(; members=chain(off, on, on))
    g = popup_gesture()
    X.GD.GESTURE_popup = g
    GET[] = (o, name) -> nothing
    @test !X.keyboardPopupGesture(receiver)
    GET[] = (o, name) -> X.rawptr(p)
    calls()
    @test !X.keyboardPopupGesture(receiver) && X.isNil(g.current) && X.isNil(g.context)          # it did not open
    @test names_sent() == [X.NAME_update, X.NAME_valueWidth, X.NAME_open]
    SEND[] = (o, sel, args...) -> (sel == X.NAME_open && (p.displayed = X.ON); true)
    @test X.keyboardPopupGesture(receiver) && g.current == p && g.context == receiver
    @test g.status == X.NAME_active
    @test last(calls(), 4) == [
        (:previewMenu, p, on), (:attributeObject, g, X.NAME_Stayup, X.ON),
        (:grabPointerWindow, window, X.ON),
        (:focusWindow, window, receiver, g, X.DEFAULT, X.NIL)
    ]
    @test !X.keyboardPopupGesture(receiver) && isempty(calls())                 # active already
    g.status = X.NAME_inactive
    p.preview = on
    @test X.keyboardPopupGesture(receiver) && !any(s -> s[1] == :previewMenu, calls())
    g.status = X.NAME_inactive
    p.members = chain()
    @test !X.keyboardPopupGesture(receiver) && X.isNil(g.current)
    SEND[] = (args...) -> true
end
