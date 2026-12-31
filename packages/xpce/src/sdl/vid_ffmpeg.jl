# UPSTREAM: swipl-devel packages/xpce/src/sdl/vid_ffmpeg.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# The ffmpeg backend for video (see video_backend.h).  We only use libavformat, libavcodec and libavutil: SDL converts the pixels.
#
# The structs of the libraries are pointers here, `p.field` is C's `p->field`; their layout, the calls and the constants are
# block S13X32B of headers.jl.  `&r->field` for a call that clears the field is `free_field!`.  A reader and a writer are Julia
# records, so C's branches for a failed SDL_calloc() and SDL_realloc() are not there; what the libraries allocate is tested as in C.
# The branches for libavutil before 57.24.100 are not there: AVFrame.duration, which this file stores, came later (find_ffmpeg()).

"C's `errmsg`, a buffer of VB_ERRLEN characters: snprintf() cuts what does not fit."
function set_errmsg(errmsg::Ref{String}, s::String)::Nothing
    errmsg[] = ncodeunits(s) < VB_ERRLEN ? s : String(codeunits(s)[1:(VB_ERRLEN - 1)])
    return nothing
end

# PORT: vid_ffmpeg.c av_error
function av_error(errmsg::Ref{String}, what::String, rc::Integer)::Nothing
    buf = zeros(UInt8, AV_ERROR_MAX_STRING_SIZE)

    av_strerror(rc, buf, length(buf))
    set_errmsg(errmsg, what * ": " * GC.@preserve buf unsafe_string(pointer(buf)))
    return nothing
end

# PORT: vid_ffmpeg.c vb_error
vb_error(errmsg::Ref{String}, fmt::String, arg::String)::Nothing =
    set_errmsg(errmsg, replace(fmt, "%s" => arg; count=1))

"A `const char *` that may be NULL, or `other`."
text_or(s::Cstring, other::String)::String = s == C_NULL ? other : unsafe_string(s)

"The static variable of init_ffmpeg()."
mutable struct vid_ffmpeg_state
    done::Bool
end
const S_vid_ffmpeg = vid_ffmpeg_state(false)

# PORT: vid_ffmpeg.c init_ffmpeg
"""
We report errors ourselves.  The libraries print a lot otherwise, also when a network stream is interrupted because it is closed.
"""
function init_ffmpeg()::Nothing
    if !S_vid_ffmpeg.done
        av_log_set_level(AV_LOG_FATAL)
        if SDL_getenv("SVT_LOG") == C_NULL                 # SVT-AV1 logs itself
            SDL_setenv_unsafe("SVT_LOG", "1", 0)
        end
        S_vid_ffmpeg.done = true
    end
    return nothing
end

"C's `f(&o->field)`, where `f` frees what the field points to and clears it."
@inline function free_field!(f::F, o, ::Val{field})::Nothing where {F, field}
    ref = Ref(getfield(o, field))
    f(ref)
    setfield!(o, field, ref[])
    return nothing
end

# ── READING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_ffmpeg.c vb_reader as ff_reader
mutable struct ff_reader <: vb_reader
    fmt::Ptr{AVFormatContext}
    dec::Ptr{AVCodecContext}           # video decoder
    adec::Ptr{AVCodecContext}          # audio decoder or NULL
    pkt::Ptr{AVPacket}
    frame::Ptr{AVFrame}
    stream::Int                        # index of the video stream
    astream::Int                       # index of the audio stream or -1
    time_base::Float64                 # seconds per video pts unit
    atime_base::Float64                # seconds per audio pts unit
    start::Float64                     # time of the start in seconds
    eof::Bool                          # demuxer is done
    video_done::Bool                   # decoders are drained
    audio_done::Bool
    samples::Vector{Float32}           # converted audio; C's `asize` is its length
    avio::Ptr{AVIOContext}             # custom I/O or NULL
    source::vb_source                  # for the custom I/O
end
function ff_reader(src::vb_source)
    return ff_reader(
        C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, 0, 0, 0.0, 0.0, 0.0, false, false, false,
        Float32[], C_NULL, src
    )
end

# PORT: vid_ffmpeg.c open_decoder
function open_decoder(
    st::Ptr{AVStream}, codec::Ptr{AVCodec}, errmsg::Ref{String}
)::Ptr{AVCodecContext}
    dec = Ref(avcodec_alloc_context3(codec))

    if dec[] == C_NULL || avcodec_parameters_to_context(dec[], st.codecpar) < 0
        vb_error(errmsg, "%s", "cannot create decoder")
        avcodec_free_context(dec)
        return C_NULL
    end
    dec[].thread_count = 0             # as many as useful
    rc = avcodec_open2(dec[], codec, C_NULL)
    if rc < 0
        av_error(errmsg, unsafe_string(codec.name), rc)
        avcodec_free_context(dec)
        return C_NULL
    end

    return dec[]
end

# PORT: vid_ffmpeg.c channel_count
channel_count(c::Ptr{AVCodecContext})::Int = address_of(c, :ch_layout).nb_channels

# PORT: vid_ffmpeg.c interrupt_cb
"""
Blocking calls on the network poll this to see whether they must give up, e.g., because the video is closed.  `closure` is the
`Threads.Atomic{Int}` of the source, which the reader keeps alive.
"""
function interrupt_cb(closure::Ptr{Cvoid})::Cint
    closure == C_NULL && return 0
    flag = unsafe_pointer_to_objref(closure)::Threads.Atomic{Int}

    return flag[] != 0
end

# Custom I/O over the read and seek callbacks of a source

# PORT: vid_ffmpeg.c AVIO_BUFSIZE
const AVIO_BUFSIZE = 65536

# PORT: vid_ffmpeg.c source_read
function source_read(opaque::Ptr{Cvoid}, buf::Ptr{UInt8}, size::Cint)::Cint
    r = record_of(opaque)::ff_reader
    n = callField(
        Int, r.source.read::Function, r.source.closure, Ptr{Cvoid}(buf), Int(size)
    )

    return if n > 0
        n
    elseif n == 0
        AVERROR_EOF
    else
        AVERROR(Base.Libc.EIO)
    end
end

# PORT: vid_ffmpeg.c source_seek
function source_seek(opaque::Ptr{Cvoid}, offset::Int64, whence::Cint)::Int64
    r = record_of(opaque)::ff_reader

    if whence & AVSEEK_SIZE != 0 || r.source.seek === nothing
        return -1                      # size is unknown
    end

    return callField(
        Int,
        r.source.seek::Function,
        r.source.closure,
        offset,
        Int(whence) & ~AVSEEK_FORCE
    )
end

# PORT: vid_ffmpeg.c options_dict
"The dictionary is what the answer points to."
function options_dict(options::Vector{String})::Base.RefValue{Ptr{AVDictionary}}
    d = Ref(Ptr{AVDictionary}(C_NULL))

    for o in 1:2:(length(options) - 1)
        av_dict_set(d, options[o], options[o + 1], 0)
    end

    return d
