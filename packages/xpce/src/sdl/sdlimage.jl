# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlimage.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025-2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Where C has an `#if` with SDL_VERSION_ATLEAST or SDL_IMAGE_VERSION_ATLEAST, both branches are here and the library that is loaded
# chooses (headers.jl). A surface in `ws_ref` is a WsPointer.

# PORT: sdlimage.c pceImage2CairoSurface
"The Cairo surface of an image, which is opened if it has none; NULL if that fails."
@pce function pceImage2CairoSurface(image::Image)::Ptr{cairo_surface_t}
    if image.ws_ref === nothing
        XopenImage(image, CurrentDisplay(NIL)) || return Ptr{cairo_surface_t}(C_NULL)
    end
    return ws_pointer(cairo_surface_t, image.ws_ref)
end

# PORT: sdlimage.c ws_destroy_image
"Free resources associated with an Image object."
@pce function ws_destroy_image(image::Image)::Nothing
    s = ws_pointer(cairo_surface_t, image.ws_ref)
    if s != C_NULL
        image.ws_ref = nothing
        cairo_surface_destroy(s)
    end
    return nothing
end

# PORT: sdlimage.c ws_store_image
"""
Add an image to a file for creating a saved object. This is not for saving images to a file: ws_save_image_file() does that.
"""
@pce function ws_store_image(image::Image, file::FileObj)::status
    surf = pceImage2SDL_Surface(image)
    rc = FAIL

    if surf != C_NULL
        io = IOSTREAM_to_SDL_IOStream(file.fd)

        if io != C_NULL
            Sputc(Int('P'), file.fd)
            rc = IMG_SavePNG_IO(surf, io, true)
            rc || errorPce(image, NAME_SDL_Error, CtoString(unsafe_string(SDL_GetError())))
        else
            Sputc(Int('O'), file.fd)
        end

        SDL_DestroySurface(surf)
    else
        Sputc(Int('O'), file.fd)
    end

    return rc
end

# PORT: sdlimage.c loadPNMImage
"Load an image in PNM format."
@pce function loadPNMImage(image::Image, fd::IOSTREAM)::status
    @pceassert image.ws_ref === nothing

    io = IOSTREAM_to_SDL_IOStream(fd)
    io == C_NULL && return FAIL

    surf0 = IMG_Load_IO(io, true)                          # closes io
    if surf0 == C_NULL
        Cprintf("loadPNMImage(%s): %s\n", pp(image), unsafe_string(SDL_GetError()))
        return FAIL
    end

    return sdl_surface_to_image(image, surf0)
end

# PORT: sdlimage.c premultiply_alpha
@pce function premultiply_alpha(surface::Ptr{SDL_Surface}, pisbitmap::Ref{Bool})::Nothing
    SDL_LockSurface(surface) || return nothing

    s = unsafe_load(surface)
    pixels = Ptr{UInt8}(s.pixels)
    format_details = SDL_GetPixelFormatDetails(s.format)
    isbitmap = true
    r, g, b, a = Ref(0x00), Ref(0x00), Ref(0x00), Ref(0x00)

    for y in 0:(s.h - 1)
        row = Ptr{UInt32}(pixels + y * s.pitch)
        for x in 1:s.w
            SDL_GetRGBA(unsafe_load(row, x), format_details, C_NULL, r, g, b, a)
            if isbitmap
                if !(
                    ((r[] | g[] | b[]) == 0 && a[] == 255) ||
                    ((r[] & g[] & b[]) == 255 && a[] == 0)
                )
                    isbitmap = false
                end
            end

            alpha = Int(a[])
            r[] = div(r[] * alpha, 255)
            g[] = div(g[] * alpha, 255)
            b[] = div(b[] * alpha, 255)
            unsafe_store!(row, SDL_MapRGBA(format_details, C_NULL, r[], g[], b[], a[]), x)
        end
    end

    pisbitmap[] = isbitmap
    SDL_UnlockSurface(surface)
end

# PORT: sdlimage.c my_cairo_copy_surface
"Copy a Cairo surface such that the data is always owned by Cairo."
@pce function my_cairo_copy_surface(src::Ptr{cairo_surface_t})::Ptr{cairo_surface_t}
    width = cairo_image_surface_get_width(src)
    height = cairo_image_surface_get_height(src)
    dst = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, width, height)
    if dst != C_NULL
        cr = cairo_create(dst)
        cairo_set_source_surface(cr, src, 0, 0)
        cairo_paint(cr)
        cairo_destroy(cr)
    end

    return dst
end

# PORT: sdlimage.c my_cairo_check_surface
@pce function my_cairo_check_surface(ctx::PceAny, s::Ptr{cairo_surface_t})::status
    if cairo_surface_status(s) != CAIRO_STATUS_SUCCESS
        Cprintf(
            "%s: cairo surface error: %s\n",
            pp(ctx), unsafe_string(cairo_status_to_string(cairo_surface_status(s)))
        )
        return FAIL
    end
    return SUCCEED
end

# PORT: sdlimage.c sdl_surface_to_image
"""
Convert an SDL_Surface to a cairo-backed Image, consuming surf0.

Converts to ARGB8888, premultiplies alpha, wraps in a cairo surface, copies to a cairo-owned buffer, then sets image->kind, size,
ws_ref.
"""
@pce function sdl_surface_to_image(image::Image, surf0::Ptr{SDL_Surface})::status
    props = SDL_GetSurfaceProperties(surf0)

    if props != 0 && SDL_HasProperty(props, SDL_PROP_SURFACE_HOTSPOT_X_NUMBER)
        x = toInt(SDL_GetNumberProperty(props, SDL_PROP_SURFACE_HOTSPOT_X_NUMBER, 0))
        y = toInt(SDL_GetNumberProperty(props, SDL_PROP_SURFACE_HOTSPOT_Y_NUMBER, 0))

        @assign image hot_spot newObject(GD.ClassPoint, x, y)
    end

    surf1 = SDL_ConvertSurface(surf0, SDL_PIXELFORMAT_ARGB8888)
    SDL_DestroySurface(surf0)
    if surf1 == C_NULL
        Cprintf("Failed to convert %s: %s\n", pp(image), unsafe_string(SDL_GetError()))
        return FAIL
    end

    isbitmap = Ref(false)
    premultiply_alpha(surf1, isbitmap)
    s1 = unsafe_load(surf1)
    surf = cairo_image_surface_create_for_data(
        Ptr{UInt8}(s1.pixels), CAIRO_FORMAT_ARGB32, s1.w, s1.h, s1.pitch
    )
    if !my_cairo_check_surface(image, surf)
        SDL_DestroySurface(surf1)
        return FAIL
    end
    final = my_cairo_copy_surface(surf)
    cairo_surface_destroy(surf)
    SDL_DestroySurface(surf1)
    my_cairo_check_surface(image, final) || return FAIL

    if isbitmap[]
        @DEBUG NAME_bitmap Cprintf("%s: bitmap\n", pp(image))
    end
    @assign image kind (isbitmap[] ? NAME_bitmap : NAME_pixmap)
    size = image.size
    @assign size w toInt(cairo_image_surface_get_width(final))
    @assign size h toInt(cairo_image_surface_get_height(final))
    image.ws_ref = WsPointer{cairo_surface_t}(final)
    return SUCCEED
