# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdldraw.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: sdldraw.c MAX_CTX_DEPTH
const MAX_CTX_DEPTH = 10               # Max draw context depth

# PORT: sdldraw.c context_type
const context_type = Int
const DCTX_WINDOW = 0
const DCTX_IMAGE = 1
const DCTX_FILE = 2                    # PDF or SVG

# PORT: sdldraw.c sdl_draw_context
mutable struct sdl_draw_context
    open::Int                          # Allow for nested open
    window::PceAny                     # Pce's notion of the window
    frame::PceAny                      # Pce's frame of the window
    display::PceAny                    # Pce's display for the frame
    type::context_type                 # DCTX_*
    target::Ptr{cairo_surface_t}       # Target for rendering to
    cr::Ptr{cairo_t}                   # Cairo context
    offset_x::Int                      # Paint offset in X direction
    offset_y::Int                      # Paint offset in Y direction
    clip_base::SDL_Rect                # Region we may paint (device px)
    clip_depth::Int                    # Nesting of d_clip()
    fixed_colours::Int                 # Colours are fixed
    colour::PceAny                     # Current colour
    background::PceAny                 # Background colour
    default_colour::PceAny
    default_background::PceAny
    fill::PceAny                       # Default for fill operations
    fill_origin_x::Int                 # Origin of image fill patterns
    fill_origin_y::Int
    dash::PceAny                       # Named dash pattern in cr (cache)
    texture::PceAny                    # texture_name or stroke_style
    stroke_paint::PceAny               # Paint from stroke_style or NIL
    pen::Float64                       # Drawing thickness
    buffer::Union{Nothing, d_buffer}   # ours: keeps the closure of buffer_write() alive while Cairo has its address
end
"C's memset() to 0."
sdl_draw_context() = sdl_draw_context(
    0, nothing, nothing, nothing, DCTX_WINDOW, C_NULL, C_NULL, 0, 0,
    SDL_Rect(0, 0, 0, 0), 0, 0,
    nothing, nothing, nothing, nothing, nothing, 0, 0, nothing, nothing, nothing, 0.0,
    nothing
)

"C's static struct `pango_sync`: what pce_cairo_sync_pango() last put into the context of Pango."
mutable struct pango_sync_state
    context::Ptr{PangoContext}             # context we last updated
    serial::UInt32                         # its serial after that
    xx::Float64                            # matrix without translation
    yx::Float64
    xy::Float64
    yy::Float64
    options::UInt64                        # hash of the merged font options
end

"The statics of sdldraw.c. C's `ctx_stacked` is the length of `ctx_stack`."
mutable struct sdldraw_state
    context::sdl_draw_context              # current context
    const ctx_stack::Vector{sdl_draw_context}  # Context stack
    scratch::Ptr{cairo_t}                  # scratch_context()'s static
    const pango_sync::pango_sync_state
end
const S_sdldraw = sdldraw_state(
    sdl_draw_context(), sdl_draw_context[], C_NULL,
    pango_sync_state(C_NULL, 0, 0.0, 0.0, 0.0, 0.0, 0)
)

# PORT: sdldraw.c X
@inline X(x) = x + S_sdldraw.context.offset_x
# PORT: sdldraw.c Y
@inline Y(y) = y + S_sdldraw.context.offset_y
# PORT: sdldraw.c Translate
"`x, y = Translate(x, y)`"
@inline Translate(x, y) = (X(x), Y(y))
# PORT: sdldraw.c InvTranslate
"`x, y = InvTranslate(x, y)`"
@inline InvTranslate(x, y) =
    (x - S_sdldraw.context.offset_x, y - S_sdldraw.context.offset_y)
# PORT: sdldraw.c CR
@inline CR() = S_sdldraw.context.cr
# PORT: sdldraw.c FloatArea
"""
`fx, fy, fw, fh = FloatArea(x, y, w, h)`: the area of a stroke of width pen that is centred on the outline of x,y,w,h and stays
inside it: the outline is moved inside by half the pen.
"""
# SYNC 11.0.4: cab68f5a8
@inline function FloatArea(x, y, w, h)::NTuple{4, Float64}
    _lw = S_sdldraw.context.pen / 2.0
    return (x + _lw, y + _lw, w - 2.0 * _lw, h - 2.0 * _lw)
end

# ── context stack ───────────────────────────────────────────────────────────────────────────────────────

# PORT: sdldraw.c reset_context
function reset_context()::Nothing
    context = sdl_draw_context()
    context.dash = NAME_none           # a new cairo_t has no dash
    context.texture = NAME_none
    context.stroke_paint = NIL
    S_sdldraw.context = context
    return nothing
end

# PORT: sdldraw.c push_context
function push_context()::Nothing
    S_sdldraw.context.open != 0 && push!(S_sdldraw.ctx_stack, S_sdldraw.context)
    length(S_sdldraw.ctx_stack) >= MAX_CTX_DEPTH &&
        Cprintf("**************** ERROR: Draw Context Stack overflow\n")

    return reset_context()
end

# PORT: sdldraw.c resetDraw
"Reset the drawing state to its default values."
function resetDraw()::Nothing
    S_sdldraw.context = sdl_draw_context()
    return nothing
end

# PORT: sdldraw.c d_init_surface
@pce function d_init_surface(surf::Ptr{cairo_surface_t}, background::PceAny)::Nothing
    width = cairo_image_surface_get_width(surf)
    height = cairo_image_surface_get_height(surf)

    isNil(background) && return nothing                   # leave it transparent
    cr = cairo_create(surf)
    cairo_new_path(cr)
    if instanceOfObject(background, GD.ClassColour)
        pce_cairo_set_source_color(cr, background)
    else
        Cprintf("stub: non-colour background: %s\n", pp(background))
    end
    cairo_rectangle(cr, 0, 0, width, height)
    cairo_fill(cr)
    cairo_destroy(cr)
    return nothing
end

# PORT: sdldraw.c d_offset
"Set the drawing offset for subsequent drawing operations."
@pce function d_offset(x::Int, y::Int)::Nothing
    @DEBUG NAME_redraw Cprintf("d_offset(%d, %d)\n", x, y)

    S_sdldraw.context.offset_x = x
    S_sdldraw.context.offset_y = y
    return nothing
end

# PORT: sdldraw.c r_offset
"Move the drawing offset for subsequent rendering operations."
@pce function r_offset(x::Int, y::Int)::Nothing
    S_sdldraw.context.offset_x += x
    S_sdldraw.context.offset_y += y
    return nothing
end

# PORT: sdldraw.c r_push_transform
"""
    r_push_transform(t, saved)

Apply a 2D affine transform on top of the current drawing context. The current integer pen offset is folded into the cairo
transform as a translation, the user-supplied matrix is then composed on top, and the offset is reset to zero. Subsequent r_*
calls therefore deliver coordinates directly as input to the matrix. Pair with r_pop_transform(saved) to undo.
"""
@pce function r_push_transform(t::Transform, saved::r_transform_save)::Nothing
    context = S_sdldraw.context
    saved.saved_offset_x = context.offset_x
    saved.saved_offset_y = context.offset_y

    cairo_save(CR())
    cairo_translate(CR(), Float64(context.offset_x), Float64(context.offset_y))

    m = Ref(
        cairo_matrix_t(
            valNum(t.xx),
            valNum(t.yx),
            valNum(t.xy),
            valNum(t.yy),
            valNum(t.tx),
            valNum(t.ty)
        )
    )
    cairo_transform(CR(), m)

    context.offset_x = 0
    context.offset_y = 0
    return nothing
end

# PORT: sdldraw.c r_pop_transform
function r_pop_transform(saved::r_transform_save)::Nothing
    S_sdldraw.context.offset_x = saved.saved_offset_x
    S_sdldraw.context.offset_y = saved.saved_offset_y
    cairo_restore(CR())
    return nothing
end

# PORT: sdldraw.c r_push_group
"""
Begin an offscreen drawing group on the current cairo context. Subsequent draws accumulate into the group instead of the target.
Pair with r_pop_group_with_alpha() to composite.
"""
function r_push_group()::Nothing
    cairo_push_group(CR())
    return nothing
end

# PORT: sdldraw.c r_pop_group_with_alpha
"Composite the topmost cairo group onto the underlying target with the given alpha, clamped to 0.0..1.0."
@pce function r_pop_group_with_alpha(alpha::Float64)::Nothing
    return r_pop_group_blend(alpha, NAME_normal)
end

# PORT: sdldraw.c blend_mode
struct blend_mode
    name::Name
    op::cairo_operator_t
end
# PORT: sdldraw.c blend_modes
"C's table, without the row that ends it."
const blend_modes = blend_mode[
    blend_mode(NAME_normal, CAIRO_OPERATOR_OVER),
    blend_mode(NAME_multiply, CAIRO_OPERATOR_MULTIPLY),
    blend_mode(NAME_screen, CAIRO_OPERATOR_SCREEN),
    blend_mode(NAME_overlay, CAIRO_OPERATOR_OVERLAY),
    blend_mode(NAME_darken, CAIRO_OPERATOR_DARKEN),
    blend_mode(NAME_lighten, CAIRO_OPERATOR_LIGHTEN),
    blend_mode(NAME_colorDodge, CAIRO_OPERATOR_COLOR_DODGE),
    blend_mode(NAME_colorBurn, CAIRO_OPERATOR_COLOR_BURN),
    blend_mode(NAME_hardLight, CAIRO_OPERATOR_HARD_LIGHT),
    blend_mode(NAME_softLight, CAIRO_OPERATOR_SOFT_LIGHT),
    blend_mode(NAME_difference, CAIRO_OPERATOR_DIFFERENCE),
    blend_mode(NAME_exclusion, CAIRO_OPERATOR_EXCLUSION),
    blend_mode(NAME_hue, CAIRO_OPERATOR_HSL_HUE),
    blend_mode(NAME_saturation, CAIRO_OPERATOR_HSL_SATURATION),
    blend_mode(NAME_color, CAIRO_OPERATOR_HSL_COLOR),
    blend_mode(NAME_luminosity, CAIRO_OPERATOR_HSL_LUMINOSITY),
    blend_mode(NAME_add, CAIRO_OPERATOR_ADD)
]

# PORT: sdldraw.c blend_operator
@pce function blend_operator(blend::PceAny)::cairo_operator_t
    for m in blend_modes
        m.name == blend && return m.op
    end

    return CAIRO_OPERATOR_OVER
end

# PORT: sdldraw.c r_pop_group_blend
"Composite the group pushed by r_push_group() onto what is below it with the given opacity and blend mode."
@pce function r_pop_group_blend(alpha::Float64, blend::PceAny)::Nothing
    if alpha < 0.0
        alpha = 0.0
    elseif alpha > 1.0
        alpha = 1.0
    end

    cairo_pop_group_to_source(CR())
    cairo_set_operator(CR(), blend_operator(blend))
    cairo_paint_with_alpha(CR(), alpha)
    cairo_set_operator(CR(), CAIRO_OPERATOR_OVER)
    return nothing
end

# PORT: sdldraw.c r_filloffset
"Set the origin of image fills to `offset` from (x0, y0); `state` gets the origin to restore."
@pce function r_filloffset(offset::PceAny, x0::Int, y0::Int, state::fill_state)::Nothing
    context = S_sdldraw.context
    state.x = context.fill_origin_x
    state.y = context.fill_origin_y

    if notNil(offset)
        context.fill_origin_x = x0 + valInt(Point(offset).x)
        context.fill_origin_y = y0 + valInt(Point(offset).y)
    end
    return nothing
end

# PORT: sdldraw.c r_fillrestore
function r_fillrestore(state::fill_state)::Nothing
    S_sdldraw.context.fill_origin_x = state.x
    S_sdldraw.context.fill_origin_y = state.y
    return nothing
end

# PORT: sdldraw.c d_display
"Switch to a new display, returning the old display"
@pce function d_display(d::PceAny)::PceAny
    old = S_sdldraw.context.display
    S_sdldraw.context.display = d
    return old
end

# PORT: sdldraw.c d_ensure_display
"Ensure that the display is properly initialized and ready for drawing."
function d_ensure_display()::Nothing
    S_sdldraw.context.display === nothing && d_display(CurrentDisplay(NIL))
    return nothing
end

# PORT: sdldraw.c d_window
"""
    d_window(sw, x, y, w, h, clear, limit)

Start drawing in a window. The x,y,w,h describe the region to paint in window client coordinates. The drawing code translates this
to window coordinates using Translate(x,y), based on the window `scroll_offset`. `limit` is unused and always true.
"""
@pce function d_window(
    sw::PceWindow, x::Int, y::Int, w::Int, h::Int, clear::Int, limit::Int
)::status
    if !ws_created_window(sw)
        Cprintf("d_window(%s): not created\n", pp(sw))    # C passes no argument for the %s
        return FAIL
    end

    @DEBUG NAME_redraw Cprintf(
        "d_window(%s, %d, %d, %d, %d, %d) off=%d,%d\n", pp(sw), x, y, w, h, clear,
        valInt(sw.scroll_offset.x), valInt(sw.scroll_offset.y)
    )

    # A redraw re-entered from inside a redraw of the same window: the inner one paints under the clip and the damage bookkeeping
    # of the outer one, which is the best we can do once we are here.  See live_resize_watch() in sdlframe.c for how we got here.
    if S_sdldraw.context.open != 0 && S_sdldraw.context.window == sw
        @DEBUG NAME_redraw Cprintf("d_window(%s): Context is already open\n", pp(sw))
        S_sdldraw.context.open += 1
        return SUCCEED
    end

    push_context()
    context = S_sdldraw.context
    context.open = 1

    fr::FrameObj = getFrameWindow(sw, OFF)
    d = fr.display
    wsw::ws_window = sw.ws_ref

    context.type = DCTX_WINDOW
    context.window = sw
    context.frame = fr
    context.display = d
    context.target = wsw.backing
    context.cr = cairo_create(context.target)
    context.offset_x = valInt(sw.scroll_offset.x)
    context.offset_y = valInt(sw.scroll_offset.y)
    context.colour = notDefault(sw.colour) ? sw.colour : d.foreground
    context.background = sw.background
    context.default_colour = context.colour
    context.default_background = context.background

    # do we need to clip?
    cairo_scale(context.cr, wsw.scale, wsw.scale)

    cx, cy, cw, ch = NormaliseArea(X(x), Y(y), w, h)
    bx = floor(Int, cx * wsw.scale)
    by = floor(Int, cy * wsw.scale)
    bw = ceil(Int, (cx + cw) * wsw.scale) - bx
    bh = ceil(Int, (cy + ch) * wsw.scale) - by
    context.clip_base = SDL_Rect(bx, by, bw, bh)
    ws_dirty_window(sw, bx, by, bw, bh)

    clip_rectangle(x, y, w, h)         # outermost: see d_clip()
    if clear != 0
        if instanceOfObject(sw, GD.ClassSdlWindow)        # layers show through
            cairo_save(CR())
            cairo_set_operator(CR(), CAIRO_OPERATOR_CLEAR)
            cairo_paint(CR())
            cairo_restore(CR())
        else
            r_fill(x, y, w, h, context.background)
        end
    end

    return SUCCEED
end

# PORT: sdldraw.c d_image
"Draw into an image; x, y, w and h are the area of the image that will be affected."
@pce function d_image(i::Image, x::Int, y::Int, w::Int, h::Int)::status
    ws_open_image(i)

    return d_surface(ws_pointer(cairo_surface_t, i.ws_ref), x, y, w, h)
end

# PORT: sdldraw.c d_surface
"Draw into a Cairo image surface, e.g., the pixels of an image or an sdl_texture.  See d_image()."
@pce function d_surface(s::Ptr{cairo_surface_t}, x::Int, y::Int, w::Int, h::Int)::status
    d::PceAny = CurrentDisplay(NIL)

    if d !== nothing
        colour = DisplayObj(d).foreground
        background = DisplayObj(d).background
    else                               # no display: an image is offscreen, so draw as d_file() does
        d = NIL
        colour = GD.BLACK_COLOUR
        background = GD.WHITE_COLOUR
    end

    push_context()
    context = S_sdldraw.context
    context.open = 1

    context.type = DCTX_IMAGE
    context.display = d
    context.target = s
    context.cr = cairo_create(context.target)
    context.background = background
    context.colour = colour
    context.default_colour = context.colour
    context.default_background = context.background

    return SUCCEED
end

# PORT: sdldraw.c d_file
"""
Draw on a surface that writes a file (PDF or SVG) of w x h points that holds the drawing scaled by `scale`.  d_done() finishes the
file.
"""
@pce function d_file(
    file::Union{Nothing, String}, surface::Ptr{cairo_surface_t}, scale::Float64
)::status
    rc = cairo_surface_status(surface)

    if rc != CAIRO_STATUS_SUCCESS
        cairo_surface_destroy(surface)
        return errorPce(
            CtoName(file === nothing ? "" : file), NAME_openFile, NAME_write,
            CtoName(unsafe_string(cairo_status_to_string(rc)))
        )
    end

    push_context()
    context = S_sdldraw.context
    context.open = 1

    context.type = DCTX_FILE
    context.display = NIL
    context.target = surface
    context.cr = cairo_create(context.target)
    context.background = GD.WHITE_COLOUR
    context.colour = GD.BLACK_COLOUR
    context.default_colour = context.colour
    context.default_background = context.background

    cairo_scale(context.cr, scale, scale)

    return SUCCEED
end

# PORT: sdldraw.c d_pdf
@pce function d_pdf(
    file::Union{Nothing, String}, w::Int, h::Int, scale::Float64
)::status
    # nameToFN() is NULL for a name the locale cannot write: cairo takes a NULL name as "no output"
    s = cairo_pdf_surface_create(c_text(file), w * scale, h * scale)
    return d_file(file, s, scale)
end

# PORT: sdldraw.c d_svg
@pce function d_svg(
    file::Union{Nothing, String}, w::Int, h::Int, scale::Float64
)::status
    s = cairo_svg_surface_create(c_text(file), w * scale, h * scale)

    cairo_svg_surface_set_document_unit(s, CAIRO_SVG_UNIT_PX)
    return d_file(file, s, scale)
end

# PORT: sdldraw.c buffer_write
"Called by Cairo; `closure` is the address of a `d_buffer`."
function buffer_write(closure::Ptr{Cvoid}, data::Ptr{UInt8}, len::Cuint)::cairo_status_t
    b = unsafe_pointer_to_objref(closure)::d_buffer

    if b.size + len > b.allocated
        size = b.allocated != 0 ? b.allocated * 2 : 4096

        while size < b.size + len
            size *= 2
        end
        resize!(b.data, size)
        b.allocated = size
    end
    GC.@preserve b unsafe_copyto!(pointer(b.data, b.size + 1), data, len)
    b.size += len

    return CAIRO_STATUS_SUCCESS
end

