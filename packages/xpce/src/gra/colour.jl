# UPSTREAM: swipl-devel packages/xpce/src/gra/colour.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: colour.c ThemeColours as colour_state
"The changing static of colour.c."
mutable struct colour_state
    ThemeColours::Union{Nothing, Chain}    # All theme colours
end
const S_colour = colour_state(nothing)

# PORT: colour.c toRBG
@pce function toRBG(
    r::Ref{PceInt}, g::Ref{PceInt}, b::Ref{PceInt}, model::Name
)::status
    if isDefault(r[]) || isDefault(g[]) || isDefault(b[])
        return FAIL
    end

    if model == NAME_hsv
        ih = rem(valInt(r[]), 360)
        is = valInt(g[])
        iv = valInt(b[])
        R, G, B = Ref(0.0), Ref(0.0), Ref(0.0)

        if is > 100
            return errorPce(g[], NAME_unexpectedType, CtoType("0..100"))
        end
        if iv > 100
            return errorPce(g[], NAME_unexpectedType, CtoType("0..100"))
        end

        if ih < 0
            ih += 360
        end

        HSVToRGB(ih / 360.0, is / 100.0, iv / 100.0, R, G, B)
        r[] = toInt(unsafe_trunc(Int, Float32(R[]) * 255 + 0.5))
        g[] = toInt(unsafe_trunc(Int, Float32(G[]) * 255 + 0.5))
        b[] = toInt(unsafe_trunc(Int, Float32(B[]) * 255 + 0.5))
    end

    return SUCCEED
end

"One colour component as C's `%02x` of an `unsigned int`."
hex02(i::PceInt)::String = string(valInt(i) % UInt32; base=16, pad=2)

# PORT: colour.c defcolourname
@pce function defcolourname(
    r::PceInt, g::PceInt, b::PceInt, a::PceInt
)::Union{Nothing, Name}
    if notDefault(r) && notDefault(g) && notDefault(b)
        if isDefault(a) || a == toInt(255)
            buf = "#" * hex02(r) * hex02(g) * hex02(b)
        else
            buf = "#" * hex02(r) * hex02(g) * hex02(b) * hex02(a)
        end

        return CtoName(buf)
    end

    return nothing
end

# PORT: colour.c initialiseColour
@pce function initialiseColour(
    c::Colour, name::Name, r::PceInt, g::PceInt, b::PceInt, a::PceInt, model::Name
)::status
    hex = zeros(Int, 4)

    if notDefault(name)
        @assign c name name
    end

    if notDefault(name) &&
        isDefault(r) && isDefault(g) && isDefault(b) &&
        parse_hex_colour(strName(name), hex)
        r = toInt(hex[1])
        g = toInt(hex[2])
        b = toInt(hex[3])
        if isDefault(a)
            a = toInt(hex[4])
        end
    end

    if isDefault(a)
        a = toInt(255)
    end

    if isDefault(r) && isDefault(g) && isDefault(b)
        @assign c kind NAME_named
        ws_named_colour(c)
        if a != toInt(255)
            @assign c rgba toInt(valInt(c.rgba) | (valInt(a) << 24))
        end
    elseif notDefault(r) && notDefault(g) && notDefault(b)
        @assign c kind NAME_rgb

        rr, rg, rb = Ref{PceInt}(r), Ref{PceInt}(g), Ref{PceInt}(b)
        toRBG(rr, rg, rb, model) || return FAIL
        r, g, b = rr[], rg[], rb[]

        if isDefault(name)
            name = defcolourname(r, g, b, a)
            @assign c name name
        end
        rgba = RGBA(valInt(r), valInt(g), valInt(b), valInt(a))
        @assign c rgba toInt(rgba)
    else
        return errorPce(
            c, NAME_instantiationFault, getMethodFromFunction(initialiseColour)
        )
    end

    appendHashTable(GD.ColourTable, c.name, c)
    appendHashTable(GD.RevColourTable, c.rgba, c)

    return SUCCEED
end

# The reverse table maps an RGBA value to a colour to answer a lookup from RGB values. A colour that changes its value claims
# the slot for its new value if no other colour does. The value of a theme colour changes with the theme, so it is not a valid
# answer. Theme colours are never added to this table.

# PORT: colour.c unregister_rgba
@pce function unregister_rgba(c::Colour)::Nothing
    if getMemberHashTable(GD.RevColourTable, c.rgba) == c
        deleteHashTable(GD.RevColourTable, c.rgba)
    end
end

# PORT: colour.c register_rgba
@pce function register_rgba(c::Colour)::Nothing
    if isInteger(c.rgba) && getMemberHashTable(GD.RevColourTable, c.rgba) === nothing
        appendHashTable(GD.RevColourTable, c.rgba, c)
    end
end

# PORT: colour.c rgbaColour
"""
    rgbaColour(c, rgba)

Change the RGBA value of a colour in place. Drawing uses the Colour object, so the windows show the new value after they are
redrawn. This is used for the system colours, whose value follows the desktop settings.
"""
@pce function rgbaColour(c::Colour, rgba::PceInt)::status
    unregister_rgba(c)
    @assign c rgba rgba
    register_rgba(c)

    return SUCCEED
end

# PORT: colour.c unlinkColour
"""
    unlinkColour(c)

Both tables hold their Colours with `refer` none, so a Colour that is garbage collected has to take its entries out itself.
Leaving one behind hands the next lookup a freed object: two colours can share a name or an RGBA value, so only remove an
entry that is still this one.
"""
@pce function unlinkColour(c::Colour)::status
    if getMemberHashTable(GD.ColourTable, c.name) == c
        deleteHashTable(GD.ColourTable, c.name)
    end
    if getMemberHashTable(GD.RevColourTable, c.rgba) == c
        deleteHashTable(GD.RevColourTable, c.rgba)
    end

    return SUCCEED
