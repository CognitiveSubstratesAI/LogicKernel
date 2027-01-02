# ORIGINAL: test of packages/xpce/src/sdl/sdlaudio.jl. The expected values are worked out from sdlaudio.c. The device, SDL_sound
# and files are Julia functions that note what they are given; the decoder thread runs where the test calls it.
include("booted_media.jl")
fakeable(
    :SDL_AddTimer, :SDL_ClearAudioStream, :SDL_CloseIO, :SDL_ConvertAudioSamples,
    :SDL_DestroyAudioStream,
    :SDL_FlushAudioStream, :SDL_GetAudioDeviceFormat, :SDL_GetAudioPlaybackDevices,
    :SDL_GetAudioStreamAvailable,
    :SDL_GetAudioStreamData, :SDL_GetAudioStreamDevice, :SDL_GetAudioStreamFormat,
    :SDL_GetAudioStreamQueued, :SDL_GetTicks,
    :SDL_IOFromFile, :SDL_InitSubSystem, :SDL_LoadWAV, :SDL_OpenAudioDeviceStream,
    :SDL_OpenIO, :SDL_PushEvent,
    :SDL_PutAudioStreamData, :SDL_RemoveTimer, :SDL_ResumeAudioStreamDevice, :SDL_SeekIO,
    :SDL_SetAudioStreamFormat, :SDL_SetAudioStreamGain,
    :SDL_SetError, :SDL_WasInit, :SDL_WriteIO, :SDL_free, :Sound_AvailableDecoders,
    :charArrayToFN,
    :Sound_Decode, :Sound_DecodeAll,
    :Sound_FreeSample, :Sound_GetError, :Sound_Init, :Sound_NewSample, :forwardReceiverCode,
    :hasSendMethodObject, :pceMTLock, :pceMTRelock, :pceMTUnlock, :pceMTUnlockAll, :sendPCE
)
fakeable(:decode_file)                                                # after the others: the real one is to call the fakes
const S = X.S_sdlaudio
const Spec = X.SDL_AudioSpec
const StreamP = Ptr{X.SDL_AudioStream}
const IOP = Ptr{X.SDL_IOStream}
const NO_FILE, A_FILE = IOP(C_NULL), IOP(80)
const U8, S16, F32 = X.SDL_AUDIO_U8, X.SDL_AUDIO_S16, X.SDL_AUDIO_F32

# The device: streams are the numbers 1000, 1001, ...; what was put, how much is queued, the format of what is put.
const OPENED = Any[]
const PUT = Any[]
const QUEUED = Ref(0)
const FORMAT = Ref(Spec(S16, 1, 1000))                                # 2000 bytes a second
const CLOCK = Ref(UInt64(0))
fake(:SDL_WasInit, flags -> UInt32(1))
fake(
    :SDL_OpenAudioDeviceStream,
    (dev, spec, f, u) -> (push!(OPENED, (dev, spec[])); StreamP(999 + length(OPENED)))
)
fake(:SDL_PutAudioStreamData, (s, data, n) -> (push!(PUT, collect(UInt8, data)[1:n]); true))
fake(:SDL_GetAudioStreamQueued, s -> Cint(QUEUED[]))
fake(:SDL_GetAudioStreamFormat, (s, src, dst) -> (src[]=FORMAT[]; true))
fake(:SDL_GetAudioStreamDevice, s -> UInt32(7))
fake(:SDL_GetAudioDeviceFormat, (dev, spec, frames) -> false)
fake(:SDL_GetTicks, () -> CLOCK[])
fake(:SDL_SetError, text -> (push!(ERRORS, text); false))
fake(:SDL_free, p -> (p == C_NULL || Libc.free(p); nothing))
foreach(
    f -> fakenote(f, true),
    (
        :SDL_AddTimer, :SDL_ClearAudioStream, :SDL_DestroyAudioStream,
        :SDL_FlushAudioStream, :SDL_RemoveTimer,
        :SDL_ResumeAudioStreamDevice, :SDL_SetAudioStreamGain, :Sound_FreeSample
    )
)
foreach(f -> fake(f, (args...) -> nothing), (:pceMTLock, :pceMTUnlock, :pceMTRelock))
fake(:pceMTUnlockAll, () -> 0)
fake(:Sound_GetError, () -> Cstring(C_NULL))
fake(:Sound_Init, () -> true)
"What was put into a stream since the last call."
put() = (p=copy(PUT); empty!(PUT); p)
"The code of a message is a name here; what is noted is that name and the arguments after the receiver's."
const SENT = Any[]
fake(:forwardReceiverCode, (code, rec, args...) -> (push!(SENT, (code, args...)); true))
sent() = (m=copy(SENT); empty!(SENT); m)

# One file: its bytes and the position in them.
const FILE = UInt8[]
const AT = Ref(0)
const NAMES = Any[]
fake(
    :SDL_IOFromFile, (fn, mode) -> (push!(NAMES, (fn, mode)); empty!(FILE); AT[]=0; A_FILE)
)
fake(:SDL_WriteIO, (f, data, n) -> begin
    AT[] + n > length(FILE) && resize!(FILE, AT[] + n)
    FILE[(AT[] + 1):(AT[] + n)] = data[1:n]
    AT[] += n
    return Csize_t(n)
end)
fake(:SDL_SeekIO, (f, to, whence) -> (AT[]=to; Int64(to)))
fake(:SDL_CloseIO, f -> true)

function a_sound(spec=nothing, data=UInt8[])
    s = placed(X.Sound, :ClassSound)
    s.file, s.message = X.NIL, X.NIL
    s.frequency = s.channels = s.duration = int(0)
    if spec !== nothing
        w = X.sound_data(s, true)
        w.spec, w.data, w.len, w.allocated = spec,
        collect(UInt8, data), length(data),
        length(data)
    end
    return s
