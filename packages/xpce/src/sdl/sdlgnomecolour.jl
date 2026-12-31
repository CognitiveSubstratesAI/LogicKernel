# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlgnomecolour.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# System colours for GNOME.
#
# GNOME does not publish its colours: they are defined by the CSS of GTK and libadwaita.  What it does publish, through the XDG
# Desktop Portal settings namespace `org.freedesktop.appearance`, is whether the user prefers a dark appearance (`color-scheme`),
# high contrast (`contrast`) and the accent colour (`accent-color`, GNOME 47 and later).  We combine these with a built-in copy of
# the libadwaita palette.
#
# The portal is accessed over D-Bus using GIO.  Without GIO we use the light palette and the default accent colour.
#
# A `sys_colour_callback` is a function called as `add(name, r, g, b, a, closure)`.

# PORT: sdlgnomecolour.c gnome_rgb
struct gnome_rgb
    r::Float64                         # 0..1
    g::Float64
    b::Float64
end

# PORT: sdlgnomecolour.c gnome_settings
mutable struct gnome_settings
    dark::Bool                         # color-scheme is prefer-dark
    high_contrast::Bool                # contrast is high
    have_accent::Bool                  # accent-color is valid
    accent::gnome_rgb
end
gnome_settings() = gnome_settings(false, false, false, gnome_rgb(0.0, 0.0, 0.0))

# PORT: sdlgnomecolour.c RGB8
RGB8(r, g, b)::gnome_rgb = gnome_rgb(r / 255.0, g / 255.0, b / 255.0)

# The libadwaita palette (libadwaita 1.6).  The foreground (ink) of the light palette is translucent, rgba(0,0,6,0.8).  Button,
# separator, etc. colours are alpha(currentColor, f) in the libadwaita CSS.  We compose them over the dialog background.
#
# The libadwaita window background is almost white, which makes xpce dialogs indistinguishable from the content windows.  We
# therefore use the sidebar background, the colour libadwaita uses for panels next to the content, as dialog background.

# PORT: sdlgnomecolour.c adw_light_sidebar_bg
const adw_light_sidebar_bg = RGB8(235, 235, 237)
# PORT: sdlgnomecolour.c adw_light_view_bg
const adw_light_view_bg = RGB8(255, 255, 255)
# PORT: sdlgnomecolour.c adw_light_ink
const adw_light_ink = RGB8(0, 0, 6)
# PORT: sdlgnomecolour.c adw_dark_sidebar_bg
const adw_dark_sidebar_bg = RGB8(46, 46, 50)
# PORT: sdlgnomecolour.c adw_dark_view_bg
const adw_dark_view_bg = RGB8(29, 29, 32)
# PORT: sdlgnomecolour.c adw_dark_ink
const adw_dark_ink = RGB8(255, 255, 255)
# PORT: sdlgnomecolour.c adw_tooltip_bg
const adw_tooltip_bg = RGB8(0, 0, 6)
# PORT: sdlgnomecolour.c adw_accent
const adw_accent = RGB8(53, 132, 228)
# PORT: sdlgnomecolour.c adw_white
const adw_white = RGB8(255, 255, 255)
# PORT: sdlgnomecolour.c adw_black
const adw_black = RGB8(0, 0, 0)

# PORT: sdlgnomecolour.c mix
function mix(bg::gnome_rgb, fg::gnome_rgb, f::Float64)::gnome_rgb
    return gnome_rgb(
        bg.r + (fg.r - bg.r) * f, bg.g + (fg.g - bg.g) * f, bg.b + (fg.b - bg.b) * f
    )
end

# PORT: sdlgnomecolour.c add_colour as add_colour_sdlgnomecolour
function add_colour_sdlgnomecolour(
    add::F, closure::C, name::String, c::gnome_rgb
)::Nothing where {F, C}
    level(x) = unsafe_trunc(Int, x * 255.0 + 0.5)
    add(name, level(c.r), level(c.g), level(c.b), 255, closure)
    return nothing
end

# PORT: sdlgnomecolour.c accent_foreground
"""
Text on the accent colour.  libadwaita uses white on its accent colours.  A custom accent colour may be light though.
"""
function accent_foreground(accent::gnome_rgb)::gnome_rgb
    y = 0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b

    return y > 0.6 ? adw_black : adw_white
end