end

"C's `src->url && strstr(src->url, s)`."
url_has(url::Union{Nothing, String}, s::String)::Bool = url !== nothing && occursin(s, url)

"The first part of vb_open_reader(): open the source and the decoder of its video.  False where C goes to `error`."
function open_source(
    r::ff_reader, src::vb_source, codec::Ref{Ptr{AVCodec}}, errmsg::Ref{String}
)::Bool
    source = src.url !== nothing ? src.url : "stream"

    r.fmt = avformat_alloc_context()
    if r.fmt == C_NULL
        vb_error(errmsg, "%s", "out of memory")
        return false
    end
    r.fmt.interrupt_callback = AVIOInterruptCB(
        @cfunction(interrupt_cb, Cint, (Ptr{Cvoid},)),
        src.interrupt === nothing ? C_NULL : pointer_from_objref(src.interrupt)
    )
    if src.url === nothing
        buf = av_malloc(AVIO_BUFSIZE)

        if buf != C_NULL
            r.avio = avio_alloc_context(
                buf,
                AVIO_BUFSIZE,
                0,
                record_pointer(r),
                @cfunction(source_read, Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint)),
                C_NULL,
                if src.seek !== nothing
                    @cfunction(source_seek, Int64, (Ptr{Cvoid}, Int64, Cint))
                else
                    C_NULL
                end
            )
        end
        if r.avio == C_NULL
            av_free(buf)
            vb_error(errmsg, "%s", "out of memory")
            return false
        end
        if src.seek === nothing
            r.avio.seekable = 0
        end
        r.fmt.pb = r.avio
        r.fmt.flags |= AVFMT_FLAG_CUSTOM_IO
    end

    opts = options_dict(src.options)
    fmt = Ref(r.fmt)
    rc = avformat_open_input(fmt, c_text(src.url), C_NULL, opts)
    r.fmt = fmt[]
    av_dict_free(opts)
    if rc < 0                          # frees r->fmt
        av_error(errmsg, source, rc)
        return false
    end
    rc = avformat_find_stream_info(r.fmt, C_NULL)
    if rc < 0
        av_error(errmsg, source, rc)
        return false
    end
    rc = av_find_best_stream(r.fmt, AVMEDIA_TYPE_VIDEO, -1, -1, codec, 0)
    if rc < 0
        av_error(errmsg, source, rc)
        return false
    end
    r.stream = rc

    r.dec = open_decoder(unsafe_load(r.fmt.streams, r.stream + 1), codec[], errmsg)
    return r.dec != C_NULL
end

# PORT: vid_ffmpeg.c vb_open_reader
function vb_open_reader(
    src::vb_source, audio::Bool, info::vb_info, errmsg::Ref{String}
)::Union{Nothing, vb_reader}
    r = ff_reader(src)
    codec = Ref(Ptr{AVCodec}(C_NULL))

    init_ffmpeg()
    r.astream = -1
    if !open_source(r, src, codec, errmsg)
        vb_close_reader(r)
        return nothing
    end

    st = unsafe_load(r.fmt.streams, r.stream + 1)
    r.pkt = av_packet_alloc()
    r.frame = av_frame_alloc()
    r.time_base = av_q2d(st.time_base)
    r.start =
        r.fmt.start_time == AV_NOPTS_VALUE ? 0.0 : Float64(r.fmt.start_time) / AV_TIME_BASE

    info.width = r.dec.width           # C clears `info` first
    info.height = r.dec.height
    fr = st.avg_frame_rate.num != 0 ? st.avg_frame_rate : st.r_frame_rate
    info.frame_rate = fr.num != 0 && fr.den != 0 ? av_q2d(fr) : 0.0
    info.duration = 0.0
    if st.duration != AV_NOPTS_VALUE
        info.duration = st.duration * r.time_base
    elseif r.fmt.duration != AV_NOPTS_VALUE
        info.duration = Float64(r.fmt.duration) / AV_TIME_BASE
    end
    info.codec = unsafe_string(codec[].name)
    info.audio_rate = info.audio_channels = 0
    info.audio_codec = nothing
    # A network stream we cannot seek or without an end, such as a live HLS stream, whose playlist may well be seekable.
    info.live =
        url_has(src.url, "://") && (
            r.fmt.pb == C_NULL ||
            r.fmt.pb.seekable & AVIO_SEEKABLE_NORMAL == 0 ||
            (st.duration == AV_NOPTS_VALUE && r.fmt.duration == AV_NOPTS_VALUE)
        )
    if info.live
        info.duration = 0.0
    end

    acodec = Ref(Ptr{AVCodec}(C_NULL))
    rc = if audio
        av_find_best_stream(r.fmt, AVMEDIA_TYPE_AUDIO, -1, r.stream, acodec, 0)
    else
        Cint(-1)
    end
    if rc >= 0
        ast = unsafe_load(r.fmt.streams, rc + 1)
        aerr = Ref("")

        r.adec = open_decoder(ast, acodec[], aerr)
        if r.adec != C_NULL
            r.astream = rc             # without audio if we cannot
            r.atime_base = av_q2d(ast.time_base)
            info.audio_rate = r.adec.sample_rate
            info.audio_channels = channel_count(r.adec)
            info.audio_codec = unsafe_string(acodec[].name)
        end
    end
    if r.astream < 0
        r.audio_done = true
    end

    return r
end

# PORT: vid_ffmpeg.c vb_close_reader
function vb_close_reader(r::ff_reader)::Nothing
    free_field!(av_frame_free, r, Val(:frame))
    free_field!(av_packet_free, r, Val(:pkt))
    free_field!(avcodec_free_context, r, Val(:dec))
    free_field!(avcodec_free_context, r, Val(:adec))
    free_field!(avformat_close_input, r, Val(:fmt))
    if r.avio != C_NULL
        av_freep(address_of(r.avio, :buffer))
        free_field!(avio_context_free, r, Val(:avio))
    end
    empty!(r.samples)
    forget_record(r)
    return nothing
end

# PORT: vid_ffmpeg.c frame_colorspace as frame_colorspace_vid_ffmpeg
"""
The SDL colorspace of a frame.  Videos that do not say are assumed to use BT.709 if they are HD and BT.601 otherwise.
"""
function frame_colorspace_vid_ffmpeg(f::Ptr{AVFrame})::SDL_Colorspace
    full = f.color_range == AVCOL_RANGE_JPEG || f.format == AV_PIX_FMT_YUVJ420P
    space = f.colorspace

    if space == AVCOL_SPC_BT709
        return full ? SDL_COLORSPACE_BT709_FULL : SDL_COLORSPACE_BT709_LIMITED
    elseif space == AVCOL_SPC_BT470BG || space == AVCOL_SPC_SMPTE170M
        return full ? SDL_COLORSPACE_JPEG : SDL_COLORSPACE_BT601_LIMITED
    elseif space == AVCOL_SPC_BT2020_NCL || space == AVCOL_SPC_BT2020_CL
        return full ? SDL_COLORSPACE_BT2020_FULL : SDL_COLORSPACE_BT2020_LIMITED
    else
        if f.height >= 720
            return full ? SDL_COLORSPACE_BT709_FULL : SDL_COLORSPACE_BT709_LIMITED
        end
        return full ? SDL_COLORSPACE_JPEG : SDL_COLORSPACE_BT601_LIMITED
    end
