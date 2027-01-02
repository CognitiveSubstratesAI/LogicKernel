# ORIGINAL: test of packages/xpce/src/sdl/sdldraw.jl. It draws on image surfaces of
# Cairo and reads their pixels; the expected values are read from the C, whose lines are named. Without Cairo only the state is
# tested, and that is said.
using Test
using Libdl
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

const HAVE_CAIRO = Libdl.dlopen(X.libcairo; throw_error=false) !== nothing
HAVE_CAIRO || @info "test_sdldraw.jl: $(X.libcairo) is not installed, drawing is not tested"
HAVE_CAIRO || @testset "SKIPPED, no Cairo: drawing" begin
    @test_skip HAVE_CAIRO                  # a row of the summary, so the run shows what was left out
end

# no display: d_surface() takes the branch of an image offscreen (sdldraw.c:479-484)
foreach(Base.delete_method, methods(X.CurrentDisplay))
@eval X CurrentDisplay(args...) = nothing

const RED = X.Colour(X.newObject(X.GD.ClassColour, X.NAME_red))
surface(w, h) = X.cairo_image_surface_create(X.CAIRO_FORMAT_ARGB32, w, h)
"The pixel at x, y (from 0) of a Cairo image surface."
function pixel(s, x, y)
    X.cairo_surface_flush(s)
    data = @ccall X.libcairo.cairo_image_surface_get_data(s::Ptr{Cvoid})::Ptr{UInt8}
    stride = @ccall X.libcairo.cairo_image_surface_get_stride(s::Ptr{Cvoid})::Cint
    return unsafe_load(Ptr{UInt32}(data + y * stride + 4x))
end
"The dash pattern of the context."
function dashes(cr)
    n = @ccall X.libcairo.cairo_get_dash_count(cr::Ptr{Cvoid})::Cint
    list, offset = zeros(n), Ref(0.0)
    @ccall X.libcairo.cairo_get_dash(
        cr::Ptr{Cvoid}, list::Ptr{Cdouble}, offset::Ptr{Cdouble}
    )::Cvoid
    return list, offset[]
end
paint() = (X.pce_cairo_set_source_color(X.CR(), RED); X.cairo_paint(X.CR()))
context() = X.S_sdldraw.context

@testset "state (sdldraw.c:176-200, 316-336, 907-912, 1064-1203)" begin
    X.resetDraw()
    @test context().dash === nothing && context().open == 0
    X.reset_context()
    @test context().dash == X.NAME_none && X.isNil(context().stroke_paint)
    X.d_offset(3, 4)
    X.r_offset(10, 20)
    @test (context().offset_x, context().offset_y) == (13, 24)
    @test X.InvTranslate(14, 26) == (1, 2)
    @test X.r_thickness(2.0) == 0.0 && X.r_thickness(1.0) == 2.0
    X.r_thickness(2.0)
    # SYNC 11.0.4: cab68f5a8
    @test X.FloatArea(10, 20, 30, 40) == (11.0, 21.0, 28.0, 38.0)             # sdldraw.c:102-112: _lw is half the pen

    state = X.fill_state(0, 0)
    offset = X.newObject(X.GD.ClassPoint, X.toInt(5), X.toInt(6))
    X.r_filloffset(offset, 100, 200, state)
    @test (context().fill_origin_x, context().fill_origin_y) == (105, 206)
    X.r_fillrestore(state)
    @test (context().fill_origin_x, context().fill_origin_y) == (0, 0)
    X.r_filloffset(X.NIL, 100, 200, state)
    @test context().fill_origin_x == 0
end

@testset "colours (sdldraw.c:1038-1172)" begin
    X.reset_context()
    a, b, c = X.NAME_red, X.NAME_green, X.NAME_blue       # any object will do: they are only kept
    X.r_default_colour(a)
    @test X.r_current_colour() == a && context().default_colour == a
    @test X.r_colour(b) == a && X.r_current_colour() == b
    X.r_colour(X.DEFAULT)
    @test X.r_current_colour() == a
    @test X.r_background(c) === nothing && X.r_background(X.DEFAULT) == c
    @test context().background == c

    X.r_fillpattern(X.DEFAULT, X.NAME_foreground)
    @test context().fill == a
    X.r_fillpattern(X.NAME_background, X.NAME_foreground)
    @test context().fill == c
    X.r_fillpattern(X.NAME_current, X.NAME_foreground)
    @test context().fill == c
    X.r_fillpattern(b, X.NAME_foreground)
    @test context().fill == b

    ctx = X.colour_context(nothing, nothing, 0)
    X.r_fix_colours(b, X.NIL, ctx)
    @test X.r_current_colour() == b && context().background == c &&
        context().fixed_colours == 1
    @test X.r_colour(a) == b && X.r_current_colour() == b
    @test X.r_background(a) == c && context().background == c
    X.r_fillpattern(a, X.NAME_background)
    @test context().fill == c
    inner = X.colour_context(nothing, nothing, 0)
    X.r_fix_colours(a, a, inner)
    @test context().fixed_colours == 2 && X.r_current_colour() == b
    X.r_unfix_colours(inner)
    @test context().fixed_colours == 1
    X.r_unfix_colours(ctx)
    @test context().fixed_colours == 0 && X.r_current_colour() == a

    X.r_swap_background_and_foreground()
    @test X.r_current_colour() == c && context().background == a
    X.reset_context()
end

