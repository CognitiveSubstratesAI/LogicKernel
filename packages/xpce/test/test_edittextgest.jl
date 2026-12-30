# ORIGINAL: evt/edittextgest.c: caret and selection follow the pointer, keys go to the text. Expected values are worked out
# from the C.
include("bare_events.jl")

const Text_ = bareclass(28, 29)
X.GD.ClassText = Text_
const WINDOW = Ref{Any}(window)
define_function(:getWindowGraphical, gr -> WINDOW[])
const text = bare(X.TextObj, Text_; device=device, selection=X.NIL)
edit(; slots...) = gesture(
    X.EditTextGesture; selection_origin=int(9), activate=X.OFF,
    max_drag_distance=int(5), slots...
)

@testset "events" begin
    g = edit(; activate=X.ON)
    @test X.initialiseEditTextGesture(g, X.NAME_middle, X.DEFAULT) &&
        g.button == X.NAME_middle
    @test g.selection_origin == X.ZERO && g.activate == X.OFF
    a = event(int(97); on=text)
    calls()
    GET[] = (o, name) -> X.OFF
    @test !X.eventEditTextGesture(g, a) && isempty(calls())
    GET[] = (o, name) -> X.ON
    @test X.eventEditTextGesture(g, a) && said() == [(text, X.NAME_typed, a)]
    @test X.eventEditTextGesture(g, event(X.NAME_obtainKeyboardFocus; on=text))
    @test X.eventEditTextGesture(g, event(X.NAME_releaseKeyboardFocus; on=text))
    @test said() == [(text, X.NAME_showCaret, X.ON), (text, X.NAME_showCaret, X.OFF)]
    @test X.eventEditTextGesture(g, event(X.NAME_msMiddleDown; on=text))        # as any gesture
    @test [s[2] for s in said()] == [X.NAME_verify, X.NAME_initiate, X.NAME_focus]
end

@testset "press, drag, release" begin
    g = edit()
    ev = event(X.NAME_msLeftDown; on=text)
    GET[] = (o, name, pos) -> int(4)
    calls()
    CLICK[] = X.NAME_double
    @test !X.initiateEditTextGesture(g, ev) && isempty(calls())
    CLICK[] = X.NAME_single
    @test X.initiateEditTextGesture(g, ev) && g.selection_origin == int(4) &&
        g.activate == X.ON
    @test said() == [(text, X.NAME_caret, int(4)), (text, X.NAME_selection, X.NIL)]
    GET[] = (o, name, pos) -> int(6)
    DISTANCE[] = 5
    @test X.dragEditTextGesture(g, ev) && g.activate == X.ON
    @test said() == [(text, X.NAME_selection, int(4), int(6)), (text, X.NAME_caret, int(6))]
    DISTANCE[] = 6
    GET[] = (o, name, pos) -> nothing
    @test !X.dragEditTextGesture(g, ev) && g.activate == X.OFF && isempty(calls())
    @test !X.initiateEditTextGesture(g, ev) && isempty(calls())

    @test X.terminateEditTextGesture(g, ev) && isempty(calls())
    text.selection = int(1)
    g.activate = X.ON
    @test X.terminateEditTextGesture(g, ev)
    @test said() == [(text, X.NAME_copy), (window, X.NAME_keyboardFocus, text)]
    WINDOW[] = nothing
    @test X.terminateEditTextGesture(g, ev) && said() == [(text, X.NAME_copy)]
end