end
function a_file(fn="tone.wav")
    f = placed(X.FileObj, :ClassFile)
    f.name, f.path = name(fn), X.DEFAULT
    return f
end
function a_recorder(sink=X.NIL)
    r = placed(X.AudioRecorder, :ClassAudioRecorder)
    r.sound, r.level_message, r.recording, r.sink = a_sound(), X.NIL, X.OFF, sink
    return r
end
function a_stream(format="s16"; frequency=1000, channels=1)
    as = placed(X.AudioStream, :ClassAudioStream)
    as.format, as.frequency, as.channels = name(format), int(frequency), int(channels)
    as.volume, as.low_water = X.toNum(0.5), X.toNum(1.0)
    as.low_water_message, as.message, as.playing = X.NIL, X.NIL, X.OFF
    return as
end
described(s) = (X.valInt(s.frequency), X.valInt(s.channels), X.valNum(s.duration))
media_event() = user_event(X.MY_EVENT_MEDIA)

@testset "the audio system and the media tick (sdlaudio.c:92-150)" begin
    @test X.init_audio()
    fake(:SDL_WasInit, flags -> UInt32(0))
    fake(:SDL_InitSubSystem, flags -> false)
    @test !X.ws_has_audio()
    fake(:SDL_InitSubSystem, flags -> true)
    @test X.init_audio()
    for n in (0, 2)
        fake(:SDL_GetAudioPlaybackDevices, r -> (r[]=n; Ptr{UInt32}(C_NULL)))
        @test X.ws_has_audio() == (n > 0)
    end
    fake(:SDL_WasInit, flags -> UInt32(1))

    drawn()
    X.sdl_start_media_tick()
    X.sdl_start_media_tick()                                          # one timer
    @test [(c[1], c[2]) for c in drawn()] == [(:SDL_AddTimer, 15)]
    pushed = Ref(0)
    fake(:SDL_PushEvent, e -> (pushed[] += X.event_type(e[]) == X.MY_EVENT_MEDIA; true))
    @test X.media_tick(C_NULL, UInt32(1), UInt32(15)) == 15 && pushed[] == 1
    S.ticking[] = 0
    @test X.media_tick(C_NULL, UInt32(1), UInt32(15)) == 0 && pushed[] == 1

    # SYNC 11.0.4: 1360156df: the timer is stopped, and a running tick awaited, before SDL_Quit()
    seen_in = Ref(-1)
    fake(:SDL_PushEvent, e -> (seen_in[]=S.in_tick[]; pushed[] += 1; true))
    S.ticking[] = 1
    @test X.media_tick(C_NULL, UInt32(1), UInt32(15)) == 15 && pushed[] == 2 &&
        seen_in[] == 1 && S.in_tick[] == 0
    waited = Ref(0)
    fake(:SDL_Delay, ms -> ((waited[] += ms) == 3 && (S.in_tick[] = 0); nothing))
    S.tick_timer, S.in_tick[] = 7, 1
    X.stop_media_tick()
    @test drawn() == [(:SDL_RemoveTimer, 7)] && waited[] == 3
    @test (S.tick_halted[], S.ticking[], S.tick_timer) == (1, 0, 0)
    X.sdl_start_media_tick()                                          # no timer after the halt
    @test isempty(drawn()) && S.ticking[] == 0
    S.ticking[] = 1
    @test X.media_tick(C_NULL, UInt32(1), UInt32(15)) == 0 && pushed[] == 2
    fake(:SDL_Delay, ms -> (waited[] += ms; nothing))
    waited[], S.in_tick[] = 0, 1
    X.stop_media_tick()                                               # it waits a second at most
    @test waited[] == 1000 && isempty(drawn())
    S.in_tick[], S.tick_halted[] = 0, 0
    fake(:SDL_Delay, ms -> nothing)

    ran = Ref(0)
    tick = () -> (ran[] += 1; ran[] < 2)
    X.sdl_add_media_source(tick)
    X.sdl_add_media_source(tick)
    @test length(S.media_sources) == 1
    S.ticking[] = 1
    @test X.sdl_audio_event(media_event()) && (ran[], S.ticking[]) == (1, 1)
    @test X.sdl_audio_event(media_event()) && (ran[], S.ticking[]) == (2, 0)          # nothing is active any more
    @test !X.sdl_audio_event(user_event(X.MY_EVENT_MEDIA + 1)) && ran[] == 2
    empty!(S.media_sources)
end

@testset "the slots and the WAV header (sdlaudio.c:176-193, 288-350)" begin
    s = a_sound()
    @test X.sound_data(s, false) === nothing
    X.update_sound(s)
    @test described(s) == (0, 0, 0)
    s = a_sound(Spec(S16, 2, 8000), zeros(UInt8, 16000))              # 4 bytes a frame
    X.update_sound(s)
    @test described(s) == (8000, 2, 0.5)

    hdr = zeros(UInt8, 44)
    X.wav_header(hdr, Spec(S16, 2, 8000), 1000)
    @test hdr == [
        b"RIFF"; 0x0c; 0x04; 0x00; 0x00; b"WAVEfmt "; 0x10; 0x00; 0x00; 0x00; 0x01; 0x00;
        0x02; 0x00
        0x40; 0x1f; 0x00; 0x00; 0x00; 0x7d; 0x00; 0x00; 0x04; 0x00; 0x10; 0x00; b"data";
        0xe8; 0x03; 0x00; 0x00
    ]
    X.wav_header(hdr, Spec(F32, 1, 44100), 0)
    @test hdr[21:36] ==
        [0x03, 0, 0x01, 0, 0x44, 0xac, 0, 0, 0x10, 0xb1, 0x02, 0, 0x04, 0, 0x20, 0]

    f = a_file()
    @test !X.ws_save_sound(a_sound(), f) && errors() == [(X.NAME_noData,)]
    s = a_sound(Spec(U8, 1, 8000), 1:5)
    empty!(NAMES)
    @test X.ws_save_sound(s, f) && NAMES == [("tone.wav", "wb")]
    @test length(FILE) == 49 && FILE[45:49] == 1:5 && FILE[41:44] == [5, 0, 0, 0]
    fake(:SDL_CloseIO, f -> false)
    @test !X.ws_save_sound(s, f) && first.(errors()) == [X.NAME_cannotSave]
    fake(:SDL_CloseIO, f -> true)
