# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlcamera.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Cameras.  SDL has no event for a new frame, so the open cameras are polled from the media tick (see sdlaudio.c).  The camera
# subsystem is started on first use, as this may ask the user for permission.

# PORT: sdlcamera.c open_camera
mutable struct open_camera <: WsStruct
    next::Union{Nothing, open_camera}
    camera::Union{Nothing, Camera}     # we hold a code reference
    sdl::Ptr{SDL_Camera}
    writer::Union{Nothing, VideoWriter} # writer that writer_t0 is for
    writer_t0::UInt64                  # timestamp of its first frame
    writer_at::Float64                 # time in the video at writer_t0
end
open_camera(next, camera, sdl) = open_camera(next, camera, sdl, nothing, 0, 0.0)

mutable struct sdlcamera_state
    cameras::Union{Nothing, open_camera}
    closed_camera::open_camera         # for a camera that is not open; static in ws_test_camera_frame()
end
const S_sdlcamera = sdlcamera_state(nothing, open_camera(nothing, nothing, C_NULL))

# PORT: sdlcamera.c init_cameras
function init_cameras()::Bool
    if SDL_WasInit(SDL_INIT_CAMERA) == 0 && !SDL_InitSubSystem(SDL_INIT_CAMERA)
        Cprintf("Could not initialise cameras: %s\n", unsafe_string(SDL_GetError()))
        return false
    end

    return true
end

"What SDL_GetCameras() lists. C walks the array and frees it."
function camera_ids()::Vector{SDL_CameraID}
    count = Ref{Cint}(0)
    ids = SDL_GetCameras(count)
    v = SDL_CameraID[unsafe_load(ids, i) for i in 1:count[]]

    SDL_free(ids)
    return v
end
"What SDL_GetCameraSupportedFormats() lists. C walks the array and frees it."
function camera_specs(id::SDL_CameraID)::Vector{SDL_CameraSpec}
    count = Ref{Cint}(0)
    specs = SDL_GetCameraSupportedFormats(id, count)
    v = SDL_CameraSpec[unsafe_load(unsafe_load(specs, i)) for i in 1:count[]]

    SDL_free(specs)
    return v
end
"The name of a camera, or NULL."
function camera_name(id::SDL_CameraID)::Union{Nothing, Name}
    name = SDL_GetCameraName(id)
    return name != C_NULL ? UTF8ToName(unsafe_string(name)) : nothing
end

# PORT: sdlcamera.c ws_cameras
function ws_cameras()::Chain
    ch = Chain(answerObject(GD.ClassChain))

    if init_cameras()
        for id in camera_ids()
            name = camera_name(id)

            name !== nothing && appendChain(ch, name)
        end
    end

    return ch
end

# PORT: sdlcamera.c set_status
@pce function set_status(c::Camera, status::Name)::Nothing
    c.status == status && return nothing
    @assign c status status
    notNil(c.status_message) && forwardReceiverCode(c.status_message, c, c, status)
end

# PORT: sdlcamera.c find_camera
"0 if there is none."
@pce function find_camera(c::Camera)::SDL_CameraID
    for id in camera_ids()
        isNil(c.name) && return id
        name = camera_name(id)
        name !== nothing && name == c.name && return id
    end

    return 0
end

# PORT: sdlcamera.c spec_fps
function spec_fps(s::SDL_CameraSpec)::Float64
    return if s.framerate_denominator != 0
        Float64(s.framerate_numerator) / s.framerate_denominator
    else
        0.0
    end
end

# PORT: sdlcamera.c better_spec
"""
True if `a` is a better match for a w x h video than `b`: the exact size, else the smallest that is at least as large, else the largest.
Then the highest frame rate and an uncompressed format, which does not have to be decoded.
"""
function better_spec(a::SDL_CameraSpec, b::SDL_CameraSpec, w::Int, h::Int)::Bool
    a_fits = a.width >= w && a.height >= h
    b_fits = b.width >= w && b.height >= h
    a_area = Int(a.width) * Int(a.height)
    b_area = Int(b.width) * Int(b.height)

    a_fits != b_fits && return a_fits
    a_area != b_area && return a_fits ? a_area < b_area : a_area > b_area
    spec_fps(a) != spec_fps(b) && return spec_fps(a) > spec_fps(b)
    return a.format != SDL_PIXELFORMAT_MJPG && b.format == SDL_PIXELFORMAT_MJPG
end

# PORT: sdlcamera.c choose_spec
"C fills in `spec`; here it is the answer, NULL if the camera lists none."
function choose_spec(id::SDL_CameraID, w::Int, h::Int)::Union{Nothing, SDL_CameraSpec}
    best = nothing

    for spec in camera_specs(id)
        if best === nothing || better_spec(spec, best, w, h)
            best = spec
        end
    end

    return best
end

