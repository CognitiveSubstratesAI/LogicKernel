# ORIGINAL: test of packages/xpce/src/sdl/sdlwindow.jl. The expected values are worked out from sdlwindow.c.
include("booted_sdl.jl")
fakeable(
    :SDL_AddTimer, :SDL_GetWindowPixelDensity, :SDL_WarpMouseInWindow, :changed_window,
    :d_init_surface,
    :ev_event_grab_window, :getFrameWindow, :ws_busy_cursor, :ws_draw_frame,
    :ws_event_destroyed_target,
    :ws_pixel_density_display, :ws_set_cursor, :ws_window_frame_position
)

@testset "rectangles (sdlwindow.c:225-250)" begin
    a, b = X.SDL_Rect(0, 0, 10, 10), X.SDL_Rect(20, 5, 5, 5)
    @test X.rect_area(b) == 25
    @test rect(X.rect_union(a, b)) == (0, 0, 25, 10) == rect(X.rect_union(b, a))
    @test X.merge_cost(a, b) == 250 - 100 - 25
end

@testset "ws_dirty_window (sdlwindow.c:259-322)" begin
    sw, wsw = backed(100, 100)
    X.ws_dirty_window(sw, -5, 10, 20, 200)
    @test wsw.ndirty == 1 && rect(wsw.dirty[1]) == (0, 10, 15, 90)
    X.ws_dirty_window(sw, 1, 11, 5, 5)                     # already covered
    X.ws_dirty_window(sw, 200, 0, 5, 5)                    # outside
    @test wsw.ndirty == 1
    X.ws_dirty_window(sw, 1, 9, 5, 5)                      # one row above
    @test wsw.ndirty == 2

    wsw.ndirty = 0
    foreach(i -> X.ws_dirty_window(sw, 12 * i, 0, 2, 2), 0:7)
    @test wsw.ndirty == 8
    X.ws_dirty_window(sw, 0, 2, 2, 2)                      # costs nothing with the first
    @test wsw.ndirty == 8 && rect(wsw.dirty[1]) == (0, 0, 2, 4) &&
        rect(wsw.dirty[8]) == (84, 0, 2, 2)
    X.ws_dirty_window(sw, 0, 90, 2, 2)                     # 2 and 3 cost 28 - 8, 1 and 2 cost 56 - 12
    @test wsw.ndirty == 8
    @test [rect(wsw.dirty[i]) for i in (1, 2, 3, 8)] ==
        [(0, 0, 2, 4), (12, 0, 14, 2), (84, 0, 2, 2), (0, 90, 2, 2)]
    X.ws_dirty_all_window(sw)
    @test wsw.ndirty == 1 && rect(wsw.dirty[1]) == (0, 0, 100, 100)
    wsw.backing = C_NULL
    X.ws_dirty_window(sw, 0, 0, 200, 200)
    @test wsw.ndirty == 1
end

const FR = Ref{Any}(nothing)
fake(:getFrameWindow, (sw, create) -> FR[])

@testset "created, grab, cursor (sdlwindow.c:51-65, 344-361, 409-414)" begin
    d = a_display(0, 0, 800, 600)
    sw, wsw = backed(10, 10)
    @test !X.ws_created_window(sw)                         # on no frame
    FR[] = a_frame(d, 0, 0, 10, 10)
    @test !X.ws_created_window(sw)
    fakenote(:ev_event_grab_window)
    X.ws_grab_pointer_window(sw, X.ON)
    @test isempty(drawn())                                 # not a realised frame
    X.sdl_frame(FR[], true).ws_window = Ptr{X.SDL_Window}(16)
    @test X.ws_created_window(sw) && X.ws_created_window(FR[])
    X.ws_grab_pointer_window(sw, X.ON)
    FR[] = nothing
    X.ws_grab_pointer_window(sw, X.OFF)                    # also without a frame
    seen = drawn()
    @test length(seen) == 2 && seen[1][2] == sw && X.isNil(seen[2][2])
    fakenote(:ws_set_cursor)
    fake(:ws_busy_cursor, () -> true)
    X.ws_window_cursor(sw, X.NIL)
    @test isempty(drawn())
    fake(:ws_busy_cursor, () -> false)
    X.ws_window_cursor(sw, X.NIL)
    @test length(drawn()) == 1
