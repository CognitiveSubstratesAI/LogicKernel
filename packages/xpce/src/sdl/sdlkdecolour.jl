# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlkdecolour.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# System colours from the KDE colour scheme.
#
# KDE stores the active colour scheme in the `kdeglobals` files of the XDG configuration directories, using groups such as
# [Colors:View] with keys such as `BackgroundNormal=255,255,255`.  This file does not depend on Qt or KDE: it reads these files,
# which are in KConfig (INI) format.
#
# Each colour is exported as kde_<group>_<key> in snake_case, e.g., [Colors:View] BackgroundNormal becomes
# kde_view_background_normal and [WM] activeBackground becomes kde_wm_active_background.  The accent colour of [General]
# AccentColor becomes kde_accent.
#
# If the user never changed the colour scheme, kdeglobals may not hold the colours.  KDE applications then use the default scheme,
# Breeze Light, so we start from its colours.
#
# A `sys_colour_callback` is a function called as `add(name, r, g, b, a, closure)`.  C's sizes of buffers stay where they decide
# what is read; texts are bytes, as in C.

# PORT: sdlkdecolour.c KDE_NAME_SIZE
const KDE_NAME_SIZE = 80
# PORT: sdlkdecolour.c KDE_MAX_COLOURS
const KDE_MAX_COLOURS = 512

# PORT: sdlkdecolour.c kde_colour
mutable struct kde_colour
    const name::String
    r::UInt8
    g::UInt8
    b::UInt8
    a::UInt8
end

# PORT: sdlkdecolour.c kde_table
"C's `count` is the length."
struct kde_table
    colours::Vector{kde_colour}
end
kde_table() = kde_table(kde_colour[])

# PORT: sdlkdecolour.c breeze_light
"The colours of Breeze Light that are used for the sys_* names"
const breeze_light = [
    kde_colour("kde_view_background_normal", 255, 255, 255, 255),
    kde_colour("kde_view_foreground_normal", 35, 38, 41, 255),
    kde_colour("kde_view_foreground_inactive", 112, 125, 138, 255),
    kde_colour("kde_view_foreground_link", 41, 128, 185, 255),
    kde_colour("kde_view_decoration_focus", 61, 174, 233, 255),
    kde_colour("kde_window_background_normal", 239, 240, 241, 255),
    kde_colour("kde_window_foreground_normal", 35, 38, 41, 255),
    kde_colour("kde_window_foreground_inactive", 112, 125, 138, 255),
    kde_colour("kde_button_background_normal", 252, 252, 252, 255),
    kde_colour("kde_button_background_alternate", 163, 212, 250, 255),
    kde_colour("kde_button_foreground_normal", 35, 38, 41, 255),
    kde_colour("kde_selection_background_normal", 61, 174, 233, 255),
    kde_colour("kde_selection_foreground_normal", 255, 255, 255, 255),
    kde_colour("kde_tooltip_background_normal", 247, 247, 247, 255),
    kde_colour("kde_tooltip_foreground_normal", 35, 38, 41, 255)
]

# PORT: sdlkdecolour.c sys_colours as sys_colours_sdlkdecolour
"""
The sys_* names (see load_system_colours() in sdlcolour.c).  sys_accent, sys_separator and sys_shadow are handled separately.
"""
const sys_colours_sdlkdecolour = [
    (name="sys_window_background", kde="kde_view_background_normal"),
    (name="sys_window_foreground", kde="kde_view_foreground_normal"),
    (name="sys_dialog_background", kde="kde_window_background_normal"),
    (name="sys_dialog_foreground", kde="kde_window_foreground_normal"),
    (name="sys_button_background", kde="kde_button_background_normal"),
    (name="sys_button_foreground", kde="kde_button_foreground_normal"),
    (name="sys_button_pressed", kde="kde_button_background_alternate"),
    (name="sys_selection_background", kde="kde_selection_background_normal"),
    (name="sys_selection_foreground", kde="kde_selection_foreground_normal"),
    (name="sys_tooltip_background", kde="kde_tooltip_background_normal"),
    (name="sys_tooltip_foreground", kde="kde_tooltip_foreground_normal"),
    (name="sys_inactive", kde="kde_window_foreground_inactive"),
    (name="sys_link", kde="kde_view_foreground_link")
]