end

@testset "load a file (sdlaudio.c:199-282)" begin
    buffer = collect(0x01:0x08)
    smp = Ptr{X.Sound_Sample}(Libc.malloc(sizeof(X.Sound_Sample)))
    GC.@preserve buffer begin
        sample(flags) = unsafe_store!(
            smp,
            X.Sound_Sample(
                C_NULL, C_NULL, Spec(0, 0, 0), Spec(U8, 1, 4), pointer(buffer), 8, flags
            )
        )
        sample(0)
        exts = []
        fake(:Sound_NewSample, (io, ext, want, size) -> (push!(exts, (ext, size)); smp))
        fake(:Sound_DecodeAll, p -> UInt32(6))
        @test X.decode_file("a.b.ogg") == (Spec(U8, 1, 4), buffer[1:6])
        @test X.decode_file("noext") isa Tuple && exts == [("ogg", 65536), ("", 65536)]   # never NULL
        sample(X.SOUND_SAMPLEFLAG_ERROR)
        @test X.decode_file("a.ogg") == ""                             # Sound_GetError() is NULL
        sample(0)
        fake(:Sound_DecodeAll, p -> UInt32(0))
        fake(:Sound_GetError, () -> Base.unsafe_convert(Cstring, REASON))
        @test X.decode_file("a.ogg") == REASON
        fake(:Sound_GetError, () -> Cstring(C_NULL))
        fake(:Sound_NewSample, (args...) -> Ptr{X.Sound_Sample}(C_NULL))
        drawn()
        @test X.decode_file("a.ogg") == "" && isempty(drawn())        # SDL_sound disposed of the file
    end
    Libc.free(smp)
    opens = FAKES[:SDL_IOFromFile]
    fake(:SDL_IOFromFile, (fn, mode) -> NO_FILE)
    @test X.decode_file("a.ogg") == REASON

    # i18n.c charArrayToFN() is NULL for a name the locale cannot write: SDL_IOFromFile() gets the NULL and answers
    # NULL (sdlaudio.c:261,364,609)
    names = FAKES[:charArrayToFN]
    fake(:charArrayToFN, ca -> nothing)
    got = Any[]
    fake(:SDL_IOFromFile, (fn, mode) -> (push!(got, fn); NO_FILE))
    @test X.decode_file(nothing) == REASON
    @test !X.ws_save_sound(a_sound(Spec(U8, 1, 8000), 1:5), a_file()) &&
        first.(errors()) == [X.NAME_cannotSave]
    @test X.open_record_file(a_recorder(), a_file()) == NO_FILE &&
        first.(errors()) == [X.NAME_cannotRecord]
    @test got == fill(Cstring(C_NULL), 3)
    fake(:charArrayToFN, names)
    fake(:SDL_IOFromFile, opens)
    fake(:Sound_Init, () -> false)
    S.decoders_done = false
    @test !X.init_sound_decoders() && X.decode_file("a.ogg") == ""
    fake(:Sound_Init, () -> true)
    @test X.init_sound_decoders() && S.decoders_done

    # with and without SDL_sound
    fake(:decode_file, fn -> (Spec(U8, 1, 4), collect(0x01:0x06)))
    fake(
        :SDL_LoadWAV,
        (fn, spec, data, len) -> begin
            p = Ptr{UInt8}(Libc.malloc(6))
            foreach(i -> unsafe_store!(p, i, i), 1:6)
            spec[], data[], len[] = Spec(U8, 1, 4), p, 6
            return true
        end
    )
    s = a_sound(Spec(S16, 2, 8000), 1:4)
    @test X.ws_load_sound(s, a_file()) && s.ws_ref.data == 1:6 && s.ws_ref.len == 6 &&
        described(s) == (4, 1, 1.5)
    fake(:decode_file, fn -> REASON)
    fake(:SDL_LoadWAV, (args...) -> false)
    f = a_file()
    @test !X.ws_load_sound(s, f) && s.ws_ref.len == 6
    e = only(errors())
    @test (e[1], e[3]) == (X.NAME_cannotLoad, REASON) && e[2] == f
    if X.HAVE_SDL3_SOUND
        fake(:decode_file, fn -> "")
        @test !X.ws_load_sound(s, f) && only(errors())[3] == "cannot decode"
    end
end

@testset "a tone (sdlaudio.c:357-391)" begin
    s = a_sound()
    # a quarter of the sample rate: the sine is 0, 1, 0, -1; the fade is 220 samples
    @test X.ws_tone_sound(s, 11025, 0.1)
    samples = reinterpret(Int16, s.ws_ref.data)
    @test length(samples) == 4410 && samples[[1, 2, 3, 4]] == [0, 145, 0, -436]
    @test samples[[222, 224]] == [32000, -32000]                      # i = 221 and 223
    @test samples[[4406, 4408, 4410]] == [581, -290, 0]                # 4, 2 and 0 samples before the end
    @test described(s)[1:2] == (44100, 1) && described(s)[3] ≈ 0.1
    @test X.ws_tone_sound(s, 11025, 0.001)                             # 44 samples: the fade is half of them
    samples = reinterpret(Int16, s.ws_ref.data)
    @test length(samples) == 44 && samples[[2, 4]] == [1454, -4363]
    @test X.ws_tone_sound(s, 440, 2e-5) && s.ws_ref.data == [0, 0]
    @test !X.ws_tone_sound(s, 440, 1e-5) && errors() == [(X.NAME_noData,)] &&
        s.ws_ref.len == 2