end

# PORT: sdlimage.c ws_image_to_png
"Encode `image` as PNG into a buffer. C's buffer is malloc()ed and the caller's; ours is a vector."
@pce function ws_image_to_png(image::Image, data::Ref{Vector{UInt8}}, size::Ref{Int})::Bool
    surf = pceImage2SDL_Surface(image)
    rc = false

    surf == C_NULL && return false

    io = SDL_IOFromDynamicMem()
    if io != C_NULL && IMG_SavePNG_IO(surf, io, false)
        n = SDL_GetIOSize(io)
        mem = SDL_GetPointerProperty(
            SDL_GetIOProperties(io), SDL_PROP_IOSTREAM_DYNAMIC_MEMORY_POINTER, C_NULL
        )
        if n > 0 && mem != C_NULL
            data[] = copy(unsafe_wrap(Vector{UInt8}, Ptr{UInt8}(mem), n))
            size[] = n
            rc = true
        end
    end
    io != C_NULL && SDL_CloseIO(io)
    SDL_DestroySurface(surf)

    return rc
end

# PORT: sdlimage.c ws_image_from_data
"Load `image` from encoded data in any format SDL_image supports."
@pce function ws_image_from_data(image::Image, data::Vector{UInt8}, size::Int)::status
    surf = GC.@preserve data begin
        io = SDL_IOFromConstMem(pointer(data), size)
        io != C_NULL ? IMG_Load_IO(io, true) : Ptr{SDL_Surface}(C_NULL)
    end

    surf == C_NULL && return FAIL

    ws_destroy_image(image)
    return sdl_surface_to_image(image, surf)               # consumes surf
end

# ── animations ──────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlimage.c add_animation_frame
"Add `surf` (consumed) as a frame of `a` that is shown for `ms` milliseconds."
@pce function add_animation_frame(a::Animation, surf::Ptr{SDL_Surface}, ms::UInt64)::status
    img = newObject(GD.ClassImage, NIL, ONE, ONE, NAME_pixmap)

    if img === nothing
        SDL_DestroySurface(surf)
        return FAIL
    end
    ws_destroy_image(img)
    @TRY sdl_surface_to_image(img, surf)

    delay = toInt(ms % Int)
    appendVector(a.frames, 1, PceAny[img])
    appendVector(a.delays, 1, PceAny[delay])

    return SUCCEED
end

# PORT: sdlimage.c metadata_prop
struct metadata_prop
    prop::String                       # SDL_image property
    offset::Int                        # Slot of struct animation: its word number
end
# PORT: sdlimage.c metadata_props
"The metadata of animations that we copy from and to SDL properties."
const metadata_props = [
    metadata_prop(IMG_PROP_METADATA_TITLE_STRING, slotindex(Animation, :title)),
    metadata_prop(IMG_PROP_METADATA_AUTHOR_STRING, slotindex(Animation, :author)),
    metadata_prop(IMG_PROP_METADATA_DESCRIPTION_STRING, slotindex(Animation, :description)),
    metadata_prop(IMG_PROP_METADATA_COPYRIGHT_STRING, slotindex(Animation, :copyright))
]
# PORT: sdlimage.c METADATA_SLOT
"What the slot holds; its address, which assignField() wants, is `mp.offset`."
METADATA_SLOT(a::Animation, mp::metadata_prop)::PceAny =
    slotget(PceAny, instance(a), mp.offset)

# PORT: sdlimage.c get_animation_metadata
@pce function get_animation_metadata(a::Animation, props::SDL_PropertiesID)::Nothing
    @assign a loop_count toInt(
        SDL_GetNumberProperty(props, IMG_PROP_METADATA_LOOP_COUNT_NUMBER, 0)
    )

    for mp in metadata_props
        s = SDL_GetStringProperty(props, mp.prop, Cstring(C_NULL))

        if s != C_NULL
            text = unsafe_string(s)
            isempty(text) || assignField(instance(a), mp.offset, UTF8ToString(text))
        end
    end
end

# PORT: sdlimage.c set_animation_metadata
@pce function set_animation_metadata(a::Animation, props::SDL_PropertiesID)::Nothing
    SDL_SetNumberProperty(props, IMG_PROP_METADATA_LOOP_COUNT_NUMBER, valInt(a.loop_count))

    for mp in metadata_props
        s = METADATA_SLOT(a, mp)

        notNil(s) && SDL_SetStringProperty(props, mp.prop, charArrayToUTF8(s))
    end
end

# PORT: sdlimage.c animation_type
"""
The type of animation in `io`, as IMG_CreateAnimationDecoder_IO() wants it, judged from the data rather than a file name. NULL if it
is not a format that can be animated.
"""
@pce function animation_type(io::Ptr{SDL_IOStream})::Union{Nothing, String}
    IMG_isPNG(io) && return "png"
    IMG_isGIF(io) && return "gif"
    IMG_isWEBP(io) && return "webp"
    IMG_isAVIF(io) && return "avif"
    IMG_isANI(io) && return "ani"

    return nothing
end

