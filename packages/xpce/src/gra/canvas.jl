# UPSTREAM: swipl-devel packages/xpce/src/gra/canvas.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Class `canvas' is a graphical to draw on using operations that are modelled after Cairo: build a path using ->move_to, ->line_to,
# etc. and ->stroke or ->fill it using the current ->source, ->line_width, ->stroke_style and transformation. What is drawn is
# recorded, so the canvas redraws without application code and remains vectors when scaled or written as PDF or SVG. The recording and
# drawing state are kept by the backend: see ws_canvas_op() in sdl/sdldraw.jl.
#
# C writes the drawing methods with the macros CANVAS_OP0 to CANVAS_OP6; here they are written out.

# PORT: canvas.c initialiseCanvas
@pce function initialiseCanvas(c::Canvas, w::PceInt, h::PceInt)::status
    initialiseGraphical(c, ZERO, ZERO, w, h)
    ws_canvas_size(c, valInt(w), valInt(h))

    return SUCCEED
end

# PORT: canvas.c unlinkCanvas
@pce function unlinkCanvas(c::Canvas)::status
    ws_canvas_destroy(c)

    return unlinkGraphical(c)
end

# PORT: canvas.c RedrawAreaCanvas
@pce function RedrawAreaCanvas(c::Canvas, a::Area)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(c, x, y, w, h)
    r_canvas(c, x[], y[])

    return RedrawAreaGraphical(c, a)
end

# PORT: canvas.c geometryCanvas
@pce function geometryCanvas(c::Canvas, x::PceInt, y::PceInt, w::PceInt, h::PceInt)::status
    ow, oh = c.area.w, c.area.h

    @TRY geometryGraphical(c, x, y, w, h)
    if c.area.w != ow || c.area.h != oh
        ws_canvas_size(c, valInt(c.area.w), valInt(c.area.h))
    end

    return SUCCEED
end

# PORT: canvas.c canvas_op
@pce function canvas_op(
    c::Canvas, op::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    changed = Ref(false)
    rc = ws_canvas_op(c, op, argc, argv, changed)

    changed[] && changedEntireImageGraphical(c)

    return rc
end

# PORT: canvas.c moveToCanvas
@pce function moveToCanvas(c::Canvas, a0::PceAny, a1::PceAny)::status
    return canvas_op(c, NAME_moveTo, 2, PceAny[a0, a1])
end

# PORT: canvas.c lineToCanvas
@pce function lineToCanvas(c::Canvas, a0::PceAny, a1::PceAny)::status
    return canvas_op(c, NAME_lineTo, 2, PceAny[a0, a1])
end

# PORT: canvas.c relMoveToCanvas
@pce function relMoveToCanvas(c::Canvas, a0::PceAny, a1::PceAny)::status
    return canvas_op(c, NAME_relMoveTo, 2, PceAny[a0, a1])
end

# PORT: canvas.c relLineToCanvas
@pce function relLineToCanvas(c::Canvas, a0::PceAny, a1::PceAny)::status
    return canvas_op(c, NAME_relLineTo, 2, PceAny[a0, a1])
end

# PORT: canvas.c curveToCanvas
@pce function curveToCanvas(
    c::Canvas, a0::PceAny, a1::PceAny, a2::PceAny, a3::PceAny, a4::PceAny, a5::PceAny
)::status
    return canvas_op(c, NAME_curveTo, 6, PceAny[a0, a1, a2, a3, a4, a5])
end

# PORT: canvas.c arcCanvas
@pce function arcCanvas(
    c::Canvas, a0::PceAny, a1::PceAny, a2::PceAny, a3::PceAny, a4::PceAny
)::status
    return canvas_op(c, NAME_arc, 5, PceAny[a0, a1, a2, a3, a4])
end

# PORT: canvas.c arcNegativeCanvas
@pce function arcNegativeCanvas(
    c::Canvas, a0::PceAny, a1::PceAny, a2::PceAny, a3::PceAny, a4::PceAny
)::status
    return canvas_op(c, NAME_arcNegative, 5, PceAny[a0, a1, a2, a3, a4])
end

# PORT: canvas.c rectangleCanvas
@pce function rectangleCanvas(
    c::Canvas, a0::PceAny, a1::PceAny, a2::PceAny, a3::PceAny
)::status
    return canvas_op(c, NAME_rectangle, 4, PceAny[a0, a1, a2, a3])
end

# PORT: canvas.c closePathCanvas
@pce function closePathCanvas(c::Canvas)::status
    return canvas_op(c, NAME_closePath, 0, PceAny[])
end

# PORT: canvas.c newPathCanvas
@pce function newPathCanvas(c::Canvas)::status
    return canvas_op(c, NAME_newPath, 0, PceAny[])
end

# PORT: canvas.c newSubPathCanvas
@pce function newSubPathCanvas(c::Canvas)::status
    return canvas_op(c, NAME_newSubPath, 0, PceAny[])
end

# PORT: canvas.c pathCanvas
@pce function pathCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_path, 1, PceAny[a0])
end