end

@testset "peaks and level (sdlaudio.c:514-549, 638-650)" begin
    values = Float32[0.1, -0.5, 0.25, 0.2, 2.0, 0.0, -0.125, 0.0625]
    asked = []
    fake(
        :SDL_ConvertAudioSamples,
        (from, data, len, to, out, n) -> begin
            push!(asked, (from[], len, to[]))
            p = Ptr{Float32}(Libc.malloc(32))
            foreach(i -> unsafe_store!(p, values[i], i), 1:8)
            out[], n[] = Ptr{UInt8}(p), 32
            return true
        end
    )
    s = a_sound(Spec(S16, 2, 8000), zeros(UInt8, 16))
    peaks = fill(9.0, 3)
    @test X.ws_sound_peaks(s, 2, peaks) && peaks == [0.5, 1.0, 9.0]    # 4 frames; a level over 1 is 1
    @test asked == [(Spec(S16, 2, 8000), 16, Spec(F32, 2, 8000))]
    @test X.ws_sound_peaks(s, 3, peaks) && peaks == [0.5, 1.0, 0.125]
    @test X.ws_sound_peaks(a_sound(), 3, peaks) && peaks == [0.0, 0.0, 0.0] &&
        length(asked) == 2
    fake(:SDL_ConvertAudioSamples, (args...) -> false)
    @test !X.ws_sound_peaks(s, 3, peaks)

    @test X.recorded_level(UInt8[0x00, 0x40, 0x00, 0xc0]) == 0.5       # 16384 and -16384
    @test X.recorded_level(UInt8[0x00, 0x40, 0x7f]) == 0.5             # half a sample does not count
    @test X.recorded_level(UInt8[]) == 0.0
end

@testset "play and stop (sdlaudio.c:393-479, 1734-1790)" begin
    S.ticking[] = 0
    @test !X.ws_play_sound(a_sound(), 1.0) && errors() == [(X.NAME_noData,)]
    s, other = a_sound(Spec(U8, 1, 4), 1:3), a_sound(Spec(U8, 1, 4), 4:5)
    s.message = name("done")
    empty!(OPENED), put(), drawn()
    @test X.ws_play_sound(s, 0.5) && X.ws_play_sound(other, 1.0) && X.ws_play_sound(s, 1.0)
    @test OPENED == fill((X.SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, Spec(U8, 1, 4)), 3) &&
        put() == [1:3, 4:5, 1:3]
    d = drawn()
    @test first.(d) == [
        :SDL_SetAudioStreamGain; :SDL_FlushAudioStream; :SDL_ResumeAudioStreamDevice;
        :SDL_AddTimer
        repeat(
            [:SDL_SetAudioStreamGain, :SDL_FlushAudioStream, :SDL_ResumeAudioStreamDevice],
            2
        )
    ]
    @test d[1] == (:SDL_SetAudioStreamGain, StreamP(1000), 0.5f0)
    @test X.codeRefsObject(s) == 2 && X.ws_playing_sound(s) && X.ws_playing_sound(other)
    @test X.ws_stop_sound(s) && !X.ws_playing_sound(s) && X.ws_playing_sound(other) &&
        isempty(sent())
    @test drawn() == [
        (:SDL_DestroyAudioStream, StreamP(1002)), (:SDL_DestroyAudioStream, StreamP(1000))
    ]   # newest first
    @test X.codeRefsObject(s) == 0

    @test X.ws_play_sound(s, 1.0)
    drawn()
    fake(:SDL_GetAudioStreamQueued, p -> Cint(p == StreamP(1003) ? 0 : 5))
    @test X.sdl_audio_event(media_event()) && sent() == [(s.message, s)] &&
        !X.ws_playing_sound(s)
    @test X.ws_playing_sound(other) && S.ticking[] == 1
    fake(:SDL_GetAudioStreamQueued, p -> Cint(QUEUED[]))
    QUEUED[] = 0
    @test X.sdl_audio_event(media_event()) && isempty(sent()) && S.plays === nothing &&
        S.ticking[] == 0

    X.ws_play_sound(s, 1.0)
    X.ws_free_sound(s)
    @test S.plays === nothing && s.ws_ref === nothing
    fake(:SDL_OpenAudioDeviceStream, (args...) -> StreamP(C_NULL))
    @test !X.ws_play_sound(other, 1.0) && errors() == [(X.NAME_cannotPlay, REASON)] &&
        S.plays === nothing
    fake(
        :SDL_OpenAudioDeviceStream,
        (dev, spec, f, u) -> (push!(OPENED, (dev, spec[])); StreamP(999 + length(OPENED)))
    )
    S.ticking[] = 0
end

