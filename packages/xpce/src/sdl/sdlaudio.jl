# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlaudio.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Audio for class sound and class audio_recorder.  SDL calls its audio callbacks from its own thread, where we cannot run xpce code.
# Instead, a timer pushes MY_EVENT_MEDIA while sounds are playing, recorders are recording or other media sources are active.
# sdl_audio_event() handles this event in the main loop: it finishes plays whose audio was consumed, moves the recorded audio into
# the sound of each recorder and calls the tick function of the media sources registered with sdl_add_media_source(), such as
# cameras and videos.
#
# A block of bytes is a Vector{UInt8}; an SDL_AtomicInt that only we read is a Threads.Atomic. The decoder is written without
# regard to HAVE_SDL3_SOUND, which chooses in dec_write(): without the library no decoder is ever started, and the functions that
# stop, end or ask one find nothing, as C's empty ones.

# PORT: sdlaudio.c MEDIA_TICK_MS
const MEDIA_TICK_MS = 15               # poll interval

# PORT: sdlaudio.c ws_sound
mutable struct ws_sound <: WsStruct
    spec::SDL_AudioSpec                # format of data
    data::Vector{UInt8}                # samples
    len::Int                           # bytes in data
    allocated::Int                     # allocated bytes
end
ws_sound() = ws_sound(SDL_AudioSpec(0, 0, 0), UInt8[], 0, 0)

# PORT: sdlaudio.c play
mutable struct play
    next::Union{Nothing, play}
    sound::Sound                       # we hold a code reference
    stream::Ptr{SDL_AudioStream}
end

# PORT: sdlaudio.c recorder
mutable struct recorder <: WsStruct
    next::Union{Nothing, recorder}
    recorder::AudioRecorder            # we hold a code reference
    stream::Ptr{SDL_AudioStream}
    file::Ptr{SDL_IOStream}            # WAV file we record to
    written::Int                       # bytes written to the sink
end

# PORT: sdlaudio.c DECODE_AHEAD
const DECODE_AHEAD = 1.0               # seconds the decoder runs ahead
# PORT: sdlaudio.c WRITE_AHEAD
const WRITE_AHEAD = 2.0                # min. seconds before a write blocks
# PORT: sdlaudio.c ENCODED_AHEAD
const ENCODED_AHEAD = 1024 * 1024      # bytes before a write blocks
# PORT: sdlaudio.c ENCODED_KEEP
const ENCODED_KEEP = 256 * 1024        # bytes kept for seeking back

# PORT: sdlaudio.c dec_state
const dec_state = Int
# PORT: sdlaudio.c DEC_NONE
const DEC_NONE = 0                     # no decoder thread
# PORT: sdlaudio.c DEC_RUNNING
const DEC_RUNNING = 1                  # decoding
# PORT: sdlaudio.c DEC_DONE
const DEC_DONE = 2                     # all data decoded
# PORT: sdlaudio.c DEC_ERROR
const DEC_ERROR = 3                    # failed; see errmsg

# PORT: sdlaudio.c decoder
mutable struct decoder <: WsStruct
    lock::Ptr{SDL_Mutex}               # guards the fields below
    cond::Ptr{SDL_Condition}           # data, room or stop
    buf::Vector{UInt8}                 # data not yet read (and some read)
    start::Int                         # offset of buf[0] in the data
    len::Int                           # bytes in buf
    allocated::Int                     # allocated bytes of buf
    pos::Int                           # read position in the data
    eof::Bool                          # the data has ended
    stop::Bool                         # the thread must stop
    ready::Bool                        # a decoder was selected
    actual::SDL_AudioSpec              # format of the decoded data
    thread::Ptr{SDL_Thread}
    state::Threads.Atomic{dec_state}
    errmsg::String
end
decoder() = decoder(
    C_NULL, C_NULL, UInt8[], 0, 0, 0, 0, false, false, false, SDL_AudioSpec(0, 0, 0),
    C_NULL,
    Threads.Atomic{dec_state}(DEC_NONE), ""
)

# PORT: sdlaudio.c astream
mutable struct astream <: WsStruct
    next::Union{Nothing, astream}
    as::AudioStream                    # code reference while playing
    stream::Ptr{SDL_AudioStream}       # device stream, data goes in here
    spec::SDL_AudioSpec                # format of the raw data
    partial::Vector{UInt8}             # incomplete sample frame
    partial_len::Int                   # bytes in partial
    encoded::Bool                      # data is decoded by `dec`
    dec::decoder
    closed::Bool                       # the data has ended
    low::Bool                          # low_water_message was sent
    referenced::Bool                   # we hold a code reference
    stopped::Bool                      # ->stop: writes fail
    ended_at::UInt64                   # ticks when all was consumed
end
astream(as::AudioStream) = astream(
    nothing, as, C_NULL, SDL_AudioSpec(0, 0, 0), zeros(UInt8, 64), 0, false, decoder(),
    false, false, false, false, 0
)

# PORT: sdlaudio.c MAX_MEDIA_SOURCES
const MAX_MEDIA_SOURCES = 8

mutable struct sdlaudio_state
    plays::Union{Nothing, play}
    recorders::Union{Nothing, recorder}
    astreams::Union{Nothing, astream}
    media_sources::Vector{Function}
    decoders_done::Bool                # `done` of init_sound_decoders()
    const ticking::Threads.Atomic{Int} # the timer is running
    const tick_halted::Threads.Atomic{Int} # sdl_audio_halt() was called
    const in_tick::Threads.Atomic{Int} # media_tick() is running
    tick_timer::SDL_TimerID            # the timer
end
const S_sdlaudio = sdlaudio_state(
    nothing, nothing, nothing, Function[], false, Threads.Atomic{Int}(0),
    Threads.Atomic{Int}(0), Threads.Atomic{Int}(0), 0
)

"C's `SDL_GetError()` as a name."
sdl_error_name()::Name = CtoName(unsafe_string(SDL_GetError()))

# PORT: sdlaudio.c sdl_add_media_source
"Call `tick` from the media tick.  It returns true while the source needs more ticks."
function sdl_add_media_source(tick::Function)::Nothing
    any(t -> t === tick, S_sdlaudio.media_sources) && return nothing
    @pceassert length(S_sdlaudio.media_sources) < MAX_MEDIA_SOURCES
    push!(S_sdlaudio.media_sources, tick)
    return nothing
end

# PORT: sdlaudio.c init_audio
function init_audio()::Bool
    if SDL_WasInit(SDL_INIT_AUDIO) == 0 && !SDL_InitSubSystem(SDL_INIT_AUDIO)
        Cprintf("Could not initialise audio: %s\n", unsafe_string(SDL_GetError()))
        return false
    end

    return true
end

# PORT: sdlaudio.c ws_has_audio
"""
True if there is a device to play sound on.  Unlike init_audio(), it does not print a message if the audio subsystem cannot be started.
"""
function ws_has_audio()::Bool
    SDL_WasInit(SDL_INIT_AUDIO) == 0 && !SDL_InitSubSystem(SDL_INIT_AUDIO) && return false

    n = Ref{Cint}(0)
    ids = SDL_GetAudioPlaybackDevices(n)

    SDL_free(ids)

    return n[] > 0
end