end

# PORT: vid_ffmpeg.c copy_plane
function copy_plane(
    dst::Ptr{UInt8}, dpitch::Integer, src::Ptr{UInt8}, spitch::Integer, bytes::Integer,
    rows::Integer
)::Nothing
    for y in 0:(rows - 1)
        unsafe_copyto!(dst + y * Int(dpitch), src + y * Int(spitch), bytes)
    end
    return nothing
end

# PORT: vid_ffmpeg.c copy_p010
"""
10-bit planar 4:2:0 to P010: the U and V samples are interleaved and all samples are shifted to the high bits.
"""
function copy_p010(s::Ptr{SDL_Surface}, f::Ptr{AVFrame})::Nothing
    w, h = Int(f.width), Int(f.height)
    cw, ch = div(w + 1, 2), div(h + 1, 2)
    surface = unsafe_load(s)
    pixels, pitch = Ptr{UInt8}(surface.pixels), Int(surface.pitch)
    data, linesize = f.data, Int.(f.linesize)

    for y in 0:(h - 1)
        in_ = Ptr{UInt16}(data[1] + y * linesize[1])
        out = Ptr{UInt16}(pixels + y * pitch)

        for x in 1:w
            unsafe_store!(out, unsafe_load(in_, x) << 6, x)
        end
    end
    for y in 0:(ch - 1)
        u = Ptr{UInt16}(data[2] + y * linesize[2])
        v = Ptr{UInt16}(data[3] + y * linesize[3])
        out = Ptr{UInt16}(pixels + (h + y) * pitch)

        for x in 0:(cw - 1)
            unsafe_store!(out, unsafe_load(u, x + 1) << 6, 2 * x + 1)
            unsafe_store!(out, unsafe_load(v, x + 1) << 6, 2 * x + 2)
        end
    end
    return nothing
end

# PORT: vid_ffmpeg.c sdl_format
function sdl_format(fmt::Integer)::SDL_PixelFormat
    if fmt == AV_PIX_FMT_YUV420P || fmt == AV_PIX_FMT_YUVJ420P
        return SDL_PIXELFORMAT_IYUV
    elseif fmt == AV_PIX_FMT_NV12
        return SDL_PIXELFORMAT_NV12
    elseif fmt == AV_PIX_FMT_P010LE || fmt == AV_PIX_FMT_YUV420P10LE
        return SDL_PIXELFORMAT_P010
    else
        return SDL_PIXELFORMAT_UNKNOWN
    end
end

# PORT: vid_ffmpeg.c frame_to_surface
"""
Copy the decoded frame into *sp, which is reused if it has the same size and format.  The planes of an SDL YUV surface follow each
other: for IYUV the U and V planes have half the pitch of the Y plane.
"""
function frame_to_surface(
    f::Ptr{AVFrame}, sp::Ref{Ptr{SDL_Surface}}, errmsg::Ref{String}
)::Bool
    format = f.format
    fmt = sdl_format(format)
    s = sp[]
    w, h = Int(f.width), Int(f.height)

    if fmt == SDL_PIXELFORMAT_UNKNOWN
        vb_error(
            errmsg,
            "Unsupported pixel format: %s",
            text_or(av_get_pix_fmt_name(format), "?")
        )
        return false
    end
    if s != C_NULL
        old = unsafe_load(s)
        if old.w != w || old.h != h || old.format != fmt
            SDL_DestroySurface(s)
            sp[] = s = Ptr{SDL_Surface}(C_NULL)
        end
    end
    if s == C_NULL
        sp[] = s = SDL_CreateSurface(w, h, fmt)
        if s == C_NULL
            vb_error(errmsg, "%s", unsafe_string(SDL_GetError()))
            return false
        end
    end

    surface = unsafe_load(s)
    pixels, pitch = Ptr{UInt8}(surface.pixels), Int(surface.pitch)
    ch = div(h + 1, 2)
    data, linesize = f.data, f.linesize

    if format == AV_PIX_FMT_YUV420P || format == AV_PIX_FMT_YUVJ420P
        cpitch = div(pitch + 1, 2)
        u = pixels + pitch * h
        v = u + cpitch * ch

        copy_plane(pixels, pitch, data[1], linesize[1], w, h)
        copy_plane(u, cpitch, data[2], linesize[2], div(w + 1, 2), ch)
        copy_plane(v, cpitch, data[3], linesize[3], div(w + 1, 2), ch)
    elseif format == AV_PIX_FMT_NV12
        copy_plane(pixels, pitch, data[1], linesize[1], w, h)
        copy_plane(pixels + pitch * h, pitch, data[2], linesize[2], 2 * div(w + 1, 2), ch)
    elseif format == AV_PIX_FMT_P010LE
        copy_plane(pixels, pitch, data[1], linesize[1], 2 * w, h)
        copy_plane(pixels + pitch * h, pitch, data[2], linesize[2], 4 * div(w + 1, 2), ch)
    elseif format == AV_PIX_FMT_YUV420P10LE
        copy_p010(s, f)
    end
    SDL_SetSurfaceColorspace(s, frame_colorspace_vid_ffmpeg(f))

    return true
end

# PORT: vid_ffmpeg.c sample
"Sample `i` of channel `c` as a float"
function sample(
    planes::Ptr{Ptr{UInt8}},
    planar::Bool,
    bytes::Int,
    fmt::Integer,
    i::Int,
    c::Int,
    channels::Int
)::Float32
    p = if planar
        unsafe_load(planes, c + 1) + i * bytes
    else
        unsafe_load(planes) + (i * channels + c) * bytes
    end

    if fmt == AV_SAMPLE_FMT_U8
        return Float32(Int(unsafe_load(p)) - 128) / 128.0f0
    elseif fmt == AV_SAMPLE_FMT_S16
        return Float32(unsafe_load(Ptr{Int16}(p))) / 32768.0f0
    elseif fmt == AV_SAMPLE_FMT_S32
        return Float32(unsafe_load(Ptr{Int32}(p))) / 2147483648.0f0
    elseif fmt == AV_SAMPLE_FMT_FLT
        return unsafe_load(Ptr{Float32}(p))
    elseif fmt == AV_SAMPLE_FMT_DBL
        return Float32(unsafe_load(Ptr{Float64}(p)))
    else
        return 0.0f0
    end
end

