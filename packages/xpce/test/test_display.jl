# ORIGINAL: test of packages/xpce/src/win/display.jl. The expected values are worked out from display.c.
# Not tested: ->bell and <-bell_sound (class sound), the window of create_confirmer() and display_help().
include("booted_sdl.jl")
fakeable(
    :alertReporteeVisual, :busyCursorFrame, :display_help, :freeObject,
    :getPrimaryDisplayManager,
    :obtainClassVariablesObject, :ws_activate_screen_saver, :ws_close_display,
    :ws_deactivate_screen_saver,
    :ws_get_selection, :ws_get_system_theme_display, :ws_message_box, :ws_power_display,
    :ws_rehome_frames_display, :ws_selection_display, :ws_selection_object_display,
    :ws_selection_targets_display, :ws_set_screen_keyboard
)

@testset "a new display (display.c:44-90)" begin
    dm = managing()
    dm.inspect_handlers = new(:ClassChain)
    d = placed(X.DisplayObj, :ClassDisplay)
    fake(:obtainClassVariablesObject, o -> true)
    @test X.initialiseDisplay(d, name("scherm"), area(1, 2, 30, 40))
    @test str(d.name) == "scherm" && X.isDefault(d.number) && X.isDefault(d.primary) &&
        d.removed == X.OFF
    @test d.inspect_handlers == dm.inspect_handlers && X.isNil(d.bell_sound) &&
        elements(dm.members) == [d]
    @test X.getWidthDisplay(d) == int(30) && X.getHeightDisplay(d) == int(40)
    fakenote(:ws_close_display)
    drawn()
    @test X.unlinkDisplay(d) && isempty(elements(dm.members)) &&
        drawn() == [(:ws_close_display, d)]
    d.display_manager = X.NIL                              # ->initialise failed
    @test X.unlinkDisplay(d)
end

@testset "a removed display (display.c removedDisplay, packages-xpce 5fb738c6a)" begin
    d, live = a_display(0, 0, 8, 6), a_display(0, 0, 8, 6)
    X.clearFlag(d, X.F_PROTECTED)                           # `placed` protects its records, and nobody counts references to those
    d.display_manager = managing(d, live)
    fakenote(:ws_rehome_frames_display)
    free = FAKES[:freeObject]
    fakenote(:freeObject, true)
    fakenote(:ws_close_display)
    fake(:getPrimaryDisplayManager, dm -> live)
    drawn()
    fr = a_frame(d, 0, 0, 1, 1)
    @test X.removedDisplay(d) && d.removed == X.ON
    @test drawn() == [(:ws_rehome_frames_display, d, live)]      # a frame is left: kept
    X.deleteChain(d.frames, fr)
    X.addRefObj(d)                                          # as a frame that is not yet created: disconnected, not freed
    @test X.removedDisplay(d) &&
        first.(drawn()) == [:ws_rehome_frames_display, :ws_close_display]
    @test elements(d.display_manager.members) == [live] && !X.isFreedObj(d)
    X.delRefObj(d)
    @test X.removedDisplay(d) &&
        first.(drawn()) == [:ws_rehome_frames_display, :ws_close_display, :freeObject]
    live.removed = X.ON
    @test X.removedDisplay(d) && isempty(drawn())          # nowhere to go
    fake(:freeObject, free)                                # doneObject() of the later sets calls it
end

@testset "visible frames, cursor (display.c:273-291, 585-625)" begin
    d = a_display(0, 0, 8, 6)
    @test !X.hasVisibleFramesDisplay(d, X.DEFAULT)
    fr = a_frame(d, 0, 0, 1, 1)
    @test X.hasVisibleFramesDisplay(d, X.DEFAULT) && X.hasVisibleFramesDisplay(d, X.OFF)
    for status in (X.NAME_unmapped, X.NAME_hidden)
        fr.status = status
        @test !X.hasVisibleFramesDisplay(d, X.DEFAULT)
    end
    fr.status = X.NAME_window
    X.setFlag(fr, X.F_FREEING)
    @test !X.hasVisibleFramesDisplay(d, X.DEFAULT)
    X.clearFlag(fr, X.F_FREEING)

    fakenote(:busyCursorFrame, true)
    cursor = name("horloge")
    drawn()
    @test X.busyCursorDisplay(d, cursor, X.ON) && X.busyCursorDisplay(d, cursor, X.ON)
    @test d.busy_locks == int(2) && length(drawn()) == 1         # only the first
    @test X.busyCursorDisplay(d, X.NIL, X.OFF) && isempty(drawn())
    @test X.busyCursorDisplay(d, X.NIL, X.OFF) &&
        drawn() == [(:busyCursorFrame, fr, X.NIL, X.OFF)]
    @test X.busyCursorDisplay(d, X.NIL, X.OFF) && d.busy_locks == int(0)      # not below 0
    @test X.busyCursorDisplay(X.NIL, cursor, X.ON)               # no display
end