# PORT: sdldraw.c d_svg_buffer
"As d_svg(), writing the SVG document to `buf`."
function d_svg_buffer(buf::d_buffer, w::Integer, h::Integer, scale::Real)::Bool
    write_func = @cfunction(buffer_write, cairo_status_t, (Ptr{Cvoid}, Ptr{UInt8}, Cuint))
    GC.@preserve buf begin
        s = cairo_svg_surface_create_for_stream(
            write_func, pointer_from_objref(buf), w * scale, h * scale
        )

        cairo_svg_surface_set_document_unit(s, CAIRO_SVG_UNIT_PX)
        rc = d_file("<buffer>", s, scale)
        rc && (S_sdldraw.context.buffer = buf)
    end
    return rc
end

# PORT: sdldraw.c d_done_file
function d_done_file()::Nothing
    context = S_sdldraw.context
    cairo_show_page(context.cr)
    cairo_destroy(context.cr)
    cairo_surface_finish(context.target)
    cairo_surface_destroy(context.target)
    return nothing
end

# PORT: sdldraw.c clip_rectangle
"Define a clipping region for subsequent drawing operations."
@pce function clip_rectangle(x::Int, y::Int, w::Int, h::Int)::Nothing
    x, y, w, h = NormaliseArea(x, y, w, h)
    x, y = Translate(x, y)
    cairo_new_path(CR())
    cairo_rectangle(CR(), x, y, w, h)
    cairo_clip(CR())
    return nothing
end

# Clipping regions nest: d_clip() intersects with the current region and d_clip_done() restores it.  The region of d_window(), the
# area we are asked to repaint, is the outermost and is not undone by d_clip_done().  We must know what a redraw changed to upload
# no more than that (see ws_dirty_window()).

# PORT: sdldraw.c d_clip
@pce function d_clip(x::Int, y::Int, w::Int, h::Int)::Nothing
    cairo_save(CR())
    S_sdldraw.context.clip_depth += 1
    return clip_rectangle(x, y, w, h)
end

# PORT: sdldraw.c d_done
"Finalize the current drawing operation."
function d_done()::Nothing
    context = S_sdldraw.context
    @DEBUG NAME_redraw Cprintf("d_done(): open = %d\n", context.open)
    context.open -= 1
    if context.open == 0
        if context.type == DCTX_FILE
            d_done_file()
        else
            cairo_destroy(context.cr)
        end
        context.cr = C_NULL
        if !isempty(S_sdldraw.ctx_stack)
            S_sdldraw.context = pop!(S_sdldraw.ctx_stack)
        else
            reset_context()
        end
    end
    return nothing
end

# PORT: sdldraw.c d_clip_done
"Remove the current clipping region."
function d_clip_done()::Nothing
    context = S_sdldraw.context
    if context.clip_depth > 0
        texture = context.texture

        cairo_restore(CR())
        context.clip_depth -= 1
        context.dash = NIL             # cairo_restore() restored the
        r_dash(texture)                # stroke state of d_clip()
    end
    return nothing
end

# PORT: sdldraw.c d_clip_depth
"Nesting of d_clip().  Used to undo clips that a graphical did not undo itself; see d_clip_restore()."
d_clip_depth()::Int = S_sdldraw.context.clip_depth

# PORT: sdldraw.c d_clip_restore
@pce function d_clip_restore(depth::Int)::Nothing
    while S_sdldraw.context.clip_depth > depth
        d_clip_done()
    end
    return nothing
end

# PORT: sdldraw.c intersection_iarea
"Compute the intersection of two IArea structures, into `a`."
function intersection_iarea(a::iarea, b::iarea)::Nothing
    x = a.x > b.x ? a.x : b.x
    y = a.y > b.y ? a.y : b.y
    w = (a.x + a.w < b.x + b.w ? a.x + a.w : b.x + b.w) - x
    h = (a.y + a.h < b.y + b.h ? a.y + a.h : b.y + b.h) - y

    w < 0 && (w = 0)
    h < 0 && (h = 0)

    a.x = x
    a.y = y
    a.w = w
    a.h = h
    return nothing
end

# ── cairo utils ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdldraw.c pce_cairo_set_source_color
@pce function pce_cairo_set_source_color(cr::Ptr{cairo_t}, pce::Colour)::Nothing
    c = pceColour2SDL_Color(pce)
    cairo_set_source_rgba(cr, c.r / 255.0, c.g / 255.0, c.b / 255.0, c.a / 255.0)
    return nothing
end

# PORT: sdldraw.c gradient_to_bounding_box
"""
Map the pattern's 0..1 space onto the extents of the current path, which must be built before the source is set.  The pattern
matrix maps user space to pattern space.  Without a path (or an empty one) the pattern stays in user space.
"""
function gradient_to_bounding_box(cr::Ptr{cairo_t}, pat::Ptr{cairo_pattern_t})::Nothing
    rx1, ry1, rx2, ry2 = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

    cairo_path_extents(cr, rx1, ry1, rx2, ry2)
    x1, y1, x2, y2 = rx1[], ry1[], rx2[], ry2[]
    if x2 > x1 && y2 > y1
        m = Ref(cairo_matrix_t(0, 0, 0, 0, 0, 0))

        cairo_matrix_init(
            m, 1.0 / (x2 - x1), 0.0, 0.0, 1.0 / (y2 - y1), -x1 / (x2 - x1), -y1 / (y2 - y1)
        )
        cairo_pattern_set_matrix(pat, m)
    end
    return nothing
end

# PORT: sdldraw.c pce_cairo_set_source_gradient
"""
Build a cairo pattern from an XPCE `gradient' object and set it as the source on `cr'.  cairo_set_source() takes a reference to
the pattern, so we destroy our local one afterwards.
"""
@pce function pce_cairo_set_source_gradient(
    cr::Ptr{cairo_t}, g::Gradient, dx::Float64, dy::Float64
)::Nothing
    # Translate the gradient's coordinates by dx,dy, the draw-context offset that shape-drawing macros apply, so the pattern lines
    # up with the shape being filled.
    x0 = valNum(g.p0.x) + dx
    y0 = valNum(g.p0.y) + dy
    x1 = valNum(g.p1.x) + dx
    y1 = valNum(g.p1.y) + dy

    if g.units == NAME_boundingBox     # not shifted: fractions
        x0 -= dx
        y0 -= dy
        x1 -= dx
        y1 -= dy
    end

    if g.kind == NAME_radial
        r0 = notNil(g.r0) ? valNum(g.r0) : 0.0
        r1 = notNil(g.r1) ? valNum(g.r1) : 0.0
        pat = cairo_pattern_create_radial(x0, y0, r0, x1, y1, r1)
    else
        pat = cairo_pattern_create_linear(x0, y0, x1, y1)
    end

    if notNil(g.stops)
        @for_cell cell g.stops begin
            if instanceOfObject(cell.value, GD.ClassTuple) &&
                instanceOfObject(PceTuple(cell.value).second, GD.ClassColour)
                t = PceTuple(cell.value)
                frac = valNum(t.first)
                c = pceColour2SDL_Color(t.second)
                cairo_pattern_add_color_stop_rgba(
                    pat, frac, c.r / 255.0, c.g / 255.0, c.b / 255.0, c.a / 255.0
                )
            end
        end
    end

    cairo_pattern_set_extend(
        pat, if g.extend == NAME_none
            CAIRO_EXTEND_NONE
        elseif g.extend == NAME_repeat
            CAIRO_EXTEND_REPEAT
        elseif g.extend == NAME_reflect
            CAIRO_EXTEND_REFLECT
        else
            CAIRO_EXTEND_PAD
        end
    )
    g.units == NAME_boundingBox && gradient_to_bounding_box(cr, pat)
    cairo_set_source(cr, pat)
    cairo_pattern_destroy(pat)
    return nothing
end

# PORT: sdldraw.c pce_cairo_set_source_image
"Tile the image, starting at ox,oy.  A bitmap is drawn in the colours fg and bg, as r_image() does."
@pce function pce_cairo_set_source_image(
    cr::Ptr{cairo_t}, image::Image, ox::Float64, oy::Float64, fg::PceAny, bg::PceAny
)::Nothing
    surface = pceImage2CairoSurface(image)
    copy = Ptr{cairo_surface_t}(C_NULL)

    if surface == C_NULL
        cairo_set_source_rgba(cr, 0, 0, 0, 0)
        return nothing
    end
    if image.kind == NAME_bitmap && (fg != GD.BLACK_COLOUR || bg != GD.WHITE_COLOUR)
        copy = recolor_bw_surface(surface, fg, bg, false)
        copy != C_NULL && (surface = copy)
    end

    pat = cairo_pattern_create_for_surface(surface)
    m = Ref(cairo_matrix_t(0, 0, 0, 0, 0, 0))

    cairo_pattern_set_extend(pat, CAIRO_EXTEND_REPEAT)
    cairo_matrix_init_translate(m, -ox, -oy)
    cairo_pattern_set_matrix(pat, m)
    cairo_set_source(cr, pat)
    cairo_pattern_destroy(pat)         # the context holds a reference
    copy != C_NULL && cairo_surface_destroy(copy)         # and the pattern to the surface
    return nothing
end

# PORT: sdldraw.c is_paint
@pce function is_paint(fill::PceAny)::Bool
    return instanceOfObject(fill, GD.ClassColour) ||
           instanceOfObject(fill, GD.ClassGradient) ||
           instanceOfObject(fill, GD.ClassImage)
end

# PORT: sdldraw.c set_source_paint
"Set a colour, gradient or image as source.  Gradients are shifted by dx,dy and images are tiled from ox,oy."
@pce function set_source_paint(
    cr::Ptr{cairo_t}, paint::PceAny, dx::Float64, dy::Float64,
    ox::Float64, oy::Float64, fg::PceAny, bg::PceAny
)::Nothing
    if instanceOfObject(paint, GD.ClassGradient)
        pce_cairo_set_source_gradient(cr, paint, dx, dy)
    elseif instanceOfObject(paint, GD.ClassImage)
        pce_cairo_set_source_image(cr, paint, ox, oy, fg, bg)
    else
        pce_cairo_set_source_color(cr, paint)
    end
    return nothing
end

# PORT: sdldraw.c pce_cairo_set_source_fill
@pce function pce_cairo_set_source_fill(cr::Ptr{cairo_t}, fill::PceAny)::Nothing
    context = S_sdldraw.context
    return set_source_paint(
        cr, fill, context.offset_x, context.offset_y,
        X(context.fill_origin_x), Y(context.fill_origin_y),
        context.colour, context.background
    )
end

# PORT: sdldraw.c pce_cairo_set_stroke_source
"""
The source for drawing lines: the paint of the stroke_style if there is one, unless the colours are fixed (e.g., for an inactive
graphical).
"""
function pce_cairo_set_stroke_source(cr::Ptr{cairo_t})::Nothing
    context = S_sdldraw.context
    if context.stroke_paint !== nothing && notNil(context.stroke_paint) &&
        context.fixed_colours == 0
        pce_cairo_set_source_fill(cr, context.stroke_paint)
    else
        pce_cairo_set_source_color(cr, context.colour)
    end
    return nothing
end

# PORT: sdldraw.c pce_cairo_sync_pango
# SYNC 11.0.4: c162cc603
"""
Make the Pango context of the cached layouts (see ws_text_layout()) follow the matrix and font options of cr.
pango_cairo_update_context() does that, but it also marks the context as changed each time it is called, even if nothing changed, and a
layout of a changed context shapes its text again when used.  We therefore only call it if the matrix or font options differ from the
ones we last put in, or if someone else updated the context since.
"""
function pce_cairo_sync_pango(cr::Ptr{cairo_t}, pc::Ptr{PangoContext})::Nothing
    sync = S_sdldraw.pango_sync
    r = Ref{cairo_matrix_t}()
    opts = cairo_font_options_create()
    cropts = cairo_font_options_create()

    cairo_get_matrix(cr, r)
    m = r[]
    cairo_surface_get_font_options(cairo_get_target(cr), opts)
    cairo_get_font_options(cr, cropts)
    cairo_font_options_merge(opts, cropts)
    options = UInt64(cairo_font_options_hash(opts))
    cairo_font_options_destroy(cropts)
    cairo_font_options_destroy(opts)

    if sync.context != pc ||
        sync.serial != pango_context_get_serial(pc) ||
        sync.options != options ||
        sync.xx != m.xx || sync.yx != m.yx ||
        sync.xy != m.xy || sync.yy != m.yy
        pango_cairo_update_context(cr, pc)
        sync.context = pc
        sync.serial = pango_context_get_serial(pc)
        sync.options = options
        sync.xx, sync.yx = m.xx, m.yx
        sync.xy, sync.yy = m.xy, m.yy
    end
    return nothing
end

# PORT: sdldraw.c pce_cairo_text_layout
# SYNC 11.0.4: c162cc603
"""
The layout of the first `len` bytes of `u` in font, shaped for cr.  It comes from the cache of ws_text_layout(): do not change it.
"""
@pce function pce_cairo_text_layout(
    cr::Ptr{cairo_t}, font::FontObj, u::String, len::Int
)::Ptr{PangoLayout}
    layout = ws_text_layout(font, u, len)

    if layout != C_NULL
        pce_cairo_sync_pango(cr, pango_layout_get_context(layout))
    else
        Cprintf("stub: No font for %s\n", pp(font))
    end

    return layout
end

# ── drawing primitives ──────────────────────────────────────────────────────────────────────────────────

# PORT: sdldraw.c r_complement
"Upstream's body is empty."
r_complement(x, y, w, h)::Nothing = nothing

# PORT: sdldraw.c r_thickness
"Set the thickness of lines for subsequent drawing operations; the old one is returned."
@pce function r_thickness(pen::Float64)::Float64
    old = S_sdldraw.context.pen
    S_sdldraw.context.pen = pen
    return old
end

# PORT: sdldraw.c dashpattern
struct dashpattern
    dash::Name
    dash_list::Vector{Float64}
    dash_list_length::Int
end
# PORT: sdldraw.c dash_patterns
"C's table, without the row that ends it."
const dash_patterns = dashpattern[
    dashpattern(NAME_none, Float64[], 0),
    dashpattern(NAME_dotted, [1.0, 2.0], 2),
    dashpattern(NAME_dashed, [7.0, 7.0], 2),
    dashpattern(NAME_dashdot, [7.0, 3.0, 1.0, 7.0], 4),
    dashpattern(NAME_dashdotted, [9.0, 3.0, 1.0, 3.0, 1.0, 3.0, 1.0, 3.0], 8),
    dashpattern(NAME_longdash, [13.0, 7.0], 2)
]

# PORT: sdldraw.c named_dash
@pce function named_dash(name::PceAny)::Union{Nothing, dashpattern}
    for dp in dash_patterns
        dp.dash == name && return dp
    end

    errorPce(name, NAME_badTexture)
    return nothing
end

# PORT: sdldraw.c stroke_cap
@pce function stroke_cap(s::StrokeStyle)::cairo_line_cap_t
    return if s.cap == NAME_round
        CAIRO_LINE_CAP_ROUND
    elseif s.cap == NAME_square
        CAIRO_LINE_CAP_SQUARE
    else
        CAIRO_LINE_CAP_BUTT
    end
end

# PORT: sdldraw.c stroke_join
@pce function stroke_join(s::StrokeStyle)::cairo_line_join_t
    return if s.join == NAME_round
        CAIRO_LINE_JOIN_ROUND
    elseif s.join == NAME_bevel
        CAIRO_LINE_JOIN_BEVEL
    else
        CAIRO_LINE_JOIN_MITER
    end
end

# PORT: sdldraw.c cairo_set_texture
"Set the Cairo stroke state, except for the line width, from a texture_name or stroke_style.  Returns the paint of the style."
@pce function cairo_set_texture(cr::Ptr{cairo_t}, texture::PceAny)::PceAny
    if instanceOfObject(texture, GD.ClassStrokeStyle)
        s = StrokeStyle(texture)
        offset = valNum(s.dash_offset)

        cairo_set_line_cap(cr, stroke_cap(s))
        cairo_set_line_join(cr, stroke_join(s))
        cairo_set_miter_limit(cr, valNum(s.miter_limit))

        if instanceOfObject(s.dash, GD.ClassVector)
            v = PceVector(s.dash)
            n = valInt(v.size)
            dashes = zeros(Float64, n > 0 ? n : 1)

            for i in 0:(n - 1)
                dashes[i + 1] = valNum((v.elements::Vector{PceAny})[i + 1])
            end
            cairo_set_dash(cr, dashes, n, offset)
        else
            dp = notNil(s.dash) ? named_dash(s.dash) : nothing

            if dp !== nothing
                cairo_set_dash(cr, dp.dash_list, dp.dash_list_length, offset)
            else
                cairo_set_dash(cr, C_NULL, 0, 0.0)
            end
        end

        return s.paint
    else
        dp = named_dash(texture)

        cairo_set_line_cap(cr, CAIRO_LINE_CAP_BUTT)
        cairo_set_line_join(cr, CAIRO_LINE_JOIN_MITER)
        cairo_set_miter_limit(cr, 10.0)
        dp !== nothing && cairo_set_dash(cr, dp.dash_list, dp.dash_list_length, 0)

        return NIL
    end
end

# PORT: sdldraw.c r_dash
"Set how lines are drawn from a texture_name or stroke_style."
@pce function r_dash(texture::PceAny)::Nothing
    context = S_sdldraw.context
    context.texture = texture

    if texture != context.dash         # the cache is for names only
        context.stroke_paint = cairo_set_texture(CR(), texture)
        context.dash = instanceOfObject(texture, GD.ClassStrokeStyle) ? NIL : texture
    end
    return nothing
end

# PORT: sdldraw.c r_fillpattern
"Set the fill pattern for subsequent drawing operations; `which` is `foreground` or `background`, for fixed colours."
@pce function r_fillpattern(fill::PceAny, which::Name)::Nothing
    context = S_sdldraw.context
    if context.fixed_colours != 0
        fill = which == NAME_foreground ? context.colour : context.background
    elseif isDefault(fill)
        fill = context.colour
    elseif fill == NAME_foreground
        fill = context.colour
    elseif fill == NAME_background
        fill = context.background
    elseif fill == NAME_current
        return nothing
    end

    context.fill = fill
    return nothing
end

# PORT: sdldraw.c r_fix_colours
"""
    r_fix_colours(fg, bg, ctx)

Fix the foreground and background colours. This is used to draw selected or (de-)activated objects with a particular colour. `ctx`
gets the current setting, to be restored by r_unfix_colours().
"""
@pce function r_fix_colours(fg::PceAny, bg::PceAny, ctx::colour_context)::Nothing
    context = S_sdldraw.context
    ctx.foreground = context.colour
    ctx.background = context.background
    ctx.lock = context.fixed_colours

    if context.fixed_colours == 0
        (fg === nothing || isNil(fg)) && (fg = DEFAULT)
        (bg === nothing || isNil(bg)) && (bg = DEFAULT)

        r_default_colour(fg)
        r_background(bg)
    end

    context.fixed_colours += 1
    return nothing
end

# PORT: sdldraw.c r_unfix_colours
"Restore the previous color context, undoing any temporary color changes."
function r_unfix_colours(ctx::colour_context)::Nothing
    S_sdldraw.context.fixed_colours = ctx.lock
    if ctx.lock == 0
        r_default_colour(ctx.foreground)
        r_background(ctx.background)
    end
    return nothing
end