# PORT: sdlaudio.c media_tick
# SYNC 11.0.4: 1360156df
"""
The timer runs in SDL's timer thread.  It must not push an event while SDL_Quit() shuts down the event queue: that may block it,
after which SDL_Quit() waits forever for the timer thread.  Therefore sdl_audio_halt() stops the timer and waits for a running
media_tick() before SDL_Quit() is called.  `in_tick` is raised before `tick_halted` is tested, so either media_tick() sees
`tick_halted` or sdl_audio_halt() sees `in_tick`.
"""
function media_tick(udata::Ptr{Cvoid}, id::SDL_TimerID, interval::UInt32)::UInt32
    S = S_sdlaudio
    rc = UInt32(0)

    Threads.atomic_add!(S.in_tick, 1)
    if S.ticking[] != 0 && S.tick_halted[] == 0
        SDL_PushEvent(
            Ref(event_of(SDL_UserEvent(MY_EVENT_MEDIA, 0, 0, 0, 0, C_NULL, C_NULL)))
        )
        rc = interval
    end
    Threads.atomic_add!(S.in_tick, -1)

    return rc
end

# PORT: sdlaudio.c sdl_start_media_tick
function sdl_start_media_tick()::Nothing
    if S_sdlaudio.tick_halted[] == 0 && Threads.atomic_cas!(S_sdlaudio.ticking, 0, 1) == 0
        S_sdlaudio.tick_timer = SDL_AddTimer(
            MEDIA_TICK_MS,
            @cfunction(media_tick, UInt32, (Ptr{Cvoid}, SDL_TimerID, UInt32)),
            C_NULL
        )
    end
    return nothing
end

# PORT: sdlaudio.c stop_media_tick
# SYNC 11.0.4: 1360156df
function stop_media_tick()::Nothing
    S = S_sdlaudio

    S.tick_halted[] = 1
    S.ticking[] = 0
    if S.tick_timer != 0
        SDL_RemoveTimer(S.tick_timer)
        S.tick_timer = 0
    end
    i = 0
    while i < 1000 && S.in_tick[] != 0
        SDL_Delay(1)
        i += 1
    end
    return nothing
end

# ── SOUND ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlaudio.c sound_data
@pce function sound_data(s::Sound, create::Bool)::Union{Nothing, ws_sound}
    if s.ws_ref === nothing && create
        s.ws_ref = ws_sound()
    end

    return s.ws_ref
end

# PORT: sdlaudio.c free_sound_data
function free_sound_data(wss::ws_sound)::Nothing
    wss.data = UInt8[]
    wss.len = wss.allocated = 0
    return nothing
end

# PORT: sdlaudio.c update_sound
"Update the slots that describe the audio of `s`"
@pce function update_sound(s::Sound)::Nothing
    wss = s.ws_ref::Union{Nothing, ws_sound}

    if wss !== nothing && wss.spec.freq > 0
        frame = SDL_AUDIO_FRAMESIZE(wss.spec)

        @assign s frequency toInt(Int(wss.spec.freq))
        @assign s channels toInt(Int(wss.spec.channels))
        @assign s duration toNum(Float64(wss.len) / frame / wss.spec.freq)
    else
        @assign s frequency ZERO
        @assign s channels ZERO
        @assign s duration ZERO
    end
end

"The bytes at `p`, which SDL allocated and gets back."
function taken_bytes(p::Ptr{UInt8}, len::Integer)::Vector{UInt8}
    data = copy(unsafe_wrap(Array, p, Int(len)))
    SDL_free(p)
    return data
end

# Decode a sound file into memory using SDL_sound, which handles WAV, MP3, Ogg Vorbis, FLAC, etc.  The decoder is chosen from the
# file extension; if that fails, SDL_sound tries all decoders.

"The text of SDL_sound's last error, \"\" if there is none: Sound_GetError() then answers NULL and C tests `err && err[0]`."
function sound_error()::String
    err = Sound_GetError()
    return err == C_NULL ? "" : unsafe_string(err)
end

# PORT: sdlaudio.c init_sound_decoders
function init_sound_decoders()::Bool
    if !S_sdlaudio.decoders_done
        S_sdlaudio.decoders_done = Sound_Init()
    end

    return S_sdlaudio.decoders_done
end

# PORT: sdlaudio.c new_sample
"""
SDL_sound's CoreAudio decoder (macOS) crashes on a NULL extension, so we pass "" if there is none.  An extension that matches no decoder
makes SDL_sound try all decoders, as NULL does.
"""
function new_sample(
    io::Ptr{SDL_IOStream}, ext::Union{Nothing, String}, bufsize::Integer
)::Ptr{Sound_Sample}
    return Sound_NewSample(io, ext !== nothing ? ext : "", C_NULL, bufsize)
end

# PORT: sdlaudio.c decode_file
"C fills in `spec`, `data` and `len`; here they are the answer, or the text of the error."
function decode_file(
    fn::Union{Nothing, String}
)::Union{String, Tuple{SDL_AudioSpec, Vector{UInt8}}}
    init_sound_decoders() || return sound_error()

    # nameToFN() is NULL for a name the locale cannot write: SDL_IOFromFile() answers NULL and sets the error
    io = SDL_IOFromFile(c_text(fn), "rb")
    io == C_NULL && return unsafe_string(SDL_GetError())

    ext = nothing
    if fn !== nothing
        dot = findlast('.', fn)
        dot !== nothing && (ext = fn[nextind(fn, dot):end])
    end
    smp = new_sample(io, ext, 65536)
    smp == C_NULL && return sound_error()

    n = Sound_DecodeAll(smp)
    sample = unsafe_load(smp)

    rc = if sample.flags & SOUND_SAMPLEFLAG_ERROR != 0 || n == 0
        sound_error()
    else
        (sample.actual, copy(unsafe_wrap(Array, Ptr{UInt8}(sample.buffer), Int(n))))
    end
    Sound_FreeSample(smp)

    return rc
end

# PORT: sdlaudio.c ws_load_sound
@pce function ws_load_sound(s::Sound, file::FileObj)::status
    fn = charArrayToFN(getOsNameFile(file))

    @static if HAVE_SDL3_SOUND
        decoded = decode_file(fn)

        if decoded isa String
            return errorPce(
                s,
                NAME_cannotLoad,
                file,
                CtoName(!isempty(decoded) ? decoded : "cannot decode")
            )
        end
        spec, data = decoded
    else
        rspec = Ref(SDL_AudioSpec(0, 0, 0))
        rdata = Ref{Ptr{UInt8}}(C_NULL)
        rlen = Ref{UInt32}(0)
        SDL_LoadWAV(c_text(fn), rspec, rdata, rlen) ||
            return errorPce(s, NAME_cannotLoad, file, sdl_error_name())
        spec, data = rspec[], taken_bytes(rdata[], rlen[])
    end

    ws_stop_sound(s)
    wss = sound_data(s, true)::ws_sound
    free_sound_data(wss)
    wss.spec = spec
    wss.data = data
    wss.len = wss.allocated = length(data)
    update_sound(s)

    return true
end

# PORT: sdlaudio.c put_le
"C gets the address of the first byte; here it is `at`, counted from 0."
function put_le(hdr::Vector{UInt8}, at::Int, v::Integer, bytes::Int)::Nothing
    for i in 0:(bytes - 1)
        hdr[at + i + 1] = ((v % UInt32) >> (8 * i)) % UInt8
    end
    return nothing
