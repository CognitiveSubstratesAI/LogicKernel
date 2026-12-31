# ORIGINAL: what the tests of sdlimage.jl and sdltexture.jl share: surfaces of SDL made in memory by Julia, so that neither the SDL
# library nor a window system is needed. A row has 8 bytes more than its pixels, as SDL may give it.
using Test
using Libdl
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

int(i) = X.toInt(Int(i))
name(s) = X.CtoName(s)
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
"A record of a struct that no class initialises: its class is given."
function placed(T, class)
    o = X.alloc(X.structsize(T))
    o.flags = X.OBJ_MAGIC | X.F_PROTECTED
    o.class = X.instance(class)
    return T(o)
end

# the branches for these versions, whatever library the machine has
X.S_versions.sdl, X.S_versions.image = 3004016, 3004000
"What `f` gives over an older SDL or SDL_image."
function with_versions(f, sdl, image)
    was = (X.S_versions.sdl, X.S_versions.image)
    X.S_versions.sdl, X.S_versions.image = sdl, image
    return try
        f()
    finally
        X.S_versions.sdl, X.S_versions.image = was
    end
end

const SEEN = Any[]
seen() = (s=copy(SEEN); empty!(SEEN); s)
note(answer, what...) = (push!(SEEN, what); answer)

const SurfaceP = Ptr{X.SDL_Surface}
const IDS = Dict{SurfaceP, UInt32}()   # the living surfaces and the ids of their properties
const PROPERTIES = Dict{UInt32, Dict{String, Any}}()
const NEXT_ID = Ref(UInt32(0))
new_properties() = (NEXT_ID[] += 1; PROPERTIES[NEXT_ID[]]=Dict{String, Any}(); NEXT_ID[])
"A surface with these pixels, given row by row."
function sdl_surface(w, h, pixels=zeros(UInt32, w * h); format=X.SDL_PIXELFORMAT_ARGB8888)
    pitch = 4w + 8
    data = Ptr{UInt8}(Libc.calloc(h, pitch))
    for y in 0:(h - 1), x in 0:(w - 1)
        unsafe_store!(Ptr{UInt32}(data + y * pitch + 4x), pixels[y * w + x + 1])
    end
    s = SurfaceP(Libc.malloc(sizeof(X.SDL_Surface)))
    unsafe_store!(s, X.SDL_Surface(0, format, w, h, pitch, data, 1, C_NULL))
    IDS[s] = new_properties()
    return s
end
function sdl_pixels(s)
    f = unsafe_load(s)
    return [
        unsafe_load(Ptr{UInt32}(f.pixels + y * f.pitch + 4x)) for y in 0:(f.h - 1) for
        x in 0:(f.w - 1)
    ]
end
function free_surface(s)
    s == C_NULL && return nothing
    haskey(IDS, s) || error("a surface is destroyed twice")
    Libc.free(unsafe_load(s).pixels)
    delete!(IDS, s)
    Libc.free(s)
    return nothing
end
const NO_SURFACE = SurfaceP(C_NULL)
const FAILURE = "no reason"            # what SDL_GetError() answers
const CONVERTS = Ref(true)             # whether SDL_ConvertSurface() works