# PORT: sdldraw.c r_default_colour
"Set the default colour, which also becomes the current one; the old default is returned."
@pce function r_default_colour(c::PceAny)::PceAny
    context = S_sdldraw.context
    old = context.default_colour

    if context.fixed_colours == 0
        notDefault(c) && (context.default_colour = c)

        r_colour(context.default_colour)
    end

    return old
end

# PORT: sdldraw.c r_colour
"Set the current drawing color, for DEFAULT the default colour; the old one is returned."
@pce function r_colour(c::PceAny)::PceAny
    context = S_sdldraw.context
    old = context.colour

    context.fixed_colours != 0 && return old

    isDefault(c) && (c = context.default_colour)

    context.colour = c

    return old
end

# PORT: sdldraw.c r_background
"Set the background color: a color, DEFAULT (no change) or an image; the old one is returned."
@pce function r_background(c::PceAny)::PceAny
    context = S_sdldraw.context
    old = context.background

    (isDefault(c) || context.fixed_colours != 0) && return old
    context.background = c

    return old
end

# PORT: sdldraw.c r_current_colour
r_current_colour()::PceAny = S_sdldraw.context.colour

# PORT: sdldraw.c r_swap_background_and_foreground
"Swap the foreground and background colors."
function r_swap_background_and_foreground()::Nothing
    context = S_sdldraw.context
    tmp = context.background

    context.background = context.colour
    context.colour = tmp
    return nothing
end

# PORT: sdldraw.c my_cairo_rounded_rectangle
"The path of a rectangle with corners of radius `r`; with `sub` it is added to the current path, else it replaces it."
function my_cairo_rounded_rectangle(
    cr::Ptr{cairo_t}, x::Real, y::Real, w::Real, h::Real, r::Real, sub::Bool
)::Nothing
    x0, y0 = Float64(x), Float64(y)
    x1, y1 = Float64(x + w), Float64(y + h)
    r = Float64(r)

    r > w / 2 && (r = w / 2)
    r > h / 2 && (r = h / 2)

    if sub
        cairo_new_sub_path(cr)
    else
        cairo_new_path(cr)
    end
    cairo_arc(cr, x1 - r, y0 + r, r, -90 * pi / 180.0, 0 * pi / 180.0)
    cairo_arc(cr, x1 - r, y1 - r, r, 0 * pi / 180.0, 90 * pi / 180.0)
    cairo_arc(cr, x0 + r, y1 - r, r, 90 * pi / 180.0, 180 * pi / 180.0)
    cairo_arc(cr, x0 + r, y0 + r, r, 180 * pi / 180.0, 270 * pi / 180.0)
    cairo_close_path(cr)
    return nothing
end

# PORT: sdldraw.c crisp_edges
# SYNC 11.0.4: cab68f5a8
"""
A box at the scale of the screen (or an integer multiple thereof) has crisp, pixel aligned edges. If the box is drawn under a
transformation that scales it down, rotates it or scales it by a fraction, edges that are not anti-aliased are lost or uneven: a
line that becomes thinner than a pixel only shows on the pixels whose centre it covers.
"""
function crisp_edges(cr, pen::Float64)::Bool
    r = Ref{cairo_matrix_t}()

    cairo_get_matrix(cr, r)
    m = r[]
    (m.xy != 0.0 || m.yx != 0.0) && return false
    if m.xx != floor(m.xx) || m.yy != floor(m.yy) ||
        m.xx < 1.0 || m.yy < 1.0
        return false
    end
    pen != floor(pen) && return false

    return true
end

# PORT: sdldraw.c r_box
"Draw a rectangle (box) with optional rounded corners of radius `r` and fill."
@pce function r_box(x::Int, y::Int, w::Int, h::Int, r::Int, fill::PceAny)::Nothing
    context = S_sdldraw.context
    x, y = Translate(x, y)
    x, y, w, h = NormaliseArea(x, y, w, h)
    fx, fy, fw, fh = FloatArea(x, y, w, h)                # reduce by pen

    @DEBUG NAME_draw Cprintf("r_box(%d, %d, %d, %d, %d, %s)\n", x, y, w, h, r, pp(fill))

    cairo_new_path(CR())
    cairo_set_line_width(CR(), context.pen)
    cairo_save(CR())
    crisp_edges(CR(), context.pen) && cairo_set_antialias(CR(), CAIRO_ANTIALIAS_NONE)
    if r != 0
        my_cairo_rounded_rectangle(CR(), fx, fy, fw, fh, r, true)
    else
        cairo_rectangle(CR(), fx, fy, fw, fh)
    end
    if notNil(fill)
        r_fillpattern(fill, NAME_background)
        pce_cairo_set_source_fill(CR(), context.fill)
        if context.pen != 0
            cairo_fill_preserve(CR())
        else
            cairo_fill(CR())
        end
    end
    if context.pen != 0
        pce_cairo_set_stroke_source(CR())
        cairo_stroke(CR())
    end
    cairo_restore(CR())
    return nothing
end

# PORT: sdldraw.c r_smooth_box
"""
Draw an anti-aliased box with rounded corners.  Unlike r_box(), which draws crisp pixel-aligned edges, the coordinates and radius
are real and the corners are smooth.  Used for controls with a modern look.
"""
@pce function r_smooth_box(
    x::Float64, y::Float64, w::Float64, h::Float64, r::Float64, fill::PceAny
)::Nothing
    context = S_sdldraw.context
    x, y = Translate(x, y)
    lw = context.pen / 2.0             # the line is centred on the
    fx = x + lw                        # path, so this keeps the outline
    fy = y + lw                        # inside the box and puts a 1px
    fw = w - 2 * lw                    # line on pixel centres
    fh = h - 2 * lw

    (fw <= 0 || fh <= 0) && return nothing

    cairo_new_path(CR())
    if r > 0
        my_cairo_rounded_rectangle(CR(), fx, fy, fw, fh, r, false)
    else
        cairo_rectangle(CR(), fx, fy, fw, fh)
    end
    if notNil(fill)
        r_fillpattern(fill, NAME_background)
        pce_cairo_set_source_fill(CR(), context.fill)
        if context.pen != 0
            cairo_fill_preserve(CR())
        else
            cairo_fill(CR())
        end
    end
    if context.pen != 0
        cairo_set_line_width(CR(), context.pen)
        pce_cairo_set_stroke_source(CR())
        cairo_stroke(CR())
    end
    cairo_new_path(CR())
    return nothing
end

# PORT: sdldraw.c r_rounded_frame
"""
Draw an anti-aliased outline with rounded corners around what has been drawn inside x,y,w,h.  The parts of the box outside the
rounded corners are painted in `outside`, so a rectangular background drawn inside the box does not show there.  If `outside` is
@default they are made transparent, which shows what is behind a window that supports transparency, such as a popup.  With @nil
they are left alone.  The outline is drawn in the current colour and thickness.
"""
@pce function r_rounded_frame(
    x::Float64, y::Float64, w::Float64, h::Float64, r::Float64, outside::PceAny
)::Nothing
    context = S_sdldraw.context
    x, y = Translate(x, y)
    lw = context.pen / 2.0

    (w <= 0 || h <= 0) && return nothing

    if r > 0 && notNil(outside)
        cairo_save(CR())
        cairo_new_path(CR())
        cairo_set_fill_rule(CR(), CAIRO_FILL_RULE_EVEN_ODD)
        cairo_rectangle(CR(), x, y, w, h)
        my_cairo_rounded_rectangle(CR(), x, y, w, h, r, true)
        if isDefault(outside)
            cairo_set_operator(CR(), CAIRO_OPERATOR_CLEAR)
        else
            r_fillpattern(outside, NAME_background)
            pce_cairo_set_source_fill(CR(), context.fill)
        end
        cairo_fill(CR())
        cairo_restore(CR())
    end

    if context.pen != 0
        if r > 0
            my_cairo_rounded_rectangle(
                CR(), x + lw, y + lw, w - 2 * lw, h - 2 * lw, max(0, r - lw), false
            )
        else
            cairo_new_path(CR())
            cairo_rectangle(CR(), x + lw, y + lw, w - 2 * lw, h - 2 * lw)
        end
        cairo_set_line_width(CR(), context.pen)
        pce_cairo_set_stroke_source(CR())
        cairo_stroke(CR())
    end
    cairo_new_path(CR())
    return nothing
end

# PORT: sdldraw.c r_clear_outside
"""
Make the rectangle ox,oy,ow,oh transparent, except for the box x,y,w,h with corners rounded by `r` inside it.  Used for the margin
of a popup window that holds its drop shadow.
"""
@pce function r_clear_outside(
    ox::Float64, oy::Float64, ow::Float64, oh::Float64,
    x::Float64, y::Float64, w::Float64, h::Float64, r::Float64
)::Nothing
    ox, oy = Translate(ox, oy)
    x, y = Translate(x, y)

    cairo_save(CR())
    cairo_new_path(CR())
    cairo_set_fill_rule(CR(), CAIRO_FILL_RULE_EVEN_ODD)
    cairo_rectangle(CR(), ox, oy, ow, oh)
    if r > 0
        my_cairo_rounded_rectangle(CR(), x, y, w, h, r, true)
    else
        cairo_new_sub_path(CR())
        cairo_rectangle(CR(), x, y, w, h)
    end
    cairo_set_operator(CR(), CAIRO_OPERATOR_CLEAR)
    cairo_fill(CR())
    cairo_restore(CR())
    return nothing
end

# PORT: sdldraw.c box_blur_line
"One pass of a box blur of radius `r` over the `n` values at `line`, which are `step` bytes apart, using `tmp` (n bytes) as scratch."
function box_blur_line(
    line::Ptr{UInt8}, n::Int, step::Int, r::Int, tmp::Vector{UInt8}
)::Nothing
    w = 2 * r + 1
    sum = 0

    for i in 0:(n - 1)
        tmp[i + 1] = unsafe_load(line + i * step)
    end
    for i in (-r):r
        sum += (i >= 0 && i < n) ? Int(tmp[i + 1]) : 0
    end
    for i in 0:(n - 1)
        unsafe_store!(line + i * step, div(sum + div(w, 2), w) % UInt8)
        out = i - r
        in_ = i + r + 1
        sum -= (out >= 0 && out < n) ? Int(tmp[out + 1]) : 0
        sum += (in_ >= 0 && in_ < n) ? Int(tmp[in_ + 1]) : 0
    end
    return nothing
end

# PORT: sdldraw.c blur_a8_surface
"Blur an A8 surface.  Three box blurs approximate a Gaussian blur with standard deviation `sigma` (pixels)."
function blur_a8_surface(surf::Ptr{cairo_surface_t}, sigma::Float64)::Nothing
    w = Int(cairo_image_surface_get_width(surf))
    h = Int(cairo_image_surface_get_height(surf))
    stride = Int(cairo_image_surface_get_stride(surf))
    data = cairo_image_surface_get_data(surf)
    r = unsafe_trunc(Int, (sqrt(4.0 * sigma * sigma + 1.0) - 1.0) / 2.0 + 0.5)

    r < 1 && return nothing
    tmp = Vector{UInt8}(undef, max(w, h))

    cairo_surface_flush(surf)
    for _ in 0:2
        for y in 0:(h - 1)
            box_blur_line(data + y * stride, w, 1, r, tmp)
        end
        for x in 0:(w - 1)
            box_blur_line(data + x, h, stride, r, tmp)
        end
    end
    cairo_surface_mark_dirty(surf)
    return nothing
end

# PORT: sdldraw.c shadow_shape_path
@pce function shadow_shape_path(
    cr::Ptr{cairo_t}, shape::Name, x::Float64, y::Float64, w::Float64, h::Float64,
    r::Float64
)::Nothing
    if shape == NAME_ellipse
        cairo_new_path(cr)
        cairo_save(cr)
        cairo_translate(cr, x + w / 2.0, y + h / 2.0)
        cairo_scale(cr, w / 2.0, h / 2.0)
        cairo_arc(cr, 0, 0, 1, 0, 2 * pi)
        cairo_restore(cr)
    elseif r > 0
        my_cairo_rounded_rectangle(cr, x, y, w, h, r, false)
    else
        cairo_new_path(cr)
        cairo_rectangle(cr, x, y, w, h)
    end
    return nothing
end

# PORT: sdldraw.c r_drop_shadow
"""
Draw the drop shadow `s` of a shape, as CSS `box-shadow` does.  The shape is a box (NAME_box, with corner radius `r`) or an ellipse
(NAME_ellipse) in x,y,w,h.  The shadow is the shape moved by the offset of `s`, grown by its spread and blurred over its blur.  It
is not drawn under the shape itself, so it shows correctly for a shape without (opaque) fill.  Call this before drawing the shape.
"""
@pce function r_drop_shadow(
    s::Shadow, shape::Name, x::Float64, y::Float64, w::Float64, h::Float64, r::Float64
)::Nothing
    x, y = Translate(x, y)
    sp = Float64(valInt(s.spread))
    blur = Float64(valInt(s.blur))
    sx = x + valInt(s.x_offset) - sp
    sy = y + valInt(s.y_offset) - sp
    sw = w + 2 * sp
    sh = h + 2 * sp
    sr = r > 0 ? max(0.0, r + sp) : 0.0
    ux, uy = Ref(1.0), Ref(0.0)

    (sw <= 0 || sh <= 0 || w <= 0 || h <= 0) && return nothing

    cairo_save(CR())
    cairo_new_path(CR())               # everything but the shape
    cairo_set_fill_rule(CR(), CAIRO_FILL_RULE_EVEN_ODD)
    cairo_rectangle(
        CR(), sx - blur - 1, sy - blur - 1, sw + 2 * blur + 2, sh + 2 * blur + 2
    )
    if shape == NAME_ellipse
        cairo_new_sub_path(CR())
        cairo_save(CR())
        cairo_translate(CR(), x + w / 2.0, y + h / 2.0)
        cairo_scale(CR(), w / 2.0, h / 2.0)
        cairo_arc(CR(), 0, 0, 1, 0, 2 * pi)
        cairo_restore(CR())
    elseif r > 0
        my_cairo_rounded_rectangle(CR(), x, y, w, h, r, true)
    else
        cairo_new_sub_path(CR())
        cairo_rectangle(CR(), x, y, w, h)
    end
    cairo_clip(CR())
    cairo_set_fill_rule(CR(), CAIRO_FILL_RULE_WINDING)
    pce_cairo_set_source_color(CR(), s.colour)

    cairo_user_to_device_distance(CR(), ux, uy)
    scale = sqrt(ux[] * ux[] + uy[] * uy[])
    pw = unsafe_trunc(Int, ceil((sw + 2 * blur) * scale))
    ph = unsafe_trunc(Int, ceil((sh + 2 * blur) * scale))

    if blur <= 0 || scale <= 0 || Float64(pw) * ph > 16e6
        shadow_shape_path(CR(), shape, sx, sy, sw, sh, sr)
        cairo_fill(CR())
    else
        mask = cairo_image_surface_create(CAIRO_FORMAT_A8, pw, ph)
        mcr = cairo_create(mask)

        cairo_scale(mcr, scale, scale)
        cairo_set_source_rgba(mcr, 0, 0, 0, 1)
        shadow_shape_path(mcr, shape, blur, blur, sw, sh, sr)
        cairo_fill(mcr)
        cairo_destroy(mcr)

        blur_a8_surface(mask, blur * scale / 2.0)         # CSS: blur is 2 sigma
        cairo_surface_set_device_scale(mask, scale, scale)
        cairo_mask_surface(CR(), mask, sx - blur, sy - blur)
        cairo_surface_destroy(mask)
    end

    cairo_restore(CR())
    return nothing
end

# PORT: sdldraw.c r_elevation_fillpattern
"""
Sets the fill-pattern for the interior of elevated areas and returns true if the interior needs to be filled.  Returns false
otherwise.  The special colours `reduced` and `highlighted` are interpreted as relative colours to the background.
"""
@pce function r_elevation_fillpattern(e::Elevation, up::Bool)::Bool
    fill::PceAny = NIL

    if up && notDefault(e.colour)
        fill = e.colour
    elseif !up && notDefault(e.background)
        fill = e.background
    end

    isNil(fill) && return false

    if fill == NAME_reduced || fill == NAME_hilited
        bg = S_sdldraw.context.background

        if instanceOfObject(bg, GD.ClassColour)
            fill = if fill == NAME_reduced
                getReduceColour(bg, DEFAULT)
            else
                getHiliteColour(bg, DEFAULT)
            end
        else
            return false
        end
    end

    r_fillpattern(fill, NAME_background)

    return true
end

# PORT: sdldraw.c r_elevation_shadow
"The colour of the shadow side of an elevation."
@pce function r_elevation_shadow(e::Elevation)::PceAny
    if isDefault(e.shadow)
        bg = S_sdldraw.context.background

        return if instanceOfObject(bg, GD.ClassColour)
            getReduceColour(bg, DEFAULT)
        else
            GD.BLACK_COLOUR
        end
    else
        return e.shadow
    end
end

# PORT: sdldraw.c r_elevation_relief
@pce function r_elevation_relief(e::Elevation)::PceAny
    if isDefault(e.relief)
        bg = S_sdldraw.context.background

        return if instanceOfObject(bg, GD.ClassColour)
            getHiliteColour(bg, DEFAULT)
        else
            GD.WHITE_COLOUR
        end
    else
        return e.relief
    end
end

# PORT: sdldraw.c r_3d_segments
"""
Draw the first `n` lines of `s` in the relief (`light`) or shadow colour of `e`.  A line that goes on where the one before ends is
drawn with it.
"""
@pce function r_3d_segments(
    n::Int, s::AbstractVector{isegment}, e::Elevation, light::Int
)::Nothing
    context = S_sdldraw.context
    colour = light != 0 ? r_elevation_relief(e) : r_elevation_shadow(e)
    r_thickness(1.0)

    @DEBUG NAME_draw Cprintf(
        "Drawing %d segments with %s (pen=%.1f)\n", n, pp(colour), context.pen
    )

    pce_cairo_set_source_color(CR(), colour)
    cairo_set_line_width(CR(), context.pen)

    p = 1
    while p <= n
        cairo_new_path(CR())
        cairo_move_to(CR(), X(s[p].x1), Y(s[p].y1))
        cairo_line_to(CR(), X(s[p].x2), Y(s[p].y2))
        # DIVERGES: C compares with the element after the n-th too, whose content is undefined; ours stops at the n-th.
        while p < n && s[p + 1].x1 == s[p].x2 && s[p + 1].y1 == s[p].y2
            p += 1
            cairo_line_to(CR(), X(s[p].x2), Y(s[p].y2))
        end
        cairo_stroke(CR())
        p += 1
    end
    return nothing
end

# PORT: sdldraw.c MAX_SHADOW
const MAX_SHADOW = 10

