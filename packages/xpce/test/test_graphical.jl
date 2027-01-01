# ORIGINAL: gra/graphical.c, class graphical: the parts that send no message. The objects are bare records with just the slots
# the functions read, so nothing of xpce is booted. Expected values are worked out from the C.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))

const X = XPCE

function bare(T, class=nothing)
    o = T(X.instance(UInt(0), UInt(0), UInt(0), X.slotcount(T)))
    class === nothing || (o.class = class)
    return o
end
function bareclass(tree_index, neighbour_index)
    c = bare(X.Class)
    c.tree_index = tree_index
    c.neighbour_index = neighbour_index
    c.handles = X.NIL
    return c
end
const Graphical_ = bareclass(1, 50)
const Device_ = bareclass(2, 20)
const Window_ = bareclass(3, 4)
const Figure_ = bareclass(5, 6)
const Box_ = bareclass(21, 22)
const Circle_ = bareclass(22, 23)
const Ellipse_ = bareclass(23, 24)
const Text_ = bareclass(24, 25)
const DialogItem_ = bareclass(25, 30)
const Button_ = bareclass(26, 27)
const Tree_ = bareclass(6, 7)
const Other_ = bareclass(60, 61)
X.GD.ClassGraphical = Graphical_
X.GD.ClassDevice = Device_
X.GD.ClassWindow = Window_
X.GD.ClassFigure = Figure_
X.GD.ClassBox = Box_
X.GD.ClassCircle = Circle_
X.GD.ClassEllipse = Ellipse_
X.GD.ClassText = Text_
X.GD.ClassDialogItem = DialogItem_
X.GD.ClassButton = Button_
X.GD.ClassTree = Tree_
X.instance(X.NIL).class = X.instance(Other_)
X.instance(X.DEFAULT).class = X.instance(Other_)

function area(x, y, w, h)
    a = bare(X.Area)
    a.x, a.y, a.w, a.h = X.toInt(x), X.toInt(y), X.toInt(w), X.toInt(h)
    return a
end
function point(x, y)
    p = bare(X.Point)
    p.x = X.toInt(x)
    p.y = X.toInt(y)
    return p
end
"A displayed graphical of record type `T` on `device`; nothing asks it to compute."
function graphical(T, class, device, a=area(0, 0, 10, 10))
    g = bare(T, class)
    g.device = device
    g.area = a
    g.displayed = X.ON
    g.colour = X.DEFAULT
    g.handles = g.connections = X.NIL
    g.request_compute = X.NIL
    return g
end
function device(T, class, on, level, x, y)
    d = graphical(T, class, on)
    d.level = X.toInt(level)
    d.offset = point(x, y)
    return d
end

#   win (offset 100,200) ─ outer (10,20) ─ inner (1,2) ─ deep (area 3,4,5,6)
#                                        └ near
const win = device(X.PceWindow, Window_, X.NIL, 0, 100, 200)
win.decoration = X.NIL
const outer = device(X.Device, Device_, win, 1, 10, 20)
const inner = device(X.Device, Device_, outer, 2, 1, 2)
const deep = graphical(X.Graphical, Graphical_, inner, area(3, 4, 5, 6))
const near = graphical(X.Graphical, Graphical_, outer)
const alone = graphical(X.Graphical, Graphical_, X.NIL)
const elsewhere = device(X.Device, Device_, X.NIL, 0, 0, 0)

@testset "the way to the window" begin
    @test X.getRootGraphical(deep) == win
    @test X.getRootGraphical(alone) == alone
    @test X.getWindowGraphical(deep) == win
    @test X.getWindowGraphical(win) == win
    @test X.getWindowGraphical(alone) === nothing
    @test X.getCommonDeviceGraphical(deep, near) == outer
    @test X.getCommonDeviceGraphical(near, deep) == outer
    @test X.getCommonDeviceGraphical(deep, inner) == outer    # inner is on outer
    @test X.getCommonDeviceGraphical(deep, alone) === nothing
    @test X.getCommonDeviceGraphical(alone, alone) === nothing
    x, y = Ref(-1), Ref(-1)
    @test X.offsetDeviceGraphical(deep, x, y)
    @test (x[], y[]) == (11, 22)                              # the window's offset does not count
    @test X.getContainerGraphical(win) == win
    @test X.getContainerGraphical(deep) == deep