end

# PORT: sdlaudio.c WAV_HEADER_SIZE
const WAV_HEADER_SIZE = 44

# PORT: sdlaudio.c wav_header
"""
Fill the canonical 44-byte header of a WAV file holding `len` bytes of samples in `spec`.  WAV is little endian; we assume the samples
are as well.
"""
function wav_header(hdr::Vector{UInt8}, spec::SDL_AudioSpec, len::Integer)::Nothing
    bits = Int(SDL_AUDIO_BITSIZE(spec.format))
    channels = Int(spec.channels)
    rate = Int(spec.freq)

    copyto!(hdr, 1, codeunits("RIFF"))
    put_le(hdr, 4, 36 + len, 4)
    copyto!(hdr, 9, codeunits("WAVEfmt "))
    put_le(hdr, 16, 16, 4)                                 # fmt chunk size
    put_le(hdr, 20, SDL_AUDIO_ISFLOAT(spec.format) ? 3 : 1, 2)
    put_le(hdr, 22, channels, 2)
    put_le(hdr, 24, rate, 4)
    put_le(hdr, 28, div(rate * channels * bits, 8), 4)     # bytes per second
    put_le(hdr, 32, div(channels * bits, 8), 2)            # block align
    put_le(hdr, 34, bits, 2)
    copyto!(hdr, 37, codeunits("data"))
    put_le(hdr, 40, len, 4)
    return nothing
end

# PORT: sdlaudio.c ws_save_sound
"Write a WAV file"
@pce function ws_save_sound(s::Sound, file::FileObj)::status
    wss = s.ws_ref::Union{Nothing, ws_sound}

    (wss === nothing || wss.spec.freq == 0) && return errorPce(s, NAME_noData)

    fn = charArrayToFN(getOsNameFile(file))
    out = SDL_IOFromFile(c_text(fn), "wb")
    out == C_NULL && return errorPce(s, NAME_cannotSave, file, sdl_error_name())

    hdr = zeros(UInt8, WAV_HEADER_SIZE)

    wav_header(hdr, wss.spec, wss.len)

    rc =
        SDL_WriteIO(out, hdr, length(hdr)) == length(hdr) &&
        SDL_WriteIO(out, wss.data, wss.len) == wss.len
    if !SDL_CloseIO(out)
        rc = false
    end
    rc || return errorPce(s, NAME_cannotSave, file, sdl_error_name())

    return true
end

# PORT: sdlaudio.c TONE_RATE
const TONE_RATE = 44100                # samples per second
# PORT: sdlaudio.c TONE_FADE
const TONE_FADE = 0.005                # seconds; avoids clicks

# PORT: sdlaudio.c ws_tone_sound
"""
Make `s` a sine tone of `freq` Hz that lasts `secs` seconds.  It fades in and out over a few milliseconds, as a tone that starts or stops
abruptly clicks.
"""
@pce function ws_tone_sound(s::Sound, freq::Int, secs::Float64)::status
    n = trunc(Int, TONE_RATE * secs + 0.5)
    fade = trunc(Int, TONE_RATE * TONE_FADE)

    n <= 0 && return errorPce(s, NAME_noData)
    if fade > div(n, 2)
        fade = div(n, 2)
    end
    buf = Vector{Int16}(undef, n)

    for i in 0:(n - 1)
        env = 1.0

        if i < fade
            env = Float64(i) / fade
        elseif n - 1 - i < fade
            env = Float64(n - 1 - i) / fade
        end
        buf[i + 1] = trunc(
            Int16, env * 32000.0 * c_sin(2.0 * Float64(pi) * freq * i / TONE_RATE)
        )
    end

    wss = sound_data(s, true)::ws_sound
    free_sound_data(wss)
    wss.spec = SDL_AudioSpec(SDL_AUDIO_S16, 1, TONE_RATE)
    wss.data = collect(reinterpret(UInt8, buf))
    wss.len = wss.allocated = n * sizeof(Int16)
    update_sound(s)

    return true
end

# PORT: sdlaudio.c ws_play_sound
@pce function ws_play_sound(s::Sound, volume::Float64)::status
    wss = s.ws_ref::Union{Nothing, ws_sound}

    (wss === nothing || wss.len == 0) && return errorPce(s, NAME_noData)
    init_audio() || return false

    stream = SDL_OpenAudioDeviceStream(
        SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, Ref(wss.spec), C_NULL, C_NULL
    )
    stream == C_NULL && return errorPce(s, NAME_cannotPlay, sdl_error_name())

    SDL_SetAudioStreamGain(stream, Float32(volume))
    SDL_PutAudioStreamData(stream, wss.data, wss.len)
    SDL_FlushAudioStream(stream)
    SDL_ResumeAudioStreamDevice(stream)

    S_sdlaudio.plays = play(S_sdlaudio.plays, s, stream)
    addCodeReference(s)
    sdl_start_media_tick()

    return true
end

# C's `play **pp`, the address of a link: the state for `plays`, a play for its `next`.
play_at(pp::sdlaudio_state)::Union{Nothing, play} = pp.plays
play_at(pp::play)::Union{Nothing, play} = pp.next
play_at!(pp::sdlaudio_state, p::Union{Nothing, play}) = (pp.plays=p; nothing)
play_at!(pp::play, p::Union{Nothing, play}) = (pp.next=p; nothing)

# PORT: sdlaudio.c end_play
"Remove the play at `pp` from the plays.  If `finished`, run the sound's message"
function end_play(pp::Union{sdlaudio_state, play}, finished::Bool)::Nothing
    p = play_at(pp)::play
    s = p.sound

    play_at!(pp, p.next)
    SDL_DestroyAudioStream(p.stream)

    if finished && notNil(s.message) && !onFlag(s, F_FREED | F_FREEING)
        forwardReceiverCode(s.message, s, s)
    end
    delCodeReference(s)
    freeableObj(s)
    return nothing
end

# PORT: sdlaudio.c ws_stop_sound
@pce function ws_stop_sound(s::Sound)::status
    pp::Union{sdlaudio_state, play} = S_sdlaudio
    while (p = play_at(pp)) !== nothing
        if p.sound == s
            end_play(pp, false)
        else
            pp = p
        end
    end

    return true
end

# PORT: sdlaudio.c ws_playing_sound
@pce function ws_playing_sound(s::Sound)::Bool
    p = S_sdlaudio.plays
    while p !== nothing
        p.sound == s && return true
        p = p.next
    end

    return false
end

# PORT: sdlaudio.c ws_free_sound
@pce function ws_free_sound(s::Sound)::Nothing
    wss = s.ws_ref::Union{Nothing, ws_sound}

    ws_stop_sound(s)
    if wss !== nothing
        free_sound_data(wss)
        s.ws_ref = nothing
    end
end

