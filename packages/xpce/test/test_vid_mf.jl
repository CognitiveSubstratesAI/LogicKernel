# ORIGINAL: test of packages/xpce/src/sdl/vid_mf.jl. XPCE.jl includes the file on Windows only; here it is put into XPCE on every
# system, over the ffmpeg backend, whose vb_open_reader(), vb_open_writer() and vb_codecs() it replaces. The expected values are worked
# out from vid_mf.c. NOTHING here calls Windows: the functions of Media Foundation are fakes, their objects are numbers with a table of
# attributes, and no film was ever read or written with this file. Only the call through an object's table of functions is a real one.
include("booted_media.jl")
include("msw_files.jl")
load_msw(X)
isdefined(X, :S_vid_mf) ||
    Base.include(X, joinpath(@__DIR__, "..", "src", "sdl", "vid_mf.jl"))

const OK, BAD = Int32(0), 0x80004005 % Int32
"An object of COM with an address and a table of functions, of which those of `entries` exist: `number => pointer`."
function com_object(entries...)
    table = fill(Ptr{Cvoid}(16), 43)
    foreach(((n, f),) -> table[n + 1] = f, entries)
    object = [pointer(table)]
    push!(KEPT, table, object)
    return Ptr{Cvoid}(pointer(object))
end
const KEPT = Any[]
const TOLD = Any[]
get32(a::Ptr{Cvoid}, k::Ptr{X.GUID}, v::Ptr{UInt32})::Int32 =
    unsafe_load(k) == X.MF_MT_DEFAULT_STRIDE ? (unsafe_store!(v, 0x00000280); OK) : BAD
get64(a::Ptr{Cvoid}, k::Ptr{X.GUID}, v::Ptr{UInt64})::Int32 =
    (unsafe_store!(v, 0x0000000200000003); OK)
set64(a::Ptr{Cvoid}, k::Ptr{X.GUID}, v::UInt64)::Int32 =
    (push!(TOLD, (unsafe_load(k), v)); OK)
let_go(a::Ptr{Cvoid})::UInt32 = (push!(TOLD, a); UInt32(0))

@testset "a call through the table of an object; pairs and numbers (vid_mf.c:140-173)" begin
    a = com_object(
        2 => @cfunction(let_go, UInt32, (Ptr{Cvoid},)),
        7 => @cfunction(get32, Int32, (Ptr{Cvoid}, Ptr{X.GUID}, Ptr{UInt32})),
        8 => @cfunction(get64, Int32, (Ptr{Cvoid}, Ptr{X.GUID}, Ptr{UInt64})),
        22 => @cfunction(set64, Int32, (Ptr{Cvoid}, Ptr{X.GUID}, UInt64))
    )
    @test X.get_uint32(a, X.MF_MT_DEFAULT_STRIDE, 7) === 0x00000280
    @test X.get_uint32(a, X.MF_MT_YUV_MATRIX, 7) === 0x00000007                # the default
    hi, lo = Ref(UInt32(0)), Ref(UInt32(0))
    @test X.get_pair(a, X.MF_MT_FRAME_SIZE, hi, lo) == OK && (hi[], lo[]) == (2, 3)
    @test X.set_pair(a, X.MF_MT_FRAME_SIZE, 640, 480) == OK
    p = Ref(a)
    X.RELEASE(p)
    X.RELEASE(p)                                                               # is clear now
    @test p[] == C_NULL && TOLD == [(X.MF_MT_FRAME_SIZE, 0x00000280000001e0), a]
end

# Entry n of this table answers n, whatever else it is given.
for n in 0:42
    @eval $(Symbol(:entry_, n))(p::Ptr{Cvoid})::Int32 = $(Int32(n))
end
const NUMBERED = com_object(
    (n => @eval(@cfunction($(Symbol(:entry_, n)), Int32, (Ptr{Cvoid},))) for n in 0:42)...
)