end

# PORT: colour.c ensure_theme_colours
"""
    ensure_theme_colours()

The built-in theme colours are created when class theme_colour is realised. Classes are realised on first use, so we must
realise it before looking up a colour by name.
"""
@inline function ensure_theme_colours()::Nothing
    if S_colour.ThemeColours === nothing
        realiseClass(GD.ClassThemeColour)
    end
    return nothing
end

# PORT: colour.c getExistingColour
"""
    getExistingColour(name)

The colour named `name` if it exists, notably a theme colour. Unlike converting a name to a colour, this does not create a
colour.
"""
@pce function getExistingColour(name::Name)::Union{Nothing, Colour}
    ensure_theme_colours()

    return getMemberHashTable(GD.ColourTable, name)
end

# PORT: colour.c getLookupColour
@pce function getLookupColour(
    class::Class, name::Union{Nothing, Name},
    r::PceInt, g::PceInt, b::PceInt, a::PceInt, model::Name
)::Union{Nothing, Colour}
    ensure_theme_colours()
    if isDefault(a)
        a = toInt(255)
    end

    if isDefault(name) && notDefault(r) && notDefault(g) && notDefault(b)
        rr, rg, rb = Ref{PceInt}(r), Ref{PceInt}(g), Ref{PceInt}(b)
        toRBG(rr, rg, rb, model) || return nothing

        rgba = toInt(RGBA(valInt(rr[]), valInt(rg[]), valInt(rb[]), valInt(a)))
        return getMemberHashTable(GD.RevColourTable, rgba)
    end

    if name !== nothing
        return getMemberHashTable(GD.ColourTable, name)
    end

    return nothing
end

# PORT: colour.c getHexColour
# SYNC 11.0.4: d9d53bf79
@pce function getHexColour(c::Colour)::Union{Nothing, Name}
    return defcolourname(
        getRedColour(c), getGreenColour(c), getBlueColour(c), getAlphaColour(c)
    )
end

# PORT: colour.c getStorageReferenceColour
@pce function getStorageReferenceColour(c::Colour)::Union{Nothing, Name}
    if c.kind == NAME_named || c.kind == NAME_theme
        return c.name
    else
        return defcolourname(
            getRedColour(c), getGreenColour(c), getBlueColour(c), getAlphaColour(c)
        )
    end
end

# PORT: colour.c equalColour
@pce function equalColour(c1::Colour, c2::PceAny)::status
    if c1 == c2
        return SUCCEED
    end
    if instanceOfObject(c1, GD.ClassColour) && instanceOfObject(c2, GD.ClassColour)
        other::Colour = c2
        if c1.name == other.name
            return SUCCEED
        end

        ws_named_colour(c1)
        ws_named_colour(other)
        if c1.rgba == other.rgba
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: colour.c storeColour
@pce function storeColour(c::Colour, file::FileObj)::status
    return storeSlotsObject(c, file)
end

