# UPSTREAM: swipl-devel packages/xpce/src/men/label.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# A selection that is a markup is laid out by Pango.  See class markup and r_markup().  The
# text_size_label() and draw_text_label() get the text of the selection, possibly made into one
# line.

# PORT: label.c markup_spec_label
"C fills the `markup_spec` its caller declares; here it is made."
@pce function markup_spec_label(lb::Label, markup::CharArray)::markup_spec
    return markup_spec(
        markup,
        lb.font,
        0.0,                           # width
        NAME_left,                     # alignment
        false,                         # justify
        NAME_none,                     # ellipsize
        0.0,                           # line_spacing
        lb.active != ON,               # inactive
        0                              # accelerator
    )
end

# PORT: label.c text_size_label
@pce function text_size_label(lb::Label, s::PceString, w::Ref{Int}, h::Ref{Int})::Nothing
    if instanceOfObject(lb.selection, GD.ClassMarkup)
        ca = StringToScratchCharArray(s)
        mw, mh = Ref(0.0), Ref(0.0)

        m = markup_spec_label(lb, ca)
        r_markup_extents(m, mw, mh)
        doneScratchCharArray(ca)
        w[] = unsafe_trunc(Int, mw[])
        h[] = unsafe_trunc(Int, mh[])
    else
        str_size(s, lb.font, w, h)
    end
end

# PORT: label.c draw_text_label
@pce function draw_text_label(
    lb::Label, s::PceString, x::Int, y::Int, w::Int, h::Int
)::Nothing
    if instanceOfObject(lb.selection, GD.ClassMarkup)
        ca = StringToScratchCharArray(s)

        m = markup_spec_label(lb, ca)
        r_markup(m, x, y)
        doneScratchCharArray(ca)
    else
        str_label(
            s, 0, lb.font, x, y, w, h, NAME_left, NAME_top,
            lb.active == ON ? 0 : LABEL_INACTIVE
        )
    end
end

# PORT: label.c initialiseLabel
@pce function initialiseLabel(
    lb::Label, name::Name, selection::PceAny, font::FontObj
)::status
    isDefault(name) && (name = NAME_reporter)
    isDefault(selection) && (selection = NAME_)

    createDialogItem(lb, name)

    notDefault(font) && @assign lb font font
    selectionLabel(lb, selection)
    @assign lb width DEFAULT
    @assign lb wrap NAME_extend

    return requestComputeGraphical(lb, DEFAULT)
end

# PORT: label.c RedrawAreaLabel
@pce function RedrawAreaLabel(lb::Label, a::Area)::status
    z = lb.elevation
    preview = lb.status == NAME_preview && notNil(lb.message)
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(lb, rx, ry, rw, rh)
    x, y, w, h = rx[], ry[], rw[], rh[]

    notNil(z) && r_3d_box(x, y, w, h, 0, z, !preview)

    x += valInt(lb.border)
    y += valInt(lb.border)
    w -= 2 * valInt(lb.border)
    h -= 2 * valInt(lb.border)

    lb.wrap == NAME_clip && d_clip(x, y, w, h)

    if instanceOfObject(lb.selection, GD.ClassCharArray)
        s = CharArray(lb.selection).data

        notNil(z) && (x += div(valInt(getAvgCharWidthFont(lb.font)), 2))

        if lb.wrap == NAME_clip
            buf = LocalString(s.s_iswide, s.s_size + 1)

            str_one_line(buf, s)
            draw_text_label(lb, buf, x, y, w, h)
        else
            draw_text_label(lb, s, x, y, w, h)
        end
    else                               # instanceOfObject(lb.selection, GD.ClassImage)
        image = Image(lb.selection)

        r_image(image, 0, 0, x, y, w, h)
    end

    lb.wrap == NAME_clip && d_clip_done()

    preview && isNil(z) && r_complement(x, y, w, h)

    return RedrawAreaGraphical(lb, a)
end

# PORT: label.c eventLabel
@pce function eventLabel(lb::Label, ev::EventObj)::status
    eventDialogItem(lb, ev) && return SUCCEED

    if notNil(lb.message) && lb.active == ON
        makeButtonGesture()

        return eventGesture(GD.GESTURE_button, ev)
    end

    return FAIL
end

# PORT: label.c executeLabel
@pce function executeLabel(lb::Label)::status
    if notNil(lb.message) && notDefault(lb.message)
        statusLabel(lb, NAME_execute)
        forwardReceiverCode(lb.message, lb)
        isFreedObj(lb) || statusLabel(lb, NAME_inactive)
    end

    return SUCCEED
end

# PORT: label.c statusLabel
@pce function statusLabel(lb::Label, stat::Name)::status
    if stat != lb.status
        oldstat = lb.status

        @assign lb status stat

        if oldstat == NAME_preview || stat == NAME_preview
            changedDialogItem(lb)
        end
    end

    return SUCCEED
end

