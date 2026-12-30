# ORIGINAL: evt/handler.c, evt/handlergroup.c and evt/recogniser.c: which handler takes an event. Expected values are
# worked out from the C.
include("bare_records.jl")

const INSIDE = Ref(true)
const TAKES = Any[]                                          # the recognisers that take the event
define_function(:isAEvent, (ev, id) -> ev.id == id)
define_function(:getMasterEvent, ev -> X.ONE)
define_function(:getAreaPositionEvent, (ev, gr) -> point(1, 2))
define_function(:insideRegion, (r, a, p) -> INSIDE[])
define_function(:newObject, (class, args...) -> chain())
define_function(:getSizeChain, c -> c.size)
X.GD.ClassChain = Other_
replace_function(:forwardReceiverCodev)
replace_function(:appendChain)
replace_function(:deleteChain)
replace_function(:qadSendv, (r, args...) -> any(==(X.rawptr(r)), TAKES))

const ev = bare(
    X.EventObj,
    Other_;
    id=X.NAME_wheel,
    receiver=bare(X.Graphical, Other_; area=area(0, 0, 1, 1))
)

@testset "handler" begin
    h = bare(X.Handler, Other_)
    msg = bare(X.Message, Other_)
    @test X.initialiseHandler(h, X.NAME_wheel, msg, X.DEFAULT) && h.active == X.ON
    @test X.eventHandler(h, ev) &&
        calls() == [(:forwardReceiverCodev, msg, X.ONE, 1, X.PceAny[X.rawptr(ev)])]
    h.message = X.NIL
    @test X.eventHandler(h, ev) && isempty(calls())            # taken without a message
    h.region = bare(X.RegionObj, Other_)
    @test X.eventHandler(h, ev)
    INSIDE[] = false
    @test !X.eventHandler(h, ev)
    h.region = X.DEFAULT
    h.event = X.NAME_locMove
    @test !X.eventHandler(h, ev)
end

@testset "handler group" begin
    a, b, c = ntuple(_ -> bare(X.Recogniser, Other_), 3)
    g = bare(X.HandlerGroup, Other_)
    @test X.initialiseHandlerGroupv(g, 2, X.PceAny[X.rawptr(a), X.rawptr(b), X.rawptr(c)])
    @test [s[3] for s in calls()] == [a, b] && g.active == X.ON
    g.members = chain(a, b, c)
    @test X.getArityHandlerGroup(g) == int(3)
    @test !X.eventHandlerGroup(g, ev) && length(calls()) == 3
    push!(TAKES, X.rawptr(b))
    @test X.eventHandlerGroup(g, ev) && [s[2] for s in calls()] == [a, b]       # the first that takes it
    g.active = X.OFF
    @test !X.eventHandlerGroup(g, ev) && isempty(calls())
end

@testset "recogniser" begin
    r = bare(X.Recogniser, Other_)
    @test X.initialiseRecogniser(r) && r.active == X.ON && !X.eventRecogniser(r, ev)
end
