# UPSTREAM: swipl-devel packages/xpce/src/gra/sound.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── sound ────────────────────────────────────────────────────────────────────────────────────────────────────────

# A sound holds audio, loaded from a WAV file or recorded using an audio_recorder. ->play plays it on the default output device. A sound
# may be played several times at once.

# PORT: sound.c initialiseSound
@pce function initialiseSound(s::Sound, file::FileObj)::status
    @assign s file NIL
    @assign s frequency ZERO
    @assign s channels ZERO
    @assign s duration ZERO
    @assign s message NIL
    s.ws_ref = nothing

    notDefault(file) && return sendPCE(s, NAME_load, file)

    return SUCCEED
end

# PORT: sound.c unlinkSound
@pce function unlinkSound(s::Sound)::status
    ws_free_sound(s)

    return SUCCEED
end

# PORT: sound.c loadSound
@pce function loadSound(s::Sound, file::FileObj)::status
    @TRY ws_load_sound(s, file)
    @assign s file file

    return SUCCEED
end

# PORT: sound.c saveSound
@pce function saveSound(s::Sound, file::FileObj)::status
    return ws_save_sound(s, file)
end

# PORT: sound.c toneSound
@pce function toneSound(s::Sound, frequency::PceInt, duration::PceReal)::status
    @TRY ws_tone_sound(s, valInt(frequency), valReal(duration))
    @assign s file NIL

    return SUCCEED
end

# PORT: sound.c playSound
@pce function playSound(s::Sound, volume::PceInt)::status
    return ws_play_sound(s, isDefault(volume) ? 1.0 : valNum(volume))
end

# PORT: sound.c stopSound
@pce function stopSound(s::Sound)::status
    return ws_stop_sound(s)
end

# PORT: sound.c getPlayingSound
@pce function getPlayingSound(s::Sound)::BoolObj
    return ws_playing_sound(s) ? ON : OFF
end

# PORT: sound.c getPeaksSound
@pce function getPeaksSound(s::Sound, parts::PceInt)::Union{Nothing, PceVector}
    n = valInt(parts)
    peaks = Vector{Float64}(undef, n)

    ws_sound_peaks(s, n, peaks) || return nothing
    argv = PceAny[toNum(p) for p in peaks]

    return answerObjectv(GD.ClassVector, n, argv)
end

# PORT: sound.c var_sound
const var_sound = vardecl[
    IV(NAME_file, "file*", IV_GET, NAME_storage, "File the sound was loaded from"),
    IV(NAME_frequency, "int", IV_GET, NAME_format, "Samples per second"),
    IV(
        NAME_channels, "int", IV_GET, NAME_format, "Number of channels: 1 is mono, 2 stereo"
    ),
    IV(NAME_duration, "num", IV_GET, NAME_format, "Length in seconds"),
    IV(
        NAME_message,
        "code*",
        IV_BOTH,
        NAME_action,
        "Executed with the sound when a play finished"
    ),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_internal, "Window system data")
]

# PORT: sound.c T_tone as T_tone_sound
const T_tone_sound = ["frequency=20..20000", "duration=real"]

# PORT: sound.c send_sound
const send_sound = senddecl[
    SM(
        NAME_initialise,
        1,
        "file=[file]",
        initialiseSound,
        DEFAULT,
        "Create, optionally loading a WAV file"
    ),
    SM(NAME_unlink, 0, nothing, unlinkSound, DEFAULT, "Stop playing and free the audio"),
    SM(NAME_load, 1, "file", loadSound, NAME_storage, "Load audio from a WAV file"),
    SM(NAME_save, 1, "file", saveSound, NAME_storage, "Save the audio as a WAV file"),
    SM(
        NAME_tone,
        2,
        T_tone_sound,
        toneSound,
        NAME_storage,
        "Make a sine tone of frequency Hz for duration seconds"
    ),
    SM(
        NAME_play,
        1,
        "volume=[0.0..1.0]",
        playSound,
        NAME_action,
        "Play on the default output device"
    ),
    SM(NAME_stop, 0, nothing, stopSound, NAME_action, "Stop all plays of this sound")
]

