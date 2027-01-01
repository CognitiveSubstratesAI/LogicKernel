# UPSTREAM: swipl-devel packages/xpce/src/sdl/vid_mf.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# The Media Foundation backend for video on Windows (see video_backend.h).  The source reader decodes to NV12 and float audio, using
# the codecs of Windows, which are often hardware accelerated.  The sink writer encodes H.264 or HEVC with AAC audio into MP4.
#
# Media Foundation objects may be used from any thread.  Each thread that uses them must have initialised COM, which ensure_com()
# does.  The GUI thread usually is a single-threaded apartment already, which is fine.
#
# XPCE.jl includes the file on Windows only; it loads on every system. Written, not verified on the system itself.
# A reader and a writer are Julia records, so C's branches for a failed SDL_calloc(), SDL_malloc() and SDL_realloc() are not there.

# ── COM and Media Foundation ────────────────────────────────────────────────────────────────────────────

# ORIGINAL (a definition of this file): what the C file takes from <objbase.h>, <propidl.h>, <mfapi.h>, <mfobjects.h>, <mfidl.h>, <mfreadwrite.h>, <evr.h>. An
# object is a pointer to a pointer to the table of its functions. C's COBJMACROS name them <interface>_<method>; so do we. The
# number of a method is its place in the header, from 0, after those of the interface it extends.
#
# The numbers, GUIDs, structs, methods and functions are read from the public mingw-w64 headers (github.com/mingw-w64/mingw-w64 @
# 977dd2f35754, mingw-w64-headers/include): the file and line stand beside each. test_vid_mf.jl holds the layouts and the places.

"The numbers of <winerror.h>: negative is a failure."
const HRESULT = Int32
const RPC_E_CHANGED_MODE = 0x80010106 % HRESULT  # winerror.h:3940
FAILED(hr::HRESULT)::Bool = hr < 0
SUCCEEDED(hr::HRESULT)::Bool = hr >= 0

struct GUID  # guiddef.h:19
    Data1::UInt32
    Data2::UInt16
    Data3::UInt16
    Data4::NTuple{8, UInt8}
end
GUID(a, b, c, d...) = GUID(a, b, c, d)
# mfapi.h:328
"C's DEFINE_MEDIATYPE_GUID: the GUID of a wave format or four characters."
media_type_guid(format::Integer)::GUID =
    GUID(format, 0x0000, 0x0010, 0x80, 0x00, 0x00, 0xaa, 0x00, 0x38, 0x9b, 0x71)
# mmsyscom.h:85
"C's MAKEFOURCC"
fourcc(s::String)::UInt32 =
    foldr((c, n) -> n << 8 | UInt32(c), codeunits(s); init=UInt32(0))

const IID_IMF2DBuffer = GUID(
    0x7dc9d5f9, 0x9ed9, 0x44ec, 0x9b, 0xbf, 0x06, 0x00, 0xbb, 0x58, 0x9f, 0xbb
)  # mfobjects.h:1405

const MFMediaType_Audio = GUID(
    0x73647561, 0x0000, 0x0010, 0x80, 0x00, 0x00, 0xaa, 0x00, 0x38, 0x9b, 0x71
)  # mfapi.h:627
const MFMediaType_Video = GUID(
    0x73646976, 0x0000, 0x0010, 0x80, 0x00, 0x00, 0xaa, 0x00, 0x38, 0x9b, 0x71
)  # mfapi.h:628
const MFVideoFormat_NV12 = media_type_guid(fourcc("NV12"))  # mfapi.h:369
const MFVideoFormat_H264 = media_type_guid(fourcc("H264"))  # mfapi.h:406
const MFVideoFormat_HEVC = media_type_guid(fourcc("HEVC"))  # mfapi.h:410
const MFVideoFormat_AV1 = media_type_guid(fourcc("AV01"))  # mfapi.h:424
const MFVideoFormat_VP90 = media_type_guid(fourcc("VP90"))  # mfapi.h:413
const MFVideoFormat_VP80 = media_type_guid(fourcc("VP80"))  # mfapi.h:412
const MFVideoFormat_MP4V = media_type_guid(fourcc("MP4V"))  # mfapi.h:391
const MFVideoFormat_MJPG = media_type_guid(fourcc("MJPG"))  # mfapi.h:408
const MFVideoFormat_WMV3 = media_type_guid(fourcc("WMV3"))  # mfapi.h:394
const MFVideoFormat_MPEG2 = GUID(
    0xe06d8026, 0xdb46, 0x11cf, 0xb4, 0xd1, 0x00, 0x80, 0x5f, 0x6c, 0xbb, 0xea
)  # mfapi.h:499
const MFAudioFormat_PCM = media_type_guid(0x0001)  # mfapi.h:501, mmreg.h:2089
const MFAudioFormat_Float = media_type_guid(0x0003)  # mfapi.h:502, mmreg.h:1801
const MFAudioFormat_MP3 = media_type_guid(0x0055)  # mfapi.h:511, mmreg.h:1854
const MFAudioFormat_WMAudioV8 = media_type_guid(0x0161)  # mfapi.h:506, mmreg.h:1926
const MFAudioFormat_AAC = media_type_guid(0x1610)  # mfapi.h:513, mmreg.h:1994

const MF_MT_MAJOR_TYPE = GUID(
    0x48eba18e, 0xf8c9, 0x4687, 0xbf, 0x11, 0x0a, 0x74, 0xc9, 0xf9, 0x6a, 0x8f
)  # mfapi.h:554
const MF_MT_SUBTYPE = GUID(
    0xf7e34c9a, 0x42e8, 0x4714, 0xb7, 0x4b, 0xcb, 0x29, 0xd7, 0x2c, 0x35, 0xe5
)  # mfapi.h:555
const MF_MT_AVG_BITRATE = GUID(
    0x20332624, 0xfb0d, 0x4d9e, 0xbd, 0x0d, 0xcb, 0xf6, 0x78, 0x6c, 0x10, 0x2e
)  # mfapi.h:593
const MF_MT_FRAME_RATE = GUID(
    0xc459a2e8, 0x3d2c, 0x4e44, 0xb1, 0x32, 0xfe, 0xe5, 0x15, 0x6c, 0x7b, 0xb0
)  # mfapi.h:577
const MF_MT_FRAME_SIZE = GUID(
    0x1652c33d, 0xd6b2, 0x4012, 0xb8, 0x34, 0x72, 0x03, 0x08, 0x49, 0xa3, 0x7d
)  # mfapi.h:576
const MF_MT_INTERLACE_MODE = GUID(
    0xe2724bb8, 0xe676, 0x4806, 0xb4, 0xb2, 0xa8, 0xd6, 0xef, 0xb4, 0x4c, 0xcd
)  # mfapi.h:583
const MF_MT_PIXEL_ASPECT_RATIO = GUID(
    0xc6376a1e, 0x8d0a, 0x4027, 0xbe, 0x45, 0x6d, 0x9a, 0x0a, 0xd3, 0x9b, 0xb6
)  # mfapi.h:578
const MF_MT_MINIMUM_DISPLAY_APERTURE = GUID(
    0xd7388766, 0x18fe, 0x48c6, 0xa1, 0x77, 0xee, 0x89, 0x48, 0x67, 0xc8, 0xc4
)  # mfapi.h:590
const MF_MT_VIDEO_NOMINAL_RANGE = GUID(
    0xc21b8ee5, 0xb956, 0x4071, 0x8d, 0xaf, 0x32, 0x5e, 0xdf, 0x5c, 0xab, 0x11
)  # mfapi.h:588
const MF_MT_YUV_MATRIX = GUID(
    0x3e23d450, 0x2c75, 0x4d25, 0xa0, 0x0e, 0xb9, 0x16, 0x70, 0xd1, 0x23, 0x27
)  # mfapi.h:586
const MF_MT_DEFAULT_STRIDE = GUID(
    0x644b4e48, 0x1e02, 0x4516, 0xb0, 0xeb, 0xc0, 0x1c, 0xa9, 0xd4, 0x9a, 0xc6
)  # mfapi.h:597
const MF_MT_AUDIO_NUM_CHANNELS = GUID(
    0x37e48bf5, 0x645e, 0x4c5b, 0x89, 0xde, 0xad, 0xa9, 0xe2, 0x9b, 0x69, 0x6a
)  # mfapi.h:561
const MF_MT_AUDIO_SAMPLES_PER_SECOND = GUID(
    0x5faeeae7, 0x0290, 0x4c31, 0x9e, 0x8a, 0xc5, 0x34, 0xf6, 0x8d, 0x9d, 0xba
)  # mfapi.h:562
const MF_MT_AUDIO_AVG_BYTES_PER_SECOND = GUID(
    0x1aab75c8, 0xcfef, 0x451c, 0xab, 0x95, 0xac, 0x03, 0x4b, 0x8e, 0x17, 0x31
)  # mfapi.h:564
const MF_MT_AUDIO_BLOCK_ALIGNMENT = GUID(
    0x322de230, 0x9eeb, 0x43bd, 0xab, 0x7a, 0xff, 0x41, 0x22, 0x51, 0x54, 0x1d
)  # mfapi.h:565
const MF_MT_AUDIO_BITS_PER_SAMPLE = GUID(
    0xf2deb57f, 0x40fa, 0x4764, 0xaa, 0x33, 0xed, 0x4f, 0x2d, 0x1f, 0xf6, 0x69
)  # mfapi.h:566
const MF_PD_DURATION = GUID(
    0x6c990d33, 0xbb8e, 0x477a, 0x85, 0x98, 0x0d, 0x5d, 0x96, 0xfc, 0xd8, 0x8a
)  # mfidl.h:1624
const MF_SOURCE_READER_ENABLE_ADVANCED_VIDEO_PROCESSING = GUID(
    0x0f81da2c, 0xb537, 0x4672, 0xa8, 0xb2, 0xa6, 0x81, 0xb1, 0x73, 0x07, 0xa3
)  # mfreadwrite.h:179
const MF_READWRITE_ENABLE_HARDWARE_TRANSFORMS = GUID(
    0xa634a91c, 0x822b, 0x41b9, 0xa4, 0x94, 0x4d, 0xe4, 0x64, 0x36, 0x12, 0xb0
)  # mfreadwrite.h:167
const MFT_CATEGORY_VIDEO_DECODER = GUID(
    0xd6c02d4b, 0x6833, 0x45b4, 0x97, 0x1a, 0x05, 0xa4, 0xb0, 0x4b, 0xab, 0x91
)  # mfapi.h:266
const MFT_CATEGORY_VIDEO_ENCODER = GUID(
    0xf79eac7d, 0xe545, 0x4387, 0xbd, 0xee, 0xd6, 0x47, 0xd7, 0xbd, 0xe4, 0x2a
)  # mfapi.h:267

