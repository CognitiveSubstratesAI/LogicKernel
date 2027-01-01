# ORIGINAL: test of packages/xpce/src/men/tabstack.jl. The expected values are worked out from tabstack.c (no xpce runs here).
include("booted_groups.jl")

stack() = held(X.TabStack(new(:ClassTabStack)))
"A stack with these tabs, put there without its messages; the first is on top."
function stack(names...)
    ts = stack()
    tabs = map(tab, names)
    for (i, t) in enumerate(tabs)
        show!(ts, t)
        X.@assign t status (i == 1 ? X.NAME_onTop : X.NAME_hidden)
        computed(t)
    end
    return (ts, tabs...)
end

@testset "tabs among other graphicals" begin               # tabstack.c count_tabs to labelsShownTabStack
    ts, a = stack("a")
    bar = show!(ts, box(0, 0, 5, 5))
    b = show!(ts, tab("b"))
    @test X.count_tabs(ts) == 2 && X.is_tab(b) && !X.is_tab(bar)
    @test X.first_tab(ts, false) == a && X.first_tab(ts, true) == b
    @test X.next_tab(ts, a) == b && X.next_tab(ts, b) === nothing
    @test X.first_tab(stack(), false) === nothing
    ts, a = stack("a")
    @test X.labelsShownTabStack(ts) && X.labelHeightTab(a) == 27
    @test X.hideSingleLabelTabStack(ts, X.ON) && !X.labelsShownTabStack(ts)
    @test X.labelHeightTab(a) == 0 && X.label_width_tab(a) == 0
    @test X.getLabelAreaTab(a) === nothing && X.getLabelButtonAreaTab(a) === nothing
    show!(ts, tab("b"))
    @test X.labelsShownTabStack(ts) && X.labelHeightTab(a) == 27
end

@testset "append and erase" begin                          # tabstack.c appendTabStack, eraseTabStack
    ts, (a, b, d) = stack(), map(tab, ("a", "b", "d"))
    foreach(t -> @test(X.appendTabStack(ts, t)), (a, b, d))
    @test values_of(ts.graphicals) == [a, b, d] && X.getOnTopTabStack(ts) == a
    @test b.status == X.NAME_hidden && b.displayed == X.OFF
    w = X.valInt(a.label_size.w)
    @test b.label_offset == int(w) && d.label_offset == int(2 * w)
    @test X.onTopTabStack(ts, d) && X.getOnTopTabStack(ts) == d && d.previous_top == a.name
    @test a.status == X.NAME_hidden
    @test X.eraseTabStack(ts, d) && X.getOnTopTabStack(ts) == a            # the one before it
    @test X.eraseTabStack(ts, a) && X.getOnTopTabStack(ts) == b            # the next one
    @test b.label_offset == X.ZERO
    @test X.eraseTabStack(ts, b) && X.getOnTopTabStack(ts) === nothing
end

@testset "the labels after a new layout" begin             # tabstack.c relayout_tab_stack, xpce 95c4a4e9c
    ts, a, b = stack("a", "b")
    X.layoutLabelsTabStack(ts)
    w = b.label_offset
    @test X.valInt(w) > 0
    X.@assign b label_offset X.ZERO
    X.relayout_tab_stack(ts)
    @test b.label_offset == w
end

@testset "cycle" begin                                     # tabstack.c cycleTabStack to keyTabStack
    ts, a, b, d = stack("a", "b", "d")
    on_top() = findfirst(==(X.getOnTopTabStack(ts)), [a, b, d])
    @test X.cycleDirectionTabStack(ts, X.NAME_next) && on_top() == 2
    @test X.cycleDirectionTabStack(ts, X.NAME_previous) && on_top() == 1
    @test X.cycleDirectionTabStack(ts, X.NAME_previous) && on_top() == 3   # around
    @test X.cycleDirectionTabStack(ts, X.NAME_next) && on_top() == 1
    b.active = X.OFF
    @test X.keyTabStack(ts, name("\\C-TAB")) && on_top() == 3              # b is passed over
    @test X.keyTabStack(ts, name("\\C-\\S-TAB")) && on_top() == 1
    @test X.keyTabStack(ts, name("\\C-<page_down>")) && on_top() == 3
    @test X.keyTabStack(ts, name("\\C-<page_up>")) && on_top() == 1
    @test !X.keyTabStack(ts, name("\\ex"))
    @test !X.cycleTabStack(stack("a")[1], true) && !X.cycleTabStack(stack(), true)
end

@testset "layout" begin                                    # tabstack.c layoutDialogTabStack
    ts, a, b = stack("a", "b")
    @test X.layoutDialogTabStack(ts, size_(200, 100))
    @test [(X.valInt(t.size.w), X.valInt(t.size.h)) for t in (a, b)] ==
        [(200, 73), (200, 73)]
    @test X.layoutDialogTabStack(stack(), X.DEFAULT)       # no tabs
end

@testset "the room of the labels" begin                    # tabstack.c label_limit, labelRoomTabStack, layoutLabelsTabStack
    @test X.label_limit([58, 154], 2, 150, 0) == 92        # the narrow one stays as it is
    @test X.label_limit([100, 10, 100], 3, 100, 0) == 45   # the others share what remains
    @test X.label_limit([10, 20], 2, 30, 0) == X.INT_MAX
    @test X.label_limit([10, 20], 2, X.INT_MAX, 15) == 15 &&
        X.label_limit([58, 154], 2, 150, 100) == 92
    ts, a, b = stack("edit", "abcdefghijklmnop")
    widths() = [X.valInt(t.label_size.w) for t in (a, b)]
    @test X.layoutLabelsTabStack(ts) && widths() == [58, 154] && X.isNil(b.shown_label)
    @test X.labelRoomTabStack(ts, int(150)) && widths() == [58, 92]
    @test X.isNil(a.shown_label) && str(b.shown_label) == "Abcdefg…" &&
        b.label_offset == int(58)
    @test X.labelRoomTabStack(ts, X.NIL) && widths() == [58, 154] && X.isNil(b.shown_label)
    classvar(:ClassTabStack, X.NAME_maxLabelWidth, int(100))
    X.layoutLabelsTabStack(ts)
    @test widths() == [58, 100] && str(b.shown_label) == "Abcdefgh…"
    classvar(:ClassTabStack, X.NAME_maxLabelWidth, X.ZERO)
    X.layoutLabelsTabStack(ts)
    @test widths() == [58, 154]
end

@testset "events" begin                                    # tabstack.c eventTabStack
    ts, a, b = stack("a", "b")
    X.layoutLabelsTabStack(ts)
    w = X.valInt(a.label_size.w)
    @test X.eventTabStack(ts, event(X.NAME_msLeftDown; x=w + 10, y=-5))
    @test X.getOnTopTabStack(ts) == b
end
