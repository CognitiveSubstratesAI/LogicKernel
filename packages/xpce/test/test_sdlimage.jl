# ORIGINAL: test of packages/xpce/src/sdl/sdlimage.jl. The surfaces of SDL are made by fake_surfaces.jl, those of Cairo are real; the
# functions of SDL_image note their call. Expected values are worked out from the C, whose lines are named.
include("fake_surfaces.jl")

const IO_ = Ptr{X.SDL_IOStream}(UInt(0x100))
const LOADED = Ref(NO_SURFACE)         # what IMG_Load_IO() answers
const MEMORY = Ref(UInt8[])            # what SDL_IOFromConstMem() was given
const TYPE = Ref("")                   # the format of the data in an animated file
const ANIMATED = SurfaceP[]            # the frames of the decoder
const DECODER = Ref(Ptr{X.IMG_AnimationDecoder}(UInt(0x200)))
const DECODER_PROPERTIES = new_properties()
const OLD_ANIMATION = Ref(Ptr{X.IMG_Animation}(C_NULL))    # what IMG_LoadAnimation_IO() answers
@eval X begin
    SDL_IOFromConstMem(mem, size) =
        ($MEMORY[]=copy(unsafe_wrap(Array, Ptr{UInt8}(mem), Int(size))); $IO_)
    SDL_IOFromDynamicMem() = $IO_
    SDL_IOFromFile(file, mode) = $note($IO_, :open, file, mode)
    SDL_CloseIO(io) = $note(true, :close)
    SDL_SeekIO(io, offset, whence) = Int64(offset)
    SDL_malloc(n) = Ptr{Cvoid}(Libc.malloc(n))
    SDL_free(p) = Libc.free(p)
    IMG_Load_IO(io, closeio) = $LOADED[]
    IMG_SaveTyped_IO(s, io, closeio, type) = $note(true, :typed, type)
    IMG_SaveJPG(s, file, quality) = $note(true, :jpeg, file, quality)
    IMG_SaveWEBP(s, file, quality) = $note(true, :webp, file, quality)
    IMG_SaveAVIF(s, file, quality) = $note(true, :avif, file, quality)
    IMG_SaveJPG_IO(s, io, closeio, quality) = $note(true, :jpeg_io, closeio, quality)
    IMG_SaveAVIF_IO(s, io, closeio, quality) = $note(true, :avif_io, closeio, quality)
    SDL_SaveBMP_IO(s, io, closeio) = $note(true, :bmp_io, closeio)
    SDL_SetError(text) = $note(false, :error, text)
    IMG_LoadAnimation_IO(io, closeio) = $OLD_ANIMATION[]
    IMG_FreeAnimation(anim) = $note(nothing, :animation_freed)
    IMG_isPNG(io) = $TYPE[] == "png"
    IMG_isGIF(io) = $TYPE[] == "gif"
    IMG_isWEBP(io) = $TYPE[] == "webp"
    IMG_isAVIF(io) = $TYPE[] == "avif"
    IMG_isANI(io) = $TYPE[] == "ani"
    IMG_CreateAnimationDecoder_IO(io, closeio, type) = $note($DECODER[], :decoder, type)
    IMG_GetAnimationDecoderProperties(dec) = $DECODER_PROPERTIES
    function IMG_GetAnimationDecoderFrame(dec, frame, ms)
        isempty($ANIMATED) && return false
        frame[] = popfirst!($ANIMATED)
        ms[] = 40
        return true
    end
    IMG_GetAnimationDecoderStatus(dec) = Cint(3)           # complete
    IMG_CloseAnimationDecoder(dec) = $note(true, :decoder_closed)
end

