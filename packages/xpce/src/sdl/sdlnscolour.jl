# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlnscolour.m @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# The MacOS system colours. XPCE.jl includes the file on MacOS only; it loads on every system. Written, not verified
# on the system itself.
#
# AppKit colours are dynamic: their value depends on the appearance (light, dark, increased contrast) and the accent colour chosen by
# the user.  We resolve them once, under the appearance of the application or, if there is no NSApp yet, under the appearance selected
# in the system settings.

# ── the Objective-C runtime ─────────────────────────────────────────────────────────────────────────────

# ORIGINAL (a definition of this file): what the compiler makes of Objective-C, by the runtime's C interface (<objc/message.h>, <objc/runtime.h>, the block ABI of
# clang). sdlnsmenu.jl uses it too. An object, a class and a selector are pointers; a message to 0 answers 0.
#
# The numbers, layouts and C types are read from the headers of a public copy of the macOS SDK
# (github.com/phracker/MacOSX-SDKs @ 041600eda65c, MacOSX11.3.sdk): the file and line stand beside each; that
# each function and variable is in the library named, from the SDK's lists of symbols. What the SDK does not have is in clang's
# documentation (llvm/llvm-project @ llvmorg-19.1.0): the block ABI, Block-ABI-Apple.rst:43-50, 75, and objc_autoreleasePoolPush() and
# Pop(), AutomaticReferenceCounting.rst:2374, 2360. The selectors and their types are those of <Foundation/NSString.h>, NSUserDefaults.h,
# NSNotification.h, NSOperation.h, <AppKit/NSColor.h>, NSColorSpace.h, NSAppearance.h and <objc/NSObject.h>. Seven colours below are
# not in that SDK (systemFillColor and its four relations, systemMintColor, systemCyanColor): their names are upstream's.

const libobjc = "/usr/lib/libobjc.A.dylib"
const AppKit = "/System/Library/Frameworks/AppKit.framework/AppKit"
"`id`, `Class` and `SEL`"
const objc_id = Ptr{Cvoid}
"A `CGFloat` of a 64-bit system."
const CGFloat = Float64  # CGBase.h:335

# objc.h:210, runtime.h:289, message.h:88
sel_getUid(name::String)::objc_id = @ccall libobjc.sel_getUid(name::Cstring)::Ptr{Cvoid}
objc_getClass(name::String)::objc_id =
    @ccall libobjc.objc_getClass(name::Cstring)::Ptr{Cvoid}

"""
`@objc R obj "with:and:" a::A b::B` is `[obj with:a and:b]`, a message that answers an `R`. Each call has the C type of its method, as
objc_msgSend() wants it.
"""
macro objc(R, obj, selector, args...)
    call = Expr(
        :call, Expr(:., :libobjc, QuoteNode(:objc_msgSend)), :($obj::Ptr{Cvoid}),
        :(sel_getUid($selector)::Ptr{Cvoid}), args...
    )
    return esc(
        Expr(:macrocall, GlobalRef(Base, Symbol("@ccall")), __source__, :($call::$R))
    )
end

"Does the object or class `obj` implement `selector`?"
responds_to(obj::objc_id, selector::String)::Bool =
    @objc Bool obj "respondsToSelector:" sel_getUid(selector)::Ptr{Cvoid}

"C's utf8() of sdlnsmenu.m: the text `s` as an NSString, which is autoreleased; `@\"\"` for what is no UTF-8."
function nsstring(s::String)::objc_id
    str = isvalid(s) ? s : ""
    return @objc Ptr{Cvoid} objc_getClass("NSString") "stringWithUTF8String:" str::Ptr{
        UInt8
    }
end

"`f()` in `@autoreleasepool { }`"
function autoreleasepool(f)
    pool = @ccall libobjc.objc_autoreleasePoolPush()::Ptr{Cvoid}
    try
        return f()
    finally
        @ccall libobjc.objc_autoreleasePoolPop(pool::Ptr{Cvoid})::Cvoid
    end
end

# Block-ABI-Apple.rst:43-50, 75
"The words of a block without captured variables at the address `at`: isa, flags (BLOCK_IS_GLOBAL), invoke, descriptor (0 and the size)."
block_words(at::UInt, isa_::UInt, invoke::UInt)::NTuple{6, UInt} =
    (isa_, UInt(1) << 28, invoke, at + 32, UInt(0), UInt(32))
"The block that calls `invoke`, whose first argument is the block. As a global block of C it is never freed."
function global_block(invoke::Ptr{Cvoid})::objc_id
    p = Ptr{NTuple{6, UInt}}(Libc.malloc(48))
    class = cglobal((:_NSConcreteGlobalBlock, "libSystem.B.dylib"))
    unsafe_store!(p, block_words(UInt(p), UInt(class), UInt(invoke)))
    return p
end