@testset "the place of each method in its table (mfobjects.h, mfreadwrite.h)" begin
    a, z, k = NUMBERED, C_NULL, X.MF_MT_SUBTYPE
    @test (X.IUnknown_QueryInterface(a, k, z), X.IUnknown_Release(a)) == (0, 2)
    @test [
        f(a, k, z) for
        f in (X.IMFAttributes_GetUINT32, X.IMFAttributes_GetUINT64, X.IMFAttributes_GetGUID)
    ] == [7, 8, 10]
    @test X.IMFAttributes_GetBlob(a, k, z, 0, z) == 15
    @test [f(a, k, 0) for f in (X.IMFAttributes_SetUINT32, X.IMFAttributes_SetUINT64)] ==
        [21, 22]
    @test X.IMFAttributes_SetGUID(a, k, k) == 24 && X.IMFMediaType_GetMajorType(a, z) == 33
    @test (X.IMFSample_SetSampleTime(a, 0), X.IMFSample_SetSampleDuration(a, 0)) == (36, 38)
    @test (X.IMFSample_ConvertToContiguousBuffer(a, z), X.IMFSample_AddBuffer(a, z)) ==
        (41, 42)
    @test (
        X.IMFMediaBuffer_Lock(a, z, z, z),
        X.IMFMediaBuffer_Unlock(a),
        X.IMFMediaBuffer_SetCurrentLength(a, 0)
    ) == (3, 4, 6)
    @test (X.IMF2DBuffer_Lock2D(a, z, z), X.IMF2DBuffer_Unlock2D(a)) == (3, 4)
    @test (
        X.IMFSourceReader_SetStreamSelection(a, 0, 0),
        X.IMFSourceReader_GetNativeMediaType(a, 0, 0, z)
    ) == (4, 5)
    @test (
        X.IMFSourceReader_GetCurrentMediaType(a, 0, z),
        X.IMFSourceReader_SetCurrentMediaType(a, 0, z, z)
    ) == (6, 7)
    @test (
        X.IMFSourceReader_SetCurrentPosition(a, k, z),
        X.IMFSourceReader_ReadSample(a, 0, 0, z, z, z, z)
    ) == (8, 9)
    @test X.IMFSourceReader_GetPresentationAttribute(a, 0, k, z) == 12
    @test (
        X.IMFSinkWriter_AddStream(a, z, z), X.IMFSinkWriter_SetInputMediaType(a, 0, z, z)
    ) == (3, 4)
    @test (
        X.IMFSinkWriter_BeginWriting(a),
        X.IMFSinkWriter_WriteSample(a, 0, z),
        X.IMFSinkWriter_Finalize(a)
    ) == (5, 6, 11)
end

@testset "the structs and GUIDs of the headers" begin
    layout(T) = (sizeof(T), Int[fieldoffset(T, i) for i in 1:fieldcount(T)])   # computed from the text of the headers
    @test layout(X.GUID) == (16, [0, 4, 6, 8]) && layout(X.SIZE) == (8, [0, 4]) &&
        layout(X.MFOffset) == (4, [0, 2])
    @test layout(X.MFVideoArea) == (16, [0, 4, 8]) &&
        layout(X.MFT_REGISTER_TYPE_INFO) == (32, [0, 16])
    @test layout(X.PROPVARIANT) == (24, [0, 2, 4, 6, 8, 16])
    @test X.MFVideoFormat_H264 ==
        X.GUID(0x34363248, 0x0000, 0x0010, 0x80, 0x00, 0x00, 0xaa, 0x00, 0x38, 0x9b, 0x71)
    @test X.MFVideoFormat_NV12.Data1 == 0x3231564e && X.MFAudioFormat_AAC.Data1 == 0x1610
    @test X.codec_of(X.video_codecs, X.MFVideoFormat_VP90) == "vp9" &&
        X.codec_of(X.audio_codecs, X.MFAudioFormat_Float) == "pcm_f32"
    @test X.codec_of(X.video_codecs, X.MFAudioFormat_AAC) ==
        X.codec_of(X.video_codecs, nothing) == "unknown"
    @test allunique(c.subtype for c in [X.video_codecs; X.audio_codecs]) &&
        length(X.video_codecs) == 9
end

# ── from here the methods are fakes ─────────────────────────────────────────────────────────────────────