@testset "the lines of XPM data (sdlimage.c:859-955)" begin
    @test X.xpm_colour_text(" \tc None", 2) == "None"
    @test X.xpm_colour_text(".c #010203 m black", 2) == "#010203"
    @test X.xpm_colour_text(". m black", 2) == ""
    @test X.xpm_hex_colour("#102030") == (0x10, 0x20, 0x30)
    @test X.xpm_hex_colour("#1") == (1, 0, 0)
    pixels(p, n) = (v=[unsafe_load(p, i) for i in 1:n]; Libc.free(p); v)
    one = ["2 2 3 1", "  c None", ". c #102030", "x c red", " .", "x."]
    @test pixels(X.parse_xpm_1_data(2, 2, 3, one), 4) ==
        [0x00000000, 0xff102030, 0xffff0000, 0xff102030]
    two = ["2 1 3 2", "   c None", "ab c #102030", "ba c red", "abba"]
    @test pixels(X.parse_xpm_2_data(2, 1, 3, two), 2) == [0xff102030, 0xffff0000]
end

@testset "the Huffman tables of a camera (sdlimage.c:538-666)" begin
    @test length(X.std_dht) == 420 && X.std_dht[1:4] == [0xff, 0xc4, 0x01, 0xa2]    # 0x1a2: the length without the marker
    @test X.std_dht[end] == 0xfa
    has(bytes) = GC.@preserve bytes X.jpeg_has_dht(pointer(bytes), length(bytes))
    start = [0xff, 0xd8, 0xff, 0xe0, 0x00, 0x04, 0x00, 0x00]
    @test has([start; 0xff; 0xc4; 0x00; 0x02])
    @test !has([start; 0xff; 0xda; 0x00; 0x02; 0xff; 0xc4; 0x00; 0x02])
    @test !has([start; 0xff; 0xc4; 0x00])                  # the length does not fit
    decode(bytes) = GC.@preserve bytes X.ws_decode_mjpg(pointer(bytes), length(bytes))
    bytes = [start; 0xff; 0xda; 0x00; 0x02]
    @test decode(bytes) == C_NULL
    @test MEMORY[] == [bytes[1:2]; X.std_dht; bytes[3:end]]
    bytes = [start; 0xff; 0xc4; 0x00; 0x02]
    decode(bytes)
    @test MEMORY[] == bytes
end

@testset "the format of a file (sdlimage.c:1008-1106)" begin
    from(f) = X.save_format_from_file(f)
    @test from("a.JPG") == from("a.b.jfif") == "jpeg"
    @test from("a.webp") == "webp" && from("x/a.cur") == "cur"
    @test from("a.apng") == from("a.tiff") == from("a.jp") == from("gif") == from("a.") ==
        "png"
    @test from("a.gif/b") == "png"
    seen()
    @test X.save_surface(NO_SURFACE, "f", "jpeg", 70)
    @test X.save_surface(NO_SURFACE, "f", "webp", 70)
    @test X.save_surface(NO_SURFACE, "f", "avif", 70)
    @test X.save_surface(NO_SURFACE, "f", "gif", 70)
    @test seen() == [
        (:jpeg, "f", 70),
        (:webp, "f", 70.0f0),
        (:avif, "f", 70),
        (:open, "f", "wb"),
        (:typed, "gif")
    ]
    formats = X.ws_image_save_formats()
    @test X.valInt(formats.size) == 9 && X.EQ(formats.head.value, name("png")) &&
        X.EQ(formats.tail.value, name("cur"))
end

@testset "saving with SDL_image 3.2 (sdlimage.c:1043-1085)" begin
    seen()
    save(format) = X.IMG_SaveTyped_IO_sdlimage(NO_SURFACE, IO_, true, format)
    @test with_versions(() -> save("jpeg") && save("avif") && save("bmp"), 3002010, 3002004)
    @test seen() == [(:jpeg_io, true, 90), (:avif_io, true, 90), (:bmp_io, true)]
    @test !with_versions(() -> save("gif"), 3002010, 3002004)      # closeio: the stream is closed all the same
    @test seen() == [(:close,), (:error, "Saving gif images requires SDL_image 3.4")]
    @test !with_versions(
        () -> X.save_surface(NO_SURFACE, "f", "webp", 70), 3002010, 3002004
    )
    @test seen() == [
        (:open, "f", "wb"), (:close,), (:error, "Saving webp images requires SDL_image 3.4")
    ]
    @test save("gif") && seen() == [(:typed, "gif")]
    formats = with_versions(X.ws_animation_save_formats, 3002010, 3002004)
    @test X.valInt(formats.size) == 0
