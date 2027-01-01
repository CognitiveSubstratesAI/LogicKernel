# UPSTREAM: swipl-devel packages/xpce/src/gra/sdlgraphics.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Graphics that bypass Cairo. An sdl_texture holds pixels that the renderer draws directly, e.g., the frames of a camera in their YUV
# format. An sdl_layer places a texture in an sdl_window. The layers are drawn below the graphicals of the window. See
# sdl/sdltexture.jl.
#
# C writes the setters of the slots of a layer with the macro LAYER_SLOT; here they are written out.

# ── sdl_texture ──────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlgraphics.c initialiseSdlTexture
@pce function initialiseSdlTexture(t::SdlTexture, from::PceAny)::status
    @assign t hot_spot NIL
    t.surface = nothing

    return ws_init_sdl_texture(t, from)
end

# PORT: sdlgraphics.c unlinkSdlTexture
@pce function unlinkSdlTexture(t::SdlTexture)::status
    ws_destroy_sdl_texture(t)

    return SUCCEED
end

# PORT: sdlgraphics.c imageSdlTexture
@pce function imageSdlTexture(t::SdlTexture, image::Image)::status
    return ws_sdl_texture_from_image(t, image)
end

# PORT: sdlgraphics.c drawInSdlTexture
@pce function drawInSdlTexture(t::SdlTexture, gr::Graphical, pos::Point)::status
    return ws_sdl_texture_draw_in(t, gr, pos)
end

# PORT: sdlgraphics.c changedSdlTexture
@pce function changedSdlTexture(t::SdlTexture)::status
    ws_sdl_texture_changed(t)

    return SUCCEED
end

# PORT: sdlgraphics.c getImageSdlTexture
@pce function getImageSdlTexture(t::SdlTexture)::Union{Nothing, Image}
    return ws_sdl_texture_image(t)
end

# PORT: sdlgraphics.c getSizeSdlTexture
@pce function getSizeSdlTexture(t::SdlTexture)::Union{Nothing, Size}
    return ws_sdl_texture_size(t)
end

# PORT: sdlgraphics.c getFormatSdlTexture
@pce function getFormatSdlTexture(t::SdlTexture)::Name
    return ws_sdl_texture_format(t)
end

# PORT: sdlgraphics.c hotSpotSdlTexture
@pce function hotSpotSdlTexture(t::SdlTexture, hot_spot::Point)::status
    @assign t hot_spot hot_spot
    ws_sdl_texture_changed(t)

    return SUCCEED
end

# PORT: sdlgraphics.c var_sdl_texture
const var_sdl_texture = vardecl[
    SV(
        NAME_hotSpot, "point*", IV_GET | IV_STORE, hotSpotSdlTexture,
        NAME_area, "Point placed at the position of a layer; @nil: top-left"
    ),
    IV(NAME_surface, "alien:SDL_Surface*", IV_NONE, NAME_internal, "The pixels")
]

# PORT: sdlgraphics.c T_drawIn as T_drawIn_sdlgraphics
const T_drawIn_sdlgraphics = ["graphical", "at=[point]"]

# PORT: sdlgraphics.c send_sdl_texture
const send_sdl_texture = senddecl[
    SM(
        NAME_initialise, 1, "from=[image|size|graphical]", initialiseSdlTexture,
        DEFAULT, "Create from an image, a graphical or transparent of a size"
    ),
    SM(
        NAME_unlink,
        0,
        nothing,
        unlinkSdlTexture,
        DEFAULT,
        "Free the pixels and the textures made from them"
    ),
    SM(
        NAME_image,
        1,
        "image",
        imageSdlTexture,
        NAME_pixels,
        "Replace the pixels by those of an image"
    ),
    SM(
        NAME_drawIn, 2, T_drawIn_sdlgraphics, drawInSdlTexture,
        NAME_pixels, "Paint graphical on the pixels [at point]"
    ),
    SM(
        NAME_changed,
        0,
        nothing,
        changedSdlTexture,
        NAME_pixels,
        "Show the pixels again where they are displayed"
    )
]