fakeable(
    :CoInitializeEx, :CoTaskMemFree, :FormatMessageA, :GetFullPathNameW,
    :IMF2DBuffer_Lock2D, :IMF2DBuffer_Unlock2D,
    :IMFAttributes_GetBlob, :IMFAttributes_GetGUID, :IMFAttributes_GetUINT32,
    :IMFAttributes_GetUINT64,
    :IMFAttributes_SetGUID, :IMFAttributes_SetUINT32, :IMFAttributes_SetUINT64,
    :IMFMediaBuffer_Lock,
    :IMFMediaBuffer_SetCurrentLength, :IMFMediaBuffer_Unlock, :IMFMediaType_GetMajorType,
    :IMFSample_AddBuffer,
    :IMFSample_ConvertToContiguousBuffer, :IMFSample_SetSampleDuration,
    :IMFSample_SetSampleTime,
    :IMFSinkWriter_AddStream, :IMFSinkWriter_BeginWriting, :IMFSinkWriter_Finalize,
    :IMFSinkWriter_SetInputMediaType,
    :IMFSinkWriter_WriteSample, :IMFSourceReader_GetCurrentMediaType,
    :IMFSourceReader_GetNativeMediaType,
    :IMFSourceReader_GetPresentationAttribute, :IMFSourceReader_ReadSample,
    :IMFSourceReader_SetCurrentMediaType,
    :IMFSourceReader_SetCurrentPosition, :IMFSourceReader_SetStreamSelection,
    :IUnknown_QueryInterface, :IUnknown_Release,
    :MFCreateAttributes, :MFCreateMediaType, :MFCreateMemoryBuffer, :MFCreateSample,
    :MFCreateSinkWriterFromURL,
    :MFCreateSourceReaderFromURL, :MFStartup, :MFTEnumEx, :MultiByteToWideChar,
    :PropVariantClear, :SDL_SetInitialized,
    :SDL_SetSurfaceColorspace, :SDL_ShouldInit
)

"The living objects: what they hold, by GUID or name."
const COM = Dict{Ptr{Cvoid}, Dict{Any, Any}}()
const NUMBER = Ref(UInt(0x1000))
object(kv...) = (p=Ptr{Cvoid}(NUMBER[] += 16); COM[p]=Dict{Any, Any}(kv...); p)
make(r) = (r[]=object(); OK)
keep(a, k, v) = (COM[a][k]=v; OK)
look(a, k, v) = haskey(COM[a], k) ? (v[]=COM[a][k]; OK) : BAD
fake(
    :IUnknown_Release,
    p -> (haskey(COM, p) || error("released twice"); delete!(COM, p); UInt32(0))
)
foreach(
    f -> fake(f, look),
    (:IMFAttributes_GetUINT32, :IMFAttributes_GetUINT64, :IMFAttributes_GetGUID)
)
foreach(
    f -> fake(f, keep),
    (:IMFAttributes_SetUINT32, :IMFAttributes_SetUINT64, :IMFAttributes_SetGUID)
)
fake(:IMFAttributes_GetBlob, (a, k, buf, size, len) -> (len[]=size; look(a, k, buf)))
fake(:IMFMediaType_GetMajorType, (t, v) -> look(t, X.MF_MT_MAJOR_TYPE, v))
foreach(f -> fake(f, make), (:MFCreateMediaType, :MFCreateSample))
fake(:MFCreateAttributes, (a, n) -> make(a))
fake(
    :FormatMessageA,
    (hr, buf) -> hr == BAD && (copyto!(buf, codeunits("No good.\r\n")); true)
)
fake(:CoInitializeEx, (_, how) -> OK)
fake(:SDL_ShouldInit, s -> false)
fake(:PropVariantClear, v -> OK)
fake(
    :MultiByteToWideChar,
    (page, flags, s, len, w, wlen) ->
        (w == C_NULL || copyto!(w, [Cwchar_t.(collect(s)); 0]); length(s) + 1)
)
fake(
    :GetFullPathNameW,
    (name, len, full, part) -> begin
        path = [Cwchar_t.(collect("C:\\")); name]
        full == C_NULL && return length(path)
        copyto!(full, path)
        return length(path) - 1
    end
)
fakenote(:SDL_SetSurfaceColorspace, true)
wide(s) = [Cwchar_t.(collect(s)); 0]
pair(hi, lo) = UInt64(hi) << 32 | UInt64(lo)