# PORT: vid_ffmpeg.c frame_to_samples
function frame_to_samples(
    r::ff_reader, f::Ptr{AVFrame}, out::vb_samples, errmsg::Ref{String}
)::Bool
    channels = channel_count(r.adec)
    fmt = av_get_packed_sample_fmt(f.format)
    planar = av_sample_fmt_is_planar(f.format) != 0
    bytes = Int(av_get_bytes_per_sample(f.format))
    n = Int(f.nb_samples)
    need = n * channels

    if fmt == AV_SAMPLE_FMT_S64 || bytes == 0
        vb_error(
            errmsg,
            "Unsupported sample format: %s",
            text_or(av_get_sample_fmt_name(f.format), "?")
        )
        return false
    end
    if need > length(r.samples)
        resize!(r.samples, need)
    end
    planes = f.extended_data
    for i in 0:(n - 1), c in 0:(channels - 1)
        r.samples[i * channels + c + 1] = sample(planes, planar, bytes, fmt, i, c, channels)
    end
    out.data = r.samples
    out.frames = n

    return true
end

# PORT: vid_ffmpeg.c end_of_stream
# SYNC 11.0.4: a7be7194e
"""
FFmpeg 9 ends an HTTP body without a length, such as a chunked response, with AVERROR(EIO) rather than AVERROR_EOF.  We cannot
tell this from a dropped connection, which older versions ended with AVERROR_EOF as well.  Custom I/O is excluded: there EIO is a
read error of the Prolog stream.
"""
function end_of_stream(r::ff_reader, rc::Integer)::Bool
    rc == AVERROR_EOF && return true
    if rc == AVERROR(Base.Libc.EIO) && r.avio == C_NULL && r.fmt.pb != C_NULL
        pb = r.fmt.pb

        return pb.eof_reached != 0 && pb.seekable & AVIO_SEEKABLE_NORMAL == 0
    end

    return false
end

# PORT: vid_ffmpeg.c vb_read
function vb_read(
    r::ff_reader, frame::Ref{Ptr{SDL_Surface}}, samples::vb_samples, pts::Ref{Float64},
    errmsg::Ref{String}
)::vb_status
    again = AVERROR(Base.Libc.EAGAIN)

    while true
        if !r.video_done
            rc = avcodec_receive_frame(r.dec, r.frame)
            if rc == 0
                t = r.frame.best_effort_timestamp
                ok = frame_to_surface(r.frame, frame, errmsg)

                pts[] = t == AV_NOPTS_VALUE ? 0.0 : t * r.time_base - r.start
                av_frame_unref(r.frame)
                return ok ? VB_FRAME : VB_ERROR
            end
            if rc == AVERROR_EOF
                r.video_done = true
            elseif rc != again
                av_error(errmsg, "decode", rc)
                return VB_ERROR
            end
        end

        if !r.audio_done
            rc = avcodec_receive_frame(r.adec, r.frame)
            if rc == 0
                t = r.frame.best_effort_timestamp
                ok = frame_to_samples(r, r.frame, samples, errmsg)

                pts[] = t == AV_NOPTS_VALUE ? -1.0 : t * r.atime_base - r.start
                av_frame_unref(r.frame)
                return ok ? VB_AUDIO : VB_ERROR
            end
            if rc == AVERROR_EOF
                r.audio_done = true
            elseif rc != again
                av_error(errmsg, "decode audio", rc)
                return VB_ERROR
            end
        end

        r.video_done && r.audio_done && return VB_EOF
        r.eof && return VB_EOF         # drained; should not happen

        rc = av_read_frame(r.fmt, r.pkt)
        if end_of_stream(r, rc)
            r.eof = true
            avcodec_send_packet(r.dec, C_NULL)             # flush the decoders
            r.adec != C_NULL && avcodec_send_packet(r.adec, C_NULL)
            continue
        end
        if rc < 0
            av_error(errmsg, "read", rc)
            return VB_ERROR
        end
        if r.pkt.stream_index == r.stream
            rc = avcodec_send_packet(r.dec, r.pkt)
        elseif r.pkt.stream_index == r.astream
            rc = avcodec_send_packet(r.adec, r.pkt)
        end
        av_packet_unref(r.pkt)
        if rc < 0 && rc != again && rc != AVERROR_INVALIDDATA
            av_error(errmsg, "decode", rc)
            return VB_ERROR
        end
    end
end

# PORT: vid_ffmpeg.c vb_seek
function vb_seek(r::ff_reader, t::Float64, errmsg::Ref{String})::Bool
    ts = unsafe_trunc(Int64, (t + r.start) / r.time_base)
    rc = av_seek_frame(r.fmt, r.stream, ts, AVSEEK_FLAG_BACKWARD)

    if rc < 0
        av_error(errmsg, "seek", rc)
        return false
    end
    avcodec_flush_buffers(r.dec)
    r.adec != C_NULL && avcodec_flush_buffers(r.adec)
    r.eof = false
    r.video_done = false
    r.audio_done = r.adec == C_NULL

    return true
end

# ── WRITING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_ffmpeg.c vb_writer as ff_writer
mutable struct ff_writer <: vb_writer
    fmt::Ptr{AVFormatContext}
    enc::Ptr{AVCodecContext}
    stream::Ptr{AVStream}
    frame::Ptr{AVFrame}
    pkt::Ptr{AVPacket}
    last_pts::Int64
    frame_duration::Int64              # in time_base units
    header::Bool                       # header was written
    # audio
    aenc::Ptr{AVCodecContext}          # NULL if there is no audio
    astream::Ptr{AVStream}
    aframe::Ptr{AVFrame}
    channels::Int
    frame_size::Int                    # samples per encoder frame
    asamples::Int64                    # samples encoded
    pending::Vector{Float32}           # samples not yet encoded
    npending::Int                      # sample frames in pending
    apending::Int                      # allocated sample frames
    avio::Ptr{AVIOContext}             # custom output or NULL
    write::Union{Nothing, Function}
    closure::Union{Nothing, WsStruct}
end
function ff_writer()
    return ff_writer(
        C_NULL,
        C_NULL,
        C_NULL,
        C_NULL,
        C_NULL,
        0,
        0,
        false,
        C_NULL,
        C_NULL,
        C_NULL,
        0,
        0,
        0,
        Float32[],
        0,
        0,
        C_NULL,
        nothing,
        nothing
    )
end

# PORT: vid_ffmpeg.c default_encoders
"""
Encoders we try if the user does not name one, best first.  We skip hardware encoders, which need a device.

After libx264, the encoders of the OS: an LGPL build of ffmpeg for Windows or macOS has no libx264, but encodes H.264 and HEVC using
Media Foundation or VideoToolbox.
"""
const default_encoders = [
    "libx264",
    "h264_videotoolbox",
    "h264_mf",
    "libopenh264",
    "libx265",
    "hevc_videotoolbox",
    "hevc_mf",
    "libsvtav1",
    "libaom-av1",
    "libvpx-vp9",
    "libvpx",
    "mpeg4"
]