# PORT: sdldraw.c r_3d_box
"Draw a 3D-styled rectangle with corners of `radius`; `up0` says whether the box appears raised."
@pce function r_3d_box(
    x::Float64, y::Float64, w::Float64, h::Float64, radius::Float64, e::Elevation, up0::Bool
)::Nothing
    shadow = valNum(e.height)
    up = up0

    if shadow < 0.0
        shadow = -shadow
        up = !up
    end
    radius = max(0.0, radius)

    @DEBUG NAME_draw Cprintf(
        "r_3d_box(%f, %f, %f, %f, %f, %s, %d)\n", x, y, w, h, radius, pp(e), Int(up)
    )

    x, y, w, h = NormaliseArea(x, y, w, h)
    (w < 0.1 || h < 0.1) && return nothing

    radius = min(radius, min(w, h) / 2)

    if e.kind == NAME_shadow
        shadow = min(shadow, min(w, h))
        shadow > MAX_SHADOW && (shadow = Float64(MAX_SHADOW))
        # C converts the doubles to the ints of r_box()
        r_box(
            unsafe_trunc(Int, x), unsafe_trunc(Int, y),
            unsafe_trunc(Int, w - shadow), unsafe_trunc(Int, h - shadow),
            unsafe_trunc(Int, radius - shadow), e.colour
        )

        xt, yt = Translate(unsafe_trunc(Int, x), unsafe_trunc(Int, y))

        if radius > 0
            Cprintf("stub: r_3d_box(): shadow and radius;\n")
        else
            w -= shadow
            h -= shadow

            pce_cairo_set_source_color(CR(), r_elevation_shadow(e))
            cairo_set_line_width(CR(), 1)
            os = 0
            while os < shadow
                cairo_move_to(CR(), xt + w + os, yt + shadow)
                cairo_line_to(CR(), xt + w + os, yt + h + os)
                cairo_line_to(CR(), xt + shadow, yt + h + os)
                cairo_stroke(CR())
                os += 1
            end
        end
    else
        fill = r_elevation_fillpattern(e, up0)

        if shadow != 0.0
            if up
                top_left_color = r_elevation_relief(e)
                bottom_right_color = r_elevation_shadow(e)
            else
                top_left_color = r_elevation_shadow(e)
                bottom_right_color = r_elevation_relief(e)
            end

            shadow > MAX_SHADOW && (shadow = Float64(MAX_SHADOW))

            x, y = Translate(x, y)
            if radius > 0              # with rounded corners
                # save/restore rather than reset the clip, which would also lift the clip of the window and of enclosing
                # graphicals
                cairo_save(CR())
                pce_cairo_set_source_color(CR(), top_left_color)
                cairo_new_path(CR())
                cairo_move_to(CR(), x, y)
                cairo_line_to(CR(), x + w, y)
                cairo_line_to(CR(), x, y + h)
                cairo_close_path(CR())
                cairo_clip(CR())

                my_cairo_rounded_rectangle(CR(), x, y, w, h, radius, false)
                cairo_fill(CR())
                cairo_restore(CR())

                cairo_save(CR())
                pce_cairo_set_source_color(CR(), bottom_right_color)
                cairo_new_path(CR())
                cairo_move_to(CR(), x + w, y)
                cairo_line_to(CR(), x + w, y + h)
                cairo_line_to(CR(), x, y + h)
                cairo_close_path(CR())
                cairo_clip(CR())

                my_cairo_rounded_rectangle(CR(), x, y, w, h, radius, false)
                cairo_fill(CR())
                cairo_restore(CR())

                # Fill base
                ix, iy, iw, ih = x + shadow, y + shadow, w - 2 * shadow, h - 2 * shadow
                ir = radius * ((w + h) - 2 * shadow) / (w + h)

                my_cairo_rounded_rectangle(CR(), ix, iy, iw, ih, ir, true)
                if r_set_fill_fgbg(NAME_current, NAME_background)
                    cairo_fill(CR())
                else
                    cairo_new_path(CR())
                end
            else
                pce_cairo_set_source_color(CR(), top_left_color)
                # Top (light)
                cairo_move_to(CR(), x, y)
                cairo_line_to(CR(), x + w, y)
                cairo_line_to(CR(), x + w - shadow, y + shadow)
                cairo_line_to(CR(), x + shadow, y + shadow)
                cairo_close_path(CR())
                cairo_fill(CR())
                # Left (light)
                cairo_move_to(CR(), x, y)
                cairo_line_to(CR(), x, y + h)
                cairo_line_to(CR(), x + shadow, y + h - shadow)
                cairo_line_to(CR(), x + shadow, y + shadow)
                cairo_close_path(CR())
                cairo_fill(CR())
                # Bottom (dark)
                pce_cairo_set_source_color(CR(), bottom_right_color)
                cairo_move_to(CR(), x, y + h)
                cairo_line_to(CR(), x + w, y + h)
                cairo_line_to(CR(), x + w - shadow, y + h - shadow)
                cairo_line_to(CR(), x + shadow, y + h - shadow)
                cairo_close_path(CR())
                cairo_fill(CR())
                # Right (dark)
                cairo_move_to(CR(), x + w, y)
                cairo_line_to(CR(), x + w, y + h)
                cairo_line_to(CR(), x + w - shadow, y + h - shadow)
                cairo_line_to(CR(), x + w - shadow, y + shadow)
                cairo_close_path(CR())
                cairo_fill(CR())
            end
            x, y = InvTranslate(x, y)
        end

        fill && radius == 0.0 &&
            r_fill_fgbg(             # r_fill_fgbg() uses floats
                x + shadow, y + shadow, w - 2 * shadow, h - 2 * shadow, NAME_current,
                NAME_background
            )
    end
    return nothing
end

# PORT: sdldraw.c r_arc
"""
Draw an arc within a rectangle.  `s` is the starting angle in degrees (xpce convention: positive = CCW on screen, 0 = +x axis),
`sz` the angular size in degrees (signed; positive = CCW on screen) and `close` one of none, chord, pie_slice.
"""
@pce function r_arc(
    x::Float64, y::Float64, w::Float64, h::Float64, s::Float64, sz::Float64, close::Name,
    fill::PceAny
)::Nothing
    context = S_sdldraw.context
    x, y = Translate(x, y)
    w < 0 && ((x, w) = (x + w, -w))
    h < 0 && ((y, h) = (y + h, -h))
    fx, fy, fw, fh = FloatArea(x, y, w, h)
    # xpce angles are CCW from +x with y-up; cairo angles are CW on screen because cairo's y points down.  Negate to convert.
    fs = -s * pi / 180.0
    fe = -(s + sz) * pi / 180.0

    cairo_new_path(CR())
    cairo_save(CR())
    cairo_translate(CR(), fx + fw / 2.0, fy + fh / 2.0)   # Move to center
    cairo_scale(CR(), fw / 2.0, fh / 2.0)                 # Scale unit circle
    close == NAME_pieSlice && cairo_move_to(CR(), 0, 0)
    if sz >= 0
        cairo_arc_negative(CR(), 0, 0, 1.0, fs, fe)
    else
        cairo_arc(CR(), 0, 0, 1.0, fs, fe)
    end
    cairo_restore(CR())
    (close == NAME_pieSlice || close == NAME_chord) && cairo_close_path(CR())
    if notNil(fill)
        r_fillpattern(fill, NAME_foreground)
        pce_cairo_set_source_fill(CR(), context.fill)
        if context.pen != 0
            cairo_fill_preserve(CR())
        else
            cairo_fill(CR())
        end
    end
    if context.pen != 0
        cairo_set_line_width(CR(), context.pen)
        pce_cairo_set_stroke_source(CR())
        cairo_stroke(CR())
    end
    return nothing
end

# PORT: sdldraw.c r_ellipse
"Draw an ellipse within a rectangle."
@pce function r_ellipse(x::Int, y::Int, w::Int, h::Int, fill::PceAny)::Nothing
    return r_arc(
        Float64(x), Float64(y), Float64(w), Float64(h), 0.0, 360.0, NAME_none, fill
    )
end

# PORT: sdldraw.c r_line
"Draw a straight line between two points."
@pce function r_line(x1::Float64, y1::Float64, x2::Float64, y2::Float64)::Nothing
    x1, y1 = Translate(x1, y1)
    x2, y2 = Translate(x2, y2)
    @DEBUG NAME_draw Cprintf("r_line(%f, %f, %f, %f)\n", x1, y1, x2, y2)

    cairo_new_path(CR())
    pce_cairo_set_stroke_source(CR())
    cairo_set_line_width(CR(), S_sdldraw.context.pen)
    cairo_move_to(CR(), x1, y1)
    cairo_line_to(CR(), x2, y2)
    cairo_stroke(CR())
    return nothing
end

# PORT: sdldraw.c r_underline
"Draw a text underline.  `underline` is a colour, DEFAULT (the current colour) or the boolean OFF."
@pce function r_underline(
    font::FontObj, x::Float64, base::Float64, w::Float64, underline::PceAny,
    texture::Union{Nothing, Name}
)::Nothing
    if underline != OFF
        wsf = ws_get_font(font)
        oldc::PceAny = nothing
        instanceOfObject(underline, GD.ClassColour) && (oldc = r_colour(underline))
        o_pen = r_thickness(wsf.ul_thickness)
        r_dash(texture === nothing || isDefault(texture) ? NAME_none : texture)
        uly = base + wsf.ul_thickness / 2.0 - wsf.ul_position
        r_line(x, uly, x + w, uly)
        r_thickness(o_pen)
        r_dash(NAME_none)
        oldc !== nothing && r_colour(oldc)
    end
    return nothing
end

# PORT: sdldraw.c r_strikethrough
"""
Draw a strikethrough line for the run `[x, x+w)` whose text was placed on baseline `base`.  `strike` is the same Bool|Colour idiom
as the underline argument of r_underline(); `texture` picks a dash pattern from the line-texture vocabulary.
"""
@pce function r_strikethrough(
    font::FontObj, x::Float64, base::Float64, w::Float64, strike::PceAny,
    texture::Union{Nothing, Name}
)::Nothing
    if strike != OFF
        wsf = ws_get_font(font)
        oldc::PceAny = nothing
        instanceOfObject(strike, GD.ClassColour) && (oldc = r_colour(strike))
        o_pen = r_thickness(wsf.st_thickness)
        r_dash(texture === nothing || isDefault(texture) ? NAME_none : texture)
        sty = base - wsf.st_position + wsf.st_thickness / 2.0
        r_line(x, sty, x + w, sty)
        r_thickness(o_pen)
        r_dash(NAME_none)
        oldc !== nothing && r_colour(oldc)
    end
    return nothing
end

# PORT: sdldraw.c r_polygon
"Draw a polygon through the first `n` points of `pts`, closed if `close` is not 0.  Used for class bezier and graphical->draw_poly."
@pce function r_polygon(pts::AbstractVector{fpoint}, n::Int, close::Int)::Nothing
    context = S_sdldraw.context
    if context.pen > 0
        cairo_new_path(CR())
        first = true
        for i in 1:n
            x, y = Translate(pts[i].x, pts[i].y)
            if first
                cairo_move_to(CR(), x, y)
                first = false
            else
                cairo_line_to(CR(), x, y)
            end
        end
        close != 0 && cairo_close_path(CR())

        pce_cairo_set_stroke_source(CR())
        cairo_set_line_width(CR(), context.pen)
        cairo_stroke(CR())
    end
    return nothing
end

# PORT: sdldraw.c r_bezier
"Draw a cubic Bezier curve using Cairo.  C gets its points by value: ours are not changed."
@pce function r_bezier(
    start::fpoint, control1::fpoint, control2::fpoint, end_::fpoint
)::Nothing
    context = S_sdldraw.context
    if context.pen > 0
        cairo_new_path(CR())
        sx, sy = Translate(start.x, start.y)
        ex, ey = Translate(end_.x, end_.y)
        c1x, c1y = Translate(control1.x, control1.y)
        c2x, c2y = Translate(control2.x, control2.y)

        cairo_move_to(CR(), sx, sy)
        cairo_curve_to(CR(), c1x, c1y, c2x, c2y, ex, ey)

        pce_cairo_set_stroke_source(CR())
        cairo_set_line_width(CR(), context.pen)
        cairo_stroke(CR())
    end
    return nothing
end

# ── PATHS ───────────────────────────────────────────────────────────────────────────────────────────────

# A path is a chain of points.  The class of each point says how the path gets there from the previous one (see gra/pathseg.c).
# The points are first turned into an array of nodes so that rounding a corner can look at both neighbours.

# PORT: sdldraw.c path_node_kind
const path_node_kind = Int
const PN_MOVE = 0                      # start a sub-path
const PN_LINE = 1                      # straight line
const PN_CURVE = 2                     # Bezier curve (curve_point)
const PN_ARC = 3                       # elliptical arc (arc_point)

# PORT: sdldraw.c path_node
struct path_node
    kind::path_node_kind
    x::Float64
    y::Float64
    point::PceAny                      # the point it comes from
    closed::Bool                       # PN_MOVE: close the sub-path
end

# PORT: sdldraw.c path_corner
struct path_corner
    t1x::Float64                       # where the arc starts
    t1y::Float64
    t2x::Float64                       # where the arc ends
    t2y::Float64
    cx::Float64                        # the circle
    cy::Float64
    r::Float64
    a1::Float64                        # start and end angle
    a2::Float64
    negative::Bool                     # draw with cairo_arc_negative()
end

# PORT: sdldraw.c path_nodes
"The nodes of the points, in place of C's argument `nodes` and the count it returns."
@pce function path_nodes(
    points::Chain, closed::Bool, dx::Float64, dy::Float64
)::Vector{path_node}
    nodes = path_node[]

    @for_cell cell points begin
        pt = Point(cell.value)
        x = valNum(pt.x) + dx
        y = valNum(pt.y) + dy
        nd_closed = closed

        if isempty(nodes) || instanceOfObject(pt, GD.ClassMovePoint)
            kind = PN_MOVE
            if instanceOfObject(pt, GD.ClassMovePoint)
                mp = MovePoint(cell.value)

                notNil(mp.closed) && (nd_closed = mp.closed == ON)
            end
        elseif instanceOfObject(pt, GD.ClassCurvePoint)
            kind = PN_CURVE
        elseif instanceOfObject(pt, GD.ClassArcPoint)
            kind = PN_ARC
        else
            kind = PN_LINE
        end

        push!(nodes, path_node(kind, x, y, cell.value, nd_closed))
    end

    return nodes
end

# PORT: sdldraw.c path_round_corner
"""
Round the corner at P between the straight edges from A and to B with a circle of the given radius.  The radius is reduced if the
edges are too short, such that each corner uses at most half of an edge.  Answers nothing if there is no corner (the edges are in
line).
"""
function path_round_corner(
    ax::Float64, ay::Float64, px::Float64, py::Float64, bx::Float64, by::Float64,
    radius::Float64
)::Union{Nothing, path_corner}
    ux, uy = ax - px, ay - py
    vx, vy = bx - px, by - py
    lu = c_hypot(ux, uy)
    lv = c_hypot(vx, vy)

    (lu < 1e-9 || lv < 1e-9) && return nothing
    ux /= lu
    uy /= lu
    vx /= lv
    vy /= lv

    cosa = ux * vx + uy * vy
    cosa > 1.0 && (cosa = 1.0)
    cosa < -1.0 && (cosa = -1.0)
    theta = c_acos(cosa)                 # angle between the edges
    (theta < 1e-6 || pi - theta < 1e-6) && return nothing

    t = c_tan(theta / 2.0)
    d = radius / t                     # distance from P to the tangents
    r = radius
    dmax = (lu < lv ? lu : lv) / 2.0

    if d > dmax
        d = dmax
        r = d * t
    end

    bisx, bisy = ux + vx, uy + vy
    lb = c_hypot(bisx, bisy)
    dc = r / c_sin(theta / 2.0)          # distance from P to the centre

    t1x, t1y = px + ux * d, py + uy * d
    t2x, t2y = px + vx * d, py + vy * d
    cx = px + bisx / lb * dc
    cy = py + bisy / lb * dc
    a1 = c_atan2(t1y - cy, t1x - cx)
    a2 = c_atan2(t2y - cy, t2x - cx)

    delta = a2 - a1
    while delta > pi
        delta -= 2.0 * pi
    end
    while delta <= -Float64(pi)
        delta += 2.0 * pi
    end

    return path_corner(t1x, t1y, t2x, t2y, cx, cy, r, a1, a2, delta < 0)
end

# PORT: sdldraw.c path_emit_corner
function path_emit_corner(cr::Ptr{cairo_t}, c::path_corner)::Nothing
    cairo_line_to(cr, c.t1x, c.t1y)
    if c.negative
        cairo_arc_negative(cr, c.cx, c.cy, c.r, c.a1, c.a2)
    else
        cairo_arc(cr, c.cx, c.cy, c.r, c.a1, c.a2)
    end
    return nothing
end

# PORT: sdldraw.c path_emit_arc
"Elliptical arc from the current point (x1,y1) to (x2,y2), using the SVG endpoint parameterization (SVG 1.1, appendix F.6.5)."
@pce function path_emit_arc(
    cr::Ptr{cairo_t}, x1::Float64, y1::Float64, a::ArcPoint, x2::Float64, y2::Float64
)::Nothing
    rx = abs(valNum(a.rx))
    ry = abs(valNum(a.ry))
    large = a.large == ON
    sweep = a.sweep == ON

    x1 == x2 && y1 == y2 && return nothing
    if rx == 0.0 || ry == 0.0
        cairo_line_to(cr, x2, y2)
        return nothing
    end

    phi = valNum(a.rotation) * pi / 180.0
    cp, sp = c_cos(phi), c_sin(phi)
    hx, hy = (x1 - x2) / 2.0, (y1 - y2) / 2.0
    x1p = cp * hx + sp * hy
    y1p = -sp * hx + cp * hy

    lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
    if lambda > 1.0                    # radii too small: scale up
        s = sqrt(lambda)
        rx *= s
        ry *= s
    end

    num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
    den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
    coef = (num > 0.0 && den > 0.0) ? sqrt(num / den) : 0.0
    large == sweep && (coef = -coef)

    cxp = coef * rx * y1p / ry
    cyp = -coef * ry * x1p / rx
    cx = cp * cxp - sp * cyp + (x1 + x2) / 2.0
    cy = sp * cxp + cp * cyp + (y1 + y2) / 2.0

    t1 = c_atan2((y1p - cyp) / ry, (x1p - cxp) / rx)
    dt = c_atan2((-y1p - cyp) / ry, (-x1p - cxp) / rx) - t1
    if sweep && dt < 0.0
        dt += 2.0 * pi
    elseif !sweep && dt > 0.0
        dt -= 2.0 * pi
    end

    cairo_save(cr)
    cairo_translate(cr, cx, cy)
    cairo_rotate(cr, phi)
    cairo_scale(cr, rx, ry)
    if sweep
        cairo_arc(cr, 0.0, 0.0, 1.0, t1, t1 + dt)
    else
        cairo_arc_negative(cr, 0.0, 0.0, 1.0, t1, t1 + dt)
    end
    cairo_restore(cr)
    return nothing
end

