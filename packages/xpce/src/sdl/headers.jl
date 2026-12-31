# ORIGINAL: the headers of src/sdl
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdl.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlcolour.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlcursor.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdldisplay.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdldraw.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlevent.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlfont.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlframe.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlinput.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlmenubar.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlnsmenu.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdltexture.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdluserevent.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlvideo.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/sdlwindow.h @ 5d3ebfc0075c
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/sdl/video_backend.h @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── the C libraries ─────────────────────────────────────────────────────────────────────────────────────

# Julia opens a library named in a `@ccall` when the first call of it runs, so xpce loads without a window system. The names for
# Windows and macOS are those the libraries' own build files give (written, not verified on the systems themselves): SDL
# CMakeLists.txt:3916, 3961, 3981 of release-3.4.0; cairo meson.build:24 and src/meson.build:243-250 of 1.18.0; Pango
# pango/meson.build:117-121, 531-535 of 1.54.0; GLib glib/meson.build:410-414 and gobject/meson.build:143-147 of 2.80.0; the last
# three by the rule of meson (mesonbuild/build.py:2284-2311 of 1.4.0), on Windows as built with MinGW.
const libSDL3 = if Sys.iswindows()
    "SDL3.dll"
elseif Sys.isapple()
    "libSDL3.0.dylib"
else
    "libSDL3.so.0"
end
const libcairo = if Sys.iswindows()
    "libcairo-2.dll"
elseif Sys.isapple()
    "libcairo.2.dylib"
else
    "libcairo.so.2"
end
const libpango = if Sys.iswindows()
    "libpango-1.0-0.dll"
elseif Sys.isapple()
    "libpango-1.0.0.dylib"
else
    "libpango-1.0.so.0"
end
const libpangocairo =
    if Sys.iswindows()
        "libpangocairo-1.0-0.dll"
    elseif Sys.isapple()
        "libpangocairo-1.0.0.dylib"
    else
        "libpangocairo-1.0.so.0"
    end
const libgobject = if Sys.iswindows()
    "libgobject-2.0-0.dll"
elseif Sys.isapple()
    "libgobject-2.0.0.dylib"
else
    "libgobject-2.0.so.0"
end
const libglib = if Sys.iswindows()
    "libglib-2.0-0.dll"
elseif Sys.isapple()
    "libglib-2.0.0.dylib"
else
    "libglib-2.0.so.0"
end

# What follows is written by a script (evidence/S13X27/gen_bindings.py) from the headers of SDL 3.4, Cairo 1.18, Pango 1.5x and
# GLib 2: every type, constant and function of theirs that src/sdl names, under the header that declares it. Structs have C's
# layout; an enumeration is its C integer. A C string is taken as a `String`; a result `Cstring` is read with `unsafe_string`.

# pango/pango-glyph.h
"C's two bit fields: bit 0 is_cluster_start, bit 1 is_color."
struct PangoGlyphVisAttr
    bits::Cuint
end
# cairo/cairo.h
"C's union: a header (type and length, two C ints in `x`) or a point."
struct cairo_path_data_t
    x::Cdouble
    y::Cdouble
end
@inline path_data_type(d::cairo_path_data_t) =
    (reinterpret(UInt64, d.x) & 0xffffffff) % Cint
@inline path_data_length(d::cairo_path_data_t) = (reinterpret(UInt64, d.x) >> 32) % Cint

# ── the types ──

# glib/gerror.h
struct GError
    domain::Cuint
    code::Cint
    message::Cstring
end

# glib/gslist.h
struct GSList
    data::Ptr{Cvoid}
    next::Ptr{GSList}
end

# glib/gstring.h
struct GString
    str::Cstring
    len::Culong
    allocated_len::Culong
end

# pango/pango-layout.h
const PangoAlignment = Cint

# pango/pango-engine.h
struct PangoEngineShape end
struct PangoEngineLang end

# pango/pango-font.h
struct PangoFont end

# pango/pango-types.h
struct PangoLanguage end

# pango/pango-item.h
struct PangoAnalysis
    shape_engine::Ptr{PangoEngineShape}
    lang_engine::Ptr{PangoEngineLang}
    font::Ptr{PangoFont}
    level::UInt8
    gravity::UInt8
    flags::UInt8
    script::UInt8
    language::Ptr{PangoLanguage}
    extra_attrs::Ptr{GSList}
end

# pango/pango-attributes.h
const PangoAttrType = Cint
struct PangoAttrClass
    type::PangoAttrType
    copy::Ptr{Cvoid}
    destroy::Ptr{Cvoid}
    equal::Ptr{Cvoid}
end
struct PangoAttribute
    klass::Ptr{PangoAttrClass}
    start_index::Cuint
    end_index::Cuint
end

# pango/pango-color.h
struct PangoColor
    red::UInt16
    green::UInt16
    blue::UInt16
end

# pango/pango-attributes.h
struct PangoAttrColor
    attr::PangoAttribute
    color::PangoColor
end
struct PangoAttrInt
    attr::PangoAttribute
    value::Cint
end
struct PangoAttrIterator end
struct PangoAttrList end

# pango/pango-types.h
struct PangoContext end

# pango/pango-coverage.h
struct PangoCoverage end
const PangoCoverageLevel = Cint

# pango/pango-layout.h
const PangoEllipsizeMode = Cint

# pango/pango-font.h
struct PangoFontDescription end
struct PangoFontFace end
struct PangoFontFamily end

# pango/pango-fontmap.h
struct PangoFontMap end

# pango/pango-font.h
struct PangoFontMetrics end

# pango/pango-fontset.h
struct PangoFontset end

# pango/pango-glyph.h
struct PangoGlyphGeometry
    width::Cint
    x_offset::Cint
    y_offset::Cint
end
struct PangoGlyphInfo
    glyph::Cuint
    geometry::PangoGlyphGeometry
    attr::PangoGlyphVisAttr
end
struct PangoGlyphString
    num_glyphs::Cint
    glyphs::Ptr{PangoGlyphInfo}
    log_clusters::Ptr{Cint}
    space::Cint
end

# pango/pango-layout.h
struct PangoLayout end

# pango/pango-types.h
struct PangoRectangle
    x::Cint
    y::Cint
    width::Cint
    height::Cint
end

# pango/pango-font.h
const PangoStyle = Cint

# pango/pango-attributes.h
const PangoUnderline = Cint

# pango/pango-font.h
const PangoWeight = Cint

# pango/pango-layout.h
const PangoWrapMode = Cint

# SDL3/SDL_atomic.h
struct SDL_AtomicInt
    value::Cint
end

# SDL3: integer types
const SDL_AudioDeviceID = UInt32

# SDL3/SDL_audio.h
const SDL_AudioFormat = Cint
struct SDL_AudioSpec
    format::SDL_AudioFormat
    channels::Cint
    freq::Cint
end
struct SDL_AudioStream end

# SDL3: integer types
const SDL_BlendMode = UInt32

# SDL3/SDL_camera.h
struct SDL_Camera end

# SDL3: integer types
const SDL_CameraID = UInt32

# SDL3/SDL_camera.h
const SDL_CameraPermissionState = Cint

# SDL3/SDL_pixels.h
const SDL_PixelFormat = Cint
const SDL_Colorspace = Cint

# SDL3/SDL_camera.h
struct SDL_CameraSpec
    format::SDL_PixelFormat
    colorspace::SDL_Colorspace
    width::Cint
    height::Cint
    framerate_numerator::Cint
    framerate_denominator::Cint
end

# SDL3/SDL_pixels.h
struct SDL_Color
    r::UInt8
    g::UInt8
    b::UInt8
    a::UInt8
end

# SDL3/SDL_mutex.h
struct SDL_Condition end

# SDL3/SDL_mouse.h
struct SDL_Cursor end

# SDL3: integer types
const SDL_SurfaceFlags = UInt32

# SDL3/SDL_surface.h
struct SDL_Surface
    flags::SDL_SurfaceFlags
    format::SDL_PixelFormat
    w::Cint
    h::Cint
    pitch::Cint
    pixels::Ptr{Cvoid}
    refcount::Cint
    reserved::Ptr{Cvoid}
end

# SDL3/SDL_mouse.h
struct SDL_CursorFrameInfo
    surface::Ptr{SDL_Surface}
    duration::UInt32
end

# SDL3: integer types
const SDL_DisplayID = UInt32

# SDL3/SDL_events.h
const SDL_EventType = Cint

# SDL3: integer types
const SDL_WindowID = UInt32

# SDL3/SDL_events.h
struct SDL_DropEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    x::Cfloat
    y::Cfloat
    source::Cstring
    data::Cstring
end

# SDL3/SDL_pixels.h
struct SDL_FColor
    r::Cfloat
    g::Cfloat
    b::Cfloat
    a::Cfloat
end

# SDL3/SDL_rect.h
struct SDL_FPoint
    x::Cfloat
    y::Cfloat
end
struct SDL_FRect
    x::Cfloat
    y::Cfloat
    w::Cfloat
    h::Cfloat
end

# SDL3: integer types
const SDL_FingerID = UInt64

# SDL3/SDL_surface.h
const SDL_FlipMode = Cint

# SDL3/SDL_gamepad.h
struct SDL_Gamepad end
const SDL_GamepadAxis = Cint
const SDL_GamepadButton = Cint
const SDL_GamepadType = Cint

# SDL3/SDL_iostream.h
const SDL_IOStatus = Cint
struct SDL_IOStream end
struct SDL_IOStreamInterface
    version::UInt32
    size::Ptr{Cvoid}
    seek::Ptr{Cvoid}
    read::Ptr{Cvoid}
    write::Ptr{Cvoid}
    flush::Ptr{Cvoid}
    close::Ptr{Cvoid}
end
const SDL_IOWhence = Cint

# SDL3: integer types
const SDL_InitFlags = UInt32
const SDL_ThreadID = UInt64

# SDL3/SDL_mutex.h
struct SDL_InitState
    status::SDL_AtomicInt
    thread::SDL_ThreadID
    reserved::Ptr{Cvoid}
end

# SDL3/SDL_joystick.h
struct SDL_Joystick end

# SDL3: integer types
const SDL_JoystickID = UInt32
const SDL_KeyboardID = UInt32

# SDL3/SDL_scancode.h
const SDL_Scancode = Cint

# SDL3: integer types
const SDL_Keycode = UInt32
const SDL_Keymod = UInt16

# SDL3/SDL_events.h
struct SDL_KeyboardEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    which::SDL_KeyboardID
    scancode::SDL_Scancode
    key::SDL_Keycode
    mod::SDL_Keymod
    raw::UInt16
    down::Bool
    repeat::Bool
end

# SDL3/SDL_locale.h
struct SDL_Locale
    language::Cstring
    country::Cstring
end

# SDL3: integer types
const SDL_MessageBoxButtonFlags = UInt32

# SDL3/SDL_messagebox.h
struct SDL_MessageBoxButtonData
    flags::SDL_MessageBoxButtonFlags
    buttonID::Cint
    text::Cstring
end

# SDL3: integer types
const SDL_MessageBoxFlags = UInt32

# SDL3/SDL_video.h
struct SDL_Window end

# SDL3/SDL_messagebox.h
struct SDL_MessageBoxColor
    r::UInt8
    g::UInt8
    b::UInt8
end
struct SDL_MessageBoxColorScheme
    colors::NTuple{5, SDL_MessageBoxColor}
end
struct SDL_MessageBoxData
    flags::SDL_MessageBoxFlags
    window::Ptr{SDL_Window}
    title::Cstring
    message::Cstring
    numbuttons::Cint
    buttons::Ptr{SDL_MessageBoxButtonData}
    colorScheme::Ptr{SDL_MessageBoxColorScheme}
end

# SDL3: integer types
const SDL_MouseID = UInt32

# SDL3/SDL_events.h
struct SDL_MouseButtonEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    which::SDL_MouseID
    button::UInt8
    down::Bool
    clicks::UInt8
    padding::UInt8
    x::Cfloat
    y::Cfloat
end

# SDL3: integer types
const SDL_MouseButtonFlags = UInt32

# SDL3/SDL_events.h
struct SDL_MouseMotionEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    which::SDL_MouseID
    state::SDL_MouseButtonFlags
    x::Cfloat
    y::Cfloat
    xrel::Cfloat
    yrel::Cfloat
end

# SDL3/SDL_mutex.h
struct SDL_Mutex end

# SDL3/SDL_pixels.h
struct SDL_Palette
    ncolors::Cint
    colors::Ptr{SDL_Color}
    version::UInt32
    refcount::Cint
end

# SDL3/SDL_pen.h
const SDL_PenAxis = Cint

# SDL3: integer types
const SDL_PenID = UInt32
const SDL_PenInputFlags = UInt32

# SDL3/SDL_events.h
struct SDL_PinchFingerEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    scale::Cfloat
    windowID::SDL_WindowID
end

# SDL3/SDL_pixels.h
struct SDL_PixelFormatDetails
    format::SDL_PixelFormat
    bits_per_pixel::UInt8
    bytes_per_pixel::UInt8
    padding::NTuple{2, UInt8}
    Rmask::UInt32
    Gmask::UInt32
    Bmask::UInt32
    Amask::UInt32
    Rbits::UInt8
    Gbits::UInt8
    Bbits::UInt8
    Abits::UInt8
    Rshift::UInt8
    Gshift::UInt8
    Bshift::UInt8
    Ashift::UInt8
end

# SDL3/SDL_rect.h
struct SDL_Point
    x::Cint
    y::Cint
end

# SDL3/SDL_power.h
const SDL_PowerState = Cint

# SDL3: integer types
const SDL_PropertiesID = UInt32

# SDL3/SDL_rect.h
struct SDL_Rect
    x::Cint
    y::Cint
    w::Cint
    h::Cint
end

# SDL3/SDL_render.h
struct SDL_Renderer end

# SDL3/SDL_surface.h
const SDL_ScaleMode = Cint

# SDL3/SDL_mouse.h
const SDL_SystemCursor = Cint

# SDL3/SDL_video.h
const SDL_SystemTheme = Cint

# SDL3/SDL_events.h
struct SDL_TextInputEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    text::Cstring
end

# SDL3/SDL_render.h
struct SDL_Texture
    format::SDL_PixelFormat
    w::Cint
    h::Cint
    refcount::Cint
end
const SDL_TextureAccess = Cint
const SDL_TextureAddressMode = Cint

# SDL3/SDL_thread.h
struct SDL_Thread end

# SDL3: integer types
const SDL_TimerID = UInt32
const SDL_TouchID = UInt64

# SDL3/SDL_events.h
struct SDL_TouchFingerEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    touchID::SDL_TouchID
    fingerID::SDL_FingerID
    x::Cfloat
    y::Cfloat
    dx::Cfloat
    dy::Cfloat
    pressure::Cfloat
    windowID::SDL_WindowID
end

# SDL3/SDL_tray.h
struct SDL_Tray end
struct SDL_TrayEntry end

# SDL3: integer types
const SDL_TrayEntryFlags = UInt32

# SDL3/SDL_tray.h
struct SDL_TrayMenu end

# SDL3/SDL_render.h
struct SDL_Vertex
    position::SDL_FPoint
    color::SDL_FColor
    tex_coord::SDL_FPoint
end

# SDL3/SDL_joystick.h
struct SDL_VirtualJoystickTouchpadDesc
    nfingers::UInt16
    padding::NTuple{3, UInt16}
end

# SDL3/SDL_sensor.h
const SDL_SensorType = Cint

# SDL3/SDL_joystick.h
struct SDL_VirtualJoystickSensorDesc
    type::SDL_SensorType
    rate::Cfloat
end
struct SDL_VirtualJoystickDesc
    version::UInt32
    type::UInt16
    padding::UInt16
    vendor_id::UInt16
    product_id::UInt16
    naxes::UInt16
    nbuttons::UInt16
    nballs::UInt16
    nhats::UInt16
    ntouchpads::UInt16
    nsensors::UInt16
    padding2::NTuple{2, UInt16}
    button_mask::UInt32
    axis_mask::UInt32
    name::Cstring
    touchpads::Ptr{SDL_VirtualJoystickTouchpadDesc}
    sensors::Ptr{SDL_VirtualJoystickSensorDesc}
    userdata::Ptr{Cvoid}
    Update::Ptr{Cvoid}
    SetPlayerIndex::Ptr{Cvoid}
    Rumble::Ptr{Cvoid}
    RumbleTriggers::Ptr{Cvoid}
    SetLED::Ptr{Cvoid}
    SendEffect::Ptr{Cvoid}
    SetSensorsEnabled::Ptr{Cvoid}
    Cleanup::Ptr{Cvoid}
end

# SDL3/SDL_events.h
struct SDL_WindowEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    data1::Int32
    data2::Int32
end

# SDL3: integer types
const SDL_WindowFlags = UInt64

# cairo/cairo.h
const cairo_antialias_t = Cint
const cairo_content_t = Cint
const cairo_extend_t = Cint
const cairo_fill_rule_t = Cint
const cairo_filter_t = Cint
const cairo_format_t = Cint
const cairo_line_cap_t = Cint
const cairo_line_join_t = Cint
struct cairo_matrix_t
    xx::Cdouble
    yx::Cdouble
    xy::Cdouble
    yy::Cdouble
    x0::Cdouble
    y0::Cdouble
end
const cairo_operator_t = Cint
const cairo_status_t = Cint
struct cairo_path_t
    status::cairo_status_t
    data::Ptr{cairo_path_data_t}
    num_data::Cint
end
struct cairo_pattern_t end
struct cairo_rectangle_t
    x::Cdouble
    y::Cdouble
    width::Cdouble
    height::Cdouble
end
struct cairo_surface_t end
struct cairo_font_options_t end

# cairo/cairo-svg.h
const cairo_svg_unit_t = Cint

# cairo/cairo.h
struct cairo_t end

# ── the constants ──
const CAIRO_ANTIALIAS_NONE = Cint(1)
const CAIRO_CONTENT_COLOR_ALPHA = Cint(12288)
const CAIRO_EXTEND_NONE = Cint(0)
const CAIRO_EXTEND_PAD = Cint(3)
const CAIRO_EXTEND_REFLECT = Cint(2)
const CAIRO_EXTEND_REPEAT = Cint(1)
const CAIRO_FILL_RULE_EVEN_ODD = Cint(1)
const CAIRO_FILL_RULE_WINDING = Cint(0)
const CAIRO_FILTER_BILINEAR = Cint(4)
const CAIRO_FILTER_NEAREST = Cint(3)
const CAIRO_FORMAT_A8 = Cint(2)
const CAIRO_FORMAT_ARGB32 = Cint(0)
const CAIRO_LINE_CAP_BUTT = Cint(0)
const CAIRO_LINE_CAP_ROUND = Cint(1)
const CAIRO_LINE_CAP_SQUARE = Cint(2)
const CAIRO_LINE_JOIN_BEVEL = Cint(2)
const CAIRO_LINE_JOIN_MITER = Cint(0)
const CAIRO_LINE_JOIN_ROUND = Cint(1)
const CAIRO_OPERATOR_ADD = Cint(12)
const CAIRO_OPERATOR_CLEAR = Cint(0)
const CAIRO_OPERATOR_COLOR_BURN = Cint(20)
const CAIRO_OPERATOR_COLOR_DODGE = Cint(19)
const CAIRO_OPERATOR_DARKEN = Cint(17)
const CAIRO_OPERATOR_DEST_IN = Cint(8)
const CAIRO_OPERATOR_DIFFERENCE = Cint(23)
const CAIRO_OPERATOR_EXCLUSION = Cint(24)
const CAIRO_OPERATOR_HARD_LIGHT = Cint(21)
const CAIRO_OPERATOR_HSL_COLOR = Cint(27)
const CAIRO_OPERATOR_HSL_HUE = Cint(25)
const CAIRO_OPERATOR_HSL_LUMINOSITY = Cint(28)
const CAIRO_OPERATOR_HSL_SATURATION = Cint(26)
const CAIRO_OPERATOR_LIGHTEN = Cint(18)
const CAIRO_OPERATOR_MULTIPLY = Cint(14)
const CAIRO_OPERATOR_OVER = Cint(2)
const CAIRO_OPERATOR_OVERLAY = Cint(16)
const CAIRO_OPERATOR_SCREEN = Cint(15)
const CAIRO_OPERATOR_SOFT_LIGHT = Cint(22)
const CAIRO_OPERATOR_SOURCE = Cint(1)
const CAIRO_PATH_CLOSE_PATH = Cint(3)
const CAIRO_PATH_LINE_TO = Cint(1)
const CAIRO_PATH_MOVE_TO = Cint(0)
const CAIRO_STATUS_NO_MEMORY = Cint(1)
const CAIRO_STATUS_SUCCESS = Cint(0)
const CAIRO_VERSION = Cint(11806)

# cairo/cairo-features.h
const CAIRO_HAS_PDF_SURFACE = Cint(1)
const CAIRO_HAS_SVG_SURFACE = Cint(1)

# cairo/cairo-svg.h
const CAIRO_SVG_UNIT_PX = Cint(3)

# pango/pango-layout.h
const PANGO_ALIGN_CENTER = Cint(1)
const PANGO_ALIGN_LEFT = Cint(0)
const PANGO_ALIGN_RIGHT = Cint(2)
const PANGO_ELLIPSIZE_END = Cint(3)
const PANGO_ELLIPSIZE_MIDDLE = Cint(2)
const PANGO_ELLIPSIZE_NONE = Cint(0)
const PANGO_ELLIPSIZE_START = Cint(1)
const PANGO_WRAP_WORD_CHAR = Cint(2)

# pango/pango-attributes.h
const PANGO_ATTR_BACKGROUND = Cint(10)
const PANGO_ATTR_BACKGROUND_ALPHA = Cint(25)
const PANGO_ATTR_FOREGROUND = Cint(9)
const PANGO_ATTR_FOREGROUND_ALPHA = Cint(24)
const PANGO_ATTR_UNDERLINE = Cint(11)
const PANGO_ATTR_UNDERLINE_COLOR = Cint(18)
const PANGO_UNDERLINE_NONE = Cint(0)
const PANGO_UNDERLINE_SINGLE = Cint(1)

# pango/pango-coverage.h
const PANGO_COVERAGE_NONE = Cint(0)

# pango/pango-types.h
const PANGO_SCALE = Cint(1024)

# pango/pango-font.h
const PANGO_STYLE_ITALIC = Cint(2)
const PANGO_STYLE_NORMAL = Cint(0)
const PANGO_STYLE_OBLIQUE = Cint(1)
const PANGO_WEIGHT_BOLD = Cint(700)
const PANGO_WEIGHT_BOOK = Cint(380)
const PANGO_WEIGHT_HEAVY = Cint(900)
const PANGO_WEIGHT_LIGHT = Cint(300)
const PANGO_WEIGHT_MEDIUM = Cint(500)
const PANGO_WEIGHT_NORMAL = Cint(400)
const PANGO_WEIGHT_SEMILIGHT = Cint(350)
const PANGO_WEIGHT_THIN = Cint(100)
const PANGO_WEIGHT_ULTRABOLD = Cint(800)
const PANGO_WEIGHT_ULTRAHEAVY = Cint(1000)
const PANGO_WEIGHT_ULTRALIGHT = Cint(200)

# SDL3/SDL_audio.h
const SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK = Cuint(4294967295)
const SDL_AUDIO_DEVICE_DEFAULT_RECORDING = Cuint(4294967294)
const SDL_AUDIO_F32 = Cint(33056)
const SDL_AUDIO_S16 = Cint(32784)
const SDL_AUDIO_S32 = Cint(32800)
const SDL_AUDIO_S8 = Cint(32776)
const SDL_AUDIO_U8 = Cint(8)

# SDL3/SDL_blendmode.h
const SDL_BLENDMODE_ADD = Cuint(2)
const SDL_BLENDMODE_ADD_PREMULTIPLIED = Cuint(32)
const SDL_BLENDMODE_BLEND = Cuint(1)
const SDL_BLENDMODE_BLEND_PREMULTIPLIED = Cuint(16)
const SDL_BLENDMODE_MOD = Cuint(4)
const SDL_BLENDMODE_MUL = Cuint(8)
const SDL_BLENDMODE_NONE = Cuint(0)

# SDL3/SDL_mouse.h
const SDL_BUTTON_LEFT = Cint(1)
const SDL_BUTTON_LMASK = Cuint(1)
const SDL_BUTTON_MIDDLE = Cint(2)
const SDL_BUTTON_MMASK = Cuint(2)
const SDL_BUTTON_RIGHT = Cint(3)
const SDL_BUTTON_RMASK = Cuint(4)
const SDL_BUTTON_X1 = Cint(4)
const SDL_BUTTON_X1MASK = Cuint(8)
const SDL_BUTTON_X2 = Cint(5)
const SDL_BUTTON_X2MASK = Cuint(16)
const SDL_MOUSEWHEEL_FLIPPED = Cint(1)
const SDL_MOUSEWHEEL_NORMAL = Cint(0)
const SDL_SYSTEM_CURSOR_CROSSHAIR = Cint(3)
const SDL_SYSTEM_CURSOR_DEFAULT = Cint(0)
const SDL_SYSTEM_CURSOR_EW_RESIZE = Cint(7)
const SDL_SYSTEM_CURSOR_E_RESIZE = Cint(15)
const SDL_SYSTEM_CURSOR_MOVE = Cint(9)
const SDL_SYSTEM_CURSOR_NESW_RESIZE = Cint(6)
const SDL_SYSTEM_CURSOR_NE_RESIZE = Cint(14)
const SDL_SYSTEM_CURSOR_NOT_ALLOWED = Cint(10)
const SDL_SYSTEM_CURSOR_NS_RESIZE = Cint(8)
const SDL_SYSTEM_CURSOR_NWSE_RESIZE = Cint(5)
const SDL_SYSTEM_CURSOR_NW_RESIZE = Cint(12)
const SDL_SYSTEM_CURSOR_N_RESIZE = Cint(13)
const SDL_SYSTEM_CURSOR_POINTER = Cint(11)
const SDL_SYSTEM_CURSOR_PROGRESS = Cint(4)
const SDL_SYSTEM_CURSOR_SE_RESIZE = Cint(16)
const SDL_SYSTEM_CURSOR_SW_RESIZE = Cint(18)
const SDL_SYSTEM_CURSOR_S_RESIZE = Cint(17)
const SDL_SYSTEM_CURSOR_TEXT = Cint(1)
const SDL_SYSTEM_CURSOR_WAIT = Cint(2)
const SDL_SYSTEM_CURSOR_W_RESIZE = Cint(19)