# PORT: sdlgraphics.c get_sdl_texture
const get_sdl_texture = getdecl[
    GM(
        NAME_image,
        0,
        "image",
        nothing,
        getImageSdlTexture,
        NAME_pixels,
        "New image holding a copy of the pixels"
    ),
    GM(NAME_size, 0, "size", nothing, getSizeSdlTexture, NAME_dimension, "Size in pixels"),
    GM(
        NAME_format,
        0,
        "name*",
        nothing,
        getFormatSdlTexture,
        NAME_pixels,
        "Pixel format, e.g., argb8888 or yuy2"
    )
]

# PORT: sdlgraphics.c sdl_texture_decls
const sdl_texture_decls = ClassDecl(
    var_sdl_texture, send_sdl_texture, get_sdl_texture, nothing, 0, nothing
)

# PORT: sdlgraphics.c makeClassSdlTexture
@pce function makeClassSdlTexture(class::Class)::status
    return declareClass(class, sdl_texture_decls)
end

# ── sdl_layer ────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlgraphics.c presentSdlDevice
"Show the device of a layer again: an sdl_window or sdl_canvas."
@pce function presentSdlDevice(device::PceAny)::status
    if instanceOfObject(device, GD.ClassSdlCanvas)
        c = SdlCanvas(device)

        c.generation += 1
        ws_sdl_canvas_changed(c)
    elseif notNil(device)
        ws_present_window(device)
    end

    return SUCCEED
end

# PORT: sdlgraphics.c presentSdlLayer
@pce function presentSdlLayer(l::SdlLayer)::status
    return presentSdlDevice(l.device)
end

# PORT: sdlgraphics.c deviceLayers
@pce function deviceLayers(device::PceAny)::Chain
    instanceOfObject(device, GD.ClassSdlCanvas) && return SdlCanvas(device).layers

    return SdlWindow(device).layers
end

# PORT: sdlgraphics.c attachSdlLayer
"""
Show `l` on `device`, whose layers are `layers`, on top of the other layers. The layer is removed from where it was shown. Used by
sdl_window->append and sdl_canvas->append.
"""
@pce function attachSdlLayer(device::PceAny, layers::Chain, l::SdlLayer)::status
    l.device == device && return SUCCEED
    notNil(l.device) && sendPCE(l.device, NAME_delete, l)

    appendChain(layers, l)
    @assign l device device

    return presentSdlDevice(device)
end

# PORT: sdlgraphics.c detachSdlLayer
@pce function detachSdlLayer(device::PceAny, layers::Chain, l::SdlLayer)::status
    l.device != device && return FAIL

    addCodeReference(l)
    deleteChain(layers, l)
    @assign l device NIL
    delCodeReference(l)

    return presentSdlDevice(device)
end

# PORT: sdlgraphics.c initialiseSdlLayer
@pce function initialiseSdlLayer(
    l::SdlLayer, texture::PceAny, area::Area, scale::Name
)::status
    @assign l texture (isDefault(texture) ? NIL : texture)
    @assign l source NIL
    @assign l area (isDefault(area) ? NIL : area)
    @assign l scale (isDefault(scale) ? NAME_fit : scale)
    @assign l alpha toNum(1.0)
    @assign l angle toNum(0.0)
    @assign l flip NAME_none
    @assign l transform NIL
    @assign l blend NAME_blend
    @assign l tint NIL
    @assign l scale_mode NAME_linear
    @assign l offset NIL
    @assign l slices NIL
    @assign l mesh NIL
    @assign l displayed ON
    @assign l device NIL

    return SUCCEED
end

# PORT: sdlgraphics.c unlinkSdlLayer
@pce function unlinkSdlLayer(l::SdlLayer)::status
    notNil(l.device) && sendPCE(l.device, NAME_delete, l)
    notNil(l.mesh) && deleteChain(l.mesh.layers, l)

    return SUCCEED
