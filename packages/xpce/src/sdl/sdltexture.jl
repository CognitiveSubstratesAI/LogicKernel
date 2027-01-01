# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdltexture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# An sdl_texture keeps its pixels in an SDL_Surface in the format they arrived in, e.g., the YUY2 or NV12 of a camera. The GPU
# textures are made from it when a frame first draws it. A texture belongs to the renderer of one frame, so each frame keeps a table
# of the sdl_texture objects it has drawn and the SDL_Texture it uses for each. ->changed marks these stale, so the next draw uploads
# the surface again, and asks for the frames to be drawn. The renderer converts YUV to RGB and scales, so a video frame costs no more
# than the upload.
#
# C's callbacks with a `void *closure` that are called at once (quad_func) are Julia closures here. The tables of the canvas search are
# vectors, whose length is C's number of allocated elements.

"The surface of a texture as C's pointer, and a pointer as what `surface` holds."
texture_surface(t::SdlTexture)::Ptr{SDL_Surface} = ws_pointer(SDL_Surface, t.surface)
surface_ref(s::Ptr{SDL_Surface})::WsRef = s == C_NULL ? nothing : WsPointer{SDL_Surface}(s)

mutable struct sdltexture_state
    white::Union{Nothing, SdlTexture}  # of white_texture()
end
const S_sdltexture = sdltexture_state(nothing)

# PORT: sdltexture.c PREMULTIPLIED
const PREMULTIPLIED = "xpce.premultiplied"

# PORT: sdltexture.c is_premultiplied
"""
ARGB8888 pixels we made from an image or drew using Cairo have their colour multiplied by alpha, as Cairo does. We mark such
surfaces, so copying them to and from images is a plain copy and the renderer blends them correctly.
"""
@pce function is_premultiplied(s::Ptr{SDL_Surface})::Bool
    return SDL_GetBooleanProperty(SDL_GetSurfaceProperties(s), PREMULTIPLIED, false)
end

# PORT: sdltexture.c set_premultiplied
@pce function set_premultiplied(s::Ptr{SDL_Surface}, val::Bool)::Nothing
    SDL_SetBooleanProperty(SDL_GetSurfaceProperties(s), PREMULTIPLIED, val)
end

# PORT: sdltexture.c for_created_frames
"Call `func(fr, wfr, closure)` for every frame that has a window."
@pce function for_created_frames(func::Function, closure::PceAny)::Nothing
    dm = TheDisplayManager()

    dm === nothing && return nothing

    @for_cell c1 dm.members begin
        d = DisplayObj(c1.value)

        @for_cell c2 d.frames begin
            fr = FrameObj(c2.value)

            ws_created_frame(fr) && func(fr, fr.ws_ref::ws_frame, closure)
        end
    end
end

# PORT: sdltexture.c find_frame_texture
@pce function find_frame_texture(wfr::ws_frame, t::PceAny)::Union{Nothing, frame_texture}
    for i in 1:wfr.ntextures
        wfr.textures[i].owner == t && return wfr.textures[i]
    end

    return nothing
end

# PORT: sdltexture.c add_frame_texture
@pce function add_frame_texture(wfr::ws_frame, t::PceAny)::Union{Nothing, frame_texture}
    if wfr.ntextures == wfr.atextures
        n = wfr.atextures != 0 ? wfr.atextures * 2 : 4

        resize!(wfr.textures, n)
        wfr.atextures = n
    end

    ft = frame_texture(t, C_NULL, SDL_PIXELFORMAT_UNKNOWN, false, false, true, -1)
    wfr.ntextures += 1
    wfr.textures[wfr.ntextures] = ft

    return ft
end

# PORT: sdltexture.c create_texture
"Create a streaming texture of `format` for the pixels of `surf`. A YUV texture uses the colour space of the camera that made them."
@pce function create_texture(
    r::Ptr{SDL_Renderer}, format::SDL_PixelFormat, surf::Ptr{SDL_Surface}
)::Ptr{SDL_Texture}
    props = SDL_CreateProperties()
    s = unsafe_load(surf)

    SDL_SetNumberProperty(props, SDL_PROP_TEXTURE_CREATE_FORMAT_NUMBER, format)
    SDL_SetNumberProperty(
        props, SDL_PROP_TEXTURE_CREATE_ACCESS_NUMBER, SDL_TEXTUREACCESS_STREAMING
    )
    SDL_SetNumberProperty(props, SDL_PROP_TEXTURE_CREATE_WIDTH_NUMBER, s.w)
    SDL_SetNumberProperty(props, SDL_PROP_TEXTURE_CREATE_HEIGHT_NUMBER, s.h)
    if SDL_ISPIXELFORMAT_FOURCC(format)
        SDL_SetNumberProperty(
            props, SDL_PROP_TEXTURE_CREATE_COLORSPACE_NUMBER, SDL_GetSurfaceColorspace(surf)
        )
    end
    tex = SDL_CreateTextureWithProperties(r, props)
    SDL_DestroyProperties(props)

    return tex
end

# PORT: sdltexture.c renderer_supports
"Can the renderer draw textures of `format` itself? SDL accepts more formats, converting them on the CPU for each upload."
@pce function renderer_supports(r::Ptr{SDL_Renderer}, format::SDL_PixelFormat)::Bool
    f = Ptr{SDL_PixelFormat}(
        SDL_GetPointerProperty(
            SDL_GetRendererProperties(r), SDL_PROP_RENDERER_TEXTURE_FORMATS_POINTER, C_NULL
        )
    )

    f == C_NULL && return false
    i = 1
    while unsafe_load(f, i) != SDL_PIXELFORMAT_UNKNOWN
        unsafe_load(f, i) == format && return true
        i += 1
    end

    return false
end

# PORT: sdltexture.c is_software_renderer
"""
The software renderer draws triangles (SDL_RenderGeometry(), SDL_RenderTextureAffine()) ignoring the premultiplied blend modes: the
texture replaces what is below. We therefore give it textures with straight alpha.
"""
@pce function is_software_renderer(r::Ptr{SDL_Renderer})::Bool
    name = SDL_GetRendererName(r)

    return name != C_NULL && unsafe_string(name) == SDL_SOFTWARE_RENDERER
end

# PORT: sdltexture.c unpremultiply_surface
"Divide the colours of the ARGB8888 surface `s` by alpha."
@pce function unpremultiply_surface(s::Ptr{SDL_Surface})::Nothing
    sf = unsafe_load(s)
    for y in 0:(sf.h - 1)
        p = Ptr{UInt32}(Ptr{UInt8}(sf.pixels) + y * sf.pitch)

        for x in 1:sf.w
            v = unsafe_load(p, x)
            a = v >> 24

            if a > 0 && a < 255
                r = min(
                    UInt32(255),
                    div(((v >> 16) & 0xff) * UInt32(255) + div(a, UInt32(2)), a)
                )
                g = min(
                    UInt32(255), div(((v >> 8) & 0xff) * UInt32(255) + div(a, UInt32(2)), a)
                )
                b = min(UInt32(255), div((v & 0xff) * UInt32(255) + div(a, UInt32(2)), a))

                unsafe_store!(p, (a << 24) | (r << 16) | (g << 8) | b, x)
            end
        end
    end
end

# PORT: sdltexture.c sdl_frame_texture
"""
The texture of `t` in the renderer of `fr`, made or uploaded if needed. The texture has the format of the surface if the renderer
supports it. A YUV format the renderer does not support, such as the YUY2 of many cameras, is converted to NV12 that most renderers
convert to RGB on the GPU. Otherwise we leave the conversion to SDL and as a last resort convert to ARGB8888 ourselves.
"""
@pce function sdl_frame_texture(fr::FrameObj, t::SdlTexture)::Union{Nothing, frame_texture}
    wfr = fr.ws_ref::ws_frame
    surf = texture_surface(t)

    ft = find_frame_texture(wfr, t)                        # also if empty, so ->changed redraws us
    ft === nothing && (ft = add_frame_texture(wfr, t)::frame_texture)
    surf == C_NULL && return nothing
    s = unsafe_load(surf)
    (s.w <= 0 || s.h <= 0) && return nothing

    if ft.texture != C_NULL
        tex = unsafe_load(ft.texture)
        if tex.w != s.w || tex.h != s.h || ft.made_for != s.format ||
            ft.premultiplied != is_premultiplied(surf)
            SDL_DestroyTexture(ft.texture)
            ft.texture = C_NULL
        end
    end

    if ft.texture == C_NULL
        formats = SDL_PixelFormat[]

        if SDL_ISPIXELFORMAT_FOURCC(s.format) &&
            !renderer_supports(wfr.ws_renderer, s.format) &&
            renderer_supports(wfr.ws_renderer, SDL_PIXELFORMAT_NV12)
            push!(formats, SDL_PIXELFORMAT_NV12)
        end
        push!(formats, s.format)
        push!(formats, SDL_PIXELFORMAT_ARGB8888)

        for format in formats
            ft.texture == C_NULL || break
            ft.texture = create_texture(wfr.ws_renderer, format, surf)
            if ft.texture == C_NULL
                @DEBUG NAME_sdl Cprintf(
                    "%s: no %s texture: %s\n",
                    pp(t), unsafe_string(SDL_GetPixelFormatName(format)),
                    unsafe_string(SDL_GetError())
                )
            end
        end
        if ft.texture == C_NULL
            Cprintf("%s: cannot create texture: %s\n", pp(t), unsafe_string(SDL_GetError()))
            return nothing
        end
        @DEBUG NAME_sdl Cprintf(
            "%s: %s texture for %s in %s renderer\n",
            pp(t), unsafe_string(SDL_GetPixelFormatName(unsafe_load(ft.texture).format)),
            unsafe_string(SDL_GetPixelFormatName(s.format)),
            unsafe_string(SDL_GetRendererName(wfr.ws_renderer))
        )
        ft.made_for = s.format
        ft.premultiplied = is_premultiplied(surf)
        ft.straight =
            ft.premultiplied &&
            unsafe_load(ft.texture).format == SDL_PIXELFORMAT_ARGB8888 &&
            is_software_renderer(wfr.ws_renderer)
        ft.stale = true
    end

    if ft.stale
        format = unsafe_load(ft.texture).format
        if ft.straight
            copy_ = SDL_ConvertSurface(surf, SDL_PIXELFORMAT_ARGB8888)

            if copy_ != C_NULL
                unpremultiply_surface(copy_)
                c = unsafe_load(copy_)
                SDL_UpdateTexture(ft.texture, C_NULL, c.pixels, c.pitch)
                SDL_DestroySurface(copy_)
            end
        elseif format == s.format
            SDL_UpdateTexture(ft.texture, C_NULL, s.pixels, s.pitch)
        else
            cs = if SDL_ISPIXELFORMAT_FOURCC(format)
                SDL_GetSurfaceColorspace(surf)
            else
                SDL_COLORSPACE_SRGB
            end
            conv = SDL_ConvertSurfaceAndColorspace(surf, format, C_NULL, cs, 0)

            if conv != C_NULL
                c = unsafe_load(conv)
                SDL_UpdateTexture(ft.texture, C_NULL, c.pixels, c.pitch)
                SDL_DestroySurface(conv)
            end
        end
        ft.stale = false
    end

    return ft