# SDL3/SDL_camera.h
const SDL_CAMERA_PERMISSION_STATE_APPROVED = Cint(1)
const SDL_CAMERA_PERMISSION_STATE_DENIED = Cint(-1)

# SDL3/SDL_pixels.h
const SDL_CHROMA_LOCATION_NONE = Cint(0)
const SDL_COLORSPACE_BT2020_FULL = Cint(571483657)
const SDL_COLORSPACE_BT2020_LIMITED = Cint(554706441)
const SDL_COLORSPACE_BT601_LIMITED = Cint(554703046)
const SDL_COLORSPACE_BT709_FULL = Cint(571474977)
const SDL_COLORSPACE_BT709_LIMITED = Cint(554697761)
const SDL_COLORSPACE_JPEG = Cint(570426566)
const SDL_COLORSPACE_SRGB = Cint(301991328)
const SDL_COLOR_RANGE_FULL = Cint(2)
const SDL_COLOR_TYPE_RGB = Cint(1)
const SDL_MATRIX_COEFFICIENTS_IDENTITY = Cint(0)
const SDL_PIXELFORMAT_ARGB8888 = Cint(372645892)
const SDL_PIXELFORMAT_IYUV = Cint(1448433993)
const SDL_PIXELFORMAT_MJPG = Cint(1196444237)
const SDL_PIXELFORMAT_NV12 = Cint(842094158)
const SDL_PIXELFORMAT_P010 = Cint(808530000)
const SDL_PIXELFORMAT_UNKNOWN = Cint(0)
const SDL_PIXELFORMAT_XRGB8888 = Cint(370546692)
const SDL_PIXELFORMAT_YUY2 = Cint(844715353)
const SDL_TRANSFER_CHARACTERISTICS_SRGB = Cint(13)

# SDL3/SDL_events.h
const SDL_EVENT_AUDIO_DEVICE_ADDED = Cint(4352)
const SDL_EVENT_AUDIO_DEVICE_REMOVED = Cint(4353)
const SDL_EVENT_CAMERA_DEVICE_APPROVED = Cint(5122)
const SDL_EVENT_CAMERA_DEVICE_DENIED = Cint(5123)
const SDL_EVENT_CAMERA_DEVICE_REMOVED = Cint(5121)
const SDL_EVENT_DISPLAY_ADDED = Cint(338)
const SDL_EVENT_DISPLAY_MOVED = Cint(340)
const SDL_EVENT_DISPLAY_REMOVED = Cint(339)
const SDL_EVENT_DROP_BEGIN = Cint(4098)
const SDL_EVENT_DROP_COMPLETE = Cint(4099)
const SDL_EVENT_DROP_FILE = Cint(4096)
const SDL_EVENT_DROP_POSITION = Cint(4100)
const SDL_EVENT_DROP_TEXT = Cint(4097)
const SDL_EVENT_FINGER_CANCELED = Cint(1795)
const SDL_EVENT_FINGER_DOWN = Cint(1792)
const SDL_EVENT_FINGER_MOTION = Cint(1794)
const SDL_EVENT_FINGER_UP = Cint(1793)
const SDL_EVENT_GAMEPAD_ADDED = Cint(1619)
const SDL_EVENT_GAMEPAD_AXIS_MOTION = Cint(1616)
const SDL_EVENT_GAMEPAD_BUTTON_DOWN = Cint(1617)
const SDL_EVENT_GAMEPAD_BUTTON_UP = Cint(1618)
const SDL_EVENT_GAMEPAD_REMOVED = Cint(1620)
const SDL_EVENT_KEYMAP_CHANGED = Cint(772)
const SDL_EVENT_KEY_DOWN = Cint(768)
const SDL_EVENT_KEY_UP = Cint(769)
const SDL_EVENT_MOUSE_BUTTON_DOWN = Cint(1025)
const SDL_EVENT_MOUSE_BUTTON_UP = Cint(1026)
const SDL_EVENT_MOUSE_MOTION = Cint(1024)
const SDL_EVENT_MOUSE_WHEEL = Cint(1027)
const SDL_EVENT_PEN_AXIS = Cint(4871)
const SDL_EVENT_PEN_BUTTON_DOWN = Cint(4868)
const SDL_EVENT_PEN_BUTTON_UP = Cint(4869)
const SDL_EVENT_PEN_DOWN = Cint(4866)
const SDL_EVENT_PEN_MOTION = Cint(4870)
const SDL_EVENT_PEN_PROXIMITY_IN = Cint(4864)
const SDL_EVENT_PEN_PROXIMITY_OUT = Cint(4865)
const SDL_EVENT_PEN_UP = Cint(4867)
const SDL_EVENT_PINCH_BEGIN = Cint(1808)
const SDL_EVENT_PINCH_END = Cint(1810)
const SDL_EVENT_PINCH_UPDATE = Cint(1809)
const SDL_EVENT_RENDER_DEVICE_RESET = Cint(8193)
const SDL_EVENT_RENDER_TARGETS_RESET = Cint(8192)
const SDL_EVENT_SYSTEM_THEME_CHANGED = Cint(264)
const SDL_EVENT_TEXT_EDITING = Cint(770)
const SDL_EVENT_TEXT_EDITING_CANDIDATES = Cint(775)
const SDL_EVENT_TEXT_INPUT = Cint(771)
const SDL_EVENT_USER = Cint(32768)
const SDL_EVENT_WINDOW_CLOSE_REQUESTED = Cint(528)
const SDL_EVENT_WINDOW_DISPLAY_CHANGED = Cint(531)
const SDL_EVENT_WINDOW_EXPOSED = Cint(516)
const SDL_EVENT_WINDOW_FOCUS_GAINED = Cint(526)
const SDL_EVENT_WINDOW_FOCUS_LOST = Cint(527)
const SDL_EVENT_WINDOW_HIDDEN = Cint(515)
const SDL_EVENT_WINDOW_MOUSE_LEAVE = Cint(525)
const SDL_EVENT_WINDOW_MOVED = Cint(517)
const SDL_EVENT_WINDOW_RESIZED = Cint(518)
const SDL_EVENT_WINDOW_SHOWN = Cint(514)

# SDL3/SDL_surface.h
const SDL_FLIP_HORIZONTAL = Cint(1)
const SDL_FLIP_NONE = Cint(0)
const SDL_PROP_SURFACE_HOTSPOT_X_NUMBER = "SDL.surface.hotspot.x"
const SDL_PROP_SURFACE_HOTSPOT_Y_NUMBER = "SDL.surface.hotspot.y"
const SDL_SCALEMODE_LINEAR = Cint(1)
const SDL_SCALEMODE_NEAREST = Cint(0)
const SDL_SCALEMODE_PIXELART = Cint(2)

# SDL3/SDL_hints.h
const SDL_HINT_ENABLE_SCREEN_KEYBOARD = "SDL_ENABLE_SCREEN_KEYBOARD"
const SDL_HINT_PEN_MOUSE_EVENTS = "SDL_PEN_MOUSE_EVENTS"
const SDL_HINT_PEN_TOUCH_EVENTS = "SDL_PEN_TOUCH_EVENTS"
const SDL_HINT_TOUCH_MOUSE_EVENTS = "SDL_TOUCH_MOUSE_EVENTS"
const SDL_HINT_VIDEO_ALLOW_SCREENSAVER = "SDL_VIDEO_ALLOW_SCREENSAVER"

# SDL3/SDL_init.h
const SDL_INIT_AUDIO = Cuint(16)
const SDL_INIT_CAMERA = Cuint(65536)
const SDL_INIT_EVENTS = Cuint(16384)
const SDL_INIT_GAMEPAD = Cuint(8192)
const SDL_INIT_VIDEO = Cuint(32)
const SDL_PROP_APP_METADATA_COPYRIGHT_STRING = "SDL.app.metadata.copyright"
const SDL_PROP_APP_METADATA_CREATOR_STRING = "SDL.app.metadata.creator"
const SDL_PROP_APP_METADATA_IDENTIFIER_STRING = "SDL.app.metadata.identifier"
const SDL_PROP_APP_METADATA_NAME_STRING = "SDL.app.metadata.name"
const SDL_PROP_APP_METADATA_TYPE_STRING = "SDL.app.metadata.type"
const SDL_PROP_APP_METADATA_URL_STRING = "SDL.app.metadata.url"
const SDL_PROP_APP_METADATA_VERSION_STRING = "SDL.app.metadata.version"

# SDL3/SDL_iostream.h
const SDL_IO_SEEK_CUR = Cint(1)
const SDL_IO_SEEK_SET = Cint(0)
const SDL_IO_STATUS_EOF = Cint(2)
const SDL_IO_STATUS_ERROR = Cint(1)
const SDL_PROP_IOSTREAM_DYNAMIC_MEMORY_POINTER = "SDL.iostream.dynamic.memory"

# SDL3/SDL_joystick.h
const SDL_JOYSTICK_TYPE_GAMEPAD = Cint(1)

# SDL3/SDL_keycode.h
const SDL_KMOD_ALT = Cuint(768)
const SDL_KMOD_CTRL = Cuint(192)
const SDL_KMOD_GUI = Cuint(3072)
const SDL_KMOD_LALT = Cuint(256)
const SDL_KMOD_LCTRL = Cuint(64)
const SDL_KMOD_LSHIFT = Cuint(1)
const SDL_KMOD_NONE = Cuint(0)
const SDL_KMOD_RALT = Cuint(512)
const SDL_KMOD_RCTRL = Cuint(128)
const SDL_KMOD_RSHIFT = Cuint(2)
const SDL_KMOD_SHIFT = Cuint(3)

# SDL3/SDL_messagebox.h
const SDL_MESSAGEBOX_BUTTONS_LEFT_TO_RIGHT = Cuint(128)
const SDL_MESSAGEBOX_INFORMATION = Cuint(64)
const SDL_MESSAGEBOX_WARNING = Cuint(32)

# SDL3/SDL_touch.h
const SDL_MOUSE_TOUCHID = 0xffffffffffffffff
const SDL_TOUCH_MOUSEID = Cuint(4294967295)

# SDL3/SDL_pen.h
const SDL_PEN_AXIS_COUNT = Cint(7)
const SDL_PEN_AXIS_DISTANCE = Cint(3)
const SDL_PEN_AXIS_PRESSURE = Cint(0)
const SDL_PEN_AXIS_ROTATION = Cint(4)
const SDL_PEN_AXIS_SLIDER = Cint(5)
const SDL_PEN_AXIS_TANGENTIAL_PRESSURE = Cint(6)
const SDL_PEN_AXIS_XTILT = Cint(1)
const SDL_PEN_AXIS_YTILT = Cint(2)
const SDL_PEN_INPUT_BUTTON_1 = Cuint(2)
const SDL_PEN_INPUT_BUTTON_2 = Cuint(4)
const SDL_PEN_INPUT_BUTTON_3 = Cuint(8)
const SDL_PEN_INPUT_BUTTON_4 = Cuint(16)
const SDL_PEN_INPUT_DOWN = Cuint(1)
const SDL_PEN_INPUT_ERASER_TIP = Cuint(1073741824)
const SDL_PEN_MOUSEID = Cuint(4294967294)
const SDL_PEN_TOUCHID = 0xfffffffffffffffe

# SDL3/SDL_power.h
const SDL_POWERSTATE_CHARGED = Cint(4)
const SDL_POWERSTATE_CHARGING = Cint(3)
const SDL_POWERSTATE_NO_BATTERY = Cint(2)
const SDL_POWERSTATE_ON_BATTERY = Cint(1)

# SDL3/SDL_stdinc.h
const SDL_PRIs64 = "ld"

# SDL3/SDL_render.h
const SDL_PROP_RENDERER_TEXTURE_FORMATS_POINTER = "SDL.renderer.texture_formats"
const SDL_PROP_TEXTURE_CREATE_ACCESS_NUMBER = "SDL.texture.create.access"
const SDL_PROP_TEXTURE_CREATE_COLORSPACE_NUMBER = "SDL.texture.create.colorspace"
const SDL_PROP_TEXTURE_CREATE_FORMAT_NUMBER = "SDL.texture.create.format"
const SDL_PROP_TEXTURE_CREATE_HEIGHT_NUMBER = "SDL.texture.create.height"
const SDL_PROP_TEXTURE_CREATE_WIDTH_NUMBER = "SDL.texture.create.width"
const SDL_SOFTWARE_RENDERER = "software"
const SDL_TEXTUREACCESS_STREAMING = Cint(1)
const SDL_TEXTUREACCESS_TARGET = Cint(2)
const SDL_TEXTURE_ADDRESS_AUTO = Cint(0)
const SDL_TEXTURE_ADDRESS_WRAP = Cint(2)

# SDL3/SDL_video.h
const SDL_PROP_WINDOW_CREATE_CONSTRAIN_POPUP_BOOLEAN = "SDL.window.create.constrain_popup"
const SDL_PROP_WINDOW_CREATE_FOCUSABLE_BOOLEAN = "SDL.window.create.focusable"
const SDL_PROP_WINDOW_CREATE_HEIGHT_NUMBER = "SDL.window.create.height"
const SDL_PROP_WINDOW_CREATE_HIDDEN_BOOLEAN = "SDL.window.create.hidden"
const SDL_PROP_WINDOW_CREATE_HIGH_PIXEL_DENSITY_BOOLEAN = "SDL.window.create.high_pixel_density"
const SDL_PROP_WINDOW_CREATE_MENU_BOOLEAN = "SDL.window.create.menu"
const SDL_PROP_WINDOW_CREATE_PARENT_POINTER = "SDL.window.create.parent"
const SDL_PROP_WINDOW_CREATE_RESIZABLE_BOOLEAN = "SDL.window.create.resizable"
const SDL_PROP_WINDOW_CREATE_TITLE_STRING = "SDL.window.create.title"
const SDL_PROP_WINDOW_CREATE_TRANSPARENT_BOOLEAN = "SDL.window.create.transparent"
const SDL_PROP_WINDOW_CREATE_WIDTH_NUMBER = "SDL.window.create.width"
const SDL_PROP_WINDOW_CREATE_X_NUMBER = "SDL.window.create.x"
const SDL_PROP_WINDOW_CREATE_Y_NUMBER = "SDL.window.create.y"
const SDL_PROP_WINDOW_WIN32_HWND_POINTER = "SDL.window.win32.hwnd"
const SDL_PROP_WINDOW_X11_DISPLAY_POINTER = "SDL.window.x11.display"
const SDL_SYSTEM_THEME_DARK = Cint(2)
const SDL_SYSTEM_THEME_LIGHT = Cint(1)
const SDL_SYSTEM_THEME_UNKNOWN = Cint(0)
const SDL_WINDOW_HIDDEN = 0x0000000000000008
const SDL_WINDOW_HIGH_PIXEL_DENSITY = 0x0000000000002000
const SDL_WINDOW_POPUP_MENU = 0x0000000000080000
const SDL_WINDOW_TOOLTIP = 0x0000000000040000
const SDL_WINDOW_TRANSPARENT = 0x0000000040000000

# SDL3/SDL_scancode.h
const SDL_SCANCODE_F1 = Cint(58)
const SDL_SCANCODE_F13 = Cint(104)
const SDL_SCANCODE_KP_0 = Cint(98)
const SDL_SCANCODE_KP_1 = Cint(89)
const SDL_SCANCODE_UNKNOWN = Cint(0)

# SDL3/SDL_tray.h
const SDL_TRAYENTRY_BUTTON = Cuint(1)
const SDL_TRAYENTRY_CHECKBOX = Cuint(2)
const SDL_TRAYENTRY_CHECKED = Cuint(1073741824)
const SDL_TRAYENTRY_DISABLED = Cuint(2147483648)
const SDL_TRAYENTRY_SUBMENU = Cuint(4)

# ── the functions ──

# SDL3/SDL_camera.h
function SDL_AcquireCameraFrame(camera, timestampNS)
    return @ccall libSDL3.SDL_AcquireCameraFrame(
        camera::Ptr{SDL_Camera}, timestampNS::Ptr{UInt64}
    )::Ptr{SDL_Surface}
end
SDL_CloseCamera(camera) = @ccall libSDL3.SDL_CloseCamera(camera::Ptr{SDL_Camera})::Cvoid
function SDL_GetCameraID(camera)
    return @ccall libSDL3.SDL_GetCameraID(camera::Ptr{SDL_Camera})::SDL_CameraID
end
function SDL_GetCameraName(instance_id)
    return @ccall libSDL3.SDL_GetCameraName(instance_id::SDL_CameraID)::Cstring
end
function SDL_GetCameraPermissionState(camera)
    return @ccall libSDL3.SDL_GetCameraPermissionState(
        camera::Ptr{SDL_Camera}
    )::SDL_CameraPermissionState
end
function SDL_GetCameraSupportedFormats(instance_id, count)
    return @ccall libSDL3.SDL_GetCameraSupportedFormats(
        instance_id::SDL_CameraID, count::Ptr{Cint}
    )::Ptr{Ptr{SDL_CameraSpec}}
end
SDL_GetCameras(count) = @ccall libSDL3.SDL_GetCameras(count::Ptr{Cint})::Ptr{SDL_CameraID}
function SDL_OpenCamera(instance_id, spec)
    return @ccall libSDL3.SDL_OpenCamera(
        instance_id::SDL_CameraID, spec::Ptr{SDL_CameraSpec}
    )::Ptr{SDL_Camera}
end
function SDL_ReleaseCameraFrame(camera, frame)
    return @ccall libSDL3.SDL_ReleaseCameraFrame(
        camera::Ptr{SDL_Camera}, frame::Ptr{SDL_Surface}
    )::Cvoid
end

# SDL3/SDL_events.h
# by hand; here because the functions below name it
"C's union of 128 bytes; every event starts with its type. `event_as(SDL_WindowEvent, ev)` is `ev.window`."
struct SDL_Event
    data::NTuple{16, UInt64}
end
SDL_Event() = SDL_Event(ntuple(_ -> UInt64(0), Val(16)))
function SDL_AddEventWatch(filter, userdata)
    return @ccall libSDL3.SDL_AddEventWatch(filter::Ptr{Cvoid}, userdata::Ptr{Cvoid})::Bool
end
function SDL_HasEvents(minType, maxType)
    return @ccall libSDL3.SDL_HasEvents(minType::UInt32, maxType::UInt32)::Bool
end
SDL_PollEvent(event) = @ccall libSDL3.SDL_PollEvent(event::Ptr{SDL_Event})::Bool
SDL_PushEvent(event) = @ccall libSDL3.SDL_PushEvent(event::Ptr{SDL_Event})::Bool
SDL_WaitEvent(event) =
    @ccall gc_safe = true libSDL3.SDL_WaitEvent(event::Ptr{SDL_Event})::Bool
function SDL_WaitEventTimeout(event, timeoutMS)
    return @ccall gc_safe = true libSDL3.SDL_WaitEventTimeout(
        event::Ptr{SDL_Event}, timeoutMS::Int32
    )::Bool
end

# SDL3/SDL_timer.h
function SDL_AddTimer(interval, callback, userdata)
    return @ccall libSDL3.SDL_AddTimer(
        interval::UInt32, callback::Ptr{Cvoid}, userdata::Ptr{Cvoid}
    )::SDL_TimerID
end
SDL_Delay(ms) = @ccall gc_safe = true libSDL3.SDL_Delay(ms::UInt32)::Cvoid
SDL_GetTicks() = @ccall libSDL3.SDL_GetTicks()::UInt64
SDL_GetTicksNS() = @ccall libSDL3.SDL_GetTicksNS()::UInt64
SDL_RemoveTimer(id) = @ccall libSDL3.SDL_RemoveTimer(id::SDL_TimerID)::Bool

# SDL3/SDL_joystick.h
function SDL_AttachVirtualJoystick(desc)
    return @ccall libSDL3.SDL_AttachVirtualJoystick(
        desc::Ptr{SDL_VirtualJoystickDesc}
    )::SDL_JoystickID
end
function SDL_CloseJoystick(joystick)
    return @ccall libSDL3.SDL_CloseJoystick(joystick::Ptr{SDL_Joystick})::Cvoid
end
function SDL_DetachVirtualJoystick(instance_id)
    return @ccall libSDL3.SDL_DetachVirtualJoystick(instance_id::SDL_JoystickID)::Bool
end
function SDL_OpenJoystick(instance_id)
    return @ccall libSDL3.SDL_OpenJoystick(instance_id::SDL_JoystickID)::Ptr{SDL_Joystick}
end
function SDL_SetJoystickVirtualAxis(joystick, axis, value)
    return @ccall libSDL3.SDL_SetJoystickVirtualAxis(
        joystick::Ptr{SDL_Joystick}, axis::Cint, value::Int16
    )::Bool
end
function SDL_SetJoystickVirtualButton(joystick, button, down)
    return @ccall libSDL3.SDL_SetJoystickVirtualButton(
        joystick::Ptr{SDL_Joystick}, button::Cint, down::Bool
    )::Bool
end

# SDL3/SDL_surface.h
function SDL_BlitSurfaceScaled(src, srcrect, dst, dstrect, scaleMode)
    return @ccall libSDL3.SDL_BlitSurfaceScaled(
        src::Ptr{SDL_Surface}, srcrect::Ptr{SDL_Rect}, dst::Ptr{SDL_Surface},
        dstrect::Ptr{SDL_Rect}, scaleMode::SDL_ScaleMode
    )::Bool
end
function SDL_ClearSurface(surface, r, g, b, a)
    return @ccall libSDL3.SDL_ClearSurface(
        surface::Ptr{SDL_Surface}, r::Cfloat, g::Cfloat, b::Cfloat, a::Cfloat
    )::Bool
end
function SDL_ConvertPixels(
    width, height, src_format, src, src_pitch, dst_format, dst, dst_pitch
)
    return @ccall libSDL3.SDL_ConvertPixels(
        width::Cint, height::Cint, src_format::SDL_PixelFormat, src::Ptr{Cvoid},
        src_pitch::Cint, dst_format::SDL_PixelFormat, dst::Ptr{Cvoid}, dst_pitch::Cint
    )::Bool
end
function SDL_ConvertPixelsAndColorspace(
    width, height, src_format, src_colorspace, src_properties, src, src_pitch,
    dst_format, dst_colorspace, dst_properties, dst, dst_pitch
)
    return @ccall libSDL3.SDL_ConvertPixelsAndColorspace(
        width::Cint, height::Cint, src_format::SDL_PixelFormat,
        src_colorspace::SDL_Colorspace, src_properties::SDL_PropertiesID, src::Ptr{Cvoid},
        src_pitch::Cint, dst_format::SDL_PixelFormat, dst_colorspace::SDL_Colorspace,
        dst_properties::SDL_PropertiesID, dst::Ptr{Cvoid}, dst_pitch::Cint
    )::Bool
end
function SDL_ConvertSurface(surface, format)
    return @ccall libSDL3.SDL_ConvertSurface(
        surface::Ptr{SDL_Surface}, format::SDL_PixelFormat
    )::Ptr{SDL_Surface}
end
function SDL_ConvertSurfaceAndColorspace(surface, format, palette, colorspace, props)
    return @ccall libSDL3.SDL_ConvertSurfaceAndColorspace(
        surface::Ptr{SDL_Surface}, format::SDL_PixelFormat, palette::Ptr{SDL_Palette},
        colorspace::SDL_Colorspace, props::SDL_PropertiesID
    )::Ptr{SDL_Surface}
end
function SDL_CreateSurface(width, height, format)
    return @ccall libSDL3.SDL_CreateSurface(
        width::Cint, height::Cint, format::SDL_PixelFormat
    )::Ptr{SDL_Surface}
end
function SDL_CreateSurfaceFrom(width, height, format, pixels, pitch)
    return @ccall libSDL3.SDL_CreateSurfaceFrom(
        width::Cint, height::Cint, format::SDL_PixelFormat, pixels::Ptr{Cvoid}, pitch::Cint
    )::Ptr{SDL_Surface}
end
function SDL_DestroySurface(surface)
    return @ccall libSDL3.SDL_DestroySurface(surface::Ptr{SDL_Surface})::Cvoid
end
function SDL_DuplicateSurface(surface)
    return @ccall libSDL3.SDL_DuplicateSurface(surface::Ptr{SDL_Surface})::Ptr{SDL_Surface}
end
function SDL_FillSurfaceRect(dst, rect, color)
    return @ccall libSDL3.SDL_FillSurfaceRect(
        dst::Ptr{SDL_Surface}, rect::Ptr{SDL_Rect}, color::UInt32
    )::Bool
end
function SDL_GetSurfaceColorspace(surface)
    return @ccall libSDL3.SDL_GetSurfaceColorspace(
        surface::Ptr{SDL_Surface}
    )::SDL_Colorspace
end
function SDL_GetSurfaceProperties(surface)
    return @ccall libSDL3.SDL_GetSurfaceProperties(
        surface::Ptr{SDL_Surface}
    )::SDL_PropertiesID
end
SDL_LockSurface(surface) = @ccall libSDL3.SDL_LockSurface(surface::Ptr{SDL_Surface})::Bool
function SDL_MapSurfaceRGB(surface, r, g, b)
    return @ccall libSDL3.SDL_MapSurfaceRGB(
        surface::Ptr{SDL_Surface}, r::UInt8, g::UInt8, b::UInt8
    )::UInt32
end
function SDL_MapSurfaceRGBA(surface, r, g, b, a)
    return @ccall libSDL3.SDL_MapSurfaceRGBA(
        surface::Ptr{SDL_Surface}, r::UInt8, g::UInt8, b::UInt8, a::UInt8
    )::UInt32
end
function SDL_PremultiplySurfaceAlpha(surface, linear)
    return @ccall libSDL3.SDL_PremultiplySurfaceAlpha(
        surface::Ptr{SDL_Surface}, linear::Bool
    )::Bool
end
function SDL_SaveBMP_IO(surface, dst, closeio)
    return @ccall libSDL3.SDL_SaveBMP_IO(
        surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool
    )::Bool
