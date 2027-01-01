# ORIGINAL: test of packages/xpce/src/sdl/sdltexture.jl. Surfaces are made by fake_surfaces.jl, the renderer is a number whose
# functions note their call. Expected values are worked out from the C, whose lines are named.
include("fake_surfaces.jl")

foreach(Base.delete_method, methods(X.TheDisplayManager))
@eval X TheDisplayManager() = nothing                      # no frame is told about a change

const RENDERER = Ptr{X.SDL_Renderer}(UInt(0x300))
const FORMATS = Int32[
    X.SDL_PIXELFORMAT_ARGB8888, X.SDL_PIXELFORMAT_NV12, X.SDL_PIXELFORMAT_UNKNOWN
]
const RENDERER_NAME = Ref("opengl")
"SDL's intersection for rectangles that have an area in common."
function common(a, b, result)
    x0, y0 = max(a[].x, b[].x), max(a[].y, b[].y)
    x1, y1 = min(a[].x + a[].w, b[].x + b[].w), min(a[].y + a[].h, b[].y + b[].h)
    result[] = typeof(a[])(x0, y0, x1 - x0, y1 - y0)
    return x1 > x0 && y1 > y0
end
plain(q::X.SDL_FRect) = (q.x, q.y, q.w, q.h)
plain(q::X.SDL_Rect) = Int.((q.x, q.y, q.w, q.h))
plain(q::X.SDL_FPoint) = (q.x, q.y)
plain(r::Ref) = plain(r[])
function made_texture(format, w, h)
    t = Ptr{X.SDL_Texture}(Libc.malloc(sizeof(X.SDL_Texture)))
    unsafe_store!(t, X.SDL_Texture(format, w, h, 1))
    return t
end
@eval X begin
    SDL_GetRectIntersectionFloat(a, b, r) = $common(a, b, r)
    SDL_GetRectIntersection(a, b, r) = $common(a, b, r)
    SDL_GetRendererProperties(r) = UInt32(0)
    SDL_GetPointerProperty(p, n, default) = Ptr{Cvoid}(pointer($FORMATS))
    SDL_GetRendererName(r) = Cstring(pointer($RENDERER_NAME[]))
    SDL_GetPixelFormatName(f) = Cstring(pointer("SDL_PIXELFORMAT_YUY2"))
    function SDL_CreateTextureWithProperties(r, props)
        p = $PROPERTIES[props]
        format = p[SDL_PROP_TEXTURE_CREATE_FORMAT_NUMBER]
        t = $made_texture(
            format,
            p[SDL_PROP_TEXTURE_CREATE_WIDTH_NUMBER],
            p[SDL_PROP_TEXTURE_CREATE_HEIGHT_NUMBER]
        )
        return $note(
            t, :create, format, get(p, SDL_PROP_TEXTURE_CREATE_COLORSPACE_NUMBER, 0)
        )
    end
    SDL_DestroyTexture(t) = $note(nothing, :destroy)
    SDL_UpdateTexture(t, rect, pixels, pitch) =
        $note(true, :upload, unsafe_load(Ptr{UInt32}(pixels)))
    SDL_RenderTextureRotated(r, t, src, dst, angle, centre, flip) =
        $note(true, :rotated, $plain(src), $plain(dst), angle, Int(flip))
    SDL_RenderTextureAffine(r, t, src, o, right, down) =
        $note(true, :affine, $plain(o), $plain(right), $plain(down))
    SDL_RenderTextureTiled(r, t, src, scale, dst) = $note(true, :tiled, scale, $plain(dst))
    SDL_SetRenderClipRect(r, clip) =
        $note(true, :clip, clip == C_NULL ? nothing : $plain(clip))
end

function a_texture(surface=NO_SURFACE)
    t = placed(X.SdlTexture, X.GD.ClassSdlTexture)
    t.hot_spot = X.NIL
    t.surface = X.surface_ref(surface)
    return t