end

@testset "ARGB8888 with SDL 3.2 (sdlimage.c:654-681)" begin
    @test X.SDL_DEFINE_COLORSPACE(1, 2, 1, 13, 0, 0) == X.SDL_COLORSPACE_SRGB
    @test X.SDL_COLORSPACEPRIMARIES(X.SDL_COLORSPACE_BT601_LIMITED) == 6       # SDL_COLOR_PRIMARIES_BT601
    yuv, rgb = sdl_surface(1, 1; format=X.SDL_PIXELFORMAT_YUY2), sdl_surface(1, 1)
    seen()
    free_surface(with_versions(() -> X.convert_to_argb(yuv), 3002010, 3002004))
    # the primaries of fake_surfaces.jl's colour space 77 are 0: RGB, full range, sRGB's transfer function
    @test seen() == [(:convert, 0x120001a0), (:colorspace, Int(X.SDL_COLORSPACE_SRGB))]
    free_surface(with_versions(() -> X.convert_to_argb(rgb), 3002010, 3002004))
    free_surface(X.convert_to_argb(yuv))
    @test isempty(seen())
    foreach(free_surface, (yuv, rgb))
end

HAVE_CAIRO || @testset "SKIPPED, no Cairo: images from and to SDL" begin
    @test_skip HAVE_CAIRO                  # a row of the summary, so the run shows what was left out
