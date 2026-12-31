# UPSTREAM: swipl-devel packages/xpce/src/gra/video.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Class video plays an encoded video file or stream. The frames go into <-texture, an sdl_texture, so an sdl_layer shows them in an
# sdl_window without using Cairo. Class video_writer encodes frames into a video file. See sdl/sdlvideo.jl. The SDL resources are made
# when first needed.

# ── video ────────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: video.c initialiseVideo
@pce function initialiseVideo(v::Video, source::PceAny)::status
    @assign v encoding NAME_octet
    @assign v source (isDefault(source) ? NIL : source)
    @assign v texture newObject(GD.ClassSdlTexture)
    @assign v status NAME_closed
    @assign v loop OFF
    @assign v message NIL
    @assign v audio ON
    @assign v volume toNum(1.0)
    @assign v status_message NIL
    @assign v options NIL
    v.ws = nothing

    return SUCCEED
end

# PORT: video.c setStatusVideo
"Change <-status and tell <-status_message."
@pce function setStatusVideo(v::Video, status_::Name)::status
    if v.status != status_
        @assign v status status_
        if notNil(v.status_message) && !onFlag(v, F_FREED | F_FREEING)
            forwardReceiverCode(v.status_message, v, v, status_)
        end
    end

    return SUCCEED
end

# PORT: video.c unlinkVideo
@pce function unlinkVideo(v::Video)::status
    ws_close_video(v)

    return SUCCEED
end

# PORT: video.c openVideo
"Open the video. A network stream is `opening` until the reader opened it."
@pce function openVideo(v::Video)::status
    v.status != NAME_closed && return SUCCEED

    @TRY ws_open_video(v)
    setStatusVideo(v, ws_video_opening(v) ? NAME_opening : NAME_paused)

    return SUCCEED
end

# PORT: video.c closeVideo
@pce function closeVideo(v::Video)::status
    ws_close_video(v)
    setStatusVideo(v, NAME_closed)

    return SUCCEED
end

# PORT: video.c playVideo
@pce function playVideo(v::Video)::status
    @TRY openVideo(v)

    v.status == NAME_finished && ws_seek_video(v, 0.0)
    ws_play_video(v)
    v.status != NAME_opening && setStatusVideo(v, NAME_playing)     # plays when it is open

    return SUCCEED
end

# PORT: video.c pauseVideo
@pce function pauseVideo(v::Video)::status
    ws_pause_video(v)
    v.status == NAME_playing && setStatusVideo(v, NAME_paused)

    return SUCCEED
end

# PORT: video.c stopVideo
@pce function stopVideo(v::Video)::status
    if v.status != NAME_closed && v.status != NAME_opening
        pauseVideo(v)
        getLiveVideo(v) != ON && ws_seek_video(v, 0.0)
        setStatusVideo(v, NAME_paused)
    end

    return SUCCEED
end

# PORT: video.c positionVideo
@pce function positionVideo(v::Video, pos::Num)::status
    @TRY openVideo(v)

    getLiveVideo(v) == ON && return errorPce(v, NAME_cannotSeek)
    ws_seek_video(v, valNum(pos))
    v.status == NAME_finished && setStatusVideo(v, NAME_paused)

    return SUCCEED
end

# PORT: video.c appendVideo
"A video without <-source plays the data written to it, e.g., using pce_open/3. ->close_as_file tells the data has ended."
@pce function appendVideo(v::Video, data::CharArray)::status
    notNil(v.source) && return errorPce(v, NAME_ioError, CtoName("the video has a source"))
    @TRY openVideo(v)

    return ws_write_video(v, data)
end

# PORT: video.c writeAsFileVideo
@pce function writeAsFileVideo(v::Video, where_::PceInt, data::CharArray)::status
    return appendVideo(v, data)
end

# PORT: video.c truncateAsFileVideo
"Start again with new data, as pce_open/3 does in mode `write`."
@pce function truncateAsFileVideo(v::Video)::status
    if isNil(v.source) && v.status != NAME_closed
        ws_close_video(v)
        setStatusVideo(v, NAME_closed)
    end

    return SUCCEED
end

# PORT: video.c closeAsFileVideo
@pce function closeAsFileVideo(v::Video)::status
    isNil(v.source) && v.status != NAME_closed && return ws_write_video(v, nothing)

    return SUCCEED
