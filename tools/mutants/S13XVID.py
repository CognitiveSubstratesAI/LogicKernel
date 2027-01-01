# ORIGINAL: S13XVID — no swipl-devel counterpart.
# tools/mutants/S13XVID.py — the mutation list of xpce's video backends for Windows and macOS (sdl/vid_mf.jl, sdl/vid_avf.jl).
# Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once. What calls Windows or macOS cannot run in CI and has no mutant.

TARGETS = [
    "packages/xpce/test/test_vid_mf.jl",
    "packages/xpce/test/test_vid_avf.jl",
]
MF, AVF = ([t] for t in TARGETS)

MUTANTS = [
    dict(id="XV0 the ffmpeg backend answers for the others (KILL: test_vid_mf.jl and test_vid_avf.jl, vb_codecs)", file="packages/xpce/src/sdl/vid_ffmpeg.jl",
         targets=MF + AVF, old="function vb_codecs(encode::Bool, f, closure)", new="function vb_codecs(encode::Bool, f::Function, closure)"),
    dict(id="XV1 the colours begin a row too early (KILL: test_vid_mf.jl, a frame)", file="packages/xpce/src/sdl/vid_mf.jl", targets=MF,
         old="pitch + div(y0, 2) * pitch + x0", new="pitch + x0"),
    dict(id="XV2 a frame at the time of the last one (KILL: test_vid_mf.jl, vb_open_writer and what it writes)",
         file="packages/xpce/src/sdl/vid_mf.jl", targets=MF, old="    if time <= w.last_time ", new="    if time < w.last_time "),
    dict(id="XV3 the numbers of a pair swapped (KILL: test_vid_mf.jl, a call through the table of an object)",
         file="packages/xpce/src/sdl/vid_mf.jl", targets=MF, old="UInt64(hi % UInt32) << 32 | (lo % UInt32)",
         new="UInt64(lo % UInt32) << 32 | (hi % UInt32)"),
    dict(id="XV4 sound before a frame of the same time (KILL: test_vid_avf.jl, vb_read)", file="packages/xpce/src/sdl/vid_avf.jl",
         targets=AVF, old="sample_time(r.vpending) <= sample_time(r.apending)", new="sample_time(r.vpending) < sample_time(r.apending)"),
    dict(id="XV5 a full queue of audio does not wait (KILL: test_vid_avf.jl, when a writer waits)",
         file="packages/xpce/src/sdl/vid_avf.jl", targets=AVF, old="w.vcount >= VQUEUE_SIZE || w.acount >= AQUEUE_SIZE",
         new="w.vcount >= VQUEUE_SIZE"),
    dict(id="XV6 an infinite time is a number (KILL: test_vid_avf.jl, times and structs)",
         file="packages/xpce/src/sdl/vid_avf.jl", targets=AVF, old="const kCMTimeFlags_ImpliedValueFlagsMask = 0x0000001c",
         new="const kCMTimeFlags_ImpliedValueFlagsMask = 0x00000018"),
]
