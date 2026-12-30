# ORIGINAL: gra/canvas.c, the graphical that records what is drawn on it. The recording (ws_canvas_op and the like, sdldraw.c) is a
# stand-in here. Expected values are worked out from the C, whose lines are named.
include("bare_records.jl")

const CHANGES, ANSWER = Ref(false), Ref(true)              # what ws_canvas_op() tells
replace_function(
    :ws_canvas_op, (c, op, argc, argv, changed) -> (changed[]=CHANGES[]; ANSWER[])
)
replace_function(:ws_canvas_size, nothing)
replace_function(:ws_canvas_destroy, nothing)
replace_function(:ws_canvas_clear, nothing)
replace_function(:r_canvas, nothing)
const DRAWS = Ref(true)
replace_function(:d_canvas, c -> DRAWS[])
replace_function(:d_done, nothing)
replace_function(:changedEntireImageGraphical)
replace_function(:initialiseGraphical)
replace_function(:unlinkGraphical)
replace_function(:RedrawAreaGraphical)
replace_function(
    :geometryGraphical,
    (c, x, y, w, h) -> (c.area=area(0, 0, X.valInt(w), X.valInt(h)); true)
)
replace_function(
    :setGraphical, (g, x, y, w, h) -> (g.area=area(X.valInt(x), X.valInt(y), 3, 4); true)
)
replace_function(:displayedGraphical, (g, on) -> (g.displayed=on; true))
replace_function(:ComputeGraphical)
define_function(
    :RedrawArea,
    (g, a) -> (
        push!(CALLS, (:RedrawArea, numbers(g.area), X.isNil(g.device), g.displayed));
        true
    )
)
define_function(
    :initialiseDeviceGraphical, (g, x, y, w, h) -> (x[]=5; y[]=6; w[]=7; h[]=8; true)
)
const FONT = bare(X.FontObj, Other_)
define_function(:getClassVariableValueObject, (o, n) -> n == X.NAME_font ? FONT : nothing)

a_canvas() = bare(X.Canvas, Other_; area=area(0, 0, 30, 40))
same(a, b) = length(a) == length(b) && all(X.EQ(x, y) for (x, y) in zip(a, b))

@testset "the drawing methods (canvas.c:114-148)" begin
    c = a_canvas()
    for (f, op, n) in (
        (X.moveToCanvas, X.NAME_moveTo, 2), (X.lineToCanvas, X.NAME_lineTo, 2),
        (X.relMoveToCanvas, X.NAME_relMoveTo, 2),
        (X.relLineToCanvas, X.NAME_relLineTo, 2), (X.curveToCanvas, X.NAME_curveTo, 6),
        (X.arcCanvas, X.NAME_arc, 5),
        (X.arcNegativeCanvas, X.NAME_arcNegative, 5),
        (X.rectangleCanvas, X.NAME_rectangle, 4),
        (X.closePathCanvas, X.NAME_closePath, 0), (X.newPathCanvas, X.NAME_newPath, 0),
        (X.newSubPathCanvas, X.NAME_newSubPath, 0), (X.pathCanvas, X.NAME_path, 1),
        (X.strokeCanvas, X.NAME_stroke, 1),
        (X.fillCanvas, X.NAME_fill, 1), (X.clipCanvas, X.NAME_clip, 1),
        (X.resetClipCanvas, X.NAME_resetClip, 0),
        (X.paintCanvas, X.NAME_paint, 1), (X.sourceCanvas, X.NAME_source, 1),
        (X.lineWidthCanvas, X.NAME_lineWidth, 1),
        (X.strokeStyleCanvas, X.NAME_strokeStyle, 1),
        (X.fillRuleCanvas, X.NAME_fillRule, 1),
        (X.saveStateCanvas, X.NAME_saveState, 0),
        (X.restoreStateCanvas, X.NAME_restoreState, 0),
        (X.translateCanvas, X.NAME_translate, 2), (X.scaleCanvas, X.NAME_scale, 2),
        (X.rotateCanvas, X.NAME_rotate, 1),
        (X.transformCanvas, X.NAME_transform, 1), (X.identityCanvas, X.NAME_identity, 0),
        (X.imageCanvas, X.NAME_image, 3)
    )
        calls()
        args = int.(1:n)
        @test f(c, args...)
        seen = calls()
        @test length(seen) == 1 && seen[1][1:4] == (:ws_canvas_op, c, op, n) &&
            same(seen[1][5], args)
    end
    CHANGES[], ANSWER[] = true, false                      # changed, though it failed
    @test !X.strokeCanvas(c, X.DEFAULT)
    @test first.(calls()) == [:ws_canvas_op, :changedEntireImageGraphical]
    CHANGES[], ANSWER[] = false, true
    markup = bare(X.CharArray, Other_)
    X.textCanvas(c, markup, int(1), int(2), X.DEFAULT, X.NIL, X.NAME_left)
    @test same(only(calls())[5], (markup, int(1), int(2), FONT, X.NIL, X.NAME_left))
    other = bare(X.FontObj, Other_)
    X.textCanvas(c, markup, int(1), int(2), other, X.NIL, X.NAME_left)
    @test X.EQ(only(calls())[5][4], other)