end

# PORT: sdltexture.c sdl_frame_free_textures
"Called before the renderer of a frame is destroyed or after it lost its textures."
@pce function sdl_frame_free_textures(fr::FrameObj)::Nothing
    wfr = fr.ws_ref::Union{Nothing, WsFrame}

    if wfr isa ws_frame && !isempty(wfr.textures)
        for i in 1:wfr.ntextures
            if wfr.textures[i].texture != C_NULL
                SDL_DestroyTexture(wfr.textures[i].texture)
            end
        end
        empty!(wfr.textures)
        wfr.ntextures = 0
        wfr.atextures = 0
    end
end

# PORT: sdltexture.c forget_texture
@pce function forget_texture(fr::FrameObj, wfr::ws_frame, closure::PceAny)::Nothing
    ft = find_frame_texture(wfr, closure)

    if ft !== nothing
        ft.texture != C_NULL && SDL_DestroyTexture(ft.texture)
        i = findfirst(e -> e === ft, view(wfr.textures, 1:wfr.ntextures))::Int
        wfr.textures[i] = wfr.textures[wfr.ntextures]
        wfr.ntextures -= 1
    end
end

# PORT: sdltexture.c stale_texture
@pce function stale_texture(fr::FrameObj, wfr::ws_frame, closure::PceAny)::Nothing
    ft = find_frame_texture(wfr, closure)

    if ft !== nothing
        ft.stale = true
        isdefined(GD, :ChangedFrames) && addChain(GD.ChangedFrames, fr)
    end
end

# ── sdl_texture ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdltexture.c empty_surface
@pce function empty_surface(w::Int, h::Int)::Ptr{SDL_Surface}
    s = SDL_CreateSurface(w, h, SDL_PIXELFORMAT_ARGB8888)

    if s != C_NULL
        SDL_ClearSurface(s, 0.0f0, 0.0f0, 0.0f0, 0.0f0)
        set_premultiplied(s, true)
    end

    return s
end

# PORT: sdltexture.c image_surface
"A copy of the pixels of `image`, premultiplied as Cairo has them."
@pce function image_surface(image::Image)::Ptr{SDL_Surface}
    cs = pceImage2CairoSurface(image)

    cs == C_NULL && return Ptr{SDL_Surface}(C_NULL)

    cairo_surface_flush(cs)
    w = cairo_image_surface_get_width(cs)
    h = cairo_image_surface_get_height(cs)
    stride = cairo_image_surface_get_stride(cs)
    data = Ptr{UInt8}(cairo_image_surface_get_data(cs))
    s = SDL_CreateSurface(w, h, SDL_PIXELFORMAT_ARGB8888)

    if s != C_NULL
        sf = unsafe_load(s)
        for y in 0:(h - 1)
            unsafe_copyto!(Ptr{UInt8}(sf.pixels) + y * sf.pitch, data + y * stride, w * 4)
        end
        set_premultiplied(s, true)
    end

    return s
end

# PORT: sdltexture.c replace_surface
@pce function replace_surface(t::SdlTexture, s::Ptr{SDL_Surface})::Nothing
    t.surface === nothing || SDL_DestroySurface(texture_surface(t))
    t.surface = surface_ref(s)
end

# PORT: sdltexture.c graphical_texture
"""
Render `gr` into a new texture of the size of its bounding box, including space for, e.g., a glow. The origin of `gr`, i.e., the
point (0,0) of its coordinates, becomes the hot spot, so a figure drawn around (0,0) rotates around that point.
"""
@pce function graphical_texture(t::SdlTexture, gr::Graphical)::status
    ComputeGraphical(gr)
    x, y, w, h = NormaliseArea(
        valInt(gr.area.x), valInt(gr.area.y), valInt(gr.area.w), valInt(gr.area.h)
    )
    m = get_extension_margin_graphical(gr)
    s = empty_surface(max(w + 2 * m, 1), max(h + 2 * m, 1))

    s == C_NULL &&
        return errorPce(t, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))
    t.surface = surface_ref(s)

    hx, hy = m - x, m - y
    sf = unsafe_load(s)
    if hx >= 0 && hy >= 0 && hx < sf.w && hy < sf.h
        @assign t hot_spot newObject(GD.ClassPoint, toInt(hx), toInt(hy))
    end

    return ws_sdl_texture_draw_in(t, gr, answerObject(GD.ClassPoint, toInt(m), toInt(m)))
end

# PORT: sdltexture.c ws_init_sdl_texture
@pce function ws_init_sdl_texture(t::SdlTexture, from::PceAny)::status
    s = Ptr{SDL_Surface}(C_NULL)

    isDefault(from) && return SUCCEED
    if instanceOfObject(from, GD.ClassImage)
        s = image_surface(from)
        if s != C_NULL && notNil(Image(from).hot_spot)
            hs = Image(from).hot_spot

            @assign t hot_spot newObject(GD.ClassPoint, hs.x, hs.y)
        end
    elseif instanceOfObject(from, GD.ClassGraphical)
        return graphical_texture(t, from)
    elseif instanceOfObject(from, GD.ClassSize)
        sz = Size(from)

        s = empty_surface(valInt(sz.w), valInt(sz.h))
    end

    s == C_NULL &&
        return errorPce(t, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))

    t.surface = surface_ref(s)
    return SUCCEED
end

# PORT: sdltexture.c ws_destroy_sdl_texture
@pce function ws_destroy_sdl_texture(t::SdlTexture)::Nothing
    for_created_frames(forget_texture, t)

    if t.surface !== nothing
        SDL_DestroySurface(texture_surface(t))
        t.surface = nothing
    end
end

# PORT: sdltexture.c ws_sdl_texture_changed
@pce function ws_sdl_texture_changed(t::SdlTexture)::Nothing
    for_created_frames(stale_texture, t)
end

# PORT: sdltexture.c ws_sdl_texture_set_surface
"""
Copy the pixels of `surf` into `t`, keeping their format. Used for the frames of a camera, which must be copied before they are given
back. MJPG is decoded as the renderer cannot handle it.
"""
@pce function ws_sdl_texture_set_surface(t::SdlTexture, surf::Ptr{SDL_Surface})::status
    decoded = Ptr{SDL_Surface}(C_NULL)
    old = texture_surface(t)
    s = unsafe_load(surf)

    if s.format == SDL_PIXELFORMAT_MJPG
        decoded = ws_decode_mjpg(Ptr{UInt8}(s.pixels), Int(s.pitch))
        if decoded == C_NULL
            return errorPce(t, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))
        end
        surf = decoded
        s = unsafe_load(surf)
    end

    if old != C_NULL && same_pixels_shape(unsafe_load(old), s) &&
        copy_pixels(s, unsafe_load(old))
        SDL_SetSurfaceColorspace(old, SDL_GetSurfaceColorspace(surf))
    else
        copy_ = decoded != C_NULL ? decoded : SDL_DuplicateSurface(surf)

        copy_ == C_NULL &&
            return errorPce(t, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))
        copy_ == decoded && (decoded = Ptr{SDL_Surface}(C_NULL))
        old != C_NULL && SDL_DestroySurface(old)
        t.surface = surface_ref(copy_)
    end

    decoded != C_NULL && SDL_DestroySurface(decoded)
    set_premultiplied(texture_surface(t), false)
    ws_sdl_texture_changed(t)

    return SUCCEED
end
"The two halves of the condition in ws_sdl_texture_set_surface(): equal size and format, and SDL_ConvertPixels() from `s` to `old`."
same_pixels_shape(old::SDL_Surface, s::SDL_Surface)::Bool =
    old.w == s.w && old.h == s.h && old.format == s.format
function copy_pixels(s::SDL_Surface, old::SDL_Surface)::Bool
    return SDL_ConvertPixels(
        s.w, s.h, s.format, s.pixels, s.pitch, old.format, old.pixels, old.pitch
    )
end

# PORT: sdltexture.c ws_sdl_texture_swap_surface
"""
Make `surf` the pixels of `t`, without copying, and return the surface it had, which the caller now owns. Used to show the frames of
a video, which recycles the surfaces it gets back.
"""
@pce function ws_sdl_texture_swap_surface(
    t::SdlTexture, surf::Ptr{SDL_Surface}
)::Ptr{SDL_Surface}
    old = texture_surface(t)

    t.surface = surface_ref(surf)
    set_premultiplied(surf, false)
    ws_sdl_texture_changed(t)

    return old
end

# PORT: sdltexture.c ws_sdl_texture_from_image
@pce function ws_sdl_texture_from_image(t::SdlTexture, image::Image)::status
    s = image_surface(image)

    s == C_NULL &&
        return errorPce(t, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))

    replace_surface(t, s)
    ws_sdl_texture_changed(t)

    return SUCCEED
end

# PORT: sdltexture.c ws_sdl_texture_to_image
"""
Copy the pixels into `image`, converting them to ARGB. Our ARGB is premultiplied or opaque, so ws_set_image_pixels() can copy it.
"""
@pce function ws_sdl_texture_to_image(t::SdlTexture, image::Image)::status
    t.surface === nothing && return errorPce(t, NAME_noData)

    return ws_set_image_pixels(image, texture_surface(t))
