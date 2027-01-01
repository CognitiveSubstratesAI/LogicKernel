# ORIGINAL: what the tests of box/ and fmt/ share: booted_groups.jl, the text printing functions in a form that notes the text,
# values for the class variables whose defaults need a display, and boxes. Every font is 8 wide, 12 above and 4 below.
include("booted_groups.jl")

text_of(s, n) = String(UInt8.(s[1:n]))
standin(
    :s_printA, (s, n, x, y, f) -> (push!(DRAWN, (:s_printA, text_of(s, n), x, y)); nothing)
)
standin(:s_printW, (s, n, x, y, f) -> (push!(DRAWN, (:s_printW, n, x, y)); nothing))
standin(
    :s_print_aligned,
    (s, x, y, f) -> (push!(DRAWN, (:s_print_aligned, plain(s), x, y)); nothing)
)
standin(
    :r_underline, (f, x, y, w, args...) -> (push!(DRAWN, (:r_underline, x, y, w)); nothing)
)
standin(
    :str_x_to_index,
    (s, from, to, f, x, round) -> min(from + (round != 0 ? x + 4 : x) ÷ 8, to)
)
isdefined(X.GD, :BLACK_COLOUR) || setproperty!(X.GD, :BLACK_COLOUR, X.Colour(c("black")))

"A style with these slots set."
function style(; slots...)
    s = held(X.Style(new(:ClassStyle)))
    for (slot, value) in slots
        X.assignField(X.instance(s), X.slotindex(X.Style, slot), convert(X.PceAny, value))
    end
    return s
end
const SELECTED = style(; background=c("selection"))
classvar(:ClassTBox, X.NAME_font, FONT)
classvar(:ClassParBox, X.NAME_selectionStyle, SELECTED)
classvar(:ClassTBox, X.NAME_style, style())
classvar(:ClassTable, X.NAME_cellPadding, size_(5, 2))
classvar(:ClassTable, X.NAME_cellSpacing, size_(1, 1))

tbox(s, args...) = held(X.TBox(new(:ClassTBox, name(s), args...)))
grbox(gr, args...) = held(X.GrBox(new(:ClassGrBox, gr, args...)))
rubber(args...) = held(X.Rubber(new(:ClassRubber, args...)))
"The space between words: 8 wide, and with the rubber @space_rubber."
space() = held(X.HBox(X.getSpaceHBoxFont(FONT)))
"Width, ascent and descent of an hbox."
dims(hb) = (X.valInt(hb.width), X.valInt(hb.ascent), X.valInt(hb.descent))
device() = held(X.Device(new(:ClassDevice)))
"What the drawing functions of this name were called with since the last question."
drawn_by(f) = [d[2:end] for d in drawn() if d[1] == f]

cell(gr) = held(X.TableCell(new(:ClassTableCell, gr)))
"A table that is the layout manager of a new device."
function table()
    tab = held(X.Table(new(:ClassTable)))
    X.layoutManagerDevice(device(), tab)
    return tab
end
"Puts a new cell with a box of this size at this column and row."
function put!(tab, x, y, w, h)
    c = cell(box(0, 0, w, h))
    X.appendTable(tab, c, int(x), int(y))
    return c
end
"A table with boxes of 30x20 and 50x10 in its first row and of 40x30 and 20x20 in its second one, and its cells."
function four()
    tab = table()
    return tab,
    [
        put!(tab, 1, 1, 30, 20),
        put!(tab, 2, 1, 50, 10),
        put!(tab, 1, 2, 40, 30),
        put!(tab, 2, 2, 20, 20)
    ]
end
row(tab, y) = X.getRowTable(tab, int(y), X.OFF)
column(tab, x) = X.getColumnTable(tab, int(x), X.OFF)
"Computes the layout of `tab` again and gives its area."
layout_of(tab) =
    (X.requestComputeLayoutManager(tab, X.DEFAULT); X.computeTable(tab); numbers(tab.area))
"The numbers in this slot of the slices."
slots(slices, slot) = [X.valInt(getproperty(s, slot)) for s in slices]
