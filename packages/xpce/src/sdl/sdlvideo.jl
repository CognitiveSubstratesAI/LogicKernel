# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlvideo.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Playing and writing encoded video.  The backend (video_backend.h) decodes and encodes; this file does the threads, the queues and
# the timing, which are the same for all backends.
#
# Playing: a reader thread decodes frames ahead into a small queue and puts the audio into an SDL audio stream of the playback
# device.  The media tick (see sdlaudio.c) shows the newest frame whose time has come by swapping it into the sdl_texture of the
# video.  The surface that was shown goes back to the reader, which decodes the next frame into it, so we do not allocate while
# playing.  The time comes from the audio: the time of the last sample we gave the device minus what it has not yet played.
# Without audio, or if the audio runs dry, it comes from the system clock.  Seeking flushes the queues and makes the reader skip
# the frames and samples before the target.  The worker threads never touch xpce objects.
#
# Writing: ->append converts a frame to the pixel format of the encoder and queues it for a writer thread, so encoding does not
# block the GUI unless the encoder falls behind.  ->append_audio converts the samples to the format of the encoder and queues them
# as well.
#
# HAVE_VIDEO chooses where a video or a writer would be opened; without it nothing is ever open, and the other functions answer
# what C's empty ones answer. `errmsg[VB_ERRLEN]` is a Ref{String}. The waiting calls are `gc_safe`, see headers.jl.

# PORT: sdlvideo.c QUEUE_MIN
const QUEUE_MIN = 4                    # decoded frames ahead
# PORT: sdlvideo.c QUEUE_SIZE
const QUEUE_SIZE = 16                  # at most, waiting for audio
# PORT: sdlvideo.c QUEUE_BYTES
const QUEUE_BYTES = 64 << 20           # at most in all frames
# PORT: sdlvideo.c POOL_SIZE
const POOL_SIZE = QUEUE_SIZE + 2       # recycled surfaces
# PORT: sdlvideo.c AUDIO_AHEAD
const AUDIO_AHEAD = 0.25               # seconds of audio decoded ahead
# PORT: sdlvideo.c LIVE_AUDIO_MAX
const LIVE_AUDIO_MAX = 0.5             # live: drop audio beyond this
# PORT: sdlvideo.c WQUEUE_SIZE
const WQUEUE_SIZE = 32                 # frames and audio to encode
# PORT: sdlvideo.c INPUT_KEEP
const INPUT_KEEP = 1024 * 1024         # bytes of input kept for seeking

# PORT: sdlvideo.c qframe
mutable struct qframe
    surface::Ptr{SDL_Surface}          # a frame or NULL
    pts::Float64                       # seconds
    samples::Vector{Float32}           # if not a frame: audio
    nsamples::Int                      # sample frames in samples
end
qframe() = qframe(C_NULL, 0.0, Float32[], 0)

# PORT: sdlvideo.c surface_pool
"C's `count` is the length."
struct surface_pool
    surfaces::Vector{Ptr{SDL_Surface}}
end
surface_pool() = surface_pool(Ptr{SDL_Surface}[])

# PORT: sdlvideo.c take_pool
take_pool(p::surface_pool)::Ptr{SDL_Surface} =
    isempty(p.surfaces) ? Ptr{SDL_Surface}(C_NULL) : pop!(p.surfaces)

# PORT: sdlvideo.c put_pool
function put_pool(p::surface_pool, s::Ptr{SDL_Surface})::Nothing
    if s != C_NULL
        if length(p.surfaces) < POOL_SIZE
            push!(p.surfaces, s)
        else
            SDL_DestroySurface(s)
        end
    end
    return nothing
end

# PORT: sdlvideo.c free_pool
function free_pool(p::surface_pool)::Nothing
    while !isempty(p.surfaces)
        SDL_DestroySurface(pop!(p.surfaces))
    end
    return nothing
end

# ── PLAYING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlvideo.c video_input
"""
The data written to a video whose <-source is @nil, e.g., by Prolog using pce_open/3.  The reader reads it as a file: a read waits for the
data.  Once the video is open, the data more than INPUT_KEEP bytes before the read position is dropped, so a short seek back, which some
formats need, still works.
"""
mutable struct video_input <: WsStruct
    lock::Ptr{SDL_Mutex}
    cond::Ptr{SDL_Condition}
    buf::Vector{UInt8}
    len::Int                           # bytes in buf
    allocated::Int
    start::Int                         # position of buf[0]
    pos::Int                           # read position
    eof::Bool                          # ->close_as_file
    stop::Bool                         # the video is closed
    trim::Bool                         # drop data we passed
end

# PORT: sdlvideo.c ws_video
mutable struct ws_video <: WsStruct
    next::Union{Nothing, ws_video}     # list of open videos
    video::Video                       # the xpce object
    reader::Union{Nothing, vb_reader}
    info::vb_info
    source::Union{Nothing, String}     # file or URL
    options::Vector{String}            # name, value, ...
    want_audio::Bool                   # play the audio if there is any
    volume::Float64                    # initial gain
    interrupt::Threads.Atomic{Int}     # abort blocking calls
    input::Union{Nothing, video_input} # data written to the video
    thread::Ptr{SDL_Thread}

    lock::Ptr{SDL_Mutex}               # protects the fields below
    cond::Ptr{SDL_Condition}
    queue::Vector{qframe}
    qhead::Int
    qcount::Int
    pool::surface_pool
    stop::Bool                         # thread must stop
    opened::Bool                       # reader opened the source
    open_failed::Bool                  # it could not; see errmsg
    eof::Bool                          # reader is at the end
    failed::Bool                       # reader failed; see errmsg
    seek::Bool                         # reader must seek to seek_to
    seek_to::Float64
    skip_before::Float64               # drop frames before this time
    generation::Int                    # incremented by each seek
    queue_max::Int                     # frames we may queue
    audio::Ptr{SDL_AudioStream}        # playback stream or NULL
    audio_end::Float64                 # time after the last sample
    latency::Float64                   # seconds the device buffers
    errmsg::String
    # main thread only
    announced::Bool                    # status tells it is open
    play_on_open::Bool                 # ->play while opening
    playing::Bool                      # clock is running
    show_next::Bool                    # show the next frame now
    reported::Bool                     # error was reported
    start_ns::UInt64                   # SDL_GetTicksNS() at start_pos
    start_pos::Float64                 # position when the clock started
