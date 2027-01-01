# ORIGINAL: evt/event.c, evt/eventtree.c and evt/eventnode.c: the tree of events, multiclicks, positions, the wheel and
# posting. Expected values are worked out from the C.
include("bare_records.jl")

const Event_ = bareclass(10, 11)
const Node_ = bareclass(12, 13)
const Tree_ = bareclass(14, 15)
const Graphical_ = bareclass(20, 30)
const Device_ = bareclass(21, 25)
const Window_ = bareclass(22, 23)
const Frame_ = bareclass(31, 32)
X.GD.ClassEvent = Event_
X.GD.ClassEventNode = Node_
X.GD.ClassEventTree = Tree_
X.GD.ClassGraphical = Graphical_
X.GD.ClassDevice = Device_
X.GD.ClassWindow = Window_
X.GD.ClassFrame = Frame_
X.GD.ClassKeyData = bareclass(33, 34)
X.GD.ClassNode = bareclass(37, 38)
X.GD.ClassDisplay = bareclass(39, 40)
X.GD.ClassChain = Other_
X.GD.ClassHashTable = Other_
X.GD.ClassPoint = Other_
X.GD.EVENT = bare(X.Var, Other_)

const TABLES = Dict{Any, Dict{Any, Any}}()                   # hash table -> its rows
rows_of(t) = get!(() -> Dict{Any, Any}(), TABLES, X.instance(t))
define_function(:appendHashTable, (t, k, v) -> (rows_of(t)[X.rawptr(k)]=X.rawptr(v); true))
define_function(:getMemberHashTable, (t, k) -> get(rows_of(t), X.rawptr(k), nothing))
define_function(:appendChain, (c, v) -> (c.size=int(X.valInt(c.size) + 1); true))
define_function(:isName, o -> X.isObject(o) && X.onFlag(o, X.F_ISNAME))
define_function(:equalName, (a, b) -> a == b)
define_function(:CtoString, s -> bare(X.StringObj, Other_))
define_function(:initialiseProgramObject, o -> true)
define_function(
    :newObject, function (class, args...)
        if class == Node_
            n = bare(X.EventNodeObj, Node_; parent=X.NIL, sons=X.NIL)
            X.initialiseEventNode(n, args...)
            return n
        end
        length(args) == 2 && return point(X.valInt.(args)...)
        return bare(X.Chain, Other_; size=int(0))
    end
)
define_function(:globalObject, function (name, class)
    t = bare(X.EventTreeObj, Tree_)
    X.initialiseEventTree(t, X.DEFAULT)
    return t
end)
const SEND = Ref{Any}((args...) -> true)
replace_function(:sendPCE, function (o, name, args...)
    name == X.NAME_root && return X.rootEventTree(o, args[1])
    name == X.NAME_son && return X.sonEventNode(o, args[1])
    return SEND[](o, name, args...)
end)
replace_function(:errorPce, false)
define_function(:Cprintf, (args...) -> nothing)
define_function(:pp, o -> "")
# every NAME_* is a name: the flag initialiseName sets
for n in names(X; all=true)
    startswith(String(n), "NAME_") && (X.instance(getfield(X, n)).flags |= X.F_ISNAME)
end

const mouse = bare(X.InputDevice, Other_; kind=X.NAME_mouse)
const pen = bare(X.InputDevice, Other_; kind=X.NAME_pen)
const board = bare(X.InputDevice, Other_; kind=X.NAME_keyboard)
X.GD.DEVICE_mouse = mouse
X.GD.DEVICE_keyboard = board

const PARENT = Ref{Any}(X.NIL)                               # @event
define_function(:getValueVar, v -> PARENT[])
define_function(:assignVar, (v, value, scope) -> (PARENT[]=X.rawptr(value); true))
define_function(:popVarEnvironment, () -> nothing)
define_function(:mclock, () -> 0)
define_function(:getFrameWindow, (w, create) -> X.PceWindow(w).frame)       # event.c:851 hands it ev->window, an Any
define_function(:getWindowGraphical, function (g)
    while !X.instanceOfObject(g, Window_)
        g = X.Graphical(g).device
        X.isNil(g) && return nothing
    end
    return X.PceWindow(g)
end)
define_function(:getFrameGraphical, g -> X.getWindowGraphical(g).frame)
define_function(:offset_windows, (a, b, x, y) -> (x[]=1; y[]=2; nothing))
define_function(:offset_window, (w, x, y) -> (x[]=10; y[]=20; nothing))
define_function(:offsetDeviceGraphical, (g, x, y) -> (x[]=100; y[]=200; true))
define_function(:hasTransformInDeviceChain, d -> false)
define_function(:deviceChainHasTransform, d -> false)
define_function(:setPoint, (p, x, y) -> (p.x=x; p.y=y; true))
define_function(:isqrtPCE, isqrt)
define_function(:addCodeReference, o -> nothing)
define_function(:delCodeReference, o -> nothing)
define_function(:hasSendMethodObject, (o, name) -> true)
define_function(:getSendMethodClass, (class, name) -> nothing)
replace_function(:qadSendv)
replace_function(:focusWindow)

