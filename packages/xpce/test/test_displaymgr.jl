# ORIGINAL: test of packages/xpce/src/win/displaymgr.jl. The expected values are worked out from displaymgr.c.
include("booted_frames.jl")

"A manager of a display that is not primary and one that is."
function managed()
    dm = X.DisplayManager(new(:ClassDisplayManager))
    d1, d2 = a_display(800, 600; primary=X.OFF), a_display(400, 300; number=2)
    @test X.appendDisplayManager(dm, d1) && X.appendDisplayManager(dm, d2)
    return dm, d1, d2
end

@testset "the displays" begin                              # displaymgr.c getMemberDisplayManager to CurrentDisplay
    dm, d1, d2 = managed()
    @test X.isProtectedObj(dm) && X.isNil(dm.focus_message) &&
        values_of(dm.members) == [d1, d2]
    @test X.getMemberDisplayManager(dm, name("display_2")) == d2 ==
        X.getMemberDisplayManager(dm, int(2))
    @test X.getMemberDisplayManager(dm, int(3)) === nothing
    @test X.getPrimaryDisplayManager(dm) == d2 == X.getCurrentDisplayManager(dm)
    standin(:ws_last_display_from_event, () -> d1)
    @test X.getCurrentDisplayManager(dm) == d1
    d1.removed = X.ON
    @test X.getCurrentDisplayManager(dm) == d2
    standin(:ws_last_display_from_event, () -> nothing)
    d1.removed, d2.removed = X.OFF, X.ON
    @test X.getPrimaryDisplayManager(dm) == d1             # not primary, but there
    d1.removed = X.ON
    @test X.getPrimaryDisplayManager(dm) == d1             # the first
    @test X.CurrentDisplay(d2) == d2
    @test X.deleteDisplayManager(dm, d1) && values_of(dm.members) == [d2]
end

@testset "all displays" begin                              # displaymgr.c busyCursorDisplayManager to getAudioOutput...
    dm, d1, d2 = managed()
    fr = record(X.FrameObj, :ClassFrame)
    X.appendChain(d2.frames, fr)
    @test values_of(X.getFramesDisplayManager(dm)) == [fr] &&
        X.getContainsDisplayManager(dm) == dm.members
    note(:busyCursorDisplay, true)
    drawn()
    @test X.busyCursorDisplayManager(dm, X.NIL, X.ON)
    @test drawn() == [(:busyCursorDisplay, d, X.NIL, X.ON) for d in (d1, d2)]
    standin(:ws_events_queued_display, d -> X.DisplayObj(d) == d2)
    @test X.eventQueuedDisplayManager(dm)
    standin(:ws_events_queued_display, d -> false)
    @test !X.eventQueuedDisplayManager(dm)
    standin(:hasVisibleFramesDisplay, (d, keep) -> X.DisplayObj(d) == d2)
    @test X.hasVisibleFramesDisplayManager(dm, X.DEFAULT)
    X.setFlag(d2, X.F_FREEING)
    @test !X.hasVisibleFramesDisplayManager(dm, X.DEFAULT)
    standin(:ws_has_audio, () -> true)
    @test X.getAudioOutputDisplayManager(dm) == X.ON == dm.audio_output
    standin(:ws_has_audio, () -> false)
    @test X.getAudioOutputDisplayManager(dm) == X.ON       # asked once
end
