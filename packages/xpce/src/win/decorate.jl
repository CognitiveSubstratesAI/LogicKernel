# UPSTREAM: swipl-devel packages/xpce/src/win/decorate.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: decorate.c initialiseWindowDecorator
@pce function initialiseWindowDecorator(
    dw::WindowDecorator, w::PceWindow, bars::Name, label::Name
)::status
    initialiseWindow(dw, DEFAULT, DEFAULT, DEFAULT)

    notDefault(bars) && scrollbarsWindowDecorator(dw, bars)
    notDefault(label) && sendPCE(dw, NAME_label, label)

    @assign dw window w
    sendPCE(w, NAME_decorate, NAME_grow, ZERO, ZERO, ZERO, ZERO, dw)       # TBD

    return SUCCEED
end

# PORT: decorate.c unlinkWindowDecorator
@pce function unlinkWindowDecorator(dw::WindowDecorator)::status
    sw = dw.window

    if notNil(sw)
        addCodeReference(sw)
        @assign dw window NIL
        freeObject(sw)
        delCodeReference(sw)
    end

    return unlinkWindow(dw)
end

# ATTACH PARTS

# PORT: decorate.c horizontalScrollbarWindowDecorator
@pce function horizontalScrollbarWindowDecorator(dw::WindowDecorator, val::BoolObj)::status
    if val == ON && isNil(dw.horizontal_scrollbar)
        @assign dw horizontal_scrollbar newObject(
            GD.ClassScrollBar, dw.window, NAME_horizontal
        )
        displayDevice(dw, dw.horizontal_scrollbar, DEFAULT)
        sendPCE(dw, NAME_rearrange)
    elseif val == OFF && notNil(dw.horizontal_scrollbar)
        freeObject(dw.horizontal_scrollbar)
        @assign dw horizontal_scrollbar NIL
        sendPCE(dw, NAME_rearrange)
    end

    return SUCCEED
end

# PORT: decorate.c verticalScrollbarWindowDecorator
@pce function verticalScrollbarWindowDecorator(dw::WindowDecorator, val::BoolObj)::status
    if val == ON && isNil(dw.vertical_scrollbar)
        @assign dw vertical_scrollbar newObject(GD.ClassScrollBar, dw.window, NAME_vertical)
        displayDevice(dw, dw.vertical_scrollbar, DEFAULT)
        sendPCE(dw, NAME_rearrange)
    elseif val == OFF && notNil(dw.vertical_scrollbar)
        freeObject(dw.vertical_scrollbar)
        @assign dw vertical_scrollbar NIL
        sendPCE(dw, NAME_rearrange)
    end

    return SUCCEED
end

# PORT: decorate.c scrollbarsWindowDecorator
@pce function scrollbarsWindowDecorator(dw::WindowDecorator, bars::Name)::status
    vbar = OFF
    hbar = OFF

    if equalName(bars, NAME_vertical)
        vbar = ON
    elseif equalName(bars, NAME_horizontal)
        hbar = ON
    elseif equalName(bars, NAME_both)
        vbar = hbar = ON
    end

    horizontalScrollbarWindowDecorator(dw, hbar)
    verticalScrollbarWindowDecorator(dw, vbar)

    return SUCCEED
end

# PORT: decorate.c getScrollbarsWindowDecorator
@pce function getScrollbarsWindowDecorator(dw::WindowDecorator)::Union{Nothing, Name}
    if notNil(dw.horizontal_scrollbar)
        notNil(dw.vertical_scrollbar) && return NAME_both
        return NAME_horizontal
    else
        notNil(dw.vertical_scrollbar) && return NAME_vertical
        return NAME_none
    end
end

# PORT: decorate.c requestComputeScrollbarsWindowDecorator
@pce function requestComputeScrollbarsWindowDecorator(dw::WindowDecorator)::status
    if notNil(dw.horizontal_scrollbar)
        requestComputeGraphical(dw.horizontal_scrollbar, DEFAULT)
    end
    if notNil(dw.vertical_scrollbar)
        @DEBUG NAME_window Cprintf(
            "Requesting compute for %s (now %s)\n",
            pp(dw.vertical_scrollbar), pp(dw.vertical_scrollbar.request_compute)
        )
        requestComputeGraphical(dw.vertical_scrollbar, DEFAULT)
    end

    return SUCCEED
end

