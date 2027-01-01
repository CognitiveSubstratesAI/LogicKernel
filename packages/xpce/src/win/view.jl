# UPSTREAM: swipl-devel packages/xpce/src/win/view.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: view.c initialiseView
@pce function initialiseView(
    v::View, name::Name, size::Size, display::DisplayObj, editor::Editor
)::status
    e::PceAny = editor

    if isDefault(editor)
        if isDefault(size)
            s2 = getClassVariableValueObject(v, NAME_size)
            if s2 !== nothing
                size = Size(newObject(GD.ClassSize, Size(s2).w, Size(s2).h))
            end
        end

        e = getPCE(v, NAME_createEditor, size)
        e === nothing && return FAIL
    end

    initialiseWindow(v, name, getSizeGraphical(e), display)

    return sendPCE(v, NAME_editor, e)
end

# PORT: view.c unlinkView
@pce function unlinkView(v::View)::status
    e = v.editor

    unlinkWindow(v)
    @assign v editor NIL
    freeObject(e)

    return SUCCEED
end

# PORT: view.c editorView
@pce function editorView(v::View, editor::Editor)::status
    if notNil(v.editor)
        @assign v editor NIL
        sendPCE(v.editor, NAME_destroy)
    end

    @assign v editor editor

    sendPCE(editor, NAME_focusBorder, OFF) # the window is the frame
    sendPCE(editor, NAME_set, ZERO, ZERO)
    sendPCE(v, NAME_display, editor)
    sendPCE(v, NAME_resizeMessage, newObject(GD.ClassMessage, editor, NAME_Size, Arg(2)))
    @assign v keyboard_focus editor

    return SUCCEED
end

# PORT: view.c getCreateEditorView
@pce function getCreateEditorView(v::View, size::Size)::Union{Nothing, Editor}
    w::PceInt = DEFAULT
    h::PceInt = DEFAULT

    if notDefault(size)
        w = size.w
        h = size.h
    end

    e = newObject(GD.ClassEditor, DEFAULT, w, h)
    if e !== nothing
        f = getClassVariableValueObject(v, NAME_font)

        f !== nothing && sendPCE(e, NAME_font, f)

        return e
    end

    return nothing
end

# PORT: view.c getSelectionView
@pce function getSelectionView(v::View)::Union{Nothing, Point}
    return getSelectionEditor(v.editor)
end

