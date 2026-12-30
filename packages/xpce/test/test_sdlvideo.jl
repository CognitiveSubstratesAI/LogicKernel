# ORIGINAL: test of packages/xpce/src/sdl/sdlvideo.jl. The expected values are worked out from sdlvideo.c. The backend is a
# script of answers, the threads run where they are created or not at all, the clock is a number.
include("booted_media.jl")
fakeable(
    :SDL_BlitSurfaceScaled, :SDL_ClearAudioStream, :SDL_ConvertPixelsAndColorspace,
    :SDL_ConvertSurface,
    :SDL_CreateAudioStream, :SDL_DestroyAudioStream, :SDL_FlushAudioStream,
    :SDL_GetAudioStreamAvailable,
    :SDL_GetAudioStreamData, :SDL_GetAudioStreamQueued, :SDL_GetSurfaceColorspace,
    :SDL_PauseAudioStreamDevice,
    :SDL_PutAudioStreamData, :SDL_ResumeAudioStreamDevice, :SDL_SetAudioStreamFormat,
    :SDL_SetSurfaceColorspace,
    :forwardReceiverCode, :sdl_add_media_source, :sdl_start_media_tick, :setStatusVideo,
    :vb_close_reader, :vb_close_writer,
    :vb_codecs, :vb_open_reader, :vb_open_writer, :vb_read, :vb_seek, :vb_write_audio,
    :vb_write_frame, :ws_has_audio,
    :ws_sdl_texture_swap_surface
)
mutable struct script_reader <: X.vb_reader end
mutable struct script_writer <: X.vb_writer end
const S = X.S_sdlvideo
const STREAM = Ptr{X.SDL_AudioStream}(64)
const QUEUED = Ref(0)                  # bytes the device has not played
fake(:SDL_GetAudioStreamQueued, s -> Cint(QUEUED[]))
fake(:ws_has_audio, () -> false)
foreach(f -> fake(f, (args...) -> nothing), (:sdl_add_media_source, :sdl_start_media_tick))
fakenote(:vb_close_reader)
fakenote(:setStatusVideo, true)
statuses() = [str(c[3]) for c in drawn() if c[1] === :setStatusVideo]

function a_video(source="film.mp4")
    vid = placed(X.Video, :ClassVideo)
    vid.source = source === nothing ? X.NIL : name(source)
    vid.loop, vid.audio, vid.message, vid.options = X.OFF, X.ON, X.NIL, X.NIL
    vid.volume = X.toNum(1.0)
    return vid
end
function a_player(; rate=0, channels=0, audio=false)
    v = X.ws_video(a_video())
    v.info.audio_rate, v.info.audio_channels = rate, channels
    audio && (v.audio = STREAM)
    v.queue_max = X.QUEUE_SIZE
    return v
end
"Puts a frame at the end of the queue of `v`."
function queue_frame(v, pts)
    f = v.queue[(v.qhead + v.qcount) % X.QUEUE_SIZE + 1]
    f.surface, f.pts = a_surface(2, 2), pts
    v.qcount += 1
    return f.surface
end

@testset "surface_pool (sdlvideo.c:84-109)" begin
    p = X.surface_pool()
    @test X.take_pool(p) == NO_SURFACE
    all_ = [a_surface(1, 1) for _ in 1:19]
    X.put_pool(p, NO_SURFACE)
    foreach(s -> X.put_pool(p, s), all_)
    @test length(p.surfaces) == 18 && !(all_[19] in LIVING)            # QUEUE_SIZE+2
    @test X.take_pool(p) == all_[18]
    drop_surface(all_[18])
    X.free_pool(p)
    @test isempty(p.surfaces) && isempty(LIVING)
end

function take(in_, n)
    b = zeros(UInt8, n)
    k = GC.@preserve b X.input_read(in_, Ptr{Cvoid}(pointer(b)), n)
    return k, b[1:max(k, 0)]
