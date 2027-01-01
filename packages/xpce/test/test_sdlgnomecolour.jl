# ORIGINAL: test of packages/xpce/src/sdl/sdlgnomecolour.jl. The expected values are worked out from sdlgnomecolour.c: a level is
# (unsigned)(c*255.0+0.5) (:100-109). The portal is not asked: the GVariant calls are fakes over a Julia dictionary.
include("booted_sdl.jl")
fakeable(
    :read_portal,
    :g_variant_lookup_value,
    :g_variant_get_uint32,
    :g_variant_unref,
    :g_variant_get_ddd
)

colours(s) = (
    d=Dict{String, Any}();
    X.palette_colours((n, r, g, b, a, c) -> (c[n] = (r, g, b, a)), d, s);
    d
)

@testset "palette_colours (sdlgnomecolour.c:73-153)" begin
    light = colours(X.gnome_settings())
    @test length(light) == 16
    @test light["sys_window_background"] == (255, 255, 255, 255)
    @test light["sys_window_foreground"] == (51, 51, 56, 255)          # the ink is 0.8 opaque
    @test light["sys_dialog_background"] == (235, 235, 237, 255)
    @test light["sys_dialog_foreground"] == light["sys_button_foreground"] ==
        (47, 47, 52, 255)
    @test light["sys_button_background"] == (216, 216, 219, 255)       # 0.1*0.8
    @test light["sys_button_pressed"] == (179, 179, 182, 255)          # 0.3*0.8
    @test light["sys_selection_background"] == light["sys_link"] == light["sys_accent"] ==
        (53, 132, 228, 255)
    @test light["sys_selection_foreground"] == (255, 255, 255, 255)
    @test light["sys_tooltip_background"] == (47, 47, 52, 255)
    @test light["sys_tooltip_foreground"] == (255, 255, 255, 255)
    @test light["sys_inactive"] == (141, 141, 145, 255)                # 0.5*0.8
    @test light["sys_separator"] == (207, 207, 209, 255)               # 0.15*0.8
    @test light["sys_shadow"] == (179, 179, 182, 255)

    dark = colours(X.gnome_settings(true, false, false, X.gnome_rgb(0, 0, 0)))
    @test dark["sys_window_background"] == (29, 29, 32, 255)
    @test dark["sys_window_foreground"] == (255, 255, 255, 255)
    @test dark["sys_dialog_background"] == (46, 46, 50, 255)
    @test dark["sys_separator"][1] == 77 && dark["sys_shadow"][1] == 109

    contrast = colours(X.gnome_settings(false, true, false, X.gnome_rgb(0, 0, 0)))
    @test contrast["sys_window_foreground"] == (0, 0, 6, 255)
    dark = colours(X.gnome_settings(true, true, false, X.gnome_rgb(0, 0, 0)))
    @test dark["sys_shadow"][1] == 192                                 # 46 + 209*0.7 + 0.5
end

@testset "the text on an accent colour (sdlgnomecolour.c:115-120)" begin
    yellow = colours(X.gnome_settings(false, false, true, X.gnome_rgb(1, 1, 0)))
    @test yellow["sys_accent"] == (255, 255, 0, 255) &&
        yellow["sys_selection_foreground"] == (0, 0, 0, 255)
    @test X.accent_foreground(X.gnome_rgb(0.6, 0.6, 0.59)) === X.adw_white
    @test X.accent_foreground(X.gnome_rgb(0.61, 0.61, 0.61)) === X.adw_black
end

@testset "read_appearance (sdlgnomecolour.c:161-203)" begin
    values = Dict{String, Any}()
    asked, freed = [], Ref(0)
    fake(
        :g_variant_lookup_value,
        (dict, key, type) -> begin
            push!(asked, (key, type))
            haskey(values, key) || return Ptr{X.GVariant}(C_NULL)
            return Ptr{X.GVariant}(
                findfirst(==(key), ["color-scheme", "contrast", "accent-color"])
            )
        end
    )
    fake(
        :g_variant_get_uint32,
        v -> UInt32(values[Int(v) == 1 ? "color-scheme" : "contrast"])
    )
    fake(
        :g_variant_get_ddd,
        (v, r, g, b) -> ((r[], g[], b[])=values["accent-color"]; nothing)
    )
    fake(:g_variant_unref, v -> (freed[] += 1; nothing))
    app = Ptr{X.GVariant}(16)

    s = X.gnome_settings()
    X.read_appearance(app, s)
    @test !s.dark && !s.high_contrast && !s.have_accent && freed[] == 0
    @test asked == [("color-scheme", "u"), ("contrast", "u"), ("accent-color", "(ddd)")]

    merge!(
        values,
        Dict("color-scheme" => 1, "contrast" => 1, "accent-color" => (0.0, 0.5, 1.0))
    )
    X.read_appearance(app, s)
    @test s.dark && s.high_contrast && s.have_accent && freed[] == 3
    @test s.accent === X.gnome_rgb(0.0, 0.5, 1.0)

    merge!(values, Dict("color-scheme" => 2, "contrast" => 0))         # 2: light
    X.read_appearance(app, s)
    @test !s.dark && !s.high_contrast
    for outside in ((-1.0, 0.5, 0.5), (0.5, 1.1, 0.5), (0.5, 0.5, -0.1))
        values["accent-color"] = outside                               # no accent colour
        s = X.gnome_settings()
        X.read_appearance(app, s)
        @test !s.have_accent
    end
end

@testset "gnome_system_colours (sdlgnomecolour.c:257-263)" begin
    d = Dict{String, Any}()
    fake(:read_portal, s -> (s.dark=true; nothing))
    X.gnome_system_colours((n, r, g, b, a, c) -> (c[n] = (r, g, b, a)), d)
    @test length(d) == 16 && d["sys_window_background"] == (29, 29, 32, 255)
end