# PORT: decorate.c showScrollBarWindowDecodaror
@pce function showScrollBarWindowDecodaror(
    dw::WindowDecorator, show::BoolObj, sb::ScrollBar
)::status
    if sb == dw.horizontal_scrollbar || sb == dw.vertical_scrollbar
        DisplayedGraphical(sb, show)
        rearrangeWindowDecorator(dw)
    end

    return SUCCEED
end

# ARRANGING

# PORT: decorate.c compute_margins_window_decorator
@pce function compute_margins_window_decorator(
    dw::WindowDecorator, lm::Ref{PceInt}, tm::Ref{PceInt}, rm::Ref{PceInt}, bm::Ref{PceInt}
)::Nothing
    l, t, r, b = 0, 0, 0, 0                # margins we need

    if notNil(dw.label_text)
        ComputeGraphical(dw.label_text)
        t += valInt(getAreaGraphical(dw.label_text).h)
    end
    if notNil(dw.horizontal_scrollbar)
        m = valInt(getMarginScrollBar(dw.horizontal_scrollbar))
        if m > 0
            b += m
        else
            t -= m
        end
    end
    if notNil(dw.vertical_scrollbar)
        m = valInt(getMarginScrollBar(dw.vertical_scrollbar))
        if m > 0
            r += m
        else
            l -= m
        end
    end

    lm[] = toInt(l)
    tm[] = toInt(t)
    rm[] = toInt(r)
    bm[] = toInt(b)
end

# PORT: decorate.c rearrangeWindowDecorator
@pce function rearrangeWindowDecorator(dw::WindowDecorator)::status
    lm, tm = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)  # margins we need
    rm, bm = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

    if notNil(dw.label_text)
        sendPCE(dw.label_text, NAME_set, ZERO, ZERO, dw.area.w)
    end

    compute_margins_window_decorator(dw, lm, tm, rm, bm)

    doSetGraphical(
        dw.window,
        lm[], tm[],
        sub(dw.area.w, add(lm[], rm[])),
        sub(dw.area.h, add(tm[], bm[]))
    )
    if notNil(dw.horizontal_scrollbar) && dw.horizontal_scrollbar.displayed == ON
        placeScrollBar(dw.horizontal_scrollbar, DEFAULT)
    end
    if notNil(dw.vertical_scrollbar) && dw.vertical_scrollbar.displayed == ON
        placeScrollBar(dw.vertical_scrollbar, DEFAULT)
    end

    return SUCCEED
end

# COMPUTE

# PORT: decorate.c computeWindowDecorator
@pce function computeWindowDecorator(dw::WindowDecorator)::status
    if notNil(dw.request_compute)
        changed = 1
        maxloop = 2

        while changed != 0 && maxloop > 0
            maxloop -= 1
            changed = 0

            if notNil(dw.vertical_scrollbar) &&
                notNil(dw.vertical_scrollbar.request_compute)
                changed += 1
                ComputeGraphical(dw.vertical_scrollbar)
            end
            if notNil(dw.horizontal_scrollbar) &&
                notNil(dw.horizontal_scrollbar.request_compute)
                changed += 1
                ComputeGraphical(dw.horizontal_scrollbar)
            end

            computeWindow(dw)
            ComputeGraphical(dw.window)
        end
    end

    return SUCCEED
end

# GEOMETRY

