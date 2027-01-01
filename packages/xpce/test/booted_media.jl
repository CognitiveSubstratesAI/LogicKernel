# ORIGINAL: what the tests of sdlaudio.c, sdlcamera.c, sdlvideo.c and vid_ffmpeg.c share: booted_sdl.jl, errors that are noted
# instead of reported, locks and threads that are numbers, and surfaces made by Julia. No sound device, camera, display or SDL
# library is needed. (fake_surfaces.jl is for the tests without booted_sdl.jl, its names clash with this file's.)
include("booted_sdl.jl")
fakeable(
    :errorPce, :SDL_BroadcastCondition, :SDL_CreateCondition, :SDL_CreateMutex,
    :SDL_CreateSurface, :SDL_CreateThread,
    :SDL_Delay, :SDL_DestroyCondition, :SDL_DestroyMutex, :SDL_DestroySurface,
    :SDL_GetError, :SDL_GetTicksNS,
    :SDL_LockMutex, :SDL_SignalCondition, :SDL_UnlockMutex, :SDL_WaitCondition,
    :SDL_WaitConditionTimeout, :SDL_WaitThread
)

"What errorPce() was told: the name of the error and its arguments, a name as text."
const ERRORS = Any[]
errors() = (e=copy(ERRORS); empty!(ERRORS); e)
as_text(a) = (t=str(a); t === nothing ? a : t)
fake(:errorPce, (o, id, args...) -> (push!(ERRORS, (id, map(as_text, args)...)); false))

"What SDL_GetError() answers."
const REASON = "no reason"
fake(:SDL_GetError, () -> Base.unsafe_convert(Cstring, REASON))
fake(:SDL_CreateMutex, () -> Ptr{X.SDL_Mutex}(16))
fake(:SDL_CreateCondition, () -> Ptr{X.SDL_Condition}(32))
foreach(
    f -> fake(f, (args...) -> nothing),
    (
        :SDL_BroadcastCondition, :SDL_Delay, :SDL_DestroyCondition, :SDL_DestroyMutex,
        :SDL_LockMutex,
        :SDL_SignalCondition, :SDL_UnlockMutex, :SDL_WaitThread
    )
)
# a wait nobody ends is an error of the test, not a test that never ends
foreach(
    f -> fake(f, (args...) -> error("this wait would never end")),
    (:SDL_WaitCondition, :SDL_WaitConditionTimeout)
)
const NOW = Ref(UInt64(0))
fake(:SDL_GetTicksNS, () -> NOW[])
const NO_THREAD = Ptr{X.SDL_Thread}(C_NULL)
const A_THREAD = Ptr{X.SDL_Thread}(48)

const SurfaceP = Ptr{X.SDL_Surface}
const NO_SURFACE = SurfaceP(C_NULL)
const LIVING = Set{SurfaceP}()
"A surface of the format with room for `rows` rows of `pitch` bytes, all 0."
function a_surface(w, h, format=X.SDL_PIXELFORMAT_ARGB8888; pitch=4w, rows=2h)
    s = SurfaceP(Libc.malloc(sizeof(X.SDL_Surface)))
    unsafe_store!(
        s, X.SDL_Surface(0, format, w, h, pitch, Libc.calloc(rows, pitch), 1, C_NULL)
    )
    push!(LIVING, s)
    return s
end
function drop_surface(s)
    s == C_NULL && return nothing
    s in LIVING || error("a surface is destroyed twice")
    delete!(LIVING, s)
    Libc.free(unsafe_load(s).pixels)
    Libc.free(s)
    return nothing
end
fake(:SDL_CreateSurface, (w, h, format) -> a_surface(Int(w), Int(h), format))
fake(:SDL_DestroySurface, drop_surface)
bytes_at(s, n; from=0) =
    [unsafe_load(Ptr{UInt8}(unsafe_load(s).pixels), from + i) for i in 1:n]