end

# PORT: sdlgraphics.c meshSdlLayer
@pce function meshSdlLayer(l::SdlLayer, mesh::SdlMesh)::status
    if l.mesh != mesh
        notNil(l.mesh) && deleteChain(l.mesh.layers, l)
        @assign l mesh mesh
        notNil(mesh) && appendChain(mesh.layers, l)
    end

    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c restackSdlLayer
"""
Move the layer to the top or bottom of the layers of its window, or just above or below `l2`. These are the same as graphical->expose
and graphical->hide.
"""
@pce function restackSdlLayer(l::SdlLayer, l2::SdlLayer, top::Bool)::status
    dev = l.device

    (isNil(dev) || l == l2 || (notDefault(l2) && l2.device != dev)) && return FAIL

    layers = deviceLayers(dev)
    if isDefault(l2)
        addCodeReference(l)
        deleteChain(layers, l)
        if top
            appendChain(layers, l)
        else
            prependChain(layers, l)
        end
        delCodeReference(l)
    elseif top
        moveAfterChain(layers, l, l2)
    else
        moveBeforeChain(layers, l, l2)
    end

    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c exposeSdlLayer
@pce function exposeSdlLayer(l::SdlLayer, l2::SdlLayer)::status
    return restackSdlLayer(l, l2, true)
end

# PORT: sdlgraphics.c hideSdlLayer
@pce function hideSdlLayer(l::SdlLayer, l2::SdlLayer)::status
    return restackSdlLayer(l, l2, false)
end

# PORT: sdlgraphics.c textureSdlLayer
@pce function textureSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l texture value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c sourceSdlLayer
@pce function sourceSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l source value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c areaSdlLayer
@pce function areaSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l area value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c scaleSdlLayer
@pce function scaleSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l scale value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c alphaSdlLayer
@pce function alphaSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l alpha value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c angleSdlLayer
@pce function angleSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l angle value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c flipSdlLayer
@pce function flipSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l flip value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c transformSdlLayer
@pce function transformSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l transform value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c blendSdlLayer
@pce function blendSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l blend value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c tintSdlLayer
@pce function tintSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l tint value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c scaleModeSdlLayer
@pce function scaleModeSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l scale_mode value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c offsetSdlLayer
@pce function offsetSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l offset value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c slicesSdlLayer
@pce function slicesSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l slices value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c displayedSdlLayer
@pce function displayedSdlLayer(l::SdlLayer, value::PceAny)::status
    @assign l displayed value
    return presentSdlLayer(l)
end

