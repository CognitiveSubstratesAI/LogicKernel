# ORIGINAL: test of packages/xpce/src/men/textitem.jl. The expected values are read from textitem.c (no xpce runs here). The
# browser of the completions needs win/browser.c: not tested.
include("booted_items.jl")

item(args...) = X.TextItem(new(:ClassTextItem, name("apple"), args...))
text(ti) = str(ti.value_text.string)
size_of(ti) = (
    X.requestComputeGraphical(ti, X.DEFAULT);
    X.ComputeGraphical(ti);
    numbers(ti.area)[3:4]
)
isdefined(X.GD, :GREY50_COLOUR) || (X.GD.GREY50_COLOUR = record(X.Colour, :ClassColour))

@testset "create" begin
    ti = item(name("abc"))
    @test str(ti.label) == "Apple:" && text(ti) == "abc" && str(ti.print_name) == "abc"
    @test ti.selection == name("abc") && ti.default_value == name("abc") &&
        ti.type == X.nameToType(name("name"))
    @test ti.style == X.NAME_normal && ti.advance == X.NAME_next && ti.editable == X.ON
    @test X.isDefault(ti.value_set) && X.isNil(ti.icon) && X.isNil(ti.placeholder) &&
        ti.hor_stretch == int(100)
    @test text(item()) == "" && item(int(5)).type == X.GD.TypeInt &&
        text(item(int(5))) == "5"
    @test item(X.ON).type == X.nameToType(X.getClassNameObject(X.ON))
    @test X.getModifiedTextItem(ti) == X.OFF
end

@testset "selection" begin
    ti = item(name("abc"))
    @test X.displayedValueTextItem(ti, name("def")) && X.getModifiedTextItem(ti) == X.ON
    @test ti.selection == name("abc") && str(X.getDisplayedValueTextItem(ti)) == "def"
    @test X.getSelectionTextItem(ti) == name("def") && X.getModifiedTextItem(ti) == X.OFF
    @test X.selectionTextItem(ti, name("xyz")) && text(ti) == "xyz" &&
        str(ti.print_name) == "xyz"
    @test X.clearTextItem(ti) && text(ti) == "" && X.getModifiedTextItem(ti) == X.ON
    @test X.resetTextItem(ti) && text(ti) == "xyz"
    @test X.restoreTextItem(ti) && text(ti) == "abc" && ti.selection == name("abc")
    @test X.defaultTextItem(ti, name("new")) && text(ti) == "new"
    @test X.modifiedTextItem(ti, X.ON) && str(ti.print_name) == "" &&
        X.getModifiedTextItem(ti) == X.ON

    n = item(int(5))
    X.displayedValueTextItem(n, name("x1"))
    @test X.getSelectionTextItem(n) === nothing && n.selection == int(5)      # cannot convert text
    X.displayedValueTextItem(n, name("17"))
    @test X.getSelectionTextItem(n) == int(17)
end

@testset "apply" begin
    other = button("pear", X.NIL)
    ti = item(name("abc"), new(:ClassMessage, other, X.NAME_name, X.Arg(1)))
    @test !X.applyTextItem(ti, X.OFF) && str(other.name) == "pear"           # not modified
    @test X.applyTextItem(ti, X.ON) && str(other.name) == "abc"
    X.displayedValueTextItem(ti, name("def"))
    @test X.applyTextItem(ti, X.OFF) && str(other.name) == "def"
    X.displayedValueTextItem(ti, name("ghi"))
    @test X.executeTextItem(ti) && str(other.name) == "ghi"
    X.displayedValueTextItem(ti, name("jkl"))
    X.@assign ti advance X.NAME_clear
    @test X.enterTextItem(ti, int(13)) && str(other.name) == "jkl" && text(ti) == ""
    @test !X.applyTextItem(item(), X.ON)
end

@testset "size" begin
    ti = item(name("abc"))
    w, h = size_of(ti)
    vt = ti.value_text
    vx, vy, vw, vh = numbers(vt.area)
    # the label of 6 characters and one more; the base line of the text is 4 lower, its border
    @test (vx, vy) == (7 * 8, 0) && w == vx + vw && h == max(vh, 16 + 1 + 1)
    @test X.getLabelWidthTextItem(ti) == int(56) &&
        X.valInt(X.getReferenceTextItem(ti).y) == 16
    @test X.labelWidthTextItem(ti, int(100)) && X.getLabelWidthTextItem(ti) == int(100)
    @test X.valueWidthTextItem(ti, int(100)) && ti.length == int(12) &&
        ti.value_width == int(100)
    @test size_of(ti)[1] == 200
    @test X.valueWidthTextItem(ti, int(9)) && ti.length == int(2)
    X.labelWidthTextItem(ti, X.DEFAULT)
    X.geometryTextItem(ti, X.DEFAULT, X.DEFAULT, int(156), X.DEFAULT)
    @test ti.value_width == int(100)
    X.geometryTextItem(ti, X.DEFAULT, X.DEFAULT, int(60), X.DEFAULT)
    @test ti.value_width == int(15)
    @test X.lengthTextItem(ti, int(10)) && ti.length == int(10) &&
        X.isDefault(ti.value_width) && ti.hor_stretch == X.ZERO
    @test X.showLabelTextItem(ti, X.OFF) && X.getLabelWidthTextItem(ti) == X.ZERO

    @test X.text_item_combo_width(ti) == 0 && X.text_item_clear_width(ti) == 0 &&
        X.text_item_icon_width(ti) == 0
    before = size_of(ti)[1]
    X.clearImageTextItem(ti, image(10, 10))
    X.iconTextItem(ti, image(40, 10))
    @test X.text_item_clear_width(ti) == 18 && X.text_item_icon_width(ti) == 48 &&
        size_of(ti)[1] == before + 66
    @test X.clear_icon_shown(ti)
    X.clearTextItem(ti)
    @test !X.clear_icon_shown(ti) && X.text_item_clear_width(ti) == 18
    X.editableTextItem(ti, X.OFF)
    @test X.text_item_clear_width(ti) == 0
    X.clearImageTextItem(ti, X.DEFAULT)
    @test X.isNil(ti.clear_image)