end
function SDL_SetSurfaceColorspace(surface, colorspace)
    return @ccall libSDL3.SDL_SetSurfaceColorspace(
        surface::Ptr{SDL_Surface}, colorspace::SDL_Colorspace
    )::Bool
end
function SDL_UnlockSurface(surface)
    return @ccall libSDL3.SDL_UnlockSurface(surface::Ptr{SDL_Surface})::Cvoid
end

# SDL3/SDL_mutex.h
function SDL_BroadcastCondition(cond)
    return @ccall libSDL3.SDL_BroadcastCondition(cond::Ptr{SDL_Condition})::Cvoid
end
SDL_CreateCondition() = @ccall libSDL3.SDL_CreateCondition()::Ptr{SDL_Condition}
SDL_CreateMutex() = @ccall libSDL3.SDL_CreateMutex()::Ptr{SDL_Mutex}
function SDL_DestroyCondition(cond)
    return @ccall libSDL3.SDL_DestroyCondition(cond::Ptr{SDL_Condition})::Cvoid
end
SDL_DestroyMutex(mutex) = @ccall libSDL3.SDL_DestroyMutex(mutex::Ptr{SDL_Mutex})::Cvoid
SDL_LockMutex(mutex) =
    @ccall gc_safe = true libSDL3.SDL_LockMutex(mutex::Ptr{SDL_Mutex})::Cvoid
function SDL_SetInitialized(state, initialized)
    return @ccall libSDL3.SDL_SetInitialized(
        state::Ptr{SDL_InitState}, initialized::Bool
    )::Cvoid
end
SDL_ShouldInit(state) = @ccall libSDL3.SDL_ShouldInit(state::Ptr{SDL_InitState})::Bool
function SDL_SignalCondition(cond)
    return @ccall libSDL3.SDL_SignalCondition(cond::Ptr{SDL_Condition})::Cvoid
end
SDL_UnlockMutex(mutex) = @ccall libSDL3.SDL_UnlockMutex(mutex::Ptr{SDL_Mutex})::Cvoid
function SDL_WaitCondition(cond, mutex)
    return @ccall gc_safe = true libSDL3.SDL_WaitCondition(
        cond::Ptr{SDL_Condition}, mutex::Ptr{SDL_Mutex}
    )::Cvoid
end
function SDL_WaitConditionTimeout(cond, mutex, timeoutMS)
    return @ccall gc_safe = true libSDL3.SDL_WaitConditionTimeout(
        cond::Ptr{SDL_Condition}, mutex::Ptr{SDL_Mutex}, timeoutMS::Int32
    )::Bool
end

# SDL3/SDL_audio.h
function SDL_ClearAudioStream(stream)
    return @ccall libSDL3.SDL_ClearAudioStream(stream::Ptr{SDL_AudioStream})::Bool
end
function SDL_ConvertAudioSamples(src_spec, src_data, src_len, dst_spec, dst_data, dst_len)
    return @ccall libSDL3.SDL_ConvertAudioSamples(
        src_spec::Ptr{SDL_AudioSpec}, src_data::Ptr{UInt8}, src_len::Cint,
        dst_spec::Ptr{SDL_AudioSpec}, dst_data::Ptr{Ptr{UInt8}}, dst_len::Ptr{Cint}
    )::Bool
end
function SDL_CreateAudioStream(src_spec, dst_spec)
    return @ccall libSDL3.SDL_CreateAudioStream(
        src_spec::Ptr{SDL_AudioSpec}, dst_spec::Ptr{SDL_AudioSpec}
    )::Ptr{SDL_AudioStream}
end
function SDL_DestroyAudioStream(stream)
    return @ccall libSDL3.SDL_DestroyAudioStream(stream::Ptr{SDL_AudioStream})::Cvoid
end
function SDL_FlushAudioStream(stream)
    return @ccall libSDL3.SDL_FlushAudioStream(stream::Ptr{SDL_AudioStream})::Bool
end
function SDL_GetAudioDeviceFormat(devid, spec, sample_frames)
    return @ccall libSDL3.SDL_GetAudioDeviceFormat(
        devid::SDL_AudioDeviceID, spec::Ptr{SDL_AudioSpec}, sample_frames::Ptr{Cint}
    )::Bool
end
function SDL_GetAudioPlaybackDevices(count)
    return @ccall libSDL3.SDL_GetAudioPlaybackDevices(
        count::Ptr{Cint}
    )::Ptr{SDL_AudioDeviceID}
end
function SDL_GetAudioStreamAvailable(stream)
    return @ccall libSDL3.SDL_GetAudioStreamAvailable(stream::Ptr{SDL_AudioStream})::Cint
end
function SDL_GetAudioStreamData(stream, buf, len)
    return @ccall libSDL3.SDL_GetAudioStreamData(
        stream::Ptr{SDL_AudioStream}, buf::Ptr{Cvoid}, len::Cint
    )::Cint
end
function SDL_GetAudioStreamDevice(stream)
    return @ccall libSDL3.SDL_GetAudioStreamDevice(
        stream::Ptr{SDL_AudioStream}
    )::SDL_AudioDeviceID
end
function SDL_GetAudioStreamFormat(stream, src_spec, dst_spec)
    return @ccall libSDL3.SDL_GetAudioStreamFormat(
        stream::Ptr{SDL_AudioStream}, src_spec::Ptr{SDL_AudioSpec},
        dst_spec::Ptr{SDL_AudioSpec}
    )::Bool
end
function SDL_GetAudioStreamQueued(stream)
    return @ccall libSDL3.SDL_GetAudioStreamQueued(stream::Ptr{SDL_AudioStream})::Cint
end
function SDL_LoadWAV(path, spec, audio_buf, audio_len)
    return @ccall libSDL3.SDL_LoadWAV(
        path::Cstring, spec::Ptr{SDL_AudioSpec}, audio_buf::Ptr{Ptr{UInt8}},
        audio_len::Ptr{UInt32}
    )::Bool
end
function SDL_OpenAudioDeviceStream(devid, spec, callback, userdata)
    return @ccall libSDL3.SDL_OpenAudioDeviceStream(
        devid::SDL_AudioDeviceID, spec::Ptr{SDL_AudioSpec}, callback::Ptr{Cvoid},
        userdata::Ptr{Cvoid}
    )::Ptr{SDL_AudioStream}
end
function SDL_PauseAudioStreamDevice(stream)
    return @ccall libSDL3.SDL_PauseAudioStreamDevice(stream::Ptr{SDL_AudioStream})::Bool
end
function SDL_PutAudioStreamData(stream, buf, len)
    return @ccall libSDL3.SDL_PutAudioStreamData(
        stream::Ptr{SDL_AudioStream}, buf::Ptr{Cvoid}, len::Cint
    )::Bool
end
function SDL_ResumeAudioStreamDevice(stream)
    return @ccall libSDL3.SDL_ResumeAudioStreamDevice(stream::Ptr{SDL_AudioStream})::Bool
end
function SDL_SetAudioStreamFormat(stream, src_spec, dst_spec)
    return @ccall libSDL3.SDL_SetAudioStreamFormat(
        stream::Ptr{SDL_AudioStream}, src_spec::Ptr{SDL_AudioSpec},
        dst_spec::Ptr{SDL_AudioSpec}
    )::Bool
end
function SDL_SetAudioStreamGain(stream, gain)
    return @ccall libSDL3.SDL_SetAudioStreamGain(
        stream::Ptr{SDL_AudioStream}, gain::Cfloat
    )::Bool
end

# SDL3/SDL_tray.h
function SDL_ClickTrayEntry(entry)
    return @ccall libSDL3.SDL_ClickTrayEntry(entry::Ptr{SDL_TrayEntry})::Cvoid
end
function SDL_CreateTray(icon, tooltip)
    return @ccall libSDL3.SDL_CreateTray(
        icon::Ptr{SDL_Surface}, tooltip::Cstring
    )::Ptr{SDL_Tray}
end
function SDL_CreateTrayMenu(tray)
    return @ccall libSDL3.SDL_CreateTrayMenu(tray::Ptr{SDL_Tray})::Ptr{SDL_TrayMenu}
end
function SDL_CreateTraySubmenu(entry)
    return @ccall libSDL3.SDL_CreateTraySubmenu(
        entry::Ptr{SDL_TrayEntry}
    )::Ptr{SDL_TrayMenu}
end
SDL_DestroyTray(tray) = @ccall libSDL3.SDL_DestroyTray(tray::Ptr{SDL_Tray})::Cvoid
function SDL_GetTrayEntryLabel(entry)
    return @ccall libSDL3.SDL_GetTrayEntryLabel(entry::Ptr{SDL_TrayEntry})::Cstring
end
function SDL_InsertTrayEntryAt(menu, pos, label, flags)
    return @ccall libSDL3.SDL_InsertTrayEntryAt(
        menu::Ptr{SDL_TrayMenu}, pos::Cint, label::Cstring, flags::SDL_TrayEntryFlags
    )::Ptr{SDL_TrayEntry}
end
function SDL_SetTrayEntryCallback(entry, callback, userdata)
    return @ccall libSDL3.SDL_SetTrayEntryCallback(
        entry::Ptr{SDL_TrayEntry}, callback::Ptr{Cvoid}, userdata::Ptr{Cvoid}
    )::Cvoid
end
function SDL_SetTrayIcon(tray, icon)
    return @ccall libSDL3.SDL_SetTrayIcon(
        tray::Ptr{SDL_Tray}, icon::Ptr{SDL_Surface}
    )::Cvoid
end
function SDL_SetTrayTooltip(tray, tooltip)
    return @ccall libSDL3.SDL_SetTrayTooltip(tray::Ptr{SDL_Tray}, tooltip::Cstring)::Cvoid
end

# SDL3/SDL_gamepad.h
function SDL_CloseGamepad(gamepad)
    return @ccall libSDL3.SDL_CloseGamepad(gamepad::Ptr{SDL_Gamepad})::Cvoid
end
function SDL_GetGamepadAxis(gamepad, axis)
    return @ccall libSDL3.SDL_GetGamepadAxis(
        gamepad::Ptr{SDL_Gamepad}, axis::SDL_GamepadAxis
    )::Int16
end
function SDL_GetGamepadButton(gamepad, button)
    return @ccall libSDL3.SDL_GetGamepadButton(
        gamepad::Ptr{SDL_Gamepad}, button::SDL_GamepadButton
    )::Bool
end
function SDL_GetGamepadNameForID(instance_id)
    return @ccall libSDL3.SDL_GetGamepadNameForID(instance_id::SDL_JoystickID)::Cstring
end
function SDL_GetGamepadPlayerIndex(gamepad)
    return @ccall libSDL3.SDL_GetGamepadPlayerIndex(gamepad::Ptr{SDL_Gamepad})::Cint
end
function SDL_GetGamepadStringForType(type)
    return @ccall libSDL3.SDL_GetGamepadStringForType(type::SDL_GamepadType)::Cstring
end
function SDL_GetGamepadType(gamepad)
    return @ccall libSDL3.SDL_GetGamepadType(gamepad::Ptr{SDL_Gamepad})::SDL_GamepadType
end
function SDL_GetGamepads(count)
    return @ccall libSDL3.SDL_GetGamepads(count::Ptr{Cint})::Ptr{SDL_JoystickID}
end
function SDL_OpenGamepad(instance_id)
    return @ccall libSDL3.SDL_OpenGamepad(instance_id::SDL_JoystickID)::Ptr{SDL_Gamepad}
end
function SDL_RumbleGamepad(
    gamepad, low_frequency_rumble, high_frequency_rumble, duration_ms
)
    return @ccall libSDL3.SDL_RumbleGamepad(
        gamepad::Ptr{SDL_Gamepad}, low_frequency_rumble::UInt16,
        high_frequency_rumble::UInt16, duration_ms::UInt32
    )::Bool
end
function SDL_RumbleGamepadTriggers(gamepad, left_rumble, right_rumble, duration_ms)
    return @ccall libSDL3.SDL_RumbleGamepadTriggers(
        gamepad::Ptr{SDL_Gamepad}, left_rumble::UInt16, right_rumble::UInt16,
        duration_ms::UInt32
    )::Bool
end
function SDL_SetGamepadLED(gamepad, red, green, blue)
    return @ccall libSDL3.SDL_SetGamepadLED(
        gamepad::Ptr{SDL_Gamepad}, red::UInt8, green::UInt8, blue::UInt8
    )::Bool
end

# SDL3/SDL_iostream.h
SDL_CloseIO(context) = @ccall libSDL3.SDL_CloseIO(context::Ptr{SDL_IOStream})::Bool
function SDL_GetIOProperties(context)
    return @ccall libSDL3.SDL_GetIOProperties(context::Ptr{SDL_IOStream})::SDL_PropertiesID
end
SDL_GetIOSize(context) = @ccall libSDL3.SDL_GetIOSize(context::Ptr{SDL_IOStream})::Int64
function SDL_IOFromConstMem(mem, size)
    return @ccall libSDL3.SDL_IOFromConstMem(
        mem::Ptr{Cvoid}, size::Csize_t
    )::Ptr{SDL_IOStream}
end
SDL_IOFromDynamicMem() = @ccall libSDL3.SDL_IOFromDynamicMem()::Ptr{SDL_IOStream}
function SDL_IOFromFile(file, mode)
    return @ccall libSDL3.SDL_IOFromFile(file::Cstring, mode::Cstring)::Ptr{SDL_IOStream}
end
function SDL_OpenIO(iface, userdata)
    return @ccall libSDL3.SDL_OpenIO(
        iface::Ptr{SDL_IOStreamInterface}, userdata::Ptr{Cvoid}
    )::Ptr{SDL_IOStream}
end
function SDL_SeekIO(context, offset, whence)
    return @ccall libSDL3.SDL_SeekIO(
        context::Ptr{SDL_IOStream}, offset::Int64, whence::SDL_IOWhence
    )::Int64
end
function SDL_WriteIO(context, ptr, size)
    return @ccall libSDL3.SDL_WriteIO(
        context::Ptr{SDL_IOStream}, ptr::Ptr{Cvoid}, size::Csize_t
    )::Csize_t
end

# SDL3/SDL_atomic.h
function SDL_CompareAndSwapAtomicInt(a, oldval, newval)
    return @ccall libSDL3.SDL_CompareAndSwapAtomicInt(
        a::Ptr{SDL_AtomicInt}, oldval::Cint, newval::Cint
    )::Bool
end
SDL_GetAtomicInt(a) = @ccall libSDL3.SDL_GetAtomicInt(a::Ptr{SDL_AtomicInt})::Cint
function SDL_SetAtomicInt(a, v)
    return @ccall libSDL3.SDL_SetAtomicInt(a::Ptr{SDL_AtomicInt}, v::Cint)::Cint
end

# SDL3/SDL_mouse.h
function SDL_CreateAnimatedCursor(frames, frame_count, hot_x, hot_y)
    return @ccall libSDL3.SDL_CreateAnimatedCursor(
        frames::Ptr{SDL_CursorFrameInfo}, frame_count::Cint, hot_x::Cint, hot_y::Cint
    )::Ptr{SDL_Cursor}
end
function SDL_CreateColorCursor(surface, hot_x, hot_y)
    return @ccall libSDL3.SDL_CreateColorCursor(
        surface::Ptr{SDL_Surface}, hot_x::Cint, hot_y::Cint
    )::Ptr{SDL_Cursor}
end
function SDL_CreateSystemCursor(id)
    return @ccall libSDL3.SDL_CreateSystemCursor(id::SDL_SystemCursor)::Ptr{SDL_Cursor}
end
SDL_DestroyCursor(cursor) = @ccall libSDL3.SDL_DestroyCursor(cursor::Ptr{SDL_Cursor})::Cvoid
SDL_GetDefaultCursor() = @ccall libSDL3.SDL_GetDefaultCursor()::Ptr{SDL_Cursor}
function SDL_GetMouseState(x, y)
    return @ccall libSDL3.SDL_GetMouseState(
        x::Ptr{Cfloat}, y::Ptr{Cfloat}
    )::SDL_MouseButtonFlags
end
SDL_HideCursor() = @ccall libSDL3.SDL_HideCursor()::Bool
SDL_SetCursor(cursor) = @ccall libSDL3.SDL_SetCursor(cursor::Ptr{SDL_Cursor})::Bool
SDL_ShowCursor() = @ccall libSDL3.SDL_ShowCursor()::Bool
function SDL_WarpMouseInWindow(window, x, y)
    return @ccall libSDL3.SDL_WarpMouseInWindow(
        window::Ptr{SDL_Window}, x::Cfloat, y::Cfloat
    )::Cvoid
end

# SDL3/SDL_properties.h
SDL_CreateProperties() = @ccall libSDL3.SDL_CreateProperties()::SDL_PropertiesID
function SDL_DestroyProperties(props)
    return @ccall libSDL3.SDL_DestroyProperties(props::SDL_PropertiesID)::Cvoid
end
function SDL_GetBooleanProperty(props, name, default_value)
    return @ccall libSDL3.SDL_GetBooleanProperty(
        props::SDL_PropertiesID, name::Cstring, default_value::Bool
    )::Bool
end
function SDL_GetNumberProperty(props, name, default_value)
    return @ccall libSDL3.SDL_GetNumberProperty(
        props::SDL_PropertiesID, name::Cstring, default_value::Int64
    )::Int64
end
function SDL_GetPointerProperty(props, name, default_value)
    return @ccall libSDL3.SDL_GetPointerProperty(
        props::SDL_PropertiesID, name::Cstring, default_value::Ptr{Cvoid}
    )::Ptr{Cvoid}
end
function SDL_GetStringProperty(props, name, default_value)
    return @ccall libSDL3.SDL_GetStringProperty(
        props::SDL_PropertiesID, name::Cstring, default_value::Cstring
    )::Cstring
end
function SDL_HasProperty(props, name)
    return @ccall libSDL3.SDL_HasProperty(props::SDL_PropertiesID, name::Cstring)::Bool
end
function SDL_SetBooleanProperty(props, name, value)
    return @ccall libSDL3.SDL_SetBooleanProperty(
        props::SDL_PropertiesID, name::Cstring, value::Bool
    )::Bool
end
function SDL_SetNumberProperty(props, name, value)
    return @ccall libSDL3.SDL_SetNumberProperty(
        props::SDL_PropertiesID, name::Cstring, value::Int64
    )::Bool
end
function SDL_SetPointerProperty(props, name, value)
    return @ccall libSDL3.SDL_SetPointerProperty(
        props::SDL_PropertiesID, name::Cstring, value::Ptr{Cvoid}
    )::Bool
end
function SDL_SetStringProperty(props, name, value)
    return @ccall libSDL3.SDL_SetStringProperty(
        props::SDL_PropertiesID, name::Cstring, value::Cstring
    )::Bool
end

# SDL3/SDL_render.h
function SDL_CreateRenderer(window, name)
    return @ccall libSDL3.SDL_CreateRenderer(
        window::Ptr{SDL_Window}, name::Cstring
    )::Ptr{SDL_Renderer}
end
function SDL_CreateTexture(renderer, format, access, w, h)
    return @ccall libSDL3.SDL_CreateTexture(
        renderer::Ptr{SDL_Renderer}, format::SDL_PixelFormat, access::SDL_TextureAccess,
        w::Cint, h::Cint
    )::Ptr{SDL_Texture}
end
function SDL_CreateTextureWithProperties(renderer, props)
    return @ccall libSDL3.SDL_CreateTextureWithProperties(
        renderer::Ptr{SDL_Renderer}, props::SDL_PropertiesID
    )::Ptr{SDL_Texture}
end
function SDL_DestroyRenderer(renderer)
    return @ccall libSDL3.SDL_DestroyRenderer(renderer::Ptr{SDL_Renderer})::Cvoid
end
function SDL_DestroyTexture(texture)
    return @ccall libSDL3.SDL_DestroyTexture(texture::Ptr{SDL_Texture})::Cvoid
end
function SDL_GetRenderTarget(renderer)
    return @ccall libSDL3.SDL_GetRenderTarget(renderer::Ptr{SDL_Renderer})::Ptr{SDL_Texture}
end
function SDL_GetRendererName(renderer)
    return @ccall libSDL3.SDL_GetRendererName(renderer::Ptr{SDL_Renderer})::Cstring
end
function SDL_GetRendererProperties(renderer)
    return @ccall libSDL3.SDL_GetRendererProperties(
        renderer::Ptr{SDL_Renderer}
    )::SDL_PropertiesID
end
function SDL_RenderClear(renderer)
    return @ccall libSDL3.SDL_RenderClear(renderer::Ptr{SDL_Renderer})::Bool
end
function SDL_RenderFillRect(renderer, rect)
    return @ccall libSDL3.SDL_RenderFillRect(
        renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_FRect}
    )::Bool
end
function SDL_RenderGeometry(renderer, texture, vertices, num_vertices, indices, num_indices)
    return @ccall libSDL3.SDL_RenderGeometry(
        renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, vertices::Ptr{SDL_Vertex},
        num_vertices::Cint, indices::Ptr{Cint}, num_indices::Cint
    )::Bool
end
function SDL_RenderPresent(renderer)
    return @ccall libSDL3.SDL_RenderPresent(renderer::Ptr{SDL_Renderer})::Bool
end
function SDL_RenderReadPixels(renderer, rect)
    return @ccall libSDL3.SDL_RenderReadPixels(
        renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_Rect}
    )::Ptr{SDL_Surface}
end
function SDL_RenderTexture(renderer, texture, srcrect, dstrect)
    return @ccall libSDL3.SDL_RenderTexture(
        renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect},
        dstrect::Ptr{SDL_FRect}
    )::Bool
end
function SDL_RenderTextureAffine(renderer, texture, srcrect, origin, right, down)
    return @ccall libSDL3.SDL_RenderTextureAffine(
        renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect},
        origin::Ptr{SDL_FPoint}, right::Ptr{SDL_FPoint}, down::Ptr{SDL_FPoint}
    )::Bool
end
function SDL_RenderTextureRotated(renderer, texture, srcrect, dstrect, angle, center, flip)
    return @ccall libSDL3.SDL_RenderTextureRotated(
        renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect},
        dstrect::Ptr{SDL_FRect}, angle::Cdouble, center::Ptr{SDL_FPoint},
        flip::SDL_FlipMode
    )::Bool
end
function SDL_RenderTextureTiled(renderer, texture, srcrect, scale, dstrect)
    return @ccall libSDL3.SDL_RenderTextureTiled(
        renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}, srcrect::Ptr{SDL_FRect},
        scale::Cfloat, dstrect::Ptr{SDL_FRect}
    )::Bool
end
function SDL_SetRenderClipRect(renderer, rect)
    return @ccall libSDL3.SDL_SetRenderClipRect(
        renderer::Ptr{SDL_Renderer}, rect::Ptr{SDL_Rect}
    )::Bool
end
function SDL_SetRenderDrawBlendMode(renderer, blendMode)
    return @ccall libSDL3.SDL_SetRenderDrawBlendMode(
        renderer::Ptr{SDL_Renderer}, blendMode::SDL_BlendMode
    )::Bool
end
function SDL_SetRenderDrawColor(renderer, r, g, b, a)
    return @ccall libSDL3.SDL_SetRenderDrawColor(
        renderer::Ptr{SDL_Renderer}, r::UInt8, g::UInt8, b::UInt8, a::UInt8
    )::Bool
end
function SDL_SetRenderTarget(renderer, texture)
    return @ccall libSDL3.SDL_SetRenderTarget(
        renderer::Ptr{SDL_Renderer}, texture::Ptr{SDL_Texture}
    )::Bool
end
function SDL_SetRenderTextureAddressMode(renderer, u_mode, v_mode)
    return @ccall libSDL3.SDL_SetRenderTextureAddressMode(
        renderer::Ptr{SDL_Renderer}, u_mode::SDL_TextureAddressMode,
        v_mode::SDL_TextureAddressMode
    )::Bool
end
function SDL_SetTextureAlphaModFloat(texture, alpha)
    return @ccall libSDL3.SDL_SetTextureAlphaModFloat(
        texture::Ptr{SDL_Texture}, alpha::Cfloat
    )::Bool
end
function SDL_SetTextureBlendMode(texture, blendMode)
    return @ccall libSDL3.SDL_SetTextureBlendMode(
        texture::Ptr{SDL_Texture}, blendMode::SDL_BlendMode
    )::Bool
end
function SDL_SetTextureColorModFloat(texture, r, g, b)
    return @ccall libSDL3.SDL_SetTextureColorModFloat(
        texture::Ptr{SDL_Texture}, r::Cfloat, g::Cfloat, b::Cfloat
    )::Bool
end
function SDL_SetTextureScaleMode(texture, scaleMode)
    return @ccall libSDL3.SDL_SetTextureScaleMode(
        texture::Ptr{SDL_Texture}, scaleMode::SDL_ScaleMode
    )::Bool
end
function SDL_UpdateTexture(texture, rect, pixels, pitch)
    return @ccall libSDL3.SDL_UpdateTexture(
        texture::Ptr{SDL_Texture}, rect::Ptr{SDL_Rect}, pixels::Ptr{Cvoid}, pitch::Cint
    )::Bool
end

# SDL3/SDL_video.h
function SDL_CreateWindow(title, w, h, flags)
    return @ccall libSDL3.SDL_CreateWindow(
        title::Cstring, w::Cint, h::Cint, flags::SDL_WindowFlags
    )::Ptr{SDL_Window}
end
function SDL_CreateWindowWithProperties(props)
    return @ccall libSDL3.SDL_CreateWindowWithProperties(
        props::SDL_PropertiesID
    )::Ptr{SDL_Window}
end
SDL_DestroyWindow(window) = @ccall libSDL3.SDL_DestroyWindow(window::Ptr{SDL_Window})::Cvoid
SDL_DisableScreenSaver() = @ccall libSDL3.SDL_DisableScreenSaver()::Bool
SDL_EnableScreenSaver() = @ccall libSDL3.SDL_EnableScreenSaver()::Bool
SDL_GetCurrentVideoDriver() = @ccall libSDL3.SDL_GetCurrentVideoDriver()::Cstring
function SDL_GetDisplayBounds(displayID, rect)
    return @ccall libSDL3.SDL_GetDisplayBounds(
        displayID::SDL_DisplayID, rect::Ptr{SDL_Rect}
    )::Bool
