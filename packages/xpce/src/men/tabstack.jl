# UPSTREAM: swipl-devel packages/xpce/src/men/tabstack.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1996-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The statics of keyTabStack in tabstack.c, empty until its first call."
mutable struct tabstack_state
    const next_keys::Vector{Name}
    const prev_keys::Vector{Name}
end
const S_tabstack = tabstack_state(Name[], Name[])

# ── LABELS ───────────────────────────────────────────────────────────────────────────

# PORT: tabstack.c count_tabs
"""
<-hide_single_label leaves the whole of the stack to a tab that is the only one in it: a
label naming the one thing there is says nothing, and costs a strip across the top. The
label comes back as soon as there is a second tab to tell it from.
"""
@pce function count_tabs(ts::TabStack)::Int
    n = 0

    @for_cell cell ts.graphicals begin
        instanceOfObject(cell.value, GD.ClassTab) && (n += 1)
    end

    return n
end

# PORT: tabstack.c is_tab
"""
The stack holds the buttons on the label row and the editor over a label being renamed as
well as the tabs, so what is meant for a tab has to say so.
"""
@pce function is_tab(gr::PceAny)::Bool
    return instanceOfObject(gr, GD.ClassTab) && !isFreedObj(gr)
end

# PORT: tabstack.c first_tab
@pce function first_tab(ts::TabStack, last::Bool)::Union{Nothing, Tab}
    found::Union{Nothing, Tab} = nothing

    @for_cell cell ts.graphicals begin
        if is_tab(cell.value)
            found = Tab(cell.value)
            last || return found
        end
    end

    return found
end

# PORT: tabstack.c next_tab
@pce function next_tab(ts::TabStack, t::Tab)::Union{Nothing, Tab}
    seen = false

    @for_cell cell ts.graphicals begin
        if cell.value == t
            seen = true
        elseif seen && is_tab(cell.value)
            return cell.value
        end
    end

    return nothing
end

# PORT: tabstack.c labelsShownTabStack
@pce function labelsShownTabStack(ts::TabStack)::Bool
    return ts.hide_single_label != ON || count_tabs(ts) > 1
end

# PORT: tabstack.c relayout_tab_stack
"""
Appending or erasing a tab can be what turns the labels on or off, and that changes the room
every tab has. The stack does not do the sizing -- whoever holds it does, from ->resize --
so ask for it again.
"""
@pce function relayout_tab_stack(ts::TabStack)::Nothing
    @for_cell cell ts.graphicals begin
        gr = Graphical(cell.value)

        instanceOfObject(gr, GD.ClassTab) || continue

        requestComputeGraphical(gr, DEFAULT)
        # a tab sits <-label_height below its own top-left, so it has to be put back
        ComputeGraphical(gr)
        setGraphical(gr, ZERO, ZERO, DEFAULT, DEFAULT)
    end

    if notNil(ts.device) && hasSendMethodObject(ts.device, NAME_resize)
        sendPCE(ts.device, NAME_resize)
    end
    # SYNC: 11.1.0 xpce 95c4a4e9c.  Anything placed on the labels was placed where the tabs were before
    sendPCE(ts, NAME_layoutLabels)
end

# PORT: tabstack.c labels_may_have_changed_tab_stack
@pce function labels_may_have_changed_tab_stack(ts::TabStack)::Nothing
    ts.hide_single_label == ON && count_tabs(ts) <= 2 && relayout_tab_stack(ts)
end

# PORT: tabstack.c hideSingleLabelTabStack
@pce function hideSingleLabelTabStack(ts::TabStack, hide::BoolObj)::status
    if ts.hide_single_label != hide
        @assign ts hide_single_label hide
        relayout_tab_stack(ts)
    end

    return SUCCEED
end

# ── CREATE ───────────────────────────────────────────────────────────────────────────

# PORT: tabstack.c initialiseTabStack
@pce function initialiseTabStack(
    t::TabStack, argc::Int, tabs::AbstractVector{PceAny}
)::status
    @assign t label_room NIL

    initialiseDevice(t)
    obtainClassVariablesObject(t)      # e.g., <-hide_single_label
    for n in 1:argc
        @TRY sendPCE(t, NAME_append, tabs[n])
    end

    return SUCCEED
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────

