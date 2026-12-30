# ORIGINAL: test of packages/xpce/src/sdl/vid_avf.jl. XPCE.jl includes the file on macOS only; here it is put into XPCE on every system,
# over the ffmpeg backend, whose vb_open_reader(), vb_open_writer() and vb_codecs() it replaces. The expected values are worked out from
# vid_avf.m. NOTHING here sends a message to Objective-C or calls a framework: the functions of vid_avf.jl that do are fakes. Opening a
# film or a writer, the settings given to them and the block of the completion handler have never run.
include("booted_media.jl")
for stem in ("sdlnscolour", "sdlnsmenu", "vid_avf")
    isdefined(X, Symbol("S_", stem)) ||
        Base.include(X, joinpath(@__DIR__, "..", "src", "sdl", stem * ".jl"))
end
fakeable(
    :append_frame, :append_samples, :autoreleasepool, :cancel_writing, :end_session,
    :finish_writing, :input_ready,
    :mark_finished, :next_sample, :ns_error_of, :ns_status, :objc_release,
    :pixel_buffer_pool, :CFEqual, :CFRelease,
    :CMAudioSampleBufferCreateReadyWithPacketDescriptions, :CMBlockBufferCopyDataBytes,
    :CMBlockBufferCreateWithMemoryBlock,
    :CMBlockBufferGetDataLength, :CMBlockBufferReplaceDataBytes,
    :CMSampleBufferGetDataBuffer, :CMSampleBufferGetImageBuffer,
    :CMSampleBufferGetNumSamples, :CMSampleBufferGetPresentationTimeStamp, :CMTimeAdd,
    :CMTimeCompare, :CMTimeGetSeconds,
    :CMTimeMake, :CMTimeMakeWithSeconds, :CMTimeMaximum, :CVBufferGetAttachment,
    :CVBufferSetAttachment,
    :CVPixelBufferGetBaseAddressOfPlane, :CVPixelBufferGetBytesPerRowOfPlane,
    :CVPixelBufferGetHeight,
    :CVPixelBufferGetPixelFormatType, :CVPixelBufferGetWidth, :CVPixelBufferLockBaseAddress,
    :CVPixelBufferPoolCreatePixelBuffer, :CVPixelBufferRelease,
    :CVPixelBufferUnlockBaseAddress, :SDL_GetTicks,
    :SDL_SetSurfaceColorspace, :VTIsHardwareDecodeSupported, :AVFileTypeMPEG4,
    :AVFileTypeQuickTimeMovie, :kCMTimeZero,
    :kCVImageBufferYCbCrMatrixKey, :kCVImageBufferYCbCrMatrix_ITU_R_709_2,
    :kCVImageBufferYCbCrMatrix_ITU_R_601_4,
    :kCVImageBufferYCbCrMatrix_SMPTE_240M_1995, :kCVImageBufferYCbCrMatrix_ITU_R_2020,
    :kCVImageBufferColorPrimariesKey,
    :kCVImageBufferColorPrimaries_ITU_R_709_2, :kCVImageBufferColorPrimaries_SMPTE_C,
    :kCVImageBufferTransferFunctionKey,
    :kCVImageBufferTransferFunction_ITU_R_709_2
)
address(n) = Ptr{Cvoid}(UInt(n))
const NIL = address(0)
fake(:autoreleasepool, f -> f())
fake(:ns_error_of, o -> NIL)                                                   # "unknown error"
fakenote(:SDL_SetSurfaceColorspace, true)

# times: a value and a scale, as <CoreMedia/CMTime.h> has them
at(value, scale=90000) = X.CMTime(value, scale, 1, 0)
seconds(t) = t.value / t.timescale
fake(:CMTimeMake, at)
fake(:CMTimeMakeWithSeconds, (s, scale) -> at(round(Int, s * scale), scale))
fake(:CMTimeGetSeconds, seconds)
fake(:CMTimeCompare, (a, b) -> Int32(cmp(seconds(a), seconds(b))))
fake(:CMTimeAdd, (a, b) -> at(a.value + b.value, a.timescale))
fake(:CMTimeMaximum, (a, b) -> seconds(a) >= seconds(b) ? a : b)
fake(:kCMTimeZero, () -> at(0, 1))