# PORT: vid_ffmpeg.c audio_encoders
const audio_encoders = [
    "aac_at", "aac", "libfdk_aac", "libopus", "libvorbis", "libmp3lame", "aac_mf"
]

# PORT: vid_ffmpeg.c find_encoder
function find_encoder(
    name::Union{Nothing, String}, ofmt::Ptr{AVOutputFormat}, candidates::Vector{String}
)::Ptr{AVCodec}
    if name !== nothing
        c = avcodec_find_encoder_by_name(name)

        if c == C_NULL
            d = avcodec_descriptor_get_by_name(name)
            if d != C_NULL
                c = avcodec_find_encoder(d.id)
            end
        end
        return c
    end

    for n in candidates
        c = avcodec_find_encoder_by_name(n)

        if c != C_NULL && avformat_query_codec(ofmt, c.id, FF_COMPLIANCE_NORMAL) != 0
            return c                   # < 0: the format does not know
        end
    end

    return C_NULL
end

"""
What the encoder supports, a list C ends with a special value, or NULL.  `field` is what the struct says, which counts for older
libraries.  The version of the library decides, C asks that of the headers.
"""
function supported_config(c::Ptr{AVCodec}, config::Int, field::Ptr{Cint})::Ptr{Cint}
    avcodec_version() >= AV_VERSION_INT(61, 13, 100) || return field
    list = Ref(Ptr{Cint}(C_NULL))
    avcodec_get_supported_config(C_NULL, c, config, 0, list, C_NULL)
    return list[]
end

"`v` is in the list, which ends with `none`."
function in_config(list::Ptr{Cint}, v::Int, none::Int)::Bool
    while (x = unsafe_load(list)) != none
        x == v && return true
        list += sizeof(Cint)
    end
    return false
end

# PORT: vid_ffmpeg.c supports_pix_fmt
function supports_pix_fmt(c::Ptr{AVCodec}, fmt::Int)::Bool
    fmts = supported_config(c, AV_CODEC_CONFIG_PIX_FORMAT, c.pix_fmts)

    fmts == C_NULL && return fmt == AV_PIX_FMT_YUV420P
    return in_config(fmts, fmt, AV_PIX_FMT_NONE)
end

# PORT: vid_ffmpeg.c supports_sample_fmt
function supports_sample_fmt(c::Ptr{AVCodec}, fmt::Int)::Bool
    fmts = supported_config(c, AV_CODEC_CONFIG_SAMPLE_FORMAT, c.sample_fmts)

    fmts == C_NULL && return false
    return in_config(fmts, fmt, AV_SAMPLE_FMT_NONE)
end

# PORT: vid_ffmpeg.c supported_rate
"The rate closest to `rate` that the encoder supports, preferring a higher one"
function supported_rate(c::Ptr{AVCodec}, rate::Int)::Int
    rates = supported_config(c, AV_CODEC_CONFIG_SAMPLE_RATE, c.supported_samplerates)

    rates == C_NULL && return rate
    return closest_rate(rates, rate)
end
"The loop of supported_rate()."
function closest_rate(rates::Ptr{Cint}, rate::Int)::Int
    best = 0

    while (r = Int(unsafe_load(rates))) != 0
        r == rate && return rate
        if best == 0 || (r > rate && (best < rate || r < best)) ||
            (r < rate && best < rate && r > best)
            best = r
        end
        rates += sizeof(Cint)
    end

    return best
end

# PORT: vid_ffmpeg.c open_audio as open_audio_vid_ffmpeg
"Add the audio stream to w.  We give the encoder planar or interleaved floats or 16-bit integers."
function open_audio_vid_ffmpeg(w::ff_writer, spec::vb_wspec, errmsg::Ref{String})::Bool
    c = find_encoder(nothing, w.fmt.oformat, audio_encoders)

    if c == C_NULL
        vb_error(errmsg, "No audio encoder for %s", unsafe_string(w.fmt.oformat.name))
        return false
    end
    if supports_sample_fmt(c, AV_SAMPLE_FMT_FLTP)
        sfmt = AV_SAMPLE_FMT_FLTP
    elseif supports_sample_fmt(c, AV_SAMPLE_FMT_FLT)
        sfmt = AV_SAMPLE_FMT_FLT
    elseif supports_sample_fmt(c, AV_SAMPLE_FMT_S16)
        sfmt = AV_SAMPLE_FMT_S16
    else
        vb_error(errmsg, "No sample format for %s", unsafe_string(c.name))
        return false
    end

    w.aenc = avcodec_alloc_context3(c)
    if w.aenc == C_NULL
        vb_error(errmsg, "%s", "cannot create audio encoder")
        return false
    end
    w.channels = spec.audio_channels
    spec.audio_rate = supported_rate(c, spec.audio_rate)
    w.aenc.sample_fmt = sfmt
    w.aenc.sample_rate = spec.audio_rate
    w.aenc.time_base = AVRational(1, spec.audio_rate)
    w.aenc.bit_rate = 64000 * w.channels
    av_channel_layout_default(address_of(w.aenc, :ch_layout), w.channels)
    if w.fmt.oformat.flags & AVFMT_GLOBALHEADER != 0
        w.aenc.flags |= AV_CODEC_FLAG_GLOBAL_HEADER
    end
    rc = avcodec_open2(w.aenc, c, C_NULL)
    if rc < 0
        av_error(errmsg, unsafe_string(c.name), rc)
        return false
    end
    w.astream = avformat_new_stream(w.fmt, C_NULL)
    if w.astream == C_NULL ||
        avcodec_parameters_from_context(w.astream.codecpar, w.aenc) < 0
        vb_error(errmsg, "%s", "cannot create audio stream")
        return false
    end
    w.astream.time_base = w.aenc.time_base
    w.frame_size = w.aenc.frame_size > 0 ? w.aenc.frame_size : 1024
    w.aframe = av_frame_alloc()
    spec.audio_codec = unsafe_string(c.name)

    return true
end

# PORT: vid_ffmpeg.c default_bitrate
"About 0.12 bit per pixel, for encoders without a quality setting"
function default_bitrate(enc::Ptr{AVCodecContext})::Int64
    fps = enc.framerate.num != 0 ? av_q2d(enc.framerate) : 30.0

    return unsafe_trunc(Int64, enc.width * enc.height * fps * 0.12)
end

