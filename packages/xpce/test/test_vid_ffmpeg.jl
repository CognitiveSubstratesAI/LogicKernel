# ORIGINAL: test of packages/xpce/src/sdl/vid_ffmpeg.jl. The expected values are worked out from vid_ffmpeg.c. The libraries are
# not needed: their functions are fakes and their structs are memory of the test, filled in through the offsets of headers.jl.
include("booted_media.jl")
fakeable(
    :SDL_SetSurfaceColorspace, :av_channel_layout_copy, :av_dict_set, :av_frame_get_buffer,
    :av_frame_unref,
    :av_get_bytes_per_sample, :av_get_packed_sample_fmt, :av_get_pix_fmt_name,
    :av_get_sample_fmt_name,
    :av_interleaved_write_frame, :av_opt_set, :av_opt_set_int, :av_packet_rescale_ts,
    :av_packet_unref, :av_read_frame,
    :av_sample_fmt_is_planar, :av_seek_frame, :av_strerror, :avcodec_descriptor_get_by_name,
    :avcodec_find_decoder,
    :avcodec_find_encoder, :avcodec_find_encoder_by_name, :avcodec_flush_buffers,
    :avcodec_get_name,
    :avcodec_receive_frame, :avcodec_receive_packet, :avcodec_send_frame,
    :avcodec_send_packet, :avcodec_version,
    :avformat_query_codec
)
const NO_NAME = Cstring(C_NULL)
const TEXTS = String[]                 # texts C points to
ctext(s) = (push!(TEXTS, s); Base.unsafe_convert(Cstring, s))
"A struct of the libraries, all 0."
made(T) = Ptr{T}(Libc.calloc(1, 2048))
"Memory with these elements."
function memory(xs::Vector{T}) where {T}
    p = Ptr{T}(Libc.malloc(sizeof(xs)))
    foreach(i -> unsafe_store!(p, xs[i], i), eachindex(xs))
    return p
end
function codec(name, id=0)
    c = made(X.AVCodec)
    c.name, c.id = ctext(name), id
    return c
end
function frame(format, w, h, planes...)
    f = made(X.AVFrame)
    f.format, f.width, f.height = format, w, h
    foreach(((i, (p, n)),) -> X.set_plane(f, i - 1, Ptr{UInt8}(p), n), enumerate(planes))
    return f
end
fakenote(:SDL_SetSurfaceColorspace, true)
fake(:av_strerror, (rc, buf, n) -> (copyto!(buf, codeunits("E$(Int(rc))")); Cint(0)))

@testset "messages (vid_ffmpeg.c:50-62)" begin
    err = Ref("")
    X.av_error(err, "open", -5)
    @test err[] == "open: E-5"
    X.vb_error(err, "No encoder for %s", "a%s")
    @test err[] == "No encoder for a%s"
    X.vb_error(err, "%s", "x"^300)
    @test err[] == "x"^255                                             # VB_ERRLEN counts the closing 0
end

@testset "the colours of a frame (vid_ffmpeg.c:316-335)" begin
    space(cs, h=480; range=0, format=0) = begin
        f = frame(format, 640, h)
        f.colorspace, f.color_range = cs, range
        X.frame_colorspace_vid_ffmpeg(f)
    end
    J, FULL = X.AVCOL_RANGE_JPEG, X.AV_PIX_FMT_YUVJ420P
    @test space(X.AVCOL_SPC_BT709) == X.SDL_COLORSPACE_BT709_LIMITED
    @test space(X.AVCOL_SPC_BT709; range=J) == space(X.AVCOL_SPC_BT709; format=FULL) ==
        X.SDL_COLORSPACE_BT709_FULL
    @test space(X.AVCOL_SPC_BT470BG, 1080) == space(X.AVCOL_SPC_SMPTE170M, 1080) ==
        X.SDL_COLORSPACE_BT601_LIMITED
    @test space(X.AVCOL_SPC_SMPTE170M; range=J) == X.SDL_COLORSPACE_JPEG
    @test space(X.AVCOL_SPC_BT2020_CL) == X.SDL_COLORSPACE_BT2020_LIMITED
    @test space(X.AVCOL_SPC_BT2020_NCL; range=J) == X.SDL_COLORSPACE_BT2020_FULL
    @test space(2, 720) == X.SDL_COLORSPACE_BT709_LIMITED &&
        space(2, 719) == X.SDL_COLORSPACE_BT601_LIMITED
