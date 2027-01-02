# ORIGINAL: test of packages/xpce/src/men/dialogitem.jl. The expected values are read from dialogitem.c (no xpce runs here).
include("booted_items.jl")

key(s) = X.CtoKeyword("\\e" * s)
objects(items...) = X.Chain(new(:ClassChain, items...))
letters(items...) = [str(b.accelerator) for b in items]
marked(taken) = String(Char.(findall(!=(0x00), taken) .- 1))

@testset "create" begin
    di = X.DialogItem(new(:ClassDialogItem, name("open_file")))
    @test str(di.name) == "open_file" && str(di.label) == "Open file:"       # class variable label_suffix
    @test di.status == X.NAME_inactive && di.accelerator_fixed == X.OFF &&
        di.auto_align == X.ON
    @test X.isDefault(di.reference) && X.isDefault(di.label_width) &&
        X.isDefault(di.accelerator)
    @test X.isNil(di.message) && X.isNil(di.popup) && X.isNil(di.above)
    b = button("open_file")
    @test str(b.label) == "Open file"                                        # its own suffix is empty
    @test X.nameDialogItem(b, name("quit")) && str(b.label) == "Quit" &&
        str(b.name) == "quit"
    @test str(X.getMnemonicNameDialogItem(b, name("quit"))) == "q"
    @test X.getMnemonicNameDialogItem(b, name("apple")) === nothing
    @test X.getModifiedDialogItem(di) == X.OFF && X.modifiedDialogItem(di, X.OFF)
    @test X.statusDialogItem(di, X.NAME_active) && di.status == X.NAME_active
    @test X.cancelDialogItem(di) && di.status == X.NAME_inactive
    @test X.showDialogItem(di, X.OFF) && X.getShowDialogItem(di) == X.OFF
    @test X.getReferenceDialogItem(di) === nothing
    p = new(:ClassPoint, int(3), int(4))
    X.@assign di reference p
    @test X.getReferenceDialogItem(di) == p
end

@testset "another device" begin
    a, b = button("apple"), button("pear")
    dev = new(:ClassDevice)
    @test X.deviceDialogItem(a, dev) && X.deviceDialogItem(b, dev) && a.device == dev
    @test X.belowGraphical(a, b) && a.below == b && b.above == a && X.isNil(a.above) &&
        X.isNil(b.below)
    @test X.deviceDialogItem(a, X.NIL) && X.isNil(a.device)
    @test X.isNil(a.below) && X.isNil(b.above)
end

@testset "one accelerator" begin
    @test str(X.normaliseAccelerator(name("S"))) == "\\es" &&
        str(X.normaliseAccelerator(name("7"))) == "\\e7"
    for s in ("sa", "-", "", "\\es")
        @test X.normaliseAccelerator(name(s)) == name(s)
    end
    wide = X.UTF8ToName("\u436")
    @test X.normaliseAccelerator(wide) == wide &&
        X.name_chars(wide) == [0x36, 0x04, 0x00, 0x00, 0x00]
    @test X.normaliseAccelerator(X.NIL) == X.NIL

    b = button("apple")
    @test !X.fixedAccelerator(b) && X.wantsAccelerator(b) && !X.strongAccelerator(b)
    @test X.acceleratorDialogItem(b, name("s")) && b.accelerator == key("s")
    @test X.fixedAccelerator(b) && !X.wantsAccelerator(b) && X.strongAccelerator(b)
    @test X.currentAccelerator(b) == key("s")
    @test X.acceleratorDialogItem(b, X.DEFAULT) && X.isDefault(b.accelerator) &&
        !X.fixedAccelerator(b)
    X.autoAccelerator(b, key("a"))
    @test b.accelerator == key("a") && !X.fixedAccelerator(b)
    @test !X.strongAccelerator(b)                                            # apple prefers no letter
    q = button("quit")
    X.autoAccelerator(q, key("u"))
    @test !X.strongAccelerator(q)
    X.autoAccelerator(q, key("q"))
    @test X.strongAccelerator(q)
    @test X.preferred_letter(q, "Quit") == Int('q') && X.preferred_letter(q, "Leave") == 0
    @test X.keyedButton(button("cancel")) && !X.keyedButton(q)
    X.defaultButtonButton(q, X.ON)
    @test X.keyedButton(q)
