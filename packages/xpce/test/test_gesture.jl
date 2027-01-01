# ORIGINAL: evt/gesture.c: from the press to the release, giving up, and scrolling while the pointer is outside. Expected
# values are worked out from the C.
include("bare_events.jl")

const Timer_ = bareclass(40, 41)
const Message_ = bareclass(42, 43)
X.GD.ClassTimer = Timer_
X.GD.ClassMessage = Message_
const CLONE = Ref{Any}(nothing)
define_function(
    :getCloneObject,
    function (ev)
        CLONE[] = event(ev.id; x=X.valInt(ev.x), y=X.valInt(ev.y), on=ev.receiver)
        return CLONE[]
    end
)
const SCROLLS = Any[]                                        # the graphicals that can scroll
define_function(:hasSendMethodObject, (o, name) -> any(==(o), SCROLLS))
replace_function(:startTimer)
replace_function(:stopTimer)
define_function(:ComputeGraphical, o -> true)
define_function(:doneObject, o -> nothing)

@testset "initialise" begin
    g = gesture(X.Gesture; button=X.NAME_middle, active=X.OFF, status=X.NIL, cursor=X.NIL)
    m = g.modifier
    @test X.initialiseGesture(g, X.DEFAULT, X.DEFAULT)
    @test g.button == X.NAME_middle && g.modifier == m         # defaults leave the class variable
    @test g.active == X.ON && g.status == X.NAME_inactive && g.cursor == X.DEFAULT
    other = bare(X.Modifier, Other_)
    @test X.initialiseGesture(g, X.NAME_right, other) && g.button == X.NAME_right &&
        g.modifier == other
end

@testset "press, drag, release" begin
    g = gesture(X.Gesture)
    down, move, up = event(X.NAME_msLeftDown),
    event(X.NAME_msLeftDrag),
    event(X.NAME_msLeftUp)
    calls()
    @test !X.eventGesture(g, move) && !X.eventGesture(g, up) && isempty(calls())
    @test X.eventGesture(g, down) && g.status == X.NAME_active
    @test calls() == [
        (:sendPCE, g, X.NAME_verify, down), (:sendPCE, g, X.NAME_initiate, down),
        (:sendPCE, window, X.NAME_focus, receiver, g, X.DEFAULT, X.NAME_left)
    ]
    @test X.eventGesture(g, move) && said() == [(g, X.NAME_drag, move)]
    @test !X.eventGesture(g, event(X.NAME_msRightUp)) && isempty(said())        # another button
    @test X.eventGesture(g, up) && said() == [(g, X.NAME_terminate, up)]
    @test g.status == X.NAME_inactive

    @test !X.eventGesture(g, event(X.NAME_msRightDown)) && isempty(calls())
    g.modifier.shift = X.NAME_down
    @test !X.eventGesture(g, down) && isempty(calls())
    @test X.eventGesture(
        g, event(X.NAME_msLeftDown; buttons=X.BUTTON_ms_left | X.BUTTON_shift)
    )
    g.modifier.shift = X.DEFAULT
    g.status = X.NAME_inactive
    g.active = X.OFF
    calls()
    @test !X.eventGesture(g, down) && isempty(calls())
    g.active = X.ON
    g.condition = bare(X.Code, Other_)
    @test X.eventGesture(g, down) &&
        first(calls()) == (:forwardReceiverCode, g.condition, g, down)
    g.condition = X.NIL
    g.status = X.NAME_inactive
    for name in (X.NAME_verify, X.NAME_initiate)               # either may refuse
        SEND[] = (o, sel, args...) -> sel != name
        @test !X.eventGesture(g, down) && g.status == X.NAME_inactive
        @test last(said())[2] == name
    end
    SEND[] = (args...) -> true
end

@testset "cancel" begin
    g = gesture(X.Gesture; status=X.NAME_active)
    press, ev, cur = event(X.NAME_msLeftDown),
    event(X.NAME_msLeftDrag),
    event(X.NAME_locMove)
    window.focus_event = press
    window.current_event = cur
    calls()
    SEND[] = function (o, sel, args...)
        @test g.active == X.OFF                                # it does not get its own events back
        sel == X.NAME_postEvent && @test X.isNil(window.current_event)
        return true
    end
    @test X.cancelGesture(g, ev)
    @test said() == [
        (window, X.NAME_focus, X.NIL),
        (window, X.NAME_event, press),
        (window, X.NAME_postEvent, ev)
    ]
    @test g.active == X.ON && g.status == X.NAME_inactive && window.current_event == cur
    @test X.cancelGesture(g, press)                            # the press itself is posted once
    @test said() == [(window, X.NAME_focus, X.NIL), (window, X.NAME_event, press)]
    window.focus_event = X.NIL
    @test X.cancelGesture(g, ev)
    @test said() == [(window, X.NAME_focus, X.NIL), (window, X.NAME_postEvent, ev)]
    SEND[] = (args...) -> true
end