end

@testset "frame_to_surface (vid_ffmpeg.c:338-452)" begin
    sp, err = Ref(NO_SURFACE), Ref("")
    y, u, v = memory(collect(0x01:0x0c)), memory(UInt8[21, 22, 0]), memory(UInt8[31, 32, 0])
    f = frame(X.AV_PIX_FMT_YUV420P, 4, 2, (y, 6), (u, 3), (v, 3))
    @test X.frame_to_surface(f, sp, err)
    s = sp[]                                                           # its pitch is 16: 8 for U and V
    @test unsafe_load(s).format == X.SDL_PIXELFORMAT_IYUV
    @test bytes_at(s, 4) == 1:4 && bytes_at(s, 4; from=16) == 7:10
    @test bytes_at(s, 3; from=32) == [21, 22, 0] && bytes_at(s, 3; from=40) == [31, 32, 0]
    @test last(drawn()) == (:SDL_SetSurfaceColorspace, s, X.SDL_COLORSPACE_BT601_LIMITED)
    @test X.frame_to_surface(f, sp, err) && sp[] == s && length(LIVING) == 1

    # an odd size: 2 pairs in 2 rows
    f = frame(
        X.AV_PIX_FMT_NV12,
        3,
        3,
        (memory(collect(0x01:0x0c)), 4),
        (memory(collect(0x15:0x1c)), 4)
    )
    @test X.frame_to_surface(f, sp, err) && length(LIVING) == 1
    s = sp[]                                                           # the pitch is 12
    @test unsafe_load(s).format == X.SDL_PIXELFORMAT_NV12 && bytes_at(s, 3; from=24) == 9:11
    @test bytes_at(s, 5; from=36) == [0x15, 0x16, 0x17, 0x18, 0] &&
        bytes_at(s, 4; from=48) == 0x19:0x1c

    f = frame(
        X.AV_PIX_FMT_YUV420P10LE,
        2,
        2,
        (memory(UInt16[1, 2, 3, 1023]), 4),
        (memory(UInt16[5]), 2),
        (memory(UInt16[6]), 2)
    )
    @test X.frame_to_surface(f, sp, err)
    s16(from, n) =
        [unsafe_load(Ptr{UInt16}(unsafe_load(sp[]).pixels + from), i) for i in 1:n]
    @test s16(0, 2) == [64, 128] && s16(8, 2) == [192, 65472] && s16(16, 2) == [320, 384]
    f = frame(
        X.AV_PIX_FMT_P010LE,
        2,
        2,
        (memory(UInt16[1, 2, 3, 4]), 4),
        (memory(UInt16[5, 6]), 4)
    )
    @test X.frame_to_surface(f, sp, err) &&
        unsafe_load(sp[]).format == X.SDL_PIXELFORMAT_P010
    @test s16(0, 2) == [1, 2] && s16(8, 2) == [3, 4] && s16(16, 2) == [5, 6]

    fake(:av_get_pix_fmt_name, n -> n == 3 ? ctext("rgb24") : NO_NAME)
    @test !X.frame_to_surface(frame(3, 2, 2), sp, err) &&
        err[] == "Unsupported pixel format: rgb24"
    @test !X.frame_to_surface(frame(999, 2, 2), sp, err) &&
        err[] == "Unsupported pixel format: ?"
end