end

@testset "absolute position" begin
    "Where `deep` is, seen from `dev`: the verdict, X, Y and the device the walk ended on."
    function absolute(dev)
        d = Ref{X.Device}(dev)
        x, y = Ref{X.PceInt}(nothing), Ref{X.PceInt}(nothing)
        ok = X.get_absolute_xy_graphical(deep, d, x, y)
        return ok ? (X.valInt(x[]), X.valInt(y[]), d[]) : nothing
    end
    @test absolute(X.DEFAULT) == (14, 26, win)
    @test absolute(outer) == (4, 6, outer)
    @test absolute(inner) == (3, 4, inner)
    @test absolute(elsewhere) === nothing
    @test X.getAbsoluteXGraphical(deep, X.DEFAULT) == X.toInt(14)
    @test X.getAbsoluteYGraphical(deep, outer) == X.toInt(6)
    @test X.getAbsoluteXGraphical(deep, elsewhere) === nothing
end

@testset "is_displayed" begin
    @test X.getIsDisplayedGraphical(deep, X.DEFAULT) == X.ON
    @test X.getIsDisplayedGraphical(deep, outer) == X.ON
    @test X.getIsDisplayedGraphical(deep, elsewhere) == X.OFF
    outer.displayed = X.OFF
    @test X.getIsDisplayedGraphical(deep, X.DEFAULT) == X.OFF
    @test X.getIsDisplayedGraphical(deep, inner) == X.ON      # answered before `outer` is asked
    outer.displayed = X.ON
end

@testset "sides of an area with a negative size" begin
    g = graphical(X.Graphical, Graphical_, X.NIL, area(10, 20, -5, -6))
    val(f) = X.valInt(f(g))
    @test val(X.getLeftSideGraphical) == 5
    @test val(X.getRightSideGraphical) == 10
    @test val(X.getTopSideGraphical) == 14
    @test val(X.getBottomSideGraphical) == 20
    @test val(X.getCornerXGraphical) == 5
    @test val(X.getCornerYGraphical) == 14
    @test val(X.getCenterXGraphical) == 8                     # 10 + (-5)/2, cut towards 0
    @test val(X.getCenterYGraphical) == 17
    @test val(X.getLeftSideGraphical) != val(X.getXGraphical)
    p = graphical(X.Graphical, Graphical_, X.NIL, area(10, 20, 5, 6))
    @test X.valInt(X.getLeftSideGraphical(p)) == 10
    @test X.valInt(X.getRightSideGraphical(p)) == 15
    @test X.valInt(X.getTopSideGraphical(p)) == 20
    @test X.valInt(X.getBottomSideGraphical(p)) == 26
end

@testset "extension margin and overlap" begin
    @test X.get_extension_margin_graphical(near) == 0
    text = graphical(X.TextObj, Text_, X.NIL)
    @test X.get_extension_margin_graphical(text) == 5
    button = graphical(X.Button, Button_, X.NIL)
    button.look = X.NAME_invert
    @test X.get_extension_margin_graphical(button) == 5
    button.look = X.NAME_xpce
    @test X.get_extension_margin_graphical(button) == 6       # GTK_BUTTON_MARGIN + 1
    # the area is (0,0,10,10); touching counts
    @test X.overlapExtendedAreaGraphical(near, area(10, 10, 5, 5))
    @test !X.overlapExtendedAreaGraphical(near, area(11, 0, 5, 5))
    @test !X.overlapExtendedAreaGraphical(near, area(0, 11, 5, 5))
    @test X.overlapExtendedAreaGraphical(near, area(-5, -5, 5, 5))
    @test !X.overlapExtendedAreaGraphical(near, area(-6, 0, 5, 5))
    @test X.overlapExtendedAreaGraphical(text, area(15, 0, 5, 5))
    @test !X.overlapExtendedAreaGraphical(text, area(16, 0, 5, 5))
end

