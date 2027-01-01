# ORIGINAL: test of packages/xpce/src/sdl/sdl.jl. The expected values are worked out from sdl.c. SDL is not started: the functions
# it would need are fakes, and what it would run in its main thread is run by the test.
include("booted_media.jl")
fakeable(
    :SDL_GetCurrentVideoDriver, :SDL_GetVersion, :SDL_Init, :SDL_IsMainThread, :SDL_OpenURL,
    :SDL_RunOnMainThread,
    :SDL_SetAppMetadataProperty, :SDL_SetHint, :vm_send, :ws_init_displays
)

@testset "a failing SDL_Init() leaves the thread unclaimed (sdl.c:73-150)" begin
    hints = Dict{String, String}()
    fake(:SDL_SetAppMetadataProperty, (args...) -> true)
    fake(:SDL_SetHint, (k, v) -> (hints[k]=v; true))
    fake(:SDL_Init, flags -> false)
    old = X.S_sdl.sdl_main_thread
    X.S_sdl.sdl_main_thread = 0
    @test X.sdl_thread_self() == (X.UNDER_KERNEL ? -1 : 1)             # the test attaches no engine (pl-thread.c:1750-1753)
    withenv("SDL_VIDEODRIVER" => "nodriver") do
        @test !X.setPceThread("test")
    end
    @test errors() == [(X.NAME_sdlInitialize, REASON, "nodriver")] &&
        X.S_sdl.sdl_main_thread == 0
    @test hints[X.SDL_HINT_VIDEO_ALLOW_SCREENSAVER] == "1"
    @test all(
        h -> hints[h] == "0",
        (
            X.SDL_HINT_PEN_MOUSE_EVENTS,
            X.SDL_HINT_PEN_TOUCH_EVENTS,
            X.SDL_HINT_TOUCH_MOUSE_EVENTS
        )
    )
    X.S_sdl.sdl_main_thread = 1                                        # claimed: nothing is done
    @test X.setPceThread("test") && isempty(errors()) && X.S_sdl.sdl_main_thread == 1
    X.S_sdl.sdl_main_thread = old
end

@testset "version, driver, URL (sdl.c:169-227)" begin
    fake(:SDL_GetVersion, () -> Cint(3004012))
    @test X.ws_version() == 30412                                      # 10000*Major+100*Minor+Patch
    driver = "dummy"
    fake(:SDL_GetCurrentVideoDriver, () -> Base.unsafe_convert(Cstring, driver))
    @test X.ws_driver() == "dummy"
    Sys.iswindows() || @test X.valInt(X.ws_default_scrollbar_width()) == 16
    fakenote(:SDL_OpenURL, true)
    drawn()
    @test X.ws_open_url(X.UTF8ToName("https://é").data) &&
        drawn() == [(:SDL_OpenURL, "https://é")]
end

@testset "sending in the main thread (sdl.c:239-310)" begin
    a = area(1, 2, 3, 4)
    X.setFlag(a, X.F_PROTECTED)
    argv = X.PceAny[X.instance(a), int(5)]
    calls = []
    main, waits = Ref(true), Ref(true)
    fake(:SDL_IsMainThread, () -> main[])
    fake(
        :vm_send,
        (o, sel, class, argc, av) ->
            (push!(calls, (sel, class, argc, av[1] == argv[1])); true)
    )
    handed = []
    fake(
        :SDL_RunOnMainThread, (f, data, wait) -> begin
            push!(handed, (data, wait))
            wait && X.sdl_in_main_sync_sendv(data)
            return true
        end
    )
    send(sync) = X.sdl_sendv(X.NIL, X.NAME_append, sync, nothing, 2, argv)
    @test send(true) && send(false) && length(calls) == 2 && isempty(handed)       # in the main thread: at once
    main[] = false
    @test send(true) && length(calls) == 3 &&
        last(calls) == (X.NAME_append, nothing, 2, true)
    @test X.record_of(handed[1][1]) === nothing

    references = a.references
    @test send(false) && length(calls) == 3 && !handed[2][2]           # later
    @test a.references > references                                    # the arguments live until then
    X.sdl_in_main_async_sendv(handed[2][1])
    @test length(calls) == 4 && a.references == references &&
        X.record_of(handed[2][1]) === nothing
    fake(:vm_send, (args...) -> false)
    @test !send(true)
end
