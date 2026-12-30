# ORIGINAL: evt/mvolgesture.c: only an outline follows the pointer until the release. Expected values are worked out from
# the C.
include("bare_events.jl")

const Move_ = bareclass(40, 41)
X.GD.ClassMoveGesture = Move_

@testset "move the outline" begin
    g = gesture(X.MoveOutlineGesture)
    box = bare(X.Box, Box_; area=area(1, 2, 3, 4))
    inner = gesture(X.MoveGesture)
    CLASSVAR[X.rawptr(X.NAME_texture)] = X.NAME_dotted
    NEW[] = (class, args...) -> if class == Box_
        box
    elseif class == Move_
        inner
    else
        point(0, 0)
    end
    calls()
    @test X.initialiseMoveOutlineGesture(g, X.NAME_middle, X.DEFAULT) && g.outline == box
    seen = calls()
    @test last(seen) == (:sendPCE, box, X.NAME_recogniser, inner)
    @test seen[end - 1] == (:newObject, Move_, X.NAME_middle, g.modifier)
    @test seen[end - 2] == (:sendPCE, box, X.NAME_texture, X.NAME_dotted)

    ev = event(X.NAME_msLeftDown)
    @test X.initiateMoveOutlineGesture(g, ev)
    @test calls() == [
        (:sendPCE, box, X.NAME_area, receiver.area),
        (:sendPCE, device, X.NAME_display, box),
        (:postEvent, ev, box, X.DEFAULT)
    ]
    @test !X.initiateMoveOutlineGesture(g, event(X.NAME_msLeftDown; on=point(1, 2))) &&
        isempty(calls())
    @test X.dragMoveOutlineGesture(g, ev) && calls() == [(:postEvent, ev, box, X.DEFAULT)]
    @test X.terminateMoveOutlineGesture(g, ev)
    @test said() == [
        (g, X.NAME_drag, ev), (receiver, X.NAME_doSet, int(1), int(2), int(3), int(4)),
        (box, X.NAME_device, X.NIL)
    ]
end