end
function SDL_GetDisplayContentScale(displayID)
    return @ccall libSDL3.SDL_GetDisplayContentScale(displayID::SDL_DisplayID)::Cfloat
end
function SDL_GetDisplayForPoint(point)
    return @ccall libSDL3.SDL_GetDisplayForPoint(point::Ptr{SDL_Point})::SDL_DisplayID
end
function SDL_GetDisplayForWindow(window)
    return @ccall libSDL3.SDL_GetDisplayForWindow(window::Ptr{SDL_Window})::SDL_DisplayID
end
function SDL_GetDisplayName(displayID)
    return @ccall libSDL3.SDL_GetDisplayName(displayID::SDL_DisplayID)::Cstring
end
function SDL_GetDisplayUsableBounds(displayID, rect)
    return @ccall libSDL3.SDL_GetDisplayUsableBounds(
        displayID::SDL_DisplayID, rect::Ptr{SDL_Rect}
    )::Bool
end
function SDL_GetDisplays(count)
    return @ccall libSDL3.SDL_GetDisplays(count::Ptr{Cint})::Ptr{SDL_DisplayID}
end
SDL_GetPrimaryDisplay() = @ccall libSDL3.SDL_GetPrimaryDisplay()::SDL_DisplayID
SDL_GetSystemTheme() = @ccall libSDL3.SDL_GetSystemTheme()::SDL_SystemTheme
function SDL_GetWindowFlags(window)
    return @ccall libSDL3.SDL_GetWindowFlags(window::Ptr{SDL_Window})::SDL_WindowFlags
end
function SDL_GetWindowFromID(id)
    return @ccall libSDL3.SDL_GetWindowFromID(id::SDL_WindowID)::Ptr{SDL_Window}
end
function SDL_GetWindowID(window)
    return @ccall libSDL3.SDL_GetWindowID(window::Ptr{SDL_Window})::SDL_WindowID
end
function SDL_GetWindowParent(window)
    return @ccall libSDL3.SDL_GetWindowParent(window::Ptr{SDL_Window})::Ptr{SDL_Window}
end
function SDL_GetWindowPixelDensity(window)
    return @ccall libSDL3.SDL_GetWindowPixelDensity(window::Ptr{SDL_Window})::Cfloat
end
function SDL_GetWindowPosition(window, x, y)
    return @ccall libSDL3.SDL_GetWindowPosition(
        window::Ptr{SDL_Window}, x::Ptr{Cint}, y::Ptr{Cint}
    )::Bool
end
function SDL_GetWindowProperties(window)
    return @ccall libSDL3.SDL_GetWindowProperties(window::Ptr{SDL_Window})::SDL_PropertiesID
end
function SDL_GetWindowSize(window, w, h)
    return @ccall libSDL3.SDL_GetWindowSize(
        window::Ptr{SDL_Window}, w::Ptr{Cint}, h::Ptr{Cint}
    )::Bool
end
function SDL_GetWindowSizeInPixels(window, w, h)
    return @ccall libSDL3.SDL_GetWindowSizeInPixels(
        window::Ptr{SDL_Window}, w::Ptr{Cint}, h::Ptr{Cint}
    )::Bool
end
SDL_RaiseWindow(window) = @ccall libSDL3.SDL_RaiseWindow(window::Ptr{SDL_Window})::Bool
function SDL_SetWindowFullscreen(window, fullscreen)
    return @ccall libSDL3.SDL_SetWindowFullscreen(
        window::Ptr{SDL_Window}, fullscreen::Bool
    )::Bool
end
function SDL_SetWindowPosition(window, x, y)
    return @ccall libSDL3.SDL_SetWindowPosition(
        window::Ptr{SDL_Window}, x::Cint, y::Cint
    )::Bool
end
function SDL_SetWindowSize(window, w, h)
    return @ccall libSDL3.SDL_SetWindowSize(window::Ptr{SDL_Window}, w::Cint, h::Cint)::Bool
end
function SDL_SetWindowTitle(window, title)
    return @ccall libSDL3.SDL_SetWindowTitle(window::Ptr{SDL_Window}, title::Cstring)::Bool
end
SDL_ShowWindow(window) = @ccall libSDL3.SDL_ShowWindow(window::Ptr{SDL_Window})::Bool

# SDL3/SDL_init.h
function SDL_GetAppMetadataProperty(name)
    return @ccall libSDL3.SDL_GetAppMetadataProperty(name::Cstring)::Cstring
end
SDL_Init(flags) = @ccall libSDL3.SDL_Init(flags::SDL_InitFlags)::Bool
SDL_InitSubSystem(flags) = @ccall libSDL3.SDL_InitSubSystem(flags::SDL_InitFlags)::Bool
SDL_IsMainThread() = @ccall libSDL3.SDL_IsMainThread()::Bool
function SDL_RunOnMainThread(callback, userdata, wait_complete)
    return @ccall gc_safe = true libSDL3.SDL_RunOnMainThread(
        callback::Ptr{Cvoid}, userdata::Ptr{Cvoid}, wait_complete::Bool
    )::Bool
end
function SDL_SetAppMetadataProperty(name, value)
    return @ccall libSDL3.SDL_SetAppMetadataProperty(name::Cstring, value::Cstring)::Bool
end
SDL_WasInit(flags) = @ccall libSDL3.SDL_WasInit(flags::SDL_InitFlags)::SDL_InitFlags

# SDL3/SDL_clipboard.h
function SDL_GetClipboardData(mime_type, size)
    return @ccall libSDL3.SDL_GetClipboardData(
        mime_type::Cstring, size::Ptr{Csize_t}
    )::Ptr{Cvoid}
end
function SDL_GetClipboardMimeTypes(num_mime_types)
    return @ccall libSDL3.SDL_GetClipboardMimeTypes(
        num_mime_types::Ptr{Csize_t}
    )::Ptr{Cstring}
end
SDL_GetClipboardText() = @ccall libSDL3.SDL_GetClipboardText()::Cstring
SDL_GetPrimarySelectionText() = @ccall libSDL3.SDL_GetPrimarySelectionText()::Cstring
function SDL_HasClipboardData(mime_type)
    return @ccall libSDL3.SDL_HasClipboardData(mime_type::Cstring)::Bool
end
SDL_HasPrimarySelectionText() = @ccall libSDL3.SDL_HasPrimarySelectionText()::Bool
function SDL_SetClipboardData(callback, cleanup, userdata, mime_types, num_mime_types)
    return @ccall libSDL3.SDL_SetClipboardData(
        callback::Ptr{Cvoid}, cleanup::Ptr{Cvoid}, userdata::Ptr{Cvoid},
        mime_types::Ptr{Cstring}, num_mime_types::Csize_t
    )::Bool
end
SDL_SetClipboardText(text) = @ccall libSDL3.SDL_SetClipboardText(text::Cstring)::Bool
function SDL_SetPrimarySelectionText(text)
    return @ccall libSDL3.SDL_SetPrimarySelectionText(text::Cstring)::Bool
end

# SDL3/SDL_error.h
SDL_GetError() = @ccall libSDL3.SDL_GetError()::Cstring
SDL_OutOfMemory() = @ccall libSDL3.SDL_OutOfMemory()::Bool

# SDL3/SDL_keyboard.h
function SDL_GetKeyFromScancode(scancode, modstate, key_event)
    return @ccall libSDL3.SDL_GetKeyFromScancode(
        scancode::SDL_Scancode, modstate::SDL_Keymod, key_event::Bool
    )::SDL_Keycode
end
SDL_GetKeyboardFocus() = @ccall libSDL3.SDL_GetKeyboardFocus()::Ptr{SDL_Window}
function SDL_GetKeyboardState(numkeys)
    return @ccall libSDL3.SDL_GetKeyboardState(numkeys::Ptr{Cint})::Ptr{Bool}
end
SDL_GetModState() = @ccall libSDL3.SDL_GetModState()::SDL_Keymod
function SDL_GetScancodeFromKey(key, modstate)
    return @ccall libSDL3.SDL_GetScancodeFromKey(
        key::SDL_Keycode, modstate::Ptr{SDL_Keymod}
    )::SDL_Scancode
end
function SDL_GetScancodeFromName(name)
    return @ccall libSDL3.SDL_GetScancodeFromName(name::Cstring)::SDL_Scancode
end
SDL_HasScreenKeyboardSupport() = @ccall libSDL3.SDL_HasScreenKeyboardSupport()::Bool
function SDL_ScreenKeyboardShown(window)
    return @ccall libSDL3.SDL_ScreenKeyboardShown(window::Ptr{SDL_Window})::Bool
end
function SDL_StartTextInput(window)
    return @ccall libSDL3.SDL_StartTextInput(window::Ptr{SDL_Window})::Bool
end
SDL_StopTextInput(window) = @ccall libSDL3.SDL_StopTextInput(window::Ptr{SDL_Window})::Bool
function SDL_TextInputActive(window)
    return @ccall libSDL3.SDL_TextInputActive(window::Ptr{SDL_Window})::Bool
end

# SDL3/SDL_pixels.h
function SDL_GetPixelFormatDetails(format)
    return @ccall libSDL3.SDL_GetPixelFormatDetails(
        format::SDL_PixelFormat
    )::Ptr{SDL_PixelFormatDetails}
end
function SDL_GetPixelFormatName(format)
    return @ccall libSDL3.SDL_GetPixelFormatName(format::SDL_PixelFormat)::Cstring
end
function SDL_GetRGBA(pixelvalue, format, palette, r, g, b, a)
    return @ccall libSDL3.SDL_GetRGBA(
        pixelvalue::UInt32, format::Ptr{SDL_PixelFormatDetails}, palette::Ptr{SDL_Palette},
        r::Ptr{UInt8}, g::Ptr{UInt8}, b::Ptr{UInt8}, a::Ptr{UInt8}
    )::Cvoid
end
function SDL_MapRGBA(format, palette, r, g, b, a)
    return @ccall libSDL3.SDL_MapRGBA(
        format::Ptr{SDL_PixelFormatDetails}, palette::Ptr{SDL_Palette}, r::UInt8, g::UInt8,
        b::UInt8, a::UInt8
    )::UInt32
end

# SDL3/SDL_power.h
function SDL_GetPowerInfo(seconds, percent)
    return @ccall libSDL3.SDL_GetPowerInfo(
        seconds::Ptr{Cint}, percent::Ptr{Cint}
    )::SDL_PowerState
end

# SDL3/SDL_locale.h
function SDL_GetPreferredLocales(count)
    return @ccall libSDL3.SDL_GetPreferredLocales(count::Ptr{Cint})::Ptr{Ptr{SDL_Locale}}
end

# SDL3/SDL_rect.h
function SDL_GetRectIntersection(A, B, result)
    return @ccall libSDL3.SDL_GetRectIntersection(
        A::Ptr{SDL_Rect}, B::Ptr{SDL_Rect}, result::Ptr{SDL_Rect}
    )::Bool
end
function SDL_GetRectIntersectionFloat(A, B, result)
    return @ccall libSDL3.SDL_GetRectIntersectionFloat(
        A::Ptr{SDL_FRect}, B::Ptr{SDL_FRect}, result::Ptr{SDL_FRect}
    )::Bool
end

# SDL3/SDL_touch.h
function SDL_GetTouchDeviceName(touchID)
    return @ccall libSDL3.SDL_GetTouchDeviceName(touchID::SDL_TouchID)::Cstring
end

# SDL3/SDL_version.h
SDL_GetVersion() = @ccall libSDL3.SDL_GetVersion()::Cint

# SDL3/SDL_dialog.h; `filters` and what they point to stay as they are until the callback ran, SDL does not copy them
function SDL_ShowOpenFileDialog(
    callback, userdata, window, filters, nfilters, default_location, allow_many
)
    return @ccall libSDL3.SDL_ShowOpenFileDialog(
        callback::Ptr{Cvoid}, userdata::Ptr{Cvoid}, window::Ptr{SDL_Window},
        filters::Ptr{Cvoid}, nfilters::Cint,
        default_location::Cstring, allow_many::Bool
    )::Cvoid
end
function SDL_ShowSaveFileDialog(
    callback, userdata, window, filters, nfilters, default_location
)
    return @ccall libSDL3.SDL_ShowSaveFileDialog(
        callback::Ptr{Cvoid}, userdata::Ptr{Cvoid}, window::Ptr{SDL_Window},
        filters::Ptr{Cvoid}, nfilters::Cint,
        default_location::Cstring
    )::Cvoid
end
function SDL_ShowOpenFolderDialog(callback, userdata, window, default_location, allow_many)
    return @ccall libSDL3.SDL_ShowOpenFolderDialog(
        callback::Ptr{Cvoid}, userdata::Ptr{Cvoid}, window::Ptr{SDL_Window},
        default_location::Cstring, allow_many::Bool
    )::Cvoid
end

# SDL3/SDL_misc.h
SDL_OpenURL(url) = @ccall libSDL3.SDL_OpenURL(url::Cstring)::Bool

# SDL3/SDL_hints.h
SDL_SetHint(name, value) = @ccall libSDL3.SDL_SetHint(name::Cstring, value::Cstring)::Bool

# SDL3/SDL_messagebox.h
function SDL_ShowMessageBox(messageboxdata, buttonid)
    return @ccall gc_safe = true libSDL3.SDL_ShowMessageBox(
        messageboxdata::Ptr{SDL_MessageBoxData}, buttonid::Ptr{Cint}
    )::Bool
end

# SDL3/SDL_thread.h
"`gc_safe`: it joins the timer thread, whose callbacks run Julia code."
SDL_Quit() = @ccall gc_safe = true libSDL3.SDL_Quit()::Cvoid
function SDL_WaitThread(thread, status)
    return @ccall gc_safe = true libSDL3.SDL_WaitThread(
        thread::Ptr{SDL_Thread}, status::Ptr{Cint}
    )::Cvoid
end

# SDL3/SDL_stdinc.h
function SDL_calloc(nmemb, size)
    return @ccall libSDL3.SDL_calloc(nmemb::Csize_t, size::Csize_t)::Ptr{Cvoid}
end
SDL_free(mem) = @ccall libSDL3.SDL_free(mem::Ptr{Cvoid})::Cvoid
SDL_getenv(name) = @ccall libSDL3.SDL_getenv(name::Cstring)::Cstring
SDL_lroundf(x) = @ccall libSDL3.SDL_lroundf(x::Cfloat)::Clong
SDL_malloc(size) = @ccall libSDL3.SDL_malloc(size::Csize_t)::Ptr{Cvoid}
function SDL_realloc(mem, size)
    return @ccall libSDL3.SDL_realloc(mem::Ptr{Cvoid}, size::Csize_t)::Ptr{Cvoid}
end
function SDL_setenv_unsafe(name, value, overwrite)
    return @ccall libSDL3.SDL_setenv_unsafe(
        name::Cstring, value::Cstring, overwrite::Cint
    )::Cint
end
function SDL_strcasecmp(str1, str2)
    return @ccall libSDL3.SDL_strcasecmp(str1::Cstring, str2::Cstring)::Cint
end
SDL_strdup(str) = @ccall libSDL3.SDL_strdup(str::Cstring)::Cstring
function SDL_strlcpy(dst, src, maxlen)
    return @ccall libSDL3.SDL_strlcpy(dst::Cstring, src::Cstring, maxlen::Csize_t)::Csize_t
end
SDL_strrchr(str, c) = @ccall libSDL3.SDL_strrchr(str::Cstring, c::Cint)::Cstring

# cairo/cairo.h
function cairo_arc(cr, xc, yc, radius, angle1, angle2)
    return @ccall libcairo.cairo_arc(
        cr::Ptr{cairo_t}, xc::Cdouble, yc::Cdouble, radius::Cdouble, angle1::Cdouble,
        angle2::Cdouble
    )::Cvoid
end
function cairo_arc_negative(cr, xc, yc, radius, angle1, angle2)
    return @ccall libcairo.cairo_arc_negative(
        cr::Ptr{cairo_t}, xc::Cdouble, yc::Cdouble, radius::Cdouble, angle1::Cdouble,
        angle2::Cdouble
    )::Cvoid
end
cairo_clip(cr) = @ccall libcairo.cairo_clip(cr::Ptr{cairo_t})::Cvoid
cairo_clip_preserve(cr) = @ccall libcairo.cairo_clip_preserve(cr::Ptr{cairo_t})::Cvoid
cairo_close_path(cr) = @ccall libcairo.cairo_close_path(cr::Ptr{cairo_t})::Cvoid
function cairo_copy_path_flat(cr)
    return @ccall libcairo.cairo_copy_path_flat(cr::Ptr{cairo_t})::Ptr{cairo_path_t}
end
function cairo_create(target)
    return @ccall libcairo.cairo_create(target::Ptr{cairo_surface_t})::Ptr{cairo_t}
end
function cairo_curve_to(cr, x1, y1, x2, y2, x3, y3)
    return @ccall libcairo.cairo_curve_to(
        cr::Ptr{cairo_t}, x1::Cdouble, y1::Cdouble, x2::Cdouble, y2::Cdouble, x3::Cdouble,
        y3::Cdouble
    )::Cvoid
end
cairo_destroy(cr) = @ccall libcairo.cairo_destroy(cr::Ptr{cairo_t})::Cvoid
cairo_font_options_create() =
    @ccall libcairo.cairo_font_options_create()::Ptr{cairo_font_options_t}
function cairo_font_options_destroy(options)
    return @ccall libcairo.cairo_font_options_destroy(
        options::Ptr{cairo_font_options_t}
    )::Cvoid
end
function cairo_font_options_hash(options)
    return @ccall libcairo.cairo_font_options_hash(
        options::Ptr{cairo_font_options_t}
    )::Culong
end
function cairo_font_options_merge(options, other)
    return @ccall libcairo.cairo_font_options_merge(
        options::Ptr{cairo_font_options_t}, other::Ptr{cairo_font_options_t}
    )::Cvoid
end
function cairo_get_font_options(cr, options)
    return @ccall libcairo.cairo_get_font_options(
        cr::Ptr{cairo_t}, options::Ptr{cairo_font_options_t}
    )::Cvoid
end
function cairo_surface_get_font_options(surface, options)
    return @ccall libcairo.cairo_surface_get_font_options(
        surface::Ptr{cairo_surface_t}, options::Ptr{cairo_font_options_t}
    )::Cvoid
end
cairo_fill(cr) = @ccall libcairo.cairo_fill(cr::Ptr{cairo_t})::Cvoid
function cairo_fill_extents(cr, x1, y1, x2, y2)
    return @ccall libcairo.cairo_fill_extents(
        cr::Ptr{cairo_t}, x1::Ptr{Cdouble}, y1::Ptr{Cdouble}, x2::Ptr{Cdouble},
        y2::Ptr{Cdouble}
    )::Cvoid
end
cairo_fill_preserve(cr) = @ccall libcairo.cairo_fill_preserve(cr::Ptr{cairo_t})::Cvoid
function cairo_get_target(cr)
    return @ccall libcairo.cairo_get_target(cr::Ptr{cairo_t})::Ptr{cairo_surface_t}
end
function cairo_get_matrix(cr, matrix)
    return @ccall libcairo.cairo_get_matrix(
        cr::Ptr{cairo_t}, matrix::Ptr{cairo_matrix_t}
    )::Cvoid
end
function cairo_get_operator(cr)
    return @ccall libcairo.cairo_get_operator(cr::Ptr{cairo_t})::cairo_operator_t
end
function cairo_get_source(cr)
    return @ccall libcairo.cairo_get_source(cr::Ptr{cairo_t})::Ptr{cairo_pattern_t}
end
function cairo_has_current_point(cr)
    return @ccall libcairo.cairo_has_current_point(cr::Ptr{cairo_t})::Cint
end
cairo_identity_matrix(cr) = @ccall libcairo.cairo_identity_matrix(cr::Ptr{cairo_t})::Cvoid
function cairo_image_surface_create(format, width, height)
    return @ccall libcairo.cairo_image_surface_create(
        format::cairo_format_t, width::Cint, height::Cint
    )::Ptr{cairo_surface_t}
end
function cairo_image_surface_create_for_data(data, format, width, height, stride)
    return @ccall libcairo.cairo_image_surface_create_for_data(
        data::Ptr{UInt8}, format::cairo_format_t, width::Cint, height::Cint, stride::Cint
    )::Ptr{cairo_surface_t}
end
function cairo_image_surface_get_data(surface)
    return @ccall libcairo.cairo_image_surface_get_data(
        surface::Ptr{cairo_surface_t}
    )::Ptr{UInt8}
end
function cairo_image_surface_get_format(surface)
    return @ccall libcairo.cairo_image_surface_get_format(
        surface::Ptr{cairo_surface_t}
    )::cairo_format_t
end
function cairo_image_surface_get_height(surface)
    return @ccall libcairo.cairo_image_surface_get_height(
        surface::Ptr{cairo_surface_t}
    )::Cint
end
function cairo_image_surface_get_stride(surface)
    return @ccall libcairo.cairo_image_surface_get_stride(
        surface::Ptr{cairo_surface_t}
    )::Cint
end
function cairo_image_surface_get_width(surface)
    return @ccall libcairo.cairo_image_surface_get_width(
        surface::Ptr{cairo_surface_t}
    )::Cint
end
function cairo_in_fill(cr, x, y)
    return @ccall libcairo.cairo_in_fill(cr::Ptr{cairo_t}, x::Cdouble, y::Cdouble)::Cint
end
function cairo_in_stroke(cr, x, y)
    return @ccall libcairo.cairo_in_stroke(cr::Ptr{cairo_t}, x::Cdouble, y::Cdouble)::Cint
end
function cairo_line_to(cr, x, y)
    return @ccall libcairo.cairo_line_to(cr::Ptr{cairo_t}, x::Cdouble, y::Cdouble)::Cvoid
end
function cairo_mask_surface(cr, surface, surface_x, surface_y)
    return @ccall libcairo.cairo_mask_surface(
        cr::Ptr{cairo_t}, surface::Ptr{cairo_surface_t}, surface_x::Cdouble,
        surface_y::Cdouble
    )::Cvoid
end
function cairo_matrix_init(matrix, xx, yx, xy, yy, x0, y0)
    return @ccall libcairo.cairo_matrix_init(
        matrix::Ptr{cairo_matrix_t}, xx::Cdouble, yx::Cdouble, xy::Cdouble, yy::Cdouble,
        x0::Cdouble, y0::Cdouble
    )::Cvoid
end
function cairo_matrix_init_translate(matrix, tx, ty)
    return @ccall libcairo.cairo_matrix_init_translate(
        matrix::Ptr{cairo_matrix_t}, tx::Cdouble, ty::Cdouble
    )::Cvoid
end
function cairo_matrix_invert(matrix)
    return @ccall libcairo.cairo_matrix_invert(matrix::Ptr{cairo_matrix_t})::cairo_status_t
end
function cairo_mesh_pattern_begin_patch(pattern)
    return @ccall libcairo.cairo_mesh_pattern_begin_patch(
        pattern::Ptr{cairo_pattern_t}
    )::Cvoid
end
function cairo_mesh_pattern_end_patch(pattern)
    return @ccall libcairo.cairo_mesh_pattern_end_patch(
        pattern::Ptr{cairo_pattern_t}
    )::Cvoid
end
function cairo_mesh_pattern_line_to(pattern, x, y)
    return @ccall libcairo.cairo_mesh_pattern_line_to(
        pattern::Ptr{cairo_pattern_t}, x::Cdouble, y::Cdouble
    )::Cvoid
end
function cairo_mesh_pattern_move_to(pattern, x, y)
    return @ccall libcairo.cairo_mesh_pattern_move_to(
        pattern::Ptr{cairo_pattern_t}, x::Cdouble, y::Cdouble
    )::Cvoid
end
function cairo_mesh_pattern_set_corner_color_rgba(
    pattern, corner_num, red, green, blue, alpha
)
    return @ccall libcairo.cairo_mesh_pattern_set_corner_color_rgba(
        pattern::Ptr{cairo_pattern_t}, corner_num::Cuint, red::Cdouble, green::Cdouble,
        blue::Cdouble, alpha::Cdouble
    )::Cvoid
end
function cairo_move_to(cr, x, y)
    return @ccall libcairo.cairo_move_to(cr::Ptr{cairo_t}, x::Cdouble, y::Cdouble)::Cvoid
end
cairo_new_path(cr) = @ccall libcairo.cairo_new_path(cr::Ptr{cairo_t})::Cvoid
cairo_new_sub_path(cr) = @ccall libcairo.cairo_new_sub_path(cr::Ptr{cairo_t})::Cvoid
cairo_paint(cr) = @ccall libcairo.cairo_paint(cr::Ptr{cairo_t})::Cvoid
function cairo_paint_with_alpha(cr, alpha)
    return @ccall libcairo.cairo_paint_with_alpha(cr::Ptr{cairo_t}, alpha::Cdouble)::Cvoid
end
function cairo_path_destroy(path)
    return @ccall libcairo.cairo_path_destroy(path::Ptr{cairo_path_t})::Cvoid
end
function cairo_path_extents(cr, x1, y1, x2, y2)
    return @ccall libcairo.cairo_path_extents(
        cr::Ptr{cairo_t}, x1::Ptr{Cdouble}, y1::Ptr{Cdouble}, x2::Ptr{Cdouble},
        y2::Ptr{Cdouble}
    )::Cvoid
end
function cairo_pattern_add_color_stop_rgba(pattern, offset, red, green, blue, alpha)
    return @ccall libcairo.cairo_pattern_add_color_stop_rgba(
        pattern::Ptr{cairo_pattern_t}, offset::Cdouble, red::Cdouble, green::Cdouble,
        blue::Cdouble, alpha::Cdouble
    )::Cvoid
end
function cairo_pattern_create_for_surface(surface)
    return @ccall libcairo.cairo_pattern_create_for_surface(
        surface::Ptr{cairo_surface_t}
    )::Ptr{cairo_pattern_t}
end
function cairo_pattern_create_linear(x0, y0, x1, y1)
    return @ccall libcairo.cairo_pattern_create_linear(
        x0::Cdouble, y0::Cdouble, x1::Cdouble, y1::Cdouble
    )::Ptr{cairo_pattern_t}
end
function cairo_pattern_create_mesh()
    return @ccall libcairo.cairo_pattern_create_mesh()::Ptr{cairo_pattern_t}