end
rect(x, y, w, h) = X.Area(new(:ClassArea, int(x), int(y), int(w), int(h)))
point(x, y) = X.Point(new(:ClassPoint, int(x), int(y)))
function a_layer(t; fields...)
    l = placed(X.SdlLayer, X.GD.ClassObject)
    l.texture = t
    l.source, l.area, l.transform, l.tint, l.offset, l.slices, l.mesh = ntuple(
        _ -> X.NIL, 7
    )
    l.scale, l.flip, l.blend, l.scale_mode = X.NAME_stretch,
    X.NAME_none, X.NAME_blend,
    X.NAME_linear
    l.alpha, l.angle, l.displayed = int(1), int(0), X.ON
    foreach(((k, v),) -> setproperty!(l, k, v), pairs(fields))
    return l
end
const CANVAS = X.layer_canvas(X.Chain(new(:ClassChain)), X.NIL, 200, 200, 5, 7)
function layout(l; ox=0, oy=0, scale=1)
    ly = X.layer_layout()
    return X.layer_geometry(CANVAS, l, ox, oy, scale, ly) ? ly : nothing
end
corner(ly, x, y) = round.(plain(X.map_point(ly.map, x, y)); digits=3)

@testset "the textures of a frame (sdltexture.c:98-132, 299-346)" begin
    wfr = X.ws_frame()
    fr = placed(X.FrameObj, X.GD.ClassFrame)
    fr.ws_ref = wfr
    ts = [a_texture() for _ in 1:5]
    @test X.find_frame_texture(wfr, ts[1]) === nothing
    fts = [X.add_frame_texture(wfr, t) for t in ts]
    @test wfr.ntextures == 5 && wfr.atextures == 8
    @test all(X.find_frame_texture(wfr, ts[i]) === fts[i] for i in 1:5)
    @test fts[1].stale && fts[1].generation == -1
    fts[2].stale = false
    X.stale_texture(fr, wfr, ts[2])
    @test fts[2].stale
    fts[2].texture = made_texture(X.SDL_PIXELFORMAT_ARGB8888, 1, 1)
    seen()
    X.forget_texture(fr, wfr, ts[2])                       # the last one takes its place
    @test seen() == [(:destroy,)] && wfr.ntextures == 4 && wfr.textures[2] === fts[5]
    X.forget_texture(fr, wfr, ts[2])                       # not there: nothing happens
    @test wfr.ntextures == 4
    fts[1].texture = made_texture(X.SDL_PIXELFORMAT_ARGB8888, 1, 1)
    X.sdl_frame_free_textures(fr)
    @test seen() == [(:destroy,)] && wfr.ntextures == wfr.atextures == 0 &&
        isempty(wfr.textures)
end

@testset "uploading (sdltexture.c:135-296)" begin
    argb, nv12, yuy2 = Int.((
        X.SDL_PIXELFORMAT_ARGB8888, X.SDL_PIXELFORMAT_NV12, X.SDL_PIXELFORMAT_YUY2
    ))
    @test X.renderer_supports(RENDERER, nv12) && !X.renderer_supports(RENDERER, yuy2)
    @test X.SDL_ISPIXELFORMAT_FOURCC(yuy2) && !X.SDL_ISPIXELFORMAT_FOURCC(argb) &&
        !X.SDL_ISPIXELFORMAT_FOURCC(0)
    wfr = X.ws_frame()
    wfr.ws_renderer = RENDERER
    fr = placed(X.FrameObj, X.GD.ClassFrame)
    fr.ws_ref = wfr
    t = a_texture()
    @test X.sdl_frame_texture(fr, t) === nothing && wfr.ntextures == 1     # it has a row, so ->changed redraws us
    seen()
    t.surface = X.surface_ref(sdl_surface(2, 1, [0x80804000, 0]))
    X.set_premultiplied(X.texture_surface(t), true)
    ft = X.sdl_frame_texture(fr, t)
    @test seen() == [(:create, argb, 0), (:upload, 0x80804000)]
    @test !ft.stale && ft.premultiplied && !ft.straight
    @test X.sdl_frame_texture(fr, t) === ft && isempty(seen())
    ft.stale = true
    X.sdl_frame_texture(fr, t)
    @test seen() == [(:upload, 0x80804000)]
    t.surface = X.surface_ref(sdl_surface(1, 1, [0xff000001]))              # another size
    X.set_premultiplied(X.texture_surface(t), true)
    X.sdl_frame_texture(fr, t)
    @test seen() == [(:destroy,), (:create, argb, 0), (:upload, 0xff000001)]

    RENDERER_NAME[] = "software"                           # straight alpha for the software renderer
    t.surface = X.surface_ref(sdl_surface(2, 1, [0x80804000, 0]))
    X.set_premultiplied(X.texture_surface(t), true)
    @test X.sdl_frame_texture(fr, t).straight
    @test seen()[end] == (:upload, 0x80ff8000)
    RENDERER_NAME[] = "opengl"

    t.surface = X.surface_ref(sdl_surface(2, 1, [1, 2]; format=X.SDL_PIXELFORMAT_YUY2))
    @test X.sdl_frame_texture(fr, t).made_for == yuy2
    @test seen() ==
        [(:destroy,), (:create, nv12, 77), (:convert, 77), (:upload, 0x00000001)]