const CP_UTF8 = 65001  # winnls.h:184
const COINIT_MULTITHREADED = 0x0  # objbase.h:18
"MF_SDK_VERSION << 16 | MF_API_VERSION, of Windows 7 and later: vid_mf.c asks for 10 (vid_mf.c:48)"
const MF_VERSION = 0x00020070  # mfapi.h:27-31
const MFSTARTUP_FULL = 0  # mfapi.h:40
const MF_SOURCE_READER_ALL_STREAMS = 0xfffffffe  # mfreadwrite.h:116
const MF_SOURCE_READER_ANY_STREAM = 0xfffffffe  # mfreadwrite.h:117
const MF_SOURCE_READER_MEDIASOURCE = 0xffffffff  # mfreadwrite.h:120
const MF_SOURCE_READERF_ERROR = 0x00000001  # mfreadwrite.h:124
const MF_SOURCE_READERF_ENDOFSTREAM = 0x00000002  # mfreadwrite.h:125
const MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED = 0x00000020  # mfreadwrite.h:128
const MFVideoTransferMatrix_Unknown = 0  # mfobjects.h:2743
const MFVideoTransferMatrix_BT709 = 1  # mfobjects.h:2744
const MFVideoTransferMatrix_BT601 = 2  # mfobjects.h:2745
const MFVideoTransferMatrix_BT2020_10 = 4  # mfobjects.h:2747
const MFVideoTransferMatrix_BT2020_12 = 5  # mfobjects.h:2748
const MFNominalRange_0_255 = 1  # mfobjects.h:2771
const MFNominalRange_16_235 = 2  # mfobjects.h:2772
const MFVideoInterlace_Progressive = 2  # mfobjects.h:2678
const MFT_ENUM_FLAG_FIELDOFUSE = 0x00000008  # mfapi.h:286
const MFT_ENUM_FLAG_ALL = 0x0000003f  # mfapi.h:292
const VT_I8 = 20  # wtypes.h:533
const VT_UI8 = 21  # wtypes.h:534

struct MFOffset  # mfobjects.h:2811
    fract::UInt16
    value::Int16
end
struct SIZE  # windef.h:101
    cx::Int32
    cy::Int32
end
struct MFVideoArea  # mfobjects.h:2815
    OffsetX::MFOffset
    OffsetY::MFOffset
    Area::SIZE
end
struct MFT_REGISTER_TYPE_INFO  # mfobjects.h:2667
    guidMajorType::GUID
    guidSubtype::GUID
end
"The union has 16 bytes, for its largest members. `val` is `uhVal.QuadPart`, and with its bits as an Int64 `hVal.QuadPart`."
struct PROPVARIANT  # propidl.h:224
    vt::UInt16
    wReserved1::UInt16
    wReserved2::UInt16
    wReserved3::UInt16
    val::UInt64
    val2::UInt64
end
PROPVARIANT(vt::Integer=0, val::UInt64=UInt64(0)) = PROPVARIANT(vt, 0, 0, 0, val, 0)

"A pointer to a COM object, of any interface."
const com_ptr = Ptr{Cvoid}
"Function `n` in the table of `p`."
@inline com_entry(p::com_ptr, n::Int)::Ptr{Cvoid} =
    unsafe_load(unsafe_load(Ptr{Ptr{Ptr{Cvoid}}}(p)), n + 1)

# IUnknown: 0 QueryInterface, 1 AddRef, 2 Release. mfobjects.h:451-459
IUnknown_QueryInterface(p, iid, out) =
    ccall(com_entry(p, 0), HRESULT, (com_ptr, Ref{GUID}, Ptr{com_ptr}), p, iid, out)
IUnknown_Release(p) = ccall(com_entry(p, 2), UInt32, (com_ptr,), p)

# IMFAttributes (IUnknown; mfobjects.h:485-574): 3 GetItem, GetItemType, CompareItem, Compare, 7 GetUINT32, 8 GetUINT64, GetDouble, 10 GetGUID,
# GetStringLength, GetString, GetAllocatedString, GetBlobSize, 15 GetBlob, GetAllocatedBlob, GetUnknown, SetItem, DeleteItem,
# DeleteAllItems, 21 SetUINT32, 22 SetUINT64, SetDouble, 24 SetGUID, SetString, SetBlob, SetUnknown, LockStore, UnlockStore,
# GetCount, GetItemByIndex, 32 CopyAllItems. IMFMediaType and IMFSample extend it: C's IMFMediaType_SetGUID() is
# IMFAttributes_SetGUID() here, and so on.
IMFAttributes_GetUINT32(a, key, v) =
    ccall(com_entry(a, 7), HRESULT, (com_ptr, Ref{GUID}, Ptr{UInt32}), a, key, v)
IMFAttributes_GetUINT64(a, key, v) =
    ccall(com_entry(a, 8), HRESULT, (com_ptr, Ref{GUID}, Ptr{UInt64}), a, key, v)
IMFAttributes_GetGUID(a, key, v) =
    ccall(com_entry(a, 10), HRESULT, (com_ptr, Ref{GUID}, Ptr{GUID}), a, key, v)
IMFAttributes_GetBlob(a, key, buf, size, len) =
    ccall(
        com_entry(a, 15),
        HRESULT,
        (com_ptr, Ref{GUID}, Ptr{Cvoid}, UInt32, Ptr{UInt32}),
        a,
        key,
        buf,
        size,
        len
    )