# PORT: canvas.c strokeCanvas
@pce function strokeCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_stroke, 1, PceAny[a0])
end

# PORT: canvas.c fillCanvas
@pce function fillCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_fill, 1, PceAny[a0])
end

# PORT: canvas.c clipCanvas
@pce function clipCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_clip, 1, PceAny[a0])
end

# PORT: canvas.c resetClipCanvas
@pce function resetClipCanvas(c::Canvas)::status
    return canvas_op(c, NAME_resetClip, 0, PceAny[])
end

# PORT: canvas.c paintCanvas
@pce function paintCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_paint, 1, PceAny[a0])
end

# PORT: canvas.c sourceCanvas
@pce function sourceCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_source, 1, PceAny[a0])
end

# PORT: canvas.c lineWidthCanvas
@pce function lineWidthCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_lineWidth, 1, PceAny[a0])
end

# PORT: canvas.c strokeStyleCanvas
@pce function strokeStyleCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_strokeStyle, 1, PceAny[a0])
end

# PORT: canvas.c fillRuleCanvas
@pce function fillRuleCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_fillRule, 1, PceAny[a0])
end

# PORT: canvas.c saveStateCanvas
@pce function saveStateCanvas(c::Canvas)::status
    return canvas_op(c, NAME_saveState, 0, PceAny[])
end

# PORT: canvas.c restoreStateCanvas
@pce function restoreStateCanvas(c::Canvas)::status
    return canvas_op(c, NAME_restoreState, 0, PceAny[])
end

# PORT: canvas.c translateCanvas
@pce function translateCanvas(c::Canvas, a0::PceAny, a1::PceAny)::status
    return canvas_op(c, NAME_translate, 2, PceAny[a0, a1])
end

# PORT: canvas.c scaleCanvas
@pce function scaleCanvas(c::Canvas, a0::PceAny, a1::PceAny)::status
    return canvas_op(c, NAME_scale, 2, PceAny[a0, a1])
end

# PORT: canvas.c rotateCanvas
@pce function rotateCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_rotate, 1, PceAny[a0])
end

# PORT: canvas.c transformCanvas
@pce function transformCanvas(c::Canvas, a0::PceAny)::status
    return canvas_op(c, NAME_transform, 1, PceAny[a0])
end

# PORT: canvas.c identityCanvas
@pce function identityCanvas(c::Canvas)::status
    return canvas_op(c, NAME_identity, 0, PceAny[])
end

# PORT: canvas.c imageCanvas
@pce function imageCanvas(c::Canvas, a0::PceAny, a1::PceAny, a2::PceAny)::status
    return canvas_op(c, NAME_image, 3, PceAny[a0, a1, a2])
end

# PORT: canvas.c textCanvas
@pce function textCanvas(
    c::Canvas, markup::CharArray, x::Num, y::Num, font::FontObj, width::Num, alignment::Name
)::status
    if isDefault(font)
        font = getClassVariableValueObject(c, NAME_font)
    end

    return canvas_op(c, NAME_text, 6, PceAny[markup, x, y, font, width, alignment])
end

# PORT: canvas.c clearCanvas
@pce function clearCanvas(c::Canvas)::status
    ws_canvas_clear(c, valInt(c.area.w), valInt(c.area.h))
    changedEntireImageGraphical(c)

    return SUCCEED
end

