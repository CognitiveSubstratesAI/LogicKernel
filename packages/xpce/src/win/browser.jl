# UPSTREAM: swipl-devel packages/xpce/src/win/browser.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: browser.c initialiseBrowser
@pce function initialiseBrowser(
    b::Browser, name::Name, size::Size, display::DisplayObj
)::status
    isDefault(size) && (size = Size(getClassVariableValueObject(b, NAME_size)))

    lb = newObject(GD.ClassListBrowser, DEFAULT, size.w, size.h)
    lb === nothing && return FAIL
    sendPCE(lb, NAME_pen, ZERO)            # leave to window
    sendPCE(lb, NAME_focusBorder, OFF)

    initialiseWindow(b, name, getSizeGraphical(lb), display)
    t = TileObj(getPCE(b, NAME_tile))
    @assign t horShrink ZERO
    @assign t horStretch ONE               # provide resizer

    @assign b list_browser lb

    sendPCE(lb, NAME_set, ZERO, ZERO)
    sendPCE(b, NAME_display, lb)
    sendPCE(b, NAME_resizeMessage, newObject(GD.ClassMessage, lb, NAME_Size, Arg(2)))
    @assign b keyboard_focus lb

    return SUCCEED
end

# PORT: browser.c unlinkBrowser
@pce function unlinkBrowser(b::Browser)::status
    lb = b.list_browser

    unlinkWindow(b)
    @assign b list_browser NIL
    freeObject(lb)

    return SUCCEED
end

# OVERRULE

# PORT: browser.c requestGeometryBrowser
@pce function requestGeometryBrowser(
    b::Browser, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    lb = b.list_browser

    # pushes upto window!
    return requestGeometryListBrowser(lb, x, y, w, h)
end

# PORT: browser.c getSelectionBrowser
@pce function getSelectionBrowser(b::Browser)::PceAny
    return getSelectionListBrowser(b.list_browser)
end

# PORT: browser.c selectionBrowser
@pce function selectionBrowser(b::Browser, obj::PceAny)::status
    return selectionListBrowser(b.list_browser, obj)
end

# PORT: browser.c selectedBrowser
@pce function selectedBrowser(b::Browser, obj::PceAny)::status
    return selectedListBrowser(b.list_browser, obj)
end

# PORT: browser.c scrollToBrowser
@pce function scrollToBrowser(b::Browser, line::PceInt)::status
    return scrollToListBrowser(b.list_browser, line)
end

# PORT: browser.c normaliseBrowser
@pce function normaliseBrowser(b::Browser, obj::PceAny)::status
    return normaliseListBrowser(b.list_browser, obj)
end

# PORT: browser.c typedBrowser
@pce function typedBrowser(b::Browser, id::EventId, delegate::BoolObj)::status
    delegate == ON && return typedWindow(b, id, delegate)

    return typedListBrowser(b.list_browser, id)
end

# PORT: browser.c clearBrowser
@pce function clearBrowser(b::Browser)::status
    return clearDict(b.list_browser.dict)
end

# PORT: browser.c cursorBrowser
@pce function cursorBrowser(b::Browser, cursor::CursorObj)::status
    return sendPCE(b.list_browser, NAME_cursor, cursor)
end

# PORT: browser.c popupBrowser
@pce function popupBrowser(b::Browser, pop::PopupObj)::status
    lb = b.list_browser
    @assign lb popup pop

    return SUCCEED
end

# PORT: browser.c getPopupBrowser
@pce function getPopupBrowser(b::Browser)::Union{Nothing, PopupObj}
    return b.list_browser.popup
end

# PORT: browser.c getMemberBrowser
@pce function getMemberBrowser(b::Browser, key::PceAny)::Union{Nothing, DictItem}
    return getMemberListBrowser(b.list_browser, key)
end

# PORT: browser.c getSizeBrowser
@pce function getSizeBrowser(b::Browser)::Union{Nothing, Size}
    return getSizeListBrowser(b.list_browser)
end

# PORT: browser.c backgroundBrowser
@pce function backgroundBrowser(b::Browser, bg::PceAny)::status
    return backgroundListBrowser(b.list_browser, bg)
end

# VISUAL

# PORT: browser.c getContainsBrowser
@pce function getContainsBrowser(b::Browser)::Union{Nothing, Chain}
    ch = addFixedGraphicalsWindow(b, getContainsListBrowser(b.list_browser))

    ch !== nothing && return ch
    return nothing
end

# CLASS DECLARATION

# Type declarations

# PORT: browser.c T_typed as T_typed_browser
const T_typed_browser = ["event|event_id", "delegate=[bool]"]

# PORT: browser.c T_initialise as T_initialise_browser
const T_initialise_browser = ["label=[name]", "size=[size]", "display=[display]"]

# PORT: browser.c T_requestGeometry as T_requestGeometry_browser
const T_requestGeometry_browser = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# Instance Variables

# PORT: browser.c var_browser
const var_browser = vardecl[
    IV(NAME_listBrowser, "list_browser", IV_GET, NAME_delegate, "Displayed list_browser")
]

# Send Methods

# PORT: browser.c send_browser
const send_browser = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_browser, initialiseBrowser,
        DEFAULT, "Create from label, size and display"
    ),
    SM(
        NAME_requestGeometry, 4, T_requestGeometry_browser, requestGeometryBrowser,
        DEFAULT, "Map size to character units"
    ),
    SM(NAME_unlink, 0, nothing, unlinkBrowser, DEFAULT, "Delete the list_browser"),
    SM(
        NAME_typed, 2, T_typed_browser, typedBrowser,
        NAME_accelerator, "Handle typed character"
    ),
    SM(
        NAME_cursor, 1, "cursor*", cursorBrowser,
        NAME_cursor, "Cursor when in focus of events"
    ),
    SM(NAME_popup, 1, "popup*", popupBrowser, NAME_menu, "Associated popup menu"),
    SM(NAME_clear, 0, nothing, clearBrowser, NAME_delete, "Delete all items"),
    SM(
        NAME_normalise, 1, "member:dict_item", normaliseBrowser,
        NAME_scroll, "Ensure (named) item is visible"
    ),
    SM(NAME_scrollTo, 1, "int", scrollToBrowser, NAME_scroll, "Scroll to nth-1 item"),
    SM(
        NAME_selected, 1, "member:dict_item", selectedBrowser,
        NAME_selection, "Test if object is selected"
    ),
    SM(
        NAME_selection, 1, "member:dict_item|chain*", selectionBrowser,
        NAME_selection, "Set selected items"
    ),
    SM(
        NAME_background, 1, "[colour]", backgroundBrowser,
        NAME_appearance, "Background colour"
    )
]