# PORT: tabstack.c RedrawAreaTabStack
@pce function RedrawAreaTabStack(t::TabStack, a::Area)::status
    dev = Device(t)
    ctx = device_draw_context(ZERO, ZERO, ZERO, ZERO)

    if EnterRedrawAreaDevice(dev, a, ctx)
        @for_cell cell dev.graphicals begin
            gr = Graphical(cell.value)

            if !instanceOfObject(gr, GD.ClassTab)
                RedrawArea(gr, a)      # a button or an editor on the label row
                continue
            end

            tab = Tab(gr)
            if tab.status == NAME_onTop
                RedrawArea(tab, a)
            else                       # ignore the fact that it is not displayed if not on top
                RedrawArea(tab, tab.area)
            end
        end

        ExitRedrawAreaDevice(dev, a, ctx)
    end

    return RedrawAreaGraphical(dev, a)
end

# ── EVENT ────────────────────────────────────────────────────────────────────────────

# PORT: tabstack.c eventTabStack
"""
The label row belongs to the tab it names, so a button sitting on it would never be reached:
the second loop hands the event to the tab. Offer it to what is not a tab first.
"""
@pce function eventTabStack(t::TabStack, ev::EventObj)::status
    X, Y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    @for_cell cell t.graphicals begin
        gr = Graphical(cell.value)

        (instanceOfObject(gr, GD.ClassTab) || gr.displayed != ON) && continue

        if get_xy_event(ev, gr, ON, X, Y) &&
            valInt(X[]) >= 0 && valInt(X[]) < valInt(gr.area.w) &&
            valInt(Y[]) >= 0 && valInt(Y[]) < valInt(gr.area.h) &&
            postEvent(ev, gr, DEFAULT)
            return SUCCEED
        end
    end

    @for_cell cell t.graphicals begin
        if instanceOfObject(cell.value, GD.ClassTab)
            tab = Tab(cell.value)

            get_xy_event(ev, tab, OFF, X, Y)
            x, y = valInt(X[]), valInt(Y[])

            if y < 0                   # tab-bar
                lh = labelHeightTab(tab)

                if lh > 0 && y > -lh &&
                    x > valInt(tab.label_offset) &&
                    x < valInt(tab.label_offset) + valInt(tab.label_size.w)
                    postNamedEvent(ev, tab, DEFAULT, NAME_labelEvent) && return SUCCEED
                end
            end
        end
    end

    return eventDevice(t, ev)
end

# ── MEMBERS ──────────────────────────────────────────────────────────────────────────

# PORT: tabstack.c appendTabStack
"""
The first tab appended becomes the top one here rather than through ->on_top, which is where
a tab put on top initialises its keyboard focus. It must do the same, or a stack that has
only ever been appended to has a tab in view that nothing in it holds the keyboard for: in a
pane_frame that is a window showing a pane it never made its <-keyboard_focus, so the window
system handing it the keyboard activates nothing and the first keystroke goes nowhere.
"""
@pce function appendTabStack(ts::TabStack, t::Tab)::status
    setGraphical(t, ZERO, ZERO, DEFAULT, DEFAULT)
    displayDevice(ts, t, DEFAULT)

    if ts.graphicals.size == ONE
        sendPCE(t, NAME_status, NAME_onTop)
        sendPCE(t, NAME_advance)       # initialise keyboard focus
    else
        sendPCE(t, NAME_status, NAME_hidden)
        sendPCE(ts, NAME_layoutLabels)
    end
    labels_may_have_changed_tab_stack(ts)

    return SUCCEED
end