@testset "record (sdlaudio.c:551-787)" begin
    @test (X.ws_recording_frequency(), X.ws_recording_channels()) == (44100, 1)
    fresh = Ref(UInt8[])
    fake(:SDL_GetAudioStreamAvailable, s -> Cint(length(fresh[])))
    fake(:SDL_GetAudioStreamData, (s, buf, n) -> begin
        got = length(fresh[])
        buf[1:got] = fresh[]
        fresh[] = UInt8[]
        return Cint(got)
    end)
    loud = UInt8[0x00, 0x40, 0x00, 0xc0]
    empty!(OPENED)

    r = a_recorder()                                                   # into its sound
    r.level_message = name("level")
    @test X.ws_start_recording(r) &&
        OPENED == [(X.SDL_AUDIO_DEVICE_DEFAULT_RECORDING, Spec(S16, 1, 44100))]
    @test X.codeRefsObject(r) == 1 && S.ticking[] == 1
    X.sdl_audio_event(media_event())
    @test isempty(sent())                                              # nothing new
    fresh[] = loud
    X.sdl_audio_event(media_event())
    m = only(sent())
    @test (m[1], m[2], X.valNum(m[3])) == (r.level_message, r, 0.5) && S.ticking[] == 1
    w = r.sound.ws_ref
    @test (w.len, w.allocated, w.data[1:4]) == (4, 65536, loud) &&
        X.valNum(r.sound.duration) ≈ 2 / 44100
    fresh[] = fill(0x01, 65533)                                        # one more than there is room for
    @test X.pull_recorded(r.ws_ref) > 0.0 && (w.len, w.allocated) == (65537, 131072) &&
        w.data[1:5] == [loud; 0x01]

    first_ = a_recorder()                                              # stop the older of two
    X.ws_start_recording(first_)
    fresh[] = loud
    X.ws_stop_recording(r)
    @test r.ws_ref === nothing && S.recorders === first_.ws_ref &&
        S.recorders.next === nothing
    @test w.len == 65541 && X.codeRefsObject(r) == 0                   # the rest was pulled
    X.ws_stop_recording(first_)
    @test S.recorders === nothing && X.ws_stop_recording(first_) === nothing

    r = a_recorder(a_file("rec.wav"))                                  # into a file
    empty!(NAMES)
    @test X.ws_start_recording(r) && NAMES == [("rec.wav", "wb")] && length(FILE) == 44 &&
        r.sound.ws_ref === nothing
    @test FILE[41:44] == [0, 0, 0, 0]
    fresh[] = loud
    @test X.pull_recorded(r.ws_ref) == 0.5 && r.ws_ref.written == 4
    X.ws_stop_recording(r)
    @test length(FILE) == 48 && FILE[45:48] == loud && FILE[41:44] == [4, 0, 0, 0] &&
        FILE[5:8] == [40, 0, 0, 0]

    calls = []                                                         # into another object
    fake(
        :sendPCE,
        (o, sel, args...) -> (
            push!(calls, (sel, map(a -> X.isInteger(a) ? X.valInt(a) : str(a), args)...));
            true
        )
    )
    fake(:hasSendMethodObject, (o, sel) -> true)
    r = a_recorder(placed(X.VideoWriter, :ClassVideoWriter))
    X.ws_start_recording(r)
    fresh[] = b"ab"
    X.pull_recorded(r.ws_ref)
    @test calls == [(X.NAME_appendAudio, "ab", "s16", 44100, 1)]
    X.ws_stop_recording(r)
    @test last(calls) == (X.NAME_closeAsFile,)
    empty!(calls)
    r = a_recorder(a_stream())
    X.ws_start_recording(r)
    for text in (b"ab", b"cd")
        fresh[] = text
        X.pull_recorded(r.ws_ref)
    end
    fake(:sendPCE, (args...) -> false)
    fresh[] = b"ef"
    X.pull_recorded(r.ws_ref)
    @test calls == [(X.NAME_writeAsFile, 0, "ab"), (X.NAME_writeAsFile, 2, "cd")] &&
        r.ws_ref.written == 4
    fake(:hasSendMethodObject, (o, sel) -> false)
    fake(:sendPCE, (args...) -> error("the sink has no ->close_as_file"))
    X.ws_stop_recording(r)

    opens = FAKES[:SDL_OpenAudioDeviceStream]
    fake(:SDL_OpenAudioDeviceStream, (args...) -> StreamP(C_NULL))
    @test !X.ws_start_recording(r) && errors() == [(X.NAME_cannotRecord, REASON)] &&
        r.ws_ref === nothing
    fake(:SDL_OpenAudioDeviceStream, opens)
    S.ticking[] = 0
end

@testset "whole frames (sdlaudio.c:997-1021, 1316-1373)" begin
    a = X.astream(a_stream())
    a.stream, a.spec = StreamP(1), Spec(S16, 2, 1000)                 # 4 bytes a frame
    put()
    @test X.put_frames(a, collect(0x01:0x06)) && put() == [1:4] && a.partial_len == 2
    @test X.put_frames(a, UInt8[7]) && isempty(put()) && a.partial_len == 3
    @test X.put_frames(a, collect(0x08:0x0d)) && put() == [5:8, 9:12] &&
        a.partial_len == 1 && a.partial[1] == 13

    c = X.frame_carry()
    X.put_decoded(a, c, 4, collect(0x01:0x06))
    X.put_decoded(a, c, 4, UInt8[7])
    X.put_decoded(a, c, 4, collect(0x08:0x0d))
    @test put() == [1:4, 5:8, 9:12] && c.len == 1 && c.bytes[1] == 13
    X.put_decoded(a, c, 0, UInt8[1])
    X.put_decoded(a, c, 65, UInt8[1])
    @test isempty(put()) && c.len == 1

    @test X.sdl_data_bytes(X.CtoCharArray("ab")) == b"ab" &&
        isempty(X.sdl_data_bytes(X.CtoCharArray("")))
    wide(s) = X.WCToName(X.charW[X.charW(UInt32(c)) for c in s], length(s))
    @test X.sdl_data_bytes(wide("\u20ac")) === nothing
end

function reads(d, n)
    b, st = zeros(UInt8, n), Ref{X.SDL_IOStatus}(0)
    k = GC.@preserve b st X.dec_read(
        X.record_pointer(d), Ptr{Cvoid}(pointer(b)), Csize_t(n),
        Base.unsafe_convert(Ptr{X.SDL_IOStatus}, st)
    )
    return Int(k), b[1:Int(k)], st[]
end
seeks(d, to, whence) = X.dec_seek(X.record_pointer(d), Int64(to), whence)