end
@testset "written data (sdlvideo.c:163-291)" begin
    in_ = X.new_input()
    @test X.input_write(in_, collect(0x01:0x0a)) && (in_.len, in_.allocated) == (10, 65536)
    @test take(in_, 4) == (4, 0x01:0x04)
    @test X.input_seek(in_, 2, 1) == 6 && X.input_seek(in_, -1, 0) == -1 && in_.pos == 6
    @test take(in_, 10) == (4, 0x07:0x0a)
    fake(:SDL_WaitCondition, (c, l) -> X.input_write(in_, [0x0b, 0x0c]))   # a read waits for the data
    @test take(in_, 4) == (2, [0x0b, 0x0c])
    @test X.input_seek(in_, 14, 0) == 14                                    # and so does seeking forward
    in_.eof = true
    @test take(in_, 4) == (0, UInt8[]) && X.input_seek(in_, 15, 0) == -1 &&
        X.input_seek(in_, 1, 0) == 1
    X.stop_input(in_)
    @test take(in_, 4) == (-1, UInt8[]) && X.input_seek(in_, 1, 0) == -1
    @test X.stop_input(nothing) === nothing && X.free_input(nothing) === nothing

    # more than 2*INPUT_KEEP passed: INPUT_KEEP bytes before the position stay
    K = 1024 * 1024
    data = [i % 251 % UInt8 for i in 0:(3K - 1)]
    in_ = X.new_input()
    X.input_write(in_, data)
    @test in_.allocated == 4K
    in_.trim = true
    take(in_, 2K)
    @test (in_.start, in_.len) == (0, 3K)
    take(in_, 1)
    @test (in_.start, in_.len, in_.pos) == (K + 1, 2K - 1, 2K + 1)
    @test X.input_seek(in_, K, 0) == -1 && X.input_seek(in_, K + 1, 0) == K + 1
    @test take(in_, 3) == (3, data[(K + 2):(K + 4)])
    fake(:SDL_WaitCondition, (args...) -> error("this wait would never end"))
end

@testset "audio and the clock (sdlvideo.c:302-352, 495-529)" begin
    put, cleared = [], Ref(0)
    fake(
        :SDL_PutAudioStreamData, (s, data, n) -> (push!(put, (collect(data), Int(n))); true)
    )
    fake(:SDL_ClearAudioStream, s -> (cleared[] += 1; true))
    v = a_player(; rate=100, channels=2, audio=true)                   # 800 bytes a second
    QUEUED[] = 400
    @test X.audio_queued(v) == 0.5
    v.info.audio_rate = 0
    @test X.audio_queued(v) == 0.0
    v.info.audio_rate = 100

    v.qcount = 3
    @test !X.reader_ahead(v)                                           # at least QUEUE_MIN
    v.qcount = 4
    @test X.reader_ahead(v)
    QUEUED[] = 199                                                     # under AUDIO_AHEAD, 0.25 seconds
    @test !X.reader_ahead(v)
    QUEUED[] = 200
    @test X.reader_ahead(v)
    QUEUED[] = 0
    v.qcount = v.queue_max
    @test X.reader_ahead(v)
    v.info.live = true
    @test !X.reader_ahead(v)
    v.info.live = false
    v.qcount = 0

    s = X.vb_samples(Float32.(1:8), 4)
    v.audio_end = 1.0
    X.put_audio(v, s, -1.0)                                            # unknown: after the last sample
    @test put == [(Float32.(1:8), 32)] && v.audio_end == 1.04
    empty!(put)
    v.seek_to = 1.025
    X.put_audio(v, s, 1.0)                                             # 2 of the 4 are before the target
    @test put == [(Float32.(5:8), 16)] && v.audio_end == 1.04
    v.seek_to = 1.05
    X.put_audio(v, s, 1.0)
    @test length(put) == 1 && cleared[] == 0
    v.info.live, v.seek_to, QUEUED[] = true, 0.0, 400
    X.put_audio(v, s, 1.0)
    @test cleared[] == 0
    QUEUED[] = 408                                                     # more than LIVE_AUDIO_MAX
    X.put_audio(v, s, 1.0)
    @test cleared[] == 1

    v.start_pos, v.start_ns, NOW[] = 5.0, 1_000_000_000, 3_000_000_000
    @test X.clock_position(v) == 5.0
    v.playing = true
    QUEUED[] = 0
    @test X.clock_position(v) == 7.0 && X.video_position(v) == 7.0
    v.audio_end, v.latency, QUEUED[] = 10.0, 0.25, 400
    @test X.clock_position(v) == 9.25 && (v.start_pos, v.start_ns) == (9.25, 3_000_000_000)
    QUEUED[] = 0
