# ORIGINAL: test of packages/xpce/src/gra/colour.jl. The expected values are read from colour.c (no xpce runs here);
# the numbers of the colour distance are the output of upstream's functions compiled alone.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

hex(s) = (v=fill(-1, 4); (X.parse_hex_colour(s, v), v))
rgb(r, g, b, a=X.DEFAULT) = X.Colour(
    new(:ClassColour, X.DEFAULT, int(r), int(g), int(b), a)
)
str(n) = X.strName(n)

@testset "colour.c hexadecimal names" begin
    @test hex("#1f8") == (true, [17, 255, 136, 255])
    @test hex("#1f84") == (true, [17, 255, 136, 68])
    @test hex("#10fFa0") == (true, [16, 255, 160, 255])
    @test hex("#10fFa080") == (true, [16, 255, 160, 128])
    @test !hex("#12")[1] && !hex("#12345")[1] && !hex("red")[1] && !hex("#")[1]
    @test !hex("")[1]
    @test hex("#xyz") == (false, [-1, -1, -1, 255])
    @test X.take_hex("#0A9f", 1, 2) == 10 && X.take_hex("#0A9f", 3, 2) == 159
    @test X.take_hex("#0g", 1, 2) == -1
    @test str(X.defcolourname(int(1), int(2), int(171), X.DEFAULT)) == "#0102ab"
    @test str(X.defcolourname(int(1), int(2), int(3), int(255))) == "#010203"
    @test str(X.defcolourname(int(1), int(2), int(3), int(128))) == "#01020380"
    @test X.defcolourname(int(1), X.DEFAULT, int(3), X.DEFAULT) === nothing
end

@testset "colour.c distance" begin
    L, a, b = Ref(0.0), Ref(0.0), Ref(0.0)
    X.rgb_to_lab(200, 30, 5, L, a, b)
    @test L[] ≈ 43.09736040242602 rtol = 1e-12
    @test a[] ≈ 62.67307267529015 rtol = 1e-12
    @test b[] ≈ 54.863334947270005 rtol = 1e-12
    de = X.cie_de2000
    @test de(53.0, 0.65, 0.15, 33.0, -0.45, -0.1) ≈ 18.448372828152586 rtol = 1e-12
    # the published CIEDE2000 pair 1
    d = de(50.0, 2.6772, -79.7751, 50.0, 0.0, -82.7485)
    @test d ≈ 2.0424596801565738 rtol = 1e-12
    @test de(100.0, -0.6, 0.3, 61.0, -0.25, -0.75) ≈ 26.872226614208273 rtol = 1e-12
    @test X.deltaE_rgb(255, 0, 0, 0, 0, 255) ≈ 52.881368031273681 rtol = 1e-12
    @test X.deltaE_rgb(255, 255, 255, 0, 0, 0) ≈ 100.00000386666865 rtol = 1e-12
    @test X.deltaE_rgb(10, 20, 30, 10, 20, 30) == 0.0
end