end
function cairo_pattern_create_radial(cx0, cy0, radius0, cx1, cy1, radius1)
    return @ccall libcairo.cairo_pattern_create_radial(
        cx0::Cdouble, cy0::Cdouble, radius0::Cdouble, cx1::Cdouble, cy1::Cdouble,
        radius1::Cdouble
    )::Ptr{cairo_pattern_t}
end
function cairo_pattern_destroy(pattern)
    return @ccall libcairo.cairo_pattern_destroy(pattern::Ptr{cairo_pattern_t})::Cvoid
end
function cairo_pattern_set_extend(pattern, extend)
    return @ccall libcairo.cairo_pattern_set_extend(
        pattern::Ptr{cairo_pattern_t}, extend::cairo_extend_t
    )::Cvoid
end
function cairo_pattern_set_filter(pattern, filter)
    return @ccall libcairo.cairo_pattern_set_filter(
        pattern::Ptr{cairo_pattern_t}, filter::cairo_filter_t
    )::Cvoid
end
function cairo_pattern_set_matrix(pattern, matrix)
    return @ccall libcairo.cairo_pattern_set_matrix(
        pattern::Ptr{cairo_pattern_t}, matrix::Ptr{cairo_matrix_t}
    )::Cvoid
end
function cairo_pop_group_to_source(cr)
    return @ccall libcairo.cairo_pop_group_to_source(cr::Ptr{cairo_t})::Cvoid
end
cairo_push_group(cr) = @ccall libcairo.cairo_push_group(cr::Ptr{cairo_t})::Cvoid
function cairo_recording_surface_create(content, extents)
    return @ccall libcairo.cairo_recording_surface_create(
        content::cairo_content_t, extents::Ptr{cairo_rectangle_t}
    )::Ptr{cairo_surface_t}
end
function cairo_rectangle(cr, x, y, width, height)
    return @ccall libcairo.cairo_rectangle(
        cr::Ptr{cairo_t}, x::Cdouble, y::Cdouble, width::Cdouble, height::Cdouble
    )::Cvoid
end
function cairo_rel_line_to(cr, dx, dy)
    return @ccall libcairo.cairo_rel_line_to(
        cr::Ptr{cairo_t}, dx::Cdouble, dy::Cdouble
    )::Cvoid
end
function cairo_rel_move_to(cr, dx, dy)
    return @ccall libcairo.cairo_rel_move_to(
        cr::Ptr{cairo_t}, dx::Cdouble, dy::Cdouble
    )::Cvoid
end
cairo_reset_clip(cr) = @ccall libcairo.cairo_reset_clip(cr::Ptr{cairo_t})::Cvoid
cairo_restore(cr) = @ccall libcairo.cairo_restore(cr::Ptr{cairo_t})::Cvoid
function cairo_rotate(cr, angle)
    return @ccall libcairo.cairo_rotate(cr::Ptr{cairo_t}, angle::Cdouble)::Cvoid
end
cairo_save(cr) = @ccall libcairo.cairo_save(cr::Ptr{cairo_t})::Cvoid
function cairo_scale(cr, sx, sy)
    return @ccall libcairo.cairo_scale(cr::Ptr{cairo_t}, sx::Cdouble, sy::Cdouble)::Cvoid
end
function cairo_set_antialias(cr, antialias)
    return @ccall libcairo.cairo_set_antialias(
        cr::Ptr{cairo_t}, antialias::cairo_antialias_t
    )::Cvoid
end
function cairo_set_dash(cr, dashes, num_dashes, offset)
    return @ccall libcairo.cairo_set_dash(
        cr::Ptr{cairo_t}, dashes::Ptr{Cdouble}, num_dashes::Cint, offset::Cdouble
    )::Cvoid
end
function cairo_set_fill_rule(cr, fill_rule)
    return @ccall libcairo.cairo_set_fill_rule(
        cr::Ptr{cairo_t}, fill_rule::cairo_fill_rule_t
    )::Cvoid
end
function cairo_set_line_cap(cr, line_cap)
    return @ccall libcairo.cairo_set_line_cap(
        cr::Ptr{cairo_t}, line_cap::cairo_line_cap_t
    )::Cvoid
end
function cairo_set_line_join(cr, line_join)
    return @ccall libcairo.cairo_set_line_join(
        cr::Ptr{cairo_t}, line_join::cairo_line_join_t
    )::Cvoid
end
function cairo_set_line_width(cr, width)
    return @ccall libcairo.cairo_set_line_width(cr::Ptr{cairo_t}, width::Cdouble)::Cvoid
end
function cairo_set_matrix(cr, matrix)
    return @ccall libcairo.cairo_set_matrix(
        cr::Ptr{cairo_t}, matrix::Ptr{cairo_matrix_t}
    )::Cvoid
end
function cairo_set_miter_limit(cr, limit)
    return @ccall libcairo.cairo_set_miter_limit(cr::Ptr{cairo_t}, limit::Cdouble)::Cvoid
end
function cairo_set_operator(cr, op)
    return @ccall libcairo.cairo_set_operator(cr::Ptr{cairo_t}, op::cairo_operator_t)::Cvoid
end
function cairo_set_source(cr, source)
    return @ccall libcairo.cairo_set_source(
        cr::Ptr{cairo_t}, source::Ptr{cairo_pattern_t}
    )::Cvoid
end
function cairo_set_source_rgb(cr, red, green, blue)
    return @ccall libcairo.cairo_set_source_rgb(
        cr::Ptr{cairo_t}, red::Cdouble, green::Cdouble, blue::Cdouble
    )::Cvoid
end
function cairo_set_source_rgba(cr, red, green, blue, alpha)
    return @ccall libcairo.cairo_set_source_rgba(
        cr::Ptr{cairo_t}, red::Cdouble, green::Cdouble, blue::Cdouble, alpha::Cdouble
    )::Cvoid
end
function cairo_set_source_surface(cr, surface, x, y)
    return @ccall libcairo.cairo_set_source_surface(
        cr::Ptr{cairo_t}, surface::Ptr{cairo_surface_t}, x::Cdouble, y::Cdouble
    )::Cvoid
end
cairo_show_page(cr) = @ccall libcairo.cairo_show_page(cr::Ptr{cairo_t})::Cvoid
cairo_status(cr) = @ccall libcairo.cairo_status(cr::Ptr{cairo_t})::cairo_status_t
function cairo_status_to_string(status)
    return @ccall libcairo.cairo_status_to_string(status::cairo_status_t)::Cstring
end
cairo_stroke(cr) = @ccall libcairo.cairo_stroke(cr::Ptr{cairo_t})::Cvoid
function cairo_stroke_extents(cr, x1, y1, x2, y2)
    return @ccall libcairo.cairo_stroke_extents(
        cr::Ptr{cairo_t}, x1::Ptr{Cdouble}, y1::Ptr{Cdouble}, x2::Ptr{Cdouble},
        y2::Ptr{Cdouble}
    )::Cvoid
end
cairo_stroke_preserve(cr) = @ccall libcairo.cairo_stroke_preserve(cr::Ptr{cairo_t})::Cvoid
function cairo_surface_create_for_rectangle(target, x, y, width, height)
    return @ccall libcairo.cairo_surface_create_for_rectangle(
        target::Ptr{cairo_surface_t}, x::Cdouble, y::Cdouble, width::Cdouble,
        height::Cdouble
    )::Ptr{cairo_surface_t}
end
function cairo_surface_destroy(surface)
    return @ccall libcairo.cairo_surface_destroy(surface::Ptr{cairo_surface_t})::Cvoid
end
function cairo_surface_finish(surface)
    return @ccall libcairo.cairo_surface_finish(surface::Ptr{cairo_surface_t})::Cvoid
end
function cairo_surface_flush(surface)
    return @ccall libcairo.cairo_surface_flush(surface::Ptr{cairo_surface_t})::Cvoid
end
function cairo_surface_mark_dirty(surface)
    return @ccall libcairo.cairo_surface_mark_dirty(surface::Ptr{cairo_surface_t})::Cvoid
end
function cairo_surface_set_device_scale(surface, x_scale, y_scale)
    return @ccall libcairo.cairo_surface_set_device_scale(
        surface::Ptr{cairo_surface_t}, x_scale::Cdouble, y_scale::Cdouble
    )::Cvoid
end
function cairo_surface_status(surface)
    return @ccall libcairo.cairo_surface_status(
        surface::Ptr{cairo_surface_t}
    )::cairo_status_t
end
function cairo_transform(cr, matrix)
    return @ccall libcairo.cairo_transform(
        cr::Ptr{cairo_t}, matrix::Ptr{cairo_matrix_t}
    )::Cvoid
end
function cairo_translate(cr, tx, ty)
    return @ccall libcairo.cairo_translate(
        cr::Ptr{cairo_t}, tx::Cdouble, ty::Cdouble
    )::Cvoid
end
function cairo_user_to_device_distance(cr, dx, dy)
    return @ccall libcairo.cairo_user_to_device_distance(
        cr::Ptr{cairo_t}, dx::Ptr{Cdouble}, dy::Ptr{Cdouble}
    )::Cvoid
end

# cairo/cairo-pdf.h
function cairo_pdf_surface_create(filename, width_in_points, height_in_points)
    return @ccall libcairo.cairo_pdf_surface_create(
        filename::Cstring, width_in_points::Cdouble, height_in_points::Cdouble
    )::Ptr{cairo_surface_t}
end

# cairo/cairo-svg.h
function cairo_svg_surface_create(filename, width_in_points, height_in_points)
    return @ccall libcairo.cairo_svg_surface_create(
        filename::Cstring, width_in_points::Cdouble, height_in_points::Cdouble
    )::Ptr{cairo_surface_t}
end
function cairo_svg_surface_create_for_stream(
    write_func, closure, width_in_points, height_in_points
)
    return @ccall libcairo.cairo_svg_surface_create_for_stream(
        write_func::Ptr{Cvoid}, closure::Ptr{Cvoid}, width_in_points::Cdouble,
        height_in_points::Cdouble
    )::Ptr{cairo_surface_t}
end
function cairo_svg_surface_set_document_unit(surface, unit)
    return @ccall libcairo.cairo_svg_surface_set_document_unit(
        surface::Ptr{cairo_surface_t}, unit::cairo_svg_unit_t
    )::Cvoid
end

# glib/gerror.h
g_clear_error(err) = @ccall libglib.g_clear_error(err::Ptr{Ptr{GError}})::Cvoid
g_error_free(error) = @ccall libglib.g_error_free(error::Ptr{GError})::Cvoid

# glib/gmem.h
g_malloc(n_bytes) = @ccall libglib.g_malloc(n_bytes::Culong)::Ptr{Cvoid}

# gobject/gobject.h
g_object_ref(object) = @ccall libgobject.g_object_ref(object::Ptr{Cvoid})::Ptr{Cvoid}
g_object_unref(object) = @ccall libgobject.g_object_unref(object::Ptr{Cvoid})::Cvoid

# glib/gslist.h
function g_slist_free_full(list, free_func)
    return @ccall libglib.g_slist_free_full(list::Ptr{GSList}, free_func::Ptr{Cvoid})::Cvoid
end

# glib/gstring.h
function g_string_append(string, val)
    return @ccall libglib.g_string_append(string::Ptr{GString}, val::Cstring)::Ptr{GString}
end
function g_string_append_len(string, val, len)
    return @ccall libglib.g_string_append_len(
        string::Ptr{GString}, val::Cstring, len::Clong
    )::Ptr{GString}
end
g_string_new(init) = @ccall libglib.g_string_new(init::Cstring)::Ptr{GString}

# glib/gstrfuncs.h
g_strndup(str, n) = @ccall libglib.g_strndup(str::Cstring, n::Culong)::Cstring

# glib/gunicode.h
g_unichar_isspace(c) = @ccall libglib.g_unichar_isspace(c::Cuint)::Cint
g_unichar_isupper(c) = @ccall libglib.g_unichar_isupper(c::Cuint)::Cint
g_unichar_tolower(c) = @ccall libglib.g_unichar_tolower(c::Cuint)::Cuint
g_utf8_get_char(p) = @ccall libglib.g_utf8_get_char(p::Cstring)::Cuint
function g_utf8_pointer_to_offset(str, pos)
    return @ccall libglib.g_utf8_pointer_to_offset(str::Cstring, pos::Cstring)::Clong
end

# pango/pango-attributes.h
function pango_attr_iterator_destroy(iterator)
    return @ccall libpango.pango_attr_iterator_destroy(
        iterator::Ptr{PangoAttrIterator}
    )::Cvoid
end
function pango_attr_iterator_get_font(iterator, desc, language, extra_attrs)
    return @ccall libpango.pango_attr_iterator_get_font(
        iterator::Ptr{PangoAttrIterator}, desc::Ptr{PangoFontDescription},
        language::Ptr{Ptr{PangoLanguage}}, extra_attrs::Ptr{Ptr{GSList}}
    )::Cvoid
end
function pango_attr_iterator_next(iterator)
    return @ccall libpango.pango_attr_iterator_next(iterator::Ptr{PangoAttrIterator})::Cint
end
function pango_attr_iterator_range(iterator, start, end_)
    return @ccall libpango.pango_attr_iterator_range(
        iterator::Ptr{PangoAttrIterator}, start::Ptr{Cint}, end_::Ptr{Cint}
    )::Cvoid
end
function pango_attr_list_copy(list)
    return @ccall libpango.pango_attr_list_copy(
        list::Ptr{PangoAttrList}
    )::Ptr{PangoAttrList}
end
function pango_attr_list_filter(list, func, data)
    return @ccall libpango.pango_attr_list_filter(
        list::Ptr{PangoAttrList}, func::Ptr{Cvoid}, data::Ptr{Cvoid}
    )::Ptr{PangoAttrList}
end
function pango_attr_list_get_iterator(list)
    return @ccall libpango.pango_attr_list_get_iterator(
        list::Ptr{PangoAttrList}
    )::Ptr{PangoAttrIterator}
end
function pango_attr_list_insert(list, attr)
    return @ccall libpango.pango_attr_list_insert(
        list::Ptr{PangoAttrList}, attr::Ptr{PangoAttribute}
    )::Cvoid
end
pango_attr_list_new() = @ccall libpango.pango_attr_list_new()::Ptr{PangoAttrList}
function pango_attr_list_unref(list)
    return @ccall libpango.pango_attr_list_unref(list::Ptr{PangoAttrList})::Cvoid
end
function pango_attr_underline_new(underline)
    return @ccall libpango.pango_attr_underline_new(
        underline::PangoUnderline
    )::Ptr{PangoAttribute}
end
function pango_attribute_destroy(attr)
    return @ccall libpango.pango_attribute_destroy(attr::Ptr{PangoAttribute})::Cvoid
end

# pango/pangocairo.h
function pango_cairo_context_set_resolution(context, dpi)
    return @ccall libpangocairo.pango_cairo_context_set_resolution(
        context::Ptr{PangoContext}, dpi::Cdouble
    )::Cvoid
end
function pango_cairo_font_map_get_default()
    return @ccall libpangocairo.pango_cairo_font_map_get_default()::Ptr{PangoFontMap}
end
function pango_cairo_show_layout(cr, layout)
    return @ccall libpangocairo.pango_cairo_show_layout(
        cr::Ptr{cairo_t}, layout::Ptr{PangoLayout}
    )::Cvoid
end
function pango_cairo_create_layout(cr)
    return @ccall libpangocairo.pango_cairo_create_layout(
        cr::Ptr{cairo_t}
    )::Ptr{PangoLayout}
end
function pango_cairo_update_context(cr, context)
    return @ccall libpangocairo.pango_cairo_update_context(
        cr::Ptr{cairo_t}, context::Ptr{PangoContext}
    )::Cvoid
end
function pango_context_get_serial(context)
    return @ccall libpango.pango_context_get_serial(context::Ptr{PangoContext})::Cuint
end
function pango_layout_get_context(layout)
    return @ccall libpango.pango_layout_get_context(
        layout::Ptr{PangoLayout}
    )::Ptr{PangoContext}
end
function pango_layout_get_font_description(layout)
    return @ccall libpango.pango_layout_get_font_description(
        layout::Ptr{PangoLayout}
    )::Ptr{PangoFontDescription}
end

# pango/pango-color.h
function pango_color_parse(color, spec)
    return @ccall libpango.pango_color_parse(color::Ptr{PangoColor}, spec::Cstring)::Cint
end

# pango/pango-coverage.h
function pango_coverage_get(coverage, index_)
    return @ccall libpango.pango_coverage_get(
        coverage::Ptr{PangoCoverage}, index_::Cint
    )::PangoCoverageLevel
end

# pango/pango-font.h
function pango_font_describe(font)
    return @ccall libpango.pango_font_describe(
        font::Ptr{PangoFont}
    )::Ptr{PangoFontDescription}
end
function pango_font_description_copy(desc)
    return @ccall libpango.pango_font_description_copy(
        desc::Ptr{PangoFontDescription}
    )::Ptr{PangoFontDescription}
end
function pango_font_description_equal(desc1, desc2)
    return @ccall libpango.pango_font_description_equal(
        desc1::Ptr{PangoFontDescription}, desc2::Ptr{PangoFontDescription}
    )::Cint
end
function pango_font_description_free(desc)
    return @ccall libpango.pango_font_description_free(
        desc::Ptr{PangoFontDescription}
    )::Cvoid
end
function pango_font_description_get_family(desc)
    return @ccall libpango.pango_font_description_get_family(
        desc::Ptr{PangoFontDescription}
    )::Cstring
end
function pango_font_description_get_size(desc)
    return @ccall libpango.pango_font_description_get_size(
        desc::Ptr{PangoFontDescription}
    )::Cint
end
function pango_font_description_get_size_is_absolute(desc)
    return @ccall libpango.pango_font_description_get_size_is_absolute(
        desc::Ptr{PangoFontDescription}
    )::Cint
end
function pango_font_description_get_style(desc)
    return @ccall libpango.pango_font_description_get_style(
        desc::Ptr{PangoFontDescription}
    )::PangoStyle
end
function pango_font_description_get_weight(desc)
    return @ccall libpango.pango_font_description_get_weight(
        desc::Ptr{PangoFontDescription}
    )::PangoWeight
end
function pango_font_description_new()
    return @ccall libpango.pango_font_description_new()::Ptr{PangoFontDescription}
end
function pango_font_description_set_family(desc, family)
    return @ccall libpango.pango_font_description_set_family(
        desc::Ptr{PangoFontDescription}, family::Cstring
    )::Cvoid
end
function pango_font_description_set_size(desc, size)
    return @ccall libpango.pango_font_description_set_size(
        desc::Ptr{PangoFontDescription}, size::Cint
    )::Cvoid
end
function pango_font_description_set_style(desc, style)
    return @ccall libpango.pango_font_description_set_style(
        desc::Ptr{PangoFontDescription}, style::PangoStyle
    )::Cvoid
end
function pango_font_description_set_weight(desc, weight)
    return @ccall libpango.pango_font_description_set_weight(
        desc::Ptr{PangoFontDescription}, weight::PangoWeight
    )::Cvoid
end
function pango_font_description_to_string(desc)
    return @ccall libpango.pango_font_description_to_string(
        desc::Ptr{PangoFontDescription}
    )::Cstring
end
function pango_font_face_describe(face)
    return @ccall libpango.pango_font_face_describe(
        face::Ptr{PangoFontFace}
    )::Ptr{PangoFontDescription}
end
function pango_font_face_get_face_name(face)
    return @ccall libpango.pango_font_face_get_face_name(face::Ptr{PangoFontFace})::Cstring
end
function pango_font_face_is_synthesized(face)
    return @ccall libpango.pango_font_face_is_synthesized(face::Ptr{PangoFontFace})::Cint
end
function pango_font_family_get_name(family)
    return @ccall libpango.pango_font_family_get_name(family::Ptr{PangoFontFamily})::Cstring
end
function pango_font_family_is_monospace(family)
    return @ccall libpango.pango_font_family_is_monospace(
        family::Ptr{PangoFontFamily}
    )::Cint
end
function pango_font_family_is_variable(family)
    return @ccall libpango.pango_font_family_is_variable(family::Ptr{PangoFontFamily})::Cint
end
function pango_font_family_list_faces(family, faces, n_faces)
    return @ccall libpango.pango_font_family_list_faces(
        family::Ptr{PangoFontFamily}, faces::Ptr{Ptr{Ptr{PangoFontFace}}},
        n_faces::Ptr{Cint}
    )::Cvoid
end
function pango_font_get_coverage(font, language)
    return @ccall libpango.pango_font_get_coverage(
        font::Ptr{PangoFont}, language::Ptr{PangoLanguage}
    )::Ptr{PangoCoverage}
end
function pango_font_get_glyph_extents(font, glyph, ink_rect, logical_rect)
    return @ccall libpango.pango_font_get_glyph_extents(
        font::Ptr{PangoFont}, glyph::Cuint, ink_rect::Ptr{PangoRectangle},
        logical_rect::Ptr{PangoRectangle}
    )::Cvoid
end
function pango_font_get_metrics(font, language)
    return @ccall libpango.pango_font_get_metrics(
        font::Ptr{PangoFont}, language::Ptr{PangoLanguage}
    )::Ptr{PangoFontMetrics}
end
function pango_font_has_char(font, wc)
    return @ccall libpango.pango_font_has_char(font::Ptr{PangoFont}, wc::Cuint)::Cint
end
function pango_font_metrics_get_ascent(metrics)
    return @ccall libpango.pango_font_metrics_get_ascent(
        metrics::Ptr{PangoFontMetrics}
    )::Cint
end
function pango_font_metrics_get_descent(metrics)
    return @ccall libpango.pango_font_metrics_get_descent(
        metrics::Ptr{PangoFontMetrics}
    )::Cint
end
function pango_font_metrics_get_strikethrough_position(metrics)
    return @ccall libpango.pango_font_metrics_get_strikethrough_position(
        metrics::Ptr{PangoFontMetrics}
    )::Cint
end
function pango_font_metrics_get_strikethrough_thickness(metrics)
    return @ccall libpango.pango_font_metrics_get_strikethrough_thickness(
        metrics::Ptr{PangoFontMetrics}
    )::Cint
end
function pango_font_metrics_get_underline_position(metrics)
    return @ccall libpango.pango_font_metrics_get_underline_position(
        metrics::Ptr{PangoFontMetrics}
    )::Cint
end
function pango_font_metrics_get_underline_thickness(metrics)
    return @ccall libpango.pango_font_metrics_get_underline_thickness(
        metrics::Ptr{PangoFontMetrics}
    )::Cint
end
function pango_font_metrics_unref(metrics)
    return @ccall libpango.pango_font_metrics_unref(metrics::Ptr{PangoFontMetrics})::Cvoid
end

# pango/pango-fontmap.h
function pango_font_map_create_context(fontmap)
    return @ccall libpango.pango_font_map_create_context(
        fontmap::Ptr{PangoFontMap}
    )::Ptr{PangoContext}
end
function pango_font_map_list_families(fontmap, families, n_families)
    return @ccall libpango.pango_font_map_list_families(
        fontmap::Ptr{PangoFontMap}, families::Ptr{Ptr{Ptr{PangoFontFamily}}},
        n_families::Ptr{Cint}
    )::Cvoid
end
function pango_font_map_load_font(fontmap, context, desc)
    return @ccall libpango.pango_font_map_load_font(
        fontmap::Ptr{PangoFontMap}, context::Ptr{PangoContext},
        desc::Ptr{PangoFontDescription}
    )::Ptr{PangoFont}
end
function pango_font_map_load_fontset(fontmap, context, desc, language)
    return @ccall libpango.pango_font_map_load_fontset(
        fontmap::Ptr{PangoFontMap}, context::Ptr{PangoContext},
        desc::Ptr{PangoFontDescription}, language::Ptr{PangoLanguage}
    )::Ptr{PangoFontset}
end

# pango/pango-fontset.h
function pango_fontset_foreach(fontset, func, data)
    return @ccall libpango.pango_fontset_foreach(
        fontset::Ptr{PangoFontset}, func::Ptr{Cvoid}, data::Ptr{Cvoid}
    )::Cvoid
end
function pango_fontset_get_font(fontset, wc)
    return @ccall libpango.pango_fontset_get_font(
        fontset::Ptr{PangoFontset}, wc::Cuint
    )::Ptr{PangoFont}
end

# pango/pango-glyph.h
function pango_glyph_string_free(string)
    return @ccall libpango.pango_glyph_string_free(string::Ptr{PangoGlyphString})::Cvoid
end
pango_glyph_string_new() = @ccall libpango.pango_glyph_string_new()::Ptr{PangoGlyphString}
function pango_shape(text, length, analysis, glyphs)
    return @ccall libpango.pango_shape(
        text::Cstring, length::Cint, analysis::Ptr{PangoAnalysis},
        glyphs::Ptr{PangoGlyphString}
    )::Cvoid
end

# pango/pango-language.h
function pango_language_get_default()
    return @ccall libpango.pango_language_get_default()::Ptr{PangoLanguage}
end

# pango/pango-layout.h
function pango_layout_get_attributes(layout)
    return @ccall libpango.pango_layout_get_attributes(
        layout::Ptr{PangoLayout}
    )::Ptr{PangoAttrList}
end
function pango_layout_get_baseline(layout)
    return @ccall libpango.pango_layout_get_baseline(layout::Ptr{PangoLayout})::Cint
end
function pango_layout_get_extents(layout, ink_rect, logical_rect)
    return @ccall libpango.pango_layout_get_extents(
        layout::Ptr{PangoLayout}, ink_rect::Ptr{PangoRectangle},
        logical_rect::Ptr{PangoRectangle}
    )::Cvoid
end
function pango_layout_get_text(layout)
    return @ccall libpango.pango_layout_get_text(layout::Ptr{PangoLayout})::Cstring
end
function pango_layout_new(context)
    return @ccall libpango.pango_layout_new(context::Ptr{PangoContext})::Ptr{PangoLayout}
end
function pango_layout_set_alignment(layout, alignment)
    return @ccall libpango.pango_layout_set_alignment(
        layout::Ptr{PangoLayout}, alignment::PangoAlignment
    )::Cvoid
end
function pango_layout_set_attributes(layout, attrs)
    return @ccall libpango.pango_layout_set_attributes(
        layout::Ptr{PangoLayout}, attrs::Ptr{PangoAttrList}
    )::Cvoid
