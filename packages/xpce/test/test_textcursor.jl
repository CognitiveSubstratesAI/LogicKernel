# ORIGINAL: test of packages/xpce/src/txt/textcursor.jl. The expected values are read from textcursor.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
include(joinpath(@__DIR__, "ws_stand_ins.jl"))
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(Int(i))
val(x) = x === nothing ? nothing : X.valInt(x)
S = X.S_textcursor
area(style, xs...) = (
    r=[Ref(0.0) for _ in 1:4];
    X.text_caret_area(style, xs..., r...);
    Tuple(x[] for x in r)
)
place(c) = Tuple(X.valNum(getproperty(c.area, f)) for f in (:x, :y, :w, :h))

@testset "textcursor.c areas" begin
    @test area(X.NAME_block, 10, 20, 8, 16, 12) == (10, 20, 8, 16)
    @test area(X.NAME_underline, 10, 20, 8, 16, 12) == (10, 33, 8, 2)
    @test area(X.NAME_underline, 10, 20, 8, 16, 15) == (10, 34, 8, 2)     # not below the line
    @test area(X.NAME_xpce, 10, 20, 8, 16, 12) == (4.5, 31, 11, 11)
    @test area(X.CtoName("bar"), 10, 20, 8, 16, 12) == (9, 20, 2, 16)
    @test X.xpce_caret_size() == 11.0 && X.text_caret_style(X.DEFAULT) == X.NAME_xpce
end

@testset "textcursor.c class text_cursor" begin
    c = X.TextCursor(new(:ClassTextCursor))
    @test c.style == X.NAME_xpce && place(c) == (0, 0, 0, 0)
    @test X.setTextCursor(c, int(10), int(20), int(8), int(16), int(12)) &&
        place(c) == (4.5, 31, 11, 11)
    @test X.styleTextCursor(c, X.NAME_block) &&
        X.setTextCursor(c, int(1), int(2), int(3), int(4), int(5))
    @test place(c) == (1, 2, 3, 4)
    @test !X.styleTextCursor(c, X.NAME_image) && c.style == X.NAME_block
    @test X.text_caret_colour(true) !== nothing && X.text_caret_colour(false) !== nothing
end

@testset "textcursor.c the image" begin
    c = X.TextCursor(new(:ClassTextCursor))
    hot = new(:ClassPoint, int(3), int(4))
    @test X.imageTextCursor(c, X.NIL, hot) && c.style == X.NAME_image &&
        c.hot_spot == X.Point(hot)
    # DIVERGES (pinned here): ->image has one argument, C's function takes the hot spot too and gets none: it stays here
    @test X.styleTextCursor(c, X.NAME_block) == true && X.sendPCE(c, X.NAME_image, X.NIL)
    @test c.style == X.NAME_image && c.hot_spot == X.Point(hot)
end

@testset "textcursor.c the blinker" begin
    a, b = (X.Graphical(new(:ClassTextCursor)) for _ in 1:2)
    drawn = []
    redraw(gr) = (push!(drawn, gr); nothing)               # void in C
    X.caret_blink_start(a, redraw)
    @test X.blink_owner() == a && !S.blink_off && S.blink_phases == 0 &&
        S.blink_interval == 500
    @test !X.caret_blink_hidden(a)
    blinker = X.TextCursor(new(:ClassTextCursor))
    @test X.blinkTextCursor(blinker) && S.blink_off && X.caret_blink_hidden(a) &&
        !X.caret_blink_hidden(b)
    @test length(drawn) == 1 && drawn[1] == a
    X.caret_blink_reset(b)
    @test S.blink_off                                               # b is not the owner
    X.caret_blink_reset(a)
    @test !S.blink_off && S.blink_phases == 0 && length(drawn) == 2
    X.caret_blink_damage(b, a)
    @test X.getNth1Chain(S.BlinkOwner, X.TWO) === nothing
    X.caret_blink_damage(a, b)
    @test X.getNth1Chain(S.BlinkOwner, X.TWO) == b
    foreach(_ -> X.blinkTextCursor(blinker), 1:20)                  # 20 * 500 ms: the timeout of 10 s
    @test S.blink_phases == 20 && !S.blink_off && S.BlinkTimer.status == X.NAME_idle
    X.blinkTextCursor(blinker)
    X.caret_blink_stop(b)
    @test S.blink_off && X.blink_owner() == a
    X.caret_blink_stop(a)
    @test !S.blink_off && X.blink_owner() === nothing && S.blink_changed === nothing &&
        drawn[end] == a
    @test X.blinkTextCursor(blinker) && !S.blink_off                # nobody blinks
end