# PORT: sound.c get_sound
const get_sound = getdecl[
    GM(
        NAME_playing,
        0,
        "bool",
        nothing,
        getPlayingSound,
        NAME_action,
        "@on if the sound is being played"
    ),
    GM(
        NAME_peaks, 1, "vector", "parts=1..10000", getPeaksSound,
        NAME_analyse, "Peak level (0..1) of each of `parts` parts"
    )
]

# PORT: sound.c sound_termnames
const sound_termnames = Name[NAME_file]

# PORT: sound.c sound_decls
const sound_decls = ClassDecl(var_sound, send_sound, get_sound, nothing, 1, sound_termnames)

# PORT: sound.c makeClassSound
@pce function makeClassSound(class::Class)::status
    declareClass(class, sound_decls)

    return SUCCEED
end

# ── audio_recorder ───────────────────────────────────────────────────────────────────────────────────────────────

# An audio_recorder records from the default input device, normally the microphone, into its <-sound or, if ->record is given a sink,
# writes the samples to the sink while recording: a file becomes a WAV file and any other source_sink gets the raw samples using
# ->write_as_file. While recording, <-level_message is executed regularly with the recorder and the input level (0..1), e.g., to show a
# level meter.

# PORT: sound.c initialiseAudioRecorder
@pce function initialiseAudioRecorder(r::AudioRecorder, msg::Code)::status
    @assign r sound newObject(GD.ClassSound)
    @assign r level_message (isDefault(msg) ? NIL : msg)
    @assign r recording OFF
    @assign r sink NIL
    r.ws_ref = nothing

    return SUCCEED
end

# PORT: sound.c unlinkAudioRecorder
@pce function unlinkAudioRecorder(r::AudioRecorder)::status
    ws_stop_recording(r)

    return SUCCEED
end

# PORT: sound.c recordAudioRecorder
"Record into <-sound or `to`. If `to` is a video_writer, it gets an audio track for the recorded samples if it has none."
@pce function recordAudioRecorder(r::AudioRecorder, to::PceAny)::status
    r.recording == ON && return SUCCEED
    if instanceOfObject(to, GD.ClassVideoWriter)
        vw = VideoWriter(to)

        if vw.status == NAME_new && isNil(vw.audio_frequency)
            @TRY sendPCE(
                vw,
                NAME_audio,
                toInt(ws_recording_frequency()),
                toInt(ws_recording_channels())
            )
        end
    end
    @assign r sink (isDefault(to) ? NIL : to)
    @TRY ws_start_recording(r)
    @assign r recording ON

    return SUCCEED
end

# PORT: sound.c stopAudioRecorder
@pce function stopAudioRecorder(r::AudioRecorder)::status
    r.recording == OFF && return SUCCEED
    ws_stop_recording(r)
    @assign r recording OFF

    return SUCCEED
end

# PORT: sound.c getFormatAudioRecorder
@pce function getFormatAudioRecorder(r::AudioRecorder)::Name
    return NAME_s16
end

# PORT: sound.c getFrequencyAudioRecorder
@pce function getFrequencyAudioRecorder(r::AudioRecorder)::PceInt
    return toInt(ws_recording_frequency())
end

# PORT: sound.c getChannelsAudioRecorder
@pce function getChannelsAudioRecorder(r::AudioRecorder)::PceInt
    return toInt(ws_recording_channels())
end

# PORT: sound.c var_audio_recorder
const var_audio_recorder = vardecl[
    IV(NAME_sound, "sound", IV_GET, NAME_storage, "The recorded sound"),
    IV(
        NAME_levelMessage,
        "code*",
        IV_BOTH,
        NAME_action,
        "Executed with the recorder and the input level"
    ),
    IV(NAME_recording, "bool", IV_GET, NAME_action, "@on while recording"),
    IV(
        NAME_sink,
        "source_sink|video_writer*",
        IV_GET,
        NAME_storage,
        "Where ->record writes the samples, or @nil"
    ),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_internal, "Window system data")
]

# PORT: sound.c send_audio_recorder
const send_audio_recorder = senddecl[
    SM(
        NAME_initialise, 1, "level_message=[code]*", initialiseAudioRecorder,
        DEFAULT, "Create, optionally with a level message"
    ),
    SM(NAME_unlink, 0, nothing, unlinkAudioRecorder, DEFAULT, "Stop recording"),
    SM(
        NAME_record, 1, "to=[source_sink|video_writer]", recordAudioRecorder,
        NAME_action, "Start recording into <-sound, a sink or a video"
    ),
    SM(NAME_stop, 0, nothing, stopAudioRecorder, NAME_action, "Stop recording")
]

