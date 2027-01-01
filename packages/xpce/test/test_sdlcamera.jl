# ORIGINAL: test of packages/xpce/src/sdl/sdlcamera.jl. The expected values are worked out from sdlcamera.c. There is no camera: the
# ones SDL lists are those of the test.
include("booted_media.jl")
fakeable(
    :SDL_AcquireCameraFrame, :SDL_CloseCamera, :SDL_GetCameraID,
    :SDL_GetCameraPermissionState, :SDL_OpenCamera,
    :SDL_ReleaseCameraFrame, :camera_ids, :camera_name, :camera_specs, :forwardReceiverCode,
    :init_cameras, :pceMTLock,
    :pceMTUnlock, :sdl_add_media_source, :sdl_start_media_tick, :sendPCE,
    :ws_sdl_texture_set_surface, :ws_set_image_pixels
)
foreach(
    f -> fake(f, (args...) -> nothing),
    (:pceMTLock, :pceMTUnlock, :sdl_add_media_source, :sdl_start_media_tick)
)
const S = X.S_sdlcamera
const YUY2, MJPG = X.SDL_PIXELFORMAT_YUY2, X.SDL_PIXELFORMAT_MJPG
spec(w, h, fps=30; format=YUY2, per=1) =
    X.SDL_CameraSpec(format, X.SDL_COLORSPACE_SRGB, w, h, fps, per)
const NAMES = Dict(1 => "front", 2 => "back")
const SPECS = X.SDL_CameraSpec[]
fake(:init_cameras, () -> true)
fake(:camera_ids, () -> X.SDL_CameraID[1, 5, 2])                       # 5 has no name
fake(:camera_name, id -> haskey(NAMES, Int(id)) ? name(NAMES[Int(id)]) : nothing)
fake(:camera_specs, id -> SPECS)
function a_camera(n=X.NIL)
    c = placed(X.Camera, :ClassCamera)
    c.name = n
    c.message = c.status_message = c.texture = c.writer = X.NIL
    c.status = X.NAME_closed
    return c
end

@testset "which camera and size (sdlcamera.c:72-212)" begin
    @test map(str, elements(X.ws_cameras())) == ["front", "back"]
    @test X.find_camera(a_camera()) == 1 && X.find_camera(a_camera(name("back"))) == 2
    @test X.find_camera(a_camera(name("side"))) == 0
    @test X.spec_fps(spec(1, 1, 30000; per=1001)) == 30000 / 1001 &&
        X.spec_fps(spec(1, 1; per=0)) == 0.0

    better(a, b) = X.better_spec(a, b, 640, 480)
    @test better(spec(640, 480), spec(320, 240)) && !better(spec(320, 240), spec(640, 480))    # one that fits
    @test better(spec(640, 480), spec(1280, 720)) &&
        !better(spec(1280, 720), spec(640, 480))  # the smallest of those
    @test better(spec(320, 240), spec(160, 120)) && !better(spec(160, 120), spec(320, 240))    # else the largest
    @test better(spec(640, 480, 60), spec(640, 480)) &&
        !better(spec(640, 480), spec(640, 480, 60))
    @test better(spec(640, 480), spec(640, 480; format=MJPG)) &&
        !better(spec(640, 480; format=MJPG), spec(640, 480))
    @test !better(spec(640, 480), spec(640, 480))
    @test X.choose_spec(X.SDL_CameraID(1), 640, 480) === nothing
    append!(
        SPECS,
        [
            spec(1280, 720),
            spec(320, 240),
            spec(640, 480),
            spec(320, 240, 15),
            spec(800, 600)
        ]
    )
    @test X.choose_spec(X.SDL_CameraID(1), 640, 480) === SPECS[3] &&
        X.choose_spec(X.SDL_CameraID(1), 700, 500) === SPECS[5]
    sizes(c) = [
        (X.valInt(X.Size(s).w), X.valInt(X.Size(s).h)) for
        s in elements(X.ws_camera_sizes(c))
    ]
    @test sizes(a_camera()) == [(320, 240), (640, 480), (800, 600), (1280, 720)]
    @test isempty(sizes(a_camera(name("side"))))
end