end
ws_video(vid::Video) = ws_video(
    nothing, vid, nothing, vb_info(), nothing, String[], false, 0.0,
    Threads.Atomic{Int}(0), nothing, C_NULL,
    C_NULL, C_NULL, [qframe() for _ in 1:QUEUE_SIZE], 0, 0, surface_pool(), false,
    false, false, false, false, false,
    0.0, 0.0, 0, 0, C_NULL, 0.0, 0.0, "", false, false, false, false, false, 0, 0.0
)

# PORT: sdlvideo.c ws_video_writer
mutable struct ws_video_writer <: WsStruct
    next::Union{Nothing, ws_video_writer} # writers with a code target
    video_writer::VideoWriter          # the xpce object
    writer::Union{Nothing, vb_writer}
    live::Bool                         # drop frames rather than wait
    width::Int                         # size of the frames
    height::Int
    format::SDL_PixelFormat            # format the encoder wants
    colorspace::SDL_Colorspace
    conv::Ptr{SDL_AudioStream}         # converts audio; NULL: no audio
    audio_channels::Int
    thread::Ptr{SDL_Thread}

    lock::Ptr{SDL_Mutex}               # protects the fields below
    cond::Ptr{SDL_Condition}
    queue::Vector{qframe}
    qhead::Int
    qcount::Int
    pool::surface_pool
    closing::Bool                      # no more frames
    done::Bool                         # the thread finished the data
    failed::Bool                       # see errmsg
    errmsg::String
    out::Vector{UInt8}                 # data for the code target
    out_len::Int
    out_allocated::Int
end
ws_video_writer(vw::VideoWriter) = ws_video_writer(
    nothing, vw, nothing, false, 0, 0, 0, 0, C_NULL, 0, C_NULL,
    C_NULL, C_NULL, [qframe() for _ in 1:WQUEUE_SIZE], 0, 0, surface_pool(), false,
    false, false, "", UInt8[], 0, 0
)

mutable struct sdlvideo_state
    have_video::Bool                   # HAVE_VIDEO
    videos::Union{Nothing, ws_video}
    code_writers::Union{Nothing, ws_video_writer}
end
const S_sdlvideo = sdlvideo_state(HAVE_VIDEO, nothing, nothing)

# PORT: sdlvideo.c new_input
"C has a branch for a failed SDL_calloc()."
new_input()::video_input =
    video_input(
        SDL_CreateMutex(), SDL_CreateCondition(), UInt8[], 0, 0, 0, 0, false, false, false
    )

# PORT: sdlvideo.c free_input
function free_input(in_::Union{Nothing, video_input})::Nothing
    if in_ !== nothing
        SDL_DestroyCondition(in_.cond)
        SDL_DestroyMutex(in_.lock)
        in_.buf = UInt8[]
    end
    return nothing
end

# PORT: sdlvideo.c stop_input
function stop_input(in_::Union{Nothing, video_input})::Nothing
    if in_ !== nothing
        SDL_LockMutex(in_.lock)
        in_.stop = true
        SDL_BroadcastCondition(in_.cond)
        SDL_UnlockMutex(in_.lock)
    end
    return nothing
end

# PORT: sdlvideo.c input_read
function input_read(in_::video_input, ptr::Ptr{Cvoid}, size::Int)::Int
    n = 0

    SDL_LockMutex(in_.lock)
    while !in_.stop && !in_.eof && in_.pos >= in_.start + in_.len
        SDL_WaitCondition(in_.cond, in_.lock)
    end

    if in_.stop
        n = -1
    else
        avail = in_.start + in_.len - in_.pos
        buf = in_.buf

        n = size < avail ? size : avail                    # 0: end of the data
        n > 0 && GC.@preserve buf unsafe_copyto!(
            Ptr{UInt8}(ptr), pointer(buf, in_.pos - in_.start + 1), n
        )
        in_.pos += n
        if in_.trim
            done = in_.pos - in_.start

            if done > 2 * INPUT_KEEP
                drop = done - INPUT_KEEP
                copyto!(buf, 1, buf, drop + 1, in_.len - drop)
                in_.len -= drop
                in_.start += drop
            end
        end
    end
    SDL_UnlockMutex(in_.lock)

    return n
end

# PORT: sdlvideo.c input_seek
"Seek within the data we have.  Seeking forward waits for the data"
function input_seek(in_::video_input, offset::Int, whence::Int)::Int
    SDL_LockMutex(in_.lock)
    to = whence == 1 ? in_.pos + offset : offset           # SEEK_CUR
    while !in_.stop && !in_.eof && to > in_.start + in_.len
        SDL_WaitCondition(in_.cond, in_.lock)
    end
    if in_.stop || to < in_.start || to > in_.start + in_.len
        to = -1
    else
        in_.pos = to
    end
    SDL_UnlockMutex(in_.lock)

    return to
end

# PORT: sdlvideo.c input_write
"C answers false when SDL_realloc() fails."
function input_write(in_::video_input, data::Vector{UInt8})::Bool
    len = length(data)

    SDL_LockMutex(in_.lock)
    if in_.len + len > in_.allocated
        size = in_.allocated != 0 ? in_.allocated : 65536

        while size < in_.len + len
            size *= 2
        end
        resize!(in_.buf, size)
        in_.allocated = size
    end
    copyto!(in_.buf, in_.len + 1, data, 1, len)
    in_.len += len
    SDL_BroadcastCondition(in_.cond)
    SDL_UnlockMutex(in_.lock)

    return true
end

"The oldest frame, taken out of the queue. C writes these three lines at each place."
function next_frame(v::ws_video)::qframe
    f = v.queue[v.qhead + 1]
    v.qhead = (v.qhead + 1) % QUEUE_SIZE
    v.qcount -= 1
    return f
end

# PORT: sdlvideo.c flush_queue
function flush_queue(v::ws_video)::Nothing
    while v.qcount > 0
        put_pool(v.pool, next_frame(v).surface)
    end
    return nothing
end