end

# PORT: video.c optionVideo
"Options for opening, e.g., `rtsp_transport` `tcp`. They are passed to the backend when the video is opened."
@pce function optionVideo(v::Video, name::Name, value::PceAny)::status
    if isNil(v.options)
        @assign v options newObject(GD.ClassSheet)
    end

    return valueSheet(v.options, name, value)
end

# PORT: video.c getPositionVideo
@pce function getPositionVideo(v::Video)::Num
    return toNum(ws_video_position(v))
end

# PORT: video.c volumeVideo
@pce function volumeVideo(v::Video, volume::Num)::status
    @assign v volume volume
    ws_volume_video(v)

    return SUCCEED
end

# PORT: video.c info_video
"Information about the video, which is opened if needed."
@pce function info_video(v::Video, info::video_info)::Bool
    return openVideo(v) && ws_video_info(v, info)
end

# PORT: video.c getSizeVideo
@pce function getSizeVideo(v::Video)::Union{Nothing, Size}
    info = video_info()

    info_video(v, info) &&
        return newObject(GD.ClassSize, toInt(info.width), toInt(info.height))
    return nothing
end

# PORT: video.c getFrameRateVideo
@pce function getFrameRateVideo(v::Video)::Num
    info = video_info()

    info_video(v, info) && return toNum(info.frame_rate)
    return nothing
end

# PORT: video.c getDurationVideo
@pce function getDurationVideo(v::Video)::Num
    info = video_info()

    info_video(v, info) && return toNum(info.duration)
    return nothing
end

# PORT: video.c getCodecVideo
@pce function getCodecVideo(v::Video)::Union{Nothing, Name}
    info = video_info()

    info_video(v, info) && return CtoName(info.codec)
    return nothing
end

# PORT: video.c getAudioCodecVideo
@pce function getAudioCodecVideo(v::Video)::Union{Nothing, Name}
    info = video_info()

    info_video(v, info) && info.audio_codec !== nothing && return CtoName(info.audio_codec)
    return nothing
end

# PORT: video.c getLiveVideo
@pce function getLiveVideo(v::Video)::Union{Nothing, BoolObj}
    info = video_info()

    info_video(v, info) && return (info.live ? ON : OFF)
    return nothing
end

# PORT: video.c getHasAudioVideo
@pce function getHasAudioVideo(v::Video)::Union{Nothing, BoolObj}
    info = video_info()

    info_video(v, info) && return (info.audio_codec !== nothing ? ON : OFF)
    return nothing
end

# PORT: video.c getImageVideo
"The current frame or, with `at`, the frame at a time."
@pce function getImageVideo(v::Video, at::Num)::Union{Nothing, Image}
    isDefault(at) && return ws_sdl_texture_image(v.texture)

    return ws_video_frame_image(v, valNum(at))
end

# PORT: video.c var_video
const var_video = vardecl[
    IV(
        NAME_source,
        "file|name*",
        IV_GET,
        NAME_file,
        "File or URL of the video; @nil: written to it"
    ),
    IV(NAME_texture, "sdl_texture", IV_GET, NAME_video, "Shows the current frame"),
    IV(
        NAME_status, "{closed,opening,paused,playing,finished}", IV_GET,
        NAME_status, "Whether the video is open and playing"
    ),
    IV(NAME_loop, "bool", IV_BOTH, NAME_status, "Start again at the end"),
    IV(NAME_message, "code*", IV_BOTH, NAME_status, "Executed with the video when it ends"),
    IV(NAME_audio, "bool", IV_BOTH, NAME_sound, "Play the audio (when opened)"),
    SV(
        NAME_volume,
        "0.0..1.0",
        IV_GET | IV_STORE,
        volumeVideo,
        NAME_sound,
        "Gain applied to the audio"
    ),
    IV(
        NAME_statusMessage,
        "code*",
        IV_BOTH,
        NAME_status,
        "Executed with the video and status if it changes"
    ),
    IV(NAME_options, "sheet*", IV_GET, NAME_file, "Options for opening the source"),
    IV(NAME_ws, "alien:WsVideo*", IV_NONE, NAME_internal, "Reader and frame queue")
]

# PORT: video.c T_writeAsFileVideo as T_writeAsFileVideo_video
const T_writeAsFileVideo_video = ["at=[int]", "data=char_array"]