end

# PORT: sdltexture.c argb_surface
"Make the pixels premultiplied ARGB8888, so Cairo can draw on them."
@pce function argb_surface(t::SdlTexture)::Bool
    s = texture_surface(t)

    if unsafe_load(s).format == SDL_PIXELFORMAT_ARGB8888
        if !is_premultiplied(s)
            SDL_PremultiplySurfaceAlpha(s, false)
            set_premultiplied(s, true)
        end
        return true
    end

    argb = SDL_ConvertSurface(s, SDL_PIXELFORMAT_ARGB8888)
    argb == C_NULL && return false
    SDL_PremultiplySurfaceAlpha(argb, false)
    set_premultiplied(argb, true)
    replace_surface(t, argb)

    return true
end

# PORT: sdltexture.c paint_in_texture
@pce function paint_in_texture(gr::Graphical, a::Area, cs::Ptr{cairo_surface_t})::Nothing
    d_surface(cs, valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h))
    d_modify()
    RedrawArea(gr, a)
    d_done()
end

# PORT: sdltexture.c ws_sdl_texture_draw_in
"Paint `gr` onto the pixels using Cairo. Pixels that are not ARGB, e.g., the YUV of a camera, are converted first."
@pce function ws_sdl_texture_draw_in(t::SdlTexture, gr::Graphical, pos::Point)::status
    t.surface === nothing && return errorPce(t, NAME_noData)
    if !argb_surface(t)
        return errorPce(t, NAME_cannotCreate, CtoName(unsafe_string(SDL_GetError())))
    end

    s = unsafe_load(texture_surface(t))
    cs = cairo_image_surface_create_for_data(
        Ptr{UInt8}(s.pixels), CAIRO_FORMAT_ARGB32, s.w, s.h, s.pitch
    )
    if cairo_surface_status(cs) != CAIRO_STATUS_SUCCESS
        cairo_surface_destroy(cs)
        return errorPce(
            t, NAME_cannotCreate,
            CtoName(unsafe_string(cairo_status_to_string(cairo_surface_status(cs))))
        )
    end

    rc = drawInGraphical(
        gr, pos, s.w, s.h, (g, a, _) -> paint_in_texture(g, a, cs), nothing
    )
    cairo_surface_flush(cs)
    cairo_surface_destroy(cs)
    ws_sdl_texture_changed(t)

    return rc
end

# PORT: sdltexture.c ws_sdl_texture_image
@pce function ws_sdl_texture_image(t::SdlTexture)::Union{Nothing, Image}
    image = newObject(GD.ClassImage, NIL, ONE, ONE, NAME_pixmap)

    if image !== nothing && t.surface !== nothing && !ws_sdl_texture_to_image(t, image)
        return nothing
    end

    return image
end

# PORT: sdltexture.c ws_sdl_texture_size
@pce function ws_sdl_texture_size(t::SdlTexture)::Union{Nothing, Size}
    w = t.surface !== nothing ? unsafe_load(texture_surface(t)).w : 0
    h = t.surface !== nothing ? unsafe_load(texture_surface(t)).h : 0

    return newObject(GD.ClassSize, toInt(w), toInt(h))
end

# PORT: sdltexture.c ws_sdl_texture_format
"SDL_PIXELFORMAT_YUY2 -> yuy2"
@pce function ws_sdl_texture_format(t::SdlTexture)::Name
    t.surface === nothing && return NIL

    s = unsafe_string(SDL_GetPixelFormatName(unsafe_load(texture_surface(t)).format))

    return CtoName(lowercase(first(chopprefix(s, "SDL_PIXELFORMAT_"), 63)))
end

# ── layers ──────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdltexture.c layer_canvas
"What layers are drawn on: the layers, the background, the size and the scroll offset. See window_canvas()."
struct layer_canvas
    layers::Chain                      # sdl_layer objects, bottom first
    background::PceAny                 # colour or not
    w::Float32                         # size
    h::Float32
    sx::Float32                        # scroll offset
    sy::Float32
end

# PORT: sdltexture.c window_canvas
"C fills in the struct it is given."
@pce function window_canvas(sw::SdlWindow)::layer_canvas
    return layer_canvas(
        sw.layers, sw.background, valNum(sw.area.w), valNum(sw.area.h),
        valNum(sw.scroll_offset.x), valNum(sw.scroll_offset.y)
    )
end

# A layer shows an sdl_texture or an sdl_canvas. The functions below hide the difference.

# PORT: sdltexture.c canvas_size
@pce function canvas_size(c::SdlCanvas, w::Ref{Int}, h::Ref{Int})::Bool
    w[] = valInt(c.size.w)
    h[] = valInt(c.size.h)

    return w[] > 0 && h[] > 0
end

# PORT: sdltexture.c layer_source_size
"The size of what layer `l` shows. False if it shows no pixels."
@pce function layer_source_size(l::SdlLayer, w::Ref{Int}, h::Ref{Int})::Bool
    instanceOfObject(l.texture, GD.ClassSdlCanvas) && return canvas_size(l.texture, w, h)
    isNil(l.texture) && return false

    sp = texture_surface(SdlTexture(l.texture))
    sp == C_NULL && return false
    s = unsafe_load(sp)

    (s.w <= 0 || s.h <= 0) && return false
    w[] = s.w
    h[] = s.h

    return true
end

# PORT: sdltexture.c layer_hot_spot
@pce function layer_hot_spot(l::SdlLayer)::Point
    instanceOfObject(l.texture, GD.ClassSdlTexture) && return SdlTexture(l.texture).hot_spot

    return NIL
end

# PORT: sdltexture.c layer_frame_texture
"The GPU texture of what layer `l` shows in frame `fr`. A canvas has been drawn by sdl_render_canvases()."
@pce function layer_frame_texture(fr::FrameObj, l::SdlLayer)::Union{Nothing, frame_texture}
    instanceOfObject(l.texture, GD.ClassSdlCanvas) &&
        return canvas_frame_texture(fr, l.texture)

    return sdl_frame_texture(fr, l.texture)
end

# PORT: sdltexture.c layer_argb_surface
"What layer `l` shows as a new ARGB8888 surface with premultiplied alpha, for drawing with Cairo."
@pce function layer_argb_surface(l::SdlLayer)::Ptr{SDL_Surface}
    instanceOfObject(l.texture, GD.ClassSdlCanvas) && return canvas_surface(l.texture)

    s = texture_surface(SdlTexture(l.texture))
    argb = SDL_ConvertSurface(s, SDL_PIXELFORMAT_ARGB8888)

    if argb != C_NULL && !is_premultiplied(s)
        SDL_PremultiplySurfaceAlpha(argb, false)
    end

    return argb
end

# PORT: sdltexture.c layer_map
mutable struct layer_map
    xx::Float64                        # x' = xx*x + xy*y + tx, ...
    xy::Float64
    yx::Float64
    yy::Float64
    tx::Float64
    ty::Float64
end
layer_map() = layer_map(1, 0, 0, 1, 0, 0)

# PORT: sdltexture.c layer_layout
"""
Where a layer of a window shows which part of its texture. The layout places the part `src` of the texture on the rectangle `dst` in
the coordinates of the window, according to <-scale. Using `none`, its hot spot is at the top-left of <-area. Using `tile`, `src` is
repeated at its own size to fill `dst`, the first tile at `tile`. If `sliced`, `centre` is the part of `src` that stretches or tiles
in both directions; see sdl_layer<-slices.

`map` maps the layout onto the device pixels of the renderer: it flips around the centre of `dst`, rotates by <-angle around the hot
spot or else the centre, applies <-transform and scrolling and finally the position and pixel density of the window.
"""
mutable struct layer_layout
    src::SDL_FRect                     # part of the texture
    dst::SDL_FRect                     # where in the window
    tiled::Bool                        # scale is `tile`
    tile::SDL_FPoint                   # top-left of the first tile
    sliced::Bool                       # nine parts
    centre::SDL_FRect                  # centre part of `src`
    map::layer_map                     # window -> device pixels
end
function layer_layout()
    none = SDL_FRect(0, 0, 0, 0)
    return layer_layout(none, none, false, SDL_FPoint(0, 0), false, none, layer_map())
end

# PORT: sdltexture.c layer_quad
"""
Part `src` of a texture on the parallelogram with corners `origin` (top-left of `src`), `right` (top-right) and `down` (bottom-left),
in device pixels.
"""
struct layer_quad
    src::SDL_FRect
    origin::SDL_FPoint
    right::SDL_FPoint
    down::SDL_FPoint
end

# PORT: sdltexture.c map_then
"m := n o m, where n is given by its coefficients"
@pce function map_then(
    m::layer_map, xx::Float64, xy::Float64, yx::Float64, yy::Float64, tx::Float64,
    ty::Float64
)::Nothing
    oxx, oxy, oyx, oyy, otx, oty = m.xx, m.xy, m.yx, m.yy, m.tx, m.ty

    m.xx = xx * oxx + xy * oyx
    m.xy = xx * oxy + xy * oyy
    m.yx = yx * oxx + yy * oyx
    m.yy = yx * oxy + yy * oyy
    m.tx = xx * otx + xy * oty + tx
    m.ty = yx * otx + yy * oty + ty
end

# PORT: sdltexture.c map_point
@pce function map_point(m::layer_map, x::Float64, y::Float64)::SDL_FPoint
    return SDL_FPoint(m.xx * x + m.xy * y + m.tx, m.yx * x + m.yy * y + m.ty)
end

# PORT: sdltexture.c tile_start
"First tile position at or before `from` for tiles of size `size`, shifted by `offset`."
@pce function tile_start(from::Float32, size::Float32, offset::Float32)::Float32
    t = from + rem(offset, size)

    return t > from ? t - size : t
end