# PORT: sdldraw.c path_is_corner
"""
Is the node at index i of the sub-path [s,e) a corner we must round?  That is, does it have a straight edge in and a straight edge
out?  For the first node of a closed sub-path, the edge in is the closing edge.
"""
function path_is_corner(nodes::Vector{path_node}, s::Int, e::Int, i::Int)::Bool
    closed = nodes[s].closed

    i == s && return closed && e - s > 2 && nodes[s + 1].kind == PN_LINE
    nodes[i].kind != PN_LINE && return false
    i + 1 < e && return nodes[i + 1].kind == PN_LINE
    return closed && e - s > 2
end

# PORT: sdldraw.c path_emit_subpath
"The sub-path of the nodes s to e-1."
function path_emit_subpath(
    cr::Ptr{cairo_t}, nodes::Vector{path_node}, s::Int, e::Int, radius::Float64
)::Nothing
    closed = nodes[s].closed
    first = nothing
    if radius > 0.0 && path_is_corner(nodes, s, e, s)
        first = path_round_corner(
            nodes[e - 1].x, nodes[e - 1].y, nodes[s].x, nodes[s].y, nodes[s + 1].x,
            nodes[s + 1].y, radius
        )
    end

    if first !== nothing
        cairo_move_to(cr, first.t2x, first.t2y)
    else
        cairo_move_to(cr, nodes[s].x, nodes[s].y)
    end

    for i in (s + 1):(e - 1)
        nd = nodes[i]
        pv = nodes[i - 1]

        if nd.kind == PN_LINE
            nx = i + 1 < e ? nodes[i + 1] : nodes[s]
            c = nothing

            if radius > 0.0 && path_is_corner(nodes, s, e, i)
                c = path_round_corner(pv.x, pv.y, nd.x, nd.y, nx.x, nx.y, radius)
            end
            if c !== nothing
                path_emit_corner(cr, c)
            else
                cairo_line_to(cr, nd.x, nd.y)
            end
        elseif nd.kind == PN_CURVE
            cp = CurvePoint(nd.point)
            dx = nd.x - valNum(cp.x)   # the offset
            dy = nd.y - valNum(cp.y)
            c1x = valNum(cp.control1.x) + dx
            c1y = valNum(cp.control1.y) + dy

            if isNil(cp.control2)      # quadratic: raise to cubic
                cairo_curve_to(
                    cr,
                    pv.x + 2.0 / 3.0 * (c1x - pv.x),
                    pv.y + 2.0 / 3.0 * (c1y - pv.y),
                    nd.x + 2.0 / 3.0 * (c1x - nd.x),
                    nd.y + 2.0 / 3.0 * (c1y - nd.y),
                    nd.x, nd.y
                )
            else
                cairo_curve_to(
                    cr, c1x, c1y, valNum(cp.control2.x) + dx, valNum(cp.control2.y) + dy,
                    nd.x, nd.y
                )
            end
        elseif nd.kind == PN_ARC
            path_emit_arc(cr, pv.x, pv.y, nd.point, nd.x, nd.y)
        else
            @pceassert false
        end
    end

    if closed
        first !== nothing && path_emit_corner(cr, first)
        cairo_close_path(cr)
    end
    return nothing
end

# PORT: sdldraw.c path_emit
"Add the path described by `points` to `cr`, shifted by dx,dy."
@pce function path_emit(
    cr::Ptr{cairo_t}, points::Chain, dx::Float64, dy::Float64, radius::Float64, closed::Bool
)::Nothing
    valInt(points.size) == 0 && return nothing

    nodes = path_nodes(points, closed, dx, dy)
    n = length(nodes)

    s = 1
    while s <= n
        e = s + 1

        while e <= n && nodes[e].kind != PN_MOVE
            e += 1
        end
        path_emit_subpath(cr, nodes, s, e, radius)
        s = e
    end
    return nothing
end

# PORT: sdldraw.c path_set_fill_rule
@pce function path_set_fill_rule(cr::Ptr{cairo_t}, fill_rule::Name)::Nothing
    cairo_set_fill_rule(
        cr, fill_rule == NAME_evenOdd ? CAIRO_FILL_RULE_EVEN_ODD : CAIRO_FILL_RULE_WINDING
    )
    return nothing
end

# PORT: sdldraw.c r_path
"""
Draw a path defined by a chain of points, shifted by ox,oy.  The class of each point determines how the path gets there.  `radius` is
that of rounded corners, `closed` says whether the (sub-)paths are closed, `fill_rule` is `winding` or `even_odd`.
"""
@pce function r_path(
    points::Chain, ox::Float64, oy::Float64, radius::Float64, closed::Bool, fill::PceAny,
    fill_rule::Name
)::Nothing
    context = S_sdldraw.context
    cairo_new_path(CR())
    path_emit(CR(), points, X(ox), Y(oy), radius, closed)

    if notNil(fill)
        r_fillpattern(fill, NAME_foreground)
        pce_cairo_set_source_fill(CR(), context.fill)
        path_set_fill_rule(CR(), fill_rule)
        cairo_fill_preserve(CR())
        cairo_set_fill_rule(CR(), CAIRO_FILL_RULE_WINDING)
    end

    if context.pen != 0
        pce_cairo_set_stroke_source(CR())
        cairo_set_line_width(CR(), context.pen)
        cairo_stroke(CR())
    else
        cairo_new_path(CR())
    end
    return nothing
end

# PORT: sdldraw.c r_clip_path
"Clip subsequent drawing to the area the path encloses.  Undo using d_clip_done()."
@pce function r_clip_path(
    points::Chain, ox::Float64, oy::Float64, radius::Float64, closed::Bool, fill_rule::Name
)::Nothing
    cairo_save(CR())
    S_sdldraw.context.clip_depth += 1
    cairo_new_path(CR())
    path_emit(CR(), points, X(ox), Y(oy), radius, closed)
    path_set_fill_rule(CR(), fill_rule)
    cairo_clip(CR())
    cairo_set_fill_rule(CR(), CAIRO_FILL_RULE_WINDING)
    return nothing
end

# PORT: sdldraw.c scratch_context
"A context for computing path geometry.  It is never drawn on and has an identity transformation."
function scratch_context()::Ptr{cairo_t}
    if S_sdldraw.scratch == C_NULL
        surf = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, 64, 64)

        S_sdldraw.scratch = cairo_create(surf)
        cairo_surface_destroy(surf)    # the context holds a reference
    end

    return S_sdldraw.scratch
end

# PORT: sdldraw.c path_geometry_context
@pce function path_geometry_context(
    points::Chain, radius::Float64, closed::Bool
)::Ptr{cairo_t}
    cr = scratch_context()

    cairo_new_path(cr)
    path_emit(cr, points, 0.0, 0.0, radius, closed)

    return cr
end

# PORT: sdldraw.c union_extents
"Grow the area `ext` (x1, y1, x2, y2; empty if x2 < x1) by another one."
function union_extents(
    ext::Vector{Float64}, x1::Float64, y1::Float64, x2::Float64, y2::Float64
)::Nothing
    if x2 > x1 || y2 > y1
        if ext[3] < ext[1]             # empty
            ext[1] = x1
            ext[2] = y1
            ext[3] = x2
            ext[4] = y2
        else
            x1 < ext[1] && (ext[1] = x1)
            y1 < ext[2] && (ext[2] = y1)
            x2 > ext[3] && (ext[3] = x2)
            y2 > ext[4] && (ext[4] = y2)
        end
    end
    return nothing
end

# PORT: sdldraw.c r_path_extents
"""
Compute the area covered by drawing the path with the given pen and texture, including what a fill covers.  The coordinates are
those of the points.  Answers false if the path covers nothing.
"""
@pce function r_path_extents(
    points::Chain, radius::Float64, closed::Bool, pen::Float64, texture::PceAny,
    x1::Ref{Float64}, y1::Ref{Float64}, x2::Ref{Float64}, y2::Ref{Float64}
)::Bool
    cr = path_geometry_context(points, radius, closed)
    ext = [0.0, 0.0, -1.0, -1.0]
    ex1, ey1, ex2, ey2 = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

    cairo_fill_extents(cr, ex1, ey1, ex2, ey2)
    union_extents(ext, ex1[], ey1[], ex2[], ey2[])
    if pen > 0.0
        cairo_set_line_width(cr, pen)
        cairo_set_texture(cr, texture)                    # caps and joins
        cairo_stroke_extents(cr, ex1, ey1, ex2, ey2)
        cairo_set_texture(cr, NAME_none)
        union_extents(ext, ex1[], ey1[], ex2[], ey2[])
    end
    cairo_new_path(cr)

    ext[3] < ext[1] && return false

    x1[] = ext[1]
    y1[] = ext[2]
    x2[] = ext[3]
    y2[] = ext[4]
    return true
end

# PORT: sdldraw.c r_path_hit
"""
Test whether (x,y) hits the path.  It hits if it is inside the filled area and `area` is true, or if it is within `tolerance` of
the line.
"""
@pce function r_path_hit(
    points::Chain, radius::Float64, closed::Bool, fill_rule::Name,
    area::Bool, tolerance::Float64, x::Float64, y::Float64
)::Bool
    cr = path_geometry_context(points, radius, closed)
    rc = false

    if area
        path_set_fill_rule(cr, fill_rule)
        rc = cairo_in_fill(cr, x, y) != 0
        cairo_set_fill_rule(cr, CAIRO_FILL_RULE_WINDING)
    end
    if !rc && tolerance > 0.0
        cairo_set_line_width(cr, tolerance * 2.0)
        cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
        cairo_set_line_join(cr, CAIRO_LINE_JOIN_ROUND)
        rc = cairo_in_stroke(cr, x, y) != 0
        cairo_set_line_cap(cr, CAIRO_LINE_CAP_BUTT)
        cairo_set_line_join(cr, CAIRO_LINE_JOIN_MITER)
    end
    cairo_new_path(cr)

    return rc
end

# PORT: sdldraw.c distance_segment_point
function distance_segment_point(
    x1::Float64, y1::Float64, x2::Float64, y2::Float64, px::Float64, py::Float64
)::Float64
    dx, dy = x2 - x1, y2 - y1
    l2 = dx * dx + dy * dy
    t = 0.0

    if l2 > 0.0
        t = ((px - x1) * dx + (py - y1) * dy) / l2
        t < 0.0 && (t = 0.0)
        t > 1.0 && (t = 1.0)
    end
    return c_hypot(px - (x1 + t * dx), py - (y1 + t * dy))
end

# PORT: sdldraw.c r_path_distance
"Distance from (x,y) to the line of the path, or -1 if the path is empty."
@pce function r_path_distance(
    points::Chain, radius::Float64, closed::Bool, x::Float64, y::Float64
)::Float64
    cr = path_geometry_context(points, radius, closed)
    path = cairo_copy_path_flat(cr)
    p = unsafe_load(path)
    best = -1.0
    cx, cy, sx, sy = 0.0, 0.0, 0.0, 0.0

    i = 0
    while i < p.num_data
        d = unsafe_load(p.data, i + 1)
        type = path_data_type(d)
        if type == CAIRO_PATH_MOVE_TO
            pt = unsafe_load(p.data, i + 2)
            sx = cx = pt.x
            sy = cy = pt.y
            nx, ny = cx, cy            # a lonely point has a distance
        elseif type == CAIRO_PATH_LINE_TO
            pt = unsafe_load(p.data, i + 2)
            nx, ny = pt.x, pt.y
        elseif type == CAIRO_PATH_CLOSE_PATH
            nx, ny = sx, sy
        else                           # no curves in a flat path
            i += path_data_length(d)
            continue
        end
        i += path_data_length(d)

        dist = distance_segment_point(cx, cy, nx, ny, x, y)
        (best < 0.0 || dist < best) && (best = dist)
        cx, cy = nx, ny
    end

    cairo_path_destroy(path)
    cairo_new_path(cr)

    return best
end

# PORT: sdldraw.c r_path_end
"""
Find the tip and reference point for an arrow at the start (first is true) or end of the path.  The reference point is the nearest
point on the flattened path that differs from the tip, so that the arrow follows the tangent of a curve.
"""
@pce function r_path_end(
    points::Chain, radius::Float64, closed::Bool, first::Bool,
    tx::Ref{Float64}, ty::Ref{Float64}, rx::Ref{Float64}, ry::Ref{Float64}
)::Bool
    cr = path_geometry_context(points, radius, closed)
    path = cairo_copy_path_flat(cr)
    p = unsafe_load(path)
    npts = 0
    px, py = [0.0, 0.0], [0.0, 0.0]    # first two or last two
    rc = false

    after_close = false

    i = 0
    while i < p.num_data
        d = unsafe_load(p.data, i + 1)
        at = i + 2                     # C's d[1]
        i += path_data_length(d)
        type = path_data_type(d)

        if type == CAIRO_PATH_CLOSE_PATH
            after_close = true
            continue
        elseif type == CAIRO_PATH_MOVE_TO
            if after_close             # cairo moves back to the start
                after_close = false
                continue
            end
            first && npts == 2 && break                   # C: goto out
            npts = 0                   # new sub-path
        elseif type == CAIRO_PATH_LINE_TO
            after_close = false
        else                           # no curves in a flat path
            continue
        end

        pt = unsafe_load(p.data, at)
        x, y = pt.x, pt.y

        npts > 0 && x == px[npts] && y == py[npts] && continue   # no progress
        if npts == 2
            first && break
            px[1] = px[2]
            py[1] = py[2]
            npts = 1
        end
        npts += 1
        px[npts] = x
        py[npts] = y
    end

    if npts == 2
        tip, ref = first ? (1, 2) : (2, 1)
        tx[] = px[tip]
        ty[] = py[tip]
        rx[] = px[ref]
        ry[] = py[ref]
        rc = true
    end

    cairo_path_destroy(path)
    cairo_new_path(cr)

    return rc
end

# ── images, filling, pixels ─────────────────────────────────────────────────────────────────────────────

# PORT: sdldraw.c recolor_bw_surface
"A copy of a bitmap where black has the colour `foreground` and the rest `background`; NULL if there is no surface for it."
@pce function recolor_bw_surface(
    input::Ptr{cairo_surface_t}, foreground::Colour, background::Colour, dbg::Bool
)::Ptr{cairo_surface_t}
    ws_named_colour(foreground)
    ws_named_colour(background)
    fg = valInt(foreground.rgba) % UInt32
    bg = valInt(background.rgba) % UInt32
    bg_r = Int(ColorRValue(bg))
    bg_g = Int(ColorGValue(bg))
    bg_b = Int(ColorBValue(bg))

    width = Int(cairo_image_surface_get_width(input))
    height = Int(cairo_image_surface_get_height(input))

    output = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, width, height)
    cairo_surface_status(output) != CAIRO_STATUS_SUCCESS &&
        return Ptr{cairo_surface_t}(C_NULL)

    in_data = Ptr{UInt32}(cairo_image_surface_get_data(input))
    out_data = Ptr{UInt32}(cairo_image_surface_get_data(output))
    stride = div(Int(cairo_image_surface_get_stride(input)), 4)

    for y in 0:(height - 1)
        dbg && Cprintf("\ny=%d", y)
        for x in 0:(width - 1)
            px = unsafe_load(in_data, y * stride + x + 1)
            a = Int((px >> 24) & 0xFF)
            r = (px >> 16) & 0xFF
            g = (px >> 8) & 0xFF
            b = px & 0xFF

            if a == 0
                out_px = UInt32(0)
            elseif r < 128 && g < 128 && b < 128
                out_px = (fg & 0x00FFFFFF) | 0xff000000
            else                       # pre-multiply alpha
                out_px = RGBA(div(bg_r * a, 255), div(bg_g * a, 255), div(bg_b * a, 255), a)
            end

            dbg && Cprintf(" 0x%08x->0x%08x", px, out_px)

            unsafe_store!(out_data, out_px, y * stride + x + 1)
        end
    end
    dbg && Cprintf("\n")

    cairo_surface_mark_dirty(output)
    return output
end

# PORT: sdldraw.c r_image
"Draw an image at x,y, scaled to w,h.  A bitmap is drawn in the current colours.  Upstream does not use the source x and y."
@pce function r_image(
    image::Image, sx::Int, sy::Int, x::Int, y::Int, w::Int, h::Int
)::Nothing
    context = S_sdldraw.context
    surface = pceImage2CairoSurface(image)
    free_surface = false

    surface == C_NULL && return nothing

    if image.kind == NAME_bitmap &&
        (context.colour != GD.BLACK_COLOUR || context.background != GD.WHITE_COLOUR)
        dbg = false
        @DEBUG NAME_bitmap (dbg = true)
        dbg && Cprintf("%s: re-colouring\n", pp(image))
        copy = recolor_bw_surface(surface, context.colour, context.background, dbg)
        if copy != C_NULL
            surface = copy
            free_surface = true
        end
    end

    x, y = Translate(x, y)
    x, y, w, h = NormaliseArea(x, y, w, h)
    (w == 0 || h == 0) && return nothing

    @DEBUG NAME_draw Cprintf(
        "r_image(%s, %d, %d -> %d, %d, %d, %d)\n", pp(image), sx, sy, x, y, w, h
    )

    width = cairo_image_surface_get_width(surface)
    height = cairo_image_surface_get_height(surface)
    if w == width && h == height
        cairo_new_path(CR())
        cairo_set_source_surface(CR(), surface, x, y)
        cairo_paint(CR())
    else
        cairo_save(CR())
        cairo_translate(CR(), x, y)
        cairo_scale(CR(), Float32(w) / Float32(width), Float32(h) / Float32(height))
        cairo_set_source_surface(CR(), surface, 0, 0)
        cairo_paint(CR())
        cairo_restore(CR())
    end

    free_surface && cairo_surface_destroy(surface)
    return nothing
end

# PORT: sdldraw.c r_set_fill_fgbg
@pce function r_set_fill_fgbg(fill::PceAny, which::Name)::Bool
    context = S_sdldraw.context
    r_fillpattern(fill, which)
    @DEBUG NAME_draw Cprintf("fill with %s->%s\n", pp(fill), pp(context.fill))
    if is_paint(context.fill)
        pce_cairo_set_source_fill(CR(), context.fill)
        return true
    elseif isNil(context.fill)
        cairo_set_source_rgba(CR(), 0, 0, 0, 0)
        return true
    end

    return false
end

# PORT: sdldraw.c r_fill_fgbg
@pce function r_fill_fgbg(
    x::Float64, y::Float64, w::Float64, h::Float64, fill::PceAny, which::Name
)::Nothing
    context = S_sdldraw.context
    x, y, w, h = NormaliseArea(x, y, w, h)
    if w > 0 && h > 0
        x, y = Translate(x, y)
        cairo_new_path(CR())
        cairo_rectangle(CR(), x, y, w, h)                 # before the source: see
        if r_set_fill_fgbg(fill, which)                   # gradient_to_bounding_box()
            transparent = isNil(context.fill)
            saved_op = CAIRO_OPERATOR_OVER

            if transparent
                saved_op = cairo_get_operator(CR())
                cairo_set_operator(CR(), CAIRO_OPERATOR_SOURCE)
            end
            cairo_fill(CR())
            transparent && cairo_set_operator(CR(), saved_op)
        else
            cairo_new_path(CR())
            Cprintf("stub: r_fill(%s)\n", pp(context.fill))
        end
    end
    return nothing
end