# PORT: sdlkdecolour.c lookup_colour
function lookup_colour(t::kde_table, name::String)::Union{Nothing, kde_colour}
    for c in t.colours
        c.name == name && return c
    end

    return nothing
end

# PORT: sdlkdecolour.c set_colour
function set_colour(
    t::kde_table, name::String, r::Integer, g::Integer, b::Integer, a::Integer
)::Nothing
    c = lookup_colour(t, name)

    if c === nothing
        length(t.colours) >= KDE_MAX_COLOURS && return nothing
        c = kde_colour(name, 0, 0, 0, 0)
        push!(t.colours, c)
    end

    c.r = r
    c.g = g
    c.b = b
    c.a = a
    return nothing
end

# <ctype.h>, in the C locale
isupper_ascii(c::UInt8)::Bool = UInt8('A') <= c <= UInt8('Z')
islower_ascii(c::UInt8)::Bool = UInt8('a') <= c <= UInt8('z')
isdigit_ascii(c::UInt8)::Bool = UInt8('0') <= c <= UInt8('9')
isspace_ascii(c::UInt8)::Bool = c == UInt8(' ') || UInt8('\t') <= c <= UInt8('\r')

# PORT: sdlkdecolour.c snake_case
"""
Append `in` to `out` in snake_case.  `in` is the KConfig group or key name, e.g., `BackgroundNormal` or `activeBackground`.  A
'_' is inserted before an upper case letter that follows a lower case letter or digit, so `WM` becomes `wm`.  Returns false if
`out` overflows: `size` counts C's closing 0.
"""
function snake_case(out::Vector{UInt8}, size::Int, in_::AbstractString)::Bool
    text = codeunits(String(in_))

    for i in eachindex(text)
        c = text[i]

        if isupper_ascii(c) && i > 1 &&
            (islower_ascii(text[i - 1]) || isdigit_ascii(text[i - 1]))
            length(out) + 1 >= size && return false
            push!(out, UInt8('_'))
        end
        length(out) + 1 >= size && return false
        push!(out, isupper_ascii(c) ? c + 0x20 : c)
    end

    return true
end

# PORT: sdlkdecolour.c colour_name
"""
Map a KConfig group and key to our colour name.  The group is the text between the outer brackets of the group line, e.g.,
`Colors:Header][Inactive`.  `nothing`, C's false, for keys that do not define a colour we export.
"""
function colour_name(group::String, key::String, size::Int)::Union{Nothing, String}
    if group == "General"
        return key == "AccentColor" && size > 10 ? "kde_accent" : nothing
    end

    if startswith(group, "Colors:")
        group = String(codeunits(group)[8:end])
    elseif group != "WM"
        return nothing
    end

    buf = Vector{UInt8}("kde_")        # size >= KDE_NAME_SIZE
    while !isempty(group)              # Header][Inactive -> header_inactive
        e = findfirst("][", group)
        len = e !== nothing ? first(e) - 1 : ncodeunits(group)

        if !snake_case(buf, size, String(codeunits(group)[1:len])) ||
            !snake_case(buf, size, "_")
            return nothing
        end
        group = String(codeunits(group)[(e !== nothing ? len + 3 : len + 1):end])
    end

    return snake_case(buf, size, key) ? String(buf) : nothing
end

# PORT: sdlkdecolour.c strip as stripPCE
function stripPCE(s::String)::String
    text = codeunits(s)
    from = findfirst(!isspace_ascii, text)

    from === nothing && return ""
    return String(text[from:findlast(!isspace_ascii, text)])
end

