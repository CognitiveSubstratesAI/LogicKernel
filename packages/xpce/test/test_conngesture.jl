# ORIGINAL: evt/conngesture.c: the line to the pointer, the marks at the handles, and the connection. Expected values are
# worked out from the C.
include("bare_events.jl")

const HANDLES = Ref{Any}((args...) -> nothing)
define_function(:getHandlesGraphical, (args...) -> HANDLES[](args...))
handle(name) = bare(X.Handle, Other_; name=name)
define_function(
    :getHandleGraphical, (gr, name) -> name == X.NAME_left ? handle(name) : nothing
)
const PLACE = Ref{Any}(point(5, 6))
define_function(:getHandlePositionGraphical, (gr, name, dev) -> PLACE[])
define_function(:getHeadChain, c -> c.head.value)
define_function(:nameGraphical, (gr, name) -> (X.Graphical(gr).name=name; true))
define_function(:doneObject, o -> nothing)
replace_function(:DeviceGraphical)
replace_function(:slotObject)
replace_function(:centerGraphical)
replace_function(:appendChain)
replace_function(:getPointedObjectsDevice, nothing)

X.GD.ClassLine = X.GD.ClassLink = X.GD.ClassBitmap = Other_
const link = bare(
    X.Link, Other_; line=bare(X.Line, Other_), from=X.NAME_top, to=X.NAME_bottom
)
const other = bare(X.Graphical, Graphical_; device=device)
badge(name) = bare(X.BitmapObj, Graphical_; name=name)
connect(; slots...) = gesture(
    X.ConnectGesture; line=bare(X.Line, Graphical_), link=link, device=X.NIL, to=X.NIL,
    mark=X.NIL,
    from_handle=X.DEFAULT, to_handle=X.DEFAULT, from_indicators=chain(),
    to_indicators=chain(), slots...
)

@testset "initialise and verify" begin
    g = connect(; link=X.NIL, from_handle=X.NIL)
    @test !X.verifyConnectGesture(g, event(X.NAME_msLeftDown))                  # no link
    CLASSVAR[X.rawptr(X.NAME_mark)] = X.rawptr(badge(X.NAME_mark))
    NEW[] = (class, args...) -> chain()
    @test X.initialiseConnectGesture(g, X.DEFAULT, X.DEFAULT, link)
    @test g.link == link && g.from_handle == X.DEFAULT &&
        g.mark == CLASSVAR[X.rawptr(X.NAME_mark)]
    @test g.from_indicators != g.to_indicators
    @test X.verifyConnectGesture(g, event(X.NAME_msLeftDown)) && g.device == device
    g.device = window
    @test X.verifyConnectGesture(g, event(X.NAME_msLeftDown)) && g.device == window             # kept
    @test !X.verifyConnectGesture(g, event(X.NAME_msLeftDown; on=point(1, 2)))
end

