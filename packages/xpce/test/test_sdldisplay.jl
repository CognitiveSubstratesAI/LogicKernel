# ORIGINAL: test of packages/xpce/src/sdl/sdldisplay.jl. The expected values are worked out from sdldisplay.c.
include("booted_sdl.jl")
fakeable(
    :CurrentDisplay, :SDL_GetClipboardData, :SDL_GetClipboardText, :SDL_GetDisplayBounds,
    :SDL_GetDisplayContentScale, :SDL_GetDisplayForWindow, :SDL_GetDisplayUsableBounds,
    :SDL_GetPowerInfo,
    :SDL_GetPrimaryDisplay, :SDL_GetPrimarySelectionText, :SDL_GetSystemTheme,
    :SDL_HasClipboardData,
    :SDL_HasPrimarySelectionText, :SDL_ScreenKeyboardShown, :SDL_SetClipboardData,
    :SDL_SetClipboardText,
    :SDL_SetHint, :SDL_SetPrimarySelectionText, :SDL_free, :displayFrame, :ws_image_to_png
)

@testset "the primary display, numbers (sdldisplay.c:89-128, 164-177)" begin
    a, b, c = (a_display(0, 0, 800, 600; id) for id in (11, 12, 13))
    dm = managing(a, b, c)
    fake(:SDL_GetPrimaryDisplay, () -> UInt32(12))
    primary = X.ws_update_primary_display(dm)
    @test primary == b && a.primary == X.OFF && b.primary == X.ON && c.primary == X.OFF
    primary.number = int(1)
    X.ws_number_displays(dm)
    @test (a.number, b.number, c.number) == (int(2), int(1), int(3))
    @test X.dsp_id_to_display(13) == c && X.dsp_id_to_display(14) === nothing
    b.removed = X.ON
    @test X.dsp_id_to_display(12) === nothing
    b.primary = X.DEFAULT
    @test X.ws_update_primary_display(dm) === nothing && b.primary == X.OFF   # removed: not the primary
end

@testset "bounds, events (sdldisplay.c:179-250)" begin
    d = a_display(0, 0, 1, 1; id=21)
    managing(d)
    bounds(r...) = (id, ref) -> (ref[]=X.SDL_Rect(r...); true)
    fake(:SDL_GetDisplayBounds, bounds(1, 2, 300, 400))
    fake(:SDL_GetDisplayUsableBounds, bounds(1, 32, 300, 370))
    moved(id) = X.event_of(X.SDL_DisplayEvent(X.SDL_EVENT_DISPLAY_MOVED, 0, 0, id, 0, 0))
    @test X.sdl_display_event(moved(22)) && numbers(d.area) == (0, 0, 1, 1)   # another display
    @test X.sdl_display_event(moved(21))
    @test numbers(d.area) == (1, 2, 300, 400) && numbers(d.work_area) == (1, 32, 300, 370)
    d.removed = X.ON
    fake(:SDL_GetDisplayBounds, bounds(0, 0, 5, 5))
    @test X.ws_poll_dimensions_display(d) && numbers(d.area) == (1, 2, 300, 400)
    @test !X.sdl_display_event(user_event(X.MY_EVENT_TIMER))
    @test X.ws_depth_display(d) == 32
end

@testset "keyboard, theme, density (sdldisplay.c:286-329, 393-408, 752-773)" begin
    d = a_display(0, 0, 800, 600; id=31)
    fakenote(:SDL_SetHint, true)
    for (mode, v) in ((X.NAME_auto, "auto"), (X.NAME_on, "1"), (X.NAME_off, "0"))
        X.ws_set_screen_keyboard(d, mode)
        @test drawn() == [(:SDL_SetHint, "SDL_ENABLE_SCREEN_KEYBOARD", v)]
    end
    fake(:SDL_ScreenKeyboardShown, win -> true)
    a_frame(d, 0, 0, 1, 1)
    @test !X.ws_screen_keyboard_shown(d)                   # no window to ask
    a_frame(d, 0, 0, 1, 1; win=16)
    @test X.ws_screen_keyboard_shown(d)
    for (theme, answer) in (
        (X.SDL_SYSTEM_THEME_UNKNOWN, nothing), (X.SDL_SYSTEM_THEME_LIGHT, X.NAME_light),
        (X.SDL_SYSTEM_THEME_DARK, X.NAME_dark)
    )
        fake(:SDL_GetSystemTheme, () -> theme)
        Sys.iswindows() || @test X.ws_get_system_theme_display(d) == answer
    end
    d.ws_ref.scale = 1.25f0
    fake(:CurrentDisplay, obj -> d)
    @test X.ws_pixel_density_display(d) == 1.25f0
    fake(:CurrentDisplay, obj -> nothing)
    fake(:SDL_GetPrimaryDisplay, () -> UInt32(1))
    fake(:SDL_GetDisplayContentScale, id -> 3.0f0)
    @test X.ws_pixel_density_display(d) == 3.0f0
end