"""
C's `sscanf(s, "%u , %u , … %n")` for `count` numbers: the numbers it read and the offset `n`, -1 when it did not get there.  A
`%u` takes a sign and keeps the low 32 bits of what strtoul() makes of the digits.
"""
function scan_unsigned(s::String, count::Int)::Tuple{Vector{UInt32}, Int}
    text = codeunits(s)
    values = UInt32[]
    p = 1
    at(q) = q <= length(text) ? text[q] : 0x00
    function skip(q)
        while isspace_ascii(at(q))
            q += 1
        end
        return q
    end

    while length(values) < count
        p = skip(p)
        if !isempty(values)
            at(p) == UInt8(',') || return values, -1
            p = skip(p + 1)
        end
        negative = at(p) == UInt8('-')
        if negative || at(p) == UInt8('+')
            p += 1
        end
        isdigit_ascii(at(p)) || return values, -1
        v = UInt128(0)
        while isdigit_ascii(at(p))
            v = min(10 * v + (at(p) - UInt8('0')), UInt128(typemax(UInt64)) + 1)
            p += 1
        end
        u = if v > typemax(UInt64)
            typemax(UInt64)
        elseif negative
            -(v % UInt64)
        else
            v % UInt64
        end
        push!(values, u % UInt32)
    end

    return values, skip(p) - 1
end

# PORT: sdlkdecolour.c parse_rgb
"Parse `r,g,b` or `r,g,b,a`.  `nothing` is C's false."
function parse_rgb(s::String)::Union{Nothing, NTuple{4, UInt32}}
    values, n = scan_unsigned(s, 4)
    if length(values) != 4
        values, n = scan_unsigned(s, 3)
        length(values) == 3 || return nothing
        push!(values, 255)
    end
    if n == ncodeunits(s) && all(<=(255), values)
        return (values[1], values[2], values[3], values[4])
    end

    return nothing
end

"C's `fgets(line, size, fd)`: at most `size - 1` bytes, up to and with a newline; `nothing` is NULL. The text ends at a 0."
function read_line(fd::IO, size::Int)::Union{Nothing, String}
    line = UInt8[]

    while length(line) < size - 1 && !eof(fd)
        c = read(fd, UInt8)
        push!(line, c)
        c == UInt8('\n') && break
    end
    isempty(line) && return nothing
    zero_ = findfirst(==(0x00), line)
    return String(zero_ === nothing ? line : line[1:(zero_ - 1)])
end

"The file for reading, or `nothing` where fopen() answers NULL."
function open_for_reading(path::String)::Union{Nothing, IOStream}
    try
        return open(path, "r")
    catch e
        e isa SystemError || rethrow()
        return nothing
    end
end

"The bytes `from:to` of a text."
bytes_of(s::String, from::Int, to::Int=ncodeunits(s))::String =
    String(codeunits(s)[from:to])

# PORT: sdlkdecolour.c read_kdeglobals
function read_kdeglobals(t::kde_table, dir::String)::Nothing
    path = dir * "/kdeglobals"
    group = ""

    ncodeunits(path) >= 4096 && return nothing             # sizeof(path)
    fd = open_for_reading(path)
    fd === nothing && return nothing

    while (line = read_line(fd, 1024)) !== nothing
        s = stripPCE(line)

        if isempty(s) || startswith(s, '#')
            continue
        end

        if startswith(s, '[')          # [group] or [group][sub][$i]
            e = findlast(==(UInt8(']')), codeunits(s))

            group = ""
            if e === nothing || e - 1 >= 256               # sizeof(group)
                continue
            end
            group = bytes_of(s, 2, e - 1)
            flags = findfirst("][\$", group)
            if flags !== nothing
                group = bytes_of(group, 1, first(flags) - 1)
            end
        elseif !isempty(group)
            eq = findfirst(==(UInt8('=')), codeunits(s))

            eq === nothing && continue
            key = stripPCE(bytes_of(s, 1, eq - 1))
            value = stripPCE(bytes_of(s, eq + 1))
            opt = findfirst(==(UInt8('[')), codeunits(key))

            if opt !== nothing         # Key[$e] or Key[de]
                if opt == ncodeunits(key) || codeunit(key, opt + 1) != UInt8('$')
                    continue           # localized value
                end
                key = bytes_of(key, 1, opt - 1)
            end

            name = colour_name(group, key, KDE_NAME_SIZE)
            name === nothing && continue
            rgba = parse_rgb(value)
            rgba !== nothing && set_colour(t, name, rgba...)
        end
    end

    close(fd)
    return nothing
