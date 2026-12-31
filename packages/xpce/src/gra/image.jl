# UPSTREAM: swipl-devel packages/xpce/src/gra/image.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

include(joinpath(@__DIR__, "..", "bitmaps", "xpm.jl"))     # C: #include "bitmaps/<name>.xpm", nine times

# ── create/destroy ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c initialiseImage
@pce function initialiseImage(
    image::Image, data::SourceSink, w::PceInt, h::PceInt, kind::Name
)::status
    name::PceAny = nothing

    isDefault(data) && (data = SourceSink(NIL))
    obtainClassVariablesObject(image)

    if notNil(data) && hasGetMethodObject(data, NAME_name)
        name = getPCE(data, NAME_name)
    end
    name === nothing && (name = NIL)
    @assign image name name

    isDefault(kind) && (kind = NAME_pixmap)

    if isNil(data)
        isDefault(w) && (w = toInt(16))
        isDefault(h) && (h = toInt(16))
        access = NAME_both
    else
        isDefault(w) && (w = toInt(0))                     # Use viewport for SVG
        isDefault(h) && (h = toInt(0))
        access = NAME_read
    end

    @assign image kind kind
    @assign image file data
    @assign image size newObject(GD.ClassSize, w, h)
    @assign image access access

    if notNil(data)
        @TRY loadImage(image, DEFAULT, DEFAULT)
    end

    if notNil(name)
        protectObject(image)
        appendHashTable(GD.ImageTable, name, image)
    end

    return SUCCEED
end

# PORT: image.c getLookupImage
@pce function getLookupImage(class::Class, from::PceAny)::Union{Nothing, Image}
    if !isName(from)
        from = qadGetv(from, NAME_name, 0, PceAny[])
    end

    return getMemberHashTable(GD.ImageTable, from)
end

# PORT: image.c unlinkImage
@pce function unlinkImage(image::Image)::status
    XcloseImage(image, DEFAULT)
    ws_destroy_image(image)

    if notNil(image.bitmap) && image.bitmap.image == image
        bm = image.bitmap

        @assign image bitmap NIL
        freeObject(bm)
    end

    notNil(image.name) && deleteHashTable(GD.ImageTable, image.name)

    return SUCCEED
end

# PORT: image.c getContainedInImage
@pce function getContainedInImage(image::Image)::Union{Nothing, BitmapObj}
    notNil(image.bitmap) && return image.bitmap

    return nothing
end

# ── conversion ──────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c getConvertImage
@pce function getConvertImage(class::Class, obj::PceAny)::Union{Nothing, Image}
    image = getConvertObject(class, obj)
    if image !== nothing
        instanceOfObject(image, GD.ClassImage) && return image

        obj = image
    end

    instanceOfObject(obj, GD.ClassBitmap) && return BitmapObj(obj).image

    if instanceOfObject(obj, GD.ClassRC)
        rc = RC(obj)

        image = getMemberHashTable(GD.ImageTable, rc.name)
        image !== nothing && return image

        return answerObject(GD.ClassImage, obj)
    end

    name = checkType(obj, GD.TypeName, class)
    if name !== nothing
        image = getMemberHashTable(GD.ImageTable, name)
        image !== nothing && return image
        return answerObject(GD.ClassImage, name)
    end

    if instanceOfObject(obj, GD.ClassGraphical)
        gr = Graphical(obj)

        ComputeGraphical(gr)
        img = newObject(GD.ClassImage, NIL, gr.area.w, gr.area.h)
        if img !== nothing
            drawInImage(img, gr, answerObject(GD.ClassPoint))
            return img
        end
    end

    return nothing
end

# ── changes ─────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c CHANGING_IMAGE
"`@CHANGING_IMAGE img begin … end`: change the image; its bitmap, if any, takes the new size and tells its device."
macro CHANGING_IMAGE(img, code)
    return quote
        local b = $(esc(img)).bitmap

        $(esc(code))

        if notNil(b)
            local s = $(esc(img)).size
            local a = b.area

            if s.w != a.w || s.h != a.h
                local w, h = a.w, a.h

                @assign a w s.w
                @assign a h s.h
                changedAreaGraphical(b, a.x, a.y, w, h)
            end
        end
    end