@testset "samples (vid_ffmpeg.c:454-507)" begin
    one(x, fmt) = X.sample(memory([Ptr{UInt8}(memory([x]))]), true, sizeof(x), fmt, 0, 0, 1)
    @test one(0x00, X.AV_SAMPLE_FMT_U8) === -1.0f0 &&
        one(0xc0, X.AV_SAMPLE_FMT_U8) === 0.5f0
    @test one(Int16(-16384), X.AV_SAMPLE_FMT_S16) === -0.5f0 &&
        one(Int32(2)^30, X.AV_SAMPLE_FMT_S32) === 0.5f0
    @test one(0.25f0, X.AV_SAMPLE_FMT_FLT) === 0.25f0 &&
        one(0.25, X.AV_SAMPLE_FMT_DBL) === 0.25f0
    @test one(Int64(1), X.AV_SAMPLE_FMT_S64) === 0.0f0

    fake(:av_get_packed_sample_fmt, n -> n == 6 ? X.AV_SAMPLE_FMT_S16 : n)
    fake(:av_sample_fmt_is_planar, n -> Cint(n == 6))
    fake(:av_get_bytes_per_sample, n -> Cint(
        if n == 99
            0
        elseif n == X.AV_SAMPLE_FMT_S64
            8
        else
            2
        end
    ))
    fake(:av_get_sample_fmt_name, n -> n == 99 ? NO_NAME : ctext("s64"))
    r = X.ff_reader(X.vb_source(nothing, nothing, nothing, nothing, String[], nothing))
    r.adec = made(X.AVCodecContext)
    X.address_of(r.adec, :ch_layout).nb_channels = 2
    out, err = X.vb_samples(Float32[], 0), Ref("")
    left, right = memory(Int16[8192, 16384]), memory(Int16[-8192, -16384])
    f = frame(6, 0, 0)                                                 # planar
    f.nb_samples, f.extended_data = 2, memory([Ptr{UInt8}(left), Ptr{UInt8}(right)])
    @test X.frame_to_samples(r, f, out, err) && out.frames == 2 &&
        out.data[1:4] == [0.25, -0.25, 0.5, -0.5]
    f.format, f.extended_data = X.AV_SAMPLE_FMT_S16,
    memory([Ptr{UInt8}(memory(Int16[8192, 0, 0, 16384]))])
    @test X.frame_to_samples(r, f, out, err) && out.data[1:4] == [0.25, 0, 0, 0.5]
    f.format = X.AV_SAMPLE_FMT_S64
    @test !X.frame_to_samples(r, f, out, err) && err[] == "Unsupported sample format: s64"
    f.format = 99
    @test !X.frame_to_samples(r, f, out, err) && err[] == "Unsupported sample format: ?"
end