# PORT: sdlvideo.c audio_queued
"Seconds of audio the device has not yet played"
function audio_queued(v::ws_video)::Float64
    bytes = Int(SDL_GetAudioStreamQueued(v.audio))
    rate = v.info.audio_rate * v.info.audio_channels * sizeof(Float32)

    return bytes > 0 && rate > 0 ? Float64(bytes) / rate : 0.0
end

# PORT: sdlvideo.c reader_ahead
"""
True if the reader has decoded enough.  It decodes at least QUEUE_MIN frames and AUDIO_AHEAD seconds of audio ahead.  As the audio of a
frame may come later in the file, it may need more frames to get the audio.
"""
function reader_ahead(v::ws_video)::Bool
    v.info.live && return false        # never block a live source
    v.qcount >= v.queue_max && return true
    v.qcount < QUEUE_MIN && return false

    return v.audio == C_NULL || audio_queued(v) >= AUDIO_AHEAD
end

# PORT: sdlvideo.c put_audio
"Give the samples at pts to the device, dropping those before the target of a seek"
function put_audio(v::ws_video, s::vb_samples, pts::Float64)::Nothing
    ch = v.info.audio_channels
    rate = Float64(v.info.audio_rate)
    skip = 0

    if pts < 0                         # unknown
        pts = v.audio_end
    end
    if pts < v.seek_to
        skip = trunc(Int, (v.seek_to - pts) * rate)
        skip >= s.frames && return nothing
    end
    if v.info.live && audio_queued(v) > LIVE_AUDIO_MAX
        SDL_ClearAudioStream(v.audio)  # we fell behind: catch up
    end
    SDL_PutAudioStreamData(
        v.audio, view(s.data, (skip * ch + 1):(s.frames * ch)),
        (s.frames - skip) * ch * sizeof(Float32)
    )
    v.audio_end = pts + s.frames / rate
    return nothing
end

# PORT: sdlvideo.c open_reader
"Open the source in the reader thread, as opening a network stream may take a while"
function open_reader(v::ws_video)::Bool
    errmsg = Ref("")
    src = vb_source(v.source, nothing, nothing, nothing, v.options, v.interrupt)

    if v.input !== nothing
        src.read = input_read
        src.seek = input_seek
        src.closure = v.input
    end

    info = vb_info()
    r = vb_open_reader(src, v.want_audio, info, errmsg)
    if r !== nothing
        frame_bytes = div(info.width * info.height * 3, 2)

        v.queue_max = frame_bytes != 0 ? div(QUEUE_BYTES, frame_bytes) : QUEUE_SIZE
        if v.queue_max > QUEUE_SIZE
            v.queue_max = QUEUE_SIZE
        end
        if v.queue_max < QUEUE_MIN
            v.queue_max = QUEUE_MIN
        end
        v.info = info
        v.want_audio && open_audio_sdlvideo(v, v.volume)
    end

    if r !== nothing && v.input !== nothing                # we will not seek back far
        SDL_LockMutex(v.input.lock)
        v.input.trim = true
        SDL_UnlockMutex(v.input.lock)
    end

    SDL_LockMutex(v.lock)
    if r !== nothing
        v.reader = r
        v.opened = true
    else
        v.errmsg = errmsg[]
        v.open_failed = true
    end
    SDL_BroadcastCondition(v.cond)
    SDL_UnlockMutex(v.lock)

    return r !== nothing
end

# PORT: sdlvideo.c reader_thread
function reader_thread(data::Ptr{Cvoid})::Cint
    v = record_of(data)::ws_video

    open_reader(v) && read_frames(v)
    return 0
end
"The loop of reader_thread()."
function read_frames(v::ws_video)::Nothing
    errmsg = Ref("")
    reader = v.reader::vb_reader

    SDL_LockMutex(v.lock)
    while true
        while !v.stop && !v.seek && (v.eof || v.failed || reader_ahead(v))
            if v.audio != C_NULL && !v.eof && !v.failed
                SDL_WaitConditionTimeout(v.cond, v.lock, 10)       # audio drains
            else
                SDL_WaitCondition(v.cond, v.lock)
            end
        end
        v.stop && break
        if v.seek
            t = v.seek_to
            v.seek = false
            SDL_UnlockMutex(v.lock)
            ok = vb_seek(reader, t, errmsg)
            SDL_LockMutex(v.lock)
            if !ok
                v.errmsg = errmsg[]
                v.failed = true
            end
            continue
        end

        generation = v.generation
        s = Ref(take_pool(v.pool))
        samples = vb_samples(Float32[], 0)
        pts = Ref(0.0)
        SDL_UnlockMutex(v.lock)

        rc = vb_read(reader, s, samples, pts, errmsg)

        SDL_LockMutex(v.lock)
        if generation != v.generation                      # seek while decoding
            put_pool(v.pool, s[])
            continue
        end
        if rc == VB_FRAME
            if pts[] < v.skip_before
                put_pool(v.pool, s[])
            else
                if v.qcount >= v.queue_max                 # live: drop the oldest
                    put_pool(v.pool, next_frame(v).surface)
                end
                f = v.queue[(v.qhead + v.qcount) % QUEUE_SIZE + 1]
                f.surface = s[]
                f.pts = pts[]
                v.qcount += 1
            end
        elseif rc == VB_AUDIO
            put_pool(v.pool, s[])
            v.audio != C_NULL && put_audio(v, samples, pts[])
        elseif rc == VB_EOF
            put_pool(v.pool, s[])
            v.eof = true
        elseif rc == VB_ERROR
            put_pool(v.pool, s[])
            v.errmsg = errmsg[]
            v.failed = true
        end
    end
    SDL_UnlockMutex(v.lock)
    return nothing
end

# PORT: sdlvideo.c clock_position
"""
The time in the video.  While the device plays our audio, this is the time of the sample being played: the time after the last sample we
gave it minus the samples it did not take and the samples it buffers.  We remember it with the time of the system clock, so we can continue
from there if the audio runs dry.  Must be called with v->lock held.
"""
function clock_position(v::ws_video)::Float64
    v.playing || return v.start_pos

    now = SDL_GetTicksNS()
    if v.audio != C_NULL && (queued = audio_queued(v)) > 0.0
        v.start_pos = v.audio_end - queued - v.latency
        v.start_ns = now
        return v.start_pos
    end

    return v.start_pos + Float64(now - v.start_ns) / 1e9
