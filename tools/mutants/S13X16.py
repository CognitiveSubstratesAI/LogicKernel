# ORIGINAL: S13X16's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X16.py — the mutation battery of packages/xpce/src/evt/, all 19 files.
#   tools/mutate.sh run tools/mutants/S13X16.py packages/xpce/test/test_event.jl
# The gestures run gesture.jl's initialiseGesture and eventGesture, so its mutants run their tests too.
EVT = "packages/xpce/src/evt/"
T = "packages/xpce/test/"
EVENT = [T + "test_event.jl"]
HANDLER = [T + "test_handler.jl"]
CLICK = [T + "test_clickgesture.jl"]
MOVE = [T + "test_movegesture.jl", T + "test_mvolgesture.jl"]
MVOL = [T + "test_mvolgesture.jl"]
RESIZE = [T + "test_resizegesture.jl", T + "test_rzolgesture.jl"]
RZOL = [T + "test_rzolgesture.jl"]
SLICE = [T + "test_resizetabslice.jl"]
CONNECT = [T + "test_conngesture.jl"]
EDIT = [T + "test_edittextgest.jl"]
BROWSER = [T + "test_browserselgesture.jl"]
POPUP = [T + "test_popupgesture.jl"]
MODIFIER = [T + "test_modifier.jl"]
DEVICE = [T + "test_inputdevice.jl"]
GESTURE = [T + "test_gesture.jl"] + EDIT + BROWSER + POPUP
TARGETS = [
    "packages/xpce/test/test_event.jl",
    "packages/xpce/test/test_handler.jl",
    "packages/xpce/test/test_gesture.jl",
    "packages/xpce/test/test_clickgesture.jl",
    "packages/xpce/test/test_movegesture.jl",
    "packages/xpce/test/test_mvolgesture.jl",
    "packages/xpce/test/test_resizegesture.jl",
    "packages/xpce/test/test_rzolgesture.jl",
    "packages/xpce/test/test_resizetabslice.jl",
    "packages/xpce/test/test_conngesture.jl",
    "packages/xpce/test/test_edittextgest.jl",
    "packages/xpce/test/test_browserselgesture.jl",
    "packages/xpce/test/test_popupgesture.jl",
    "packages/xpce/test/test_modifier.jl",
    "packages/xpce/test/test_inputdevice.jl",
]
MUTANTS = [
    dict(id="E1 a click is always the first", file=EVT + "event.jl", targets=EVENT,
         old='''        ps.click_type = clt
''', new='''        ps.click_type = clt = CLICK_TYPE_single
'''),
    dict(id="E2 the modifiers of a click are not compared", file=EVT + "event.jl", targets=EVENT,
         old='''                valInt(ps.down_bts) & BUTTON_mask == valInt(bts) & BUTTON_mask &&
''', new=''''''),
    dict(id="E3 the distance of a click is not compared", file=EVT + "event.jl", targets=EVENT,
         old='''                abs(ps.down_x - px) <= S_event.multi_click_diff &&
''', new=''''''),
    dict(id="E4 the keyboard has a state of its own", file=EVT + "event.jl", targets=EVENT,
         old='''    isPointerDevice(d) || (d = lastPointerDevice())
''', new=''''''),
    dict(id="E5 a freed device stays in the list", file=EVT + "event.jl", targets=EVENT,
         old='''                prev === nothing ? (S_event.pointer_states = p.next) : (prev.next = p.next)
''', new=''''''),
    dict(id="E6 a character with Meta is printable", file=EVT + "event.jl", targets=EVENT,
         old='''        if valInt(e.buttons) & BUTTON_meta != 0
''', new='''        if false
'''),
    dict(id="E7 fractions of a pixel are always kept", file=EVT + "event.jl", targets=EVENT,
         old='''sub ? valNum(v) : Float64(valFloor(v))''', new='''valNum(v)'''),
    dict(id="E8 the scroll offset is not taken off", file=EVT + "event.jl", targets=EVENT,
         old='''        rx[] = event_coord(ev.x, sub) - x[] - ox[]
''', new='''        rx[] = event_coord(ev.x, sub) - x[]
'''),
    dict(id="E9 the rest of a notch is kept for another receiver", file=EVT + "event.jl", targets=EVENT,
         old='''    if rec != st.last_rec || ev.id != st.last_id ||''', new='''    if ev.id != st.last_id ||'''),
    dict(id="E10 the sideways wheel runs the other way", file=EVT + "event.jl", targets=EVENT,
         old='''rot > 0 ? NAME_forwards : NAME_backwards, NAME_line''',
         new='''rot > 0 ? NAME_backwards : NAME_forwards, NAME_line'''),
    dict(id="E11 the receiver is not put back", file=EVT + "event.jl", targets=EVENT,
         old='''            @assign ev receiver old
''', new=''''''),
    dict(id="E12 a node may get a second parent", file=EVT + "eventnode.jl", targets=EVENT,
         old='''    notNil(son.parent) && return errorPce(son, NAME_alreadyHasParent)
''', new=''''''),
    dict(id="E13 only the node itself is looked at", file=EVT + "eventnode.jl", targets=EVENT,
         old='''        instanceOfObject(sb.parent, GD.ClassEventNode) || return FAIL
''', new='''        return FAIL
'''),
    dict(id="E14 a tree may get a second root", file=EVT + "eventtree.jl", targets=EVENT,
         old='''    notNil(t.root) && return errorPce(t, NAME_alreadyHasRoot)
''', new=''''''),
    dict(id="H1 the region is not looked at", file=EVT + "handler.jl", targets=HANDLER,
         old='''            if insideRegion(h.region, gr.area, getAreaPositionEvent(ev, gr)) == SUCCEED
''', new='''            if true
'''),
    dict(id="H2 a group that is off takes events", file=EVT + "handlergroup.jl", targets=HANDLER,
         old='''    h.active == OFF && return FAIL
''', new=''''''),
    dict(id="H3 the later members get the event too", file=EVT + "handlergroup.jl", targets=HANDLER,
         old='''        qadSendv(cell.value, NAME_event, 1, PceAny[ev]) && return SUCCEED
''', new='''        qadSendv(cell.value, NAME_event, 1, PceAny[ev])
'''),
    dict(id="G1 a gesture that is off takes events", file=EVT + "gesture.jl", targets=GESTURE,
         old='''    g.active == OFF && return FAIL
''', new=''''''),
    dict(id="G2 the modifier is not looked at", file=EVT + "gesture.jl", targets=GESTURE,
         old='''isDownEvent(ev) && hasModifierEvent(ev, g.modifier) &&''', new='''isDownEvent(ev) &&'''),
    dict(id="G3 any button ends the gesture", file=EVT + "gesture.jl", targets=GESTURE,
         old='''        elseif isUpEvent(ev) && getButtonEvent(ev) == g.button
''', new='''        elseif isUpEvent(ev)
'''),
    dict(id="G4 a cancelled gesture gets its press again", file=EVT + "gesture.jl", targets=GESTURE,
         old='''    @assign g active OFF
''', new=''''''),
    dict(id="G5 the press is posted twice", file=EVT + "gesture.jl", targets=GESTURE,
         old='''    if ev != sw.focus_event
''', new='''    if true
'''),
    dict(id="G6 the area is entered on the other side", file=EVT + "gesture.jl", targets=GESTURE,
         old='''        dx = aw - ex
''', new='''        dx = ex - aw
'''),
    dict(id="G7 it scrolls at any distance", file=EVT + "gesture.jl", targets=GESTURE,
         old='''ex < aw + DRAGSCROLL_MARGIN''', new='''true'''),
    dict(id="G8 it scrolls without the button", file=EVT + "gesture.jl", targets=GESTURE,
         old='isAEvent(ev, NAME_area)) ||\n        !buttonDownGesture(g, ev)\n', new='''isAEvent(ev, NAME_area))
'''),
    dict(id="G9 each event starts a timer", file=EVT + "gesture.jl", targets=GESTURE,
         old='''        if isNil(g.drag_scroll_event)
''', new='''        if true
'''),
    dict(id="G10 the timer looks at what is gone", file=EVT + "gesture.jl", targets=GESTURE,
         old='''    return aliveObj(ev) && aliveObj(ev.receiver) && aliveObj(ev.window)
''', new='''    return aliveObj(ev)
'''),
    dict(id="C1 the pointer may move as far as the limit only", file=EVT + "clickgesture.jl", targets=CLICK,
         old='ev)) >\n           valInt(g.max_drag_distance)', new='''ev)) >= valInt(g.max_drag_distance)'''),
    dict(id="C2 a release outside is always cancelled", file=EVT + "clickgesture.jl", targets=CLICK,
         old='''(isInteger(g.max_drag_distance) ? valInt(g.max_drag_distance) : 0)''', new='''0'''),
    dict(id="C3 the display is never busy", file=EVT + "clickgesture.jl", targets=CLICK,
         old='''            if getMulticlickEvent(ev) == NAME_single
''', new='''            if true
'''),
    dict(id="M1 the graphical jumps to the pointer", file=EVT + "movegesture.jl", targets=MOVE,
         old='''    x = sub(x, g.offset.x)
''', new=''''''),
    dict(id="M2 what is on no device moves", file=EVT + "movegesture.jl", targets=MOVE,
         old=''' || isNil(Graphical(gr).device))''', new=''')'''),
    dict(id="M3 the outline stays", file=EVT + "mvolgesture.jl", targets=MVOL,
         old='''    sendPCE(g.outline, NAME_device, NIL)
''', new=''''''),
    dict(id="R1 the margin is only a fraction", file=EVT + "resizegesture.jl", targets=RESIZE,
         old='''    if x < div(w, frac) && x < mx ''', new='''    if x < div(w, frac) '''),
    dict(id="R2 the least width is ignored on the left", file=EVT + "resizegesture.jl", targets=RESIZE,
         old='''            ex = w - valInt(g.min_size.w)
''', new=''''''),
    dict(id="R3 the largest height is ignored at the top", file=EVT + "resizegesture.jl", targets=RESIZE,
         old='''            ey = h - valInt(g.max_size.h)
''', new=''''''),
    dict(id="R4 the left side moves and the right one too", file=EVT + "resizegesture.jl", targets=RESIZE,
         old='''        sx, sy, sw, sh = x + ex, y, w - ex, h
''', new='''        sx, sy, sw, sh = x + ex, y, w, h
'''),
    dict(id="R5 the outline keeps the limits", file=EVT + "rzolgesture.jl", targets=RZOL,
         old='''    @assign g.outline_gesture max_size sz
''', new='''    @assign g max_size sz
'''),
    dict(id="S1 the column before the first is taken", file=EVT + "resizetabslice.jl", targets=SLICE,
         old='''            cn <= cmin[] && return FAIL
''', new=''''''),
    dict(id="S2 the left border is that of the column itself", file=EVT + "resizetabslice.jl", targets=SLICE,
         old='''            @assign g column toInt(cn - 1)
''', new='''            @assign g column toInt(cn)
'''),
    dict(id="S3 a column may become narrower than the least", file=EVT + "resizetabslice.jl", targets=SLICE,
         old='''            nw = maxPCE(valInt(g.min_size.w), nw)
''', new=''''''),
    dict(id="N1 the start is connected to itself", file=EVT + "conngesture.jl", targets=CONNECT,
         old='''            if gr != ev.receiver
''', new='''            if true
'''),
    dict(id="N2 every mark is made anew", file=EVT + "conngesture.jl", targets=CONNECT,
         old='''        if bm.name == NAME_unused
''', new='''        if false
'''),
    dict(id="N3 marks that are no longer used stay", file=EVT + "conngesture.jl", targets=CONNECT,
         old='''        gr.name == NAME_unused && DeviceGraphical(gr, NIL)
''', new=''''''),
    dict(id="N4 the device is kept after the release", file=EVT + "conngesture.jl", targets=CONNECT,
         old='''    @assign g to_handle DEFAULT
    @assign g device NIL
''', new='''    @assign g to_handle DEFAULT
'''),
    dict(id="T1 a double click starts a selection", file=EVT + "edittextgest.jl", targets=EDIT,
         old='''    getMulticlickEvent(ev) != NAME_single && return FAIL
''', new=''''''),
    dict(id="T2 the focus is always asked for", file=EVT + "edittextgest.jl", targets=EDIT,
         old='''    if g.activate == ON
''', new='''    if true
'''),
    dict(id="B1 the scroll bar loses its events", file=EVT + "browserselgesture.jl", targets=BROWSER,
         old='''        @assign g scrolling ON
''', new=''''''),
    dict(id="B2 one of one is extended", file=EVT + "browserselgesture.jl", targets=BROWSER,
         old='''        if lb.multiple_selection == OFF
''', new='''        if false
'''),
    dict(id="B3 a release outside selects", file=EVT + "browserselgesture.jl", targets=BROWSER,
         old='''        if !insideEvent(ev, lb) ''', new='''        if false '''),
    dict(id="P1 an empty popup is opened", file=EVT + "popupgesture.jl", targets=POPUP,
         old='''    if p.active == OFF || emptyChain(p.members)
        sendPCE(g, NAME_cancel, ev)
''', new='''    if p.active == OFF
        sendPCE(g, NAME_cancel, ev)
'''),
    dict(id="P2 a long click stays up", file=EVT + "popupgesture.jl", targets=POPUP,
         old='valInt(getClickTimeEvent(ev)) < 400 &&', new='true &&'),
    dict(id="P3 the second release changes nothing", file=EVT + "popupgesture.jl", targets=POPUP,
         old='&&\n            getAttributeObject(g, NAME_Stayup) != ON', new=''''''),
    dict(id="P4 the button is not put back", file=EVT + "popupgesture.jl", targets=POPUP,
         old='''        rc = eventGesture(g, ev)
        @assign g button button
''', new='''        rc = eventGesture(g, ev)
'''),
    dict(id="P5 an item that is off is previewed", file=EVT + "popupgesture.jl", targets=POPUP,
         old='''            if mi.active == ON
''', new='''            if true
'''),
    dict(id="P6 the popup of a button is not as wide", file=EVT + "popupgesture.jl", targets=POPUP,
         old='''    if valInt(g.current.value_width) < valInt(bw)
''', new='''    if false
'''),
    dict(id="O1 capitals are no modifiers", file=EVT + "modifier.jl", targets=MODIFIER,
         old='''lowercase(Char(str_fetch(s, i)))''', new='''Char(str_fetch(s, i))'''),
    dict(id="O2 each name is made again", file=EVT + "modifier.jl", targets=MODIFIER,
         old='''        appendHashTable(S_modifier.ModifierTable, name, m)
''', new=''''''),
    dict(id="I1 a device is known by its kind", file=EVT + "inputdevice.jl", targets=DEVICE,
         old='''d.kind == kind && d.id == iid && return d''', new='''d.kind == kind && return d'''),
    dict(id="I2 a removed device stays known", file=EVT + "inputdevice.jl", targets=DEVICE,
         old='''    deleteChain(S_inputdevice.InputDevices, d)
''', new=''''''),
    dict(id="I3 the scale of a pinch is 0 by default", file=EVT + "inputdevice.jl", targets=DEVICE,
         old='''(isDefault(scale) ? ONE : scale)''', new='''(isDefault(scale) ? ZERO : scale)'''),
    dict(id="I4 every key is down", file=EVT + "inputdevice.jl", targets=DEVICE,
         old='''ws_key_down(key, down) && return down[] ? ON : OFF''', new='''ws_key_down(key, down) && return ON'''),
]