@testset "tables and areas (sdldraw.c:259-291, 690-706, 929-953)" begin
    @test X.blend_operator(X.NAME_multiply) == X.CAIRO_OPERATOR_MULTIPLY
    @test X.blend_operator(X.NAME_add) == X.CAIRO_OPERATOR_ADD
    @test X.blend_operator(X.NAME_red) == X.CAIRO_OPERATOR_OVER
    @test X.named_dash(X.NAME_dashdot).dash_list == [7.0, 3.0, 1.0, 7.0]
    @test all(d -> d.dash_list_length == length(d.dash_list), X.dash_patterns)
    a = X.iarea(0, 0, 10, 10)
    X.intersection_iarea(a, X.iarea(4, 6, 20, 2))
    @test (a.x, a.y, a.w, a.h) == (4, 6, 6, 2)
    X.intersection_iarea(a, X.iarea(50, 50, 5, 5))
    @test (a.x, a.y, a.w, a.h) == (50, 50, 0, 0)
end

@testset "buffer_write (sdldraw.c:553-572)" begin
    buf, bytes = X.d_buffer(), rand(UInt8, 5000)
    write(n) = GC.@preserve buf bytes X.buffer_write(
        pointer_from_objref(buf), pointer(bytes), Cuint(n)
    )
    @test write(5000) == X.CAIRO_STATUS_SUCCESS
    @test (buf.size, buf.allocated) == (5000, 8192)
    write(3192)
    @test (buf.size, buf.allocated) == (8192, 8192)
    write(1)
    @test (buf.size, buf.allocated) == (8193, 16384)
    @test buf.data[1:8193] == [bytes; bytes[1:3192]; bytes[1]]
    # a chunk below twice the room, but what is held and the chunk together above it: the room doubles once more
    buf = X.d_buffer()
    write(4000)
    write(5000)
    @test (buf.size, buf.allocated, length(buf.data)) == (9000, 16384, 16384)
end

if HAVE_CAIRO
    @testset "clips (sdldraw.c:611-688)" begin
        X.reset_context()
        s = surface(20, 20)
        @test X.d_surface(s, 0, 0, 20, 20)
        @test context().colour == X.GD.BLACK_COLOUR &&
            context().background == X.GD.WHITE_COLOUR
        @test X.isNil(context().display) && context().open == 1
        X.d_clip(2, 2, 10, 10)
        X.d_offset(1, 0)
        X.d_clip(12, 12, -10, -6)                         # kernel.h:1880: x += w+1, so 3, 7, 10, 6; one to the right
        @test X.d_clip_depth() == 2
        paint()
        X.d_clip_restore(0)
        @test X.d_clip_depth() == 0
        X.d_clip_done()                                   # nothing to undo
        @test X.d_clip_depth() == 0
        @test pixel(s, 4, 7) == 0xffff0000 && pixel(s, 11, 11) == 0xffff0000
        @test pixel(s, 3, 7) == 0 && pixel(s, 4, 6) == 0 && pixel(s, 12, 11) == 0
        X.d_done()
        @test context().cr == C_NULL && context().open == 0
        X.cairo_surface_destroy(s)
    end

    @testset "nested contexts (sdldraw.c:135-145, 637-652)" begin
        s, t = surface(4, 4), surface(4, 4)
        X.d_surface(s, 0, 0, 4, 4)
        X.d_offset(7, 7)
        outer = X.CR()
        X.d_surface(t, 0, 0, 4, 4)
        @test X.CR() != outer && context().offset_x == 0
        paint()
        X.d_done()
        @test X.CR() == outer && context().offset_x == 7
        X.d_done()
        @test pixel(s, 1, 1) == 0 && pixel(t, 1, 1) == 0xffff0000
        X.cairo_surface_destroy(s)
        X.cairo_surface_destroy(t)
    end

    @testset "transform and group (sdldraw.c:210-309)" begin
        s = surface(20, 20)
        X.d_surface(s, 0, 0, 20, 20)
        X.d_offset(3, 5)
        t = X.newObject(X.GD.ClassTransform)
        saved = X.r_transform_save(0, 0)
        X.r_push_transform(t, saved)
        @test (saved.saved_offset_x, saved.saved_offset_y) == (3, 5)
        @test (context().offset_x, context().offset_y) == (0, 0)
        X.d_clip(0, 0, 2, 2)                              # the offset is in the matrix: 3, 5
        X.r_push_group()
        paint()
        X.r_pop_group_with_alpha(7.0)                     # clamped to 1
        X.d_clip_done()
        X.r_pop_transform(saved)
        @test (context().offset_x, context().offset_y) == (3, 5)
        @test pixel(s, 3, 5) == 0xffff0000 && pixel(s, 4, 6) == 0xffff0000
        @test pixel(s, 2, 5) == 0 && pixel(s, 5, 6) == 0
        X.r_push_group()
        paint()
        X.r_pop_group_blend(-1.0, X.NAME_normal)          # clamped to 0
        @test pixel(s, 10, 10) == 0
        X.d_done()
        X.cairo_surface_destroy(s)
    end

    @testset "dashes (sdldraw.c:929-1027)" begin
        s = surface(4, 4)
        X.d_surface(s, 0, 0, 4, 4)
        X.r_dash(X.NAME_dashdot)
        @test dashes(X.CR()) == ([7.0, 3.0, 1.0, 7.0], 0.0)
        @test context().dash == X.NAME_dashdot && X.isNil(context().stroke_paint)
        X.d_clip(0, 0, 2, 2)
        X.r_dash(X.NAME_dotted)
        X.d_clip_done()                                   # sets the texture again
        @test dashes(X.CR())[1] == [1.0, 2.0] && context().texture == X.NAME_dotted
        X.r_dash(X.NAME_none)
        @test isempty(dashes(X.CR())[1])
        X.d_done()
        X.cairo_surface_destroy(s)
    end

    @testset "d_init_surface (sdldraw.c:154-173)" begin
        s = surface(3, 3)
        X.d_init_surface(s, X.NIL)
        @test pixel(s, 1, 1) == 0
        X.d_init_surface(s, RED)
        @test pixel(s, 0, 0) == pixel(s, 2, 2) == 0xffff0000
        X.cairo_surface_destroy(s)
    end

    @testset "documents (sdldraw.c:503-606)" begin
        buf = X.d_buffer()
        @test X.d_svg_buffer(buf, 20, 10, 2.0)
        @test context().type == X.DCTX_FILE && X.isNil(context().display)
        dx, dy = Ref(1.0), Ref(1.0)
        X.cairo_user_to_device_distance(X.CR(), dx, dy)
        @test (dx[], dy[]) == (2.0, 2.0)
        X.d_clip(0, 0, 5, 5)
        paint()
        X.d_clip_done()
        X.d_done()
        text = String(buf.data[1:(buf.size)])
        @test startswith(text, "<?xml") && endswith(text, "</svg>\n")
        @test occursin(r"width=\"40(px)?\" height=\"20(px)?\"", text)
        mktempdir() do dir
            file = joinpath(dir, "a.pdf")
            @test X.d_pdf(file, 20, 10, 1.0)
            X.d_done()
            @test read(file, 5) == b"%PDF-"
        end
        # graphical.c:3538, window.c:1697: nameToFN() is NULL for a name the locale cannot write, and cairo takes a
        # NULL name as "draw, write nothing"; ->pdf and ->svg answer true in swipl-devel af9e2e7e under LC_ALL=C
        for open_ in (X.d_pdf, X.d_svg)
            @test open_(nothing, 20, 10, 1.0)
            X.d_done()
        end
    end
