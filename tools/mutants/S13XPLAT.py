# ORIGINAL: S13XPLAT — no swipl-devel counterpart.
# tools/mutants/S13XPLAT.py — the mutation list of xpce's files for Windows and macOS (src/msw, sdl/sdlnscolour.jl, sdl/sdlnsmenu.jl).
# Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once. What calls Windows or macOS cannot run in CI and has no mutant.

TARGETS = [
    "packages/xpce/test/test_mscolour.jl",
    "packages/xpce/test/test_msprocess.jl",
    "packages/xpce/test/test_mswin.jl",
    "packages/xpce/test/test_msuxnt.jl",
    "packages/xpce/test/test_sdlnscolour.jl",
    "packages/xpce/test/test_sdlnsmenu.jl",
]
COLOUR, PROCESS, WIN, UXNT, NSCOLOUR, NSMENU = ([t] for t in TARGETS)

MUTANTS = [
    dict(id="XP1 a COLORREF with red on top (KILL: test_mscolour.jl, COLORREF)", file="packages/xpce/src/msw/headers.jl", targets=COLOUR,
         old="(r & 0xff) % UInt32 | ((g & 0xff) % UInt32) << 8 | ((b & 0xff) % UInt32) << 16",
         new="(b & 0xff) % UInt32 | ((g & 0xff) % UInt32) << 8 | ((r & 0xff) % UInt32) << 16"),
    dict(id="XP2 the limit of a light accent (KILL: test_mscolour.jl, ws_dark_mode_colours)", file="packages/xpce/src/msw/mscolour.jl",
         targets=COLOUR, old="y < 160.0 ?", new="y < 200.0 ?"),
    dict(id="XP3 the block without its last 0 (KILL: test_msprocess.jl, the environment block)", file="packages/xpce/src/msw/msprocess.jl",
         targets=PROCESS, old="        push!(buf, 0x00)\n        return buf", new="        return buf"),
    dict(id="XP4 the backslashes stay (KILL: test_mswin.jl, the path of ws_appdata)", file="packages/xpce/src/msw/mswin.jl", targets=WIN,
         old="c == Cwchar_t('\\\\') ? Cwchar_t('/') : c", new="c"),
    dict(id="XP5 the errno stays in the state (KILL: test_msuxnt.jl, too long)", file="packages/xpce/src/msw/msuxnt.jl", targets=UXNT,
         old="        st.errno != 0 && Libc.errno(st.errno)\n", new=""),
    dict(id="XP6 a translucent colour stays so (KILL: test_sdlnscolour.jl, ns_colour_rgba)", file="packages/xpce/src/sdl/sdlnscolour.jl",
         targets=NSCOLOUR, old="under !== nothing && c.a < 1.0", new="under !== nothing && c.a < 0.0"),
    dict(id="XP7 an accelerator that is a key too (KILL: test_sdlnsmenu.jl, the title)", file="packages/xpce/src/sdl/sdlnsmenu.jl",
         targets=NSMENU, old="!isempty(pmi.shortcut) && isempty(pmi.key)", new="!isempty(pmi.shortcut)"),
]