# PORT: sdlaudio.c ws_sound_file_extensions
"Lower-case extensions of the sound files we can load"
function ws_sound_file_extensions()::Chain
    ch = Chain(answerObject(GD.ClassChain))

    @static if HAVE_SDL3_SOUND
        if init_sound_decoders()
            d = Sound_AvailableDecoders()
            while (info = unsafe_load(d)) != C_NULL
                e = unsafe_load(info).extensions
                while (ext = unsafe_load(e)) != C_NULL
                    buf = String(
                        UInt8[
                            UInt8(lowercase(Char(c))) for
                            c in first(codeunits(unsafe_string(ext)), 31)
                        ]
                    )
                    buf != "raw" && appendChain(ch, CtoName(buf))      # needs the format given
                    e += sizeof(Ptr{Cvoid})
                end
                d += sizeof(Ptr{Cvoid})
            end
        end
    else
        appendChain(ch, CtoName("wav"))
    end

    return ch
end

# PORT: sdlaudio.c ws_sound_peaks
"""
The peak level (0..1) of each of `n` equal parts of the sound, e.g., to draw its waveform.  The level is the largest absolute sample value
of all channels.
"""
@pce function ws_sound_peaks(s::Sound, n::Int, peaks::Vector{Float64})::Bool
    wss = s.ws_ref::Union{Nothing, ws_sound}

    for i in 1:n
        peaks[i] = 0.0
    end
    (wss === nothing || wss.len == 0 || n <= 0) && return true

    fspec = SDL_AudioSpec(SDL_AUDIO_F32, wss.spec.channels, wss.spec.freq)
    fdata = Ref{Ptr{UInt8}}(C_NULL)
    flen = Ref{Cint}(0)
    SDL_ConvertAudioSamples(Ref(wss.spec), wss.data, wss.len, Ref(fspec), fdata, flen) ||
        return false

    channels = Int(fspec.channels)
    samples = Ptr{Float32}(fdata[])
    nframes = div(div(Int(flen[]), sizeof(Float32)), channels)
    for f in 0:(nframes - 1)
        part = trunc(Int, Float64(f) * n / nframes)

        for c in 0:(channels - 1)
            v = abs(Float64(unsafe_load(samples, f * channels + c + 1)))

            if v > peaks[part + 1]
                peaks[part + 1] = v > 1.0 ? 1.0 : v
            end
        end
    end
    SDL_free(fdata[])

    return true
end

# ── RECORDING ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlaudio.c record_spec
const record_spec = SDL_AudioSpec(SDL_AUDIO_S16, 1, 44100)

# PORT: sdlaudio.c ws_recording_frequency
ws_recording_frequency()::Int = Int(record_spec.freq)

# PORT: sdlaudio.c ws_recording_channels
ws_recording_channels()::Int = Int(record_spec.channels)

# PORT: sdlaudio.c open_record_file
"Open the file of a recorder that records to a file and write the header.  ws_stop_recording() fills in the sizes."
@pce function open_record_file(r::AudioRecorder, file::FileObj)::Ptr{SDL_IOStream}
    fn = charArrayToFN(getOsNameFile(file))
    out = SDL_IOFromFile(c_text(fn), "wb")
    hdr = zeros(UInt8, WAV_HEADER_SIZE)

    if out == C_NULL
        errorPce(r, NAME_cannotRecord, sdl_error_name())
        return C_NULL
    end
    wav_header(hdr, record_spec, 0)
    if SDL_WriteIO(out, hdr, length(hdr)) != length(hdr)
        errorPce(r, NAME_cannotRecord, sdl_error_name())
        SDL_CloseIO(out)
        return C_NULL
    end

    return out
end

# PORT: sdlaudio.c ws_start_recording
@pce function ws_start_recording(r::AudioRecorder)::status
    file = Ptr{SDL_IOStream}(C_NULL)

    init_audio() || return false
    if instanceOfObject(r.sink, GD.ClassFile)
        file = open_record_file(r, FileObj(r.sink))
        file == C_NULL && return false
    end

    stream = SDL_OpenAudioDeviceStream(
        SDL_AUDIO_DEVICE_DEFAULT_RECORDING, Ref(record_spec), C_NULL, C_NULL
    )
    if stream == C_NULL
        file != C_NULL && SDL_CloseIO(file)
        return errorPce(r, NAME_cannotRecord, sdl_error_name())
    end

    if isNil(r.sink)
        s = r.sound
        ws_stop_sound(s)
        wss = sound_data(s, true)::ws_sound
        free_sound_data(wss)
        wss.spec = record_spec
        update_sound(s)
    end
    SDL_ResumeAudioStreamDevice(stream)

    rec = recorder(S_sdlaudio.recorders, r, stream, file, 0)
    S_sdlaudio.recorders = rec
    r.ws_ref = rec
    addCodeReference(r)
    sdl_start_media_tick()

    return true
end

# PORT: sdlaudio.c recorded_level
"RMS level (0..1) of the recorded samples in `data`"
function recorded_level(data::AbstractVector{UInt8})::Float64
    n = div(length(data), sizeof(Int16))
    samples = reinterpret(Int16, view(data, 1:(n * sizeof(Int16))))
    sum = 0.0

    for i in 1:n
        v = samples[i] / 32768.0

        sum += v * v
    end

    return n > 0 ? sqrt(sum / n) : 0.0
end

# PORT: sdlaudio.c write_to_sink
"Give the recorded bytes in `data` to the sink of the recorder"
function write_to_sink(rec::recorder, data::Vector{UInt8})::Nothing
    r = rec.recorder
    len = length(data)

    if rec.file != C_NULL
        if SDL_WriteIO(rec.file, data, len) != len
            errorPce(r, NAME_cannotRecord, sdl_error_name())
            return nothing
        end
    else
        str = PceString()

        str_set_n_ascii(str, len, data)
        ca = StringToScratchCharArray(str)
        rc = if instanceOfObject(r.sink, GD.ClassVideoWriter)
            sendPCE(
                r.sink, NAME_appendAudio, ca, NAME_s16, toInt(Int(record_spec.freq)),
                toInt(Int(record_spec.channels))
            )
        else
            sendPCE(r.sink, NAME_writeAsFile, toInt(rec.written), ca)
        end
        doneScratchCharArray(ca)
        rc || return nothing
    end
    rec.written += len
    return nothing
end

# PORT: sdlaudio.c pull_recorded
"""
Move the audio recorded by `rec` into the sound of its recorder or its sink and return the RMS level (0..1) of the new audio, or -1 if
there is none.
"""
function pull_recorded(rec::recorder)::Float64
    r = rec.recorder
    avail = Int(SDL_GetAudioStreamAvailable(rec.stream))

    avail <= 0 && return -1.0

    if notNil(r.sink)
        buf = Vector{UInt8}(undef, avail)

        got = Int(SDL_GetAudioStreamData(rec.stream, buf, avail))
        got > 0 || return -1.0
        resize!(buf, got)
        level = recorded_level(buf)
        write_to_sink(rec, buf)

        return level
    end

    s = r.sound
    wss = sound_data(s, true)::ws_sound
    if wss.len + avail > wss.allocated
        size = wss.allocated != 0 ? wss.allocated : 65536

        while size < wss.len + avail
            size *= 2
        end
        resize!(wss.data, size)
        wss.allocated = size
    end

    got = Int(
        SDL_GetAudioStreamData(
            rec.stream, view(wss.data, (wss.len + 1):(wss.len + avail)), avail
        )
    )
    got <= 0 && return -1.0
    level = recorded_level(view(wss.data, (wss.len + 1):(wss.len + got)))
    wss.len += got
    update_sound(s)

    return level
end