end
function pango_layout_set_ellipsize(layout, ellipsize)
    return @ccall libpango.pango_layout_set_ellipsize(
        layout::Ptr{PangoLayout}, ellipsize::PangoEllipsizeMode
    )::Cvoid
end
function pango_layout_set_font_description(layout, desc)
    return @ccall libpango.pango_layout_set_font_description(
        layout::Ptr{PangoLayout}, desc::Ptr{PangoFontDescription}
    )::Cvoid
end
function pango_layout_set_justify(layout, justify)
    return @ccall libpango.pango_layout_set_justify(
        layout::Ptr{PangoLayout}, justify::Cint
    )::Cvoid
end
function pango_layout_set_line_spacing(layout, factor)
    return @ccall libpango.pango_layout_set_line_spacing(
        layout::Ptr{PangoLayout}, factor::Cfloat
    )::Cvoid
end
function pango_layout_set_markup(layout, markup, length)
    return @ccall libpango.pango_layout_set_markup(
        layout::Ptr{PangoLayout}, markup::Cstring, length::Cint
    )::Cvoid
end
function pango_layout_set_text(layout, text, length)
    return @ccall libpango.pango_layout_set_text(
        layout::Ptr{PangoLayout}, text::Cstring, length::Cint
    )::Cvoid
end
function pango_layout_set_width(layout, width)
    return @ccall libpango.pango_layout_set_width(
        layout::Ptr{PangoLayout}, width::Cint
    )::Cvoid
end
function pango_layout_set_wrap(layout, wrap)
    return @ccall libpango.pango_layout_set_wrap(
        layout::Ptr{PangoLayout}, wrap::PangoWrapMode
    )::Cvoid
end
function pango_layout_xy_to_index(layout, x, y, index_, trailing)
    return @ccall libpango.pango_layout_xy_to_index(
        layout::Ptr{PangoLayout}, x::Cint, y::Cint, index_::Ptr{Cint}, trailing::Ptr{Cint}
    )::Cint
end

# pango/pango-markup.h
function pango_parse_markup(
    markup_text, length, accel_marker, attr_list, text, accel_char, error
)
    return @ccall libpango.pango_parse_markup(
        markup_text::Cstring, length::Cint, accel_marker::Cuint,
        attr_list::Ptr{Ptr{PangoAttrList}}, text::Ptr{Cstring}, accel_char::Ptr{Cuint},
        error::Ptr{Ptr{GError}}
    )::Cint
end

# ── by hand: what the script cannot write ──

# SDL3/SDL_events.h
@inline event_type(ev::SDL_Event) = (ev.data[1] & 0xffffffff) % Cint
function event_as(::Type{T}, ev::SDL_Event)::T where {T}
    ref = Ref(ev)
    return GC.@preserve ref unsafe_load(Ptr{T}(Base.unsafe_convert(Ptr{SDL_Event}, ref)))
end
# SDL3/SDL_mouse.h
SDL_BUTTON_MASK(x) = Cuint(1) << (x - 1)
# SDL3/SDL_audio.h
SDL_AUDIO_BITSIZE(x) = x & 0xff
SDL_AUDIO_ISFLOAT(x) = x & (1 << 8) != 0
# SDL3/SDL_error.h
"C's function has a format and arguments; the text is made by the caller."
SDL_SetError(text) = @ccall libSDL3.SDL_SetError("%s"::Cstring; text::Cstring)::Bool
# glib/gmem.h
g_free(mem) = @ccall libglib.g_free(mem::Ptr{Cvoid})::Cvoid
# glib/gunicode.h: a macro over the table g_utf8_skip of gutf8.c, the length of a character from its first byte
function g_utf8_next_char(p::Ptr{UInt8})::Ptr{UInt8}
    c = unsafe_load(p)
    n = if c < 0xc0
        1
    elseif c < 0xe0
        2
    elseif c < 0xf0
        3
    elseif c < 0xf8
        4
    elseif c < 0xfc
        5
    elseif c < 0xfe
        6
    else
        1
    end
    return p + n
end
# glib/gstring.h
g_string_free(string, free_data) =
    @ccall libglib.g_string_free(string::Ptr{GString}, free_data::Cint)::Ptr{Cchar}

# ── packed colours ──────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlcolour.h COLORRGBA
const COLORRGBA = UInt32
# PORT: sdlcolour.h RGBA
@inline function RGBA(r::Integer, g::Integer, b::Integer, a::Integer)::COLORRGBA
    return ((a % COLORRGBA) << 24) | ((r % COLORRGBA) << 16) | ((g % COLORRGBA) << 8) |
           (b % COLORRGBA)
end
# PORT: sdlcolour.h ColorRValue
@inline ColorRValue(rgb::Integer) = (rgb >> 16) & 0xff
# PORT: sdlcolour.h ColorGValue
@inline ColorGValue(rgb::Integer) = (rgb >> 8) & 0xff
# PORT: sdlcolour.h ColorBValue
@inline ColorBValue(rgb::Integer) = (rgb >> 0) & 0xff
# PORT: sdlcolour.h ColorAValue
@inline ColorAValue(rgb::Integer) = (rgb >> 24) & 0xff

# PORT: sdlcolour.h premultiply_pixel
"A straight-alpha ARGB pixel (colours, SDL surfaces) with its alpha multiplied in, as Cairo's image surfaces have it."
@inline function premultiply_pixel(p::COLORRGBA)::COLORRGBA
    a = ColorAValue(p)

    a == 255 && return p

    return RGBA(
        div(ColorRValue(p) * a + 0x7f, UInt32(255)),
        div(ColorGValue(p) * a + 0x7f, UInt32(255)),
        div(ColorBValue(p) * a + 0x7f, UInt32(255)), a
    )
end

# PORT: sdlcolour.h unpremultiply_pixel
@inline function unpremultiply_pixel(p::COLORRGBA)::COLORRGBA
    a = ColorAValue(p)

    (a == 255 || a == 0) && return p

    r = div(ColorRValue(p) * UInt32(255) + div(a, UInt32(2)), a)
    g = div(ColorGValue(p) * UInt32(255) + div(a, UInt32(2)), a)
    b = div(ColorBValue(p) * UInt32(255) + div(a, UInt32(2)), a)

    return RGBA(min(r, 255), min(g, 255), min(b, 255), a)
end

# PORT: sdlcolour.h WS_COLOR_CREATED
const WS_COLOR_CREATED = UInt(1) << 32

# ── font families ───────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlfont.h MONO_FAMILY
const MONO_FAMILY = if Sys.iswindows()
    "Consolas,Courier New,Cascadia Mono,MS Gothic,Malgun Gothic,NSimSun,Leelawadee UI,Microsoft Yi Baiti,Segoe UI Symbol,Segoe UI Emoji,monospace"
elseif Sys.isapple()
    "Menlo,monospace"
else
    "Noto Sans Mono,DejaVu Sans Mono,monospace"
end
# PORT: sdlfont.h SANS_FAMILY
const SANS_FAMILY = if Sys.iswindows()
    "Segoe UI,Verdana,Yu Gothic UI,Malgun Gothic,Microsoft YaHei UI,Leelawadee UI,Microsoft Yi Baiti,Segoe UI Symbol,Segoe UI Emoji,sans"
elseif Sys.isapple()
    "sans"
else
    "Noto Sans,DejaVu Sans,sans"
end
# PORT: sdlfont.h SERIF_FAMILY
const SERIF_FAMILY = if Sys.iswindows()
    "Georgia,Times New Roman,MS Mincho,Batang,SimSun,Leelawadee UI,Microsoft Yi Baiti,Segoe UI Symbol,serif"
elseif Sys.isapple()
    "serif"
else
    "Noto Serif,DejaVu Serif,serif"
end

# ── markup ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdldraw.h markup_spec
mutable struct markup_spec
    markup::CharArray                  # Pango markup
    font::FontObj                      # Font for unmarked text
    width::Float64                     # Wrap width; <= 0: do not wrap
    alignment::Name                    # left, center, right
    justify::Bool                      # Justify wrapped lines
    ellipsize::Name                    # none, start, middle, end
    line_spacing::Float64              # Factor; 0: the font's
    inactive::Bool                     # Greyed out: no foreground colours
    accelerator::Int                   # Underline this letter; 0: none
end

# ── the C pointer of an object ──────────────────────────────────────────────────────────────────────────

"What a `ws_ref` holds where C keeps a bare pointer there: a surface of Cairo, a cursor of SDL."
mutable struct WsPointer{T} <: WsStruct
    ptr::Ptr{T}
end
"The C pointer in a `ws_ref`; NULL when there is none."
ws_pointer(::Type{T}, ::Nothing) where {T} = Ptr{T}(C_NULL)
ws_pointer(::Type{T}, ref::WsPointer{T}) where {T} = ref.ptr

# ── sdl.h ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdl.h O_HDP
const O_HDP = 1                        # High Density Display support
# PORT: sdl.h ASSERT_SDL_MAIN
"C's macro names the line it stands in; here it is the caller's, looked up only for the warning."
function ASSERT_SDL_MAIN()::Nothing
    if !SDL_IsMainThread()
        at = stacktrace()[2]
        Cprintf("Warning: %s:%d: Not called in SDL main thread\n", String(at.file), at.line)
        not_on_sdl_main_thread()       # Allow GDB breakpoint
    end
    return nothing
end

# ── sdluserevent.h, sdlevent.h, sdlinput.h ──────────────────────────────────────────────────────────────

# PORT: sdluserevent.h fd_ready_codes
const fd_ready_codes = Int
const FD_READY_DISPATCH = 1            # main tty input (shared with SDL dispatch)
const FD_READY_STREAM_INPUT = 2        # Data arrives on a process or socket
const FD_READY_STREAM_ACCEPT = 3       # Socket is accepted
const FD_READY_TERMINAL = 4            # TerminalImage pty received data
const FD_READY_CHILD = 5               # SIGCHLD arrived (see unx/process.c)
const FD_ASYNC_WRITE = 6               # Handle asynchronous writes
# PORT: sdluserevent.h pce_user_events
const pce_user_events = Cint
const MY_EVENT_CALL = SDL_EVENT_USER + Cint(1)
const MY_EVENT_TIMER = SDL_EVENT_USER + Cint(2)             # xpce timer, see sdlevent.c
const MY_EVENT_FD_READY = SDL_EVENT_USER + Cint(3)          # see sdlinput.c
const MY_EVENT_KEYDOWN_TIMEOUT = SDL_EVENT_USER + Cint(4)   # Keydown wait period ended
const MY_EVENT_ALERT = SDL_EVENT_USER + Cint(5)             # Cause event dispatching return
const MY_EVENT_FLASH_END = SDL_EVENT_USER + Cint(6)         # Visual flash period expired; data1 = FrameObj
const MY_EVENT_RESIZE = SDL_EVENT_USER + Cint(7)            # Apply a deferred size; data1 = FrameObj; SYNC 11.0.4: b8013101f
const MY_EVENT_MENU = SDL_EVENT_USER + Cint(8)              # Native menu selected; data1 = MenuItem or NULL for Quit
const MY_EVENT_MEDIA = SDL_EVENT_USER + Cint(9)             # Audio/camera tick, see sdlaudio.c
const MY_EVENT_TRAY = SDL_EVENT_USER + Cint(10)             # Tray menu entry clicked, see sdltray.c
const MY_EVENT_HIGHEST = SDL_EVENT_USER + Cint(11)          # for ws_events_queued_display()

# PORT: sdlevent.h ConDrainKind
const ConDrainKind = Int               # Console drain registry (see sdlevent.c)
const CON_DRAIN_TCFLUSH = 0
const CON_DRAIN_WIN_CONSOLE = 1
const CON_DRAIN_NONE = 2

# PORT: sdlinput.h waitable_t
const waitable_t = Sys.iswindows() ? Ptr{Cvoid} : Cint
# PORT: sdlinput.h socket_t
const socket_t = Sys.iswindows() ? UInt : Cint
# PORT: sdlinput.h NO_WAITABLE
const NO_WAITABLE = Sys.iswindows() ? C_NULL : Cint(-1)
# PORT: sdlinput.h PIPE_READ_CHUNK
@static if Sys.iswindows()
    const PIPE_READ_CHUNK = 4096
end
# PORT: sdlinput.h watch_state
const watch_state = Int
const WATCH_FREE = 0                   # free to be allocated
const WATCH_RESERVED = 1               # Being installed
const WATCH_ACTIVE = 2                 # Fully installed
const WATCH_PENDING = 3                # Sent SDL Event
const WATCH_PROCESSING = 4             # Processing SDL event
const WATCH_REMOVE = 5                 # Ready to be removed
# Watches that buffer (see watch_buffers()) are drained by the watcher thread rather than by whoever handles the SDL event.
# On Windows the overlapped ReadFile() already does that; here we read into inbuf ourselves. Without it the console pty is
# drained only by the main thread, so a main-thread write that fills it can never complete.
# PORT: sdlinput.h FDWatch
@static if Sys.iswindows()
    mutable struct FDWatch <: WsStruct
        @atomic state::watch_state     # WATCH_*
        fd::waitable_t                 # FD/HANDLE we are watching
        is_socket::Bool                # fd is our WSAEventSelect() event
        hPipe::Ptr{Cvoid}              # Pipe handle
        overlapped::Vector{UInt8}      # ReadFile() overlapped struct
        buffer_size::Int               # Size of the buffer
        buffer::Vector{UInt8}          # Overlapped data buffer
        queue_size::Int                # write_watch()
        queue::Vector{UInt8}           # write_watch()
        pending::Bool                  # We started a ReadFile()
        lock::ReentrantLock            # Lock for async write
        last_error::UInt32             # ReadFile() failed with this code
        code::fd_ready_codes           # SDL3 event.user.code
        userdata::PceAny               # SDL3 event.user.data2
        close_fd::Bool                 # releaseWatch() closes fd
    end
else
    mutable struct FDWatch <: WsStruct
        @atomic state::watch_state     # WATCH_*
        fd::waitable_t                 # FD/HANDLE we are watching
        inbuf::Vector{UInt8}           # data read by the watcher thread
        inbuf_size::Int                # allocated size of inbuf
        inbuf_start::Int               # first byte not yet collected
        inbuf_len::Int                 # bytes currently held from there
        inbuf_eof::Bool                # read() answered 0
        inbuf_lock::Ptr{SDL_Mutex}     # guards the five fields above
        code::fd_ready_codes           # SDL3 event.user.code
        userdata::PceAny               # SDL3 event.user.data2
        close_fd::Bool                 # releaseWatch() closes fd
    end
end

# ── sdlcolour.h ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlcolour.h rgba2SDL_Color
@inline function rgba2SDL_Color(rgb::Integer)::SDL_Color
    return SDL_Color(ColorRValue(rgb), ColorGValue(rgb), ColorBValue(rgb), ColorAValue(rgb))
end
# PORT: sdlcolour.h pceColour2SDL_Color
@pce function pceColour2SDL_Color(c::Colour)::SDL_Color
    ws_named_colour(c)

    return rgba2SDL_Color(valInt(c.rgba) % COLORRGBA)
end

# ── sdlcursor.h ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlcursor.h pceCursor2SDL_Cursor
@pce function pceCursor2SDL_Cursor(cursor::PceAny)::Ptr{SDL_Cursor}
    (cursor === nothing || isNil(cursor) || isDefault(cursor)) &&      # `cursor*' slots may be @nil
        return Ptr{SDL_Cursor}(C_NULL)
    c = CursorObj(cursor)
    c.ws_ref === nothing && ws_create_cursor(c, CurrentDisplay(NIL))
    return ws_pointer(SDL_Cursor, c.ws_ref)
end

# ── sdldisplay.h, sdlframe.h, sdlwindow.h, sdltexture.h ─────────────────────────────────────────────────

# PORT: sdldisplay.h ws_display
mutable struct ws_display <: WsStruct
    id::SDL_DisplayID
    scale::Float32
    hidden_window::Ptr{SDL_Window}
    hidden_renderer::Ptr{SDL_Renderer}
    hidden_surface::Ptr{cairo_surface_t}
    hidden_cairo::Ptr{cairo_t}
end
ws_display() = ws_display(0, 0, C_NULL, C_NULL, C_NULL, C_NULL)
const WsDisplay = ws_display

# PORT: sdltexture.h frame_texture
"An sdl_texture or sdl_canvas in the renderer of a frame.  See sdl_frame_texture() and render_canvas()."
mutable struct frame_texture
    owner::PceAny                      # No reference: removed on unlink
    texture::Ptr{SDL_Texture}          # NULL: not yet created
    made_for::SDL_PixelFormat          # format of the surface it shows
    premultiplied::Bool                # and whether it is premultiplied
    straight::Bool                     # texture holds straight alpha
    stale::Bool                        # owner changed since the upload
    generation::Int                    # sdl_canvas<-generation drawn
end

# PORT: sdltexture.h sdl_mesh_data
"""
The triangles of an sdl_mesh.  Positions are in the coordinates of the window, colours have straight alpha and texture
coordinates are in pixels of the texture.  No indices means consecutive triples.
"""
mutable struct sdl_mesh_data <: WsStruct
    vertices::Vector{SDL_Vertex}
    nvertices::Int
    avertices::Int                     # allocated
    indices::Vector{Cint}
    nindices::Int
    aindices::Int                      # allocated
end
sdl_mesh_data() = sdl_mesh_data(SDL_Vertex[], 0, 0, Cint[], 0, 0)

# PORT: sdlframe.h ws_frame
mutable struct ws_frame <: WsStruct
    ws_window::Ptr{SDL_Window}         # The SDL3 Window handle
    ws_renderer::Ptr{SDL_Renderer}     # The Window's renderer
    ws_id::SDL_WindowID                # Integer identifier for the event
    flash_end_ms::UInt64               # SDL_GetTicks() deadline; 0 = not flashing
    flash_rect::SDL_FRect              # overlay area (renderer coords); zero = full frame
    live_ts::UInt64                    # timestamp of last live-resize event handled
    resized_ns::UInt64                 # SDL_GetTicksNS() of the last size applied; SYNC 11.0.4: b8013101f
    resize_cost_ns::UInt64             # time it took to lay out and paint
    resize_timer::Bool                 # a deferred size will be applied
    text_input::Bool                   # xpce asked for text input on this frame
    textures::Vector{frame_texture}    # sdl_texture objects drawn here
    ntextures::Int
    atextures::Int                     # allocated size of `textures`
    hwnd::Ptr{Cvoid}                   # Windows handle (Windows only)
end
ws_frame() = ws_frame(
    C_NULL, C_NULL, 0, 0, SDL_FRect(0, 0, 0, 0), 0, 0, 0, false, false, frame_texture[],
    0,
    0, C_NULL
)
const WsFrame = ws_frame

# PORT: sdlwindow.h MAX_DIRTY_RECTS
const MAX_DIRTY_RECTS = 8              # Damage rectangles we keep apart
# PORT: sdlwindow.h ws_window
mutable struct ws_window <: WsStruct
    backing::Ptr{cairo_surface_t}
    texture::Ptr{SDL_Texture}
    scale::Float64                     # pixel density
    w::Int
    h::Int
    ndirty::Int                        # Damage since the last upload of `backing` into `texture`
    dirty::Vector{SDL_Rect}            # (device pixels).  See ws_dirty_window().
end
ws_window() =
    ws_window(C_NULL, C_NULL, 0.0, 0, 0, 0, fill(SDL_Rect(0, 0, 0, 0), MAX_DIRTY_RECTS))
const WsWindow = ws_window

# ── sdlfont.h ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlfont.h P2D
"Pango fixed point to Cairo double dimensions"
@inline P2D(i::Integer) = i / Float64(PANGO_SCALE)
# PORT: sdlfont.h charwidth_cache
"The 256 pages of 256 widths; an empty vector is C's page that is NULL."
struct charwidth_cache
    pages::Vector{Vector{Float32}}
end
charwidth_cache() = charwidth_cache([Float32[] for _ in 1:256])
# PORT: sdlfont.h font_domain
mutable struct font_domain
    first::Int
    last::Int
    computed::Bool
end
font_domain() = font_domain(0, 0, false)
# PORT: sdlfont.h ws_font
mutable struct ws_font <: WsStruct
    font::Ptr{PangoFont}
    desc::Ptr{PangoFontDescription}
    ul_thickness::Float64              # Underline thickness
    ul_position::Float64               # Underline position
    st_thickness::Float64              # Strikethrough thickness
    st_position::Float64               # Strikethrough position (from baseline)
    wcache::charwidth_cache
    dom_main::font_domain              # Cached domain of primary font
    dom_family::font_domain            # Cached domain over fontset/fallbacks
    references::Int                    # for cloning
end
ws_font() = ws_font(
    C_NULL,
    C_NULL,
    0.0,
    0.0,
    0.0,
    0.0,
    charwidth_cache(),
    font_domain(),
    font_domain(),
    0
)
const WsFont = ws_font
# PORT: sdlfont.h ws_get_font
@pce function ws_get_font(f::FontObj)::Union{Nothing, ws_font}
    f.ws_ref === nothing && !ws_create_font(f) && return nothing
    return f.ws_ref
end
# PORT: sdlfont.h ws_clone_ws_font
function ws_clone_ws_font(wsf::ws_font)::ws_font
    wsf.references += 1
    return wsf
end

# ── sdldraw.h ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdldraw.h r_transform_save
mutable struct r_transform_save
    saved_offset_x::Int
    saved_offset_y::Int
end
# PORT: sdldraw.h d_buffer
"See d_svg_buffer(). C's malloc()ed bytes are a vector of `allocated` bytes, of which `size` are used."
mutable struct d_buffer
    data::Vector{UInt8}
    size::Int
    allocated::Int
end
d_buffer() = d_buffer(UInt8[], 0, 0)
# PORT: sdldraw.h markup_run
"A run of characters of text with markup, see ws_markup_runs()"
mutable struct markup_run
    start::Int                         # First character
    end_::Int                          # Character after the run
    font::FontObj                      # Font of the run
    colour::PceAny                     # Colour or @default
    background::PceAny                 # Colour or @default
    underline::PceAny                  # @on, colour or @default
end

# ── sdlmenubar.h ────────────────────────────────────────────────────────────────────────────────────────

# Native (MacOS) menu bar support; on other platforms the menu_bar is drawn by RedrawAreaMenuBar().
@static if !Sys.isapple()
    # PORT: sdlmenubar.h ws_has_native_menubar
    ws_has_native_menubar(mb)::Bool = false
    # PORT: sdlmenubar.h ws_menubar_changed
    ws_menubar_changed(mb)::Nothing = nothing
    # PORT: sdlmenubar.h ws_menubar_destroyed
    ws_menubar_destroyed(mb)::Nothing = nothing
    # PORT: sdlmenubar.h ws_menubar_activate_frame
    ws_menubar_activate_frame(fr)::Nothing = nothing
    # PORT: sdlmenubar.h ws_menubar_event
    ws_menubar_event(ev)::Bool = false
    # PORT: sdlmenubar.h ws_menubar_key_equivalent
    ws_menubar_key_equivalent(ev)::Bool = false
end

# ── sdlnsmenu.h ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlnsmenu.h PCE_MI_NORMAL
const PCE_MI_NORMAL = 0                # plain item
# PORT: sdlnsmenu.h PCE_MI_SUBMENU
const PCE_MI_SUBMENU = 1               # pull-right
# PORT: sdlnsmenu.h PCE_MOD_SHIFT
const PCE_MOD_SHIFT = 0x1
# PORT: sdlnsmenu.h PCE_MOD_CONTROL
const PCE_MOD_CONTROL = 0x2
# PORT: sdlnsmenu.h PCE_MOD_OPTION
const PCE_MOD_OPTION = 0x4
# PORT: sdlnsmenu.h PCE_MOD_COMMAND
const PCE_MOD_COMMAND = 0x8
# PORT: sdlnsmenu.h PCE_MAX_MENU_DEPTH
const PCE_MAX_MENU_DEPTH = 16
# PORT: sdlnsmenu.h pce_menu_item
mutable struct pce_menu_item
    title::String                      # UTF-8 label
    key::String                        # UTF-8 key equivalent, "" if none
    shortcut::String                   # accelerator we cannot register as a key equivalent, to show as plain text
    modifiers::UInt32                  # PCE_MOD_* mask for <-key
    kind::Int                          # PCE_MI_*
    enabled::Bool                      # menu_item<-active
    checked::Bool                      # menu_item<-selected
    separator::Bool                    # menu_item<-end_group: separator after
    token::PceAny                      # the menu_item
    submenu::PceAny                    # the popup, if kind == PCE_MI_SUBMENU
end

# ── sdlvideo.h ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlvideo.h video_info
mutable struct video_info
    width::Int
    height::Int
    frame_rate::Float64
    duration::Float64
    codec::Union{Nothing, String}
    audio_codec::Union{Nothing, String}   # NULL: no audio
    audio_rate::Int
    audio_channels::Int
    playing_audio::Bool                # audio goes to a device
    live::Bool                         # network stream we cannot seek
end
video_info() = video_info(0, 0, 0.0, 0.0, nothing, nothing, 0, 0, false, false)

# ── S13X29: what sdldisplay.c, sdlwindow.c, sdlframe.c and sdltimer.c add ───────────────────────────────

# SDL3/SDL_events.h
struct SDL_DisplayEvent
    type::UInt32
    reserved::UInt32
    timestamp::UInt64
    displayID::SDL_DisplayID
    data1::Int32
    data2::Int32
end
struct SDL_UserEvent
    type::UInt32
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    code::Int32
    data1::Ptr{Cvoid}
    data2::Ptr{Cvoid}
end
"The union with this event in it: C fills in the member of an `SDL_Event`."
function event_of(e::T)::SDL_Event where {T}
    ref = Ref(SDL_Event())
    GC.@preserve ref unsafe_store!(Ptr{T}(Base.unsafe_convert(Ptr{SDL_Event}, ref)), e)
    return ref[]
end

# ── S13X30: what sdlevent.c, sdlinput.c, sdlmenu.c and sdltray.c add ────────────────────────────────────

# Five calls above that wait (SDL_WaitEvent, SDL_WaitEventTimeout, SDL_LockMutex, SDL_ShowMessageBox, SDL_WaitThread) are
# `gc_safe`: the threads of SDL run Julia code here, and a collection they start may not wait for the main thread.

