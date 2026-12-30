# ORIGINAL: test of packages/xpce/src/men/tab.jl. The expected values are worked out from tab.c (no xpce runs here).
include("booted_groups.jl")

label_size(t) = (X.computeLabelTab(t); (X.valInt(t.label_size.w), X.valInt(t.label_size.h)))
"The class variable must not change when a tab computes its label."
const MINIMUM = X.Size(X.getClassVariableValueObject(tab("first"), X.NAME_labelSize))

@testset "the pill" begin                                  # tab.c close_button_size to pill_padding
    @test (X.close_button_size(22), X.close_button_size(5)) == (12, 6)
    @test X.pill_height(27) == 22 && X.pill_padding(27) == 2 + 11
end

@testset "size of the label" begin                         # tab.c icon_size to computeLabelTab
    t = tab("edit")                                        # Edit: 32 x 16
    @test t.status == X.NAME_onTop && t.label_offset == X.ZERO && X.isNil(t.icon)
    @test label_size(t) == (32 + 2 * 13, 16 + 2 * 3 + 5)
    @test X.closableTab(t, X.ON) && X.text_right(t, 27) == 2 + div(22 + 12, 2) + 4
    @test label_size(t) == (32 + 13 + 23, 27)
    img = image(10, 8)
    @test X.iconTab(t, img) && t.icon == img
    @test refs((w, h) -> X.icon_size_tab(t, w, h), 2) == (16, 13) # 0.8 of the text
    @test X.text_left(t, 27) == 2 + 4 + 16 + 4 && label_size(t) == (32 + 26 + 23, 27)
    t = tab("edit")
    X.labelDialogGroup(t, X.NAME_)
    @test label_size(t) == (50, 27)                        # the minimum width
    X.iconTab(t, image(100, 16))
    @test label_size(t) == (2 * 8 + (2 + 4 + 81 + 4) + 13 - 2 * 13, 27)
    @test (X.valInt(MINIMUM.w), X.valInt(MINIMUM.h)) == (50, 24)
end

@testset "areas" begin                                     # tab.c getLabelAreaTab to computeTab
    t = tab("edit")
    show!(t, box(0, 0, 60, 20))
    @test computed(t) == (0, -27, 60 + 2 * 15, 20 + 2 * 8 + 27)
    @test X.labelHeightTab(t) == 27 && X.label_width_tab(t) == 58
    @test X.getLabelHeightTab(t) == int(27)
    @test numbers(X.getLabelAreaTab(t)) == (2, 0, 58 - 4, 22)
    @test numbers(X.getLabelButtonAreaTab(t)) == (58 - 2 - 17, 5, 12, 12)
    @test X.getCloseButtonAreaTab(t) === nothing
    t.closable = X.ON
    @test numbers(X.getCloseButtonAreaTab(t)) == (39, 5, 12, 12)
    t.closable = X.OFF
    @test X.labelOffsetTab(t, int(20)) && numbers(X.getLabelAreaTab(t))[1] == 22
    t.size = size_(200, 100)
    @test computed(t) == (0, -27, 200, 127)
end

@testset "a label that is too wide" begin                  # tab.c naturalLabelWidthTab to labelLimitTab
    t = tab("abcdefghijklmnop")                            # 16 * 8, and 13 at either end
    @test X.naturalLabelWidthTab(t) == 154 && X.isNil(t.label_limit) &&
        X.isNil(t.shown_label)
    computed(t)
    @test X.getEllipsizedLabelTab(t) === nothing
    @test X.labelLimitTab(t, int(92))
    @test label_size(t) == (92, 27) && str(t.shown_label) == "Abcdefg…"   # 66 pixels: eight characters
    @test X.getEllipsizedLabelTab(t) == t.label && str(t.label) == "Abcdefghijklmnop"
    @test X.naturalLabelWidthTab(t) == 154
    drawn()
    X.RedrawAreaTab(t, area(-100, -100, 400, 400))
    @test (
        :str_label, "Abcdefg…", 0, FONT, 13, -27, 66, 22, X.NAME_left, X.NAME_center, 0
    ) in drawn()
    @test X.labelLimitTab(t, int(20)) && label_size(t) == (50, 27) &&
        str(t.shown_label) == "Ab…"
    @test X.labelLimitTab(t, X.NIL) && label_size(t) == (154, 27) && X.isNil(t.shown_label)
    # char_array <-ellipsize
    short(at...) = X.getPCE(name("apple"), X.NAME_ellipsize, FONT, int(32), at...)
    @test (str(short()), str(short(X.NAME_start)), str(short(X.NAME_middle))) ==
        ("app…", "…ple", "ap…e")
    @test X.getPCE(name("apple"), X.NAME_ellipsize, FONT, int(40)) == name("apple")
end

@testset "events" begin                                    # tab.c inEventAreaTab to labelEventTab
    t = tab("edit")
    computed(t)
    inside(x, y) = X.inEventAreaTab(t, int(x), int(y))
    @test inside(10, -5) && !inside(100, -5) && !inside(0, -5) && !inside(10, -27) &&
        inside(10, 5)
    @test X.statusTab(t, X.NAME_hidden) && t.displayed == X.OFF
    @test inside(10, -5) && !inside(10, 5)
    @test !X.eventTab(t, event(X.NAME_msLeftDown; x=10, y=5))              # hidden
    @test !X.eventTab(t, event(X.NAME_msLeftDown; x=100, y=-5))            # beside the label
    @test X.statusTab(t, X.NAME_onTop) && t.displayed == X.ON
    @test !X.labelEventTab(t, event(X.NAME_msLeftUp))
    ts = held(X.TabStack(new(:ClassTabStack)))
    show!(ts, t)
    @test X.labelEventTab(t, event(X.NAME_msLeftDown))
    @test X.activeTab(t, X.OFF) && t.active == X.OFF
    @test !X.labelEventTab(t, event(X.NAME_msLeftDown))
end

@testset "drawing" begin                                   # tab.c draw_contents to RedrawAreaTab
    t = tab("edit")
    show!(t, box(0, 0, 60, 20))
    computed(t)
    a = area(-100, -100, 400, 400)
    show_it() = (drawn(); X.RedrawAreaTab(t, a); drawn())
    label = (:str_label, "Edit", 0, FONT, 13, -27, 32, 22, X.NAME_left, X.NAME_center, 0)
    contents = (:r_smooth_box, 0, 0, 90, 36, 6, X.NIL)
    seen = show_it()
    @test label in seen && contents in seen && (:d_clip, 1, 1, 88, 34) in seen
    @test numbers(a) == (-100, -100, 400, 400)
    fg, bg, mix = (record(X.Colour, :ClassColour) for _ in 1:3)
    pill(fill) = (:r_smooth_box, 2, -27, 54, 22, 11.0, fill)
    @test !(pill(X.NIL) in seen)                           # <-indicator_colour is @nil
    note(:r_colour, fg)
    note(:r_background, bg)
    note(:getMixColour, mix)
    classvar(:ClassTab, X.NAME_indicatorColour, fg)
    @test pill(X.NIL) in show_it() && (:r_thickness, 2) in show_it()
    t.status = X.NAME_hidden
    seen = show_it()
    @test pill(mix) in seen && label in seen && !(contents in seen)
    @test (:getMixColour, bg, fg, X.toNum(0.08)) in seen &&
        (:getMixColour, fg, bg, X.toNum(0.35)) in seen
end