# PORT: colour.c loadColour
@pce function loadColour(c::Colour, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(c, fd, def)

    if c.kind == NAME_named && !isInteger(c.rgba)
        @assign c rgba DEFAULT
    end

    return SUCCEED
end

# PORT: colour.c take_hex
"The value of `digits` hexadecimal digits of `s` from position `from` (0-based; C: the pointer `s`), -1 if one is no digit."
@pce function take_hex(s::String, from::Int, digits::Int)::Int
    v = 0

    for i in from:(from + digits - 1)
        ch = codeunit(s, i + 1)
        if UInt8('0') <= ch <= UInt8('9')
            v = v * 16 + ch - UInt8('0')
        elseif UInt8('a') <= ch <= UInt8('f')
            v = v * 16 + ch - UInt8('a') + 10
        elseif UInt8('A') <= ch <= UInt8('F')
            v = v * 16 + ch - UInt8('A') + 10
        else
            return -1              # error
        end
    end

    return v
end

# PORT: colour.c parse_hex_colour
"Parse #RGB, #RGBA, #RRGGBB or #RRGGBBAA into `rgba` (0..255)."
@pce function parse_hex_colour(s::String, rgba::Vector{Int})::Bool
    has_alpha = false

    if !startswith(s, '#')
        return false
    end

    n = ncodeunits(s) - 1
    if n == 4                      # #RGBA
        has_alpha = true
        dgs = 1
    elseif n == 3                  # #RGB
        dgs = 1
    elseif n == 8                  # #RRGGBBAA
        has_alpha = true
        dgs = 2
    elseif n == 6                  # #RRGGBB
        dgs = 2
    else
        return false
    end

    p = 1                          # skip #
    rgba[4] = 255
    for i in 0:((has_alpha ? 4 : 3) - 1)
        v = take_hex(s, p, dgs)

        if v < 0
            return false
        end
        rgba[i + 1] = dgs == 1 ? v * 16 + v : v
        p += dgs
    end

    return true
end

# PORT: colour.c getConvertColour
@pce function getConvertColour(class::Class, name::Name)::Union{Nothing, Colour}
    ensure_theme_colours()
    if (c = getMemberHashTable(GD.ColourTable, name)) !== nothing
        return c
    end

    rgba = zeros(Int, 4)
    if parse_hex_colour(strName(name), rgba)
        return answerObject(
            GD.ClassColour, name,
            toInt(rgba[1]), toInt(rgba[2]), toInt(rgba[3]),
            toInt(rgba[4])
        )
    end
    if startswith(strName(name), '#')
        return nothing
    end

    return answerObject(GD.ClassColour, name)
end

# PORT: colour.c getRedColour
@pce function getRedColour(c::Colour)::PceInt
    if isDefault(c.rgba)
        ws_named_colour(c)
    end

    return toInt(ColorRValue(valInt(c.rgba)))
end

# PORT: colour.c getGreenColour
@pce function getGreenColour(c::Colour)::PceInt
    if isDefault(c.rgba)
        ws_named_colour(c)
    end

    return toInt(ColorGValue(valInt(c.rgba)))
end

# PORT: colour.c getBlueColour
@pce function getBlueColour(c::Colour)::PceInt
    if isDefault(c.rgba)
        ws_named_colour(c)
    end

    return toInt(ColorBValue(valInt(c.rgba)))
end

# PORT: colour.c getAlphaColour
@pce function getAlphaColour(c::Colour)::PceInt
    if isDefault(c.rgba)
        ws_named_colour(c)
    end

    return toInt(ColorAValue(valInt(c.rgba)))
end

# PORT: colour.c get_hsv_colour
@pce function get_hsv_colour(
    c::Colour, h::Ref{Float64}, s::Ref{Float64}, v::Ref{Float64}
)::status
    if isDefault(c.rgba)
        ws_named_colour(c)
    end

    r = ColorRValue(valInt(c.rgba)) / 255.0
    g = ColorGValue(valInt(c.rgba)) / 255.0
    b = ColorBValue(valInt(c.rgba)) / 255.0

    RGBToHSV(r, g, b, h, s, v)

    return SUCCEED
end

# PORT: colour.c getHueColour
@pce function getHueColour(c::Colour)::PceInt
    h, s, v = Ref(0.0), Ref(0.0), Ref(0.0)

    get_hsv_colour(c, h, s, v) || return nothing

    return toNum(h[] * 360.0)
end

# PORT: colour.c getSaturationColour
@pce function getSaturationColour(c::Colour)::PceInt
    h, s, v = Ref(0.0), Ref(0.0), Ref(0.0)

    get_hsv_colour(c, h, s, v) || return nothing

    return toNum(s[] * 100.0)
end

# PORT: colour.c getValueColour
@pce function getValueColour(c::Colour)::PceInt
    h, s, v = Ref(0.0), Ref(0.0), Ref(0.0)

    get_hsv_colour(c, h, s, v) || return nothing

    return toNum(v[] * 100.0)
end

# PORT: colour.c associateColour
"""
    associateColour(c, r, g, b, a)

We store derived colours in a chain associated with the main colour, so they remain in existence as long as the main colour.
"""
@pce function associateColour(
    c::Colour, r::PceInt, g::PceInt, b::PceInt, a::PceInt
)::Union{Nothing, Colour}
    name = defcolourname(r, g, b, a)
    if (c2 = getMemberHashTable(GD.ColourTable, name)) === nothing
        c2 = newObject(GD.ClassColour, name, r, g, b, a)
    end

    if (ch = getAttributeObject(c, NAME_associates)) === nothing
        attributeObject(c, NAME_associates, newObject(GD.ClassChain, c2))
    else
        addChain(ch, c2)
    end

    return c2
end

# PORT: colour.c getHiliteColour
@pce function getHiliteColour(c::Colour, h::Num)::Union{Nothing, Colour}
    if isDefault(c.rgba)
        ws_named_colour(c)
    end

    if isDefault(h)                # see comment at rc_colour
        i = getIntensityColour(c)
        dark = i !== nothing && valInt(i) < 128

        h = getClassVariableValueObject(
            c, dark ? NAME_darkHiliteFactor : NAME_hiliteFactor
        )
        hf = Float32(
            if h !== nothing
                valNum(h)
            elseif dark
                0.2
            else
                0.9
            end
        )
    else
        hf = Float32(valNum(h))
    end

    rgb = valInt(c.rgba) % COLORRGBA
    r = Int(ColorRValue(rgb))
    g = Int(ColorGValue(rgb))
    b = Int(ColorBValue(rgb))

    r = r + unsafe_trunc(Int, Float32(255 - r) * hf)
    g = g + unsafe_trunc(Int, Float32(255 - g) * hf)
    b = b + unsafe_trunc(Int, Float32(255 - b) * hf)

    return associateColour(c, toInt(r), toInt(g), toInt(b), getAlphaColour(c))
end

# PORT: colour.c getReduceColour
@pce function getReduceColour(c::Colour, re::Num)::Union{Nothing, Colour}
    if isDefault(re)
        re = getClassVariableValueObject(c, NAME_reduceFactor)
    end
    rf = Float32(re !== nothing ? valNum(re) : 0.6)

    if isDefault(c.rgba)
        ws_named_colour(c)
    end

    rgb = valInt(c.rgba) % COLORRGBA
    r = Int(ColorRValue(rgb))
    g = Int(ColorGValue(rgb))
    b = Int(ColorBValue(rgb))

    r = unsafe_trunc(Int, Float32(r) * rf)
    g = unsafe_trunc(Int, Float32(g) * rf)
    b = unsafe_trunc(Int, Float32(b) * rf)

    return associateColour(c, toInt(r), toInt(g), toInt(b), getAlphaColour(c))
end

# PORT: colour.c getFadeColour
"""
    getFadeColour(c, f)

Return a colour with the same RGB as `c` but alpha multiplied by `f`. Factor 0 fades to fully transparent, factor 1 is a
no-op, values above 1 clamp at fully opaque. The class variable `fade_factor` supplies a default; hard-coded fallback 0.5.
"""
@pce function getFadeColour(c::Colour, f::Num)::Union{Nothing, Colour}
    if isDefault(f)
        f = getClassVariableValueObject(c, NAME_fadeFactor)
    end
    ff = Float32(f !== nothing ? valNum(f) : 0.5)

    if isDefault(c.rgba)
        ws_named_colour(c)
    end

    a = unsafe_trunc(Int, Float32(valInt(getAlphaColour(c))) * ff)
    if a < 0
        a = 0
    end
    if a > 255
        a = 255
    end

    rgb = valInt(c.rgba) % COLORRGBA
    r = Int(ColorRValue(rgb))
    g = Int(ColorGValue(rgb))
    b = Int(ColorBValue(rgb))

    return associateColour(c, toInt(r), toInt(g), toInt(b), toInt(a))
end

# PORT: colour.c getMixColour
"""
    getMixColour(c, with, f)

Return the colour that is `f` of the way from `c` towards `with`. 0.0 returns `c` and 1.0 returns `with`. This is used to
derive colours that work on light and dark backgrounds alike, e.g., moving a background a little towards the text colour.
"""
@pce function getMixColour(c::Colour, with::Colour, f::Num)::Union{Nothing, Colour}
    mf = Float32(isDefault(f) ? 0.5 : valNum(f))
    lround(x::Float32)::Int = round(Int, Float64(x), RoundNearestTiesAway)

    if isDefault(c.rgba)
        ws_named_colour(c)
    end
    if isDefault(with.rgba)
        ws_named_colour(with)
    end

    c1 = valInt(c.rgba) % COLORRGBA
    c2 = valInt(with.rgba) % COLORRGBA
    r1, r2 = Int(ColorRValue(c1)), Int(ColorRValue(c2))
    g1, g2 = Int(ColorGValue(c1)), Int(ColorGValue(c2))
    b1, b2 = Int(ColorBValue(c1)), Int(ColorBValue(c2))
    r = r1 + lround((r2 - r1) * mf)
    g = g1 + lround((g2 - g1) * mf)
    b = b1 + lround((b2 - b1) * mf)

    return associateColour(c, toInt(r), toInt(g), toInt(b), getAlphaColour(c))
end

# PORT: colour.c getIntensityColour
@pce function getIntensityColour(c::Colour)::PceInt
    if isDefault(c.rgba)
        ws_named_colour(c)
    end

    rgb = valInt(c.rgba) % COLORRGBA
    r = Int(ColorRValue(rgb))
    g = Int(ColorGValue(rgb))
    b = Int(ColorBValue(rgb))

    return toInt(div(r * 20 + g * 32 + b * 18, 20 + 32 + 18))
end

# ── colour distance ───────────────────────────────────────────────────────────────────

# PORT: colour.c rgb_to_lab
"Convert 8-bit RGB to CIE Lab."
@pce function rgb_to_lab(
    r::Float64, g::Float64, b::Float64,
    L::Ref{Float64}, a::Ref{Float64}, bp::Ref{Float64}
)::Nothing
    # Normalize and linearize sRGB
    rs, gs, bs = r / 255.0, g / 255.0, b / 255.0
    R = rs <= 0.04045 ? rs / 12.92 : c_pow((rs + 0.055) / 1.055, 2.4)
    G = gs <= 0.04045 ? gs / 12.92 : c_pow((gs + 0.055) / 1.055, 2.4)
    B = bs <= 0.04045 ? bs / 12.92 : c_pow((bs + 0.055) / 1.055, 2.4)

    # Convert to XYZ (D65)
    X = R * 0.4124564 + G * 0.3575761 + B * 0.1804375
    Y = R * 0.2126729 + G * 0.7151522 + B * 0.0721750
    Z = R * 0.0193339 + G * 0.1191920 + B * 0.9503041

    # Normalize to reference white
    X /= 0.95047
    Y /= 1.00000
    Z /= 1.08883

    # XYZ to Lab helper
    fx = X > 0.008856 ? c_cbrt(X) : (7.787 * X + 16.0 / 116.0)
    fy = Y > 0.008856 ? c_cbrt(Y) : (7.787 * Y + 16.0 / 116.0)
    fz = Z > 0.008856 ? c_cbrt(Z) : (7.787 * Z + 16.0 / 116.0)

    L[] = (116.0 * fy) - 16.0
    a[] = 500.0 * (fx - fy)
    bp[] = 200.0 * (fy - fz)
end

# PORT: colour.c cie_de2000
"""
    cie_de2000(l_1, a_1, b_1, l_2, a_2, b_2)

The CIEDE2000 color-difference formula. The C is copied from https://stackoverflow.com/questions/6630599 ("Are there known
implementations of the CIEDE2000 or CIE94 delta E color difference"), code in the public domain; its comment holds test cases.
"""
@pce function cie_de2000(
    l_1::Float64, a_1::Float64, b_1::Float64,
    l_2::Float64, a_2::Float64, b_2::Float64
)::Float64
    M_PI = Float64(pi)
    # k_l, k_c, k_h are parametric factors to be adjusted according to different viewing parameters such as textures,
    # backgrounds...
    k_l = 1.0
    k_c = 1.0
    k_h = 1.0
    n = (c_hypot(a_1, b_1) + c_hypot(a_2, b_2)) * 0.5
    n = n * n * n * n * n * n * n
    # A factor involving chroma raised to the power of 7 designed to make the influence of chroma on the total color
    # difference more accurate.
    n = 1.0 + 0.5 * (1.0 - sqrt(n / (n + 6103515625.0)))
    # hypot calculates the Euclidean distance while avoiding overflow/underflow.
    c_1 = c_hypot(a_1 * n, b_1)
    c_2 = c_hypot(a_2 * n, b_2)
    # atan2 is preferred over atan because it accurately computes the angle of a point (x, y) in all quadrants, handling the
    # signs of both coordinates.
    h_1 = c_atan2(b_1, a_1 * n)
    h_2 = c_atan2(b_2, a_2 * n)
    if h_1 < 0.0
        h_1 += 2.0 * M_PI
    end
    if h_2 < 0.0
        h_2 += 2.0 * M_PI
    end
    n = abs(h_2 - h_1)
    # Cross-implementation consistent rounding.
    if M_PI - 1E-14 < n && n < M_PI + 1E-14
        n = M_PI
    end
    # When the hue angles lie in different quadrants, the straightforward average can produce a mean that incorrectly suggests
    # a hue angle in the wrong quadrant, the next lines handle this issue.
    h_m = (h_1 + h_2) * 0.5
    h_d = (h_2 - h_1) * 0.5
    if M_PI < n
        if 0.0 < h_d
            h_d -= M_PI
        else
            h_d += M_PI
        end
        h_m += M_PI
    end
    p = 36.0 * h_m - 55.0 * M_PI
    n = (c_1 + c_2) * 0.5
    n = n * n * n * n * n * n * n
    # The hue rotation correction term is designed to account for the non-linear behavior of hue differences in the blue
    # region.
    r_t =
        -2.0 * sqrt(n / (n + 6103515625.0)) *
        c_sin(M_PI / 3.0 * c_exp(p * p / (-25.0 * M_PI * M_PI)))
    n = (l_1 + l_2) * 0.5
    n = (n - 50.0) * (n - 50.0)
    # Lightness.
    l = (l_2 - l_1) / (k_l * (1.0 + 0.015 * n / sqrt(20.0 + n)))
    # These coefficients adjust the impact of different harmonic components on the hue difference calculation.
    t =
        1.0 + 0.24 * c_sin(2.0 * h_m + M_PI / 2.0) +
        0.32 * c_sin(3.0 * h_m + 8.0 * M_PI / 15.0) - 0.17 * c_sin(h_m + M_PI / 3.0) -
        0.20 * c_sin(4.0 * h_m + 3.0 * M_PI / 20.0)
    n = c_1 + c_2
    # Hue.
    h = 2.0 * sqrt(c_1 * c_2) * c_sin(h_d) / (k_h * (1.0 + 0.0075 * n * t))
    # Chroma.
    c = (c_2 - c_1) / (k_c * (1.0 + 0.0225 * n))
    # Returning the square root ensures that the result represents the "true" geometric distance in the color space.
    return sqrt(l * l + h * h + c * c + c * h * r_t)
end

# PORT: colour.c deltaE_rgb
"Compute DeltaE between two RGB colors."
@pce function deltaE_rgb(
    r1::UInt8, g1::UInt8, b1::UInt8, r2::UInt8, g2::UInt8, b2::UInt8
)::Float64
    L1, a1, b_1 = Ref(0.0), Ref(0.0), Ref(0.0)
    L2, a2, b_2 = Ref(0.0), Ref(0.0), Ref(0.0)
    rgb_to_lab(r1, g1, b1, L1, a1, b_1)
    rgb_to_lab(r2, g2, b2, L2, a2, b_2)
    return cie_de2000(L1[], a1[], b_1[], L2[], a2[], b_2[])
end

# PORT: colour.c getDistanceColour
@pce function getDistanceColour(me::Colour, to::PceAny)::PceInt
    ws_named_colour(me)
    me_rgb = valInt(me.rgba) & 0xffffff

    if instanceOfObject(to, GD.ClassColour)
        toc::Colour = to
        ws_named_colour(toc)
        to_rgb = valInt(toc.rgba) & 0xffffff
    else
        to_rgb = valInt(to) & 0xffffff
    end

    r1 = ColorRValue(me_rgb)
    g1 = ColorGValue(me_rgb)
    b1 = ColorBValue(me_rgb)

    r2 = ColorRValue(to_rgb)
    g2 = ColorGValue(to_rgb)
    b2 = ColorBValue(to_rgb)

    return toNum(deltaE_rgb(r1, g1, b1, r2, g2, b2))
end

# ── class declaration ─────────────────────────────────────────────────────────────────

# PORT: colour.c T_mix as T_mix_colour
const T_mix_colour = ["with=colour", "factor=[0.0..1.0]"]

# PORT: colour.c T_lookup as T_lookup_colour
const T_lookup_colour = [
    "[name|int]",
    "red=[0..360]",
    "green=[0..255]",
    "blue=[0..255]",
    "alpha=[0..255]",
    "model=[{rgb,hsv}]"
]

# PORT: colour.c T_initialise as T_initialise_colour
const T_initialise_colour = [
    "name=[name]",
    "red=[0..360]",
    "green=[0..255]",
    "blue=[0..255]",
    "alpha=[0..255]",
    "model=[{rgb,hsv}]"
]

# PORT: colour.c var_colour
const var_colour = vardecl[
    IV(NAME_name, "name|int", IV_GET, NAME_name, "Name of the colour"),
    IV(
        NAME_kind, "{named,rgb,theme}", IV_GET,
        NAME_kind, "From colour-name database, user-defined or theme"
    ),
    IV(NAME_rgba, "[int]", IV_GET, NAME_colour, "Encoded RGBA tuple")
]

# PORT: colour.c send_colour
const send_colour = senddecl[
    SM(
        NAME_initialise, 6, T_initialise_colour, initialiseColour,
        DEFAULT, "Create from name and optional rgb"
    ),
    SM(NAME_unlink, 0, nothing, unlinkColour, DEFAULT, "Deallocate the colour object"),
    SM(NAME_equal, 1, "any", equalColour, DEFAULT, "Test if colours have equal RGB")
]

# PORT: colour.c get_colour
const get_colour = getdecl[
    GM(
        NAME_hilite, 1, "colour", "factor=[0.0..1.0]", getHiliteColour,
        NAME_3d, "Hilited version of the colour"
    ),
    GM(
        NAME_reduce, 1, "colour", "factor=[0.0..1.0]", getReduceColour,
        NAME_3d, "Reduced version of the colour"
    ),
    GM(
        NAME_fade, 1, "colour", "factor=[0.0..1.0]", getFadeColour,
        NAME_3d, "Same RGB with alpha multiplied by factor"
    ),
    GM(
        NAME_mix, 2, "colour", T_mix_colour, getMixColour,
        NAME_colour, "Colour factor of the way towards another colour"
    ),
    GM(
        NAME_convert, 1, "colour", "name", getConvertColour,
        NAME_conversion, "Convert X-colour name"
    ),
    GM(
        NAME_storageReference, 0, "name", nothing, getStorageReferenceColour,
        NAME_file, "Description name for ->save_in_file"
    ),
    GM(
        NAME_intensity, 0, "0..255", nothing, getIntensityColour,
        NAME_grey, "Total light intensity of the colour"
    ),
    GM(
        NAME_distance, 1, "int", "colour|int", getDistanceColour,
        NAME_grey, "Similarity using CIEDE2000 (ΔE₀₀)"
    ),
    GM(
        NAME_lookup, 6, "colour", T_lookup_colour, getLookupColour,
        NAME_oms, "Lookup in @colours table"
    ),
    GM(NAME_red, 0, "0..255", nothing, getRedColour, NAME_colour, "RGB red component"),
    GM(NAME_green, 0, "0..255", nothing, getGreenColour, NAME_colour, "RGB red component"),
    GM(NAME_blue, 0, "0..255", nothing, getBlueColour, NAME_colour, "RGB red component"),
    GM(
        NAME_alpha, 0, "0..255", nothing, getAlphaColour,
        NAME_colour, "RGBA alpha component"
    ),
    # SYNC 11.0.4: d9d53bf79
    GM(
        NAME_hex, 0, "name", nothing, getHexColour,
        NAME_colour, "Value as #rrggbb, or #rrggbbaa if not opaque"
    ),
    GM(NAME_hue, 0, "0..360", nothing, getHueColour, NAME_colour, "Hue from the HSV-model"),
    GM(
        NAME_saturation, 0, "0..100", nothing, getSaturationColour,
        NAME_colour, "Saturation from the HSV-model"
    ),
    GM(
        NAME_value, 0, "0..100", nothing, getValueColour,
        NAME_colour, "Value from the HSV-model"
    )
]

# <-hilite moves the colour towards white. For a dark colour, moving it most of the way to white makes it unrecognisable, e.g.,
# the preview of a menu item on a dark background would be almost white. Dark colours therefore use a smaller default factor.

# PORT: colour.c rc_colour
const rc_colour = classvardecl[
    RC(NAME_hiliteFactor, "0.0..1.0", "0.9", "Default factor for <-hilite'd colour"),
    RC(
        NAME_darkHiliteFactor, "0.0..1.0", "0.2",
        "Default factor for <-hilite'd colour if the colour is dark"
    ),
    RC(NAME_reduceFactor, "0.0..1.0", "0.6", "Default factor for <-reduce'd colour"),
    RC(NAME_fadeFactor, "0.0..1.0", "0.5", "Default alpha multiplier for <-fade")
]

# PORT: colour.c colour_termnames
const colour_termnames = Name[NAME_name]

# PORT: colour.c colour_decls
const colour_decls = ClassDecl(
    var_colour, send_colour, get_colour, rc_colour, 1, colour_termnames
)

# PORT: colour.c makeClassColour
@pce function makeClassColour(class::Class)::status
    declareClass(class, colour_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadColour), SendFunc(storeColour))
    cloneStyleClass(class, NAME_none)

    GD.ColourTable = globalObject(NAME_colours, GD.ClassHashTable, toInt(32))
    GD.RevColourTable = globalObject(NAME_rgba, GD.ClassHashTable, toInt(32))
    @assign GD.ColourTable refer NAME_none
    @assign GD.RevColourTable refer NAME_none

    GD.WHITE_COLOUR = newObject(GD.ClassColour, NAME_white)
    GD.GREY25_COLOUR = newObject(GD.ClassColour, NAME_grey25)
    GD.GREY50_COLOUR = newObject(GD.ClassColour, NAME_grey50)
    GD.BLACK_COLOUR = newObject(GD.ClassColour, NAME_black)
    GD.BLUE_COLOUR = newObject(GD.ClassColour, NAME_royalblue)
    # referenced from C: never free
    lockObject(GD.WHITE_COLOUR, ON)
    lockObject(GD.GREY25_COLOUR, ON)
    lockObject(GD.GREY50_COLOUR, ON)
    lockObject(GD.BLACK_COLOUR, ON)
    lockObject(GD.BLUE_COLOUR, ON)

    return SUCCEED