end

# PORT: sdlvideo.c video_position
function video_position(v::ws_video)::Float64
    SDL_LockMutex(v.lock)
    pos = clock_position(v)
    SDL_UnlockMutex(v.lock)

    return pos
end

# PORT: sdlvideo.c open_audio as open_audio_sdlvideo
"Open the playback device for the audio of v.  Without a device, the video plays without sound."
function open_audio_sdlvideo(v::ws_video, volume::Float64)::Nothing
    v.info.audio_rate > 0 && ws_has_audio() || return nothing

    spec = SDL_AudioSpec(SDL_AUDIO_F32, v.info.audio_channels, v.info.audio_rate)
    v.audio = SDL_OpenAudioDeviceStream(
        SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, Ref(spec), C_NULL, C_NULL
    )
    if v.audio != C_NULL
        dev = Ref(SDL_AudioSpec(0, 0, 0))
        frames = Ref{Cint}(0)

        SDL_SetAudioStreamGain(v.audio, Float32(volume))
        if SDL_GetAudioDeviceFormat(SDL_GetAudioStreamDevice(v.audio), dev, frames) &&
            dev[].freq > 0 && frames[] > 0
            v.latency = Float64(frames[]) / dev[].freq
        end
    end
    return nothing
end

# PORT: sdlvideo.c source_name
@pce function source_name(source::PceAny)::Union{Nothing, String}
    instanceOfObject(source, GD.ClassFile) && return charArrayToFN(getOsNameFile(source))

    return charArrayToUTF8(source)
end

# PORT: sdlvideo.c is_local
is_local(source::Union{Nothing, String})::Bool =
    source !== nothing && !occursin("://", source)

# PORT: sdlvideo.c copy_options
"The options of the video as name, value, ...; C's NULL is an empty vector. C's free_options only frees them."
@pce function copy_options(vid::Video)::Vector{String}
    o = String[]

    isNil(vid.options) && return o
    @for_cell cell vid.options.attributes begin
        a = Attribute(cell.value)
        value = if isInteger(a.value)
            getv(a.value, NAME_printName, 0, PceAny[])
        else
            convert(PceAny, a.value)
        end

        push!(o, charArrayToUTF8(a.name))
        push!(o, value !== nothing ? charArrayToUTF8(value) : "")
    end

    return o
end

# PORT: sdlvideo.c no_video
@pce function no_video(obj::PceAny)::status
    return errorPce(obj, NAME_cannotOpen, CtoName("xpce was built without video support"))
end

# PORT: sdlvideo.c ws_open_video
"""
Open the video.  The reader thread opens the source.  We wait for a local file, so its size, etc. are known when we return.  A network
stream is <-status `opening` until sdl_video_tick() sees it is open.
"""
@pce function ws_open_video(vid::Video)::status
    S_sdlvideo.have_video || return no_video(vid)
    vid.ws !== nothing && return true

    v = ws_video(vid)
    if isNil(vid.source)
        v.input = new_input()
    else
        v.source = source_name(vid.source)
    end
    v.options = copy_options(vid)
    v.want_audio = vid.audio == ON && ws_has_audio()
    v.volume = valNum(vid.volume)
    v.lock = SDL_CreateMutex()
    v.cond = SDL_CreateCondition()
    v.show_next = true                 # show the first frame
    v.skip_before = -Inf
    v.thread = SDL_CreateThread(
        @cfunction(reader_thread, Cint, (Ptr{Cvoid},)), "xpce-video", record_pointer(v)
    )
    if v.thread == C_NULL
        forget_record(v)
        free_input(v.input)
        SDL_DestroyCondition(v.cond)
        SDL_DestroyMutex(v.lock)
        return errorPce(vid, NAME_cannotOpen, sdl_error_name())
    end
    v.next = S_sdlvideo.videos
    S_sdlvideo.videos = v
    vid.ws = v
    sdl_add_media_source(sdl_video_tick)
    sdl_start_media_tick()

    if is_local(v.source)
        SDL_LockMutex(v.lock)
        while !v.opened && !v.open_failed
            SDL_WaitCondition(v.cond, v.lock)
        end
        failed = v.open_failed
        errmsg = v.errmsg
        SDL_UnlockMutex(v.lock)
        if failed
            ws_close_video(vid)
            return errorPce(vid, NAME_cannotOpen, CtoName(errmsg))
        end
        v.announced = true
    end

    return true
end

# PORT: sdlvideo.c ws_write_video
"Add data written to the video, or tell it ended (data is NULL)"
@pce function ws_write_video(vid::Video, data::Union{Nothing, CharArray})::status
    S_sdlvideo.have_video || return no_video(vid)
    v = vid.ws::Union{Nothing, ws_video}
    in_ = v !== nothing ? v.input : nothing

    in_ === nothing && return errorPce(vid, NAME_notOpen)
    if data !== nothing
        bytes = sdl_data_bytes(data)
        bytes === nothing &&
            return errorPce(vid, NAME_ioError, CtoName("data is not binary"))
        input_write(in_, bytes) || return errorPce(vid, NAME_notEnoughMemory)
    else
        SDL_LockMutex(in_.lock)
        in_.eof = true
        SDL_BroadcastCondition(in_.cond)
        SDL_UnlockMutex(in_.lock)
    end

    return true
end

# PORT: sdlvideo.c ws_video_opening
"True if the reader is still opening the source"
@pce function ws_video_opening(vid::Video)::Bool
    v = vid.ws::Union{Nothing, ws_video}

    return v !== nothing && !v.announced
end

# PORT: sdlvideo.c ws_close_video
@pce function ws_close_video(vid::Video)::Nothing
    v = vid.ws::Union{Nothing, ws_video}

    v === nothing && return nothing
    if S_sdlvideo.videos === v
        S_sdlvideo.videos = v.next
    else
        pp = S_sdlvideo.videos
        while pp !== nothing
            if pp.next === v
                pp.next = v.next
                break
            end
            pp = pp.next
        end
    end
    SDL_LockMutex(v.lock)
    v.stop = true
    v.interrupt[] = 1                  # stop network I/O
    SDL_SignalCondition(v.cond)
    SDL_UnlockMutex(v.lock)
    stop_input(v.input)
    SDL_WaitThread(v.thread, C_NULL)
    forget_record(v)

    free_input(v.input)
    flush_queue(v)
    free_pool(v.pool)
    v.audio != C_NULL && SDL_DestroyAudioStream(v.audio)
    v.reader !== nothing && vb_close_reader(v.reader)
    SDL_DestroyCondition(v.cond)
    SDL_DestroyMutex(v.lock)
    vid.ws = nothing
