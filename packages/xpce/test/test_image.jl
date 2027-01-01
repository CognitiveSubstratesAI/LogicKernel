# ORIGINAL: gra/image.c, images: the built-in ones, clipping, the hot spot and access. Expected values are worked out from
# the C and from the XPM files.
include("bare_records.jl")

const Image_ = bareclass(10, 11)
const Bool_ = bareclass(12, 13)
const Colour_ = bareclass(14, 15)
const Area_ = bareclass(16, 17)
const Point_ = bareclass(18, 19)
X.GD.ClassImage = Image_
X.GD.ClassBool = Bool_
X.GD.ClassColour = Colour_
X.GD.ClassArea = Area_
X.GD.ClassPoint = Point_
X.GD.ClassSize = Other_
X.GD.ImageTable = bare(X.HashTable, Other_)
X.instance(X.ON).class = X.instance(Bool_)

const PIXEL = Ref{Any}(0)
const MARGIN = Ref(0)
const LOADS = Ref(true)
function fresh(class, args...)
    class == Point_ && return point(X.valInt.(args)...)
    class == Area_ && return area(X.valInt.(args)...)
    class == Image_ && return bare(
        X.Image, Image_; size=bare(X.Size, Other_; w=args[2], h=args[3]),
        access=X.NAME_both,
        kind=length(args) > 3 ? args[4] : X.NAME_pixmap, hot_spot=X.NIL, bitmap=X.NIL
    )
    return bare(X.Size, Other_; w=args[1], h=args[2])
end
define_function(:newObject, fresh)
define_function(:answerObject, fresh)
define_function(
    :globalObject, (name, class, args...) -> (i=fresh(class, args...); i.name=name; i)
)
define_function(:setSize, (s, w, h) -> (s.w=w; s.h=h; true))
define_function(:equalSize, (a, b) -> a.w == b.w && a.h == b.h)
define_function(:obtainClassVariablesObject, o -> true)
define_function(:hasGetMethodObject, (o, name) -> true)
define_function(:getPCE, (o, name) -> X.NAME_box)
define_function(:doneObject, o -> nothing)
define_function(:get_extension_margin_graphical, g -> MARGIN[])
define_function(:pceImage2CairoSurface, i -> nothing)
define_function(:RGBA, (r, g, b, a) -> (r, g, b, a))
define_function(:r_get_pixel, (x, y) -> PIXEL[])
define_function(:ws_pixel_to_colour, p -> int(p))
replace_function(:loadImage, (args...) -> LOADS[])
replace_function(:protectObject)
replace_function(:appendHashTable)
replace_function(:errorPce, false)
replace_function(:displayedGraphical, (g, v) -> (g.displayed=v; true))
replace_function(:ComputeGraphical)
replace_function(:setGraphical, function (g, x, y, w, h)
    g.area.x, g.area.y = x, y
    return true
end)
replace_function(:d_image, nothing)
replace_function(:d_modify, nothing)
replace_function(:d_done, nothing)
replace_function(:r_fill, nothing)
replace_function(:r_image, nothing)
replace_function(:r_pixel, nothing)
replace_function(:ws_scale_image, (i, w, h) -> fresh(Image_, X.NIL, int(w), int(h)))
replace_function(
    :ws_rotate_image,
    function (i, a)              # the size after a right angle
        w, h = i.size.w, i.size.h
        return a in (90.0, 270.0) ? fresh(Image_, X.NIL, h, w) : fresh(Image_, X.NIL, w, h)
    end
)

picture(w, h) = fresh(Image_, X.NIL, int(w), int(h))
dim(i) = (X.valInt(i.size.w), X.valInt(i.size.h))
hot(i) = (X.valInt(i.hot_spot.x), X.valInt(i.hot_spot.y))
names_of(seen) = first.(seen)

@testset "built-in images" begin
    X.standardImages()
    @test dim(X.GD.SCROLL_UP_IMAGE) == dim(X.GD.SCROLL_DOWN_IMAGE) == (7, 5)
    @test dim(X.GD.SCROLL_LEFT_IMAGE) == dim(X.GD.SCROLL_RIGHT_IMAGE) == (5, 7)
    @test dim(X.GD.EXCLAMATION_IMAGE) == (32, 32) && dim(X.GD.MARK_HANDLE_IMAGE) == (8, 8)
    @test X.GD.SCROLL_UP_IMAGE.kind == X.NAME_bitmap           # two colours: the kind of the table
    @test X.GD.EXCLAMATION_IMAGE.kind == X.NAME_pixmap         # six
    @test X.GD.SCROLL_UP_IMAGE.access == X.NAME_read &&
        X.GD.SCROLL_UP_IMAGE.name == X.NAME_scrollUpImage
    @test X.GD.SCROLL_UP_IMAGE.bits.xpm === X.up_xpm
    @test dim(X.GD.NULL_IMAGE) == (0, 0) && X.GD.NULL_IMAGE.bits === nothing
    @test X.GD.NULL_IMAGE.kind == X.NAME_bitmap
    # each file has as many lines as its header says: 1 + colours + height
    for xpm in
        (X.swipl48_xpm, X.up_xpm, X.down_xpm, X.left_xpm, X.right_xpm, X.exclamation_xpm,
        X.cnode_xpm, X.enode_xpm, X.mark_handle_xpm)
        w, h, colours, chars = parse.(Int, split(xpm[1]))[1:4]
        @test length(xpm) == 1 + colours + h
        @test all(length(l) == w * chars for l in xpm[(2 + colours):end])
    end
end