# ── the tables ──────────────────────────────────────────────────────────────────────────────────────────

"The static of ns_watch_system_colours(), and what the block of ns_system_colours() captures."
mutable struct sdlnscolour_state
    done::Bool
    resolve::Union{Nothing, Function}
    resolve_block::objc_id
end
const S_sdlnscolour = sdlnscolour_state(false, nothing, C_NULL)

# AppKit named colours.  Each is exported as mac_<name>, where <name> is the selector without "Color", in snake_case.  E.g.,
# `selectedContentBackgroundColor` becomes `mac_selected_content_background`.  Selectors that are not implemented by the running MacOS
# version are skipped.

# PORT: sdlnscolour.m ns_colours
const ns_colours = String[
    "labelColor",
    "secondaryLabelColor",
    "tertiaryLabelColor",
    "quaternaryLabelColor",
    "textColor",
    "placeholderTextColor",
    "selectedTextColor",
    "textBackgroundColor",
    "selectedTextBackgroundColor",
    "keyboardFocusIndicatorColor",
    "unemphasizedSelectedTextColor",
    "unemphasizedSelectedTextBackgroundColor",
    "linkColor",
    "separatorColor",
    "selectedContentBackgroundColor",
    "unemphasizedSelectedContentBackgroundColor",
    "selectedMenuItemTextColor",
    "gridColor",
    "headerTextColor",
    "controlAccentColor",
    "controlColor",
    "controlBackgroundColor",
    "controlTextColor",
    "disabledControlTextColor",
    "selectedControlColor",
    "selectedControlTextColor",
    "alternateSelectedControlTextColor",
    "windowBackgroundColor",
    "windowFrameTextColor",
    "underPageBackgroundColor",
    "findHighlightColor",
    "highlightColor",
    "shadowColor",
    "systemFillColor",
    "secondarySystemFillColor",
    "tertiarySystemFillColor",
    "quaternarySystemFillColor",
    "quinarySystemFillColor",
    "systemRedColor",
    "systemOrangeColor",
    "systemYellowColor",
    "systemGreenColor",
    "systemMintColor",
    "systemTealColor",
    "systemCyanColor",
    "systemBlueColor",
    "systemIndigoColor",
    "systemPurpleColor",
    "systemPinkColor",
    "systemBrownColor",
    "systemGrayColor"
]

# PORT: sdlnscolour.m sys_colours as sys_colours_sdlnscolour
"""
The common sys_* names (see load_system_colours() in sdlcolour.c).  `nothing` for a selector stands for the dialog background (see
dialog_background()).
"""
const sys_colours_sdlnscolour = Tuple{String, Union{Nothing, String}}[
    ("sys_window_background", "textBackgroundColor"),
    ("sys_window_foreground", "textColor"),
    ("sys_dialog_background", nothing),
    ("sys_dialog_foreground", "labelColor"),
    ("sys_button_background", "controlColor"),
    ("sys_button_foreground", "controlTextColor"),
    ("sys_button_pressed", "selectedControlColor"),
    ("sys_selection_background", "selectedContentBackgroundColor"),
    ("sys_selection_foreground", "alternateSelectedControlTextColor"),
    ("sys_text_selection_background", "selectedTextBackgroundColor"),
    ("sys_tooltip_background", nothing),
    ("sys_tooltip_foreground", "labelColor"),
    ("sys_inactive", "disabledControlTextColor"),
    ("sys_link", "linkColor"),
    ("sys_accent", "controlAccentColor"),
    ("sys_separator", "separatorColor"),
    ("sys_shadow", "tertiaryLabelColor")
]

# PORT: sdlnscolour.m ns_rgba
struct ns_rgba
    r::CGFloat
    g::CGFloat
    b::CGFloat
    a::CGFloat
end

# PORT: sdlnscolour.m clamp01
clamp01(v::CGFloat)::CGFloat =
    if v < 0.0
        0.0
    elseif v > 1.0
        1.0
    else
        v
    end

# ORIGINAL: the lines of ns_colour_rgba() that ask AppKit: the sRGB value of the colour named by `selector`, or `nothing`.
function ns_srgb(selector::String)::Union{Nothing, ns_rgba}
    NSColor = objc_getClass("NSColor")

    responds_to(NSColor, selector) || return nothing

    col = @objc Ptr{Cvoid} NSColor selector
    space = @objc Ptr{Cvoid} objc_getClass("NSColorSpace") "sRGBColorSpace"
    srgb = @objc Ptr{Cvoid} col "colorUsingColorSpace:" space::Ptr{Cvoid}

    srgb == C_NULL && return nothing           # e.g., a pattern colour

    r, g, b, a = (Ref{CGFloat}(0.0) for _ in 1:4)
    @objc Cvoid srgb "getRed:green:blue:alpha:" r::Ptr{CGFloat} g::Ptr{CGFloat} b::Ptr{
        CGFloat
    } a::Ptr{CGFloat}
    # extended sRGB may be out of range
    return ns_rgba(clamp01(r[]), clamp01(g[]), clamp01(b[]), clamp01(a[]))
