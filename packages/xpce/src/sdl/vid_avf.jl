# UPSTREAM: swipl-devel packages/xpce/src/sdl/vid_avf.m @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# The AVFoundation backend for video on macOS (see video_backend.h).  AVAssetReader decodes to NV12 and float audio, using
# VideoToolbox, which is usually hardware accelerated.  AVAssetWriter encodes H.264 or HEVC with AAC audio into MP4 or QuickTime.
#
# C compiles this file without ARC, so what it retains and releases is retained and released here.  The functions are called from
# the worker threads of sdlvideo.c, so each wraps its body in an autorelease pool.
#
# We use the synchronous property access of AVAsset, which is deprecated since macOS 13, because we support macOS 10.15 and the
# interface is synchronous anyway.
#
# XPCE.jl includes the file on macOS only, after sdlnscolour.jl (`@objc`) and sdlnsmenu.jl; it loads on every system. Written,
# not verified on the system itself.  A reader and a writer are Julia records, so C's branches for a failed SDL_calloc() and SDL_realloc() are
# not there.

# ── AVFoundation, CoreMedia, CoreVideo ──────────────────────────────────────────────────────────────────

# ORIGINAL (a definition of this file): what the Objective-C file takes from the frameworks: their constants, structs and C functions, and the messages it
# sends. An object of Objective-C or CoreFoundation is a pointer. An OSType or FourCharCode is a `UInt32`, an OSStatus or CVReturn
# an `Int32`.
#
# The numbers, layouts and C types are read from the headers of a public copy of the macOS SDK (github.com/phracker/MacOSX-SDKs @
# 041600eda65c, MacOSX11.3.sdk): the file and line stand beside each. The selectors and their types are those of the headers of
# AVFoundation and Foundation there. That each function and variable is in the library named is read from the SDK's lists of symbols;
# the nine keys of AVAudioSettings.h are in AVFAudio, which AVFoundation re-exports.

const AVFoundation = "/System/Library/Frameworks/AVFoundation.framework/AVFoundation"
const CoreFoundation = "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation"
const CoreMedia = "/System/Library/Frameworks/CoreMedia.framework/CoreMedia"
const CoreVideo = "/System/Library/Frameworks/CoreVideo.framework/CoreVideo"
const VideoToolbox = "/System/Library/Frameworks/VideoToolbox.framework/VideoToolbox"
const libSystem = "/usr/lib/libSystem.B.dylib"

"What the file keeps: whether AVFoundation is loaded, and the descriptor of semaphore_block(): 0 and the size of the block."
mutable struct vid_avf_state
    loaded::Bool
    const descriptor::Base.RefValue{NTuple{2, UInt}}
end
const S_vid_avf = vid_avf_state(false, Ref((UInt(0), UInt(40))))

"A class of AVFoundation, which C links with and we load."
function av_class(name::String)::objc_id
    if !S_vid_avf.loaded
        Base.Libc.Libdl.dlopen(AVFoundation)
        S_vid_avf.loaded = true
    end
    return objc_getClass(name)
end

"`@extern(lib, a, b, ...)`: `a()` is the pointer the variable `a` of `lib` holds."
macro extern(lib, names...)
    defs = [
        :($n()::Ptr{Cvoid} = unsafe_load(cglobal(($(QuoteNode(n)), $lib), Ptr{Cvoid}))) for
        n in names
    ]
    return esc(Expr(:block, defs..., nothing))
end

# AVMediaFormat.h:17-18, 323, 332; AVAsset.h:441; AVVideoSettings.h:36-236; AVAudioSettings.h:17-47
@extern(
    AVFoundation, AVMediaTypeVideo, AVMediaTypeAudio,
    AVURLAssetPreferPreciseDurationAndTimingKey, AVFileTypeMPEG4,
    AVFileTypeQuickTimeMovie, AVVideoCodecTypeH264, AVVideoCodecTypeHEVC, AVFormatIDKey,
    AVLinearPCMBitDepthKey,
    AVLinearPCMIsFloatKey, AVLinearPCMIsBigEndianKey, AVLinearPCMIsNonInterleaved,
    AVSampleRateKey, AVNumberOfChannelsKey,
    AVChannelLayoutKey, AVEncoderBitRateKey, AVVideoCodecKey, AVVideoWidthKey,
    AVVideoHeightKey, AVVideoColorPropertiesKey,
    AVVideoCompressionPropertiesKey, AVVideoAverageBitRateKey,
    AVVideoExpectedSourceFrameRateKey,
    AVVideoMaxKeyFrameIntervalKey, AVVideoColorPrimariesKey,
    AVVideoColorPrimaries_ITU_R_709_2, AVVideoColorPrimaries_SMPTE_C,
    AVVideoTransferFunctionKey, AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey,
    AVVideoYCbCrMatrix_ITU_R_709_2,
    AVVideoYCbCrMatrix_ITU_R_601_4
)
# CFNumber.h:21
@extern(CoreFoundation, kCFBooleanTrue)
# CMFormatDescription.h:757
@extern(CoreMedia, kCMFormatDescriptionExtension_FullRangeVideo)
# CVPixelBuffer.h:160-173; CVImageBuffer.h:70-88
@extern(
    CoreVideo, kCVPixelBufferPixelFormatTypeKey, kCVPixelBufferWidthKey,
    kCVPixelBufferHeightKey,
    kCVPixelBufferIOSurfacePropertiesKey, kCVImageBufferYCbCrMatrixKey,
    kCVImageBufferYCbCrMatrix_ITU_R_709_2,
    kCVImageBufferYCbCrMatrix_ITU_R_601_4, kCVImageBufferYCbCrMatrix_SMPTE_240M_1995,
    kCVImageBufferYCbCrMatrix_ITU_R_2020,
    kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2,
    kCVImageBufferColorPrimaries_SMPTE_C,
    kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2
)

const AVAssetReaderStatusReading = 1  # AVAssetReader.h:41
const AVAssetReaderStatusFailed = 3  # AVAssetReader.h:43
const AVAssetWriterStatusCompleted = 2  # AVAssetWriter.h:45
const AVAssetWriterStatusFailed = 3  # AVAssetWriter.h:46
const AVKeyValueStatusFailed = 3  # AVAsynchronousKeyValueLoading.h:20
const kCVPixelBufferLock_ReadOnly = 1  # CVPixelBuffer.h:130
const kCVReturnSuccess = 0  # CVReturn.h:61
const kCVAttachmentMode_ShouldPropagate = 1  # CVBuffer.h:56
const kCMBlockBufferNoErr = 0  # CMBlockBuffer.h:66
const kCMBlockBufferAssureMemoryNowFlag = 1  # CMBlockBuffer.h:103
const kAudioFormatFlagIsFloat = 1  # CoreAudioBaseTypes.h:499
const kAudioFormatFlagIsPacked = 8  # CoreAudioBaseTypes.h:502
const kAudioChannelLayoutTag_Stereo = 0x00650002  # CoreAudioBaseTypes.h:1160; 101<<16 | 2

struct CGSize  # CGGeometry.h:28
    width::CGFloat
    height::CGFloat
end

# <CoreMedia/CMTime.h>, <CMTimeRange.h>: both are packed to 4 bytes, which moves no field of the two
struct CMTime  # CMTime.h:89
    value::Int64
    timescale::Int32
    flags::UInt32
    epoch::Int64
end
struct CMTimeRange  # CMTimeRange.h:51
    start::CMTime
    duration::CMTime
end
const kCMTimeFlags_Valid = 0x00000001  # CMTime.h:77
"PositiveInfinity, NegativeInfinity and Indefinite"
const kCMTimeFlags_ImpliedValueFlagsMask = 0x0000001c  # CMTime.h:82
# CMTime.h:107, 150
CMTIME_IS_VALID(t::CMTime)::Bool = t.flags & kCMTimeFlags_Valid != 0
CMTIME_IS_NUMERIC(t::CMTime)::Bool =
    t.flags & (kCMTimeFlags_Valid | kCMTimeFlags_ImpliedValueFlagsMask) ==
    kCMTimeFlags_Valid
kCMTimeZero()::CMTime = unsafe_load(cglobal((:kCMTimeZero, CoreMedia), CMTime))
kCMTimeInvalid()::CMTime = unsafe_load(cglobal((:kCMTimeInvalid, CoreMedia), CMTime))
kCMTimePositiveInfinity()::CMTime =
    unsafe_load(cglobal((:kCMTimePositiveInfinity, CoreMedia), CMTime))
# CMTime.h:199, 229, 243, 493, 332, CMTimeRange.h:103, CMTime.h:528
CMTimeMake(value, timescale) =
    @ccall CoreMedia.CMTimeMake(value::Int64, timescale::Int32)::CMTime