# the constants of CoreVideo are the numbers 1 to 9
foreach(
    enumerate((
        :kCVImageBufferYCbCrMatrixKey, :kCVImageBufferYCbCrMatrix_ITU_R_709_2,
        :kCVImageBufferYCbCrMatrix_ITU_R_601_4,
        :kCVImageBufferYCbCrMatrix_SMPTE_240M_1995, :kCVImageBufferYCbCrMatrix_ITU_R_2020,
        :kCVImageBufferColorPrimariesKey,
        :kCVImageBufferColorPrimaries_ITU_R_709_2, :kCVImageBufferColorPrimaries_SMPTE_C,
        :kCVImageBufferTransferFunctionKey
    ))
) do (i, f)
    fake(f, () -> address(i))
end
fake(:kCVImageBufferTransferFunction_ITU_R_709_2, () -> address(10))
fake(:CFEqual, (a, b) -> a == b)

@testset "names (vid_avf.m:80-164, 740-752)" begin
    @test X.FOURCC("avc1") == 0x61766331 && X.kAudioFormatMPEG4AAC == 0x61616320
    @test X.kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange == 0x34323076
    video(s) = X.video_codec_name(X.FOURCC(s))
    @test video.(["avc3", "hev1", "av01", "vp09", "mp4v", "jpeg"]) ==
        ["h264", "hevc", "av1", "vp9", "mpeg4", "mjpeg"]
    @test video.(["ap4h", "ap4x", "apch", "apcn"]) == fill("prores", 4) &&
        video("apxx") == "prores" && video("vp08") == "unknown"
    audio(s) = X.audio_codec_name(X.FOURCC(s))
    @test audio.(["aac ", "aacp", ".mp3", "alac", "ac-3", "opus", "lpcm", "wma2"]) ==
        ["aac", "aac", "mp3", "alac", "ac3", "opus", "pcm", "unknown"]
    fake(:AVFileTypeMPEG4, () -> address(4))
    fake(:AVFileTypeQuickTimeMovie, () -> address(5))
    @test X.file_type.(["a.mp4", "a.b.MP4", "/x/a.Mov"]) == address.([4, 4, 5])
    @test X.file_type.(["a", "a.avi", "a.mp4/b", ""]) == fill(NIL, 4)
    err = Ref("")
    X.ns_error(err, "decode", NIL)
    @test err[] == "decode: unknown error"
end

@testset "times and structs (CMTime.h, CoreAudioBaseTypes.h, the block ABI)" begin
    @test X.CMTIME_IS_NUMERIC(at(1)) && X.CMTIME_IS_VALID(at(1)) &&
        !X.CMTIME_IS_VALID(X.CMTime(0, 0, 0, 0))
    @test X.CMTIME_IS_VALID(X.CMTime(0, 0, 5, 0)) &&
        !X.CMTIME_IS_NUMERIC(X.CMTime(0, 0, 5, 0))            # infinite
    @test !X.CMTIME_IS_NUMERIC(X.CMTime(0, 0, 17, 0)) &&
        X.CMTIME_IS_NUMERIC(X.CMTime(0, 1, 3, 0))         # indefinite, rounded
    layout(T) = (sizeof(T), Int[fieldoffset(T, i) for i in 1:fieldcount(T)])   # computed from the text of the headers
    @test layout(X.CMTime) == (24, [0, 8, 12, 16]) &&
        layout(X.CMTimeRange) == (48, [0, 24]) && layout(X.CGSize) == (16, [0, 8])
    @test layout(X.AudioStreamBasicDescription) ==
          (40, [0, 8, 12, 16, 20, 24, 28, 32, 36]) && sizeof(X.AudioChannelLayout) == 32
    words = X.semaphore_block(UInt(1), UInt(2), UInt(3), UInt(4))
    @test words == (1, 0, 2, 3, 4) && X.S_vid_avf.descriptor[] == (0, sizeof(words))