# PORT: sdlaudio.c close_sink
"Finish the sink: complete the WAV header of a file or tell another sink the data ended."
function close_sink(rec::recorder)::Nothing
    r = rec.recorder

    if rec.file != C_NULL
        hdr = zeros(UInt8, WAV_HEADER_SIZE)
        len = min(rec.written, 0xffffffff - WAV_HEADER_SIZE)

        wav_header(hdr, record_spec, len)
        if SDL_SeekIO(rec.file, 0, SDL_IO_SEEK_SET) != 0 ||
            SDL_WriteIO(rec.file, hdr, length(hdr)) != length(hdr)
            errorPce(r, NAME_cannotRecord, sdl_error_name())
        end
        SDL_CloseIO(rec.file) || errorPce(r, NAME_cannotRecord, sdl_error_name())
        rec.file = C_NULL
    elseif notNil(r.sink) && hasSendMethodObject(r.sink, NAME_closeAsFile)
        sendPCE(r.sink, NAME_closeAsFile)
    end
    return nothing
end

# PORT: sdlaudio.c ws_stop_recording
@pce function ws_stop_recording(r::AudioRecorder)::Nothing
    rec = r.ws_ref::Union{Nothing, recorder}

    rec === nothing && return nothing
    pull_recorded(rec)
    close_sink(rec)

    if S_sdlaudio.recorders === rec
        S_sdlaudio.recorders = rec.next
    else
        rp = S_sdlaudio.recorders
        while rp !== nothing
            if rp.next === rec
                rp.next = rec.next
                break
            end
            rp = rp.next
        end
    end

    SDL_DestroyAudioStream(rec.stream)
    r.ws_ref = nothing
    delCodeReference(r)
end

# ── AUDIO STREAM ────────────────────────────────────────────────────────────────────────────────────────

# An audio_stream feeds the data written to it into a device stream.  Raw samples go in directly.  Encoded data is decoded by a
# thread of its own using SDL_sound: SDL_sound reads from an SDL_IOStream, which we implement on a buffer of the data written.
# Reading blocks until more data is written or the data ends, so any decoder sees an ordinary stream.  The thread never touches
# xpce objects: the tick reports its state.
#
# A write blocks while the stream is playing and far ahead of what is played, so a producer, e.g., copy_stream_data/2 from an HTTP
# stream, cannot fill memory.

# PORT: sdlaudio.c sdl_audio_format
@pce function sdl_audio_format(name::PceAny)::SDL_AudioFormat
    name == NAME_u8 && return SDL_AUDIO_U8
    name == NAME_s8 && return SDL_AUDIO_S8
    name == NAME_s32 && return SDL_AUDIO_S32
    name == NAME_f32 && return SDL_AUDIO_F32

    return SDL_AUDIO_S16
end

# PORT: sdlaudio.c queued_seconds
"Seconds of audio in the device stream that are not yet played"
function queued_seconds(a::astream)::Float64
    src = Ref(SDL_AudioSpec(0, 0, 0))

    a.stream == C_NULL && return 0.0

    bytes = Int(SDL_GetAudioStreamQueued(a.stream))
    (bytes <= 0 || !SDL_GetAudioStreamFormat(a.stream, src, C_NULL)) && return 0.0

    rate = SDL_AUDIO_FRAMESIZE(src[]) * Int(src[].freq)

    return rate > 0 ? Float64(bytes) / rate : 0.0
end

# ── DECODER ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlaudio.c dec_read
"""
Read as from a file: wait until `size` bytes are available, unless the data ends.  A decoder that gets less returns partial sample frames.
"""
function dec_read(
    udata::Ptr{Cvoid}, ptr::Ptr{Cvoid}, size::Csize_t, status::Ptr{SDL_IOStatus}
)::Csize_t
    d = record_of(udata)::decoder
    n = 0

    SDL_LockMutex(d.lock)
    while !d.stop && !d.eof && d.pos + Int(size) > d.start + d.len
        SDL_WaitCondition(d.cond, d.lock)
    end

    if d.stop
        unsafe_store!(status, SDL_IO_STATUS_ERROR)
    else
        avail = d.start + d.len - d.pos

        if avail == 0
            unsafe_store!(status, SDL_IO_STATUS_EOF)
        else
            n = Int(size) < avail ? Int(size) : avail
            buf = d.buf
            GC.@preserve buf unsafe_copyto!(
                Ptr{UInt8}(ptr), pointer(buf, d.pos - d.start + 1), n
            )
            d.pos += n
            if d.ready                                     # drop what we will not seek to
                done = d.pos - d.start

                if done > 2 * ENCODED_KEEP
                    drop = done - ENCODED_KEEP
                    copyto!(buf, 1, buf, drop + 1, d.len - drop)
                    d.len -= drop
                    d.start += drop
                end
            end
            SDL_BroadcastCondition(d.cond)                 # room for a blocked writer
        end
    end
    SDL_UnlockMutex(d.lock)

    return n
end

# PORT: sdlaudio.c dec_seek
"""
Seek within the data we have.  Seeking forward waits for the data.  The size of the data is unknown, so we cannot seek from the end.
"""
function dec_seek(udata::Ptr{Cvoid}, offset::Int64, whence::SDL_IOWhence)::Int64
    d = record_of(udata)::decoder

    SDL_LockMutex(d.lock)
    if whence == SDL_IO_SEEK_SET
        to = offset
    elseif whence == SDL_IO_SEEK_CUR
        to = d.pos + offset
    elseif d.eof
        to = d.start + d.len + offset
    else
        SDL_UnlockMutex(d.lock)
        return SDL_SetError("cannot seek from the end of a stream")
    end
    while !d.stop && !d.eof && to > d.start + d.len
        SDL_WaitCondition(d.cond, d.lock)
    end
    if d.stop || to < d.start || to > d.start + d.len
        SDL_UnlockMutex(d.lock)
        return SDL_SetError(string("cannot seek to ", to))
    end
    d.pos = to
    SDL_UnlockMutex(d.lock)

    return to
end

# PORT: sdlaudio.c dec_size
dec_size(udata::Ptr{Cvoid})::Int64 = -1    # unknown

# PORT: sdlaudio.c dec_close
dec_close(udata::Ptr{Cvoid})::Bool = true  # the decoder is freed by us

"The first `size - 1` bytes of `s`: what SDL_strlcpy() leaves in an array of `size` characters."
strlcpy_text(s::String, size::Int)::String =
    ncodeunits(s) < size ? s : String(codeunits(s)[1:(size - 1)])

# PORT: sdlaudio.c dec_fail
function dec_fail(d::decoder, msg::String)::Nothing
    d.errmsg = strlcpy_text(!isempty(msg) ? msg : "cannot decode", 256)
    d.state[] = DEC_ERROR
    return nothing
end

# PORT: sdlaudio.c frame_carry
"SDL only accepts whole sample frames.  If a decoder returns part of a frame anyway, we keep it for the next call."
mutable struct frame_carry
    const bytes::Vector{UInt8}
    len::Int
end
frame_carry() = frame_carry(zeros(UInt8, 64), 0)

