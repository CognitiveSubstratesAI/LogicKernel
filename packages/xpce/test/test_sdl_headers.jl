# ORIGINAL: sdl/headers.jl: packed colours (sdlcolour.h), font families (sdlfont.h), the layout of the C structs. Expected values are
# worked out from the C, whose line is named; sizes and offsets were printed by a C program compiled with the headers of SDL 3.4,
# Cairo 1.18 and Pango (evidence/S13X27/gen_bindings.py).
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))

const X = XPCE

@testset "packed colours (sdlcolour.h:41-49)" begin
    c = X.RGBA(0x12, 0x34, 0x56, 0xff)
    @test c === 0xff123456
    @test (X.ColorAValue(c), X.ColorRValue(c)) == (0xff, 0x12)
    @test (X.ColorGValue(c), X.ColorBValue(c)) == (0x34, 0x56)
    @test X.ColorRValue(0xff123456 % Int) === 0x12 % Int
    @test X.RGBA(256, 0, 0, 0) === 0x01000000            # C shifts without a mask
end

@testset "alpha (sdlcolour.h:55-80)" begin
    @test X.premultiply_pixel(0xff123456) === 0xff123456
    @test X.premultiply_pixel(0x80ff8001) === 0x80804001  # (255, 128, 1) * 128, + 127, / 255
    @test X.unpremultiply_pixel(0x80804001) === 0x80ff8002
    @test X.unpremultiply_pixel(0x00123456) === 0x00123456
    @test X.unpremultiply_pixel(0x10ff0000) === 0x10ff0000 # above 255: 255
end

@testset "font families (sdlfont.h:105-141)" begin
    @test all(
        endswith.(
            (X.MONO_FAMILY, X.SANS_FAMILY, X.SERIF_FAMILY), ("monospace", "sans", "serif")
        )
    )
end

@testset "sizes of the C structs" begin
    for (name, size) in (
        (:SDL_MouseWheelEvent, 56), (:SDL_PenProximityEvent, 32), (:SDL_PenMotionEvent, 40),
        (:SDL_PenTouchEvent, 48),
        (:SDL_PenButtonEvent, 48), (:SDL_PenAxisEvent, 48),
        (:GError, 16), (:GSList, 16), (:GString, 24), (:PangoAnalysis, 48),
        (:PangoAttrClass, 32), (:PangoAttrColor, 24),
        (:PangoAttrInt, 24), (:PangoAttribute, 16), (:PangoColor, 6),
        (:PangoGlyphGeometry, 12), (:PangoGlyphInfo, 20),
        (:PangoGlyphString, 32), (:PangoGlyphVisAttr, 4), (:PangoRectangle, 16),
        (:SDL_AtomicInt, 4),
        (:SDL_AudioSpec, 12), (:SDL_CameraSpec, 24), (:SDL_Color, 4),
        (:SDL_CursorFrameInfo, 16), (:SDL_DropEvent, 48),
        (:SDL_Event, 128), (:SDL_FColor, 16), (:SDL_FPoint, 8), (:SDL_FRect, 16),
        (:SDL_IOStreamInterface, 56),
        (:SDL_InitState, 24), (:SDL_KeyboardEvent, 40), (:SDL_Locale, 16),
        (:SDL_MessageBoxButtonData, 16),
        (:SDL_MessageBoxColor, 3), (:SDL_MessageBoxColorScheme, 15),
        (:SDL_MessageBoxData, 56),
        (:SDL_MouseButtonEvent, 40), (:SDL_MouseMotionEvent, 48), (:SDL_Palette, 24),
        (:SDL_PinchFingerEvent, 24),
        (:SDL_PixelFormatDetails, 32), (:SDL_Point, 8), (:SDL_Rect, 16), (:SDL_Surface, 48),
        (:SDL_TextInputEvent, 32),
        (:SDL_Texture, 16), (:SDL_TouchFingerEvent, 56), (:SDL_Vertex, 32),
        (:SDL_VirtualJoystickDesc, 136),
        (:SDL_VirtualJoystickSensorDesc, 8), (:SDL_VirtualJoystickTouchpadDesc, 8),
        (:SDL_WindowEvent, 32),
        (:cairo_matrix_t, 48), (:cairo_path_data_t, 16), (:cairo_path_t, 24),
        (:cairo_rectangle_t, 32)
    )
        @test (name, sizeof(getfield(X, name))) == (name, size)
    end
