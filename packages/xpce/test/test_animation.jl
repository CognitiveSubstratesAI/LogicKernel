# ORIGINAL: gra/animation.c, the frames of an animated image. Expected values are worked out from the C, whose lines are named.
include("bare_records.jl")

const Vector_, Image_, File_, Timer_, Size_, Message_ = (
    bareclass(10 + 2i, 11 + 2i) for i in 1:6
)
X.GD.ClassVector, X.GD.ClassImage, X.GD.ClassFile = Vector_, Image_, File_
X.GD.ClassTimer, X.GD.ClassSize, X.GD.ClassMessage, X.GD.ClassPoint = Timer_,
Size_, Message_,
Other_
picture(w, h; hot=X.NIL) = bare(X.Image, Image_; size=size_(w, h), hot_spot=hot)
define_function(
    :newObject, (class, args...) -> if class == Vector_
        vector()
    elseif class == Size_
        size_(0, 0)
    elseif class == Image_
        picture(X.valInt(args[2]), X.valInt(args[3]))
    elseif class == Timer_
        bare(X.PceTimer, Timer_; interval=args[1])
    elseif class == Message_
        bare(X.Message, Message_)
    else
        point(X.valInt(args[1]), X.valInt(args[2]))
    end
)
define_function(
    :appendVector,
    (v, n, args) -> (append!(v.elements, args); v.size=int(length(v.elements)); true)
)
define_function(:clearVector, v -> (empty!(v.elements); v.size=int(0); true))
define_function(
    :getElementVector,
    (v, i) -> 1 <= X.valInt(i) <= length(v.elements) ? v.elements[X.valInt(i)] : nothing
)
define_function(:getClassVariableValueClass, (class, n) -> n)
define_function(:valReal, r -> r.value)
replace_function(:ws_load_animation)
replace_function(:ws_save_animation)
replace_function(:errorPce, false)
replace_function(:stopTimer)
replace_function(:startTimer)
replace_function(:intervalTimer, (t, i) -> (t.interval=i; true))
replace_function(:doneObject)
const SENDS = Ref(true)
replace_function(:sendPCE, (o, args...) -> SENDS[])
const SCALED, SHOWN = picture(9, 9), Ref{Any}(nothing)
replace_function(
    :getPCE, (o, what, args...) -> what == X.NAME_scale ? X.instance(SCALED) : SHOWN[]
)

animation(file=X.DEFAULT) =
    (a=bare(X.Animation, Other_; timer=X.NIL); X.initialiseAnimation(a, file); a)

@testset "initialise (animation.c:52-79)" begin
    a = animation()
    @test all(
        X.isNil,
        (a.file, a.title, a.author, a.description, a.copyright, a.recording, a.timer)
    )
    @test a.loop_count == X.ZERO && a.frames.size == X.ZERO && isempty(calls())
    f = bare(X.FileObj, File_)
    a = animation(f)
    @test a.file == f
    @test calls() ==
        [(:sendPCE, f, X.NAME_find, X.NAME_path, X.NAME_read), (:ws_load_animation, a)]
    SENDS[] = false                                        # the file is not there
    @test !X.initialiseAnimation(bare(X.Animation, Other_), f) &&
        first.(calls()) == [:sendPCE]
    SENDS[] = true
    animation(bare(X.SourceSink, Other_))                  # no file: loaded at once
    @test first.(calls()) == [:ws_load_animation]
end

@testset "the frames (animation.c:97-137, 208-218)" begin
    a = animation()
    i = picture(3, 4; hot=point(1, 2))
    @test X.appendAnimation(a, i, X.DEFAULT)
    first_ = X.Image(a.frames.elements[1])
    @test first_ != i &&
        (first_.size.w, first_.size.h) == (int(3), int(4)) == (a.size.w, a.size.h)
    @test (first_.hot_spot.x, first_.hot_spot.y) == (int(1), int(2)) &&
        first_.hot_spot != i.hot_spot
    @test calls() == [(:sendPCE, first_, X.NAME_copy, i)]
    @test X.appendAnimation(a, picture(6, 8), int(40))     # another size is scaled to the first
    @test X.EQ(a.frames.elements[2], SCALED) && X.valInt(a.size.w) == 3
    @test only(calls())[[1, 3]] == (:getPCE, X.NAME_scale)
    @test X.valInt.(a.delays.elements) == [100, 40]
    @test X.getCountAnimation(a) == int(2)
    @test X.getFrameAnimation(a, int(1)) == first_ &&
        X.getFrameAnimation(a, int(3)) === nothing
    calls()
    @test X.saveAnimation(a, X.NIL, X.DEFAULT, X.DEFAULT) && last(only(calls())) == -1
    @test X.saveAnimation(a, X.NIL, X.DEFAULT, int(70)) && last(only(calls())) == 70
    X.clearAnimation(a)
    @test X.getCountAnimation(a) == a.size.w == a.size.h == X.ZERO &&
        isempty(a.delays.elements)
    @test !X.saveAnimation(a, X.NIL, X.DEFAULT, X.DEFAULT) &&
        calls() == [(:errorPce, a, X.NAME_noData)]
end

@testset "recording (animation.c:144-200)" begin
    a = animation()
    from = bare(X.Graphical, Other_)
    calls()
    @test X.recordAnimation(a, from, X.DEFAULT)
    @test X.EQ(a.recording, from) && X.valNum(a.timer.interval) == 0.1
    @test calls() == [
        (:sendPCE, a, X.NAME_recordFrame), (:startTimer, a.timer, X.NAME_repeat, X.DEFAULT)
    ]
    t = a.timer
    X.recordAnimation(a, from, bare(X.PceReal, Other_; value=0.25))
    @test a.timer == t &&
        first.(calls()) == [:stopTimer, :intervalTimer, :sendPCE, :startTimer]
    SHOWN[] = X.instance(picture(2, 2))
    @test X.recordFrameAnimation(a)
    @test X.valInt(a.delays.elements[1]) == 250 && last(calls())[1] == :doneObject
    SHOWN[] = nothing                                      # it has no image any more
    @test X.recordFrameAnimation(a) && X.isNil(a.recording) &&
        first.(calls()) == [:getPCE, :stopTimer]
    @test X.recordFrameAnimation(a) && first.(calls()) == [:stopTimer]
    X.unlinkAnimation(a)
    @test X.isNil(a.timer)
end