@testset "an event is moved into the area" begin
    into(at) = (
        AT[]=at;
        ev=event(X.NAME_msLeftDrag; x=200, y=300);
        X.restrictAreaEvent(ev, receiver);
        xy(ev)
    )
    @test into((-7, 60)) == (207, 280)                         # the area is 100 x 40
    @test into((110, -3)) == (190, 303)
    @test into((100, 40)) == (200, 300) && into((0, 0)) == (200, 300)
end

@testset "when and where to scroll" begin
    g = gesture(X.Gesture; drag_scroll=X.NAME_self)
    function to(at, ev=event(X.NAME_msLeftDrag))
        AT[] = at
        gr, msg = Ref{X.PceAny}(nothing), Ref{X.PceAny}(nothing)
        n = Ref{X.PceInt}(nothing)
        X.scrollMessage(g, ev, gr, msg, n) || return nothing
        @test receiver == gr[]
        return (msg[] == X.NAME_scrollHorizontal ? :h : :v, X.valInt(n[]))
    end
    @test to((-10, 20)) == (:h, -1) && to((-49, 20)) == (:h, -1) &&
        to((-50, 20)) === nothing
    @test to((101, 20)) == (:h, 1) && to((149, 40)) == (:h, 1) && to((150, 20)) === nothing
    @test to((20, -1)) == (:v, -1) && to((20, 89)) == (:v, 1) && to((20, 90)) === nothing
    @test to((0, 0)) === nothing && to((100, 40)) === nothing && to((-5, -5)) === nothing
    @test to((-10, 20), event(X.NAME_locMove)) == (:h, -1)
    @test to((-10, 20), event(X.NAME_areaExit)) == (:h, -1)
    @test to((-10, 20), event(X.NAME_areaExit; buttons=0)) === nothing          # the button is no longer held
    @test to((-10, 20), event(X.NAME_msLeftUp)) === nothing
    g.button = X.NAME_button4                                  # not known: held
    @test to((-10, 20), event(X.NAME_locMove; buttons=0)) == (:h, -1)
end

@testset "who scrolls" begin
    g = gesture(X.Gesture; drag_scroll=X.NAME_self)
    ev = event(X.NAME_msLeftDrag)
    @test X.getScrollTarget(g, ev) == receiver
    g.drag_scroll = X.NAME_device
    @test X.getScrollTarget(g, ev) == device
    g.drag_scroll = X.NAME_search
    window.device = X.NIL
    @test X.getScrollTarget(g, ev) === nothing
    push!(SCROLLS, window)
    @test X.getScrollTarget(g, ev) == window
    push!(SCROLLS, receiver)
    @test X.getScrollTarget(g, ev) == receiver
end

@testset "the timer" begin
    timer = bare(X.PceTimer, Timer_)
    message = bare(X.Message, Message_)
    NEW[] = (class, args...) -> class == Timer_ ? timer : message
    g = gesture(X.Gesture; drag_scroll=X.NAME_self, status=X.NAME_active)
    out = event(X.NAME_msLeftDrag; x=200, y=300)
    AT[] = (-10, 20)
    calls()
    @test X.eventGesture(g, out)                               # no ->drag: the timer does it
    @test calls() == [
        (:newObject, Message_, g, X.NAME_scroll),
        (:newObject, Timer_, X.toNum(0.06), message),
        (:startTimer, timer, X.NAME_repeat, X.DEFAULT)
    ]
    @test g.drag_scroll_timer == timer && g.drag_scroll_event == CLONE[]
    @test X.eventGesture(g, out) && isempty(calls())           # it runs already

    @test X.scrollGesture(g)
    @test said() == [
        (receiver, X.NAME_scrollHorizontal, X.NAME_backwards, X.NAME_line, int(1)),
        (g, X.NAME_drag, CLONE[])
    ]
    @test xy(CLONE[]) == (210, 300)                            # at the edge of the area
    AT[] = (110, 20)
    @test X.scrollGesture(g) &&
        first(said())[3:end] == (X.NAME_forwards, X.NAME_line, int(1))
    AT[] = (50, 20)
    @test !X.scrollGesture(g) && isempty(calls())
    @test g.drag_scroll_timer == timer
    @test X.eventGesture(g, out) &&
        calls() == [(:stopTimer, timer), (:sendPCE, g, X.NAME_drag, out)]
    @test X.isNil(g.drag_scroll_timer) && X.isNil(g.drag_scroll_event)

    # what the timer looks at may be gone
    gone = bare(X.Graphical, Graphical_; area=area(0, 0, 1, 1))
    X.instance(gone).flags |= X.F_FREED
    g.drag_scroll_timer = timer
    g.drag_scroll_event = event(X.NAME_msLeftDrag; on=gone)
    @test !X.scrollGesture(g) && calls() == [(:stopTimer, timer)] &&
        X.isNil(g.drag_scroll_event)

    wheel = event(X.NAME_wheel)
    @test X.eventGesture(g, wheel) && calls() == [(:postEvent, wheel, receiver, X.DEFAULT)]
end