end

@testset "size and drawing (canvas.c:48-98, 162-208)" begin
    c = bare(X.Canvas, Other_)
    calls()
    @test X.initialiseCanvas(c, int(30), int(40))
    @test calls() == [
        (:initialiseGraphical, c, X.ZERO, X.ZERO, int(30), int(40)),
        (:ws_canvas_size, c, 30, 40)
    ]
    c = a_canvas()
    X.geometryCanvas(c, int(1), int(2), int(30), int(40))
    @test first.(calls()) == [:geometryGraphical]          # moved only
    X.geometryCanvas(c, int(1), int(2), int(30), int(41))
    @test last(calls()) == (:ws_canvas_size, c, 30, 41)
    X.geometryCanvas(c, int(1), int(2), int(31), int(41))
    @test last(calls()) == (:ws_canvas_size, c, 31, 41)
    X.clearCanvas(c)
    @test calls() == [(:ws_canvas_clear, c, 31, 41), (:changedEntireImageGraphical, c)]
    a = area(0, 0, 1, 1)
    X.RedrawAreaCanvas(c, a)
    @test calls() == [(:r_canvas, c, 5.0, 6.0), (:RedrawAreaGraphical, c, a)]
    X.unlinkCanvas(c)
    @test first.(calls()) == [:ws_canvas_destroy, :unlinkGraphical]
end

@testset "drawing a graphical on it (canvas.c:211-251)" begin
    c, dev = a_canvas(), bare(X.Device, Other_)
    gr = bare(X.Graphical, Other_; area=area(1, 2, 3, 4), device=dev, displayed=X.OFF)
    calls()
    @test X.drawInCanvas(c, gr, point(8, 9))
    seen = calls()
    @test (:RedrawArea, (8, 9, 3, 4), true, X.ON) in seen &&
        first(last(seen)) == :setGraphical
    @test numbers(gr.area) == (1, 2, 3, 4) && gr.device == dev && gr.displayed == X.OFF
    @test X.drawInCanvas(c, gr, X.DEFAULT)
    seen = calls()
    @test (:RedrawArea, (1, 2, 3, 4), false, X.ON) in seen &&
        !(:setGraphical in first.(seen))
    DRAWS[] = false
    X.drawInCanvas(c, gr, X.DEFAULT)
    @test !(:d_done in first.(calls())) && gr.displayed == X.OFF
end

@testset "the class (canvas.c:258-338)" begin
    @test length(X.send_canvas) == 35 && length(X.var_canvas) == 1 &&
        X.get_canvas === nothing
    @test X.canvas_termnames == [X.NAME_width, X.NAME_height]
end