IMFAttributes_SetUINT32(a, key, v) =
    ccall(com_entry(a, 21), HRESULT, (com_ptr, Ref{GUID}, UInt32), a, key, v)
IMFAttributes_SetUINT64(a, key, v) =
    ccall(com_entry(a, 22), HRESULT, (com_ptr, Ref{GUID}, UInt64), a, key, v)
IMFAttributes_SetGUID(a, key, v) =
    ccall(com_entry(a, 24), HRESULT, (com_ptr, Ref{GUID}, Ref{GUID}), a, key, v)

# IMFMediaType (IMFAttributes; mfobjects.h:2039): 33 GetMajorType, IsCompressedFormat, IsEqual, GetRepresentation, FreeRepresentation
IMFMediaType_GetMajorType(t, v) =
    ccall(com_entry(t, 33), HRESULT, (com_ptr, Ptr{GUID}), t, v)

# IMFSample (IMFAttributes; mfobjects.h:1142-1167): 33 GetSampleFlags, SetSampleFlags, GetSampleTime, 36 SetSampleTime, GetSampleDuration,
# 38 SetSampleDuration, GetBufferCount, GetBufferByIndex, 41 ConvertToContiguousBuffer, 42 AddBuffer, RemoveBufferByIndex, ...
IMFSample_SetSampleTime(s, time) =
    ccall(com_entry(s, 36), HRESULT, (com_ptr, Int64), s, time)
IMFSample_SetSampleDuration(s, duration) =
    ccall(com_entry(s, 38), HRESULT, (com_ptr, Int64), s, duration)
IMFSample_ConvertToContiguousBuffer(s, buf) =
    ccall(com_entry(s, 41), HRESULT, (com_ptr, Ptr{com_ptr}), s, buf)
IMFSample_AddBuffer(s, buf) = ccall(com_entry(s, 42), HRESULT, (com_ptr, com_ptr), s, buf)

# IMFMediaBuffer (IUnknown; mfobjects.h:826-839): 3 Lock, 4 Unlock, GetCurrentLength, 6 SetCurrentLength, GetMaxLength
IMFMediaBuffer_Lock(b, data, max, len) =
    ccall(
        com_entry(b, 3),
        HRESULT,
        (com_ptr, Ptr{Ptr{UInt8}}, Ptr{UInt32}, Ptr{UInt32}),
        b,
        data,
        max,
        len
    )
IMFMediaBuffer_Unlock(b) = ccall(com_entry(b, 4), HRESULT, (com_ptr,), b)
IMFMediaBuffer_SetCurrentLength(b, len) =
    ccall(com_entry(b, 6), HRESULT, (com_ptr, UInt32), b, len)

# IMF2DBuffer (IUnknown; mfobjects.h:1456-1461): 3 Lock2D, 4 Unlock2D, GetScanline0AndPitch, IsContiguousFormat, GetContiguousLength, ...
IMF2DBuffer_Lock2D(b, data, pitch) =
    ccall(com_entry(b, 3), HRESULT, (com_ptr, Ptr{Ptr{UInt8}}, Ptr{Int32}), b, data, pitch)
IMF2DBuffer_Unlock2D(b) = ccall(com_entry(b, 4), HRESULT, (com_ptr,), b)

# IMFSourceReader (IUnknown; mfreadwrite.h:507-554): 3 GetStreamSelection, 4 SetStreamSelection, 5 GetNativeMediaType, 6 GetCurrentMediaType,
# 7 SetCurrentMediaType, 8 SetCurrentPosition, 9 ReadSample, Flush, GetServiceForStream, 12 GetPresentationAttribute
# `gc_safe`: the calls that read or write a file wait for it, and a collection of another thread may not wait for them.
IMFSourceReader_SetStreamSelection(r, stream, selected) =
    ccall(com_entry(r, 4), HRESULT, (com_ptr, UInt32, Cint), r, stream, selected)
IMFSourceReader_GetNativeMediaType(r, stream, index, type) =
    ccall(
        com_entry(r, 5),
        HRESULT,
        (com_ptr, UInt32, UInt32, Ptr{com_ptr}),
        r,
        stream,
        index,
        type
    )
IMFSourceReader_GetCurrentMediaType(r, stream, type) =
    ccall(com_entry(r, 6), HRESULT, (com_ptr, UInt32, Ptr{com_ptr}), r, stream, type)
IMFSourceReader_SetCurrentMediaType(r, stream, reserved, type) =
    ccall(
        com_entry(r, 7),
        HRESULT,
        (com_ptr, UInt32, Ptr{UInt32}, com_ptr),
        r,
        stream,
        reserved,
        type
    )
IMFSourceReader_SetCurrentPosition(r, format, position) =
    ccall(
        com_entry(r, 8),
        HRESULT,
        (com_ptr, Ref{GUID}, Ptr{PROPVARIANT}),
        r,
        format,
        position
    )
function IMFSourceReader_ReadSample(r, stream, control, index, flags, time, sample)
    f = com_entry(r, 9)
    return @ccall gc_safe = true $f(
        r::com_ptr, stream::UInt32, control::UInt32, index::Ptr{UInt32}, flags::Ptr{UInt32},
        time::Ptr{Int64},
        sample::Ptr{com_ptr}
    )::HRESULT
end
IMFSourceReader_GetPresentationAttribute(r, stream, key, v) =
    ccall(
        com_entry(r, 12),
        HRESULT,
        (com_ptr, UInt32, Ref{GUID}, Ptr{PROPVARIANT}),
        r,
        stream,
        key,
        v
    )

# IMFSinkWriter (IUnknown; mfreadwrite.h:932-969): 3 AddStream, 4 SetInputMediaType, 5 BeginWriting, 6 WriteSample, ..., 11 Finalize,
# GetServiceForStream, GetStatistics
IMFSinkWriter_AddStream(w, type, stream) =
    ccall(com_entry(w, 3), HRESULT, (com_ptr, com_ptr, Ptr{UInt32}), w, type, stream)
IMFSinkWriter_SetInputMediaType(w, stream, type, params) =
    ccall(
        com_entry(w, 4),
        HRESULT,
        (com_ptr, UInt32, com_ptr, com_ptr),
        w,
        stream,
        type,
        params
    )
IMFSinkWriter_BeginWriting(w) = ccall(com_entry(w, 5), HRESULT, (com_ptr,), w)
function IMFSinkWriter_WriteSample(w, stream, sample)
    f = com_entry(w, 6)
    return @ccall gc_safe = true $f(w::com_ptr, stream::UInt32, sample::com_ptr)::HRESULT
end
function IMFSinkWriter_Finalize(w)
    f = com_entry(w, 11)
    return @ccall gc_safe = true $f(w::com_ptr)::HRESULT
end

# ole32.dll: combaseapi.h:176, 376, 311
CoInitializeEx(reserved, how) =
    @ccall "ole32".CoInitializeEx(reserved::Ptr{Cvoid}, how::UInt32)::HRESULT
CoTaskMemFree(p) = @ccall "ole32".CoTaskMemFree(p::Ptr{Cvoid})::Cvoid
PropVariantClear(v) = @ccall "ole32".PropVariantClear(v::Ptr{PROPVARIANT})::HRESULT
# mfplat.dll: mfapi.h:68, 257, 720, 236, 87, 305
MFStartup(version, flags) =
    @ccall "mfplat".MFStartup(version::UInt32, flags::UInt32)::HRESULT
MFCreateAttributes(a, n) =
    @ccall "mfplat".MFCreateAttributes(a::Ptr{com_ptr}, n::UInt32)::HRESULT
MFCreateMediaType(t) = @ccall "mfplat".MFCreateMediaType(t::Ptr{com_ptr})::HRESULT
MFCreateSample(s) = @ccall "mfplat".MFCreateSample(s::Ptr{com_ptr})::HRESULT
MFCreateMemoryBuffer(len, b) =
    @ccall "mfplat".MFCreateMemoryBuffer(len::UInt32, b::Ptr{com_ptr})::HRESULT