# PORT: sdlgnomecolour.c palette_colours
function palette_colours(add::F, closure::C, s::gnome_settings)::Nothing where {F, C}
    dialog_bg = s.dark ? adw_dark_sidebar_bg : adw_light_sidebar_bg
    view_bg = s.dark ? adw_dark_view_bg : adw_light_view_bg
    ink = s.dark ? adw_dark_ink : adw_light_ink
    ink_alpha = s.dark || s.high_contrast ? 1.0 : 0.8
    accent = s.have_accent ? s.accent : adw_accent
    put(name, c) = add_colour_sdlgnomecolour(add, closure, name, c)

    put("sys_window_background", view_bg)
    put("sys_window_foreground", mix(view_bg, ink, ink_alpha))
    put("sys_dialog_background", dialog_bg)
    put("sys_dialog_foreground", mix(dialog_bg, ink, ink_alpha))
    put("sys_button_background", mix(dialog_bg, ink, 0.1 * ink_alpha))
    put("sys_button_foreground", mix(dialog_bg, ink, ink_alpha))
    put("sys_button_pressed", mix(dialog_bg, ink, 0.3 * ink_alpha))
    put("sys_selection_background", accent)
    put("sys_selection_foreground", accent_foreground(accent))
    put("sys_tooltip_background", mix(dialog_bg, adw_tooltip_bg, 0.8))
    put("sys_tooltip_foreground", adw_white)
    put("sys_inactive", mix(dialog_bg, ink, 0.5 * ink_alpha))
    put("sys_link", accent)
    put("sys_accent", accent)
    put("sys_separator", mix(dialog_bg, ink, (s.high_contrast ? 0.5 : 0.15) * ink_alpha))
    put("sys_shadow", mix(dialog_bg, ink, (s.high_contrast ? 0.7 : 0.3) * ink_alpha))
    return nothing
end

# PORT: sdlgnomecolour.c lookup_uint32
"The number, or `nothing` where C answers false."
function lookup_uint32(dict::Ptr{GVariant}, key::String)::Union{Nothing, UInt32}
    v = g_variant_lookup_value(dict, key, "u")

    if v != C_NULL
        value = g_variant_get_uint32(v)
        g_variant_unref(v)
        return value
    end

    return nothing
end

# PORT: sdlgnomecolour.c read_appearance
function read_appearance(app::Ptr{GVariant}, s::gnome_settings)::Nothing
    u = lookup_uint32(app, "color-scheme")
    if u !== nothing
        s.dark = u == 1                # 0: default, 1: dark, 2: light
    end
    u = lookup_uint32(app, "contrast")
    if u !== nothing
        s.high_contrast = u == 1       # 0: default, 1: high
    end

    v = g_variant_lookup_value(app, "accent-color", "(ddd)")
    if v != C_NULL
        r, g, b = Ref(0.0), Ref(0.0), Ref(0.0)

        g_variant_get_ddd(v, r, g, b)
        g_variant_unref(v)
        # out of range: no accent colour
        if 0.0 <= r[] <= 1.0 && 0.0 <= g[] <= 1.0 && 0.0 <= b[] <= 1.0
            s.accent = gnome_rgb(r[], g[], b[])
            s.have_accent = true
        end
    end
    return nothing
end

# PORT: sdlgnomecolour.c PORTAL_TIMEOUT
const PORTAL_TIMEOUT = 1000            # milliseconds

# PORT: sdlgnomecolour.c read_portal
"""
Read the appearance settings from the portal using a single ReadAll call.  If there is no session bus or no portal we keep the
defaults.  The timeout avoids a long delay if the portal does not respond.
"""
function read_portal(s::gnome_settings)::Nothing
    HAVE_GIO || return nothing
    error = Ref(Ptr{GError}(C_NULL))
    bus = g_bus_get_sync(G_BUS_TYPE_SESSION, C_NULL, error)

    if bus != C_NULL
        reply = g_dbus_connection_call_sync(
            bus,
            "org.freedesktop.portal.Desktop",
            "/org/freedesktop/portal/desktop",
            "org.freedesktop.portal.Settings",
            "ReadAll",
            g_variant_new_strings(["org.freedesktop.appearance"]),
            "(a{sa{sv}})",
            G_DBUS_CALL_FLAGS_NONE,
            PORTAL_TIMEOUT,
            C_NULL,
            error
        )

        if reply != C_NULL
            all = g_variant_get_child_value(reply, 0)
            app = g_variant_lookup_value(all, "org.freedesktop.appearance", "a{sv}")

            if app != C_NULL
                read_appearance(app, s)
                g_variant_unref(app)
            end
            g_variant_unref(all)
            g_variant_unref(reply)
        end

        g_object_unref(bus)
    end

    g_clear_error(error)
    return nothing
end

# PORT: sdlgnomecolour.c gnome_system_colours
function gnome_system_colours(add::F, closure::C)::Nothing where {F, C}
    s = gnome_settings()

    read_portal(s)
    palette_colours(add, closure, s)
    return nothing
end
