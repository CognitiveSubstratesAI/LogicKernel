# UPSTREAM: swipl-devel packages/xpce/src/men/trayicon.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# An icon in the system tray (the notification area) with an optional tooltip and menu.  The menu
# is built from a popup.  Selecting an entry executes the popup as if the item was selected in the
# popup, with the tray_icon as context.

# PORT: trayicon.c initialiseTrayIcon
@pce function initialiseTrayIcon(
    t::TrayIcon, image::Image, tooltip::CharArray, popup::PopupObj
)::status
    @assign t image image
    @assign t tooltip (isDefault(tooltip) ? NIL : tooltip)
    @assign t popup (isDefault(popup) ? NIL : popup)
    t.ws_ref = nothing

    return ws_create_tray(t)
end

# PORT: trayicon.c unlinkTrayIcon
@pce function unlinkTrayIcon(t::TrayIcon)::status
    ws_destroy_tray(t)

    return SUCCEED
end

# PORT: trayicon.c imageTrayIcon
@pce function imageTrayIcon(t::TrayIcon, image::Image)::status
    @assign t image image

    return ws_tray_image(t)
end

# PORT: trayicon.c tooltipTrayIcon
@pce function tooltipTrayIcon(t::TrayIcon, tooltip::CharArray)::status
    @assign t tooltip tooltip

    return ws_tray_tooltip(t)
end

# PORT: trayicon.c popupTrayIcon
@pce function popupTrayIcon(t::TrayIcon, popup::PopupObj)::status
    @assign t popup popup

    return ws_tray_menu(t)
end

# PORT: trayicon.c updateTrayIcon
@pce function updateTrayIcon(t::TrayIcon)::status
    return ws_tray_menu(t)
end

# PORT: trayicon.c sdlTestClickTrayIcon
@pce function sdlTestClickTrayIcon(t::TrayIcon, label::CharArray)::status
    return ws_tray_test_click(t, label)
end

# Type declarations

# PORT: trayicon.c T_initialise as T_initialise_trayicon
const T_initialise_trayicon = ["image=image", "tooltip=[char_array]*", "popup=[popup]*"]

# Instance Variables

# PORT: trayicon.c var_tray_icon
const var_tray_icon = vardecl[
    SV(
        NAME_image, "image", IV_GET | IV_STORE, imageTrayIcon,
        NAME_appearance, "Icon shown in the tray"
    ),
    SV(
        NAME_tooltip, "char_array*", IV_GET | IV_STORE, tooltipTrayIcon,
        NAME_appearance, "Text shown when the pointer is on the icon"
    ),
    SV(
        NAME_popup, "popup*", IV_GET | IV_STORE, popupTrayIcon,
        NAME_menu, "Menu of the icon"
    ),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_internal, "SDL tray")
]

# Send Methods

# PORT: trayicon.c send_tray_icon
const send_tray_icon = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_trayicon, initialiseTrayIcon,
        DEFAULT, "Create from image, tooltip and popup"
    ),
    SM(NAME_unlink, 0, nothing, unlinkTrayIcon, DEFAULT, "Remove the icon from the tray"),
    SM(
        NAME_update, 0, nothing, updateTrayIcon,
        NAME_menu, "Rebuild the menu after the popup changed"
    ),
    SM(
        NAME_sdlTestClick, 1, "label=char_array", sdlTestClickTrayIcon,
        NAME_test, "Click the menu entry with this label (testing)"
    )
]

# Class Declaration

# PORT: trayicon.c tray_icon_termnames
const tray_icon_termnames = [NAME_image, NAME_tooltip, NAME_popup]

# PORT: trayicon.c tray_icon_decls
const tray_icon_decls = ClassDecl(
    var_tray_icon, send_tray_icon, nothing, nothing, 3, tray_icon_termnames
)

# PORT: trayicon.c makeClassTrayIcon
@pce function makeClassTrayIcon(class::Class)::status
    declareClass(class, tray_icon_decls)

    return SUCCEED
end