# PORT: sdlimage.c load_animation_frames
"""
Add the frames of the animated image in `io` to `a`. An image that is not animated becomes a single frame. The first part is C's
function for SDL_image before 3.4: no metadata.
"""
@pce function load_animation_frames(a::Animation, io::Ptr{SDL_IOStream})::status
    if !SDL_IMAGE_VERSION_ATLEAST(3, 4, 0)
        anim = IMG_LoadAnimation_IO(io, false)
        ok = FAIL

        if anim != C_NULL
            it = unsafe_load(anim)
            ok = SUCCEED
            i = 1
            while ok && i <= it.count
                ok = add_animation_frame(
                    a, unsafe_load(it.frames, i), unsafe_load(it.delays, i) % UInt64
                )
                unsafe_store!(it.frames, Ptr{SDL_Surface}(C_NULL), i)    # add_animation_frame() owns it
                i += 1
            end
            IMG_FreeAnimation(anim)
        end

        return ok
    end

    dec = Ptr{IMG_AnimationDecoder}(C_NULL)
    single = Ptr{SDL_Surface}(C_NULL)
    rc = FAIL

    type = animation_type(io)

    type !== nothing && (dec = IMG_CreateAnimationDecoder_IO(io, false, type))
    if dec == C_NULL && SDL_SeekIO(io, 0, SDL_IO_SEEK_SET) == 0
        single = IMG_Load_IO(io, false)
    end

    if dec != C_NULL
        props = IMG_GetAnimationDecoderProperties(dec)
        frame = Ref(Ptr{SDL_Surface}(C_NULL))
        ms = Ref(UInt64(0))

        props != 0 && get_animation_metadata(a, props)
        rc = SUCCEED
        while rc && IMG_GetAnimationDecoderFrame(dec, frame, ms)
            rc = add_animation_frame(a, frame[], ms[])
        end
        if IMG_GetAnimationDecoderStatus(dec) == IMG_DECODER_STATUS_FAILED
            rc = FAIL
        end
        IMG_CloseAnimationDecoder(dec)
    elseif single != C_NULL
        rc = add_animation_frame(a, single, UInt64(0))
    end

    return rc
end

# PORT: sdlimage.c ws_load_animation
"Load all frames of the animated image file `a->file`. A file that is not animated becomes a single frame."
@pce function ws_load_animation(a::Animation)::status
    fd = nothing
    io = Ptr{SDL_IOStream}(C_NULL)
    rc = FAIL

    if instanceOfObject(a.file, GD.ClassFile)
        fname = charArrayToFN(getOsNameFile(a.file))

        io = SDL_IOFromFile(c_text(fname), "rb")
    elseif (fd = Sopen_object(a.file, "rbr")) !== nothing
        io = IOSTREAM_to_SDL_IOStream(fd)
    end

    if io != C_NULL
        rc = load_animation_frames(a, io)
        SDL_CloseIO(io)
    end
    fd === nothing || Sclose(fd)

    if rc && valInt(a.frames.size) > 0
        first_::Image = getElementVector(a.frames, ONE)

        copySize(a.size, first_.size)
        return SUCCEED
    end

    return errorPce(a, NAME_cannotLoad, a.file, CtoName(unsafe_string(SDL_GetError())))
end

# PORT: sdlimage.c ws_save_animation
"""
Save the frames of `a` as an animated image file. If `format` is default, the extension of the file selects it. `quality` is -1
for the default of SDL_image.
"""
@pce function ws_save_animation(
    a::Animation, file::FileObj, format::Name, quality::Int
)::status
    if !SDL_IMAGE_VERSION_ATLEAST(3, 4, 0)
        return errorPce(
            a, NAME_cannotSave, file, CtoName("saving animations requires SDL_image 3.4")
        )
    end

    fname = nameToFN(file.name)
    props = SDL_CreateProperties()
    rc = true

    SDL_SetStringProperty(
        props, IMG_PROP_ANIMATION_ENCODER_CREATE_FILENAME_STRING, c_text(fname)
    )
    if notDefault(format)
        SDL_SetStringProperty(
            props, IMG_PROP_ANIMATION_ENCODER_CREATE_TYPE_STRING,
            format == NAME_png ? "apng" : strName(format)
        )
    end
    if quality >= 0
        SDL_SetNumberProperty(
            props, IMG_PROP_ANIMATION_ENCODER_CREATE_QUALITY_NUMBER, quality
        )
    end
    set_animation_metadata(a, props)                       # encoders copy them from props
    enc = IMG_CreateAnimationEncoderWithProperties(props)
    SDL_DestroyProperties(props)
    if enc == C_NULL
        return errorPce(a, NAME_cannotSave, file, CtoName(unsafe_string(SDL_GetError())))
    end

    i = 1
    while rc && i <= valInt(a.frames.size)
        img::Image = getElementVector(a.frames, toInt(i))
        delay = getElementVector(a.delays, toInt(i))
        surf = pceImage2SDL_Surface(img)

        rc =
            surf != C_NULL &&
            IMG_AddAnimationEncoderFrame(
                enc, surf, isInteger(delay) ? valInt(delay) % UInt64 : UInt64(0)
            )
        surf != C_NULL && SDL_DestroySurface(surf)
        i += 1
    end
    if !IMG_CloseAnimationEncoder(enc)
        rc = false
    end

    if !rc
        return errorPce(a, NAME_cannotSave, file, CtoName(unsafe_string(SDL_GetError())))
    end

    return SUCCEED
end

# PORT: sdlimage.c ws_animation_save_formats
"Chain with the names of the formats animation->save can write, found by encoding a 1x1 frame in memory."
@pce function ws_animation_save_formats()::Chain
    formats = ("png", "gif", "webp", "avif", "ani")
    ch::Chain = answerObject(GD.ClassChain)

    SDL_IMAGE_VERSION_ATLEAST(3, 4, 0) || return ch
    surf = SDL_CreateSurface(1, 1, SDL_PIXELFORMAT_ARGB8888)

    if surf != C_NULL
        for f in formats
            io = SDL_IOFromDynamicMem()
            type = streq(f, "png") ? "apng" : f

            if io != C_NULL
                enc = IMG_CreateAnimationEncoder_IO(io, true, type)
                if enc != C_NULL                           # closeio: a failed create closes io
                    ok = IMG_AddAnimationEncoderFrame(enc, surf, UInt64(0))

                    if IMG_CloseAnimationEncoder(enc) && ok
                        appendChain(ch, CtoName(f))
                    end
                end
            end
        end
        SDL_DestroySurface(surf)
    end

    return ch
end

