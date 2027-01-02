# ORIGINAL: gra/sdlgraphics.c, the classes sdl_texture, sdl_layer, sdl_mesh and sdl_canvas. The window system is a stand-in here.
# Expected values are worked out from the C, whose lines are named.
include("bare_records.jl")

const Canvas_, Mesh_, Chain_, Size_, Window_ = (bareclass(10 + 2i, 11 + 2i) for i in 1:5)
X.GD.ClassSdlCanvas, X.GD.ClassSdlMesh, X.GD.ClassChain, X.GD.ClassSize = Canvas_,
Mesh_, Chain_,
Size_
"The values of a chain, and a chain given other ones."
members(ch) = (vs=[]; X.@for_cell(c, ch, push!(vs, c.value)); vs)
function fill_chain(ch, vs)
    o = chain(vs...)
    ch.head, ch.tail, ch.size = o.head, o.tail, o.size
    return true
end
without(ch, v) = filter(x -> !X.EQ(x, v), members(ch))
place(vs, v, at) = [vs[1:(at - 1)]; [X.rawptr(v)]; vs[at:end]]
where_(vs, v) = findfirst(x -> X.EQ(x, v), vs)
define_function(:appendChain, (ch, v) -> fill_chain(ch, [members(ch); [X.rawptr(v)]]))
define_function(:prependChain, (ch, v) -> fill_chain(ch, [[X.rawptr(v)]; members(ch)]))
define_function(:deleteChain, (ch, v) -> fill_chain(ch, without(ch, v)))
define_function(:clearChain, ch -> fill_chain(ch, []))
define_function(
    :moveAfterChain,
    (ch, v, o) -> (vs=without(ch, v); fill_chain(ch, place(vs, v, where_(vs, o) + 1)))
)
define_function(
    :moveBeforeChain,
    (ch, v, o) -> (vs=without(ch, v); fill_chain(ch, place(vs, v, where_(vs, o))))
)
define_function(:addCodeReference, o -> nothing)
define_function(:delCodeReference, o -> nothing)
define_function(
    :newObject,
    (class, args...) ->
        class == Chain_ ? chain() : size_(X.valInt(args[1]), X.valInt(args[2]))
)
define_function(:equalSize, (a, b) -> X.EQ(a.w, b.w) && X.EQ(a.h, b.h))
replace_function(:ws_present_window, nothing)
replace_function(:ws_sdl_canvas_changed, nothing)
replace_function(:ws_destroy_sdl_canvas, nothing)
replace_function(:ws_sdl_texture_changed, nothing)
replace_function(:ws_init_sdl_texture)
replace_function(:errorPce, false)
define_function(
    :sendPCE,
    (dev, what, l) ->
        what == X.NAME_delete && X.detachSdlLayer(dev, X.deviceLayers(dev), l)
)
same(a, b) = length(a) == length(b) && all(X.EQ(x, y) for (x, y) in zip(a, b))

layer(t=X.DEFAULT, a=X.DEFAULT, s=X.DEFAULT) =
    (l=bare(X.SdlLayer, Other_; mesh=X.NIL); X.initialiseSdlLayer(l, t, a, s); l)
window() = bare(X.SdlWindow, Window_; layers=chain())
canvas(bg=X.DEFAULT) =
    (c=bare(X.SdlCanvas, Canvas_); X.initialiseSdlCanvas(c, size_(5, 6), bg); c)
mesh() = (m=bare(X.SdlMesh, Mesh_); X.initialiseSdlMesh(m); m)

@testset "a texture (sdlgraphics.c:51-124)" begin
    t = bare(X.SdlTexture, Other_)
    @test X.initialiseSdlTexture(t, X.DEFAULT) && X.isNil(t.hot_spot) &&
        t.surface === nothing
    p = point(1, 2)
    calls()
    @test X.hotSpotSdlTexture(t, p) && t.hot_spot == p &&
        calls() == [(:ws_sdl_texture_changed, t)]
    @test (
        length(X.var_sdl_texture), length(X.send_sdl_texture), length(X.get_sdl_texture)
    ) == (2, 5, 3)
end

@testset "a layer and where it is shown (sdlgraphics.c:178-345)" begin
    l = layer()
    @test X.isNil(l.texture) && X.isNil(l.area) && l.scale == X.NAME_fit &&
        l.blend == X.NAME_blend
    @test X.valNum(l.alpha) == 1.0 && l.scale_mode == X.NAME_linear &&
        l.displayed == X.ON && X.isNil(l.device)
    a = area(1, 2, 3, 4)
    @test layer(X.NIL, a, X.NAME_tile).area == a &&
        layer(X.NIL, a, X.NAME_tile).scale == X.NAME_tile
    calls()
    @test X.angleSdlLayer(l, int(90)) && l.angle == int(90) && isempty(calls())               # shown nowhere
    w, c = window(), canvas()
    @test X.attachSdlLayer(w, w.layers, l) && X.EQ(l.device, w) &&
        calls() == [(:ws_present_window, w)]
    @test X.attachSdlLayer(w, w.layers, l) && isempty(calls()) &&
        same(members(w.layers), [l])
    @test X.appendSdlCanvas(c, l)                          # it leaves the window
    @test isempty(members(w.layers)) && same(members(c.layers), [l]) && X.EQ(l.device, c) &&
        c.generation == 1
    @test calls() == [(:ws_present_window, w), (:ws_sdl_canvas_changed, c)]
    @test !X.detachSdlLayer(w, w.layers, l)
    for (f, slot) in (
        (X.textureSdlLayer, :texture), (X.sourceSdlLayer, :source), (X.areaSdlLayer, :area),
        (X.scaleSdlLayer, :scale),
        (X.alphaSdlLayer, :alpha), (X.angleSdlLayer, :angle), (X.flipSdlLayer, :flip),
        (X.transformSdlLayer, :transform),
        (X.blendSdlLayer, :blend), (X.tintSdlLayer, :tint),
        (X.scaleModeSdlLayer, :scale_mode),
        (X.offsetSdlLayer, :offset), (X.slicesSdlLayer, :slices),
        (X.displayedSdlLayer, :displayed)
    )
        value = bare(X.Graphical, Other_)
        before = c.generation
        @test f(l, value) && X.EQ(X.instance(getproperty(l, slot)), value) &&
            c.generation == before + 1
    end
    @test X.unlinkSdlLayer(l) && isempty(members(c.layers)) && X.isNil(l.device)