end

# ── theme colours ─────────────────────────────────────────────────────────────────────

# A theme colour is a colour whose name describes its role, e.g., `syntax_comment'. It is derived from the name of another
# colour, possibly another theme colour, or a colour object. The RGBA value is computed from <-derived_from when it is needed:
# changing that of any theme colour, or reloading the system colours, resets the RGBA of all theme colours to @default.
# ws_named_colour() resolves it again on the next use. This makes the order in which theme colours are created or changed
# irrelevant. Theme colours are locked, so they are never garbage collected.

# PORT: colour.c MAX_THEME_COLOUR_DEPTH
const MAX_THEME_COLOUR_DEPTH = 100

# PORT: colour.c initialiseThemeColour
@pce function initialiseThemeColour(
    tc::ThemeColour, name::Name, from::PceAny, summary::StringObj
)::status
    @assign tc name name
    @assign tc kind NAME_theme
    @assign tc rgba DEFAULT
    @assign tc derived_from from
    @assign tc summary (isDefault(summary) ? NIL : summary)

    appendHashTable(GD.ColourTable, name, tc)
    appendChain(S_colour.ThemeColours, tc)
    lockObject(tc, ON)

    return SUCCEED
end

# PORT: colour.c unlinkThemeColour
@pce function unlinkThemeColour(tc::ThemeColour)::status
    deleteChain(S_colour.ThemeColours, tc)

    return unlinkColour(tc)