# PORT: sdldraw.c r_clear
"Clear a rectangular area to the background."
@pce function r_clear(x::Int, y::Int, w::Int, h::Int)::Nothing
    return r_fill_fgbg(
        Float64(x), Float64(y), Float64(w), Float64(h), NAME_background, NAME_background
    )
end

# PORT: sdldraw.c r_fill
"Fill a rectangular area with a pattern or colour; DEFAULT is the current colour."
@pce function r_fill(x::Float64, y::Float64, w::Float64, h::Float64, fill::PceAny)::Nothing
    return r_fill_fgbg(x, y, w, h, fill, NAME_foreground)
end

# PORT: sdldraw.c r_fill_polygon
"Fill the polygon through the first `n` points of `pts`."
@pce function r_fill_polygon(pts::AbstractVector{fpoint}, n::Int)::Nothing
    n <= 0 && return nothing

    cairo_new_path(CR())
    x, y = Translate(pts[1].x, pts[1].y)
    cairo_move_to(CR(), x, y)
    for i in 2:n
        x, y = Translate(pts[i].x, pts[i].y)
        cairo_line_to(CR(), x, y)
    end
    cairo_close_path(CR())
    pce_cairo_set_source_fill(CR(), S_sdldraw.context.fill)
    cairo_fill(CR())
    return nothing
end

# PORT: sdldraw.c r_fill_triangle
"Fill a triangle defined by three points."
@pce function r_fill_triangle(
    x1::Float64, y1::Float64, x2::Float64, y2::Float64, x3::Float64, y3::Float64
)::Nothing
    pts = [fpoint(x1, y1), fpoint(x2, y2), fpoint(x3, y3)]

    return r_fill_polygon(pts, 3)
end

# PORT: sdldraw.c target_pixel
"The address of a pixel of the target, NULL outside it."
@pce function target_pixel(x::Int, y::Int)::Ptr{UInt32}
    target = S_sdldraw.context.target
    width = cairo_image_surface_get_width(target)
    height = cairo_image_surface_get_height(target)
    stride = Int(cairo_image_surface_get_stride(target))
    data = cairo_image_surface_get_data(target)

    @pceassert cairo_image_surface_get_format(target) == CAIRO_FORMAT_ARGB32

    x >= 0 && x < width && y >= 0 && y < height &&
        return Ptr{UInt32}(data + y * stride + x * 4)

    return Ptr{UInt32}(C_NULL)
end

# PORT: sdldraw.c r_pixel
"Set a pixel to a colour or, for a bitmap, a boolean; false outside the target."
@pce function r_pixel(x::Int, y::Int, val::PceAny)::Bool
    p = target_pixel(x, y)

    if p != C_NULL
        if instanceOfObject(val, GD.ClassColour)
            c = Colour(val)
            ws_named_colour(c)
            rgba = premultiply_pixel(valInt(c.rgba) % UInt32)
        else
            rgba = isOn(val) ? 0xff000000 : 0xffffffff
        end

        if unsafe_load(p) != rgba
            unsafe_store!(p, rgba)
            cairo_surface_mark_dirty(S_sdldraw.context.target)
        end
        return true
    else
        return false
    end
end

# PORT: sdldraw.c d_modify
"Upstream's body is empty."
d_modify()::Nothing = nothing

# PORT: sdldraw.c r_get_pixel
"The colour of a pixel, 0 outside the target."
@pce function r_get_pixel(x::Int, y::Int)::COLORRGBA
    p = target_pixel(x, y)

    if p != C_NULL
        pixel = unpremultiply_pixel(unsafe_load(p))
        b = pixel & 0xff
        g = (pixel >> 8) & 0xff
        r = (pixel >> 16) & 0xff
        a = pixel >> 24

        return RGBA(r, g, b, a)
    else
        return UInt32(0)
    end
end

# PORT: sdldraw.c s_has_char
"Does a font have a character?"
@pce function s_has_char(f::FontObj, c::UInt32)::Bool
    c > 0x10ffff && return false
    wsf = ws_get_font(f)

    return wsf !== nothing && wsf.font != C_NULL && pango_font_has_char(wsf.font, c) != 0
end

# ── text ────────────────────────────────────────────────────────────────────────────────────────────────

"Set the text of a layout.  C passes pointer and length; the conversion of a String to Cstring would refuse a NUL character."
function layout_text(layout::Ptr{PangoLayout}, u::String, len::Int)::Nothing
    GC.@preserve u pango_layout_set_text(layout, Cstring(pointer(u)), len)
    return nothing
end
"C's initialised `string`: a read-only text of the first `l` characters of `s`."
function run_string(s::AbstractVector, l::Int, iswide::Bool)::PceString
    str = PceString()
    str.s_size = l
    str.s_iswide = iswide
    str.s_readonly = true
    str_settext(str, s)
    return str
end
"The characters from `from` up to `to` of `s`, which must have them: C moves the pointer of a copy of the `string`."
function part_string(s::PceString, from::Int, to::Int)::PceString
    s2 = assignString(PceString(), s)
    s2.offset += from
    s2.s_size = to - from
    return s2
end

# PORT: sdldraw.c s_default_char
s_default_char(font)::Int = Int('x')

# PORT: sdldraw.c s_ascent
"The ascent (height above baseline) of a font."
@pce function s_ascent(font::FontObj)::Float64
    ws_get_font(font)
    return isNum(font.ascent) ? valNum(font.ascent) : 0.0
end

# PORT: sdldraw.c s_descent
"The descent (depth below baseline) of a font."
@pce function s_descent(font::FontObj)::Float64
    ws_get_font(font)
    return isNum(font.descent) ? valNum(font.descent) : 0.0
end

# PORT: sdldraw.c s_height
"The line height for the font.  Note that older version sum the ascent and descent."
@pce function s_height(font::FontObj)::Float64
    return s_ascent(font) + s_descent(font)
end

# PORT: sdldraw.c ws_font_context
function ws_font_context()::Ptr{cairo_t}
    context = S_sdldraw.context
    if context.cr != C_NULL
        @pceassert context.open != 0
        return context.cr
    end

    d = CurrentDisplay(NIL)
    if d !== nothing
        wsd = d.ws_ref::Union{Nothing, WsDisplay}

        wsd !== nothing && wsd.hidden_cairo != C_NULL && return wsd.hidden_cairo
    end

    # No display, or none opened: measure on a scratch surface of our own.  Text metrics come from Pango rather than from the
    # window system, so they are as good as the ones a display would have given, and drawing on an image works headless (see
    # d_image()).
    return scratch_context()
end

# PORT: sdldraw.c s_extents_utf8
@pce function s_extents_utf8(
    u::String, ulen::Int, font::FontObj,
    ink::Union{Nothing, Ref{PangoRectangle}}, logical::Union{Nothing, Ref{PangoRectangle}}
)::Nothing
    cr = ws_font_context()
    cairo_save(cr)
    layout = pce_cairo_text_layout(cr, font, u, ulen)
    pango_layout_get_extents(
        layout, ink === nothing ? C_NULL : ink, logical === nothing ? C_NULL : logical
    )
    cairo_restore(cr)
    return nothing
end

# PORT: sdldraw.c s_extents
@pce function s_extents(
    s::PceString, from::Int, to::Int, font::FontObj,
    ink::Union{Nothing, Ref{PangoRectangle}}, logical::Union{Nothing, Ref{PangoRectangle}}
)::Nothing
    from > s.s_size && (from = s.s_size)
    to > s.s_size && (to = s.s_size)
    if to <= from
        ink !== nothing && (ink[] = PangoRectangle(0, 0, 0, 0))
        logical !== nothing && (logical[] = PangoRectangle(0, 0, 0, 0))
        return nothing
    end

    ulen = Ref(0)
    u = stringToUTF8(part_string(s, from, to), ulen)
    s_extents_utf8(u, ulen[], font, ink, logical)
    return nothing
end

# PORT: sdldraw.c str_width
"The width of the characters from `from` up to `to` in a font."
@pce function str_width(s::PceString, from::Int, to::Int, font::FontObj)::Float64
    if to > from
        logical = Ref(PangoRectangle(0, 0, 0, 0))

        s_extents(s, from, to, font, nothing, logical)
        return logical[].width / Float64(PANGO_SCALE)
    else
        return 0.0
    end
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: sdldraw.c ELLIPSIS
const ELLIPSIS = UInt32(0x2026)        # …

# SYNC: 11.1.0 xpce f3f062c63
# PORT: sdldraw.c str_ellipsized
"""
Put in `buf` the text of `s` with `n` of its characters kept and an ellipsis where the others were: after them (`end`), before them
(`start`) or between the first and the second half (`middle`). Spaces next to the ellipsis are dropped.
"""
@pce function str_ellipsized(s::PceString, n::Int, where_::Name, buf::PceString)::Nothing
    len = s.s_size
    # characters kept at either end
    if where_ == NAME_start
        head = 0
        tail = n
    elseif where_ == NAME_middle
        head = div(n + 1, 2)
        tail = div(n, 2)
    else
        head = n
        tail = 0
    end

    while head > 0 && str_fetch(s, head - 1) == UInt32(' ')
        head -= 1
    end
    while tail > 0 && str_fetch(s, len - tail) == UInt32(' ')
        tail -= 1
    end

    buf.s_size = 0
    str_ncpy(buf, 0, s, 0, head)
    str_store(buf, head, ELLIPSIS)
    str_ncpy(buf, head + 1, s, len - tail, tail)
    buf.s_size = head + 1 + tail
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: sdldraw.c str_ellipsize
"""
Shorten `s` to fit in `width` pixels by replacing characters by an ellipsis (…) at the `start`, `middle` or `end`.

`buf` receives the result. It must be wide and have room for s->s_size+1 characters. Returns false if `s` fits as it is, leaving
`buf` alone.
"""
@pce function str_ellipsize(
    s::PceString, f::FontObj, width::Float64, where_::Name, buf::PceString
)::Bool
    str_width(s, 0, s.s_size, f) <= width && return false

    lo, hi = 0, s.s_size               # keeping lo fits, hi does not

    while hi - lo > 1
        n = div(lo + hi, 2)

        str_ellipsized(s, n, where_, buf)
        if str_width(buf, 0, buf.s_size, f) <= width
            lo = n
        else
            hi = n
        end
    end
    str_ellipsized(s, lo, where_, buf)

    return true
end

# PORT: sdldraw.c str_advance
"The advance width (cursor movement) of the characters from `from` up to `to` in a font."
@pce function str_advance(s::PceString, from::Int, to::Int, font::FontObj)::Float64
    if to > from
        logical = Ref(PangoRectangle(0, 0, 0, 0))

        s_extents(s, from, to, font, nothing, logical)
        return P2D(logical[].width)
    else
        return 0.0
    end
end

# PORT: sdldraw.c str_advance_utf8
@pce function str_advance_utf8(u::String, ulen::Int, font::FontObj)::Float64
    if ulen > 0
        logical = Ref(PangoRectangle(0, 0, 0, 0))

        s_extents_utf8(u, ulen, font, nothing, logical)
        return P2D(logical[].width)
    end

    return 0.0
end

# PORT: sdldraw.c str_advance_W
"""
Advance width of a charW buffer, measured as a Pango run.  Unlike summing c_width() per character, this asks Pango to measure the
complete sequence, so font-fallback substitution and any GPOS kerning adjustments are included.  Used by paint_line to size the
highlight fill rectangle correctly.
"""
@pce function str_advance_W(s::AbstractVector{charW}, l::Int, font::FontObj)::Float64
    l <= 0 && return 0.0
    return str_advance(run_string(s, l, true), 0, l, font)
end

# PORT: sdldraw.c str_x_to_index
"""
Map an x pixel offset to a character index within s[from..to).  Uses the same Pango layout that renders the text, so font-fallback
substitution and GPOS kerning are accounted for.  Summing c_width() per character (as a hand-written hit-test would) drifts from
the real glyph positions for proportional fonts with fallback glyphs.  The returned value is an absolute index into `s` in the
range [from, to].  When `round` is true the result is the nearest caret position (a point past the middle of a glyph maps to the
next one, as for click-to-position-caret).  When false it is the index of the glyph the point is inside (hit-test, e.g. picking a
symbol).
"""
@pce function str_x_to_index(
    s::PceString, from::Int, to::Int, font::FontObj, x::Int, round::Int
)::Int
    from > s.s_size && (from = s.s_size)
    to > s.s_size && (to = s.s_size)
    to <= from && return from

    ulen = Ref(0)
    u = stringToUTF8(part_string(s, from, to), ulen)

    cr = ws_font_context()
    cairo_save(cr)
    layout = pce_cairo_text_layout(cr, font, u, ulen[])

    x < 0 && (x = 0)
    byte_index, trailing = Ref(Cint(0)), Ref(Cint(0))
    pango_layout_xy_to_index(layout, x * PANGO_SCALE, 0, byte_index, trailing)
    cairo_restore(cr)

    return GC.@preserve u begin
        start = pointer(u)
        p = start + byte_index[]
        if round != 0
            while trailing[] > 0 && p < start + ulen[]
                trailing[] -= Cint(1)
                p = g_utf8_next_char(p)
            end
        end

        from + Int(g_utf8_pointer_to_offset(Cstring(start), Cstring(p)))
    end
end

# PORT: sdldraw.c c_width
"The width of a character in a font."
@pce function c_width(c::uchar_t, font::FontObj)::Float64
    cw = Ref(0.0f0)

    if s_cwidth(c, font, cw)
        return Float64(cw[])
    else
        s = zeros(UInt8, 10)
        o = utf8_put_char(s, 1, c)
        w = str_advance_utf8(String(s[1:(o - 1)]), o - 1, font)
        s_setcwidth(c, font, Float32(w))
        return w
    end
end

# PORT: sdldraw.c s_print_utf8_scaled
"""
Render `len` bytes of UTF-8 text with its left edge at x and its baseline at y, condensed horizontally to `xscale` of its natural
advance.  A caller laying text out on a grid of its own -- the terminal -- has a width the run must not exceed, and a font is free
to disagree: a glyph taken from a fallback face is regularly half again as wide as the cell it has to sit in.  Squeezing it is the
graceful way out.  It keeps the whole glyph, unlike clipping, and at the ratios this is called with (mostly 1.1-1.2, occasionally
2) it reads as a slightly narrow symbol rather than a broken one.  `xscale` >= 1 draws unscaled: nothing needs squeezing, and the
transform would only cost a save/restore.
"""
@pce function s_print_utf8_scaled(
    u::String, len::Int, x::Int, y::Int, font::FontObj, xscale::Float64
)::Nothing
    context = S_sdldraw.context
    @DEBUG NAME_draw Cprintf(
        "s_print_utf8(\"%s\", %d, %d, %d, %s) (color: %s, xscale: %.2f)\n",
        len < ncodeunits(u) ? String(codeunits(u)[1:min(len, 99)]) : u,
        len, x, y, pp(font), pp(context.colour), xscale
    )

    x, y = Translate(x, y)
    cairo_new_path(CR())
    # The layout holds this text only, so pango_layout_get_baseline() is that of this text: one with an emoji, whose glyph font has
    # another baseline than the roman font, does not move the next.
    layout = pce_cairo_text_layout(CR(), font, u, len)
    pce_cairo_set_source_color(CR(), context.colour)
    ty = y - P2D(pango_layout_get_baseline(layout))

    if xscale < 1.0
        cairo_save(CR())
        cairo_translate(CR(), x, ty)
        cairo_scale(CR(), xscale, 1.0)
        # Shape for the matrix we draw under, in a context of its own: putting the squeezed matrix into the context the cached
        # layouts share would make all of them shape their text again.
        squeezed = pango_cairo_create_layout(CR())
        pango_layout_set_font_description(
            squeezed, pango_layout_get_font_description(layout)
        )
        layout_text(squeezed, u, len)
        cairo_move_to(CR(), 0.0, 0.0)
        pango_cairo_show_layout(CR(), squeezed)
        g_object_unref(squeezed)
        cairo_restore(CR())
    else
        cairo_move_to(CR(), x, ty)
        pango_cairo_show_layout(CR(), layout)
    end
    return nothing
end

# ── PANGO MARKUP ────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdldraw.c markup_colour_attributes
"Attributes of <span> whose value is a colour."
const markup_colour_attributes = (
    "foreground", "fgcolor", "color",
    "background", "bgcolor",
    "underline_color", "strikethrough_color", "overline_color"
)

# PORT: sdldraw.c is_markup_colour_attribute
is_markup_colour_attribute(name::String)::Bool = name in markup_colour_attributes

# PORT: sdldraw.c markup_colour_value
"""
If Pango does not know the colour `name`, but xpce does, its value as #rrggbb[aa], else nothing.  This is the case for theme
colours such as `ui_link` and for xpce's names that use an underscore, such as `pale_turquoise`.
"""
function markup_colour_value(name::String)::Union{Nothing, String}
    pc = Ref(PangoColor(0, 0, 0))

    pango_color_parse(pc, name) != 0 && return nothing

    n = CtoName(name)
    c = getExistingColour(n)

    if c === nothing
        getNamedRGB(n) === nothing && return nothing
        c = newObject(GD.ClassColour, n)
        c === nothing && return nothing
    end

    sc = pceColour2SDL_Color(c)
    hex =
        "#" * string(sc.r; base=16, pad=2) * string(sc.g; base=16, pad=2) *
        string(sc.b; base=16, pad=2)
    return sc.a != 255 ? hex * string(sc.a; base=16, pad=2) : hex
end

# PORT: sdldraw.c is_markup_family_attribute
"Attributes of <span> whose value is a font family."
is_markup_family_attribute(name::String)::Bool = name == "font_family" || name == "face"

# PORT: sdldraw.c markup_family_value
"The Pango family for the xpce family `name`, e.g., `mono`; nothing if it is the same."
function markup_family_value(name::String)::Union{Nothing, String}
    n = CtoName(name)
    pf = pangoFamilyFont(n)

    return pf == n ? nothing : nameToUTF8(pf)
end

"What markup_resolve() has written and the start of the text not yet copied.  C has a GString, NULL while nothing is replaced."
mutable struct markup_output
    out::Union{Nothing, IOBuffer}
    copied::Int
end

# PORT: sdldraw.c markup_replace
"Replace the text `s` from `from` up to `to` by `text`."
function markup_replace(
    o::markup_output, s::Vector{UInt8}, from::Int, to::Int, text::String
)::Nothing
    o.out === nothing && (o.out = IOBuffer())
    write(o.out, @view s[o.copied:(from - 1)])
    write(o.out, text)
    o.copied = to
    return nothing
end