@testset "the data for the decoder (sdlaudio.c:886-975, 1176-1215)" begin
    SET, CUR, END = X.SDL_IO_SEEK_SET, X.SDL_IO_SEEK_CUR, Cint(2)
    d = X.decoder()
    X.add_encoded(d, collect(0x01:0x0a))
    @test (d.len, d.allocated) == (10, 65536) && reads(d, 4) == (4, 1:4, 0)
    @test seeks(d, 2, CUR) == 6 && seeks(d, 9, SET) == 9
    @test seeks(d, 0, END) == 0 && errors() == ["cannot seek from the end of a stream"]
    @test seeks(d, -1, SET) == 0 && errors() == ["cannot seek to -1"] && d.pos == 9
    fake(:SDL_WaitCondition, (c, l) -> X.add_encoded(d, UInt8[11, 12]))       # waits for all that is asked
    @test reads(d, 4) == (4, [10, 11, 12, 11], 0)
    @test seeks(d, 16, SET) == 16
    fake(:SDL_WaitCondition, (c, l) -> (d.eof=true; nothing))
    @test reads(d, 4) == (0, UInt8[], X.SDL_IO_STATUS_EOF) && seeks(d, -1, END) == 15
    @test reads(d, 4) == (1, [12], 0) && seeks(d, 17, SET) == 0 &&
        errors() == ["cannot seek to 17"]
    d.stop = true
    @test reads(d, 1) == (0, UInt8[], X.SDL_IO_STATUS_ERROR) && seeks(d, 0, SET) == 0
    @test errors() == ["cannot seek to 0"] && X.dec_size(C_NULL) == -1 &&
        X.dec_close(C_NULL)
    X.forget_record(d)

    # more than 2*ENCODED_KEEP read: ENCODED_KEEP bytes before the position stay
    K = 256 * 1024
    data = [i % 251 % UInt8 for i in 0:(3K - 1)]
    d = X.decoder()
    X.add_encoded(d, data)
    @test d.allocated == 4K
    d.ready = true
    reads(d, 2K)
    @test (d.start, d.len) == (0, 3K)
    reads(d, 1)
    @test (d.start, d.len, d.pos) == (K + 1, 2K - 1, 2K + 1)
    @test seeks(d, K + 1, SET) == K + 1 && reads(d, 3)[2] == data[(K + 2):(K + 4)]
    X.forget_record(d)
    fake(:SDL_WaitCondition, (args...) -> error("this wait would never end"))
end

@testset "start and stop the decoder (sdlaudio.c:980-986, 1091-1170, 1206-1215)" begin
    a = X.astream(a_stream("encoded"))
    d = a.dec
    X.dec_fail(d, "x"^300)
    @test length(d.errmsg) == 255 && d.state[] == X.DEC_ERROR
    # sdlaudio.c:988: SDL_strlcpy() counts bytes and cuts inside a character
    X.dec_fail(d, "x"^254 * "€")
    @test codeunits(d.errmsg) == codeunits("x"^254 * "€")[1:255]
    S.decoders_done = false
    fake(:Sound_Init, () -> false)
    @test !X.start_decoder(a) && d.errmsg == "cannot decode"
    fake(:Sound_Init, () -> true)
    fake(:SDL_CreateThread, (args...) -> NO_THREAD)
    @test !X.start_decoder(a) && d.errmsg == REASON && d.state[] == X.DEC_ERROR
    @test X.record_of(pointer_from_objref(a)) === nothing
    started = []
    fake(
        :SDL_CreateThread,
        (f, n, data) -> (push!(started, (n, X.record_of(data) === a)); A_THREAD)
    )
    X.dec_end(a)
    @test d.eof
    @test X.start_decoder(a) && X.start_decoder(a) && started == [("xpce-decoder", true)]
    @test d.state[] == X.DEC_RUNNING && !d.eof
    X.add_encoded(d, collect(0x01:0x0a))
    reads(d, 4)
    @test X.dec_unread(a) == 6
    d.state[] = X.DEC_DONE
    @test X.dec_unread(a) == 0
    X.free_decoder(a)
    @test d.thread == NO_THREAD && d.lock == C_NULL && d.state[] == X.DEC_NONE &&
        (d.len, d.pos, d.allocated) == (0, 0, 0)
    @test X.record_of(pointer_from_objref(a)) === nothing &&
        X.record_of(pointer_from_objref(d)) === nothing
    X.dec_end(a)                                                       # no lock: nothing to do
    @test d.stop && !d.eof
end