# PORT: sdlaudio.c put_decoded
function put_decoded(
    a::astream, c::frame_carry, frame::Int, data::AbstractVector{UInt8}
)::Nothing
    (frame <= 0 || frame > length(c.bytes)) && return nothing

    at = 0                             # C moves `data`
    len = length(data)
    if c.len > 0
        n = min(frame - c.len, len)
        copyto!(c.bytes, c.len + 1, data, 1, n)
        c.len += n
        at += n
        len -= n
        c.len < frame && return nothing
        SDL_PutAudioStreamData(a.stream, c.bytes, frame)
        c.len = 0
    end

    whole = len - len % frame
    whole > 0 && SDL_PutAudioStreamData(a.stream, view(data, (at + 1):(at + whole)), whole)
    copyto!(c.bytes, 1, data, at + whole + 1, len - whole)
    c.len = len - whole
    return nothing
end

# PORT: sdlaudio.c dec_thread
"The decoder thread. Its waiting calls are `gc_safe`, see the block S13X32 of headers.jl."
function dec_thread(udata::Ptr{Cvoid})::Cint
    a = record_of(udata)::astream
    d = a.dec
    iface = SDL_IOStreamInterface(
        sizeof(SDL_IOStreamInterface),     # version, set by SDL_INIT_INTERFACE()
        @cfunction(dec_size, Int64, (Ptr{Cvoid},)),
        @cfunction(dec_seek, Int64, (Ptr{Cvoid}, Int64, SDL_IOWhence)),
        @cfunction(dec_read, Csize_t, (Ptr{Cvoid}, Ptr{Cvoid}, Csize_t, Ptr{SDL_IOStatus})),
        C_NULL,
        C_NULL,
        @cfunction(dec_close, Bool, (Ptr{Cvoid},))
    )

    io = SDL_OpenIO(Ref(iface), record_pointer(d))
    if io == C_NULL
        dec_fail(d, unsafe_string(SDL_GetError()))
        return 0
    end

    smp = new_sample(io, nothing, 16384)
    if smp == C_NULL                   # disposed of `io`
        d.stop || dec_fail(d, sound_error())
        return 0
    end

    actual = unsafe_load(smp).actual
    SDL_SetAudioStreamFormat(a.stream, Ref(actual), C_NULL)
    SDL_LockMutex(d.lock)
    d.actual = actual
    d.ready = true
    SDL_UnlockMutex(d.lock)

    frame = SDL_AUDIO_FRAMESIZE(actual)
    carry = frame_carry()

    while true
        SDL_LockMutex(d.lock)          # do not run too far ahead
        while !d.stop && queued_seconds(a) > DECODE_AHEAD
            SDL_WaitConditionTimeout(d.cond, d.lock, 20)
        end
        stop = d.stop
        SDL_UnlockMutex(d.lock)
        stop && break

        n = Int(Sound_Decode(smp))
        sample = unsafe_load(smp)
        n > 0 &&
            put_decoded(a, carry, frame, unsafe_wrap(Array, Ptr{UInt8}(sample.buffer), n))
        if sample.flags & SOUND_SAMPLEFLAG_ERROR != 0
            d.stop || dec_fail(d, sound_error())
            break
        end
        if sample.flags & SOUND_SAMPLEFLAG_EOF != 0
            SDL_FlushAudioStream(a.stream)
            d.state[] = DEC_DONE
            break
        end
    end
    Sound_FreeSample(smp)              # also closes `io`

    return 0
end

# PORT: sdlaudio.c start_decoder
function start_decoder(a::astream)::Bool
    d = a.dec

    d.thread != C_NULL && return true
    if !init_sound_decoders()
        dec_fail(d, sound_error())
        return false
    end
    if d.lock == C_NULL
        d.lock = SDL_CreateMutex()
        d.cond = SDL_CreateCondition()
    end
    d.start = d.pos = 0
    d.len = 0
    d.eof = d.stop = d.ready = false
    d.state[] = DEC_RUNNING
    d.thread = SDL_CreateThread(
        @cfunction(dec_thread, Cint, (Ptr{Cvoid},)), "xpce-decoder", record_pointer(a)
    )
    if d.thread == C_NULL
        forget_record(a)               # no thread will read it
        dec_fail(d, unsafe_string(SDL_GetError()))
        return false
    end

    return true
end

# PORT: sdlaudio.c stop_decoder
"Stop the decoder thread and discard the data that was written"
function stop_decoder(a::astream)::Nothing
    d = a.dec

    if d.thread != C_NULL
        SDL_LockMutex(d.lock)
        d.stop = true
        SDL_BroadcastCondition(d.cond)
        SDL_UnlockMutex(d.lock)
        SDL_WaitThread(d.thread, C_NULL)
        d.thread = C_NULL
        forget_record(a)
        forget_record(d)
    end
    d.len = 0
    d.start = d.pos = 0
    d.state[] = DEC_NONE
    return nothing
end

# PORT: sdlaudio.c free_decoder
function free_decoder(a::astream)::Nothing
    d = a.dec

    stop_decoder(a)
    if d.lock != C_NULL
        SDL_DestroyCondition(d.cond)
        SDL_DestroyMutex(d.lock)
        d.lock = C_NULL
        d.cond = C_NULL
    end
    d.buf = UInt8[]
    d.allocated = 0
    return nothing
end

# PORT: sdlaudio.c dec_unread
"Bytes written that the decoder did not read yet, or 0 if it does not read any more."
function dec_unread(a::astream)::Int
    d = a.dec
    n = 0

    if d.thread != C_NULL && d.state[] == DEC_RUNNING
        SDL_LockMutex(d.lock)
        n = d.start + d.len - d.pos
        SDL_UnlockMutex(d.lock)
    end

    return n
end

# PORT: sdlaudio.c dec_write
"Add data for the decoder"
function dec_write(a::astream, bytes::Vector{UInt8})::Bool
    HAVE_SDL3_SOUND || return SDL_SetError("encoded data requires SDL3_sound")

    start_decoder(a) || return false
    add_encoded(a.dec, bytes)
    return true
end
"The part of dec_write() after the decoder is started. C has a branch for a failed SDL_realloc()."
function add_encoded(d::decoder, bytes::Vector{UInt8})::Nothing
    len = length(bytes)

    SDL_LockMutex(d.lock)
    if d.len + len > d.allocated
        size = d.allocated != 0 ? d.allocated : 65536

        while size < d.len + len
            size *= 2
        end
        resize!(d.buf, size)
        d.allocated = size
    end
    copyto!(d.buf, d.len + 1, bytes, 1, len)
    d.len += len
    SDL_BroadcastCondition(d.cond)
    SDL_UnlockMutex(d.lock)
    return nothing
end

# PORT: sdlaudio.c dec_end
function dec_end(a::astream)::Nothing
    d = a.dec

    if d.lock != C_NULL
        SDL_LockMutex(d.lock)
        d.eof = true
        SDL_BroadcastCondition(d.cond)
        SDL_UnlockMutex(d.lock)
    end
    return nothing
end

# PORT: sdlaudio.c astream_data
"""
The SDL data of `as`.  It lives as long as `as`.  The device stream is opened by open_device() on the first write or ->play and closed when
the stream finished playing or is stopped.
"""
@pce function astream_data(as::AudioStream)::astream
    a = as.ws_ref::Union{Nothing, astream}

    if a === nothing
        a = astream(as)
        a.encoded = as.format == NAME_encoded
        a.next = S_sdlaudio.astreams
        S_sdlaudio.astreams = a
        as.ws_ref = a
    end

    return a