# SDL3/SDL_events.h
struct SDL_MouseWheelEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    which::SDL_MouseID
    x::Cfloat
    y::Cfloat
    direction::Cint
    mouse_x::Cfloat
    mouse_y::Cfloat
    integer_x::Int32
    integer_y::Int32
end
struct SDL_PenProximityEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    device_type::Cint
end
struct SDL_PenMotionEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    x::Cfloat
    y::Cfloat
    device_type::Cint
end
struct SDL_PenTouchEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    x::Cfloat
    y::Cfloat
    eraser::Bool
    down::Bool
    device_type::Cint
end
struct SDL_PenButtonEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    x::Cfloat
    y::Cfloat
    button::UInt8
    down::Bool
    device_type::Cint
end
struct SDL_PenAxisEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    windowID::SDL_WindowID
    which::SDL_PenID
    pen_state::SDL_PenInputFlags
    x::Cfloat
    y::Cfloat
    axis::SDL_PenAxis
    value::Cfloat
    device_type::Cint
end
"The event `e` with other values in the fields named: C stores into the member of an `SDL_Event`."
function event_with(e::T; fields...)::T where {T}
    return T((get(fields, name, getfield(e, name)) for name in fieldnames(T))...)
end

# SDL3/SDL_keycode.h
const SDLK_AGAIN = 0x40000079
const SDLK_APPLICATION = 0x40000065
const SDLK_BACKSPACE = 0x00000008
const SDLK_CANCEL = 0x4000009b
const SDLK_COPY = 0x4000007c
const SDLK_CUT = 0x4000007b
const SDLK_DELETE = 0x0000007f
const SDLK_DOWN = 0x40000051
const SDLK_END = 0x4000004d
const SDLK_ESCAPE = 0x0000001b
const SDLK_EXECUTE = 0x40000074
const SDLK_F1 = 0x4000003a
const SDLK_F10 = 0x40000043
const SDLK_F11 = 0x40000044
const SDLK_F12 = 0x40000045
const SDLK_F13 = 0x40000068
const SDLK_F14 = 0x40000069
const SDLK_F15 = 0x4000006a
const SDLK_F16 = 0x4000006b
const SDLK_F17 = 0x4000006c
const SDLK_F18 = 0x4000006d
const SDLK_F19 = 0x4000006e
const SDLK_F2 = 0x4000003b
const SDLK_F20 = 0x4000006f
const SDLK_F21 = 0x40000070
const SDLK_F22 = 0x40000071
const SDLK_F23 = 0x40000072
const SDLK_F24 = 0x40000073
const SDLK_F3 = 0x4000003c
const SDLK_F4 = 0x4000003d
const SDLK_F5 = 0x4000003e
const SDLK_F6 = 0x4000003f
const SDLK_F7 = 0x40000040
const SDLK_F8 = 0x40000041
const SDLK_F9 = 0x40000042
const SDLK_FIND = 0x4000007e
const SDLK_HELP = 0x40000075
const SDLK_HOME = 0x4000004a
const SDLK_INSERT = 0x40000049
const SDLK_KP_0 = 0x40000062
const SDLK_KP_1 = 0x40000059
const SDLK_KP_2 = 0x4000005a
const SDLK_KP_3 = 0x4000005b
const SDLK_KP_4 = 0x4000005c
const SDLK_KP_5 = 0x4000005d
const SDLK_KP_6 = 0x4000005e
const SDLK_KP_7 = 0x4000005f
const SDLK_KP_8 = 0x40000060
const SDLK_KP_9 = 0x40000061
const SDLK_KP_ENTER = 0x40000058
const SDLK_KP_PERIOD = 0x40000063
const SDLK_LALT = 0x400000e2
const SDLK_LEFT = 0x40000050
const SDLK_MENU = 0x40000076
const SDLK_PAGEDOWN = 0x4000004e
const SDLK_PAGEUP = 0x4000004b
const SDLK_PASTE = 0x4000007d
const SDLK_PAUSE = 0x40000048
const SDLK_PRINTSCREEN = 0x40000046
const SDLK_RALT = 0x400000e6
const SDLK_RETURN = 0x0000000d
const SDLK_RIGHT = 0x4000004f
const SDLK_SCANCODE_MASK = 0x40000000
const SDLK_SELECT = 0x40000077
const SDLK_SPACE = 0x00000020
const SDLK_STOP = 0x40000078
const SDLK_TAB = 0x00000009
const SDLK_UNDO = 0x4000007a
const SDLK_UP = 0x40000052

# SDL3/SDL_thread.h
"A macro in C; the last two arguments are the C library's own thread calls, NULL but on Windows."
function SDL_CreateThread(fn, name, data)
    return @ccall libSDL3.SDL_CreateThreadRuntime(
        fn::Ptr{Cvoid}, name::Cstring, data::Ptr{Cvoid}, C_NULL::Ptr{Cvoid},
        C_NULL::Ptr{Cvoid}
    )::Ptr{SDL_Thread}
end

"""
What C's `void *` stands for while SDL holds it. SDL calls back from threads of its own, so this table has a lock, and
what is looked up there is not the object table of alloc.jl, which the main thread changes without one.
"""
mutable struct handed_state
    lock::Threads.SpinLock
    objects::Dict{UInt, instance}      # by C's address
    records::Dict{UInt, WsStruct}      # structs that are no objects
    limit::Int                         # number of objects at which the freed ones are taken out
end
const HANDED_LIMIT = 256
const S_handed = handed_state(
    Threads.SpinLock(), Dict{UInt, instance}(), Dict{UInt, WsStruct}(), HANDED_LIMIT
)

"An object as the `void *` SDL keeps for us is its address; `object_of` finds the object again."
function object_pointer(o)::Ptr{Cvoid}
    i = instance(o)
    @lock S_handed.lock begin
        objects = S_handed.objects
        if length(objects) >= S_handed.limit
            filter!(p -> !(onFlag(p.second, F_FREED) && p.second.references == 0), objects)
            S_handed.limit = max(HANDED_LIMIT, 2 * length(objects))
        end
        objects[i.address] = i
    end
    return Ptr{Cvoid}(i.address)
end
"Where C would read memory that is given back, the answer is the freed object or `nothing`."
function object_of(p::Ptr{Cvoid})::Union{Nothing, instance}
    return @lock S_handed.lock get(S_handed.objects, UInt(p), nothing)
end

"A struct as the `void *` SDL keeps for us. It stays in the table until `forget_record`, C's `free`."
function record_pointer(r::WsStruct)::Ptr{Cvoid}
    p = pointer_from_objref(r)
    @lock S_handed.lock S_handed.records[UInt(p)] = r
    return p
end
record_of(p::Ptr{Cvoid})::Union{Nothing, WsStruct} =
    @lock S_handed.lock get(S_handed.records, UInt(p), nothing)
function forget_record(r::WsStruct)::Nothing
    @lock S_handed.lock delete!(S_handed.records, UInt(pointer_from_objref(r)))
    return nothing
end


# ── S13X28B: what sdlimage.c and sdltexture.c add ───────────────────────────────────────────────────────

# SDL3_image/SDL_image.h of release 3.4.0: the types, constants and functions below are written from that header. The names of
# the library are those of its builds for the three systems (its CMakeLists.txt:328, 338, 356).
const libSDL3_image =
    if Sys.iswindows()
        "SDL3_image.dll"
    elseif Sys.isapple()
        "libSDL3_image.0.dylib"
    else
        "libSDL3_image.so.0"
    end
struct IMG_AnimationEncoder end
struct IMG_AnimationDecoder end
const IMG_AnimationDecoderStatus = Cint
const IMG_DECODER_STATUS_FAILED = Cint(1)
const IMG_PROP_ANIMATION_ENCODER_CREATE_FILENAME_STRING = "SDL_image.animation_encoder.create.filename"
const IMG_PROP_ANIMATION_ENCODER_CREATE_TYPE_STRING = "SDL_image.animation_encoder.create.type"
const IMG_PROP_ANIMATION_ENCODER_CREATE_QUALITY_NUMBER = "SDL_image.animation_encoder.create.quality"
const IMG_PROP_METADATA_DESCRIPTION_STRING = "SDL_image.metadata.description"
const IMG_PROP_METADATA_COPYRIGHT_STRING = "SDL_image.metadata.copyright"
const IMG_PROP_METADATA_TITLE_STRING = "SDL_image.metadata.title"
const IMG_PROP_METADATA_AUTHOR_STRING = "SDL_image.metadata.author"
const IMG_PROP_METADATA_LOOP_COUNT_NUMBER = "SDL_image.metadata.loop_count"

IMG_Load(file) = @ccall libSDL3_image.IMG_Load(file::Cstring)::Ptr{SDL_Surface}
function IMG_Load_IO(src, closeio)
    return @ccall libSDL3_image.IMG_Load_IO(
        src::Ptr{SDL_IOStream}, closeio::Bool
    )::Ptr{SDL_Surface}
end
function IMG_LoadSizedSVG_IO(src, width, height)
    return @ccall libSDL3_image.IMG_LoadSizedSVG_IO(
        src::Ptr{SDL_IOStream}, width::Cint, height::Cint
    )::Ptr{SDL_Surface}
end
IMG_isANI(src) = @ccall libSDL3_image.IMG_isANI(src::Ptr{SDL_IOStream})::Bool
IMG_isAVIF(src) = @ccall libSDL3_image.IMG_isAVIF(src::Ptr{SDL_IOStream})::Bool
IMG_isGIF(src) = @ccall libSDL3_image.IMG_isGIF(src::Ptr{SDL_IOStream})::Bool
IMG_isPNG(src) = @ccall libSDL3_image.IMG_isPNG(src::Ptr{SDL_IOStream})::Bool
IMG_isSVG(src) = @ccall libSDL3_image.IMG_isSVG(src::Ptr{SDL_IOStream})::Bool
IMG_isWEBP(src) = @ccall libSDL3_image.IMG_isWEBP(src::Ptr{SDL_IOStream})::Bool
function IMG_SaveTyped_IO(surface, dst, closeio, type)
    return @ccall libSDL3_image.IMG_SaveTyped_IO(
        surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool, type::Cstring
    )::Bool
end
function IMG_SavePNG_IO(surface, dst, closeio)
    return @ccall libSDL3_image.IMG_SavePNG_IO(
        surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool
    )::Bool
end
function IMG_SaveAVIF(surface, file, quality)
    return @ccall libSDL3_image.IMG_SaveAVIF(
        surface::Ptr{SDL_Surface}, file::Cstring, quality::Cint
    )::Bool
end
function IMG_SaveJPG(surface, file, quality)
    return @ccall libSDL3_image.IMG_SaveJPG(
        surface::Ptr{SDL_Surface}, file::Cstring, quality::Cint
    )::Bool
end
function IMG_SaveWEBP(surface, file, quality)
    return @ccall libSDL3_image.IMG_SaveWEBP(
        surface::Ptr{SDL_Surface}, file::Cstring, quality::Cfloat
    )::Bool
end
function IMG_CreateAnimationEncoder_IO(dst, closeio, type)
    return @ccall libSDL3_image.IMG_CreateAnimationEncoder_IO(
        dst::Ptr{SDL_IOStream}, closeio::Bool, type::Cstring
    )::Ptr{IMG_AnimationEncoder}
end
function IMG_CreateAnimationEncoderWithProperties(props)
    return @ccall libSDL3_image.IMG_CreateAnimationEncoderWithProperties(
        props::SDL_PropertiesID
    )::Ptr{IMG_AnimationEncoder}
end
function IMG_AddAnimationEncoderFrame(encoder, surface, duration)
    return @ccall libSDL3_image.IMG_AddAnimationEncoderFrame(
        encoder::Ptr{IMG_AnimationEncoder}, surface::Ptr{SDL_Surface}, duration::UInt64
    )::Bool
end
function IMG_CloseAnimationEncoder(encoder)
    return @ccall libSDL3_image.IMG_CloseAnimationEncoder(
        encoder::Ptr{IMG_AnimationEncoder}
    )::Bool
end
function IMG_CreateAnimationDecoder_IO(src, closeio, type)
    return @ccall libSDL3_image.IMG_CreateAnimationDecoder_IO(
        src::Ptr{SDL_IOStream}, closeio::Bool, type::Cstring
    )::Ptr{IMG_AnimationDecoder}
end
function IMG_GetAnimationDecoderProperties(decoder)
    return @ccall libSDL3_image.IMG_GetAnimationDecoderProperties(
        decoder::Ptr{IMG_AnimationDecoder}
    )::SDL_PropertiesID
end
function IMG_GetAnimationDecoderFrame(decoder, frame, duration)
    return @ccall libSDL3_image.IMG_GetAnimationDecoderFrame(
        decoder::Ptr{IMG_AnimationDecoder}, frame::Ptr{Ptr{SDL_Surface}},
        duration::Ptr{UInt64}
    )::Bool
end
function IMG_GetAnimationDecoderStatus(decoder)
    return @ccall libSDL3_image.IMG_GetAnimationDecoderStatus(
        decoder::Ptr{IMG_AnimationDecoder}
    )::IMG_AnimationDecoderStatus
end
function IMG_CloseAnimationDecoder(decoder)
    return @ccall libSDL3_image.IMG_CloseAnimationDecoder(
        decoder::Ptr{IMG_AnimationDecoder}
    )::Bool
end

# SDL3/SDL_pixels.h, the macros SDL_PIXELFLAG and SDL_ISPIXELFORMAT_FOURCC
SDL_PIXELFLAG(format)::Int = (Int(format) >> 28) & 0x0F
SDL_ISPIXELFORMAT_FOURCC(format)::Bool = format != 0 && SDL_PIXELFLAG(format) != 1
# the macros SDL_DEFINE_COLORSPACE and SDL_COLORSPACEPRIMARIES
function SDL_DEFINE_COLORSPACE(type, range, primaries, transfer, matrix, chroma)::Cint
    return (type << 28) | (range << 24) | (chroma << 20) | (primaries << 10) |
           (transfer << 5) | matrix
end
SDL_COLORSPACEPRIMARIES(cspace)::Cint = (cspace >> 10) & 0x1f

"A text or NULL as the `const char *` of a C function."
c_text(::Nothing)::Cstring = Cstring(C_NULL)
c_text(s::String)::String = s
# SDL3/SDL_stdinc.h, a macro
SDL_clamp(x, a, b) =
    if x < a
        a
    elseif x > b
        b
    else
        x
    end

# ── S13X32: what sdl.c, sdlgamepad.c, sdlaudio.c, sdlcamera.c and sdlvideo.c add ────────────────────────

# SDL_RunOnMainThread, SDL_Delay, SDL_WaitCondition and SDL_WaitConditionTimeout above are `gc_safe`, as the calls of block S13X30:
# they wait for threads that run Julia code.

# SDL3/SDL_version.h
SDL_VERSIONNUM_MAJOR(version::Int)::Int = div(version, 1000000)
SDL_VERSIONNUM_MINOR(version::Int)::Int = div(version, 1000) % 1000
SDL_VERSIONNUM_MICRO(version::Int)::Int = version % 1000
SDL_VERSIONNUM(major::Int, minor::Int, patch::Int)::Int =
    major * 1000000 + minor * 1000 + patch
IMG_Version() = @ccall libSDL3_image.IMG_Version()::Cint
"The versions of SDL and SDL_image that are loaded; 0: not asked yet."
mutable struct sdl_versions
    sdl::Int
    image::Int
end
const S_versions = sdl_versions(0, 0)
"""
    SDL_VERSION_ATLEAST(X, Y, Z)

C compares the version of the headers when it is compiled. Julia finds the library when it runs, so its own version decides which
branch of an `#if` is taken. Without the library (the tests with stand-ins) it is that of the headers this file is written from.
"""
function SDL_VERSION_ATLEAST(X::Int, Y::Int, Z::Int)::Bool
    if S_versions.sdl == 0
        there = Base.Libc.Libdl.dlopen(libSDL3; throw_error=false) !== nothing
        S_versions.sdl = there ? Int(SDL_GetVersion()) : SDL_VERSIONNUM(3, 4, 16)
    end
    return S_versions.sdl >= SDL_VERSIONNUM(X, Y, Z)
end
"SDL3_image/SDL_image.h: as `SDL_VERSION_ATLEAST`."
function SDL_IMAGE_VERSION_ATLEAST(X::Int, Y::Int, Z::Int)::Bool
    if S_versions.image == 0
        there = Base.Libc.Libdl.dlopen(libSDL3_image; throw_error=false) !== nothing
        S_versions.image = there ? Int(IMG_Version()) : SDL_VERSIONNUM(3, 4, 0)
    end
    return S_versions.image >= SDL_VERSIONNUM(X, Y, Z)
end

# SDL3/SDL_events.h
struct SDL_GamepadDeviceEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    which::SDL_JoystickID
end
struct SDL_GamepadButtonEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    which::SDL_JoystickID
    button::UInt8
    down::Bool
    padding1::UInt8
    padding2::UInt8
end
struct SDL_GamepadAxisEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    which::SDL_JoystickID
    axis::UInt8
    padding1::UInt8
    padding2::UInt8
    padding3::UInt8
    value::Int16
    padding4::UInt16
end
struct SDL_AudioDeviceEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    which::SDL_AudioDeviceID
    recording::Bool
    padding1::UInt8
    padding2::UInt8
    padding3::UInt8
end
struct SDL_CameraDeviceEvent
    type::SDL_EventType
    reserved::UInt32
    timestamp::UInt64
    which::SDL_CameraID
end

# CMakeLists.txt:46 looks for the library SDL3_sound, which decodes MP3, Ogg Vorbis, FLAC, etc. for class sound, and builds without
# it when it is not there; here the module asks when it is compiled. The names are those of SDL_sound's own build. Linux: SOVERSION
# is SO_VERSION_MAJOR (3.2.0, CMakeLists.txt:217), which cmake/PrivateSdlFunctions.cmake:11 sets to 0; 3.3.0 has the same. Windows
# and macOS: CMakeLists.txt:218, 235 of 3.3.0; the one without a number is the link every macOS build makes (written, not verified
# on the systems themselves).
const libSDL3_sound =
    if Sys.iswindows()
        "SDL3_sound.dll"
    elseif Sys.isapple()
        "libSDL3_sound.dylib"
    else
        "libSDL3_sound.so.0"
    end
const HAVE_SDL3_SOUND = Base.Libc.Libdl.find_library([libSDL3_sound]) != ""
# SDL3_sound/SDL_sound.h of release 3.3.0
struct Sound_DecoderInfo
    extensions::Ptr{Cstring}
    description::Cstring
    author::Cstring
    url::Cstring
end
const Sound_SampleFlags = Cuint
const SOUND_SAMPLEFLAG_EOF = Cuint(1) << 29
const SOUND_SAMPLEFLAG_ERROR = Cuint(1) << 30
struct Sound_Sample
    opaque::Ptr{Cvoid}
    decoder::Ptr{Sound_DecoderInfo}
    desired::SDL_AudioSpec
    actual::SDL_AudioSpec
    buffer::Ptr{Cvoid}
    buffer_size::UInt32
    flags::Sound_SampleFlags
end
Sound_Init()::Bool = (@ccall libSDL3_sound.Sound_Init()::Cint) != 0
Sound_GetError() = @ccall libSDL3_sound.Sound_GetError()::Cstring
Sound_AvailableDecoders() =
    @ccall libSDL3_sound.Sound_AvailableDecoders()::Ptr{Ptr{Sound_DecoderInfo}}
function Sound_NewSample(io, ext, desired, bufsize)
    return @ccall gc_safe = true libSDL3_sound.Sound_NewSample(
        io::Ptr{SDL_IOStream}, ext::Cstring, desired::Ptr{SDL_AudioSpec}, bufsize::UInt32
    )::Ptr{Sound_Sample}
end
Sound_Decode(sample) =
    @ccall gc_safe = true libSDL3_sound.Sound_Decode(sample::Ptr{Sound_Sample})::UInt32
Sound_DecodeAll(sample) =
    @ccall gc_safe = true libSDL3_sound.Sound_DecodeAll(sample::Ptr{Sound_Sample})::UInt32
Sound_FreeSample(sample) =
    @ccall libSDL3_sound.Sound_FreeSample(sample::Ptr{Sound_Sample})::Cvoid

# SDL3/SDL_audio.h
"C's macro over a spec: the bytes of one sample of every channel."
SDL_AUDIO_FRAMESIZE(x::SDL_AudioSpec)::Int =
    div(Int(SDL_AUDIO_BITSIZE(x.format)), 8) * Int(x.channels)
# SDL3_image/SDL_image.h
function IMG_SaveJPG_IO(surface, dst, closeio, quality)
    return @ccall libSDL3_image.IMG_SaveJPG_IO(
        surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool, quality::Cint
    )::Bool
end
function IMG_SaveAVIF_IO(surface, dst, closeio, quality)
    return @ccall libSDL3_image.IMG_SaveAVIF_IO(
        surface::Ptr{SDL_Surface}, dst::Ptr{SDL_IOStream}, closeio::Bool, quality::Cint
    )::Bool
end
struct IMG_Animation
    w::Cint
    h::Cint
    count::Cint
    frames::Ptr{Ptr{SDL_Surface}}
    delays::Ptr{Cint}
end
function IMG_LoadAnimation_IO(src, closeio)
    return @ccall libSDL3_image.IMG_LoadAnimation_IO(
        src::Ptr{SDL_IOStream}, closeio::Bool
    )::Ptr{IMG_Animation}
end
IMG_FreeAnimation(anim) =
    @ccall libSDL3_image.IMG_FreeAnimation(anim::Ptr{IMG_Animation})::Cvoid

# ── video_backend.h (S13X32) ────────────────────────────────────────────────────────────────────────────

# The interface between the video classes (sdlvideo.c) and the library that decodes and encodes video: ffmpeg, AVFoundation or
# Media Foundation.  A backend is synchronous: sdlvideo.c calls it from its worker threads and does the queueing, timing and
# seeking.  A backend never touches xpce objects.
#
# Frames are SDL_Surface objects with contiguous pixels in a YUV format the renderer understands (IYUV, NV12 or P010) and the
# colorspace of the video.  The reader may reuse a surface it is given if it has the right size and format.
#
# Audio is interleaved 32-bit float samples.  SDL converts it to the format of the device or from the format of the user.
#
# A backend file defines these; `errmsg` is a Ref{String}, C's buffer of VB_ERRLEN characters:
#   vb_open_reader(source::vb_source, audio::Bool, info::vb_info, errmsg)::Union{Nothing, vb_reader}      fills in `info`
#   vb_read(r, frame::Ref{Ptr{SDL_Surface}}, samples::vb_samples, pts::Ref{Float64}, errmsg)::vb_status
#   vb_seek(r, t::Float64, errmsg)::Bool                  position before t, such that the next frames lead up to t
#   vb_close_reader(r)::Nothing
#   vb_open_writer(file::Union{Nothing, String}, spec::vb_wspec, format::Ref{SDL_PixelFormat}, colorspace::Ref{SDL_Colorspace},
#                  errmsg)::Union{Nothing, vb_writer}     sets codec, audio_codec and audio_rate of `spec`
#   vb_write_frame(w, frame::Ptr{SDL_Surface}, pts::Float64, errmsg)::Bool
#   vb_write_audio(w, samples::Vector{Float32}, frames::Int, errmsg)::Bool        the audio starts at 0 and has no gaps
#   vb_close_writer(w, errmsg)::Bool                      flush and close, also on failure
#   vb_codecs(encode::Bool, f, closure)::Nothing          calls f(name::String, closure)

# PORT: video_backend.h VB_ERRLEN
const VB_ERRLEN = 256
# PORT: video_backend.h vb_reader
abstract type vb_reader <: WsStruct end # defined by the backend
# PORT: video_backend.h vb_writer
abstract type vb_writer <: WsStruct end
# PORT: video_backend.h vb_info
mutable struct vb_info
    width::Int                         # size of the frames
    height::Int
    frame_rate::Float64                # frames/second, 0 if unknown
    duration::Float64                  # seconds, 0 if unknown
    codec::Union{Nothing, String}      # name of the video codec
    audio_rate::Int                    # samples/second, 0: no audio
    audio_channels::Int
    audio_codec::Union{Nothing, String} # name of the audio codec
    live::Bool                         # network stream we cannot seek
end
vb_info() = vb_info(0, 0, 0.0, 0.0, nothing, 0, 0, nothing, false)
# PORT: video_backend.h vb_source
"""
Where a reader gets its data: a file or URL, or a read callback. `read(closure, buf::Ptr{Cvoid}, size::Int)::Int` blocks until data is
available and returns 0 at the end and -1 on an error.  `seek(closure, offset::Int, whence::Int)::Int` is as fseek() with SEEK_SET or
SEEK_CUR and returns the new position or -1.  While `interrupt` is non-zero, blocking calls of the backend, e.g., on the network, must
return.
"""
mutable struct vb_source
    url::Union{Nothing, String}        # file or URL, or NULL
    read::Union{Nothing, Function}
    seek::Union{Nothing, Function}
    closure::Union{Nothing, WsStruct}
    options::Vector{String}            # name, value, ...
    interrupt::Union{Nothing, Threads.Atomic{Int}}
end
# PORT: video_backend.h vb_samples
mutable struct vb_samples
    data::Vector{Float32}              # interleaved; owned by the reader
    frames::Int                        # sample frames in data
end
# PORT: video_backend.h vb_status
const vb_status = Int
# PORT: video_backend.h VB_FRAME
const VB_FRAME = 0                     # got a frame
# PORT: video_backend.h VB_AUDIO
const VB_AUDIO = 1                     # got samples
# PORT: video_backend.h VB_EOF
const VB_EOF = 2                       # no more frames
# PORT: video_backend.h VB_ERROR
const VB_ERROR = 3                     # see errmsg
# PORT: video_backend.h vb_wspec
"`write(closure, data::Ptr{Cvoid}, len::Int)::Bool` gets the data if there is no file."
mutable struct vb_wspec
    width::Int                         # size of the frames
    height::Int
    frame_rate::Float64                # nominal frames/second
    codec::Union{Nothing, String}      # NULL: the best available
    quality::Int                       # 0..100, -1: default
    audio_rate::Int                    # 0: no audio
    audio_channels::Int
    audio_codec::Union{Nothing, String} # set to the codec used
    format::Union{Nothing, String}     # container; NULL: from the target
    live::Bool                         # low latency, constant bitrate
    bitrate::Int                       # bits/second, 0: default
    write::Union{Nothing, Function}    # if the file is NULL
    closure::Union{Nothing, WsStruct}