@testset "vb_read, vb_seek (vid_ffmpeg.c:509-603)" begin
    EAGAIN = X.AVERROR(Base.Libc.EAGAIN)
    source = X.vb_source("film", nothing, nothing, nothing, String[], nothing)
    a_reader(; audio=true) = begin
        r = X.ff_reader(source)
        r.dec, r.adec = made(X.AVCodecContext),
        audio ? made(X.AVCodecContext) : Ptr{X.AVCodecContext}(C_NULL)
        r.pkt, r.frame = made(X.AVPacket),
        frame(
            X.AV_PIX_FMT_NV12,
            2,
            2,
            (memory(zeros(UInt8, 8)), 2),
            (memory(zeros(UInt8, 8)), 2)
        )
        r.stream, r.astream, r.audio_done = 0, audio ? 1 : -1, !audio
        r.time_base, r.start = 0.5, 0.25
        return r
    end
    received, packets, sent = Dict{Any, Vector}(), [], []
    fake(:avcodec_receive_frame, (c, f) -> popfirst!(received[c]))
    fake(
        :av_read_frame,
        (fmt, p) -> (x=popfirst!(packets); x isa Tuple ? (p.stream_index=x[1]; 0) : x)
    )
    answer = Ref(0)
    fake(:avcodec_send_packet, (c, p) -> (push!(sent, (c, p != C_NULL)); answer[]))
    foreach(f -> fake(f, x -> nothing), (:av_frame_unref, :av_packet_unref))
    sp, samples, pts, err = Ref(NO_SURFACE), X.vb_samples(Float32[], 0), Ref(0.0), Ref("")
    next(r) = X.vb_read(r, sp, samples, pts, err)

    r = a_reader()
    received[r.dec], received[r.adec] = [EAGAIN, 0], [EAGAIN]
    append!(packets, [(0,)])
    r.frame.best_effort_timestamp = 4
    @test next(r) == X.VB_FRAME && pts[] == 1.75 && sent == [(r.dec, true)]     # 4*0.5 - 0.25
    push!(received[r.dec], 0)
    r.frame.best_effort_timestamp = X.AV_NOPTS_VALUE
    @test next(r) == X.VB_FRAME && pts[] == 0.0

    # the end: both decoders are flushed and drained
    empty!(sent)
    received[r.dec], received[r.adec] = [EAGAIN, X.AVERROR_EOF], [EAGAIN, X.AVERROR_EOF]
    push!(packets, X.AVERROR_EOF)
    @test next(r) == X.VB_EOF && sent == [(r.dec, false), (r.adec, false)] && r.eof &&
        r.video_done && r.audio_done
    @test next(r) == X.VB_EOF

    r = a_reader()                                                     # packets of another stream and broken ones are skipped
    empty!(sent)
    received[r.dec], received[r.adec] = [EAGAIN, EAGAIN, EAGAIN, -7],
    [EAGAIN, EAGAIN, EAGAIN]
    append!(packets, [(5,), (1,), (0,)])
    answer[] = X.AVERROR_INVALIDDATA
    @test next(r) == X.VB_ERROR && err[] == "decode: E-7" &&
        sent == [(r.adec, true), (r.dec, true)]
    received[r.dec], received[r.adec] = [EAGAIN], [-8]
    @test next(r) == X.VB_ERROR && err[] == "decode audio: E-8"
    received[r.dec], received[r.adec] = [EAGAIN], [EAGAIN]
    push!(packets, -9)
    @test next(r) == X.VB_ERROR && err[] == "read: E-9"
    received[r.dec], received[r.adec] = [EAGAIN], [EAGAIN]
    push!(packets, (0,))
    answer[] = -10
    @test next(r) == X.VB_ERROR && err[] == "decode: E-10"

    # SYNC 11.0.4: a7be7194e: a network stream without a length ends in EIO
    eio = X.AVERROR(Base.Libc.EIO)
    answer[] = 0
    function ended(; eof=1, seekable=0, custom=false)
        q = a_reader()
        q.fmt, pb = made(X.AVFormatContext), made(X.AVIOContext)
        q.fmt.pb, pb.eof_reached, pb.seekable = pb, eof, seekable
        custom && (q.avio = pb)
        received[q.dec], received[q.adec] = [EAGAIN, X.AVERROR_EOF],
        [EAGAIN, X.AVERROR_EOF]
        push!(packets, eio)
        return next(q)
    end
    @test ended() == X.VB_EOF
    @test ended(; eof=0) == X.VB_ERROR && err[] == "read: E$eio"
    @test ended(; seekable=X.AVIO_SEEKABLE_NORMAL) == X.VB_ERROR
    @test ended(; custom=true) == X.VB_ERROR
    q = a_reader()
    q.fmt = made(X.AVFormatContext)                                    # no pb
    @test !X.end_of_stream(q, eio) && X.end_of_stream(q, X.AVERROR_EOF)

    sought, flushed, rc = [], [], Ref(0)
    fake(
        :av_seek_frame,
        (fmt, stream, ts, flags) -> (push!(sought, (stream, ts, flags)); rc[])
    )
    fake(:avcodec_flush_buffers, c -> (push!(flushed, c); nothing))
    r.eof = r.video_done = r.audio_done = true
    @test X.vb_seek(r, 1.0, err) && sought == [(0, 2, X.AVSEEK_FLAG_BACKWARD)]   # (1+0.25)/0.5, cut
    @test flushed == [r.dec, r.adec] && !r.eof && !r.video_done && !r.audio_done
    @test X.vb_seek(a_reader(; audio=false), 1.0, err) && length(flushed) == 3
    rc[] = -11
    @test !X.vb_seek(r, 1.0, err) && err[] == "seek: E-11"
end

@testset "custom I/O (vid_ffmpeg.c:142-181, 902-914)" begin
    @test X.interrupt_cb(C_NULL) == 0
    flag = Threads.Atomic{Int}(0)
    GC.@preserve flag begin
        @test X.interrupt_cb(pointer_from_objref(flag)) == 0
        flag[] = 1
        @test X.interrupt_cb(pointer_from_objref(flag)) == 1
    end
    got = Ref(5)
    asked = []
    read_(closure, buf, size) = (push!(asked, size); got[])
    seek_(closure, offset, whence) = (push!(asked, (offset, whence)); 77)
    r = X.ff_reader(X.vb_source(nothing, read_, seek_, nothing, String[], nothing))
    p = X.record_pointer(r)
    @test X.source_read(p, Ptr{UInt8}(C_NULL), Cint(9)) == 5 && asked == [9]
    got[] = 0
    @test X.source_read(p, Ptr{UInt8}(C_NULL), Cint(9)) == X.AVERROR_EOF
    got[] = -1
    @test X.source_read(p, Ptr{UInt8}(C_NULL), Cint(9)) == -Base.Libc.EIO
    @test X.source_seek(p, Int64(3), Cint(X.AVSEEK_FORCE | 1)) == 77 &&
        last(asked) == (3, 1)
    @test X.source_seek(p, Int64(3), Cint(X.AVSEEK_SIZE)) == -1
    r.source.seek = nothing
    @test X.source_seek(p, Int64(3), Cint(0)) == -1
    X.forget_record(r)

    w = X.ff_writer()
    takes = Ref(true)
    w.write = (closure, data, n) -> takes[]
    p = X.record_pointer(w)
    @test X.target_write(p, Ptr{UInt8}(C_NULL), Cint(9)) == 9
    takes[] = false
    @test X.target_write(p, Ptr{UInt8}(C_NULL), Cint(9)) == -Base.Libc.EIO
    X.forget_record(w)