end

# PORT: sdlvideo.c ws_play_video
@pce function ws_play_video(vid::Video)::Nothing
    v = vid.ws::Union{Nothing, ws_video}

    if v !== nothing && !v.announced
        v.play_on_open = true
        return nothing
    end
    if v !== nothing && !v.playing
        SDL_LockMutex(v.lock)
        v.start_ns = SDL_GetTicksNS()
        v.playing = true
        SDL_UnlockMutex(v.lock)
        v.audio != C_NULL && SDL_ResumeAudioStreamDevice(v.audio)
        sdl_start_media_tick()
    end
end

# PORT: sdlvideo.c ws_pause_video
@pce function ws_pause_video(vid::Video)::Nothing
    v = vid.ws::Union{Nothing, ws_video}

    if v !== nothing
        v.play_on_open = false
        if v.playing
            v.audio != C_NULL && SDL_PauseAudioStreamDevice(v.audio)
            SDL_LockMutex(v.lock)
            v.start_pos = clock_position(v)
            v.playing = false
            SDL_UnlockMutex(v.lock)
        end
    end
end

# PORT: sdlvideo.c ws_volume_video
@pce function ws_volume_video(vid::Video)::Nothing
    v = vid.ws::Union{Nothing, ws_video}

    v !== nothing && v.audio != C_NULL &&
        SDL_SetAudioStreamGain(v.audio, Float32(valNum(vid.volume)))
end

# PORT: sdlvideo.c ws_seek_video
"""
Seek to `t`.  The reader seeks to a key frame before t and drops the frames until the one that shows at t.  The next tick shows it.
"""
@pce function ws_seek_video(vid::Video, t::Float64)::Nothing
    v = vid.ws::Union{Nothing, ws_video}

    v === nothing && return nothing
    half = v.info.frame_rate > 0 ? 0.5 / v.info.frame_rate : 0.001
    if t < 0
        t = 0.0
    end

    SDL_LockMutex(v.lock)
    flush_queue(v)
    v.audio != C_NULL && SDL_ClearAudioStream(v.audio)
    v.seek = true
    v.seek_to = t
    v.skip_before = t - half
    v.audio_end = t
    v.generation += 1
    v.eof = false
    v.failed = false
    v.start_pos = t
    v.start_ns = SDL_GetTicksNS()
    SDL_SignalCondition(v.cond)
    SDL_UnlockMutex(v.lock)

    v.show_next = true
    v.reported = false
    sdl_start_media_tick()
end

# PORT: sdlvideo.c ws_video_position
@pce function ws_video_position(vid::Video)::Float64
    v = vid.ws::Union{Nothing, ws_video}

    return v !== nothing ? video_position(v) : 0.0
end

# PORT: sdlvideo.c ws_video_info
@pce function ws_video_info(vid::Video, info::video_info)::Bool
    v = vid.ws::Union{Nothing, ws_video}

    (v === nothing || !v.announced) && return false
    info.live = v.info.live
    info.width = v.info.width
    info.height = v.info.height
    info.frame_rate = v.info.frame_rate
    info.duration = v.info.duration
    info.codec = v.info.codec
    info.audio_codec = v.info.audio_codec
    info.audio_rate = v.info.audio_rate
    info.audio_channels = v.info.audio_channels
    info.playing_audio = v.audio != C_NULL

    return true
end

# PORT: sdlvideo.c ws_video_frame_image
"The frame at `at` as an image, e.g., for a thumbnail.  This uses a reader of its own, so it does not disturb playing."
@pce function ws_video_frame_image(vid::Video, at::Float64)::Union{Nothing, Image}
    if !S_sdlvideo.have_video
        no_video(vid)
        return nothing
    end
    errmsg = Ref("")
    info = vb_info()

    if isNil(vid.source)
        errorPce(vid, NAME_cannotOpen, CtoName("no thumbnails of written data"))
        return nothing
    end

    src = vb_source(source_name(vid.source), nothing, nothing, nothing, String[], nothing)
    r = vb_open_reader(src, false, info, errmsg)
    frame, shown = Ref(Ptr{SDL_Surface}(C_NULL)), Ptr{SDL_Surface}(C_NULL)
    image = nothing

    if r === nothing
        errorPce(vid, NAME_cannotOpen, CtoName(errmsg[]))
        return nothing
    end

    half = info.frame_rate > 0 ? 0.5 / info.frame_rate : 0.001
    samples = vb_samples(Float32[], 0)
    pts = Ref(0.0)
    rc = VB_EOF
    if at <= 0 || vb_seek(r, at, errmsg)
        while (rc = vb_read(r, frame, samples, pts, errmsg)) == VB_FRAME
            shown, frame[] = frame[], shown                # keep the last frame
            pts[] >= at - half && break
        end
    else
        rc = VB_ERROR
    end

    if rc == VB_ERROR
        errorPce(vid, NAME_ioError, CtoName(errmsg[]))
    elseif shown != C_NULL
        image = Image(newObject(GD.ClassImage, NIL, ONE, ONE, NAME_pixmap))
        if !ws_set_image_pixels(image, shown)
            doneObject(image)
            image = nothing
        end
    end
    frame[] != C_NULL && SDL_DestroySurface(frame[])
    shown != C_NULL && SDL_DestroySurface(shown)
    vb_close_reader(r)

    return image
end