end

@testset "the pixels of a texture (sdltexture.c:175-196, 459-640)" begin
    s = sdl_surface(3, 1, [0x80804000, 0xff804000, 0x00102030])
    X.unpremultiply_surface(s)
    @test sdl_pixels(s) == [0x80ff8000, 0xff804000, 0x00102030]
    s = sdl_surface(2, 1, [0xffffffff, 0x80808080])
    X.tint_surface(s, X.Colour(new(:ClassColour, X.NAME_red)))
    @test sdl_pixels(s) == [0xffff0000, 0x80800000]

    t = a_texture()
    @test X.isNil(X.ws_sdl_texture_format(t))
    @test X.ws_init_sdl_texture(t, X.DEFAULT) && t.surface === nothing
    @test X.ws_init_sdl_texture(t, new(:ClassSize, int(3), int(2)))
    first_ = X.texture_surface(t)
    @test unsafe_load(first_).w == 3 && X.is_premultiplied(first_)
    size = X.ws_sdl_texture_size(t)
    @test (X.valInt(size.w), X.valInt(size.h)) == (3, 2)
    @test X.ws_sdl_texture_format(t) == name("yuy2")

    seen()
    @test X.ws_sdl_texture_set_surface(t, sdl_surface(3, 2, fill(0xff112233, 6)))
    @test seen() == [(:convert_pixels,), (:colorspace, 77)]
    @test X.texture_surface(t) == first_ && !X.is_premultiplied(first_) &&
        sdl_pixels(first_) == fill(0xff112233, 6)
    given = sdl_surface(1, 1, [0xff445566])
    @test X.ws_sdl_texture_set_surface(t, given)
    @test !haskey(IDS, first_) && X.texture_surface(t) != given &&
        sdl_pixels(X.texture_surface(t)) == [0xff445566]
    old = X.texture_surface(t)
    @test X.ws_sdl_texture_swap_surface(t, given) == old && X.texture_surface(t) == given &&
        haskey(IDS, old)
    X.ws_destroy_sdl_texture(t)
    @test t.surface === nothing && !haskey(IDS, given)
    if HAVE_CAIRO
        @test X.ws_sdl_texture_from_image(t, an_image(2, 1, [0x80804000, 0xff000000]))
        @test sdl_pixels(X.texture_surface(t)) == [0x80804000, 0xff000000] &&
            X.is_premultiplied(X.texture_surface(t))
    end
end