# PORT: vid_ffmpeg.c set_quality
"""
Set the quality (0..100) using the options of the common encoders.  Without a quality, we use a fast preset, so recording keeps up.
"""
function set_quality(
    enc::Ptr{AVCodecContext}, c::Ptr{AVCodec}, quality::Int, live::Bool, bitrate::Int
)::Nothing
    priv = enc.priv_data
    n = unsafe_string(c.name)

    if live                            # frames leave at once
        enc.max_b_frames = 0
    end
    if bitrate > 0                     # about constant
        enc.bit_rate = bitrate
        enc.rc_max_rate = bitrate
        enc.rc_buffer_size = bitrate
        quality = -1
    end

    if streq(n, "libx264") || streq(n, "libx265")
        av_opt_set(priv, "preset", live ? "veryfast" : "fast", 0)
        live && av_opt_set(priv, "tune", "zerolatency", 0)
        quality >= 0 && av_opt_set_int(priv, "crf", div(51 * (100 - quality), 100), 0)
    elseif streq(n, "libsvtav1")
        av_opt_set_int(priv, "preset", 10, 0)
        quality >= 0 && av_opt_set_int(priv, "crf", div(63 * (100 - quality), 100), 0)
    elseif streq(n, "libaom-av1")
        av_opt_set_int(priv, "cpu-used", 8, 0)
        av_opt_set(priv, "usage", "realtime", 0)
        quality >= 0 && av_opt_set_int(priv, "crf", div(63 * (100 - quality), 100), 0)
    elseif occursin("_videotoolbox", n)
        av_opt_set_int(priv, "allow_sw", 1, 0)             # also without hardware
        live && av_opt_set_int(priv, "realtime", 1, 0)
        if quality >= 0
            enc.global_quality = quality > 0 ? quality : 1 # 1..100
        elseif bitrate <= 0
            enc.bit_rate = default_bitrate(enc)
        end
    elseif occursin("_mf", n)
        if live
            av_opt_set(priv, "scenario", "live_streaming", 0)
            av_opt_set(priv, "rate_control", "cbr", 0)
        elseif quality >= 0
            av_opt_set(priv, "rate_control", "quality", 0)
            av_opt_set_int(priv, "quality", quality, 0)
        elseif bitrate <= 0
            enc.bit_rate = default_bitrate(enc)
        end
    elseif startswith(n, "libvpx")
        av_opt_set(priv, "deadline", "realtime", 0)
        av_opt_set_int(priv, "cpu-used", 8, 0)
        if bitrate <= 0
            av_opt_set_int(
                priv, "crf", quality >= 0 ? 4 + div(59 * (100 - quality), 100) : 32, 0
            )
            enc.bit_rate = 0
        end
    elseif bitrate <= 0
        q = quality >= 0 ? 2 + div(29 * (100 - quality), 100) : 4

        enc.flags |= AV_CODEC_FLAG_QSCALE
        enc.global_quality = FF_QP2LAMBDA * q
    end
    return nothing
end

# PORT: vid_ffmpeg.c target_format
"The container for a target without an explicit format.  NULL guesses it from the extension, e.g., .m3u8 is HLS."
function target_format(file::Union{Nothing, String}, spec::vb_wspec)::Union{Nothing, String}
    spec.format !== nothing && return spec.format
    file === nothing && return "mp4"
    startswith(file, "rtmp") && return "flv"
    startswith(file, "rtp://") && return "rtp_mpegts"
    if startswith(file, "srt://") || startswith(file, "udp://") ||
        startswith(file, "tcp://")
        return "mpegts"
    end

    return nothing
end

# PORT: vid_ffmpeg.c target_write
"Output to the write callback"
function target_write(opaque::Ptr{Cvoid}, buf::Ptr{UInt8}, size::Cint)::Cint
    w = record_of(opaque)::ff_writer

    return if callField(Bool, w.write::Function, w.closure, Ptr{Cvoid}(buf), Int(size))
        size
    else
        AVERROR(Base.Libc.EIO)
    end
end

# PORT: vid_ffmpeg.c header_options
"""
Options for the header.  An MP4 that is not written to a file is fragmented, so it can be played while it arrives.  Live HLS keeps a
few short segments.
"""
function header_options(
    w::ff_writer, file::Union{Nothing, String}, spec::vb_wspec
)::Base.RefValue{Ptr{AVDictionary}}
    d = Ref(Ptr{AVDictionary}(C_NULL))
    name = unsafe_string(w.fmt.oformat.name)
    stream = file === nothing || occursin("://", file)

    if (occursin("mp4", name) || occursin("mov", name)) && (stream || spec.live)
        av_dict_set(d, "movflags", "frag_keyframe+empty_moov+default_base_moof", 0)
    end
    if streq(name, "hls")
        av_dict_set(d, "hls_time", "2", 0)
        if spec.live
            av_dict_set(d, "hls_list_size", "6", 0)
            av_dict_set(d, "hls_flags", "delete_segments", 0)
        else
            av_dict_set(d, "hls_list_size", "0", 0)
        end
    end

    return d
end

# PORT: vid_ffmpeg.c open_video_encoder
"""
Create and open w->enc for codec.  An encoder of the OS may fail to open, e.g., Media Foundation on a Windows N edition.
"""
function open_video_encoder(
    w::ff_writer, codec::Ptr{AVCodec}, spec::vb_wspec, fps::Float64, pixp::Ref{Int},
    errmsg::Ref{String}
)::Bool
    pix = supports_pix_fmt(codec, AV_PIX_FMT_NV12) ? AV_PIX_FMT_NV12 : AV_PIX_FMT_YUV420P
    hd = spec.height >= 720

    w.enc = avcodec_alloc_context3(codec)
    if w.enc == C_NULL
        vb_error(errmsg, "%s", "cannot create encoder")
        return false
    end
    w.enc.width = spec.width
    w.enc.height = spec.height
    w.enc.pix_fmt = pix
    w.enc.time_base = AVRational(1, 1000)
    w.enc.framerate = av_d2q(fps, 100000)
    w.enc.gop_size = unsafe_trunc(Cint, fps * 2)
    w.enc.color_range = AVCOL_RANGE_MPEG
    w.enc.colorspace = hd ? AVCOL_SPC_BT709 : AVCOL_SPC_SMPTE170M
    w.enc.color_primaries = hd ? AVCOL_PRI_BT709 : AVCOL_PRI_SMPTE170M
    w.enc.color_trc = hd ? AVCOL_TRC_BT709 : AVCOL_TRC_SMPTE170M
    if w.fmt.oformat.flags & AVFMT_GLOBALHEADER != 0
        w.enc.flags |= AV_CODEC_FLAG_GLOBAL_HEADER
    end

    bitrate = spec.bitrate
    if spec.live && bitrate <= 0       # about 0.1 bits per pixel
        bitrate = Int(unsafe_trunc(Cint, spec.width * spec.height * fps * 0.1))
    end
    set_quality(w.enc, codec, spec.quality, spec.live, bitrate)

    rc = avcodec_open2(w.enc, codec, C_NULL)
    if rc < 0
        av_error(errmsg, unsafe_string(codec.name), rc)
        free_field!(avcodec_free_context, w, Val(:enc))
        return false
    end
    pixp[] = pix

    return true
end