# PORT: decorate.c geometryWindowDecorator
@pce function geometryWindowDecorator(
    dw::WindowDecorator, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    geometryWindow(dw, x, y, w, h)
    sendPCE(dw, NAME_rearrange)

    return SUCCEED
end

# PORT: decorate.c requestGeometryWindowDecorator
@pce function requestGeometryWindowDecorator(
    dw::WindowDecorator, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    lm, tm = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)  # margins we need
    rm, bm = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

    compute_margins_window_decorator(dw, lm, tm, rm, bm)

    nw = isDefault(w) ? w : add(w, add(lm[], rm[]))
    nh = isDefault(h) ? h : add(h, add(tm[], bm[]))

    if notNil(dw.tile)
        setTile(dw.tile, DEFAULT, DEFAULT, nw, nh)
        notNil(dw.frame) && sendPCE(dw.frame, NAME_fit)
    else
        geometryWindowDecorator(dw, x, y, nw, nh)
    end

    return SUCCEED
end

# PORT: decorate.c resizeWindowDecorator
@pce function resizeWindowDecorator(dw::WindowDecorator)::status
    resizeWindow(dw)
    resizeWindow(dw.window)

    return SUCCEED
end

# COMMUNICATION

# PORT: decorate.c displayedWindowDecorator
@pce function displayedWindowDecorator(dw::WindowDecorator, val::BoolObj)::status
    displayedGraphical(dw, val)
    return DisplayedGraphical(dw.window, val)
end

# PORT: decorate.c ComputeDesiredSizeWindowDecorator
@pce function ComputeDesiredSizeWindowDecorator(dw::WindowDecorator)::status
    return sendPCE(dw.window, NAME_ComputeDesiredSize)
end

# PORT: decorate.c layoutDialogWindowDecorator
@pce function layoutDialogWindowDecorator(
    d::Device, gap::Size, bb::Size, border::Size
)::status
    return SUCCEED
end

# WINDOW LABEL

# PORT: decorate.c label_markup
"""
The label is displayed by a markup_text. If the format is a markup, the label is a markup
with escaped arguments. Otherwise the formatted text is escaped, see escapedMarkupString().
"""
@pce function label_markup(
    fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::Union{Nothing, CharArray}
    if instanceOfObject(fmt, GD.ClassMarkup)
        av = Vector{PceAny}(nothing, argc + 1)

        av[1] = fmt
        copyArgs(argc, argv, @view av[2:end])
        return newObjectv(GD.ClassMarkup, argc + 1, av)
    else
        tmp = PceString()

        str_writefv(tmp, fmt, argc, argv) || return nothing
        ca = StringToScratchCharArray(tmp)
        rc = escapedMarkupString(ca)
        doneScratchCharArray(ca)
        str_unalloc(tmp)

        return rc
    end
end

# PORT: decorate.c labelWindowDecorator
@pce function labelWindowDecorator(
    dw::WindowDecorator, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    if isNil(fmt)
        freeObject(dw.label_text)
        @assign dw label_text NIL
    else
        markup = label_markup(fmt, argc, argv)
        markup === nothing && return FAIL

        if isNil(dw.label_text)
            font = getClassVariableValueObject(dw, NAME_labelFont)

            @assign dw label_text newObject(GD.ClassMarkupText, markup, dw.area.w, font)
            sendPCE(dw.label_text, NAME_ellipsize, NAME_end)
            displayDevice(dw, dw.label_text, DEFAULT)
        else
            @TRY sendPCE(dw.label_text, NAME_markup, markup)
        end
    end

    sendPCE(dw, NAME_rearrange)
    return SUCCEED
end

# PORT: decorate.c getLabelWindowDecorator
"A label that is a markup is returned as is, other labels as their text."
@pce function getLabelWindowDecorator(dw::WindowDecorator)::Union{Nothing, CharArray}
    if notNil(dw.label_text)
        markup = dw.label_text.markup

        instanceOfObject(markup, GD.ClassMarkup) && return markup
        return getPCE(dw.label_text, NAME_text)
    end

    return nothing
end

# PORT: decorate.c getUserWindowWindowDecorator
@pce function getUserWindowWindowDecorator(dw::WindowDecorator)::Union{Nothing, PceWindow}
    notNil(dw.window) && return dw.window

    return dw
end

# CLASS DECLARATION

# Type declarations

# PORT: decorate.c T_label as T_label_decorate
const T_label_decorate = ["format=char_array*", "argument=any ..."]

# PORT: decorate.c T_showScrollBar as T_showScrollBar_decorate
const T_showScrollBar_decorate = ["show=[bool]", "which=[scroll_bar]"]

# PORT: decorate.c T_layout as T_layout_decorate
const T_layout_decorate = ["gap=[size]", "size=[size]", "border=[size]"]

# PORT: decorate.c T_initialise as T_initialise_decorate
const T_initialise_decorate = [
    "window=window", "scrollbars=[{none,vertical,horizontal,both}]", "label=[char_array]"
]

# PORT: decorate.c T_xADintD_yADintD_widthADintD_heightADintD as T_xADintD_yADintD_widthADintD_heightADintD_decorate
const T_xADintD_yADintD_widthADintD_heightADintD_decorate = [
    "x=[int]", "y=[int]", "width=[int]", "height=[int]"
]

# Instance Variables

# PORT: decorate.c var_windowDecorator
const var_windowDecorator = vardecl[
    IV(NAME_window, "window", IV_GET, NAME_client, "Decorated window"),
    IV(
        NAME_horizontalScrollbar, "scroll_bar*", IV_GET,
        NAME_scroll, "Scrollbar for X-direction"
    ),
    IV(
        NAME_verticalScrollbar, "scroll_bar*", IV_GET,
        NAME_scroll, "Scrollbar for Y-direction"
    ),
    IV(
        NAME_labelText, "markup_text*", IV_GET,
        NAME_label, "Markup text object to display label"
    )
]

# Send Methods

# PORT: decorate.c send_windowDecorator
const send_windowDecorator = senddecl[
    SM(
        NAME_displayed, 1, "bool", displayedWindowDecorator,
        DEFAULT, "(Un)display window.  Take care of <-window"
    ),
    SM(
        NAME_geometry,
        4,
        T_xADintD_yADintD_widthADintD_heightADintD_decorate,
        geometryWindowDecorator,
        DEFAULT, "Update internals"
    ),
    SM(
        NAME_initialise, 3, T_initialise_decorate, initialiseWindowDecorator,
        DEFAULT, "Create decoration for window"
    ),
    SM(
        NAME_requestGeometry,
        4,
        T_xADintD_yADintD_widthADintD_heightADintD_decorate,
        requestGeometryWindowDecorator,
        DEFAULT, "Handle window geometry request"
    ),
    SM(NAME_compute, 0, nothing, computeWindowDecorator, NAME_update, "Recompute window"),
    SM(
        NAME_resize, 0, nothing, resizeWindowDecorator,
        DEFAULT, "Also `window ->resize' <-window"
    ),
    SM(
        NAME_unlink, 0, nothing, unlinkWindowDecorator,
        DEFAULT, "Make sure <-window is destroyed"
    ),
    SM(
        NAME_label, 2, T_label_decorate, labelWindowDecorator,
        NAME_label, "Define window-level label"
    ),
    SM(
        NAME_ComputeDesiredSize, 0, nothing, ComputeDesiredSizeWindowDecorator,
        NAME_layout, "Compute the desired size (delegate to <-window)"
    ),
    SM(
        NAME_layoutDialog, 3, T_layout_decorate, layoutDialogWindowDecorator,
        NAME_layout, "(Re)compute layout of dialog_items (ignore)"
    ),
    SM(
        NAME_rearrange, 0, nothing, rearrangeWindowDecorator,
        NAME_layout, "Rearrange <-window, <-scrollbars and <-label_text"
    ),
    SM(
        NAME_horizontalScrollbar, 1, "bool", horizontalScrollbarWindowDecorator,
        NAME_scroll, "Attach/detach horizontal scrollbar"
    ),
    SM(
        NAME_scrollbars, 1, "{none,horizontal,vertical,both}", scrollbarsWindowDecorator,
        NAME_scroll, "Set/remove scrollbars"
    ),
    SM(
        NAME_verticalScrollbar, 1, "bool", verticalScrollbarWindowDecorator,
        NAME_scroll, "Attach/detach horizontal scrollbar"
    ),
    SM(
        NAME_showScrollBar, 2, T_showScrollBar_decorate, showScrollBarWindowDecodaror,
        NAME_scroll, "Control visibility of the indicated scroll_bar"
    )
]

# Get Methods

# PORT: decorate.c get_windowDecorator
const get_windowDecorator = getdecl[
    GM(
        NAME_label, 0, "char_array", nothing, getLabelWindowDecorator,
        NAME_label, "Currently displayed label"
    ),
    GM(
        NAME_scrollbars,
        0,
        "{none,horizontal,vertical,both}",
        nothing,
        getScrollbarsWindowDecorator,
        NAME_scroll, "Available scrollbars"
    ),
    GM(
        NAME_userWindow, 0, "window", nothing, getUserWindowWindowDecorator,
        NAME_client, "The window decorated or myself"
    )
]

# Resources

# PORT: decorate.c rc_windowDecorator
const rc_windowDecorator = classvardecl[
    RC(NAME_border, "int", "0", "Distance between outside and inside"),
    RC(NAME_labelFont, "font", "label", "Font to display label"),
    RC(NAME_pen, "int", "0", "Thickness of outside line"),
    RC(NAME_background, RC_REFINE, "@_dialog_bg", nothing)
]

# Class Declaration

# PORT: decorate.c windowDecorator_termnames
const windowDecorator_termnames = [NAME_window]

# PORT: decorate.c windowDecorator_decls
const windowDecorator_decls = ClassDecl(
    var_windowDecorator, send_windowDecorator, get_windowDecorator, rc_windowDecorator, 1,
    windowDecorator_termnames
)

# PORT: decorate.c makeClassWindowDecorator
@pce function makeClassWindowDecorator(class::Class)::status
    return declareClass(class, windowDecorator_decls)
end