# Get Methods

# PORT: browser.c get_browser
const get_browser = getdecl[
    GM(
        NAME_contains, 0, "chain", nothing, getContainsBrowser,
        DEFAULT, "The dict object contained"
    ),
    GM(
        NAME_size, 0, "characters=size", nothing, getSizeBrowser,
        NAME_area, "Size in character units"
    ),
    GM(
        NAME_member, 1, "dict_item", "any", getMemberBrowser,
        NAME_lookup, "Dict_item with given key value"
    ),
    GM(
        NAME_popup, 0, "popup*", nothing, getPopupBrowser,
        NAME_menu, "Get popup menu of the list_browser"
    ),
    GM(
        NAME_selection, 0, "chain|dict_item*", nothing, getSelectionBrowser,
        NAME_selection, "Get selected items"
    )
]

# Resources

# PORT: browser.c rc_browser
const rc_browser = classvardecl[
    RC(NAME_pen, "int", "0", "Pen (done by <-list_browser)"),
    RC(NAME_size, "size", "size(25,10)", "Size in `characters x lines'"),
    RC(NAME_background, RC_REFINE, "@_dialog_bg", nothing)
]

# Class Declaration

# PORT: browser.c browser_termnames
const browser_termnames = [NAME_name]

# PORT: browser.c browser_decls
const browser_decls = ClassDecl(
    var_browser, send_browser, get_browser, rc_browser, 1, browser_termnames
)

# PORT: browser.c makeClassBrowser
@pce function makeClassBrowser(class::Class)::status
    declareClass(class, browser_decls)
    prependDelegateClass(class, NAME_listBrowser)

    return SUCCEED
end
