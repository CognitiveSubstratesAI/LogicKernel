# ORIGINAL: S13X11's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X11.py — the mutation battery of packages/xpce/src/gra/{graphical,coords,visual,graphstate}.jl.
#   tools/mutate.sh run tools/mutants/S13X11.py packages/xpce/test/test_graphical.jl
# The format is mutate_drive.py's. Other test files of the package use these files only through a booted xpce.
GRA = "packages/xpce/src/gra/"
T = "packages/xpce/test/"
GRAPHICAL = [T + "test_graphical.jl"]
COORDS = [T + "test_coords.jl"]
VISUAL = [T + "test_visual.jl"]
STATE = [T + "test_graphstate.jl"]
TARGETS = [
    "packages/xpce/test/test_graphical.jl",
    "packages/xpce/test/test_coords.jl",
    "packages/xpce/test/test_visual.jl",
    "packages/xpce/test/test_graphstate.jl",
]
MUTANTS = [
    dict(id="X1 the transform is applied after the offset", file=GRA + "coords.jl", targets=COORDS,
         old='''    W.tx += dx
''', new='''    W.tx += W.xx * dx + W.xy * dy
'''),
    dict(id="X2 the area's origin does not go through the transform", file=GRA + "coords.jl", targets=COORDS,
         old='''    W.tx += W.xx * dx + W.xy * dy
''', new='''    W.tx += dx
'''),
    dict(id="X3 a singular transform is inverted", file=GRA + "coords.jl", targets=COORDS,
         old='''    abs(det) < 1.0e-300 && return false
''', new=''''''),
    dict(id="X4 a target that is no ancestor is accepted", file=GRA + "coords.jl", targets=COORDS,
         old='''    target !== nothing && cur.device != target && return false
''', new=''''''),
    dict(id="X5 the target is not given back", file=GRA + "coords.jl", targets=COORDS,
         old='''        target_io[] = cur.device
''', new=''''''),
    dict(id="X6 the window box is rounded inward", file=GRA + "coords.jl", targets=COORDS,
         old='''    ix = unsafe_trunc(Int, floor(transformSnapInt(minx)))''',
         new='''    ix = unsafe_trunc(Int, ceil(transformSnapInt(minx)))'''),
    dict(id="X7 an identity transform counts as one", file=GRA + "coords.jl", targets=COORDS,
         old='''notNil(f.transform) && !transformIsIdentity(f.transform) && return true''',
         new='''notNil(f.transform) && return true'''),
    dict(id="X11 the search stops at the members", file=GRA + "visual.jl", targets=VISUAL,
         old='''                    appendChain(agenda, cell_.value)
''', new=''''''),
    dict(id="X12 container leaves out the visual itself", file=GRA + "visual.jl", targets=VISUAL,
         old='''            instanceOfObject(x, cond) &&
''', new='''            x != v && instanceOfObject(x, cond) &&
'''),
    dict(id="X13 the level of a saved state is not counted", file=GRA + "graphstate.jl", targets=STATE,
         old='''statelist.level + 1 : 1''', new='''1 : 1'''),
    dict(id="X14 g_restore keeps the state", file=GRA + "graphstate.jl", targets=STATE,
         old='''    S_graphstate.statelist = gs.savedstate
''', new=''''''),
    dict(id="X15 the window's offset counts", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''    while notNil(dev) && !instanceOfObject(dev, GD.ClassWindow)
        p = dev.offset''', new='''    while notNil(dev)
        p = dev.offset'''),
    dict(id="X16 an unrelated device is accepted", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''    if notDefault(dev[]) && gr.device != dev[]''', new='''    if false'''),
    dict(id="X17 a hidden device does not hide", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''        isOff(gr.displayed) && return OFF
''', new=''''''),
    dict(id="X18 the left side of a negative width", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''    return valInt(a.w) >= 0 ? a.x : add(a.x, a.w)''', new='''    return a.x'''),
    dict(id="X19 no margin for the xpce button", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''            b.look == NAME_xpce && (m = GTK_BUTTON_MARGIN + 1)
''', new=''''''),
    dict(id="X20 the event tolerance moves nothing", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''        ax -= div(evtol - aw, 2)
''', new=''''''),
    dict(id="X21 the class is not asked about the event area", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''            return callSend(f, gr, xc, yc)
''', new=''''''),
    dict(id="X22 the resize factor keeps double precision", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''    xf[] = Float32(valNum(xfactor))''', new='''    xf[] = valNum(xfactor)'''),
    dict(id="X23 @default counts as a change", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''old != a && notDefault(a)''', new='''old != a'''),
    dict(id="X24 the to-handle of a connection is not compared", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''        (c.to_handle == to || isDefault(to)) &&
''', new=''''''),
    dict(id="X25 near figures attract without a limit", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''@pce function forceAttract(d::Int, C1::Float32, C2::Float32)::Int
    d < 10 && (d = 10)
''', new='''@pce function forceAttract(d::Int, C1::Float32, C2::Float32)::Int
'''),
    dict(id="X26 corners apart are measured in one direction", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''        bx > a.w && return distance(a.w, a.h, bx, by)             # a left b
''', new=''''''),
    dict(id="X27 an object is sent its place although it is there", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''        o.update = false
''', new=''''''),
    dict(id="X28 the error leaves out the 12", file=GRA + "graphical.jl", targets=GRAPHICAL,
         old='''NAME_alreadyShown, toInt(12), gr2.device''', new='''NAME_alreadyShown, gr2.device'''),
]