# PORT: sdlgraphics.c var_sdl_layer
const var_sdl_layer = vardecl[
    SV(
        NAME_texture,
        "sdl_texture|sdl_canvas*",
        IV_GET | IV_STORE,
        textureSdlLayer,
        NAME_appearance,
        "What is shown"
    ),
    SV(
        NAME_source, "area*", IV_GET | IV_STORE, sourceSdlLayer,
        NAME_area, "Part of the texture shown; @nil: all of it"
    ),
    SV(
        NAME_area,
        "area*",
        IV_GET | IV_STORE,
        areaSdlLayer,
        NAME_area,
        "Where in the window; @nil: the whole window"
    ),
    SV(
        NAME_scale, "{stretch,fit,fill,none,tile}", IV_GET | IV_STORE, scaleSdlLayer,
        NAME_area, "How the texture is fitted into <-area"
    ),
    SV(
        NAME_alpha, "0.0..1.0", IV_GET | IV_STORE, alphaSdlLayer, NAME_appearance, "Opacity"
    ),
    SV(
        NAME_angle, "num", IV_GET | IV_STORE, angleSdlLayer,
        NAME_appearance, "Clockwise rotation in degrees around the centre"
    ),
    SV(
        NAME_flip, "{none,horizontal,vertical,both}", IV_GET | IV_STORE, flipSdlLayer,
        NAME_appearance, "Mirror the texture"
    ),
    SV(
        NAME_transform, "transform*", IV_GET | IV_STORE, transformSdlLayer,
        NAME_area, "Finally map the texture through this transform"
    ),
    SV(
        NAME_blend, "{blend,add,mod,mul,none}", IV_GET | IV_STORE, blendSdlLayer,
        NAME_appearance, "How the texture is combined with what is below"
    ),
    SV(
        NAME_tint, "colour*", IV_GET | IV_STORE, tintSdlLayer,
        NAME_appearance, "Multiply the colours of the texture by this"
    ),
    SV(
        NAME_scaleMode, "{linear,nearest,pixelart}", IV_GET | IV_STORE, scaleModeSdlLayer,
        NAME_appearance, "How pixels are sampled when scaling"
    ),
    SV(
        NAME_offset,
        "point*",
        IV_GET | IV_STORE,
        offsetSdlLayer,
        NAME_area,
        "Shift of the tiles for scale `tile`"
    ),
    SV(
        NAME_slices, "area*", IV_GET | IV_STORE, slicesSdlLayer,
        NAME_area, "Centre part of the texture for 9-slice scaling"
    ),
    SV(
        NAME_mesh, "sdl_mesh*", IV_GET | IV_STORE, meshSdlLayer,
        NAME_appearance, "Draw these triangles instead of placing <-texture"
    ),
    SV(
        NAME_displayed,
        "bool",
        IV_GET | IV_STORE,
        displayedSdlLayer,
        NAME_visibility,
        "Whether the layer is shown"
    ),
    IV(
        NAME_device,
        "sdl_window|sdl_canvas*",
        IV_GET,
        NAME_organisation,
        "Window or canvas showing the layer"
    )
]

# PORT: sdlgraphics.c T_initialiseSdlLayer as T_initialiseSdlLayer_sdlgraphics
const T_initialiseSdlLayer_sdlgraphics = [
    "texture=[sdl_texture|sdl_canvas*]", "area=[area*]",
    "scale=[{stretch,fit,fill,none,tile}]"
]

# PORT: sdlgraphics.c send_sdl_layer
const send_sdl_layer = senddecl[
    SM(
        NAME_initialise, 3, T_initialiseSdlLayer_sdlgraphics, initialiseSdlLayer,
        DEFAULT, "Create from texture, area and scale"
    ),
    SM(NAME_unlink, 0, nothing, unlinkSdlLayer, DEFAULT, "Delete from <-device"),
    SM(
        NAME_expose, 1, "above=[sdl_layer]", exposeSdlLayer,
        NAME_stacking, "Put on top of all layers or just above argument"
    ),
    SM(
        NAME_hide,
        1,
        "below=[sdl_layer]",
        hideSdlLayer,
        NAME_stacking,
        "Put below all layers or just below argument"
    )
]

# PORT: sdlgraphics.c get_sdl_layer
const get_sdl_layer = nothing

# PORT: sdlgraphics.c sdl_layer_termnames
const sdl_layer_termnames = Name[NAME_texture, NAME_area, NAME_scale]

# PORT: sdlgraphics.c sdl_layer_decls
const sdl_layer_decls = ClassDecl(
    var_sdl_layer, send_sdl_layer, get_sdl_layer, nothing, 3, sdl_layer_termnames
)

# PORT: sdlgraphics.c makeClassSdlLayer
@pce function makeClassSdlLayer(class::Class)::status
    return declareClass(class, sdl_layer_decls)
end

# ── sdl_mesh ─────────────────────────────────────────────────────────────────────────────────────────────────────

# An sdl_mesh holds triangles that an sdl_layer draws using SDL_RenderGeometry(). It knows the layers that show it, so changing it shows
# their windows again.

# PORT: sdlgraphics.c changedSdlMesh
@pce function changedSdlMesh(m::SdlMesh)::status
    @for_cell cell_ m.layers begin
        presentSdlLayer(cell_.value)
    end

    return SUCCEED