@testset "where a layer goes (sdltexture.c:826-968)" begin
    t = a_texture(sdl_surface(100, 50))
    @test X.tile_start(0.0f0, 100.0f0, 30.0f0) == -70 &&
        X.tile_start(0.0f0, 100.0f0, -30.0f0) == -30
    ly = layout(a_layer(t); ox=3, oy=4, scale=2)
    @test plain(ly.src) == (0, 0, 100, 50) && plain(ly.dst) == (0, 0, 200, 200) &&
        !ly.tiled && !ly.sliced
    @test corner(ly, 1, 1) == (5, 6)                       # without an area it does not scroll
    ly = layout(a_layer(t; area=rect(0, 0, 200, 200)); ox=3, oy=4, scale=2)
    @test corner(ly, 1, 1) == ((1 + 5) * 2 + 3, (1 + 7) * 2 + 4)
    @test plain(layout(a_layer(t; scale=X.NAME_fit)).dst) == (0, 50, 200, 100)
    ly = layout(a_layer(t; scale=X.NAME_fill))
    @test plain(ly.src) == (25, 0, 50, 50) && plain(ly.dst) == (0, 0, 200, 200)
    @test plain(layout(a_layer(t; scale=X.NAME_none)).dst) == (0, 0, 100, 50)
    t.hot_spot = point(10, 5)
    @test plain(layout(a_layer(t; scale=X.NAME_none)).dst) == (-10, -5, 100, 50)
    @test corner(layout(a_layer(t; angle=int(90))), 20, 20) == (20, 20)    # around the hot spot: 10 and 5, scaled by 2 and 4
    t.hot_spot = X.NIL
    @test corner(layout(a_layer(t; angle=int(90))), 0, 0) == (200, 0)
    @test corner(layout(a_layer(t; flip=X.NAME_horizontal)), 0, 0) == (200, 0)
    @test corner(layout(a_layer(t; flip=X.NAME_vertical)), 0, 0) == (0, 200)
    @test corner(layout(a_layer(t; flip=X.NAME_both)), 0, 0) == (200, 200)
    @test plain(layout(a_layer(t; source=rect(80, 40, 50, 50))).src) == (80, 40, 20, 10)
    @test layout(a_layer(t; source=rect(100, 60, 5, 5))) === nothing
    @test layout(a_layer(t; displayed=X.OFF)) === nothing
    @test layout(a_layer(a_texture())) === nothing && layout(a_layer(X.NIL)) === nothing
    @test layout(a_layer(t; area=rect(0, 0, 0, 10))) === nothing
end

@testset "tiles and slices (sdltexture.c:975-1060)" begin
    t = a_texture(sdl_surface(100, 50))
    quads(ly) = (qs=X.layer_quad[]; X.for_layer_quads(ly, q -> push!(qs, q)); qs)
    ly = layout(a_layer(t; scale=X.NAME_tile, offset=point(30, 10)))
    @test ly.tiled && plain(ly.tile) == (-70, -40)
    qs = quads(ly)
    @test length(qs) == 15                                 # 3 columns, 5 rows
    @test plain(qs[1].src) == (70, 40, 30, 10) && plain(qs[1].right) == (30, 0) &&
        plain(qs[1].down) == (0, 10)
    @test plain(qs[2].src) == (0, 40, 100, 10) && plain(qs[2].origin) == (30, 0)
    @test X.slice_axis(0, 30, 10, 20, 0, 100) == ((0, 10, 20, 30), (0, 10, 90, 100))
    @test X.slice_axis(0, 30, 10, 20, 0, 10) == ((0, 10, 20, 30), (0, 5, 5, 10))   # no room: shrunk
    ly = layout(a_layer(t; slices=rect(10, 10, 80, 100)))
    @test ly.sliced && plain(ly.centre) == (10, 10, 80, 40)                # cut at the source
    qs = quads(ly)
    @test length(qs) == 6                                  # the lower three are empty
    @test plain(qs[2].src) == (10, 0, 80, 10) && plain(qs[2].origin) == (10, 0) &&
        plain(qs[2].right) == (190, 0)
    @test length(quads(layout(a_layer(t)))) == 1
end

@testset "drawing a quad (sdltexture.c:1069-1150)" begin
    P, src = X.SDL_FPoint, X.SDL_FRect(0, 0, 10, 5)
    rt = X.render_target(RENDERER, C_NULL)
    draw(o, right, down) = (
        seen();
        X.render_quad(X.layer_quad(src, P(o...), P(right...), P(down...)), rt);
        only(seen())
    )
    @test draw((1, 2), (11, 2), (1, 7)) == (:rotated, (0, 0, 10, 5), (1, 2, 10, 5), 0.0, 0)
    @test draw((10, 0), (0, 0), (10, 5)) ==
        (:rotated, (0, 0, 10, 5), (0, 0, 10, 5), 0.0, Int(X.SDL_FLIP_HORIZONTAL))
    @test draw((5, 0), (5, 10), (0, 0)) ==
        (:rotated, (0, 0, 10, 5), (-2.5, 2.5, 10, 5), 90.0, 0)
    @test draw((0, 0), (10, 0), (5, 5)) == (:affine, (0, 0), (10, 0), (5, 5))

    t = a_texture(sdl_surface(100, 50))
    clip = X.SDL_Rect(0, 0, 50, 60)
    ly = layout(a_layer(t; scale=X.NAME_tile); scale=2)
    seen()
    @test X.render_upright_tiles(RENDERER, C_NULL, ly, clip)
    @test seen() == [
        (:clip, (0, 0, 50, 60)), (:tiled, 2.0f0, (0, 0, 400, 400)), (:clip, (0, 0, 50, 60))
    ]
    @test !X.render_upright_tiles(
        RENDERER, C_NULL, layout(a_layer(t; scale=X.NAME_tile, angle=int(30))), clip
    )
    @test !X.render_upright_tiles(
        RENDERER, C_NULL, layout(a_layer(t; scale=X.NAME_tile, flip=X.NAME_both)), clip
    )