# PORT: sdlcamera.c ws_camera_sizes
"The sizes the camera supports, smallest first"
@pce function ws_camera_sizes(c::Camera)::Chain
    ch = Chain(answerObject(GD.ClassChain))
    init_cameras() || return ch
    id = find_camera(c)
    id == 0 && return ch

    for spec in camera_specs(id)       # insertion sort, no duplicates
        w, h = Int(spec.width), Int(spec.height)
        before::PceAny = NIL
        dup = false

        @for_cell cell ch begin
            s = Size(cell.value)
            a = valInt(s.w) * valInt(s.h)

            if valInt(s.w) == w && valInt(s.h) == h
                dup = true
                break
            end
            if a > w * h
                before = convert(PceAny, s)
                break
            end
        end
        if !dup
            s = newObject(GD.ClassSize, toInt(w), toInt(h))

            if isNil(before)
                appendChain(ch, s)
            else
                insertBeforeChain(ch, s, before)
            end
        end
    end

    return ch
end

# PORT: sdlcamera.c ws_open_camera
@pce function ws_open_camera(c::Camera, size::PceAny)::status
    init_cameras() || return false

    id = find_camera(c)
    id == 0 && return errorPce(c, NAME_noCamera)

    spec = if notDefault(size)
        choose_spec(id, valInt(Size(size).w), valInt(Size(size).h))
    else
        nothing
    end
    cam = SDL_OpenCamera(id, spec !== nothing ? Ref(spec) : C_NULL)
    cam == C_NULL && return errorPce(c, NAME_cannotOpen, sdl_error_name())

    oc = open_camera(S_sdlcamera.cameras, c, cam)
    S_sdlcamera.cameras = oc
    c.ws_ref = oc
    addCodeReference(c)

    sdl_add_media_source(sdl_camera_tick)
    state = SDL_GetCameraPermissionState(cam)
    if state == SDL_CAMERA_PERMISSION_STATE_APPROVED
        set_status(c, NAME_open)
    elseif state == SDL_CAMERA_PERMISSION_STATE_DENIED
        set_status(c, NAME_denied)
    else
        set_status(c, NAME_waiting)
    end
    sdl_start_media_tick()

    return true
end

# PORT: sdlcamera.c ws_close_camera
@pce function ws_close_camera(c::Camera)::Nothing
    oc = c.ws_ref::Union{Nothing, open_camera}

    oc === nothing && return nothing
    if S_sdlcamera.cameras === oc
        S_sdlcamera.cameras = oc.next
    else
        pp = S_sdlcamera.cameras
        while pp !== nothing
            if pp.next === oc
                pp.next = oc.next
                break
            end
            pp = pp.next
        end
    end
    SDL_CloseCamera(oc.sdl)
    c.ws_ref = nothing
    onFlag(c, F_FREED | F_FREEING) || set_status(c, NAME_closed)
    delCodeReference(c)
end

# PORT: sdlcamera.c write_frame
"""
Append the frame, now in the texture or image of the camera, to <-writer.  The frames get the time of the camera's timestamps, which start
at the next frame of the writer.
"""
function write_frame(oc::open_camera, ts::UInt64)::Nothing
    c = oc.camera::Camera
    vw = VideoWriter(c.writer)

    if oc.writer != vw
        oc.writer = vw
        oc.writer_t0 = ts
        oc.writer_at = valInt(vw.frames) / valNum(vw.frame_rate)
    end

    at = oc.writer_at + Float64(ts - oc.writer_t0) / 1e9
    frame = notNil(c.texture) ? c.texture : c.image
    if !sendPCE(vw, NAME_append, frame, toNum(at))
        @assign c writer NIL           # do not repeat the error
    end
    return nothing
end

# PORT: sdlcamera.c deliver_frame
"Copy a frame into the texture or image of the camera, append it to the writer and run <-message"
function deliver_frame(oc::open_camera, frame::Ptr{SDL_Surface}, ts::UInt64)::Nothing
    c = oc.camera::Camera

    rc = if notNil(c.texture)
        ws_sdl_texture_set_surface(c.texture, frame)
    else
        ws_set_image_pixels(c.image, frame)
    end

    rc && notNil(c.writer) && write_frame(oc, ts)
    rc && notNil(c.message) && forwardReceiverCode(c.message, c, c)
    return nothing
end

# PORT: sdlcamera.c sdl_camera_tick
function sdl_camera_tick()::Bool
    oc = S_sdlcamera.cameras
    while oc !== nothing
        next = oc.next                 # message may close it
        c = oc.camera::Camera

        if c.status == NAME_open
            ts = Ref{UInt64}(0)
            frame = SDL_AcquireCameraFrame(oc.sdl, ts)

            if frame != C_NULL
                addCodeReference(c)
                cam = oc.sdl
                deliver_frame(oc, frame, ts[])
                SDL_ReleaseCameraFrame(cam, frame)
                delCodeReference(c)
                freeableObj(c)
            end
        end
        oc = next
    end

    return S_sdlcamera.cameras !== nothing
end

