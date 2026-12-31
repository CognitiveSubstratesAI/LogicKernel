# ORIGINAL: test of packages/xpce/src/gra/text.jl. The expected values are read from text.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(i)

text(s) = X.TextObj(new(:ClassText, X.CtoString(s)))
content(t) = X.strName(t.string)
data(s) = X.StringObj(X.CtoString(s)).data
caret(t) = X.valInt(t.caret)

@testset "text.c text functions" begin
    s = data("one two\nthree, four")
    @test X.start_of_line_text(s, 5) == 0 && X.start_of_line_text(s, 10) == 8
    @test X.start_of_line_text(s, 7) == 0           # on the newline itself
    @test X.start_of_line_text(s, 19) == 8          # at the end
    @test X.end_of_line_text(s, 2) == 7 && X.end_of_line_text(s, 9) == 19
    @test X.forward_word(s, 0, 1) == 3 && X.forward_word(s, 3, 1) == 7
    @test X.forward_word(s, 0, 3) == 13 && X.forward_word(s, 0, 9) == 19
    @test X.backward_word(s, 19, 1) == 15 && X.backward_word(s, 15, 1) == 8
    @test X.backward_word(s, 19, 9) == 0
    @test X.isalnum_text('7' % UInt32) && !X.isalnum_text('_' % UInt32)
    # DIVERGES (pinned here): above 0xff the answer is iswalnum's, whatever the locale makes of it
    wide(c) = (@ccall iswalnum(c::Cuint)::Cint) != 0
    @test all(c -> X.isalnum_text(c) == wide(c), (0x3b1, 0x2192, 0x4e00))

    # a width of 0 breaks at every layout; of more than one blank the last is the newline
    font = X.FontObj(new(:ClassFont, X.NAME_sans, X.NAME_normal, int(12)))
    out = X.StringObj(X.CtoString("." ^ 8))
    out.data.s_textA = zeros(UInt8, 9)
    X.str_format(out.data, data("a bc  d"), 0, font)
    @test X.strName(out) == "a\nbc \nd"
    X.str_format(out.data, data("a bc  d"), 100000, font)
    @test X.strName(out) == "a bc  d"

    one = X.StringObj(X.CtoString("....."))
    X.str_one_line(one.data, data("a\nb\tc"))
    @test codeunits(X.strName(one)) == [0x61, 0xb6, 0x62, 0xbb, 0x63]
end

@testset "text.c selection and caret" begin
    @test X.GetSel(X.MakeSel(int(2), int(5))) == (2, 5)
    @test X.Before_text(int(5), int(2)) == (int(2), int(5))
    @test X.Before_i_text(1, 2) == (1, 2) && X.Before_i_text(2, 1) == (1, 2)

    t = text("hello world")
    @test caret(t) == 11 && t.wrap == X.NAME_extend && t.margin == int(100)
    @test X.isNil(t.selection) && t.show_caret == X.OFF && X.isNil(t.background)
    @test X.selectionText(t, int(5), int(2)) && t.selection == int((5 << 16) | 2)
    @test X.strName(X.getSelectedTextText(t)) == "llo"
    p = X.getSelectionText(t)
    @test p.x == int(2) && p.y == int(5)
    @test X.selectionText(t, X.DEFAULT, int(7)) && X.GetSel(t.selection) == (2, 7)
    @test X.selectionText(t, int(3), int(3)) && X.isNil(t.selection)
    @test X.getSelectedTextText(t) === nothing

    @test X.caretText(t, int(-3)) && caret(t) == 0
    @test X.caretText(t, int(50)) && caret(t) == 11
    @test X.backwardWordText(t, X.DEFAULT) && caret(t) == 6
    @test X.backwardCharText(t, int(2)) && caret(t) == 4
    @test X.forwardCharText(t, X.DEFAULT) && caret(t) == 5
    @test X.forwardWordText(t, X.DEFAULT) && caret(t) == 11
    @test X.beginningOfLineText(t, X.DEFAULT) && caret(t) == 0
    @test X.endOfLineText(t, X.DEFAULT) && caret(t) == 11
    @test X.selectAllText(t) && X.GetSel(t.selection) == (0, 11)
    X.deselectText(t)
    @test X.isNil(t.selection)
    @test X.getTransparentText(t) == X.ON
end

@testset "text.c style" begin
    t = text("x")
    @test X.text_style(t) === nothing && X.text_attributes(t) == 0
    @test X.text_strikethrough(t) == X.OFF && X.text_underline(t) == X.OFF
    s = X.Style(new(:ClassStyle))
    X.@assign t style s
    s.attributes = X.TXT_HIDDEN
    X.@assign s underline X.ON
    @test X.text_style(t) == s && X.text_attributes(t) == X.TXT_HIDDEN
    @test X.text_underline(t) == X.ON
    f = X.FontObj(new(:ClassFont, X.NAME_sans, X.NAME_normal, int(12)))
    X.@assign s font f
    @test X.text_font(t) == f
    s.attributes = X.TXT_BOLDEN | X.TXT_ITALIC
    v = X.text_font(t)
    @test v.style == X.NAME_italic && v.weight == X.NAME_bold && v.points == int(12)
end

@testset "text.c editing" begin
    t = text("hello world")
    @test X.insertText(t, int(5), X.CtoCharArray(",")) && content(t) == "hello, world"
    @test caret(t) == 6
    @test X.backwardDeleteCharText(t, X.DEFAULT) && content(t) == "hello world"
    @test caret(t) == 5
    @test X.deleteCharText(t, int(2)) && content(t) == "helloorld"
    @test X.insertSelfText(t, int(2), int(Int('!'))) && content(t) == "hello!!orld"
    @test caret(t) == 7
    @test X.killLineText(t, X.DEFAULT) && content(t) == "hello!!"
    @test X.caretText(t, int(2)) && X.gosmacsTransposeText(t) && content(t) == "ehllo!!"
    @test X.transposeCharsText(t) && content(t) == "elhlo!!"
    @test X.killWordText(t, X.DEFAULT) && content(t) == "el!!" && caret(t) == 2
    @test X.backwardKillWordText(t, X.DEFAULT) && content(t) == "!!" && caret(t) == 0
    @test X.openLineText(t, int(2)) && content(t) == "\n\n!!" && caret(t) == 0
    @test X.selectionText(t, int(1), int(3)) && X.deleteSelectionText(t)
    @test content(t) == "\n!"
    @test X.clearText(t) && content(t) == "" && caret(t) == 0
    @test X.stringText(t, X.CtoCharArray("new")) && content(t) == "new" && caret(t) == 3

    @test X.marginText(t, int(50), X.DEFAULT) && t.wrap == X.NAME_wrap && X.Wrapped(t)
    @test X.marginText(t, X.NIL, X.DEFAULT) && t.wrap == X.NAME_extend
    @test t.margin == int(100)
    @test X.formatCenterText(t) && t.format == X.NAME_center
    @test X.convertOldSlotText(t, X.NAME_transparent, X.OFF) && X.isDefault(t.background)
end