# PORT: view.c requestGeometryView
@pce function requestGeometryView(
    v::View, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    e = v.editor

    notDefault(w) && (w = mul(w, getExFont(e.font)))
    notDefault(h) && (h = mul(h, getHeightFont(e.font)))

    return requestGeometryWindow(v, x, y, w, h)
end

# OVERRULE

# PORT: view.c clearView
@pce function clearView(v::View)::status
    return clearEditor(v.editor)
end

# PORT: view.c selectionView
@pce function selectionView(v::View, from::PceInt, to::PceInt, status_::Name)::status
    return selectionEditor(v.editor, from, to, status_)
end

# PORT: view.c getSelectedView
@pce function getSelectedView(v::View)::Union{Nothing, StringObj}
    return getSelectedEditor(v.editor)
end

# PORT: view.c normaliseView
@pce function normaliseView(v::View, from::PceInt, to::PceInt)::status
    return normaliseEditor(v.editor, from, to)
end

# PORT: view.c scrollToView
@pce function scrollToView(v::View, index::PceInt, screenline::PceInt)::status
    return scrollToEditor(v.editor, index, screenline)
end

# PORT: view.c scrollVerticalView
@pce function scrollVerticalView(v::View, dir::Name, unit::Name, amount::PceInt)::status
    return scrollVerticalEditor(v.editor, dir, unit, amount)
end

# PORT: view.c formatView
@pce function formatView(
    v::View, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    return formatEditor(v.editor, fmt, argc, argv)
end

# PORT: view.c backgroundView
@pce function backgroundView(v::View, bg::PceAny)::status
    return backgroundEditor(v.editor, bg)
end

# PORT: view.c colourView
@pce function colourView(v::View, c::PceAny)::status
    return colourEditor(v.editor, c)
end

# CLASS DECLARATION

# Type declarations

# PORT: view.c T_format as T_format_view
const T_format_view = ["char_array", "any ..."]

# PORT: view.c T_fromAint_toAint as T_fromAint_toAint_view
const T_fromAint_toAint_view = ["from=int", "to=int"]

# PORT: view.c T_initialise as T_initialise_view
const T_initialise_view = [
    "label=[name]", "size=[size]", "display=[display]", "editor=[editor]"
]

# PORT: view.c T_requestGeometry as T_requestGeometry_view
const T_requestGeometry_view = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: view.c T_selection as T_selection_view
const T_selection_view = [
    "mark=[int]", "caret=[int]", "status=[{active,inactive,highlight}]"
]

# PORT: view.c T_scrollTo as T_scrollTo_view
const T_scrollTo_view = ["index=[int]", "screenline=[int]"]

# PORT: view.c T_scrollVertical as T_scrollVertical_view
const T_scrollVertical_view = [
    "direction={forwards,backwards,goto}", "unit={file,page,line}", "amount=int"
]

# Instance Variables

# PORT: view.c var_view
const var_view = vardecl[
    IV(NAME_editor, "editor", IV_GET, NAME_delegate, "Editor displayed")
]

# Send Methods

# PORT: view.c send_view
const send_view = senddecl[
    SM(NAME_editor, 1, "editor", editorView, DEFAULT, "Associate editor with view"),
    SM(
        NAME_initialise, 4, T_initialise_view, initialiseView,
        DEFAULT, "Create from label, size, display and editor"
    ),
    SM(
        NAME_requestGeometry, 4, T_requestGeometry_view, requestGeometryView,
        DEFAULT, "Map size to character units"
    ),
    SM(NAME_unlink, 0, nothing, unlinkView, DEFAULT, "Unlink the editor"),
    SM(NAME_clear, 0, nothing, clearView, NAME_delete, "Overrule window behaviour"),
    SM(
        NAME_format, 2, T_format_view, formatView,
        NAME_format, "Formatted insert (see `string->format')"
    ),
    SM(
        NAME_normalise, 2, T_fromAint_toAint_view, normaliseView,
        NAME_scroll, "Overrule window behaviour"
    ),
    SM(
        NAME_scrollTo, 2, T_scrollTo_view, scrollToView,
        NAME_scroll, "Overrule window behaviour"
    ),
    SM(
        NAME_scrollVertical, 3, T_scrollVertical_view, scrollVerticalView,
        NAME_scroll, "Trap scroll_bar request"
    ),
    SM(
        NAME_selection, 3, T_selection_view, selectionView,
        NAME_selection, "Overrule window behaviour"
    ),
    SM(
        NAME_background, 1, "colour", backgroundView,
        NAME_appearance, "Backround for the window"
    ),
    SM(
        NAME_colour, 1, "colour", colourView,
        NAME_appearance, "Foreground colour for the text"
    )
]

# Get Methods

# PORT: view.c get_view
const get_view = getdecl[
    GM(
        NAME_createEditor, 1, "editor", "size=[size]", getCreateEditorView,
        NAME_create, "Create the editor of the view"
    ),
    GM(
        NAME_selected, 0, "string", nothing, getSelectedView,
        NAME_selection, "New string with contents of selection"
    ),
    GM(
        NAME_selection, 0, "point", nothing, getSelectionView,
        NAME_selection, "New point with start and end of selection"
    )
]

# Resources

# PORT: view.c rc_view
const rc_view = classvardecl[
    RC(NAME_pen, "int", "0", "Pen (done by <-editor)"),
    RC(NAME_size, "size", "size(80,20)", "Default size in `characters x lines'"),
    RC(NAME_background, RC_REFINE, "@_dialog_bg", nothing)
]

# Class Declaration

# PORT: view.c view_termnames
const view_termnames = [NAME_name]

# PORT: view.c view_decls
const view_decls = ClassDecl(var_view, send_view, get_view, rc_view, 1, view_termnames)

# PORT: view.c makeClassView
@pce function makeClassView(class::Class)::status
    declareClass(class, view_decls)
    prependDelegateClass(class, NAME_editor)

    return SUCCEED
end