end

# PORT: colour.c getLookupThemeColour
"""
    getLookupThemeColour(class, name, from, summary)

Creating a theme colour that already exists changes what it is derived from and returns the existing object.
"""
@pce function getLookupThemeColour(
    class::Class, name::Name, from::PceAny, summary::StringObj
)::Union{Nothing, ThemeColour}
    c = getMemberHashTable(GD.ColourTable, name)

    if c !== nothing && instanceOfObject(c, GD.ClassThemeColour)
        tc::ThemeColour = c
        derivedFromThemeColour(tc, from)
        if notDefault(summary)
            @assign tc summary summary
        end
        return tc
    end

    return nothing
end

# PORT: colour.c derivedFromThemeColour
@pce function derivedFromThemeColour(tc::ThemeColour, from::PceAny)::status
    if tc.derived_from != from
        @assign tc derived_from from
        invalidateThemeColours()
    end

    return SUCCEED
end

# PORT: colour.c invalidateThemeColours
"""
    invalidateThemeColours()

Reset the RGBA value of all theme colours, such that they are resolved again on the next use. Returns the number of theme
colours.
"""
@pce function invalidateThemeColours()::Int
    count = 0

    if (themes = S_colour.ThemeColours) === nothing
        return 0
    end

    @for_cell cell themes begin
        tc = ThemeColour(cell.value)

        @assign tc rgba DEFAULT
        count += 1
    end

    return count