end

# PORT: sdlkdecolour.c read_dirs_reversed
"""
Read the kdeglobals files.  XDG_CONFIG_DIRS lists the directories in order of decreasing importance and XDG_CONFIG_HOME is more
important than all of them.  We read the least important first, so more important files override.
"""
function read_dirs_reversed(t::kde_table, dirs::String)::Nothing
    sep = findlast(==(UInt8(':')), codeunits(dirs))

    if sep !== nothing
        if sep < ncodeunits(dirs)
            read_kdeglobals(t, bytes_of(dirs, sep + 1))
        end
        read_dirs_reversed(t, bytes_of(dirs, 1, sep - 1))
    elseif !isempty(dirs)
        read_kdeglobals(t, dirs)
    end
    return nothing
end

# PORT: sdlkdecolour.c read_config
function read_config(t::kde_table)::Nothing
    dirs = get(ENV, "XDG_CONFIG_DIRS", "")
    home = get(ENV, "XDG_CONFIG_HOME", "")

    read_dirs_reversed(t, !isempty(dirs) ? dirs : "/etc/xdg")

    if !isempty(home)
        read_kdeglobals(t, home)
    elseif haskey(ENV, "HOME")
        dir = ENV["HOME"] * "/.config"

        if ncodeunits(dir) < 4096      # sizeof(dir)
            read_kdeglobals(t, dir)
        end
    end
    return nothing
end

# PORT: sdlkdecolour.c add_colour as add_colour_sdlkdecolour
function add_colour_sdlkdecolour(
    add::F, closure::C, name::String, c::kde_colour
)::Nothing where {F, C}
    add(name, Int(c.r), Int(c.g), Int(c.b), Int(c.a), closure)
    return nothing
end

# PORT: sdlkdecolour.c add_mixed_colour
"Mix `fg` into `bg` for `f` (0..1).  Used for the separator and shadow, for which KDE has no colours."
function add_mixed_colour(
    add::F, closure::C, name::String, bg::kde_colour, fg::kde_colour, f::Float64
)::Nothing where {F, C}
    level(b, a) = unsafe_trunc(UInt8, b + (Int(a) - Int(b)) * f + 0.5)
    c = kde_colour(name, level(bg.r, fg.r), level(bg.g, fg.g), level(bg.b, fg.b), 255)

    add_colour_sdlkdecolour(add, closure, name, c)
    return nothing
end

# PORT: sdlkdecolour.c kde_system_colours
function kde_system_colours(add::F, closure::C)::Nothing where {F, C}
    t = kde_table()

    for d in breeze_light
        set_colour(t, d.name, d.r, d.g, d.b, d.a)
    end
    read_config(t)

    for c in t.colours
        add_colour_sdlkdecolour(add, closure, c.name, c)
    end

    for sys in sys_colours_sdlkdecolour
        c = lookup_colour(t, sys.kde)
        c !== nothing && add_colour_sdlkdecolour(add, closure, sys.name, c)
    end

    c = lookup_colour(t, "kde_accent")
    if c === nothing
        c = lookup_colour(t, "kde_view_decoration_focus")
    end
    c !== nothing && add_colour_sdlkdecolour(add, closure, "sys_accent", c)

    bg = lookup_colour(t, "kde_window_background_normal")
    fg = lookup_colour(t, "kde_window_foreground_normal")
    if bg !== nothing && fg !== nothing
        add_mixed_colour(add, closure, "sys_separator", bg, fg, 0.2)
        add_mixed_colour(add, closure, "sys_shadow", bg, fg, 0.4)
    end
    return nothing
end