end

@testset "flash, pointer (sdlwindow.c:352-400)" begin
    fr = a_frame(a_display(0, 0, 800, 600), 0, 0, 100, 100; win=16)
    FR[] = fr
    sw, = backed(30, 40)
    fake(:SDL_GetWindowPixelDensity, win -> 2.0f0)
    fake(:ws_window_frame_position, (w, f, ox, oy) -> (ox[]=10.0f0; oy[]=20.0f0; true))
    fakenote(:SDL_AddTimer, UInt32(1))
    fakenote(:ws_draw_frame, true)
    fakenote(:SDL_WarpMouseInWindow)
    drawn()
    X.ws_flash_area_window(sw, 1, 2, 3, 4, 250)
    @test frect(fr.ws_ref.flash_rect) == (22, 44, 6, 8) && fr.ws_ref.flash_end_ms == 250
    seen = drawn()
    @test seen[1][1:2] == (:SDL_AddTimer, 250) && seen[1][4] == X.object_pointer(fr) &&
        seen[2][1] == :ws_draw_frame
    refs = X.instance(fr).references                       # the timer has a reference (xpce 0baa5a6df)
    X.ws_flash_window(sw, 5)
    @test X.instance(fr).references == refs + X.ONE_CODE_REF
    fakenote(:SDL_AddTimer, UInt32(0))
    X.ws_flash_window(sw, 5)
    @test X.instance(fr).references == refs + X.ONE_CODE_REF       # no timer, no reference
    @test frect(fr.ws_ref.flash_rect) == (20, 40, 60, 80)
    drawn()
    X.ws_move_pointer(sw, 3, 4)
    @test drawn() == [(:SDL_WarpMouseInWindow, Ptr{X.SDL_Window}(16), 13, 24)]
    fake(:ws_window_frame_position, (w, f, ox, oy) -> false)
    X.ws_move_pointer(sw, 3, 4)
    @test isempty(drawn())
end

@testset "the backing (sdlwindow.c:72-190)" begin
    sw = a_window(0, 0, 10, 20)
    sw.background = name("back")
    sw.scroll_offset = X.Point(new(:ClassPoint, int(3), int(4)))
    sw.resize_message = X.NIL
    fake(:ws_pixel_density_display, o -> 1.5f0)
    fakenote(:d_init_surface)
    fakenote(:changed_window)
    fakenote(:ws_event_destroyed_target)
    @test X.ws_create_window(sw, X.NIL)
    wsw = sw.ws_ref
    @test (wsw.w, wsw.h, wsw.scale, wsw.ndirty) == (15, 30, 1.5, 1)
    @test X.cairo_image_surface_get_width(wsw.backing) == 15
    @test only(drawn())[3] == name("back")
    X.ws_geometry_window(sw, 0, 0, 10, 20, 0)              # the same size
    @test isempty(drawn())
    X.ws_geometry_window(sw, 0, 0, 0, 20, 0)               # no width: a surface of 1
    @test wsw.w == 0 && X.cairo_image_surface_get_width(wsw.backing) == 1
    seen = filter(s -> s[1] == :changed_window, drawn())
    @test length(seen) == 1 && seen[1][3:6] == (-3, -4, 0, 20)
    X.ws_uncreate_window(sw)
    @test sw.ws_ref === nothing && drawn()[end][1] == :ws_event_destroyed_target

    fr = a_frame(a_display(0, 0, 80, 60), 0, 0, 1, 1)
    fr.kind = X.NAME_popup
    sw.frame = fr
    X.S_sdlframe.popups_transparent = 1
    @test X.isNil(X.initial_background(sw))
    X.S_sdlframe.popups_transparent = 0
    @test X.initial_background(sw) == name("back")
end