# PORT: video.c T_optionVideo as T_optionVideo_video
const T_optionVideo_video = ["name=name", "value=char_array|int"]

# PORT: video.c send_video
const send_video = senddecl[
    SM(
        NAME_initialise, 1, "source=[file|name]*", initialiseVideo,
        DEFAULT, "Create to play a video file or URL or data written to it"
    ),
    SM(
        NAME_append,
        1,
        "data=char_array",
        appendVideo,
        NAME_stream,
        "Add encoded data (if <-source is @nil)"
    ),
    SM(
        NAME_writeAsFile, 2, T_writeAsFileVideo_video, writeAsFileVideo,
        NAME_stream, "Add encoded data; supports pce_open/3"
    ),
    SM(
        NAME_truncateAsFile,
        0,
        nothing,
        truncateAsFileVideo,
        NAME_stream,
        "Start again with new data"
    ),
    SM(
        NAME_closeAsFile,
        0,
        nothing,
        closeAsFileVideo,
        NAME_stream,
        "The data has ended; sent by pce_open/3"
    ),
    SM(NAME_unlink, 0, nothing, unlinkVideo, DEFAULT, "Close the video"),
    SM(
        NAME_open,
        0,
        nothing,
        openVideo,
        NAME_status,
        "Open the video and show the first frame"
    ),
    SM(
        NAME_close,
        0,
        nothing,
        closeVideo,
        NAME_status,
        "Close the video, freeing its resources"
    ),
    SM(NAME_play, 0, nothing, playVideo, NAME_status, "Start or continue playing"),
    SM(
        NAME_pause,
        0,
        nothing,
        pauseVideo,
        NAME_status,
        "Stop playing at the current position"
    ),
    SM(
        NAME_stop,
        0,
        nothing,
        stopVideo,
        NAME_status,
        "Stop playing and go back to the start"
    ),
    SM(
        NAME_position,
        1,
        "seconds=num",
        positionVideo,
        NAME_status,
        "Go to a time in the video"
    ),
    SM(
        NAME_option,
        2,
        T_optionVideo_video,
        optionVideo,
        NAME_file,
        "Option for opening, e.g., rtsp_transport: tcp"
    )
]

# PORT: video.c get_video
const get_video = getdecl[
    GM(
        NAME_position,
        0,
        "seconds=num",
        nothing,
        getPositionVideo,
        NAME_status,
        "Time of the current frame"
    ),
    GM(NAME_size, 0, "size", nothing, getSizeVideo, NAME_video, "Size of the frames"),
    GM(
        NAME_frameRate,
        0,
        "num",
        nothing,
        getFrameRateVideo,
        NAME_video,
        "Frames per second; 0 if unknown"
    ),
    GM(
        NAME_duration,
        0,
        "seconds=num",
        nothing,
        getDurationVideo,
        NAME_video,
        "Length of the video; 0 if unknown"
    ),
    GM(NAME_codec, 0, "name", nothing, getCodecVideo, NAME_video, "Name of the decoder"),
    GM(
        NAME_audioCodec, 0, "name", nothing, getAudioCodecVideo,
        NAME_sound, "Name of the audio decoder; fails without audio"
    ),
    GM(
        NAME_hasAudio,
        0,
        "bool",
        nothing,
        getHasAudioVideo,
        NAME_sound,
        "Whether the video has audio we play"
    ),
    GM(
        NAME_live,
        0,
        "bool",
        nothing,
        getLiveVideo,
        NAME_status,
        "Whether this is a live stream that cannot seek"
    ),
    GM(
        NAME_image, 1, "image", "at=[num]", getImageVideo,
        NAME_video, "Copy of the current frame or the frame at a time"
    )
]

# PORT: video.c video_termnames
const video_termnames = Name[NAME_source]

# PORT: video.c video_decls
const video_decls = ClassDecl(var_video, send_video, get_video, nothing, 1, video_termnames)

# PORT: video.c makeClassVideo
@pce function makeClassVideo(class::Class)::status
    return declareClass(class, video_decls)
end

# ── video_writer ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: video.c is_url
"A network URL is written live by default."
@pce function is_url(target::PceAny)::Bool
    return instanceOfObject(target, GD.ClassCharArray) &&
           occursin("://", charArrayToUTF8(target))