@testset "frames of a removed display (sdldisplay.c:345-374)" begin
    d, to, fallback = (a_display(0, 0, 800, 600; id) for id in (41, 42, 43))
    managing(d, to, fallback)
    with, without = a_frame(d, 0, 0, 1, 1; win=16), a_frame(d, 0, 0, 1, 1)
    fake(:SDL_GetDisplayForWindow, win -> UInt32(42))
    fakenote(:displayFrame, true)
    drawn()
    X.ws_rehome_frames_display(d, fallback)
    @test drawn() == [(:displayFrame, with, to), (:displayFrame, without, fallback)]
end

const ENGLISH, US, DUTCH = "en", "US", "nl"
@testset "power, locale (sdldisplay.c:454-505)" begin
    d = a_display(0, 0, 800, 600)
    power(st) = (secs, pct) -> (secs[]=90; pct[]=-1; st)
    for (st, answer) in (
        (X.SDL_POWERSTATE_ON_BATTERY, X.NAME_onBattery),
        (X.SDL_POWERSTATE_NO_BATTERY, X.NAME_noBattery),
        (X.SDL_POWERSTATE_CHARGING, X.NAME_charging),
        (X.SDL_POWERSTATE_CHARGED, X.NAME_charged),
        (Cint(0), X.NAME_unknown)
    )
        fake(:SDL_GetPowerInfo, power(st))
        @test X.ws_power_display(d, nothing, nothing) == answer
    end
    secs, pct = Ref(0), Ref(0)
    X.ws_power_display(d, secs, pct)
    @test (secs[], pct[]) == (90, -1)
    c(s) = Base.unsafe_convert(Cstring, s)
    @test X.locale_name(X.SDL_Locale(c(ENGLISH), c(US))) == "en_US"
    @test X.locale_name(X.SDL_Locale(c(DUTCH), Cstring(C_NULL))) == "nl"
end

@testset "selection (sdldisplay.c:421-443, 514-628, 712-738)" begin
    d = a_display(0, 0, 800, 600)
    text = X.CtoString("tekst")
    fakenote(:SDL_SetPrimarySelectionText, true)
    fakenote(:SDL_SetClipboardText, true)
    @test X.ws_selection_display(d, X.NAME_primary, text) &&
        X.ws_selection_display(d, X.NAME_clipboard, text)
    @test drawn() ==
        [(:SDL_SetPrimarySelectionText, "tekst"), (:SDL_SetClipboardText, "tekst")]
    @test !X.ws_selection_display(d, X.NAME_text, text)
    @test !X.ws_selection_object_display(d, X.NAME_primary, image(1, 1))      # only text there

    # an image is offered as PNG, and the memory stays until SDL gives it back
    taken = Ref{Any}(nothing)
    fake(:ws_image_to_png, (img, data, size) -> (data[]=UInt8[1, 2, 3, 0]; size[]=3; true))
    fake(
        :SDL_SetClipboardData,
        (provide, cleanup, userdata, mimes, n) ->
            (taken[]=(userdata, [unsafe_string(m) for m in mimes], n); true)
    )
    @test X.ws_selection_object_display(d, X.NAME_clipboard, image(1, 1))
    userdata, mimes, n = taken[]
    @test mimes == ["image/png"] && n == 1
    size = Ref{Csize_t}(9)
    provide(mime) = GC.@preserve mime size X.clip_provide(
        userdata, Base.unsafe_convert(Cstring, mime),
        Base.unsafe_convert(Ptr{Csize_t}, size))
    p = provide("image/png")
    @test size[] == 3 && unsafe_load(Ptr{UInt8}(p), 2) == 2
    @test provide("image/svg+xml") == C_NULL && size[] == 0
    X.clip_cleanup(userdata)
    @test isempty(X.S_sdldisplay.clips)
    fake(:ws_image_to_png, (img, data, size) -> false)
    @test !X.ws_selection_object_display(d, X.NAME_clipboard, image(1, 1))    # nothing to offer
    @test isempty(X.S_sdldisplay.clips)

    fake(:SDL_HasPrimarySelectionText, () -> true)
    @test str.(elements(X.ws_selection_targets_display(d, X.NAME_primary))) ==
        ["text/plain;charset=utf-8"]

    # what SDL answers is malloc()ed; SDL_free() is C's free() here
    fake(:SDL_free, p -> Libc.free(p))
    given(s) = (
        n=sizeof(s);
        p=Ptr{UInt8}(Libc.malloc(n + 1));
        unsafe_copyto!(p, pointer(s), n + 1);
        p
    )
    fake(:SDL_GetClipboardText, () -> convert(Cstring, given("geknipt")))
    fake(:SDL_GetPrimarySelectionText, () -> convert(Cstring, given("gekozen")))
    @test str(X.ws_get_selection(d, X.NAME_clipboard, X.NAME_text)) == "geknipt"
    @test str(X.ws_get_selection(d, X.NAME_primary, X.NAME_utf8_string)) == "gekozen"
    fake(:SDL_HasClipboardData, mime -> mime == "image/svg+xml")
    fake(:SDL_GetClipboardData, (mime, size) -> (size[]=4; Ptr{Cvoid}(given("<svg/>"))))
    @test str(X.ws_get_selection(d, X.NAME_clipboard, X.NAME_svg)) == "<svg"  # its size counts
    @test X.ws_get_selection(d, X.NAME_clipboard, X.NAME_image) === nothing
    @test X.ws_get_selection(d, X.NAME_primary, X.NAME_svg) === nothing
end
