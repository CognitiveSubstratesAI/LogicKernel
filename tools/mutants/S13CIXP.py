# ORIGINAL: S13CIXP — no swipl-devel counterpart.
# tools/mutants/S13CIXP.py — the mutation list of the job that runs xpce's tests with the real libraries. Run in CI by tools/mutate_ci.py;
# each `old` occurs EXACTLY once.

U, G = "test/test_xpce_units.jl", "test/test_gate_split.jl"
W = ".github/workflows/xpce.yml"
TARGETS = [U, G]

MUTANTS = [
    dict(id="CX1 SDL3_image is not installed (KILL: test_xpce_units.jl, the job installs each of them)", file=W, targets=[U],
         old="--no-install-recommends libsdl3-0 libsdl3-image0 ", new="--no-install-recommends libsdl3-0 "),
    dict(id="CX2 the driver by SDL 3's name (KILL: test_xpce_units.jl, the driver)", file=W, targets=[U],
         old="      SDL_VIDEODRIVER: dummy\n", new="      SDL_VIDEO_DRIVER: dummy\n"),
    dict(id="CX3 the job builds no home tree (KILL: test_gate_split.jl, every Julia job builds it)", file=W, targets=[G],
         old="        run: julia tools/build_home.jl\n", new="        run: echo none\n"),
]