# PORT: sdltexture.c layer_geometry
"""
Compute the layout of `l` on `cv`, whose top-left is at `ox`,`oy` in device pixels with `scale` device pixels per pixel of `cv`. False
if nothing is shown.
"""
@pce function layer_geometry(
    cv::layer_canvas, l::SdlLayer, ox::Float32, oy::Float32, scale::Float32,
    ly::layer_layout
)::Bool
    twr, thr = Ref(0), Ref(0)

    (l.displayed != ON || !layer_source_size(l, twr, thr)) && return false
    tw, th = twr[], thr[]
    hot_spot = layer_hot_spot(l)

    if isNil(l.source)
        src = SDL_FRect(0, 0, tw, th)
    else
        a = SDL_FRect(
            valNum(l.source.x), valNum(l.source.y), valNum(l.source.w), valNum(l.source.h)
        )
        all_ = SDL_FRect(0, 0, tw, th)
        common = Ref(all_)

        SDL_GetRectIntersectionFloat(Ref(a), Ref(all_), common) || return false
        src = common[]
    end

    if isNil(l.area)
        base = SDL_FRect(0, 0, cv.w, cv.h)
    else
        base = SDL_FRect(
            valNum(l.area.x), valNum(l.area.y), valNum(l.area.w), valNum(l.area.h)
        )
    end
    if src.w <= 0 || src.h <= 0 || (l.scale != NAME_none && (base.w <= 0 || base.h <= 0))
        return false
    end

    ly.tiled = l.scale == NAME_tile
    hot = !ly.tiled && notNil(hot_spot)
    hx = hot ? Float32(valNum(hot_spot.x) - src.x) : src.w / 2
    hy = hot ? Float32(valNum(hot_spot.y) - src.y) : src.h / 2

    if l.scale == NAME_none
        dst = SDL_FRect(base.x - (hot ? hx : 0), base.y - (hot ? hy : 0), src.w, src.h)
    elseif l.scale == NAME_fit
        s = min(base.w / src.w, base.h / src.h)
        w, h = src.w * s, src.h * s

        dst = SDL_FRect(base.x + (base.w - w) / 2, base.y + (base.h - h) / 2, w, h)
    elseif l.scale == NAME_fill
        s = max(base.w / src.w, base.h / src.h)
        w, h = base.w / s, base.h / s

        hx -= (src.w - w) / 2
        hy -= (src.h - h) / 2
        src = SDL_FRect(src.x + (src.w - w) / 2, src.y + (src.h - h) / 2, w, h)
        dst = base
    elseif ly.tiled
        off = notNil(l.offset)

        ly.tile = SDL_FPoint(
            tile_start(base.x, src.w, off ? valNum(l.offset.x) : 0),
            tile_start(base.y, src.h, off ? valNum(l.offset.y) : 0)
        )
        hx = base.w / 2                                    # rotate around the centre
        hy = base.h / 2
        dst = base
    else                                                   # stretch
        dst = base
    end
    ly.src = src
    ly.dst = dst

    ly.sliced = notNil(l.slices) && (l.scale == NAME_stretch || ly.tiled)
    if ly.sliced
        x0, y0 = Float32(valNum(l.slices.x)), Float32(valNum(l.slices.y))
        x1, y1 = Float32(x0 + valNum(l.slices.w)), Float32(y0 + valNum(l.slices.h))

        x0 = SDL_clamp(x0, src.x, src.x + src.w)
        y0 = SDL_clamp(y0, src.y, src.y + src.h)
        x1 = SDL_clamp(x1, x0, src.x + src.w)
        y1 = SDL_clamp(y1, y0, src.y + src.h)
        ly.centre = SDL_FRect(x0, y0, x1 - x0, y1 - y0)
    end

    m = ly.map = layer_map()

    if l.flip == NAME_horizontal || l.flip == NAME_both
        map_then(m, -1, 0, 0, 1, 2 * dst.x + dst.w, 0)
    end
    if l.flip == NAME_vertical || l.flip == NAME_both
        map_then(m, 1, 0, 0, -1, 0, 2 * dst.y + dst.h)
    end

    rad = valNum(l.angle) * Float64(pi) / 180.0
    c, sn = c_cos(rad), c_sin(rad)
    px = Float64(dst.x + (ly.tiled ? hx : hx * dst.w / src.w))
    py = Float64(dst.y + (ly.tiled ? hy : hy * dst.h / src.h))
    map_then(m, c, -sn, sn, c, px - c * px + sn * py, py - sn * px - c * py)

    tr = l.transform
    if notNil(tr)
        map_then(
            m,
            valNum(tr.xx),
            valNum(tr.xy),
            valNum(tr.yx),
            valNum(tr.yy),
            valNum(tr.tx),
            valNum(tr.ty)
        )
    end
    if notNil(l.area) || notNil(tr)
        map_then(m, 1, 0, 0, 1, cv.sx, cv.sy)
    end
    map_then(m, scale, 0, 0, scale, ox, oy)

    return true
end

# PORT: sdltexture.c layer_quad_part
@pce function layer_quad_part(
    ly::layer_layout, src::SDL_FRect, dst::SDL_FRect, func::Function
)::Nothing
    func(
        layer_quad(
            src,
            map_point(ly.map, dst.x, dst.y),
            map_point(ly.map, dst.x + dst.w, dst.y),
            map_point(ly.map, dst.x, dst.y + dst.h)
        )
    )
end

# PORT: sdltexture.c layer_part
"""
Show `src` on `dst`, repeating it at its own size from `start` in the directions `tx` and `ty` and stretching it in the others.
"""
@pce function layer_part(
    ly::layer_layout, src::SDL_FRect, dst::SDL_FRect, tx::Bool, ty::Bool, start::SDL_FPoint,
    func::Function
)::Nothing
    tw = tx ? src.w : dst.w
    th = ty ? src.h : dst.h
    nx = ny = 1
    startx, starty = start.x, start.y

    (src.w <= 0 || src.h <= 0 || dst.w <= 0 || dst.h <= 0) && return nothing
    if tx
        nx = ceil(Int, (dst.x + dst.w - startx) / tw)
    else
        startx = dst.x
    end
    if ty
        ny = ceil(Int, (dst.y + dst.h - starty) / th)
    else
        starty = dst.y
    end

    for j in 0:(ny - 1), i in 0:(nx - 1)
        tile = SDL_FRect(startx + i * tw, starty + j * th, tw, th)
        partr = Ref(tile)

        if SDL_GetRectIntersectionFloat(Ref(tile), Ref(dst), partr)
            part = partr[]
            sx, sy = src.w / tw, src.h / th
            s = SDL_FRect(
                src.x + (part.x - tile.x) * sx, src.y + (part.y - tile.y) * sy, part.w * sx,
                part.h * sy
            )

            layer_quad_part(ly, s, part, func)
        end
    end
end

# PORT: sdltexture.c slice_axis
"""
Split `from`..`from+size` of the source in three at the centre part `c0`..`c1`, and `to`..`to+room` of the window such that the outer
parts keep their size, shrinking them if there is not enough room. C fills in two arrays of four; ours answers them.
"""
@pce function slice_axis(
    from::Float32, size::Float32, c0::Float32, c1::Float32, to::Float32, room::Float32
)::Tuple{NTuple{4, Float32}, NTuple{4, Float32}}
    lo, hi = c0 - from, from + size - c1
    f = lo + hi > room ? room / (lo + hi) : 1.0f0

    return (from, c0, c1, from + size), (to, to + lo * f, to + room - hi * f, to + room)
end

# PORT: sdltexture.c for_layer_quads
"""
Call `func` for the quads that make up the layout: one, one for each (part of a) tile, or those for the nine parts of a sliced
texture.
"""
@pce function for_layer_quads(ly::layer_layout, func::Function)::Nothing
    src, dst = ly.src, ly.dst

    if !ly.sliced
        layer_part(ly, src, dst, ly.tiled, ly.tiled, ly.tile, func)
        return nothing
    end

    c = ly.centre
    sx, dx = slice_axis(src.x, src.w, c.x, c.x + c.w, dst.x, dst.w)
    sy, dy = slice_axis(src.y, src.h, c.y, c.y + c.h, dst.y, dst.h)
    for j in 1:3, i in 1:3
        s = SDL_FRect(sx[i], sy[j], sx[i + 1] - sx[i], sy[j + 1] - sy[j])
        d = SDL_FRect(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])

        layer_part(
            ly, s, d, ly.tiled && i == 2, ly.tiled && j == 2, SDL_FPoint(d.x, d.y), func
        )
    end
end

# PORT: sdltexture.c render_target
struct render_target
    renderer::Ptr{SDL_Renderer}
    texture::Ptr{SDL_Texture}
end

# PORT: sdltexture.c render_quad
"""
Draw the texture onto the parallelogram of `q`. If this is a rectangle, possibly rotated and mirrored, we use
SDL_RenderTextureRotated(): the software renderer implements SDL_RenderTextureAffine() using triangles, which do not support
premultiplied alpha.
"""
@pce function render_quad(q::layer_quad, rt::render_target)::Nothing
    r = rt.renderer
    tex = rt.texture
    ux, uy = q.right.x - q.origin.x, q.right.y - q.origin.y
    vx, vy = q.down.x - q.origin.x, q.down.y - q.origin.y
    w, h = c_hypotf(ux, uy), c_hypotf(vx, vy)

    if w > 0 && h > 0 && abs(ux * vx + uy * vy) <= 1.0f-3 * w * h
        cross = ux * vy - uy * vx                          # < 0: mirrored
        flip = SDL_FLIP_NONE
        ax, ay = ux, uy                                    # direction of the x axis

        if cross < 0                                       # mirror x
            flip = SDL_FLIP_HORIZONTAL
            ax, ay = -ux, -uy
        end
        angle = c_atan2(Float64(ay), Float64(ax)) * 180.0 / Float64(pi)
        cx = q.origin.x + (ux + vx) / 2                    # centre
        cy = q.origin.y + (uy + vy) / 2
        dst = SDL_FRect(cx - w / 2, cy - h / 2, w, h)

        SDL_RenderTextureRotated(r, tex, Ref(q.src), Ref(dst), angle, C_NULL, flip)
    else
        SDL_RenderTextureAffine(
            r, tex, Ref(q.src), Ref(q.origin), Ref(q.right), Ref(q.down)
        )
    end
