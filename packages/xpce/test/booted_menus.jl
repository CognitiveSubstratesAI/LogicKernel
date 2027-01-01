# ORIGINAL: what the tests of men/ menuitem, popup, menu and menubar share: booted_items.jl, the window functions a menu needs
# besides, and menus made by name. The fonts are 8 wide and 16 high, so the expected sizes are worked out from the C.
include("booted_items.jl")

for f in (:r_clear_outside, :r_drop_shadow, :r_rounded_frame)
    note(f)
end
standin(:r_current_colour, () -> OLD)
standin(:r_swap_background_and_foreground, () -> nothing)
standin(:ws_rounded_popups, fr -> true)
standin(:ws_has_native_menubar, mb -> false)
standin(:ws_menubar_changed, mb -> nothing)
standin(:ws_menubar_destroyed, mb -> nothing)
(@isdefined REAL_FRAMES) || standin(:CurrentDisplay, gr -> X.DisplayObj(X.NIL)) # see booted_frames.jl
standin(:busyCursorDisplay, (d, cursor, block) -> true)

c(s) = name("c_" * s)
for (class, var, value) in (
    (:ClassMenu, X.NAME_valueFont, FONT), (:ClassMenu, X.NAME_elevation, X.NIL),
    (:ClassMenu, X.NAME_acceleratorColour, c("accelerator")),
    (:ClassMenu, X.NAME_selectedForeground, c("selected_fg")),
    (:ClassMenu, X.NAME_selectedBackground, c("selected_bg")),
    (:ClassMenu, X.NAME_accentColour, c("accent")),
    (:ClassMenu, X.NAME_indicatorBorder, c("indicator_border")),
    (:ClassMenu, X.NAME_indicatorBackground, c("indicator_bg")),
    (:ClassMenu, X.NAME_segmentBackground, c("choice_bg")),
    (:ClassMenu, X.NAME_segmentBorder, c("choice_border")),
    (:ClassMenu, X.NAME_segmentPressed, c("choice_pressed")),
    (:ClassPopup, X.NAME_borderColour, c("border")), (:ClassPopup, X.NAME_shadow, X.NIL),
    (:ClassMenuBar, X.NAME_labelFont, FONT),
    (:ClassButton, X.NAME_selectedBackground, c("selected_bg"))
)
    classvar(class, var, value)
end

"The object with a reference, as the host holds what it made: else the last slot that lets go of it frees it."
held(o) = (X.addCodeReference(o); o)
item(s, args...) = held(X.MenuItem(new(:ClassMenuItem, name(s), X.NIL, args...)))
"A menu of this kind without a label, with items of these values."
function menu(kind, values...)
    m = held(X.Menu(new(:ClassMenu, name("fruit"), kind, X.NIL)))
    X.@assign m show_label X.OFF
    foreach(v -> X.appendMenu(m, item(v)), values)
    return m
end
function popup(s, values...)
    p = held(X.PopupObj(new(:ClassPopup, name(s), X.NIL)))
    foreach(v -> X.appendMenu(p, item(v)), values)
    return p
end
message(receiver, args...) = new(:ClassMessage, receiver, args...)
"The values of a chain."
function values_of(ch)
    r = Any[]
    X.@for_cell cell X.Chain(ch) push!(r, cell.value)
    return r
end
member(m, i) = X.MenuItem(values_of(m.members)[i])
texts(m) = [str(X.MenuItem(v).value) for v in values_of(m.members)]
selected(m) =
    [str(i.value) for i in map(X.MenuItem, values_of(m.members)) if i.selected == X.ON]
layout(m) =
    (X.requestComputeGraphical(m, X.DEFAULT); X.ComputeGraphical(m); numbers(m.area)[3:4])
function place(m, mi)
    r = (Ref(0), Ref(0), Ref(0), Ref(0))
    X.area_menu_item(m, mi, r...)
    return map(getindex, r)
end