# ── cameras ─────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlimage.c std_dht
"""
The standard Huffman tables of JPEG (ITU T.81, Annex K.3) as a DHT block. The MJPG of many cameras leaves them out and expects the
decoder to use these. libjpeg does, but the decoder SDL_image uses without it (e.g., on Windows) does not.
"""
const std_dht = UInt8[
    0xff, 0xc4, 0x01, 0xa2,
    # DC luminance
    0x00, 0x00, 0x01, 0x05, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x00, 0x00,
    0x00, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b,
    # DC chrominance
    0x01, 0x00, 0x03, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01,
    0x00, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b,
    # AC luminance
    0x10, 0x00, 0x02, 0x01, 0x03, 0x03, 0x02, 0x04, 0x03, 0x05, 0x05, 0x04,
    0x04, 0x00, 0x00, 0x01, 0x7d,
    0x01, 0x02, 0x03, 0x00, 0x04, 0x11, 0x05, 0x12, 0x21, 0x31, 0x41, 0x06,
    0x13, 0x51, 0x61, 0x07, 0x22, 0x71, 0x14, 0x32, 0x81, 0x91, 0xa1, 0x08,
    0x23, 0x42, 0xb1, 0xc1, 0x15, 0x52, 0xd1, 0xf0, 0x24, 0x33, 0x62, 0x72,
    0x82, 0x09, 0x0a, 0x16, 0x17, 0x18, 0x19, 0x1a, 0x25, 0x26, 0x27, 0x28,
    0x29, 0x2a, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3a, 0x43, 0x44, 0x45,
    0x46, 0x47, 0x48, 0x49, 0x4a, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59,
    0x5a, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x73, 0x74, 0x75,
    0x76, 0x77, 0x78, 0x79, 0x7a, 0x83, 0x84, 0x85, 0x86, 0x87, 0x88, 0x89,
    0x8a, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98, 0x99, 0x9a, 0xa2, 0xa3,
    0xa4, 0xa5, 0xa6, 0xa7, 0xa8, 0xa9, 0xaa, 0xb2, 0xb3, 0xb4, 0xb5, 0xb6,
    0xb7, 0xb8, 0xb9, 0xba, 0xc2, 0xc3, 0xc4, 0xc5, 0xc6, 0xc7, 0xc8, 0xc9,
    0xca, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8, 0xd9, 0xda, 0xe1, 0xe2,
    0xe3, 0xe4, 0xe5, 0xe6, 0xe7, 0xe8, 0xe9, 0xea, 0xf1, 0xf2, 0xf3, 0xf4,
    0xf5, 0xf6, 0xf7, 0xf8, 0xf9, 0xfa,
    # AC chrominance
    0x11, 0x00, 0x02, 0x01, 0x02, 0x04, 0x04, 0x03, 0x04, 0x07, 0x05, 0x04,
    0x04, 0x00, 0x01, 0x02, 0x77,
    0x00, 0x01, 0x02, 0x03, 0x11, 0x04, 0x05, 0x21, 0x31, 0x06, 0x12, 0x41,
    0x51, 0x07, 0x61, 0x71, 0x13, 0x22, 0x32, 0x81, 0x08, 0x14, 0x42, 0x91,
    0xa1, 0xb1, 0xc1, 0x09, 0x23, 0x33, 0x52, 0xf0, 0x15, 0x62, 0x72, 0xd1,
    0x0a, 0x16, 0x24, 0x34, 0xe1, 0x25, 0xf1, 0x17, 0x18, 0x19, 0x1a, 0x26,
    0x27, 0x28, 0x29, 0x2a, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3a, 0x43, 0x44,
    0x45, 0x46, 0x47, 0x48, 0x49, 0x4a, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58,
    0x59, 0x5a, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x73, 0x74,
    0x75, 0x76, 0x77, 0x78, 0x79, 0x7a, 0x82, 0x83, 0x84, 0x85, 0x86, 0x87,
    0x88, 0x89, 0x8a, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98, 0x99, 0x9a,
    0xa2, 0xa3, 0xa4, 0xa5, 0xa6, 0xa7, 0xa8, 0xa9, 0xaa, 0xb2, 0xb3, 0xb4,
    0xb5, 0xb6, 0xb7, 0xb8, 0xb9, 0xba, 0xc2, 0xc3, 0xc4, 0xc5, 0xc6, 0xc7,
    0xc8, 0xc9, 0xca, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8, 0xd9, 0xda,
    0xe2, 0xe3, 0xe4, 0xe5, 0xe6, 0xe7, 0xe8, 0xe9, 0xea, 0xf2, 0xf3, 0xf4,
    0xf5, 0xf6, 0xf7, 0xf8, 0xf9, 0xfa
]

# PORT: sdlimage.c jpeg_has_dht
"True if the JPEG data `d` of `len` bytes defines Huffman tables before its first scan."
@pce function jpeg_has_dht(d::Ptr{UInt8}, len::Int)::Bool
    i = 2                                                  # after SOI

    while i + 4 <= len && unsafe_load(d + i) == 0xff
        marker = unsafe_load(d + i + 1)

        marker == 0xc4 && return true
        marker == 0xda && return false
        i += 2 + (Int(unsafe_load(d + i + 2)) << 8 | Int(unsafe_load(d + i + 3)))
    end

    return false
end

# PORT: sdlimage.c ws_decode_mjpg
"Decode the JPEG of an MJPG camera frame, adding the standard Huffman tables if it has none."
@pce function ws_decode_mjpg(d::Ptr{UInt8}, len::Int)::Ptr{SDL_Surface}
    buf = Ptr{UInt8}(C_NULL)

    if len > 2 && !jpeg_has_dht(d, len)
        n = length(std_dht)
        buf = Ptr{UInt8}(SDL_malloc(len + n))
        buf == C_NULL && return Ptr{SDL_Surface}(C_NULL)
        unsafe_copyto!(buf, d, 2)                          # SOI
        GC.@preserve std_dht unsafe_copyto!(buf + 2, pointer(std_dht), n)
        unsafe_copyto!(buf + 2 + n, d + 2, len - 2)
        d = buf
        len += n
    end

    io = SDL_IOFromConstMem(d, len)
    surf = io != C_NULL ? IMG_Load_IO(io, true) : Ptr{SDL_Surface}(C_NULL)

    SDL_free(buf)
    return surf
end