end

# PORT: sdltexture.c render_upright_tiles
"""
Tiles that are not rotated, flipped or sheared and scaled the same in both directions are drawn by SDL_RenderTextureTiled(), which
uses a single draw with a repeating texture if the renderer can and the tile is the whole texture. `clip` is the clip rectangle of the
window. False if the tiles are not upright.
"""
@pce function render_upright_tiles(
    r::Ptr{SDL_Renderer}, tex::Ptr{SDL_Texture}, ly::layer_layout, clip::SDL_Rect
)::Bool
    m = ly.map
    dst = ly.dst

    if m.xy != 0 || m.yx != 0 || m.xx <= 0 || abs(m.xx - m.yy) > 1e-6 * m.xx
        return false
    end

    a = map_point(m, dst.x, dst.y)
    b = map_point(m, dst.x + dst.w, dst.y + dst.h)
    t = map_point(m, ly.tile.x, ly.tile.y)
    lround(v) = round(Int, v, RoundNearestTiesAway)
    x0, y0 = lround(a.x), lround(a.y)
    area = SDL_Rect(x0, y0, lround(b.x) - x0, lround(b.y) - y0)
    visible = Ref(area)

    if SDL_GetRectIntersection(Ref(area), Ref(clip), visible)
        tiles = SDL_FRect(t.x, t.y, b.x - t.x, b.y - t.y)

        SDL_SetRenderClipRect(r, visible)
        SDL_RenderTextureTiled(r, tex, Ref(ly.src), Float32(m.xx), Ref(tiles))
        SDL_SetRenderClipRect(r, Ref(clip))
    end

    return true
end

# PORT: sdltexture.c layer_blend_mode
"""
The SDL blend mode for <-blend of `l`. Textures without alpha (camera, video) must blend as well, or <-alpha is ignored.
"""
@pce function layer_blend_mode(l::SdlLayer, pm::Bool)::SDL_BlendMode
    l.blend == NAME_add && return pm ? SDL_BLENDMODE_ADD_PREMULTIPLIED : SDL_BLENDMODE_ADD
    l.blend == NAME_mod && return SDL_BLENDMODE_MOD
    l.blend == NAME_mul && return SDL_BLENDMODE_MUL
    l.blend == NAME_none && return SDL_BLENDMODE_NONE

    return pm ? SDL_BLENDMODE_BLEND_PREMULTIPLIED : SDL_BLENDMODE_BLEND
end

# PORT: sdltexture.c layer_cairo_operator
"As layer_blend_mode() for drawing with Cairo."
@pce function layer_cairo_operator(l::SdlLayer)::cairo_operator_t
    l.blend == NAME_add && return CAIRO_OPERATOR_ADD
    (l.blend == NAME_mod || l.blend == NAME_mul) && return CAIRO_OPERATOR_MULTIPLY
    l.blend == NAME_none && return CAIRO_OPERATOR_SOURCE

    return CAIRO_OPERATOR_OVER
end

# PORT: sdltexture.c layer_scale_mode
"Before SDL 3.4 `pixelart` is as `nearest`."
@pce function layer_scale_mode(l::SdlLayer)::SDL_ScaleMode
    l.scale_mode == NAME_nearest && return SDL_SCALEMODE_NEAREST
    if l.scale_mode == NAME_pixelart
        return SDL_VERSION_ATLEAST(3, 4, 0) ? SDL_SCALEMODE_PIXELART : SDL_SCALEMODE_NEAREST
    end

    return SDL_SCALEMODE_LINEAR
end

# PORT: sdltexture.c mesh_map
"""
The map from the coordinates of a mesh to device pixels: through <-transform, scrolling and the position and pixel density of the
window. C fills in the struct it is given.
"""
@pce function mesh_map(
    cv::layer_canvas, l::SdlLayer, ox::Float32, oy::Float32, scale::Float32
)::layer_map
    tr = l.transform
    m = layer_map()

    if notNil(tr)
        map_then(
            m,
            valNum(tr.xx),
            valNum(tr.xy),
            valNum(tr.yx),
            valNum(tr.yy),
            valNum(tr.tx),
            valNum(tr.ty)
        )
    end
    map_then(m, 1, 0, 0, 1, cv.sx, cv.sy)
    map_then(m, scale, 0, 0, scale, ox, oy)
    return m
end

# PORT: sdltexture.c white_texture
"A white pixel, the texture of meshes without a texture. See render_mesh()."
@pce function white_texture()::Union{Nothing, SdlTexture}
    if S_sdltexture.white === nothing
        t::Union{Nothing, SdlTexture} = newObject(
            GD.ClassSdlTexture, newObject(GD.ClassSize, ONE, ONE)
        )

        if t !== nothing && t.surface !== nothing
            s = texture_surface(t)
            SDL_FillSurfaceRect(s, C_NULL, SDL_MapSurfaceRGBA(s, 255, 255, 255, 255))
            protectObject(t)
            S_sdltexture.white = t
        end
    end

    return S_sdltexture.white
end

# PORT: sdltexture.c render_mesh
"""
Draw the mesh of layer `l`. SDL_RenderGeometry() ignores the colour and alpha mod of the texture, so <-alpha and <-tint go into the
colours of the vertices. With a premultiplied texture, these must be premultiplied as well.

The software renderer draws triangles that form a rectangle as a rectangle, ignoring the blend mode if the texture coordinates are
clamped (SDL 3.4). We avoid this by repeating the texture there, and by always using a texture: a white pixel if the layer has none.
Its texture coordinates are the positions, as SDL 3.2 fills a rectangle whose texture coordinates have no size, ignoring the blend
mode. Clamped or repeated, the pixel stays white.
"""
@pce function render_mesh(
    fr::FrameObj, cv::layer_canvas, l::SdlLayer, r::Ptr{SDL_Renderer}, ox::Float32,
    oy::Float32, scale::Float32,
    opacity::Float64
)::Nothing
    md = l.mesh.data
    twr, thr = Ref(0), Ref(0)
    textured = layer_source_size(l, twr, thr)
    tw, th = twr[], thr[]

    (l.displayed != ON || !(md isa sdl_mesh_data) || md.nvertices < 3) && return nothing
    if textured
        ft = layer_frame_texture(fr, l)
    else
        white = white_texture()

        ft = white === nothing ? nothing : sdl_frame_texture(fr, white)
    end
    ft === nothing && return nothing

    v = Vector{SDL_Vertex}(undef, md.nvertices)

    pm = ft.premultiplied && !ft.straight
    none = l.blend == NAME_none
    alpha = Float32(valNum(l.alpha) * opacity)
    tr = tg = tb = 1.0f0

    if notNil(l.tint)
        c = pceColour2SDL_Color(l.tint)

        tr, tg, tb = c.r / 255.0f0, c.g / 255.0f0, c.b / 255.0f0
    end
    m = mesh_map(cv, l, ox, oy, scale)
    for i in 1:md.nvertices
        s = md.vertices[i]
        a = none ? s.color.a : s.color.a * alpha
        k = pm && !none ? a : 1.0f0

        v[i] = SDL_Vertex(
            map_point(m, s.position.x, s.position.y),
            SDL_FColor(s.color.r * tr * k, s.color.g * tg * k, s.color.b * tb * k, a),
            textured ? SDL_FPoint(s.tex_coord.x / tw, s.tex_coord.y / th) : s.position
        )
    end

    SDL_SetTextureBlendMode(ft.texture, layer_blend_mode(l, pm))
    SDL_SetTextureScaleMode(ft.texture, layer_scale_mode(l))
    wrap = SDL_VERSION_ATLEAST(3, 4, 0) && is_software_renderer(r)
    if wrap
        SDL_SetRenderTextureAddressMode(
            r, SDL_TEXTURE_ADDRESS_WRAP, SDL_TEXTURE_ADDRESS_WRAP
        )
    end
    if md.nindices > 0
        SDL_RenderGeometry(r, ft.texture, v, md.nvertices, md.indices, md.nindices)
    else
        SDL_RenderGeometry(r, ft.texture, v, div(md.nvertices, 3) * 3, C_NULL, 0)
    end
    if wrap
        SDL_SetRenderTextureAddressMode(
            r, SDL_TEXTURE_ADDRESS_AUTO, SDL_TEXTURE_ADDRESS_AUTO
        )
    end
end

# PORT: sdltexture.c draw_layers
"Draw the background and layers of `cv` in the renderer of `fr`. `dstrect` is the area of `cv` in device pixels."
@pce function draw_layers(
    fr::FrameObj, cv::layer_canvas, dstrect::SDL_FRect, scale::Float32, opacity::Float64
)::Nothing
    wfr = fr.ws_ref::ws_frame
    r = wfr.ws_renderer
    clip = SDL_Rect(
        floor(Int, dstrect.x), floor(Int, dstrect.y), ceil(Int, dstrect.w),
        ceil(Int, dstrect.h)
    )

    SDL_SetRenderClipRect(r, Ref(clip))
    if instanceOfObject(cv.background, GD.ClassColour)
        c = pceColour2SDL_Color(cv.background)

        SDL_SetRenderDrawBlendMode(r, SDL_BLENDMODE_BLEND)
        SDL_SetRenderDrawColor(r, c.r, c.g, c.b, unsafe_trunc(UInt8, c.a * opacity))
        SDL_RenderFillRect(r, Ref(dstrect))
        SDL_SetRenderDrawBlendMode(r, SDL_BLENDMODE_NONE)
    end

    @for_cell cell_ cv.layers begin
        l = SdlLayer(cell_.value)
        ly = layer_layout()

        if notNil(l.mesh)
            render_mesh(fr, cv, l, r, dstrect.x, dstrect.y, scale, opacity)
            continue
        end
        layer_geometry(cv, l, dstrect.x, dstrect.y, scale, ly) || continue
        ft = layer_frame_texture(fr, l)
        ft === nothing && continue

        # The texture is shared by all layers that show it, so we set its modes for each draw. SDL scales the alpha, but not the
        # RGB, of premultiplied textures by the alpha mod. `none` ignores alpha.
        tex = ft.texture
        pm = ft.premultiplied && !ft.straight
        alpha = Float32(valNum(l.alpha) * opacity)
        rgb = pm && l.blend != NAME_none ? alpha : 1.0f0
        tr = tg = tb = rgb

        if notNil(l.tint)
            tint = pceColour2SDL_Color(l.tint)

            tr *= tint.r / 255.0f0
            tg *= tint.g / 255.0f0
            tb *= tint.b / 255.0f0
        end
        SDL_SetTextureBlendMode(tex, layer_blend_mode(l, pm))
        SDL_SetTextureScaleMode(tex, layer_scale_mode(l))
        SDL_SetTextureAlphaModFloat(tex, alpha)
        SDL_SetTextureColorModFloat(tex, tr, tg, tb)
        if !ly.tiled || ly.sliced || !render_upright_tiles(r, tex, ly, clip)
            rt = render_target(r, tex)
            for_layer_quads(ly, q -> render_quad(q, rt))
        end
    end
    SDL_SetRenderClipRect(r, C_NULL)