end

@testset "choosing an encoder (vid_ffmpeg.c:649-742, 1310-1328)" begin
    known = Dict(
        "libx265" => codec("libx265", 173),
        "mpeg4" => codec("mpeg4", 12),
        "libsvtav1" => codec("libsvtav1", X.AV_CODEC_ID_AV1)
    )
    none = Ptr{X.AVCodec}(C_NULL)
    fake(:avcodec_find_encoder_by_name, n -> get(known, n, none))
    fake(:avformat_query_codec, (f, id, c) -> if id == 173
        0
    elseif id == X.AV_CODEC_ID_AV1
        -1
    else
        1
    end)
    descriptor = made(X.AVCodecDescriptor)
    descriptor.id = 12
    fake(
        :avcodec_descriptor_get_by_name,
        n -> n == "mpeg" ? descriptor : Ptr{X.AVCodecDescriptor}(C_NULL)
    )
    fake(:avcodec_find_encoder, id -> id == 12 ? known["mpeg4"] : none)
    of = Ptr{X.AVOutputFormat}(C_NULL)
    @test X.find_encoder("mpeg4", of, String[]) == X.find_encoder("mpeg", of, String[]) ==
        known["mpeg4"]
    @test X.find_encoder("x", of, ["mpeg4"]) == none
    @test X.find_encoder(nothing, of, X.default_encoders) == known["libsvtav1"]   # the format has no 173, -1: it does not know
    @test X.find_encoder(nothing, of, X.audio_encoders) == none

    fake(:avcodec_version, () -> (61 << 16) | (13 << 8) | 99)          # the lists of the struct
    c = codec("c")
    @test X.supports_pix_fmt(c, X.AV_PIX_FMT_YUV420P) &&
        !X.supports_pix_fmt(c, X.AV_PIX_FMT_NV12)
    @test !X.supports_sample_fmt(c, X.AV_SAMPLE_FMT_FLT) &&
        X.supported_rate(c, 12345) == 12345
    c.pix_fmts, c.sample_fmts = memory(Cint[23, -1]), memory(Cint[1, 8, -1])
    @test X.supports_pix_fmt(c, X.AV_PIX_FMT_NV12) &&
        !X.supports_pix_fmt(c, X.AV_PIX_FMT_YUV420P)
    @test X.supports_sample_fmt(c, X.AV_SAMPLE_FMT_FLTP) &&
        !X.supports_sample_fmt(c, X.AV_SAMPLE_FMT_FLT)
    c.supported_samplerates = memory(Cint[48000, 24000, 16000, 8000, 0])
    @test map(n -> X.supported_rate(c, n), (24000, 44100, 22050, 11025, 96000, 100)) ==
        (24000, 48000, 24000, 16000, 48000, 8000)

    fake(:avcodec_find_decoder, id -> id == X.AV_CODEC_ID_VP9 ? codec("vp9") : none)
    fake(:avcodec_get_name, id -> ctext("codec$(Int(id))"))
    names(encode) =
        (l=String[]; X.vb_codecs(encode, (n, closure) -> push!(closure, n), l); l)
    @test names(false) == ["codec$(X.AV_CODEC_ID_VP9)"]
    @test names(true) == ["codec173", "codec$(X.AV_CODEC_ID_AV1)", "codec12"]           # in the order of common_codecs
end

