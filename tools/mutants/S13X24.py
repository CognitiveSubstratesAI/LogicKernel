# ORIGINAL: S13X24's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X24.py — the mutation battery of packages/xpce/src/men/{dialogitem,label,button,textitem,intitem,trayicon}.jl.
#   tools/mutate.sh run tools/mutants/S13X24.py packages/xpce/test/test_dialogitem.jl
# The format is mutate_drive.py's. All six test files boot xpce; buttons use dialogitem.jl, int_items textitem.jl.
MEN = "packages/xpce/src/men/"
T = "packages/xpce/test/"
DIALOGITEM = [T + "test_dialogitem.jl", T + "test_button.jl"]
LABEL = [T + "test_label.jl"]
BUTTON = [T + "test_button.jl", T + "test_dialogitem.jl"]
TEXTITEM = [T + "test_textitem.jl", T + "test_intitem.jl"]
INTITEM = [T + "test_intitem.jl"]
TRAYICON = [T + "test_trayicon.jl"]
TARGETS = [
    "packages/xpce/test/test_dialogitem.jl",
    "packages/xpce/test/test_label.jl",
    "packages/xpce/test/test_button.jl",
    "packages/xpce/test/test_textitem.jl",
    "packages/xpce/test/test_intitem.jl",
    "packages/xpce/test/test_trayicon.jl",
]
MUTANTS = [
    dict(id="D1 a letter of two characters is an accelerator", file=MEN + "dialogitem.jl", targets=DIALOGITEM,
         old='''        if char_at(s, 0) != 0 && char_at(s, 1) == 0 && isalnum_char(s[1])
''', new='''        if char_at(s, 0) != 0 && isalnum_char(s[1])
'''),
    dict(id="D2 a program's accelerator is not fixed", file=MEN + "dialogitem.jl", targets=DIALOGITEM,
         old='''    @assign di accelerator_fixed (isDefault(acc) ? OFF : ON)
''', new='''    @assign di accelerator_fixed OFF
'''),
    dict(id="D3 the next word is not tried", file=MEN + "dialogitem.jl", targets=DIALOGITEM,
         old='''            char_at(a.label, i) != 0 || break
''', new='''            break
'''),
    dict(id="D5 weak letters of others are not avoided", file=MEN + "dialogitem.jl", targets=DIALOGITEM,
         old='''                soft[n] != 0 && (used[n] = taken[n] = 1)
''', new=''''''),
    dict(id="D6 two items keep the same letter", file=MEN + "dialogitem.jl", targets=DIALOGITEM,
         old='''        if used[acc + 1] > 1
''', new='''        if false
'''),
    dict(id="D7 the cancel button gets a letter", file=MEN + "dialogitem.jl", targets=DIALOGITEM,
         old='''        (Button(obj).default_button == ON || Button(obj).name == NAME_cancel)
''', new='''        (Button(obj).default_button == ON)
'''),
    dict(id="D8 other items come before the buttons", file=MEN + "dialogitem.jl", targets=DIALOGITEM,
         old='''                (pass % 2 == 0) != instanceOfObject(cell.value, GD.ClassButton) ||
''', new='''                (pass % 2 == 0) == instanceOfObject(cell.value, GD.ClassButton) ||
'''),
    dict(id="D10 the markup size is cut", file=MEN + "dialogitem.jl", targets=DIALOGITEM,
         old='''        w[] = unsafe_trunc(Int, mw[] + 0.999)
''', new='''        w[] = unsafe_trunc(Int, mw[])
'''),
    dict(id="D12 the relations stay on another device", file=MEN + "dialogitem.jl", targets=DIALOGITEM,
         old='''        aboveGraphical(gr, NIL)
        belowGraphical(gr, NIL)
''', new=''''''),
    dict(id="L1 the border counts once", file=MEN + "label.jl", targets=LABEL,
         old='''        w += 2 * b
        h += 2 * b
''', new='''        w += b
        h += b
'''),
    dict(id="L2 the length is not a minimum", file=MEN + "label.jl", targets=LABEL,
         old='''            w = max(w, minw)
''', new=''''''),
    dict(id="L4 always a blank before what is reported", file=MEN + "label.jl", targets=LABEL,
         old='''CtoName(space ? "%s%s" : "%s %s")''', new='''CtoName("%s %s")'''),
    dict(id="L6 a width of 0 is kept", file=MEN + "label.jl", targets=LABEL,
         old='''    notDefault(w) && valInt(w) > 0 && @assign lb width w
''', new='''    notDefault(w) && @assign lb width w
'''),
    dict(id="B1 the underline shows without Alt", file=MEN + "button.jl", targets=BUTTON,
         old='''(mode == NAME_alt && !S_button.alt_held)''', new='''false'''),
    dict(id="B3 the pressed default button keeps its colour", file=MEN + "button.jl", targets=BUTTON,
         old='''    return defb && b.active == ON && !is_pressed(b)
''', new='''    return defb && b.active == ON
'''),
    dict(id="B5 no ring in the default button", file=MEN + "button.jl", targets=BUTTON,
         old='''    if focus && accent                 # ring inside the accent face
''', new='''    if false
'''),
    dict(id="B9 no smallest size", file=MEN + "button.jl", targets=BUTTON,
         old='''            w = max(valInt(size.w), w)
''', new=''''''),
    dict(id="B11 Return runs a button that is not the default", file=MEN + "button.jl", targets=BUTTON,
         old='''(b.default_button == ON && key == S_button.ret)''', new='''key == S_button.ret'''),
    dict(id="T1 the label has no room after it", file=MEN + "textitem.jl", targets=TEXTITEM,
         old='''        lw[] += valInt(getAvgCharWidthFont(ti.label_font))
''', new=''''''),
    dict(id="T3 a field that cannot be typed in can be cleared", file=MEN + "textitem.jl", targets=TEXTITEM,
         old='''    if notNil(ti.clear_image) && ti.style == NAME_normal && ti.editable == ON
''', new='''    if notNil(ti.clear_image) && ti.style == NAME_normal
'''),
    dict(id="T5 the upper half decrements", file=MEN + "textitem.jl", targets=TEXTITEM,
         old='''            if y < div(valInt(ti.area.h), 2)
''', new='''            if y >= div(valInt(ti.area.h), 2)
'''),
    dict(id="T7 pages step by one", file=MEN + "textitem.jl", targets=TEXTITEM,
         old='''    (key == NAME_pageUp || key == NAME_pageDown) && (times = toInt(10))
''', new=''''''),
    dict(id="T9 what was not modified is applied", file=MEN + "textitem.jl", targets=TEXTITEM,
         old='''        (always == ON || getModifiedTextItem(ti) == ON) &&
''', new=''''''),
    dict(id="T12 fewer than two characters", file=MEN + "textitem.jl", targets=TEXTITEM,
         old='''        chars < 2 && (chars = 2)
''', new=''''''),
    dict(id="I2 the highest value does not bound", file=MEN + "intitem.jl", targets=INTITEM,
         old='''    (high = getHighIntItem(ii)) !== nothing && (val = min(val, valInt(high)))
''', new=''''''),
    dict(id="I4 what is no integer stays", file=MEN + "intitem.jl", targets=INTITEM,
         old='''        displayedValueTextItem(ii, save)
''', new=''''''),
    dict(id="I5 an item without a value shows 0", file=MEN + "intitem.jl", targets=INTITEM,
         old='''    isDefault(selection) && sendPCE(ii, NAME_clear)
''', new=''''''),
    dict(id="Y1 the tray keeps the old image", file=MEN + "trayicon.jl", targets=TRAYICON,
         old='''    return ws_tray_image(t)
''', new='''    return SUCCEED
'''),
    dict(id="Y2 a tooltip that is not given is @default", file=MEN + "trayicon.jl", targets=TRAYICON,
         old='''    @assign t tooltip (isDefault(tooltip) ? NIL : tooltip)
''', new='''    @assign t tooltip tooltip
'''),
]