@testset "messages, COM and names (vid_mf.c:64-136)" begin
    err = Ref("")
    X.hr_error(err, "decode", BAD)
    @test err[] == "decode: No good. (0x80004005)"
    X.hr_error(err, "decode", Int32(-1))
    @test err[] == "decode: error (0xffffffff)"
    X.vb_error(err, "x"^300)
    @test err[] == "x"^255                                                     # VB_ERRLEN counts the closing 0

    @test X.ensure_com(err)
    fake(:CoInitializeEx, (_, how) -> X.RPC_E_CHANGED_MODE)                     # the GUI thread
    @test X.ensure_com(err)
    fake(:CoInitializeEx, (_, how) -> BAD)
    @test !X.ensure_com(err) && err[] == "CoInitializeEx: No good. (0x80004005)"
    fake(:CoInitializeEx, (_, how) -> Int32(1))                                # S_FALSE: it was initialised
    started = []
    fake(:SDL_ShouldInit, s -> true)
    fake(:SDL_SetInitialized, (s, ok) -> push!(started, ok))
    fake(:MFStartup, (version, how) -> version == 0x20070 ? BAD : OK)
    @test !X.ensure_com(err) && err[] == "MFStartup: No good. (0x80004005)" &&
        started == [false]
    fake(:MFStartup, (version, how) -> OK)
    @test X.ensure_com(err) && started == [false, true]
    fake(:SDL_ShouldInit, s -> false)

    @test X.wide_name("a.mp4") == wide("C:\\a.mp4") &&
        X.wide_name("http://a/b") == wide("http://a/b")
end

@testset "the colours of a film (vid_mf.c:307-333)" begin
    @test X.mf_colorspace(0, 2, 719) == X.SDL_COLORSPACE_BT601_LIMITED &&
        X.mf_colorspace(0, 2, 720) == X.SDL_COLORSPACE_BT709_LIMITED
    @test X.mf_colorspace(1, 2, 480) == X.SDL_COLORSPACE_BT709_LIMITED &&
        X.mf_colorspace(1, 1, 480) == X.SDL_COLORSPACE_BT709_FULL
    @test X.mf_colorspace(2, 2, 1080) == X.SDL_COLORSPACE_BT601_LIMITED &&
        X.mf_colorspace(2, 1, 1080) == X.SDL_COLORSPACE_JPEG
    @test X.mf_colorspace(4, 2, 480) == X.mf_colorspace(5, 2, 1080) ==
        X.SDL_COLORSPACE_BT2020_LIMITED
    @test X.mf_colorspace(4, 1, 480) == X.SDL_COLORSPACE_BT2020_FULL
    @test X.mf_colorspace(3, 0, 480) == X.SDL_COLORSPACE_BT601_LIMITED
end

"What the source reader of the tests answers: the types of its streams, `(native, current)`, and the samples to come."
const STREAMS = Vector{Tuple{Vector{Any}, Vector{Any}}}()
const SAMPLES = Any[]
const CHOSEN = Any[]
fake(
    :IMFSourceReader_GetNativeMediaType,
    (r, i, n, t) ->
        i < length(STREAMS) ? (t[]=object(STREAMS[i + 1][1]...); OK) : BAD
)
fake(
    :IMFSourceReader_GetCurrentMediaType,
    (r, i, t) -> (t[]=object(STREAMS[i + 1][2]...); OK)
)
fake(
    :IMFSourceReader_SetCurrentMediaType,
    (r, i, _, t) ->
        (push!(CHOSEN, (Int(i), COM[t][X.MF_MT_MAJOR_TYPE], COM[t][X.MF_MT_SUBTYPE])); OK)
)
fake(:IMFSourceReader_SetStreamSelection, (r, i, on) -> (push!(CHOSEN, (i, on)); OK))
fake(
    :IMFSourceReader_ReadSample,
    (r, stream, control, index, flags, time, sample) -> begin
        index[], flags[], time[], sample[] = popfirst!(SAMPLES)
        return OK
    end
)
fake(:IMFSample_ConvertToContiguousBuffer, (s, b) -> (b[]=object(COM[s]...); OK))
fake(
    :IUnknown_QueryInterface,
    (b, iid, out) ->
        if iid == X.IID_IMF2DBuffer && haskey(COM[b], :pitch)
            (out[]=object(COM[b]...); OK)
        else
            BAD
        end
)
fake(
    :IMF2DBuffer_Lock2D,
    (b, data, pitch) -> (data[]=pointer(COM[b][:bytes]); pitch[]=COM[b][:pitch]; OK)
)
fake(
    :IMFMediaBuffer_Lock,
    (b, data, max, len) ->
        (
            data[]=pointer(COM[b][:bytes]);
            len == C_NULL || (len[] = length(COM[b][:bytes]));
            OK
        )
)
foreach(f -> fake(f, b -> OK), (:IMF2DBuffer_Unlock2D, :IMFMediaBuffer_Unlock))

