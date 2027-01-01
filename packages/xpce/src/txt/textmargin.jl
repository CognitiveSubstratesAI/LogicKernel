# UPSTREAM: swipl-devel packages/xpce/src/txt/textmargin.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: textmargin.c X_MARGIN
const X_MARGIN = 3                  # Space from the border

mutable struct textmargin_state
    margin_x::Int                   # RedrawAreaTextMargin() sets them for paint_fragment()
    margin_y::Int
end
const S_textmargin = textmargin_state(0, 0)

# PORT: textmargin.c initialiseTextMargin
@pce function initialiseTextMargin(m::TextMargin, e::Editor, w::PceInt, h::PceInt)::status
    initialiseGraphical(m, ZERO, ZERO, w, h)
    @assign m editor e
    @assign m background getClassVariableValueObject(m, NAME_background)
    @assign m gap newObject(GD.ClassSize)
    copySize(m.gap, getClassVariableValueObject(m, NAME_gap))

    isize = getClassVariableValueObject(m, NAME_iconSize)
    if isize !== nothing && instanceOfObject(isize, GD.ClassSize)
        @assign m icon_size newObject(GD.ClassSize)
        copySize(m.icon_size, isize)
    end

    return SUCCEED
end

# PORT: textmargin.c fragment_style
@pce function fragment_style(m::TextMargin, f::Fragment)::Style
    a = getMemberSheet(m.editor.styles, f.style)

    return a === nothing ? NIL : a.value
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: textmargin.c icon_size as icon_size_textmargin
@pce function icon_size_textmargin(
    m::TextMargin, icon::Image, w::Ref{Int}, h::Ref{Int}
)::Nothing
    iw = valInt(icon.size.w)
    ih = valInt(icon.size.h)

    if isNil(m.icon_size)
        w[] = iw
        h[] = ih
    else
        mw = valNum(m.icon_size.w)
        mh = valNum(m.icon_size.h)

        f = min(mw / max(mw, iw), mh / max(mh, ih))
        w[] = trunc(Int, iw * f)
        h[] = trunc(Int, ih * f)
    end
end

# PORT: textmargin.c paint_fragment
@pce function paint_fragment(
    m::TextMargin, x::Int, y::Int, fragment::Fragment, ctx::PceAny
)::status
    s = fragment_style(m, fragment)

    if notNil(s) && notNil(s.icon)
        icon = s.icon
        w, h = Ref(0), Ref(0)

        x += S_textmargin.margin_x
        y += S_textmargin.margin_y
        icon_size_textmargin(m, icon, w, h)

        r_image(icon, 0, 0, x, y, w[], h[])
        if m.editor.selected_fragment == fragment
            r_complement(x, y, w[], h[])
        end
    end

    return SUCCEED
end

# PORT: textmargin.c RedrawAreaTextMargin
@pce function RedrawAreaTextMargin(m::TextMargin, a::Area)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)
    z = getClassVariableValueObject(m, NAME_elevation)

    initialiseDeviceGraphical(m, x, y, w, h)

    S_textmargin.margin_x = x[]
    S_textmargin.margin_y = y[]

    obg = r_background(m.background)
    r_clear(x[], y[], w[], h[])
    if z !== nothing && notNil(z)
        r_3d_box(x[], y[], w[], h[], 0, z, false)
    else
        r_thickness(valNum(m.pen))
        r_dash(m.texture)
        r_box(x[], y[], w[], h[], 0, NIL)
    end

    scan_fragment_icons(m, paint_fragment, NAME_forSome, NIL)
    RedrawAreaGraphical(m, a)
    r_background(obg)

    return SUCCEED
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: textmargin.c gapTextMargin
@pce function gapTextMargin(m::TextMargin, size::Size)::status
    return assignGraphical(m, NAME_gap, size)
end

# PORT: textmargin.c iconSizeMargin
@pce function iconSizeMargin(m::TextMargin, size::Size)::status
    return assignGraphical(m, NAME_iconSize, size)
end

# PORT: textmargin.c backgroundTextMargin
@pce function backgroundTextMargin(m::TextMargin, bg::PceAny)::status
    return assignGraphical(m, NAME_background, bg)
end

# ── EVENT HANDLING ───────────────────────────────────────────────────────────────────────────────────────

# PORT: textmargin.c position as positionPCE
mutable struct positionPCE
    x::Int                          # Target X,Y
    y::Int
    icon_area::iarea                # Area of found icon
end