end

@testset "the colours of a frame (vid_avf.m:404-431)" begin
    space(matrix, height, format="420v") = begin
        fake(
            :CVBufferGetAttachment,
            (pb, key) -> key == address(1) ? address(matrix) : error("another key")
        )
        fake(:CVPixelBufferGetPixelFormatType, pb -> X.FOURCC(format))
        X.frame_colorspace_vid_avf(address(99), height)
    end
    @test space(0, 719) == X.SDL_COLORSPACE_BT601_LIMITED &&
        space(0, 720) == X.SDL_COLORSPACE_BT709_LIMITED
    @test space(2, 480) == X.SDL_COLORSPACE_BT709_LIMITED &&
        space(2, 480, "420f") == X.SDL_COLORSPACE_BT709_FULL
    @test space(3, 1080) == space(4, 1080) == X.SDL_COLORSPACE_BT601_LIMITED &&
        space(3, 1080, "420f") == X.SDL_COLORSPACE_JPEG
    @test space(5, 480) == X.SDL_COLORSPACE_BT2020_LIMITED &&
        space(5, 480, "420f") == X.SDL_COLORSPACE_BT2020_FULL
end

"A sample of the tests: frames have planes, audio has bytes; neither is a marker."
struct a_sample
    time::X.CMTime
    planes::Vector{Vector{UInt8}}
    sound::Vector{Float32}
end
const THINGS = Dict{Ptr{Cvoid}, a_sample}()
const LAST = Ref(0x100)
thing(time; planes=Vector{UInt8}[], sound=Float32[]) =
    (p=address(LAST[] += 1); THINGS[p]=a_sample(time, planes, sound); p)
fake(
    :CFRelease,
    p -> (haskey(THINGS, p) || error("released twice"); delete!(THINGS, p); nothing)
)
fake(:CMSampleBufferGetPresentationTimeStamp, s -> THINGS[s].time)
fake(:CMSampleBufferGetImageBuffer, s -> isempty(THINGS[s].planes) ? NIL : s)
fake(:CMSampleBufferGetDataBuffer, s -> isempty(THINGS[s].sound) ? NIL : s)
fake(:CMSampleBufferGetNumSamples, s -> length(THINGS[s].sound))
fake(:CMBlockBufferGetDataLength, b -> sizeof(THINGS[b].sound) % Csize_t)
fake(
    :CMBlockBufferCopyDataBytes,
    (b, from, len, to) -> (copyto!(to, THINGS[b].sound); Int32(0))
)