end

@testset "blending and scaling (sdltexture.c:1153-1210)" begin
    mode(b, pm) = X.layer_blend_mode(a_layer(X.NIL; blend=b), pm)
    @test mode(X.NAME_blend, true) == X.SDL_BLENDMODE_BLEND_PREMULTIPLIED &&
        mode(X.NAME_blend, false) == X.SDL_BLENDMODE_BLEND
    @test mode(X.NAME_add, true) == X.SDL_BLENDMODE_ADD_PREMULTIPLIED &&
        mode(X.NAME_add, false) == X.SDL_BLENDMODE_ADD
    @test mode(X.NAME_mod, true) == X.SDL_BLENDMODE_MOD &&
        mode(X.NAME_mul, true) == X.SDL_BLENDMODE_MUL
    @test mode(X.NAME_none, true) == X.SDL_BLENDMODE_NONE
    operator(b) = X.layer_cairo_operator(a_layer(X.NIL; blend=b))
    @test operator(X.NAME_add) == X.CAIRO_OPERATOR_ADD &&
        operator(X.NAME_none) == X.CAIRO_OPERATOR_SOURCE
    @test operator(X.NAME_mod) == operator(X.NAME_mul) == X.CAIRO_OPERATOR_MULTIPLY
    @test operator(X.NAME_blend) == X.CAIRO_OPERATOR_OVER
    scaling(m) = X.layer_scale_mode(a_layer(X.NIL; scale_mode=m))
    @test scaling(X.NAME_nearest) == X.SDL_SCALEMODE_NEAREST &&
        scaling(X.NAME_pixelart) == X.SDL_SCALEMODE_PIXELART
    @test scaling(X.NAME_linear) == X.SDL_SCALEMODE_LINEAR
    @test with_versions(() -> scaling(X.NAME_pixelart), 3002010, 3002004) ==
        X.SDL_SCALEMODE_NEAREST
end

HAVE_CAIRO || @testset "SKIPPED, no Cairo: textures from images, triangles, drawing" begin
    @test_skip HAVE_CAIRO                  # a row of the summary, so the run shows what was left out
end
if HAVE_CAIRO
    @testset "the map of a triangle (sdltexture.c:1467-1486)" begin
        P = X.SDL_FPoint
        m = Ref{X.cairo_matrix_t}()
        @test X.triangle_matrix(
            (P(0, 0), P(10, 0), P(0, 10)), (P(5, 6), P(25, 6), P(5, 36)), m
        )
        @test (m[].xx, m[].yx, m[].xy, m[].yy, m[].x0, m[].y0) == (2, 0, 0, 3, 5, 6)
        @test X.triangle_matrix((P(1, 1), P(1, 2), P(2, 1)), (P(0, 0), P(4, 0), P(0, 5)), m)
        @test (m[].xx, m[].yx, m[].xy, m[].yy, m[].x0, m[].y0) == (0, 5, 4, 0, -4, -5)
        @test !X.triangle_matrix(
            (P(0, 0), P(1, 1), P(2, 2)), (P(0, 0), P(4, 0), P(0, 5)), m
        )
    end
end

# ── meshes, canvases and drawing with Cairo ──────────────────────────────────────────────────────────────────

canvas_mesh() = (
    m=placed(X.SdlMesh, X.GD.ClassObject);
    m.layers=X.Chain(new(:ClassChain));
    m.data=nothing;
    m
)
function a_canvas(w, h, layers...)
    c = placed(X.SdlCanvas, X.GD.ClassSdlCanvas)
    c.size = X.Size(new(:ClassSize, int(w), int(h)))
    c.layers = X.Chain(new(:ClassChain, layers...))
    c.background, c.clear, c.generation = X.NIL, X.ON, 0
    return c