# PORT: textmargin.c find_fragment
@pce function find_fragment(
    m::TextMargin, x::Int, y::Int, fragment::Fragment, ctx::positionPCE
)::status
    s = fragment_style(m, fragment)
    pos = ctx

    if isNil(s) || isNil(s.icon)
        return FAIL
    end

    ex = pos.x
    ey = pos.y
    iw, ih = Ref(0), Ref(0)
    icon_size_textmargin(m, s.icon, iw, ih)
    if ex >= x && ey >= y && ex <= x + iw[] && ey <= y + ih[]
        pos.icon_area.x = x
        pos.icon_area.y = y
        pos.icon_area.w = iw[]
        pos.icon_area.h = ih[]
        return SUCCEED
    end

    return FAIL
end

# PORT: textmargin.c getFragmentTextMargin
@pce function getFragmentTextMargin(m::TextMargin, ev::EventObj)::PceAny
    ex, ey = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    if get_xy_event(ev, m, ON, ex, ey)
        pos = positionPCE(valInt(ex[]), valInt(ey[]), iarea())

        return scan_fragment_icons(m, find_fragment, NAME_find, pos)
    end

    return nothing
end

# PORT: textmargin.c scan_fragment_icons
"""
Scans through the fragment list associated with `m.editor` and calls `func(m, x, y, fragment, ctx)` for all fragments that start at some
displayed line. It assumes the lines of the text_image to be initialised. x and y are the x-y coordinate at which the top-left corner of
the icon associated with 'fragment' should be.

If how == NAME_forAll succeed if all succeed, fail on first failing function. NAME_find succeeds after the first that succeeded, fails
otherwise. NAME_forSome always succeeds. Only NAME_find returns a fragment; C's `(Fragment) SUCCEED` is ON here.
"""
@pce function scan_fragment_icons(
    m::TextMargin, func::Function, how::Name, ctx::Union{PceAny, positionPCE}
)::PceAny
    e = m.editor
    tb = e.text_buffer
    ti = e.text_image
    fragment = tb.first_fragment
    x = X_MARGIN
    y = -1000
    mw = valInt(m.area.w)
    line = 0
    lines = ti.map.length
    gw = valInt(m.gap.w)
    gh = valInt(m.gap.h)
    btm = -gh
    skip = ti.map.skip
    raw, rah = Ref(0), Ref(0)

    while notNil(fragment) && line < lines
        tl = ti.map.lines[line + skip + 1]

        while notNil(fragment) && fragment.start < tl.start
            fragment = fragment.next
        end
        @DEBUG NAME_fragment Cprintf(
            "Scanning line from %ld..%ld.  Fragment=%s\n", tl.start, tl.var"end",
            pp(fragment)
        )

        if btm + gh <= tl.y                            # open the icon-line
            y = tl.y
            x = X_MARGIN
            btm = tl.y
        end
        @DEBUG NAME_fragment Cprintf("tl->y = %d\n", tl.y)

        while notNil(fragment) && fragment.start < tl.var"end"
            s = fragment_style(m, fragment)

            if notNil(s) && notNil(s.icon)
                icon = s.icon

                @DEBUG NAME_fragment Cprintf("%s has icon %s\n", pp(fragment), pp(icon))
                icon_size_textmargin(m, icon, raw, rah)
                aw = raw[]
                ah = rah[]
                if x + aw > mw - X_MARGIN && aw <= mw - X_MARGIN
                    y = btm + gh                       # does not fit: next line
                    x = X_MARGIN
                    btm = y
                end
                if y == tl.y
                    iy = y + div(tl.h - ah, 2)
                else
                    iy = y
                end
                @DEBUG NAME_fragment Cprintf("Placing %s at %d,%d\n", pp(icon), x, iy)
                if equalName(how, NAME_forAll)
                    func(m, x, iy, fragment, ctx) || return nothing
                elseif equalName(how, NAME_forSome)
                    func(m, x, iy, fragment, ctx)
                elseif equalName(how, NAME_find)
                    func(m, x, iy, fragment, ctx) && return fragment
                end
                x += aw + gw
                if iy + ah > btm
                    btm = iy + ah
                end
            end
            fragment = fragment.next
        end
        line += 1
    end

    equalName(how, NAME_find) && return nothing

    return ON
end

