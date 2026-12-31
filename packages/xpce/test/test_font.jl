# ORIGINAL: test of packages/xpce/src/gra/font.jl. The expected values are read from font.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

name(args...) = X.strName(X.fontName(args...))
points(x) = X.toNum(x)

@testset "font.c fontName" begin
    sans, normal, bold = X.NAME_sans, X.NAME_normal, X.NAME_bold
    @test name(sans, normal, int(12), normal) == "sans_normal_12"
    @test name(sans, normal, int(12), int(400)) == "sans_normal_12"
    @test name(sans, normal, points(12.5), normal) == "sans_normal_12_50"
    @test name(sans, bold, int(12), bold) == "sans_bold_12"
    @test name(sans, bold, int(12), int(700)) == "sans_bold_12"
    @test name(sans, normal, int(12), int(700)) == "sans_700_normal_12"
    @test name(sans, X.NAME_italic, int(12), bold) == "sans_bold_italic_12"
    @test name(X.CtoName("Noto Sans"), normal, int(9), normal) == "noto_sans_normal_9"
end

@testset "font.c fonts and aliases" begin
    f = X.FontObj(new(:ClassFont, X.NAME_sans, X.NAME_bold, int(31)))
    @test f.weight == X.NAME_bold && X.isDefault(f.ascent) && X.isDefault(f.fixed_width)
    @test X.getLookupFont(X.GD.ClassFont, X.NAME_sans, X.NAME_bold, int(31), X.DEFAULT) == f
    @test X.getConvertFont(X.GD.ClassFont, X.CtoName("@ \tsans_bold_31")) == f
    @test X.getConvertFont(X.GD.ClassFont, X.CtoName("no_such_alias")) === nothing
    @test X.getRescaleFont(f, points(2.0)).points == int(62)
    @test X.getPointsFont(f) == int(31)

    @test X.aliasName(X.NAME_fixed) == X.NAME_tt && X.aliasName(X.NAME_bold) == X.NAME_bold
    tt = X.getConvertFont(X.GD.ClassFont, X.NAME_tt)
    @test tt !== nothing && X.getConvertFont(X.GD.ClassFont, X.NAME_fixed) == tt
    @test X.instanceOfObject(tt, X.GD.ClassThemeFont)
    @test X.strName(X.aliasSummary(X.CtoName("boldtt"))) == "Bold text in terminals"
    @test X.isDefault(X.aliasSummary(X.CtoName("no_such_alias")))
    @test length(X.alias_summaries) == 13

    # an old family name uses the family of its new name
    @test X.pangoFamilyFont(X.NAME_helvetica) == X.pangoFamilyFont(X.NAME_sans)
    @test X.pangoFamilyFont(X.NAME_screen) == X.pangoFamilyFont(X.NAME_mono)
    @test X.pangoFamilyFont(X.CtoName("test_family")) == X.CtoName("test_family")
end

@testset "font.c theme fonts" begin
    f = X.FontObj(new(:ClassFont, X.NAME_sans, X.NAME_normal, int(32)))
    g = X.FontObj(new(:ClassFont, X.NAME_mono, X.NAME_italic, int(33)))
    n = X.CtoName("test_theme_font")
    t = X.ThemeFont(new(:ClassThemeFont, n, f))
    @test t.derived_from == f && t.points == int(32) && X.isNil(t.summary)
    @test X.getConvertFont(X.GD.ClassFont, n) == t
    u = X.ThemeFont(new(:ClassThemeFont, X.CtoName("test_theme_font2"), t))
    @test u.derived_from == f                       # not the theme font itself
    @test X.derivedFromThemeFont(t, g) && t.family == X.NAME_mono && u.family == X.NAME_sans
    @test X.getLookupThemeFont(X.GD.ClassThemeFont, n, f, X.DEFAULT) == t
    @test t.points == int(32)
    @test X.unlinkThemeFont(u)
    @test X.getConvertFont(X.GD.ClassFont, X.CtoName("test_theme_font2")) === nothing
end