end

# PORT: sdlnscolour.m ns_colour_rgba
"""
Get the sRGB value of the colour named by `selector`; `nothing` is C's false.  Many AppKit colours are translucent.  If `under` is given,
the colour is composed over it, so the result is opaque.
"""
function ns_colour_rgba(
    selector::String, under::Union{Nothing, ns_rgba}
)::Union{Nothing, ns_rgba}
    c = ns_srgb(selector)
    c === nothing && return nothing

    if under !== nothing && c.a < 1.0
        return ns_rgba(
            c.a * c.r + (1.0 - c.a) * under.r,
            c.a * c.g + (1.0 - c.a) * under.g,
            c.a * c.b + (1.0 - c.a) * under.b,
            1.0
        )
    end

    return c
end

# PORT: sdlnscolour.m add_colour as add_colour_sdlnscolour
function add_colour_sdlnscolour(add, closure, name::String, c::ns_rgba)::Nothing
    byte(v) = trunc(Int, v * 255.0 + 0.5)

    add(name, byte(c.r), byte(c.g), byte(c.b), byte(c.a), closure)
    return nothing
end

# PORT: sdlnscolour.m mac_colour_name
"labelColor --> mac_label. `nothing` if it does not fit in `size` bytes, the closing 0 among them."
function mac_colour_name(selector::String, size::Int)::Union{Nothing, String}
    s = if length(selector) > 5 && endswith(selector, "Color")
        selector[1:(end - 5)]
    else
        selector
    end
    size < 5 && return nothing                 # sizeof(prefix)
    o = "mac_"

    for ch in s
        o *= 'A' <= ch <= 'Z' ? string('_', lowercase(ch)) : string(ch)
        ncodeunits(o) > size - 1 && return nothing
    end

    return o
end

"C's `NSApp`, 0 if there is none yet."
ns_app()::objc_id = unsafe_load(cglobal((:NSApp, AppKit), Ptr{Cvoid}))

# PORT: sdlnscolour.m system_appearance
function system_appearance()::objc_id
    app = ns_app()
    app != C_NULL && return @objc Ptr{Cvoid} app "effectiveAppearance"

    defaults = @objc Ptr{Cvoid} objc_getClass("NSUserDefaults") "standardUserDefaults"
    style = @objc Ptr{Cvoid} defaults "stringForKey:" nsstring(
        "AppleInterfaceStyle"
    )::Ptr{Cvoid}
    dark =
        style != C_NULL &&
        (@objc Int style "caseInsensitiveCompare:" nsstring("Dark")::Ptr{Cvoid}) == 0     # NSOrderedSame: NSObjCRuntime.h:524

    wanted = unsafe_load(
        if dark
            cglobal((:NSAppearanceNameDarkAqua, AppKit), Ptr{Cvoid})
        else
            cglobal((:NSAppearanceNameAqua, AppKit), Ptr{Cvoid})
        end
    )
    return @objc Ptr{Cvoid} objc_getClass("NSAppearance") "appearanceNamed:" wanted::Ptr{
        Cvoid
    }
end

# PORT: sdlnscolour.m same_colour
function same_colour(c1::ns_rgba, c2::ns_rgba)::Bool
    eps_ = 4.0 / 255.0

    return abs(c1.r - c2.r) < eps_ &&
           abs(c1.g - c2.g) < eps_ &&
           abs(c1.b - c2.b) < eps_
end

# PORT: sdlnscolour.m dialog_background
"""
The background for dialogs.  Up to MacOS 15, windowBackgroundColor is a light or dark grey that differs from the content background
(textBackgroundColor).  Since MacOS 26, both are the same, which makes dialogs indistinguishable from content windows.  In that case we
compose secondarySystemFillColor over it, which gives about the sidebar colour of libadwaita that we use on GNOME.
"""
function dialog_background(window::ns_rgba)::ns_rgba
    text = ns_colour_rgba("textBackgroundColor", nothing)

    if text !== nothing && same_colour(window, text)
        return something(ns_colour_rgba("secondarySystemFillColor", window), window)
    end
    return window
end

# PORT: sdlnscolour.m luminance as luminance_sdlnscolour
luminance_sdlnscolour(c::ns_rgba)::Float64 = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b

