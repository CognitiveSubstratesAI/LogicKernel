# ORIGINAL: test of packages/xpce/src/win/dialog.jl. The expected values are worked out from dialog.c (no xpce runs here).
include("booted_windows.jl")

dialog() = held(X.Dialog(new(:ClassDialog, X.DEFAULT, size_(200, 100))))
function show!(d, gr)
    X.appendChain(d.graphicals, gr)
    X.@assign gr device d
    return gr
end
keyed(s, key) = (b=held(button(s)); X.@assign b accelerator name(key); b)
taken(letters) =
    [i - 1 in Int.(collect(letters)) ? 0x01 : 0x00 for i in 1:X.ACC_CHARSETSIZE]
none() = zeros(UInt8, X.ACC_CHARSETSIZE)

@testset "make" begin                                      # dialog.c initialiseDialog, getBorderDialog
    d = dialog()
    @test (X.valInt(d.gap.w), X.valInt(d.gap.h)) == (10, 8)
    @test X.isDefault(d.border) && X.getBorderDialog(d) == d.gap
    @test d.size_given == X.NAME_none && d.tile.object == d
    @test all(
        ==(X.ZERO),
        (d.tile.horShrink, d.tile.verShrink, d.tile.horStretch, d.tile.verStretch)
    )
    d.border = size_(3, 4)
    @test X.getBorderDialog(d) == d.border
end

@testset "the size that is given" begin                    # dialog.c setDialog
    d = dialog()
    d.tile = X.NIL
    @test X.widthDialog(d, int(150)) && d.size_given == X.NAME_width
    @test numbers(d.area) == (0, 0, 150, 100)
    @test X.heightDialog(d, int(60)) && d.size_given == X.NAME_both
    d = dialog()
    d.tile = X.NIL
    @test X.heightDialog(d, int(60)) && d.size_given == X.NAME_height
    @test X.sizeDialog(d, size_(70, 80)) && d.size_given == X.NAME_both
    @test numbers(d.area) == (0, 0, 70, 80)
    d.size_given = name("other")                           # just in case
    @test X.setDialog(d, int(1), X.DEFAULT, X.DEFAULT, X.DEFAULT) &&
        d.size_given == X.NAME_none
end

@testset "members" begin                                   # dialog.c getMemberDialog, defaultButtonDialog
    d = dialog()
    ok, cancel, out = show!(d, held(button("ok"))),
    show!(d, held(button("cancel"))),
    held(button("out"))
    @test X.getMemberDialog(d, name("cancel")) == cancel && X.getMemberDialog(d, ok) == ok
    @test X.getMemberDialog(d, out) === nothing && !X.memberDialog(d, out) &&
        X.memberDialog(d, ok)
    @test values_of(X.getMembersDialog(d)) == [ok, cancel]
    @test X.defaultButtonDialog(d, ok) && ok.default_button == X.ON
    @test X.defaultButtonDialog(d, cancel)
    @test cancel.default_button == X.ON && ok.default_button == X.OFF
    @test X.activeDialog(d, X.OFF) && X.getActiveDialog(d) == X.OFF && d.active == X.ON
end

@testset "accelerators" begin                              # dialog.c accelerator_items to any_common
    d = dialog()
    save, quit = show!(d, keyed("save", "\\es")), show!(d, keyed("quit", "\\eq"))
    label = show!(d, held(X.Label(new(:ClassLabel, name("text"), name("Text")))))
    X.@assign label accelerator name("\\et")
    items = held(X.Chain(new(:ClassChain)))
    X.accelerator_items(d, items, X.NIL)
    @test values_of(items) == [save, quit, label]
    marks = none()
    X.reserve_accelerators(items, marks)                   # a label cannot act on one
    @test values_of(items) == [save, quit] && X.isNil(label.accelerator) && marks == none()
    X.mark_dialog_accelerators(d, X.ACC_ALL, marks)
    @test marks == taken("sq")
    weak, strong = none(), none()
    X.mark_dialog_accelerators(d, X.ACC_WEAK, weak)
    X.mark_dialog_accelerators(d, X.ACC_STRONG, strong)
    @test weak .| strong == marks && !X.any_common(weak, strong)
    @test X.any_common(marks, taken("xq")) && !X.any_common(marks, taken("xy"))
    @test !X.is_page_window(d) && isempty(values_of(X.frame_dialogs(d)))
end

@testset "the page of a tab" begin                         # dialog.c is_page_window
    d, tab, inner = dialog(), record(X.Device, :ClassTab), record(X.Device, :ClassDevice)
    tab.device = X.NIL
    inner.device = tab
    d.device = inner
    @test X.is_page_window(d)
    inner.device = X.NIL
    @test !X.is_page_window(d)
end