CMTimeMakeWithSeconds(seconds, timescale) =
    @ccall CoreMedia.CMTimeMakeWithSeconds(seconds::Float64, timescale::Int32)::CMTime
CMTimeGetSeconds(t) = @ccall CoreMedia.CMTimeGetSeconds(t::CMTime)::Float64
CMTimeCompare(a, b) = @ccall CoreMedia.CMTimeCompare(a::CMTime, b::CMTime)::Int32
CMTimeAdd(a, b) = @ccall CoreMedia.CMTimeAdd(a::CMTime, b::CMTime)::CMTime
CMTimeRangeMake(start, duration) =
    @ccall CoreMedia.CMTimeRangeMake(start::CMTime, duration::CMTime)::CMTimeRange
CMTimeMaximum(a, b) = @ccall CoreMedia.CMTimeMaximum(a::CMTime, b::CMTime)::CMTime

# <CoreAudioTypes/CoreAudioBaseTypes.h>
struct AudioStreamBasicDescription  # CoreAudioBaseTypes.h:249
    mSampleRate::Float64
    mFormatID::UInt32
    mFormatFlags::UInt32
    mBytesPerPacket::UInt32
    mFramesPerPacket::UInt32
    mBytesPerFrame::UInt32
    mChannelsPerFrame::UInt32
    mBitsPerChannel::UInt32
    mReserved::UInt32
end
"Tag, bitmap, number of descriptions; then one description: label, flags and three coordinates."
const AudioChannelLayout = NTuple{8, UInt32}  # CoreAudioBaseTypes.h:1368, 1346

# <CoreMedia/CMFormatDescription.h>: 197, 279, 349, 326; <CMSampleBuffer.h>: 831, 818, 1205, 1232, 556; <CMBlockBuffer.h>: 534, 435,
# 458, 213
CMFormatDescriptionGetMediaSubType(d) =
    @ccall CoreMedia.CMFormatDescriptionGetMediaSubType(d::Ptr{Cvoid})::UInt32
CMFormatDescriptionGetExtension(d, key) =
    @ccall CoreMedia.CMFormatDescriptionGetExtension(
        d::Ptr{Cvoid}, key::Ptr{Cvoid}
    )::Ptr{Cvoid}
CMAudioFormatDescriptionGetStreamBasicDescription(d) =
    @ccall CoreMedia.CMAudioFormatDescriptionGetStreamBasicDescription(
        d::Ptr{Cvoid}
    )::Ptr{AudioStreamBasicDescription}
"Without a channel layout, a magic cookie and extensions."
CMAudioFormatDescriptionCreate(asbd, d) = @ccall CoreMedia.CMAudioFormatDescriptionCreate(
    C_NULL::Ptr{Cvoid}, asbd::Ptr{AudioStreamBasicDescription}, 0::Csize_t,
    C_NULL::Ptr{Cvoid}, 0::Csize_t, C_NULL::Ptr{Cvoid},
    C_NULL::Ptr{Cvoid}, d::Ptr{Ptr{Cvoid}}
)::Int32
CMSampleBufferGetImageBuffer(s) =
    @ccall CoreMedia.CMSampleBufferGetImageBuffer(s::Ptr{Cvoid})::Ptr{Cvoid}
CMSampleBufferGetDataBuffer(s) =
    @ccall CoreMedia.CMSampleBufferGetDataBuffer(s::Ptr{Cvoid})::Ptr{Cvoid}
CMSampleBufferGetNumSamples(s) =
    @ccall CoreMedia.CMSampleBufferGetNumSamples(s::Ptr{Cvoid})::Int
CMSampleBufferGetPresentationTimeStamp(s) =
    @ccall CoreMedia.CMSampleBufferGetPresentationTimeStamp(s::Ptr{Cvoid})::CMTime
"Without packet descriptions."
CMAudioSampleBufferCreateReadyWithPacketDescriptions(bb, format, n, time, s) =
    @ccall CoreMedia.CMAudioSampleBufferCreateReadyWithPacketDescriptions(
        C_NULL::Ptr{Cvoid}, bb::Ptr{Cvoid}, format::Ptr{Cvoid}, n::Int, time::CMTime,
        C_NULL::Ptr{Cvoid}, s::Ptr{Ptr{Cvoid}}
    )::Int32
CMBlockBufferGetDataLength(bb) =
    @ccall CoreMedia.CMBlockBufferGetDataLength(bb::Ptr{Cvoid})::Csize_t
CMBlockBufferCopyDataBytes(bb, from, len, to) =
    @ccall CoreMedia.CMBlockBufferCopyDataBytes(
        bb::Ptr{Cvoid}, from::Csize_t, len::Csize_t, to::Ptr{Cvoid}
    )::Int32
CMBlockBufferReplaceDataBytes(from, bb, at, len) =
    @ccall CoreMedia.CMBlockBufferReplaceDataBytes(
        from::Ptr{Cvoid}, bb::Ptr{Cvoid}, at::Csize_t, len::Csize_t
    )::Int32
"Memory of `len` bytes of the default allocator, all of it used."
CMBlockBufferCreateWithMemoryBlock(len, flags, bb) =
    @ccall CoreMedia.CMBlockBufferCreateWithMemoryBlock(
        C_NULL::Ptr{Cvoid}, C_NULL::Ptr{Cvoid}, len::Csize_t, C_NULL::Ptr{Cvoid},
        C_NULL::Ptr{Cvoid}, 0::Csize_t, len::Csize_t,
        flags::UInt32, bb::Ptr{Ptr{Cvoid}}
    )::Int32

# <CoreVideo/CVPixelBuffer.h>: 426, 410, 418, 393, 402, 505, 516, 280; <CVPixelBufferPool.h>: 100; <CVBuffer.h>: 106, 94
CVPixelBufferGetPixelFormatType(pb) =
    @ccall CoreVideo.CVPixelBufferGetPixelFormatType(pb::Ptr{Cvoid})::UInt32
CVPixelBufferGetWidth(pb) = @ccall CoreVideo.CVPixelBufferGetWidth(pb::Ptr{Cvoid})::Csize_t
CVPixelBufferGetHeight(pb) =
    @ccall CoreVideo.CVPixelBufferGetHeight(pb::Ptr{Cvoid})::Csize_t
CVPixelBufferLockBaseAddress(pb, flags) =
    @ccall CoreVideo.CVPixelBufferLockBaseAddress(pb::Ptr{Cvoid}, flags::UInt64)::Int32
CVPixelBufferUnlockBaseAddress(pb, flags) =
    @ccall CoreVideo.CVPixelBufferUnlockBaseAddress(pb::Ptr{Cvoid}, flags::UInt64)::Int32
CVPixelBufferGetBaseAddressOfPlane(pb, plane) =
    @ccall CoreVideo.CVPixelBufferGetBaseAddressOfPlane(
        pb::Ptr{Cvoid}, plane::Csize_t
    )::Ptr{UInt8}
CVPixelBufferGetBytesPerRowOfPlane(pb, plane) =
    @ccall CoreVideo.CVPixelBufferGetBytesPerRowOfPlane(
        pb::Ptr{Cvoid}, plane::Csize_t
    )::Csize_t
CVPixelBufferRelease(pb) = @ccall CoreVideo.CVPixelBufferRelease(pb::Ptr{Cvoid})::Cvoid
CVPixelBufferPoolCreatePixelBuffer(pool, pb) =
    @ccall CoreVideo.CVPixelBufferPoolCreatePixelBuffer(
        C_NULL::Ptr{Cvoid}, pool::Ptr{Cvoid}, pb::Ptr{Ptr{Cvoid}}
    )::Int32
CVBufferGetAttachment(b, key) =
    @ccall CoreVideo.CVBufferGetAttachment(
        b::Ptr{Cvoid}, key::Ptr{Cvoid}, C_NULL::Ptr{UInt32}
    )::Ptr{Cvoid}
CVBufferSetAttachment(b, key, value, mode) = @ccall CoreVideo.CVBufferSetAttachment(
    b::Ptr{Cvoid}, key::Ptr{Cvoid}, value::Ptr{Cvoid}, mode::UInt32
)::Cvoid

# <CoreFoundation/CFBase.h>: 651, 663; <VideoToolbox/VTDecompressionSession.h>: 330; <dispatch/semaphore.h>: 64, 111, 89;
# <dispatch/time.h>: 75; <dispatch/object.h>: 212, 240
CFRelease(o) = @ccall CoreFoundation.CFRelease(o::Ptr{Cvoid})::Cvoid
CFEqual(a, b) = (@ccall CoreFoundation.CFEqual(a::Ptr{Cvoid}, b::Ptr{Cvoid})::UInt8) != 0
VTIsHardwareDecodeSupported(codec) =
    (@ccall VideoToolbox.VTIsHardwareDecodeSupported(codec::UInt32)::UInt8) != 0