@testset "open, frames, events and close (sdlcamera.c:91-103, 214-388)" begin
    opened, told, closed = [], [], []
    fake(
        :SDL_OpenCamera,
        (id, s) -> (
            push!(opened, (Int(id), s isa Ptr ? nothing : s[]));
            Ptr{X.SDL_Camera}(16 * length(opened))
        )
    )
    fake(:SDL_CloseCamera, p -> (push!(closed, Int(p)); nothing))
    fake(
        :forwardReceiverCode,
        (code, rec, args...) ->
            (push!(told, length(args) == 2 ? str(args[2]) : :message); true)
    )
    state = Ref(X.SDL_CAMERA_PERMISSION_STATE_APPROVED)
    fake(:SDL_GetCameraPermissionState, p -> state[])
    @test !X.ws_open_camera(a_camera(name("side")), X.DEFAULT) &&
        errors() == [(X.NAME_noCamera,)]

    c = a_camera()
    c.status_message = X.Code(new(:ClassAnd))
    @test X.ws_open_camera(c, X.DEFAULT) && c.status == X.NAME_open && told == ["open"] &&
        opened == [(1, nothing)]
    @test S.cameras === c.ws_ref && S.cameras.sdl == Ptr{X.SDL_Camera}(16)
    state[] = X.SDL_CAMERA_PERMISSION_STATE_DENIED
    b = a_camera(name("back"))
    @test X.ws_open_camera(b, new(:ClassSize, int(640), int(480))) &&
        b.status == X.NAME_denied && last(opened) == (2, SPECS[3])
    state[] = 0
    w = a_camera()
    @test X.ws_open_camera(w, X.DEFAULT) && w.status == X.NAME_waiting &&
        S.cameras === w.ws_ref

    fake(:SDL_GetCameraID, p -> X.SDL_CameraID(Int(p) ÷ 16))
    event(type, id) = X.event_of(X.SDL_CameraDeviceEvent(type, 0, 0, id))
    @test X.sdl_camera_event(event(X.SDL_EVENT_CAMERA_DEVICE_APPROVED, 3)) &&
        w.status == X.NAME_open
    @test X.sdl_camera_event(event(X.SDL_EVENT_CAMERA_DEVICE_DENIED, 3)) &&
        w.status == X.NAME_denied && b.ws_ref !== nothing
    @test X.sdl_camera_event(event(X.SDL_EVENT_CAMERA_DEVICE_REMOVED, 2)) &&
        b.status == X.NAME_closed && closed == [32]
    @test S.cameras === w.ws_ref && w.ws_ref.next === c.ws_ref         # out of the middle of the list
    @test !X.sdl_camera_event(user_event(X.SDL_EVENT_USER))

    # frames only from a camera that is open
    pixels, sent, takes = Ptr{X.SDL_Surface}(64), [], Ref(true)
    stamp = Ref(UInt64(5_000_000_000))
    asked, released = [], []
    fake(:SDL_AcquireCameraFrame, (p, ts) -> (push!(asked, Int(p)); ts[]=stamp[]; pixels))
    fake(:SDL_ReleaseCameraFrame, (p, f) -> (push!(released, (Int(p), f)); nothing))
    fake(:ws_set_image_pixels, (i, f) -> takes[])
    fake(:sendPCE, (o, sel, args...) -> (push!(sent, (sel, X.valNum(args[2]))); takes[]))
    empty!(told)
    c.message = X.Code(new(:ClassAnd))
    c.writer = placed(X.VideoWriter, :ClassVideoWriter)
    c.writer.frames, c.writer.frame_rate = int(50), X.toNum(25.0)
    @test X.sdl_camera_tick() && asked == [16] && released == [(16, pixels)] &&
        told == [:message]
    stamp[] += 500_000_000
    X.sdl_camera_tick()
    @test sent == [(X.NAME_append, 2.0), (X.NAME_append, 2.5)]         # 50 frames at 25, then the time of the camera
    fake(:sendPCE, (args...) -> false)
    X.sdl_camera_tick()
    @test X.isNil(c.writer) && length(told) == 3
    takes[] = false
    X.sdl_camera_tick()
    @test length(told) == 3                                            # no message for a frame that was not taken

    X.ws_close_camera(c)
    X.ws_close_camera(w)
    X.ws_close_camera(w)
    @test closed == [32, 16, 48]
    @test S.cameras === nothing && !X.sdl_camera_tick()
    @test last(told) == "closed"
    fake(:SDL_OpenCamera, (id, s) -> Ptr{X.SDL_Camera}(C_NULL))
    @test !X.ws_open_camera(c, X.DEFAULT) && errors() == [(X.NAME_cannotOpen, REASON)] &&
        c.ws_ref === nothing
end

@testset "strip_dht (sdlcamera.c:390-415)" begin
    soi, app, dht = [0xff, 0xd8],
    [0xff, 0xe0, 0x00, 0x03, 0x01],
    [0xff, 0xc4, 0x00, 0x04, 0x02, 0x03]
    scan = [0xff, 0xda, 0x00, 0x02, 0xff, 0xc4, 0x00, 0x02, 0xff, 0xd9]    # what follows is no segment
    d = UInt8[soi; dht; app; dht; scan]
    n = X.strip_dht(d, length(d))
    @test d[1:n] == [soi; app; scan]
    d = UInt8[soi; app; scan]
    @test X.strip_dht(d, length(d)) == 17 && d == [soi; app; scan]
end