# PORT: sdlvideo.c tick_video
"Show the frame that is due, if any.  Returns true if v needs more ticks."
function tick_video(v::ws_video)::Bool
    vid = v.video
    show = Ptr{SDL_Surface}(C_NULL)
    errmsg = ""

    if !v.announced                    # opening a network stream
        SDL_LockMutex(v.lock)
        opened = v.opened
        open_failed = v.open_failed
        errmsg = v.errmsg
        SDL_UnlockMutex(v.lock)

        if open_failed
            ws_close_video(vid)        # frees v
            setStatusVideo(vid, NAME_closed)
            errorPce(vid, NAME_cannotOpen, CtoName(errmsg))
            return false
        end
        opened || return true
        v.announced = true
        if v.play_on_open
            v.play_on_open = false
            ws_play_video(vid)
            setStatusVideo(vid, NAME_playing)
        else
            setStatusVideo(vid, NAME_paused)
        end
    end

    SDL_LockMutex(v.lock)
    if v.show_next
        if v.qcount > 0
            if v.info.live             # the clock starts at this frame
                v.start_pos = v.queue[v.qhead + 1].pts
                v.start_ns = SDL_GetTicksNS()
            end
            show = next_frame(v).surface
            v.show_next = false
        end
    elseif v.playing
        if !v.info.live && v.qcount == 0 && !v.eof && !v.failed &&
            (v.audio == C_NULL || audio_queued(v) == 0.0)
            v.start_ns = SDL_GetTicksNS()                  # waiting for data: hold the clock
        end
        now = clock_position(v)
        while v.qcount > 0 && v.queue[v.qhead + 1].pts <= now
            put_pool(v.pool, show)     # late: drop
            show = next_frame(v).surface
        end
    end
    show != C_NULL && SDL_SignalCondition(v.cond)
    ended =
        v.eof && v.qcount == 0 && !v.seek && (v.audio == C_NULL || audio_queued(v) == 0.0)
    failed = v.failed && v.qcount == 0 && !v.reported
    if failed
        errmsg = v.errmsg
    end
    SDL_UnlockMutex(v.lock)

    if show != C_NULL
        old = ws_sdl_texture_swap_surface(vid.texture, show)

        SDL_LockMutex(v.lock)
        put_pool(v.pool, old)
        SDL_UnlockMutex(v.lock)
    end

    if failed
        v.reported = true
        v.playing = false
        setStatusVideo(vid, NAME_paused)
        errorPce(vid, NAME_ioError, CtoName(errmsg))
    elseif ended && v.playing && show == C_NULL
        if vid.loop == ON && !v.info.live
            ws_seek_video(vid, 0.0)
        else
            v.start_pos = video_position(v)
            v.playing = false
            setStatusVideo(vid, NAME_finished)
            notNil(vid.message) && forwardReceiverCode(vid.message, vid, vid)
        end
    end

    return v.playing || v.show_next || !v.announced
end

# PORT: sdlvideo.c sdl_video_tick
function sdl_video_tick()::Bool
    active = false

    v = S_sdlvideo.videos
    while v !== nothing
        next = v.next                  # message may close it
        vid = v.video

        addCodeReference(vid)
        tick_video(v) && (active = true)
        delCodeReference(vid)
        freeableObj(vid)
        v = next
    end

    return active
end

# ── WRITING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlvideo.c out_write
"The encoded data for a code target.  The writer thread adds it; the media tick gives it to the code."
function out_write(w::ws_video_writer, data::Ptr{Cvoid}, len::Int)::Bool
    SDL_LockMutex(w.lock)
    if w.out_len + len > w.out_allocated
        size = w.out_allocated != 0 ? w.out_allocated : 65536

        while size < w.out_len + len
            size *= 2
        end
        resize!(w.out, size)
        w.out_allocated = size
    end
    out = w.out
    len > 0 &&
        GC.@preserve out unsafe_copyto!(pointer(out, w.out_len + 1), Ptr{UInt8}(data), len)
    w.out_len += len
    SDL_UnlockMutex(w.lock)

    return true
end

# PORT: sdlvideo.c deliver_out
"Run the code target with the data that is ready"
function deliver_out(w::ws_video_writer)::Nothing
    vw = w.video_writer

    SDL_LockMutex(w.lock)
    data = w.out
    len = w.out_len
    w.out = UInt8[]
    w.out_len = w.out_allocated = 0
    SDL_UnlockMutex(w.lock)

    if len > 0 && instanceOfObject(vw.target, GD.ClassCode)
        str = PceString()

        str_set_n_ascii(str, len, resize!(data, len))
        ca = StringToScratchCharArray(str)
        forwardReceiverCode(vw.target, vw, ca)
        doneScratchCharArray(ca)
    end
    return nothing
end

# PORT: sdlvideo.c sdl_video_writer_tick
function sdl_video_writer_tick()::Bool
    w = S_sdlvideo.code_writers
    while w !== nothing
        next = w.next                  # code may close it
        vw = w.video_writer

        addCodeReference(vw)
        deliver_out(w)
        delCodeReference(vw)
        freeableObj(vw)
        w = next
    end

    return S_sdlvideo.code_writers !== nothing
end

# PORT: sdlvideo.c writer_thread
function writer_thread(data::Ptr{Cvoid})::Cint
    write_frames(record_of(data)::ws_video_writer)
    return 0
end
"The body of writer_thread()."
function write_frames(w::ws_video_writer)::Nothing
    errmsg = Ref("")
    writer = w.writer::vb_writer

    SDL_LockMutex(w.lock)
    while true
        while w.qcount == 0 && !w.closing
            SDL_WaitCondition(w.cond, w.lock)
        end
        w.qcount == 0 && break         # closing

        f = w.queue[w.qhead + 1]
        surface = f.surface
        ok = true
        SDL_UnlockMutex(w.lock)

        if !w.failed
            ok = if surface != C_NULL
                vb_write_frame(writer, surface, f.pts, errmsg)
            else
                vb_write_audio(writer, f.samples, f.nsamples, errmsg)
            end
        end
        f.samples = Float32[]

        SDL_LockMutex(w.lock)
        w.qhead = (w.qhead + 1) % WQUEUE_SIZE
        w.qcount -= 1
        put_pool(w.pool, surface)
        if !ok && !w.failed
            w.errmsg = errmsg[]
            w.failed = true
        end
        SDL_SignalCondition(w.cond)
    end
    SDL_UnlockMutex(w.lock)

    ok = vb_close_writer(writer, errmsg)
    w.writer = nothing
    SDL_LockMutex(w.lock)
    if !ok && !w.failed
        w.errmsg = errmsg[]
        w.failed = true
    end
    w.done = true
    SDL_UnlockMutex(w.lock)
    return nothing