dispatch_semaphore_create(n) =
    @ccall libSystem.dispatch_semaphore_create(n::Int)::Ptr{Cvoid}
dispatch_semaphore_signal(s) =
    @ccall libSystem.dispatch_semaphore_signal(s::Ptr{Cvoid})::Int
"dispatch_semaphore_wait(s, DISPATCH_TIME_FOREVER). `gc_safe`: the thread that signals runs Julia code."
wait_semaphore(s) = @ccall gc_safe = true libSystem.dispatch_semaphore_wait(
    s::Ptr{Cvoid}, typemax(UInt64)::UInt64
)::Int
dispatch_retain(o) = @ccall libSystem.dispatch_retain(o::Ptr{Cvoid})::Cvoid
dispatch_release(o) = @ccall libSystem.dispatch_release(o::Ptr{Cvoid})::Cvoid

# ── messages ────────────────────────────────────────────────────────────────────────────────────────────

"`@objc` for a message that decodes, encodes or writes a file: a collection of another thread does not wait for it."
macro objc_wait(R, obj, selector, args...)
    call = Expr(
        :call, Expr(:., :libobjc, QuoteNode(:objc_msgSend)), :($obj::Ptr{Cvoid}),
        :(sel_getUid($selector)::Ptr{Cvoid}), args...
    )
    safe = Expr(:(=), :gc_safe, true)
    return esc(
        Expr(:macrocall, GlobalRef(Base, Symbol("@ccall")), __source__, safe, :($call::$R))
    )
end

objc_retain(o::objc_id)::objc_id = @objc Ptr{Cvoid} o "retain"
objc_release(o::objc_id)::Nothing = @objc Cvoid o "release"
"The text of an NSString as printf() shows it."
function utf8_text(s::objc_id)::String
    p = @objc Ptr{UInt8} s "UTF8String"
    return p == C_NULL ? "(null)" : unsafe_string(p)
end
"`[NSString stringWithUTF8String:s]`: nil for what is no UTF-8"
ns_utf8(s::String)::objc_id =
    @objc Ptr{Cvoid} objc_getClass("NSString") "stringWithUTF8String:" s::Ptr{UInt8}

"C's `@(x)`"
ns_number(x::Bool)::objc_id =
    @objc Ptr{Cvoid} objc_getClass("NSNumber") "numberWithBool:" x::Bool
ns_number(x::Int32)::objc_id =
    @objc Ptr{Cvoid} objc_getClass("NSNumber") "numberWithInt:" x::Int32
ns_number(x::UInt32)::objc_id =
    @objc Ptr{Cvoid} objc_getClass("NSNumber") "numberWithUnsignedInt:" x::UInt32
ns_number(x::Int64)::objc_id =
    @objc Ptr{Cvoid} objc_getClass("NSNumber") "numberWithLong:" x::Clong
ns_number(x::Float64)::objc_id =
    @objc Ptr{Cvoid} objc_getClass("NSNumber") "numberWithDouble:" x::Float64
"C's `@{ key: object, ... }`"
function ns_dictionary(pairs::Pair{objc_id, objc_id}...)::objc_id
    keys_, objects = objc_id[first(p) for p in pairs], objc_id[last(p) for p in pairs]
    return @objc(
        Ptr{Cvoid}, objc_getClass("NSDictionary"), "dictionaryWithObjects:forKeys:count:",
        objects::Ptr{Ptr{Cvoid}}, keys_::Ptr{Ptr{Cvoid}}, length(pairs)::UInt
    )
end
"The elements of an NSArray; none for nil."
ns_count(a::objc_id)::Int = @objc UInt a "count"
ns_at(a::objc_id, i::Int)::objc_id = @objc Ptr{Cvoid} a "objectAtIndexedSubscript:" i::UInt

ns_status(o::objc_id)::Int = @objc Int o "status"
ns_error_of(o::objc_id)::objc_id = @objc Ptr{Cvoid} o "error"
"""
`asset.duration`.  A struct of 24 bytes: on an Intel Mac such an answer comes through objc_msgSend_stret(), on an ARM one there is
no such function (message.h:123).
"""
function asset_duration(asset::objc_id)::CMTime
    @static if Sys.ARCH === :x86_64
        return @ccall libobjc.objc_msgSend_stret(
            asset::Ptr{Cvoid}, sel_getUid("duration")::Ptr{Cvoid}
        )::CMTime
    else
        return @objc CMTime asset "duration"
    end
end
asset_tracks(asset::objc_id, type::objc_id)::objc_id =
    @objc Ptr{Cvoid} asset "tracksWithMediaType:" type::Ptr{Cvoid}
format_descriptions(track::objc_id)::objc_id = @objc Ptr{Cvoid} track "formatDescriptions"
next_sample(output::objc_id)::Ptr{Cvoid} =
    @objc_wait Ptr{Cvoid} output "copyNextSampleBuffer"
input_ready(input::objc_id)::Bool = @objc Bool input "isReadyForMoreMediaData"
append_frame(adaptor::objc_id, pb::Ptr{Cvoid}, time::CMTime)::Bool =
    @objc_wait Bool adaptor "appendPixelBuffer:withPresentationTime:" pb::Ptr{Cvoid} time::CMTime
append_samples(input::objc_id, s::Ptr{Cvoid})::Bool =
    @objc_wait Bool input "appendSampleBuffer:" s::Ptr{Cvoid}
mark_finished(input::objc_id)::Nothing = @objc Cvoid input "markAsFinished"
end_session(writer::objc_id, time::CMTime)::Nothing =
    @objc Cvoid writer "endSessionAtSourceTime:" time::CMTime
cancel_writing(writer::objc_id)::Nothing = @objc Cvoid writer "cancelWriting"

# ── errors and names ────────────────────────────────────────────────────────────────────────────────────

"C's `errmsg`, a buffer of VB_ERRLEN characters: snprintf() cuts what does not fit."
function set_errmsg(errmsg::Ref{String}, s::String)::Nothing
    errmsg[] = ncodeunits(s) < VB_ERRLEN ? s : String(codeunits(s)[1:(VB_ERRLEN - 1)])
    return nothing
end

# PORT: vid_avf.m vb_error
vb_error(errmsg::Ref{String}, msg::String)::Nothing = set_errmsg(errmsg, msg)

# PORT: vid_avf.m ns_error
function ns_error(errmsg::Ref{String}, what::String, error::objc_id)::Nothing
    if error == C_NULL
        set_errmsg(errmsg, what * ": unknown error")
    else
        reason = @objc Ptr{Cvoid} error "localizedFailureReason"
        description = @objc Ptr{Cvoid} error "localizedDescription"

        if reason != C_NULL
            set_errmsg(
                errmsg,
                string(what, ": ", utf8_text(description), " (", utf8_text(reason), ")")
            )
        else
            set_errmsg(errmsg, string(what, ": ", utf8_text(description)))
        end
    end
    return nothing
end

# PORT: vid_avf.m source_url
function source_url(source::String)::objc_id
    s = ns_utf8(source)

    s == C_NULL && return C_NULL
    occursin("://", source) &&
        return @objc Ptr{Cvoid} objc_getClass("NSURL") "URLWithString:" s::Ptr{Cvoid}

    return @objc Ptr{Cvoid} objc_getClass("NSURL") "fileURLWithPath:" s::Ptr{Cvoid}
end

# PORT: vid_avf.m FOURCC
"A FourCC as a 32-bit value"
FOURCC(s::String)::UInt32 =
    foldl((n, c) -> n << 8 | UInt32(c), codeunits(s); init=UInt32(0))

const kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange = FOURCC("420v")  # CVPixelBuffer.h:77
const kCVPixelFormatType_420YpCbCr8BiPlanarFullRange = FOURCC("420f")  # CVPixelBuffer.h:78
const kAudioFormatLinearPCM = FOURCC("lpcm")  # CoreAudioBaseTypes.h:369
const kAudioFormatMPEG4AAC = FOURCC("aac ")  # CoreAudioBaseTypes.h:373
const kAudioFormatMPEG4AAC_HE = FOURCC("aach")  # CoreAudioBaseTypes.h:391
const kAudioFormatMPEG4AAC_HE_V2 = FOURCC("aacp")  # CoreAudioBaseTypes.h:396
const kAudioFormatMPEGLayer3 = FOURCC(".mp3")  # CoreAudioBaseTypes.h:386
const kAudioFormatAppleLossless = FOURCC("alac")  # CoreAudioBaseTypes.h:390
const kAudioFormatAC3 = FOURCC("ac-3")  # CoreAudioBaseTypes.h:370
const kAudioFormatOpus = FOURCC("opus")  # CoreAudioBaseTypes.h:408