# PORT: canvas.c drawInCanvas
"Draw a graphical on the canvas, as image->draw_in. The current transformation of the canvas applies."
@pce function drawInCanvas(c::Canvas, gr::Graphical, pos::Point)::status
    oldx::PceInt = DEFAULT
    oldy::PceInt = DEFAULT
    dev::Device = NIL
    olddisplayed = gr.displayed

    if notDefault(pos)
        oldx = gr.area.x
        oldy = gr.area.y
        dev = gr.device
        gr.device = NIL
        setGraphical(gr, pos.x, pos.y, DEFAULT, DEFAULT)
    end

    displayedGraphical(gr, ON)
    ComputeGraphical(gr)
    if d_canvas(c)
        RedrawArea(gr, gr.area)
        d_done()
        changedEntireImageGraphical(c)
    end

    displayedGraphical(gr, olddisplayed)
    if notDefault(oldx)
        setGraphical(gr, oldx, oldy, DEFAULT, DEFAULT)
        gr.device = dev
    end

    return SUCCEED
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: canvas.c T_size as T_size_canvas
const T_size_canvas = ["width=int", "height=int"]

# PORT: canvas.c T_xy as T_xy_canvas
const T_xy_canvas = ["x=num", "y=num"]

# PORT: canvas.c T_dxy as T_dxy_canvas
const T_dxy_canvas = ["dx=num", "dy=num"]

# PORT: canvas.c T_curveTo as T_curveTo_canvas
const T_curveTo_canvas = ["x1=num", "y1=num", "x2=num", "y2=num", "x3=num", "y3=num"]

# PORT: canvas.c T_arc as T_arc_canvas
const T_arc_canvas = ["xc=num", "yc=num", "radius=num", "angle1=num", "angle2=num"]

# PORT: canvas.c T_rectangle as T_rectangle_canvas
const T_rectangle_canvas = ["x=num", "y=num", "width=num", "height=num"]

# PORT: canvas.c T_scale as T_scale_canvas
const T_scale_canvas = ["sx=num", "sy=[num]"]

# PORT: canvas.c T_text as T_text_canvas
const T_text_canvas = [
    "markup=char_array",
    "x=num",
    "y=num",
    "font=[font]",
    "width=[num]*",
    "alignment=[{left,center,right}]"
]

# PORT: canvas.c T_image as T_image_canvas
const T_image_canvas = ["image=image", "x=num", "y=num"]

# PORT: canvas.c T_geometry as T_geometry_canvas
const T_geometry_canvas = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: canvas.c T_drawIn as T_drawIn_canvas
const T_drawIn_canvas = ["graphical", "at=[point]"]

# PORT: canvas.c var_canvas
const var_canvas = vardecl[
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_storage, "Recording and drawing state"),
]