# PORT: label.c computeLabel
@pce function computeLabel(lb::Label)::status
    if notNil(lb.request_compute)
        @TRY obtainClassVariablesObject(lb)
        b = valInt(lb.border)
        notNil(lb.elevation) && (b += abs(valInt(lb.elevation.height)))

        if instanceOfObject(lb.selection, GD.ClassCharArray)
            s = CharArray(lb.selection).data
            ex = valInt(getAvgCharWidthFont(lb.font))
            rw, rh = Ref(0), Ref(0)

            if lb.wrap == NAME_clip
                buf = LocalString(s.s_iswide, s.s_size + 1)

                str_one_line(buf, s)
                text_size_label(lb, buf, rw, rh)
            else
                text_size_label(lb, s, rw, rh)
            end
            w, h = rw[], rh[]
            w += ex

            if notDefault(lb.width)
                minw = valInt(lb.width) - 2 * b
            else
                minw = (valInt(lb.length) + 1) * ex
            end

            w = max(w, minw)
        else                           # instanceOfObject(lb.selection, GD.ClassImage)
            image = Image(lb.selection)

            w = valInt(image.size.w)
            h = valInt(image.size.h)
            if notDefault(lb.width)
                iw = valInt(lb.width) - 2 * b

                h = div(h * iw + div(w, 2), w)
                w = iw
            end
        end

        w += 2 * b
        h += 2 * b

        @CHANGING_GRAPHICAL lb begin
            area = lb.area
            @assign area w toInt(w)
            @assign area h toInt(h)
            changedEntireImageGraphical(lb)
        end

        @assign lb request_compute NIL
    end

    return SUCCEED
end

# PORT: label.c getReferenceLabel
@pce function getReferenceLabel(lb::Label)::Union{Nothing, Point}
    ref::PceAny = getReferenceDialogItem(lb)

    if ref === nothing
        if instanceOfObject(lb.selection, GD.ClassCharArray)
            ref = answerObject(GD.ClassPoint, ZERO, getAscentFont(lb.font))
        else
            ref = answerObject(GD.ClassPoint, ZERO, lb.area.h)
        end
    end

    return ref
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: label.c selectionLabel
@pce function selectionLabel(lb::Label, selection::PceAny)::status
    if lb.selection != selection
        @assign lb selection selection
        requestComputeGraphical(lb, DEFAULT)
    end

    return SUCCEED
end

# PORT: label.c clearLabel
@pce function clearLabel(lb::Label)::status
    return selectionLabel(lb, NAME_)
end