"The part of vb_open_writer() that chooses the video encoder and opens it.  NULL where C goes to `error`."
function choose_video_encoder(
    w::ff_writer, spec::vb_wspec, fps::Float64, pix::Ref{Int}, errmsg::Ref{String}
)::Ptr{AVCodec}
    if spec.codec !== nothing
        codec = find_encoder(spec.codec, w.fmt.oformat, String[])
        if codec == C_NULL
            vb_error(errmsg, "No encoder for %s", spec.codec)
            return C_NULL
        end
        return if open_video_encoder(w, codec, spec, fps, pix, errmsg)
            codec
        else
            Ptr{AVCodec}(C_NULL)
        end
    end

    errmsg[] = ""                      # the first of the candidates that opens
    for n in default_encoders
        c = avcodec_find_encoder_by_name(n)
        err = Ref("")

        if c != C_NULL &&
            avformat_query_codec(w.fmt.oformat, c.id, FF_COMPLIANCE_NORMAL) != 0
            open_video_encoder(w, c, spec, fps, pix, err) && return c
            if isempty(errmsg[])       # report the first failure
                errmsg[] = err[]
            end
        end
    end
    isempty(errmsg[]) &&
        vb_error(errmsg, "No encoder for %s", unsafe_string(w.fmt.oformat.name))
    return C_NULL
end

"The body of vb_open_writer() between `init_ffmpeg()` and its last assignments.  The codec, or NULL where C goes to `error`."
function open_target(
    w::ff_writer, file::Union{Nothing, String}, spec::vb_wspec, pix::Ref{Int},
    errmsg::Ref{String}
)::Ptr{AVCodec}
    target = file !== nothing ? file : "stream"
    failed = Ptr{AVCodec}(C_NULL)

    w.last_pts = AV_NOPTS_VALUE
    fmt = Ref(w.fmt)
    rc = avformat_alloc_output_context2(
        fmt, C_NULL, c_text(target_format(file, spec)), c_text(file)
    )
    w.fmt = fmt[]
    if rc < 0
        av_error(errmsg, target, rc)
        return failed
    end
    if spec.live || file === nothing   # do not keep data in a buffer
        w.fmt.flush_packets = 1
    end
    fps = spec.frame_rate > 0 ? spec.frame_rate : 30.0

    codec = choose_video_encoder(w, spec, fps, pix, errmsg)
    codec == C_NULL && return failed
    w.stream = avformat_new_stream(w.fmt, C_NULL)
    if w.stream == C_NULL || avcodec_parameters_from_context(w.stream.codecpar, w.enc) < 0
        vb_error(errmsg, "%s", "cannot create stream")
        return failed
    end
    w.stream.time_base = w.enc.time_base
    w.stream.avg_frame_rate = w.enc.framerate
    w.frame_duration = llround_vid_ffmpeg(1000.0 / fps)
    if spec.audio_rate > 0 && !open_audio_vid_ffmpeg(w, spec, errmsg)
        return failed
    end
    if file === nothing
        buf = av_malloc(AVIO_BUFSIZE)

        w.write = spec.write
        w.closure = spec.closure
        if buf != C_NULL
            write = @cfunction(target_write, Cint, (Ptr{Cvoid}, Ptr{UInt8}, Cint))
            w.avio = avio_alloc_context(
                buf, AVIO_BUFSIZE, 1, record_pointer(w), C_NULL, write, C_NULL
            )
        end
        if w.avio == C_NULL
            av_free(buf)
            vb_error(errmsg, "%s", "out of memory")
            return failed
        end
        w.avio.seekable = 0
        w.fmt.pb = w.avio
        w.fmt.flags |= AVFMT_FLAG_CUSTOM_IO
    elseif w.fmt.oformat.flags & AVFMT_NOFILE == 0
        rc = avio_open(address_of(w.fmt, :pb), file, AVIO_FLAG_WRITE)
        if rc < 0
            av_error(errmsg, file, rc)
            return failed
        end
    end

    opts = header_options(w, file, spec)
    rc = avformat_write_header(w.fmt, opts)
    av_dict_free(opts)
    if rc < 0
        av_error(errmsg, target, rc)
        return failed
    end
    return codec
end

"C's llround(): half away from zero."
llround_vid_ffmpeg(x::Float64)::Int64 = unsafe_trunc(Int64, round(x, RoundNearestTiesAway))

# PORT: vid_ffmpeg.c vb_open_writer
function vb_open_writer(
    file::Union{Nothing, String},
    spec::vb_wspec,
    format::Ref{SDL_PixelFormat},
    colorspace::Ref{SDL_Colorspace},
    errmsg::Ref{String}
)::Union{Nothing, vb_writer}
    w = ff_writer()
    pix = Ref(AV_PIX_FMT_NONE)

    init_ffmpeg()
    codec = open_target(w, file, spec, pix, errmsg)
    if codec == C_NULL
        vb_close_writer(w, errmsg)
        return nothing
    end
    w.header = true
    w.frame = av_frame_alloc()
    w.pkt = av_packet_alloc()

    spec.codec = unsafe_string(codec.name)
    format[] = pix[] == AV_PIX_FMT_NV12 ? SDL_PIXELFORMAT_NV12 : SDL_PIXELFORMAT_IYUV
    colorspace[] =
        spec.height >= 720 ? SDL_COLORSPACE_BT709_LIMITED : SDL_COLORSPACE_BT601_LIMITED

    return w
end

# PORT: vid_ffmpeg.c drain_encoder
"Write the packets the encoder has ready"
function drain_encoder(
    w::ff_writer, enc::Ptr{AVCodecContext}, st::Ptr{AVStream}, errmsg::Ref{String}
)::Bool
    while true
        rc = avcodec_receive_packet(enc, w.pkt)

        if rc == AVERROR(Base.Libc.EAGAIN) || rc == AVERROR_EOF
            return true
        end
        if rc < 0
            av_error(errmsg, "encode", rc)
            return false
        end
        av_packet_rescale_ts(w.pkt, enc.time_base, st.time_base)
        w.pkt.stream_index = st.index
        rc = av_interleaved_write_frame(w.fmt, w.pkt)
        if rc < 0
            av_error(errmsg, "write", rc)
            return false
        end
    end
end

"C's `f->data[i] = p`, `f->linesize[i] = n`, counted from 0."
function set_plane(f::Ptr{AVFrame}, i::Int, p::Ptr{UInt8}, n::Integer)::Nothing
    unsafe_store!(Ptr{Ptr{UInt8}}(address_of(f, :data)), p, i + 1)
    unsafe_store!(Ptr{Cint}(address_of(f, :linesize)), n, i + 1)
    return nothing
end