@testset "in_event_area: at least event_tolerance wide" begin
    X.S_graphical.evtol = 5
    g = graphical(X.Graphical, Graphical_, X.NIL, area(10, 10, 1, 1))
    hit(x, y) = X.inEventAreaGraphical(g, X.toInt(x), X.toInt(y))
    @test hit(8, 8) && hit(13, 13)                            # 10 - (5-1)/2 .. + 5
    @test !hit(7, 10) && !hit(14, 10) && !hit(10, 7) && !hit(10, 14)
    seen = Tuple{Int, Int}[]
    inside(o, x, y) = (push!(seen, (X.valInt(x), X.valInt(y))); false)
    Graphical_.in_event_area_function = X.SendFunc(inside)
    @test !hit(9, 9)                                          # the class decides
    @test !hit(7, 7)
    @test seen == [(9, 9)]
    Graphical_.in_event_area_function = nothing
end

@testset "resize factors" begin
    xf, yf, ox, oy = Ref(0.0), Ref(0.0), Ref(1), Ref(2)
    @test X.init_resize_graphical(near, X.toNum(0.7), X.DEFAULT, X.DEFAULT, xf, yf, ox, oy)
    @test xf[] == yf[] == Float64(Float32(0.7))               # C keeps them in a `float`
    @test (ox[], oy[]) == (1, 2)
    X.init_resize_graphical(near, X.toNum(2.0), X.toNum(3.0), point(7, 8), xf, yf, ox, oy)
    @test (xf[], yf[], ox[], oy[]) == (2.0, 3.0, 7, 8)
    @test X.resizeGraphical(near, X.toNum(1.0), X.DEFAULT, X.DEFAULT)      # nothing to do, nothing sent
end

@testset "what changes nothing sends nothing" begin
    @test !X.Changed_graphical(X.toInt(3), X.toInt(3))
    @test !X.Changed_graphical(X.toInt(3), X.DEFAULT)
    @test X.Changed_graphical(X.toInt(3), X.toInt(4))
    same = area(3, 4, 5, 6)
    @test X.setGraphical(deep, same.x, X.DEFAULT, same.w, same.h)
    @test X.doSetGraphical(deep, X.DEFAULT, X.DEFAULT, X.DEFAULT, X.DEFAULT)
    @test X.DeviceGraphical(deep, inner)
    @test X.DisplayedGraphical(deep, X.ON)
end

@testset "errors" begin
    caught = Tuple{X.PceAny, X.Name, Vector{X.PceAny}}[]
    note(o, id, args...) = (push!(caught, (X.rawptr(o), id, X.PceAny[args...])); false)
    @eval X errorPce(o::Graphical, id::Name, args...) = $note(o, id, args...)
    other = graphical(X.Graphical, Graphical_, elsewhere)
    @test X.same_device(deep, deep)
    @test X.same_device(deep, X.NIL)
    @test isempty(caught)
    # DIVERGES (pinned here): the third argument is xpce's 12; C passes the bare int 12 there
    @test !X.same_device(deep, other)
    @test only(caught) == (
        X.rawptr(deep), X.NAME_alreadyShown, X.PceAny[X.toInt(12), X.rawptr(elsewhere)]
    )
    empty!(caught)
    @test !X.rotateGraphical(deep, X.toInt(45))
    @test only(caught) == (X.rawptr(deep), X.NAME_rotate90, X.PceAny[])
    @test X.rotateGraphical(deep, X.toInt(180))               # nothing to turn
end

@testset "handles by name: the graphical's own come first" begin
    function handle(name)
        h = bare(X.Handle)
        h.name = name
        return h
    end
    chain(hs...) = (ch=bare(X.Chain);
        ch.head=foldr((h, next) -> X.cell(next, X.rawptr(h)), hs; init=X.NILCell);
        ch)
    own, shared, other = handle(X.NAME_x), handle(X.NAME_x), handle(X.NAME_y)
    g = graphical(X.Graphical, Graphical_, X.NIL)
    @test X.getHandleGraphical(g, X.NAME_x) === nothing
    Graphical_.handles = chain(shared, other)
    @test X.getHandleGraphical(g, X.NAME_x) == shared
    g.handles = chain(own)
    @test X.getHandleGraphical(g, X.NAME_x) == own
    @test X.getHandleGraphical(g, X.NAME_y) == other
    @test X.getHandleGraphical(g, X.NAME_corners) === nothing
    Graphical_.handles = X.NIL
end