end

# PORT: sdlgraphics.c initialiseSdlMesh
@pce function initialiseSdlMesh(m::SdlMesh)::status
    @assign m layers newObject(GD.ClassChain)
    m.data = nothing

    return SUCCEED
end

# PORT: sdlgraphics.c unlinkSdlMesh
@pce function unlinkSdlMesh(m::SdlMesh)::status
    @for_cell cell_ m.layers begin
        l = SdlLayer(cell_.value)

        if l.mesh == m
            @assign l mesh NIL
        end
    end
    ws_destroy_sdl_mesh(m)

    return SUCCEED
end

# PORT: sdlgraphics.c clearSdlMesh
@pce function clearSdlMesh(m::SdlMesh)::status
    ws_sdl_mesh_clear(m)

    return changedSdlMesh(m)
end

# PORT: sdlgraphics.c appendSdlMesh
@pce function appendSdlMesh(m::SdlMesh, pos::Point, uv::Point, colour::Colour)::status
    u = v = 0.0f0

    if notDefault(uv)
        u = Float32(valNum(uv.x))
        v = Float32(valNum(uv.y))
    end
    if ws_sdl_mesh_append(m, Float32(valNum(pos.x)), Float32(valNum(pos.y)), u, v, colour) <
        0
        return errorPce(m, NAME_notEnoughMemory)
    end

    return changedSdlMesh(m)
end

# PORT: sdlgraphics.c triangleSdlMesh
@pce function triangleSdlMesh(m::SdlMesh, i0::PceInt, i1::PceInt, i2::PceInt)::status
    n = ws_sdl_mesh_count(m)

    for idx in (i0, i1, i2)
        (valInt(idx) < 0 || valInt(idx) >= n) && return errorPce(m, NAME_noVertex, idx)
    end
    ws_sdl_mesh_triangle(m, valInt(i0), valInt(i1), valInt(i2)) ||
        return errorPce(m, NAME_notEnoughMemory)

    return changedSdlMesh(m)
end

# PORT: sdlgraphics.c getCountSdlMesh
@pce function getCountSdlMesh(m::SdlMesh)::PceInt
    return toInt(ws_sdl_mesh_count(m))
end

# PORT: sdlgraphics.c var_sdl_mesh
const var_sdl_mesh = vardecl[
    IV(
        NAME_layers,
        "chain",
        IV_GET,
        NAME_organisation,
        "sdl_layer objects showing the mesh"
    ),
    IV(NAME_data, "alien:SdlMeshData*", IV_NONE, NAME_storage, "Vertices and indices")
]

# PORT: sdlgraphics.c T_appendSdlMesh as T_appendSdlMesh_sdlgraphics
const T_appendSdlMesh_sdlgraphics = ["position=point", "texture=[point]", "colour=[colour]"]

# PORT: sdlgraphics.c T_triangleSdlMesh as T_triangleSdlMesh_sdlgraphics
const T_triangleSdlMesh_sdlgraphics = ["int", "int", "int"]

# PORT: sdlgraphics.c send_sdl_mesh
const send_sdl_mesh = senddecl[
    SM(NAME_initialise, 0, nothing, initialiseSdlMesh, DEFAULT, "Create an empty mesh"),
    SM(
        NAME_unlink,
        0,
        nothing,
        unlinkSdlMesh,
        DEFAULT,
        "Remove from the layers and free the triangles"
    ),
    SM(
        NAME_clear, 0, nothing, clearSdlMesh, NAME_edit, "Remove all vertices and triangles"
    ),
    SM(
        NAME_append,
        3,
        T_appendSdlMesh_sdlgraphics,
        appendSdlMesh,
        NAME_edit,
        "Append a vertex"
    ),
    SM(
        NAME_triangle, 3, T_triangleSdlMesh_sdlgraphics, triangleSdlMesh,
        NAME_edit, "Append a triangle from the indices of three vertices"
    ),
    SM(
        NAME_changed,
        0,
        nothing,
        changedSdlMesh,
        NAME_appearance,
        "Show the windows of the layers again"
    )
]