@testset "initialise" begin
    i = bare(X.Image, Image_)
    calls()
    @test X.initialiseImage(i, X.DEFAULT, X.DEFAULT, X.DEFAULT, X.DEFAULT)
    @test dim(i) == (16, 16) && i.kind == X.NAME_pixmap && i.access == X.NAME_both &&
        X.isNil(i.name)
    @test isempty(calls())
    f = bare(X.FileObj, Other_)
    @test X.initialiseImage(i, f, X.DEFAULT, X.DEFAULT, X.NAME_bitmap)
    @test dim(i) == (0, 0) && i.kind == X.NAME_bitmap && i.access == X.NAME_read &&
        i.file == f
    @test calls() == [
        (:loadImage, i, X.DEFAULT, X.DEFAULT), (:protectObject, i),
        (:appendHashTable, X.GD.ImageTable, X.NAME_box, i)
    ]
    LOADS[] = false
    @test !X.initialiseImage(i, f, X.DEFAULT, X.DEFAULT, X.DEFAULT) &&
        names_of(calls()) == [:loadImage]
end

@testset "draw a graphical in an image" begin
    painted = Any[]
    paint(g, a, closure) =
        (push!(painted, (numbers(a), closure, g.displayed == X.ON)); nothing)
    g = bare(X.Graphical, Other_; displayed=X.OFF, device=X.DEFAULT)
    function draw(a, w, h, pos=X.DEFAULT)
        empty!(painted)
        g.area = area(a...)
        X.drawInGraphical(g, pos, w, h, paint, X.ONE) || return nothing
        return isempty(painted) ? nothing : first(only(painted))
    end
    @test draw((1, 2, 3, 4), 10, 8) == (1, 2, 3, 4)
    @test painted == [((1, 2, 3, 4), X.ONE, true)] && g.displayed == X.OFF
    @test draw((-5, 3, 20, 10), 10, 8) == (0, 3, 10, 5)
    @test draw((3, -5, 20, 10), 10, 8) == (3, 0, 7, 5)
    @test draw((10, 10, -4, -4), 100, 100) == (7, 7, 4, 4)     # a negative size runs to the left and up
    @test draw((11, 0, 5, 5), 10, 8) === nothing && g.displayed == X.OFF
    @test draw((0, 9, 5, 5), 10, 8) === nothing
    @test draw((-9, 0, 5, 5), 10, 8) === nothing
    @test draw((10, 0, 5, 5), 10, 8) == (10, 0, 0, 5)          # at the edge: as upstream, an empty area
    MARGIN[] = 2
    @test draw((-5, 3, 20, 10), 10, 8) == (-2, 1, 14, 9)
    MARGIN[] = 0
    calls()
    @test draw((50, 60, 3, 4), 10, 8, point(1, 2)) == (1, 2, 3, 4)
    @test numbers(g.area) == (50, 60, 3, 4) && X.isDefault(g.device)    # back where it was
end

@testset "hot spot" begin
    i = picture(10, 20)
    i.hot_spot = point(3, 4)
    at(d) = (r=X.getRotateImage(i, X.toNum(Float64(d))); (hot(r)..., dim(r)...))
    @test at(90) == at(450) == (4, 7, 20, 10)
    @test at(180) == (7, 16, 10, 20)
    @test at(270) == at(-90) == (16, 3, 20, 10)
    calls()
    @test at(360) == (3, 4, 10, 20) && !(:ws_rotate_image in names_of(calls()))
    @test hot(X.getScaleImage(i, size_(5, 5))) == (1, 1)       # 15/10 and 20/20, cut
    @test hot(X.getScaleImage(i, size_(10, 20))) == (3, 4)
    @test calls()[1][1] == :ws_scale_image
    @test dim(X.getScaleImage(i, size_(0, 5))) == (0, 5)
    c = X.getClipImage(i, area(2, 1, 4, 4))
    @test hot(c) == (1, 3) && dim(c) == (4, 4)
    @test last(filter(s -> s[1] == :r_image, calls())) == (:r_image, i, 2, 1, 0, 0, 4, 4)
    @test X.isNil(X.getClipImage(i, area(4, 0, 4, 4)).hot_spot)         # left of the part
end

@testset "pixels and access" begin
    i = picture(4, 3)
    @test X.inImage(i, int(0), int(0)) && X.inImage(i, int(3), int(2))
    @test !any(
        X.inImage(i, int(x), int(y)) for (x, y) in ((4, 0), (0, 3), (-1, 0), (0, -1))
    )
    colour = bare(X.Colour, Colour_)
    calls()
    @test X.pixelImage(i, int(1), int(2), colour)
    @test (:r_pixel, 1, 2, X.instance(colour)) in calls()
    @test !X.pixelImage(i, int(1), int(2), X.ON)
    @test calls() == [(:errorPce, i, X.NAME_pixelMismatch, X.ON)]
    @test !X.pixelImage(i, int(4), int(2), colour) && isempty(calls())
    PIXEL[] = 77
    @test X.getPixelImage(i, int(1), int(2)) == int(77)
    @test X.getPixelImage(i, int(4), int(2)) === nothing
    i.kind = X.NAME_bitmap
    @test X.getPixelImage(i, int(1), int(2)) == X.OFF
    PIXEL[] = (0, 0, 0, 255)
    @test X.getPixelImage(i, int(1), int(2)) == X.ON
    @test X.pixelImage(i, int(1), int(2), X.ON) && !X.pixelImage(i, int(1), int(2), colour)
    i.access = X.NAME_read
    calls()
    @test !X.resizeImage(i, int(8), int(9)) && dim(i) == (4, 3)
    @test calls() == [(:errorPce, i, X.NAME_readOnly)]
    i.access = X.NAME_both
    @test X.resizeImage(i, int(8), int(9)) && dim(i) == (8, 9)
end