# PORT: sdlcamera.c sdl_camera_event
"Permission decisions and cameras that are unplugged"
function sdl_camera_event(event::SDL_Event)::Bool
    type = event_type(event)
    type == SDL_EVENT_CAMERA_DEVICE_APPROVED || type == SDL_EVENT_CAMERA_DEVICE_DENIED ||
        type == SDL_EVENT_CAMERA_DEVICE_REMOVED || return false

    pceMTLock()
    oc = S_sdlcamera.cameras
    while oc !== nothing
        next = oc.next

        if SDL_GetCameraID(oc.sdl) == event_as(SDL_CameraDeviceEvent, event).which
            c = oc.camera::Camera

            if type == SDL_EVENT_CAMERA_DEVICE_APPROVED
                set_status(c, NAME_open)
            elseif type == SDL_EVENT_CAMERA_DEVICE_DENIED
                set_status(c, NAME_denied)
            else                       # removed
                ws_close_camera(c)
            end
        end
        oc = next
    end
    pceMTUnlock()

    return true
end

# Testing: deliver a frame of `w` x `h` pixels of colour in one of the formats of cameras: YUY2 or MJPG, which holds a JPEG image.
# Like the MJPG of many webcams, the JPEG has no Huffman tables (DHT segments): the decoder must use the standard tables, which
# SDL's own conversion and some decoders of SDL_image do not do.

# PORT: sdlcamera.c strip_dht
"Answers the number of bytes left in `d`."
function strip_dht(d::Vector{UInt8}, len::Int)::Int
    i, o = 2, 2                        # after SOI; offsets from 0, as in C

    while i + 4 <= len && d[i + 1] == 0xff
        marker = d[i + 2]
        seglen = 2 + (Int(d[i + 3]) << 8 | Int(d[i + 4]))

        marker == 0xda && break        # start of scan: copy the rest
        if marker != 0xc4
            copyto!(d, o + 1, d, i + 1, seglen)
            o += seglen
        end
        i += seglen
    end
    copyto!(d, o + 1, d, i + 1, len - i)

    return o + (len - i)
end

# PORT: sdlcamera.c mjpg_surface
"The surface and the bytes it points to, which the caller must keep; C hands them back through `data`."
function mjpg_surface(rgb::Ptr{SDL_Surface})::Tuple{Ptr{SDL_Surface}, Vector{UInt8}}
    io = SDL_IOFromDynamicMem()
    mjpg = Ptr{SDL_Surface}(C_NULL)
    data = UInt8[]

    if io != C_NULL && IMG_SaveJPG_IO(rgb, io, false, 90)
        len = Int(SDL_GetIOSize(io))
        mem = SDL_GetPointerProperty(
            SDL_GetIOProperties(io), SDL_PROP_IOSTREAM_DYNAMIC_MEMORY_POINTER, C_NULL
        )

        if len > 0 && mem != C_NULL
            data = copy(unsafe_wrap(Array, Ptr{UInt8}(mem), len))
            len = strip_dht(data, len)
            s = unsafe_load(rgb)
            mjpg = SDL_CreateSurfaceFrom(s.w, s.h, SDL_PIXELFORMAT_MJPG, pointer(data), len)
        end
    end
    io != C_NULL && SDL_CloseIO(io)

    return (mjpg, data)
end

# PORT: sdlcamera.c ws_test_camera_frame
@pce function ws_test_camera_frame(
    c::Camera, w::Int, h::Int, colour::Colour, format::PceAny
)::status
    rgb = SDL_CreateSurface(w, h, SDL_PIXELFORMAT_XRGB8888)

    rgb == C_NULL && return false
    pixel = SDL_MapSurfaceRGB(
        rgb, valInt(getRedColour(colour)) % UInt8, valInt(getGreenColour(colour)) % UInt8,
        valInt(getBlueColour(colour)) % UInt8
    )
    SDL_FillSurfaceRect(rgb, C_NULL, pixel)

    data = UInt8[]
    if format == NAME_mjpg             # BT.709, as many webcams
        frame, data = mjpg_surface(rgb)
    else
        frame = SDL_ConvertSurfaceAndColorspace(
            rgb, SDL_PIXELFORMAT_YUY2, C_NULL, SDL_COLORSPACE_BT709_LIMITED, 0
        )
    end
    SDL_DestroySurface(rgb)
    if frame == C_NULL
        Cprintf("Cannot create %s frame: %s\n", pp(format), unsafe_string(SDL_GetError()))
        return false
    end

    oc = c.ws_ref::Union{Nothing, open_camera}
    if oc === nothing
        if S_sdlcamera.closed_camera.camera === nothing ||
            S_sdlcamera.closed_camera.camera != c
            S_sdlcamera.closed_camera = open_camera(nothing, c, C_NULL)
        end
        oc = S_sdlcamera.closed_camera
    end
    GC.@preserve data begin
        deliver_frame(oc, frame, SDL_GetTicksNS())
        SDL_DestroySurface(frame)
    end

    return true
end