end
shows(c, others...) = foreach(o -> X.appendChain(c.layers, a_layer(o)), others)
canvas_of(layers; w=4, h=2) =
    X.layer_canvas(X.Chain(new(:ClassChain, layers...)), X.NIL, w, h, 0, 0)

@testset "the triangles of a mesh (sdltexture.c:1712-1831)" begin
    m = canvas_mesh()
    @test X.ws_sdl_mesh_count(m) == 0
    X.ws_sdl_mesh_clear(m)                                 # nothing there
    @test m.data === nothing
    @test X.ws_sdl_mesh_append(m, 1, 2, 3, 4, X.DEFAULT) == 0
    @test X.ws_sdl_mesh_append(m, 5, 6, 0, 0, X.Colour(new(:ClassColour, X.NAME_red))) == 1
    @test X.ws_sdl_mesh_append(m, 7, 8, 0, 0, X.DEFAULT) == 2
    md = m.data
    @test md.nvertices == 3 && md.avertices == 4 == length(md.vertices)       # 1, 2, 4
    v = md.vertices[1]
    @test plain(v.position) == (1, 2) && plain(v.tex_coord) == (3, 4) &&
        v.color == X.SDL_FColor(1, 1, 1, 1)
    @test md.vertices[2].color == X.SDL_FColor(1, 0, 0, 1)
    @test X.ws_sdl_mesh_triangle(m, 0, 1, 2) && X.ws_sdl_mesh_triangle(m, 2, 1, 0)
    @test md.nindices == 6 && md.aindices == 6 && md.indices[1:6] == [0, 1, 2, 2, 1, 0]
    @test X.ws_sdl_mesh_set(m, md.vertices[2:3], 2, Cint[], 0)
    @test X.ws_sdl_mesh_count(m) == 2 && md.nindices == 0 &&
        plain(md.vertices[1].position) == (5, 6)
    @test md.avertices == 4
    X.ws_sdl_mesh_clear(m)
    @test X.ws_sdl_mesh_count(m) == 0 && m.data === md
    X.ws_destroy_sdl_mesh(m)
    @test m.data === nothing
end

@testset "a canvas comes after those it shows (sdltexture.c:1946-2113)" begin
    v = Int[]
    @test X.grow(v, 1) && length(v) == 16
    @test X.grow(v, 16) && length(v) == 16
    @test X.grow(v, 17) && length(v) == 32
    @test X.grow(v, 100) && length(v) == 100
    a, b, c, d = (a_canvas(1, 1) for _ in 1:4)
    shows(a, b, c)
    shows(b, d)
    shows(c, d, a_texture())
    function order(root)
        cs = X.canvas_search()
        X.push_canvas(cs, root)
        X.order_canvases(cs)
        return cs.order[1:cs.norder]
    end
    @test order(d) == [d]
    @test order(a) == [d, c, b, a]                         # the last one pushed first; `d` once
    shows(d, a)                                            # a cycle is cut where it closes
    @test order(a) == [d, c, b, a]
    @test order(d) == [c, b, a, d]
end

@eval X begin
    SDL_CreateTexture(r, format, access, w, h) =
        $note($made_texture(format, w, h), :target, Int(access), w, h)
    SDL_GetRenderTarget(r) = Ptr{SDL_Texture}(C_NULL)
    SDL_SetRenderTarget(r, t) = $note(true, :into, t != C_NULL)
    SDL_SetRenderDrawBlendMode(r, m) = true
    SDL_SetRenderDrawColor(r, red, green, blue, alpha) = true
    SDL_RenderClear(r) = $note(true, :clear)
end

