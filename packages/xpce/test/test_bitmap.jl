# ORIGINAL: gra/bitmap.c, the graphical that shows an image or plays an animation. Expected values are worked out from the C.
include("bare_records.jl")

const Bitmap_ = bareclass(10, 11)
const Image_ = bareclass(12, 13)
const Animation_ = bareclass(14, 15)
const Timer_ = bareclass(16, 17)
X.GD.ClassImage = Image_
X.GD.ClassAnimation = Animation_
X.GD.ClassTimer = Timer_
X.GD.ClassMessage = Other_

const ALPHA = Any[]                                          # the images with transparent pixels
hasalpha(i) = any(==(X.instance(i)), ALPHA)
define_function(
    :getElementVector, (v, i) -> begin
        n = X.valInt(i)
        1 <= n <= X.valInt(v.size) ? v.elements[n] : nothing
    end
)
define_function(:ws_has_alpha_image, hasalpha)
define_function(:hasAlphaImage, hasalpha)
define_function(:sizeArea, (a, s) -> (a.w=s.w; a.h=s.h; true))
define_function(
    :newObject,
    (class, args...) -> if class == Timer_
        bare(X.PceTimer, Timer_; interval=args[1], status=X.NAME_idle)
    else
        bare(X.Message, Other_)
    end
)
replace_function(
    :initialiseGraphical,
    (b, x, y, w, h) -> (b.area=area(0, 0, X.valInt(w), X.valInt(h)); true)
)
replace_function(:changedEntireImageGraphical)
replace_function(:changedAreaGraphical)
replace_function(:startTimer, (t, mode, _) -> (t.status=mode; true))
replace_function(:stopTimer, t -> (t.status=X.NAME_idle; true))
replace_function(:intervalTimer, (t, i) -> (t.interval=i; true))
replace_function(:unlinkGraphical)
replace_function(:initialiseNewSlotGraphical)
replace_function(:setSlotInstance)

picture(w, h; access=X.NAME_read) =
    bare(X.Image, Image_; size=size_(w, h), access=access, bitmap=X.NIL)
bitmap(source) =
    (b=bare(X.BitmapObj, Bitmap_; device=X.NIL); X.initialiseBitmap(b, source); b)
animation(frames, delays, count=0) = bare(
    X.Animation, Animation_;
    frames=vector(frames...), delays=vector(int.(delays)...), loop_count=int(count)
)
solid(b) = X.onFlag(b, X.F_SOLID)
seconds(b) = X.valNum(b.timer.interval)

@testset "initialise and replace the image" begin
    i, j = picture(3, 4), picture(5, 6; access=X.NAME_both)
    b = bitmap(i)
    @test b.image == i && b.pen == X.ZERO && numbers(b.area) == (0, 0, 3, 4)
    @test X.isNil(i.bitmap)                                    # only an image one can draw in knows its bitmap
    @test solid(b)
    calls()
    @test X.imageBitmap(b, j)
    @test b.image == j && j.bitmap == b && numbers(b.area) == (0, 0, 5, 6)
    @test calls() == [
        (:changedEntireImageGraphical, b),
        (:changedAreaGraphical, b, int(0), int(0), int(3), int(4))
    ]
    @test X.instance(b).references == 0
    @test X.imageBitmap(b, j) && isempty(calls())
    push!(ALPHA, X.instance(i))
    @test X.imageBitmap(b, i) && !solid(b) && X.isNil(j.bitmap)
    @test X.imageBitmap(b, j) && solid(b)
    # an image shown by another bitmap keeps it
    b2 = bitmap(j)
    @test b2.image == j && j.bitmap == b
    @test X.unlinkBitmap(b2) && j.bitmap == b
    @test X.unlinkBitmap(b) && X.isNil(j.bitmap)
end

@testset "play an animation" begin
    f1, f2 = picture(1, 1), picture(2, 2)
    b = bitmap(animation((f1, f2), (10, 11), 2))
    @test b.image == f1 && b.frame == X.ONE && X.isNil(b.timer)
    @test X.getPlayingBitmap(b) == X.OFF
    @test X.playBitmap(b) && X.getPlayingBitmap(b) == X.ON
    @test seconds(b) ≈ 0.1                                     # 10 milliseconds or less: 100
    @test X.nextFrameBitmap(b) && b.image == f2 && b.frame == int(2)
    @test seconds(b) ≈ 0.011
    @test X.nextFrameBitmap(b) && b.image == f1 && b.loops == X.ONE
    calls()
    @test X.playBitmap(b) && isempty(calls())                  # plays already
    @test X.nextFrameBitmap(b) && X.nextFrameBitmap(b)
    @test b.loops == int(2) && b.image == f2                   # the last frame stays
    @test X.getPlayingBitmap(b) == X.OFF
    @test X.playBitmap(b) && b.loops == X.ZERO
    @test !X.frameBitmap(b, int(3)) && b.frame == int(2)

    @test X.animationBitmap(b, X.NIL) && b.frame == X.ZERO && X.isNil(b.animation)
    @test !X.playBitmap(b) && !X.frameBitmap(b, X.ONE)
    @test !X.playBitmap(bitmap(animation((f1,), (50,))))       # one frame: nothing to play

    b = bitmap(animation((f1, f2), (50, 50)))                  # loop count 0: for ever
    X.playBitmap(b)
    foreach(_ -> X.nextFrameBitmap(b), 1:5)
    @test b.loops == int(2) && X.getPlayingBitmap(b) == X.ON
end

@testset "bitmaps saved before the animation slots" begin
    b = bitmap(picture(1, 1))
    calls()
    v = bare(X.Variable, Other_; name=X.NAME_loops)
    @test X.initialiseNewSlotBitmap(b, v)
    @test calls() == [(:setSlotInstance, b, v, X.ZERO), (:initialiseNewSlotGraphical, b, v)]
    v.name = X.NAME_animation
    @test X.initialiseNewSlotBitmap(b, v)
    @test calls() == [(:initialiseNewSlotGraphical, b, v)]
end
