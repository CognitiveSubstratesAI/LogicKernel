# ORIGINAL: S13XREM — no swipl-devel counterpart.
# tools/mutants/S13XREM.py — the mutation list of what xpce's C has and the port lacked. Run in CI by tools/mutate_ci.py;
# each `old` occurs EXACTLY once.

SELF = ["packages/xpce/test/test_self.jl"]
IMAGE = ["packages/xpce/test/test_sdlimage.jl"]
EVENT = ["packages/xpce/test/test_sdlevent.jl"]
CURSOR = ["packages/xpce/test/test_sdlcursor.jl"]
TEXTURE = ["packages/xpce/test/test_sdltexture.jl"]
TARGETS = SELF + IMAGE + EVENT + CURSOR + TEXTURE

MUTANTS = [
    dict(id="XM2 fstat never fails (KILL: test_self.jl, getFdPce > 0)", file="packages/xpce/src/ker/self.jl", targets=SELF,
         old="buf::Ptr{UInt8})::Int32) == 0 ? 0 : -1", new="buf::Ptr{UInt8})::Int32) == 0 ? 0 : 0"),
    dict(id="XM3 the colour type is lost (KILL: test_sdlimage.jl, SDL_DEFINE_COLORSPACE)", file="packages/xpce/src/sdl/headers.jl", targets=IMAGE,
         old="(type << 28) | (range << 24)", new="(type << 24) | (range << 28)"),
    dict(id="XM4 a version is compared by its major number only (KILL: test_sdltexture.jl, pixelart)", file="packages/xpce/src/sdl/headers.jl", targets=IMAGE + TEXTURE,
         old="    return S_versions.sdl >= SDL_VERSIONNUM(X, Y, Z)", new="    return S_versions.sdl >= SDL_VERSIONNUM(X, 0, 0)"),
    dict(id="XM5 the old load loop keeps the frames (KILL: test_sdlimage.jl, SDL_image 3.2)", file="packages/xpce/src/sdl/sdlimage.jl", targets=IMAGE,
         old="unsafe_store!(it.frames, Ptr{SDL_Surface}(C_NULL), i)", new="unsafe_load(it.frames, i)"),
    dict(id="XM6 the stream stays open (KILL: test_sdlimage.jl, save gif)", file="packages/xpce/src/sdl/sdlimage.jl", targets=IMAGE,
         old="    closeio && SDL_CloseIO(io)\n    return SDL_SetError", new="    return SDL_SetError"),
    dict(id="XM7 the colour space of the copy stays (KILL: test_sdlimage.jl, ARGB8888)", file="packages/xpce/src/sdl/sdlimage.jl", targets=IMAGE,
         old="argb != C_NULL && SDL_SetSurfaceColorspace", new="argb == C_NULL && SDL_SetSurfaceColorspace"),
    dict(id="XM8 webp is written by a function of 3.4 (KILL: test_sdlimage.jl, save_surface)", file="packages/xpce/src/sdl/sdlimage.jl", targets=IMAGE,
         old="format == \"webp\" && SDL_IMAGE_VERSION_ATLEAST(3, 4, 0)", new="format == \"webp\""),
    dict(id="XM9 the whole notch stays in the sum (KILL: test_sdlevent.jl, older versions)", file="packages/xpce/src/sdl/sdlevent.jl", targets=EVENT,
         old="                S.dyf -= dy\n", new="                S.dyf -= 0\n"),
    dict(id="XM10 pen_state is read before 3.4.16 (KILL: test_sdlevent.jl, older versions)", file="packages/xpce/src/sdl/sdlevent.jl", targets=EVENT,
         old="SDL_VERSION_ATLEAST(3, 4, 16)", new="SDL_VERSION_ATLEAST(3, 4, 0)"),
    dict(id="XM11 a pen that left keeps its state (KILL: test_sdlevent.jl, older versions)", file="packages/xpce/src/sdl/sdlevent.jl", targets=EVENT,
         old="            sp.pen_state = 0\n", new="            nothing\n"),
    dict(id="XM12 the second branch of the cursor is dead (KILL: test_sdlcursor.jl, an animated cursor)", file="packages/xpce/src/sdl/sdlcursor.jl", targets=CURSOR,
         old="    if !SDL_VERSION_ATLEAST(3, 4, 0)\n", new="    if false\n"),
]