end

# PORT: sdlaudio.c open_device
"""
Open the device stream of `a`, paused.  The stream of encoded data takes the format the device prefers until the decoder sets the format of
the data.
"""
function open_device(a::astream)::Bool
    as = a.as

    a.stream != C_NULL && return true
    init_audio() || return false

    spec = Ref(SDL_AudioSpec(0, 0, 0))
    if a.encoded
        if !SDL_GetAudioDeviceFormat(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, spec, C_NULL)
            spec[] = SDL_AudioSpec(SDL_AUDIO_F32, 2, 48000)
        end
    else
        spec[] = SDL_AudioSpec(
            sdl_audio_format(as.format), valInt(as.channels), valInt(as.frequency)
        )
    end

    stream = SDL_OpenAudioDeviceStream(
        SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, spec, C_NULL, C_NULL
    )
    if stream == C_NULL
        errorPce(as, NAME_cannotPlay, sdl_error_name())
        return false
    end
    SDL_SetAudioStreamGain(stream, Float32(valNum(as.volume)))
    a.stream = stream
    a.spec = spec[]
    a.ended_at = 0

    return true
end

# PORT: sdlaudio.c close_device
"Close the device stream and discard all data.  For encoded data, the next write starts a new file."
function close_device(a::astream)::Nothing
    free_decoder(a)
    if a.stream != C_NULL
        SDL_DestroyAudioStream(a.stream)
        a.stream = C_NULL
    end
    a.partial_len = 0
    a.closed = false
    a.low = false
    return nothing
end

# PORT: sdlaudio.c sdl_data_bytes
"""
Get the bytes of `data`.  Data written using pce_open/3 on an audio_stream is an 8-bit string.  A wide string must hold bytes; NULL if it
does not. C answers the address, the length and what must be freed; here it is a vector of its own.
"""
@pce function sdl_data_bytes(data::CharArray)::Union{Nothing, Vector{UInt8}}
    str = data.data

    str.s_size == 0 && return UInt8[]  # an empty string may hold no text at all
    isstrA(str) &&
        return Vector{UInt8}(str.s_textA[(str.offset + 1):(str.offset + str.s_size)])

    buf = Vector{UInt8}(undef, str.s_size)
    for i in 0:(str.s_size - 1)
        c = Int(str_fetch(str, i))

        c > 0xff && return nothing
        buf[i + 1] = c
    end

    return buf
end

# PORT: sdlaudio.c put_frames
"""
Put the bytes into the device stream.  SDL only accepts whole sample frames, while data may be written in arbitrary pieces, so we keep an
incomplete frame for the next write.
"""
function put_frames(a::astream, bytes::Vector{UInt8})::Bool
    frame = SDL_AUDIO_FRAMESIZE(a.spec)
    at = 0                             # C moves `bytes`
    len = length(bytes)

    if a.partial_len > 0
        n = min(frame - a.partial_len, len)

        copyto!(a.partial, a.partial_len + 1, bytes, 1, n)
        a.partial_len += n
        at += n
        len -= n
        a.partial_len < frame && return true
        a.partial_len = 0
        SDL_PutAudioStreamData(a.stream, a.partial, frame) || return false
    end

    whole = len - len % frame
    if whole > 0 &&
        !SDL_PutAudioStreamData(a.stream, view(bytes, (at + 1):(at + whole)), whole)
        return false
    end
    copyto!(a.partial, 1, bytes, at + whole + 1, len - whole)
    a.partial_len = len - whole

    return true
end

# PORT: sdlaudio.c must_wait
"True if a write must wait: the stream is playing and far ahead"
function must_wait(a::astream)::Bool
    as = a.as

    (as.playing != ON || a.stream == C_NULL || a.stopped) && return false
    a.encoded && return dec_unread(a) > ENCODED_AHEAD

    ahead = 2 * valNum(as.low_water)
    if ahead < WRITE_AHEAD
        ahead = WRITE_AHEAD
    end
    return queued_seconds(a) > ahead
end

# PORT: sdlaudio.c wait_for_room
"""
Wait until we may write.  We release the xpce lock while waiting, so the GUI and the tick continue while a producer thread waits.  They may
stop the stream or close its device meanwhile.  The caller holds a code reference to `as`, so `a` stays.
"""
function wait_for_room(a::astream)::Nothing
    while must_wait(a)
        locks = pceMTUnlockAll()

        SDL_Delay(10)
        pceMTRelock(locks)
    end
    return nothing
end

# PORT: sdlaudio.c ws_write_audio_stream
@pce function ws_write_audio_stream(as::AudioStream, data::CharArray)::status
    a = astream_data(as)

    a.stopped && return false          # silent: stopping is normal
    a.encoded && a.closed &&
        return errorPce(as, NAME_cannotPlay, CtoName("the data has ended"))
    bytes = sdl_data_bytes(data)
    bytes === nothing && return errorPce(as, NAME_cannotPlay, CtoName("data is not binary"))

    addCodeReference(as)
    wait_for_room(a)
    if a.stopped
        delCodeReference(as)
        return false
    elseif !open_device(a)
        rc = SDL_SetError("cannot open the audio device")
    else
        a.low = false                  # new data answers low_water_message
        if a.encoded
            rc = dec_write(a, bytes)
        else
            a.closed = false
            rc = put_frames(a, bytes)
        end
    end

    rc || errorPce(as, NAME_cannotPlay, sdl_error_name())
    delCodeReference(as)

    return rc
end

# PORT: sdlaudio.c ws_close_audio_stream
@pce function ws_close_audio_stream(as::AudioStream)::Nothing
    a = as.ws_ref::Union{Nothing, astream}

    if a !== nothing && a.stream != C_NULL
        a.closed = true
        if a.encoded
            dec_end(a)
        else
            SDL_FlushAudioStream(a.stream)
        end
    end
end

# PORT: sdlaudio.c ws_clear_audio_stream
"Discard all data, as for a new file.  Sent by pce_open/3 for mode `write`."
@pce function ws_clear_audio_stream(as::AudioStream)::Nothing
    a = as.ws_ref::Union{Nothing, astream}

    if a !== nothing
        a.stopped = false
        a.encoded && stop_decoder(a)
        a.stream != C_NULL && SDL_ClearAudioStream(a.stream)
        a.partial_len = 0
        a.closed = false
        a.low = false
    end
end

# PORT: sdlaudio.c ws_play_audio_stream
@pce function ws_play_audio_stream(as::AudioStream)::status
    a = astream_data(as)

    a.stopped = false
    open_device(a) || return false
    SDL_ResumeAudioStreamDevice(a.stream)
    @assign as playing ON
    a.low = false
    if !a.referenced
        addCodeReference(as)
        a.referenced = true
    end
    sdl_start_media_tick()

    return true
end

# PORT: sdlaudio.c end_astream
"""
No longer playing.  We close the device, as a sound does after it is played.  A new write or ->play opens it again.  May free `as` if we
held the last reference.
"""
@pce function end_astream(as::AudioStream, a::astream)::Nothing
    referenced = a.referenced

    close_device(a)
    a.referenced = false
    @assign as playing OFF
    if referenced
        delCodeReference(as)
        freeableObj(as)
    end
end