end

# ── sdldraw.c from line 1205 on ─────────────────────────────────────────────────────────────────────────

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)
const BLUE = X.Colour(new(:ClassColour, X.NAME_blue))
const RED_PX, BLUE_PX, BLACK_PX, WHITE_PX = 0xffff0000, 0xff0000ff, 0xff000000, 0xffffffff
"What `f` draws on an empty surface with the pen: a function that reads the pixels."
function drawing(f; pen=0.0, w=20, h=20)
    s = surface(w, h)
    X.d_surface(s, 0, 0, w, h)
    X.r_thickness(pen)
    f()
    X.d_done()
    px = [pixel(s, x, y) for x in 0:(w - 1), y in 0:(h - 1)]
    X.cairo_surface_destroy(s)
    return (x, y) -> px[x + 1, y + 1]
end
points(xy...) =
    X.Chain(new(:ClassChain, (new(:ClassPoint, int(x), int(y)) for (x, y) in xy)...))
text(s) = X.StringObj(X.CtoString(s)).data

@testset "box_blur_line (sdldraw.c:1431-1452)" begin
    tmp = zeros(UInt8, 5)
    line = UInt8[0, 0, 9, 0, 0]
    GC.@preserve line X.box_blur_line(pointer(line), 5, 1, 1, tmp)
    @test line == [0, 3, 3, 3, 0]      # (sum + 1) / 3
    line = UInt8[9, 7, 0, 7, 0, 7]     # every second byte
    GC.@preserve line X.box_blur_line(pointer(line), 3, 2, 1, tmp)
    @test line == [3, 7, 3, 7, 0, 7]
    line = UInt8[0, 0, 5, 0, 0]        # (5 + 1) / 3 is 2: the sum is rounded (C 1447)
    GC.@preserve line X.box_blur_line(pointer(line), 5, 1, 1, tmp)
    @test line == [0, 2, 2, 2, 0]
end

@testset "geometry (sdldraw.c:1836-1849, 2123-2167, 2455-2467, 2535-2549)" begin
    c = X.path_round_corner(10.0, 0.0, 0.0, 0.0, 0.0, 10.0, 2.0)
    # the tangent of 45 degrees is not exactly 1 in floating point
    @test all(
        isapprox.(
            (c.t1x, c.t1y, c.t2x, c.t2y, c.cx, c.cy, c.r), (2, 0, 0, 2, 2, 2, 2); atol=1e-9
        )
    )
    @test c.negative
    @test isapprox(
        X.path_round_corner(10.0, 0.0, 0.0, 0.0, 0.0, 10.0, 100.0).r, 5; atol=1e-9
    )      # half an edge
    @test X.path_round_corner(-10.0, 0.0, 0.0, 0.0, 10.0, 0.0, 2.0) === nothing
    @test X.path_round_corner(0.0, 0.0, 0.0, 0.0, 10.0, 0.0, 2.0) === nothing
    ext = [0.0, 0.0, -1.0, -1.0]
    X.union_extents(ext, 3.0, 3.0, 3.0, 3.0)
    @test ext == [0, 0, -1, -1]
    X.union_extents(ext, 3.0, 4.0, 5.0, 6.0)
    X.union_extents(ext, 4.0, 1.0, 9.0, 5.0)
    @test ext == [3, 1, 9, 6]
    @test X.distance_segment_point(0.0, 0.0, 10.0, 0.0, 5.0, 3.0) == 3
    @test X.distance_segment_point(0.0, 0.0, 10.0, 0.0, 13.0, 4.0) == 5
    @test X.distance_segment_point(1.0, 1.0, 1.0, 1.0, 4.0, 5.0) == 5
end

@testset "lines of a text (sdldraw.c:4096-4145, 4240-4255, 4364-4381)" begin
    sizes(s, max=200) = [l.text.s_size for l in X.str_break_into_lines(text(s), max)]
    @test sizes("") == [0]
    @test sizes("ab\ncde") == [2, 3]
    @test sizes("ab\n") == [2, 0] && sizes("\n\nx") == [0, 0, 1]
    @test sizes("a\nb\nc", 2) == [1, 1]
    second = X.str_break_into_lines(text("ab\ncde"), 200)[2].text
    @test X.str_fetch(second, 0) == UInt32('c')
    @test X.accelerator_index(text("Switch to buffer"), Int('t')) == 7
    @test X.accelerator_index(text("atT"), Int('t')) == 2
    @test X.accelerator_index(text("bat"), Int('t')) == 2
    @test X.accelerator_index(text("bat"), Int('x')) == -1
    @test X.text_decoration(X.NIL)[1] == X.text_decoration(X.OFF)[1] == false
    @test X.text_decoration(X.NAME_dotted) == (true, X.ON, X.NAME_dotted)
    @test X.text_decoration(X.ON) == (true, X.ON, X.NAME_none)