end

@testset "the order of the layers (sdlgraphics.c:293-331)" begin
    w = window()
    p, q, r = layer(), layer(), layer()
    foreach(l -> X.attachSdlLayer(w, w.layers, l), (p, q, r))
    order() = members(w.layers)
    @test X.exposeSdlLayer(p, X.DEFAULT) && same(order(), [q, r, p])
    @test X.hideSdlLayer(p, X.DEFAULT) && same(order(), [p, q, r])
    @test X.exposeSdlLayer(p, q) && same(order(), [q, p, r])
    @test X.hideSdlLayer(r, p) && same(order(), [q, r, p])
    @test !X.exposeSdlLayer(p, p) && !X.exposeSdlLayer(p, layer()) &&
        !X.exposeSdlLayer(layer(), X.DEFAULT)
    @test same(order(), [q, r, p])
end

@testset "a mesh (sdlgraphics.c:274-290, 424-560, 566-598)" begin
    m, n, w = mesh(), mesh(), window()
    l = layer()
    X.attachSdlLayer(w, w.layers, l)
    @test X.meshSdlLayer(l, m) && l.mesh == m && same(members(m.layers), [l])
    X.meshSdlLayer(l, m)
    @test same(members(m.layers), [l])                     # once
    X.meshSdlLayer(l, n)
    @test isempty(members(m.layers)) && same(members(n.layers), [l])
    calls()
    @test X.appendSdlMesh(n, point(1, 2), X.DEFAULT, X.DEFAULT) &&
        calls() == [(:ws_present_window, w)]
    X.appendSdlMesh(n, point(3, 4), point(5, 6), X.DEFAULT)
    v = n.data.vertices[2]
    @test (v.position.x, v.position.y, v.tex_coord.x, v.tex_coord.y) == (3, 4, 5, 6)
    @test n.data.vertices[1].tex_coord.x == 0 && X.getCountSdlMesh(n) == int(2)
    calls()
    @test !X.triangleSdlMesh(n, int(0), int(1), int(2)) &&
        calls() == [(:errorPce, n, X.NAME_noVertex, int(2))]
    @test !X.triangleSdlMesh(n, int(-1), int(1), int(0))
    @test X.triangleSdlMesh(n, int(0), int(1), int(0)) && n.data.indices[1:3] == [0, 1, 0]
    @test X.clearSdlMesh(n) && X.getCountSdlMesh(n) == X.ZERO

    floats = Float32[10k + i for k in 1:3 for i in 1:8]
    set(o, nv, idx) = X.pceSdlMeshSet(o, floats, nv, Cint[idx...], length(idx))
    @test set(l, 3, ()) == X.PCE_MESH_NOT_A_MESH
    @test set(n, 2, ()) == set(n, 3, (0, 1)) == X.PCE_MESH_NOT_TRIANGLES
    @test set(n, 3, (0, 1, 3)) == set(n, 3, (0, -1, 2)) == X.PCE_MESH_BAD_INDEX
    @test set(n, 2, (0, 1, 1)) == set(n, 3, ()) == X.PCE_MESH_OK
    v = n.data.vertices[3]
    @test (v.position.x, v.position.y) == (31, 32) &&
        (v.tex_coord.x, v.tex_coord.y) == (37, 38)
    @test (v.color.r, v.color.g, v.color.b, v.color.a) == (33, 34, 35, 36)
    @test X.unlinkSdlMesh(n) && X.isNil(l.mesh) && n.data === nothing
end

@testset "a canvas (sdlgraphics.c:620-700)" begin
    c = canvas()
    @test X.isNil(c.background) && c.clear == X.ON && c.generation == 0 &&
        X.valInt(c.size.h) == 6
    calls()
    @test X.sizeSdlCanvas(c, size_(5, 6)) && c.generation == 0
    @test X.sizeSdlCanvas(c, size_(5, 7)) && c.generation == 1 && X.valInt(c.size.h) == 7
    @test X.clearSdlCanvas(c, X.OFF) && c.clear == X.OFF && c.generation == 2
    @test X.backgroundSdlCanvas(c, X.NIL) && c.generation == 3
    l = layer()
    X.appendSdlCanvas(c, l)
    @test X.deleteSdlCanvas(c, l) && isempty(members(c.layers)) && !X.deleteSdlCanvas(c, l)
    X.appendSdlCanvas(c, l)
    calls()
    @test X.unlinkSdlCanvas(c) && X.isNil(l.device) && isempty(members(c.layers))
    @test calls() == [(:ws_destroy_sdl_canvas, c)]
end

@testset "the same mesh again keeps the order of its layers (sdlgraphics.c:274-290)" begin
    m, w = mesh(), window()
    a, b = layer(), layer()
    foreach(l -> X.attachSdlLayer(w, w.layers, l), (a, b))
    X.meshSdlLayer(a, m)
    X.meshSdlLayer(b, m)
    X.meshSdlLayer(a, m)
    @test same(members(m.layers), [a, b])
end
