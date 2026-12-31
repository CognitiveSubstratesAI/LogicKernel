# ORIGINAL: test of packages/xpce/src/gra/scrollbar.jl: the thumb. The expected values are worked out from scrollbar.c compute_bubble (no
# xpce runs here).
include("booted_windows.jl")

classvar(:ClassScrollBar, X.NAME_minThumbLength, X.DEFAULT)
"A vertical bar of 16 x `h` that shows `view` of `len` from `start`."
function bar(h, len, start, view)
    sb = record(X.ScrollBar, :ClassScrollBar)
    sb.orientation = X.NAME_vertical
    sb.area = area(0, 0, 16, h)
    sb.length, sb.start, sb.view = int(len), int(start), int(view)
    return sb
end
"(start, length) of the thumb."
function thumb(sb; bar_start=0, fixed=false)
    bi = X.bubble_info()
    X.compute_bubble(sb, bi, bar_start, X.MIN_BUBBLE, fixed)
    return (bi.start, bi.length)
end

@testset "the thumb" begin                                 # scrollbar.c compute_bubble, xpce a0c9b6b6d
    @test thumb(bar(100, 200, 50, 100)) == (25, 50)
    # a huge document: twice the width of the bar, over the remaining free space
    @test thumb(bar(100, 1000, 0, 100)) == (0, 32)
    @test thumb(bar(100, 1000, 450, 100)) == (34, 32)
    @test thumb(bar(100, 1000, 900, 100)) == (68, 32)      # flush with the end
    @test thumb(bar(100, 1000, 1000, 100)) == (68, 32)
    @test thumb(bar(100, 1000, 900, 100); bar_start=10) == (58, 32)
    @test thumb(bar(100, 0, 0, 100)) == (0, 100)           # all is shown
    @test thumb(bar(100, 50, 0, 100)) == (0, 100)
    @test thumb(bar(20, 1000, 900, 100)) == (0, 20)        # no longer than the bar
    classvar(:ClassScrollBar, X.NAME_minThumbLength, int(8))
    @test thumb(bar(100, 1000, 0, 10)) == (0, 8)
    classvar(:ClassScrollBar, X.NAME_minThumbLength, int(3))
    @test thumb(bar(100, 1000, 0, 10)) == (0, X.MIN_BUBBLE)
    classvar(:ClassScrollBar, X.NAME_minThumbLength, X.DEFAULT)
end

@testset "the place of the pointer" begin                  # scrollbar.c promilage_event_scrollbar, xpce a0c9b6b6d
    at = Ref(0)
    standin(:offset_event_scrollbar, (sb, ev) -> at[])
    standin(:arrow_height_scrollbar, sb -> 0)
    ev = event(X.NAME_msMiddleDown)
    place(sb, y) = (at[]=y; X.valInt(X.promilage_event_scrollbar(sb, ev)))
    sb = bar(100, 1000, 0, 100)                            # a thumb of 32: its centre goes to the pointer
    @test [place(sb, y) for y in (0, 16, 50, 84, 100)] == [0, 0, 500, 1000, 1000]
    @test place(bar(100, 50, 0, 100), 70) == 0             # no free space
end
