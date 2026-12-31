# UPSTREAM: swipl-devel packages/xpce/src/win/picture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: picture.c initialisePicture
@pce function initialisePicture(
    p::PictureObj, name::Name, size::Size, display::DisplayObj
)::status
    initialiseWindow(p, name, size, display)

    return sendPCE(p, NAME_scrollbars, NAME_both)
end

# CLASS DECLARATION

# Type declarations

# PORT: picture.c T_initialise as T_initialise_picture
const T_initialise_picture = ["label=[name]", "size=[size]", "display=[display]"]

# PORT: picture.c var_picture
const var_picture = nothing

# Send Methods

# PORT: picture.c send_picture
const send_picture = senddecl[
    SM(
    NAME_initialise, 3, T_initialise_picture, initialisePicture,
    DEFAULT, "Create from label, size and display"
)
]

# PORT: picture.c get_picture
const get_picture = nothing

# Resources

# PORT: picture.c rc_picture
const rc_picture = classvardecl[
    RC(NAME_size, "size", "size(400,200)", "Default size in pixels")
]

# Class Declaration

# PORT: picture.c picture_termnames
const picture_termnames = [NAME_name]

# PORT: picture.c picture_decls
const picture_decls = ClassDecl(
    var_picture, send_picture, get_picture, rc_picture, 1, picture_termnames
)

# PORT: picture.c makeClassPicture
@pce function makeClassPicture(class::Class)::status
    return declareClass(class, picture_decls)
end