end

# PORT: video.c initialiseVideoWriter
@pce function initialiseVideoWriter(
    vw::VideoWriter, target::PceAny, size::Size, frame_rate::Num, codec::Name,
    quality::PceInt
)::status
    @assign vw target target
    @assign vw size newObject(GD.ClassSize, size.w, size.h)
    @assign vw frame_rate (isDefault(frame_rate) ? toNum(30.0) : frame_rate)
    @assign vw codec (isDefault(codec) ? NIL : codec)
    @assign vw quality (isDefault(quality) ? NIL : quality)
    @assign vw frames ZERO
    @assign vw audio_frequency NIL
    @assign vw audio_channels NIL
    @assign vw audio_codec NIL
    @assign vw status NAME_new
    @assign vw format NIL
    @assign vw live (is_url(target) ? ON : OFF)
    @assign vw bitrate NIL
    @assign vw dropped ZERO
    @assign vw recording NIL
    @assign vw timer NIL
    @assign vw record_start toNum(0.0)
    vw.ws = nothing

    return SUCCEED
end

# PORT: video.c audioVideoWriter
"Give the video an audio track. This must be done before the first frame or samples are appended."
@pce function audioVideoWriter(vw::VideoWriter, frequency::PceInt, channels::PceInt)::status
    if vw.status != NAME_new
        return errorPce(
            vw, NAME_cannotOpen, CtoName("audio must be added before the first frame")
        )
    end

    @assign vw audio_frequency (isDefault(frequency) ? toInt(48000) : frequency)
    @assign vw audio_channels (isDefault(channels) ? toInt(2) : channels)

    return SUCCEED
end

# PORT: video.c settingVideoWriter
"Settings that must be made before the first frame."
@pce function settingVideoWriter(vw::VideoWriter, slot::Name, value::PceAny)::status
    vw.status != NAME_new &&
        return errorPce(vw, NAME_cannotOpen, CtoName("must be set before the first frame"))

    return sendPCE(vw, NAME_slot, slot, value)
end

# PORT: video.c formatVideoWriter
@pce function formatVideoWriter(vw::VideoWriter, format::Name)::status
    return settingVideoWriter(vw, NAME_format, format)
end

# PORT: video.c liveVideoWriter
@pce function liveVideoWriter(vw::VideoWriter, live::BoolObj)::status
    return settingVideoWriter(vw, NAME_live, live)
end

# PORT: video.c bitrateVideoWriter
@pce function bitrateVideoWriter(vw::VideoWriter, bitrate::PceInt)::status
    return settingVideoWriter(vw, NAME_bitrate, bitrate)
end

# PORT: video.c now_seconds
"Seconds since some point in the past."
now_seconds()::Float64 = Float64(SDL_GetTicksNS()) / 1e9

# PORT: video.c next_frame_time
"The time of the next frame at <-frame_rate."
@pce function next_frame_time(vw::VideoWriter)::Float64
    return valInt(vw.frames) / valNum(vw.frame_rate)
end

# PORT: video.c recordVideoWriter
"""
Record a frame or window: append its <-image at <-frame_rate until ->stop or ->close. The frames get the time they were
taken.
"""
@pce function recordVideoWriter(vw::VideoWriter, from::PceAny)::status
    secs = 1.0 / valNum(vw.frame_rate)

    notNil(vw.timer) && stopTimer(vw.timer)
    @assign vw recording from
    @assign vw record_start toNum(now_seconds() - next_frame_time(vw))
    if isNil(vw.timer)
        @assign vw timer newObject(
            GD.ClassTimer, toNum(secs), newObject(GD.ClassMessage, vw, NAME_recordFrame)
        )
    else
        intervalTimer(vw.timer, toNum(secs))
    end

    @TRY sendPCE(vw, NAME_recordFrame)
    return startTimer(vw.timer, NAME_repeat, DEFAULT)
end

# PORT: video.c stopVideoWriter
@pce function stopVideoWriter(vw::VideoWriter)::status
    notNil(vw.timer) && stopTimer(vw.timer)
    @assign vw recording NIL

    return SUCCEED
end