const frame = bare(X.FrameObj, Frame_)
const window = bare(
    X.PceWindow, Window_; frame=frame, focus=X.NIL, device=X.NIL, subpixel_events=X.OFF,
    fixed_graphicals=X.NIL
)
function event(id; x=int(0), y=int(0), buttons=int(0), time=X.DEFAULT, device=mouse)
    e = bare(X.EventObj, Event_; position=X.NIL)
    X.initialiseEvent(e, id, window, x, y, buttons, time, device) || error("no event")
    return e
end

@testset "the tree of events" begin
    X.init_event_tree()
    t = X.GD.EventTree
    @test length(rows_of(t.table)) == 1 + length(X.initial_tree) == 130
    seen = Any[X.NAME_any]                                     # every parent stands before its sons
    for np in X.initial_tree
        @test any(==(np.parent), seen)
        push!(seen, np.son)
    end
    is(id, super) = X.isAEvent(bare(X.EventObj, Event_; id=id, buttons=int(0)), super)
    @test is(X.NAME_msLeftDown, X.NAME_msLeftDown) && is(X.NAME_msLeftDown, X.NAME_msLeft)
    @test is(X.NAME_msLeftDown, X.NAME_mouse) && is(X.NAME_msLeftDown, X.NAME_any)
    @test !is(X.NAME_msLeft, X.NAME_msLeftDown) && !is(X.NAME_msLeftDown, X.NAME_msRight)
    @test !is(X.NAME_msLeftDown, X.NAME_box)                   # not in the tree
    @test is(int(97), int(97)) && !is(int(97), int(98)) && !is(X.NAME_msLeft, int(97))
    @test is(int(97), X.NAME_printable) && is(int(97), X.NAME_keyboard)
    @test is(int(3), X.NAME_control) && is(int(127), X.NAME_control) &&
        !is(int(32), X.NAME_control)
    @test X.isAEvent(
        bare(X.EventObj, Event_; id=int(97), buttons=int(X.BUTTON_meta)), X.NAME_meta
    )
    @test !is(X.NAME_keyUp, X.NAME_keyboard)
    @test X.eventName(X.NAME_wheel) && !X.eventName(X.NAME_box)

    calls()
    @test !X.rootEventTree(t, t.root) && last(calls())[3] == X.NAME_alreadyHasRoot
    left = X.getNodeEventTree(t, X.NAME_msLeft)
    @test X.getTreeEventNode(left) == t
    @test !X.sonEventNode(t.root, left) && last(calls())[3] == X.NAME_alreadyHasParent
    n = bare(X.EventNodeObj, Node_; parent=X.NIL, sons=X.NIL)
    @test !X.initialiseEventNode(n, X.NAME_circle, X.NAME_box, X.DEFAULT)
    @test last(calls())[3:4] == (X.NAME_noEvent, X.NAME_box)
    @test X.initialiseEventNode(n, X.NAME_circle, X.NAME_msLeft, X.DEFAULT)      # a parent by name
    @test n.parent == left && X.eventName(X.NAME_circle) && X.isNil(n.summary)
end

@testset "defaults come from the state of the device" begin
    e = event(X.NAME_locMove; x=int(7), y=int(8), time=int(50))
    @test e.frame == frame && e.receiver == window && e.time == 50
    f = event(X.NAME_locMove; x=X.DEFAULT, y=X.DEFAULT, buttons=X.DEFAULT)
    @test (f.x, f.y, f.time) == (int(7), int(8), UInt(50))
    # the pen has its own state; the keyboard uses that of the last pointer
    event(X.NAME_locMove; x=int(1), y=int(1), device=pen)
    @test X.lastPointerDevice() == pen && X.pointerState(mouse).x == int(7)
    k = event(int(97); x=X.DEFAULT, y=X.DEFAULT, device=X.DEFAULT)
    @test k.device == board && k.x == int(1) &&
        X.pointerState(board) === X.pointerState(pen)
    PARENT[] = X.rawptr(e)
    q = event(int(97); x=X.DEFAULT, device=X.DEFAULT)
    @test q.device == mouse && q.x == int(7)                   # those of @event
    PARENT[] = X.NIL
    @test X.pointerState(pen).window == window
    X.unlinkedWindowEvent(window)
    @test X.isNil(X.pointerState(pen).window) && X.isNil(X.pointerState(mouse).window)
    X.S_event.last_pointer = pen
    X.freePointerStateDevice(pen)
    @test pen.pointer === nothing && X.lastPointerDevice() == mouse
    @test X.S_event.pointer_states === mouse.pointer && mouse.pointer.next === nothing