# PORT: textmargin.c eventTextMargin
@pce function eventTextMargin(m::TextMargin, ev::EventObj)::status
    e = m.device

    isNil(e) && return FAIL

    if isAEvent(ev, NAME_locMove)
        c = getClassVariableValueObject(m, NAME_fragmentCursor)

        if c !== nothing && notNil(c)
            ex, ey = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

            if get_xy_event(ev, m, ON, ex, ey)
                pos = positionPCE(valInt(ex[]), valInt(ey[]), iarea())
                f = scan_fragment_icons(m, find_fragment, NAME_find, pos)

                f === nothing && (f = NIL)

                if f != m.armed
                    @assign m cursor (isNil(f) ? NIL : c)
                    @assign m armed f
                    if isNil(f)
                        sendPCE(e, NAME_hoverFragmentIcon, f)
                    else
                        a = tempObject(
                            GD.ClassArea,
                            toInt(pos.icon_area.x),
                            toInt(pos.icon_area.y),
                            toInt(pos.icon_area.w),
                            toInt(pos.icon_area.h)
                        )
                        sendPCE(e, NAME_hoverFragmentIcon, f, a)
                        considerPreserveObject(a)
                    end
                end
            end
        end
    elseif isAEvent(ev, NAME_areaExit) && notNil(m.armed)
        @assign m cursor NIL
        @assign m armed NIL
        sendPCE(e, NAME_hoverFragmentIcon, NIL)
    end

    if isAEvent(ev, NAME_msLeftUp) &&
        getMulticlickEvent(ev) == NAME_single &&
        valInt(getClickDisplacementEvent(ev)) < 5
        f = getFragmentTextMargin(m, ev)

        if f !== nothing
            sendPCE(e, NAME_selectedFragment, f)
        else
            sendPCE(e, NAME_selectedFragment, NIL)
        end

        return SUCCEED
    end

    return FAIL
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: textmargin.c T_initialise as T_initialise_textmargin
const T_initialise_textmargin = ["editor=editor", "width=int", "height=int"]

# Instance Variables

# PORT: textmargin.c var_textMargin
const var_textMargin = vardecl[
    IV(NAME_editor, "editor", IV_GET,
        NAME_storage, "Editor I'm part of"),
    SV(NAME_gap, "size", IV_GET | IV_STORE, gapTextMargin,
        NAME_layout, "Distance between icons in X and Y"),
    SV(NAME_iconSize, "size*", IV_GET | IV_STORE, iconSizeMargin,
        NAME_layout, "Scale icons to this size"),
    SV(NAME_background, "[colour]", IV_GET | IV_STORE, backgroundTextMargin,
        NAME_appearance, "Background colour"),
    IV(NAME_armed, "fragment*", IV_GET,
        NAME_event, "Icon of this fragment is hovered")
]

# Send Methods

# PORT: textmargin.c send_textMargin
const send_textMargin = senddecl[
    SM(NAME_initialise, 3, T_initialise_textmargin, initialiseTextMargin,
        DEFAULT, "Create from editor, width and height"),
    SM(NAME_event, 1, "event", eventTextMargin,
        NAME_event, "Handle fragment-selection")
]

# Get Methods

# PORT: textmargin.c get_textMargin
const get_textMargin = getdecl[
    GM(NAME_fragment, 1, "fragment", "event", getFragmentTextMargin,
    NAME_fragment, "Find the fragment at the event-position")
]

# Resources

# PORT: textmargin.c rc_textMargin
const rc_textMargin = classvardecl[
    RC(NAME_gap, "size", "size(5,2)",
        "Distance between icons in X and Y"),
    RC(NAME_iconSize, "size*", "size(16,16)",
        "Scale icons into this size"),
    RC(NAME_placement, "{left,right}", "left",
        "Placement relative to the image"),
    RC(NAME_elevation, "elevation*", "@nil",
        "Elevation from the background"),
    RC(NAME_background, "[colour]", "ui_margin_background",
        "Background colour for the text"),
    RC(NAME_fragmentCursor, "cursor*", "pointer",
        "Cursor when hovering a fragment")
]

# Class Declaration

# PORT: textmargin.c textMargin_termnames
const textMargin_termnames = [NAME_editor, NAME_width, NAME_height]

# PORT: textmargin.c textMargin_decls
const textMargin_decls = ClassDecl(
    var_textMargin, send_textMargin, get_textMargin, rc_textMargin, 3, textMargin_termnames
)

# PORT: textmargin.c makeClassTextMargin
@pce function makeClassTextMargin(class::Class)::status
    declareClass(class, textMargin_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaTextMargin))

    return SUCCEED
end