@testset "drawing a canvas in a frame (sdltexture.c:1847-1943, 2042-2060)" begin
    wfr = X.ws_frame()
    wfr.ws_renderer = RENDERER
    fr = placed(X.FrameObj, X.GD.ClassFrame)
    fr.ws_ref = wfr
    inner, outer = a_canvas(3, 2), a_canvas(5, 4)
    shows(outer, inner)
    seen()
    @test !X.render_canvas(fr, a_canvas(0, 4), true) && isempty(seen()) &&
        wfr.ntextures == 0
    clip(w, h) = [(:clip, (0, 0, w, h)), (:clip, nothing)]
    target = Int(X.SDL_TEXTUREACCESS_TARGET)
    @test X.canvas_frame_texture(fr, inner) === nothing
    @test X.render_canvas(fr, inner, false)
    @test seen() ==
        [(:target, target, 3, 2), (:into, true), (:clear,), clip(3, 2)..., (:into, false)]
    ft = X.canvas_frame_texture(fr, inner)
    @test ft.premultiplied && !ft.straight && !ft.stale && ft.generation == 0
    tex, ft.texture = ft.texture, C_NULL                    # its texture is gone
    @test X.canvas_frame_texture(fr, inner) === nothing
    ft.texture = tex
    @test !X.render_canvas(fr, inner, false) && isempty(seen())          # nothing changed
    @test X.render_canvas(fr, inner, true)
    inner.generation = 1
    inner.clear = X.OFF
    seen()
    @test X.render_canvas(fr, inner, false)
    @test seen() == [(:into, true), clip(3, 2)..., (:into, false)]             # the pixels are kept
    inner.size = X.Size(new(:ClassSize, int(6), int(2)))
    @test X.render_canvas(fr, inner, true)
    @test seen()[1:4] == [(:destroy,), (:target, target, 6, 2), (:into, true), (:clear,)]   # a new one is cleared

    @test X.canvas_inputs_changed(wfr, outer, [inner], 1)
    @test !X.canvas_inputs_changed(wfr, outer, [inner], 0)                     # not drawn in this pass
    t = a_texture()
    shows(outer, t)
    @test X.canvas_inputs_changed(wfr, outer, [inner], 0)                      # the frame never drew `t`
    X.add_frame_texture(wfr, t).stale = false
    @test !X.canvas_inputs_changed(wfr, outer, [inner], 0)
    X.stale_texture(fr, wfr, t)
    @test X.canvas_inputs_changed(wfr, outer, [inner], 0)

    s = X.canvas_frame_search(inner, nothing, nothing)
    other = placed(X.FrameObj, X.GD.ClassFrame)
    other.ws_ref = X.ws_frame()
    X.find_canvas_frame(other, other.ws_ref, s)
    @test s.any == other && s.has === nothing
    X.find_canvas_frame(fr, wfr, s)
    @test s.any == other && s.has == fr
    @test X.canvas_surface(inner) == C_NULL                # there is no display manager, so no frame
end