# PORT: vid_ffmpeg.c vb_write_frame
function vb_write_frame(
    w::ff_writer, s::Ptr{SDL_Surface}, pts::Float64, errmsg::Ref{String}
)::Bool
    f = w.frame
    surface = unsafe_load(s)
    pixels, pitch, h = Ptr{UInt8}(surface.pixels), Int(surface.pitch), Int(surface.h)
    t = llround_vid_ffmpeg(pts * 1000)
    ch = div(h + 1, 2)

    if w.last_pts != AV_NOPTS_VALUE && t <= w.last_pts
        t = w.last_pts + 1             # pts must increase
    end
    w.last_pts = t

    f.format = w.enc.pix_fmt
    f.width = surface.w
    f.height = h
    f.pts = t
    f.duration = w.frame_duration
    set_plane(f, 0, pixels, pitch)
    if w.enc.pix_fmt == AV_PIX_FMT_NV12
        set_plane(f, 1, pixels + pitch * h, pitch)
    else
        cpitch = div(pitch + 1, 2)

        set_plane(f, 1, pixels + pitch * h, cpitch)
        set_plane(f, 2, pixels + pitch * h + cpitch * ch, cpitch)
    end

    rc = avcodec_send_frame(w.enc, f)  # copies the data
    f.data = ntuple(_ -> Ptr{UInt8}(C_NULL), Val(8))
    if rc < 0
        av_error(errmsg, "encode", rc)
        return false
    end

    return drain_encoder(w, w.enc, w.stream, errmsg)
end

"The switch of encode_audio(): `n` sample frames of `in_` in the format of the encoder."
function fill_audio(f::Ptr{AVFrame}, in_::Vector{Float32}, n::Int, ch::Int)::Nothing
    if f.format == AV_SAMPLE_FMT_FLTP
        for c in 0:(ch - 1)
            out = Ptr{Float32}(unsafe_load(f.extended_data, c + 1))

            for i in 0:(n - 1)
                unsafe_store!(out, in_[i * ch + c + 1], i + 1)
            end
        end
    elseif f.format == AV_SAMPLE_FMT_FLT
        GC.@preserve in_ unsafe_copyto!(Ptr{Float32}(f.data[1]), pointer(in_), n * ch)
    elseif f.format == AV_SAMPLE_FMT_S16
        out16 = Ptr{Int16}(f.data[1])

        for i in 1:(n * ch)
            v = if in_[i] < -1.0f0
                -1.0f0
            elseif in_[i] > 1.0f0
                1.0f0
            else
                in_[i]
            end

            unsafe_store!(out16, unsafe_trunc(Int64, round(v * 32767.0f0)) % Int16, i)
        end
    end
    return nothing
end

# PORT: vid_ffmpeg.c encode_audio
"Encode the first n sample frames of pending"
function encode_audio(w::ff_writer, n::Int, errmsg::Ref{String})::Bool
    f = w.aframe
    ch = w.channels

    f.nb_samples = n
    f.format = w.aenc.sample_fmt
    f.sample_rate = w.aenc.sample_rate
    av_channel_layout_copy(address_of(f, :ch_layout), address_of(w.aenc, :ch_layout))
    rc = av_frame_get_buffer(f, 0)
    if rc < 0
        av_error(errmsg, "audio", rc)
        return false
    end

    fill_audio(f, w.pending, n, ch)
    f.pts = w.asamples
    w.asamples += n

    rc = avcodec_send_frame(w.aenc, f)
    av_frame_unref(f)
    if rc < 0
        av_error(errmsg, "encode audio", rc)
        return false
    end
    w.npending -= n
    copyto!(w.pending, 1, w.pending, n * ch + 1, w.npending * ch)

    return drain_encoder(w, w.aenc, w.astream, errmsg)
end

# PORT: vid_ffmpeg.c vb_write_audio
function vb_write_audio(
    w::ff_writer, samples::Vector{Float32}, frames::Int, errmsg::Ref{String}
)::Bool
    ch = w.channels

    if w.aenc == C_NULL
        vb_error(errmsg, "%s", "the video has no audio")
        return false
    end
    if w.npending + frames > w.apending
        size = w.npending + frames + w.frame_size

        resize!(w.pending, size * ch)
        w.apending = size
    end
    copyto!(w.pending, w.npending * ch + 1, samples, 1, frames * ch)
    w.npending += frames

    while w.npending >= w.frame_size
        encode_audio(w, w.frame_size, errmsg) || return false
    end

    return true
end

# PORT: vid_ffmpeg.c vb_close_writer
function vb_close_writer(w::ff_writer, errmsg::Ref{String})::Bool
    ok = true

    if w.header
        if w.aenc != C_NULL
            if w.npending > 0          # the last frame may be shorter
                ok = encode_audio(w, w.npending, errmsg)
            end
            avcodec_send_frame(w.aenc, C_NULL)
            ok = drain_encoder(w, w.aenc, w.astream, errmsg) && ok
        end
        avcodec_send_frame(w.enc, C_NULL)
        ok = drain_encoder(w, w.enc, w.stream, errmsg) && ok
        rc = av_write_trailer(w.fmt)
        if ok && rc < 0
            av_error(errmsg, "write", rc)
            ok = false
        end
    end
    if w.avio != C_NULL
        avio_flush(w.avio)
        av_freep(address_of(w.avio, :buffer))
        free_field!(avio_context_free, w, Val(:avio))
        if w.fmt != C_NULL
            w.fmt.pb = C_NULL
        end
    elseif w.fmt != C_NULL && w.fmt.oformat.flags & AVFMT_NOFILE == 0
        avio_closep(address_of(w.fmt, :pb))
    end
    free_field!(av_frame_free, w, Val(:frame))
    free_field!(av_frame_free, w, Val(:aframe))
    free_field!(av_packet_free, w, Val(:pkt))
    free_field!(avcodec_free_context, w, Val(:enc))
    free_field!(avcodec_free_context, w, Val(:aenc))
    empty!(w.pending)
    avformat_free_context(w.fmt)
    w.fmt = C_NULL
    forget_record(w)

    return ok
end

# ── CAPABILITIES ────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_ffmpeg.c common_codecs
const common_codecs = [
    AV_CODEC_ID_H264,
    AV_CODEC_ID_HEVC,
    AV_CODEC_ID_AV1,
    AV_CODEC_ID_VP9,
    AV_CODEC_ID_VP8,
    AV_CODEC_ID_MPEG4,
    AV_CODEC_ID_MPEG2VIDEO,
    AV_CODEC_ID_PRORES,
    AV_CODEC_ID_MJPEG
]

# PORT: vid_ffmpeg.c vb_codecs
function vb_codecs(encode::Bool, f, closure)::Nothing
    for id in common_codecs
        ok = false

        if encode
            for n in default_encoders
                c = avcodec_find_encoder_by_name(n)

                ok = c != C_NULL && c.id == id
                ok && break
            end
        else
            ok = avcodec_find_decoder(id) != C_NULL
        end
        ok && f(unsafe_string(avcodec_get_name(id)), closure)
    end
    return nothing
end
