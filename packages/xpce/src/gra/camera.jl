# UPSTREAM: swipl-devel packages/xpce/src/gra/camera.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# A camera delivers video as an image. ->open starts the camera; each new frame is copied into <-image, so a bitmap that displays this
# image shows the video, and <-message is executed. If <-texture is an sdl_texture, frames go there instead, in the format of the
# camera, and an sdl_layer shows them without using Cairo. The user may have to give permission to use the camera: <-status is `waiting`
# until this is decided.

# PORT: camera.c initialiseCamera
@pce function initialiseCamera(c::Camera, name::Name)::status
    @assign c name (isDefault(name) ? NIL : name)
    @assign c image newObject(GD.ClassImage, NIL, ONE, ONE, NAME_pixmap)
    @assign c status NAME_closed
    @assign c message NIL
    @assign c status_message NIL
    @assign c texture NIL
    @assign c writer NIL
    c.ws_ref = nothing

    return SUCCEED
end

# PORT: camera.c unlinkCamera
@pce function unlinkCamera(c::Camera)::status
    ws_close_camera(c)

    return SUCCEED
end

# PORT: camera.c openCamera
@pce function openCamera(c::Camera, size::Size)::status
    c.status != NAME_closed && return SUCCEED

    return ws_open_camera(c, size)
end

# PORT: camera.c getSizesCamera
@pce function getSizesCamera(c::Camera)::Union{Nothing, Chain}
    return ws_camera_sizes(c)
end

# PORT: camera.c closeCamera
@pce function closeCamera(c::Camera)::status
    ws_close_camera(c)

    return SUCCEED
end

# PORT: camera.c sdlTestFrameCamera
@pce function sdlTestFrameCamera(
    c::Camera, w::PceInt, h::PceInt, colour::Colour, format::Name
)::status
    return ws_test_camera_frame(
        c, valInt(w), valInt(h), colour, isDefault(format) ? NAME_yuy2 : format
    )
end

# ── class declaration ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: camera.c var_camera
const var_camera = vardecl[
    IV(NAME_name, "name*", IV_GET, NAME_device, "Name of the camera; @nil uses the first"),
    IV(NAME_image, "image", IV_GET, NAME_video, "The last frame"),
    IV(
        NAME_status,
        "{closed,waiting,open,denied}",
        IV_GET,
        NAME_status,
        "Whether the camera delivers frames"
    ),
    IV(
        NAME_message,
        "code*",
        IV_BOTH,
        NAME_video,
        "Executed with the camera for each new frame"
    ),
    IV(
        NAME_statusMessage,
        "code*",
        IV_BOTH,
        NAME_status,
        "Executed with the camera and status if it changes"
    ),
    IV(
        NAME_texture,
        "sdl_texture*",
        IV_BOTH,
        NAME_video,
        "If not @nil, receives the frames instead of <-image"
    ),
    IV(
        NAME_writer,
        "video_writer*",
        IV_BOTH,
        NAME_video,
        "If not @nil, the frames are also appended to it"
    ),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_internal, "SDL camera")
]

# PORT: camera.c T_sdlTestFrame as T_sdlTestFrame_camera
const T_sdlTestFrame_camera = [
    "width=int", "height=int", "colour=colour", "format=[{yuy2,mjpg}]"
]

# PORT: camera.c send_camera
const send_camera = senddecl[
    SM(
        NAME_initialise,
        1,
        "name=[name]",
        initialiseCamera,
        DEFAULT,
        "Create for the named or first camera"
    ),
    SM(NAME_unlink, 0, nothing, unlinkCamera, DEFAULT, "Close the camera"),
    SM(
        NAME_open,
        1,
        "size=[size]",
        openCamera,
        NAME_status,
        "Start delivering frames of about this size"
    ),
    SM(NAME_close, 0, nothing, closeCamera, NAME_status, "Stop delivering frames"),
    SM(
        NAME_sdlTestFrame, 4, T_sdlTestFrame_camera, sdlTestFrameCamera,
        NAME_test, "Deliver a frame of one colour (testing)"
    )
]

# PORT: camera.c get_camera
const get_camera = getdecl[
    GM(
    NAME_sizes, 0, "chain", nothing, getSizesCamera,
    NAME_video, "Chain of sizes the camera supports, smallest first"
),
]

# PORT: camera.c camera_termnames
const camera_termnames = Name[NAME_name]

# PORT: camera.c camera_decls
const camera_decls = ClassDecl(
    var_camera, send_camera, get_camera, nothing, 1, camera_termnames
)

# PORT: camera.c makeClassCamera
@pce function makeClassCamera(class::Class)::status
    declareClass(class, camera_decls)

    return SUCCEED
end