const VIDEO = X.MF_MT_MAJOR_TYPE => X.MFMediaType_Video
const AUDIO = X.MF_MT_MAJOR_TYPE => X.MFMediaType_Audio
size_is(w, h) = X.MF_MT_FRAME_SIZE => pair(w, h)
part(x, y, w, h) = X.MFVideoArea(X.MFOffset(0, x), X.MFOffset(0, y), X.SIZE(w, h))

@testset "a frame (vid_mf.c:279-331, 486-551)" begin
    r, err, sp = X.mf_reader(), Ref(""), Ref(NO_SURFACE)
    empty!(STREAMS)
    push!(STREAMS, ([VIDEO], [size_is(6, 4)]))
    @test X.video_format(r, err) && r.aperture[] == part(0, 0, 6, 4) && r.stride == 0
    STREAMS[1] = (
        [VIDEO],
        [
            size_is(6, 4),
            X.MF_MT_MINIMUM_DISPLAY_APERTURE => part(2, 3, 5, 2),
            X.MF_MT_DEFAULT_STRIDE => 0xfffffffa
        ]
    )
    @test X.video_format(r, err) && r.aperture[] == part(2, 3, 5, 2) && r.stride == -6
    @test r.colorspace == X.SDL_COLORSPACE_BT601_LIMITED && isempty(COM)

    # byte c of row n is 6n + c: rows 0-3 are the brightness, 4 and 5 the colours; the part shown begins at (2, 2)
    s = object(:bytes => collect(0x00:0x23))
    drawn()
    @test X.sample_to_surface(r, s, sp, err)                                   # its lines are as long as the frame is wide
    p = sp[]                                                                   # a pitch of 16
    @test (unsafe_load(p).w, unsafe_load(p).h, unsafe_load(p).format) ==
        (4, 2, X.SDL_PIXELFORMAT_NV12)
    @test bytes_at(p, 5) == [14, 15, 16, 17, 0] && bytes_at(p, 4; from=16) == 20:23 &&
        bytes_at(p, 4; from=32) == 32:35
    @test drawn() == [(:SDL_SetSurfaceColorspace, p, X.SDL_COLORSPACE_BT601_LIMITED)]
    X.RELEASE(Ref(s))

    s = object(:bytes => collect(0x00:0x2f), :pitch => 8)                      # a buffer that knows its pitch
    @test X.sample_to_surface(r, s, sp, err) && sp[] == p                      # the surface is used again
    @test bytes_at(p, 4) == 18:21 && bytes_at(p, 4; from=16) == 26:29 &&
        bytes_at(p, 4; from=32) == 42:45
    X.RELEASE(Ref(s))
    r.aperture[] = part(0, 0, 2, 2)
    s = object(:bytes => collect(0x00:0x23))
    @test X.sample_to_surface(r, s, sp, err) && unsafe_load(sp[]).w == 2 &&
        length(LIVING) == 1
    X.RELEASE(Ref(s))
    @test isempty(COM)
end