# PORT: tabstack.c eraseTabStack
@pce function eraseTabStack(ts::TabStack, gr::Graphical)::status
    if instanceOfObject(gr, GD.ClassTab)
        t = Tab(gr)
        newtop::PceAny = nothing

        if t.status == NAME_onTop
            if !(
                notNil(t.previous_top) &&
                (newtop = getMemberDevice(ts, t.previous_top)) !== nothing &&
                is_tab(newtop)
            )
                # not getNextChain(): what follows may be a button on the label row
                newtop = next_tab(ts, t)
                if newtop === nothing
                    newtop = first_tab(ts, false)
                    newtop == t && (newtop = nothing)
                end
            end
        else
            changedLabelImageTab(t)
        end

        eraseDevice(ts, gr)
        sendPCE(ts, NAME_layoutLabels)
        newtop !== nothing && sendPCE(ts, NAME_onTop, newtop)
        labels_may_have_changed_tab_stack(ts)
    else
        eraseDevice(ts, gr)
    end

    return SUCCEED
end

# ── LAYOUT ───────────────────────────────────────────────────────────────────────────

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tabstack.c labelRoomTabStack
"""
The width the labels must fit in. It is not that of the tabs: in a dialog a tab is as wide as
its label. Whoever gives the stack its width tells it, e.g., library(tabbed_window), which keeps
room for its button to add a tab. @nil: no limit.
"""
@pce function labelRoomTabStack(ts::TabStack, room::PceInt)::status
    if ts.label_room != room
        @assign ts label_room room
        sendPCE(ts, NAME_layoutLabels)
    end

    return SUCCEED
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tabstack.c cmp_int
cmp_int(ia::Int, ib::Int)::Int =
    if ia < ib
        -1
    elseif ia > ib
        1
    else
        0
    end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tabstack.c label_limit
"""
The widest a label may be such that all of them fit in `room`: the narrow ones are left as they
are and the others share what remains. Never wider than `max_` if that is > 0. Answers INT_MAX if
there is no limit.
"""
@pce function label_limit(widths::Vector{Int}, n::Int, room::Int, max_::Int)::Int
    limit = INT_MAX
    sorted = sort(widths; lt=(a, b) -> cmp_int(a, b) < 0)

    for i in 0:(n - 1)
        left = n - i

        if sorted[i + 1] <= div(room, left)
            room -= sorted[i + 1]
        else
            limit = div(room, left)
            break
        end
    end

    max_ > 0 && max_ < limit && (limit = max_)

    return limit
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tabstack.c layoutLabelsTabStack
@pce function layoutLabelsTabStack(ts::TabStack)::status
    offset = 0
    n = 0

    @for_cell cell ts.graphicals begin
        instanceOfObject(cell.value, GD.ClassTab) && (n += 1)
    end

    if n > 0
        widths = Int[]
        room = ts.label_room
        max_ = getClassVariableValueObject(ts, NAME_maxLabelWidth)

        @for_cell cell ts.graphicals begin
            instanceOfObject(cell.value, GD.ClassTab) &&
                push!(widths, naturalLabelWidthTab(cell.value))
        end
        limit = label_limit(
            widths, n, notNil(room) ? valInt(room) : INT_MAX,
            max_ !== nothing ? valInt(max_) : 0
        )

        i = 0
        @for_cell cell ts.graphicals begin
            if instanceOfObject(cell.value, GD.ClassTab)
                t = Tab(cell.value)
                i += 1
                l = widths[i] > limit ? toInt(limit) : NIL

                if t.label_limit != l
                    changedLabelImageTab(t)
                    @assign t label_limit l
                    requestComputeGraphical(t, DEFAULT)
                end
            end
        end
    end

    @for_cell cell ts.graphicals begin
        if instanceOfObject(cell.value, GD.ClassTab)
            t = Tab(cell.value)

            ComputeGraphical(t)        # the label box may have a new width
            changedLabelImageTab(t)

            if t.label_offset != toInt(offset)
                changedLabelImageTab(t)                # clear old and new location
                sendPCE(t, NAME_labelOffset, toInt(offset))
                changedLabelImageTab(t)
            end
            offset += valInt(t.label_size.w)
        end
    end

    # a hook: see library(tabbed_window), which puts buttons on the labels
    sendPCE(ts, NAME_labelsLaidOut)

    return SUCCEED
end

# PORT: tabstack.c labelsLaidOutTabStack
@pce function labelsLaidOutTabStack(ts::TabStack)::status
    return SUCCEED                     # nothing to do here; see above
