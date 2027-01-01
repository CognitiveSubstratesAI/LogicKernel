# UPSTREAM: swipl-devel packages/xpce/src/gra/cursor.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: cursor.c initialiseCursor
"""
`image` is an image or an animation. The default hot spot is that of the (first frame of) the image, e.g., from a CUR or
ANI file.
"""
@pce function initialiseCursor(c::CursorObj, name::Name, image::PceAny, hot::Point)::status
    @assign c name name
    @assign c summary NIL

    if isDefault(image)
        ws_cursor_font_index(name) === nothing && return errorPce(NAME_noNamedCursor, name)

        kind = ws_cursor_kind(name)
        kind === nothing && (kind = NAME_x11)              # unknown: an old X11 name
        @assign c kind kind
        summary = ws_cursor_summary(name)
        if summary !== nothing
            @assign c summary CtoString(summary)
        end
    else
        first = image

        if instanceOfObject(image, GD.ClassAnimation)
            a = Animation(image)

            first = getElementVector(a.frames, ONE)
            first === nothing && return errorPce(a, NAME_noData)
            @assign c kind NAME_animation
        else
            @assign c kind NAME_image
        end

        if isDefault(hot)
            hot = Point(newObject(GD.ClassPoint))
            notNil(Image(first).hot_spot) && copyPoint(hot, Image(first).hot_spot)
        end

        @assign c image image
        @assign c hot_spot hot
    end

    if notNil(name)
        assoc = getAppendName(c.name, NAME_Cursor)

        protectObject(c)
        newAssoc(assoc, c)

        appendHashTable(GD.CursorTable, c.name, c)
    end

    return SUCCEED
end

# PORT: cursor.c unlinkCursor
@pce function unlinkCursor(c::CursorObj)::status
    XcloseCursor(c, DEFAULT)

    return SUCCEED
end

# PORT: cursor.c getLookupCursor
@pce function getLookupCursor(class::Class, name::Name)::Union{Nothing, CursorObj}
    return getMemberHashTable(GD.CursorTable, name)
end

# PORT: cursor.c XopenCursor
@pce function XopenCursor(c::CursorObj, d::DisplayObj)::status
    return ws_create_cursor(c, d)
end

# PORT: cursor.c XcloseCursor
@pce function XcloseCursor(c::CursorObj, d::DisplayObj)::status
    ws_destroy_cursor(c, d)

    return SUCCEED
end

# PORT: cursor.c getConvertCursor
@pce function getConvertCursor(class::Class, name::Name)::Union{Nothing, CursorObj}
    c = getMemberHashTable(GD.CursorTable, name)
    c !== nothing && return c
    if GD.syntax.uppercase
        c = getMemberHashTable(GD.CursorTable, CtoKeyword(strName(name)))
        c !== nothing && return c
    end

    return answerObject(GD.ClassCursor, name)
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: cursor.c T_initialise as T_initialise_cursor
const T_initialise_cursor = ["name=name*", "image=[image|animation]", "hot_spot=[point]"]

# PORT: cursor.c var_cursor
const var_cursor = vardecl[
    IV(NAME_name, "name*", IV_GET, NAME_name, "Name of the cursor"),
    IV(
        NAME_image,
        "image|animation*",
        IV_GET,
        NAME_appearance,
        "User-defined image or animation"
    ),
    IV(NAME_hotSpot, "point*", IV_GET, NAME_appearance, "User-defined hot spot"),
    IV(
        NAME_kind,
        "{standard,x11,image,animation}",
        IV_GET,
        NAME_name,
        "Where the cursor comes from"
    ),
    IV(NAME_summary, "char_array*", IV_BOTH, NAME_manual, "Description of the cursor"),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_storage, "Window System Reference")
]

# PORT: cursor.c send_cursor
const send_cursor = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_cursor, initialiseCursor,
        DEFAULT, "Create from name or name or image & hot_spot"
    ),
    SM(NAME_unlink, 0, nothing, unlinkCursor, DEFAULT, "Destroy the cursor"),
    SM(NAME_Xclose, 1, "display", XcloseCursor, NAME_x, "Destroy X-cursor on display"),
    SM(NAME_Xopen, 1, "display", XopenCursor, NAME_x, "Create X-cursor on display")
]

# PORT: cursor.c get_cursor
const get_cursor = getdecl[
    GM(
        NAME_convert,
        1,
        "cursor",
        "name",
        getConvertCursor,
        NAME_conversion,
        "Convert cursor-name to cursor"
    ),
    GM(
        NAME_lookup,
        1,
        "cursor",
        "name",
        getLookupCursor,
        NAME_oms,
        "Lookup from @cursors table"
    )
]

# PORT: cursor.c rc_cursor
const rc_cursor = nothing

# PORT: cursor.c cursor_termnames
const cursor_termnames = Name[NAME_name]

# PORT: cursor.c cursor_decls
const cursor_decls = ClassDecl(
    var_cursor, send_cursor, get_cursor, rc_cursor, 1, cursor_termnames
)

# PORT: cursor.c makeClassCursor
@pce function makeClassCursor(class::Class)::status
    declareClass(class, cursor_decls)

    cloneStyleClass(class, NAME_none)
    GD.CursorTable = globalObject(NAME_cursors, GD.ClassHashTable, toInt(32))
    ws_init_cursor_font()

    return SUCCEED
end