end

@testset "the reader thread (sdlvideo.c:360-492)" begin
    asked = []
    opens(w, h) = fake(
        :vb_open_reader,
        (src, audio, info, err) -> begin
            push!(asked, (src.url, src.options, audio, src.read === X.input_read, src.closure))
            info.width, info.height = w, h
            return script_reader()
        end
    )
    # QUEUE_BYTES over the bytes of a frame, between QUEUE_MIN and QUEUE_SIZE
    for (w, h, n) in ((640, 480, 16), (3000, 2000, 7), (4096, 4096, 4), (0, 0, 16))
        opens(w, h)
        v = a_player()
        v.source = "film.mp4"
        @test X.open_reader(v) && v.opened && v.queue_max == n && v.info.width == w
    end
    @test asked[1] == ("film.mp4", String[], false, false, nothing)
    v = a_player()
    v.input = X.new_input()
    @test X.open_reader(v) && v.input.trim &&
        last(asked) == (nothing, String[], false, true, v.input)
    fake(:vb_open_reader, (src, audio, info, err) -> (err[]="bad"; nothing))
    v = a_player()
    @test !X.open_reader(v) && v.open_failed && !v.opened && v.errmsg == "bad"

    # what vb_read() answers, one after the other; the thread is stopped where it waits
    steps = []
    fake(:vb_read, (r, s, samples, pts, err) -> popfirst!(steps)(s, samples, pts, err))
    stops(v) = fake(:SDL_WaitCondition, (c, l) -> (v.stop=true; nothing))
    frame(at) =
        (s, samples, pts, err) ->
            (s[] == NO_SURFACE && (s[] = a_surface(2, 2)); pts[]=at; X.VB_FRAME)
    v = a_player()
    v.reader, v.skip_before = script_reader(), 0.5
    append!(
        steps, [frame(0.25), frame(0.5), frame(0.75), (s, samples, pts, err) -> X.VB_EOF]
    )
    stops(v)
    X.read_frames(v)
    @test [f.pts for f in v.queue[1:v.qcount]] == [0.5, 0.75] && v.eof && !v.failed &&
        isempty(steps)
    @test isempty(v.pool.surfaces)                                     # the dropped frame was used again
    X.flush_queue(v)
    @test v.qcount == 0 && length(v.pool.surfaces) == 2

    # live: the oldest is dropped; an error ends the reading
    v = a_player()
    v.reader, v.queue_max, v.info.live = script_reader(), 4, true
    append!(
        steps, [frame.(1.0:5.0); (s, samples, pts, err) -> (err[]="broken"; X.VB_ERROR)]
    )
    stops(v)
    X.read_frames(v)
    @test v.qcount == 4 && [v.queue[(v.qhead + i) % 16 + 1].pts for i in 0:3] == 2:5
    @test v.failed && v.errmsg == "broken" && !v.eof

    # a seek first; a frame that was being decoded during another seek goes to the pool
    v = a_player()
    v.reader, v.seek, v.seek_to = script_reader(), true, 3.0
    fake(:vb_seek, (r, t, err) -> (push!(asked, t); true))
    append!(
        steps,
        [
            (s, samples, pts, err) -> (v.generation += 1; frame(9.0)(s, samples, pts, err)),
            (s, samples, pts, err) -> X.VB_EOF
        ]
    )
    stops(v)
    X.read_frames(v)
    @test last(asked) == 3.0 && !v.seek && v.qcount == 0 && length(v.pool.surfaces) == 1
    v = a_player()
    v.reader, v.seek = script_reader(), true
    fake(:vb_seek, (r, t, err) -> (err[]="no seek"; false))
    stops(v)
    X.read_frames(v)
    @test v.failed && v.errmsg == "no seek"
end