# ── CODECS ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_avf.m video_codec_name
function video_codec_name(fcc::UInt32)::String
    if fcc == FOURCC("avc1") || fcc == FOURCC("avc3")
        return "h264"
    elseif fcc == FOURCC("hvc1") || fcc == FOURCC("hev1")
        return "hevc"
    elseif fcc == FOURCC("av01")
        return "av1"
    elseif fcc == FOURCC("vp09")
        return "vp9"
    elseif fcc == FOURCC("mp4v")
        return "mpeg4"
    elseif fcc == FOURCC("jpeg")
        return "mjpeg"
    end
    if fcc >> 16 == FOURCC("ap4x") >> 16 ||        # ap4h, ap4x
        fcc >> 8 == FOURCC("apcn") >> 8        # apcn, apch, ...
        return "prores"
    end

    return "unknown"
end

# PORT: vid_avf.m audio_codec_name
function audio_codec_name(fcc::UInt32)::String
    if fcc == kAudioFormatMPEG4AAC || fcc == kAudioFormatMPEG4AAC_HE ||
        fcc == kAudioFormatMPEG4AAC_HE_V2
        return "aac"
    elseif fcc == kAudioFormatMPEGLayer3
        return "mp3"
    elseif fcc == kAudioFormatAppleLossless
        return "alac"
    elseif fcc == kAudioFormatAC3
        return "ac3"
    elseif fcc == kAudioFormatOpus
        return "opus"
    elseif fcc == kAudioFormatLinearPCM
        return "pcm"
    end

    return "unknown"
end

# PORT: vid_avf.m track_fourcc
function track_fourcc(track::objc_id)::UInt32
    descs = format_descriptions(track)

    if ns_count(descs) > 0
        return CMFormatDescriptionGetMediaSubType(ns_at(descs, 0))
    end

    return 0
end

# ── READING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_avf.m vb_reader as avf_reader
mutable struct avf_reader <: vb_reader
    asset::objc_id                     # AVURLAsset
    vtrack::objc_id                    # AVAssetTrack
    atrack::objc_id                    # nil: no audio
    reader::objc_id                    # AVAssetReader; nil: seeked beyond the end
    vout::objc_id                      # AVAssetReaderTrackOutput
    aout::objc_id
    pixel_format::UInt32               # NV12, video or full range
    width::Int                         # size of the frames
    height::Int
    channels::Int                      # audio channels we ask for
    rate::Int                          # audio sample rate
    vpending::Ptr{Cvoid}               # next video sample, a CMSampleBufferRef
    apending::Ptr{Cvoid}               # next audio sample
    video_done::Bool
    audio_done::Bool
    samples::Vector{Float32}           # audio of the last read; C's `asize` is its size
end
function avf_reader()
    return avf_reader(
        C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, C_NULL, 0, 0, 0, 0, 0, C_NULL, C_NULL,
        false, false, Float32[]
    )
end

# PORT: vid_avf.m release_pending
function release_pending(r::avf_reader)::Nothing
    if r.vpending != C_NULL
        CFRelease(r.vpending)
        r.vpending = C_NULL
    end
    if r.apending != C_NULL
        CFRelease(r.apending)
        r.apending = C_NULL
    end
    return nothing
end

# PORT: vid_avf.m stop_reader
function stop_reader(r::avf_reader)::Nothing
    release_pending(r)
    if r.reader != C_NULL
        if ns_status(r.reader) == AVAssetReaderStatusReading
            @objc Cvoid r.reader "cancelReading"
        end
        objc_release(r.reader)
        objc_release(r.vout)
        objc_release(r.aout)
        r.reader = C_NULL
        r.vout = C_NULL
        r.aout = C_NULL
    end
    return nothing
end

"`[[AVAssetReaderTrackOutput alloc] initWithTrack:track outputSettings:settings]` that does not copy its samples."
function track_output(track::objc_id, settings::objc_id)::objc_id
    av_class("AVAssetReaderTrackOutput")
    out = @objc(
        Ptr{Cvoid}, objc_alloc("AVAssetReaderTrackOutput"), "initWithTrack:outputSettings:",
        track::Ptr{Cvoid},
        settings::Ptr{Cvoid}
    )
    @objc Cvoid out "setAlwaysCopiesSampleData:" false::Bool
    return out
end

"The settings of the audio output of start_reader()."
function audio_output_settings(rate::Int, channels::Int)::objc_id
    settings = @objc(
        Ptr{Cvoid}, objc_getClass("NSMutableDictionary"), "dictionaryWithDictionary:",
        ns_dictionary(
            AVFormatIDKey() => ns_number(kAudioFormatLinearPCM),
            AVLinearPCMBitDepthKey() => ns_number(Int32(32)),
            AVLinearPCMIsFloatKey() => ns_number(true),
            AVLinearPCMIsBigEndianKey() => ns_number(false),
            AVLinearPCMIsNonInterleaved() => ns_number(false),
            AVSampleRateKey() => ns_number(rate % Int32),
            AVNumberOfChannelsKey() => ns_number(channels % Int32)
        )::Ptr{Cvoid}
    )

    if channels == 2                   # also downmixes surround sound
        layout = Ref{AudioChannelLayout}((
            kAudioChannelLayoutTag_Stereo, 0, 0, 0, 0, 0, 0, 0
        ))
        data = @objc(
            Ptr{Cvoid}, objc_getClass("NSData"), "dataWithBytes:length:",
            layout::Ptr{Cvoid},
            sizeof(AudioChannelLayout)::UInt
        )
        @objc Cvoid settings "setObject:forKeyedSubscript:" data::Ptr{Cvoid} AVChannelLayoutKey()::Ptr{
            Cvoid
        }
    end
    return settings
end

"The outputs of start_reader() and its start.  False where C goes to `error`."
function start_outputs(r::avf_reader, errmsg::Ref{String})::Bool
    r.vout = track_output(
        r.vtrack,
        ns_dictionary(kCVPixelBufferPixelFormatTypeKey() => ns_number(r.pixel_format))
    )
    if !(@objc Bool r.reader "canAddOutput:" r.vout::Ptr{Cvoid})
        vb_error(errmsg, "cannot decode the video")
        return false
    end
    @objc Cvoid r.reader "addOutput:" r.vout::Ptr{Cvoid}

    if r.atrack != C_NULL
        r.aout = track_output(r.atrack, audio_output_settings(r.rate, r.channels))
        if !(@objc Bool r.reader "canAddOutput:" r.aout::Ptr{Cvoid})
            vb_error(errmsg, "cannot decode the audio")
            return false
        end
        @objc Cvoid r.reader "addOutput:" r.aout::Ptr{Cvoid}
    end

    if !(@objc_wait Bool r.reader "startReading")
        ns_error(errmsg, "reader", ns_error_of(r.reader))
        return false
    end
    return true
end

# PORT: vid_avf.m start_reader
"""
Create a reader that starts at `t` seconds.  An AVAssetReader cannot seek, so seeking creates a new one.
"""
function start_reader(r::avf_reader, t::Float64, errmsg::Ref{String})::Bool
    error = Ref{objc_id}(C_NULL)
    duration = asset_duration(r.asset)
    start = CMTimeMakeWithSeconds(t > 0 ? t : 0.0, 90000)

    stop_reader(r)
    if t > 0 && CMTIME_IS_NUMERIC(duration) && CMTimeCompare(start, duration) >= 0
        r.video_done = r.audio_done = true     # nothing left
        return true
    end

    av_class("AVAssetReader")
    r.reader = @objc(
        Ptr{Cvoid}, objc_alloc("AVAssetReader"), "initWithAsset:error:",
        r.asset::Ptr{Cvoid}, error::Ptr{Ptr{Cvoid}}
    )
    if r.reader == C_NULL
        ns_error(errmsg, "reader", error[])
        return false
    end
    if t > 0
        range = CMTimeRangeMake(start, kCMTimePositiveInfinity())
        @objc Cvoid r.reader "setTimeRange:" range::CMTimeRange
    end

    if !start_outputs(r, errmsg)
        stop_reader(r)
        return false
    end
    r.video_done = false
    r.audio_done = r.atrack == C_NULL

    return true
end