end
if HAVE_CAIRO
    @testset "from SDL to an image and back (sdlimage.c:131-262, 963-1006)" begin
        fresh() = (
            i=X.Image(new(:ClassImage, X.NIL, int(1), int(1), X.NAME_pixmap));
            X.ws_destroy_image(i);
            i
        )
        image = fresh()
        s = sdl_surface(2, 2, [0x80ff8000, 0xff102030, 0x00ffffff, 0xffffffff])
        X.SDL_SetNumberProperty(
            X.SDL_GetSurfaceProperties(s), X.SDL_PROP_SURFACE_HOTSPOT_X_NUMBER, 3
        )
        X.SDL_SetNumberProperty(
            X.SDL_GetSurfaceProperties(s), X.SDL_PROP_SURFACE_HOTSPOT_Y_NUMBER, 4
        )
        @test X.sdl_surface_to_image(image, s) && isempty(IDS)     # both surfaces are gone
        @test image_pixels(image) == [0x80804000, 0xff102030, 0, 0xffffffff]
        @test image.kind == X.NAME_pixmap && X.valInt(image.size.w) == 2 &&
            X.valInt(image.size.h) == 2
        @test X.valInt(image.hot_spot.x) == 3 && X.valInt(image.hot_spot.y) == 4

        back = X.pceImage2SDL_Surface(image)
        @test sdl_pixels(back) == [0x80ff8000, 0xff102030, 0, 0xffffffff]
        @test PROPERTIES[IDS[back]][X.SDL_PROP_SURFACE_HOTSPOT_Y_NUMBER] == 4
        free_surface(back)

        image = fresh()
        @test X.sdl_surface_to_image(image, sdl_surface(2, 1, [0xff000000, 0x00ffffff]))
        @test image.kind == X.NAME_bitmap && X.isNil(image.hot_spot)

        CONVERTS[] = false
        @test !X.sdl_surface_to_image(image, sdl_surface(1, 1)) && isempty(IDS)
        CONVERTS[] = true

        LOADED[] = NO_SURFACE
        @test !X.ws_image_from_data(image, [0x01], 1) && image.ws_ref !== nothing    # the old pixels stay
        LOADED[] = sdl_surface(1, 1, [0xff0000ff])
        @test X.ws_image_from_data(image, [0x01, 0x02], 2) && MEMORY[] == [0x01, 0x02]
        @test image_pixels(image) == [0xff0000ff]
    end

    @testset "new pixels for an image (sdlimage.c:700-764)" begin
        image = an_image(1, 2, [0xff000000, 0xff000000])
        old = image.ws_ref.ptr
        s = sdl_surface(1, 2, [0xffff0000, 0xff00ff00])
        @test X.ws_set_image_pixels(image, s)
        @test image.ws_ref.ptr == old && image_pixels(image) == [0xffff0000, 0xff00ff00]
        wide = sdl_surface(3, 1, [0xffff0000, 0xff00ff00, 0xff0000ff])
        @test X.ws_set_image_pixels(image, wide)
        @test image_pixels(image) == [0xffff0000, 0xff00ff00, 0xff0000ff]
        @test Set(keys(IDS)) == Set([s, wide])             # only the converted copies are destroyed
        LOADED[] = NO_SURFACE
        jpeg = sdl_surface(4, 1; format=X.SDL_PIXELFORMAT_MJPG)
        @test !X.ws_set_image_pixels(image, jpeg)          # its pitch, 24 bytes, is the length of the data
        @test length(MEMORY[]) == 24 + 420
        foreach(free_surface, (s, wide, jpeg))
    end

    @testset "XPM, open and close (sdlimage.c:918-955, 1143-1180)" begin
        image = X.Image(new(:ClassImage, X.NIL, int(2), int(1), X.NAME_pixmap))
        X.ws_destroy_image(image)
        d = X.DisplayObj(X.NIL)
        @test !X.ws_create_image_from_xpm_data(
            image, ["2 1 1 3", "abc c red", "abcabc"], d
        ) && image.ws_ref === nothing
        @test X.ws_create_image_from_xpm_data(
            image, ["2 1 2 1", ". c red", "- c None", ".-"], d
        )
        @test image_pixels(image) == [0xffff0000, 0]
        kept = image.ws_ref
        @test X.ws_open_image(image) && image.ws_ref === kept      # it is open
        X.ws_close_image(image)
        @test image.ws_ref === nothing
        X.ws_close_image(image)                            # nothing to do
    end

    @testset "changed copies (sdlimage.c:1190-1364)" begin
        red, blue = 0xffff0000, 0xff0000ff
        image = an_image(8, 8, [x < 4 ? red : blue for y in 0:7 for x in 0:7])
        at(i, w, x, y) = image_pixels(i)[y * w + x + 1]
        turned = X.ws_rotate_image(image, 90)              # clockwise: the left side comes to the top
        @test (X.valInt(turned.size.w), X.valInt(turned.size.h)) == (8, 8)
        @test at(turned, 8, 4, 1) == red && at(turned, 8, 4, 6) == blue
        @test X.valInt(X.ws_rotate_image(image, 45).size.w) == 12          # 16 * 0.7071 = 11.3
        big = X.ws_scale_image(image, 16, 4)
        @test (X.valInt(big.size.w), X.valInt(big.size.h)) == (16, 4)
        @test at(big, 16, 3, 2) == red && at(big, 16, 12, 2) == blue

        half = X.ws_scale_image(
            an_image(8, 8, [y < 4 ? red : blue for y in 0:7 for x in 0:7]), 8, 4
        )
        @test at(half, 8, 4, 0) == red && at(half, 8, 4, 3) == blue

        other = an_image(1, 1, [red])
        small = an_image(2, 1, [0x80800000, 0])
        @test X.ws_copy_image(other, small) && image_pixels(other) == [0x80800000, 0] &&
            X.valInt(other.size.w) == 2

        grey = X.ws_grayscale_image(an_image(3, 1, [0xff102030, 0x80804020, 0x00000000]))
        # 0.3 * 16 + 0.59 * 32 + 0.11 * 48 = 28.96; 0.3 * 128 + 0.59 * 64 + 0.11 * 32 = 79.68
        @test image_pixels(grey) == [0xff1c1c1c, 0x804f4f4f, 0]

        @test X.ws_has_alpha_image(small) && !X.ws_has_alpha_image(image)
        @test X.ws_has_alpha_image(an_image(2, 1, [red, 0xfe000000]))
    end

    @testset "animations (sdlimage.c:290-438)" begin
        a = placed(X.Animation, X.GD.ClassObject)
        a.frames, a.delays = new(:ClassVector), new(:ClassVector)
        a.loop_count = int(0)
        a.title = a.author = a.description = a.copyright = X.NIL
        p = PROPERTIES[DECODER_PROPERTIES]
        p[X.IMG_PROP_METADATA_LOOP_COUNT_NUMBER] = 5
        p[X.IMG_PROP_METADATA_AUTHOR_STRING] = "me"
        p[X.IMG_PROP_METADATA_TITLE_STRING] = ""
        for type in ("png", "gif", "webp", "avif", "ani")
            TYPE[] = type
            @test X.animation_type(IO_) == type
        end
        seen()
        append!(
            ANIMATED, [sdl_surface(1, 1, [0xffff0000]), sdl_surface(1, 1, [0xff0000ff])]
        )
        @test X.load_animation_frames(a, IO_)
        @test seen() == [(:decoder, "ani"), (:decoder_closed,)]
        @test X.valInt(a.frames.size) == 2 &&
            X.valInt(X.getElementVector(a.delays, int(2))) == 40
        @test image_pixels(X.getElementVector(a.frames, int(2))) == [0xff0000ff]
        @test X.valInt(a.loop_count) == 5 && X.isNil(a.title) &&
            X.strName(X.CtoName("me")) == X.charArrayToUTF8(a.author)

        props = new_properties()
        X.set_animation_metadata(a, props)
        @test PROPERTIES[props] == Dict{String, Any}(
            X.IMG_PROP_METADATA_LOOP_COUNT_NUMBER => 5,
            X.IMG_PROP_METADATA_AUTHOR_STRING => "me"
        )

        TYPE[] = ""                                        # not animated: one frame
        @test X.animation_type(IO_) === nothing
        LOADED[] = sdl_surface(1, 1, [0xff00ff00])
        @test X.load_animation_frames(a, IO_) && isempty(seen())
        @test X.valInt(a.frames.size) == 3 &&
            X.valInt(X.getElementVector(a.delays, int(3))) == 0
        LOADED[] = NO_SURFACE
        @test !X.load_animation_frames(a, IO_)

        # SDL_image 3.2 (sdlimage.c:412-430)
        old() = with_versions(() -> X.load_animation_frames(a, IO_), 3002010, 3002004)
        @test !old() && isempty(seen())
        frames = [sdl_surface(1, 1, [0xffff0000]), sdl_surface(1, 1, [0xff0000ff])]
        delays = Cint[20, 30]
        GC.@preserve frames delays begin
            anim = Ref(X.IMG_Animation(1, 1, 2, pointer(frames), pointer(delays)))
            GC.@preserve anim begin
                OLD_ANIMATION[] = Base.unsafe_convert(Ptr{X.IMG_Animation}, anim)
                @test old() && seen() == [(:animation_freed,)]
            end
        end
        @test frames == [NO_SURFACE, NO_SURFACE]           # each now belongs to its image
        @test X.valInt(a.frames.size) == 5 &&
            X.valInt(X.getElementVector(a.delays, int(5))) == 30
        @test image_pixels(X.getElementVector(a.frames, int(4))) == [0xffff0000]
    end
end