@testset "from press to release" begin
    g = connect(;
        to_indicators=chain(badge(X.NAME_used)), from_indicators=chain(badge(X.NAME_used))
    )
    ev = event(X.NAME_msLeftDown)
    AT[] = (7, 8)
    calls()
    @test X.initiateConnectGesture(g, ev)
    @test said() == [
        (g.line, X.NAME_copy, link.line), (g.line, X.NAME_texture, X.NAME_dotted),
        (g.line, X.NAME_points, int(7), int(8), int(7), int(8)),
        (device, X.NAME_display, g.line),
        (
            g,
            X.NAME_indicate,
            receiver,
            ev,
            X.NAME_top,
            g.from_indicators,
            X.NAME_fromHandle
        )
    ]

    # the first below the pointer that is not the start and has a handle
    bald = bare(X.Graphical, Graphical_; device=device)
    GET[] = (o, name, args...) -> chain(receiver, bald, other; class=Chain_)
    HANDLES[] = (gr, pos, kind, distance) -> gr == bald ? nothing : chain(handle(kind))
    @test X.dragConnectGesture(g, ev) && g.to == other
    seen = calls()
    @test length(seen) == 2 && seen[1][2:3] == (g.line, X.NAME_end) &&
        xy(seen[1][4]) == (7, 8)
    @test seen[2] == (
        :sendPCE,
        g,
        X.NAME_indicate,
        other,
        ev,
        X.NAME_bottom,
        g.to_indicators,
        X.NAME_toHandle
    )

    g.to_handle = X.NAME_right
    @test X.terminateConnectGesture(g, ev)
    seen = calls()
    @test seen[2:4] == [
        (:DeviceGraphical, g.line, X.NIL),
        (:DeviceGraphical, g.to_indicators.head.value, X.NIL),
        (:DeviceGraphical, g.from_indicators.head.value, X.NIL)
    ]
    @test only(seen[5:end]) ==
        (:sendPCE, g, X.NAME_connect, receiver, other, link, X.DEFAULT, X.NAME_right)
    @test X.isNil(g.to) && X.isNil(g.device) && g.to_handle == X.DEFAULT

    g.to, g.device = other, device
    GET[] = (o, name, args...) -> nothing
    @test X.dragConnectGesture(g, ev) && X.isNil(g.to)         # nothing below the pointer
    @test last(calls()) == (:DeviceGraphical, g.to_indicators.head.value, X.NIL)
    @test X.terminateConnectGesture(g, ev) && !any(s -> s[2] == X.NAME_connect, said())
    @test X.isNil(g.device)
    @test X.connectConnectGesture(g, receiver, other, link, X.NAME_left, X.NAME_right)
    @test said() == [(receiver, X.NAME_connect, other, link, X.NAME_left, X.NAME_right)]
end

@testset "indicate" begin
    a, b = badge(X.NAME_used), badge(X.NAME_used)
    ch = chain(a, b)
    g = connect(; device=device, from_indicators=ch)
    ev = event(X.NAME_msLeftDown)
    SEND[] = (args...) -> (a.name=X.NAME_used; true)         # as ->indicate_handle does
    HANDLES[] =
        (gr, pos, kind, distance) ->
            if distance == int(10)
                chain(handle(X.NAME_top))
            else
                chain(handle(X.NAME_top), handle(X.NAME_left))
            end
    go(c=ch) = (
        calls();
        X.indicateConnectGesture(g, receiver, ev, X.NAME_top, c, X.NAME_fromHandle)
    )
    say(name, c=ch) = (:sendPCE, g, X.NAME_indicateHandle, receiver, name, c)
    drop(o) = (:DeviceGraphical, o, X.NIL)
    @test go() &&
        calls() ==
          [say(X.NAME_top), (:slotObject, g, X.NAME_fromHandle, X.NAME_top), drop(b)]
    HANDLES[] =
        (gr, pos, kind, distance) ->
            distance == int(10) ? nothing : chain(handle(X.NAME_top), handle(X.NAME_left))
    @test go()                                               # none is near: all of them
    @test calls() ==
        [
        say(X.NAME_top),
        say(X.NAME_left),
        (:slotObject, g, X.NAME_fromHandle, X.DEFAULT),
        drop(b)
    ]
    g.from_handle = X.NAME_left                                # the handle is given
    @test go() && calls() == [say(X.NAME_left), drop(b)]
    g.from_handle = X.NAME_right                               # ... but this graphical has no such handle
    @test go() && length(calls()) == 4
    HANDLES[] = (args...) -> nothing
    @test go() && calls() == [drop(a), drop(b)]
    SEND[] = (args...) -> true
end

@testset "a mark" begin
    a, b = badge(X.NAME_used), badge(X.NAME_unused)
    ch = chain(a, b)
    g = connect(; device=device, mark=badge(X.NAME_mark))
    new = badge(X.NIL)
    NEW[] = (class, args...) -> new
    go() = (calls(); X.indicateHandleConnectGesture(g, receiver, X.NAME_top, ch))
    @test go() && b.name == X.NAME_used                      # one that is free is used again
    @test calls() == [(:centerGraphical, b, PLACE[]), (:sendPCE, device, X.NAME_display, b)]
    @test go() && new.name == X.NAME_used
    @test calls() == [
        (:newObject, X.GD.ClassBitmap, g.mark), (:centerGraphical, new, PLACE[]),
        (:sendPCE, device, X.NAME_display, new), (:appendChain, ch, new)
    ]
    PLACE[] = nothing
    @test !go() && isempty(calls())
end