@testset "open, play and close (sdlvideo.c:553-865)" begin
    S.have_video = true
    foreach(drop_surface, collect(LIVING))
    fake(
        :vb_open_reader,
        (src, audio, info, err) -> begin
            info.width, info.height, info.frame_rate, info.codec = 640, 480, 25.0, "h264"
            return script_reader()
        end
    )
    runs = Ref(true)
    fake(
        :SDL_CreateThread,
        (f, n, data) -> (runs[] && X.open_reader(X.record_of(data)); A_THREAD)
    )
    vid = a_video()
    @test X.ws_open_video(vid) && S.videos === vid.ws && X.ws_open_video(vid) &&
        !X.ws_video_opening(vid)
    v = vid.ws
    @test v.source == "film.mp4" && v.skip_before == -Inf && v.show_next && !v.want_audio
    info = X.video_info()
    @test X.ws_video_info(vid, info) &&
        (info.width, info.codec, info.playing_audio) == (640, "h264", false)
    NOW[] = 7
    X.ws_play_video(vid)
    @test v.playing && v.start_ns == 7
    NOW[] = 1_000_000_007
    X.ws_pause_video(vid)
    @test !v.playing && v.start_pos == 1.0 && X.ws_video_position(vid) == 1.0

    generation = v.generation
    queue_frame(v, 0.0)
    v.eof = v.failed = true
    X.ws_seek_video(vid, -3.0)
    @test v.seek && v.seek_to == 0.0 && v.skip_before == -0.02 &&
        v.generation == generation + 1 && v.qcount == 0
    @test !v.eof && !v.failed && v.start_pos == 0.0

    other = a_video("http://film")                                     # is not waited for
    runs[] = false
    @test X.ws_open_video(other) && X.ws_video_opening(other) && S.videos === other.ws &&
        !X.ws_video_info(other, info)
    X.ws_play_video(other)
    @test other.ws.play_on_open && !other.ws.playing
    X.ws_pause_video(other)
    @test !other.ws.play_on_open
    drawn()
    X.ws_close_video(vid)
    @test vid.ws === nothing && S.videos === other.ws && other.ws.next === nothing &&
        v.interrupt[] == 1 && v.stop
    @test first.(drawn()) == [:vb_close_reader] && isempty(LIVING)
    X.ws_close_video(other)
    @test S.videos === nothing && X.ws_close_video(vid) === nothing &&
        X.ws_video_position(vid) == 0.0

    runs[] = true
    fake(:vb_open_reader, (src, audio, info, err) -> (err[]="bad"; nothing))
    @test !X.ws_open_video(vid) && errors() == [(X.NAME_cannotOpen, "bad")] &&
        vid.ws === nothing && S.videos === nothing
    fake(:SDL_CreateThread, (args...) -> NO_THREAD)
    @test !X.ws_open_video(vid) && errors() == [(X.NAME_cannotOpen, REASON)] &&
        vid.ws === nothing
    @test X.is_local("film.mp4") && !X.is_local("http://film") && !X.is_local(nothing)

    sheet = X.Sheet(new(:ClassSheet))
    X.valueSheet(sheet, name("rtsp_transport"), name("tcp"))
    X.valueSheet(sheet, name("timeout"), int(5))
    vid.options = sheet
    @test X.copy_options(vid) == ["rtsp_transport", "tcp", "timeout", "5"]
    @test !X.ws_write_video(vid, X.CtoCharArray("x")) && errors() == [(X.NAME_notOpen,)]
    vid.ws = X.ws_video(vid)
    vid.ws.input = X.new_input()
    @test X.ws_write_video(vid, X.CtoCharArray("xy")) && vid.ws.input.len == 2 &&
        !vid.ws.input.eof
    @test X.ws_write_video(vid, nothing) && vid.ws.input.eof
end

