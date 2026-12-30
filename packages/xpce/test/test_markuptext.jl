# ORIGINAL: gra/markuptext.c, text with Pango markup. The layout (sdldraw.c) is a stand-in here. Expected values are worked out from
# the C, whose lines are named.
include("bare_records.jl")

const PARSES = Ref(true)
const PLAIN, REASON, EMPTY = bare(X.StringObj, Other_),
bare(X.StringObj, Other_),
bare(X.StringObj, Other_)
define_function(:ws_parse_markup, function (markup, plain, error_)
    plain === nothing || !PARSES[] || (plain[] = PLAIN)
    error_ === nothing || PARSES[] || (error_[] = REASON)
    return PARSES[]
end)
define_function(:r_markup_extents, (m, w, h) -> (w[]=12.5; h[]=7.0; true))
define_function(:CtoString, s -> EMPTY)
const FONT = bare(X.FontObj, Other_)
define_function(:getClassVariableValueObject, (o, n) -> FONT)
define_function(:initialiseDeviceGraphical, (g, x, y, w, h) -> (x[]=5; y[]=6; true))
replace_function(:r_markup, nothing)
replace_function(:RedrawAreaGraphical)
replace_function(:initialiseGraphical)
replace_function(:geometryGraphical)
replace_function(:requestComputeGraphical)
replace_function(:changedAreaGraphical)
replace_function(:changedEntireImageGraphical)
replace_function(:errorPce, false)

const TEXT = bare(X.CharArray, Other_)
function markup(; width=X.DEFAULT, font=X.DEFAULT)
    t = bare(
        X.MarkupText, Other_; area=area(0, 0, 1, 1), device=X.NIL, request_compute=X.NIL
    )
    X.initialiseMarkupText(t, TEXT, width, font)
    calls()
    return t
end

@testset "initialise and set (markuptext.c:68-91, 130-190)" begin
    t = markup()
    @test t.markup == TEXT && t.font == FONT && X.isNil(t.width) &&
        t.alignment == X.NAME_left
    @test t.justify == X.OFF && t.ellipsize == X.NAME_none && t.line_spacing == X.ZERO
    other = bare(X.FontObj, Other_)
    @test markup(; width=int(50), font=other).font == other &&
        markup(; width=int(50)).width == int(50)
    for (f, slot, value) in (
        (X.fontMarkupText, :font, other), (X.widthMarkupText, :width, int(80)),
        (X.alignmentMarkupText, :alignment, X.NAME_center),
        (X.justifyMarkupText, :justify, X.ON),
        (X.ellipsizeMarkupText, :ellipsize, X.NAME_end),
        (X.lineSpacingMarkupText, :line_spacing, int(2))
    )
        @test f(t, value) && X.EQ(getproperty(t, slot), value)
        @test calls() == [(:requestComputeGraphical, t, X.DEFAULT)]
        @test f(t, value) && isempty(calls())              # the same value: nothing to compute
    end
    X.geometryMarkupText(t, int(3), int(4), int(80), int(9))
    @test calls() == [(:geometryGraphical, t, int(3), int(4), X.DEFAULT, X.DEFAULT)]
    X.geometryMarkupText(t, int(3), int(4), int(81), int(9))
    @test t.width == int(81) &&
        first.(calls()) == [:requestComputeGraphical, :geometryGraphical]
    X.geometryMarkupText(t, int(3), int(4), X.DEFAULT, int(9))
    @test t.width == int(81) && first.(calls()) == [:geometryGraphical]
end

@testset "parsing (markuptext.c:130-140, 193-202)" begin
    t = markup()
    @test X.getTextMarkupText(t) == PLAIN
    PARSES[] = false
    @test !X.markupMarkupText(t, bare(X.CharArray, Other_)) && t.markup == TEXT
    @test calls() == [(:errorPce, t, X.NAME_syntaxError, REASON)]
    @test X.getTextMarkupText(t) === nothing
    PARSES[] = true
end

@testset "computing and drawing (markuptext.c:52-65, 94-127)" begin
    t = markup()
    @test X.computeMarkupText(t) && numbers(t.area) == (0, 0, 1, 1)            # not asked for
    t.request_compute = X.ON
    @test X.computeMarkupText(t)
    @test X.valNum(t.area.w) == 12.5 && X.valNum(t.area.h) == 7.0 &&
        X.isNil(t.request_compute)
    @test first.(calls()) == [:changedEntireImageGraphical, :changedAreaGraphical]
    m = X.markup_spec_text(t)
    @test m.width == 0.0 && !m.justify && !m.inactive && m.accelerator == 0 &&
        m.line_spacing == 0.0
    t.width, t.justify, t.line_spacing = int(30), X.ON, X.toNum(1.5)
    m = X.markup_spec_text(t)
    @test m.width == 30.0 && m.justify && m.line_spacing == 1.5 && m.markup == TEXT &&
        m.font == FONT
    X.RedrawAreaMarkupText(t, t.area)
    seen = calls()
    @test first.(seen) == [:r_markup, :RedrawAreaGraphical] && seen[1][3:4] == (5.0, 6.0)
    @test length(X.var_markup_text) == 7 && length(X.send_markup_text) == 3
end