# PORT: label.c format_text
"Format a string.  If the format is a markup, so is the result."
@pce function format_text(
    fm::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::Union{Nothing, StringObj}
    av = Vector{PceAny}(nothing, argc + 1)

    av[1] = fm
    copyArgs(argc, argv, @view av[2:end])

    return newObjectv(
        instanceOfObject(fm, GD.ClassMarkup) ? GD.ClassMarkup : GD.ClassString,
        argc + 1, av
    )
end

# PORT: label.c formatLabel
@pce function formatLabel(
    lb::Label, fm::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    str = format_text(fm, argc, argv)
    str === nothing && return FAIL
    return selectionLabel(lb, str)
end

# PORT: label.c fontLabel
@pce function fontLabel(lb::Label, font::FontObj)::status
    if lb.font != font
        @assign lb font font
        requestComputeGraphical(lb, DEFAULT)
    end

    return SUCCEED
end

# PORT: label.c wrapLabel
@pce function wrapLabel(lb::Label, wrap::Name)::status
    return assignGraphical(lb, NAME_wrap, wrap)
end

# PORT: label.c lengthLabel
@pce function lengthLabel(lb::Label, length::PceInt)::status
    return assignGraphical(lb, NAME_length, length)
end

# PORT: label.c widthLabel
@pce function widthLabel(lb::Label, w::PceInt)::status
    return assignGraphical(lb, NAME_width, w)
end

# PORT: label.c geometryLabel
@pce function geometryLabel(
    lb::Label, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    notDefault(w) && valInt(w) > 0 && @assign lb width w

    return geometryGraphical(lb, x, y, w, h)
end

# PORT: label.c borderLabel
@pce function borderLabel(lb::Label, border::PceInt)::status
    return assignGraphical(lb, NAME_border, border)
end

# PORT: label.c elevationLabel
@pce function elevationLabel(lb::Label, e::Elevation)::status
    return assignGraphical(lb, NAME_elevation, e)
end

# PORT: label.c catchAllLabelv
@pce function catchAllLabelv(
    lb::Label, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    if hasSendMethodObject(lb.selection, selector)
        rval = sendv(lb.selection, selector, argc, argv)

        rval && requestComputeGraphical(lb, DEFAULT)

        return rval
    elseif instanceOfObject(lb.selection, GD.ClassCharArray) &&
        getSendMethodClass(GD.ClassString, selector) !== nothing
        @assign lb selection newObject(GD.ClassString, GD.name_procent_s, lb.selection)
        rval = sendv(lb.selection, selector, argc, argv)
        rval && requestComputeGraphical(lb, DEFAULT)

        return rval
    end

    return errorPce(lb, NAME_noBehaviour, CtoName("->"), selector)
end

# PORT: label.c reportLabel
@pce function reportLabel(
    lb::Label, kind::Name, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    isDefault(fmt) && (fmt = CharArray(kind == NAME_done ? NAME_done : CtoName("")))

    if kind == NAME_done
        if instanceOfObject(lb.selection, GD.ClassCharArray)
            sel = CharArray(lb.selection)
            s = sel.data
            space = s.s_size > 0 && str_fetch(s, s.s_size - 1) == UInt32(' ')

            str = format_text(fmt, argc, argv)
            str === nothing && return FAIL
            class =
                if instanceOfObject(sel, GD.ClassMarkup) ||
                    instanceOfObject(str, GD.ClassMarkup)
                    GD.ClassMarkup
                else
                    GD.ClassString
                end
            t = newObject(class, CtoName(space ? "%s%s" : "%s %s"), sel, str)
            doneObject(str)
            t === nothing && return FAIL

            selectionLabel(lb, t)
        else
            @TRY formatLabel(lb, fmt, argc, argv)
        end
    else
        @TRY formatLabel(lb, fmt, argc, argv)

        if kind == NAME_error || kind == NAME_warning
            alertReporteeVisual(lb)
        end
    end

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: label.c T_initialise as T_initialise_label
const T_initialise_label = ["name=[name]", "selection=[string|image]", "font=[font]"]
# PORT: label.c T_format as T_format_label
const T_format_label = ["format=char_array", "argument=any ..."]
# PORT: label.c T_catchAll as T_catchAll_label
const T_catchAll_label = ["name", "unchecked ..."]
# PORT: label.c T_geometry as T_geometry_label
const T_geometry_label = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# Instance Variables

# PORT: label.c var_label
const var_label = vardecl[
    SV(
        NAME_font, "font", IV_GET | IV_STORE, fontLabel,
        NAME_appearance, "Font for selection"
    ),
    SV(
        NAME_wrap, "{extend,clip}", IV_GET | IV_STORE, wrapLabel,
        NAME_appearance, "How to handle long text"
    ),
    SV(
        NAME_length, "0..", IV_GET | IV_STORE, lengthLabel,
        NAME_area, "Length in characters (with text)"
    ),
    SV(NAME_width, "[0..]", IV_NONE | IV_STORE, widthLabel, NAME_area, "Width in pixels"),
    SV(
        NAME_selection, "char_array|image", IV_GET | IV_STORE, selectionLabel,
        NAME_selection, "Text or image displayed"
    ),
    SV(
        NAME_border, "0..", IV_GET | IV_STORE, borderLabel,
        NAME_appearance, "Space around the image"
    ),
    SV(
        NAME_elevation, "elevation*", IV_GET | IV_STORE, elevationLabel,
        NAME_appearance, "3D-Elevation of the area"
    )
]

# Send Methods

# PORT: label.c send_label
const send_label = senddecl[
    SM(NAME_compute, 0, nothing, computeLabel, DEFAULT, "Recompute layout"),
    SM(
        NAME_status, 1, "{inactive,active,preview,execute}", statusLabel,
        DEFAULT, "Status for event-processing"
    ),
    SM(NAME_event, 1, "event", eventLabel, DEFAULT, "Act as button if <-message not @nil"),
    SM(
        NAME_initialise, 3, T_initialise_label, initialiseLabel,
        DEFAULT, "Create from name, selection and font"
    ),
    SM(
        NAME_geometry, 4, T_geometry_label, geometryLabel,
        DEFAULT, "Resize, sets ->width if not @default"
    ),
    SM(
        NAME_catchAll, 2, T_catchAll_label, catchAllLabelv,
        NAME_delegate, "Delegate to <->selection"
    ),
    SM(
        NAME_execute, 0, nothing, executeLabel,
        NAME_execute, "Execute associated message"
    ),
    SM(
        NAME_format, 2, T_format_label, formatLabel,
        NAME_format, "Create string from format and make it the selection"
    ),
    SM(NAME_report, 3, T_report, reportLabel, NAME_report, "Report message"),
    SM(
        NAME_clear, 0, nothing, clearLabel,
        NAME_selection, "Equivalent to ->selection: ''"
    )
]

# Get Methods

# PORT: label.c get_label
const get_label = getdecl[
    GM(
    NAME_reference, 0, "point", nothing, getReferenceLabel,
    DEFAULT, "Baseline or bottom (image)"
),
]

# Resources

# PORT: label.c rc_label
const rc_label = classvardecl[
    RC(NAME_border, "0..", "1", "Space around image/string"),
    RC(NAME_font, "font", "normal", "Default font for selection"),
    RC(NAME_length, "int", "25", "Default length in characters"),
    RC(NAME_elevation, RC_REFINE, "@nil", nothing)
]

# Class Declaration

# PORT: label.c label_termnames
const label_termnames = [NAME_name, NAME_selection, NAME_font]

# PORT: label.c label_decls
const label_decls = ClassDecl(
    var_label, send_label, get_label, rc_label, 3, label_termnames
)

# PORT: label.c makeClassLabel
@pce function makeClassLabel(class::Class)::status
    declareClass(class, label_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaLabel))

    return SUCCEED
end