"The asset of vb_open_reader() and its video track.  False where C goes to `error`."
function open_asset(r::avf_reader, source::String, errmsg::Ref{String})::Bool
    url = source_url(source)

    if url == C_NULL
        set_errmsg(errmsg, source * ": invalid name")
        return false
    end

    av_class("AVURLAsset")
    r.asset = @objc(
        Ptr{Cvoid}, objc_alloc("AVURLAsset"), "initWithURL:options:", url::Ptr{Cvoid},
        ns_dictionary(
            AVURLAssetPreferPreciseDurationAndTimingKey() => ns_number(true)
        )::Ptr{Cvoid}
    )
    vtracks = asset_tracks(r.asset, AVMediaTypeVideo())
    if ns_count(vtracks) == 0
        error = Ref{objc_id}(C_NULL)
        status_ = @objc Int r.asset "statusOfValueForKey:error:" nsstring(
            "tracks"
        )::Ptr{Cvoid} error::Ptr{Ptr{Cvoid}}

        if status_ == AVKeyValueStatusFailed
            ns_error(errmsg, source, error[])
        elseif !(@objc Bool r.asset "isReadable")
            set_errmsg(errmsg, source * ": cannot read")
        else
            vb_error(errmsg, "no video stream")
        end
        return false
    end
    r.vtrack = objc_retain(ns_at(vtracks, 0))
    return true
end

"The audio track of vb_open_reader(), if there is one."
function open_audio_track(r::avf_reader, info::vb_info)::Nothing
    atracks = asset_tracks(r.asset, AVMediaTypeAudio())
    atrack = ns_count(atracks) > 0 ? ns_at(atracks, 0) : objc_id(C_NULL)
    adescs = format_descriptions(atrack)
    ns_count(adescs) > 0 || return nothing
    p = CMAudioFormatDescriptionGetStreamBasicDescription(ns_at(adescs, 0))
    p == C_NULL && return nothing
    asbd = unsafe_load(p)

    if asbd.mSampleRate > 0 && asbd.mChannelsPerFrame > 0
        r.atrack = objc_retain(atrack)
        r.rate = unsafe_trunc(Int32, asbd.mSampleRate)
        r.channels = asbd.mChannelsPerFrame > 2 ? 2 : Int(asbd.mChannelsPerFrame)
        info.audio_rate = r.rate
        info.audio_channels = r.channels
        info.audio_codec = audio_codec_name(asbd.mFormatID)
    end                                # else play without sound
    return nothing
end

# PORT: vid_avf.m vb_open_reader
function vb_open_reader(
    src::vb_source, audio::Bool, info::vb_info, errmsg::Ref{String}
)::Union{Nothing, vb_reader}
    source = src.url

    if source === nothing
        vb_error(errmsg, "reading video from a stream is not supported")
        return nothing
    end

    return autoreleasepool() do
        r = avf_reader()

        if !open_asset(r, source, errmsg)
            vb_close_reader(r)
            return nothing
        end

        info.frame_rate = info.duration = 0.0          # C clears `info`
        info.audio_rate = info.audio_channels = 0
        info.audio_codec = nothing
        info.live = false
        size = @objc CGSize r.vtrack "naturalSize"
        r.width = info.width = unsafe_trunc(Int32, size.width) & ~1
        r.height = info.height = unsafe_trunc(Int32, size.height) & ~1
        info.frame_rate = @objc Float32 r.vtrack "nominalFrameRate"
        duration = asset_duration(r.asset)
        if CMTIME_IS_NUMERIC(duration)
            info.duration = CMTimeGetSeconds(duration)
        end
        info.codec = video_codec_name(track_fourcc(r.vtrack))

        r.pixel_format = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        descs = format_descriptions(r.vtrack)
        if ns_count(descs) > 0
            full = CMFormatDescriptionGetExtension(
                ns_at(descs, 0), kCMFormatDescriptionExtension_FullRangeVideo()
            )
            if full != C_NULL && CFEqual(full, kCFBooleanTrue())
                r.pixel_format = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
            end
        end

        audio && open_audio_track(r, info)

        if !start_reader(r, 0.0, errmsg)
            vb_close_reader(r)
            return nothing
        end

        return r
    end
end

# PORT: vid_avf.m vb_close_reader
function vb_close_reader(r::avf_reader)::Nothing
    autoreleasepool() do
        stop_reader(r)
        objc_release(r.vtrack)
        objc_release(r.atrack)
        objc_release(r.asset)
        r.vtrack = r.atrack = r.asset = C_NULL
        empty!(r.samples)
    end
    return nothing
end

# PORT: vid_avf.m frame_colorspace as frame_colorspace_vid_avf
"The colorspace of a frame from its attachments.  Without, BT.709 is used for HD and BT.601 for SD."
function frame_colorspace_vid_avf(pb::Ptr{Cvoid}, height::Int)::SDL_Colorspace
    matrix = CVBufferGetAttachment(pb, kCVImageBufferYCbCrMatrixKey())
    full =
        CVPixelBufferGetPixelFormatType(pb) ==
        kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
    hd = height >= 720

    if matrix != C_NULL
        if CFEqual(matrix, kCVImageBufferYCbCrMatrix_ITU_R_709_2())
            hd = true
        elseif CFEqual(matrix, kCVImageBufferYCbCrMatrix_ITU_R_601_4()) ||
            CFEqual(matrix, kCVImageBufferYCbCrMatrix_SMPTE_240M_1995())
            hd = false
        elseif CFEqual(matrix, kCVImageBufferYCbCrMatrix_ITU_R_2020())
            return full ? SDL_COLORSPACE_BT2020_FULL : SDL_COLORSPACE_BT2020_LIMITED
        end
    end
    if hd
        return full ? SDL_COLORSPACE_BT709_FULL : SDL_COLORSPACE_BT709_LIMITED
    end

    return full ? SDL_COLORSPACE_JPEG : SDL_COLORSPACE_BT601_LIMITED
end

# PORT: vid_avf.m sample_to_surface
"Copy the two planes of an NV12 pixel buffer into *sp"
function sample_to_surface(
    r::avf_reader, sample::Ptr{Cvoid}, sp::Ref{Ptr{SDL_Surface}}, errmsg::Ref{String}
)::Bool
    pb = CMSampleBufferGetImageBuffer(sample)
    fmt = CVPixelBufferGetPixelFormatType(pb)

    if fmt != kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange &&
        fmt != kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        vb_error(errmsg, "decoder did not produce NV12")
        return false
    end

    bw = Int(CVPixelBufferGetWidth(pb)) & ~1
    bh = Int(CVPixelBufferGetHeight(pb)) & ~1
    w = bw < r.width ? bw : r.width
    h = bh < r.height ? bh : r.height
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
    if CVPixelBufferLockBaseAddress(pb, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess
        vb_error(errmsg, "cannot access the frame")
        return false
    end

    y = CVPixelBufferGetBaseAddressOfPlane(pb, 0)
    uv = CVPixelBufferGetBaseAddressOfPlane(pb, 1)
    ypitch = CVPixelBufferGetBytesPerRowOfPlane(pb, 0)
    uvpitch = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
    surface = unsafe_load(s)
    out, pitch = Ptr{UInt8}(surface.pixels), Int(surface.pitch)

    for i in 0:(h - 1)
        unsafe_copyto!(out + i * pitch, y + i * ypitch, w)
    end
    out += pitch * h
    for i in 0:(div(h, 2) - 1)
        unsafe_copyto!(out + i * pitch, uv + i * uvpitch, w)
    end
    CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly)
    SDL_SetSurfaceColorspace(s, frame_colorspace_vid_avf(pb, h))

    return true
end

# PORT: vid_avf.m sample_to_samples
function sample_to_samples(
    r::avf_reader, sample::Ptr{Cvoid}, out::vb_samples, errmsg::Ref{String}
)::Bool
    bb = CMSampleBufferGetDataBuffer(sample)
    len = bb != C_NULL ? Int(CMBlockBufferGetDataLength(bb)) : 0

    if len > sizeof(r.samples)
        resize!(r.samples, cld(len, sizeof(Float32)))
    end
    if len > 0 && CMBlockBufferCopyDataBytes(bb, 0, len, r.samples) != kCMBlockBufferNoErr
        vb_error(errmsg, "cannot access the audio")
        return false
    end
    out.data = r.samples
    out.frames = div(len, sizeof(Float32) * r.channels)

    return true
end

# ORIGINAL: the condition of the second branch of `fill_pending`, a function of its own: the formatter cannot read an `if` after `elseif`.
"Whether the sample `s` holds data: a picture, or at least one audio sample."
_sample_holds(s::Ptr{Cvoid}, video::Bool)::Bool =
    video ? CMSampleBufferGetImageBuffer(s) != C_NULL : CMSampleBufferGetNumSamples(s) > 0