# PORT: sdlgraphics.c get_sdl_mesh
const get_sdl_mesh = getdecl[
    GM(NAME_count, 0, "int", nothing, getCountSdlMesh, NAME_edit, "Number of vertices"),
]

# PORT: sdlgraphics.c sdl_mesh_decls
const sdl_mesh_decls = ClassDecl(
    var_sdl_mesh, send_sdl_mesh, get_sdl_mesh, nothing, 0, nothing
)

# PORT: sdlgraphics.c makeClassSdlMesh
@pce function makeClassSdlMesh(class::Class)::status
    return declareClass(class, sdl_mesh_decls)
end

# PORT: sdlgraphics.c pceSdlMeshSet
"Replace the triangles of `mesh`, eight floats for each vertex; see h/interface.jl."
@pce function pceSdlMeshSet(
    mesh::PceAny, vertices::Vector{Float32}, nvertices::Int, indices::Vector{Cint},
    nindices::Int
)::Int
    instanceOfObject(mesh, GD.ClassSdlMesh) || return PCE_MESH_NOT_A_MESH
    rem(nindices > 0 ? nindices : nvertices, 3) != 0 && return PCE_MESH_NOT_TRIANGLES
    for i in 1:nindices
        (indices[i] < 0 || indices[i] >= nvertices) && return PCE_MESH_BAD_INDEX
    end

    v = Vector{SDL_Vertex}(undef, nvertices > 0 ? nvertices : 1)
    for i in 1:nvertices
        f = @view vertices[((i - 1) * 8 + 1):(i * 8)]

        v[i] = SDL_Vertex(
            SDL_FPoint(f[1], f[2]),
            SDL_FColor(f[3], f[4], f[5], f[6]),
            SDL_FPoint(f[7], f[8])
        )
    end
    rc = ws_sdl_mesh_set(mesh, v, nvertices, indices, nindices)
    rc || return PCE_MESH_NO_MEMORY
    changedSdlMesh(mesh)

    return PCE_MESH_OK
end

# ── sdl_canvas ───────────────────────────────────────────────────────────────────────────────────────────────────

# An sdl_canvas holds layers as an sdl_window does, but draws them into a texture of its own size rather than on the screen. A layer can
# show the canvas as it shows an sdl_texture. The renderer of each frame that shows it keeps a texture that is drawn again after the
# canvas changed. See sdl/sdltexture.jl.

# PORT: sdlgraphics.c changedSdlCanvas
@pce function changedSdlCanvas(c::SdlCanvas)::status
    return presentSdlDevice(c)
end

# PORT: sdlgraphics.c initialiseSdlCanvas
@pce function initialiseSdlCanvas(c::SdlCanvas, size::Size, background::PceAny)::status
    @assign c size newObject(GD.ClassSize, size.w, size.h)
    @assign c layers newObject(GD.ClassChain)
    @assign c background (isDefault(background) ? NIL : background)
    @assign c clear ON
    c.generation = 0

    return SUCCEED
end

# PORT: sdlgraphics.c unlinkSdlCanvas
@pce function unlinkSdlCanvas(c::SdlCanvas)::status
    @for_cell cell_ c.layers begin
        l = SdlLayer(cell_.value)

        @assign l device NIL
    end
    clearChain(c.layers)
    ws_destroy_sdl_canvas(c)

    return SUCCEED
end

# PORT: sdlgraphics.c appendSdlCanvas
@pce function appendSdlCanvas(c::SdlCanvas, l::SdlLayer)::status
    return attachSdlLayer(c, c.layers, l)
end

# PORT: sdlgraphics.c deleteSdlCanvas
@pce function deleteSdlCanvas(c::SdlCanvas, l::SdlLayer)::status
    return detachSdlLayer(c, c.layers, l)
