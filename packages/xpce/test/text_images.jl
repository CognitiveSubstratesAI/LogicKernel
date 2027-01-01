# ORIGINAL: text images on a text of the test, for the tests of txt/textimage.jl: test_textimage.jl and test_field_calls.jl. `X` is XPCE.
# The text is made of graphicals of a known size, tabs and newlines: those need no display. A character's width does (c_width()).
include(joinpath(@__DIR__, "ws_stand_ins.jl"))
# sdlfont.c opens the font here; the test's font has its ascent and descent already
@eval X ws_create_font(f::FontObj) = true
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(Int(i))
val(x) = x === nothing ? nothing : X.valInt(x)
"An object of this class whose ->initialise did not run: a text_image wants a source with C functions, a font a display."
function raw(T, class::Symbol)
    X.realiseClass(getproperty(X.GD, class))
    o = T(X.allocObject(getproperty(X.GD, class), false))
    X.protectObject(o)
    return o
end

const FONT = raw(X.FontObj, :ClassFont)
X.@assign FONT ascent int(8)
X.@assign FONT descent int(2)
"A character of the text: 10 pixels wide and high."
function cell()
    g = X.Graphical(new(:ClassGraphical, X.ZERO, X.ZERO, int(10), int(10)))
    X.protectObject(g)
    return g
end
"`g` is a graphical, any other character is itself."
source(s) = Any[c == 'g' ? cell() : Int(c) for c in s]

"A text_image of w by h on this text, set up as initialiseTextImage() and reinitTextImage() do."
function image(src::Vector{Any}, w, h; wrap=X.NAME_character, tabs=64)
    pos = Ref(0)
    ti = raw(X.TextImage, :ClassTextImage)
    X.initialiseGraphical(ti, X.ZERO, X.ZERO, int(w), int(h))
    X.@assign ti text X.NIL
    X.@assign ti start X.ZERO
    X.@assign ti var"end" X.ZERO
    X.@assign ti wrap wrap
    X.@assign ti tab_distance int(tabs)
    X.@assign ti request_compute X.ON
    ti.w, ti.h = w, h
    ti.change_start, ti.change_end, ti.inserted = 0, X.INFINITE, 0
    ti.map = X.text_screen(0, 0, 0, X.text_line[])
    ti.seek = X.SeekFunction((_, i) -> (pos[]=i; nothing))
    ti.fetch = X.FetchFunction(
        function (_, tc)
            i = pos[]
            tc.index = i
            tc.value = i < length(src) ? src[i + 1] : X.EOB
            tc.type = tc.value isa Int ? X.CHAR_ASCII : X.CHAR_GRAPHICAL
            tc.font = FONT
            tc.colour = X.Colour(X.DEFAULT)
            tc.background = X.DEFAULT
            tc.underline = X.OFF
            tc.attributes = 0x00
            return pos[] += 1
        end
    )
    ti.scan = X.ScanFunction(
        function (_, from, dir, how, category, eof)
            hit(i) =
                if category == X.EL
                    src[i + 1] == Int('\n')
                else
                    src[i + 1] == Int(' ') || src[i + 1] == Int('\t')
                end
            i = from
            while 0 <= i < length(src) && hit(i) == (how == X.TEXT_SKIP_OVER)
                i += dir
            end
            eof[] = Int(!(0 <= i < length(src)))
            return clamp(i, 0, length(src))
        end
    )
    return ti
end