@testset "vb_read, vb_seek (vid_mf.c:553-676)" begin
    r, err, sp = X.mf_reader(), Ref(""), Ref(NO_SURFACE)
    out, pts = X.vb_samples(Float32[], 0), Ref(0.0)
    read() = X.vb_read(r, sp, out, pts, err)
    r.astream[], r.has_audio, r.channels = 1, true, 2
    r.width[], r.height[], r.aperture[] = 2, 2, part(0, 0, 2, 2)
    film() = object(:bytes => zeros(UInt8, 6))
    sound(xs...) = object(:bytes => collect(reinterpret(UInt8, Float32[xs...])))
    END = X.MF_SOURCE_READERF_ENDOFSTREAM
    empty!(SAMPLES)
    push!(
        SAMPLES,
        (0, 0, 5_000_000, film()),
        (1, 0, 0, C_NULL),
        (7, 0, 0, film()),
        (1, 0, 10_000_000, sound(1, 2, 3, 4))
    )
    push!(SAMPLES, (1, 0, 0, sound(5, 6)), (0, END, 0, C_NULL), (1, END, 0, C_NULL))
    @test read() == X.VB_FRAME && pts[] == 0.5 && sp[] != C_NULL
    @test read() == X.VB_AUDIO && pts[] == 1.0 && out.frames == 2 &&
        out.data == [1, 2, 3, 4]
    @test read() == X.VB_AUDIO && out.frames == 1 && out.data == [5, 6, 3, 4]
    @test read() == X.VB_EOF && isempty(SAMPLES) && read() == X.VB_EOF && isempty(COM)

    at = Ref(X.PROPVARIANT())
    fake(
        :IMFSourceReader_SetCurrentPosition,
        (_, format, var) -> (at[]=var[]; format.Data1 == 0 ? OK : BAD)
    )
    @test X.vb_seek(r, 1.5, err) && !r.video_done && !r.audio_done
    @test at[].vt == 20 && at[].val == 15_000_000
    r.has_audio = false
    @test X.vb_seek(r, 0.0, err) && r.audio_done

    # another size in the middle, and a failure
    empty!(STREAMS)
    push!(STREAMS, ([VIDEO], [size_is(4, 2)]))
    push!(
        SAMPLES,
        (
            0,
            X.MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED,
            0,
            object(:bytes => zeros(UInt8, 12))
        ),
        (0, 1, 0, film())
    )
    @test read() == X.VB_FRAME && unsafe_load(sp[]).w == 4 && r.width[] == 4
    @test read() == X.VB_ERROR && err[] == "decode: stream error" && isempty(COM)
    fake(:IMFSourceReader_SetCurrentPosition, (_, format, var) -> BAD)
    @test !X.vb_seek(r, 1.0, err) && err[] == "seek: No good. (0x80004005)"
end

@testset "vb_open_reader (vid_mf.c:357-483)" begin
    source(url) = X.vb_source(url, nothing, nothing, nothing, String[], nothing)
    err, info = Ref(""), X.vb_info()
    @test X.vb_open_reader(source(nothing), true, info, err) === nothing
    @test err[] == "reading video from a stream is not supported"

    names = []
    fake(:MFCreateSourceReaderFromURL, (url, attrs, r) -> (push!(names, url); make(r)))
    fake(
        :IMFSourceReader_GetPresentationAttribute,
        (r, stream, key, v) ->
            (
                v[]=X.PROPVARIANT(X.VT_UI8, UInt64(25_000_000));
                key == X.MF_PD_DURATION ? OK : BAD
            )
    )
    empty!(STREAMS)
    push!(
        STREAMS,
        ([AUDIO, X.MF_MT_SUBTYPE => X.MFAudioFormat_AAC],
            [
                X.MF_MT_AUDIO_SAMPLES_PER_SECOND => UInt32(48000),
                X.MF_MT_AUDIO_NUM_CHANNELS => UInt32(2)
            ])
    )
    @test X.vb_open_reader(source("a.mp4"), true, info, err) === nothing &&
        err[] == "no video stream" && isempty(COM)
    push!(
        STREAMS,
        (
            [
                VIDEO,
                X.MF_MT_SUBTYPE => X.MFVideoFormat_H264,
                X.MF_MT_FRAME_RATE => pair(30000, 1001)
            ],
            [size_is(641, 481)]
        )
    )
    empty!(CHOSEN)
    r = X.vb_open_reader(source("a.mp4"), true, info, err)
    @test names[end] == wide("C:\\a.mp4")
    @test (info.width, info.height, info.codec, info.duration) == (640, 480, "h264", 2.5) &&
        info.frame_rate ≈ 29.97002997
    @test (info.audio_rate, info.audio_channels, info.audio_codec, info.live) ==
        (48000, 2, "aac", false)
    @test CHOSEN == [
        (0xfffffffe, 0), (1, 1), (1, X.MFMediaType_Video, X.MFVideoFormat_NV12), (0, 1),
        (0, X.MFMediaType_Audio, X.MFAudioFormat_Float)
    ]
    @test r.has_audio && !r.audio_done && r.channels == 2 &&
        collect(keys(COM)) == [r.reader[]]
    X.vb_close_reader(r)
    @test isempty(COM)

    r = X.vb_open_reader(source("a.mp4"), false, info, err)                    # no sound wanted
    @test !r.has_audio && r.audio_done && info.audio_rate == 0 &&
        info.audio_codec === nothing
    X.vb_close_reader(r)
    STREAMS[1] = (STREAMS[1][1], [])                                           # sound without a rate
    r = X.vb_open_reader(source("a.mp4"), true, info, err)
    @test !r.has_audio && r.audio_done && info.audio_codec === nothing &&
        CHOSEN[end] == (0, 0)
    X.vb_close_reader(r)
    @test isempty(COM)