@testset "connections" begin
    c = bare(X.Connection)
    l, l2 = bare(X.Link), bare(X.Link)
    c.link = l
    c.from_handle = X.NAME_x
    c.to_handle = X.NAME_y
    any_ = X.DEFAULT
    @test X.match_connection(c, any_, any_, any_)
    @test X.match_connection(c, l, X.NAME_x, X.NAME_y)
    @test !X.match_connection(c, l2, any_, any_)
    @test !X.match_connection(c, any_, X.NAME_y, any_)
    @test !X.match_connection(c, any_, any_, X.NAME_x)
    @test X.getConnectedGraphical(near, any_, any_, any_, any_) === nothing
    @test X.getConnectionsGraphical(near, any_, any_, any_, any_) === nothing
end

@testset "colour and flags" begin
    @test X.getDisplayColourGraphical(deep) === nothing       # @default up to the root
    red = X.rawptr(X.NAME_red)
    outer.colour = red
    @test X.getDisplayColourGraphical(deep) === red
    outer.colour = X.DEFAULT
    @test X.getSolidGraphical(near) == X.OFF
    X.solidGraphical(near, X.ON)
    @test X.getSolidGraphical(near) == X.ON
    X.solidGraphical(near, X.OFF)
    @test X.getSolidGraphical(near) == X.OFF
    @test X.getAllRecognisersGraphical(near, X.OFF) === nothing
    @test !X.deleteRecogniserGraphical(near, X.NIL)
    @test !X.keyGraphical(near, X.NAME_x)
    @test !X.WantsKeyboardFocusGraphical(near)
end

@testset "layout: the forces" begin
    @test X.forceAttract(60, 2.0f0, 30.0f0) == 47             # (int)(4096 * log(2)) / 60
    @test X.forceAttract(30, 2.0f0, 30.0f0) == 0              # at the natural distance
    @test X.forceAttract(5, 2.0f0, 30.0f0) == -449            # nearer than 10 counts as 10
    @test X.forceAttract(10, 2.0f0, 30.0f0) == -449
    @test X.forceRepel(100, 2.0f0) == -4                      # (int)(-409.6) / 100
    @test X.forceRepel(5, 2.0f0) == -129
end

@testset "layout: distance of two areas" begin
    A = X.iarea(0, 0, 10, 10)
    d(x, y, w=5, h=5) = X.distance_area(A, X.iarea(x, y, w, h))
    @test d(5, 5) == 0                                        # overlap
    @test d(10, 10) == 0                                      # touching
    @test d(20, 0) == 10                                      # right of it
    @test d(-20, 0) == 15                                     # left of it
    @test d(2, 20) == 10                                      # below
    @test d(2, -20) == 15                                     # above
    @test d(20, 20) == 14                                     # corners: 10, 10
    @test d(-20, 20) == 18                                    # 15, 10
    @test d(20, -20) == 18                                    # 10, 15
    @test d(-20, -20) == 21                                   # 15, 15
end

@testset "layout: objects" begin
    o = X.lg_object(near, X.iarea(0, 0, 7, 5), true, true, false)
    @test (X.cx_object(o), X.cy_object(o)) == (3, 2)
    X.place_object(o)                                         # it is there already: nothing is sent
    @test !o.update
    one = bare(X.Chain)
    one.size = X.toInt(1)
    d = X.DEFAULT
    @test !X.layoutGraphical(alone, d, d, d, d, d, d, one, d)      # on no device
    @test X.layoutGraphical(near, d, d, d, d, d, d, one, d)        # one graphical: nothing to do
end

@testset "tables" begin
    @test length(X.var_graphical) == 16
    @test length(X.send_graphical) == 92
    @test length(X.get_graphical) == 61
    @test length(X.rc_graphical) == 10
    @test X.graphical_termnames == [X.NAME_x, X.NAME_y, X.NAME_width, X.NAME_height]
    for m in Iterators.flatten((X.send_graphical, X.get_graphical))
        n = if m.types === nothing
            0
        elseif m.types isa String
            1
        else
            length(m.types)
        end
        @test (m.name, m.arity) == (m.name, n)
    end
    @test X.T_drawBox_graphical[6] ==
        "fill=[colour|gradient|image|{foreground,background}|elevation]*"
    @test X.T_graphicsState_graphical[2] == "texture=[texture_name|stroke_style]"
end