end

@testset "multiclick" begin
    LEFT, SHIFT = X.BUTTON_ms_left, X.BUTTON_ms_left | X.BUTTON_shift
    click(time, x=0; buttons=LEFT) = X.getMulticlickEvent(
        event(X.NAME_msLeftDown; x=int(x), time=int(time), buttons=int(buttons))
    )
    @test click(1000) == X.NAME_single
    @test click(1399) == X.NAME_double && click(1400) == X.NAME_triple
    @test click(1401) == X.NAME_single                         # the fourth starts again
    @test click(1801) == X.NAME_single                         # 400 milliseconds are too long
    @test click(1802, 4) == X.NAME_double && click(1803, 9) == X.NAME_single
    @test click(1804, 9; buttons=SHIFT) == X.NAME_single       # with another modifier
    @test click(1700, 9; buttons=SHIFT) == X.NAME_single       # before the last one
    @test click(1701, 9; buttons=SHIFT) == X.NAME_double
    up = event(X.NAME_msLeftUp; x=int(9), time=int(1702))      # the release has the count of the press
    @test X.getMulticlickEvent(up) == X.NAME_double
    @test X.getClickTimeEvent(up) == int(1) && X.getClickDisplacementEvent(up) == int(0)
    # the window system counts: a double click after a double one is the third
    d = X.CLICK_TYPE_double | X.BUTTON_ms_left
    @test click(9000) == X.NAME_single
    @test click(9900, 50; buttons=d) == X.NAME_double &&
        click(9901, 50; buttons=d) == X.NAME_triple
    @test click(9902, 50; buttons=d) == X.NAME_single
    @test X.getMulticlickEvent(event(X.NAME_locMove)) === nothing
end

@testset "buttons and modifiers" begin
    e = event(X.NAME_msRightDown; buttons=int(X.BUTTON_ms_right | X.BUTTON_shift))
    @test X.isDownEvent(e) && !X.isUpEvent(e) && X.isPopupEvent(e) && !X.isDragEvent(e)
    @test X.getButtonEvent(e) == X.NAME_right && !X.allButtonsUpEvent(e)
    move = event(X.NAME_locMove)
    @test X.isDragEvent(event(X.NAME_msButton5Drag)) && X.allButtonsUpEvent(move)
    calls()
    @test X.getButtonEvent(move) === nothing && last(calls())[3] == X.NAME_noButtonEvent
    function has(field, value)
        m = bare(
            X.Modifier,
            Other_;
            shift=X.DEFAULT,
            control=X.DEFAULT,
            meta=X.DEFAULT,
            gui=X.DEFAULT
        )
        setproperty!(m, field, value)
        return X.hasModifierEvent(e, m)
    end
    @test has(:shift, X.DEFAULT) && has(:shift, X.NAME_down) && !has(:shift, X.NAME_up)
    for m in (:control, :meta, :gui)
        @test has(m, X.NAME_up) && !has(m, X.NAME_down)
    end
end

@testset "position" begin
    function at(e, o, area=X.OFF)
        x, y = Ref{X.PceInt}(nothing), Ref{X.PceInt}(nothing)
        return X.get_xy_event(e, o, area, x, y) ? (X.valNum(x[]), X.valNum(y[])) : nothing
    end
    e = event(X.NAME_locMove; x=X.toNum(500.75), y=X.toNum(600.75))
    @test at(e, window, X.ON) == (499.0, 598.0)                # whole pixels, less the offset of the windows
    @test at(e, window) == (489.0, 578.0)                      # less the scroll offset
    g = bare(X.Graphical, Graphical_; device=window, area=area(3, 4, 5, 6))
    @test at(e, g) == (489.0 - 103, 578.0 - 204)
    d = bare(X.Device, Device_; device=window, area=area(30, 40, 5, 6), offset=point(1, 1))
    # the area is that of the device asked for, not of the receiver (event.c:906 of 11.0.4, d303d8666)
    in_d = at(e, d)
    @test at(e, d, X.ON) == in_d .- (29.0, 39.0)
    # a device of the fixed layer is not scrolled (event.c:740 of 11.0.4, 9f4ccff04)
    window.fixed_graphicals = chain(d)
    @test at(e, d) == in_d .+ (10.0, 20.0)
    window.fixed_graphicals = X.NIL
    @test at(e, d) == (489.0 - 101, 578.0 - 201)
    e.receiver = d
    @test at(e, d, X.ON) == (388.0 - 29, 377.0 - 39)           # and then to its area
    window.subpixel_events = X.ON
    @test at(e, window, X.ON) == (499.75, 598.75) && at(e, g) == (386.75, 374.75)
    window.subpixel_events = X.OFF
    e.window = X.NIL
    @test at(e, g) == (500.75, 600.75)                         # no window: as it is
    e.window = window
    e.frame = bare(X.FrameObj, Frame_)
    @test at(e, window) === nothing                            # another frame
    e = event(X.NAME_locMove; x=int(500), y=int(600))
    @test X.getXEvent(e, window) == int(489) && X.getYEvent(e, window) == int(578)
    p = X.getPositionEvent(e, window)
    @test (X.valInt(p.x), X.valInt(p.y)) == (489, 578)
    @test X.getAreaPositionEvent(e, window) == p               # one point for each event
    @test (X.valInt(p.x), X.valInt(p.y)) == (499, 598)
    @test X.getDistanceEvent(e, event(X.NAME_locMove; x=int(503), y=int(604))) == int(5)