end

@testset "vb_open_writer and what it writes (vid_mf.c:695-996)" begin
    @test X.aac_rate.([8000, 44100, 44101, 96000]) == [44100, 44100, 48000, 48000]
    spec(; codec=nothing, format=nothing, audio=0, fps=25.0, quality=-1) =
        X.vb_wspec(
            2, 2, fps, codec, quality, audio, 6, nothing, format, false, 0, nothing, nothing
        )
    err, format, space = Ref(""), Ref(Cint(0)), Ref(Cint(0))
    open_(file, s) = X.vb_open_writer(file, s, format, space, err)
    @test open_(nothing, spec()) === open_("a", spec(; format="webm")) === nothing
    @test err[] == "writing to a stream or this format is not supported"
    @test open_("a.mp4", spec(; codec="vp9")) === nothing &&
        err[] == "No encoder for vp9" && isempty(COM)

    outs, ins, written, ends = [], [], [], Ref(0)
    fake(:MFCreateSinkWriterFromURL, (url, stream, attrs, w) -> make(w))
    fake(
        :IMFSinkWriter_AddStream,
        (w, t, stream) -> (push!(outs, copy(COM[t])); stream[]=length(outs) - 1; OK)
    )
    fake(
        :IMFSinkWriter_SetInputMediaType,
        (w, stream, t, _) -> (push!(ins, (Int(stream), copy(COM[t]))); OK)
    )
    fake(:IMFSinkWriter_BeginWriting, w -> OK)
    fake(:IMFSinkWriter_Finalize, w -> (ends[] += 1; OK))
    fake(:MFCreateMemoryBuffer, (len, b) -> (b[]=object(:bytes => zeros(UInt8, len)); OK))
    fake(:IMFMediaBuffer_SetCurrentLength, (b, len) -> keep(b, :len, Int(len)))
    fake(:IMFSample_AddBuffer, (s, b) -> keep(s, :bytes, copy(COM[b][:bytes])))
    fake(:IMFSample_SetSampleTime, (s, t) -> keep(s, :time, t))
    fake(:IMFSample_SetSampleDuration, (s, t) -> keep(s, :duration, t))
    fake(
        :IMFSinkWriter_WriteSample,
        (w, stream, s) ->
            (
                push!(
                    written, (Int(stream), COM[s][:time], COM[s][:duration], COM[s][:bytes])
                );
                OK
            )
    )

    sp = spec(; codec="h265", audio=22050)
    w = open_("a.mp4", sp)
    @test (sp.codec, sp.audio_codec, sp.audio_rate, sp.audio_channels) ==
        ("hevc", "aac", 44100, 2)
    @test format[] == X.SDL_PIXELFORMAT_NV12 && space[] == X.SDL_COLORSPACE_BT601_LIMITED &&
        w.frame_duration == 400_000
    v, a = outs
    @test v[X.MF_MT_SUBTYPE] == X.MFVideoFormat_HEVC &&
        v[X.MF_MT_FRAME_RATE] == pair(25000, 1000) && v[X.MF_MT_FRAME_SIZE] == pair(2, 2)
    @test v[X.MF_MT_AVG_BITRATE] == 12 && !haskey(v, X.MF_MT_YUV_MATRIX)       # 2 * 2 * 25 * 0.12
    @test a[X.MF_MT_AUDIO_AVG_BYTES_PER_SECOND] == 24000 &&
        !haskey(a, X.MF_MT_AUDIO_BLOCK_ALIGNMENT)
    @test first.(ins) == [0, 1] && ins[1][2][X.MF_MT_SUBTYPE] == X.MFVideoFormat_NV12 &&
        !haskey(ins[1][2], X.MF_MT_AVG_BITRATE)
    @test ins[2][2][X.MF_MT_AUDIO_AVG_BYTES_PER_SECOND] == 176400 &&
        ins[2][2][X.MF_MT_AUDIO_BLOCK_ALIGNMENT] == 4
    @test collect(keys(COM)) == [w.writer[]]

    s = a_surface(2, 2, X.SDL_PIXELFORMAT_NV12)                                # a pitch of 8
    foreach(i -> unsafe_store!(Ptr{UInt8}(unsafe_load(s).pixels), i, i), 1:32)
    @test X.vb_write_frame(w, s, 0.0, err) && X.vb_write_frame(w, s, 0.0, err) &&
        X.vb_write_frame(w, s, 0.04, err)
    @test [x[1:3] for x in written] ==
        [(0, 0, 400_000), (0, 1, 400_000), (0, 400_000, 400_000)]       # times increase
    @test written[1][4] == [1, 2, 9, 10, 17, 18]
    drop_surface(s)
    empty!(written)
    @test X.vb_write_audio(w, Float32[1, -1, 2, -0.5], 2, err) &&
        X.vb_write_audio(w, Float32[0, 0], 1, err)
    @test reinterpret(Int16, written[1][4]) == [32767, -32767, 32767, -16383]
    @test [x[1:3] for x in written] == [(1, 0, 453), (1, 453, 226)]            # 2 and 1 of 44100 samples a second
    fake(:IMFSinkWriter_WriteSample, (w, stream, s) -> BAD)
    @test !X.vb_write_audio(w, Float32[0, 0], 1, err) &&
        err[] == "encode: No good. (0x80004005)"
    @test X.vb_close_writer(w, err) && ends[] == 1 && isempty(COM)

    # HD, a quality, no sound; a writer that does not finish
    w = open_(
        "a.mov",
        X.vb_wspec(
            1280, 720, 0.0, nothing, 100, 0, 0, nothing, "mov", false, 0, nothing, nothing
        )
    )
    @test outs[end][X.MF_MT_YUV_MATRIX] == 1 && space[] == X.SDL_COLORSPACE_BT709_LIMITED &&
        w.frame_duration == 333_333
    @test outs[end][X.MF_MT_AVG_BITRATE] == 8_294_400                          # 1280 * 720 * 30 * 0.3
    @test !X.vb_write_audio(w, Float32[0], 1, err) && err[] == "the video has no audio"
    fake(:IMFSinkWriter_Finalize, w -> BAD)
    @test !X.vb_close_writer(w, err) && err[] == "finish: No good. (0x80004005)" &&
        isempty(COM)
    fake(:IMFSinkWriter_AddStream, (w, t, stream) -> BAD)
    @test open_("a.mp4", spec()) === nothing &&
        err[] == "video encoder: No good. (0x80004005)" && isempty(COM)
end

@testset "vb_codecs (vid_mf.c:1002-1040)" begin
    acts = Ptr{Cvoid}[]
    fake(:CoTaskMemFree, p -> empty!(acts))
    fake(
        :MFTEnumEx,
        (category, flags, in_, out, list, count) -> begin
            info = in_ === C_NULL ? out : in_
            flags == 0x37 &&
            (category == X.MFT_CATEGORY_VIDEO_ENCODER) == (in_ === C_NULL) ||
                return BAD
            info[].guidMajorType == X.MFMediaType_Video || return BAD
            info[].guidSubtype in (X.MFVideoFormat_HEVC, X.MFVideoFormat_WMV3) &&
                push!(acts, object(), object())
            list[], count[] = pointer(acts), length(acts)
            return OK
        end
    )
    seen(encode) = (l=String[]; X.vb_codecs(encode, (n, to) -> push!(to, n), l); l)
    @test seen(false) == ["hevc", "wmv3"] && seen(true) == ["hevc"] && isempty(COM)
end