MFTEnumEx(category, flags, in_, out, acts, count) = @ccall "mfplat".MFTEnumEx(
    category::GUID, flags::UInt32, in_::Ptr{MFT_REGISTER_TYPE_INFO},
    out::Ptr{MFT_REGISTER_TYPE_INFO},
    acts::Ptr{Ptr{com_ptr}}, count::Ptr{UInt32}
)::HRESULT
# mfreadwrite.dll: mfreadwrite.h:1649, 1643
MFCreateSourceReaderFromURL(url, attrs, r) =
    @ccall gc_safe = true "mfreadwrite".MFCreateSourceReaderFromURL(
        url::Ptr{Cwchar_t}, attrs::com_ptr, r::Ptr{com_ptr}
    )::HRESULT
MFCreateSinkWriterFromURL(url, stream, attrs, w) =
    @ccall gc_safe = true "mfreadwrite".MFCreateSinkWriterFromURL(
        url::Ptr{Cwchar_t}, stream::com_ptr, attrs::com_ptr, w::Ptr{com_ptr}
    )::HRESULT
# kernel32.dll: stringapiset.h:41, fileapi.h:82, winbase.h:1202
MultiByteToWideChar(page, flags, s, len, w, wlen) = @ccall "kernel32".MultiByteToWideChar(
    page::UInt32, flags::UInt32, s::Ptr{UInt8}, len::Cint, w::Ptr{Cwchar_t}, wlen::Cint
)::Cint
GetFullPathNameW(name, len, full, part) = @ccall "kernel32".GetFullPathNameW(
    name::Ptr{Cwchar_t}, len::UInt32, full::Ptr{Cwchar_t}, part::Ptr{Ptr{Cwchar_t}}
)::UInt32
"What FormatMessageA() writes into `buf`; false if it knows no message."
FormatMessageA(hr, buf) =
    (@ccall "kernel32".FormatMessageA(
        (FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS)::UInt32,
        C_NULL::Ptr{Cvoid}, (hr % UInt32)::UInt32, 0::UInt32,
        buf::Ptr{UInt8}, length(buf)::UInt32, C_NULL::Ptr{Cvoid}
    )::UInt32) != 0

# ── errors, COM, names ──────────────────────────────────────────────────────────────────────────────────

# PORT: vid_mf.c HNS_PER_SECOND
const HNS_PER_SECOND = 10000000.0      # time unit: 100 nanoseconds

"C's `errmsg`, a buffer of VB_ERRLEN characters: snprintf() cuts what does not fit."
function set_errmsg(errmsg::Ref{String}, s::String)::Nothing
    errmsg[] = ncodeunits(s) < VB_ERRLEN ? s : String(codeunits(s)[1:(VB_ERRLEN - 1)])
    return nothing
end

# PORT: vid_mf.c hr_error
function hr_error(errmsg::Ref{String}, what::String, hr::HRESULT)::Nothing
    buf = zeros(UInt8, 200)

    if !FormatMessageA(hr, buf)
        buf[1] = 0
    end
    text = rstrip(GC.@preserve(buf, unsafe_string(pointer(buf))), ['\n', '\r'])        # strip the newline
    set_errmsg(
        errmsg,
        string(
            what,
            ": ",
            isempty(text) ? "error" : text,
            " (0x",
            string(hr % UInt32; base=16, pad=8),
            ")"
        )
    )
    return nothing
end

# PORT: vid_mf.c vb_error
vb_error(errmsg::Ref{String}, msg::String)::Nothing = set_errmsg(errmsg, msg)

"The static variable of ensure_com()."
mutable struct vid_mf_state
    const mf_init::Base.RefValue{SDL_InitState}
end
const S_vid_mf = vid_mf_state(Ref(SDL_InitState(SDL_AtomicInt(0), 0, C_NULL)))

# PORT: vid_mf.c ensure_com
"COM on this thread and Media Foundation for the process"
function ensure_com(errmsg::Ref{String})::Bool
    hr = CoInitializeEx(C_NULL, COINIT_MULTITHREADED)

    if FAILED(hr) && hr != RPC_E_CHANGED_MODE
        hr_error(errmsg, "CoInitializeEx", hr)
        return false
    end
    if SDL_ShouldInit(S_vid_mf.mf_init)
        hr = MFStartup(MF_VERSION, MFSTARTUP_FULL)
        SDL_SetInitialized(S_vid_mf.mf_init, SUCCEEDED(hr))
        if FAILED(hr)
            hr_error(errmsg, "MFStartup", hr)
            return false
        end
    end

    return true
end

# PORT: vid_mf.c wide_name
"The UTF-16 name of a file or URL, closed by a 0.  Media Foundation needs the absolute name of a file."
function wide_name(utf8::String)::Union{Nothing, Vector{Cwchar_t}}
    len = MultiByteToWideChar(CP_UTF8, 0, utf8, -1, C_NULL, 0)
    len > 0 || return nothing
    w = zeros(Cwchar_t, len)

    MultiByteToWideChar(CP_UTF8, 0, utf8, -1, w, len)
    occursin("://", utf8) && return w

    flen = GetFullPathNameW(w, 0, C_NULL, C_NULL)
    if flen != 0
        full = zeros(Cwchar_t, flen)
        GetFullPathNameW(w, flen, full, C_NULL) != 0 && return full
    end

    return w
end

# The attribute helpers of mfapi.h are only for C++.  A size or ratio is a 64-bit attribute with the first value in the high 32
# bits.

# PORT: vid_mf.c get_pair
"C's `*hi` and `*lo` are left alone on a failure."
function get_pair(a::com_ptr, key::GUID, hi::Ref{UInt32}, lo::Ref{UInt32})::HRESULT
    v = Ref(UInt64(0))
    hr = IMFAttributes_GetUINT64(a, key, v)

    if SUCCEEDED(hr)
        hi[] = (v[] >> 32) % UInt32
        lo[] = v[] % UInt32
    end

    return hr
end

# PORT: vid_mf.c set_pair
set_pair(a::com_ptr, key::GUID, hi::Integer, lo::Integer)::HRESULT =
    IMFAttributes_SetUINT64(a, key, UInt64(hi % UInt32) << 32 | (lo % UInt32))

# PORT: vid_mf.c get_uint32
function get_uint32(a::com_ptr, key::GUID, def::Integer)::UInt32
    v = Ref(UInt32(0))

    return SUCCEEDED(IMFAttributes_GetUINT32(a, key, v)) ? v[] : UInt32(def)
end

# PORT: vid_mf.c RELEASE
"The object a variable points to, which is cleared."
function RELEASE(p::Ref{com_ptr})::Nothing
    if p[] != C_NULL
        IUnknown_Release(p[])
        p[] = C_NULL
    end
    return nothing
end
null_ref()::Base.RefValue{com_ptr} = Ref{com_ptr}(C_NULL)

# ── CODECS ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_mf.c codec_name
struct codec_name
    subtype::GUID
    name::String
end

# PORT: vid_mf.c video_codecs
const video_codecs = codec_name[
    codec_name(MFVideoFormat_H264, "h264"),
    codec_name(MFVideoFormat_HEVC, "hevc"),
    codec_name(MFVideoFormat_AV1, "av1"),
    codec_name(MFVideoFormat_VP90, "vp9"),
    codec_name(MFVideoFormat_VP80, "vp8"),
    codec_name(MFVideoFormat_MP4V, "mpeg4"),
    codec_name(MFVideoFormat_MPEG2, "mpeg2video"),
    codec_name(MFVideoFormat_MJPG, "mjpeg"),
    codec_name(MFVideoFormat_WMV3, "wmv3")
]

# PORT: vid_mf.c audio_codecs
const audio_codecs = codec_name[
    codec_name(MFAudioFormat_AAC, "aac"),
    codec_name(MFAudioFormat_MP3, "mp3"),
    codec_name(MFAudioFormat_PCM, "pcm"),
    codec_name(MFAudioFormat_Float, "pcm_f32"),
    codec_name(MFAudioFormat_WMAudioV8, "wma")
]