end

# PORT: colour.c resolveThemeColour
"""
    resolveThemeColour(tc)

Compute the RGBA value of a theme colour by following <-derived_from through other theme colours until we find a resolved
theme colour or an ordinary colour. An unknown colour name or a cycle prints a message and resolves to grey50.
"""
@pce function resolveThemeColour(tc::ThemeColour)::status
    v = tc.derived_from
    rgba::PceInt = nothing

    depth = 0
    while true
        if depth > MAX_THEME_COLOUR_DEPTH
            errorPce(tc, NAME_cyclicThemeColour)
            break
        end

        if instanceOfObject(v, GD.ClassColour)
            c = Colour(v)
        elseif (c = getConvertColour(GD.ClassColour, v)) === nothing
            errorPce(tc, NAME_noNamedColour, v)
            break
        end

        if instanceOfObject(c, GD.ClassThemeColour) && isDefault(c.rgba)
            v = ThemeColour(c).derived_from
            depth += 1
            continue
        end

        ws_named_colour(c)
        rgba = c.rgba
        break
    end

    if rgba === nothing
        rgba = toInt(RGBA(127, 127, 127, 255))
    end
    @assign tc rgba rgba

    return SUCCEED
end

# PORT: colour.c T_themeColour as T_themeColour_colour
const T_themeColour_colour = ["name=name", "derived_from=name|colour", "summary=[string]*"]