# PORT: sdlimage.c convert_to_argb
"""
Convert `surf` to ARGB8888. Before 3.4, SDL only converts YUV to RGB with the same primaries, so BT.601 video cannot be converted to
sRGB. We keep the primaries; the difference is hardly visible.
"""
@pce function convert_to_argb(surf::Ptr{SDL_Surface})::Ptr{SDL_Surface}
    if !SDL_VERSION_ATLEAST(3, 4, 0) && SDL_ISPIXELFORMAT_FOURCC(unsafe_load(surf).format)
        cs = SDL_GetSurfaceColorspace(surf)
        rgb = SDL_DEFINE_COLORSPACE(
            SDL_COLOR_TYPE_RGB, SDL_COLOR_RANGE_FULL, SDL_COLORSPACEPRIMARIES(cs),
            SDL_TRANSFER_CHARACTERISTICS_SRGB,
            SDL_MATRIX_COEFFICIENTS_IDENTITY, SDL_CHROMA_LOCATION_NONE
        )
        argb = SDL_ConvertSurfaceAndColorspace(
            surf, SDL_PIXELFORMAT_ARGB8888, C_NULL, rgb, 0
        )

        argb != C_NULL && SDL_SetSurfaceColorspace(argb, SDL_COLORSPACE_SRGB)
        return argb
    end

    return SDL_ConvertSurface(surf, SDL_PIXELFORMAT_ARGB8888)
end

# PORT: sdlimage.c ws_set_image_pixels
"""
Replace the pixels of `image` by those of `surf`, which may have any format, e.g., the YUV format of a camera. The cairo surface of
the image is reused if it has the right size. An MJPG surface, as many cameras deliver, holds a JPEG image that SDL cannot convert:
its `pixels` points at the JPEG data and its `pitch` is the length of the data. We decode it using SDL_image.
"""
@pce function ws_set_image_pixels(image::Image, surf::Ptr{SDL_Surface})::status
    decoded = Ptr{SDL_Surface}(C_NULL)
    s = unsafe_load(surf)

    if s.format == SDL_PIXELFORMAT_MJPG
        decoded = ws_decode_mjpg(Ptr{UInt8}(s.pixels), Int(s.pitch))
        if decoded == C_NULL
            Cprintf(
                "Failed to decode MJPG frame for %s: %s\n",
                pp(image),
                unsafe_string(SDL_GetError())
            )
            return FAIL
        end
        surf = decoded
    end

    argbp = convert_to_argb(surf)

    decoded != C_NULL && SDL_DestroySurface(decoded)
    if argbp == C_NULL
        Cprintf(
            "Failed to convert frame for %s: %s\n", pp(image), unsafe_string(SDL_GetError())
        )
        return FAIL
    end

    argb = unsafe_load(argbp)
    cs = ws_pointer(cairo_surface_t, image.ws_ref)
    if cs == C_NULL ||
        cairo_image_surface_get_width(cs) != argb.w ||
        cairo_image_surface_get_height(cs) != argb.h
        ws_destroy_image(image)
        cs = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, argb.w, argb.h)
        if !my_cairo_check_surface(image, cs)
            SDL_DestroySurface(argbp)
            return FAIL
        end
        image.ws_ref = WsPointer{cairo_surface_t}(cs)
    end

    cairo_surface_flush(cs)
    dst = Ptr{UInt8}(cairo_image_surface_get_data(cs))
    dst_stride = cairo_image_surface_get_stride(cs)
    for y in 0:(argb.h - 1)
        unsafe_copyto!(
            dst + y * dst_stride, Ptr{UInt8}(argb.pixels) + y * argb.pitch, argb.w * 4
        )
    end
    cairo_surface_mark_dirty(cs)

    w, h = argb.w, argb.h
    SDL_DestroySurface(argbp)
    @assign image kind NAME_pixmap

    return pixelsChangedImage(image, w, h)
end

# ── files ───────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlimage.c ws_load_image_file
"Load an image from its associated file path."
@pce function ws_load_image_file(image::Image)::status
    @pceassert image.ws_ref === nothing

    req_w = valInt(image.size.w)
    req_h = valInt(image.size.h)

    if instanceOfObject(image.file, GD.ClassFile)
        fname = charArrayToFN(getOsNameFile(image.file))
        # Detect SVG by extension and use the size-aware loader so that aspect ratio is preserved when only one dimension is
        # specified. SDL auto-computes the missing dimension when it receives 0.
        len = fname === nothing ? 0 : ncodeunits(fname)
        is_svg = len > 4 && lowercase(String(codeunits(fname)[(end - 3):end])) == ".svg"
        if is_svg
            io = SDL_IOFromFile(fname, "rb")
            if io == C_NULL
                Cprintf("Failed to open %s: %s\n", fname, unsafe_string(SDL_GetError()))
                return FAIL
            end
            surf0 = IMG_LoadSizedSVG_IO(io, req_w, req_h)
            SDL_CloseIO(io)
            if surf0 == C_NULL
                Cprintf("Failed to load SVG %s: %s\n", fname, unsafe_string(SDL_GetError()))
                return FAIL
            end
            return sdl_surface_to_image(image, surf0)
        end
        surf0 = IMG_Load(c_text(fname))
        if surf0 == C_NULL
            Cprintf("Failed to load %s: %s\n", fname, unsafe_string(SDL_GetError()))
            return FAIL
        end
        return sdl_surface_to_image(image, surf0)
    elseif (fd = Sopen_object(image.file, "rbr")) !== nothing
        io = IOSTREAM_to_SDL_IOStream(fd)
        if io != C_NULL && IMG_isSVG(io)
            surf0 = IMG_LoadSizedSVG_IO(io, req_w, req_h)
            SDL_CloseIO(io)
            Sclose(fd)
            if surf0 == C_NULL
                Cprintf(
                    "Failed to load SVG %s: %s\n", pp(image), unsafe_string(SDL_GetError())
                )
                return FAIL
            end
            return sdl_surface_to_image(image, surf0)
        end
        io != C_NULL && SDL_CloseIO(io)
        Sseek(fd, 0, 0)                                    # SIO_SEEK_SET
        rc = loadPNMImage(image, fd)
        Sclose(fd)
        return rc
    else
        return FAIL
    end
end

# ── XPM ─────────────────────────────────────────────────────────────────────────────────────────────────────────

"""
What C's `sscanf(line, " c %s", color)` stores in `color`, reading from byte `from` (from 1). Where the line does not match, C's
`color` keeps an undefined text; ours is empty.
"""
function xpm_colour_text(line::String, from::Int)::String
    m = match(r"^\s*c\s*(\S+)", String(codeunits(line)[from:end]))
    return m === nothing ? "" : String(m[1]::AbstractString)