end

# PORT: sdltexture.c sdl_draw_layers
@pce function sdl_draw_layers(
    fr::FrameObj, sw::SdlWindow, dstrect::SDL_FRect, scale::Float32, opacity::Float64
)::Nothing
    draw_layers(fr, window_canvas(sw), dstrect, scale, opacity)
end

# PORT: sdltexture.c tint_surface
"Multiply the colours of the ARGB8888 surface `s` by `c`, as SDL_SetTextureColorModFloat() does."
@pce function tint_surface(s::Ptr{SDL_Surface}, tint::Colour)::Nothing
    c = pceColour2SDL_Color(tint)
    sf = unsafe_load(s)

    for y in 0:(sf.h - 1)
        p = Ptr{UInt32}(Ptr{UInt8}(sf.pixels) + y * sf.pitch)

        for x in 1:sf.w
            v = unsafe_load(p, x)
            r = div(((v >> 16) & 0xff) * c.r, UInt32(255))
            g = div(((v >> 8) & 0xff) * c.g, UInt32(255))
            b = div((v & 0xff) * c.b, UInt32(255))

            unsafe_store!(p, (v & 0xff000000) | (r << 16) | (g << 8) | b, x)
        end
    end
end

# PORT: sdltexture.c cairo_paint_layer
"Paint the current source for layer `l`."
@pce function cairo_paint_layer(cr::Ptr{cairo_t}, l::SdlLayer, opacity::Float64)::Nothing
    cairo_pattern_set_filter(
        cairo_get_source(cr),
        l.scale_mode == NAME_linear ? CAIRO_FILTER_BILINEAR : CAIRO_FILTER_NEAREST
    )
    cairo_set_operator(cr, layer_cairo_operator(l))
    if l.blend == NAME_none
        cairo_paint(cr)
    else
        cairo_paint_with_alpha(cr, valNum(l.alpha) * opacity)
    end
end

# PORT: sdltexture.c cairo_quad_context
struct cairo_quad_context
    cr::Ptr{cairo_t}
    surface::Ptr{cairo_surface_t}      # the texture
    layer::SdlLayer
    opacity::Float64
end

# PORT: sdltexture.c cairo_quad
@pce function cairo_quad(q::layer_quad, ctx::cairo_quad_context)::Nothing
    cr = ctx.cr
    m = Ref{cairo_matrix_t}()                              # src pixels -> device pixels

    cairo_matrix_init(
        m,
        (q.right.x - q.origin.x) / q.src.w,
        (q.right.y - q.origin.y) / q.src.w,
        (q.down.x - q.origin.x) / q.src.h,
        (q.down.y - q.origin.y) / q.src.h,
        q.origin.x, q.origin.y
    )
    cairo_save(cr)
    cairo_transform(cr, m)
    cairo_rectangle(cr, 0, 0, q.src.w, q.src.h)
    cairo_clip(cr)
    cairo_set_source_surface(cr, ctx.surface, -q.src.x, -q.src.y)
    cairo_paint_layer(cr, ctx.layer, ctx.opacity)
    cairo_restore(cr)
end

# PORT: sdltexture.c triangle_matrix
"""
The affine map that takes the texture coordinates `uv` of a triangle to its corners `p`. False if the texture coordinates are on a
line.
"""
@pce function triangle_matrix(
    uv::NTuple{3, SDL_FPoint}, p::NTuple{3, SDL_FPoint}, m::Ref{cairo_matrix_t}
)::Bool
    du1, dv1 = Float64(uv[2].x - uv[1].x), Float64(uv[2].y - uv[1].y)
    du2, dv2 = Float64(uv[3].x - uv[1].x), Float64(uv[3].y - uv[1].y)
    det = du1 * dv2 - du2 * dv1

    abs(det) < 1e-9 && return false

    dx1, dy1 = Float64(p[2].x - p[1].x), Float64(p[2].y - p[1].y)
    dx2, dy2 = Float64(p[3].x - p[1].x), Float64(p[3].y - p[1].y)
    a, b = (dx1 * dv2 - dx2 * dv1) / det, (dx2 * du1 - dx1 * du2) / det
    d, e = (dy1 * dv2 - dy2 * dv1) / det, (dy2 * du1 - dy1 * du2) / det

    cairo_matrix_init(
        m, a, d, b, e, p[1].x - a * uv[1].x - b * uv[1].y,
        p[1].y - d * uv[1].x - e * uv[1].y
    )
    return true
end

# PORT: sdltexture.c cairo_mesh
"""
Draw the mesh of `l` with Cairo, one triangle at a time. Colours are interpolated using a mesh pattern. A textured triangle is
painted through the map its texture coordinates define. If its vertices are not white, the texture is multiplied by their average
colour, which is exact for triangles of one colour. As the renderer, we do not anti-alias the edges, which would show seams between
triangles.
"""
@pce function cairo_mesh(
    cr::Ptr{cairo_t}, cv::layer_canvas, l::SdlLayer, wx::Float32, wy::Float32,
    scale::Float32, opacity::Float64
)::Nothing
    md = l.mesh.data
    argb = Ptr{SDL_Surface}(C_NULL)
    cs = Ptr{cairo_surface_t}(C_NULL)

    (l.displayed != ON || !(md isa sdl_mesh_data) || md.nvertices < 3) && return nothing
    if layer_source_size(l, Ref(0), Ref(0))
        argb = layer_argb_surface(l)
        argb == C_NULL && return nothing
        sf = unsafe_load(argb)
        cs = cairo_image_surface_create_for_data(
            sf.pixels, CAIRO_FORMAT_ARGB32, sf.w, sf.h, sf.pitch
        )
    end

    none = l.blend == NAME_none
    alpha = Float32(valNum(l.alpha) * opacity)
    nt = div(md.nindices > 0 ? md.nindices : md.nvertices, 3)

    # set once: the closures below read them
    tint = notNil(l.tint) ? pceColour2SDL_Color(l.tint) : nothing
    tr = tint === nothing ? 1.0f0 : tint.r / 255.0f0
    tg = tint === nothing ? 1.0f0 : tint.g / 255.0f0
    tb = tint === nothing ? 1.0f0 : tint.b / 255.0f0
    m = mesh_map(cv, l, wx, wy, scale)

    for t in 0:(nt - 1)
        s = ntuple(
            k -> md.vertices[md.nindices > 0 ? md.indices[t * 3 + k] + 1 : t * 3 + k],
            Val(3)
        )
        p = map(v -> map_point(m, v.position.x, v.position.y), s)
        uv = map(v -> v.tex_coord, s)
        c = map(
            v -> SDL_FColor(
                v.color.r * tr,
                v.color.g * tg,
                v.color.b * tb,
                none ? v.color.a : v.color.a * alpha
            ), s
        )
        avg_r = avg_g = avg_b = avg_a = 0.0f0

        for ck in c
            avg_r += ck.r / 3
            avg_g += ck.g / 3
            avg_b += ck.b / 3
            avg_a += ck.a / 3
        end

        cairo_save(cr)
        cairo_set_antialias(cr, CAIRO_ANTIALIAS_NONE)
        cairo_move_to(cr, p[1].x, p[1].y)
        cairo_line_to(cr, p[2].x, p[2].y)
        cairo_line_to(cr, p[3].x, p[3].y)
        cairo_close_path(cr)
        cairo_clip(cr)
        cairo_set_operator(cr, layer_cairo_operator(l))

        if cs == C_NULL
            pat = cairo_pattern_create_mesh()

            cairo_mesh_pattern_begin_patch(pat)
            cairo_mesh_pattern_move_to(pat, p[1].x, p[1].y)
            cairo_mesh_pattern_line_to(pat, p[2].x, p[2].y)
            cairo_mesh_pattern_line_to(pat, p[3].x, p[3].y)
            for k in 1:3
                cairo_mesh_pattern_set_corner_color_rgba(
                    pat, k - 1, c[k].r, c[k].g, c[k].b, c[k].a
                )
            end
            cairo_mesh_pattern_end_patch(pat)
            cairo_set_source(cr, pat)
            cairo_paint(cr)
            cairo_pattern_destroy(pat)
        else
            tm = Ref{cairo_matrix_t}()

            if triangle_matrix(uv, p, tm) && cairo_matrix_invert(tm) == CAIRO_STATUS_SUCCESS
                tex = cairo_pattern_create_for_surface(cs)
                white = avg_r > 0.999f0 && avg_g > 0.999f0 && avg_b > 0.999f0

                cairo_pattern_set_matrix(tex, tm)
                cairo_pattern_set_filter(
                    tex,
                    if l.scale_mode == NAME_linear
                        CAIRO_FILTER_BILINEAR
                    else
                        CAIRO_FILTER_NEAREST
                    end
                )
                if !white                                  # texture * colour, in a group
                    cairo_push_group(cr)
                    cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE)
                    cairo_set_source(cr, tex)
                    cairo_paint(cr)
                    cairo_set_operator(cr, CAIRO_OPERATOR_MULTIPLY)
                    cairo_set_source_rgb(cr, avg_r, avg_g, avg_b)
                    cairo_paint(cr)
                    cairo_set_operator(cr, CAIRO_OPERATOR_DEST_IN)
                    cairo_set_source(cr, tex)
                    cairo_paint(cr)
                    cairo_pop_group_to_source(cr)
                    cairo_set_operator(cr, layer_cairo_operator(l))
                else
                    cairo_set_source(cr, tex)
                end
                if none
                    cairo_paint(cr)
                else
                    cairo_paint_with_alpha(cr, avg_a)
                end
                cairo_pattern_destroy(tex)
            end
        end
        cairo_restore(cr)
    end

    if cs != C_NULL
        cairo_surface_destroy(cs)
        SDL_DestroySurface(argb)
    end
