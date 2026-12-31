# ORIGINAL: S13X28's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X28.py — the mutation battery of packages/xpce/src/sdl/sdldraw.jl from my_cairo_rounded_rectangle() on, of
# sdlcursor.jl and of the start of sdlimage.jl.
#   tools/mutate.sh run tools/mutants/S13X28.py packages/xpce/test/test_sdldraw.jl
# The format is mutate_drive.py's. The tests of gra/ and men/ replace these functions; test_draw.jl and test_cursor.jl reach some.
SDL = "packages/xpce/src/sdl/"
TARGETS = [
    "packages/xpce/test/test_sdldraw.jl",
    "packages/xpce/test/test_sdlcursor.jl",
    "packages/xpce/test/test_sdlfont.jl",
    "packages/xpce/test/test_draw.jl",
    "packages/xpce/test/test_cursor.jl",
]


def _m(id, file, old, new):
    return dict(id=id, file=SDL + file, targets=TARGETS, old=old, new=new)


D = 'sdldraw.jl'
MUTANTS = [
    _m('R1 the radius is not limited', D, '    r > w / 2 && (r = w / 2)\n', ''),
    _m('R2 a smooth box without room', D, '    (fw <= 0 || fh <= 0) && return nothing\n', ''),
    _m('R3 the frame clears for nil', D, '    if r > 0 && notNil(outside)\n', '    if r > 0\n'),
    _m('R4 the blur does not round', D, 'div(sum + div(w, 2), w) % UInt8', 'div(sum, w) % UInt8'),
    _m('R5 the blur looks at the next byte', D, 'tmp[i + 1] = unsafe_load(line + i * step)', 'tmp[i + 1] = unsafe_load(line + i)'),
    _m('R6 the spread is left out', D, 'sp = Float64(valInt(s.spread))', 'sp = 0.0'),
    _m('R7 the shadow is not blurred', D, 'if blur <= 0 || scale <= 0', 'if true || scale <= 0'),
    _m('R8 the elevation ignores the background', D, 'elseif !up && notDefault(e.background)', 'elseif false'),
    _m('R9 reduced is hilited', D, 'fill = if fill == NAME_reduced', 'fill = if fill != NAME_reduced'),
    _m('R10 light and dark change places', D, 'colour = light != 0 ?', 'colour = light == 0 ?'),
    _m('R11 every line on its own', D, 'while p < n && s[p + 1].x1 == s[p].x2', 'while false && s[p + 1].x1 == s[p].x2'),
    _m('R12 a negative height is up', D, '    radius = max(0.0, radius)\n', '    radius = max(0.0, radius)\n    up = up0\n'),
    _m('R15 arcs go the other way', D, '    if sz >= 0\n', '    if sz < 0\n'),
    _m('R16 a chord stays open', D, 'close == NAME_pieSlice || close == NAME_chord', 'close == NAME_pieSlice'),
    _m('R17 a polygon stays open', D, 'close != 0 && cairo_close_path(CR())', 'close == 2 && cairo_close_path(CR())'),
    _m('P1 the corner takes the whole edge', D, 'dmax = (lu < lv ? lu : lv) / 2.0', 'dmax = (lu < lv ? lu : lv)'),
    _m('P2 the arc sweeps the other way', D, 'sweep = a.sweep == ON', 'sweep = a.sweep != ON'),
    _m('P3 the first corner is not rounded', D, 'i == s && return closed && e - s > 2', 'i == s && return false && e - s > 2'),
    _m('P4 a quadratic curve is cubic', D, 'pv.y + 2.0 / 3.0 * (c1y - pv.y)', 'c1y'),
    _m('P5 the rule is always winding', D, 'fill_rule == NAME_evenOdd ?', 'false ?'),
    _m('P6 an empty area is not replaced', D, 'if ext[3] < ext[1]             # empty', 'if false'),
    _m('P7 the pen does not count', D, '    if pen > 0.0\n', '    if false\n'),
    _m('P8 the line is not looked at', D, 'if !rc && tolerance > 0.0', 'if false'),
    _m('P9 the distance to the endless line', D, '        t > 1.0 && (t = 1.0)\n', ''),
    _m('P10 the arrow at the wrong end', D, 'tip, ref = first ? (1, 2) : (2, 1)', 'tip, ref = (1, 2)'),
    _m('P11 a move point starts nothing', D, 'if isempty(nodes) || instanceOfObject(pt, GD.ClassMovePoint)', 'if isempty(nodes)'),
    _m('F1 the background is not premultiplied', D, 'RGBA(div(bg_r * a, 255),', 'RGBA(bg_r,'),
    _m('F2 nil paints over', D, 'cairo_set_operator(CR(), CAIRO_OPERATOR_SOURCE)', 'nothing'),
    _m('F3 a pixel outside', D, 'x >= 0 && x < width && y >= 0 && y < height &&\n        return', 'x >= 0 && x <= width && y >= -1 && y < height && return'),
    _m('F4 on is white', D, 'isOn(val) ? 0xff000000 : 0xffffffff', 'isOn(val) ? 0xffffffff : 0xff000000'),
    _m('F5 an image is not scaled', D, 'if w == width && h == height', 'if true'),
    _m('T1 the end is not limited', D, '    to > s.s_size && (to = s.s_size)\n    if to <= from\n', '    if to <= from\n'),
    _m('T2 a click never rounds', D, '        if round != 0\n', '        if round == 2\n'),
    _m('T3 the last newline adds no line', D, 'here == size && push!(lines, strTextLine(s, here, 0))', 'false && push!(lines, strTextLine(s, here, 0))'),
    _m('T4 the centre of the lines', D, 'cy = y + div(1 + h - nlines * th, 2)', 'cy = y + div(1 + h - th, 2)'),
    _m('T5 the first occurrence is taken', D, 'return upper >= 0 ? upper : any\n', 'return any\n'),
    _m('T6 the accelerator within a word', D, '(cn == 0 || iswspace(str_fetch(s, cn - 1))) && return cn', 'cn == 0 && return cn'),
    _m('T7 a texture is a colour', D, 'instanceOfObject(spec, GD.ClassName) && return (true, ON, spec)', 'false && return (true, ON, spec)'),
    _m('T8 the text is never condensed', D, '    if xscale < 1.0\n', '    if false\n'),
    _m('K1 every attribute is a colour', D, 'if is_markup_colour_attribute(attribute)\n', 'if true\n'),
    _m('K2 the colours Pango knows', D, 'pango_color_parse(pc, name) != 0 && return nothing', 'pango_color_parse(pc, name)'),
    _m('K3 runs count bytes', D, 'run.end_ = Int(\n                    g_utf8_pointer_to_offset(Cstring(text), Cstring(text + end_))\n                )', 'run.end_ = end_'),
    _m('K4 plain text is a run', D, 'if run.font != font || notDefault(run.colour)', 'if true || notDefault(run.colour)'),
    _m('K5 the wrap width is no minimum', D, 'm.width > 0.0 && w[] < m.width && (w[] = m.width)', 'nothing'),
    _m('C1 the hidden cursor is shown', 'sdlcursor.jl', '    if is_hidden_cursor(c)\n', '    if false\n'),
    _m('C2 not busy is restored too', 'sdlcursor.jl', '        if S_sdlcursor.busy_cursor != C_NULL\n', '        if true\n'),
    _m('C3 an old name has no summary', 'sdlcursor.jl', 'n.id == sc.id && return n.summary', 'false && return n.summary'),
    _m('C4 old names are standard', 'sdlcursor.jl', 'find_cursor(x11_cursors, s) !== nothing && return NAME_x11', 'find_cursor(x11_cursors, s) !== nothing && return NAME_standard'),
    _m('C5 the cursor is made again', 'sdlcursor.jl', '    if c.ws_ref === nothing\n', '    if true\n'),
    _m('C6 the cursor keeps its pointer', 'sdlcursor.jl', '        unregister_animated_cursor(c)\n        SDL_DestroyCursor(ws_pointer(SDL_Cursor, c.ws_ref))\n        c.ws_ref = nothing\n',
       '        unregister_animated_cursor(c)\n        SDL_DestroyCursor(ws_pointer(SDL_Cursor, c.ws_ref))\n'),
    _m('I1 the image keeps its surface', 'sdlimage.jl', '        image.ws_ref = nothing\n        cairo_surface_destroy(s)\n', '        cairo_surface_destroy(s)\n'),
]