end

"What ws_open_video_writer() asks of the backend."
@pce function writer_spec(vw::VideoWriter)::vb_wspec
    number(x) = isNil(x) ? 0 : valInt(x)
    return vb_wspec(
        valInt(vw.size.w) & ~1,        # 4:2:0 needs even sizes
        valInt(vw.size.h) & ~1,
        valNum(vw.frame_rate),
        isNil(vw.codec) ? nothing : nameToUTF8(vw.codec),
        isNil(vw.quality) ? -1 : valInt(vw.quality),
        number(vw.audio_frequency),
        number(vw.audio_channels),
        nothing,
        isNil(vw.format) ? nothing : nameToUTF8(vw.format),
        vw.live == ON,
        number(vw.bitrate),
        nothing,
        nothing
    )
end

# PORT: sdlvideo.c ws_open_video_writer
@pce function ws_open_video_writer(vw::VideoWriter)::status
    S_sdlvideo.have_video || return no_video(vw)
    vw.ws !== nothing && return true

    w = ws_video_writer(vw)
    errmsg = Ref("")
    spec = writer_spec(vw)
    code = instanceOfObject(vw.target, GD.ClassCode)

    if spec.width < 2 || spec.height < 2
        return errorPce(vw, NAME_cannotOpen, CtoName("frames are too small"))
    end
    w.live = spec.live
    w.lock = SDL_CreateMutex()
    if code
        spec.write = out_write
        spec.closure = w
    end
    format, colorspace = Ref{SDL_PixelFormat}(0), Ref{SDL_Colorspace}(0)
    w.writer = vb_open_writer(
        code ? nothing : source_name(vw.target), spec, format, colorspace, errmsg
    )
    w.format, w.colorspace = format[], colorspace[]
    if w.writer === nothing
        SDL_DestroyMutex(w.lock)
        return errorPce(vw, NAME_cannotOpen, CtoName(errmsg[]))
    end
    w.width = spec.width
    w.height = spec.height
    w.cond = SDL_CreateCondition()
    if spec.audio_rate > 0
        to = SDL_AudioSpec(SDL_AUDIO_F32, spec.audio_channels, spec.audio_rate)
        w.conv = SDL_CreateAudioStream(Ref(to), Ref(to))
        w.audio_channels = spec.audio_channels
    end
    w.thread = SDL_CreateThread(
        @cfunction(writer_thread, Cint, (Ptr{Cvoid},)),
        "xpce-video-writer",
        record_pointer(w)
    )
    if w.thread == C_NULL
        forget_record(w)
        vb_close_writer(w.writer, errmsg)
        SDL_DestroyCondition(w.cond)
        SDL_DestroyMutex(w.lock)
        return errorPce(vw, NAME_cannotOpen, sdl_error_name())
    end
    vw.ws = w
    if code
        w.next = S_sdlvideo.code_writers
        S_sdlvideo.code_writers = w
        sdl_add_media_source(sdl_video_writer_tick)
        sdl_start_media_tick()
    end

    @assign vw codec UTF8ToName(spec.codec)
    if spec.audio_rate > 0
        @assign vw audio_frequency toInt(spec.audio_rate)
        @assign vw audio_channels toInt(spec.audio_channels)
        @assign vw audio_codec UTF8ToName(spec.audio_codec)
    end

    return true
end

# PORT: sdlvideo.c enqueue_item
"Add an item to the queue of the writer thread, waiting if it is full. Called with w->lock held."
function enqueue_item(
    w::ws_video_writer, s::Ptr{SDL_Surface}, pts::Float64, samples::Vector{Float32},
    nsamples::Int
)::Bool
    while w.qcount == WQUEUE_SIZE && !w.failed
        SDL_WaitCondition(w.cond, w.lock)                  # the encoder falls behind
    end
    w.failed && return false

    f = w.queue[(w.qhead + w.qcount) % WQUEUE_SIZE + 1]
    f.surface = s
    f.pts = pts
    f.samples = samples
    f.nsamples = nsamples
    w.qcount += 1
    SDL_SignalCondition(w.cond)

    return true
end

# PORT: sdlvideo.c queue_converted
"Queue the samples the converter has ready"
function queue_converted(w::ws_video_writer)::Bool
    avail = Int(SDL_GetAudioStreamAvailable(w.conv))
    frame = w.audio_channels * sizeof(Float32)

    avail < frame && return true

    samples = Vector{Float32}(undef, cld(avail, sizeof(Float32)))
    got = Int(SDL_GetAudioStreamData(w.conv, samples, avail))
    got < 0 && return false
    SDL_LockMutex(w.lock)
    ok = enqueue_item(w, Ptr{SDL_Surface}(C_NULL), 0.0, samples, div(got, frame))
    SDL_UnlockMutex(w.lock)

    return ok
end

# PORT: sdlvideo.c ws_append_audio_video_writer
"Add samples of `format` at `rate` with `channels` to the audio"
@pce function ws_append_audio_video_writer(
    vw::VideoWriter, data::CharArray, format::PceAny, rate::Int, channels::Int
)::status
    w = vw.ws::Union{Nothing, ws_video_writer}

    w === nothing && return false
    w.conv == C_NULL && return errorPce(vw, NAME_ioError, CtoName("the video has no audio"))
    bytes = sdl_data_bytes(data)
    bytes === nothing && return errorPce(vw, NAME_ioError, CtoName("data is not binary"))

    from = SDL_AudioSpec(sdl_audio_format(format), channels, rate)
    ok =
        SDL_SetAudioStreamFormat(w.conv, Ref(from), C_NULL) &&
        SDL_PutAudioStreamData(w.conv, bytes, length(bytes))
    ok || return errorPce(vw, NAME_ioError, sdl_error_name())
    if !queue_converted(w)
        return errorPce(vw, NAME_ioError, w.failed ? CtoName(w.errmsg) : sdl_error_name())
    end

    return true
end

