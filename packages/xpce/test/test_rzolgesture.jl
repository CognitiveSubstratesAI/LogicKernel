# ORIGINAL: evt/rzolgesture.c: an outline is resized by a gesture of its own. Expected values are worked out from the C.
include("bare_events.jl")

const Resize_ = bareclass(40, 41)
X.GD.ClassResizeGesture = Resize_

@testset "resize the outline" begin
    g = gesture(X.ResizeOutlineGesture)
    box = bare(X.Box, Box_; area=area(1, 2, 3, 4))
    inner = gesture(X.ResizeGesture)
    CLASSVAR[X.rawptr(X.NAME_texture)] = X.NAME_dotted
    NEW[] = (class, args...) -> if class == Box_
        box
    elseif class == Resize_
        inner
    else
        size_(0, 0)
    end
    calls()
    @test X.initialiseResizeOutlineGesture(g, X.NAME_middle, X.DEFAULT)
    @test g.outline == box && g.outline_gesture == inner && g.h_mode == X.NAME_keep
    seen = calls()
    @test last(seen) == (:sendPCE, box, X.NAME_texture, X.NAME_dotted)
    @test seen[end - 1] == (:newObject, Resize_, X.NAME_middle, g.modifier)

    ev = event(X.NAME_msLeftDown)
    @test X.initiateResizeOutlineGesture(g, ev)
    @test calls() == [
        (:sendPCE, box, X.NAME_area, receiver.area),
        (:sendPCE, device, X.NAME_display, box),
        (:postEvent, ev, box, inner)
    ]
    @test !X.initiateResizeOutlineGesture(g, event(X.NAME_msLeftDown; on=point(1, 2))) &&
        isempty(calls())
    @test X.dragResizeOutlineGesture(g, ev) && calls() == [(:postEvent, ev, box, inner)]
    @test X.terminateResizeOutlineGesture(g, ev)
    @test calls() == [
        (:postEvent, ev, box, inner),
        (:sendPCE, receiver, X.NAME_doSet, int(1), int(2), int(3), int(4)),
        (:sendPCE, box, X.NAME_device, X.NIL)
    ]
    # the limits are those of the inner gesture
    small, large = size_(5, 5), size_(50, 50)
    g.min_size = g.max_size = X.NIL
    @test X.minSizeResizeOulineGesture(g, small) && X.maxSizeResizeOulineGesture(g, large)
    @test inner.min_size == small && inner.max_size == large && X.isNil(g.min_size) &&
        X.isNil(g.max_size)
end