# PORT: vid_avf.m fill_pending
"""
Make sure there is a pending sample for an output that is not done; `pending` and `done` are the fields of `r` for it.  Samples
without data, such as markers, are skipped.
"""
function fill_pending(
    r::avf_reader, output::objc_id, pending::Symbol, done::Symbol, video::Bool,
    errmsg::Ref{String}
)::Bool
    while !(getfield(r, done)::Bool) && getfield(r, pending)::Ptr{Cvoid} == C_NULL
        s = next_sample(output)

        if s == C_NULL
            if ns_status(r.reader) == AVAssetReaderStatusFailed
                ns_error(errmsg, "decode", ns_error_of(r.reader))
                return false
            end
            setfield!(r, done, true)
        elseif _sample_holds(s, video)
            setfield!(r, pending, s)
        else
            CFRelease(s)
        end
    end

    return true
end

# PORT: vid_avf.m sample_time
function sample_time(s::Ptr{Cvoid})::Float64
    t = CMSampleBufferGetPresentationTimeStamp(s)

    return CMTIME_IS_NUMERIC(t) ? CMTimeGetSeconds(t) : 0.0
end

"vb_read() inside its autorelease pool."
function read_sample(
    r::avf_reader, frame::Ref{Ptr{SDL_Surface}}, samples::vb_samples, pts::Ref{Float64},
    errmsg::Ref{String}
)::vb_status
    if !fill_pending(r, r.vout, :vpending, :video_done, true, errmsg) ||
        !fill_pending(r, r.aout, :apending, :audio_done, false, errmsg)
        return VB_ERROR
    end

    # the earliest of the two
    if r.vpending != C_NULL && r.apending != C_NULL
        video = sample_time(r.vpending) <= sample_time(r.apending)
    elseif r.vpending != C_NULL
        video = true
    elseif r.apending != C_NULL
        video = false
    else
        return VB_EOF
    end

    s = video ? r.vpending : r.apending

    pts[] = sample_time(s)
    if video
        ok = sample_to_surface(r, s, frame, errmsg)
        r.vpending = C_NULL
    else
        ok = sample_to_samples(r, s, samples, errmsg)
        r.apending = C_NULL
    end
    CFRelease(s)

    return ok ? (video ? VB_FRAME : VB_AUDIO) : VB_ERROR
end

# PORT: vid_avf.m vb_read
function vb_read(
    r::avf_reader, frame::Ref{Ptr{SDL_Surface}}, samples::vb_samples, pts::Ref{Float64},
    errmsg::Ref{String}
)::vb_status
    return autoreleasepool(() -> read_sample(r, frame, samples, pts, errmsg))
end

# PORT: vid_avf.m vb_seek
vb_seek(r::avf_reader, t::Float64, errmsg::Ref{String})::Bool =
    autoreleasepool(() -> start_reader(r, t, errmsg))

# ── WRITING ─────────────────────────────────────────────────────────────────────────────────────────────

# AVAssetWriter interleaves the tracks, so an input may refuse data until the other input got enough.  As we are called
# synchronously from a single thread, we cannot wait for that.  Therefore we keep a queue for each input and only wait if the writer
# has data for both inputs, or if a queue gets too long.

# PORT: vid_avf.m VQUEUE_SIZE
const VQUEUE_SIZE = 48                 # frames
# PORT: vid_avf.m AQUEUE_SIZE
const AQUEUE_SIZE = 256                # audio buffers
# PORT: vid_avf.m VQUEUE_SOFT
const VQUEUE_SOFT = 4                  # wait if the writer has all
# PORT: vid_avf.m AQUEUE_SOFT
const AQUEUE_SOFT = 16
# PORT: vid_avf.m WAIT_TIMEOUT
const WAIT_TIMEOUT = 20000             # ms without progress

# PORT: vid_avf.m vframe
struct vframe
    pb::Ptr{Cvoid}                     # CVPixelBufferRef
    time::CMTime
end

# PORT: vid_avf.m vb_writer as avf_writer
mutable struct avf_writer <: vb_writer
    writer::objc_id                    # AVAssetWriter
    vinput::objc_id                    # AVAssetWriterInput
    ainput::objc_id                    # nil: no audio
    adaptor::objc_id                   # AVAssetWriterInputPixelBufferAdaptor
    const afmt::Base.RefValue{Ptr{Cvoid}}      # CMAudioFormatDescriptionRef of the samples we get
    writing::Bool                      # startWriting succeeded
    width::Int
    height::Int
    hd::Bool                           # BT.709 rather than BT.601
    timescale::Int32                   # of the video
    frame_duration::CMTime
    last_time::CMTime                  # of the last frame
    channels::Int
    rate::Int
    asamples::Int64                    # samples written
    vqueue::Vector{vframe}             # VQUEUE_SIZE
    vhead::Int
    vcount::Int
    aqueue::Vector{Ptr{Cvoid}}         # AQUEUE_SIZE
    ahead::Int
    acount::Int
end
function avf_writer()
    never = CMTime(0, 0, 0, 0)
    return avf_writer(
        C_NULL, C_NULL, C_NULL, C_NULL, Ref{Ptr{Cvoid}}(C_NULL), false, 0, 0, false, 0,
        never, never, 0, 0, 0,
        fill(vframe(C_NULL, never), VQUEUE_SIZE), 0, 0,
        fill(Ptr{Cvoid}(C_NULL), AQUEUE_SIZE), 0, 0
    )
end

# PORT: vid_avf.m drain
"Write what the inputs accept.  Sets *progress if it wrote something"
function drain(w::avf_writer, progress::Ref{Bool}, errmsg::Ref{String})::Bool
    while w.vcount > 0 && input_ready(w.vinput)
        f = w.vqueue[w.vhead + 1]
        ok = append_frame(w.adaptor, f.pb, f.time)

        CVPixelBufferRelease(f.pb)
        w.vhead = (w.vhead + 1) % VQUEUE_SIZE
        w.vcount -= 1
        if !ok
            ns_error(errmsg, "encode", ns_error_of(w.writer))
            return false
        end
        progress[] = true
    end
    while w.acount > 0 && input_ready(w.ainput)
        s = w.aqueue[w.ahead + 1]
        ok = append_samples(w.ainput, s)

        CFRelease(s)
        w.ahead = (w.ahead + 1) % AQUEUE_SIZE
        w.acount -= 1
        if !ok
            ns_error(errmsg, "encode audio", ns_error_of(w.writer))
            return false
        end
        progress[] = true
    end
    if ns_status(w.writer) == AVAssetWriterStatusFailed
        ns_error(errmsg, "encode", ns_error_of(w.writer))
        return false
    end

    return true
end

# PORT: vid_avf.m must_wait
function must_wait(w::avf_writer)::Bool
    if w.vcount >= VQUEUE_SIZE || w.acount >= AQUEUE_SIZE
        return true                    # no room
    end
    if w.ainput == C_NULL
        return w.vcount > VQUEUE_SOFT
    end

    return (w.vcount > VQUEUE_SOFT && w.acount > 0) ||
           (w.acount > AQUEUE_SOFT && w.vcount > 0)
end

# PORT: vid_avf.m flush_queues
"Write what we can and wait while the writer is busy"
function flush_queues(w::avf_writer, errmsg::Ref{String})::Bool
    last = SDL_GetTicks()

    while true
        progress = Ref(false)

        drain(w, progress, errmsg) || return false
        must_wait(w) || return true
        if progress[]
            last = SDL_GetTicks()
        elseif SDL_GetTicks() - last > WAIT_TIMEOUT
            vb_error(errmsg, "encode: the encoder does not accept data")
            return false
        end
        SDL_Delay(1)
    end
end

# PORT: vid_avf.m free_queues
function free_queues(w::avf_writer)::Nothing
    while w.vcount > 0
        CVPixelBufferRelease(w.vqueue[w.vhead + 1].pb)
        w.vhead = (w.vhead + 1) % VQUEUE_SIZE
        w.vcount -= 1
    end
    while w.acount > 0
        CFRelease(w.aqueue[w.ahead + 1])
        w.ahead = (w.ahead + 1) % AQUEUE_SIZE
        w.acount -= 1
    end
    return nothing
end

# PORT: vid_avf.m aac_rate
"The rate the AAC encoder supports that is closest to `rate`"
aac_rate(rate::Int)::Int = rate <= 44100 ? 44100 : 48000

# PORT: vid_avf.m file_type
"0, C's nil, for another extension than .mp4 and .mov."
function file_type(file::String)::objc_id
    dot = findlast('.', file)

    if dot !== nothing
        ext = lowercase(file[dot:end])

        ext == ".mp4" && return AVFileTypeMPEG4()
        ext == ".mov" && return AVFileTypeQuickTimeMovie()
    end

    return C_NULL
end

