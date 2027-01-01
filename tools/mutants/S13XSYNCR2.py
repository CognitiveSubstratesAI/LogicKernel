# ORIGINAL: S13XSYNCR2 — no swipl-devel counterpart.
# tools/mutants/S13XSYNCR2.py — the mutation list of the clean-up commits of xpce's step from 10.1.20 to 11.1.0. Run in CI by
# tools/mutate_ci.py; each `old` occurs EXACTLY once.

T = "packages/xpce/test/test_%s.jl"
SRC = "packages/xpce/src/"
TARGETS = [T % n for n in ("sdlevent", "device")]

MUTANTS = [
    dict(id="XC1 only tagged numbers are fields (KILL: test_sdlevent.jl, ws_test_event)", file=SRC + "sdl/sdlevent.jl", targets=TARGETS[:1],
         old="n = v === nothing ? nothing : convertToNum(v)", new="n = isInteger(v) ? v : nothing"),
    dict(id="XC2 @on is no field (KILL: test_sdlevent.jl, ws_test_event)", file=SRC + "sdl/sdlevent.jl", targets=TARGETS[:1],
         old="    v == ON && return 1.0f0\n    n =", new="    n ="),
    dict(id="XC3 a changed item is no change (KILL: test_device.jl)", file=SRC + "gra/device.jl", targets=TARGETS[1:],
         old="NAME_geometry, 4, PceAny[x, y, w, h])\n        return true", new="NAME_geometry, 4, PceAny[x, y, w, h])\n        return false"),
]