# PORT: vid_mf.c codec_of
"`nothing` for a type without a subtype, where the callers in C have the same answer."
function codec_of(table::Vector{codec_name}, subtype::Union{Nothing, GUID})::String
    for c in table
        c.subtype == subtype && return c.name
    end

    return "unknown"
end

# ── READING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_mf.c vb_reader as mf_reader
mutable struct mf_reader <: vb_reader
    const reader::Base.RefValue{com_ptr}   # IMFSourceReader
    const vstream::Base.RefValue{UInt32}   # index of the video stream
    const astream::Base.RefValue{UInt32}   # index of the audio stream
    has_audio::Bool
    video_done::Bool
    audio_done::Bool
    const width::Base.RefValue{UInt32}     # size of the decoded frames
    const height::Base.RefValue{UInt32}
    stride::Int32                          # bytes per row, 0: unknown
    const aperture::Base.RefValue{MFVideoArea}     # part of the frame shown
    colorspace::SDL_Colorspace
    channels::Int
    samples::Vector{Float32}               # audio of the last read; C's `asize` is its length
end
no_aperture(w::Integer, h::Integer)::MFVideoArea =
    MFVideoArea(MFOffset(0, 0), MFOffset(0, 0), SIZE(w % Int32, h % Int32))
function mf_reader()
    return mf_reader(
        null_ref(), Ref(UInt32(0)), Ref(UInt32(0)), false, false, false, Ref(UInt32(0)),
        Ref(UInt32(0)), 0,
        Ref(no_aperture(0, 0)), 0, 0, Float32[]
    )
end