end

# PORT: sdltexture.c cairo_layers
"""
As draw_layers(), drawing onto a Cairo context for <-image of a frame or window. `cv` is at `wx`,`wy` in device pixels.
"""
@pce function cairo_layers(
    cr::Ptr{cairo_t}, cv::layer_canvas, wx::Float32, wy::Float32, scale::Float32,
    opacity::Float64
)::Nothing
    cairo_save(cr)
    cairo_rectangle(cr, wx, wy, cv.w * scale, cv.h * scale)
    cairo_clip(cr)
    if instanceOfObject(cv.background, GD.ClassColour)
        c = pceColour2SDL_Color(cv.background)

        cairo_set_source_rgba(cr, c.r / 255.0, c.g / 255.0, c.b / 255.0, c.a / 255.0)
        cairo_paint_with_alpha(cr, opacity)
    end

    @for_cell cell_ cv.layers begin
        l = SdlLayer(cell_.value)
        ly = layer_layout()

        if notNil(l.mesh)
            cairo_mesh(cr, cv, l, wx, wy, scale, opacity)
            continue
        end

        layer_geometry(cv, l, wx, wy, scale, ly) || continue
        argb = layer_argb_surface(l)
        argb == C_NULL && continue

        notNil(l.tint) && tint_surface(argb, l.tint)
        sf = unsafe_load(argb)
        cs = cairo_image_surface_create_for_data(
            sf.pixels, CAIRO_FORMAT_ARGB32, sf.w, sf.h, sf.pitch
        )
        tile = Ptr{cairo_surface_t}(C_NULL)
        src, dst = ly.src, ly.dst
        m = Ref{cairo_matrix_t}()                          # window -> device pixels

        cairo_matrix_init(
            m, ly.map.xx, ly.map.yx, ly.map.xy, ly.map.yy, ly.map.tx, ly.map.ty
        )
        inv_ = Ref(m[])
        if cairo_matrix_invert(inv_) != CAIRO_STATUS_SUCCESS
            cairo_surface_destroy(cs)                      # zero size: nothing to show
            SDL_DestroySurface(argb)
            continue
        end
        if ly.sliced
            ctx = cairo_quad_context(cr, cs, l, opacity)

            for_layer_quads(ly, q -> cairo_quad(q, ctx))
            cairo_surface_destroy(cs)
            SDL_DestroySurface(argb)
            continue
        end
        cairo_save(cr)
        cairo_transform(cr, m)
        cairo_rectangle(cr, dst.x, dst.y, dst.w, dst.h)
        cairo_clip(cr)
        if ly.tiled
            tile = cairo_surface_create_for_rectangle(cs, src.x, src.y, src.w, src.h)
            cairo_translate(cr, ly.tile.x, ly.tile.y)
            cairo_set_source_surface(cr, tile, 0, 0)
            cairo_pattern_set_extend(cairo_get_source(cr), CAIRO_EXTEND_REPEAT)
        else
            cairo_translate(cr, dst.x, dst.y)
            cairo_scale(cr, dst.w / src.w, dst.h / src.h)
            cairo_set_source_surface(cr, cs, -src.x, -src.y)
        end
        cairo_paint_layer(cr, l, opacity)
        cairo_restore(cr)

        tile != C_NULL && cairo_surface_destroy(tile)
        cairo_surface_destroy(cs)
        SDL_DestroySurface(argb)
    end
    cairo_restore(cr)
end

# PORT: sdltexture.c sdl_cairo_layers
@pce function sdl_cairo_layers(
    cr::Ptr{cairo_t}, sw::SdlWindow, wx::Float32, wy::Float32, scale::Float32,
    opacity::Float64
)::Nothing
    cairo_layers(cr, window_canvas(sw), wx, wy, scale, opacity)
end

# ── Meshes ──────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdltexture.c mesh_data
@pce function mesh_data(m::SdlMesh)::sdl_mesh_data
    m.data === nothing && (m.data = sdl_mesh_data())

    return m.data
end

# PORT: sdltexture.c mesh_room
@pce function mesh_room(md::sdl_mesh_data, nv::Int, ni::Int)::Bool
    if nv > md.avertices
        n = max(nv, md.avertices * 2)

        resize!(md.vertices, n)
        md.avertices = n
    end
    if ni > md.aindices
        n = max(ni, md.aindices * 2)

        resize!(md.indices, n)
        md.aindices = n
    end

    return true
end

# PORT: sdltexture.c ws_destroy_sdl_mesh
@pce function ws_destroy_sdl_mesh(m::SdlMesh)::Nothing
    m.data = nothing
end

# PORT: sdltexture.c ws_sdl_mesh_clear
@pce function ws_sdl_mesh_clear(m::SdlMesh)::Nothing
    md = m.data

    md isa sdl_mesh_data && (md.nvertices = md.nindices = 0)
end

# PORT: sdltexture.c ws_sdl_mesh_append
"Append a vertex and return its index or -1 if there is no memory."
@pce function ws_sdl_mesh_append(
    m::SdlMesh, x::Float32, y::Float32, u::Float32, v::Float32, c::Colour
)::Int
    md = mesh_data(m)

    mesh_room(md, md.nvertices + 1, 0) || return -1

    colour = SDL_FColor(1, 1, 1, 1)
    if notDefault(c)
        sc = pceColour2SDL_Color(c)

        colour = SDL_FColor(sc.r / 255.0f0, sc.g / 255.0f0, sc.b / 255.0f0, sc.a / 255.0f0)
    end
    md.vertices[md.nvertices + 1] = SDL_Vertex(SDL_FPoint(x, y), colour, SDL_FPoint(u, v))
    md.nvertices += 1

    return md.nvertices - 1
end

# PORT: sdltexture.c ws_sdl_mesh_triangle
@pce function ws_sdl_mesh_triangle(m::SdlMesh, i0::Int, i1::Int, i2::Int)::status
    md = mesh_data(m)

    mesh_room(md, 0, md.nindices + 3) || return FAIL
    md.indices[md.nindices += 1] = i0
    md.indices[md.nindices += 1] = i1
    md.indices[md.nindices += 1] = i2

    return SUCCEED
end

# PORT: sdltexture.c ws_sdl_mesh_set
"Replace the vertices and indices. The caller checks them."
@pce function ws_sdl_mesh_set(
    m::SdlMesh, v::Vector{SDL_Vertex}, nv::Int, idx::Vector{Cint}, ni::Int
)::status
    md = mesh_data(m)

    mesh_room(md, nv, ni) || return FAIL
    nv > 0 && copyto!(md.vertices, 1, v, 1, nv)
    ni > 0 && copyto!(md.indices, 1, idx, 1, ni)
    md.nvertices = nv
    md.nindices = ni

    return SUCCEED
end

# PORT: sdltexture.c ws_sdl_mesh_count
@pce function ws_sdl_mesh_count(m::SdlMesh)::Int
    md = m.data

    return md isa sdl_mesh_data ? md.nvertices : 0
end

# ── Canvases ────────────────────────────────────────────────────────────────────────────────────────────────────
#
# Each frame that shows an sdl_canvas keeps a target texture of the size of the canvas. sdl_render_canvases() draws the canvases that
# changed before the frame is drawn, a canvas shown by another canvas first. A canvas is drawn again if its generation differs from
# the one drawn, or if what it shows changed: an sdl_texture that is stale in this frame or a canvas drawn in this pass. The pixels
# drawn are premultiplied.
#
# Note that the software renderer ignores premultiplied blending for triangles: a translucent canvas on a sheared layer or mesh is
# drawn incorrectly there.

# PORT: sdltexture.c canvas_frame_texture
@pce function canvas_frame_texture(
    fr::FrameObj, c::SdlCanvas
)::Union{Nothing, frame_texture}
    ft = find_frame_texture(fr.ws_ref::ws_frame, c)

    return ft !== nothing && ft.texture != C_NULL ? ft : nothing
end

# PORT: sdltexture.c canvas_inputs_changed
"Does a layer of `c` show something that changed in this frame? `drawn` holds the canvases drawn in this pass."
@pce function canvas_inputs_changed(
    wfr::ws_frame, c::SdlCanvas, drawn::Vector{SdlCanvas}, ndrawn::Int
)::Bool
    @for_cell cell_ c.layers begin
        l = SdlLayer(cell_.value)

        if instanceOfObject(l.texture, GD.ClassSdlCanvas)
            for i in 1:ndrawn
                EQ(drawn[i], l.texture) && return true
            end
        elseif notNil(l.texture)
            ft = find_frame_texture(wfr, l.texture)

            (ft === nothing || ft.stale) && return true
        end
    end

    return false
end

