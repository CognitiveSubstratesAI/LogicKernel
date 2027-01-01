# ORIGINAL: gra/video.c, the classes video and video_writer. Decoding and encoding (sdlvideo.c) are stand-ins here. Expected values
# are worked out from the C, whose lines are named.
include("bare_records.jl")

const Texture_, Image_, Text_, Timer_, Sheet_, Size_ = (
    bareclass(10 + 2i, 11 + 2i) for i in 1:6
)
X.GD.ClassSdlTexture, X.GD.ClassImage, X.GD.ClassCharArray = Texture_, Image_, Text_
X.GD.ClassTimer, X.GD.ClassSheet, X.GD.ClassSize, X.GD.ClassMessage = Timer_,
Sheet_, Size_,
Other_
define_function(
    :newObject, (class, args...) -> if class == Texture_
        bare(X.SdlTexture, Texture_; surface=nothing)
    elseif class == Timer_
        bare(X.PceTimer, Timer_; interval=args[1])
    elseif class == Sheet_
        bare(X.Sheet, Sheet_)
    elseif class == Size_
        size_(X.valInt(args[1]), X.valInt(args[2]))
    else
        bare(X.Message, Other_)
    end
)
const OPENS, OPENING, LIVE = Ref(true), Ref(false), Ref(false)
const AUDIO = Ref{Union{Nothing, String}}("aac")
replace_function(:ws_open_video, v -> OPENS[])
define_function(:ws_video_opening, v -> OPENING[])
define_function(
    :ws_video_info,
    function (v, i)
        i.width, i.height, i.frame_rate, i.duration, i.codec, i.audio_codec, i.live = 8,
        6, 25.0, 1.5, "h264", AUDIO[],
        LIVE[]
        return true
    end
)
define_function(:ws_video_position, v -> 0.75)
for f in (
    :ws_close_video,
    :ws_play_video,
    :ws_pause_video,
    :ws_seek_video,
    :ws_volume_video,
    :stopTimer
)
    replace_function(f, nothing)
end
for f in (:ws_write_video, :ws_open_video_writer, :ws_close_video_writer,
    :ws_append_audio_video_writer, :valueSheet,
    :forwardReceiverCode, :sendPCE, :startTimer, :intervalTimer)
    replace_function(f)
end
const TAKES = Ref(true)
replace_function(:ws_append_video_writer, (vw, s, pts) -> TAKES[])
replace_function(:errorPce, false)
define_function(:CtoName, s -> if s == "h264"
    X.NAME_codec
elseif s == "aac"
    X.NAME_audio
else
    X.NAME_error
end)
define_function(:SDL_GetTicksNS, () -> UInt64(5_000_000_000))
const PIXELS = Ptr{X.SDL_Surface}(UInt(0x100))
replace_function(:pceImage2SDL_Surface, i -> PIXELS)
replace_function(:SDL_DestroySurface, nothing)
const TEXT = Ref("a.mp4")
define_function(:charArrayToUTF8, t -> TEXT[])
const SHOWN = Ref{Any}(nothing)
define_function(:getPCE, (o, what) -> SHOWN[])
called() = first.(calls())
video(source=X.DEFAULT) =
    (v=bare(X.Video, Other_); X.initialiseVideo(v, source); calls(); v)