end

# CMakeLists.txt takes Media Foundation on Windows, AVFoundation on macOS and ffmpeg elsewhere, if pkg-config finds its libraries.
# The three libraries of one release: libavutil counts two less than the other two.  Releases before 6.0 (major 60) are not taken:
# vid_ffmpeg.c stores in AVFrame.duration, which came with 6.0, so C does not compile with them either.
function find_ffmpeg()::Int
    found(lib) = Base.Libc.Libdl.find_library([lib]) != ""
    for v in (62, 61, 60)
        found("libavformat.so.$v") && found("libavcodec.so.$v") &&
            found("libavutil.so.$(v - 2)") && return v
    end
    return 0
end
"The major version of libavformat and libavcodec, 0 without ffmpeg."
const FFMPEG_FOUND = Sys.iswindows() || Sys.isapple() ? 0 : find_ffmpeg()
const HAVE_VIDEO = Sys.iswindows() || Sys.isapple() || FFMPEG_FOUND != 0

# ── S13X32B: what vid_ffmpeg.c adds: libavformat, libavcodec and libavutil ──────────────────────────────

"The major version whose layout the structs below have; without the libraries the oldest, so that this file loads."
const AV_MAJOR = FFMPEG_FOUND == 0 ? 60 : FFMPEG_FOUND
const libavformat = "libavformat.so.$AV_MAJOR"
const libavcodec = "libavcodec.so.$AV_MAJOR"
const libavutil = "libavutil.so.$(AV_MAJOR - 2)"
"The value for this major version, of those for 60, 61 and 62."
of_major(values::NTuple{3, Int})::Int = values[AV_MAJOR - 59]

struct AVRational
    num::Cint
    den::Cint
end
struct AVIOInterruptCB
    callback::Ptr{Cvoid}
    opaque::Ptr{Cvoid}
end
"A struct of the libraries: only pointers to it exist here, and `p.field` is C's `p->field`."
abstract type AVStruct end
struct AVFormatContext <: AVStruct end
struct AVOutputFormat <: AVStruct end
struct AVIOContext <: AVStruct end
struct AVStream <: AVStruct end
struct AVCodecParameters <: AVStruct end
struct AVCodecContext <: AVStruct end
struct AVCodec <: AVStruct end
struct AVCodecDescriptor <: AVStruct end
struct AVChannelLayout <: AVStruct end
struct AVPacket <: AVStruct end
struct AVFrame <: AVStruct end
struct AVDictionary <: AVStruct end

# The fields vid_ffmpeg.c uses: struct, field, type, offset in bytes with the major versions 60, 61 and 62.  The headers are not on
# every machine and the libraries have no accessors for most of these fields, so the offsets are a table.  They are what offsetof()
# answers on x86_64 Linux for the headers of the releases 6.0, 6.1.1 (the same), 7.1 and 8.0; within a major version the libraries
# only add fields at the end.  The library names above carry the major version, so no other layout can be loaded.
const AV_FIELDS = (
    (:AVFormatContext, :oformat, Ptr{AVOutputFormat}, (16, 16, 16)),
    (:AVFormatContext, :pb, Ptr{AVIOContext}, (32, 32, 32)),
    (:AVFormatContext, :streams, Ptr{Ptr{AVStream}}, (48, 48, 48)),
    (:AVFormatContext, :start_time, Int64, (64, 96, 96)),
    (:AVFormatContext, :duration, Int64, (72, 104, 104)),
    (:AVFormatContext, :flags, Cint, (96, 128, 128)),
    (:AVFormatContext, :interrupt_callback, AVIOInterruptCB, (200, 216, 216)),
    (:AVFormatContext, :flush_packets, Cint, (296, 320, 320)),
    (:AVOutputFormat, :name, Cstring, (0, 0, 0)),
    (:AVOutputFormat, :flags, Cint, (44, 44, 44)),
    (:AVIOContext, :buffer, Ptr{UInt8}, (8, 8, 8)),
    (:AVIOContext, :eof_reached, Cint, (80, 80, 80)),
    (:AVIOContext, :seekable, Cint, (144, 144, 144)),
    (:AVStream, :index, Cint, (8, 8, 8)),
    (:AVStream, :codecpar, Ptr{AVCodecParameters}, (16, 16, 16)),
    (:AVStream, :time_base, AVRational, (32, 32, 32)),
    (:AVStream, :duration, Int64, (48, 48, 48)),
    (:AVStream, :avg_frame_rate, AVRational, (88, 88, 88)),
    (:AVStream, :r_frame_rate, AVRational, (216, 216, 204)),
    (:AVCodecContext, :priv_data, Ptr{Cvoid}, (32, 32, 32)),
    (:AVCodecContext, :bit_rate, Int64, (56, 56, 56)),
    (:AVCodecContext, :global_quality, Cint, (68, 420, 420)),
    (:AVCodecContext, :flags, Cint, (76, 64, 64)),
    (:AVCodecContext, :time_base, AVRational, (100, 84, 84)),
    (:AVCodecContext, :width, Cint, (116, 116, 112)),
    (:AVCodecContext, :height, Cint, (120, 120, 116)),
    (:AVCodecContext, :gop_size, Cint, (132, 332, 332)),
    (:AVCodecContext, :pix_fmt, Cint, (136, 140, 136)),
    (:AVCodecContext, :max_b_frames, Cint, (160, 200, 200)),
    (:AVCodecContext, :color_primaries, Cint, (324, 148, 144)),
    (:AVCodecContext, :color_trc, Cint, (328, 152, 148)),
    (:AVCodecContext, :colorspace, Cint, (332, 156, 152)),
    (:AVCodecContext, :color_range, Cint, (336, 160, 156)),
    (:AVCodecContext, :sample_rate, Cint, (352, 344, 344)),
    (:AVCodecContext, :sample_fmt, Cint, (360, 348, 348)),
    (:AVCodecContext, :frame_size, Cint, (364, 376, 376)),
    (:AVCodecContext, :rc_buffer_size, Cint, (436, 448, 448)),
    (:AVCodecContext, :rc_max_rate, Int64, (456, 464, 464)),
    (:AVCodecContext, :thread_count, Cint, (636, 656, 656)),
    (:AVCodecContext, :framerate, AVRational, (704, 100, 100)),
    (:AVCodecContext, :ch_layout, AVChannelLayout, (912, 352, 352)),
    (:AVChannelLayout, :nb_channels, Cint, (4, 4, 4)),
    (:AVCodec, :name, Cstring, (0, 0, 0)),
    (:AVCodec, :id, Cint, (20, 20, 20)),
    (:AVCodec, :pix_fmts, Ptr{Cint}, (40, 40, 40)),
    (:AVCodec, :supported_samplerates, Ptr{Cint}, (48, 48, 48)),
    (:AVCodec, :sample_fmts, Ptr{Cint}, (56, 56, 56)),
    (:AVCodecDescriptor, :id, Cint, (0, 0, 0)),
    (:AVPacket, :stream_index, Cint, (36, 36, 36)),
    (:AVFrame, :data, NTuple{8, Ptr{UInt8}}, (0, 0, 0)),
    (:AVFrame, :linesize, NTuple{8, Cint}, (64, 64, 64)),
    (:AVFrame, :extended_data, Ptr{Ptr{UInt8}}, (96, 96, 96)),
    (:AVFrame, :width, Cint, (104, 104, 104)),
    (:AVFrame, :height, Cint, (108, 108, 108)),
    (:AVFrame, :nb_samples, Cint, (112, 112, 112)),
    (:AVFrame, :format, Cint, (116, 116, 116)),
    (:AVFrame, :pts, Int64, (136, 136, 136)),
    (:AVFrame, :sample_rate, Cint, (208, 192, 180)),
    (:AVFrame, :color_range, Cint, (320, 296, 280)),
    (:AVFrame, :colorspace, Cint, (332, 308, 292)),
    (:AVFrame, :best_effort_timestamp, Int64, (344, 320, 304)),
    (:AVFrame, :ch_layout, AVChannelLayout, (448, 408, 384)),
    (:AVFrame, :duration, Int64, (472, 432, 408))
)
for (record, field, T, offsets) in AV_FIELDS
    @eval field_address(p::Ptr{$record}, ::Val{$(QuoteNode(field))})::Ptr{$T} =
        Ptr{$T}(p + $(of_major(offsets)))
end
"C's `&p->field`; for an array in the struct a pointer to all of it."
@inline address_of(p::Ptr{<:AVStruct}, field::Symbol) = field_address(p, Val(field))
@inline Base.getproperty(p::Ptr{<:AVStruct}, field::Symbol) =
    unsafe_load(field_address(p, Val(field)))
@inline Base.setproperty!(p::Ptr{<:AVStruct}, field::Symbol, v) =
    (unsafe_store!(field_address(p, Val(field)), v); v)

# libavutil
const AV_ERROR_MAX_STRING_SIZE = 64
const AV_LOG_FATAL = 8
const AVERROR_EOF = -541478725
const AVERROR_INVALIDDATA = -1094995529
AVERROR(e::Integer)::Int = -Int(e)
const AV_NOPTS_VALUE = typemin(Int64)
const AV_TIME_BASE = 1000000
const AVMEDIA_TYPE_VIDEO = 0
const AVMEDIA_TYPE_AUDIO = 1
const AVCOL_RANGE_MPEG = 1
const AVCOL_RANGE_JPEG = 2
const AVCOL_SPC_BT709 = 1
const AVCOL_SPC_BT470BG = 5
const AVCOL_SPC_SMPTE170M = 6
const AVCOL_SPC_BT2020_NCL = 9
const AVCOL_SPC_BT2020_CL = 10
const AVCOL_PRI_BT709 = 1
const AVCOL_PRI_SMPTE170M = 6
const AVCOL_TRC_BT709 = 1
const AVCOL_TRC_SMPTE170M = 6
const AV_PIX_FMT_NONE = -1
const AV_PIX_FMT_YUV420P = 0
const AV_PIX_FMT_YUVJ420P = 12
const AV_PIX_FMT_NV12 = 23
const AV_PIX_FMT_YUV420P10LE = 62
const AV_PIX_FMT_P010LE = of_major((159, 158, 158))
const AV_SAMPLE_FMT_NONE = -1
const AV_SAMPLE_FMT_U8 = 0
const AV_SAMPLE_FMT_S16 = 1
const AV_SAMPLE_FMT_S32 = 2
const AV_SAMPLE_FMT_FLT = 3
const AV_SAMPLE_FMT_DBL = 4
const AV_SAMPLE_FMT_FLTP = 8
const AV_SAMPLE_FMT_S64 = 10
const FF_QP2LAMBDA = 118
AV_VERSION_INT(a::Int, b::Int, c::Int)::Int = a << 16 | b << 8 | c
av_q2d(a::AVRational)::Float64 = Float64(a.num) / Float64(a.den)
av_d2q(d, max) = @ccall libavutil.av_d2q(d::Cdouble, max::Cint)::AVRational
av_strerror(rc, buf, size) =
    @ccall libavutil.av_strerror(rc::Cint, buf::Ptr{UInt8}, size::Csize_t)::Cint
av_log_set_level(level) = @ccall libavutil.av_log_set_level(level::Cint)::Cvoid
av_malloc(size) = @ccall libavutil.av_malloc(size::Csize_t)::Ptr{Cvoid}
av_free(p) = @ccall libavutil.av_free(p::Ptr{Cvoid})::Cvoid
av_freep(p) = @ccall libavutil.av_freep(p::Ptr{Cvoid})::Cvoid
function av_dict_set(pm, key, value, flags)
    return @ccall libavutil.av_dict_set(
        pm::Ptr{Ptr{AVDictionary}}, key::Cstring, value::Cstring, flags::Cint
    )::Cint
end
av_dict_free(pm) = @ccall libavutil.av_dict_free(pm::Ptr{Ptr{AVDictionary}})::Cvoid
function av_opt_set(obj, name, val, search_flags)
    return @ccall libavutil.av_opt_set(
        obj::Ptr{Cvoid}, name::Cstring, val::Cstring, search_flags::Cint
    )::Cint
end
function av_opt_set_int(obj, name, val, search_flags)
    return @ccall libavutil.av_opt_set_int(
        obj::Ptr{Cvoid}, name::Cstring, val::Int64, search_flags::Cint
    )::Cint
end
av_get_pix_fmt_name(fmt) = @ccall libavutil.av_get_pix_fmt_name(fmt::Cint)::Cstring
av_get_sample_fmt_name(fmt) = @ccall libavutil.av_get_sample_fmt_name(fmt::Cint)::Cstring
av_get_packed_sample_fmt(fmt) = @ccall libavutil.av_get_packed_sample_fmt(fmt::Cint)::Cint
av_sample_fmt_is_planar(fmt) = @ccall libavutil.av_sample_fmt_is_planar(fmt::Cint)::Cint
av_get_bytes_per_sample(fmt) = @ccall libavutil.av_get_bytes_per_sample(fmt::Cint)::Cint
function av_channel_layout_default(layout, n)
    return @ccall libavutil.av_channel_layout_default(
        layout::Ptr{AVChannelLayout}, n::Cint
    )::Cvoid
end
function av_channel_layout_copy(dst, src)
    return @ccall libavutil.av_channel_layout_copy(
        dst::Ptr{AVChannelLayout}, src::Ptr{AVChannelLayout}
    )::Cint
end
av_frame_alloc() = @ccall libavutil.av_frame_alloc()::Ptr{AVFrame}
av_frame_free(f) = @ccall libavutil.av_frame_free(f::Ptr{Ptr{AVFrame}})::Cvoid
av_frame_unref(f) = @ccall libavutil.av_frame_unref(f::Ptr{AVFrame})::Cvoid
av_frame_get_buffer(f, align) =
    @ccall libavutil.av_frame_get_buffer(f::Ptr{AVFrame}, align::Cint)::Cint

# libavcodec
const AV_CODEC_ID_NONE = 0
const AV_CODEC_ID_MPEG2VIDEO = 2
const AV_CODEC_ID_MJPEG = 7
const AV_CODEC_ID_MPEG4 = 12
const AV_CODEC_ID_H264 = 27
const AV_CODEC_ID_VP8 = 139
const AV_CODEC_ID_PRORES = 147
const AV_CODEC_ID_VP9 = 167
const AV_CODEC_ID_HEVC = 173
const AV_CODEC_ID_AV1 = of_major((226, 225, 225))
const AV_CODEC_FLAG_QSCALE = 1 << 1
const AV_CODEC_FLAG_GLOBAL_HEADER = 1 << 22
const AV_CODEC_CONFIG_PIX_FORMAT = 0
const AV_CODEC_CONFIG_SAMPLE_RATE = 2
const AV_CODEC_CONFIG_SAMPLE_FORMAT = 3
const FF_COMPLIANCE_NORMAL = 0
avcodec_version()::Int = @ccall libavcodec.avcodec_version()::Cuint
avcodec_alloc_context3(c) =
    @ccall libavcodec.avcodec_alloc_context3(c::Ptr{AVCodec})::Ptr{AVCodecContext}
avcodec_free_context(c) = @ccall gc_safe = true libavcodec.avcodec_free_context(
    c::Ptr{Ptr{AVCodecContext}}
)::Cvoid
function avcodec_parameters_to_context(c, par)
    return @ccall libavcodec.avcodec_parameters_to_context(
        c::Ptr{AVCodecContext}, par::Ptr{AVCodecParameters}
    )::Cint
end
function avcodec_parameters_from_context(par, c)
    return @ccall libavcodec.avcodec_parameters_from_context(
        par::Ptr{AVCodecParameters}, c::Ptr{AVCodecContext}
    )::Cint
end
function avcodec_open2(c, codec, options)
    return @ccall gc_safe = true libavcodec.avcodec_open2(
        c::Ptr{AVCodecContext}, codec::Ptr{AVCodec}, options::Ptr{Ptr{AVDictionary}}
    )::Cint
end
function avcodec_receive_frame(c, frame)
    return @ccall gc_safe = true libavcodec.avcodec_receive_frame(
        c::Ptr{AVCodecContext}, frame::Ptr{AVFrame}
    )::Cint
end
function avcodec_send_packet(c, pkt)
    return @ccall gc_safe = true libavcodec.avcodec_send_packet(
        c::Ptr{AVCodecContext}, pkt::Ptr{AVPacket}
    )::Cint
end
function avcodec_send_frame(c, frame)
    return @ccall gc_safe = true libavcodec.avcodec_send_frame(
        c::Ptr{AVCodecContext}, frame::Ptr{AVFrame}
    )::Cint
end
function avcodec_receive_packet(c, pkt)
    return @ccall gc_safe = true libavcodec.avcodec_receive_packet(
        c::Ptr{AVCodecContext}, pkt::Ptr{AVPacket}
    )::Cint
end
avcodec_flush_buffers(c) =
    @ccall gc_safe = true libavcodec.avcodec_flush_buffers(c::Ptr{AVCodecContext})::Cvoid
avcodec_find_encoder_by_name(name) =
    @ccall libavcodec.avcodec_find_encoder_by_name(name::Cstring)::Ptr{AVCodec}
avcodec_find_encoder(id) = @ccall libavcodec.avcodec_find_encoder(id::Cint)::Ptr{AVCodec}
avcodec_find_decoder(id) = @ccall libavcodec.avcodec_find_decoder(id::Cint)::Ptr{AVCodec}
function avcodec_descriptor_get_by_name(name)
    return @ccall libavcodec.avcodec_descriptor_get_by_name(
        name::Cstring
    )::Ptr{AVCodecDescriptor}
end
avcodec_get_name(id) = @ccall libavcodec.avcodec_get_name(id::Cint)::Cstring
"From libavcodec 61.13.100 on."
function avcodec_get_supported_config(c, codec, config, flags, configs, n)
    return @ccall libavcodec.avcodec_get_supported_config(
        c::Ptr{AVCodecContext}, codec::Ptr{AVCodec}, config::Cint, flags::Cuint,
        configs::Ptr{Ptr{Cint}}, n::Ptr{Cint}
    )::Cint
end
av_packet_alloc() = @ccall libavcodec.av_packet_alloc()::Ptr{AVPacket}
av_packet_free(pkt) = @ccall libavcodec.av_packet_free(pkt::Ptr{Ptr{AVPacket}})::Cvoid
av_packet_unref(pkt) = @ccall libavcodec.av_packet_unref(pkt::Ptr{AVPacket})::Cvoid
function av_packet_rescale_ts(pkt, src, dst)
    return @ccall libavcodec.av_packet_rescale_ts(
        pkt::Ptr{AVPacket}, src::AVRational, dst::AVRational
    )::Cvoid
end

# libavformat.  The calls that read or write are `gc_safe`: they wait for the network, or call back.
const AVSEEK_SIZE = 0x10000
const AVSEEK_FORCE = 0x20000
const AVSEEK_FLAG_BACKWARD = 1
const AVFMT_FLAG_CUSTOM_IO = 0x0080
const AVFMT_NOFILE = 0x0001
const AVFMT_GLOBALHEADER = 0x0040
const AVIO_SEEKABLE_NORMAL = 1
const AVIO_FLAG_WRITE = 2
avformat_alloc_context() = @ccall libavformat.avformat_alloc_context()::Ptr{AVFormatContext}
avformat_free_context(s) =
    @ccall gc_safe = true libavformat.avformat_free_context(s::Ptr{AVFormatContext})::Cvoid
function avio_alloc_context(buffer, size, write_flag, opaque, read, write, seek)
    return @ccall libavformat.avio_alloc_context(
        buffer::Ptr{Cvoid},
        size::Cint,
        write_flag::Cint,
        opaque::Ptr{Cvoid},
        read::Ptr{Cvoid},
        write::Ptr{Cvoid},
        seek::Ptr{Cvoid}
    )::Ptr{AVIOContext}
end
avio_context_free(s) = @ccall libavformat.avio_context_free(s::Ptr{Ptr{AVIOContext}})::Cvoid
avio_flush(s) = @ccall gc_safe = true libavformat.avio_flush(s::Ptr{AVIOContext})::Cvoid
avio_closep(s) =
    @ccall gc_safe = true libavformat.avio_closep(s::Ptr{Ptr{AVIOContext}})::Cint
function avio_open(s, url, flags)
    return @ccall gc_safe = true libavformat.avio_open(
        s::Ptr{Ptr{AVIOContext}}, url::Cstring, flags::Cint
    )::Cint
end
function avformat_open_input(ps, url, fmt, options)
    return @ccall gc_safe = true libavformat.avformat_open_input(
        ps::Ptr{Ptr{AVFormatContext}}, url::Cstring, fmt::Ptr{Cvoid},
        options::Ptr{Ptr{AVDictionary}}
    )::Cint
end
avformat_close_input(ps) = @ccall gc_safe = true libavformat.avformat_close_input(
    ps::Ptr{Ptr{AVFormatContext}}
)::Cvoid
function avformat_find_stream_info(ic, options)
    return @ccall gc_safe = true libavformat.avformat_find_stream_info(
        ic::Ptr{AVFormatContext}, options::Ptr{Ptr{AVDictionary}}
    )::Cint
end
function av_find_best_stream(ic, type, wanted, related, decoder, flags)
    return @ccall libavformat.av_find_best_stream(
        ic::Ptr{AVFormatContext}, type::Cint, wanted::Cint, related::Cint,
        decoder::Ptr{Ptr{AVCodec}}, flags::Cint
    )::Cint
end
function av_read_frame(s, pkt)
    return @ccall gc_safe = true libavformat.av_read_frame(
        s::Ptr{AVFormatContext}, pkt::Ptr{AVPacket}
    )::Cint
end
function av_seek_frame(s, stream, timestamp, flags)
    return @ccall gc_safe = true libavformat.av_seek_frame(
        s::Ptr{AVFormatContext}, stream::Cint, timestamp::Int64, flags::Cint
    )::Cint
end
function avformat_alloc_output_context2(ctx, oformat, format_name, filename)
    return @ccall libavformat.avformat_alloc_output_context2(
        ctx::Ptr{Ptr{AVFormatContext}}, oformat::Ptr{AVOutputFormat}, format_name::Cstring,
        filename::Cstring
    )::Cint
end
function avformat_query_codec(ofmt, id, std_compliance)
    return @ccall libavformat.avformat_query_codec(
        ofmt::Ptr{AVOutputFormat}, id::Cint, std_compliance::Cint
    )::Cint
end
avformat_new_stream(s, c) = @ccall libavformat.avformat_new_stream(
    s::Ptr{AVFormatContext}, c::Ptr{AVCodec}
)::Ptr{AVStream}
function avformat_write_header(s, options)
    return @ccall gc_safe = true libavformat.avformat_write_header(
        s::Ptr{AVFormatContext}, options::Ptr{Ptr{AVDictionary}}
    )::Cint
end
function av_interleaved_write_frame(s, pkt)
    return @ccall gc_safe = true libavformat.av_interleaved_write_frame(
        s::Ptr{AVFormatContext}, pkt::Ptr{AVPacket}
    )::Cint
end
av_write_trailer(s) =
    @ccall gc_safe = true libavformat.av_write_trailer(s::Ptr{AVFormatContext})::Cint

# What sdlgnomecolour.c uses of GIO, GLib and GObject.  CMakeLists.txt builds with GIO if pkg-config finds it; a `GVariantType *` is
# the text of the type.
const libgio = "libgio-2.0.so.0"
const HAVE_GIO =
    !Sys.iswindows() && !Sys.isapple() && Base.Libc.Libdl.find_library([libgio]) != ""
struct GVariant end
struct GDBusConnection end
const G_BUS_TYPE_SESSION = 2
const G_DBUS_CALL_FLAGS_NONE = 0
function g_bus_get_sync(bus_type, cancellable, error)
    return @ccall gc_safe = true libgio.g_bus_get_sync(
        bus_type::Cint, cancellable::Ptr{Cvoid}, error::Ptr{Ptr{GError}}
    )::Ptr{GDBusConnection}
end
function g_dbus_connection_call_sync(
    connection, bus_name, object_path, interface_name, method_name, parameters, reply_type,
    flags, timeout, cancellable, error
)
    return @ccall gc_safe = true libgio.g_dbus_connection_call_sync(
        connection::Ptr{GDBusConnection},
        bus_name::Cstring,
        object_path::Cstring,
        interface_name::Cstring,
        method_name::Cstring,
        parameters::Ptr{GVariant},
        reply_type::Cstring,
        flags::Cint,
        timeout::Cint,
        cancellable::Ptr{Cvoid},
        error::Ptr{Ptr{GError}}
    )::Ptr{GVariant}
end
g_variant_unref(value) = @ccall libglib.g_variant_unref(value::Ptr{GVariant})::Cvoid
g_variant_get_uint32(value) =
    @ccall libglib.g_variant_get_uint32(value::Ptr{GVariant})::UInt32
function g_variant_get_child_value(value, index)
    return @ccall libglib.g_variant_get_child_value(
        value::Ptr{GVariant}, index::Csize_t
    )::Ptr{GVariant}
end
function g_variant_lookup_value(dictionary, key, expected_type)
    return @ccall libglib.g_variant_lookup_value(
        dictionary::Ptr{GVariant}, key::Cstring, expected_type::Cstring
    )::Ptr{GVariant}
end
"C's `g_variant_new(\"(^as)\", strings)`; `strings` ends with NULL there."
function g_variant_new_strings(strings::Vector{String})
    GC.@preserve strings begin
        list = push!(
            Cstring[Base.unsafe_convert(Cstring, s) for s in strings], Cstring(C_NULL)
        )
        return @ccall libglib.g_variant_new(
            "(^as)"::Cstring; list::Ptr{Cstring}
        )::Ptr{GVariant}
    end
end
"C's `g_variant_get(value, \"(ddd)\", a, b, c)`."
function g_variant_get_ddd(value, a, b, c)
    return @ccall libglib.g_variant_get(
        value::Ptr{GVariant}, "(ddd)"::Cstring; a::Ptr{Cdouble}, b::Ptr{Cdouble},
        c::Ptr{Cdouble}
    )::Cvoid
end