@eval X begin
    SDL_GetError() = Cstring(pointer($FAILURE))
    SDL_CreateSurface(w, h, format) = $sdl_surface(Int(w), Int(h); format)
    SDL_DestroySurface(s) = $free_surface(s)
    SDL_DuplicateSurface(s) = $sdl_surface(
        Int(unsafe_load(s).w), Int(unsafe_load(s).h), $sdl_pixels(s);
        format=unsafe_load(s).format
    )
    function SDL_ConvertSurface(s, format)
        $CONVERTS[] || return $NO_SURFACE
        return $sdl_surface(
            Int(unsafe_load(s).w), Int(unsafe_load(s).h), $sdl_pixels(s); format
        )
    end
    SDL_ConvertSurfaceAndColorspace(s, format, palette, cs, props) =
        $note(SDL_ConvertSurface(s, format), :convert, Int(cs))
    function SDL_ConvertPixels(w, h, from, src, sp, to, dst, dp)
        for y in 0:(h - 1)
            unsafe_copyto!(Ptr{UInt8}(dst) + y * dp, Ptr{UInt8}(src) + y * sp, 4w)
        end
        return $note(true, :convert_pixels)
    end
    SDL_LockSurface(s) = true
    SDL_UnlockSurface(s) = nothing
    SDL_GetSurfaceColorspace(s) = Cint(77)
    SDL_SetSurfaceColorspace(s, cs) = $note(true, :colorspace, Int(cs))
    SDL_ClearSurface(s, r, g, b, a) = true
    SDL_GetPixelFormatDetails(format) = Ptr{SDL_PixelFormatDetails}(C_NULL)
    function SDL_GetRGBA(p, format, palette, r, g, b, a)
        a[], r[], g[], b[] = p >> 24, (p >> 16) & 0xff, (p >> 8) & 0xff, p & 0xff
        return nothing
    end
    SDL_MapRGBA(format, palette, r, g, b, a) = RGBA(r, g, b, a)
    SDL_GetSurfaceProperties(s) = s == C_NULL ? UInt32(0) : $IDS[s]
    SDL_CreateProperties() = $new_properties()
    SDL_DestroyProperties(p) = (delete!($PROPERTIES, p); nothing)
    SDL_HasProperty(p, n) = haskey($PROPERTIES[p], n)
    SDL_GetNumberProperty(p, n, default) = Int64(get($PROPERTIES[p], n, default))
    SDL_SetNumberProperty(p, n, v) = ($PROPERTIES[p][n]=Int64(v); true)
    SDL_GetBooleanProperty(p, n, default) =
        p == 0 ? default : get($PROPERTIES[p], n, default)::Bool
    SDL_SetBooleanProperty(p, n, v) = p != 0 && ($PROPERTIES[p][n]=v; true)
    SDL_SetStringProperty(p, n, v) = ($PROPERTIES[p][n]=v; true)
    function SDL_GetStringProperty(p, n, default)
        v = get($PROPERTIES[p], n, nothing)
        return v === nothing ? default : Cstring(pointer(v::String))
    end
end

const HAVE_CAIRO = Libdl.dlopen(X.libcairo; throw_error=false) !== nothing
HAVE_CAIRO || @info "$(X.libcairo) is not installed: what draws is not tested"
function cairo_pixels(s)
    X.cairo_surface_flush(s)
    w, h = X.cairo_image_surface_get_width(s), X.cairo_image_surface_get_height(s)
    data, stride = Ptr{UInt8}(X.cairo_image_surface_get_data(s)),
    X.cairo_image_surface_get_stride(s)
    return [
        unsafe_load(Ptr{UInt32}(data + y * stride + 4x)) for y in 0:(h - 1) for
        x in 0:(w - 1)
    ]
end
"An image with these pixels, premultiplied as Cairo has them, given row by row."
function an_image(w, h, pixels)
    image = X.Image(new(:ClassImage, X.NIL, int(w), int(h), X.NAME_pixmap))
    X.ws_destroy_image(image)
    s = X.cairo_image_surface_create(X.CAIRO_FORMAT_ARGB32, w, h)
    data, stride = Ptr{UInt8}(X.cairo_image_surface_get_data(s)),
    X.cairo_image_surface_get_stride(s)
    for y in 0:(h - 1), x in 0:(w - 1)
        unsafe_store!(Ptr{UInt32}(data + y * stride + 4x), pixels[y * w + x + 1])
    end
    X.cairo_surface_mark_dirty(s)
    image.ws_ref = X.WsPointer{X.cairo_surface_t}(s)
    return image
end
image_pixels(image) = cairo_pixels(X.ws_pointer(X.cairo_surface_t, X.Image(image).ws_ref))