# PORT: canvas.c send_canvas
const send_canvas = senddecl[
    SM(
        NAME_initialise,
        2,
        T_size_canvas,
        initialiseCanvas,
        DEFAULT,
        "Create a canvas of width x height pixels"
    ),
    SM(NAME_unlink, 0, nothing, unlinkCanvas, DEFAULT, "Destroy the recording"),
    SM(
        NAME_geometry,
        4,
        T_geometry_canvas,
        geometryCanvas,
        DEFAULT,
        "Move and resize (keeps the drawing)"
    ),
    SM(
        NAME_clear,
        0,
        nothing,
        clearCanvas,
        NAME_draw,
        "Erase the drawing and reset the drawing state"
    ),
    SM(
        NAME_drawIn,
        2,
        T_drawIn_canvas,
        drawInCanvas,
        NAME_draw,
        "Draw a graphical on the canvas"
    ),
    SM(
        NAME_moveTo,
        2,
        T_xy_canvas,
        moveToCanvas,
        NAME_path,
        "Start a new sub-path at (x,y)"
    ),
    SM(NAME_lineTo, 2, T_xy_canvas, lineToCanvas, NAME_path, "Add a line to (x,y)"),
    SM(
        NAME_relMoveTo, 2, T_dxy_canvas, relMoveToCanvas,
        NAME_path, "Start a new sub-path relative to the current point"
    ),
    SM(
        NAME_relLineTo,
        2,
        T_dxy_canvas,
        relLineToCanvas,
        NAME_path,
        "Add a line relative to the current point"
    ),
    SM(
        NAME_curveTo,
        6,
        T_curveTo_canvas,
        curveToCanvas,
        NAME_path,
        "Add a cubic Bezier curve to (x3,y3)"
    ),
    SM(
        NAME_arc,
        5,
        T_arc_canvas,
        arcCanvas,
        NAME_path,
        "Add a circular arc in the direction of increasing angles"
    ),
    SM(
        NAME_arcNegative, 5, T_arc_canvas, arcNegativeCanvas,
        NAME_path, "Add a circular arc in the direction of decreasing angles"
    ),
    SM(
        NAME_rectangle,
        4,
        T_rectangle_canvas,
        rectangleCanvas,
        NAME_path,
        "Add a closed rectangle"
    ),
    SM(
        NAME_closePath, 0, nothing, closePathCanvas, NAME_path, "Close the current sub-path"
    ),
    SM(NAME_newPath, 0, nothing, newPathCanvas, NAME_path, "Discard the current path"),
    SM(
        NAME_newSubPath,
        0,
        nothing,
        newSubPathCanvas,
        NAME_path,
        "Start a new sub-path without a current point"
    ),
    SM(NAME_path, 1, "path", pathCanvas, NAME_path, "Add the points of a path object"),
    SM(
        NAME_stroke,
        1,
        "preserve=[bool]",
        strokeCanvas,
        NAME_draw,
        "Draw the line of the path (@on: keep the path)"
    ),
    SM(
        NAME_fill,
        1,
        "preserve=[bool]",
        fillCanvas,
        NAME_draw,
        "Fill the path (@on: keep the path)"
    ),
    SM(
        NAME_paint,
        1,
        "alpha=[num]",
        paintCanvas,
        NAME_draw,
        "Paint the source everywhere within the clip"
    ),
    SM(
        NAME_text,
        6,
        T_text_canvas,
        textCanvas,
        NAME_draw,
        "Draw Pango markup with its top-left corner at (x,y)"
    ),
    SM(
        NAME_image,
        3,
        T_image_canvas,
        imageCanvas,
        NAME_draw,
        "Draw an image with its top-left corner at (x,y)"
    ),
    SM(
        NAME_clip,
        1,
        "preserve=[bool]",
        clipCanvas,
        NAME_clip,
        "Restrict drawing to the path (@on: keep the path)"
    ),
    SM(NAME_resetClip, 0, nothing, resetClipCanvas, NAME_clip, "Remove the clip"),
    SM(
        NAME_source, 1, "colour|gradient|image", sourceCanvas,
        NAME_state, "Paint for ->stroke, ->fill, ->paint and ->text"
    ),
    SM(
        NAME_lineWidth,
        1,
        "num",
        lineWidthCanvas,
        NAME_state,
        "Width of lines drawn by ->stroke"
    ),
    SM(
        NAME_strokeStyle, 1, TYPE_TEXTURE, strokeStyleCanvas,
        NAME_state, "Dashes, caps and joins of lines drawn by ->stroke"
    ),
    SM(
        NAME_fillRule, 1, "{winding,even_odd}", fillRuleCanvas,
        NAME_state, "Which areas ->fill and ->clip consider inside"
    ),
    SM(NAME_saveState, 0, nothing, saveStateCanvas, NAME_state, "Save the drawing state"),
    SM(
        NAME_restoreState, 0, nothing, restoreStateCanvas,
        NAME_state, "Restore the state of the matching ->save_state"
    ),
    SM(NAME_translate, 2, T_dxy_canvas, translateCanvas, NAME_transform, "Move the origin"),
    SM(NAME_scale, 2, T_scale_canvas, scaleCanvas, NAME_transform, "Scale the coordinates"),
    SM(
        NAME_rotate,
        1,
        "degrees=num",
        rotateCanvas,
        NAME_transform,
        "Rotate the coordinates (clockwise)"
    ),
    SM(
        NAME_transform,
        1,
        "transform",
        transformCanvas,
        NAME_transform,
        "Apply an affine transformation"
    ),
    SM(
        NAME_identity,
        0,
        nothing,
        identityCanvas,
        NAME_transform,
        "Reset the transformation"
    )
]

# PORT: canvas.c get_canvas
const get_canvas = nothing

# PORT: canvas.c rc_canvas
const rc_canvas = classvardecl[
    RC(NAME_font, "font", "normal", "Default font for ->text"),
]

# PORT: canvas.c canvas_termnames
const canvas_termnames = Name[NAME_width, NAME_height]

# PORT: canvas.c canvas_decls
const canvas_decls = ClassDecl(
    var_canvas, send_canvas, get_canvas, rc_canvas, 2, canvas_termnames
)

# PORT: canvas.c makeClassCanvas
@pce function makeClassCanvas(class::Class)::status
    declareClass(class, canvas_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaCanvas))

    return SUCCEED
end