end

if HAVE_CAIRO
    # A pixel is wholly inside or outside of these shapes, so its value is exact; where a line runs through it, only that it is
    # painted is tested.
    @testset "boxes (sdldraw.c:1205-1430)" begin
        for (x, y, w, h) in ((2, 3, 10, 8), (11, 10, -10, -8))
            px = drawing(() -> X.r_box(x, y, w, h, 0, RED))
            @test px(2, 3) == px(11, 10) == RED_PX && px(1, 3) == px(12, 10) == 0
        end
        px = drawing(() -> X.r_box(2, 3, 10, 8, 0, RED); pen=2.0)
        @test px(2, 6) == BLACK_PX && px(6, 6) == RED_PX
        @test drawing(() -> X.r_box(2, 3, 10, 8, 4, RED))(2, 3) == 0
        px = drawing(() -> X.r_smooth_box(2, 3, 10, 8, 0, RED); pen=1.0)
        @test px(2, 3) == px(11, 10) == BLACK_PX && px(3, 4) == RED_PX &&
            px(1, 3) == px(12, 10) == 0
        px = drawing(() -> X.r_smooth_box(2, 3, 10, 8, 4, RED); pen=1.0)
        @test px(2, 3) == 0 && px(6, 6) == RED_PX
        @test drawing(() -> X.r_smooth_box(2, 3, 1, 8, 0, RED); pen=1.0)(2, 3) == 0

        frame(outside) =
            drawing(() -> (paint(); X.r_rounded_frame(0, 0, 20, 20, 5, outside)))
        @test frame(X.DEFAULT)(0, 0) == 0 && frame(X.DEFAULT)(10, 10) == RED_PX
        @test frame(X.NIL)(0, 0) == RED_PX && frame(BLUE)(0, 0) == BLUE_PX
        @test drawing(() -> X.r_rounded_frame(0, 0, 20, 20, 0, X.NIL); pen=1.0)(0, 0) ==
            BLACK_PX
        px = drawing(() -> (paint(); X.r_clear_outside(0, 0, 20, 20, 5, 5, 10, 10, 0)))
        @test px(5, 5) == px(14, 14) == RED_PX && px(4, 4) == px(15, 15) == 0
        # a radius over half the width or the height is cut to it: the path stays in the rectangle
        for (w, h) in ((10, 30), (30, 10))
            r = [Ref(0.0) for _ in 1:4]
            drawing(; w=40, h=40) do
                X.my_cairo_rounded_rectangle(X.CR(), 2, 2, w, h, 100, false)
                X.cairo_path_extents(X.CR(), r...)
            end
            @test all(isapprox.(getindex.(r), [2, 2, 2 + w, 2 + h]; atol=0.1))
        end
    end

    # SYNC 11.0.4: cab68f5a8
    @testset "pens (sdldraw.c crisp_edges; tests/test_cairo_render.pl, pens)" begin
        s = surface(4, 4)
        cr = X.cairo_create(s)
        crisp(pen=1.0) = X.crisp_edges(cr, pen)
        function scaled(f)
            X.cairo_save(cr)
            f()
            answer = crisp()
            X.cairo_restore(cr)
            return answer
        end
        @test crisp() && crisp(0.0) && crisp(4.0) && !crisp(2.5) && !crisp(0.5)
        @test scaled(() -> X.cairo_scale(cr, 2.0, 3.0))
        @test scaled(() -> X.cairo_translate(cr, 0.5, 0.5))              # only the scale and the rotation count
        @test !scaled(() -> X.cairo_scale(cr, 0.5, 1.0)) &&
            !scaled(() -> X.cairo_scale(cr, 1.0, 1.5)) &&
            !scaled(() -> X.cairo_scale(cr, -1.0, 1.0))
        @test !scaled(() -> X.cairo_rotate(cr, 0.1))
        X.cairo_destroy(cr)
        X.cairo_surface_destroy(s)

        dark(px, xy) = [p for p in 0:99 if (px(xy(p)...) >> 16) & 0xff < 200]
        white() = X.r_box(0, 0, 100, 100, 0, X.Colour(new(:ClassColour, X.NAME_white)))
        function a_box(pen, w, h)
            b = X.Box(new(:ClassBox, int(w), int(h)))
            X.penGraphical(b, pen)
            X.setGraphical(b, int(10), int(10), X.DEFAULT, X.DEFAULT)
            return () -> (white(); X.RedrawAreaBox(b, b.area))
        end
        # fractional_pen: a pen of 0.5 is not truncated to 0
        ys = dark(drawing(a_box(X.toNum(0.5), 40, 30); w=100, h=100), y -> (25, y))
        @test 10 in ys && 39 in ys
        # thick_pen_inside: a thick pen stays inside the area of the box
        xs = dark(drawing(a_box(int(4), 40, 30); w=100, h=100), x -> (x, 25))
        @test all(x -> 10 <= x <= 49, xs) && filter(x -> x <= 19, xs) == [10, 11, 12, 13]
        # scaled_box: a box that is scaled down keeps all its edges
        paint_box = a_box(int(1), 100, 60)
        function small()
            white()
            X.cairo_translate(X.CR(), 6.0, 6.0)
            X.cairo_scale(X.CR(), 0.4, 0.4)
            X.r_thickness(1.0)
            return X.r_box(10, 10, 100, 60, 0, X.NIL)
        end
        px = drawing(small; w=100, h=100)
        @test length(dark(px, y -> (20, y))) == length(dark(px, x -> (x, 20))) == 2
    end

    @testset "shadows (sdldraw.c:1454-1575)" begin
        shadow(blur, spread) =
            new(:ClassShadow, int(3), int(4), int(blur), RED, int(spread))
        px = drawing(() -> X.r_drop_shadow(shadow(0, 0), X.NAME_box, 2, 2, 6, 6, 0))
        @test px(10, 11) == px(8, 6) == RED_PX            # 5, 6 to 11, 12 without the box
        @test px(7, 7) == 0 && px(11, 11) == 0
        @test drawing(() -> X.r_drop_shadow(shadow(0, 1), X.NAME_box, 2, 2, 6, 6, 0))(
            11, 11
        ) == RED_PX
        px = drawing(() -> X.r_drop_shadow(shadow(4, 0), X.NAME_box, 2, 2, 6, 6, 0))
        @test 0 < px(11, 11) >> 24 < 255 && px(7, 7) == 0
        @test drawing(() -> X.r_drop_shadow(shadow(0, 0), X.NAME_ellipse, 2, 2, 6, 6, 0))(
            10, 11
        ) != RED_PX
    end

    @testset "elevations (sdldraw.c:1586-2075)" begin
        elevation(height) = X.Elevation(
            new(
                :ClassElevation, X.NIL, int(height), RED, X.GD.WHITE_COLOUR,
                X.GD.BLACK_COLOUR, X.CtoName("3d"), BLUE
            )
        )
        sides(px) = (px(6, 2), px(2, 6), px(6, 11), px(11, 6))              # top, left, bottom, right
        up, down = (WHITE_PX, WHITE_PX, BLACK_PX, BLACK_PX),
        (BLACK_PX, BLACK_PX, WHITE_PX, WHITE_PX)
        for (height, raised, colours, fill) in
            ((2, true, up, RED_PX), (2, false, down, BLUE_PX), (-2, true, down, RED_PX))
            px = drawing(() -> X.r_3d_box(2, 2, 10, 10, 0, elevation(height), raised))
            @test sides(px) == colours && px(6, 6) == fill && px(1, 6) == 0
        end
        px = drawing(() -> X.r_3d_box(2, 2, 10, 10, 4, elevation(2), true))
        @test px(2, 2) == 0 && px(6, 2) == WHITE_PX && px(6, 11) == BLACK_PX

        s = [X.isegment(2, 3, 8, 3), X.isegment(8, 3, 8, 9), X.isegment(8, 9, 14, 9)]
        px = drawing(() -> X.r_3d_segments(2, s, elevation(1), 0))
        @test px(5, 3) != 0 && px(8, 6) != 0 && px(12, 9) == 0              # the third is not drawn
        @test px(8, 2) != 0            # the corner of one line; two lines would leave it empty
        # light takes the relief colour (white), else the shadow colour (black)
        lit = drawing(() -> X.r_3d_segments(2, s, elevation(1), 1))
        @test px(5, 3) & 0x00ffffff == 0 && lit(5, 3) & 0x00ffffff != 0
        seen, old = String[], X.GD.TheCallbackFunctions.vCprintf
        X.GD.TheCallbackFunctions.vCprintf = (fmt, args) -> (push!(seen, fmt); nothing)
        try
            X.debugSubjectPce(X.GD.PCE, X.NAME_draw)
            drawing(() -> X.r_3d_segments(2, s, elevation(1), 0))
        finally
            X.nodebugSubjectPce(X.GD.PCE, X.NAME_draw)
            X.debuggingPce(X.GD.PCE, X.OFF)
            X.GD.TheCallbackFunctions.vCprintf = old
        end
        @test "Drawing %d segments with %s (pen=%.1f)\n" in seen              # sdldraw.c:1587

        X.reset_context()
        e = X.Elevation(
            new(
                :ClassElevation,
                X.NIL,
                int(1),
                X.NAME_reduced,
                X.DEFAULT,
                X.DEFAULT,
                X.CtoName("3d"),
                X.DEFAULT
            )
        )
        @test !X.r_elevation_fillpattern(e, true)         # no background to reduce
        X.r_background(BLUE)
        @test X.r_elevation_fillpattern(e, true) &&
            context().fill == X.getReduceColour(BLUE, X.DEFAULT)
        X.reset_context()
    end

    @testset "arcs and lines (sdldraw.c:1859-2075)" begin
        px = drawing(() -> X.r_ellipse(2, 2, 12, 12, RED))
        @test px(8, 8) == RED_PX && px(2, 2) == 0
        arc(size, close) = drawing(() -> X.r_arc(2, 2, 12, 12, 0, size, close, RED))
        px = arc(90, X.NAME_pieSlice)                     # counter clockwise: the upper right quarter
        @test px(10, 6) == RED_PX && px(6, 6) == px(10, 10) == 0
        px = arc(-90, X.NAME_pieSlice)
        @test px(10, 10) == RED_PX && px(10, 6) == 0
        px = arc(90, X.NAME_chord)
        @test px(11, 4) != 0 && px(9, 6) == 0
        # with a pen the chord itself is stroked: pixel 10,4 has its centre on it
        px = drawing(() -> X.r_arc(2, 2, 12, 12, 0, 90, X.NAME_chord, RED); pen=2.0)
        @test px(10, 4) == BLACK_PX
        line(f) = drawing(() -> (X.r_colour(RED); X.d_offset(1, 0); f()); pen=2.0)
        px = line(() -> X.r_line(2, 5, 10, 5))
        @test px(3, 4) == px(10, 5) == RED_PX && px(2, 4) == px(11, 5) == 0
        start = X.fpoint(2, 5)
        px = line(() -> X.r_bezier(start, X.fpoint(4, 5), X.fpoint(8, 5), X.fpoint(10, 5)))
        @test px(3, 4) == px(10, 5) == RED_PX && start.x == 2
        corner = [X.fpoint(2, 2), X.fpoint(12, 2), X.fpoint(12, 12)]
        @test line(() -> X.r_polygon(corner, 3, false))(8, 7) == 0
        @test line(() -> X.r_polygon(corner, 3, true))(8, 7) != 0
    end

    @testset "paths (sdldraw.c:2081-2660)" begin
        square = points((0, 0), (10, 0), (10, 10), (0, 10))
        # a move point starts a new run (C 2094), any other point goes on with a line
        moved = points((0, 0), (10, 0))
        X.appendChain(moved, new(:ClassMovePoint, int(5), int(5)))
        X.appendChain(moved, new(:ClassPoint, int(7), int(5)))
        @test [n.kind for n in X.path_nodes(moved, false, 0.0, 0.0)] ==
            [X.PN_MOVE, X.PN_LINE, X.PN_MOVE, X.PN_LINE]
        area(ch, closed, pen; radius=0) = begin
            r = [Ref(0.0) for _ in 1:4]
            if X.r_path_extents(ch, radius, closed, pen, X.NAME_none, r...)
                getindex.(r)
            else
                nothing
            end
        end
        @test area(square, true, 0) == [0, 0, 10, 10]
        @test area(square, true, 2) == [-1, -1, 11, 11]
        @test area(points(), true, 1) === nothing
        curve = points((0, 0))
        X.appendChain(
            curve,
            new(
                :ClassCurvePoint, int(10), int(0), new(:ClassPoint, int(5), int(10)), X.NIL
            )
        )
        @test isapprox(area(curve, false, 0)[4], 5; atol=0.1)               # 0.1 is Cairo's tolerance for curves
        for (sweep, y1, y2) in ((X.ON, -5, 0), (X.OFF, 0, 5))
            arc = points((0, 0))
            X.appendChain(
                arc,
                new(:ClassArcPoint, int(10), int(0), int(5), int(5), int(0), X.OFF, sweep)
            )
            @test all(isapprox.(area(arc, false, 0), [0, y1, 10, y2]; atol=0.1))
        end

        hit(ch, rule, area, tolerance, x, y; radius=0) =
            X.r_path_hit(ch, radius, true, rule, area, tolerance, x, y)
        @test hit(square, X.NAME_winding, true, 0, 5, 5) &&
            !hit(square, X.NAME_winding, false, 1, 5, 5)
        @test hit(square, X.NAME_winding, false, 1, 5, 0.5) &&
            !hit(square, X.NAME_winding, false, 1, 5, 1.5)
        @test hit(square, X.NAME_winding, true, 0, 0.5, 0.5) &&
            !hit(square, X.NAME_winding, true, 0, 0.5, 0.5; radius=4)
        nested = points((0, 0), (20, 0), (20, 20), (0, 20))
        X.appendChain(nested, new(:ClassMovePoint, int(5), int(5)))
        foreach(
            p -> X.appendChain(nested, new(:ClassPoint, int(p[1]), int(p[2]))),
            ((15, 5), (15, 15), (5, 15))
        )
        @test hit(nested, X.NAME_winding, true, 0, 10, 10) &&
            !hit(nested, X.NAME_evenOdd, true, 0, 10, 10)

        @test X.r_path_distance(square, 0, true, 5, -3) == 3
        @test X.r_path_distance(square, 0, true, 1, 5) == 1 &&
            X.r_path_distance(square, 0, false, 1, 5) == 5
        @test X.r_path_distance(points(), 0, true, 1, 5) == -1
        r = [Ref(0.0) for _ in 1:4]
        @test X.r_path_end(square, 0, false, true, r...) && getindex.(r) == [0, 0, 10, 0]
        @test X.r_path_end(square, 0, false, false, r...) && getindex.(r) == [0, 10, 10, 10]
        @test !X.r_path_end(points((1, 1), (1, 1)), 0, false, true, r...)

        px = drawing(() -> X.r_path(square, 3, 4, 0, true, RED, X.NAME_winding))
        @test px(3, 4) == px(12, 13) == RED_PX && px(2, 4) == px(13, 13) == 0
        px = drawing(
            () -> (
                X.r_clip_path(square, 3, 4, 0, true, X.NAME_winding);
                paint();
                X.d_clip_done();
                X.r_line(0, 0, 1, 1)
            )
        )
        @test px(3, 4) == RED_PX && px(2, 4) == 0
    end

    @testset "filling and pixels (sdldraw.c:2670-2990)" begin
        px = drawing(() -> (X.r_colour(RED); X.r_fill(2, 3, 4, 5, X.DEFAULT)))
        @test px(2, 3) == px(5, 7) == RED_PX && px(6, 7) == 0
        px = drawing(() -> (paint(); X.r_fill(2, 3, 4, 5, X.NIL); X.r_clear(10, 10, 2, 2)))
        @test px(2, 3) == 0 && px(6, 7) == RED_PX && px(11, 11) == WHITE_PX
        px = drawing(
            () -> (
                X.r_fillpattern(RED, X.NAME_foreground);
                X.r_fill_triangle(0, 0, 20, 0, 0, 20)
            )
        )
        @test px(3, 3) == RED_PX && px(15, 15) == 0
        px = drawing(
            function ()
                @test X.r_pixel(3, 4, RED) && X.r_get_pixel(3, 4) == X.RGBA(255, 0, 0, 255)
                @test X.r_pixel(5, 5, X.ON) && X.r_pixel(6, 5, X.OFF)
                @test !X.r_pixel(20, 0, RED) && !X.r_pixel(0, -1, RED) &&
                    X.r_get_pixel(-1, 0) == 0
            end
        )
        @test px(3, 4) == RED_PX && px(5, 5) == BLACK_PX && px(6, 5) == WHITE_PX

        s = surface(4, 1)
        X.cairo_surface_flush(s)
        data = Ptr{UInt32}(X.cairo_image_surface_get_data(s))
        foreach(
            i ->
                unsafe_store!(data, (0xff000000, 0x00000000, 0x80808080, 0xffffffff)[i], i),
            1:4
        )
        X.cairo_surface_mark_dirty(s)
        t = X.recolor_bw_surface(s, BLUE, RED, false)
        @test [pixel(t, x, 0) for x in 0:3] == [BLUE_PX, 0, 0x80800000, RED_PX]
        X.cairo_surface_destroy(t)

        image = X.Image(new(:ClassImage, X.NIL, int(4), int(1), X.NAME_pixmap))
        X.ws_destroy_image(image)
        image.ws_ref = X.WsPointer{X.cairo_surface_t}(s)
        px = drawing(() -> X.r_image(image, 0, 0, 5, 6, 4, 1))
        @test px(5, 6) == BLACK_PX && px(8, 6) == WHITE_PX && px(9, 6) == px(6, 6) == 0
        # four times as big with cairo_scale() and Cairo's own filter (sdldraw.c:2937-2942): it mixes in what lies around the
        # image, which is nothing. The middle of px(0, 1) is 3/8 of a pixel of
        # the image left of the middle of its first one and 1/8 above it: 5/8 * 7/8 of the colour
        px = drawing(() -> X.r_image(image, 0, 0, 0, 0, 16, 4))
        @test px(0, 1) == 0x8b000000 && px(15, 2) == 0x8b8b8b8b
        @test px(1, 1) == 0xc3000000 && px(14, 2) == 0xc3c3c3c3                 # 7/8 * 7/8
        X.ws_destroy_image(image)
        @test image.ws_ref === nothing
    end