end
"C's `sscanf(color + 1, \"%02x%02x%02x\", &r, &g, &b)`; a number that is not there is 0 (in C undefined)."
function xpm_hex_colour(color::String)::NTuple{3, UInt32}
    m = match(r"^#([[:xdigit:]]{1,2})([[:xdigit:]]{0,2})([[:xdigit:]]{0,2})", color)
    m === nothing && return (0, 0, 0)
    value(s) = isempty(s) ? UInt32(0) : parse(UInt32, s; base=16)
    return (value(m[1]), value(m[2]), value(m[3]))
end

# PORT: sdlimage.c parse_xpm_1_data
"The pixels of XPM data with one byte per pixel, in memory of calloc()."
@pce function parse_xpm_1_data(
    width::Int, height::Int, ncolors::Int, xpm::Vector{String}
)::Ptr{UInt32}
    palette = zeros(UInt32, 256)

    for i in 0:(ncolors - 1)
        line = xpm[2 + i]
        symbol = codeunit(line, 1)
        color = xpm_colour_text(line, 2)

        rgb = 0xff000000                                   # default alpha

        if color == "None"
            rgb = 0x00000000
        elseif startswith(color, "#")
            r, g, b = xpm_hex_colour(color)
            rgb |= (r << 16) | (g << 8) | b
        else
            Rgb = getNamedRGB(CtoName(color))
            if Rgb !== nothing
                rgb |= valInt(Rgb) % UInt32
            else
                Cprintf("XPM: Unknown colour name: %s\n", color)
            end
        end
        palette[symbol + 1] = rgb
    end

    # Allocate pixel buffer
    pixels = Ptr{UInt32}(Libc.calloc(width * height, sizeof(UInt32)))

    for y in 0:(height - 1)
        row = xpm[2 + ncolors + y]
        for x in 0:(width - 1)
            unsafe_store!(pixels, palette[codeunit(row, x + 1) + 1], y * width + x + 1)
        end
    end

    return pixels
end

# PORT: sdlimage.c parse_xpm_2_data
"The pixels of XPM data with two bytes per pixel, in memory of calloc()."
@pce function parse_xpm_2_data(
    width::Int, height::Int, ncolors::Int, xpm::Vector{String}
)::Ptr{UInt32}
    palette = Vector{Union{Nothing, Vector{UInt32}}}(nothing, 256)

    for i in 0:(ncolors - 1)
        line = xpm[2 + i]
        c1 = codeunit(line, 1)
        c2 = codeunit(line, 2)
        color = xpm_colour_text(line, 3)

        rgb = 0xff000000                                   # default alpha

        if color == "None"
            rgb = 0x00000000
        elseif startswith(color, "#")
            r, g, b = xpm_hex_colour(color)
            rgb |= (r << 16) | (g << 8) | b
        else
            Rgb = getNamedRGB(CtoName(color))
            if Rgb !== nothing
                rgb |= valInt(Rgb) % UInt32
            else
                Cprintf("XPM: Unknown colour name: %s\n", color)
            end
        end
        column = palette[c2 + 1]
        if column === nothing
            column = palette[c2 + 1] = zeros(UInt32, 256)
        end

        column[c1 + 1] = rgb
    end

    pixels = Ptr{UInt32}(Libc.calloc(width * height, sizeof(UInt32)))
    for y in 0:(height - 1)
        row = xpm[2 + ncolors + y]
        for x in 0:(width - 1)
            c1 = codeunit(row, x * 2 + 1)
            c2 = codeunit(row, x * 2 + 2)

            unsafe_store!(
                pixels, (palette[c2 + 1]::Vector{UInt32})[c1 + 1], y * width + x + 1
            )
        end
    end

    return pixels
end

# PORT: sdlimage.c ws_create_image_from_xpm_data
"Create an image from XPM (X PixMap) data. The pixels stay with the surface; as in C nobody frees them."
@pce function ws_create_image_from_xpm_data(
    image::Image, xpm::Vector{String}, d::DisplayObj
)::status
    width, height, ncolors, cpp = parse.(Int, split(xpm[1])[1:4])

    @pceassert image.ws_ref === nothing

    @DEBUG NAME_xpm Cprintf(
        "Parsing XPM image of %dx%d, %d colors, cpp=%d\n", width, height, ncolors, cpp
    )

    pixels = Ptr{UInt32}(C_NULL)
    if cpp == 1
        pixels = parse_xpm_1_data(width, height, ncolors, xpm)
    elseif cpp == 2
        pixels = parse_xpm_2_data(width, height, ncolors, xpm)
    else
        Cprintf("XPM: No support for %d cpp images\n", cpp)
    end

    if pixels != C_NULL
        stride = width * 4
        surf = cairo_image_surface_create_for_data(
            Ptr{UInt8}(pixels), CAIRO_FORMAT_ARGB32, width, height, stride
        )

        image.ws_ref = WsPointer{cairo_surface_t}(surf)
        return SUCCEED
    else
        return FAIL
    end
end

# PORT: sdlimage.c pceImage2SDL_Surface
"Convert an XPCE image to an SDL surface."
@pce function pceImage2SDL_Surface(image::Image)::Ptr{SDL_Surface}
    cairo_surf = pceImage2CairoSurface(image)

    if cairo_surf != C_NULL
        width = cairo_image_surface_get_width(cairo_surf)
        height = cairo_image_surface_get_height(cairo_surf)
        stride = cairo_image_surface_get_stride(cairo_surf)
        data = Ptr{UInt8}(cairo_image_surface_get_data(cairo_surf))

        sdl_surf = SDL_CreateSurface(width, height, SDL_PIXELFORMAT_ARGB8888)
        if sdl_surf == C_NULL
            Cprintf(
                "Failed to create SDL surface %dx%x: %s\n",
                width, height, unsafe_string(SDL_GetError())
            )
            return Ptr{SDL_Surface}(C_NULL)
        end

        SDL_LockSurface(sdl_surf)
        s = unsafe_load(sdl_surf)
        for y in 0:(height - 1)
            dst_row = Ptr{UInt32}(Ptr{UInt8}(s.pixels) + y * s.pitch)
            src_row = Ptr{UInt32}(data + y * stride)
            for x in 1:width                               # Cairo is premultiplied
                unsafe_store!(dst_row, unpremultiply_pixel(unsafe_load(src_row, x)), x)
            end
        end
        SDL_UnlockSurface(sdl_surf)

        if notNil(image.hot_spot)                          # used by CUR and ANI files
            props = SDL_GetSurfaceProperties(sdl_surf)

            SDL_SetNumberProperty(
                props, SDL_PROP_SURFACE_HOTSPOT_X_NUMBER, valInt(image.hot_spot.x)
            )
            SDL_SetNumberProperty(
                props, SDL_PROP_SURFACE_HOTSPOT_Y_NUMBER, valInt(image.hot_spot.y)
            )
        end

        return sdl_surf
    end

    return Ptr{SDL_Surface}(C_NULL)