@testset "colour.c objects" begin
    c = rgb(100, 150, 200)
    @test c.kind == X.NAME_rgb && str(c.name) == "#6496c8"
    @test c.rgba == int(0xff6496c8)
    @test X.getRedColour(c) == int(100) && X.getGreenColour(c) == int(150)
    @test X.getBlueColour(c) == int(200) && X.getAlphaColour(c) == int(255)
    # test_colour.pl of 11.0.4 (d9d53bf79)
    @test str(X.getHexColour(c)) == "#6496c8"
    @test str(X.getHexColour(rgb(10, 27, 44))) == "#0a1b2c"
    @test str(X.getHexColour(rgb(255, 0, 128, int(64)))) == "#ff008040"
    @test X.getIntensityColour(c) == int(div(100 * 20 + 150 * 32 + 200 * 18, 70))
    @test rgb(100, 150, 200, int(7)).rgba == int(0x076496c8)
    @test X.getStorageReferenceColour(c) == c.name

    # hue 36, saturation 50, value 80
    h = X.Colour(
        new(:ClassColour, X.DEFAULT, int(36), int(50), int(80), X.DEFAULT, X.NAME_hsv)
    )
    @test h.rgba == int(0xffcca366)                 # 204 163 102
    @test X.valNum(X.getHueColour(h)) ≈ 36.0 atol = 0.2
    @test X.valNum(X.getSaturationColour(h)) == 50.0
    @test X.valNum(X.getValueColour(h)) ≈ 80.0 atol = 1e-5

    g = rgb(100, 100, 100)
    @test X.getHiliteColour(g, X.toNum(0.9)).rgba == int(0xffefefef)        # 100 + 139
    @test X.getReduceColour(rgb(200, 200, 200), X.toNum(0.6)).rgba == int(0xff787878)
    @test X.getFadeColour(g, X.toNum(0.5)).rgba == int(0x7f646464)
    @test X.getFadeColour(g, X.toNum(2.0)).rgba == int(0xff646464)
    # half of 9 is 4.5: lround() rounds away from zero, both ways
    mix(a, b) = X.getMixColour(rgb(a, 10, 10), rgb(b, 10, 10), X.DEFAULT).rgba
    @test mix(10, 19) == int(0xff0f0a0a) && mix(19, 10) == int(0xff0e0a0a)
    # the default of <-hilite is smaller for a dark colour (class variables 0.9 and 0.2)
    @test X.getHiliteColour(rgb(120, 120, 120), X.DEFAULT).rgba == int(0xff939393)
    @test X.getHiliteColour(rgb(130, 130, 130), X.DEFAULT).rgba == int(0xfff2f2f2)

    @test X.equalColour(c, c) && !X.equalColour(c, g) && !X.equalColour(c, int(3))
    @test X.getDistanceColour(c, c) == X.toNum(0.0)
    red = rgb(255, 0, 0)
    @test X.getDistanceColour(red, int(0x0000ff)) ==
        X.getDistanceColour(red, rgb(0, 0, 255))

    @test X.rgbaColour(c, int(0xff010101)) && c.rgba == int(0xff010101)
    @test X.getMemberHashTable(X.GD.RevColourTable, int(0xff010101)) == c
    @test X.getMemberHashTable(X.GD.RevColourTable, int(0xff6496c8)) === nothing
end

@testset "colour.c theme colours" begin
    @test length(X.builtin_theme_colours) == 51
    @test X.builtin_theme_colours[1].name == "ui_window_background"
    @test X.builtin_theme_colours[end].value == "white"

    a = X.ThemeColour(new(:ClassThemeColour, X.CtoName("test_a"), X.CtoName("#0a0b0c")))
    b = X.ThemeColour(new(:ClassThemeColour, X.CtoName("test_b"), X.CtoName("test_a")))
    @test a.kind == X.NAME_theme && X.isDefault(a.rgba) && X.isNil(a.summary)
    @test X.resolveThemeColour(b) && b.rgba == int(0xff0a0b0c)
    @test X.derivedFromThemeColour(a, X.CtoName("#010203"))
    @test X.isDefault(b.rgba)                       # all are resolved again
    @test X.resolveThemeColour(b) && b.rgba == int(0xff010203)
    from = X.CtoName("#040506")
    @test X.getLookupThemeColour(X.GD.ClassThemeColour, a.name, from, X.DEFAULT) == a
    @test a.derived_from == X.CtoName("#040506")
    X.derivedFromThemeColour(a, b.name)             # a cycle is grey50
    @test X.resolveThemeColour(b) && b.rgba == int(0xff7f7f7f)
end

# colour.c:141: a red without its green and blue; the error names the method behind initialiseColour()
@testset "a colour with one of its three parts is an error" begin
    X.catchErrorPce(X.GD.PCE, X.NAME_instantiationFault)
    @test !X.initialiseColour(
        rgb(1, 2, 3), X.DEFAULT, int(1), X.DEFAULT, X.DEFAULT, X.DEFAULT, X.DEFAULT
    )
    X.catchPopPce(X.GD.PCE)
end
