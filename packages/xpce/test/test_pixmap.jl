# ORIGINAL: gra/pixmap.c, the image that is always a pixmap. Expected values are worked out from the C.
include("bare_records.jl")

const Image_ = bareclass(10, 13)
const Pixmap_ = bareclass(11, 12)
const File_ = bareclass(14, 15)
const Bitmap_ = bareclass(21, 22)
const Graphical_ = bareclass(20, 30)
const Hyper_ = bareclass(31, 32)
X.GD.ClassImage = Image_
X.GD.ClassPixmap = Pixmap_
X.GD.ClassFile = File_
X.GD.ClassBitmap = Bitmap_
X.GD.ClassGraphical = Graphical_
X.GD.ClassHyper = Hyper_
X.GD.ClassSize = Other_
X.GD.ClassPoint = Other_
X.GD.ImageTable = bare(X.HashTable, Other_)

const HYPERS = Ref{Any}(nothing)
const CONVERTED = Ref{Any}(nothing)
const LOADS = Ref(true)
const FRESH = bare(X.PixmapObj, Pixmap_)
const ANSWERED = bare(X.PixmapObj, Pixmap_)
replace_function(:initialiseImage)
replace_function(:sendPCE)
replace_function(:newObject, (class, args...) -> class == Pixmap_ ? FRESH : size_(0, 0))
replace_function(:loadImage, (args...) -> LOADS[])
replace_function(:protectObject)
replace_function(:appendHashTable)
replace_function(:ComputeGraphical)
define_function(:getAllHypersObject, (o, create) -> HYPERS[])
define_function(:getConvertObject, (class, o) -> CONVERTED[])
replace_function(
    :answerObject, (class, args...) -> class == Pixmap_ ? ANSWERED : point(0, 0)
)

@testset "initialise" begin
    pm = bare(X.PixmapObj, Pixmap_)
    @test X.initialisePixmap(pm, X.NIL, int(3), int(4))
    @test calls() == [(:initialiseImage, pm, X.NIL, int(3), int(4), X.NAME_pixmap)]

    i = bare(X.Image, Image_; size=size_(5, 6))
    @test X.initialisePixmap(pm, i, int(3), int(4))            # the size is the image's
    seen = calls()
    @test seen[1] == (:initialiseImage, pm, X.NIL, int(5), int(6), X.NAME_pixmap)
    @test seen[2][2:end] == (pm, X.NAME_copy, i)
    @test seen[3] == (:newObject, Hyper_, i, pm, X.NAME_pixmap, X.NAME_image)

    f = bare(X.FileObj, File_; name=X.NAME_box)
    @test X.initialisePixmap(pm, f, X.DEFAULT, X.DEFAULT)
    @test pm.name == X.NAME_box && pm.kind == X.NAME_pixmap && pm.access == X.NAME_read &&
        pm.file == f
    @test last(calls()) == (:appendHashTable, X.GD.ImageTable, X.NAME_box, pm)
    LOADS[] = false
    @test !X.initialisePixmap(pm, f, X.DEFAULT, X.DEFAULT)
    @test first.(calls()) == [:newObject, :loadImage]          # not protected, not in the table
    @test !X.initialisePixmap(pm, bare(X.Graphical, Graphical_), X.DEFAULT, X.DEFAULT)
end

@testset "look up by the hyper of an image" begin
    i, other = bare(X.Image, Image_), bare(X.Image, Image_)
    pm = bare(X.PixmapObj, Pixmap_)
    hyper(from, name, to) = bare(X.Hyper, Hyper_; from=from, forward_name=name, to=to)
    look() = X.getLookupPixmap(Pixmap_, i, X.DEFAULT, X.DEFAULT)
    HYPERS[] = nothing
    @test look() === nothing
    HYPERS[] = chain(
        hyper(other, X.NAME_pixmap, pm), hyper(i, X.NAME_image, pm),
        hyper(i, X.NAME_pixmap, other)
    )
    @test look() === nothing
    HYPERS[] = chain(hyper(i, X.NAME_image, other), hyper(i, X.NAME_pixmap, pm))
    @test look() == pm
    @test X.getConvertPixmap(Pixmap_, i) == pm
    HYPERS[] = nothing
end

@testset "convert" begin
    pm = bare(X.PixmapObj, Pixmap_)
    CONVERTED[] = pm
    @test X.getConvertPixmap(Pixmap_, bare(X.Image, Image_)) == pm
    CONVERTED[] = nothing
    b = bare(X.BitmapObj, Bitmap_; image=pm, area=area(0, 0, 7, 8))
    @test X.getConvertPixmap(Pixmap_, b) == pm
    calls()
    # a bitmap of a plain image is drawn, as any graphical is
    b.image = bare(X.Image, Image_)
    @test X.getConvertPixmap(Pixmap_, b) == FRESH
    seen = calls()
    @test seen[1] == (:ComputeGraphical, b)
    @test seen[2] == (:newObject, Pixmap_, X.NIL, X.DEFAULT, X.DEFAULT, int(7), int(8))
    @test seen[4][2:4] == (FRESH, X.NAME_drawIn, b)
    o = bare(X.Image, Image_)
    @test X.getConvertPixmap(Pixmap_, o) == ANSWERED
    @test calls() == [(:answerObject, Pixmap_, o)]
end