# PORT: sound.c audio_recorder_termnames
const audio_recorder_termnames = Name[NAME_levelMessage]

# PORT: sound.c get_audio_recorder
const get_audio_recorder = getdecl[
    GM(
        NAME_format,
        0,
        "name",
        nothing,
        getFormatAudioRecorder,
        NAME_format,
        "Format of the recorded samples: s16"
    ),
    GM(
        NAME_frequency,
        0,
        "int",
        nothing,
        getFrequencyAudioRecorder,
        NAME_format,
        "Recorded samples per second"
    ),
    GM(
        NAME_channels,
        0,
        "int",
        nothing,
        getChannelsAudioRecorder,
        NAME_format,
        "Number of channels recorded"
    )
]

# PORT: sound.c audio_recorder_decls
const audio_recorder_decls = ClassDecl(
    var_audio_recorder, send_audio_recorder, get_audio_recorder, nothing, 1,
    audio_recorder_termnames
)

# PORT: sound.c makeClassAudioRecorder
@pce function makeClassAudioRecorder(class::Class)::status
    declareClass(class, audio_recorder_decls)

    return SUCCEED
end

# ── audio_stream ─────────────────────────────────────────────────────────────────────────────────────────────────

# An audio_stream plays audio while it is written, e.g., by Prolog using pce_open/3. The data is raw samples in <-format, or an encoded
# file (WAV, Ogg Vorbis, MP3, FLAC, ...) if <-format is `encoded`. ->close_as_file, sent when the Prolog stream is closed, tells it the
# data has ended.

# PORT: sound.c initialiseAudioStream
@pce function initialiseAudioStream(
    as::AudioStream, format::Name, frequency::PceInt, channels::PceInt
)::status
    @assign as encoding NAME_octet
    @assign as format (isDefault(format) ? NAME_encoded : format)
    @assign as frequency (isDefault(frequency) ? toInt(44100) : frequency)
    @assign as channels (isDefault(channels) ? TWO : channels)
    @assign as volume toNum(1.0)
    @assign as low_water toNum(0.5)
    @assign as low_water_message NIL
    @assign as message NIL
    @assign as playing OFF
    as.ws_ref = nothing

    return SUCCEED
end

# PORT: sound.c unlinkAudioStream
@pce function unlinkAudioStream(as::AudioStream)::status
    ws_free_audio_stream(as)

    return SUCCEED
end

# PORT: sound.c writeAsFileAudioStream
@pce function writeAsFileAudioStream(
    as::AudioStream, where_::PceInt, data::CharArray
)::status
    return ws_write_audio_stream(as, data)
end

# PORT: sound.c appendAudioStream
@pce function appendAudioStream(as::AudioStream, data::CharArray)::status
    return ws_write_audio_stream(as, data)
end

# PORT: sound.c truncateAsFileAudioStream
@pce function truncateAsFileAudioStream(as::AudioStream)::status
    ws_clear_audio_stream(as)

    return SUCCEED
end

# PORT: sound.c closeAudioStream
@pce function closeAudioStream(as::AudioStream)::status
    ws_close_audio_stream(as)

    return SUCCEED
end

# PORT: sound.c playAudioStream
@pce function playAudioStream(as::AudioStream)::status
    as.playing == ON && return SUCCEED

    return ws_play_audio_stream(as)
end

# PORT: sound.c stopAudioStream
@pce function stopAudioStream(as::AudioStream)::status
    ws_stop_audio_stream(as)

    return SUCCEED
end

# PORT: sound.c volumeAudioStream
@pce function volumeAudioStream(as::AudioStream, volume::PceAny)::status
    @assign as volume volume
    ws_volume_audio_stream(as)

    return SUCCEED
end

# PORT: sound.c drainAudioStream
"Wait until everything written has been played."
@pce function drainAudioStream(as::AudioStream)::status
    while !onFlag(as, F_FREED | F_FREEING) && as.playing == ON &&
          ws_queued_audio_stream(as) > 0.0
        dispatchDisplayManager(TheDisplayManager(), DEFAULT, DEFAULT)
    end

    return SUCCEED
end