# PORT: sdlvideo.c convert_frame
function convert_frame(
    w::ws_video_writer, src::Ptr{SDL_Surface}, dst::Ptr{SDL_Surface}
)::Bool
    s, d = unsafe_load(src), unsafe_load(dst)
    return SDL_ConvertPixelsAndColorspace(
        w.width, w.height, s.format, SDL_GetSurfaceColorspace(src), 0, s.pixels, s.pitch,
        d.format, w.colorspace, 0, d.pixels, d.pitch
    )
end

# PORT: sdlvideo.c encoder_frame
"""
Make a surface of the size and pixel format of the encoder from `src`.  A frame of another size is scaled.  SDL converts YUV to YUV only if
the colorspace is the same, e.g., not from the BT.709 of a webcam to the BT.601 of a small video: such a frame goes through RGB.
"""
function encoder_frame(
    w::ws_video_writer, src::Ptr{SDL_Surface}, dst::Ptr{SDL_Surface}
)::Ptr{SDL_Surface}
    rgb = Ptr{SDL_Surface}(C_NULL)

    if dst != C_NULL
        d = unsafe_load(dst)
        if d.w != w.width || d.h != w.height || d.format != w.format
            SDL_DestroySurface(dst)
            dst = Ptr{SDL_Surface}(C_NULL)
        end
    end
    if dst == C_NULL
        dst = SDL_CreateSurface(w.width, w.height, w.format)
        dst == C_NULL && return C_NULL
    end

    s = unsafe_load(src)
    same_size = s.w == w.width && s.h == w.height
    same_size && convert_frame(w, src, dst) && @goto out

    rgb = SDL_CreateSurface(w.width, w.height, SDL_PIXELFORMAT_ARGB8888)
    rgb == C_NULL && @goto error
    if same_size
        r = unsafe_load(rgb)
        SDL_ConvertPixelsAndColorspace(
            s.w, s.h, s.format, SDL_GetSurfaceColorspace(src), 0, s.pixels, s.pitch,
            r.format, SDL_COLORSPACE_SRGB, 0, r.pixels, r.pitch
        ) || @goto error
    else
        tmp = src

        if SDL_ISPIXELFORMAT_FOURCC(s.format)
            tmp = SDL_ConvertSurface(src, SDL_PIXELFORMAT_ARGB8888)
            tmp == C_NULL && @goto error
        end
        ok = SDL_BlitSurfaceScaled(tmp, C_NULL, rgb, C_NULL, SDL_SCALEMODE_LINEAR)
        tmp != src && SDL_DestroySurface(tmp)
        ok || @goto error
    end
    convert_frame(w, rgb, dst) || @goto error

    @label out
    rgb != C_NULL && SDL_DestroySurface(rgb)
    SDL_SetSurfaceColorspace(dst, w.colorspace)
    return dst

    @label error
    rgb != C_NULL && SDL_DestroySurface(rgb)
    SDL_DestroySurface(dst)
    return C_NULL
end

# PORT: sdlvideo.c ws_append_video_writer
@pce function ws_append_video_writer(
    vw::VideoWriter, src::Ptr{SDL_Surface}, pts::Float64
)::status
    w = vw.ws::Union{Nothing, ws_video_writer}

    w === nothing && return false

    SDL_LockMutex(w.lock)
    failed = w.failed
    full = w.live && w.qcount == WQUEUE_SIZE
    s = failed || full ? Ptr{SDL_Surface}(C_NULL) : take_pool(w.pool)
    SDL_UnlockMutex(w.lock)
    failed && return errorPce(vw, NAME_ioError, CtoName(w.errmsg))
    if full                            # live: drop rather than wait
        @assign vw dropped add(vw.dropped, ONE)
        return true
    end
    s = encoder_frame(w, src, s)
    s == C_NULL && return errorPce(vw, NAME_ioError, sdl_error_name())

    SDL_LockMutex(w.lock)
    ok = enqueue_item(w, s, pts, Float32[], 0)
    ok || put_pool(w.pool, s)
    SDL_UnlockMutex(w.lock)
    ok || return errorPce(vw, NAME_ioError, CtoName(w.errmsg))

    return true
end

# PORT: sdlvideo.c ws_close_video_writer
"Encode the queued frames and finish the file"
@pce function ws_close_video_writer(vw::VideoWriter)::status
    w = vw.ws::Union{Nothing, ws_video_writer}

    w === nothing && return true
    if w.conv != C_NULL                # samples held back by resampling
        SDL_FlushAudioStream(w.conv)
        queue_converted(w)
        SDL_DestroyAudioStream(w.conv)
        w.conv = C_NULL
    end
    SDL_LockMutex(w.lock)
    w.closing = true
    SDL_SignalCondition(w.cond)
    SDL_UnlockMutex(w.lock)
    while true                         # deliver the data while it ends
        deliver_out(w)
        SDL_LockMutex(w.lock)
        done = w.done
        SDL_UnlockMutex(w.lock)
        done && break
        SDL_Delay(2)
    end
    SDL_WaitThread(w.thread, C_NULL)
    forget_record(w)
    deliver_out(w)
    if S_sdlvideo.code_writers === w
        S_sdlvideo.code_writers = w.next
    else
        pp = S_sdlvideo.code_writers
        while pp !== nothing
            if pp.next === w
                pp.next = w.next
                break
            end
            pp = pp.next
        end
    end

    failed = w.failed
    errmsg = w.errmsg
    free_pool(w.pool)
    SDL_DestroyCondition(w.cond)
    SDL_DestroyMutex(w.lock)
    vw.ws = nothing

    failed && return errorPce(vw, NAME_ioError, CtoName(errmsg))
    return true
end

# ── CAPABILITIES ────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlvideo.c add_codec
add_codec(name::String, closure::Chain)::Nothing =
    (appendChain(closure, CtoName(name)); nothing)

# PORT: sdlvideo.c ws_video_codecs
@pce function ws_video_codecs(encode::Bool)::Chain
    ch = Chain(answerObject(GD.ClassChain))

    S_sdlvideo.have_video && vb_codecs(encode, add_codec, ch)

    return ch
end

# PORT: sdlvideo.c ws_video_backend
"The name, or @nil if there is none."
function ws_video_backend()::PceAny
    S_sdlvideo.have_video || return NIL
    return CtoName(
        if Sys.iswindows()
            "media_foundation"
        elseif Sys.isapple()
            "avfoundation"
        else
            "ffmpeg"
        end
    )
end