end

@testset "offsets in the C structs" begin
    for (name, field, offset) in (
        (:SDL_MouseWheelEvent, :integer_y, 48), (:SDL_PenProximityEvent, :pen_state, 24),
        (:SDL_PenMotionEvent, :y, 32),
        (:SDL_PenTouchEvent, :down, 37), (:SDL_PenButtonEvent, :button, 36),
        (:SDL_PenAxisEvent, :value, 40),
        (:PangoAnalysis, :extra_attrs, 40), (:PangoAnalysis, :flags, 26),
        (:PangoAnalysis, :font, 16),
        (:PangoAnalysis, :gravity, 25), (:PangoAnalysis, :lang_engine, 8),
        (:PangoAnalysis, :language, 32),
        (:PangoAnalysis, :level, 24), (:PangoAnalysis, :script, 27),
        (:PangoAttrColor, :color, 16),
        (:PangoAttrInt, :value, 16), (:PangoAttribute, :end_index, 12),
        (:PangoAttribute, :start_index, 8),
        (:PangoGlyphInfo, :attr, 16), (:PangoGlyphInfo, :geometry, 4),
        (:PangoGlyphString, :glyphs, 8),
        (:PangoGlyphString, :log_clusters, 16), (:PangoGlyphString, :space, 24),
        (:SDL_KeyboardEvent, :down, 36),
        (:SDL_KeyboardEvent, :key, 28), (:SDL_KeyboardEvent, :mod, 32),
        (:SDL_KeyboardEvent, :raw, 34),
        (:SDL_KeyboardEvent, :repeat, 37), (:SDL_KeyboardEvent, :reserved, 4),
        (:SDL_KeyboardEvent, :scancode, 24),
        (:SDL_KeyboardEvent, :timestamp, 8), (:SDL_KeyboardEvent, :which, 20),
        (:SDL_KeyboardEvent, :windowID, 16),
        (:SDL_MessageBoxData, :buttons, 40), (:SDL_MessageBoxData, :colorScheme, 48),
        (:SDL_MessageBoxData, :message, 24), (:SDL_MessageBoxData, :numbuttons, 32),
        (:SDL_MessageBoxData, :title, 16),
        (:SDL_MessageBoxData, :window, 8), (:SDL_MouseButtonEvent, :button, 24),
        (:SDL_MouseButtonEvent, :clicks, 26),
        (:SDL_MouseButtonEvent, :down, 25), (:SDL_MouseButtonEvent, :padding, 27),
        (:SDL_MouseButtonEvent, :reserved, 4),
        (:SDL_MouseButtonEvent, :timestamp, 8), (:SDL_MouseButtonEvent, :which, 20),
        (:SDL_MouseButtonEvent, :windowID, 16), (:SDL_MouseButtonEvent, :x, 28),
        (:SDL_MouseButtonEvent, :y, 32),
        (:SDL_MouseMotionEvent, :reserved, 4), (:SDL_MouseMotionEvent, :state, 24),
        (:SDL_MouseMotionEvent, :timestamp, 8), (:SDL_MouseMotionEvent, :which, 20),
        (:SDL_MouseMotionEvent, :windowID, 16), (:SDL_MouseMotionEvent, :x, 28),
        (:SDL_MouseMotionEvent, :xrel, 36),
        (:SDL_MouseMotionEvent, :y, 32), (:SDL_MouseMotionEvent, :yrel, 40),
        (:SDL_PixelFormatDetails, :Abits, 27),
        (:SDL_PixelFormatDetails, :Amask, 20), (:SDL_PixelFormatDetails, :Ashift, 31),
        (:SDL_PixelFormatDetails, :Bbits, 26), (:SDL_PixelFormatDetails, :Bmask, 16),
        (:SDL_PixelFormatDetails, :Bshift, 30), (:SDL_PixelFormatDetails, :Gbits, 25),
        (:SDL_PixelFormatDetails, :Gmask, 12), (:SDL_PixelFormatDetails, :Gshift, 29),
        (:SDL_PixelFormatDetails, :Rbits, 24), (:SDL_PixelFormatDetails, :Rmask, 8),
        (:SDL_PixelFormatDetails, :Rshift, 28),
        (:SDL_PixelFormatDetails, :bits_per_pixel, 4),
        (:SDL_PixelFormatDetails, :bytes_per_pixel, 5),
        (:SDL_PixelFormatDetails, :padding, 6),
        (:SDL_Surface, :format, 4), (:SDL_Surface, :h, 12), (:SDL_Surface, :pitch, 16),
        (:SDL_Surface, :pixels, 24),
        (:SDL_Surface, :refcount, 32), (:SDL_Surface, :reserved, 40), (:SDL_Surface, :w, 8),
        (:SDL_Vertex, :color, 8),
        (:SDL_Vertex, :tex_coord, 24), (:SDL_WindowEvent, :data1, 20),
        (:SDL_WindowEvent, :data2, 24),
        (:SDL_WindowEvent, :reserved, 4), (:SDL_WindowEvent, :timestamp, 8),
        (:SDL_WindowEvent, :windowID, 16),
        (:cairo_matrix_t, :x0, 32), (:cairo_matrix_t, :xy, 16), (:cairo_matrix_t, :y0, 40),
        (:cairo_matrix_t, :yx, 8),
        (:cairo_matrix_t, :yy, 24), (:cairo_path_t, :data, 8),
        (:cairo_path_t, :num_data, 16)
    )
        T = getfield(X, name)
        @test (name, field, Int(fieldoffset(T, Base.fieldindex(T, field)))) ==
            (name, field, offset)
    end
