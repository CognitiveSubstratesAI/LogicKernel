# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlcolour.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The statics of sdlcolour.c, that of load_system_colours() included."
mutable struct sdlcolour_state
    ColourNames::Union{Nothing, HashTable}    # name --> rgb (packed in Int)
    CSSColourList::Union{Nothing, Chain}      # name (for preserved ordering)
    origins::Union{Nothing, HashTable}
end
const S_sdlcolour = sdlcolour_state(nothing, nothing, nothing)

# System colours.  The sys_* names are defined on all platforms.  The platform backend defines them from the user's desktop
# settings, together with platform specific names (win_*, mac_*, kde_*).  Names the backend leaves undefined get the fallback
# below, which is xpce's traditional Unix look.  The mapping is documented in the userguide, section "System colours".

# PORT: sdlcolour.c sys_colour
struct sys_colour
    name::String
    fallback::COLORRGBA
end
# PORT: sdlcolour.c sys_colours
const sys_colours = sys_colour[
    sys_colour("sys_window_background", RGBA(255, 255, 255, 255)),
    sys_colour("sys_window_foreground", RGBA(0, 0, 0, 255)),
    sys_colour("sys_dialog_background", RGBA(204, 204, 204, 255)),    # grey80
    sys_colour("sys_dialog_foreground", RGBA(0, 0, 0, 255)),
    sys_colour("sys_button_background", RGBA(204, 204, 204, 255)),
    sys_colour("sys_button_foreground", RGBA(0, 0, 0, 255)),
    sys_colour("sys_button_pressed", RGBA(179, 179, 179, 255)),    # grey70
    sys_colour("sys_selection_background", RGBA(0, 0, 0, 255)),
    sys_colour("sys_selection_foreground", RGBA(255, 255, 255, 255)),
    sys_colour("sys_tooltip_background", RGBA(255, 211, 155, 255)),    # burlywood1
    sys_colour("sys_tooltip_foreground", RGBA(0, 0, 0, 255)),
    sys_colour("sys_inactive", RGBA(127, 127, 127, 255)),    # grey50
    sys_colour("sys_link", RGBA(0, 0, 238, 255)),
    sys_colour("sys_accent", RGBA(30, 144, 255, 255)),    # dodger_blue
    sys_colour("sys_separator", RGBA(127, 127, 127, 255)),
    sys_colour("sys_shadow", RGBA(127, 127, 127, 255))
]

# PORT: sdlcolour.c add_system_colour
@pce function add_system_colour(cn::HashTable, name::String, rgba::COLORRGBA)::Nothing
    key = CtoKeyword(name)

    getMemberHashTable(cn, key) === nothing && appendHashTable(cn, key, toInt(Int(rgba)))
    return nothing
end

@static if !Sys.iswindows()
    # PORT: sdlcolour.c add_platform_colour
    function add_platform_colour(name, r, g, b, a, closure)::Nothing
        return add_system_colour(closure, name, RGBA(r, g, b, a))
    end
end

@static if !Sys.iswindows() && !Sys.isapple()
    # PORT: sdlcolour.c xdg_current_desktop
    "True if `name` appears in the colon separated `XDG_CURRENT_DESKTOP`, e.g., `ubuntu:GNOME`."
    function xdg_current_desktop(name::String)::Bool
        s = get(ENV, "XDG_CURRENT_DESKTOP", "")
        return any(e -> lowercase(e) == lowercase(name), eachsplit(s, ':'))
    end

    # PORT: sdlcolour.c running_kde
    function running_kde()::Bool
        full = get(ENV, "KDE_FULL_SESSION", nothing)

        return xdg_current_desktop("KDE") || (full !== nothing && lowercase(full) == "true")
    end
end

# The background of selected text.  Selected text keeps its colour, so syntax highlighting remains visible.  This requires a
# background that differs little from the window background.  Unless the platform provides one, we tint the window background
# with the accent colour.

# PORT: sdlcolour.c TEXT_SELECTION_TINT
const TEXT_SELECTION_TINT = 0.3

# PORT: sdlcolour.c add_text_selection_colour
@pce function add_text_selection_colour(cn::HashTable)::Nothing
    bg = getMemberHashTable(cn, CtoKeyword("sys_window_background"))
    accent = getMemberHashTable(cn, CtoKeyword("sys_accent"))

    if bg !== nothing && accent !== nothing
        b = valInt(bg) % COLORRGBA
        a = valInt(accent) % COLORRGBA
        MIX(f) =
            unsafe_trunc(UInt32, f(b) + (f(a) - Float64(f(b))) * TEXT_SELECTION_TINT + 0.5)

        add_system_colour(
            cn, "sys_text_selection_background",
            RGBA(MIX(ColorRValue), MIX(ColorGValue), MIX(ColorBValue), 255)
        )
    end
    return nothing
end

# @system_colour_origins maps each sys_* name to where its value comes from: the platform (windows, macos, kde or gnome), `xpce`
# for the fallback above or `tint` for a text selection background computed by add_text_selection_colour().  This allows the user
# to see whether a theme colour follows the desktop.