@testset "set_quality (vid_ffmpeg.c:807-880)" begin
    fake(:av_opt_set, (p, k, v, f) -> (push!(DRAWN, k => v); Cint(0)))
    fake(:av_opt_set_int, (p, k, v, f) -> (push!(DRAWN, k => Int(v)); Cint(0)))
    function options(n, quality, live=false, bitrate=0)
        enc = made(X.AVCodecContext)
        enc.width, enc.height, enc.max_b_frames, enc.bit_rate = 100, 50, 3, 7
        drawn()
        X.set_quality(enc, codec(n), quality, live, bitrate)
        return drawn(), enc
    end
    @test options("libx264", -1)[1] == ["preset" => "fast"]
    opts, enc = options("libx265", 80, true)
    @test opts == ["preset" => "veryfast", "tune" => "zerolatency", "crf" => 10] &&
        enc.max_b_frames == 0
    opts, enc = options("libx264", 80, false, 5000)                    # a bitrate excludes the quality
    @test opts == ["preset" => "fast"] &&
        (enc.bit_rate, enc.rc_max_rate, enc.rc_buffer_size) == (5000, 5000, 5000)
    @test enc.max_b_frames == 3
    @test options("libsvtav1", 50)[1] == ["preset" => 10, "crf" => 31]
    @test options("libaom-av1", 0)[1] ==
        ["cpu-used" => 8, "usage" => "realtime", "crf" => 63]
    opts, enc = options("h264_videotoolbox", 0)
    @test opts == ["allow_sw" => 1] && enc.global_quality == 1
    @test options("h264_videotoolbox", -1)[2].bit_rate == 18000        # 100*50*30*0.12
    @test options("h264_mf", 40)[1] == ["rate_control" => "quality", "quality" => 40]
    @test options("h264_mf", 40, true)[1] ==
        ["scenario" => "live_streaming", "rate_control" => "cbr"]
    opts, enc = options("libvpx-vp9", 50)
    @test opts == ["deadline" => "realtime", "cpu-used" => 8, "crf" => 33] &&
        enc.bit_rate == 0
    @test last(options("libvpx", -1)[1]) == ("crf" => 32)
    enc = options("mpeg4", 50)[2]
    @test enc.global_quality == 118 * 16 && enc.flags & X.AV_CODEC_FLAG_QSCALE != 0   # FF_QP2LAMBDA is 118
    @test options("mpeg4", -1)[2].global_quality == 118 * 4 &&
        options("mpeg4", -1, false, 9)[2].global_quality == 0
end

@testset "containers and their options (vid_ffmpeg.c:882-940)" begin
    spec(; format=nothing, live=false) = X.vb_wspec(
        2, 2, 25.0, nothing, -1, 0, 0, nothing, format, live, 0, nothing, nothing
    )
    s = spec()
    @test X.target_format("a.mp4", spec(; format="hls")) == "hls" &&
        X.target_format(nothing, s) == "mp4"
    @test X.target_format("a.mkv", s) === nothing &&
        X.target_format("rtmps://x", s) == "flv"
    @test X.target_format("rtp://x", s) == "rtp_mpegts"
    @test all(p -> X.target_format("$p://x", s) == "mpegts", ("srt", "udp", "tcp"))
    @test X.url_has("a://b", "://") && !X.url_has("a", "://") && !X.url_has(nothing, "://")

    fake(:av_dict_set, (d, k, v, f) -> (push!(DRAWN, k => v); Cint(0)))
    function header(name, file, live)
        w = X.ff_writer()
        w.fmt = made(X.AVFormatContext)
        w.fmt.oformat = made(X.AVOutputFormat)
        w.fmt.oformat.name = ctext(name)
        drawn()
        X.header_options(w, file, spec(; live))
        return drawn()
    end
    FRAGMENTS = "movflags" => "frag_keyframe+empty_moov+default_base_moof"
    @test header("mp4", "a.mp4", false) == [] && header("mp4", "a.mp4", true) == [FRAGMENTS]
    @test header("mp4", nothing, false) == header("mov,mp4", "http://a", false) ==
        [FRAGMENTS]
    @test header("hls", "a.m3u8", false) == ["hls_time" => "2", "hls_list_size" => "0"]
    @test header("hls", "a.m3u8", true) ==
        ["hls_time" => "2", "hls_list_size" => "6", "hls_flags" => "delete_segments"]
    X.options_dict(["a", "1", "b", "2", "c"])
    @test drawn() == ["a" => "1", "b" => "2"]
end

