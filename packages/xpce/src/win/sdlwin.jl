# UPSTREAM: swipl-devel packages/xpce/src/win/sdlwin.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# An sdl_window shows sdl_layer objects, drawn by the renderer of the frame rather than by
# Cairo, below its graphicals. This makes it suitable for video with, e.g., controls or
# annotations on top. The layers are in window coordinates; the window has no scrollbars.
# Display it on a picture if scrolling is needed.

# PORT: sdlwin.c initialiseSdlWindow
@pce function initialiseSdlWindow(
    sw::SdlWindow, label::Name, size::Size, display::DisplayObj
)::status
    initialiseWindow(sw, label, size, display)
    @assign sw layers newObject(GD.ClassChain)

    return SUCCEED
end

# PORT: sdlwin.c unlinkSdlWindow
@pce function unlinkSdlWindow(sw::SdlWindow)::status
    @for_cell cell sw.layers begin
        l = SdlLayer(cell.value)

        @assign l device NIL
    end
    clearChain(sw.layers)

    return unlinkWindow(sw)
end

# PORT: sdlwin.c appendSdlWindow
@pce function appendSdlWindow(sw::SdlWindow, l::SdlLayer)::status
    return attachSdlLayer(sw, sw.layers, l)
end

# PORT: sdlwin.c deleteSdlWindow
@pce function deleteSdlWindow(sw::SdlWindow, l::SdlLayer)::status
    return detachSdlLayer(sw, sw.layers, l)
end

# CLASS DECLARATION

# Instance Variables

# PORT: sdlwin.c var_sdl_window
const var_sdl_window = vardecl[
    IV(NAME_layers, "chain", IV_GET, NAME_organisation, "sdl_layer objects, bottom first")
]

# Type declarations

# PORT: sdlwin.c T_initialise as T_initialise_sdlwin
const T_initialise_sdlwin = ["label=[name]", "size=[size]", "display=[display]"]

# Send Methods

# PORT: sdlwin.c send_sdl_window
const send_sdl_window = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_sdlwin, initialiseSdlWindow,
        DEFAULT, "Create from label, size and display"
    ),
    SM(NAME_unlink, 0, nothing, unlinkSdlWindow, DEFAULT, "Detach the layers"),
    SM(
        NAME_append, 1, "sdl_layer", appendSdlWindow,
        NAME_organisation, "Show a layer above the others"
    ),
    SM(
        NAME_delete, 1, "sdl_layer", deleteSdlWindow,
        NAME_organisation, "Stop showing a layer"
    )
]

# PORT: sdlwin.c get_sdl_window
const get_sdl_window = nothing

# Class Declaration

# PORT: sdlwin.c sdl_window_termnames
const sdl_window_termnames = [NAME_name]

# PORT: sdlwin.c sdl_window_decls
const sdl_window_decls = ClassDecl(
    var_sdl_window, send_sdl_window, get_sdl_window, nothing, 1, sdl_window_termnames
)

# PORT: sdlwin.c makeClassSdlWindow
@pce function makeClassSdlWindow(class::Class)::status
    return declareClass(class, sdl_window_decls)
end