# PORT: sdldraw.c markup_resolve
"""
Pango only knows the X11 colour names and the #rgb notations.  Replace the value of a colour attribute that names an xpce colour by
its #rrggbb value.  This allows for theme colours, e.g., <span foreground='ui_link'>.  Likewise, the value of a font family
attribute is mapped through xpce's font families and <tt> uses the family `mono`, i.e., the font of fixed-width text in xpce, on
the theme colour `ui_code_background`.  The values are resolved whenever we make a layout, so a change of theme only requires a
redraw.  Returns nothing if nothing was replaced.
"""
function markup_resolve(text::String)::Union{Nothing, String}
    s = cstr(text)                     # ends in 0, as C's
    o = markup_output(nothing, 1)
    p = 1
    chr(p, q) = findnext(==(q), s, p)  # C: strchr(p, q)
    lit(p, l) =
        p + ncodeunits(l) - 1 <= length(s) &&
        view(s, p:(p + ncodeunits(l) - 1)) == codeunits(l)
    isalpha(c) = @ccall(isalpha(c::Cint)::Cint) != 0
    isalnum(c) = @ccall(isalnum(c::Cint)::Cint) != 0
    isspace(c) = @ccall(isspace(c::Cint)::Cint) != 0
    dquote, squote, under, dash = UInt8('"'), UInt8('\''), UInt8('_'), UInt8('-')

    while (lt = chr(p, UInt8('<'))) !== nothing
        tag = lt
        p = lt + 1

        if lit(p, "tt>")
            bg = markup_colour_value("ui_code_background")
            bg === nothing && (bg = "#00000000")
            span =
                "<span font_family=\"" * nameToUTF8(pangoFamilyFont(NAME_mono)) *
                "\" background=\"" * bg * "\">"
            ncodeunits(span) > 199 && (span = String(codeunits(span)[1:199]))   # C: char span[200]
            markup_replace(o, s, tag, p + 3, span)
            p += 3
            continue
        elseif lit(p, "/tt>")
            markup_replace(o, s, tag, p + 4, "</span>")
            p += 4
            continue
        end

        while s[p] != 0 && s[p] != UInt8('>')
            if s[p] == dquote || s[p] == squote           # Value without attribute
                e = chr(p + 1, s[p])
                e === nothing && break
                p = e + 1
            elseif isalpha(s[p]) || s[p] == under
                ns = p

                while isalnum(s[p]) || s[p] == under || s[p] == dash
                    p += 1
                end
                attribute = String(s[ns:(p - 1)])
                while isspace(s[p])
                    p += 1
                end
                s[p] != UInt8('=') && continue
                p += 1
                while isspace(s[p])
                    p += 1
                end
                s[p] != dquote && s[p] != squote && continue

                q = s[p]
                p += 1
                vs = p
                ve = chr(vs, q)
                ve === nothing && break
                p = ve + 1

                ve - vs >= 100 && continue                # C: char name[100]
                name = String(s[vs:(ve - 1)])

                if is_markup_colour_attribute(attribute)
                    hex = markup_colour_value(name)

                    hex !== nothing && markup_replace(o, s, vs, ve, hex)
                elseif is_markup_family_attribute(attribute)
                    family = markup_family_value(name)

                    family !== nothing && markup_replace(o, s, vs, ve, family)
                end
            else
                p += 1
            end
        end
        s[p] == 0 && break
    end

    out = o.out
    out === nothing && return nothing

    write(out, @view s[o.copied:(end - 1)])
    return String(take!(out))
end

# PORT: sdldraw.c markup_utf8
"UTF-8 text of `markup` with the colours and fonts resolved.  As C's copy it ends at a NUL character."
@pce function markup_utf8(markup::CharArray)::String
    s = stringToUTF8(markup.data, nothing)
    copy = String(first(split(s, '\0'; limit=2)))
    resolved = markup_resolve(copy)

    return resolved !== nothing ? resolved : copy
end

# PORT: sdldraw.c ws_parse_markup
"""
Parse Pango markup.  On success, `plain` (if not nothing) is the text without the markup.  On failure, `error` (if not nothing) is
Pango's message.
"""
@pce function ws_parse_markup(
    markup::CharArray, plain::Union{Nothing, Ref{Union{Nothing, StringObj}}},
    error::Union{Nothing, Ref{Union{Nothing, StringObj}}}
)::Bool
    s = markup_utf8(markup)
    text = Ref(Cstring(C_NULL))
    err = Ref(Ptr{GError}(C_NULL))

    if pango_parse_markup(s, -1, 0, C_NULL, text, C_NULL, err) != 0
        plain !== nothing && (plain[] = UTF8ToString(unsafe_string(text[])))
        g_free(convert(Ptr{Cvoid}, text[]))
        return true
    else
        error !== nothing &&
            (error[] = UTF8ToString(unsafe_string(unsafe_load(err[]).message)))
        g_error_free(err[])
        return false
    end
end

# PORT: sdldraw.c markup_run_colour
function markup_run_colour(c::PangoAttrColor, alpha::Union{Nothing, PangoAttrInt})::PceAny
    return newObject(
        GD.ClassColour, DEFAULT,
        toInt(Int(c.color.red >> 8)),
        toInt(Int(c.color.green >> 8)),
        toInt(Int(c.color.blue >> 8)),
        toInt(alpha !== nothing ? Int(alpha.value >> 8) : 255)
    )
end

# PORT: sdldraw.c ws_markup_runs
"""
Parse Pango markup into its text and the runs of characters whose font, colours or underline differ from those of unmarked text in
`font`.  This allows code that draws characters with attributes, such as class text_image, to show markup.  Attributes that cannot
be expressed this way, e.g., strikethrough or rise, are ignored.  `plain` is the text without the markup; the caller must
doneObject() it.  `runs` gets the `count` runs, ordered by position, nothing if there are none.  Answers false if `markup` is not
valid markup.
"""
@pce function ws_markup_runs(
    markup::CharArray, font::FontObj, plain::Ref{Union{Nothing, StringObj}},
    runs::Ref{Union{Nothing, Vector{markup_run}}}, count::Ref{Int}
)::Bool
    wsf = ws_get_font(font)
    s = markup_utf8(markup)
    rattrs = Ref(Ptr{PangoAttrList}(C_NULL))
    rtext = Ref(Cstring(C_NULL))

    (wsf === nothing || pango_parse_markup(s, -1, 0, rattrs, rtext, C_NULL, C_NULL) == 0) &&
        return false

    attrs = rattrs[]
    text = convert(Ptr{UInt8}, rtext[])
    len = ncodeunits(unsafe_string(text))
    r = markup_run[]
    it = pango_attr_list_get_iterator(attrs)

    while true
        rstart, rend = Ref(Cint(0)), Ref(Cint(0))

        pango_attr_iterator_range(it, rstart, rend)
        start, end_ = Int(rstart[]), min(Int(rend[]), len)
        if start < end_
            run = markup_run(0, 0, font, DEFAULT, DEFAULT, DEFAULT)
            desc = pango_font_description_copy(wsf.desc)
            extra = Ref(Ptr{GSList}(C_NULL))
            fg, bg, ul_colour = nothing, nothing, nothing
            fg_alpha, bg_alpha = nothing, nothing
            underline = false

            pango_attr_iterator_get_font(it, desc, C_NULL, extra)
            run.font = ws_font_from_description(font, desc)
            pango_font_description_free(desc)

            e = extra[]
            while e != C_NULL
                cell = unsafe_load(e)
                a = Ptr{PangoAttribute}(cell.data)
                type = unsafe_load(unsafe_load(a).klass).type

                if type == PANGO_ATTR_FOREGROUND
                    fg = unsafe_load(Ptr{PangoAttrColor}(a))
                elseif type == PANGO_ATTR_BACKGROUND
                    bg = unsafe_load(Ptr{PangoAttrColor}(a))
                elseif type == PANGO_ATTR_FOREGROUND_ALPHA
                    fg_alpha = unsafe_load(Ptr{PangoAttrInt}(a))
                elseif type == PANGO_ATTR_BACKGROUND_ALPHA
                    bg_alpha = unsafe_load(Ptr{PangoAttrInt}(a))
                elseif type == PANGO_ATTR_UNDERLINE
                    underline =
                        unsafe_load(Ptr{PangoAttrInt}(a)).value != PANGO_UNDERLINE_NONE
                elseif type == PANGO_ATTR_UNDERLINE_COLOR
                    ul_colour = unsafe_load(Ptr{PangoAttrColor}(a))
                end
                e = cell.next
            end

            fg !== nothing && (run.colour = markup_run_colour(fg, fg_alpha))
            bg !== nothing && (run.background = markup_run_colour(bg, bg_alpha))
            underline && (
                run.underline =
                    ul_colour !== nothing ? markup_run_colour(ul_colour, nothing) : ON
            )

            g_slist_free_full(extra[], cglobal((:pango_attribute_destroy, libpango)))

            if run.font != font || notDefault(run.colour) || notDefault(run.background) ||
                notDefault(run.underline)
                run.start = Int(
                    g_utf8_pointer_to_offset(Cstring(text), Cstring(text + start))
                )
                run.end_ = Int(
                    g_utf8_pointer_to_offset(Cstring(text), Cstring(text + end_))
                )
                push!(r, run)
            end
        end
        pango_attr_iterator_next(it) == 0 && break
    end

    pango_attr_iterator_destroy(it)
    pango_attr_list_unref(attrs)

    plain[] = UTF8ToString(unsafe_string(text))
    g_free(Ptr{Cvoid}(text))
    runs[] = isempty(r) ? nothing : r
    count[] = length(r)

    return true
end

# PORT: sdldraw.c is_foreground_attribute
function is_foreground_attribute(a::Ptr{PangoAttribute}, data::Ptr{Cvoid})::Cint
    type = unsafe_load(unsafe_load(a).klass).type
    return type == PANGO_ATTR_FOREGROUND || type == PANGO_ATTR_FOREGROUND_ALPHA
end

# PORT: sdldraw.c underline_accelerator
"""
Underline the letter `acc` in the text of `layout`, choosing the occurrence as accelerator_index() does: at the start of a word,
else the first upper case one, else the first.
"""
function underline_accelerator(layout::Ptr{PangoLayout}, acc::Int)::Nothing
    text = convert(Ptr{UInt8}, pango_layout_get_text(layout))
    null = Ptr{UInt8}(C_NULL)
    upper, any, word = null, null, null
    prev = Cuint(' ')

    s = text
    while unsafe_load(s) != 0
        c = g_utf8_get_char(Cstring(s))

        if g_unichar_tolower(c) % Cint == acc
            if g_unichar_isspace(prev) != 0
                word = s
                break
            end
            upper == null && g_unichar_isupper(c) != 0 && (upper = s)
            any == null && (any = s)
        end
        prev = c
        s = g_utf8_next_char(s)
    end

    at = if word != null
        word
    elseif upper != null
        upper
    else
        any
    end
    if at != null
        attrs = pango_layout_get_attributes(layout)
        u = pango_attr_underline_new(PANGO_UNDERLINE_SINGLE)

        attrs = attrs != C_NULL ? pango_attr_list_copy(attrs) : pango_attr_list_new()
        unsafe_store!(
            u, PangoAttribute(unsafe_load(u).klass, at - text, g_utf8_next_char(at) - text)
        )
        pango_attr_list_insert(attrs, u)
        pango_layout_set_attributes(layout, attrs)
        pango_attr_list_unref(attrs)
    end
    return nothing
end

# PORT: sdldraw.c markup_layout
"""
Create a layout for `m` for drawing on `cr`.  Markup that is not valid is shown as is.  The caller must g_object_unref() the
layout.
"""
function markup_layout(cr::Ptr{cairo_t}, m::markup_spec)::Ptr{PangoLayout}
    layout = ws_new_layout(m.font)

    layout == C_NULL && return layout

    s = markup_utf8(m.markup)
    if pango_parse_markup(s, -1, 0, C_NULL, C_NULL, C_NULL, C_NULL) != 0
        pango_layout_set_markup(layout, s, -1)
    else
        pango_layout_set_text(layout, s, -1)
    end
    m.accelerator != 0 && underline_accelerator(layout, m.accelerator)

    if m.width > 0.0
        pango_layout_set_width(layout, unsafe_trunc(Cint, m.width * PANGO_SCALE))
        pango_layout_set_wrap(layout, PANGO_WRAP_WORD_CHAR)
    end
    pango_layout_set_alignment(
        layout, if m.alignment == NAME_center
            PANGO_ALIGN_CENTER
        elseif m.alignment == NAME_right
            PANGO_ALIGN_RIGHT
        else
            PANGO_ALIGN_LEFT
        end
    )
    pango_layout_set_justify(layout, m.justify)
    pango_layout_set_ellipsize(
        layout, if m.ellipsize == NAME_start
            PANGO_ELLIPSIZE_START
        elseif m.ellipsize == NAME_middle
            PANGO_ELLIPSIZE_MIDDLE
        elseif m.ellipsize == NAME_end
            PANGO_ELLIPSIZE_END
        else
            PANGO_ELLIPSIZE_NONE
        end
    )
    m.line_spacing > 0.0 && pango_layout_set_line_spacing(layout, Float32(m.line_spacing))
    if m.inactive
        attrs = pango_layout_get_attributes(layout)

        if attrs != C_NULL
            is_foreground = @cfunction(
                is_foreground_attribute, Cint, (Ptr{PangoAttribute}, Ptr{Cvoid})
            )
            removed = pango_attr_list_filter(attrs, is_foreground, C_NULL)

            if removed != C_NULL
                pango_attr_list_unref(removed)
                pango_layout_set_attributes(layout, attrs)
            end
        end
    end

    pce_cairo_sync_pango(cr, pango_layout_get_context(layout))

    return layout
end

# PORT: sdldraw.c r_markup_extents
"Compute the size of the markup when drawn.  If a wrap width is given, the width is at least that."
@pce function r_markup_extents(m::markup_spec, w::Ref{Float64}, h::Ref{Float64})::Bool
    cr = ws_font_context()
    rc = false

    cairo_save(cr)
    layout = markup_layout(cr, m)
    if layout != C_NULL
        logical = Ref(PangoRectangle(0, 0, 0, 0))

        pango_layout_get_extents(layout, C_NULL, logical)
        w[] = ceil(P2D(logical[].x + logical[].width))
        h[] = ceil(P2D(logical[].y + logical[].height))
        m.width > 0.0 && w[] < m.width && (w[] = m.width)
        g_object_unref(layout)
        rc = true
    end
    cairo_restore(cr)

    return rc
end

# PORT: sdldraw.c r_markup
"Draw the markup with its top-left corner at x,y.  Text without a colour in the markup uses the current colour."
@pce function r_markup(m::markup_spec, x::Float64, y::Float64)::Nothing
    x, y = Translate(x, y)
    cairo_new_path(CR())

    layout = markup_layout(CR(), m)
    if layout != C_NULL
        pce_cairo_set_source_color(
            CR(), m.inactive ? ws_3d_grey() : S_sdldraw.context.colour
        )
        cairo_move_to(CR(), x, y)
        pango_cairo_show_layout(CR(), layout)
        g_object_unref(layout)
    end
    return nothing
end

# ── printing ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdldraw.c s_print_utf8
@pce function s_print_utf8(u::String, len::Int, x::Int, y::Int, font::FontObj)::Nothing
    return s_print_utf8_scaled(u, len, x, y, font, 1.0)
end

# PORT: sdldraw.c s_printA
"Render `l` ISO-Latin-1 characters; y is the baseline."
@pce function s_printA(
    s::AbstractVector{charA}, l::Int, x::Int, y::Int, font::FontObj
)::Nothing
    l <= 0 && return nothing

    ulen = Ref(0)
    u = stringToUTF8(run_string(s, l, false), ulen)
    return s_print_utf8(u, ulen[], x, y, font)
end

# PORT: sdldraw.c s_printW
"Render `l` wide characters; y is the baseline.  This is the print function used by class text_image."
@pce function s_printW(
    s::AbstractVector{charW}, l::Int, x::Int, y::Int, font::FontObj
)::Nothing
    l <= 0 && return nothing

    ulen = Ref(0)
    u = stringToUTF8(run_string(s, l, true), ulen)
    return s_print_utf8(u, ulen[], x, y, font)
end

# PORT: sdldraw.c s_print
"Render a PceString; y is the baseline."
@pce function s_print(s::PceString, x::Int, y::Int, f::FontObj)::Nothing
    s.s_size == 0 && return nothing    # ours: s_text may be nothing then
    if isstrA(s)
        s_printA(str_textp(s, 0), s.s_size, x, y, f)
    else
        s_printW(str_textp(s, 0), s.s_size, x, y, f)
    end
    return nothing
end

# PORT: sdldraw.c s_print_aligned
@pce function s_print_aligned(s::PceString, x::Int, y::Int, f::FontObj)::Nothing
    s.s_size > 0 && s_print(s, x, y, f)
    return nothing
end

# PORT: sdldraw.c str_draw_text
"Print part of a PceString at x,y, which are translated already."
@pce function str_draw_text(
    font::FontObj, s::PceString, offset::Int, len::Int, x::Int, y::Int
)::Nothing
    offset >= s.s_size && return nothing

    if offset < 0
        len += offset
        offset = 0
    end

    offset + len > s.s_size && (len = s.s_size - offset)

    if s.s_size > 0
        x, y = InvTranslate(x, y)      # Hack

        if isstrA(s)
            s_printA(str_textp(s, offset), len, x, y, font)
        else
            s_printW(str_textp(s, offset), len, x, y, font)
        end
    end
    return nothing
end

# PORT: sdldraw.c str_text
@pce function str_text(font::FontObj, s::PceString, x::Int, y::Int)::Nothing
    s.s_size > 0 && str_draw_text(font, s, 0, s.s_size, x, y)
    return nothing
end

# PORT: sdldraw.c str_stext
"Print `len` characters from `f` on in a style, NIL for none; x,y are translated already."
@pce function str_stext(
    font::FontObj, s::PceString, f::Int, len::Int, x::Int, y::Int, style::Style
)::Nothing
    if len > 0
        ofg::PceAny = nothing

        if notNil(style)
            w = str_advance(s, f, f + len, font)

            if notDefault(style.background)
                a = s_ascent(font)
                b = s_descent(font)

                fx, fy = InvTranslate(Float64(x), y - a)  # x,y are translated; r_fill() translates again
                r_fill(fx, fy, w, b + a, style.background)
            end
            notDefault(style.colour) && (ofg = r_colour(style.colour))
        end

        str_draw_text(font, s, f, len, x, y)

        ofg !== nothing && r_colour(ofg)
    end
    return nothing
end

# ── MULTILINE TEXT ──────────────────────────────────────────────────────────────────────────────────────

# PORT: sdldraw.c MAX_TEXT_LINES
const MAX_TEXT_LINES = 200             # lines in a text object

# PORT: sdldraw.c strTextLine
mutable struct strTextLine
    x::Int                             # origin x offset
    y::Int                             # origin y offset
    width::Int                         # pixel width of line
    height::Int                        # pixel height of line
    text::PceString                    # text of the line
end
"C's `str_cphdr(&line->text, s)` with the text from `at` on and its size."
strTextLine(s::PceString, at::Int, size::Int) =
    strTextLine(0, 0, 0, 0, part_string(s, at, at + size))

# PORT: sdldraw.c str_break_into_lines
"The lines of a string, at most `maxlines`, and one more for a newline that ends it."
@pce function str_break_into_lines(s::PceString, maxlines::Int)::Vector{strTextLine}
    lines = strTextLine[]
    here = 0
    size = s.s_size

    if size == 0                       # totally empty: report one line
        push!(lines, strTextLine(s, 0, 0))
        return lines
    end

    while here < size && length(lines) < maxlines
        el = str_next_index(s, here, uchar_t('\n'))
        if el >= 0
            push!(lines, strTextLine(s, here, el - here))
            here = el + 1
            here == size && push!(lines, strTextLine(s, here, 0))   # last char is newline: add a line
        else
            push!(lines, strTextLine(s, here, size - here))
            here = size
        end
    end

    return lines