if HAVE_CAIRO
    function cairo_drawn(f, w, h)
        s = X.cairo_image_surface_create(X.CAIRO_FORMAT_ARGB32, w, h)
        cr = X.cairo_create(s)
        f(cr)
        X.cairo_destroy(cr)
        return cairo_pixels(s)
    end
    red, white, none = 0xffff0000, 0xffffffff, 0x00000000
    function opaque(w, h, pixels)
        t = a_texture(sdl_surface(w, h, pixels))
        X.set_premultiplied(X.texture_surface(t), true)
        return t
    end
    @testset "layers on Cairo (sdltexture.c:1613-1709)" begin
        t = opaque(2, 1, [red, white])
        layers(ls...; dx=0, dy=0, opacity=1.0) =
            cairo_drawn(cr -> X.cairo_layers(cr, canvas_of(ls), dx, dy, 1, opacity), 4, 2)
        placed_at(x, y, w, h; fields...) =
            a_layer(t; scale_mode=X.NAME_nearest, area=rect(x, y, w, h), fields...)
        @test layers(placed_at(0, 0, 4, 2)) ==
            [red, red, white, white, red, red, white, white]
        @test layers(placed_at(1, 0, 2, 1)) ==
            [none, red, white, none, none, none, none, none]
        @test layers(placed_at(0, 0, 2, 1); dx=2, dy=1) ==
            [none, none, none, none, none, none, red, white]
        @test layers(placed_at(0, 0, 2, 1; displayed=X.OFF)) == fill(none, 8)
        @test layers(placed_at(0, 0, 4, 2; scale=X.NAME_tile)) ==
            [red, white, red, white, red, white, red, white]
        @test layers(placed_at(0, 0, 2, 1; flip=X.NAME_horizontal))[1:4] ==
            [white, red, none, none]
        tint = X.Colour(new(:ClassColour, X.NAME_red))
        @test layers(placed_at(0, 0, 2, 1; tint=tint))[1:2] == [red, red]
        @test sdl_pixels(X.texture_surface(t)) == [red, white]                 # the tint is on a copy
        below, above = placed_at(0, 0, 4, 2; tint=tint), placed_at(1, 0, 2, 1)
        @test layers(below, above) == [red, red, white, red, red, red, red, red]
    end
    @testset "a mesh on Cairo (sdltexture.c:1489-1610)" begin
        function mesh_layer(t, colour; indices=(), uv=((0, 0), (2, 0), (0, 2)), fields...)
            m = canvas_mesh()
            for ((x, y), (u, v)) in zip(((0, 0), (20, 0), (0, 20)), uv)
                X.ws_sdl_mesh_append(m, x, y, u, v, colour)
            end
            isempty(indices) || X.ws_sdl_mesh_triangle(m, indices...)
            return a_layer(t; mesh=m, scale_mode=X.NAME_nearest, fields...)
        end
        drawn(l) =
            cairo_drawn(cr -> X.cairo_layers(cr, canvas_of((l,)), 0, 0, 1, 1.0), 4, 2)
        # What a triangle of a mesh pattern covers is the library's: Cairo 1.18.0 paints every pixel of this one, 1.18.4 paints two
        # of the eight. The same triangle by Cairo's calls alone, in the order of sdltexture.c:1546-1571, says what is right here.
        function plain_triangle(points...)
            return cairo_drawn(4, 2) do cr
                X.cairo_set_antialias(cr, X.CAIRO_ANTIALIAS_NONE)
                X.cairo_move_to(cr, points[1]...)
                foreach(p -> X.cairo_line_to(cr, p...), points[2:3])
                X.cairo_close_path(cr)
                X.cairo_clip(cr)
                pat = X.cairo_pattern_create_mesh()
                X.cairo_mesh_pattern_begin_patch(pat)
                X.cairo_mesh_pattern_move_to(pat, points[1]...)
                foreach(p -> X.cairo_mesh_pattern_line_to(pat, p...), points[2:3])
                foreach(
                    k -> X.cairo_mesh_pattern_set_corner_color_rgba(pat, k, 1, 0, 0, 1), 0:2
                )
                X.cairo_mesh_pattern_end_patch(pat)
                X.cairo_set_source(cr, pat)
                X.cairo_paint(cr)
                X.cairo_pattern_destroy(pat)
            end
        end
        corners = ((0.0, 0.0), (20.0, 0.0), (0.0, 20.0))
        covered = plain_triangle(corners...)
        @test red in covered && issubset(covered, (red, none))
        reddish = X.Colour(new(:ClassColour, X.NAME_red))
        @test drawn(mesh_layer(X.NIL, reddish)) == covered
        @test drawn(mesh_layer(X.NIL, X.DEFAULT; tint=reddish)) == covered
        @test drawn(mesh_layer(X.NIL, reddish; displayed=X.OFF)) == fill(none, 8)
        @test drawn(mesh_layer(X.NIL, reddish; indices=(2, 1, 0))) ==
            plain_triangle(reverse(corners)...)
        far = canvas_mesh()                  # three vertices off the canvas, then the corners
        for (x, y) in (((100, 100), (120, 100), (100, 120))..., corners...)
            X.ws_sdl_mesh_append(far, x, y, 0, 0, reddish)
        end
        X.ws_sdl_mesh_triangle(far, 3, 4, 5)
        @test drawn(a_layer(X.NIL; mesh=far, scale_mode=X.NAME_nearest)) == covered
        t = opaque(2, 2, [white, white, white, white])
        @test drawn(mesh_layer(t, X.DEFAULT)) == fill(white, 8)
        @test drawn(mesh_layer(t, reddish)) == fill(red, 8)                    # texture times colour
        @test drawn(mesh_layer(t, X.DEFAULT; uv=((0, 0), (1, 1), (2, 2)))) == fill(none, 8)   # no map
        few = canvas_mesh()
        X.ws_sdl_mesh_append(few, 0, 0, 0, 0, X.DEFAULT)
        @test drawn(a_layer(X.NIL; mesh=few)) == fill(none, 8)
    end
end
