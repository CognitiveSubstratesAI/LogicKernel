# ORIGINAL: test of packages/xpce/src/txt/textmargin.jl. The expected values are worked out from textmargin.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
include(joinpath(@__DIR__, "ws_stand_ins.jl"))
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(Int(i))
held(o) = (X.protectObject(o); o)
"A record of struct `T` with just these slots: an editor and an image want a display."
function bare(T; slots...)
    o = T(X.instance(X.OBJ_MAGIC | X.F_PROTECTED, UInt(0), UInt(0), X.slotcount(T)))
    for (s, v) in slots
        setproperty!(o, s, v)
    end
    return o
end
size_(w, h) = X.Size(held(new(:ClassSize, int(w), int(h))))
"A displayed line; the image of the margin has two of 12 pixels."
function line(start, stop, y)
    l = X.text_line()
    l.start, l.var"end", l.y, l.h = start, stop, y, 12
    return l
end

"A margin, 40 wide, of an editor with icons of 16x16 at the characters 0, 3 and 12, and a fragment without an icon at 5."
function margin(icon_size)
    tb = X.TextBuffer(held(new(:ClassTextBuffer, X.CtoName("0123456789abcdefghij"))))
    style(icon) = bare(X.Style; icon=icon)
    styles = X.Sheet(held(new(:ClassSheet)))
    X.valueSheet(styles, X.NAME_bold, style(bare(X.Image; size=size_(16, 16))))
    X.valueSheet(styles, X.NAME_italic, style(X.Image(X.NIL)))
    for (at, name) in (
        (0, X.NAME_bold),
        (3, X.NAME_bold),
        (5, X.NAME_italic),
        (7, X.NAME_word),
        (12, X.NAME_bold)
    )
        new(:ClassFragment, tb, int(at), int(1), name)          # there is no style `word`
    end
    map = X.text_screen(0, 2, 2, [line(0, 10, 2), line(10, 20, 14)])
    e = bare(X.Editor; text_buffer=tb, text_image=bare(X.TextImage; map=map), styles=styles)
    return bare(X.TextMargin;
        editor=e, area=X.Area(held(new(:ClassArea, X.ZERO, X.ZERO, int(40), int(100)))),
        gap=size_(5, 2), icon_size=icon_size)
end
"Where scan_fragment_icons() places the icons: (x, y, start of the fragment)."
function places(m)
    r = NTuple{3, Int}[]
    X.scan_fragment_icons(
        m, (_, x, y, f, _) -> (push!(r, (x, y, f.start)); false), X.NAME_forSome, X.NIL
    )
    return r
end

@testset "textmargin.c icon_size()" begin
    w, h = Ref(0), Ref(0)
    size_of(m, iw, ih) =
        (X.icon_size_textmargin(m, bare(X.Image; size=size_(iw, ih)), w, h); (w[], h[]))
    m = margin(X.Size(X.NIL))
    @test size_of(m, 20, 30) == (20, 30)
    m = margin(size_(16, 16))
    @test size_of(m, 32, 16) == (16, 8) && size_of(m, 10, 48) == (3, 16)      # the smaller factor counts for both
    @test size_of(m, 8, 12) == (8, 12)                                       # never enlarged
end

@testset "textmargin.c scan_fragment_icons()" begin
    m = margin(X.Size(X.NIL))
    # two icons of 16 do not fit in 40 - 3: each opens a line below the one before it
    @test places(m) == [(3, 0, 0), (3, 18, 3), (3, 36, 12)]
    small = margin(size_(8, 8))
    @test places(small) == [(3, 4, 0), (16, 4, 3), (3, 16, 12)]              # centred in the text line

    @test X.isNil(X.fragment_style(m, m.editor.text_buffer.last_fragment)) == false
    seen = Int[]
    stop_at(at) = (_, _, _, f, _) -> (push!(seen, f.start); f.start != at)
    @test X.scan_fragment_icons(m, stop_at(3), X.NAME_forAll, X.NIL) === nothing &&
        seen == [0, 3]
    @test X.scan_fragment_icons(m, stop_at(99), X.NAME_forAll, X.NIL) !== nothing &&
        seen == [0, 3, 0, 3, 12]

    # a negative gap: the icon-line starts where the wrapped icon was placed, not below the one above it, so the
    # line at -6 opens a new icon-line (textmargin.c scan_fragment_icons())
    up = margin(X.Size(X.NIL))
    up.gap = size_(5, -20)
    up.editor.text_image.map.lines[2].y = -6
    @test places(up) == [(3, 0, 0), (3, -4, 3), (3, -8, 12)]

    # the lines before map.skip are not displayed
    m.editor.text_image.map.skip = 1
    m.editor.text_image.map.length = 1
    @test places(m) == [(3, 12, 12)]
end

@testset "textmargin.c find_fragment()" begin
    m = margin(X.Size(X.NIL))
    function find(x, y)
        pos = X.positionPCE(x, y, X.iarea())
        f = X.scan_fragment_icons(m, X.find_fragment, X.NAME_find, pos)
        f === nothing && return nothing
        a = pos.icon_area
        return (X.Fragment(f).start, a.x, a.y, a.w, a.h)
    end
    @test find(5, 20) == (3, 3, 18, 16, 16) && find(3, 0) == (0, 3, 0, 16, 16)
    @test find(19, 52) == (12, 3, 36, 16, 16)                                # both edges belong to the icon
    @test find(20, 20) === nothing && find(5, 17) === nothing
end