@testset "the status of a video (video.c:48-203)" begin
    v = video()
    @test X.isNil(v.source) && v.status == X.NAME_closed && v.audio == X.ON &&
        v.loop == X.OFF && v.ws === nothing
    OPENS[] = false
    @test !X.openVideo(v) && !X.playVideo(v) && v.status == X.NAME_closed
    OPENS[] = true
    calls()
    @test X.openVideo(v) && v.status == X.NAME_paused && called() == [:ws_open_video]
    @test X.openVideo(v) && isempty(calls())
    @test X.playVideo(v) && v.status == X.NAME_playing && called() == [:ws_play_video]
    @test X.pauseVideo(v) && v.status == X.NAME_paused
    v.status = X.NAME_finished
    calls()
    X.playVideo(v)                                         # from the start again
    @test calls() == [(:ws_seek_video, v, 0.0), (:ws_play_video, v)]
    X.stopVideo(v)
    @test v.status == X.NAME_paused && called() == [:ws_pause_video, :ws_seek_video]
    v.status = X.NAME_finished
    @test X.positionVideo(v, X.toNum(1.25)) && v.status == X.NAME_paused &&
        last(only(calls())) == 1.25
    LIVE[] = true                                          # one cannot seek
    @test !X.positionVideo(v, int(1)) && calls() == [(:errorPce, v, X.NAME_cannotSeek)]
    X.stopVideo(v)
    @test called() == [:ws_pause_video]
    LIVE[] = false
    v.status_message = bare(X.Code, Other_)
    X.closeVideo(v)
    X.closeVideo(v)                                        # told once
    @test called() == [:ws_close_video, :forwardReceiverCode, :ws_close_video]
    X.stopVideo(v)
    @test isempty(calls())                                 # a closed one does not open
    v = video()
    OPENING[] = true
    @test X.playVideo(v) && v.status == X.NAME_opening
    calls()
    X.stopVideo(v)
    @test v.status == X.NAME_opening && isempty(calls())
    OPENING[] = false
end

@testset "data and information (video.c:206-352)" begin
    v, d = video(), bare(X.CharArray, Text_)
    @test X.closeAsFileVideo(v) && X.truncateAsFileVideo(v) && isempty(calls())
    @test X.writeAsFileVideo(v, int(0), d) &&
        calls() == [(:ws_open_video, v), (:ws_write_video, v, d)]
    X.closeAsFileVideo(v)
    @test calls() == [(:ws_write_video, v, nothing)]
    @test X.truncateAsFileVideo(v) && v.status == X.NAME_closed &&
        called() == [:ws_close_video]
    @test !X.appendVideo(video(X.NAME_file), d) && called() == [:errorPce]
    X.optionVideo(v, X.NAME_name, int(1))
    s = v.options
    X.optionVideo(v, X.NAME_name, int(2))
    @test v.options == s &&
        calls() ==
          [(:valueSheet, s, X.NAME_name, int(1)), (:valueSheet, s, X.NAME_name, int(2))]
    z = X.getSizeVideo(v)
    @test (z.w, z.h) == (int(8), int(6)) && v.status == X.NAME_paused          # opened for it
    @test X.valNum(X.getFrameRateVideo(v)) == 25.0 && X.valNum(X.getDurationVideo(v)) == 1.5
    @test X.getCodecVideo(v) == X.NAME_codec && X.getAudioCodecVideo(v) == X.NAME_audio
    @test X.getHasAudioVideo(v) == X.ON && X.getLiveVideo(v) == X.OFF &&
        X.valNum(X.getPositionVideo(v)) == 0.75
    AUDIO[] = nothing
    @test X.getHasAudioVideo(v) == X.OFF && X.getAudioCodecVideo(v) === nothing
    OPENS[] = false
    @test X.getSizeVideo(video()) === nothing && X.getLiveVideo(video()) === nothing
    OPENS[] = true
end

const FILE = bare(X.FileObj, Other_)
function writer(; rate=X.DEFAULT, target=FILE, quality=X.DEFAULT)
    vw = bare(X.VideoWriter, Other_)
    X.initialiseVideoWriter(vw, target, size_(8, 6), rate, X.DEFAULT, quality)
    calls()
    return vw
end