end

@testset "completions" begin
    ti = item(name("abc"))
    @test X.getHasCompletionsTextItem(ti) == X.OFF
    set = X.Chain(new(:ClassChain, name("abc"), name("abd")))
    @test X.valueSetTextItem(ti, set) && ti.style == X.NAME_comboBox
    @test X.getHasCompletionsTextItem(ti) == X.ON &&
        X.getCompletionsTextItem(ti, name("a")) == set
    @test X.combo_flags(ti) == X.TEXTFIELD_COMBO && X.text_item_combo_width(ti) == 22 + 8
    dir, file, files = ntuple(_ -> Ref{X.PceAny}(nothing), 3)
    @test X.completions(ti, name("a"), X.OFF, dir, file, files)
    @test X.isNil(dir[]) && str(file[]) == "a" && files[] == set
    @test X.completions(ti, name("a"), X.ON, dir, file, files) && str(file[]) == ""
    @test X.valueSetTextItem(ti, X.NIL) && ti.style == X.NAME_normal &&
        X.getCompletionsTextItem(ti, name("a")) === nothing
    @test !X.completions(ti, name("a"), X.OFF, dir, file, files)
    @test !X.completerShownDialogItem(ti) && X.quitCompleterDialogItem(ti)

    X.styleTextItem(ti, X.NAME_stepper)
    @test X.combo_flags(ti) == 0x08 && X.text_item_combo_width(ti) == 30
    X.statusTextItem(ti, X.NAME_increment)
    @test X.combo_flags(ti) == 0x18
    X.statusTextItem(ti, X.NAME_decrement)
    @test X.combo_flags(ti) == 0x28
end

@testset "events" begin
    ti = item(name("abc"))
    X.styleTextItem(ti, X.NAME_stepper)
    w, h = size_of(ti)
    at(x, y) = X.getIncDecTextItem(ti, event(X.NAME_msLeftDown; x=x, y=y))
    @test at(w - 30, 1) == X.NAME_increment && at(w - 1, h - 1) == X.NAME_decrement
    @test at(w - 31, 1) === nothing && at(w, 1) === nothing && at(w - 1, h + 1) === nothing
    @test !X.stepTextItem(ti, X.NAME_cursorUp) && !X.stepTextItem(ti, X.NAME_cursorLeft)   # nothing to step

    other = button("pear", X.NIL)
    ti = item(name("abc"))
    X.clearImageTextItem(ti, image(10, 10))
    X.iconTextItem(ti, image(40, 10))
    X.@assign ti icon_message new(:ClassMessage, other, X.NAME_name, name("hit"))
    w, h = size_of(ti)
    down(x) = X.eventTextItem(ti, event(X.NAME_msLeftDown; x=x, y=5))
    @test down(w - 48 - 5) && text(ti) == "" && str(other.name) == "pear"    # the clear image
    @test down(w - 47) && str(other.name) == "hit"
    X.@assign ti active X.OFF
    @test !down(w - 47)
    @test X.getPointedTextItem(ti, nothing) === nothing
end

@testset "the text does the rest" begin
    ti = item(name("abc"))
    @test X.catchAllTextItem(ti, X.NAME_caret, 1, X.PceAny[int(1)]) &&
        ti.value_text.caret == int(1)
    @test X.getCatchAllTextItem(ti, X.NAME_caret, 0, X.PceAny[]) == int(1)
    @test X.hasSendMethodTextItem(ti, X.NAME_caret) &&
        X.hasSendMethodTextItem(ti, X.NAME_paste)
    @test X.hasGetMethodTextItem(ti, X.NAME_caret) &&
        !X.hasGetMethodTextItem(ti, name("no_such_method"))
    @test X.getSendMethodTextItem(ti, X.NAME_caret) !== nothing &&
        X.getGetMethodTextItem(ti, X.NAME_caret) !== nothing
    @test !X.WantsKeyboardFocusTextItem(ti)      # not displayed on anything
end

@testset "draw" begin
    ti = item(name("abc"))
    w, h = size_of(ti)
    vx, vy, vw, vh = numbers(ti.value_text.area)
    drawn()
    @test X.RedrawAreaTextItem(ti, ti.area)
    seen = drawn()
    @test seen[1] ==
        (:str_label, "Apple:", 0, FONT, 0, 4, 48, h, ti.label_format, X.NAME_top, 0)
    @test seen[2] == (:ws_entry_field, ti, vx, 0, vw, vh, 0, X.TEXTFIELD_EDITABLE)
    @test !any(d -> d[1] === :str_string && d[2] == "type", seen)
    X.clearTextItem(ti)
    X.placeholderTextItem(ti, name("type"))
    X.@assign ti active X.OFF
    X.RedrawAreaTextItem(ti, ti.area)
    seen = drawn()
    @test seen[1][end] == X.LABEL_INACTIVE && seen[2][end] == 0
    # the class variable gives no colour here, so the grey
    @test (:r_colour, X.GD.GREY50_COLOUR) in seen
    @test (
        :str_string,
        "type",
        FONT,
        vx + 4,
        4,
        vw - 8,
        vh - 8,
        ti.value_text.format,
        X.NAME_top,
        X.NIL,
        0
    ) in seen
end