end

# PORT: sdlgraphics.c sizeSdlCanvas
@pce function sizeSdlCanvas(c::SdlCanvas, size::Size)::status
    if !equalSize(c.size, size)
        @assign c size newObject(GD.ClassSize, size.w, size.h)
        changedSdlCanvas(c)
    end

    return SUCCEED
end

# PORT: sdlgraphics.c backgroundSdlCanvas
@pce function backgroundSdlCanvas(c::SdlCanvas, background::PceAny)::status
    @assign c background background

    return changedSdlCanvas(c)
end

# PORT: sdlgraphics.c clearSdlCanvas
@pce function clearSdlCanvas(c::SdlCanvas, clear::BoolObj)::status
    @assign c clear clear

    return changedSdlCanvas(c)
end

# PORT: sdlgraphics.c getImageSdlCanvas
@pce function getImageSdlCanvas(c::SdlCanvas)::Union{Nothing, Image}
    return ws_sdl_canvas_image(c)
end

# PORT: sdlgraphics.c var_sdl_canvas
const var_sdl_canvas = vardecl[
    SV(NAME_size, "size", IV_GET | IV_STORE, sizeSdlCanvas, NAME_area, "Size in pixels"),
    IV(NAME_layers, "chain", IV_GET, NAME_organisation, "sdl_layer objects, bottom first"),
    SV(
        NAME_background, "colour*", IV_GET | IV_STORE, backgroundSdlCanvas,
        NAME_appearance, "Colour drawn below the layers or @nil"
    ),
    SV(
        NAME_clear, "bool", IV_GET | IV_STORE, clearSdlCanvas,
        NAME_appearance, "If @off, keep the pixels when drawing again"
    ),
    IV(
        NAME_generation,
        "alien:intptr_t",
        IV_NONE,
        NAME_update,
        "Incremented on each change"
    )
]

# PORT: sdlgraphics.c T_initialiseSdlCanvas as T_initialiseSdlCanvas_sdlgraphics
const T_initialiseSdlCanvas_sdlgraphics = ["size=size", "background=[colour*]"]

# PORT: sdlgraphics.c send_sdl_canvas
const send_sdl_canvas = senddecl[
    SM(
        NAME_initialise, 2, T_initialiseSdlCanvas_sdlgraphics, initialiseSdlCanvas,
        DEFAULT, "Create from size and background"
    ),
    SM(
        NAME_unlink,
        0,
        nothing,
        unlinkSdlCanvas,
        DEFAULT,
        "Detach the layers and free the textures"
    ),
    SM(
        NAME_append,
        1,
        "sdl_layer",
        appendSdlCanvas,
        NAME_organisation,
        "Draw a layer above the others"
    ),
    SM(
        NAME_delete,
        1,
        "sdl_layer",
        deleteSdlCanvas,
        NAME_organisation,
        "Stop drawing a layer"
    ),
    SM(NAME_render, 0, nothing, changedSdlCanvas, NAME_update, "Draw the layers again"),
    SM(NAME_changed, 0, nothing, changedSdlCanvas, NAME_update, "Draw the layers again")
]

# PORT: sdlgraphics.c get_sdl_canvas
const get_sdl_canvas = getdecl[
    GM(
    NAME_image,
    0,
    "image",
    nothing,
    getImageSdlCanvas,
    NAME_conversion,
    "New image holding the pixels"
),
]

# PORT: sdlgraphics.c sdl_canvas_termnames
const sdl_canvas_termnames = Name[NAME_size]

# PORT: sdlgraphics.c sdl_canvas_decls
const sdl_canvas_decls = ClassDecl(
    var_sdl_canvas, send_sdl_canvas, get_sdl_canvas, nothing, 1, sdl_canvas_termnames
)

# PORT: sdlgraphics.c makeClassSdlCanvas
@pce function makeClassSdlCanvas(class::Class)::status
    return declareClass(class, sdl_canvas_decls)
end