# PORT: sdlaudio.c ws_stop_audio_stream
"""
Stop playing and discard the data.  Writes fail until ->play or ->truncate_as_file, so a producer such as copy_stream_data/2 ends.
"""
@pce function ws_stop_audio_stream(as::AudioStream)::Nothing
    a = astream_data(as)

    a.stopped = true
    end_astream(as, a)
end

# PORT: sdlaudio.c ws_volume_audio_stream
@pce function ws_volume_audio_stream(as::AudioStream)::Nothing
    a = as.ws_ref::Union{Nothing, astream}

    if a !== nothing && a.stream != C_NULL
        SDL_SetAudioStreamGain(a.stream, Float32(valNum(as.volume)))
    end
end

# PORT: sdlaudio.c ws_queued_audio_stream
@pce function ws_queued_audio_stream(as::AudioStream)::Float64
    a = as.ws_ref::Union{Nothing, astream}

    return a !== nothing ? queued_seconds(a) : 0.0
end

# PORT: sdlaudio.c ws_free_audio_stream
@pce function ws_free_audio_stream(as::AudioStream)::Nothing
    a = as.ws_ref::Union{Nothing, astream}

    if a !== nothing
        if S_sdlaudio.astreams === a
            S_sdlaudio.astreams = a.next
        else
            ap = S_sdlaudio.astreams
            while ap !== nothing
                if ap.next === a
                    ap.next = a.next
                    break
                end
                ap = ap.next
            end
        end
        as.ws_ref = nothing
        close_device(a)
        a.referenced && delCodeReference(as)
    end
end

# PORT: sdlaudio.c sdl_audio_halt
# SYNC: 11.1.0 xpce 03aa22fd6
"""
Called on halt before SDL_Quit(), which destroys the device streams. A producer thread may be waiting in wait_for_room() without the xpce
lock. Stopping the streams makes it leave without using the device stream.
"""
function sdl_audio_halt()::Nothing
    pceMTLock()
    a = S_sdlaudio.astreams
    while a !== nothing
        a.stopped = true
        close_device(a)
        a = a.next
    end
    pceMTUnlock()
    stop_media_tick()
    return nothing
end

# PORT: sdlaudio.c device_latency_ms
"Milliseconds of audio the device buffers.  When the stream is empty, the device still has to play this."
function device_latency_ms(a::astream)::UInt64
    spec = Ref(SDL_AudioSpec(0, 0, 0))
    frames = Ref{Cint}(0)

    if SDL_GetAudioDeviceFormat(SDL_GetAudioStreamDevice(a.stream), spec, frames) &&
        spec[].freq > 0 && frames[] > 0
        return div(UInt64(frames[]) * 1000, UInt64(spec[].freq))
    end

    return 50
end

# PORT: sdlaudio.c astream_finished
"""
The data has ended and is played.  For encoded data, it has ended when it is all decoded.  After the stream is empty, we wait for the
device to play what it buffered: closing it discards that.
"""
function astream_finished(a::astream)::Bool
    if a.encoded
        a.dec.state[] != DEC_DONE && return false
    elseif !a.closed
        return false
    end

    if SDL_GetAudioStreamQueued(a.stream) > 0
        a.ended_at = 0
        return false
    end

    now = SDL_GetTicks()
    if a.ended_at == 0
        a.ended_at = now
    end

    return now >= a.ended_at + 2 * device_latency_ms(a)
end

# PORT: sdlaudio.c update_encoded_format
"Once the decoder knows the format of the data, set <-frequency and <-channels."
function update_encoded_format(a::astream)::Nothing
    as = a.as

    a.dec.lock == C_NULL && return nothing
    SDL_LockMutex(a.dec.lock)
    ready = a.dec.ready
    src = a.dec.actual
    SDL_UnlockMutex(a.dec.lock)

    if ready
        valInt(as.frequency) != src.freq && @assign as frequency toInt(Int(src.freq))
        valInt(as.channels) != src.channels && @assign as channels toInt(Int(src.channels))
    end
    return nothing
end

# PORT: sdlaudio.c tick_astream
"""
Called from the tick for a playing stream.  Reports decoder errors, sends low_water_message if the queue is below <-low_water while the data
has not ended, once until data is written or the queue was above <-low_water, and <-message after the data ended and was played.  Returns
false if the stream is no longer playing.
"""
function tick_astream(a::astream)::Bool
    as = a.as

    (as.playing != ON || a.stream == C_NULL) && return false
    if a.encoded && a.dec.state[] == DEC_ERROR
        msg = a.dec.errmsg

        addCodeReference(as)
        ws_stop_audio_stream(as)
        errorPce(as, NAME_cannotPlay, CtoName(msg))
        delCodeReference(as)
        freeableObj(as)
        return false
    end
    a.encoded && update_encoded_format(a)
    if astream_finished(a)
        addCodeReference(as)
        @assign as playing OFF
        notNil(as.message) && forwardReceiverCode(as.message, as, as)
        as.ws_ref === a && end_astream(as, a)
        delCodeReference(as)
        freeableObj(as)
        return false
    end
    if !a.closed
        if queued_seconds(a) < valNum(as.low_water)
            if !a.low
                a.low = true
                notNil(as.low_water_message) &&
                    forwardReceiverCode(as.low_water_message, as, as)
            end
        else
            a.low = false
        end
    end

    return true
end

# ── THE TICK ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlaudio.c sdl_audio_device_event
"""
A playback device was added or removed: update display_manager<-audio_output.  These events only arrive after <-audio_output started the
audio subsystem.
"""
function sdl_audio_device_event(event::SDL_Event)::Bool
    type = event_type(event)
    type != SDL_EVENT_AUDIO_DEVICE_ADDED && type != SDL_EVENT_AUDIO_DEVICE_REMOVED &&
        return false

    if !event_as(SDL_AudioDeviceEvent, event).recording
        pceMTLock()
        dm = TheDisplayManager()
        if notDefault(dm.audio_output)
            @assign dm audio_output (ws_has_audio() ? ON : OFF)
        end
        pceMTUnlock()
    end

    return true
end

# PORT: sdlaudio.c sdl_audio_event
function sdl_audio_event(event::SDL_Event)::Bool
    S = S_sdlaudio
    sdl_audio_device_event(event) && return true
    event_type(event) != MY_EVENT_MEDIA && return false

    pceMTLock()
    pp::Union{sdlaudio_state, play} = S
    while (p = play_at(pp)) !== nothing
        if SDL_GetAudioStreamQueued(p.stream) == 0
            end_play(pp, true)         # may run code that adds plays
        else
            pp = p
        end
    end

    rec = S.recorders
    while rec !== nothing
        next = rec.next                # level message may stop it
        r = rec.recorder
        level = pull_recorded(rec)

        level >= 0.0 && notNil(r.level_message) &&
            forwardReceiverCode(r.level_message, r, r, toNum(level))
        rec = next
    end

    streaming = false
    a = S.astreams
    while a !== nothing
        anext = a.next                 # messages may free `a`

        tick_astream(a) && (streaming = true)
        a = anext
    end

    sources = false
    i = 1
    while i <= length(S.media_sources)
        callField(Bool, S.media_sources[i]) && (sources = true)
        i += 1
    end

    if S.plays === nothing && S.recorders === nothing && !streaming && !sources
        S.ticking[] = 0
    end
    pceMTUnlock()

    return true
end