# PORT: vid_mf.c find_stream
"The index of the first stream of a major type, which we select"
function find_stream(r::com_ptr, major::GUID, index::Ref{UInt32})::Bool
    i = UInt32(0)

    while true
        type = null_ref()
        m = Ref(GUID(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
        hr = IMFSourceReader_GetNativeMediaType(r, i, 0, type)

        FAILED(hr) && return false     # MF_E_INVALIDSTREAMNUMBER
        hr = IMFMediaType_GetMajorType(type[], m)
        RELEASE(type)
        if SUCCEEDED(hr) && m[] == major
            index[] = i
            return true
        end
        i += UInt32(1)
    end
end

# PORT: vid_mf.c native_subtype
function native_subtype(r::com_ptr, stream::UInt32)::Union{Nothing, GUID}
    type = null_ref()
    sub = nothing

    if SUCCEEDED(IMFSourceReader_GetNativeMediaType(r, stream, 0, type))
        buf = Ref(GUID(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))

        if SUCCEEDED(IMFAttributes_GetGUID(type[], MF_MT_SUBTYPE, buf))
            sub = buf[]
        end
        RELEASE(type)
    end

    return sub
end

# ORIGINAL: the last part of video_format(): the colorspace for a matrix, a range and a height
function mf_colorspace(matrix::Integer, range::Integer, height::Integer)::SDL_Colorspace
    full = range == MFNominalRange_0_255
    hd = height >= 720

    if matrix == MFVideoTransferMatrix_BT709
        hd = true
    elseif matrix == MFVideoTransferMatrix_BT601
        hd = false
    elseif matrix == MFVideoTransferMatrix_BT2020_10 ||
        matrix == MFVideoTransferMatrix_BT2020_12
        return full ? SDL_COLORSPACE_BT2020_FULL : SDL_COLORSPACE_BT2020_LIMITED
    end
    if hd
        return full ? SDL_COLORSPACE_BT709_FULL : SDL_COLORSPACE_BT709_LIMITED
    else
        return full ? SDL_COLORSPACE_JPEG : SDL_COLORSPACE_BT601_LIMITED
    end
end

# PORT: vid_mf.c video_format
"Read the size, stride, visible area and colorspace of the decoded video, also after the decoder changed them."
function video_format(r::mf_reader, errmsg::Ref{String})::Bool
    type = null_ref()
    hr = IMFSourceReader_GetCurrentMediaType(r.reader[], r.vstream[], type)

    if FAILED(hr)
        hr_error(errmsg, "video format", hr)
        return false
    end
    t = type[]
    get_pair(t, MF_MT_FRAME_SIZE, r.width, r.height)
    r.stride = get_uint32(t, MF_MT_DEFAULT_STRIDE, 0) % Int32

    size = Ref(UInt32(0))
    if FAILED(
        IMFAttributes_GetBlob(
            t, MF_MT_MINIMUM_DISPLAY_APERTURE, r.aperture, sizeof(MFVideoArea), size
        )
    ) ||
        size[] != sizeof(MFVideoArea)
        r.aperture[] = no_aperture(r.width[], r.height[])
    end

    matrix = get_uint32(t, MF_MT_YUV_MATRIX, MFVideoTransferMatrix_Unknown)
    range = get_uint32(t, MF_MT_VIDEO_NOMINAL_RANGE, MFNominalRange_16_235)
    r.colorspace = mf_colorspace(matrix, range, r.aperture[].Area.cy)
    RELEASE(type)
    return true
end

# PORT: vid_mf.c set_output_type
function set_output_type(
    r::com_ptr, stream::UInt32, major::GUID, sub::GUID, errmsg::Ref{String}
)::Bool
    type = null_ref()
    hr = MFCreateMediaType(type)

    if SUCCEEDED(hr)
        hr = IMFAttributes_SetGUID(type[], MF_MT_MAJOR_TYPE, major)
    end
    if SUCCEEDED(hr)
        hr = IMFAttributes_SetGUID(type[], MF_MT_SUBTYPE, sub)
    end
    if SUCCEEDED(hr)
        hr = IMFSourceReader_SetCurrentMediaType(r, stream, C_NULL, type[])
    end
    RELEASE(type)
    if FAILED(hr)
        hr_error(errmsg, "decoder", hr)
        return false
    end

    return true
end

"The first part of vb_open_reader(): the source reader and its video stream.  False where C goes to `error`."
function open_source(r::mf_reader, source::String, audio::Bool, errmsg::Ref{String})::Bool
    attrs = null_ref()

    ensure_com(errmsg) || return false
    url = wide_name(source)
    if url === nothing
        vb_error(errmsg, "out of memory")
        return false
    end

    hr = MFCreateAttributes(attrs, 2)
    if SUCCEEDED(hr)                   # convert to NV12
        hr = IMFAttributes_SetUINT32(
            attrs[], MF_SOURCE_READER_ENABLE_ADVANCED_VIDEO_PROCESSING, 1
        )
    end
    if SUCCEEDED(hr)
        hr = MFCreateSourceReaderFromURL(url, attrs[], r.reader)
    end
    RELEASE(attrs)
    if FAILED(hr)
        hr_error(errmsg, source, hr)
        return false
    end

    if !find_stream(r.reader[], MFMediaType_Video, r.vstream)
        vb_error(errmsg, "no video stream")
        return false
    end
    r.has_audio = audio && find_stream(r.reader[], MFMediaType_Audio, r.astream)

    IMFSourceReader_SetStreamSelection(r.reader[], MF_SOURCE_READER_ALL_STREAMS, 0)
    IMFSourceReader_SetStreamSelection(r.reader[], r.vstream[], 1)
    return set_output_type(
        r.reader[], r.vstream[], MFMediaType_Video, MFVideoFormat_NV12, errmsg
    ) &&
           video_format(r, errmsg)
end

# PORT: vid_mf.c vb_open_reader
function vb_open_reader(
    src::vb_source, audio::Bool, info::vb_info, errmsg::Ref{String}
)::Union{Nothing, vb_reader}
    source = src.url

    if source === nothing
        vb_error(errmsg, "reading video from a stream is not supported")
        return nothing
    end

    r = mf_reader()
    if !open_source(r, source, audio, errmsg)
        vb_close_reader(r)
        return nothing
    end

    info.frame_rate = info.duration = 0.0              # C clears `info`
    info.audio_rate = info.audio_channels = 0
    info.audio_codec = nothing
    info.live = false
    info.width = r.aperture[].Area.cx & ~1
    info.height = r.aperture[].Area.cy & ~1
    info.codec = codec_of(video_codecs, native_subtype(r.reader[], r.vstream[]))

    native = null_ref()
    if SUCCEEDED(IMFSourceReader_GetNativeMediaType(r.reader[], r.vstream[], 0, native))
        num, den = Ref(UInt32(0)), Ref(UInt32(0))

        if SUCCEEDED(get_pair(native[], MF_MT_FRAME_RATE, num, den)) && den[] > 0
            info.frame_rate = Float64(num[]) / den[]
        end
        RELEASE(native)
    end

    var = Ref(PROPVARIANT())
    if SUCCEEDED(
        IMFSourceReader_GetPresentationAttribute(
            r.reader[], MF_SOURCE_READER_MEDIASOURCE, MF_PD_DURATION, var
        )
    )
        if var[].vt == VT_UI8
            info.duration = var[].val / HNS_PER_SECOND
        end
        PropVariantClear(var)
    end

    if r.has_audio
        type = null_ref()

        IMFSourceReader_SetStreamSelection(r.reader[], r.astream[], 1)
        if set_output_type(
            r.reader[], r.astream[], MFMediaType_Audio, MFAudioFormat_Float, errmsg
        ) &&
            SUCCEEDED(IMFSourceReader_GetCurrentMediaType(r.reader[], r.astream[], type))
            info.audio_rate = get_uint32(type[], MF_MT_AUDIO_SAMPLES_PER_SECOND, 0) % Int32
            info.audio_channels = get_uint32(type[], MF_MT_AUDIO_NUM_CHANNELS, 0) % Int32
            r.channels = info.audio_channels
            info.audio_codec = codec_of(
                audio_codecs, native_subtype(r.reader[], r.astream[])
            )
            RELEASE(type)
        end
        if info.audio_rate <= 0 || info.audio_channels <= 0
            IMFSourceReader_SetStreamSelection(r.reader[], r.astream[], 0)
            r.has_audio = false        # play without sound
            info.audio_rate = info.audio_channels = 0
            info.audio_codec = nothing
        end
    end
    r.audio_done = !r.has_audio

    return r
end

# PORT: vid_mf.c vb_close_reader
function vb_close_reader(r::mf_reader)::Nothing
    RELEASE(r.reader)
    empty!(r.samples)
    return nothing
end

"The `size` bytes at `from` go to `to`, row after row."
function copy_rows(
    to::Ptr{UInt8}, tpitch::Int, from::Ptr{UInt8}, fpitch::Int, size::Int, rows::Int
)::Nothing
    for i in 0:(rows - 1)
        unsafe_copyto!(to + i * tpitch, from + i * fpitch, size)
    end
    return nothing
end

"The rest of sample_to_surface(): the visible part of the NV12 frame at `data`."
function visible_to_surface(
    r::mf_reader, data::Ptr{UInt8}, pitch::Int, sp::Ref{Ptr{SDL_Surface}},
    errmsg::Ref{String}
)::Bool
    area = r.aperture[]
    w = Int(area.Area.cx & ~1)
    h = Int(area.Area.cy & ~1)
    x0 = Int(area.OffsetX.value) & ~1
    y0 = Int(area.OffsetY.value) & ~1
    s = sp[]

    if s != C_NULL
        old = unsafe_load(s)
        if old.w != w || old.h != h || old.format != SDL_PIXELFORMAT_NV12
            SDL_DestroySurface(s)
            sp[] = s = Ptr{SDL_Surface}(C_NULL)
        end
    end
    if s == C_NULL
        sp[] = s = SDL_CreateSurface(w, h, SDL_PIXELFORMAT_NV12)
        if s == C_NULL
            vb_error(errmsg, unsafe_string(SDL_GetError()))
            return false
        end
    end

    surface = unsafe_load(s)
    out, opitch = Ptr{UInt8}(surface.pixels), Int(surface.pitch)
    y = data + (y0 * pitch + x0)
    uv = data + (Int(r.height[]) * pitch + div(y0, 2) * pitch + x0)

    copy_rows(out, opitch, y, pitch, w, h)
    copy_rows(out + opitch * h, opitch, uv, pitch, w, div(h, 2))
    SDL_SetSurfaceColorspace(s, r.colorspace)
    return true
end

# PORT: vid_mf.c sample_to_surface
"Copy the visible part of an NV12 frame into *sp"
function sample_to_surface(
    r::mf_reader, sample::com_ptr, sp::Ref{Ptr{SDL_Surface}}, errmsg::Ref{String}
)::Bool
    buf, buf2d = null_ref(), null_ref()
    data = Ref(Ptr{UInt8}(C_NULL))
    pitch = Ref(Int32(0))
    len = Ref(UInt32(0))
    hr = IMFSample_ConvertToContiguousBuffer(sample, buf)

    if FAILED(hr)
        hr_error(errmsg, "frame", hr)
        return false
    end
    if !(
        SUCCEEDED(IUnknown_QueryInterface(buf[], IID_IMF2DBuffer, buf2d)) &&
        SUCCEEDED(IMF2DBuffer_Lock2D(buf2d[], data, pitch))
    )
        RELEASE(buf2d)
        hr = IMFMediaBuffer_Lock(buf[], data, C_NULL, len)
        if FAILED(hr)
            hr_error(errmsg, "frame", hr)
            RELEASE(buf)
            return false
        end
        pitch[] = r.stride > 0 ? r.stride : r.width[] % Int32
    end

    ok = visible_to_surface(r, data[], Int(pitch[]), sp, errmsg)

    if buf2d[] != C_NULL
        IMF2DBuffer_Unlock2D(buf2d[])
    else
        IMFMediaBuffer_Unlock(buf[])
    end
    RELEASE(buf2d)
    RELEASE(buf)
    return ok
end

# PORT: vid_mf.c sample_to_samples
function sample_to_samples(
    r::mf_reader, sample::com_ptr, out::vb_samples, errmsg::Ref{String}
)::Bool
    buf = null_ref()
    data = Ref(Ptr{UInt8}(C_NULL))
    len = Ref(UInt32(0))
    hr = IMFSample_ConvertToContiguousBuffer(sample, buf)

    if SUCCEEDED(hr)
        hr = IMFMediaBuffer_Lock(buf[], data, C_NULL, len)
    end
    if FAILED(hr)
        hr_error(errmsg, "audio", hr)
        RELEASE(buf)
        return false
    end

    floats = div(Int(len[]), sizeof(Float32))
    if floats > length(r.samples)
        resize!(r.samples, floats)
    end
    samples = r.samples
    GC.@preserve samples unsafe_copyto!(
        Ptr{UInt8}(pointer(samples)), data[], floats * sizeof(Float32)
    )
    out.data = samples
    out.frames = div(floats, r.channels)
    IMFMediaBuffer_Unlock(buf[])
    RELEASE(buf)

    return true
end

# PORT: vid_mf.c vb_read
function vb_read(
    r::mf_reader, frame::Ref{Ptr{SDL_Surface}}, samples::vb_samples, pts::Ref{Float64},
    errmsg::Ref{String}
)::vb_status
    index, flags, time, sample = Ref(UInt32(0)), Ref(UInt32(0)), Ref(Int64(0)), null_ref()

    while true
        flags[] = 0
        time[] = 0

        r.video_done && r.audio_done && return VB_EOF

        hr = IMFSourceReader_ReadSample(
            r.reader[], MF_SOURCE_READER_ANY_STREAM, 0, index, flags, time, sample
        )
        if FAILED(hr)
            hr_error(errmsg, "decode", hr)
            return VB_ERROR
        end
        if flags[] & MF_SOURCE_READERF_ERROR != 0
            vb_error(errmsg, "decode: stream error")
            RELEASE(sample)
            return VB_ERROR
        end
        if flags[] & MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED != 0 &&
            index[] == r.vstream[] &&
            !video_format(r, errmsg)
            RELEASE(sample)
            return VB_ERROR
        end
        if flags[] & MF_SOURCE_READERF_ENDOFSTREAM != 0
            if index[] == r.vstream[]
                r.video_done = true
            elseif r.has_audio && index[] == r.astream[]
                r.audio_done = true
            end
        end
        sample[] == C_NULL && continue

        pts[] = time[] / HNS_PER_SECOND
        if index[] == r.vstream[]
            ok = sample_to_surface(r, sample[], frame, errmsg)
            rc = VB_FRAME
        elseif r.has_audio && index[] == r.astream[]
            ok = sample_to_samples(r, sample[], samples, errmsg)
            rc = VB_AUDIO
        else
            RELEASE(sample)
            continue
        end
        RELEASE(sample)

        return ok ? rc : VB_ERROR
    end
end

# PORT: vid_mf.c vb_seek
function vb_seek(r::mf_reader, t::Float64, errmsg::Ref{String})::Bool
    var = Ref(PROPVARIANT(VT_I8, unsafe_trunc(Int64, t * HNS_PER_SECOND) % UInt64))
    time_format = GUID(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)            # GUID_NULL: 100ns units

    hr = IMFSourceReader_SetCurrentPosition(r.reader[], time_format, var)
    PropVariantClear(var)
    if FAILED(hr)
        hr_error(errmsg, "seek", hr)
        return false
    end
    r.video_done = false
    r.audio_done = !r.has_audio

    return true
end

# ── WRITING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_mf.c vb_writer as mf_writer
mutable struct mf_writer <: vb_writer
    const writer::Base.RefValue{com_ptr}   # IMFSinkWriter
    const vstream::Base.RefValue{UInt32}
    const astream::Base.RefValue{UInt32}
    has_audio::Bool
    writing::Bool                          # BeginWriting() succeeded
    width::Int
    height::Int
    frame_duration::Int64                  # 100ns units
    last_time::Int64                       # time of the last frame
    channels::Int
    rate::Int
    asamples::UInt64                       # samples written
end
mf_writer() =
    mf_writer(null_ref(), Ref(UInt32(0)), Ref(UInt32(0)), false, false, 0, 0, 0, 0, 0, 0, 0)

# PORT: vid_mf.c video_type
function video_type(
    tp::Ref{com_ptr}, sub::GUID, w::Int, h::Int, fps::Float64, bitrate::UInt32
)::HRESULT
    t = null_ref()
    num, den = unsafe_trunc(UInt32, fps * 1000 + 0.5), 1000
    hr = MFCreateMediaType(t)

    if SUCCEEDED(hr)
        hr = IMFAttributes_SetGUID(t[], MF_MT_MAJOR_TYPE, MFMediaType_Video)
    end
    if SUCCEEDED(hr)
        hr = IMFAttributes_SetGUID(t[], MF_MT_SUBTYPE, sub)
    end
    if SUCCEEDED(hr) && bitrate != 0
        hr = IMFAttributes_SetUINT32(t[], MF_MT_AVG_BITRATE, bitrate)
    end
    if SUCCEEDED(hr)
        hr = IMFAttributes_SetUINT32(
            t[], MF_MT_INTERLACE_MODE, MFVideoInterlace_Progressive
        )
    end
    if SUCCEEDED(hr)
        hr = set_pair(t[], MF_MT_FRAME_SIZE, w, h)
    end
    if SUCCEEDED(hr)
        hr = set_pair(t[], MF_MT_FRAME_RATE, num, den)
    end
    if SUCCEEDED(hr)
        hr = set_pair(t[], MF_MT_PIXEL_ASPECT_RATIO, 1, 1)
    end
    if SUCCEEDED(hr) && h >= 720
        hr = IMFAttributes_SetUINT32(t[], MF_MT_YUV_MATRIX, MFVideoTransferMatrix_BT709)
    end
    FAILED(hr) && RELEASE(t)
    tp[] = t[]

    return hr
end

# PORT: vid_mf.c aac_rate
"The rate the AAC encoder supports that is closest to `rate`"
aac_rate(rate::Int)::Int = rate <= 44100 ? 44100 : 48000

# PORT: vid_mf.c audio_type
function audio_type(tp::Ref{com_ptr}, sub::GUID, rate::Int, channels::Int)::HRESULT
    t = null_ref()
    hr = MFCreateMediaType(t)

    if SUCCEEDED(hr)
        hr = IMFAttributes_SetGUID(t[], MF_MT_MAJOR_TYPE, MFMediaType_Audio)
    end
    if SUCCEEDED(hr)
        hr = IMFAttributes_SetGUID(t[], MF_MT_SUBTYPE, sub)
    end
    if SUCCEEDED(hr)
        hr = IMFAttributes_SetUINT32(t[], MF_MT_AUDIO_BITS_PER_SAMPLE, 16)
    end
    if SUCCEEDED(hr)
        hr = IMFAttributes_SetUINT32(t[], MF_MT_AUDIO_SAMPLES_PER_SECOND, rate)
    end
    if SUCCEEDED(hr)
        hr = IMFAttributes_SetUINT32(t[], MF_MT_AUDIO_NUM_CHANNELS, channels)
    end
    if SUCCEEDED(hr) && sub == MFAudioFormat_AAC
        hr = IMFAttributes_SetUINT32(t[], MF_MT_AUDIO_AVG_BYTES_PER_SECOND, 24000)
    end
    if SUCCEEDED(hr) && sub == MFAudioFormat_PCM
        hr = IMFAttributes_SetUINT32(t[], MF_MT_AUDIO_BLOCK_ALIGNMENT, 2 * channels)
        if SUCCEEDED(hr)
            hr = IMFAttributes_SetUINT32(
                t[], MF_MT_AUDIO_AVG_BYTES_PER_SECOND, 2 * channels * rate
            )
        end
    end
    FAILED(hr) && RELEASE(t)
    tp[] = t[]

    return hr
end

"C's conditions `FAILED(hr = output type) || FAILED(hr = AddStream) || FAILED(hr = input type) || FAILED(hr = SetInputMediaType)`."
function add_stream(
    output::F, input::G, w::mf_writer, stream::Ref{UInt32}, out::Ref{com_ptr},
    in_::Ref{com_ptr}
)::HRESULT where {F, G}
    hr = output(out)::HRESULT
    FAILED(hr) && return hr
    hr = IMFSinkWriter_AddStream(w.writer[], out[], stream)
    FAILED(hr) && return hr
    hr = input(in_)::HRESULT
    FAILED(hr) && return hr
    return IMFSinkWriter_SetInputMediaType(w.writer[], stream[], in_[], C_NULL)
end

"vb_open_writer() once there is a writer.  False where C goes to `error`; `out` and `in_` are its variables."
function open_target(
    w::mf_writer, file::String, spec::vb_wspec, out::Ref{com_ptr}, in_::Ref{com_ptr},
    errmsg::Ref{String}
)::Bool
    attrs = null_ref()
    codec = MFVideoFormat_H264

    ensure_com(errmsg) || return false
    if spec.codec !== nothing
        if spec.codec == "hevc" || spec.codec == "h265"
            codec = MFVideoFormat_HEVC
        elseif spec.codec != "h264"
            set_errmsg(errmsg, "No encoder for $(spec.codec)")
            return false
        end
    end
    url = wide_name(file)
    if url === nothing
        vb_error(errmsg, "out of memory")
        return false
    end

    fps = spec.frame_rate > 0 ? spec.frame_rate : 30.0
    bpp = spec.quality >= 0 ? 0.03 + spec.quality * 0.0027 : 0.12
    bitrate = unsafe_trunc(UInt32, spec.width * spec.height * fps * bpp)

    w.width = spec.width
    w.height = spec.height
    w.frame_duration = unsafe_trunc(Int64, HNS_PER_SECOND / fps)
    w.last_time = -1

    hr = MFCreateAttributes(attrs, 1)
    if SUCCEEDED(hr)
        hr = IMFAttributes_SetUINT32(attrs[], MF_READWRITE_ENABLE_HARDWARE_TRANSFORMS, 1)
    end
    if SUCCEEDED(hr)
        hr = MFCreateSinkWriterFromURL(url, C_NULL, attrs[], w.writer)
    end
    RELEASE(attrs)
    if FAILED(hr)
        hr_error(errmsg, file, hr)
        return false
    end

    hr = add_stream(
        t -> video_type(t, codec, w.width, w.height, fps, bitrate),
        t -> video_type(t, MFVideoFormat_NV12, w.width, w.height, fps, UInt32(0)), w,
        w.vstream, out, in_
    )
    if FAILED(hr)
        hr_error(errmsg, "video encoder", hr)
        return false
    end
    RELEASE(out)
    RELEASE(in_)

    if spec.audio_rate > 0
        w.rate = aac_rate(spec.audio_rate)
        w.channels = spec.audio_channels > 2 ? 2 : spec.audio_channels
        hr = add_stream(
            t -> audio_type(t, MFAudioFormat_AAC, w.rate, w.channels),
            t -> audio_type(t, MFAudioFormat_PCM, w.rate, w.channels), w, w.astream, out,
            in_
        )
        if FAILED(hr)
            hr_error(errmsg, "audio encoder", hr)
            return false
        end
        RELEASE(out)
        RELEASE(in_)
        w.has_audio = true
        spec.audio_rate = w.rate
        spec.audio_channels = w.channels
        spec.audio_codec = "aac"
    end

    hr = IMFSinkWriter_BeginWriting(w.writer[])
    if FAILED(hr)
        hr_error(errmsg, file, hr)
        return false
    end
    w.writing = true

    spec.codec = codec == MFVideoFormat_HEVC ? "hevc" : "h264"
    return true
end

# PORT: vid_mf.c vb_open_writer
function vb_open_writer(
    file::Union{Nothing, String}, spec::vb_wspec, format::Ref{SDL_PixelFormat},
    colorspace::Ref{SDL_Colorspace},
    errmsg::Ref{String}
)::Union{Nothing, vb_writer}
    if file === nothing ||
        (spec.format !== nothing && spec.format != "mp4" && spec.format != "mov")
        vb_error(errmsg, "writing to a stream or this format is not supported")
        return nothing
    end

    w = mf_writer()
    out, in_ = null_ref(), null_ref()

    if !open_target(w, file, spec, out, in_, errmsg)
        RELEASE(out)
        RELEASE(in_)
        vb_close_writer(w, errmsg)
        return nothing
    end
    format[] = SDL_PIXELFORMAT_NV12
    colorspace[] =
        w.height >= 720 ? SDL_COLORSPACE_BT709_LIMITED : SDL_COLORSPACE_BT601_LIMITED

    return w
end

# PORT: vid_mf.c write_buffer as write_buffer_vid_mf
function write_buffer_vid_mf(
    w::mf_writer, stream::UInt32, data::Vector{T}, time::Int64, duration::Int64,
    errmsg::Ref{String}
)::Bool where {T}
    buf, sample = null_ref(), null_ref()
    p = Ref(Ptr{UInt8}(C_NULL))
    len = sizeof(data)
    hr = MFCreateMemoryBuffer(len, buf)

    if SUCCEEDED(hr)
        hr = IMFMediaBuffer_Lock(buf[], p, C_NULL, C_NULL)
        if SUCCEEDED(hr)
            GC.@preserve data unsafe_copyto!(p[], Ptr{UInt8}(pointer(data)), len)
            IMFMediaBuffer_Unlock(buf[])
            hr = IMFMediaBuffer_SetCurrentLength(buf[], len)
        end
    end
    if SUCCEEDED(hr)
        hr = MFCreateSample(sample)
    end
    if SUCCEEDED(hr)
        hr = IMFSample_AddBuffer(sample[], buf[])
    end
    if SUCCEEDED(hr)
        hr = IMFSample_SetSampleTime(sample[], time)
    end
    if SUCCEEDED(hr)
        hr = IMFSample_SetSampleDuration(sample[], duration)
    end
    if SUCCEEDED(hr)
        hr = IMFSinkWriter_WriteSample(w.writer[], stream, sample[])
    end
    RELEASE(sample)
    RELEASE(buf)
    if FAILED(hr)
        hr_error(errmsg, "encode", hr)
        return false
    end

    return true
end

# PORT: vid_mf.c vb_write_frame
function vb_write_frame(
    w::mf_writer, s::Ptr{SDL_Surface}, pts::Float64, errmsg::Ref{String}
)::Bool
    wd, h = w.width, w.height
    nv12 = zeros(UInt8, div(wd * h * 3, 2))                # contiguous, pitch = width
    time = unsafe_trunc(Int64, pts * HNS_PER_SECOND)
    surface = unsafe_load(s)
    pixels, pitch = Ptr{UInt8}(surface.pixels), Int(surface.pitch)

    GC.@preserve nv12 begin
        out = pointer(nv12)
        copy_rows(out, wd, pixels, pitch, wd, h)
        copy_rows(out + h * wd, wd, pixels + h * pitch, pitch, wd, div(h, 2))
    end

    if time <= w.last_time                                 # times must increase
        time = w.last_time + 1
    end
    w.last_time = time
    return write_buffer_vid_mf(w, w.vstream[], nv12, time, w.frame_duration, errmsg)
end

# PORT: vid_mf.c vb_write_audio
function vb_write_audio(
    w::mf_writer, samples::Vector{Float32}, frames::Int, errmsg::Ref{String}
)::Bool
    if !w.has_audio
        vb_error(errmsg, "the video has no audio")
        return false
    end

    pcm = Vector{Int16}(undef, frames * w.channels)
    for i in eachindex(pcm)
        v = if samples[i] < -1.0f0
            -1.0f0
        elseif samples[i] > 1.0f0
            1.0f0
        else
            samples[i]
        end
        pcm[i] = unsafe_trunc(Int16, v * 32767.0f0)
    end

    time = unsafe_trunc(Int64, w.asamples * HNS_PER_SECOND / w.rate)
    duration = unsafe_trunc(Int64, frames * HNS_PER_SECOND / w.rate)
    ok = write_buffer_vid_mf(w, w.astream[], pcm, time, duration, errmsg)

    w.asamples += frames % UInt64

    return ok
end

# PORT: vid_mf.c vb_close_writer
function vb_close_writer(w::mf_writer, errmsg::Ref{String})::Bool
    ok = true

    if w.writing
        hr = IMFSinkWriter_Finalize(w.writer[])

        if FAILED(hr)
            hr_error(errmsg, "finish", hr)
            ok = false
        end
    end
    RELEASE(w.writer)

    return ok
end

# ── CAPABILITIES ────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_mf.c have_transform
"True if there is a transform of `category` from or to `subtype`"
function have_transform(category::GUID, subtype::GUID, encode::Bool)::Bool
    info = Ref(MFT_REGISTER_TYPE_INFO(MFMediaType_Video, subtype))
    acts = Ref(Ptr{com_ptr}(C_NULL))
    count = Ref(UInt32(0))
    hr = MFTEnumEx(
        category, MFT_ENUM_FLAG_ALL & ~MFT_ENUM_FLAG_FIELDOFUSE, encode ? C_NULL : info,
        encode ? info : C_NULL, acts, count
    )

    FAILED(hr) && return false
    for i in 1:Int(count[])
        IUnknown_Release(unsafe_load(acts[], i))
    end
    CoTaskMemFree(acts[])

    return count[] > 0
end

# PORT: vid_mf.c vb_codecs
function vb_codecs(encode::Bool, f, closure)::Nothing
    errmsg = Ref("")

    ensure_com(errmsg) || return nothing

    for c in video_codecs
        if encode && c.subtype != MFVideoFormat_H264 && c.subtype != MFVideoFormat_HEVC
            continue                   # we only write these
        end
        if have_transform(
            encode ? MFT_CATEGORY_VIDEO_ENCODER : MFT_CATEGORY_VIDEO_DECODER,
            c.subtype,
            encode
        )
            f(c.name, closure)
        end
    end
    return nothing
end
