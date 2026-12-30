# UPSTREAM: swipl-devel packages/xpce/src/ker/global.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: global.c global as global_
"A well-known object: the name of its reference and the class whose realisation creates it."
struct global_
    reference::Name             # Name of the object
    classname::Name             # Class of the object
end

# PORT: global.c globals
"The table of global objects; C ends it with a NULL row, Julia with its length."
const globals = global_[
    global_(NAME_display, NAME_display),
    global_(NAME_displayManager, NAME_displayManager),
    global_(NAME_ModifierShift, NAME_modifier),
    global_(NAME_ModifierAllUp, NAME_modifier),
    global_(NAME_modifiers, NAME_modifier),
    global_(NAME_mouseDevice, NAME_inputDevice),
    global_(NAME_keyboardDevice, NAME_inputDevice),
    global_(NAME_inputDevices, NAME_inputDevice),
    global_(NAME_PopupGesture, NAME_popupGesture),
    global_(NAME_defaultLink, NAME_link),
    global_(NAME_changedWindows, NAME_window),
    global_(NAME_DocumentFonts, NAME_font),
    global_(NAME_scrollBarRepeatTimer, NAME_scrollBar),
    global_(NAME_host, NAME_host),
    global_(NAME_ButtonGesture, NAME_clickGesture),
    global_(NAME_PopupWindows, NAME_popup),
    global_(NAME_completer, NAME_textItem),
    global_(NAME_variables, NAME_var),
    global_(NAME_errors, NAME_error),
    global_(NAME_traceConditions, NAME_programObject),
    global_(NAME_breakConditions, NAME_programObject),
    global_(NAME_DebugSubjects, NAME_pce),
    global_(NAME_objectConstraintTable, NAME_object),
    global_(NAME_objectAttributeTable, NAME_object),
    global_(NAME_objectSendMethodTable, NAME_object),
    global_(NAME_objectGetMethodTable, NAME_object),
    global_(NAME_objectRecogniserTable, NAME_object),
    global_(NAME_objectHyperTable, NAME_object),
    global_(NAME_vmiSend, NAME_vmi),
    global_(NAME_vmiGet, NAME_vmi),
    global_(NAME_vmiNew, NAME_vmi),
    global_(NAME_vmiFree, NAME_vmi),
    global_(NAME_electricTimer, NAME_editor),
    global_(NAME_textKillRing, NAME_editor),
    global_(NAME_keyBindings, NAME_keyBinding),
    global_(NAME_syntaxTables, NAME_syntaxTable),
    global_(NAME_directoryStack, NAME_directory),
    global_(NAME_compressionFilters, NAME_file),
    global_(NAME_runningProcesses, NAME_process),
    global_(NAME_openSockets, NAME_socket),
    global_(NAME_colours, NAME_colour),
    global_(NAME_cursors, NAME_cursor),
    global_(NAME_cursorNames, NAME_cursor),
    global_(NAME_eventTree, NAME_event),
    global_(NAME_fonts, NAME_font),
    global_(NAME_images, NAME_image),
    global_(NAME_grabbedWindows, NAME_window),
    global_(NAME_whiteImage, NAME_image),
    global_(NAME_grey12Image, NAME_image),
    global_(NAME_grey25Image, NAME_image),
    global_(NAME_grey50Image, NAME_image),
    global_(NAME_grey75Image, NAME_image),
    global_(NAME_blackImage, NAME_image),
    global_(NAME_cycleImage, NAME_image),
    global_(NAME_pullRightImage, NAME_image),
    global_(NAME_markHandleImage, NAME_image),
    global_(NAME_pceImage, NAME_image),
    global_(NAME_defaultSyntaxTable, NAME_syntaxTable),
    global_(NAME_objectParser, NAME_classVariable),
    global_(NAME_notObtained, NAME_classVariable),
    global_(NAME_spaceRubber, NAME_rubber)
]

# PORT: global.c realiseClassOfGlobal
@pce function realiseClassOfGlobal(ref::Name)::Bool
    for g in globals
        if g.reference == ref
            class::PceAny = getMemberHashTable(GD.classTable, g.classname)
            if class !== nothing && !instanceOfObject(class, GD.ClassClass)
                class = getPCE(class, NAME_realise)
            end

            if class !== nothing
                return realiseClass(class)
            end
        end
    end

    return FAIL
end

# PORT: global.c isFontReference
@pce function isFontReference(name::Name)::status
    sep = GD.syntax.word_separator
    s = name.data

    i1 = str_index(s, sep)
    if i1 >= 0
        i2 = str_rindex(s, sep)
        if i1 != i2 && UInt32('0') <= str_fetch(s, i2 + 1) <= UInt32('9')      # isdigit()
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: global.c findGlobal
@pce function findGlobal(name::Name)::PceAny
    obj::PceAny = getObjectAssoc(name)
    obj === nothing || return obj

    if realiseClassOfGlobal(name) && (obj = getObjectAssoc(name)) !== nothing
        return obj
    end

    if isFontReference(name)
        makeBuiltinFonts()
        (obj = getObjectAssoc(name)) === nothing || return obj
    end

    if exceptionPce(GD.PCE, NAME_undefinedAssoc, name) &&
        (obj = getObjectAssoc(name)) !== nothing
        return obj
    end

    return nothing
end