@testset "vb_read (vid_avf.m:434-586)" begin
    fake(:CVBufferGetAttachment, (pb, key) -> NIL)
    fake(:CVPixelBufferGetPixelFormatType, pb -> X.FOURCC("420v"))
    fake(:CVPixelBufferGetWidth, pb -> Csize_t(5))
    fake(:CVPixelBufferGetHeight, pb -> Csize_t(2))
    fake(:CVPixelBufferLockBaseAddress, (pb, how) -> Int32(how == 1 ? 0 : -1))
    fake(:CVPixelBufferUnlockBaseAddress, (pb, how) -> Int32(0))
    fake(:CVPixelBufferGetBaseAddressOfPlane, (pb, i) -> pointer(THINGS[pb].planes[i + 1]))
    fake(:CVPixelBufferGetBytesPerRowOfPlane, (pb, i) -> Csize_t(6 + i))
    coming = Dict(address(1) => Ptr{Cvoid}[], address(2) => Ptr{Cvoid}[])
    fake(:next_sample, output -> isempty(coming[output]) ? NIL : popfirst!(coming[output]))
    status = Ref(2)
    fake(:ns_status, o -> status[])

    r, err, sp = X.avf_reader(), Ref(""), Ref(NO_SURFACE)
    out, pts = X.vb_samples(Float32[], 0), Ref(0.0)
    read() = X.vb_read(r, sp, out, pts, err)
    r.vout, r.aout, r.channels, r.width, r.height = address(1), address(2), 2, 4, 2
    film(t) = thing(t; planes=[collect(0x01:0x0c), collect(0x15:0x1b)])
    push!(coming[address(1)], film(at(9000)), film(at(45000)))
    push!(
        coming[address(2)],
        thing(at(0)),
        thing(at(9000); sound=[1, 2, 3, 4]),
        thing(at(18000); sound=[5, 6])
    )
    drawn()
    @test read() == X.VB_FRAME && pts[] == 0.1                                 # at the same time the frame is first
    @test unsafe_load(sp[]).w == 4 && bytes_at(sp[], 5) == [1, 2, 3, 4, 0]     # of 5 columns 4; a pitch of 16
    @test bytes_at(sp[], 4; from=16) == 7:10 && bytes_at(sp[], 4; from=32) == 21:24
    @test drawn() == [(:SDL_SetSurfaceColorspace, sp[], X.SDL_COLORSPACE_BT601_LIMITED)]
    @test read() == X.VB_AUDIO && pts[] == 0.1 && out.frames == 2 &&
        out.data == [1, 2, 3, 4]
    @test read() == X.VB_AUDIO && pts[] == 0.2 && out.frames == 1 &&
        out.data == [5, 6, 3, 4]
    @test read() == X.VB_FRAME && pts[] == 0.5 && length(LIVING) == 1
    @test r.video_done == false && read() == X.VB_EOF && r.video_done && r.audio_done &&
        isempty(THINGS)

    r.video_done, status[] = false, 3                                          # AVAssetReaderStatusFailed
    @test read() == X.VB_ERROR && err[] == "decode: unknown error"
    fake(:CVPixelBufferGetPixelFormatType, pb -> X.FOURCC("BGRA"))
    push!(coming[address(1)], film(at(0)))
    @test read() == X.VB_ERROR && err[] == "decoder did not produce NV12" && isempty(THINGS)
end

@testset "when a writer waits (vid_avf.m:683-692)" begin
    waits(frames, sounds; audio=true) = begin
        w = X.avf_writer()
        w.ainput, w.vcount, w.acount = address(audio ? 1 : 0), frames, sounds
        X.must_wait(w)
    end
    @test !waits(4, 0; audio=false) && waits(5, 0; audio=false)
    @test !waits(47, 0) && waits(48, 0) && !waits(4, 1) && waits(5, 1)
    @test !waits(0, 255) && waits(0, 256) && !waits(1, 16) && waits(1, 17)
end