# PORT: video.c recordFrameVideoWriter
@pce function recordFrameVideoWriter(vw::VideoWriter)::status
    from = vw.recording

    (isNil(from) || isFreedObj(from) || vw.status == NAME_closed) &&
        return stopVideoWriter(vw)

    at = now_seconds() - valNum(vw.record_start)

    if !appendVideoWriter(vw, from, toNum(at))
        stopVideoWriter(vw)
        return FAIL
    end

    return SUCCEED
end

# PORT: video.c closeVideoWriter
@pce function closeVideoWriter(vw::VideoWriter)::status
    stopVideoWriter(vw)

    if vw.status == NAME_open
        @assign vw status NAME_closed
        return ws_close_video_writer(vw)
    end

    return SUCCEED
end

# PORT: video.c unlinkVideoWriter
@pce function unlinkVideoWriter(vw::VideoWriter)::status
    return closeVideoWriter(vw)
end

# PORT: video.c appendAudioVideoWriter
"""
Append samples. They need not have the frequency and channels of the video, which are those of the first samples if ->audio was
not used.
"""
@pce function appendAudioVideoWriter(
    vw::VideoWriter, data::CharArray, format::Name, frequency::PceInt, channels::PceInt
)::status
    if vw.status == NAME_new && isNil(vw.audio_frequency)
        @TRY audioVideoWriter(vw, frequency, channels)
    end
    @TRY openVideoWriter(vw)

    isDefault(format) && (format = NAME_s16)
    isDefault(frequency) && (frequency = vw.audio_frequency)
    isDefault(channels) && (channels = vw.audio_channels)
    isNil(frequency) && return errorPce(vw, NAME_ioError, CtoName("the video has no audio"))

    return ws_append_audio_video_writer(
        vw, data, format, valInt(frequency), valInt(channels)
    )
end

# PORT: video.c openVideoWriter
@pce function openVideoWriter(vw::VideoWriter)::status
    vw.status == NAME_open && return SUCCEED
    vw.status == NAME_closed &&
        return errorPce(vw, NAME_cannotOpen, CtoName("already closed"))

    @TRY ws_open_video_writer(vw)
    @assign vw status NAME_open

    return SUCCEED
end

# PORT: video.c appendVideoWriter
"Add a frame. Without `at`, frames follow each other at <-frame_rate."
@pce function appendVideoWriter(vw::VideoWriter, frame::PceAny, at::Num)::status
    pts = isDefault(at) ? next_frame_time(vw) : valNum(at)
    free_s = false

    @TRY openVideoWriter(vw)

    if instanceOfObject(frame, GD.ClassSdlTexture)
        s = texture_surface(SdlTexture(frame))
        s == C_NULL && return errorPce(frame, NAME_noData)
    else
        img = frame

        if !instanceOfObject(frame, GD.ClassImage)
            img = getPCE(frame, NAME_image)
            img === nothing && return FAIL
        end
        s = pceImage2SDL_Surface(img)
        s == C_NULL && return errorPce(img, NAME_noData)
        free_s = true
    end

    rc = ws_append_video_writer(vw, s, pts)
    free_s && SDL_DestroySurface(s)
    if rc
        @assign vw frames add(vw.frames, ONE)
    end

    return rc
end

