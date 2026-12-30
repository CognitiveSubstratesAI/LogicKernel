# ORIGINAL: what the tests of men/ share: a booted xpce, and in place of the window system (sdl/) functions that note what
# is drawn. Every font is 8 wide, 12 above and 4 below the base line, so the expected sizes are worked out from the C.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(Int(i))                              # a character is its code, as in C
name(s) = X.CtoName(s)
"The text of a char_array, or `nothing` for what is none."
function str(x)
    X.instanceOfObject(x, X.GD.ClassCharArray) || return nothing
    data = X.CharArray(x).data
    X.isstrA(data) && return X.strName(x)
    return String(Char[Char(X.str_fetch(data, i)) for i in 0:(data.s_size - 1)])
end
numbers(a) = (X.valInt(a.x), X.valInt(a.y), X.valInt(a.w), X.valInt(a.h))
"A record of struct `T` with this class, for a class that cannot make its objects yet; protected, so nothing frees it."
function record(T, class::Symbol)
    o = X.instance(X.OBJ_MAGIC | X.F_PROTECTED, UInt(0), UInt(0x1000), X.slotcount(T))
    o.class = X.instance(getproperty(X.GD, class))
    return T(o)
end

"Gives the function `f` of xpce this one method, whatever methods it has."
function standin(f::Symbol, body)
    isdefined(X, f) && foreach(Base.delete_method, methods(getfield(X, f)))
    Core.eval(X, :($f(args...) = $body(args...)))
    return nothing
end
"What was drawn: the function and its arguments, a string as text."
const DRAWN = Any[]
function drawn()
    seen = copy(DRAWN)
    empty!(DRAWN)
    return seen
end
plain(a) =
    a isa X.PceString ? String(Char[Char(X.str_fetch(a, i)) for i in 0:(a.s_size - 1)]) : a
note(f, answer=nothing) =
    standin(f, (args...) -> (push!(DRAWN, (f, map(plain, args)...)); answer))
"What `r_colour` answers: the colour before."
const OLD = X.instance(X.NAME_unknown)

for f in (
    :r_arc, :r_box, :r_line, :r_polygon, :r_dash, :r_smooth_box, :r_image, :r_3d_box,
    :r_complement, :r_markup,
    :r_push_group, :r_pop_group_with_alpha, :d_clip, :d_clip_done, :str_label, :str_string,
    :str_selected_string,
    :str_string_decorated, :r_fill, :r_clear
)
    note(f)
end
note(:r_colour, OLD)
note(:r_thickness, 1.0)
note(:ws_3d_grey, OLD)
note(:ws_entry_field, true)
standin(:d_ensure_display, () -> nothing)
standin(:ws_enable_text_input, (gr, val) -> true)
standin(:caret_blink_damage, (text, gr) -> nothing)
standin(:str_size, (s, f, w, h) -> (w[]=8 * s.s_size; h[]=16; nothing))
standin(:str_width, (s, from, to, f) -> 8.0 * (to - from))
standin(:str_advance, (s, from, to, f) -> 8.0 * (to - from))
standin(:str_advance_utf8, (s, n, f) -> 8.0 * n)
standin(:c_width, (c, f) -> 8.0)
standin(:r_markup_extents, (m, w, h) -> (w[]=41.3; h[]=15.5; true))
standin(:ws_create_font, f -> (f.ascent=int(12); f.descent=int(4); f.ex=int(8); true))
standin(:ws_destroy_font, f -> nothing)
standin(:ws_close_image, image -> nothing)
standin(:ws_destroy_image, image -> nothing)
standin(:caret_blink_stop, text -> nothing)
standin(:SDL_GetTicks, () -> UInt64(0))
standin(:ws_cursor_font_index, name -> true)
standin(:ws_cursor_kind, name -> nothing)
standin(:ws_cursor_summary, name -> nothing)

const FONT = X.FontObj(new(:ClassFont, X.NAME_sans, X.NAME_normal, int(12)))
"Sets the class variable to `value`, whatever its type: a colour is just a name here."
function classvar(class::Symbol, var, value)
    cv = X.ClassVariable(X.getClassVariableClass(getproperty(X.GD, class), var))
    X.@assign cv value value
    return nothing
end
image(w, h) = X.Image(new(:ClassImage, X.NIL, int(w), int(h)))
for (class, var, value) in (
    (:ClassText, X.NAME_font, FONT),
    (:ClassDialogItem, X.NAME_labelFont, FONT), (:ClassDialogItem, X.NAME_valueFont, FONT),
    (:ClassDialogItem, X.NAME_background, X.NIL),
    (:ClassLabel, X.NAME_font, FONT),
    (:ClassButton, X.NAME_labelFont, FONT),
    (:ClassButton, X.NAME_faceColour, name("c_face")),
    (:ClassButton, X.NAME_pressedColour, name("c_pressed")),
    (:ClassButton, X.NAME_borderColour, name("c_border")),
    (:ClassButton, X.NAME_accentColour, name("c_accent")),
    (:ClassButton, X.NAME_dangerColour, name("c_danger")),
    (:ClassButton, X.NAME_dangerForeground, name("c_danger_fg")),
    (:ClassButton, X.NAME_selectedForeground, name("c_selected_fg")),
    (:ClassButton, X.NAME_separatorColour, name("c_separator")),
    (:ClassTextItem, X.NAME_border, int(4)), (:ClassTextItem, X.NAME_clearImage, X.NIL),
    (:ClassTextItem, X.NAME_placeholderColour, name("c_placeholder"))
)
    classvar(class, var, value)
end

button(s, args...) = X.Button(new(:ClassButton, name(s), args...))
"An event that is on no window: its position is the one inside the item."
function event(id; x=0, y=0, buttons=0)
    e = X.EventObj(new(:ClassEvent, id))
    e.window = X.NIL
    e.x, e.y, e.buttons = int(x), int(y), int(buttons)
    return e
end
"A window with the input focus on `gr`, as far as getWindowGraphical() and the focus tests read it."
function window(gr)
    w = record(X.PceWindow, :ClassWindow)
    w.keyboard_focus = gr
    w.input_focus = X.ON
    w.displayed = X.ON
    return w
end
