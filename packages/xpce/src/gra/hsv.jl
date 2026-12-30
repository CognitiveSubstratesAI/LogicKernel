# UPSTREAM: swipl-devel packages/xpce/src/gra/hsv.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2001-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# Convert between HSV (Hue-Saturation-Value) and RGB (Red-Green-Blue) colour models. XPCE uses the RGB model internally, but
# provides methods to class colour to deal with the HSV model as it is much more comfortable in computing human aspects of
# colour perception such as distance, shading, etc.
#
#     RGB   Set of intensities in range 0.0-1.0
#     HSV   Also ranged 0.0-1.0
#
# C computes in `float`: the arguments are narrowed to Float32 first, so every rounding is C's.

# PORT: hsv.c RGBToHSV
@pce function RGBToHSV(
    r::Float64, g::Float64, b::Float64,
    H::Ref{Float64}, S::Ref{Float64}, V::Ref{Float64}
)::Nothing
    r, g, b = Float32(r), Float32(g), Float32(b)

    cmax = r
    cmin = r
    if g > cmax
        cmax = g
    elseif g < cmin
        cmin = g
    end
    if b > cmax
        cmax = b
    elseif b < cmin
        cmin = b
    end
    v = cmax

    if v > 0.0
        s = (cmax - cmin) / cmax
    else
        s = 0.0f0
    end

    if s > 0
        if r == cmax
            h = (g - b) / (cmax - cmin) / 6.0f0
        elseif g == cmax
            h = (2.0f0 + (b - r) / (cmax - cmin)) / 6.0f0
        else
            h = (4.0f0 + (r - g) / (cmax - cmin)) / 6.0f0
        end
        if h < 0.0
            h = h + 1.0f0
        end
    else
        h = 0.0f0
    end

    H[] = h
    S[] = s
    V[] = v
end

# PORT: hsv.c HSVToRGB
@pce function HSVToRGB(
    hue::Float64, sat::Float64, V::Float64,
    R::Ref{Float64}, G::Ref{Float64}, B::Ref{Float64}
)::Nothing
    hue, sat, V = Float32(hue), Float32(sat), Float32(V)
    h6 = (hue < 0.0f0 || hue >= 1.0f0 ? 0.0f0 : hue) * 6.0f0
    sextant = unsafe_trunc(Int, h6)
    f = h6 - Float32(sextant)
    p = V * (1.0f0 - sat)
    q = V * (1.0f0 - sat * f)
    t = V * (1.0f0 - sat * (1.0f0 - f))

    if sextant == 0         # red/green
        R[], G[], B[] = V, t, p
    elseif sextant == 1     # green/red
        R[], G[], B[] = q, V, p
    elseif sextant == 2     # green/blue
        R[], G[], B[] = p, V, t
    elseif sextant == 3     # blue/green
        R[], G[], B[] = p, q, V
    elseif sextant == 4     # blue/red
        R[], G[], B[] = t, p, V
    else                    # red/blue
        R[], G[], B[] = V, p, q
    end
end