# PORT: sdlnscolour.m inactive_colour
"""
The colour for inactive (disabled) text.  disabledControlTextColor is translucent and disabled text appears on dialogs as well as on
buttons.  Composed over the dialog background it may be the same as the button background, e.g., in dark mode, where both are white at
25% opacity, making the label of a disabled button invisible.  We compose it over the dialog and the button background and use the one
that remains most visible on both.
"""
function inactive_colour(dialog_bg::ns_rgba)::Union{Nothing, ns_rgba}
    on_dialog = ns_colour_rgba("disabledControlTextColor", dialog_bg)
    on_dialog === nothing && return nothing
    button_bg = ns_colour_rgba("controlColor", dialog_bg)
    button_bg === nothing && return on_dialog
    on_button = ns_colour_rgba("disabledControlTextColor", button_bg)
    on_button === nothing && return on_dialog

    ld = luminance_sdlnscolour(dialog_bg)
    lb = luminance_sdlnscolour(button_bg)
    l1 = luminance_sdlnscolour(on_dialog)
    l2 = luminance_sdlnscolour(on_button)
    min1 = min(abs(l1 - ld), abs(l1 - lb))
    min2 = min(abs(l2 - ld), abs(l2 - lb))

    return min1 >= min2 ? on_dialog : on_button
end

# PORT: sdlnscolour.m resolve_colours
function resolve_colours(add, closure)::Nothing
    under = ns_colour_rgba("windowBackgroundColor", nothing)

    for s in ns_colours
        c = ns_colour_rgba(s, under)
        name = mac_colour_name(s, 100)
        c !== nothing && name !== nothing && add_colour_sdlnscolour(add, closure, name, c)
    end

    under === nothing && return nothing
    dialog_bg = dialog_background(under)

    # The sys_* colours are mostly used on dialogs.  Compose them over the dialog background, so translucent ones such as the separator
    # remain visible.
    for (name, sel) in sys_colours_sdlnscolour
        c = if sel === nothing
            dialog_bg
        elseif name == "sys_inactive"
            inactive_colour(dialog_bg)
        else
            ns_colour_rgba(sel, dialog_bg)
        end
        c !== nothing && add_colour_sdlnscolour(add, closure, name, c)
    end
    return nothing
end

"The block of ns_system_colours()."
function resolve_block_invoke(block::Ptr{Cvoid})::Cvoid
    f = S_sdlnscolour.resolve
    f === nothing || callField(Nothing, f)
    return nothing
end

# PORT: sdlnscolour.m ns_system_colours
function ns_system_colours(add, closure)::Nothing
    autoreleasepool() do
        appearance = system_appearance()

        if responds_to(appearance, "performAsCurrentDrawingAppearance:")
            S = S_sdlnscolour
            if S.resolve_block == C_NULL
                S.resolve_block = global_block(
                    @cfunction(resolve_block_invoke, Cvoid, (Ptr{Cvoid},))
                )
            end
            S.resolve = () -> resolve_colours(add, closure)
            @objc Cvoid appearance "performAsCurrentDrawingAppearance:" S.resolve_block::Ptr{
                Cvoid
            }
            S.resolve = nothing
        else
            NSAppearance = objc_getClass("NSAppearance")
            old = @objc Ptr{Cvoid} NSAppearance "currentAppearance"

            @objc Cvoid NSAppearance "setCurrentAppearance:" appearance::Ptr{Cvoid}
            resolve_colours(add, closure)
            @objc Cvoid NSAppearance "setCurrentAppearance:" old::Ptr{Cvoid}
        end
    end
    return nothing
end

"The block of ns_watch_system_colours()."
function colours_changed_invoke(block::Ptr{Cvoid}, note::Ptr{Cvoid})::Cvoid
    SDL_PushEvent(
        Ref(
            event_of(
                SDL_UserEvent(
                    SDL_EVENT_SYSTEM_THEME_CHANGED, 0, SDL_GetTicksNS(), 0, 0, C_NULL,
                    C_NULL
                )
            )
        )
    )
    return nothing
end

# PORT: sdlnscolour.m ns_watch_system_colours
"""
SDL reports switching between light and dark using SDL_EVENT_SYSTEM_THEME_CHANGED.  MacOS also changes the system colours if the user
selects another accent or highlight colour or increases the contrast.  We report these changes using the same event, which reloads the
system colours.
"""
function ns_watch_system_colours()::Nothing
    S_sdlnscolour.done && return nothing
    S_sdlnscolour.done = true

    centre = @objc Ptr{Cvoid} objc_getClass("NSNotificationCenter") "defaultCenter"
    queue = @objc Ptr{Cvoid} objc_getClass("NSOperationQueue") "mainQueue"
    what = unsafe_load(cglobal((:NSSystemColorsDidChangeNotification, AppKit), Ptr{Cvoid}))
    block = global_block(
        @cfunction(colours_changed_invoke, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}))
    )
    @objc(
        Ptr{Cvoid}, centre, "addObserverForName:object:queue:usingBlock:",
        what::Ptr{Cvoid}, C_NULL::Ptr{Cvoid}, queue::Ptr{Cvoid}, block::Ptr{Cvoid}
    )
    return nothing
end