"`[[AVAssetWriterInput alloc] initWithMediaType:type outputSettings:settings]`, not in real time."
function writer_input(type::objc_id, settings::objc_id)::objc_id
    input = @objc(
        Ptr{Cvoid}, objc_alloc("AVAssetWriterInput"), "initWithMediaType:outputSettings:",
        type::Ptr{Cvoid},
        settings::Ptr{Cvoid}
    )
    @objc Cvoid input "setExpectsMediaDataInRealTime:" false::Bool
    return input
end

"The settings of the video input of vb_open_writer()."
function video_input_settings(
    w::avf_writer, codec::objc_id, fps::Float64, bitrate::Int
)::objc_id
    colour = if w.hd
        ns_dictionary(
            AVVideoColorPrimariesKey() => AVVideoColorPrimaries_ITU_R_709_2(),
            AVVideoTransferFunctionKey() => AVVideoTransferFunction_ITU_R_709_2(),
            AVVideoYCbCrMatrixKey() => AVVideoYCbCrMatrix_ITU_R_709_2()
        )
    else
        ns_dictionary(
            AVVideoColorPrimariesKey() => AVVideoColorPrimaries_SMPTE_C(),
            AVVideoTransferFunctionKey() => AVVideoTransferFunction_ITU_R_709_2(),
            AVVideoYCbCrMatrixKey() => AVVideoYCbCrMatrix_ITU_R_601_4()
        )
    end
    return ns_dictionary(
        AVVideoCodecKey() => codec,
        AVVideoWidthKey() => ns_number(w.width % Int32),
        AVVideoHeightKey() => ns_number(w.height % Int32),
        AVVideoColorPropertiesKey() => colour,
        AVVideoCompressionPropertiesKey() => ns_dictionary(
            AVVideoAverageBitRateKey() => ns_number(bitrate),
            AVVideoExpectedSourceFrameRateKey() => ns_number(fps),
            AVVideoMaxKeyFrameIntervalKey() =>
                ns_number(unsafe_trunc(Int32, fps * 2 + 0.5))
        )
    )
end

"The audio input of vb_open_writer().  False where C goes to `error`."
function add_audio_input(w::avf_writer, spec::vb_wspec, errmsg::Ref{String})::Bool
    w.rate = aac_rate(spec.audio_rate)
    w.channels = if spec.audio_channels > 2
        2
    elseif spec.audio_channels < 1
        1
    else
        spec.audio_channels
    end

    asettings = ns_dictionary(
        AVFormatIDKey() => ns_number(kAudioFormatMPEG4AAC),
        AVSampleRateKey() => ns_number(w.rate % Int32),
        AVNumberOfChannelsKey() => ns_number(w.channels % Int32),
        AVEncoderBitRateKey() => ns_number((96000 * w.channels) % Int32)
    )
    w.ainput = writer_input(AVMediaTypeAudio(), asettings)
    if !(@objc Bool w.writer "canAddInput:" w.ainput::Ptr{Cvoid})
        vb_error(errmsg, "audio encoder: cannot add the audio")
        return false
    end
    @objc Cvoid w.writer "addInput:" w.ainput::Ptr{Cvoid}

    bytes = sizeof(Float32) * w.channels
    asbd = Ref(
        AudioStreamBasicDescription(
            w.rate, kAudioFormatLinearPCM,
            kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked, bytes, 1, bytes, w.channels,
            32, 0
        )
    )
    rc = CMAudioFormatDescriptionCreate(asbd, w.afmt)
    if rc != 0
        set_errmsg(errmsg, "audio format: error $rc")
        return false
    end

    spec.audio_rate = w.rate
    spec.audio_channels = w.channels
    spec.audio_codec = "aac"
    return true
end

"vb_open_writer() once there is a writer.  False where C goes to `error`."
function open_target(w::avf_writer, file::String, spec::vb_wspec, errmsg::Ref{String})::Bool
    type = file_type(file)
    path = ns_utf8(file)
    error = Ref{objc_id}(C_NULL)
    hevc = false

    if type == C_NULL
        set_errmsg(errmsg, file * ": unsupported file type (use .mp4 or .mov)")
        return false
    end
    if spec.codec !== nothing
        if spec.codec == "hevc" || spec.codec == "h265"
            hevc = true
        elseif spec.codec != "h264"
            set_errmsg(errmsg, "No encoder for $(spec.codec)")
            return false
        end
    end

    fps = spec.frame_rate > 0 ? spec.frame_rate : 30.0
    bpp = spec.quality >= 0 ? 0.03 + spec.quality * 0.0027 : 0.12
    bitrate = unsafe_trunc(Int, spec.width * spec.height * fps * bpp)

    w.width = spec.width
    w.height = spec.height
    w.hd = w.height >= 720
    w.timescale = 90000
    w.frame_duration = CMTimeMakeWithSeconds(1.0 / fps, w.timescale)
    w.last_time = kCMTimeInvalid()

    url = @objc Ptr{Cvoid} objc_getClass("NSURL") "fileURLWithPath:" path::Ptr{Cvoid}
    dir = Ref(false)                   # AVAssetWriter does not overwrite
    manager = @objc Ptr{Cvoid} objc_getClass("NSFileManager") "defaultManager"
    if (@objc Bool manager "fileExistsAtPath:isDirectory:" path::Ptr{Cvoid} dir::Ptr{
        Bool
    }) && !dir[]
        @objc Bool manager "removeItemAtURL:error:" url::Ptr{Cvoid} C_NULL::Ptr{Ptr{Cvoid}}
    end

    av_class("AVAssetWriter")
    w.writer = @objc(
        Ptr{Cvoid}, objc_alloc("AVAssetWriter"), "initWithURL:fileType:error:",
        url::Ptr{Cvoid}, type::Ptr{Cvoid},
        error::Ptr{Ptr{Cvoid}}
    )
    if w.writer == C_NULL
        ns_error(errmsg, file, error[])
        return false
    end

    codec = hevc ? AVVideoCodecTypeHEVC() : AVVideoCodecTypeH264()
    w.vinput = writer_input(
        AVMediaTypeVideo(), video_input_settings(w, codec, fps, bitrate)
    )
    if !(@objc Bool w.writer "canAddInput:" w.vinput::Ptr{Cvoid})
        vb_error(errmsg, "video encoder: cannot add the video")
        return false
    end
    @objc Cvoid w.writer "addInput:" w.vinput::Ptr{Cvoid}

    pbattrs = ns_dictionary(
        kCVPixelBufferPixelFormatTypeKey() =>
            ns_number(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange),
        kCVPixelBufferWidthKey() => ns_number(w.width % Int32),
        kCVPixelBufferHeightKey() => ns_number(w.height % Int32),
        kCVPixelBufferIOSurfacePropertiesKey() => ns_dictionary()
    )
    w.adaptor = @objc(
        Ptr{Cvoid}, objc_alloc("AVAssetWriterInputPixelBufferAdaptor"),
        "initWithAssetWriterInput:sourcePixelBufferAttributes:", w.vinput::Ptr{Cvoid},
        pbattrs::Ptr{Cvoid}
    )

    if spec.audio_rate > 0
        add_audio_input(w, spec, errmsg) || return false
    end

    if !(@objc_wait Bool w.writer "startWriting")
        ns_error(errmsg, file, ns_error_of(w.writer))
        return false
    end
    zero_ = kCMTimeZero()
    @objc Cvoid w.writer "startSessionAtSourceTime:" zero_::CMTime
    w.writing = true

    spec.codec = hevc ? "hevc" : "h264"
    return true
end

# PORT: vid_avf.m vb_open_writer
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

    return autoreleasepool() do
        w = avf_writer()

        if !open_target(w, file, spec, errmsg)
            vb_close_writer(w, errmsg)
            return nothing
        end
        format[] = SDL_PIXELFORMAT_NV12
        colorspace[] = w.hd ? SDL_COLORSPACE_BT709_LIMITED : SDL_COLORSPACE_BT601_LIMITED

        return w
    end
end