end

# the frame of the event is not the one of its window: the place of the other window in it counts (event.c:855-867)
define_function(
    :ws_window_frame_position, (w, fr, x, y) -> (x[]=10.5; y[]=10.25; true)
)

@testset "position in another window of the frame" begin
    e = event(X.NAME_locMove; x=int(10), y=int(20))
    e.window = bare(X.PceWindow, Window_; frame=bare(X.FrameObj, Frame_), device=X.NIL)
    x, y = Ref{X.PceInt}(nothing), Ref{X.PceInt}(nothing)
    @test X.get_xy_event(e, window, X.OFF, x, y)
    @test x[] == int(0) && y[] == int(9)                       # -0.5 is 0 as an int, not -0.0
end

@testset "the wheel" begin
    function turn(rotation, id=X.NAME_wheel; buttons=0)
        e = event(id; buttons=int(buttons))
        e.rotation = rotation
        return e
    end
    steps(notches, rec=X.ONE) = X.wheelStepsEvent(turn(X.toNum(15 * notches)), rec, 1 / 3)
    @test steps(2.0) == 2.0 && X.S_event.residue == 0.0        # whole notches: as they are
    @test steps(0.25) == 0.0 && steps(0.25) ≈ 1 / 3 && X.S_event.residue ≈ 1 / 6
    @test steps(0.25, X.TWO) == 0.0 && X.S_event.residue ≈ 0.25          # another receiver
    @test steps(-0.5, X.TWO) ≈ -1 / 3                          # another direction starts anew
    function said(e)
        calls()
        verdict = X.mapWheelMouseEvent(e, X.DEFAULT)
        return (verdict, [s[3:end] for s in calls() if s[1] == :sendPCE])
    end
    line(sel, dir, n) = (true, [(sel, dir, X.NAME_line, int(n))])
    @test said(turn(int(15))) == line(X.NAME_scrollVertical, X.NAME_backwards, 3)
    @test said(turn(int(-30))) == line(X.NAME_scrollVertical, X.NAME_forwards, 6)
    @test said(turn(int(15); buttons=X.BUTTON_control)) ==
        (true, [(X.NAME_scrollVertical, X.NAME_backwards, X.NAME_page, int(900))])
    @test said(turn(int(15); buttons=X.BUTTON_shift)) ==
        line(X.NAME_scrollHorizontal, X.NAME_backwards, 3)
    # to the right
    @test said(turn(int(15), X.NAME_horizontalWheel)) ==
        line(X.NAME_scrollHorizontal, X.NAME_forwards, 3)
    SEND[] = (o, sel, args...) -> sel != X.NAME_scrollHorizontal
    @test last(said(turn(int(15); buttons=X.BUTTON_shift))[2]) ==
        (X.NAME_scrollVertical, X.NAME_backwards, X.NAME_line, X.ONE)
    @test !X.mapWheelMouseEventAs(turn(int(15)), X.DEFAULT, true)
    @test said(turn(X.NIL)) == (false, []) &&
        said(turn(int(15), X.NAME_locMove)) == (false, [])
end

@testset "post" begin
    g = bare(X.Graphical, Graphical_; device=window)
    e = event(X.NAME_msLeftDown; buttons=int(X.BUTTON_ms_left))
    calls()
    @test X.postEvent(e, g, X.DEFAULT) && e.receiver == window
    seen = calls()
    @test seen[1][1:4] == (:qadSendv, g, X.NAME_event, 1)
    # the graphical that takes the press gets the focus
    @test seen[2] == (:focusWindow, window, g, X.NIL, X.DEFAULT, X.NAME_left)
    window.focus = g
    r = bare(X.Recogniser, Other_)
    @test X.postEvent(e, g, r)
    @test only(calls())[1:3] == (:qadSendv, r, X.NAME_event)
    PARENT[] = X.NIL
end