end

# PORT: tabstack.c cycleTabStack
"""
Put the next (`forward`) or previous active tab on top, wrapping around. ->on_top moves the
keyboard focus into it.
"""
@pce function cycleTabStack(ts::TabStack, forward::Bool)::status
    top = getOnTopTabStack(ts)
    first::Union{Nothing, Tab} = nothing
    last::Union{Nothing, Tab} = nothing
    prev::Union{Nothing, Tab} = nothing
    next::Union{Nothing, Tab} = nothing
    seen = false

    top === nothing && return FAIL

    @for_cell cell ts.graphicals begin
        is_tab(cell.value) || continue
        t = Tab(cell.value)
        if t == top
            seen = true
            continue
        end
        t.active == OFF && continue

        first === nothing && (first = t)
        last = t
        if !seen
            prev = t
        elseif next === nothing
            next = t
        end
    end

    to = if forward
        next !== nothing ? next : first
    else
        prev !== nothing ? prev : last
    end
    to === nothing && return FAIL

    return sendPCE(ts, NAME_onTop, to)
end

# PORT: tabstack.c cycleDirectionTabStack
@pce function cycleDirectionTabStack(ts::TabStack, direction::Name)::status
    return cycleTabStack(ts, direction != NAME_previous)
end

# PORT: tabstack.c keyTabStack
"""
An accelerator key: offer it to the tabs; only the one on top takes it. Otherwise,
Control-Tab and Control-Page-Down show the next tab and Control-Shift-Tab and
Control-Page-Up the previous, as on Windows, Gnome and KDE, and in browsers on MacOS.
"""
@pce function keyTabStack(ts::TabStack, key::Name)::status
    next_keys, prev_keys = S_tabstack.next_keys, S_tabstack.prev_keys

    @for_cell cell ts.graphicals begin
        sendPCE(cell.value, NAME_key, key) && return SUCCEED
    end

    if isempty(next_keys)
        push!(next_keys, CtoName("\\C-TAB"), CtoName("\\C-<page_down>"))
        push!(prev_keys, CtoName("\\C-\\S-TAB"), CtoName("\\C-<page_up>"))
    end

    (key == next_keys[1] || key == next_keys[2]) && return cycleTabStack(ts, true)
    (key == prev_keys[1] || key == prev_keys[2]) && return cycleTabStack(ts, false)

    return FAIL
end

# PORT: tabstack.c layoutDialogTabStack
@pce function layoutDialogTabStack(ts::TabStack, s::Size)::status
    first = first_tab(ts, false)
    first === nothing && return SUCCEED                # no tabs

    if isDefault(s)
        @for_cell cell ts.graphicals begin
            gr = Graphical(cell.value)

            instanceOfObject(gr, GD.ClassTab) || continue

            old = gr.displayed
            @assign gr displayed ON    # why?
            sendPCE(gr, NAME_layoutDialog)
            @assign gr displayed old
        end

        a = Area(static_instance(slotcount(Area)))     # C: a `struct area` on the stack
        initHeaderObj(a, GD.ClassArea)
        a.x = a.y = a.w = a.h = ZERO
        @for_cell cell ts.graphicals begin
            gr = Graphical(cell.value)

            instanceOfObject(gr, GD.ClassTab) && unionNormalisedArea(a, gr.area)
        end
        w = valInt(a.w)
        h = valInt(a.h)

        last = first_tab(ts, true)
        last === nothing && return FAIL
        lw = if labelsShownTabStack(ts)
            valInt(last.label_offset) + valInt(last.label_size.w)
        else
            0
        end
        w = max(w, lw)
    else
        w = valInt(s.w)
        h = valInt(s.h)
    end

    h -= labelHeightTab(first)

    @for_cell cell ts.graphicals begin
        # a button keeps its own size
        instanceOfObject(cell.value, GD.ClassTab) || continue

        sz = answerObject(GD.ClassSize, toInt(w), toInt(h))
        sendPCE(cell.value, NAME_size, sz)
    end

    return SUCCEED
end

