# ORIGINAL: S13X12's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X12.py — the mutation battery of packages/xpce/src/gra/{device,image,figure,transform,bitmap,pixmap,cursor}.jl.
#   tools/mutate.sh run tools/mutants/S13X12.py packages/xpce/test/test_device.jl
# The format is mutate_drive.py's. figure.jl draws and measures through transform.jl, so its tests see that file too.
GRA = "packages/xpce/src/gra/"
T = "packages/xpce/test/"
DEVICE = [T + "test_device.jl"]
IMAGE = [T + "test_image.jl"]
FIGURE = [T + "test_figure.jl"]
TRANSFORM = [T + "test_transform.jl", T + "test_figure.jl"]
BITMAP = [T + "test_bitmap.jl"]
PIXMAP = [T + "test_pixmap.jl"]
CURSOR = [T + "test_cursor.jl"]
TARGETS = [
    "packages/xpce/test/test_device.jl",
    "packages/xpce/test/test_image.jl",
    "packages/xpce/test/test_figure.jl",
    "packages/xpce/test/test_transform.jl",
    "packages/xpce/test/test_bitmap.jl",
    "packages/xpce/test/test_pixmap.jl",
    "packages/xpce/test/test_cursor.jl",
]
MUTANTS = [
    dict(id="T1 no snap to the next integer", file=GRA + "transform.jl", targets=TRANSFORM,
         old='''    abs(v - r) < 1e-9 * max(1.0, abs(v)) && return r
''', new=''''''),
    dict(id="T2 the snap distance does not grow", file=GRA + "transform.jl", targets=TRANSFORM,
         old='''1e-9 * max(1.0, abs(v))''', new='''1e-9'''),
    dict(id="T3 translate ignores the linear part", file=GRA + "transform.jl", targets=TRANSFORM,
         old='''    @assign t tx toNum(TXX(t) * dxv + TXY(t) * dyv + TTX(t))
''', new='''    @assign t tx toNum(dxv + TTX(t))
'''),
    dict(id="T4 rotate turns the other way", file=GRA + "transform.jl", targets=TRANSFORM,
         old='''    c, s = c_cos(rad), c_sin(rad)
''', new='''    c, s = c_cos(rad), -c_sin(rad)
'''),
    dict(id="T5 a singular transform is inverted", file=GRA + "transform.jl", targets=TRANSFORM,
         old='''    abs(det) < 1e-300 && return FAIL
''', new=''''''),
    dict(id="T6 the box is rounded inward", file=GRA + "transform.jl", targets=TRANSFORM,
         old='''    ix1 = ceil_transform(transformSnapInt(bbox[3]))
''', new='''    ix1 = floor_transform(transformSnapInt(bbox[3]))
'''),
    dict(id="F1 all_active is stored", file=GRA + "figure.jl", targets=FIGURE,
         old='''            DisplayedGraphical(cell.value, ON)
        end
''', new='''            DisplayedGraphical(cell.value, ON)
        end
        @assign f status stat
'''),
    dict(id="F2 no way from the last member to the first", file=GRA + "figure.jl", targets=FIGURE,
         old='''cell.next.value : f.graphicals.head.value''', new='''cell.next.value : cell.value'''),
    dict(id="F3 the local area keeps the offset", file=GRA + "figure.jl", targets=FIGURE,
         old='''        f.local_area.x = toInt(valInt(f.area.x) - offx)
''', new='''        f.local_area.x = f.area.x
'''),
    dict(id="F4 the pen is not part of the area", file=GRA + "figure.jl", targets=FIGURE,
         old='''        f.pen != ZERO && increaseArea(f.area, f.pen)
''', new=''''''),
    dict(id="F5 a new transform for each operation", file=GRA + "figure.jl", targets=FIGURE,
         old='''    if isNil(f.transform)
        t = newObject''', new='''    if true
        t = newObject'''),
    dict(id="F6 the clip path is not undone", file=GRA + "figure.jl", targets=FIGURE,
         old='''        clipped && d_clip_done()
''', new=''''''),
    dict(id="B1 a short delay is taken as it is", file=GRA + "bitmap.jl", targets=BITMAP,
         old='''    ms <= 10 && (ms = 100)
''', new=''''''),
    dict(id="B2 the animation never ends", file=GRA + "bitmap.jl", targets=BITMAP,
         old='''        if a.loop_count != ZERO && valInt''', new='''        if false && valInt'''),
    dict(id="B3 the old image keeps its bitmap", file=GRA + "bitmap.jl", targets=BITMAP,
         old='''                @assign bm.image bitmap NIL
            end
            @assign bm image image
''', new='''            end
            @assign bm image image
'''),
    dict(id="B4 a transparent image stays solid", file=GRA + "bitmap.jl", targets=BITMAP,
         old='''    if ws_has_alpha_image(bm.image)
''', new='''    if false
'''),
    dict(id="P1 the hyper's name is not compared", file=GRA + "pixmap.jl", targets=PIXMAP,
         old='''hyper.from == i && hyper.forward_name == NAME_pixmap''', new='''hyper.from == i'''),
    dict(id="P2 the size asked for wins over the image's", file=GRA + "pixmap.jl", targets=PIXMAP,
         old='''initialiseImage(pm, NIL, i.size.w, i.size.h, NAME_pixmap)''',
         new='''initialiseImage(pm, NIL, w, h, NAME_pixmap)'''),
    dict(id="C1 the hot spot is shared with the image", file=GRA + "cursor.jl", targets=CURSOR,
         old='''            notNil(Image(first).hot_spot) && copyPoint(hot, Image(first).hot_spot)
''', new='''            notNil(Image(first).hot_spot) && (hot = Image(first).hot_spot)
'''),
    dict(id="C2 an unknown kind is left out", file=GRA + "cursor.jl", targets=CURSOR,
         old='''        kind === nothing && (kind = NAME_x11)''', new='''        kind === nothing && (kind = NAME_image)'''),
    dict(id="I1 the drawn area may leave the image", file=GRA + "image.jl", targets=IMAGE,
         old='''    x + w > iw && (w = iw - x)
''', new=''''''),
    dict(id="I2 the size is not cut on the left", file=GRA + "image.jl", targets=IMAGE,
         old='''        w += x
        x = 0
''', new='''        x = 0
'''),
    dict(id="I3 the graphical keeps the position it was drawn at", file=GRA + "image.jl", targets=IMAGE,
         old='''        setGraphical(gr, oldx, oldy, DEFAULT, DEFAULT)
''', new=''''''),
    dict(id="I4 a hot spot outside the part is kept", file=GRA + "image.jl", targets=IMAGE,
         old='''        if hx >= 0 && hx <= w && hy >= 0 && hy <= h
''', new='''        if true
'''),
    dict(id="I5 a negative angle is not turned", file=GRA + "image.jl", targets=IMAGE,
         old='''    a < 0 && (a += 360.0)
''', new=''''''),
    dict(id="I6 two colours are a pixmap", file=GRA + "image.jl", targets=IMAGE,
         old='''    if colours == 2
''', new='''    if false
'''),
    dict(id="D1 a member that is not shown counts", file=GRA + "device.jl", targets=DEVICE,
         old='''            gr.displayed == ON && unionNormalisedArea(a, gr.area)
''', new='''            unionNormalisedArea(a, gr.area)
'''),
    dict(id="D2 the area is not given back", file=GRA + "device.jl", targets=DEVICE,
         old='''    r_offset(-ox, -oy)

    a.x = ctx.x
''', new='''    r_offset(-ox, -oy)

'''),
    dict(id="D3 the search ends after the first", file=GRA + "device.jl", targets=DEVICE,
         old='''                selection[i + 1] == cell.value && break
                i += 1
''', new='''                selection[i + 1] == cell.value && break
                i = size
'''),
    dict(id="D4 shifted places are shared", file=GRA + "device.jl", targets=DEVICE,
         old='''        m.units[1][y + 1] = copy(empty_unit)
''', new='''        m.units[1][y + 1] = empty_unit
'''),
    dict(id="D5 the filler always grows", file=GRA + "device.jl", targets=DEVICE,
         old='''    filler.stretch = any_stretch ? 0 : 1
''', new='''    filler.stretch = 1
'''),
    dict(id="D6 a row that may not shrink is cut", file=GRA + "device.jl", targets=DEVICE,
         old='''            if !(sp.shrink == 0 && sp.size < u.depth + u.height)
''', new='''            if true
'''),
    dict(id="D7 every item starts at its column", file=GRA + "device.jl", targets=DEVICE,
         old='''            if x == 0 || u.alignment == NAME_column
''', new='''            if true
'''),
    dict(id="D8 the position is that of the area", file=GRA + "device.jl", targets=DEVICE,
         old='''    x = add(dev.area.x, sub(x, dev.offset.x))
''', new=''''''),
    dict(id="D9 the window and not its frame is told", file=GRA + "device.jl", targets=DEVICE,
         old='''        gr = Graphical(PceWindow(gr).decoration)
''', new=''''''),
]