end

@testset "acc_index" begin
    used = zeros(UInt8, X.ACC_CHARSETSIZE)
    use(c) = used[Int(c) + 1] = 1
    a = X.abin()
    a.label, a.index = X.cstr("Save All fa 2x"), -1
    step() = X.acc_index(a, used) ? (Char(a.acc), a.index) : nothing
    @test step() == ('s', 0)
    use('s')
    @test step() == ('a', 5)                     # the first letter of the next word
    use('a')
    @test step() == ('f', 9)
    use('f')
    @test step() == ('x', 13) && a.mode == X.ACC_LOWER     # no word, no capital: a small letter after the last index
    a.label, a.index, a.mode = X.cstr("saVe"), -1, X.ACC_WSEP
    @test step() == ('v', 2)                     # no word begins with a free letter: a capital
    use('v')
    @test step() == ('e', 3) && a.mode == X.ACC_LOWER
    a.label, a.index, a.mode = X.cstr("7-9"), -1, X.ACC_WSEP
    @test step() == ('7', 0) && a.mode == X.ACC_DIGIT
    use('7')
    @test step() == ('9', 2) && step() === nothing
    a.label, a.index, a.mode = X.cstr(""), -1, X.ACC_WSEP
    @test X.acc_index(a, nothing) == false
end

@testset "accelerators of a dialog" begin
    apple, apricot, cancel, quit, fixed = button.((
        "apple", "apricot", "cancel", "quit", "xray"
    ))
    X.acceleratorDialogItem(fixed, name("p"))
    taken = zeros(UInt8, X.ACC_CHARSETSIZE)
    all = objects(apple, apricot, cancel, quit, fixed)
    @test X.assignAcceleratorsTaken(all, name("\\e"), X.NAME_label, taken)
    # both begin with an a, the p of apricot is fixed for another one; Escape runs cancel
    @test letters(apple, apricot, cancel, quit, fixed) ==
        ["\\ea", "\\er", nothing, "\\eq", "\\ep"]
    @test X.isNil(cancel.accelerator) && marked(taken) == "apqr"

    # the weak letters of another dialog are avoided, but for a preferred one
    soft = zeros(UInt8, X.ACC_CHARSETSIZE)
    soft[Int('a') + 1] = soft[Int('q') + 1] = 1
    taken = zeros(UInt8, X.ACC_CHARSETSIZE)
    @test X.assignAcceleratorsSoft(
        objects(apple, apricot, quit), name("\\e"), X.NAME_label, taken, soft
    )
    @test letters(apple, apricot, quit) == ["\\ep", "\\er", "\\eq"]

    # a word whose letter is taken: the next word is tried, xpce answers \es for "File save" beside a fixed f
    xray, filesave = button("xray"), button("file_save")
    X.acceleratorDialogItem(xray, name("f"))
    taken = zeros(UInt8, X.ACC_CHARSETSIZE)
    @test X.assignAcceleratorsTaken(
        objects(xray, filesave), name("\\e"), X.NAME_label, taken
    )
    @test letters(xray, filesave) == ["\\ef", "\\es"]

    # buttons first, then the others
    item = X.DialogItem(new(:ClassDialogItem, name("quit")))
    @test X.assignAccelerators(objects(item, quit), name("\\e"), X.NAME_label)
    @test letters(item, quit) == ["\\eu", "\\eq"]
    @test X.assignAccelerators(objects(), name("\\e"), X.NAME_label)
end