@testset "the decoder thread (sdlaudio.c:1026-1087)" begin
    buffer = zeros(UInt8, 16)
    smp = Ptr{X.Sound_Sample}(Libc.malloc(sizeof(X.Sound_Sample)))
    steps = []                                                         # (the bytes, the flags) of each Sound_Decode()
    a = X.astream(a_stream("encoded"))
    a.stream = StreamP(1)
    thread() = GC.@preserve a X.dec_thread(X.record_pointer(a))
    GC.@preserve buffer begin
        sample(flags) = unsafe_store!(
            smp,
            X.Sound_Sample(
                C_NULL,
                C_NULL,
                Spec(0, 0, 0),
                Spec(S16, 2, 1000),
                pointer(buffer),
                16,
                flags
            )
        )
        sample(0)
        fake(:SDL_OpenIO, (iface, udata) -> X.record_of(udata) === a.dec ? A_FILE : NO_FILE)
        fake(
            :Sound_NewSample,
            (io, ext, want, size) ->
                io == A_FILE && ext == "" && size == 16384 ? smp : C_NULL
        )
        fake(:Sound_Decode, p -> begin
            bytes, flags = popfirst!(steps)
            copyto!(buffer, bytes)
            sample(flags)
            return UInt32(length(bytes))
        end)
        formats = []
        fake(:SDL_SetAudioStreamFormat, (s, from, to) -> (push!(formats, from[]); true))
        push!(steps, (0x01:0x06, 0), (0x07:0x08, X.SOUND_SAMPLEFLAG_EOF))
        QUEUED[] = 2002                                                # more than DECODE_AHEAD seconds
        waits = Ref(0)
        fake(:SDL_WaitConditionTimeout, (c, l, ms) -> (waits[] += ms; QUEUED[]=2000; true))
        put(), drawn()
        @test thread() == 0 && put() == [1:4, 5:8] && waits[] == 20 &&
            formats == [Spec(S16, 2, 1000)]
        @test a.dec.state[] == X.DEC_DONE && a.dec.ready &&
            a.dec.actual == Spec(S16, 2, 1000)
        @test first.(drawn()) == [:SDL_FlushAudioStream, :Sound_FreeSample]
        push!(steps, (0x01:0x04, X.SOUND_SAMPLEFLAG_ERROR))
        @test thread() == 0 && put() == [1:4] &&
            (a.dec.state[], a.dec.errmsg) == (X.DEC_ERROR, "cannot decode")
        @test first.(drawn()) == [:Sound_FreeSample]
        a.dec.state[] = X.DEC_RUNNING                                  # stopped while it decodes: no error
        fake(:Sound_Decode, p -> begin
            a.dec.stop = true
            sample(X.SOUND_SAMPLEFLAG_ERROR)
            return UInt32(0)
        end)
        @test thread() == 0 && a.dec.state[] == X.DEC_RUNNING
        drawn()
        a.dec.state[], a.dec.stop = X.DEC_RUNNING, true                # stopped: no error, nothing decoded
        @test thread() == 0 && isempty(put()) && a.dec.state[] == X.DEC_RUNNING
        fake(:Sound_NewSample, (args...) -> Ptr{X.Sound_Sample}(C_NULL))
        @test thread() == 0 && a.dec.state[] == X.DEC_RUNNING
        a.dec.stop = false
        @test thread() == 0 && a.dec.state[] == X.DEC_ERROR
        fake(:SDL_OpenIO, (iface, udata) -> NO_FILE)
        @test thread() == 0 && a.dec.errmsg == REASON
    end
    Libc.free(smp)
    X.forget_record(a), X.forget_record(a.dec)
    QUEUED[] = 0
end

@testset "write to a stream (sdlaudio.c:845-873, 1261-1450)" begin
    @test map(
        f -> X.sdl_audio_format(name(f)), ["u8", "s8", "s16", "s32", "f32", "encoded"]
    ) ==
        [U8, X.SDL_AUDIO_S8, S16, X.SDL_AUDIO_S32, F32, S16]
    text(s) = X.CtoCharArray(s)
    as = a_stream(; frequency=8000, channels=2)
    empty!(OPENED), put(), drawn()
    @test X.ws_queued_audio_stream(as) == 0.0 && X.ws_close_audio_stream(as) === nothing
    @test X.ws_write_audio_stream(as, text("abcdef")) && put() == [b"abcd"]
    a = as.ws_ref
    @test OPENED == [(X.SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, Spec(S16, 2, 8000))] &&
        S.astreams === a
    @test drawn() == [(:SDL_SetAudioStreamGain, StreamP(1000), 0.5f0)] &&
        X.codeRefsObject(as) == 0
    X.ws_close_audio_stream(as)
    @test a.closed && first.(drawn()) == [:SDL_FlushAudioStream]
    @test X.ws_write_audio_stream(as, text("gh")) && put() == [b"efgh"] && !a.closed &&
        length(OPENED) == 1
    QUEUED[] = 1000
    @test X.ws_queued_audio_stream(as) == 0.5
    @test !X.ws_write_audio_stream(as, X.WCToName(X.charW[X.charW(0x20ac)], 1))
    @test errors() == [(X.NAME_cannotPlay, "data is not binary")]

    # ahead of what is played: twice <-low_water, at least WRITE_AHEAD seconds
    @test X.ws_play_audio_stream(as) && as.playing == X.ON && a.referenced &&
        X.codeRefsObject(as) == 1
    X.ws_play_audio_stream(as)
    @test X.codeRefsObject(as) == 1
    for (low, queued, waits) in (
        (1.0, 4000, false),
        (1.0, 4002, true),
        (1.5, 4002, false),
        (1.5, 6002, true),
        (0.1, 4000, false)
    )
        as.low_water, QUEUED[] = X.toNum(low), queued
        @test X.must_wait(a) == waits
    end
    delays = Ref(0)
    fake(:SDL_Delay, ms -> (delays[] += ms; QUEUED[] -= 1; nothing))
    as.low_water, QUEUED[] = X.toNum(1.0), 4002
    X.wait_for_room(a)
    @test (delays[], QUEUED[]) == (20, 4000)
    QUEUED[] = 4001
    fake(:SDL_Delay, ms -> X.ws_stop_audio_stream(as))                 # stopped while it waits
    @test !X.ws_write_audio_stream(as, text("abcd")) && isempty(put()) && isempty(errors())
    @test as.playing == X.OFF && a.stream == C_NULL && X.codeRefsObject(as) == 0
    @test !X.ws_write_audio_stream(as, text("abcd")) && isempty(errors())
    # a stopped stream takes nothing and says nothing, whatever the data is (sdlaudio.c:1261-1270)
    @test !X.ws_write_audio_stream(as, X.WCToName(X.charW[X.charW(0x20ac)], 1)) &&
        isempty(errors())
    X.ws_clear_audio_stream(as)
    @test X.ws_write_audio_stream(as, text("abcd")) && put() == [b"abcd"] &&
        length(OPENED) == 2
    fake(:SDL_Delay, ms -> nothing)

    older = a
    other = a_stream()
    X.astream_data(other)
    @test S.astreams === other.ws_ref && S.astreams.next === older
    X.sdl_audio_halt()                                                 # xpce 03aa22fd6
    @test S.tick_halted[] == 1                                         # xpce 1360156df
    S.tick_halted[] = 0
    @test older.stopped && older.stream == C_NULL && other.ws_ref.stopped &&
        other.ws_ref.stream == C_NULL
    X.ws_free_audio_stream(as)
    @test S.astreams.next === nothing && as.ws_ref === nothing
    X.ws_free_audio_stream(other)
    @test S.astreams === nothing

    e = a_stream("encoded")                                            # the format the device prefers
    b = X.astream_data(e)
    @test b.encoded && X.open_device(b) && last(OPENED)[2] == Spec(F32, 2, 48000)
    X.ws_close_audio_stream(e)
    @test !X.ws_write_audio_stream(e, text("ab")) &&
        errors() == [(X.NAME_cannotPlay, "the data has ended")]
    X.close_device(b)
    fake(
        :SDL_GetAudioDeviceFormat, (dev, spec, frames) -> (spec[]=Spec(S16, 1, 22050); true)
    )
    @test X.open_device(b) && b.spec == Spec(S16, 1, 22050)
    fake(:SDL_GetAudioDeviceFormat, (dev, spec, frames) -> false)
    b.dec.thread, b.dec.state[], b.dec.len = A_THREAD, X.DEC_RUNNING, 1024 * 1024
    e.playing = X.ON
    @test !X.must_wait(b)                                              # ENCODED_AHEAD
    b.dec.len += 1
    @test X.must_wait(b)
    b.dec.thread = NO_THREAD
    X.ws_free_audio_stream(e)
