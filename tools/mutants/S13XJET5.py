# ORIGINAL: S13XJET5 — no swipl-devel counterpart.
# tools/mutants/S13XJET5.py — the mutation list of the faults S13XJET5 found among xpce's possible errors: a file name
# that is NULL. Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once.

AUDIO = ["packages/xpce/test/test_sdlaudio.jl"]
DRAW = ["packages/xpce/test/test_sdldraw.jl"]
TARGETS = AUDIO + DRAW
DIR_A = "packages/xpce/src/sdl/sdlaudio.jl"
DIR_D = "packages/xpce/src/sdl/sdldraw.jl"

MUTANTS = [
    dict(id="XN0 a sound is read with no NULL name (KILL: test_sdlaudio.jl, decode_file of nothing)",
         file=DIR_A, targets=AUDIO, old='SDL_IOFromFile(c_text(fn), "rb")', new='SDL_IOFromFile(fn, "rb")'),
    dict(id="XN1 a recording is opened with no NULL name (KILL: test_sdlaudio.jl, the names SDL got)",
         file=DIR_A, targets=AUDIO,
         old='    fn = charArrayToFN(getOsNameFile(file))\n    out = SDL_IOFromFile(c_text(fn), "wb")\n    hdr',
         new='    fn = charArrayToFN(getOsNameFile(file))\n    out = SDL_IOFromFile(fn, "wb")\n    hdr'),
    dict(id="XN4 ->save of a sound takes no NULL name (KILL: test_sdlaudio.jl, the names SDL got)",
         file=DIR_A, targets=AUDIO, old='out = SDL_IOFromFile(c_text(fn), "wb")\n    out == C_NULL',
         new='out = SDL_IOFromFile(fn, "wb")\n    out == C_NULL'),
    dict(id="XN2 ->pdf takes no NULL name (KILL: test_sdldraw.jl, d_pdf of nothing)",
         file=DIR_D, targets=DRAW, old="cairo_pdf_surface_create(c_text(file), ", new="cairo_pdf_surface_create(file, "),
    dict(id="XN3 ->svg takes no NULL name (KILL: test_sdldraw.jl, d_svg of nothing)",
         file=DIR_D, targets=DRAW, old="cairo_svg_surface_create(c_text(file),", new="cairo_svg_surface_create(file,"),
]
