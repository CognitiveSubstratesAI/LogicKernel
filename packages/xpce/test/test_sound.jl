# ORIGINAL: gra/sound.c, the classes sound, audio_recorder and audio_stream. The audio itself (sdlaudio.c) is a stand-in here.
# Expected values are worked out from the C, whose lines are named.
include("bare_records.jl")

const Writer_ = bareclass(10, 11)
X.GD.ClassVideoWriter, X.GD.ClassSound, X.GD.ClassVector = Writer_, Other_, Other_
const WORKS = Ref(true)
works(args...) = WORKS[]
for f in
    (:ws_load_sound, :ws_save_sound, :ws_tone_sound, :ws_play_sound, :ws_start_recording,
    :ws_play_audio_stream,
    :ws_write_audio_stream, :sendPCE)
    replace_function(f, works)
end
for f in
    (:ws_free_sound, :ws_stop_recording, :ws_free_audio_stream, :ws_clear_audio_stream,
    :ws_close_audio_stream,
    :ws_stop_audio_stream, :ws_volume_audio_stream)
    replace_function(f, nothing)
end
define_function(:ws_playing_sound, works)
define_function(:ws_sound_peaks, (s, n, peaks) -> (peaks.=(1:n) ./ 4; WORKS[]))
define_function(:ws_recording_frequency, () -> 48000)
define_function(:ws_recording_channels, () -> 2)
define_function(:valReal, r -> r.value)
define_function(:answerObjectv, (class, n, args) -> vector(args[1:n]...))
define_function(:newObject, (class, args...) -> bare(X.Sound, Other_))
const LEFT = Ref(2)                                        # rounds until the audio is played
define_function(:ws_queued_audio_stream, a -> LEFT[] / 2)
define_function(:TheDisplayManager, () -> nothing)
define_function(:dispatchDisplayManager, (dm, fd, to) -> (LEFT[] -= 1; true))

@testset "a sound (sound.c:48-145)" begin
    f = bare(X.FileObj, Other_)
    s = bare(X.Sound, Other_)
    @test X.initialiseSound(s, X.DEFAULT) && X.isNil(s.file) && s.duration == X.ZERO &&
        isempty(calls())
    @test X.initialiseSound(s, f) && calls() == [(:sendPCE, s, X.NAME_load, f)]
    @test X.loadSound(s, f) && s.file == f
    @test X.toneSound(s, int(440), bare(X.PceReal, Other_; value=0.5)) && X.isNil(s.file)
    @test last(calls()) == (:ws_tone_sound, s, 440, 0.5)
    X.playSound(s, X.DEFAULT)
    X.playSound(s, X.toNum(0.25))
    @test last.(calls()) == [1.0, 0.25]
    @test X.getPlayingSound(s) == X.ON
    @test X.valNum.(X.PceVector(X.getPeaksSound(s, int(3))).elements) == [0.25, 0.5, 0.75]
    WORKS[] = false
    @test !X.loadSound(s, f) && X.isNil(s.file)
    @test X.getPlayingSound(s) == X.OFF && X.getPeaksSound(s, int(3)) === nothing
    WORKS[] = true
end

@testset "a recorder (sound.c:228-292)" begin
    r = bare(X.AudioRecorder, Other_)
    @test X.initialiseAudioRecorder(r, X.DEFAULT) && X.isNil(r.level_message) &&
        r.recording == X.OFF
    calls()
    @test X.stopAudioRecorder(r) && isempty(calls())
    @test X.recordAudioRecorder(r, X.DEFAULT) && r.recording == X.ON && X.isNil(r.sink)
    @test calls() == [(:ws_start_recording, r)]
    @test X.recordAudioRecorder(r, X.DEFAULT) && isempty(calls())              # it records
    @test X.stopAudioRecorder(r) && r.recording == X.OFF &&
        first.(calls()) == [:ws_stop_recording]
    vw = bare(X.VideoWriter, Writer_; status=X.NAME_new, audio_frequency=X.NIL)
    @test X.recordAudioRecorder(r, vw) && X.EQ(r.sink, vw)
    @test calls() ==
        [(:sendPCE, vw, X.NAME_audio, int(48000), int(2)), (:ws_start_recording, r)]
    X.stopAudioRecorder(r)
    vw.audio_frequency = int(8000)                         # it has an audio track
    calls()
    X.recordAudioRecorder(r, vw)
    @test first.(calls()) == [:ws_start_recording]
    X.stopAudioRecorder(r)
    WORKS[] = false
    @test !X.recordAudioRecorder(r, X.DEFAULT) && r.recording == X.OFF
    WORKS[] = true
    @test X.getFrequencyAudioRecorder(r) == int(48000) &&
        X.getFormatAudioRecorder(r) == X.NAME_s16
end

@testset "a stream of audio (sound.c:343-452)" begin
    a = bare(X.AudioStream, Other_)
    @test X.initialiseAudioStream(a, X.DEFAULT, X.DEFAULT, X.DEFAULT)
    @test a.format == X.NAME_encoded && a.frequency == int(44100) && a.channels == int(2) &&
        a.encoding == X.NAME_octet
    @test X.valNum(a.volume) == 1.0 && X.valNum(a.low_water) == 0.5 && a.playing == X.OFF
    calls()
    @test X.playAudioStream(a) && first.(calls()) == [:ws_play_audio_stream]
    @test X.drainAudioStream(a) && LEFT[] == 2             # it does not play
    a.playing = X.ON
    @test X.playAudioStream(a) && isempty(calls())
    @test X.valNum(X.getQueuedAudioStream(a)) == 1.0
    @test X.drainAudioStream(a) && LEFT[] == 0
    d = bare(X.CharArray, Other_)
    X.writeAsFileAudioStream(a, int(0), d)
    X.appendAudioStream(a, d)
    @test calls() == [(:ws_write_audio_stream, a, d), (:ws_write_audio_stream, a, d)]
    @test X.volumeAudioStream(a, X.toNum(0.5)) && X.valNum(a.volume) == 0.5
    @test (
        length(X.var_audio_stream), length(X.send_audio_stream), length(X.get_audio_stream)
    ) == (9, 10, 1)
end