@testset "selection (display.c:299-391)" begin
    d = a_display(0, 0, 8, 6)
    asked = Any[]
    fake(
        :ws_get_selection,
        (d, which, target) -> (push!(asked, (which, target)); X.CtoString("x"))
    )
    @test str(X.getSelectionDisplay(d, X.DEFAULT, X.DEFAULT, X.DEFAULT)) == "x"
    @test str(X.getPasteDisplay(d, X.DEFAULT)) == "x"
    @test asked == [(X.NAME_primary, X.NAME_text), (X.NAME_clipboard, X.NAME_text)]
    fakenote(:ws_selection_display, true)
    fakenote(:ws_selection_object_display, false)
    fakenote(:ws_selection_targets_display, new(:ClassChain))
    drawn()
    text = X.CtoString("x")
    @test X.selectionDisplay(d, X.DEFAULT, text) &&
        !X.selectionDisplay(d, X.NAME_clipboard, image(1, 1))
    X.getSelectionTargetsDisplay(d, X.DEFAULT)
    seen = drawn()
    @test [(s[1], s[3]) for s in seen] == [
        (:ws_selection_display, X.NAME_primary),
        (:ws_selection_object_display, X.NAME_clipboard),
        (:ws_selection_targets_display, X.NAME_clipboard)
    ]
    @test X.copyDisplay(d, text) &&
        [s[3] for s in drawn()] == [X.NAME_primary, X.NAME_clipboard]
    @test !X.copyDisplay(d, image(1, 1)) && [s[3] for s in drawn()] == [X.NAME_clipboard]
end

@testset "power, keyboard, theme (display.c:134-168, 255-271, 394-425)" begin
    d = a_display(0, 0, 8, 6)
    power(s, p) = (d, secs, pct) -> begin
        secs === nothing || (secs[] = s)
        pct === nothing || (pct[] = p)
        return X.NAME_charging
    end
    fake(:ws_power_display, power(0, 55))
    @test X.getBatteryPercentDisplay(d) == int(55) &&
        X.getBatterySecondsDisplay(d) == int(0)
    fake(:ws_power_display, power(-1, -1))
    @test X.getBatteryPercentDisplay(d) === nothing &&
        X.getBatterySecondsDisplay(d) === nothing
    @test X.getPowerStateDisplay(d) == X.NAME_charging
    foreach(
        f -> fakenote(f),
        (:ws_activate_screen_saver, :ws_deactivate_screen_saver, :ws_set_screen_keyboard)
    )
    drawn()
    @test X.screenSaverDisplay(d, X.ON) && X.screenSaverDisplay(d, X.OFF) &&
        X.screenKeyboardDisplay(d, X.DEFAULT)
    @test drawn() == [
        (:ws_activate_screen_saver, d), (:ws_deactivate_screen_saver, d),
        (:ws_set_screen_keyboard, d, X.NAME_auto)
    ]
    fake(:ws_get_system_theme_display, d -> X.NAME_dark)
    classvar(:ClassDisplay, X.NAME_theme, X.DEFAULT)
    @test X.getThemeDisplay(d) == X.NAME_dark
    classvar(:ClassDisplay, X.NAME_theme, X.NAME_light)
    @test X.getThemeDisplay(d) == X.NAME_light
end

@testset "confirm, inform, report (display.c:530-625)" begin
    d = a_display(0, 0, 8, 6)
    answer, button = Ref(0), Ref{Any}(nothing)
    boxes = Any[]
    fake(
        :ws_message_box,
        (client, title, message, flags) -> (push!(boxes, (str(message), flags)); answer[])
    )
    fake(:display_help, (d, message, msg) -> (push!(boxes, str(msg)); button[]))
    fakenote(:alertReporteeVisual, true)
    confirm() =
        X.confirmDisplay(d, X.DEFAULT, X.DEFAULT, name("%s?"), 1, X.PceAny[name("weg")])
    answer[] = X.MBX_OK
    @test confirm() && pop!(boxes) == ("weg?", X.MBX_CONFIRM)
    answer[] = X.MBX_CANCEL
    @test !confirm() && length(boxes) == 1
    answer[] = X.MBX_NOTHANDLED
    empty!(boxes)
    for (b, rc) in ((X.NAME_left, true), (X.NAME_right, false), (nothing, false))
        button[] = b
        @test confirm() == rc &&
            pop!(boxes) == "Press LEFT button to confirm, RIGHT button to cancel"
    end
    inform() = X.informDisplay(d, X.DEFAULT, X.DEFAULT, name("klaar"), 0, X.PceAny[])
    @test !inform() && pop!(boxes) == "Press any button to remove message"
    answer[] = X.MBX_OK
    @test inform() && pop!(boxes) == ("klaar", X.MBX_INFORM)

    empty!(boxes)
    drawn()
    report(kind) = X.reportDisplay(d, kind, name("tekst"), 0, X.PceAny[])
    @test report(X.NAME_error) && boxes == [("tekst", X.MBX_ERROR)] && length(drawn()) == 1
    @test report(X.NAME_inform) && length(boxes) == 2 && isempty(drawn())
    @test report(X.NAME_warning) && length(boxes) == 2 && length(drawn()) == 1
    @test report(X.NAME_status) && length(boxes) == 2 && isempty(drawn())
end

@testset "the tables (display.c:680-899)" begin
    @test length(X.var_display) == 14 && length(X.send_display) == 19
    @test length(X.get_display) == 29 && length(X.rc_display) == 10
end

@testset "->copy is done when one of the two selections takes it (display.c:379-391)" begin
    d = a_display(0, 0, 8, 6)
    fakenote(:ws_selection_object_display, true)        # only the clipboard takes an image
    drawn()
    @test X.copyDisplay(d, image(1, 1)) && [s[3] for s in drawn()] == [X.NAME_clipboard]
end