@testset "labels" begin
    b = button("apple")
    X.obtainClassVariablesObject(b)
    w, h, isimage = Ref(0), Ref(0), Ref(true)
    @test X.dia_label_size(b, w, h, isimage) && (w[], h[], isimage[]) == (40, 16, false)
    drawn()
    X.RedrawLabelDialogItem(b, 5, 10, 20, 100, 50, X.NAME_center, X.NAME_top, 1)
    @test drawn() ==
        [(:str_label, "Apple", 5, FONT, 10, 20, 100, 50, X.NAME_center, X.NAME_top, 1)]

    img = image(40, 10)
    X.assignGraphical(b, X.NAME_label, img)
    @test X.dia_label_size(b, w, h, isimage) && (w[], h[], isimage[]) == (40, 10, true)
    for (hadjust, vadjust, x, y) in (
        (X.NAME_left, X.NAME_top, 10, 20), (X.NAME_center, X.NAME_center, 40, 40),
        (X.NAME_right, X.NAME_bottom, 70, 60)
    )
        X.RedrawLabelDialogItem(b, 0, 10, 20, 100, 50, hadjust, vadjust, 0)
        @test drawn() == [(:r_image, img, 0, 0, x, y, 40, 10)]
    end

    m = record(X.CharArray, :ClassMarkup)
    X.dia_text_label_size(m, FONT, w, h)
    @test (w[], h[]) == (42, 16)                 # 41.3 and 15.5, up to whole pixels
    X.dia_draw_text_label(
        m, 5, FONT, 10, 20, 100, 50, X.NAME_center, X.NAME_bottom, X.LABEL_INACTIVE
    )
    (f, spec, x, y), = drawn()
    @test (f, x, y) == (:r_markup, 39, 54)
    @test spec.markup == m && spec.font == FONT && spec.inactive && spec.accelerator == 5
    @test spec.alignment == X.NAME_left && spec.ellipsize == X.NAME_none &&
        spec.width == 0.0
end

@testset "drawing helpers" begin
    c = name("c_fill")
    X.r_pill(0, 0, 30, 11, c)
    @test drawn() == [
        (:r_arc, 0, 0, 11, 11, 0, 360, X.NAME_none, c),
        (:r_arc, 19, 0, 11, 11, 0, 360, X.NAME_none, c),
        (:r_box, 5, 0, 19, 11, 0, c)
    ]
    X.r_pill(0, 0, 11, 11, c)
    @test length(drawn()) == 2
    X.r_pill_outline(0, 0, 30, 10)
    @test drawn() == [
        (:r_arc, 0, 0, 10, 10, 90, 180, X.NAME_none, X.NIL),
        (:r_arc, 20, 0, 10, 10, 270, 180, X.NAME_none, X.NIL),
        (:r_line, 5, 0, 25, 0), (:r_line, 5, 10, 25, 10)
    ]
    X.r_chevron(1.0, 2.0, 8.0, 3.0)
    seen = drawn()
    @test first.(seen) == [:r_thickness, :r_dash, :r_polygon, :r_thickness]
    @test [(p.x, p.y) for p in seen[3][2]] == [(1.0, 2.0), (5.0, 6.0), (9.0, 2.0)] &&
        seen[3][3:4] == (3, false)
    @test seen[1][2] == 3.0 && seen[4][2] == 1.0
end

@testset "focus and events" begin
    b = button("apple")
    @test !X.hasInputFocusDialogItem(b) && !X.advanceEventDialogItem(b, event(X.NAME_TAB))
    w = window(b)
    b.device = w
    @test X.hasInputFocusDialogItem(b)
    @test !X.advanceEventDialogItem(b, event(X.NAME_TAB; buttons=X.BUTTON_control))
    w.input_focus = X.OFF
    @test !X.hasInputFocusDialogItem(b)
    b.device = X.NIL
    @test !X.eventDialogItem(b, event(X.NAME_msLeftUp))
    di = X.DialogItem(new(:ClassDialogItem, name("apple")))
    @test !X.keyDialogItem(di, key("a"))
end
