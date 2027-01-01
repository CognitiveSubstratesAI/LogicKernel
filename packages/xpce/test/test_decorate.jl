# ORIGINAL: test of packages/xpce/src/win/decorate.jl. The expected values are worked out from decorate.c (no xpce runs here). The
# scroll bars are records whose margin is their distance.
include("booted_windows.jl")

standin(:getMarginScrollBar, sb -> X.ScrollBar(sb).distance)
note(:placeScrollBar, true)
function bar(orientation, margin)
    sb = record(X.ScrollBar, :ClassScrollBar)
    sb.orientation, sb.distance, sb.displayed = orientation, int(margin), X.OFF
    sb.request_compute = X.NIL
    return sb
end
function decorated()
    sw = plain_window()
    X.setArea(sw.area, int(10), int(20), X.DEFAULT, X.DEFAULT)
    return sw, held(X.WindowDecorator(new(:ClassWindowDecorator, sw)))
end
function margins(dw)
    r = [Ref{X.PceInt}(X.ZERO) for _ in 1:4]
    X.compute_margins_window_decorator(dw, r...)
    return [X.valInt(m[]) for m in r]                      # left, top, right, bottom
end

@testset "decorate a window" begin                         # decorate.c initialiseWindowDecorator, window.c decorateWindow
    sw, dw = decorated()
    @test dw.window == sw && sw.decoration == dw && sw.device == dw
    @test numbers(dw.area) == (10, 20, 200, 100) && numbers(sw.area) == (0, 0, 200, 100)
    @test X.getUserWindowWindowDecorator(dw) == sw == X.getUserWindow(dw)
    @test X.getUserWindow(sw) == sw && X.isNil(dw.label_text)
    @test X.getLabelWindowDecorator(dw) === nothing
end

@testset "scroll bars and margins" begin                   # decorate.c getScrollbars, compute_margins, rearrange
    sw, dw = decorated()
    @test X.getScrollbarsWindowDecorator(dw) == X.NAME_none && margins(dw) == [0, 0, 0, 0]
    X.@assign dw vertical_scrollbar bar(X.NAME_vertical, -15)
    @test X.getScrollbarsWindowDecorator(dw) == X.NAME_vertical &&
        margins(dw) == [15, 0, 0, 0]
    X.@assign dw horizontal_scrollbar bar(X.NAME_horizontal, 12)
    @test X.getScrollbarsWindowDecorator(dw) == X.NAME_both && margins(dw) == [15, 0, 0, 12]
    drawn()
    @test X.rearrangeWindowDecorator(dw) && numbers(sw.area) == (15, 0, 185, 88)
    @test isempty(noted("placeScrollBar"))                 # neither is displayed
    dw.vertical_scrollbar.displayed = X.ON
    X.rearrangeWindowDecorator(dw)
    @test noted("placeScrollBar") == [(:placeScrollBar, dw.vertical_scrollbar, X.DEFAULT)]
    X.@assign dw vertical_scrollbar bar(X.NAME_vertical, 9)
    X.@assign dw horizontal_scrollbar bar(X.NAME_horizontal, -7)
    @test margins(dw) == [0, 7, 9, 0]
    X.@assign dw vertical_scrollbar X.NIL
    @test X.getScrollbarsWindowDecorator(dw) == X.NAME_horizontal
end

@testset "a wheel without a vertical scroll bar" begin     # window.c postEventWindow, xpce f7b5ecef4
    sw, dw = decorated()
    note(:mapWheelMouseEvent, true)
    standin(:eventFixedWindow, (w, ev) -> false)
    standin(:getDisplayGraphical, gr -> nothing)           # as test_window.jl: C has a display or none, never @nil
    ev = event(X.NAME_wheel)
    @test X.isNil(dw.vertical_scrollbar)
    drawn()
    @test X.postEventWindow(dw, ev)
    @test noted("mapWheelMouseEvent") == [(:mapWheelMouseEvent, ev, dw)]   # the window itself
end

@testset "the wanted size" begin                           # decorate.c requestGeometryWindowDecorator
    sw, dw = decorated()
    X.@assign dw vertical_scrollbar bar(X.NAME_vertical, -15)
    X.@assign dw horizontal_scrollbar bar(X.NAME_horizontal, 12)
    @test X.requestGeometryWindowDecorator(dw, X.DEFAULT, X.DEFAULT, int(100), int(50))
    @test numbers(dw.area) == (10, 20, 115, 62) && numbers(sw.area) == (15, 0, 100, 50)
    X.tileWindow(dw, X.DEFAULT)
    drawn()
    @test X.requestGeometryWindow(sw, X.DEFAULT, X.DEFAULT, int(80), X.DEFAULT)
    @test dw.tile.idealWidth == int(95) && dw.tile.idealHeight == int(62)
end

@testset "the label" begin                                 # decorate.c label_markup
    text(fmt, args...) =
        str(X.label_markup(X.CharArray(name(fmt)), length(args), X.PceAny[args...]))
    @test text("plain") == "plain"
    @test text("a<b & %d", int(3)) == "a&lt;b &amp; 3"
end

@testset "free the decorator" begin                        # decorate.c unlinkWindowDecorator
    sw, dw = decorated()
    @test X.unlinkWindowDecorator(dw) && X.isFreedObj(sw) && X.isNil(dw.window)
    @test X.layoutDialogWindowDecorator(dw, X.DEFAULT, X.DEFAULT, X.DEFAULT)
end
