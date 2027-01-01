# ORIGINAL: evt/movegesture.c: a graphical follows the pointer. Expected values are worked out from the C.
include("bare_events.jl")

@testset "move" begin
    g = gesture(X.MoveGesture; offset=point(9, 9))
    ev = event(X.NAME_msLeftDown)
    calls()
    NEW[] = (class, args...) -> point(X.valInt.(args)...)
    @test X.initialiseMoveGesture(g, X.NAME_middle, X.DEFAULT) && g.button == X.NAME_middle
    @test xy(g.offset) == (0, 0)
    @test X.verifyMoveGesture(g, ev)
    @test !X.verifyMoveGesture(
        g, event(X.NAME_msLeftDown; on=bare(X.Graphical, Graphical_; device=X.NIL))
    )
    @test !X.verifyMoveGesture(g, event(X.NAME_msLeftDown; on=point(1, 2)))

    AT[] = (3, 4)                                              # where the graphical was taken
    @test X.initiateMoveGesture(g, ev) && xy(g.offset) == (3, 4)
    asked = Any[]
    GET[] = (o, name) -> (push!(asked, (o, name)); X.rawptr(device))
    AT[] = (30, 50)
    calls()
    @test X.dragMoveGesture(g, ev) && asked == [(receiver, X.NAME_device)]
    @test said() == [(receiver, X.NAME_doSet, int(27), int(46))]
    AT[] = (2, 50)
    @test X.terminateMoveGesture(g, ev) &&
        said() == [(receiver, X.NAME_doSet, int(-1), int(46))]
end