# PORT: sound.c getQueuedAudioStream
@pce function getQueuedAudioStream(as::AudioStream)::PceAny
    return toNum(ws_queued_audio_stream(as))
end

# PORT: sound.c T_initialiseAudioStream as T_initialiseAudioStream_sound
const T_initialiseAudioStream_sound = [
    "format=[{u8,s8,s16,s32,f32,encoded}]", "frequency=[1..]", "channels=[1..8]"
]

# PORT: sound.c T_writeAsFileAudioStream as T_writeAsFileAudioStream_sound
const T_writeAsFileAudioStream_sound = ["at=[int]", "data=char_array"]

# PORT: sound.c var_audio_stream
const var_audio_stream = vardecl[
    IV(
        NAME_format, "{u8,s8,s16,s32,f32,encoded}", IV_GET,
        NAME_format, "Format of the samples written, or encoded data"
    ),
    IV(NAME_frequency, "int", IV_GET, NAME_format, "Samples per second"),
    IV(
        NAME_channels, "int", IV_GET, NAME_format, "Number of channels: 1 is mono, 2 stereo"
    ),
    SV(
        NAME_volume,
        "0.0..1.0",
        IV_GET | IV_STORE,
        volumeAudioStream,
        NAME_volume,
        "Gain applied when playing"
    ),
    IV(
        NAME_lowWater,
        "num",
        IV_BOTH,
        NAME_action,
        "Seconds queued below which <-low_water_message runs"
    ),
    IV(
        NAME_lowWaterMessage,
        "code*",
        IV_BOTH,
        NAME_action,
        "Executed with the stream if little is queued"
    ),
    IV(
        NAME_message,
        "code*",
        IV_BOTH,
        NAME_action,
        "Executed when the data ended and is played"
    ),
    IV(
        NAME_playing,
        "bool",
        IV_GET,
        NAME_action,
        "@on between ->play and the end or ->stop"
    ),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_internal, "Window system data")
]

# PORT: sound.c send_audio_stream
const send_audio_stream = senddecl[
    SM(
        NAME_initialise, 3, T_initialiseAudioStream_sound, initialiseAudioStream,
        DEFAULT, "Create for raw samples or encoded data"
    ),
    SM(
        NAME_unlink,
        0,
        nothing,
        unlinkAudioStream,
        DEFAULT,
        "Stop playing and free the audio"
    ),
    SM(
        NAME_writeAsFile, 2, T_writeAsFileAudioStream_sound, writeAsFileAudioStream,
        NAME_stream, "Queue data; supports pce_open/3"
    ),
    SM(NAME_append, 1, "data=char_array", appendAudioStream, NAME_stream, "Queue data"),
    SM(
        NAME_truncateAsFile,
        0,
        nothing,
        truncateAsFileAudioStream,
        NAME_stream,
        "Discard the queued data"
    ),
    SM(
        NAME_closeAsFile,
        0,
        nothing,
        closeAudioStream,
        NAME_stream,
        "The data has ended; sent by pce_open/3"
    ),
    SM(NAME_close, 0, nothing, closeAudioStream, NAME_stream, "The data has ended"),
    SM(
        NAME_play,
        0,
        nothing,
        playAudioStream,
        NAME_action,
        "Start playing the queued and future data"
    ),
    SM(
        NAME_stop,
        0,
        nothing,
        stopAudioStream,
        NAME_action,
        "Stop playing and discard the queued data"
    ),
    SM(
        NAME_drain,
        0,
        nothing,
        drainAudioStream,
        NAME_action,
        "Wait until the queued data is played"
    )
]

# PORT: sound.c get_audio_stream
const get_audio_stream = getdecl[
    GM(
    NAME_queued,
    0,
    "num",
    nothing,
    getQueuedAudioStream,
    NAME_action,
    "Seconds of audio queued for playing"
),
]

# PORT: sound.c audio_stream_termnames
const audio_stream_termnames = Name[NAME_format, NAME_frequency, NAME_channels]

# PORT: sound.c audio_stream_decls
const audio_stream_decls = ClassDecl(
    var_audio_stream, send_audio_stream, get_audio_stream, nothing, 3,
    audio_stream_termnames
)

# PORT: sound.c makeClassAudioStream
@pce function makeClassAudioStream(class::Class)::status
    declareClass(class, audio_stream_decls)

    return SUCCEED
end