end

# PORT: sdlimage.c save_format
struct save_format
    name::String                       # as in image->save
    extensions::String                 # space separated
end
# PORT: sdlimage.c save_formats
"The formats image->save writes, with the file name extensions that select them if the format is not given."
const save_formats = [
    save_format("png", "png apng"),
    save_format("jpeg", "jpg jpeg jpe jfif"),
    save_format("webp", "webp"),
    save_format("avif", "avif"),
    save_format("gif", "gif"),
    save_format("bmp", "bmp"),
    save_format("tga", "tga"),
    save_format("ico", "ico"),
    save_format("cur", "cur")
]

# PORT: sdlimage.c save_format_from_file
"The format for saving to `file`, as selected by its extension; png if the extension is unknown."
@pce function save_format_from_file(file::String)::String
    dot = findlast('.', file)

    if dot !== nothing
        ext = file[nextind(file, dot):end]
        if !occursin('/', ext) && !occursin('\\', ext)
            len = ncodeunits(ext)

            for f in save_formats, e in eachsplit(f.extensions, ' ')
                ncodeunits(e) == len && e == lowercase(ext) && return f.name
            end
        end
    end

    return "png"
end

# PORT: sdlimage.c IMG_SaveTyped_IO as IMG_SaveTyped_IO_sdlimage
"""
The library's IMG_SaveTyped_IO(), and for SDL_image before 3.4, which only writes PNG, JPEG and AVIF, C's own one. SDL itself writes
BMP.
"""
@pce function IMG_SaveTyped_IO_sdlimage(
    surf::Ptr{SDL_Surface}, io::Ptr{SDL_IOStream}, closeio::Bool, format::String
)::Bool
    SDL_IMAGE_VERSION_ATLEAST(3, 4, 0) && return IMG_SaveTyped_IO(surf, io, closeio, format)

    format == "png" && return IMG_SavePNG_IO(surf, io, closeio)
    format == "jpeg" && return IMG_SaveJPG_IO(surf, io, closeio, 90)
    format == "avif" && return IMG_SaveAVIF_IO(surf, io, closeio, 90)
    format == "bmp" && return SDL_SaveBMP_IO(surf, io, closeio)

    closeio && SDL_CloseIO(io)
    return SDL_SetError("Saving $format images requires SDL_image 3.4")
end

# PORT: sdlimage.c save_surface
"""
Save `surf` to the file `fname` in `format`. JPEG, WebP and AVIF use `quality` (0..100); IMG_SaveTyped_IO() would use 90.
"""
@pce function save_surface(
    surf::Ptr{SDL_Surface}, fname::Union{Nothing, String}, format::String, quality::Int
)::Bool
    format == "jpeg" && return IMG_SaveJPG(surf, c_text(fname), quality)
    if format == "webp" && SDL_IMAGE_VERSION_ATLEAST(3, 4, 0)
        return IMG_SaveWEBP(surf, c_text(fname), Float32(quality))
    end
    format == "avif" && return IMG_SaveAVIF(surf, c_text(fname), quality)

    io = SDL_IOFromFile(c_text(fname), "wb")

    return io != C_NULL && IMG_SaveTyped_IO_sdlimage(surf, io, true, format)
end

# PORT: sdlimage.c ws_image_save_formats
"""
Chain with the names of the formats image->save can write. Which formats SDL_image writes depends on how it was built, which we find
out by saving a 1x1 image in memory.
"""
@pce function ws_image_save_formats()::Chain
    ch::Chain = answerObject(GD.ClassChain)
    surf = SDL_CreateSurface(1, 1, SDL_PIXELFORMAT_ARGB8888)

    if surf != C_NULL
        for f in save_formats
            io = SDL_IOFromDynamicMem()

            if io != C_NULL && IMG_SaveTyped_IO_sdlimage(surf, io, true, f.name)
                appendChain(ch, CtoName(f.name))
            end
        end
        SDL_DestroySurface(surf)
    end

    return ch
end

# PORT: sdlimage.c ws_save_image_file
@pce function ws_save_image_file(
    image::Image, into::SourceSink, fmt::Name, quality::Int
)::status
    surf = pceImage2SDL_Surface(image)
    rc = FAIL

    if surf != C_NULL
        if instanceOfObject(into, GD.ClassFile)
            file = FileObj(into)
            if file.fd === nothing
                fname = nameToFN(file.name)
                format = isDefault(fmt) ? save_format_from_file(fname) : strName(fmt)

                rc = save_surface(surf, fname, format, quality)
                if !rc
                    Cprintf(
                        "Cannot save %s as %s to %s: %s\n",
                        pp(image), format, fname, unsafe_string(SDL_GetError())
                    )
                end
            else
                Cprintf("Cannot save %s to %s: file is open\n", pp(image), pp(file))
            end
        else
            Cprintf("Cannot save %s to %s: Can only save to a file\n", pp(image), pp(into))
        end

        SDL_DestroySurface(surf)
        return rc
    end

    return FAIL
end

# ── open, close and transformed copies ──────────────────────────────────────────────────────────────────────────

# PORT: sdlimage.c ws_open_image
"Open (realize) the image: a cleared surface of its size, unless it has one."
@pce function ws_open_image(image::Image)::status
    if image.ws_ref === nothing
        w = valInt(image.size.w)
        h = valInt(image.size.h)

        surf = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, w, h)

        image.ws_ref = WsPointer{cairo_surface_t}(surf)
        d_image(image, 0, 0, w, h)
        r_clear(0, 0, w, h)
        d_done()
    end

    return SUCCEED
end

# PORT: sdlimage.c ws_close_image
"Close (unrealize) the image."
@pce function ws_close_image(image::Image)::Nothing
    if image.ws_ref !== nothing
        cairo_surface_destroy(ws_pointer(cairo_surface_t, image.ws_ref))
        image.ws_ref = nothing
    end
end