# PORT: sdltexture.c render_canvas
"Draw the layers of `c` into its texture in `fr`."
@pce function render_canvas(fr::FrameObj, c::SdlCanvas, force::Bool)::Bool
    wfr = fr.ws_ref::ws_frame
    r = wfr.ws_renderer
    wr, hr = Ref(0), Ref(0)

    canvas_size(c, wr, hr) || return false
    w, h = wr[], hr[]
    ft = find_frame_texture(wfr, c)
    ft === nothing && (ft = add_frame_texture(wfr, c)::frame_texture)

    fresh = false
    if ft.texture != C_NULL
        tex = unsafe_load(ft.texture)
        if tex.w != w || tex.h != h
            SDL_DestroyTexture(ft.texture)
            ft.texture = C_NULL
        end
    end
    if ft.texture == C_NULL
        ft.texture = SDL_CreateTexture(
            r, SDL_PIXELFORMAT_ARGB8888, SDL_TEXTUREACCESS_TARGET, w, h
        )
        if ft.texture == C_NULL
            Cprintf("%s: cannot create texture: %s\n", pp(c), unsafe_string(SDL_GetError()))
            return false
        end
        ft.made_for = SDL_PIXELFORMAT_ARGB8888
        ft.premultiplied = true
        ft.straight = false
        fresh = true
    end
    !fresh && !force && ft.generation == c.generation && return false

    prev = SDL_GetRenderTarget(r)
    SDL_SetRenderTarget(r, ft.texture)
    if fresh || c.clear != OFF
        SDL_SetRenderDrawBlendMode(r, SDL_BLENDMODE_NONE)
        SDL_SetRenderDrawColor(r, 0, 0, 0, 0)
        SDL_RenderClear(r)
    end
    cv = layer_canvas(c.layers, c.background, w, h, 0, 0)
    all_ = SDL_FRect(0, 0, w, h)
    draw_layers(fr, cv, all_, 1.0f0, 1.0)
    SDL_SetRenderTarget(r, prev)
    ft.generation = c.generation
    ft.stale = false

    return true
end

# PORT: sdltexture.c canvas_node
mutable struct canvas_node
    canvas::SdlCanvas
    state::Int                         # see below
end

# PORT: sdltexture.c CN_PUSHED
const CN_PUSHED = 1                    # on the stack
# PORT: sdltexture.c CN_EXPANDED
const CN_EXPANDED = 2                  # its canvases are pushed
# PORT: sdltexture.c CN_DONE
const CN_DONE = 3                      # in the order

# PORT: sdltexture.c canvas_search
"""
Collect the canvases shown by the sdl_window objects of a frame, either directly or through other canvases, such that a canvas comes
after the canvases it shows. This is a depth-first search using an explicit stack. A canvas that shows itself, directly or
indirectly, is reported and the cycle is cut.
"""
mutable struct canvas_search
    nodes::Vector{canvas_node}         # canvases seen
    nnodes::Int
    stack::Vector{SdlCanvas}
    nstack::Int
    order::Vector{SdlCanvas}           # result
    norder::Int
end
canvas_search() = canvas_search(canvas_node[], 0, SdlCanvas[], 0, SdlCanvas[], 0)

# PORT: sdltexture.c grow
@inline function grow(v::Vector, need::Int)::Bool
    need > length(v) && resize!(v, max(need, isempty(v) ? 16 : length(v) * 2))

    return true
end

# PORT: sdltexture.c canvas_node_of
@pce function canvas_node_of(cs::canvas_search, c::SdlCanvas)::canvas_node
    for i in 1:cs.nnodes
        EQ(cs.nodes[i].canvas, c) && return cs.nodes[i]
    end
    grow(cs.nodes, cs.nnodes + 1)
    n = canvas_node(c, 0)
    cs.nodes[cs.nnodes += 1] = n

    return n
end

# PORT: sdltexture.c push_canvas
@pce function push_canvas(cs::canvas_search, c::SdlCanvas)::Bool
    n = canvas_node_of(cs, c)

    if n.state == CN_EXPANDED
        Cprintf("%s: shows itself; not drawing it again\n", pp(c))
        return true
    end
    n.state == CN_DONE && return true
    grow(cs.stack, cs.nstack + 1) || return false
    n.state = CN_PUSHED
    cs.stack[cs.nstack += 1] = c

    return true
end

# PORT: sdltexture.c push_layer_canvases
@pce function push_layer_canvases(cs::canvas_search, layers::Chain)::Nothing
    @for_cell cell_ layers begin
        l = SdlLayer(cell_.value)

        instanceOfObject(l.texture, GD.ClassSdlCanvas) && push_canvas(cs, l.texture)
    end
end

# PORT: sdltexture.c order_canvases
@pce function order_canvases(cs::canvas_search)::Nothing
    while cs.nstack > 0
        c = cs.stack[cs.nstack]
        n = canvas_node_of(cs, c)

        if n.state == CN_PUSHED                            # first visit: push what it shows
            n.state = CN_EXPANDED
            push_layer_canvases(cs, c.layers)
        else                                               # all it shows is done
            cs.nstack -= 1
            if n.state == CN_EXPANDED && grow(cs.order, cs.norder + 1)
                n.state = CN_DONE
                cs.order[cs.norder += 1] = c
            end
        end
    end
end

# PORT: sdltexture.c free_canvas_search
@pce function free_canvas_search(cs::canvas_search)::Nothing
    empty!(cs.nodes)
    empty!(cs.stack)
    empty!(cs.order)
end

# PORT: sdltexture.c render_ordered_canvases
"Draw the canvases of `cs.order` that changed in `fr`."
@pce function render_ordered_canvases(fr::FrameObj, cs::canvas_search)::Nothing
    drawn = Vector{SdlCanvas}(undef, cs.norder != 0 ? cs.norder : 1)
    ndrawn = 0

    for i in 1:cs.norder
        c = cs.order[i]
        force = canvas_inputs_changed(fr.ws_ref::ws_frame, c, drawn, ndrawn)

        render_canvas(fr, c, force) && (drawn[ndrawn += 1] = c)
    end
end

# PORT: sdltexture.c push_window_canvases
"Push the canvases shown by the sdl_window objects in the window tree of `root`. Uses an explicit stack of windows."
@pce function push_window_canvases(cs::canvas_search, root::PceWindow)::Nothing
    stack = PceWindow[]
    n = 0

    grow(stack, 1) || return nothing
    stack[n += 1] = root
    while n > 0
        sw = stack[n]
        n -= 1

        if instanceOfObject(sw, GD.ClassSdlWindow)
            push_layer_canvases(cs, SdlWindow(sw).layers)
        end
        if instanceOfObject(sw, GD.ClassWindowDecorator) && grow(stack, n + 1)
            stack[n += 1] = WindowDecorator(sw).window
        end
        if notNil(sw.subwindows)
            @for_cell cell_ sw.subwindows begin
                grow(stack, n + 1) && (stack[n += 1] = PceWindow(cell_.value))
            end
        end
    end
end

# PORT: sdltexture.c sdl_render_canvases
"Draw the canvases shown in `fr` that changed. Called before the frame is drawn."
@pce function sdl_render_canvases(fr::FrameObj)::Nothing
    cs = canvas_search()

    @for_cell cell_ fr.members begin
        push_window_canvases(cs, cell_.value)
    end
    if cs.nstack > 0
        order_canvases(cs)
        render_ordered_canvases(fr, cs)
    end
    free_canvas_search(cs)
end

# PORT: sdltexture.c render_canvas_in
"Make sure `c` and the canvases it shows are drawn in `fr`."
@pce function render_canvas_in(fr::FrameObj, c::SdlCanvas)::Nothing
    cs = canvas_search()

    if push_canvas(cs, c)
        order_canvases(cs)
        render_ordered_canvases(fr, cs)
    end
    free_canvas_search(cs)
end

# PORT: sdltexture.c canvas_frame_search
"A created frame to read `canvas` from, preferably one that has drawn it."
mutable struct canvas_frame_search
    canvas::SdlCanvas
    any::Union{Nothing, FrameObj}      # some created frame
    has::Union{Nothing, FrameObj}      # one that has drawn the canvas
end

# PORT: sdltexture.c find_canvas_frame
@pce function find_canvas_frame(
    fr::FrameObj, wfr::ws_frame, s::canvas_frame_search
)::Nothing
    s.any === nothing && (s.any = fr)
    if s.has === nothing && canvas_frame_texture(fr, s.canvas) !== nothing
        s.has = fr
    end
end

# PORT: sdltexture.c canvas_surface
"""
Read the pixels of `c` as a new ARGB8888 surface with premultiplied alpha, drawing the canvas first if needed. NULL if there is no
created frame, i.e., no renderer.
"""
@pce function canvas_surface(c::SdlCanvas)::Ptr{SDL_Surface}
    s = canvas_frame_search(c, nothing, nothing)

    for_created_frames((fr, wfr, _) -> find_canvas_frame(fr, wfr, s), nothing)
    fr = s.has !== nothing ? s.has : s.any
    fr === nothing && return C_NULL

    render_canvas_in(fr, c)
    ft = canvas_frame_texture(fr, c)
    ft === nothing && return C_NULL

    r = (fr.ws_ref::ws_frame).ws_renderer
    prev = SDL_GetRenderTarget(r)
    SDL_SetRenderTarget(r, ft.texture)
    read_ = SDL_RenderReadPixels(r, C_NULL)
    SDL_SetRenderTarget(r, prev)
    read_ == C_NULL && return C_NULL

    argb = SDL_ConvertSurface(read_, SDL_PIXELFORMAT_ARGB8888)
    SDL_DestroySurface(read_)
    argb != C_NULL && set_premultiplied(argb, true)

    return argb
end

# PORT: sdltexture.c ws_sdl_canvas_image
@pce function ws_sdl_canvas_image(c::SdlCanvas)::Union{Nothing, Image}
    s = canvas_surface(c)

    if s == C_NULL
        errorPce(c, NAME_noRenderer)
        return nothing
    end

    image::Union{Nothing, Image} = newObject(GD.ClassImage, NIL, ONE, ONE, NAME_pixmap)
    rc = image !== nothing && ws_set_image_pixels(image, s)
    SDL_DestroySurface(s)

    return rc ? image : nothing
end

# PORT: sdltexture.c changed_canvas
"The canvas `closure` changed: redraw the frames that show it."
@pce function changed_canvas(fr::FrameObj, wfr::ws_frame, closure::PceAny)::Nothing
    if find_frame_texture(wfr, closure) !== nothing && isdefined(GD, :ChangedFrames)
        addChain(GD.ChangedFrames, fr)
    end
end

# PORT: sdltexture.c ws_sdl_canvas_changed
@pce function ws_sdl_canvas_changed(c::SdlCanvas)::Nothing
    for_created_frames(changed_canvas, c)
end

# PORT: sdltexture.c ws_destroy_sdl_canvas
@pce function ws_destroy_sdl_canvas(c::SdlCanvas)::Nothing
    for_created_frames(forget_texture, c)
end