end

@testset "a playing stream (sdlaudio.c:1582-1708)" begin
    as = a_stream()
    as.message, as.low_water_message = name("done"), name("low")
    @test X.ws_play_audio_stream(as)
    a = as.ws_ref
    @test X.device_latency_ms(a) == 50
    fake(
        :SDL_GetAudioDeviceFormat,
        (dev, spec, n) ->
            (spec[]=Spec(S16, 1, 48000); n === C_NULL || (n[] = 1024); dev == 7)
    )
    @test X.device_latency_ms(a) == 21

    QUEUED[] = 1998                                                    # just under <-low_water, 1 second
    @test X.tick_astream(a) && X.tick_astream(a) && sent() == [(as.low_water_message, as)]
    QUEUED[] = 2000
    @test X.tick_astream(a) && !a.low
    QUEUED[] = 0
    @test X.tick_astream(a) && sent() == [(as.low_water_message, as)]
    QUEUED[] = 2000
    X.tick_astream(a)
    X.ws_close_audio_stream(as)
    QUEUED[], CLOCK[] = 10, 900
    @test X.tick_astream(a) && isempty(sent()) && a.ended_at == 0      # no low water after the end
    QUEUED[], CLOCK[] = 0, 950
    @test X.tick_astream(a) && a.ended_at == 950
    QUEUED[] = 10
    @test X.tick_astream(a) && a.ended_at == 0
    QUEUED[], CLOCK[] = 0, 1000
    @test X.tick_astream(a) && a.ended_at == 1000
    CLOCK[] = 1041
    @test X.tick_astream(a) && isempty(sent())
    CLOCK[] = 1042                                                     # twice the latency of the device
    @test !X.tick_astream(a) && sent() == [(as.message, as)]
    @test as.playing == X.OFF && a.stream == C_NULL && !a.referenced &&
        X.codeRefsObject(as) == 0 && !a.closed
    @test !X.tick_astream(a)

    e = a_stream("encoded")
    @test X.ws_play_audio_stream(e)
    b = e.ws_ref
    b.dec.lock, b.dec.ready, b.dec.actual, b.dec.state[] = Ptr{X.SDL_Mutex}(16),
    true, Spec(S16, 2, 22050),
    X.DEC_RUNNING
    b.closed, CLOCK[] = true, UInt64(5000)                                 # closed, and still decoding
    @test X.tick_astream(b) &&
        (X.valInt(e.frequency), X.valInt(e.channels)) == (22050, 2) && b.ended_at == 0
    b.dec.state[] = X.DEC_DONE
    @test X.tick_astream(b) && b.ended_at == 5000
    b.dec.state[], b.dec.errmsg = X.DEC_ERROR, "bad data"
    @test !X.tick_astream(b) && errors() == [(X.NAME_cannotPlay, "bad data")] &&
        b.stopped && e.playing == X.OFF
    fake(:SDL_GetAudioDeviceFormat, (dev, spec, frames) -> false)
    foreach(X.ws_free_audio_stream, (as, e))
end

@testset "a device comes or goes (sdlaudio.c:1715-1731)" begin
    dm = managing()
    change(type, recording) =
        X.event_of(X.SDL_AudioDeviceEvent(type, 0, 0, 1, recording, 0, 0, 0))
    fake(:SDL_GetAudioPlaybackDevices, r -> (r[]=1; Ptr{UInt32}(C_NULL)))
    dm.audio_output = X.DEFAULT
    @test X.sdl_audio_event(change(X.SDL_EVENT_AUDIO_DEVICE_ADDED, false)) &&
        X.isDefault(dm.audio_output)
    dm.audio_output = X.OFF
    @test X.sdl_audio_event(change(X.SDL_EVENT_AUDIO_DEVICE_ADDED, true)) &&
        dm.audio_output == X.OFF
    @test X.sdl_audio_event(change(X.SDL_EVENT_AUDIO_DEVICE_ADDED, false)) &&
        dm.audio_output == X.ON
    fake(:SDL_GetAudioPlaybackDevices, r -> (r[]=0; Ptr{UInt32}(C_NULL)))
    @test X.sdl_audio_event(change(X.SDL_EVENT_AUDIO_DEVICE_REMOVED, false)) &&
        dm.audio_output == X.OFF
end