# PORT: sdlimage.c ws_scale_image
"Create a new scaled version of the image; NULL on failure."
@pce function ws_scale_image(image::Image, w::Int, h::Int)::Union{Nothing, Image}
    if image.ws_ref === nothing && !XopenImage(image, CurrentDisplay(NIL))
        return nothing
    end

    from = ws_pointer(cairo_surface_t, image.ws_ref)
    src_w = cairo_image_surface_get_width(from)
    src_h = cairo_image_surface_get_height(from)

    dst = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, w, h)
    cr = cairo_create(dst)
    cairo_scale(cr, Float64(w) / src_w, Float64(h) / src_h)
    cairo_set_source_surface(cr, from, 0, 0)
    cairo_pattern_set_filter(cairo_get_source(cr), CAIRO_FILTER_BILINEAR)
    cairo_paint(cr)
    cairo_destroy(cr)

    scaled::Image = answerObject(GD.ClassImage, NIL, toInt(w), toInt(h), NAME_pixmap)
    scaled.ws_ref = WsPointer{cairo_surface_t}(dst)
    return scaled
end

# PORT: sdlimage.c ws_copy_image
"Replace the pixels of `image` by a copy of those of `src`, including their transparency. `image` gets the size of `src`."
@pce function ws_copy_image(image::Image, src::Image)::status
    if src.ws_ref === nothing && !XopenImage(src, CurrentDisplay(NIL))
        return FAIL
    end

    from = ws_pointer(cairo_surface_t, src.ws_ref)
    w = cairo_image_surface_get_width(from)
    h = cairo_image_surface_get_height(from)
    dst = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, w, h)

    my_cairo_check_surface(image, dst) || return FAIL

    cr = cairo_create(dst)
    cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE)
    cairo_set_source_surface(cr, from, 0, 0)
    cairo_paint(cr)
    cairo_destroy(cr)

    ws_destroy_image(image)
    image.ws_ref = WsPointer{cairo_surface_t}(dst)
    size = image.size
    @assign size w toInt(w)
    @assign size h toInt(h)

    return SUCCEED
end

# PORT: sdlimage.c ws_rotate_image
"Create a version of the image rotated by `angle` degrees; NULL on failure."
@pce function ws_rotate_image(image::Image, angle::Float32)::Union{Nothing, Image}
    if image.ws_ref === nothing && !XopenImage(image, CurrentDisplay(NIL))
        return nothing
    end

    from = ws_pointer(cairo_surface_t, image.ws_ref)
    rad = Float64(angle) * Float64(pi) / 180.0
    cosA = abs(c_cos(rad))
    sinA = abs(c_sin(rad))
    src_w = cairo_image_surface_get_width(from)
    src_h = cairo_image_surface_get_height(from)
    dst_w = ceil(Int, src_w * cosA + src_h * sinA)
    dst_h = ceil(Int, src_w * sinA + src_h * cosA)

    dst = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, dst_w, dst_h)
    cr = cairo_create(dst)

    # Transparent background
    cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR)
    cairo_paint(cr)
    cairo_set_operator(cr, CAIRO_OPERATOR_OVER)

    # Rotate around the centre of the destination, painting the source centred there.
    cairo_translate(cr, dst_w / 2.0, dst_h / 2.0)
    cairo_rotate(cr, rad)
    cairo_set_source_surface(cr, from, -src_w / 2.0, -src_h / 2.0)
    cairo_pattern_set_filter(cairo_get_source(cr), CAIRO_FILTER_BILINEAR)
    cairo_paint(cr)
    cairo_destroy(cr)

    rotated::Image = answerObject(
        GD.ClassImage, NIL, toInt(dst_w), toInt(dst_h), NAME_pixmap
    )
    rotated.ws_ref = WsPointer{cairo_surface_t}(dst)
    return rotated
end

# PORT: sdlimage.c ws_grayscale_image
"Create a greyscale version of the image; NULL on failure."
@pce function ws_grayscale_image(image::Image)::Union{Nothing, Image}
    if image.ws_ref === nothing && !XopenImage(image, CurrentDisplay(NIL))
        return nothing
    end

    w = image.size.w
    h = image.size.h
    img_gray::Image = answerObject(GD.ClassImage, NIL, w, h, NAME_pixmap)
    gray = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, valInt(w), valInt(h))
    orig = ws_pointer(cairo_surface_t, image.ws_ref)

    stride = cairo_image_surface_get_stride(orig)
    src = Ptr{UInt8}(cairo_image_surface_get_data(orig))
    dst = Ptr{UInt8}(cairo_image_surface_get_data(gray))

    @pceassert valInt(w) == cairo_image_surface_get_width(orig)
    @pceassert valInt(h) == cairo_image_surface_get_height(orig)

    for y in 0:(valInt(h) - 1), x in 0:(valInt(w) - 1)
        s = src + y * stride + x * 4
        d = dst + y * stride + x * 4

        a = unsafe_load(s, 4)
        if a == 0                                          # Fully transparent, keep transparent
            for i in 1:4
                unsafe_store!(d, 0x00, i)
            end
        else                                               # Convert to grayscale using luminosity method
            r, g, b = unsafe_load(s, 3), unsafe_load(s, 2), unsafe_load(s, 1)     # BGRA
            G = unsafe_trunc(UInt8, 0.3 * r + 0.59 * g + 0.11 * b)

            for i in 1:3                                   # B = G = R
                unsafe_store!(d, G, i)
            end
            unsafe_store!(d, a, 4)
        end
    end

    cairo_surface_mark_dirty(gray)
    img_gray.ws_ref = WsPointer{cairo_surface_t}(gray)

    return img_gray
end

# PORT: sdlimage.c ws_has_alpha_image
@pce function ws_has_alpha_image(image::Image)::status
    if image.ws_ref === nothing && !XopenImage(image, CurrentDisplay(NIL))
        return FAIL
    end

    surf = ws_pointer(cairo_surface_t, image.ws_ref)
    cairo_image_surface_get_format(surf) != CAIRO_FORMAT_ARGB32 && return FAIL

    w = cairo_image_surface_get_width(surf)
    h = cairo_image_surface_get_height(surf)
    stride = cairo_image_surface_get_stride(surf)
    data = Ptr{UInt8}(cairo_image_surface_get_data(surf))

    for y in 0:(h - 1)
        row = data + y * stride
        for x in 0:(w - 1)
            unsafe_load(row + x * 4 + 3) != 255 && return SUCCEED
        end
    end

    return FAIL
end
