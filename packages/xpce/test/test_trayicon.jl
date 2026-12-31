# ORIGINAL: test of packages/xpce/src/men/trayicon.jl. The expected values are read from trayicon.c (no xpce runs here).
include("booted_items.jl")
foreach(
    f -> note(f, true),
    (:ws_create_tray, :ws_destroy_tray, :ws_tray_image, :ws_tray_tooltip, :ws_tray_menu)
)
note(:ws_tray_test_click, false)

@testset "tray_icon" begin
    a, b = image(10, 10), image(20, 20)
    drawn()
    t = X.TrayIcon(new(:ClassTrayIcon, a))
    @test t.image == a && X.isNil(t.tooltip) && X.isNil(t.popup) && t.ws_ref === nothing
    @test drawn() == [(:ws_create_tray, t)]
    @test X.imageTrayIcon(t, b) && t.image == b && drawn() == [(:ws_tray_image, t)]
    @test X.tooltipTrayIcon(t, name("tip")) && str(t.tooltip) == "tip" &&
        drawn() == [(:ws_tray_tooltip, t)]
    @test X.popupTrayIcon(t, X.NIL) && X.updateTrayIcon(t) &&
        drawn() == [(:ws_tray_menu, t), (:ws_tray_menu, t)]
    @test !X.sdlTestClickTrayIcon(t, name("Open")) &&
        drawn() == [(:ws_tray_test_click, t, name("Open"))]
    @test str(X.TrayIcon(new(:ClassTrayIcon, a, name("tip"), X.NIL)).tooltip) == "tip"
    drawn()
    @test X.unlinkTrayIcon(t) && drawn() == [(:ws_destroy_tray, t)]
end