@testset "vb_write_frame, vb_write_audio, vb_close_writer (vid_avf.m:643-731, 916-1090)" begin
    log, clock, ready = [], Ref(UInt64(0)), Dict(address(1) => true, address(2) => true)
    did(x...) = (push!(log, x); nothing)
    logged() = (l=copy(log); empty!(log); l)
    status = Ref(1)
    fake(:ns_status, o -> status[])
    fake(:SDL_GetTicks, () -> clock[] += 5000)
    fake(:input_ready, i -> ready[i])
    fake(:append_frame, (a, pb, t) -> (did(:frame, t.value); true))
    fake(:append_samples, (i, s) -> (did(:sound, THINGS[s].time.value); true))
    fake(:CVPixelBufferRelease, pb -> nothing)
    fake(:CVPixelBufferLockBaseAddress, (pb, how) -> Int32(0))
    fake(:pixel_buffer_pool, a -> address(7))
    fake(:CVPixelBufferPoolCreatePixelBuffer, (pool, pb) -> (pb[]=address(8); Int32(0)))
    fake(
        :CVBufferSetAttachment,
        (pb, key, value, how) -> did(:colour, Int(UInt(key)), Int(UInt(value)), how)
    )
    planes = [zeros(UInt8, 12), zeros(UInt8, 7)]
    fake(:CVPixelBufferGetBaseAddressOfPlane, (pb, i) -> pointer(planes[i + 1]))
    fake(:mark_finished, i -> did(:finished, Int(UInt(i))))
    fake(:end_session, (w, t) -> did(:end, t.value, t.timescale))
    fake(:finish_writing, w -> (did(:written); status[]=2; nothing))
    fake(:cancel_writing, w -> did(:cancelled))
    fake(:objc_release, o -> nothing)
    fake(
        :CMBlockBufferCreateWithMemoryBlock,
        (len, flags, b) -> (did(:memory, len); b[]=thing(at(0)); Int32(0))
    )
    fake(:CMBlockBufferReplaceDataBytes, (from, b, i, len) -> Int32(0))
    fake(
        :CMAudioSampleBufferCreateReadyWithPacketDescriptions,
        (b, format, n, t, s) -> (s[]=thing(t); Int32(0))
    )
    a_writer(audio) = begin
        w = X.avf_writer()
        w.writer, w.vinput, w.adaptor, w.writing = address(6), address(1), address(3), true
        w.width, w.height, w.timescale, w.frame_duration, w.rate, w.channels = 2,
        2, 90000, at(3600), 44100,
        2
        audio && (w.ainput = address(2))
        w
    end

    w, err = a_writer(true), Ref("")
    s = a_surface(2, 2, X.SDL_PIXELFORMAT_NV12)                                # a pitch of 8
    foreach(i -> unsafe_store!(Ptr{UInt8}(unsafe_load(s).pixels), i, i), 1:32)
    @test X.vb_write_frame(w, s, 0.0, err)
    @test logged() ==
        [(:colour, 1, 3, 1), (:colour, 6, 8, 1), (:colour, 9, 10, 1), (:frame, 0)]
    @test planes[1][1:8] == [1, 2, 0, 0, 0, 0, 9, 10] && planes[2][1:3] == [17, 18, 0]
    @test X.vb_write_frame(w, s, 0.0, err) && last(logged()) == (:frame, 1)    # times increase
    @test X.vb_write_audio(w, zeros(Float32, 8), 4, err) &&
        logged() == [(:memory, 32), (:sound, 0)]
    @test X.vb_write_audio(w, Float32[], 0, err) && isempty(logged()) && w.asamples == 4

    ready[address(1)] = false                                                  # the writer wants audio first
    @test X.vb_write_frame(w, s, 0.1, err) && w.vcount == 1 &&
        X.vb_write_audio(w, zeros(Float32, 2), 1, err)
    @test last(logged()) == (:sound, 4) && w.acount == 0 && (w.vhead, w.ahead) == (2, 2)
    ready[address(1)] = true
    @test X.vb_close_writer(w, err)
    # the last frame ends at 9000 + 3600 of 90000, the audio at 5 of 44100
    @test logged() == [
        (:frame, 9000), (:finished, 1), (:finished, 2), (:end, 12600, 90000), (:written,)
    ] && isempty(THINGS)

    w, status[] = a_writer(false), 1
    @test !X.vb_write_audio(w, zeros(Float32, 2), 1, err) &&
        err[] == "the video has no audio"
    ready[address(1)] = false
    @test all(i -> X.vb_write_frame(w, s, i / 10, err), 1:4) && w.vcount == 4
    @test !X.vb_write_frame(w, s, 0.5, err) &&
        err[] == "encode: the encoder does not accept data"
    empty!(log)
    @test !X.vb_close_writer(w, err) && err[] == "finish: the encoder does not accept data"
    @test logged() == [(:cancelled,)] && w.vcount == 0
    drop_surface(s)
end

@testset "vb_codecs (vid_avf.m:1097-1116)" begin
    fake(:VTIsHardwareDecodeSupported, c -> c == X.FOURCC("vp09"))
    seen(encode) = (l=String[]; X.vb_codecs(encode, (n, to) -> push!(to, n), l); l)
    @test seen(true) == ["h264", "hevc"] &&
        seen(false) == ["h264", "hevc", "prores", "mpeg4", "vp9"]
end