# PORT: sdlcolour.c set_system_colour_origin
@pce function set_system_colour_origin(
    cn::HashTable, origins::HashTable, name::String, platform::Name, fallback::Name
)::Nothing
    key = CtoKeyword(name)

    appendHashTable(
        origins, key, getMemberHashTable(cn, key) !== nothing ? platform : fallback
    )
    return nothing
end

# PORT: sdlcolour.c load_system_colours
@pce function load_system_colours(cn::HashTable)::Nothing
    platform = NAME_xpce

    if S_sdlcolour.origins === nothing
        S_sdlcolour.origins = globalObject(NAME_systemColourOrigins, GD.ClassHashTable)
    end
    origins = S_sdlcolour.origins
    clearHashTable(origins)

    @static if Sys.iswindows()
        ws_system_colours(cn)
        platform = NAME_windows
    elseif Sys.isapple()
        ns_system_colours(add_platform_colour, cn)
        platform = NAME_macos
    else
        if running_kde()
            kde_system_colours(add_platform_colour, cn)
            platform = NAME_kde
        elseif xdg_current_desktop("GNOME")
            gnome_system_colours(add_platform_colour, cn)
            platform = NAME_gnome
        end
    end

    for sc in sys_colours
        set_system_colour_origin(cn, origins, sc.name, platform, NAME_xpce)
        add_system_colour(cn, sc.name, sc.fallback)
    end
    set_system_colour_origin(
        cn, origins, "sys_text_selection_background", platform, NAME_tint
    )
    add_text_selection_colour(cn)
    return nothing
end

# PORT: sdlcolour.c ws_reload_system_colours
"""
    ws_reload_system_colours()

Reload the system colours after the user changed the desktop settings. Each name that changed gets its new value, and so does the
Colour object of that name if it exists. As drawing uses the Colour objects, the caller only needs to redraw the windows. Returns
the number of colours that changed.
"""
function ws_reload_system_colours()::Int
    cn = LoadColourNames()
    fresh = createHashTable(toInt(256), NAME_none)
    changed = 0

    load_system_colours(fresh)
    @for_hash_table fresh s begin
        if getMemberHashTable(cn, s.name) != s.value
            appendHashTable(cn, s.name, s.value)
            c = getMemberHashTable(GD.ColourTable, s.name)
            c !== nothing && Colour(c).kind == NAME_named && rgbaColour(c, s.value)
            changed += 1
        end
    end
    freeHashTable(fresh)

    return changed
end

# PORT: sdlcolour.c getNamedRGB
# DIVERGES: a colour made without a name has @default here, which has no text to look up: no such colour, as in C.
@pce function getNamedRGB(name::PceAny)::PceInt
    ht = LoadColourNames()

    Rgb = getMemberHashTable(ht, name)
    Rgb === nothing || return Rgb
    isName(name) || return nothing

    return getMemberHashTable(ht, canonical_colour_name(name))
end

# PORT: sdlcolour.c ws_named_colour
"If a colour is a named colour, fill its rgba."
@pce function ws_named_colour(c::Colour)::status
    if isDefault(c.rgba)
        c.kind == NAME_theme && return resolveThemeColour(c)
        if c.kind == NAME_named
            Rgb = getNamedRGB(c.name)

            if Rgb !== nothing
                @assign c rgba Rgb
                return SUCCEED
            end
        end

        Cprintf("%s: not named or no existing name (using grey50)\n", pp(c))
        @assign c rgba toInt(Int(RGBA(127, 127, 127, 255)))

        return FAIL
    end

    return SUCCEED
end

# PORT: sdlcolour.c canonical_colour_name
"C copies into a buffer of 100 bytes: a longer name is answered as it is."
@pce function canonical_colour_name(in_::Name)::Name
    s = codeunits(strName(in_))
    q = UInt8[]
    changed = 0

    for c in s
        if c == UInt8(' ')
            push!(q, UInt8('_'))
            changed += 1
        elseif UInt8('A') <= c <= UInt8('Z')
            push!(q, c + 0x20)
            changed += 1
        else
            push!(q, c)
        end
    end

    length(s) < 100 && changed > 0 && return CtoKeyword(String(q))

    return in_
end

# PORT: sdlcolour.c ws_pixel_to_colour
"Convert a pixel value to its corresponding Colour object."
@pce function ws_pixel_to_colour(pixel::COLORRGBA)::Union{Nothing, Colour}
    if isdefined(GD, :RevColourTable)
        c = getMemberHashTable(GD.RevColourTable, toInt(Int(pixel)))
        c === nothing || return c
    end

    sdlc = rgba2SDL_Color(pixel)
    return answerObject(
        GD.ClassColour, DEFAULT,
        toInt(Int(sdlc.r)), toInt(Int(sdlc.g)), toInt(Int(sdlc.b)), toInt(Int(sdlc.a))
    )
end