@testset "encoding (vid_ffmpeg.c:1099-1258)" begin
    @test map(X.llround_vid_ffmpeg, (0.5, 1.5, 2.5, -0.5, 33.4)) == (1, 2, 3, -1, 33)
    receive = [X.AVERROR_EOF]
    fake(
        :avcodec_receive_packet,
        (e, p) -> length(receive) > 1 ? popfirst!(receive) : receive[1]
    )
    seen = []
    fake(
        :avcodec_send_frame,
        (e, f) -> begin
            push!(
                seen,
                (
                    e,
                    Int(f.pts),
                    f.nb_samples,
                    f.linesize[1:3],
                    f.data[2] - f.data[1],
                    f.data[3] == C_NULL
                )
            )
            return 0
        end
    )
    w, err = X.ff_writer(), Ref("")
    w.enc, w.frame, w.pkt, w.stream = made(X.AVCodecContext),
    made(X.AVFrame), made(X.AVPacket),
    made(X.AVStream)
    w.last_pts, w.frame_duration = X.AV_NOPTS_VALUE, 40
    w.enc.pix_fmt = X.AV_PIX_FMT_NV12
    s = a_surface(4, 3)                                                # pitch 16
    @test X.vb_write_frame(w, s, 1.0, err) && X.vb_write_frame(w, s, 0.5, err)
    @test seen ==
        [(w.enc, 1000, 0, (16, 16, 0), 48, true), (w.enc, 1001, 0, (16, 16, 0), 48, true)]   # pts must increase
    @test (w.frame.width, w.frame.height, w.frame.duration) == (4, 3, 40) &&
        all(==(C_NULL), w.frame.data)
    w.enc.pix_fmt = X.AV_PIX_FMT_YUV420P
    X.vb_write_frame(w, s, 2.0, err)
    @test last(seen) == (w.enc, 2000, 0, (16, 8, 8), 48, false)

    written = []
    fake(:av_packet_rescale_ts, (p, from, to) -> nothing)
    rc = Ref(0)
    fake(:av_interleaved_write_frame, (fmt, p) -> (push!(written, p.stream_index); rc[]))
    w.stream.index = 3
    prepend!(receive, [0, 0])
    @test X.drain_encoder(w, w.enc, w.stream, err) && written == [3, 3]
    prepend!(receive, [0])
    rc[] = -4
    @test !X.drain_encoder(w, w.enc, w.stream, err) && err[] == "write: E-4"
    prepend!(receive, [-6])
    @test !X.drain_encoder(w, w.enc, w.stream, err) && err[] == "encode: E-6"

    @test !X.vb_write_audio(w, Float32[1], 1, err) && err[] == "the video has no audio"
    encoded = []
    room = memory(zeros(Float32, 16))
    fake(:av_channel_layout_copy, (to, from) -> 0)
    fake(:av_frame_get_buffer, (f, a) -> (X.set_plane(f, 0, Ptr{UInt8}(room), 0); 0))
    fake(:av_frame_unref, f -> nothing)
    fake(
        :avcodec_send_frame,
        (e, f) -> begin
            push!(encoded, (f.pts, [unsafe_load(room, i) for i in 1:(2 * f.nb_samples)]))
            return 0
        end
    )
    w.aenc, w.aframe, w.astream = made(X.AVCodecContext), made(X.AVFrame), made(X.AVStream)
    w.aenc.sample_fmt = X.AV_SAMPLE_FMT_FLT
    w.channels, w.frame_size = 2, 3
    @test X.vb_write_audio(w, Float32.(1:4), 2, err) && isempty(encoded) &&
        (w.npending, w.apending) == (2, 5)
    @test X.vb_write_audio(w, Float32.(5:14), 5, err)
    @test encoded == [(0, 1:6), (3, 7:12)] && w.npending == 1 &&
        w.pending[1:2] == [13, 14] && w.asamples == 6

    planes = [memory(zeros(Float32, 2)) for _ in 1:2]
    f = made(X.AVFrame)
    f.format, f.extended_data = X.AV_SAMPLE_FMT_FLTP, memory(Ptr{UInt8}.(planes))
    X.fill_audio(f, Float32[1, 2, 3, 4], 2, 2)
    @test [unsafe_load(p, i) for p in planes for i in 1:2] == [1, 3, 2, 4]
    out = memory(zeros(Int16, 4))
    f = frame(X.AV_SAMPLE_FMT_S16, 0, 0, (out, 0))
    X.fill_audio(f, Float32[1.5, -1.5, 0.5, 0], 4, 1)
    @test [unsafe_load(out, i) for i in 1:4] == [32767, -32767, 16384, 0]   # 16383.5 to even
end