"Copy the frame into the pixel buffer and say what its colours are."
function fill_pixel_buffer(w::avf_writer, pb::Ptr{Cvoid}, s::Ptr{SDL_Surface})::Nothing
    wd, h = w.width, w.height
    y = CVPixelBufferGetBaseAddressOfPlane(pb, 0)
    uv = CVPixelBufferGetBaseAddressOfPlane(pb, 1)
    ypitch = CVPixelBufferGetBytesPerRowOfPlane(pb, 0)
    uvpitch = CVPixelBufferGetBytesPerRowOfPlane(pb, 1)
    surface = unsafe_load(s)
    in_, pitch = Ptr{UInt8}(surface.pixels), Int(surface.pitch)

    for i in 0:(h - 1)
        unsafe_copyto!(y + i * ypitch, in_ + i * pitch, wd)
    end
    in_ += pitch * h
    for i in 0:(div(h, 2) - 1)
        unsafe_copyto!(uv + i * uvpitch, in_ + i * pitch, wd)
    end
    CVPixelBufferUnlockBaseAddress(pb, 0)

    CVBufferSetAttachment(
        pb, kCVImageBufferYCbCrMatrixKey(),
        if w.hd
            kCVImageBufferYCbCrMatrix_ITU_R_709_2()
        else
            kCVImageBufferYCbCrMatrix_ITU_R_601_4()
        end,
        kCVAttachmentMode_ShouldPropagate
    )
    CVBufferSetAttachment(
        pb, kCVImageBufferColorPrimariesKey(),
        if w.hd
            kCVImageBufferColorPrimaries_ITU_R_709_2()
        else
            kCVImageBufferColorPrimaries_SMPTE_C()
        end,
        kCVAttachmentMode_ShouldPropagate
    )
    CVBufferSetAttachment(
        pb, kCVImageBufferTransferFunctionKey(),
        kCVImageBufferTransferFunction_ITU_R_709_2(),
        kCVAttachmentMode_ShouldPropagate
    )
    return nothing
end

"`w->adaptor.pixelBufferPool`"
pixel_buffer_pool(adaptor::objc_id)::Ptr{Cvoid} = @objc Ptr{Cvoid} adaptor "pixelBufferPool"

# PORT: vid_avf.m vb_write_frame
function vb_write_frame(
    w::avf_writer, s::Ptr{SDL_Surface}, pts::Float64, errmsg::Ref{String}
)::Bool
    return autoreleasepool() do
        pool = pixel_buffer_pool(w.adaptor)
        pb = Ref{Ptr{Cvoid}}(C_NULL)

        if pool == C_NULL
            ns_error(errmsg, "encode", ns_error_of(w.writer))
            return false
        end
        if CVPixelBufferPoolCreatePixelBuffer(pool, pb) != kCVReturnSuccess ||
            CVPixelBufferLockBaseAddress(pb[], 0) != kCVReturnSuccess
            CVPixelBufferRelease(pb[])
            vb_error(errmsg, "encode: cannot create a frame")
            return false
        end
        fill_pixel_buffer(w, pb[], s)

        time = CMTimeMakeWithSeconds(pts > 0 ? pts : 0.0, w.timescale)
        if CMTIME_IS_VALID(w.last_time) &&             # times must increase
            CMTimeCompare(time, w.last_time) <= 0
            time = CMTimeAdd(w.last_time, CMTimeMake(1, w.timescale))
        end
        w.last_time = time

        i = (w.vhead + w.vcount) % VQUEUE_SIZE
        w.vqueue[i + 1] = vframe(pb[], time)
        w.vcount += 1

        return flush_queues(w, errmsg)
    end
end

# PORT: vid_avf.m vb_write_audio
function vb_write_audio(
    w::avf_writer, samples::Vector{Float32}, frames::Int, errmsg::Ref{String}
)::Bool
    return autoreleasepool() do
        if w.ainput == C_NULL
            vb_error(errmsg, "the video has no audio")
            return false
        end
        frames <= 0 && return true

        len = frames * w.channels * sizeof(Float32)
        bb = Ref{Ptr{Cvoid}}(C_NULL)
        sb = Ref{Ptr{Cvoid}}(C_NULL)
        rc = CMBlockBufferCreateWithMemoryBlock(len, kCMBlockBufferAssureMemoryNowFlag, bb)

        if rc == 0
            rc = CMBlockBufferReplaceDataBytes(samples, bb[], 0, len)
        end
        if rc == 0
            rc = CMAudioSampleBufferCreateReadyWithPacketDescriptions(
                bb[], w.afmt[], frames, CMTimeMake(w.asamples, w.rate), sb
            )
        end
        if bb[] != C_NULL
            CFRelease(bb[])
        end
        if rc != 0
            set_errmsg(errmsg, "encode audio: error $rc")
            return false
        end
        w.asamples += frames

        i = (w.ahead + w.acount) % AQUEUE_SIZE
        w.aqueue[i + 1] = sb[]
        w.acount += 1

        return flush_queues(w, errmsg)
    end
end

# PORT: vid_avf.m finish_inputs
"""
Write the queues, marking an input as finished as soon as its queue is empty, so the writer no longer waits for it.
"""
function finish_inputs(w::avf_writer, errmsg::Ref{String})::Bool
    vfinished, afinished = false, w.ainput == C_NULL
    last = SDL_GetTicks()

    while true
        progress = Ref(false)

        drain(w, progress, errmsg) || return false
        if !vfinished && w.vcount == 0
            mark_finished(w.vinput)
            vfinished = progress[] = true
        end
        if !afinished && w.acount == 0
            mark_finished(w.ainput)
            afinished = progress[] = true
        end
        vfinished && afinished && return true
        if progress[]
            last = SDL_GetTicks()
        elseif SDL_GetTicks() - last > WAIT_TIMEOUT
            vb_error(errmsg, "finish: the encoder does not accept data")
            return false
        end
        SDL_Delay(1)
    end
end

"""
The words of a block on the stack that captures `done`: isa, flags, invoke, descriptor, `done` (Block-ABI-Apple.rst:43-50 of clang).
Who keeps it copies it, by the size its descriptor has.
"""
semaphore_block(isa_::UInt, invoke::UInt, descriptor::UInt, done::UInt)::NTuple{5, UInt} =
    (isa_, UInt(0), invoke, descriptor, done)

"""
The block of vb_close_writer(), called once on a thread of the system.  C's block retains the semaphore it captures; here the
reference is given to it by finish_writing().
"""
function writing_finished_invoke(block::Ptr{Cvoid})::Cvoid
    done = unsafe_load(Ptr{Ptr{Cvoid}}(block), 5)
    dispatch_semaphore_signal(done)
    dispatch_release(done)
    return nothing
end

"`[writer finishWritingWithCompletionHandler:]` and the wait for its handler."
function finish_writing(writer::objc_id)::Nothing
    done = dispatch_semaphore_create(0)
    descriptor = S_vid_avf.descriptor
    block = Ref(
        semaphore_block(
            UInt(cglobal((:_NSConcreteStackBlock, libSystem))),
            UInt(@cfunction(writing_finished_invoke, Cvoid, (Ptr{Cvoid},))),
            UInt(Base.unsafe_convert(Ptr{NTuple{2, UInt}}, descriptor)),      # the state keeps it
            UInt(done)
        )
    )

    dispatch_retain(done)                                  # the handler's
    @objc_wait Cvoid writer "finishWritingWithCompletionHandler:" block::Ptr{Cvoid}
    wait_semaphore(done)
    dispatch_release(done)
    return nothing
end

# PORT: vid_avf.m vb_close_writer
function vb_close_writer(w::avf_writer, errmsg::Ref{String})::Bool
    return autoreleasepool() do
        ok = true

        if w.writing
            ok = finish_inputs(w, errmsg)
            if ok
                last = kCMTimeZero()                       # the end of the last frame/sample

                if CMTIME_IS_VALID(w.last_time)
                    last = CMTimeAdd(w.last_time, w.frame_duration)
                end
                if w.ainput != C_NULL
                    last = CMTimeMaximum(last, CMTimeMake(w.asamples, w.rate))
                end
                end_session(w.writer, last)
                finish_writing(w.writer)
                if ns_status(w.writer) != AVAssetWriterStatusCompleted
                    ns_error(errmsg, "finish", ns_error_of(w.writer))
                    ok = false
                end
            else
                cancel_writing(w.writer)
            end
        end
        free_queues(w)
        if w.afmt[] != C_NULL
            CFRelease(w.afmt[])
            w.afmt[] = C_NULL
        end
        objc_release(w.adaptor)
        objc_release(w.vinput)
        objc_release(w.ainput)
        objc_release(w.writer)
        w.adaptor = w.vinput = w.ainput = w.writer = C_NULL

        return ok
    end
end

# ── CAPABILITIES ────────────────────────────────────────────────────────────────────────────────────────

# PORT: vid_avf.m vb_codecs
function vb_codecs(encode::Bool, f, closure)::Nothing
    autoreleasepool() do
        if encode
            f("h264", closure)
            f("hevc", closure)
        else
            f("h264", closure)
            f("hevc", closure)
            f("prores", closure)
            f("mpeg4", closure)
            VTIsHardwareDecodeSupported(FOURCC("av01")) && f("av1", closure)
            VTIsHardwareDecodeSupported(FOURCC("vp09")) && f("vp9", closure)
        end
    end
    return nothing
end