end

@testset "events and watches (sdluserevent.h:47-59, sdlinput.h)" begin
    ev = X.SDL_Event((UInt64(X.MY_EVENT_TIMER), ntuple(_ -> UInt64(0), 15)...))
    @test X.event_type(ev) == X.SDL_EVENT_USER + 2
    @test X.event_as(X.SDL_WindowEvent, ev).type == X.MY_EVENT_TIMER
    @test X.MY_EVENT_HIGHEST == 0x8000 + 11
    @test (X.FD_READY_DISPATCH, X.FD_ASYNC_WRITE) == (1, 6)
    @test (X.WATCH_FREE, X.WATCH_REMOVE, X.CON_DRAIN_NONE) == (0, 5, 2)
end

@testset "colours of SDL (sdlcolour.h:97-105), dimensions of Pango (sdlfont.h:42)" begin
    @test X.rgba2SDL_Color(0x80123456) === X.SDL_Color(0x12, 0x34, 0x56, 0x80)
    @test X.P2D(1536) === 1.5
    @test X.ws_pointer(X.cairo_surface_t, nothing) == C_NULL
    @test X.ws_pointer(X.cairo_surface_t, X.WsPointer(Ptr{X.cairo_surface_t}(16))) ==
        Ptr{Cvoid}(16)
end

@testset "the libraries are opened by the first call" begin
    @test unsafe_string(X.cairo_status_to_string(X.CAIRO_STATUS_SUCCESS)) ==
        "no error has occurred"
    desc = X.pango_font_description_new()
    X.pango_font_description_set_size(desc, 12 * X.PANGO_SCALE)
    @test X.pango_font_description_get_size(desc) == 12 * 1024
    X.pango_font_description_free(desc)
end

@testset "SDL_keycode.h, printed by a C program" begin
    @test (X.SDLK_F13, X.SDLK_KP_ENTER, X.SDLK_SCANCODE_MASK) ==
        (0x40000068, 0x40000058, 0x40000000)
end
