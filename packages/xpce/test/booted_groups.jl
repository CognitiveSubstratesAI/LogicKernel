# ORIGINAL: what the tests of men/ diagroup, labelbox, tab, tabstack, slider and boolitem share: booted_windows.jl, and values
# for the class variables whose defaults need a display. A colour is just a name here, as in booted_items.jl.
include("booted_windows.jl")

note(:r_background, OLD)
for (class, var, value) in (
    (:ClassDialogGroup, X.NAME_labelFont, FONT),
    (:ClassDialogGroup, X.NAME_borderColour, c("border")),
    (:ClassDialogGroup, X.NAME_gap, size_(10, 8)),
    (:ClassDialogGroup, X.NAME_border, size_(9, 6)),
    (:ClassTab, X.NAME_labelFont, FONT), (:ClassTab, X.NAME_gap, size_(15, 8)),
    (:ClassTab, X.NAME_labelSize, size_(50, 24)),
    (:ClassTab, X.NAME_indicatorColour, X.NIL),
    (:ClassBoolItem, X.NAME_switchSize, size_(40, 22)),
    (:ClassBoolItem, X.NAME_onColour, c("on")),
    (:ClassBoolItem, X.NAME_offColour, c("off")),
    (:ClassBoolItem, X.NAME_knobColour, c("knob"))
)
    classvar(class, var, value)
end
for f in (:BLUE_COLOUR, :GREY50_COLOUR, :WHITE_COLOUR)
    isdefined(X.GD, f) || setproperty!(X.GD, f, X.Colour(c(lowercase(String(f)))))
end

"Puts `gr` in the device without its messages."
function show!(dev, gr)
    X.appendChain(dev.graphicals, gr)
    X.@assign gr device dev
    gr.displayed = X.ON
    return gr
end
group(s, kind) = held(X.DialogGroup(new(:ClassDialogGroup, name(s), kind)))
tab(s) = held(X.Tab(new(:ClassTab, name(s))))
slider(args...) = held(X.Slider(new(:ClassSlider, name("size"), args...)))
bool_item(args...) = held(X.BoolItem(new(:ClassBoolItem, name("wrap"), args...)))
"Sets the name of `obj` to done when it is executed."
done_message(obj) = message(obj, X.NAME_name, name("done"))
is_done(obj) = str(obj.name) == "done"
"Computes `gr` again and gives its area."
computed(gr) =
    (X.requestComputeGraphical(gr, X.DEFAULT); X.ComputeGraphical(gr); numbers(gr.area))
"The numbers a function puts in `n` references."
function refs(f, n)
    r = ntuple(_ -> Ref(0), n)
    f(r...)
    return map(getindex, r)
end
"Width of the label of an item: 8 for each letter and 8 behind it."
label_room(item) = 8 * length(str(item.label)) + 8
