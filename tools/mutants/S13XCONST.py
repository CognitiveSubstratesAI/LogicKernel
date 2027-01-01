# ORIGINAL: S13XCONST — no swipl-devel counterpart.
# tools/mutants/S13XCONST.py — the mutation list of the constants and struct layouts of xpce's Windows and macOS files.
# Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once. What calls Windows or macOS cannot run in CI and has no mutant.

TARGETS = [
    "packages/xpce/test/test_mscolour.jl",
    "packages/xpce/test/test_vid_mf.jl",
    "packages/xpce/test/test_vid_avf.jl",
    "packages/xpce/test/test_sdlnsmenu.jl",
]
MSW, MF, AVF, MENU = ([t] for t in TARGETS)

MUTANTS = [
    dict(id="XC1 a wide wShowWindow (KILL: test_mscolour.jl, the structs of 64-bit Windows)",
         file="packages/xpce/src/msw/headers.jl", targets=MSW, old="    wShowWindow::UInt16", new="    wShowWindow::UInt32"),
    dict(id="XC2 WriteSample one place too late (KILL: test_vid_mf.jl, the place of each method in its table)",
         file="packages/xpce/src/sdl/vid_mf.jl", targets=MF, old="    f = com_entry(w, 6)", new="    f = com_entry(w, 7)"),
    dict(id="XC3 a video area with wide offsets (KILL: test_vid_mf.jl, the structs and GUIDs of the headers)",
         file="packages/xpce/src/sdl/vid_mf.jl", targets=MF, old="    fract::UInt16", new="    fract::UInt32"),
    dict(id="XC4 a time of 64-bit scale (KILL: test_vid_avf.jl, times and structs)",
         file="packages/xpce/src/sdl/vid_avf.jl", targets=AVF, old="    timescale::Int32\n", new="    timescale::Int64\n"),
    dict(id="XC5 BOOL is a bool on an Intel Mac (KILL: test_sdlnsmenu.jl, what the runtime is told)",
         file="packages/xpce/src/sdl/sdlnsmenu.jl", targets=MENU, old='arch === :x86_64 ? "c" : "B"', new='"B"'),
]