end

# PORT: image.c hasAlphaImage
@pce function hasAlphaImage(image::Image)::status
    return ws_has_alpha_image(image)
end

# ── load/store: <image> ::= <pce-slots> 'P' <image> | 'O' ───────────────────────────────────────────────────────

# PORT: image.c storeImage
@pce function storeImage(image::Image, file::FileObj)::status
    @TRY storeSlotsObject(image, file)

    if isNil(image.file)
        return ws_store_image(image, file)
    else
        Sputc(Int('O'), file.fd)
        return SUCCEED
    end
end

# PORT: image.c loadFdImage
@pce function loadFdImage(image::Image, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(image, fd, def)

    # convert old path-representation
    file = image.file
    if instanceOfObject(file, GD.ClassFile) &&
        isAbsoluteFile(file) &&
        getBaseNameFile(file) == image.name
        file = FileObj(file)
        @assign file path file.name
        @assign file name image.name
    end

    c = Sgetc(fd)
    if c == Int('O')                                       # no image
    elseif c == Int('X')
        Cprintf("%s: old X image format no longer supported\n", pp(image))
        return FAIL
    elseif c == Int('P')
        return loadPNMImage(image, fd)
    end

    return SUCCEED
end

# ── Xopen/Xclose ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c XopenImage
@pce function XopenImage(image::Image, d::DisplayObj)::status
    bits = image.bits
    if bits !== nothing                                    # built-in. See stdXPMImage(); XPM is the only type
        ws_create_image_from_xpm_data(image, bits.xpm, d)
    end

    return ws_open_image(image)
end

# PORT: image.c XcloseImage
@pce function XcloseImage(image::Image, d::DisplayObj)::status
    ws_close_image(image)

    return SUCCEED
end

# ── file operations ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c loadImage
@pce function loadImage(image::Image, file::SourceSink, path::CharArray)::status
    rval = FAIL

    if notDefault(file)
        @assign image file file
    end

    isNil(image.file) && return FAIL

    if instanceOfObject(image.file, GD.ClassFile)
        p::PceAny = path
        if isDefault(path)
            p = getClassVariableValueObject(image, NAME_path)
            p === nothing && return FAIL
        end

        @TRY sendPCE(image.file, NAME_find, p, NAME_read)
    end

    @CHANGING_IMAGE image begin
        rval = ws_load_image_file(image)
    end

    return rval
end

# PORT: image.c saveImage
"""
The default `format` is derived from the file name by ws_save_image_file(), using PNG if the extension is not a format we can
write. `quality` (0..100) is used by JPEG, WebP and AVIF.

The default `in` is <-file, which is a source_sink rather than a file and need not be one we can write:
ws_save_image_file() checks.
"""
@pce function saveImage(image::Image, file::SourceSink, fmt::Name, quality::PceInt)::status
    isDefault(file) && (file = image.file)

    isNil(file) && return errorPce(image, NAME_noFile)

    return ws_save_image_file(image, file, fmt, isDefault(quality) ? 90 : valInt(quality))
end

# ── edit operations ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c verifyAccessImage
@pce function verifyAccessImage(image::Image, sel::Name)::status
    image.access != NAME_both && return errorPce(image, NAME_readOnly)

    return SUCCEED
end

# PORT: image.c changedImageImage
@pce function changedImageImage(
    image::Image, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    notNil(image.bitmap) && return changedImageGraphical(image.bitmap, x, y, w, h)

    return SUCCEED
end

# PORT: image.c changedEntireImageImage
@pce function changedEntireImageImage(image::Image)::status
    if notNil(image.bitmap)
        return changedImageGraphical(image.bitmap, ZERO, ZERO, image.size.w, image.size.h)
    end

    return SUCCEED
end

# PORT: image.c pixelsChangedImage
"""
The window system replaced all pixels of `image`, e.g., by a frame of a camera, and the image is now `w` x `h` pixels.
"""
@pce function pixelsChangedImage(image::Image, w::Int, h::Int)::status
    @CHANGING_IMAGE image begin
        @assign image.size w toInt(w)
        @assign image.size h toInt(h)
    end

    return changedEntireImageImage(image)
end

# PORT: image.c inImage
@pce function inImage(image::Image, x::PceInt, y::PceInt)::status
    if valInt(x) >= 0 && valInt(y) >= 0 &&
        valInt(x) < valInt(image.size.w) &&
        valInt(y) < valInt(image.size.h)
        return SUCCEED
    end

    return FAIL
end

# PORT: image.c clearImage
@pce function clearImage(image::Image)::status
    @TRY verifyAccessImage(image, NAME_clear)

    @CHANGING_IMAGE image begin
        if image.size.w != ZERO && image.size.h != ZERO && image.ws_ref !== nothing
            w = valInt(image.size.w)
            h = valInt(image.size.h)

            d_image(image, 0, 0, w, h)
            d_modify()
            r_clear(0, 0, w, h)
            d_done()
            changedEntireImageImage(image)
        end
    end

    return SUCCEED
end

# PORT: image.c resizeImage
@pce function resizeImage(image::Image, w::PceInt, h::PceInt)::status
    @TRY verifyAccessImage(image, NAME_resize)

    @CHANGING_IMAGE image begin
        @assign image.size w w
        @assign image.size h h
    end

    return SUCCEED
end

# PORT: image.c copyImage
"An exact copy, including transparent pixels: drawing i2 into image would paint it over the old pixels."
@pce function copyImage(image::Image, from::PceAny)::status
    @TRY verifyAccessImage(image, NAME_copy)

    instanceOfObject(from, GD.ClassSdlTexture) &&
        return ws_sdl_texture_to_image(from, image)

    i2 = Image(from)

    @CHANGING_IMAGE image begin
        @TRY ws_copy_image(image, i2)
        changedEntireImageImage(image)
    end

    return SUCCEED
end

# PORT: image.c drawInGraphical
"""
Paint `gr` onto pixels of `iw` x `ih`, at `pos` if given. `paint(gr, a, closure)` is called with the area of the pixels to
draw, after clipping. It opens a drawing context on the pixels, redraws `gr` and closes the context. Shared by
image->draw_in and sdl_texture->draw_in.
"""
@pce function drawInGraphical(
    gr::Graphical, pos::Point, iw::Int, ih::Int, paint::Function, closure::PceAny
)::status
    olddisplayed = gr.displayed

    if notDefault(pos)
        oldx = gr.area.x
        oldy = gr.area.y
        dev = gr.device
        gr.device = NIL
        setGraphical(gr, pos.x, pos.y, DEFAULT, DEFAULT)
    else
        oldx = oldy = DEFAULT
        dev = Device(NIL)                                  # keep compiler happy
    end

    displayedGraphical(gr, ON)
    ComputeGraphical(gr)
    x, y, w, h = NormaliseArea(
        valInt(gr.area.x), valInt(gr.area.y), valInt(gr.area.w), valInt(gr.area.h)
    )

    if x < 0                                               # clip and normalise the area
        w += x
        x = 0
    elseif x > iw
        @goto out
    end

    if y < 0
        h += y
        y = 0
    elseif y > ih
        @goto out
    end

    (w < 0 || h < 0) && @goto out

    x + w > iw && (w = iw - x)
    y + h > ih && (h = ih - y)

    m = get_extension_margin_graphical(gr)
    if m != 0
        x -= m
        y -= m
        w += m * 2
        h += 2 * m
    end

    a = Area(answerObject(GD.ClassArea, toInt(x), toInt(y), toInt(w), toInt(h)))
    paint(gr, a, closure)
    doneObject(a)

    @label out
    displayedGraphical(gr, olddisplayed)
    if notDefault(oldx)
        setGraphical(gr, oldx, oldy, DEFAULT, DEFAULT)
        gr.device = dev
    end

    return SUCCEED
end

# PORT: image.c paint_in_image
@pce function paint_in_image(gr::Graphical, a::Area, closure::PceAny)::Nothing
    image = Image(closure)
    x, y = valInt(a.x), valInt(a.y)
    w, h = valInt(a.w), valInt(a.h)

    @CHANGING_IMAGE image begin
        d_image(image, x, y, w, h)
        d_modify()
        RedrawArea(gr, a)                                  # Was gr.area
        d_done()
        if notNil(image.bitmap)
            changedImageGraphical(image.bitmap, toInt(x), toInt(y), toInt(w), toInt(h))
        end
    end
end

# PORT: image.c drawInImage
@pce function drawInImage(image::Image, gr::Graphical, pos::Point)::status
    @TRY verifyAccessImage(image, NAME_drawIn)

    return drawInGraphical(
        gr, pos, valInt(image.size.w), valInt(image.size.h), paint_in_image, image
    )
end

# ── filling ─────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c fillImage
@pce function fillImage(image::Image, pattern::PceAny, area::Area)::status
    @TRY verifyAccessImage(image, NAME_fill)

    if isDefault(area)
        x = y = 0
        w = valInt(image.size.w)
        h = valInt(image.size.h)
    else
        x, y, w, h = NormaliseArea(
            valInt(area.x), valInt(area.y), valInt(area.w), valInt(area.h)
        )
        x < 0 && ((w, x) = (w + x, 0))
        y < 0 && ((h, y) = (h + y, 0))
        x + w > valInt(image.size.w) && (w = valInt(image.size.w) - x)
        y + h > valInt(image.size.h) && (h = valInt(image.size.h) - y)
    end

    if w > 0 && h > 0
        @CHANGING_IMAGE image begin
            d_image(image, 0, 0, valInt(image.size.w), valInt(image.size.h))
            d_modify()
            r_fill(x, y, w, h, pattern)
            d_done()
            changedEntireImageImage(image)
        end
    end

    return SUCCEED
end

# ── pixels ──────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c pixelImage
@pce function pixelImage(image::Image, X::PceInt, Y::PceInt, val::PceAny)::status
    x = valInt(X)
    y = valInt(Y)

    @TRY verifyAccessImage(image, NAME_pixel)

    if inImage(image, X, Y)
        if (image.kind == NAME_bitmap && !instanceOfObject(val, GD.ClassBool)) ||
            (image.kind == NAME_pixmap && !instanceOfObject(val, GD.ClassColour))
            return errorPce(image, NAME_pixelMismatch, val)
        end

        @CHANGING_IMAGE image begin
            d_image(image, 0, 0, valInt(image.size.w), valInt(image.size.h))
            d_modify()
            r_pixel(x, y, val)
            d_done()
            changedImageImage(image, X, Y, ONE, ONE)
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: image.c getPixelImage
@pce function getPixelImage(image::Image, x::PceInt, y::PceInt)::PceAny
    if inImage(image, x, y)
        pceImage2CairoSurface(image)
        d_image(image, 0, 0, valInt(image.size.w), valInt(image.size.h))
        pixel = r_get_pixel(valInt(x), valInt(y))

        if image.kind == NAME_bitmap
            result = pixel == RGBA(0, 0, 0, 255) ? ON : OFF
        else
            result = ws_pixel_to_colour(pixel)
        end
        d_done()

        return result
    end

    return nothing
end

# ── get sub images ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c getClipImage
@pce function getClipImage(image::Image, area::Area)::Union{Nothing, Image}
    if isDefault(area)
        x = y = 0
        w = valInt(image.size.w)
        h = valInt(image.size.h)
    else
        x, y = valInt(area.x), valInt(area.y)
        w, h = valInt(area.w), valInt(area.h)
    end

    i2 = Image(answerObject(GD.ClassImage, NIL, toInt(w), toInt(h), image.kind))

    if notNil(image.hot_spot)
        hx = valInt(image.hot_spot.x) - x
        hy = valInt(image.hot_spot.y) - y

        if hx >= 0 && hx <= w && hy >= 0 && hy <= h
            @assign i2 hot_spot newObject(GD.ClassPoint, toInt(hx), toInt(hy))
        end
    end

    @CHANGING_IMAGE i2 begin
        d_image(i2, 0, 0, w, h)
        d_modify()
        r_fill(0, 0, w, h, NIL)
        r_image(image, x, y, 0, 0, w, h)
        d_done()
        changedEntireImageImage(i2)
    end

    return i2
end

# PORT: image.c getGrayscaleImage
@pce function getGrayscaleImage(image::Image)::Union{Nothing, Image}
    return ws_grayscale_image(image)
end

# PORT: image.c getScaleImage
@pce function getScaleImage(image::Image, size::Size)::Union{Nothing, Image}
    equalSize(size, image.size) && return getClipImage(image, DEFAULT)     # just make a copy
    if size.w == ZERO || size.h == ZERO
        return answerObject(GD.ClassImage, NIL, size.w, size.h, image.kind)
    end

    i2 = Image(ws_scale_image(image, valInt(size.w), valInt(size.h)))

    if notNil(image.hot_spot)
        hx = div(valInt(image.hot_spot.x) * valInt(size.w), valInt(image.size.w))
        hy = div(valInt(image.hot_spot.y) * valInt(size.h), valInt(image.size.h))
        @assign i2 hot_spot newObject(GD.ClassPoint, toInt(hx), toInt(hy))
    end

    return i2
end

# PORT: image.c getRotateImage
@pce function getRotateImage(image::Image, degrees::Num)::Union{Nothing, Image}
    a = rem(valNum(degrees), 360.0)
    a < 0 && (a += 360.0)

    a < 0.01 && return getClipImage(image, DEFAULT)        # just copy

    rimg = ws_rotate_image(image, a)

    if rimg !== nothing
        if notNil(image.hot_spot)
            hx = valInt(image.hot_spot.x)
            hy = valInt(image.hot_spot.y)
            rads = (a * Float64(pi)) / 180.0

            nhx = rfloat(Float64(hx) * c_cos(rads) + Float64(hy) * c_sin(rads))
            nhy = rfloat(Float64(hy) * c_cos(rads) - Float64(hx) * c_sin(rads))

            if a <= 90.0
                nhy += rfloat(c_sin(rads) * Float64(valInt(image.size.w)))
            elseif a <= 180.0
                nhx -= rfloat(c_cos(rads) * Float64(valInt(image.size.w)))
                nhy += valInt(rimg.size.h)
            elseif a <= 270.0
                nhx += valInt(rimg.size.w)
                nhy -= rfloat(c_cos(rads) * Float64(valInt(image.size.h)))
            else
                nhx -= rfloat(c_sin(rads) * Float64(valInt(image.size.h)))
            end

            @assign rimg hot_spot newObject(GD.ClassPoint, toInt(nhx), toInt(nhy))
        end
    end

    return rimg
end

# ── predefined images ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c stdXPMImage
"`global_` is the field of `GD` that gets the image (C: a pointer to the global variable)."
@pce function stdXPMImage(
    name::Name, kind::Name, global_::Union{Nothing, Symbol},
    bits::Union{Nothing, Vector{String}}
)::Nothing
    w = h = colours = 0

    if bits !== nothing
        m = match(r"^\s*([-+]?\d+)\s*([-+]?\d+)\s*([-+]?\d+)", bits[1])
        if m === nothing
            Cprintf("Failed to initialise built-in image %s\n", pp(name))
        else
            w, h, colours = parse(Int, m[1]), parse(Int, m[2]), parse(Int, m[3])
        end
    else
        w = h = 0
        colours = 2
    end

    image = Image(globalObject(name, GD.ClassImage, NIL, toInt(w), toInt(h)))

    if colours == 2
        @assign image kind kind
    else
        @assign image kind NAME_pixmap
    end

    @assign image access NAME_read
    setSize(image.size, toInt(w), toInt(h))
    if bits !== nothing
        image.bits = builtin_image_data(bits)
    end

    global_ !== nothing && setproperty!(GD, global_, image)
end

# PORT: image.c standardImages
@pce function standardImages()::Nothing
    P = NAME_pixmap
    B = NAME_bitmap
    stdXPMImage(NAME_pceImage, P, nothing, swipl48_xpm)
    stdXPMImage(NAME_scrollUpImage, B, :SCROLL_UP_IMAGE, up_xpm)
    stdXPMImage(NAME_scrollDownImage, B, :SCROLL_DOWN_IMAGE, down_xpm)
    stdXPMImage(NAME_scrollLeftImage, B, :SCROLL_LEFT_IMAGE, left_xpm)
    stdXPMImage(NAME_scrollRightImage, B, :SCROLL_RIGHT_IMAGE, right_xpm)
    stdXPMImage(NAME_exclamationImage, P, :EXCLAMATION_IMAGE, exclamation_xpm)
    stdXPMImage(NAME_treeExpandedImage, B, nothing, enode_xpm)
    stdXPMImage(NAME_treeCollapsedImage, B, nothing, cnode_xpm)
    stdXPMImage(NAME_markHandleImage, B, :MARK_HANDLE_IMAGE, mark_handle_xpm)
    stdXPMImage(NAME_nullImage, B, :NULL_IMAGE, nothing)
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: image.c T_load as T_load_image
const T_load_image = ["from=[source_sink]", "path=[char_array]"]
# PORT: image.c T_drawIn as T_drawIn_image
const T_drawIn_image = ["graphical", "at=[point]"]
# PORT: image.c T_fill as T_fill_image
const T_fill_image = ["colour", "[area]"]
# PORT: image.c T_initialise as T_initialise_image
const T_initialise_image = [
    "name=[source_sink]*", "width=[int]", "height=[int]", "kind=[{bitmap,pixmap}]"
]
# PORT: image.c T_save as T_save_image
const T_save_image = [
    "in=[file]", "format=[{png,jpeg,webp,avif,gif,bmp,tga,ico,cur}]", "quality=[0..100]"
]
# PORT: image.c T_resize as T_resize_image
const T_resize_image = ["width=int", "height=int"]
# PORT: image.c T_xAint_yAint as T_xAint_yAint_image
const T_xAint_yAint_image = ["x=int", "y=int"]
# PORT: image.c T_pixel as T_pixel_image
const T_pixel_image = ["x=int", "y=int", "value=colour|bool"]

# PORT: image.c var_image
const var_image = vardecl[
    IV(NAME_name, "name*", IV_GET, NAME_name, "Name of the image"),
    IV(
        NAME_kind,
        "{bitmap,pixmap}",
        IV_GET,
        NAME_colour,
        "`bitmap' (0 and 1's) or `pixmap' (coloured)"
    ),
    IV(
        NAME_file,
        "source_sink*",
        IV_GET,
        NAME_file,
        "Source (file,resource) from which to load"
    ),
    IV(NAME_access, "{read,both}", IV_GET, NAME_permission, "One of {read, both}"),
    IV(NAME_size, "size", IV_GET, NAME_dimension, "Size of the image in pixels"),
    IV(
        NAME_bitmap,
        "bitmap*",
        IV_GET,
        NAME_organisation,
        "Access both and displayed on this bitmap"
    ),
    IV(NAME_hotSpot, "point*", IV_BOTH, NAME_dimension, "Hot-spot position"),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_storage, "Window System Reference"),
    IV(NAME_bits, "alien:char*", IV_NONE, NAME_storage, "Data for built-in images")
]

# PORT: image.c send_image
const send_image = senddecl[
    SM(
        NAME_initialise, 4, T_initialise_image, initialiseImage,
        DEFAULT, "Create from name, [width, height, kind]"
    ),
    SM(
        NAME_unlink, 0, nothing, unlinkImage,
        DEFAULT, "Destroy private memory and window-system resources"
    ),
    SM(
        NAME_hasAlpha, 0, nothing, hasAlphaImage,
        NAME_colour, "True if the image is not completely opaque"
    ),
    SM(
        NAME_copy,
        1,
        "from=image|sdl_texture",
        copyImage,
        NAME_copy,
        "Copy contents of argument in image"
    ),
    SM(
        NAME_drawIn,
        2,
        T_drawIn_image,
        drawInImage,
        NAME_copy,
        "Paint graphical in image [at point]"
    ),
    SM(
        NAME_resize,
        2,
        T_resize_image,
        resizeImage,
        NAME_dimension,
        "Resize image to width, height"
    ),
    SM(
        NAME_clear,
        0,
        nothing,
        clearImage,
        NAME_edit,
        "Clear all pixels to 0 or <-background"
    ),
    SM(
        NAME_fill,
        2,
        T_fill_image,
        fillImage,
        NAME_edit,
        "Fill rectangular area with colour"
    ),
    SM(
        NAME_load,
        2,
        T_load_image,
        loadImage,
        NAME_file,
        "Load image from file (searching in path)"
    ),
    SM(
        NAME_save,
        3,
        T_save_image,
        saveImage,
        NAME_file,
        "Save image to file (PNG, JPEG, WebP, ...)"
    ),
    SM(
        NAME_pixel,
        3,
        T_pixel_image,
        pixelImage,
        NAME_pixel,
        "Set pixel at x-y to bool or colour"
    ),
    SM(
        NAME_Xclose,
        1,
        "display",
        XcloseImage,
        NAME_x,
        "Destroy associated window-system resources"
    ),
    SM(NAME_Xopen, 1, "display", XopenImage, NAME_x, "Open X-image")
]

# PORT: image.c get_image
const get_image = getdecl[
    GM(
        NAME_containedIn, 0, "bitmap", nothing, getContainedInImage,
        DEFAULT, "Equivalent to <-bitmap if ot @nil"
    ),
    GM(
        NAME_convert, 1, "image", "bitmap|name|resource|graphical", getConvertImage,
        DEFAULT, "Convert bitmap or (file-)name"
    ),
    GM(NAME_clip, 1, "image", "[area]", getClipImage, NAME_copy, "Get a subimage"),
    GM(
        NAME_grayscale,
        0,
        "image",
        nothing,
        getGrayscaleImage,
        NAME_copy,
        "Get grayscale version of image"
    ),
    GM(
        NAME_scale,
        1,
        "image",
        "size",
        getScaleImage,
        NAME_copy,
        "Get copy with different dimensions"
    ),
    GM(
        NAME_rotate,
        1,
        "image",
        "degrees=num",
        getRotateImage,
        NAME_copy,
        "Get anti-clockwise rotated copy"
    ),
    GM(
        NAME_lookup,
        1,
        "image",
        "name|resource",
        getLookupImage,
        NAME_oms,
        "Lookup in @images table"
    ),
    GM(
        NAME_pixel, 2, "value=bool|colour", T_xAint_yAint_image, getPixelImage,
        NAME_pixel, "Get 0-1 (image) or colour for x-y"
    )
]

# PORT: image.c rc_image
const rc_image = classvardecl[
    RC(
    NAME_path, "string",
    "\".:bitmaps:~/.local/share/swi-prolog/bitmaps:\$PCEHOME/bitmaps\"",
    "Search path for loading images"
),
]

# PORT: image.c image_termnames
const image_termnames = Name[NAME_name]

# PORT: image.c image_decls
const image_decls = ClassDecl(
    var_image, send_image, get_image, rc_image, 1, image_termnames
)

# PORT: image.c makeClassImage
@pce function makeClassImage(class::Class)::status
    declareClass(class, image_decls)

    saveStyleClass(class, NAME_external)
    setLoadStoreFunctionClass(class, SendFunc(loadFdImage), SendFunc(storeImage))
    cloneStyleClass(class, NAME_none)                      # just copy reference

    GD.ImageTable = globalObject(NAME_images, GD.ClassHashTable, toInt(32))
    standardImages()

    return SUCCEED
end