# PORT: colour.c var_themeColour
const var_themeColour = vardecl[
    IV(
        NAME_derivedFrom, "name|colour", IV_GET,
        NAME_colour, "Colour name or colour this colour is derived from"
    ),
    IV(
        NAME_summary, "string*", IV_BOTH,
        NAME_manual, "Description of the role of this colour"
    )
]

# PORT: colour.c send_themeColour
const send_themeColour = senddecl[
    SM(
        NAME_initialise, 3, T_themeColour_colour, initialiseThemeColour,
        DEFAULT, "Create from semantic name and colour it is derived from"
    ),
    SM(
        NAME_unlink, 0, nothing, unlinkThemeColour,
        DEFAULT, "Remove from the theme colours"
    ),
    SM(
        NAME_derivedFrom, 1, "name|colour", derivedFromThemeColour,
        NAME_colour, "Change source; all theme colours are resolved again"
    )
]

# PORT: colour.c get_themeColour
const get_themeColour = getdecl[
    GM(
    NAME_lookup, 3, "theme_colour", T_themeColour_colour, getLookupThemeColour,
    NAME_oms, "Existing theme colour with this name"
),
]

# PORT: colour.c themeColour_termnames
const themeColour_termnames = Name[NAME_name, NAME_derivedFrom]

# PORT: colour.c themeColour_decls
const themeColour_decls = ClassDecl(
    var_themeColour, send_themeColour, get_themeColour, nothing, 2, themeColour_termnames
)

# PORT: colour.c builtin_theme_colour
"""
Theme colours used by the class variable defaults of xpce. The value is used by the default `light` theme. For each system
colour sys_<role> there is a theme colour ui_<role> that is derived from it. xpce only uses the ui_* names, such that a theme
can replace the system colours, e.g., to use a dark theme on a light desktop. The values are available as
@theme_colour_defaults, which library(pce_theme) uses to reset them when switching themes.
"""
struct builtin_theme_colour
    name::String
    value::String
    summary::String
end