end

const HAVE_PANGO =
    HAVE_CAIRO && Libdl.dlopen(X.libpangocairo; throw_error=false) !== nothing
HAVE_PANGO ||
    @info "test_sdldraw.jl: $(X.libpangocairo) is not installed, text is not tested"
HAVE_PANGO || @testset "SKIPPED, no Cairo or Pango: text" begin
    @test_skip HAVE_PANGO                  # a row of the summary, so the run shows what was left out
end
if HAVE_PANGO
    f = X.FontObj(new(:ClassFont, X.NAME_sans, X.NAME_normal, int(12), X.NAME_normal))
    utf8(s) = X.stringToUTF8(X.StringObj(s).data, nothing)

    @testset "measuring (sdldraw.c:3003-3330, 4191-4215)" begin
        X.resetDraw()
        s = text("abc")
        w = X.str_width(s, 0, 3, f)
        @test w > 0 && X.str_advance(s, 0, 3, f) == w == X.str_advance_utf8("abc", 3, f)
        @test X.str_width(s, 0, 99, f) == w &&
            X.str_width(s, 2, 2, f) == X.str_width(s, 5, 9, f) == 0
        @test X.str_advance_W(UInt32['a', 'b', 'c', 'x'], 3, f) == w &&
            X.str_advance_W(UInt32[], 0, f) == 0
        @test X.str_x_to_index(s, 0, 3, f, -5, 1) == 0 &&
            X.str_x_to_index(s, 1, 3, f, -5, 1) == 1
        @test X.str_x_to_index(s, 0, 3, f, 10_000, 1) == 3 &&
            X.str_x_to_index(s, 0, 3, f, 10_000, 0) == 2
        @test X.str_x_to_index(text("éé"), 0, 2, f, 10_000, 1) == 2                   # two bytes each
        x = X.c_width(UInt32('x'), f)
        @test x == X.str_advance_utf8("x", 1, f) && X.c_width(UInt32('x'), f) == Float32(x)
        @test X.s_has_char(f, UInt32('x')) && !X.s_has_char(f, 0x110000)
        @test X.s_height(f) == X.s_ascent(f) + X.s_descent(f) > 0
        rw, rh = Ref(0), Ref(0)
        X.str_size(text("a\nbbb"), f, rw, rh)
        @test rw[] == trunc(Int, X.str_width(text("bbb"), 0, 3, f)) &&
            rh[] == trunc(Int, 2 * X.s_height(f))
        lines = X.str_break_into_lines(text("a\nbbb"), 200)
        X.str_compute_lines(lines, f, 10, 20, 100, 90, X.NAME_right, X.NAME_bottom)
        th = trunc(Int, X.s_height(f))
        @test [l.x + l.width for l in lines] == [110, 110] &&
            [l.y for l in lines] == [110 - 2th, 110 - th]
        X.str_compute_lines(lines, f, 10, 20, 100, 90, X.NAME_center, X.NAME_center)
        @test lines[2].x == 10 + div(100 - lines[2].width, 2) &&
            lines[1].y == 20 + div(91 - 2th, 2)
    end

    # SYNC 11.0.4: c162cc603
    @testset "the shared context of Pango (sdldraw.c:884-942 of 11.0.4)" begin
        font = X.FontObj(new(:ClassFont, X.NAME_sans, X.NAME_normal, int(12)))
        serial() = X.pango_context_get_serial(X.S_sdlfont.context)
        s = surface(60, 30)
        X.d_surface(s, 0, 0, 60, 30)
        show_(text; xscale=1.0) =
            X.s_print_utf8_scaled(text, ncodeunits(text), 5, 20, font, xscale)
        show_("abc")
        first_ = serial()
        show_("abc")
        show_("other")
        @test serial() == first_                          # nothing changed: nothing is shaped again
        show_("abc"; xscale=0.5)                          # in a context of its own
        @test serial() == first_
        X.cairo_translate(X.CR(), 3.0, 4.0)               # the place does not count
        show_("abc")
        @test serial() == first_
        X.cairo_scale(X.CR(), 2.0, 2.0)
        show_("abc")
        scaled = serial()
        @test scaled != first_ && X.S_sdldraw.pango_sync.xx == 2.0
        show_("abc")
        @test serial() == scaled
        X.cairo_scale(X.CR(), 1.5, 1.0)                   # the scale across alone counts
        show_("abc")
        @test serial() != scaled && X.S_sdldraw.pango_sync.xx == 3.0
        X.pango_cairo_update_context(X.CR(), X.S_sdlfont.context)   # someone else
        show_("abc")
        @test X.S_sdldraw.pango_sync.serial == serial()
        X.d_done()
        X.cairo_surface_destroy(s)
        # squeezed: narrower, and the next text is not
        ink(xscale) = begin
            px = drawing(() -> X.s_print_utf8_scaled("WWW", 3, 2, 20, font, xscale); w=90, h=30)
            maximum(x for x in 0:89, y in 0:29 if px(x, y) != 0)
        end
        whole, half = ink(1.0), ink(0.5)
        again = ink(1.0)
        println("    squeezed: whole ", whole, ", half ", half, ", again ", again)
        # how much narrower is Pango's: C lays the squeezed text out under the squeezed matrix (sdldraw.c:3383-3397), and Pango
        # 1.52 then measures "WWW" 96 units wide at 0.5 against 48, so the ink ends at 41, not at half of 49
        @test half < whole
        @test again == whole
    end

    @testset "markup (sdldraw.c:3410-3915)" begin
        @test X.markup_resolve("plain") === nothing
        @test X.markup_resolve("<span foreground='red'>x</span>") === nothing         # Pango knows it
        @test X.markup_resolve("<span foreground='pale_turquoise'>x</span>") ==
            "<span foreground='#afeeee'>x</span>"
        @test X.markup_resolve("<span size='pale_turquoise'>x</span>") === nothing
        code = X.markup_resolve("a<tt>x</tt>b")
        @test startswith(code, "a<span font_family=\"") && endswith(code, ">x</span>b")

        plain, error = Ref{Union{Nothing, X.StringObj}}(nothing),
        Ref{Union{Nothing, X.StringObj}}(nothing)
        @test X.ws_parse_markup(X.CtoString("<b>a</b>c"), plain, error)
        @test utf8(plain[]) == "ac" && error[] === nothing
        @test !X.ws_parse_markup(X.CtoString("<b>a"), nothing, error) && error[] !== nothing

        runs, count = Ref{Union{Nothing, Vector{X.markup_run}}}(nothing), Ref(0)
        @test X.ws_markup_runs(X.UTF8ToString("é<u>bc</u>d"), f, plain, runs, count)
        run = runs[][1]
        @test utf8(plain[]) == "ébcd" && count[] == 1 && (run.start, run.end_) == (1, 3)
        @test run.underline == X.ON && run.font == f && X.isDefault(run.colour)
        @test X.ws_markup_runs(
            X.CtoString("<span foreground='#ff0000'>x</span>y"), f, plain, runs, count
        )
        @test count[] == 1 && X.valInt(X.Colour(runs[][1].colour).rgba) % UInt32 == RED_PX
        @test X.ws_markup_runs(X.CtoString("abc"), f, plain, runs, count) &&
            runs[] === nothing && count[] == 0
        @test !X.ws_markup_runs(X.CtoString("<b>"), f, plain, runs, count)

        spec(width) = X.markup_spec(
            X.CtoString("a<b>b</b>"),
            f,
            width,
            X.NAME_left,
            false,
            X.NAME_none,
            0.0,
            false,
            0
        )
        w, h = Ref(0.0), Ref(0.0)
        @test X.r_markup_extents(spec(0.0), w, h) && 0 < w[] < 500 && h[] > 0
        @test X.r_markup_extents(spec(500.0), w, h) && w[] == 500
    end

    @testset "printing (sdldraw.c:3355-3400, 3917-4460)" begin
        count_px(f; colour=nothing) = begin
            px = drawing(f; w=80, h=40)
            count(
                p -> colour === nothing ? p != 0 : p == colour,
                px(x, y) for x in 0:79, y in 0:39
            )
        end
        left(f) = (
            px=drawing(f; w=80, h=40);
            findfirst(x -> any(px(x, y) != 0 for y in 0:39), 0:79)
        )
        label(acc) =
            () -> X.str_label(
                text("bat"), acc, f, 0, 0, 80, 40, X.NAME_center, X.NAME_center, 0
            )
        @test 0 < count_px(label(0)) < count_px(label(Int('b')))                       # with a line below the b
        string(; hadjust=X.NAME_left, underline=X.OFF, strike=X.OFF) =
            () -> X.str_string_decorated(
                text("lll"), f, 0, 0, 80, 40, hadjust, X.NAME_center, underline, strike
            )
        @test left(string()) < left(string(; hadjust=X.NAME_right))
        @test count_px(string()) < count_px(string(; underline=X.ON)) &&
            count_px(string()) < count_px(string(; strike=X.ON))
        # condensed to half its width, "lll" starts at the same place and ends before
        right(f) = (
            px=drawing(f; w=80, h=40);
            findlast(x -> any(px(x, y) != 0 for y in 0:39), 0:79)
        )
        scaled(k) = () -> X.s_print_utf8_scaled("lll", 3, 2, 30, f, k)
        @test right(scaled(0.5)) < right(scaled(1.0)) == right(scaled(2.0))
        @test count_px(() -> X.s_print(text(""), 2, 30, f)) == 0 <
            count_px(() -> X.s_print(text("l"), 2, 30, f))
    end
end