end

# PORT: sdldraw.c str_compute_lines
"Given a string broken into lines, compute the dimensions for each of the lines given the target area and adjustment."
@pce function str_compute_lines(
    lines::Vector{strTextLine}, font::FontObj, x::Int, y::Int, w::Int, h::Int,
    hadjust::Name, vadjust::Name
)::Nothing
    th = unsafe_trunc(Int, s_height(font))
    nlines = length(lines)

    if vadjust == NAME_top
        cy = y
    elseif vadjust == NAME_center
        cy = y + div(1 + h - nlines * th, 2)
    else                               # if vadjust == NAME_bottom
        cy = y + h - nlines * th
    end

    for line in lines
        line.y = cy
        line.height = th
        line.width = unsafe_trunc(Int, str_width(line.text, 0, line.text.s_size, font))

        if hadjust == NAME_left
            line.x = x
        elseif hadjust == NAME_center
            line.x = x + div(w - line.width, 2)
        else                           # if hadjust == NAME_right
            line.x = x + w - line.width
        end
        cy += th
    end
    return nothing
end

# PORT: sdldraw.c str_size
"The size of a string of one or more lines in a font."
@pce function str_size(
    s::PceString, font::FontObj, width::Ref{Int}, height::Ref{Int}
)::Nothing
    w = 0

    lines = str_break_into_lines(s, MAX_TEXT_LINES)
    for line in lines
        if line.text.s_size > 0
            lw = unsafe_trunc(Int, str_width(line.text, 0, line.text.s_size, font))

            w < lw && (w = lw)
        end
    end

    width[] = w
    height[] = unsafe_trunc(Int, length(lines) * s_height(font))
    return nothing
end

# PORT: sdldraw.c str_string
"""
Draw a string within a specified area, applying horizontal (left, center, right) and vertical (top, center, bottom) alignment.
`underline` is a bool or colour, defining underlining; `flags` is currently unused.
"""
@pce function str_string(
    s::PceString, font::FontObj, x::Int, y::Int, w::Int, h::Int,
    hadjust::Name, vadjust::Name, underline::PceAny, flags::Int
)::Nothing
    return str_string_decorated(s, font, x, y, w, h, hadjust, vadjust, underline, OFF)
end

# PORT: sdldraw.c text_decoration
"""
A decoration (underline, strikethrough) is @on/@off, a colour or a line texture name.  Find the bool-or-colour and the texture:
`do, value, texture = text_decoration(spec)`.
"""
@pce function text_decoration(spec::PceAny)::Tuple{Bool, PceAny, PceAny}
    (spec === nothing || isNil(spec) || isDefault(spec) || spec == OFF) &&
        return (false, OFF, NAME_none)
    instanceOfObject(spec, GD.ClassName) && return (true, ON, spec)       # texture name
    return (true, spec, NAME_none)
end

# PORT: sdldraw.c str_string_decorated
"As str_string(), but also draw a strikethrough.  `underline` and `strike` are @on/@off, a colour or a texture name."
@pce function str_string_decorated(
    s::PceString, font::FontObj, x::Int, y::Int, w::Int, h::Int,
    hadjust::Name, vadjust::Name, underline::PceAny, strike::PceAny
)::Nothing
    s.s_size == 0 && return nothing

    x, y = Translate(x, y)
    baseline = unsafe_trunc(Int, s_ascent(font))
    lines = str_break_into_lines(s, MAX_TEXT_LINES)
    str_compute_lines(lines, font, x, y, w, h, hadjust, vadjust)

    do_ul, ul, ul_texture = text_decoration(underline)
    do_st, st, st_texture = text_decoration(strike)

    for line in lines
        str_text(font, line.text, line.x, line.y + baseline)
        if do_ul || do_st
            lx, ly = InvTranslate(line.x, line.y + baseline)      # r_line() translates again
            do_ul && r_underline(font, lx, ly, line.width, ul, ul_texture)
            do_st && r_strikethrough(font, lx, ly, line.width, st, st_texture)
        end
    end
    return nothing
end

# PORT: sdldraw.c str_selected_string
"Draw a string within a specified area with the characters from `f` up to `t` in a style."
@pce function str_selected_string(
    s::PceString, font::FontObj, f::Int, t::Int, style::Style,
    x::Int, y::Int, w::Int, h::Int, hadjust::Name, vadjust::Name
)::Nothing
    s.s_size == 0 && return nothing

    x, y = Translate(x, y)
    baseline = unsafe_trunc(Int, s_ascent(font))
    lines = str_break_into_lines(s, MAX_TEXT_LINES)
    str_compute_lines(lines, font, x, y, w, h, hadjust, vadjust)

    here = 0
    for line in lines
        len = line.text.s_size

        if t <= here || f >= here + len                   # outside
            str_text(font, line.text, line.x, line.y + baseline)
        else
            sf = f <= here ? 0 : f - here
            sl = t >= here + len ? len - sf : t - here - sf
            sx = unsafe_trunc(Int, str_advance(line.text, 0, sf, font))

            str_stext(font, line.text, 0, sf, line.x, line.y + baseline, NIL)
            str_stext(font, line.text, sf, sl, line.x + sx, line.y + baseline, style)
            if sf + sl < len
                a = sf + sl
                ax = unsafe_trunc(Int, sx + str_advance(line.text, sf, a, font))

                str_stext(font, line.text, a, len - a, line.x + ax, line.y + baseline, NIL)
            end
        end

        here += len + 1                # 1 for the newline
    end
    return nothing
end

# PORT: sdldraw.c accelerator_index
"""
The index of the character in `s` to underline for accelerator `acc`, or -1.  As the accelerators are assigned (see acc_index() in
dialogitem.c), prefer the start of a word, then an uppercase letter and then any occurrence: "Switch to buffer" underlines the `t`
of "to".
"""
@pce function accelerator_index(s::PceString, acc::Int)::Int
    upper, any = -1, -1

    for cn in 0:(s.s_size - 1)
        c = str_fetch(s, cn)

        tolower(c) != acc && continue
        (cn == 0 || iswspace(str_fetch(s, cn - 1))) && return cn
        upper < 0 && iswupper(c) && (upper = cn)
        any < 0 && (any = cn)
    end

    return upper >= 0 ? upper : any
end

# PORT: sdldraw.c str_draw_text_lines
"Draws a string, just like str_string(), but underscores the character of the accelerator (case-insensitive).  See accelerator_index()."
@pce function str_draw_text_lines(
    acc::Int, font::FontObj, lines::Vector{strTextLine}, ox::Int, oy::Int
)::Nothing
    baseline = unsafe_trunc(Int, s_ascent(font))

    for line in lines
        str_text(font, line.text, line.x + ox, line.y + baseline + oy)

        if acc != 0
            cn = accelerator_index(line.text, acc)

            if cn >= 0
                cx = unsafe_trunc(Int, line.x + ox + str_advance(line.text, 0, cn, font))
                cw = unsafe_trunc(Int, str_width(line.text, cn, cn + 1, font))
                cy = line.y + baseline + oy

                cx, cy = InvTranslate(cx, cy)             # lines are translated;
                r_underline(font, cx, cy, cw, DEFAULT, NAME_none)         # r_line() too
                acc = 0
            end
        end
    end
    return nothing
end

# PORT: sdldraw.c str_label
"""
Draw a label with an optional accelerator within a specified area.  `acc` is the letter to underline, 0 for none; LABEL_INACTIVE in
`flags` draws it greyed out.
"""
@pce function str_label(
    s::PceString, acc::Int, font::FontObj, x::Int, y::Int, w::Int, h::Int,
    hadjust::Name, vadjust::Name, flags::Int
)::Nothing
    context = S_sdldraw.context
    s.s_size == 0 && return nothing

    x, y = Translate(x, y)
    lines = str_break_into_lines(s, MAX_TEXT_LINES)
    str_compute_lines(lines, font, x, y, w, h, hadjust, vadjust)

    if flags & LABEL_INACTIVE != 0     # greyed out, flat
        old = context.colour           # ignore "fixed_colours"

        context.colour = ws_3d_grey()
        str_draw_text_lines(acc, font, lines, 0, 0)
        context.colour = old
    else
        str_draw_text_lines(acc, font, lines, 0, 0)
    end
    return nothing
end

# ── CANVAS ──────────────────────────────────────────────────────────────────────────────────────────────

# A canvas records what is drawn on it in a Cairo recording surface of its size.  Redrawing replays the recording, so the drawing
# remains vectors when the canvas is scaled or written to PDF or SVG.  `cr` draws on the recording and holds the Cairo state (path,
# source, transformation, ...) between the canvas methods.

# PORT: sdldraw.c ws_canvas
mutable struct ws_canvas <: WsStruct
    recording::Ptr{cairo_surface_t}
    cr::Ptr{cairo_t}
    saved::Int                         # cairo_save() nesting
end
ws_canvas() = ws_canvas(C_NULL, C_NULL, 0)
const WsCanvas = ws_canvas

# PORT: sdldraw.c new_recording
function new_recording(w::Int, h::Int)::Ptr{cairo_surface_t}
    extents = Ref(cairo_rectangle_t(0, 0, w, h))

    return cairo_recording_surface_create(CAIRO_CONTENT_COLOR_ALPHA, extents)
end

# PORT: sdldraw.c canvas_new_cr
function canvas_new_cr(wc::ws_canvas)::Nothing
    wc.cr != C_NULL && cairo_destroy(wc.cr)
    wc.cr = cairo_create(wc.recording)
    wc.saved = 0
    return nothing
end

# PORT: sdldraw.c ws_canvas_size
"""
Create the recording for a canvas of w x h pixels.  If the canvas has a recording, its drawing is copied into the new one.  The
drawing state is reset.
"""
@pce function ws_canvas_size(c::Canvas, w::Int, h::Int)::Nothing
    wc = c.ws_ref::Union{Nothing, ws_canvas}
    rec = new_recording(w, h)

    if wc === nothing
        wc = ws_canvas()
        c.ws_ref = wc
    else
        cr = cairo_create(rec)

        cairo_set_source_surface(cr, wc.recording, 0, 0)
        cairo_paint(cr)
        cairo_destroy(cr)
        cairo_destroy(wc.cr)
        wc.cr = C_NULL
        cairo_surface_destroy(wc.recording)
    end

    wc.recording = rec
    canvas_new_cr(wc)
    return nothing
end

# PORT: sdldraw.c ws_canvas_destroy
@pce function ws_canvas_destroy(c::Canvas)::Nothing
    wc = c.ws_ref::Union{Nothing, ws_canvas}

    if wc !== nothing
        c.ws_ref = nothing
        cairo_destroy(wc.cr)
        cairo_surface_destroy(wc.recording)
    end
    return nothing
end

# PORT: sdldraw.c ws_canvas_clear
"Erase the drawing and reset the drawing state."
@pce function ws_canvas_clear(c::Canvas, w::Int, h::Int)::Nothing
    wc = c.ws_ref::Union{Nothing, ws_canvas}

    if wc !== nothing
        cairo_destroy(wc.cr)
        wc.cr = C_NULL
        cairo_surface_destroy(wc.recording)
        wc.recording = new_recording(w, h)
        canvas_new_cr(wc)
    end
    return nothing
end

# PORT: sdldraw.c r_canvas
"Replay the drawing with its top-left corner at x,y."
@pce function r_canvas(c::Canvas, x::Float64, y::Float64)::Nothing
    wc = c.ws_ref::Union{Nothing, ws_canvas}

    if wc !== nothing
        x, y = Translate(x, y)
        cairo_save(CR())
        cairo_set_source_surface(CR(), wc.recording, x, y)
        cairo_paint(CR())
        cairo_restore(CR())
    end
    return nothing
end

# PORT: sdldraw.c d_canvas
"Open a draw context on the canvas, with its current transformation, for drawing graphicals on it.  See canvas->draw_in."
@pce function d_canvas(c::Canvas)::status
    wc = c.ws_ref::Union{Nothing, ws_canvas}
    m = Ref(cairo_matrix_t(0, 0, 0, 0, 0, 0))

    wc === nothing && return FAIL

    push_context()
    context = S_sdldraw.context
    context.open = 1

    context.type = DCTX_IMAGE
    context.display = NIL
    context.target = wc.recording
    context.cr = cairo_create(context.target)
    context.background = GD.WHITE_COLOUR
    context.colour = GD.BLACK_COLOUR
    context.default_colour = context.colour
    context.default_background = context.background

    cairo_get_matrix(wc.cr, m)
    cairo_set_matrix(context.cr, m)

    return SUCCEED
end

# PORT: sdldraw.c canvas_error
@pce function canvas_error(c::Canvas, msg::String)::status
    return errorPce(c, NAME_drawingError, CtoName(msg))
end

# PORT: sdldraw.c ws_canvas_op
"""
Perform a drawing operation on the canvas.  The operations and their arguments are those of the canvas methods.  Sets `changed` to
tell the caller the drawing changed.
"""
@pce function ws_canvas_op(
    c::Canvas, op::Name, argc::Int, argv::AbstractVector{PceAny}, changed::Ref{Bool}
)::status
    wc = c.ws_ref::Union{Nothing, ws_canvas}

    changed[] = false
    wc === nothing && return FAIL
    cr = wc.cr
    N(i) = valNum(argv[i + 1])
    DEG(i) = valNum(argv[i + 1]) * pi / 180.0

    if op == NAME_moveTo
        cairo_move_to(cr, N(0), N(1))
    elseif op == NAME_lineTo
        cairo_line_to(cr, N(0), N(1))
    elseif op == NAME_relMoveTo
        cairo_has_current_point(cr) == 0 && return canvas_error(c, "no current point")
        cairo_rel_move_to(cr, N(0), N(1))
    elseif op == NAME_relLineTo
        cairo_has_current_point(cr) == 0 && return canvas_error(c, "no current point")
        cairo_rel_line_to(cr, N(0), N(1))
    elseif op == NAME_curveTo
        cairo_curve_to(cr, N(0), N(1), N(2), N(3), N(4), N(5))
    elseif op == NAME_arc
        cairo_arc(cr, N(0), N(1), N(2), DEG(3), DEG(4))
    elseif op == NAME_arcNegative
        cairo_arc_negative(cr, N(0), N(1), N(2), DEG(3), DEG(4))
    elseif op == NAME_rectangle
        cairo_rectangle(cr, N(0), N(1), N(2), N(3))
    elseif op == NAME_closePath
        cairo_close_path(cr)
    elseif op == NAME_newPath
        cairo_new_path(cr)
    elseif op == NAME_newSubPath
        cairo_new_sub_path(cr)
    elseif op == NAME_path
        p = Path(argv[1])

        ComputeGraphical(p)
        points = p.kind == NAME_smooth ? p.interpolation : p.points
        notNil(points) && path_emit(
            cr, points, valNum(p.offset.x), valNum(p.offset.y),
            p.kind == NAME_smooth ? 0.0 : valNum(p.radius), p.closed == ON
        )
    elseif op == NAME_stroke
        if argv[1] == ON
            cairo_stroke_preserve(cr)
        else
            cairo_stroke(cr)
        end
        changed[] = true
    elseif op == NAME_fill
        if argv[1] == ON
            cairo_fill_preserve(cr)
        else
            cairo_fill(cr)
        end
        changed[] = true
    elseif op == NAME_clip
        if argv[1] == ON
            cairo_clip_preserve(cr)
        else
            cairo_clip(cr)
        end
    elseif op == NAME_resetClip
        cairo_reset_clip(cr)
    elseif op == NAME_paint
        if isDefault(argv[1])
            cairo_paint(cr)
        else
            cairo_paint_with_alpha(cr, N(0))
        end
        changed[] = true
    elseif op == NAME_source
        set_source_paint(cr, argv[1], 0.0, 0.0, 0.0, 0.0, GD.BLACK_COLOUR, GD.WHITE_COLOUR)
    elseif op == NAME_lineWidth
        cairo_set_line_width(cr, N(0))
    elseif op == NAME_strokeStyle
        cairo_set_texture(cr, argv[1])
    elseif op == NAME_fillRule
        path_set_fill_rule(cr, argv[1])
    elseif op == NAME_saveState
        cairo_save(cr)
        wc.saved += 1
    elseif op == NAME_restoreState
        wc.saved == 0 && return canvas_error(c, "->restore_state without ->save_state")
        cairo_restore(cr)
        wc.saved -= 1
    elseif op == NAME_translate
        cairo_translate(cr, N(0), N(1))
    elseif op == NAME_scale
        sx = N(0)
        sy = isDefault(argv[2]) ? sx : N(1)

        (sx == 0.0 || sy == 0.0) && return canvas_error(c, "cannot scale by 0")
        cairo_scale(cr, sx, sy)
    elseif op == NAME_rotate
        cairo_rotate(cr, DEG(0))
    elseif op == NAME_transform
        t = Transform(argv[1])
        m = Ref(cairo_matrix_t(0, 0, 0, 0, 0, 0))

        cairo_matrix_init(
            m,
            valNum(t.xx),
            valNum(t.yx),
            valNum(t.xy),
            valNum(t.yy),
            valNum(t.tx),
            valNum(t.ty)
        )
        cairo_matrix_invert(m) != CAIRO_STATUS_SUCCESS &&
            return canvas_error(c, "transform cannot be inverted")
        cairo_matrix_init(
            m,
            valNum(t.xx),
            valNum(t.yx),
            valNum(t.xy),
            valNum(t.yy),
            valNum(t.tx),
            valNum(t.ty)
        )
        cairo_transform(cr, m)
    elseif op == NAME_identity
        cairo_identity_matrix(cr)
    elseif op == NAME_text
        spec = markup_spec(
            convert(CharArray, argv[1]), convert(FontObj, argv[4]),
            isDefault(argv[5]) || isNil(argv[5]) ? 0.0 : N(4),
            isDefault(argv[6]) ? NAME_left : convert(Name, argv[6]),
            false, NAME_none, 0.0, false, 0
        )
        layout = markup_layout(cr, spec)

        if layout != C_NULL
            cairo_move_to(cr, N(1), N(2))
            pango_cairo_show_layout(cr, layout)
            g_object_unref(layout)
            cairo_new_path(cr)
            changed[] = true
        end
    elseif op == NAME_image
        s = pceImage2CairoSurface(argv[1])

        if s != C_NULL
            cairo_save(cr)
            cairo_set_source_surface(cr, s, N(1), N(2))
            cairo_paint(cr)
            cairo_restore(cr)
            changed[] = true
        end
    else
        return canvas_error(c, "unknown operation")
    end

    rc = cairo_status(cr)
    if rc != CAIRO_STATUS_SUCCESS
        canvas_new_cr(wc)              # an error is permanent
        return canvas_error(c, unsafe_string(cairo_status_to_string(rc)))
    end

    return SUCCEED
end