# PORT: colour.c builtin_theme_colours
const builtin_theme_colours = builtin_theme_colour[
    # Basic colours of windows
    builtin_theme_colour(
        "ui_window_background", "sys_window_background",
        "Background of windows that hold a document, e.g., an editor"
    ),
    builtin_theme_colour(
        "ui_window_foreground", "sys_window_foreground",
        "Text and lines in windows that hold a document"
    ),
    builtin_theme_colour(
        "ui_dialog_background", "sys_dialog_background",
        "Background of dialog windows and their items"
    ),
    builtin_theme_colour(
        "ui_dialog_foreground", "sys_dialog_foreground",
        "Text and lines in dialog windows"
    ),
    builtin_theme_colour(
        "ui_selection_background", "sys_selection_background",
        "Background of selected items in menus and lists"
    ),
    builtin_theme_colour(
        "ui_selection_foreground", "sys_selection_foreground",
        "Text of selected items in menus and lists"
    ),
    builtin_theme_colour(
        "ui_button_background", "sys_button_background",
        "Face of buttons"
    ),
    builtin_theme_colour(
        "ui_button_foreground", "sys_button_foreground",
        "Label of buttons"
    ),
    builtin_theme_colour(
        "ui_button_pressed", "sys_button_pressed",
        "Face of a button while it is pressed"
    ),
    builtin_theme_colour(
        "ui_tooltip_background", "sys_tooltip_background",
        "Background of tooltips (balloon help)"
    ),
    builtin_theme_colour(
        "ui_tooltip_foreground", "sys_tooltip_foreground",
        "Text of tooltips (balloon help)"
    ),
    builtin_theme_colour(
        "ui_inactive", "sys_inactive",
        "Text and lines of items that cannot be used"
    ),
    builtin_theme_colour("ui_link", "sys_link", "Hyperlinks"),
    builtin_theme_colour(
        "ui_accent", "sys_accent",
        "Highlights such as the focus ring and switches that are on"
    ),
    builtin_theme_colour(
        "ui_separator", "sys_separator",
        "Lines that separate parts of a window"
    ),
    builtin_theme_colour(
        "ui_shadow", "sys_shadow",
        "Shadows and the dark side of 3-D elevations"
    ),
    # Derived from the basic colours
    builtin_theme_colour(
        "ui_margin_background", "ui_window_background",
        "Margin of an editor, e.g., with line numbers"
    ),
    builtin_theme_colour(
        "ui_scrollbar_background", "ui_dialog_background",
        "Trough of scrollbars"
    ),
    builtin_theme_colour(
        "ui_tile_gap", "ui_dialog_background",
        "Gaps between the panes of a window"
    ),
    builtin_theme_colour(
        "ui_tile_border", "ui_dialog_background",
        "Border around the panes of a window"
    ),
    builtin_theme_colour(
        "ui_tile_separator", "ui_window_foreground",
        "Line in a gap that can be dragged to resize the panes"
    ),
    # Text
    builtin_theme_colour(
        "ui_text_selection_background", "sys_text_selection_background",
        "Background of selected text"
    ),
    builtin_theme_colour(
        "ui_isearch_background", "green",
        "Current match of incremental search"
    ),
    builtin_theme_colour(
        "ui_isearch_other_background", "pale_turquoise",
        "Other matches of incremental search"
    ),
    builtin_theme_colour(
        "ui_isearch_failed_background", "rosybrown1",
        "Part of the search string that cannot be found"
    ),
    builtin_theme_colour(
        "ui_code_background", "#afb8c133",
        "Background of code in running text"
    ),
    builtin_theme_colour("ui_fold", "grey50", "Marker of folded (hidden) text"),
    builtin_theme_colour(
        "ui_cursor", "red",
        "Text cursor of the window that has the keyboard focus"
    ),
    builtin_theme_colour("ui_cursor_inactive", "grey50", "Text cursor of other windows"),
    # Dialog items
    builtin_theme_colour(
        "ui_placeholder", "grey60",
        "Placeholder text of an empty text field"
    ),
    builtin_theme_colour(
        "ui_accelerator", "grey30",
        "Underline of the accelerator key of a label"
    ),
    builtin_theme_colour(
        "ui_danger", "firebrick",
        "Border and label of a button that starts a destructive action"
    ),
    builtin_theme_colour(
        "ui_danger_foreground", "white",
        "Label of a danger button that is the default button"
    ),
    # Reports, named after the kind of `object->report'
    builtin_theme_colour("ui_error", "red", "Error messages on a reporter"),
    builtin_theme_colour("ui_warning", "orange3", "Warning messages on a reporter"),
    # ANSI terminal colours
    builtin_theme_colour("ansi_black", "black", "Terminal colour 0 (black)"),
    builtin_theme_colour("ansi_red", "red3", "Terminal colour 1 (red)"),
    builtin_theme_colour("ansi_green", "green3", "Terminal colour 2 (green)"),
    builtin_theme_colour("ansi_yellow", "yellow3", "Terminal colour 3 (yellow)"),
    builtin_theme_colour("ansi_blue", "blue2", "Terminal colour 4 (blue)"),
    builtin_theme_colour("ansi_magenta", "magenta3", "Terminal colour 5 (magenta)"),
    builtin_theme_colour("ansi_cyan", "cyan3", "Terminal colour 6 (cyan)"),
    builtin_theme_colour("ansi_white", "gray90", "Terminal colour 7 (white)"),
    builtin_theme_colour("ansi_bright_black", "gray50", "Terminal colour 8 (bright black)"),
    builtin_theme_colour("ansi_bright_red", "red", "Terminal colour 9 (bright red)"),
    builtin_theme_colour("ansi_bright_green", "green", "Terminal colour 10 (bright green)"),
    builtin_theme_colour(
        "ansi_bright_yellow", "yellow",
        "Terminal colour 11 (bright yellow)"
    ),
    builtin_theme_colour("ansi_bright_blue", "blue", "Terminal colour 12 (bright blue)"),
    builtin_theme_colour(
        "ansi_bright_magenta", "magenta",
        "Terminal colour 13 (bright magenta)"
    ),
    builtin_theme_colour("ansi_bright_cyan", "cyan", "Terminal colour 14 (bright cyan)"),
    builtin_theme_colour("ansi_bright_white", "white", "Terminal colour 15 (bright white)")
]

# PORT: colour.c makeClassThemeColour
@pce function makeClassThemeColour(class::Class)::status
    declareClass(class, themeColour_decls)

    S_colour.ThemeColours = globalObject(NAME_themeColours, GD.ClassChain)
    defaults = globalObject(NAME_themeColourDefaults, GD.ClassHashTable)

    for bc in builtin_theme_colours
        name = CtoName(bc.name)
        value = CtoName(bc.value)

        appendHashTable(defaults, name, value)
        newObject(GD.ClassThemeColour, name, value, CtoString(bc.summary))
    end

    return SUCCEED
end
