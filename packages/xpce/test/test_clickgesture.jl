# ORIGINAL: evt/clickgesture.c: which click counts, when the pointer has moved too far, and what is executed. Expected
# values are worked out from the C.
include("bare_events.jl")

const APART = Ref(0)                                         # from the press to the release
define_function(:getDistancePoint, (p, q) -> int(APART[]))
define_function(:getDisplayGraphical, w -> bare(X.DisplayObj, Other_))
replace_function(:busyCursorDisplay)
replace_function(:cancelGesture)

const code = bare(X.Code, Other_)
click_gesture(; slots...) = gesture(
    X.ClickGesture; multiclick=X.DEFAULT, down_position=point(0, 0),
    execute_message=X.NIL,
    preview_message=X.NIL, cancel_message=X.NIL, max_drag_distance=int(5), slots...
)

@testset "initialise" begin
    g = click_gesture()
    NEW[] = (class, args...) -> point(0, 0)
    @test X.initialiseClickGesture(
        g, X.NAME_right, X.DEFAULT, X.NAME_double, X.DEFAULT, code, X.DEFAULT
    )
    @test g.button == X.NAME_right && g.multiclick == X.NAME_double
    @test X.isNil(g.execute_message) && g.preview_message == code &&
        X.isNil(g.cancel_message)
end

@testset "verify" begin
    g = click_gesture()
    ev = event(X.NAME_msLeftDown)
    AT[] = (3, 4)
    @test X.verifyClickGesture(g, ev) && xy(g.down_position) == (3, 4)
    g.multiclick = X.NAME_double
    @test !X.verifyClickGesture(g, ev)
    CLICK[] = X.NAME_double
    @test X.verifyClickGesture(g, ev)
end

@testset "drag" begin
    g = click_gesture()
    ev = event(X.NAME_msLeftDrag)
    calls()
    DISTANCE[] = 5
    @test X.dragClickGesture(g, ev) && isempty(calls())
    DISTANCE[] = 6
    @test X.dragClickGesture(g, ev) && said() == [(g, X.NAME_cancel, ev)]
    g.max_drag_distance = X.NIL
    @test X.dragClickGesture(g, ev) && isempty(calls())
    ev.window = X.NIL
    g.max_drag_distance = int(5)
    @test X.dragClickGesture(g, ev) && isempty(calls())
end

@testset "messages" begin
    g = click_gesture()
    ev = event(X.NAME_msLeftUp)
    calls()
    @test X.initiateClickGesture(g, ev) && isempty(calls())
    g.preview_message = code
    @test X.initiateClickGesture(g, ev) &&
        calls() == [(:forwardReceiverCode, code, X.TWO, ev)]
    @test X.cancelClickGesture(g, ev) && calls() == [(:cancelGesture, g, ev)]
    g.cancel_message = code
    @test X.cancelClickGesture(g, ev) &&
        first.(calls()) == [:forwardReceiverCode, :cancelGesture]

    CLICK[] = X.NAME_single
    @test X.terminateClickGesture(g, ev) && isempty(calls())   # nothing to execute
    g.execute_message = code
    @test X.terminateClickGesture(g, ev) &&
        calls() == [(:forwardReceiverCode, code, X.TWO, ev)]
    CLICK[] = X.NAME_double                                    # the display is busy during a double click
    @test X.terminateClickGesture(g, ev)
    seen = calls()
    @test first.(seen) == [:busyCursorDisplay, :forwardReceiverCode, :busyCursorDisplay]
    @test seen[1][3:4] == (X.DEFAULT, X.DEFAULT) && seen[3][3:4] == (X.NIL, X.DEFAULT)

    INSIDE[] = false                                           # released outside: near the press will do
    APART[] = 4
    @test X.terminateClickGesture(g, ev) && length(calls()) == 3
    APART[] = 5
    @test X.terminateClickGesture(g, ev) && calls() == [(:sendPCE, g, X.NAME_cancel, ev)]
    APART[] = 0
    g.max_drag_distance = X.NIL                                # counts as 0
    @test X.terminateClickGesture(g, ev) && calls() == [(:sendPCE, g, X.NAME_cancel, ev)]
end
