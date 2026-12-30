# ORIGINAL: what the tests of the gestures share: events that are what their name says, at the place the test gives, and
# the functions of other files that nearly every gesture calls. evt/event.c's predicates run as they are.
include("bare_records.jl")

const Graphical_ = bareclass(20, 30)
const Device_ = bareclass(21, 25)
const Window_ = bareclass(22, 23)
const Chain_ = bareclass(31, 32)
const Size_ = bareclass(33, 34)
const Box_ = bareclass(26, 27)
X.GD.ClassGraphical = Graphical_
X.GD.ClassDevice = Device_
X.GD.ClassWindow = Window_
X.GD.ClassChain = Chain_
X.GD.ClassSize = Size_
X.GD.ClassBox = Box_
X.GD.ClassPoint = Other_

# the parents of evt/event.c's tree, without its nodes
const SUPER = Dict{Any, Any}(
    X.rawptr(np.son) => X.rawptr(np.parent) for np in X.initial_tree
)
define_function(:isAEvent, function (ev, id)
    n = X.rawptr(ev.id)
    X.isInteger(n) && return id == X.NAME_keyboard
    while n !== nothing
        n == id && return true
        n = get(SUPER, n, nothing)
    end
    return false
end)
define_function(:isName, X.isObject)
define_function(:equalName, ==)
define_function(:getMasterEvent, ev -> X.TWO)

const AT = Ref((0, 0))                                       # the event, relative to what get_xy_event is asked for
define_function(
    :get_xy_event, (ev, o, area, x, y) -> (x[]=int(AT[][1]); y[]=int(AT[][2]); true)
)
define_function(:getPositionEvent, (ev, o) -> point(AT[]...))
define_function(:getAreaPositionEvent, (ev, o) -> point(AT[]...))
const CLICK = Ref{Any}(X.NAME_single)
define_function(:getMulticlickEvent, ev -> CLICK[])
const DISTANCE = Ref(0)                                      # from the event that has the focus
define_function(:getDistanceEvent, (a, b) -> int(DISTANCE[]))
const INSIDE = Ref(true)
define_function(:insideEvent, (ev, gr) -> INSIDE[])
define_function(:copyPoint, (p, q) -> (p.x=q.x; p.y=q.y; true))
define_function(:addCodeReference, o -> nothing)
define_function(:delCodeReference, o -> nothing)
const CLASSVAR = Dict{Any, Any}()                            # the class variables of the gesture
define_function(
    :getClassVariableValueObject, (o, name) -> get(CLASSVAR, X.rawptr(name), nothing)
)

const SEND = Ref{Any}((args...) -> true)
replace_function(:sendPCE, (args...) -> SEND[](args...))
const GET = Ref{Any}((args...) -> nothing)
define_function(:getPCE, (args...) -> GET[](args...))
const NEW = Ref{Any}((class, args...) -> bare(X.Graphical, class))
replace_function(:newObject, (args...) -> NEW[](args...))
replace_function(:obtainClassVariablesObject)
replace_function(:forwardReceiverCode)
replace_function(:postEvent)

"The calls of this function since the last question, without its name."
said(name=:sendPCE) = [s[2:end] for s in calls() if s[1] == name]
xy(p) = (X.valInt(p.x), X.valInt(p.y))

const window = bare(X.PceWindow, Window_; focus_event=X.NIL, current_event=X.NIL)
const device = bare(X.Device, Device_; device=window, area=area(0, 0, 500, 500))
const receiver = bare(X.Graphical, Graphical_; device=device, area=area(10, 20, 100, 40))
event(id; buttons=X.BUTTON_ms_left, x=0, y=0, on=receiver) = bare(
    X.EventObj, Other_;
    id=id, window=window, receiver=on, buttons=int(buttons), x=int(x), y=int(y)
)
"A gesture of type `T` as its class variables leave it."
gesture(T; slots...) = bare(
    T, Other_;
    active=X.ON, button=X.NAME_left, condition=X.NIL, status=X.NAME_inactive,
    cursor=X.DEFAULT,
    modifier=bare(
        X.Modifier,
        Other_;
        shift=X.DEFAULT,
        control=X.DEFAULT,
        meta=X.DEFAULT,
        gui=X.DEFAULT
    ),
    drag_scroll=X.NIL, drag_scroll_timer=X.NIL, drag_scroll_event=X.NIL, slots...
)