@testset "the tick (sdlvideo.c:920-1041)" begin
    shown = []
    fake(:ws_sdl_texture_swap_surface, (t, s) -> (push!(shown, s); NO_SURFACE))
    drawn()
    v = a_player()
    vid = v.video
    vid.ws = v
    vid.texture = placed(X.SdlTexture, :ClassSdlTexture)
    @test X.tick_video(v) && isempty(shown)                            # still opening
    v.opened = v.play_on_open = true
    @test X.tick_video(v) && v.announced && v.playing && statuses() == ["playing"]

    v.show_next, v.playing = true, false
    frames = [queue_frame(v, t) for t in 0.0:3.0]
    @test !X.tick_video(v) && shown == frames[1:1] && !v.show_next
    v.playing, v.start_ns, v.start_pos, NOW[] = true, 0, 0.0, 2_500_000_000
    @test X.tick_video(v) && shown == frames[[1, 3]] && v.pool.surfaces == [frames[2]] &&
        v.qcount == 1
    @test X.tick_video(v) && length(shown) == 2                        # the next is not due
    X.flush_queue(v)
    NOW[] = 9_000_000_000
    @test X.tick_video(v) && v.start_ns == NOW[]                       # waiting for data: hold the clock
    v.eof = true
    vid.loop = X.ON
    @test X.tick_video(v) && v.seek && v.seek_to == 0.0 && isempty(statuses())
    v.seek, v.eof, vid.loop, v.show_next = false, true, X.OFF, false
    @test !X.tick_video(v) && !v.playing && statuses() == ["finished"]

    v.playing, v.failed, v.errmsg, v.eof = true, true, "broken", false
    @test !X.tick_video(v) && v.reported && errors() == [(X.NAME_ioError, "broken")] &&
        statuses() == ["paused"]
    @test !X.tick_video(v) && isempty(errors())                        # reported once

    v = a_player()                                                     # live: the clock starts at the first frame
    v.announced = v.show_next = v.info.live = true
    queue_frame(v, 40.0)
    X.tick_video(v)
    @test (v.start_pos, v.start_ns) == (40.0, NOW[])

    vid = a_video("http://film")                                       # a network stream that cannot be opened
    v = vid.ws = X.ws_video(vid)
    v.open_failed, v.errmsg, S.videos = true, "refused", v
    @test !X.sdl_video_tick() && S.videos === nothing && vid.ws === nothing
    @test errors() == [(X.NAME_cannotOpen, "refused")] && statuses() == ["closed"]
end

function a_video_writer(w=640, h=480; target=name("out.mp4"))
    vw = placed(X.VideoWriter, :ClassVideoWriter)
    vw.target = target
    vw.size = new(:ClassSize, int(w), int(h))
    vw.frame_rate = X.toNum(25.0)
    vw.codec =
        vw.quality =
            vw.audio_frequency =
                vw.audio_channels = vw.audio_codec = vw.format = vw.bitrate = X.NIL
    vw.live, vw.dropped = X.OFF, int(0)
    return vw
end

@testset "the writer thread (sdlvideo.c:1076-1194, 1278-1330)" begin
    wrote = []
    ok = Ref(true)
    fake(
        :vb_write_frame,
        (w, s, pts, err) -> (push!(wrote, pts); ok[] || (err[] = "full"); ok[])
    )
    fake(:vb_write_audio, (w, data, n, err) -> (push!(wrote, (copy(data), n)); true))
    fake(:vb_close_writer, (w, err) -> (push!(wrote, :close); true))
    a_writer() =
        (w=X.ws_video_writer(a_video_writer()); w.writer=script_writer(); w.closing=true; w)
    w = a_writer()
    @test X.enqueue_item(w, a_surface(2, 2), 1.5, Float32[], 0)
    @test X.enqueue_item(w, NO_SURFACE, 0.0, Float32[1, 2], 1) && w.qcount == 2
    X.write_frames(w)
    @test wrote == [1.5, (Float32[1, 2], 1), :close] && w.done && !w.failed &&
        w.writer === nothing
    @test length(w.pool.surfaces) == 1 && w.qcount == 0

    empty!(wrote)
    ok[] = false
    w = a_writer()
    foreach(t -> X.enqueue_item(w, a_surface(2, 2), t, Float32[], 0), (1.0, 2.0))
    X.write_frames(w)
    @test wrote == [1.0, :close] && w.failed && w.errmsg == "full" && w.done   # nothing after the first error
    @test !X.enqueue_item(w, NO_SURFACE, 0.0, Float32[], 0)

    w = a_writer()
    w.conv, w.audio_channels = STREAM, 1
    avail = Ref(3)
    fake(:SDL_GetAudioStreamAvailable, s -> Cint(avail[]))
    fake(:SDL_GetAudioStreamData, (s, data, n) -> (data[1:2].=(7, 8); Cint(8)))
    @test X.queue_converted(w) && w.qcount == 0                        # less than a sample frame
    avail[] = 10
    @test X.queue_converted(w) && w.queue[1].nsamples == 2 &&
        w.queue[1].samples[1:2] == [7, 8]
    fake(:SDL_GetAudioStreamData, (s, data, n) -> Cint(-1))
    @test !X.queue_converted(w) && w.qcount == 1

    # the data for a code target
    got = []
    fake(:forwardReceiverCode, (code, rec, ca) -> (push!(got, str(ca)); true))
    w = X.ws_video_writer(a_video_writer(; target=new(:ClassAnd)))
    write_(s) = GC.@preserve s X.out_write(w, Ptr{Cvoid}(pointer(s)), sizeof(s))
    @test write_("abc") && write_("de") && (w.out_len, w.out_allocated) == (5, 65536)
    X.deliver_out(w)
    X.deliver_out(w)
    @test got == ["abcde"] && (w.out_len, w.out_allocated) == (0, 0)
