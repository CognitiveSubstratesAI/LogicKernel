# ORIGINAL: S13X27's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X27.py — the mutation battery of packages/xpce/src/sdl/{headers,csscolours,sdlcolour,sdlfont,sdldraw}.jl.
#   tools/mutate.sh run tools/mutants/S13X27.py packages/xpce/test/test_sdldraw.jl
# The format is mutate_drive.py's. Colours and the drawing context are used by the tests of gra/ too.
SDL = "packages/xpce/src/sdl/"
TARGETS = [
    "packages/xpce/test/test_sdl_headers.jl",
    "packages/xpce/test/test_sdlcolour.jl",
    "packages/xpce/test/test_sdlfont.jl",
    "packages/xpce/test/test_sdldraw.jl",
    "packages/xpce/test/test_graphstate.jl",
    "packages/xpce/test/test_colour.jl",
    "packages/xpce/test/test_font.jl",
]


def _m(id, file, old, new):
    return dict(id=id, file=SDL + file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    _m('H1 an event has no type', 'headers.jl',
       'event_type(ev::SDL_Event) = (ev.data[1] & 0xffffffff)', 'event_type(ev::SDL_Event) = (ev.data[2] & 0xffffffff)'),
    _m('H2 Pango units are pixels', 'headers.jl', 'i / Float64(PANGO_SCALE)', 'Float64(i)'),
    _m('H3 a clone is not counted', 'headers.jl', '    wsf.references += 1\n', ''),
    _m('H4 red and blue change places', 'headers.jl',
       'SDL_Color(ColorRValue(rgb), ColorGValue(rgb), ColorBValue(rgb)', 'SDL_Color(ColorBValue(rgb), ColorGValue(rgb), ColorRValue(rgb)'),
    _m('C1 names keep their spaces', 'csscolours.jl', "replace(cd.name, ' ' => '_')", 'cd.name'),
    _m('C2 the list of names stays empty', 'csscolours.jl', '                appendChain(list, name)\n', ''),
    _m('C3 no system colours', 'csscolours.jl', '        load_system_colours(names)\n', ''),
    _m('L1 the tint is not rounded', 'sdlcolour.jl', 'TEXT_SELECTION_TINT + 0.5)', 'TEXT_SELECTION_TINT)'),
    _m('L2 the fallback wins', 'sdlcolour.jl',
       'getMemberHashTable(cn, key) === nothing && appendHashTable(cn, key, toInt(Int(rgba)))', 'appendHashTable(cn, key, toInt(Int(rgba)) )'),
    _m('L3 the origin is always the platform', 'sdlcolour.jl', 'getMemberHashTable(cn, key) !== nothing ? platform : fallback', 'platform'),
    _m('L4 no change is counted', 'sdlcolour.jl', '            changed += 1\n        end\n    end\n    freeHashTable', '        end\n    end\n    freeHashTable'),
    _m('L5 a name of 100 characters is changed', 'sdlcolour.jl', 'length(s) < 100 &&', 'length(s) <= 100 &&'),
    _m('L6 an unknown name succeeds', 'sdlcolour.jl', '        return FAIL\n', '        return SUCCEED\n'),
    _m('L7 a desktop is found by its start', 'sdlcolour.jl', 'lowercase(e) == lowercase(name)', 'startswith(lowercase(e), lowercase(name))'),
    _m('F1 every font is upright', 'sdlfont.jl',
       'pango_font_description_set_style(desc, slant)', 'pango_font_description_set_style(desc, PANGO_STYLE_NORMAL)'),
    _m('F2 a named weight is not looked up', 'sdlfont.jl', '                weight = wn.pango\n', ''),
    _m('F3 the ascent is one too small', 'sdlfont.jl', 'toNum(P2D(max_ascent) + 1.0)', 'toNum(P2D(max_ascent) - 1.0)'),
    _m('F4 the envelope stops at the first', 'sdlfont.jl', '            e.last = wc\n            break\n', '            break\n'),
    _m('F5 the domain is not cached', 'sdlfont.jl', '    cache.computed = true\n', ''),
    _m('F6 widths outside the BMP', 'sdlfont.jl',
       '    if wsf !== nothing && c <= 0xffff\n        page = div(c, 256)\n        idx = c % 256\n        wpage = wsf.wcache.pages[page + 1]\n        if isempty',
       '    if wsf !== nothing\n        page = div(c, 256) % 256\n        idx = c % 256\n        wpage = wsf.wcache.pages[page + 1]\n        if isempty'),
    _m('F7 an unset width is answered', 'sdlfont.jl', 'if w >= 0.0', 'if w >= -1.0'),
    _m('F8 a destroyed font keeps its reference', 'sdlfont.jl', '        f.ws_ref = nothing\n', ''),
    _m('F9 the mono family is not mapped back', 'sdlfont.jl',
       'pf == nameToUTF8(pangoFamilyFont(NAME_mono)) ? NAME_mono : UTF8ToName(pf)', 'UTF8ToName(pf)'),
    _m('F10 all families are monospace', 'sdlfont.jl', 'notDefault(mono) && isOn(mono) != is_monospace && continue', ''),
    _m('D1 a nested context is lost', 'sdldraw.jl', 'S_sdldraw.context.open != 0 && push!', 'false && push!'),
    _m('D2 the offset is set, not added', 'sdldraw.jl', 'context.offset_x += x', 'context.offset_x = x'),
    _m('D3 the offset stays beside the matrix', 'sdldraw.jl', '    context.offset_x = 0\n', ''),
    _m('D4 alpha above 1', 'sdldraw.jl', '        alpha = 0.0\n', '        alpha = 1.0\n'),
    _m('D5 the origin of a fill ignores the point', 'sdldraw.jl', 'x0 + valInt(Point(offset).x)', 'x0'),
    _m('D6 the buffer grows too little', 'sdldraw.jl', 'while size < b.size + len', 'while size < len'),
    _m('D7 a clip replaces the depth', 'sdldraw.jl', 'context.clip_depth += 1\n    return', 'context.clip_depth = 1\n    return'),
    _m('D8 the clip ignores the offset', 'sdldraw.jl', '    x, y, w, h = NormaliseArea(x, y, w, h)\n    x, y = Translate(x, y)\n', '    x, y, w, h = NormaliseArea(x, y, w, h)\n'),
    _m('D9 the dash is not set again', 'sdldraw.jl', '        context.dash = NIL             # cairo_restore()', '        # cairo_restore()'),
    _m('D10 a negative intersection', 'sdldraw.jl', '    w < 0 && (w = 0)\n', ''),
    _m('D11 fixed colours change', 'sdldraw.jl', '    context.fixed_colours != 0 && return old\n', ''),
    _m('D12 a fill of fixed colours', 'sdldraw.jl', 'fill = which == NAME_foreground ? context.colour : context.background', 'nothing'),
    _m('D13 the document is not finished', 'sdldraw.jl', '    cairo_surface_finish(context.target)\n    cairo_surface_destroy(context.target)\n', ''),
    _m('D14 the scale of a document', 'sdldraw.jl', '    cairo_scale(context.cr, scale, scale)\n', ''),
    _m('D15 the pen is not halved', 'sdldraw.jl', 'S_sdldraw.context.pen / 2.0', 'S_sdldraw.context.pen'),
]