# PORT: video.c var_video_writer
const var_video_writer = vardecl[
    IV(
        NAME_target,
        "file|name|code",
        IV_GET,
        NAME_file,
        "File or URL the video is written to, or code that gets it"
    ),
    IV(
        NAME_size, "size", IV_GET, NAME_video, "Size of the frames; other frames are scaled"
    ),
    IV(NAME_frameRate, "num", IV_GET, NAME_video, "Frames per second"),
    IV(NAME_codec, "name*", IV_GET, NAME_video, "Encoder; @nil: the best available"),
    IV(
        NAME_quality,
        "0..100*",
        IV_GET,
        NAME_video,
        "Quality; @nil: the default of the encoder"
    ),
    IV(NAME_frames, "int", IV_GET, NAME_video, "Number of frames appended"),
    IV(
        NAME_audioFrequency,
        "int*",
        IV_GET,
        NAME_sound,
        "Samples per second of the audio; @nil: no audio"
    ),
    IV(NAME_audioChannels, "int*", IV_GET, NAME_sound, "Number of channels of the audio"),
    IV(NAME_audioCodec, "name*", IV_GET, NAME_sound, "Encoder of the audio"),
    IV(
        NAME_status,
        "{new,open,closed}",
        IV_GET,
        NAME_status,
        "Whether frames can be appended"
    ),
    SV(
        NAME_format, "name*", IV_GET | IV_STORE, formatVideoWriter,
        NAME_file, "Container, e.g., mp4, mpegts; @nil: from the target"
    ),
    SV(
        NAME_live, "bool", IV_GET | IV_STORE, liveVideoWriter,
        NAME_video, "Low latency: drop frames rather than wait"
    ),
    SV(
        NAME_bitrate,
        "1..*",
        IV_GET | IV_STORE,
        bitrateVideoWriter,
        NAME_video,
        "Bits/second; @nil: from <-quality"
    ),
    IV(
        NAME_dropped,
        "int",
        IV_GET,
        NAME_video,
        "Frames dropped because the encoder fell behind"
    ),
    IV(
        NAME_recording,
        "frame|window*",
        IV_GET,
        NAME_record,
        "Frame or window being recorded"
    ),
    IV(NAME_timer, "timer*", IV_NONE, NAME_record, "Records frames"),
    IV(NAME_recordStart, "num", IV_NONE, NAME_record, "Time of frame 0 while recording"),
    IV(NAME_ws, "alien:WsVideoWriter*", IV_NONE, NAME_internal, "Encoder and frame queue")
]

# PORT: video.c T_initialiseVideoWriter as T_initialiseVideoWriter_video
const T_initialiseVideoWriter_video = [
    "target=file|name|code", "size=size", "frame_rate=[num]", "codec=[name]",
    "quality=[0..100]"
]

# PORT: video.c T_appendVideoWriter as T_appendVideoWriter_video
const T_appendVideoWriter_video = ["frame=image|sdl_texture|frame|window", "at=[num]"]

# PORT: video.c T_audioVideoWriter as T_audioVideoWriter_video
const T_audioVideoWriter_video = ["frequency=[1..]", "channels=[1..8]"]

# PORT: video.c T_appendAudioVideoWriter as T_appendAudioVideoWriter_video
const T_appendAudioVideoWriter_video = [
    "data=char_array", "format=[{u8,s8,s16,s32,f32}]", "frequency=[1..]", "channels=[1..8]"
]

# PORT: video.c send_video_writer
const send_video_writer = senddecl[
    SM(
        NAME_initialise, 5, T_initialiseVideoWriter_video, initialiseVideoWriter,
        DEFAULT, "Create to write a video file"
    ),
    SM(NAME_unlink, 0, nothing, unlinkVideoWriter, DEFAULT, "Finish the file"),
    SM(
        NAME_append,
        2,
        T_appendVideoWriter_video,
        appendVideoWriter,
        NAME_video,
        "Add a frame, at a time in seconds"
    ),
    SM(
        NAME_audio, 2, T_audioVideoWriter_video, audioVideoWriter,
        NAME_sound, "Add an audio track (default 48000 Hz, stereo)"
    ),
    SM(
        NAME_appendAudio, 4, T_appendAudioVideoWriter_video, appendAudioVideoWriter,
        NAME_sound, "Add samples to the audio"
    ),
    SM(
        NAME_record, 1, "from=frame|window", recordVideoWriter,
        NAME_record, "Append the image of from at <-frame_rate"
    ),
    SM(
        NAME_recordFrame,
        0,
        nothing,
        recordFrameVideoWriter,
        NAME_record,
        "Append the image of <-recording"
    ),
    SM(NAME_stop, 0, nothing, stopVideoWriter, NAME_record, "Stop ->record"),
    SM(
        NAME_close,
        0,
        nothing,
        closeVideoWriter,
        NAME_status,
        "Encode the remaining frames and finish the file"
    )
]

# PORT: video.c get_video_writer
const get_video_writer = nothing

# PORT: video.c video_writer_termnames
const video_writer_termnames = Name[NAME_target, NAME_size]

# PORT: video.c video_writer_decls
const video_writer_decls = ClassDecl(
    var_video_writer, send_video_writer, get_video_writer, nothing, 2,
    video_writer_termnames
)

# PORT: video.c makeClassVideoWriter
@pce function makeClassVideoWriter(class::Class)::status
    return declareClass(class, video_writer_decls)
end