end

@testset "a frame for the encoder (sdlvideo.c:1361-1433)" begin
    foreach(drop_surface, collect(LIVING))
    calls, answers = [], []
    fake(
        :SDL_ConvertPixelsAndColorspace,
        (w, h, from, args...) -> (push!(calls, (w, h, from, args[5])); popfirst!(answers))
    )
    fake(:SDL_GetSurfaceColorspace, s -> X.SDL_COLORSPACE_SRGB)
    fake(:SDL_SetSurfaceColorspace, (s, c) -> (push!(calls, (:space, c)); true))
    fake(
        :SDL_BlitSurfaceScaled,
        (args...) -> (push!(calls, (:scaled, args[5])); popfirst!(answers))
    )
    fake(
        :SDL_ConvertSurface,
        (s, format) -> (push!(calls, (:rgb, format)); a_surface(4, 2, format))
    )
    NV12, ARGB, YUY2 = X.SDL_PIXELFORMAT_NV12,
    X.SDL_PIXELFORMAT_ARGB8888,
    X.SDL_PIXELFORMAT_YUY2
    w = X.ws_video_writer(a_video_writer())
    w.width, w.height, w.format, w.colorspace = 4, 2, NV12, X.SDL_COLORSPACE_BT709_LIMITED
    space = (:space, X.SDL_COLORSPACE_BT709_LIMITED)
    run(src, dst, results...) =
        (empty!(calls); append!(empty!(answers), results); X.encoder_frame(w, src, dst))

    src = a_surface(4, 2, YUY2)
    dst = run(src, NO_SURFACE, true)
    @test calls == [(4, 2, YUY2, NV12), space] && unsafe_load(dst).format == NV12
    @test run(src, dst, true) == dst                                   # used again
    @test run(src, dst, false, true, true) == dst                      # SDL cannot: through RGB
    @test calls == [(4, 2, YUY2, NV12), (4, 2, YUY2, ARGB), (4, 2, ARGB, NV12), space] &&
        length(LIVING) == 2
    other = a_surface(8, 2, ARGB)
    @test run(other, dst, true, true) == dst &&
        calls[1] == (:scaled, X.SDL_SCALEMODE_LINEAR) && length(LIVING) == 3
    yuv = a_surface(8, 2, YUY2)
    @test run(yuv, dst, true, true) == dst && first.(calls[1:2]) == [:rgb, :scaled] &&
        length(LIVING) == 4
    wrong = a_surface(2, 2, NV12)
    dst2 = run(src, wrong, true)
    # one gone and one made; the new one may lie where `wrong` lay, so its width tells it
    @test dst2 != NO_SURFACE && unsafe_load(dst2).w == 4 && length(LIVING) == 5
    @test run(other, dst2, false) == NO_SURFACE && !(dst2 in LIVING) && length(LIVING) == 4
end

