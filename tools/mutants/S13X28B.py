# ORIGINAL: S13X28B's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X28B.py — the mutation battery of packages/xpce/src/sdl/sdlimage.jl from ws_store_image() on and of sdltexture.jl.
#   tools/mutate.sh run tools/mutants/S13X28B.py packages/xpce/test/test_sdlimage.jl
# The format is mutate_drive.py's.
SDL = "packages/xpce/src/sdl/"
TARGETS = [
    "packages/xpce/test/test_sdlimage.jl",
    "packages/xpce/test/test_sdltexture.jl",
    "packages/xpce/test/test_sdldraw.jl",
    "packages/xpce/test/test_sdlcursor.jl",
]


def _m(id, file, old, new):
    return dict(id=id, file=SDL + file, targets=TARGETS, old=old, new=new)


I = 'sdlimage.jl'
T = 'sdltexture.jl'
MUTANTS = [
    _m('I1 every image is a bitmap', I, '                    isbitmap = false\n', '                    isbitmap = true\n'),
    _m('I2 alpha is not multiplied in', I, 'r[] = div(r[] * alpha, 255)', 'r[] = r[]'),
    _m('I3 the hot spot is lost', I, 'if props != 0 && SDL_HasProperty(props, SDL_PROP_SURFACE_HOTSPOT_X_NUMBER)', 'if false'),
    _m('I4 the converted surface stays', I, '    cairo_surface_destroy(surf)\n    SDL_DestroySurface(surf1)\n', '    cairo_surface_destroy(surf)\n'),
    _m('I5 failing data clears the image', I, '    surf == C_NULL && return FAIL\n\n    ws_destroy_image(image)\n', '    ws_destroy_image(image)\n    surf == C_NULL && return FAIL\n\n'),
    _m('I6 an empty title is stored', I, 'isempty(text) || assignField', 'assignField'),
    _m('I7 nil metadata is written', I, 'notNil(s) && SDL_SetStringProperty', 'SDL_SetStringProperty'),
    _m('I8 webp is taken for gif', I, 'IMG_isWEBP(io) && return "webp"', 'IMG_isWEBP(io) && return "gif"'),
    _m('I9 no single frame', I, '        rc = add_animation_frame(a, single, UInt64(0))\n', ''),
    _m('I10 the scan is looked over', I, '        marker == 0xda && return false\n', ''),
    _m('I11 a cut block counts', I, 'while i + 4 <= len &&', 'while i + 3 <= len &&'),
    _m('I12 the tables are always added', I, 'if len > 2 && !jpeg_has_dht(d, len)', 'if len > 2'),
    _m('I13 the tables come before the start', I, 'unsafe_copyto!(buf + 2 + n, d + 2, len - 2)', 'unsafe_copyto!(buf + 2 + n, d, len - 2)'),
    _m('I14 the surface is always new', I, '    if cs == C_NULL ||\n', '    if true ||\n'),
    _m('I15 rows are packed', I, 'Ptr{UInt8}(argb.pixels) + y * argb.pitch', 'Ptr{UInt8}(argb.pixels) + y * argb.w * 4'),
    _m('I16 None is black', I, '    palette = zeros(UInt32, 256)\n', '    palette = fill(0xff000000, 256)\n    ncolors = max(ncolors - 1, 0)\n'),
    _m('I17 the two bytes change places', I, '        column[c1 + 1] = rgb\n', '        column[c2 + 1] = rgb\n'),
    _m('I18 three bytes per pixel are read as two', I, '    elseif cpp == 2\n', '    elseif cpp >= 2\n'),
    _m('I19 alpha stays multiplied', I, 'unpremultiply_pixel(unsafe_load(src_row, x))', 'unsafe_load(src_row, x)'),
    dict(_m('I20 the extension of a directory', I, "if !occursin('/', ext)", "if true || !occursin('/', ext)"),
         equivalent='the loop below (sdlimage.jl:958) compares the whole extension for equality and no save_formats extension '
                    '(sdlimage.jl:935-945) holds a path separator: an extension that holds one gives "png" with or without the test'),
    _m('I21 the case of an extension counts', I, 'e == lowercase(ext)', 'e == ext'),
    _m('I22 webp has no quality', I, 'if format == "webp" && SDL_IMAGE', 'if false && SDL_IMAGE'),
    _m('I23 an open image is cleared', I, '    if image.ws_ref === nothing\n        w = valInt(image.size.w)\n', '    if true\n        w = valInt(image.size.w)\n'),
    _m('I24 scaled the same both ways', I, 'cairo_scale(cr, Float64(w) / src_w, Float64(h) / src_h)', 'cairo_scale(cr, Float64(w) / src_w, Float64(w) / src_w)'),
    _m('I25 a copy keeps its size', I, '    @assign size w toInt(w)\n', ''),
    _m('I26 it turns the other way', I, '    cairo_rotate(cr, rad)\n', '    cairo_rotate(cr, -rad)\n'),
    _m('I27 red and blue change places', I, '0.3 * r + 0.59 * g + 0.11 * b', '0.3 * b + 0.59 * g + 0.11 * r'),
    _m('I28 only the first column has alpha', I, '!= 255 && return SUCCEED', '!= 255 && return x == 0'),
    _m('T1 the table grows by one', T, 'wfr.atextures * 2 : 4', 'wfr.atextures + 1 : 4'),
    _m('T2 the last one is dropped', T, '        wfr.textures[i] = wfr.textures[wfr.ntextures]\n', ''),
    _m('T3 a change does not count', T, '        ft.stale = true\n        isdefined', '        isdefined'),
    _m('T4 NV12 is not tried', T, '            push!(formats, SDL_PIXELFORMAT_NV12)\n', ''),
    _m('T5 the size may differ', T, 'if tex.w != s.w || tex.h != s.h ||', 'if'),
    _m('T6 always uploaded', T, '        ft.stale = false\n', ''),
    _m('T7 never straight', T, '            is_software_renderer(wfr.ws_renderer)\n', '            false\n'),
    _m('T8 the colour space is left out', T, '    if SDL_ISPIXELFORMAT_FOURCC(format)\n        SDL_SetNumber', '    if false\n        SDL_SetNumber'),
    _m('T9 the surface is always replaced', T, 'if old != C_NULL && same_pixels_shape', 'if false && same_pixels_shape'),
    _m('T10 the old surface stays', T, '        old != C_NULL && SDL_DestroySurface(old)\n', ''),
    _m('T11 frames of a camera are premultiplied', T, 'set_premultiplied(texture_surface(t), false)', 'set_premultiplied(texture_surface(t), true)'),
    _m('T12 a tile starts late', T, 'return t > from ? t - size : t', 'return t'),
    _m('T13 the source is not cut', T, '        src = common[]\n', '        src = a\n'),
    _m('T14 fit fills', T, 's = min(base.w / src.w, base.h / src.h)', 's = max(base.w / src.w, base.h / src.h)'),
    _m('T15 fill keeps the source', T, 'src = SDL_FRect(src.x + (src.w - w) / 2, src.y', 'src = SDL_FRect(src.x, src.y'),
    _m('T16 the hot spot is not scaled', T, 'hx * dst.w / src.w', 'hx'),
    _m('T17 it always scrolls', T, '    if notNil(l.area) || notNil(tr)\n', '    if true\n'),
    _m('T18 both is horizontal', T, 'if l.flip == NAME_vertical || l.flip == NAME_both', 'if l.flip == NAME_vertical'),
    _m('T19 the centre is not cut', T, 'y1 = SDL_clamp(y1, y0, src.y + src.h)', 'y1 = y1'),
    _m('T20 the maps change places', T, 'm.xy = xx * oxy + xy * oyy', 'm.xy = xx * oyx + xy * oyy'),
    _m('T21 a tile is not cut', T, 'src.x + (part.x - tile.x) * sx, src.y', 'src.x, src.y'),
    _m('T22 the slices do not shrink', T, 'f = lo + hi > room ? room / (lo + hi) : 1.0f0', 'f = 1.0f0'),
    _m('T23 mirrored is not seen', T, '        if cross < 0 ', '        if false '),
    _m('T24 sheared is a rectangle', T, 'abs(ux * vx + uy * vy) <= 1.0f-3 * w * h', 'true'),
    _m('T25 turned tiles are upright', T, 'm.xy != 0 || m.yx != 0 ||', 'false ||'),
    _m('T26 tiles leave the window', T, 'SDL_SetRenderClipRect(r, visible)', 'SDL_SetRenderClipRect(r, Ref(area))'),
    _m('T27 add ignores premultiplied', T, 'return pm ? SDL_BLENDMODE_ADD_PREMULTIPLIED : SDL_BLENDMODE_ADD', 'return SDL_BLENDMODE_ADD'),
    _m('T28 mul is over', T, '(l.blend == NAME_mod || l.blend == NAME_mul)', '(l.blend == NAME_mod)'),
    _m('T29 pixelart is linear', T, '    if l.scale_mode == NAME_pixelart\n', '    if false\n'),
    _m('T30 half transparent pixels stay', T, 'if a > 0 && a < 255', 'if a > 0 && a < 128'),
    _m('T31 the tint is left out', T, 'g = div(((v >> 8) & 0xff) * c.g, UInt32(255))', 'g = (v >> 8) & 0xff'),
    _m('T32 a line has a map', T, '    abs(det) < 1e-9 && return false\n', ''),
    _m('T33 the triangle does not move', T, 'p[1].x - a * uv[1].x - b * uv[1].y', 'p[1].x'),
]