# PORT: tabstack.c onTopTabStack
@pce function onTopTabStack(ts::TabStack, t::Tab)::status
    if t.status != NAME_onTop
        prev = getOnTopTabStack(ts)
        if prev !== nothing
            @assign t previous_top prev.name
            @DEBUG NAME_tabStack Cprintf(
                "Set %s->previous_top to %s\n", pp(t), pp(prev.name)
            )
        end

        @for_cell cell ts.graphicals begin
            instanceOfObject(cell.value, GD.ClassTab) || continue

            sendPCE(cell.value, NAME_status, cell.value == t ? NAME_onTop : NAME_hidden)
        end

        sendPCE(t, NAME_advance)       # initialise keyboard focus
    end

    return SUCCEED
end

# PORT: tabstack.c getOnTopTabStack
@pce function getOnTopTabStack(ts::TabStack)::Union{Nothing, Tab}
    @for_cell cell ts.graphicals begin
        if instanceOfObject(cell.value, GD.ClassTab)
            t = Tab(cell.value)

            t.status == NAME_onTop && return t
        end
    end

    return nothing
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Instance Variables

# PORT: tabstack.c var_tab_stack
const var_tab_stack = vardecl[
    SV(
        NAME_hideSingleLabel, "bool", IV_GET | IV_STORE, hideSingleLabelTabStack,
        NAME_appearance, "Give a lone tab the room its label would take"
    ),
    SV(
        NAME_labelRoom, "0..*", IV_GET | IV_STORE, labelRoomTabStack,
        NAME_layout, "Width the labels must fit in (@nil: any)"
    )
]

# Send Methods

# PORT: tabstack.c send_tab_stack
const send_tab_stack = senddecl[
    SM(
        NAME_initialise, 1, "member=tab ...", initialiseTabStack,
        DEFAULT, "Create from list of tab objects"
    ),
    SM(NAME_event, 1, "event", eventTabStack, NAME_event, "Process an event"),
    SM(
        NAME_key, 1, "key=name", keyTabStack,
        NAME_accelerator, "Offer accelerator key to the tab on top"
    ),
    SM(NAME_append, 1, "tab", appendTabStack, NAME_organisation, "Append a tab object"),
    SM(
        NAME_erase, 1, "graphical", eraseTabStack,
        NAME_organisation, "Erase a tab (or graphical)"
    ),
    SM(
        NAME_layoutLabels, 0, nothing, layoutLabelsTabStack,
        NAME_layout, "Assign positions for the labels"
    ),
    SM(
        NAME_labelsLaidOut, 0, nothing, labelsLaidOutTabStack,
        NAME_layout, "The labels have been given their places"
    ),
    SM(
        NAME_layoutDialog, 1, "[size]", layoutDialogTabStack,
        NAME_layout, "Adjust the members"
    ),
    SM(
        NAME_cycle, 1, "direction={next,previous}", cycleDirectionTabStack,
        NAME_stack, "Put the next or previous active tab on top"
    ),
    SM(
        NAME_onTop, 1, "member:tab", onTopTabStack,
        NAME_stack, "Put indicated tab on top of the others"
    )
]

# Get Methods

# PORT: tabstack.c get_tab_stack
const get_tab_stack = getdecl[
    GM(NAME_onTop, 0, "tab", nothing, getOnTopTabStack, NAME_stack, "Find tab on top")
]

# Resources

# PORT: tabstack.c rc_tab_stack
const rc_tab_stack = classvardecl[
    RC(
        NAME_hideSingleLabel, "bool", "@off",
        "Give a lone tab the room its label would take"
    ),
    RC(
        NAME_maxLabelWidth, "0..", "0",
        "Widest a label may be (0: as wide as it is)"
    )
]

# PORT: tabstack.c tab_stack_decls
const tab_stack_decls = ClassDecl(
    var_tab_stack, send_tab_stack, get_tab_stack, rc_tab_stack, ARGC_UNKNOWN, nothing
)

# PORT: tabstack.c makeClassTabStack
@pce function makeClassTabStack(class::Class)::status
    declareClass(class, tab_stack_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaTabStack))

    return SUCCEED
end