@testset "open, append and close a writer (sdlvideo.c:1197-1276, 1331-1530)" begin
    S.have_video = true
    specs = []
    fake(
        :vb_open_writer,
        (file, spec, format, space, err) -> begin
            push!(
                specs,
                (
                    file,
                    spec.width,
                    spec.height,
                    spec.quality,
                    spec.audio_rate,
                    spec.write === X.out_write
                )
            )
            spec.codec, spec.audio_codec = "libx264", "aac"
            spec.audio_rate > 0 && (spec.audio_rate = 48000)
            format[] = X.SDL_PIXELFORMAT_NV12
            return script_writer()
        end
    )
    fake(:SDL_CreateThread, (args...) -> A_THREAD)
    fake(:SDL_CreateAudioStream, (from, to) -> STREAM)
    vw = a_video_writer(1, 480)
    @test !X.ws_open_video_writer(vw) &&
        errors() == [(X.NAME_cannotOpen, "frames are too small")] && isempty(specs)
    vw = a_video_writer(641, 481)
    @test X.ws_open_video_writer(vw) && specs == [("out.mp4", 640, 480, -1, 0, false)] &&
        str(vw.codec) == "libx264"
    @test S.code_writers === nothing && X.isNil(vw.audio_codec) &&
        vw.ws.format == X.SDL_PIXELFORMAT_NV12
    @test !X.ws_append_audio_video_writer(vw, X.CtoCharArray("ab"), name("s16"), 8000, 1)
    @test errors() == [(X.NAME_ioError, "the video has no audio")]

    w = vw.ws                                                          # live and full: dropped
    w.live, w.qcount = true, 32
    @test X.ws_append_video_writer(vw, a_surface(640, 480), 1.0) &&
        X.valInt(vw.dropped) == 1 && w.qcount == 32
    w.qcount, w.failed, w.errmsg, w.done = 0, true, "full", true
    @test !X.ws_append_video_writer(vw, a_surface(640, 480), 1.0) &&
        errors() == [(X.NAME_ioError, "full")]
    @test !X.ws_close_video_writer(vw) && errors() == [(X.NAME_ioError, "full")] &&
        vw.ws === nothing
    @test X.ws_close_video_writer(vw) && !X.ws_append_video_writer(vw, NO_SURFACE, 1.0)

    vw = a_video_writer(; target=new(:ClassAnd))
    vw.audio_frequency, vw.audio_channels = int(44100), int(2)
    @test X.ws_open_video_writer(vw) && last(specs) == (nothing, 640, 480, -1, 44100, true)
    @test S.code_writers === vw.ws && X.sdl_video_writer_tick()
    @test (X.valInt(vw.audio_frequency), str(vw.audio_codec), vw.ws.audio_channels) ==
        (48000, "aac", 2)
    formats = []
    fake(
        :SDL_SetAudioStreamFormat,
        (s, from, to) -> (push!(formats, (from[].channels, from[].freq)); true)
    )
    fake(
        :SDL_PutAudioStreamData, (s, data, n) -> (push!(formats, (collect(data), n)); true)
    )
    fake(:SDL_GetAudioStreamAvailable, s -> Cint(0))
    @test X.ws_append_audio_video_writer(vw, X.CtoCharArray("ab"), name("s16"), 8000, 1)
    @test formats == [(1, 8000), (UInt8[0x61, 0x62], 2)]
    foreach(f -> fakenote(f, true), (:SDL_FlushAudioStream, :SDL_DestroyAudioStream))
    vw.ws.done = true
    drawn()
    @test X.ws_close_video_writer(vw) && S.code_writers === nothing &&
        !X.sdl_video_writer_tick()
    @test first.(drawn()) == [:SDL_FlushAudioStream, :SDL_DestroyAudioStream]

    fake(:vb_open_writer, (file, spec, format, space, err) -> (err[]="no encoder"; nothing))
    @test !X.ws_open_video_writer(vw) && errors() == [(X.NAME_cannotOpen, "no encoder")] &&
        vw.ws === nothing
end

@testset "what there is (sdlvideo.c:1532-1600)" begin
    fake(
        :vb_codecs,
        (encode, f, ch) -> foreach(n -> f(n, ch), encode ? ["h264"] : ["h264", "vp9"])
    )
    S.have_video = true
    @test map(str, elements(X.ws_video_codecs(false))) == ["h264", "vp9"]
    @test map(str, elements(X.ws_video_codecs(true))) == ["h264"]
    Sys.islinux() && @test str(X.ws_video_backend()) == "ffmpeg"
    S.have_video = false
    vid, vw = a_video(), a_video_writer()
    @test isempty(elements(X.ws_video_codecs(false))) && X.isNil(X.ws_video_backend())
    @test !X.ws_open_video(vid) && !X.ws_write_video(vid, nothing) &&
        X.ws_video_frame_image(vid, 0.0) === nothing
    @test !X.ws_open_video_writer(vw) && !X.ws_append_video_writer(vw, NO_SURFACE, 0.0) &&
        X.ws_close_video_writer(vw)
    @test errors() == fill((X.NAME_cannotOpen, "xpce was built without video support"), 4)
end