@testset "a writer (video.c:466-560, 640-690)" begin
    vw = writer()
    @test X.valNum(vw.frame_rate) == 30.0 && vw.status == X.NAME_new && X.isNil(vw.codec) &&
        vw.live == X.OFF
    text = bare(X.CharArray, Text_)
    @test writer(; target=text).live == X.OFF
    TEXT[] = "rtmp://host/live"
    @test writer(; target=text).live == X.ON && writer().live == X.OFF
    @test X.audioVideoWriter(vw, X.DEFAULT, X.DEFAULT) &&
        (vw.audio_frequency, vw.audio_channels) == (int(48000), int(2))
    @test X.bitrateVideoWriter(vw, int(9)) &&
        calls() == [(:sendPCE, vw, X.NAME_slot, X.NAME_bitrate, int(9))]
    @test X.openVideoWriter(vw) && vw.status == X.NAME_open &&
        called() == [:ws_open_video_writer]
    @test X.openVideoWriter(vw) && isempty(calls())
    @test !X.audioVideoWriter(vw, X.DEFAULT, X.DEFAULT) &&
        !X.formatVideoWriter(vw, X.NAME_file)
    @test X.closeVideoWriter(vw) && vw.status == X.NAME_closed &&
        last(called()) == :ws_close_video_writer
    @test !X.openVideoWriter(vw)
    calls()
    @test X.closeVideoWriter(vw) && isempty(calls())

    vw, d = writer(), bare(X.CharArray, Text_)
    @test X.appendAudioVideoWriter(vw, d, X.DEFAULT, int(8000), int(1))
    @test vw.audio_frequency == int(8000) &&
        last(calls()) == (:ws_append_audio_video_writer, vw, d, X.NAME_s16, 8000, 1)
    X.appendAudioVideoWriter(vw, d, X.NAME_u8, int(16000), X.DEFAULT)
    @test vw.audio_frequency == int(8000) && last(calls())[4:6] == (X.NAME_u8, 16000, 1)
    vw = writer()
    X.openVideoWriter(vw)                                  # without audio
    calls()
    @test !X.appendAudioVideoWriter(vw, d, X.DEFAULT, X.DEFAULT, X.DEFAULT) &&
        called() == [:errorPce]
end

@testset "frames and recording (video.c:563-637, 693-740)" begin
    vw = writer(; rate=int(4))
    t = bare(X.SdlTexture, Texture_; surface=nothing)
    @test !X.appendVideoWriter(vw, t, X.DEFAULT) &&
        last(calls()) == (:errorPce, X.instance(t), X.NAME_noData)
    t.surface = X.WsPointer{X.SDL_Surface}(PIXELS)
    @test X.appendVideoWriter(vw, t, X.DEFAULT) &&
        calls() == [(:ws_append_video_writer, vw, PIXELS, 0.0)]
    @test X.appendVideoWriter(vw, bare(X.Image, Image_), X.DEFAULT)
    seen = calls()
    @test first.(seen) ==
          [:pceImage2SDL_Surface, :ws_append_video_writer, :SDL_DestroySurface] &&
        last(seen[2]) == 0.25
    @test vw.frames == int(2) && X.next_frame_time(vw) == 0.5
    TAKES[] = false
    @test !X.appendVideoWriter(vw, t, X.toNum(3.0)) && vw.frames == int(2) &&
        last(only(calls())) == 3.0
    TAKES[] = true
    from = bare(X.Graphical, Other_)
    @test !X.appendVideoWriter(vw, from, X.DEFAULT)        # it has no image
    calls()

    @test X.recordVideoWriter(vw, from) && X.EQ(vw.recording, from)
    @test X.valNum(vw.timer.interval) == 0.25 && X.valNum(vw.record_start) == 4.5              # 5 s - 2 frames of 1/4 s
    @test called() == [:sendPCE, :startTimer]
    X.recordVideoWriter(vw, from)
    @test called() == [:stopTimer, :intervalTimer, :sendPCE, :startTimer]
    SHOWN[] = X.instance(bare(X.Image, Image_))
    @test X.recordFrameVideoWriter(vw) && last(calls()[2]) == 0.5
    SHOWN[] = nothing
    @test !X.recordFrameVideoWriter(vw) && X.isNil(vw.recording)               # a frame that fails ends it
    calls()
    @test X.recordFrameVideoWriter(vw) && called() == [:stopTimer]
end
