# UPSTREAM: swipl-devel packages/xpce/src/gra/animation.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# An animation holds the frames of an animated image file (PNG, GIF, WebP, AVIF or a Windows ANI cursor) as images, with the time each
# is shown. It does not play itself: `bitmap ->animation` and `bitmap ->play` show it. An image file that is not animated loads as an
# animation of one frame.
#
# An animation can also be made by appending images, e.g., by recording a window, and saved as an animated image file.

# PORT: animation.c initialiseAnimation
@pce function initialiseAnimation(a::Animation, file::SourceSink)::status
    @assign a file (isDefault(file) ? NIL : file)
    @assign a frames newObject(GD.ClassVector)
    @assign a delays newObject(GD.ClassVector)
    @assign a loop_count ZERO
    @assign a size newObject(GD.ClassSize)
    @assign a title NIL
    @assign a author NIL
    @assign a description NIL
    @assign a copyright NIL
    @assign a recording NIL
    @assign a timer NIL

    isNil(a.file) && return SUCCEED

    if instanceOfObject(file, GD.ClassFile)
        @TRY sendPCE(
            file, NAME_find, getClassVariableValueClass(GD.ClassImage, NAME_path), NAME_read
        )
    end

    return ws_load_animation(a)
end

# PORT: animation.c unlinkAnimation
@pce function unlinkAnimation(a::Animation)::status
    stopAnimation(a)
    if notNil(a.timer)
        @assign a timer NIL
    end

    return SUCCEED
end

# PORT: animation.c appendAnimation
"""
Append a copy of `image`: the source may be reused, as the image of a camera. The first frame sets <-size; others are scaled to it. The
copy keeps the hot spot, which ANI (cursor) files save.
"""
@pce function appendAnimation(a::Animation, image::Image, delay::PceInt)::status
    copy_::PceAny = nothing

    a.frames.size == ZERO && copySize(a.size, image.size)

    if equalSize(image.size, a.size)
        @TRY (copy_ = newObject(GD.ClassImage, NIL, a.size.w, a.size.h, NAME_pixmap)) !==
            nothing
        @TRY sendPCE(copy_, NAME_copy, image)
    else
        @TRY (copy_ = getPCE(image, NAME_scale, a.size)) !== nothing
    end
    if notNil(image.hot_spot)                              # e.g., for cursors
        @assign Image(copy_) hot_spot newObject(
            GD.ClassPoint, image.hot_spot.x, image.hot_spot.y
        )
    end

    d = isDefault(delay) ? toInt(100) : delay
    appendVector(a.frames, 1, PceAny[copy_])
    appendVector(a.delays, 1, PceAny[d])

    return SUCCEED
end

# PORT: animation.c clearAnimation
@pce function clearAnimation(a::Animation)::status
    clearVector(a.frames)
    clearVector(a.delays)
    @assign a.size w ZERO
    @assign a.size h ZERO

    return SUCCEED
end

# PORT: animation.c recordAnimation
"Record `from` (a frame or window) by appending its <-image every `interval` seconds until ->stop."
@pce function recordAnimation(a::Animation, from::PceAny, interval::PceReal)::status
    secs = isDefault(interval) ? 0.1 : valReal(interval)

    stopAnimation(a)
    @assign a recording from
    if isNil(a.timer)
        @assign a timer newObject(
            GD.ClassTimer, toNum(secs), newObject(GD.ClassMessage, a, NAME_recordFrame)
        )
    else
        intervalTimer(a.timer, toNum(secs))
    end

    @TRY sendPCE(a, NAME_recordFrame)
    return startTimer(a.timer, NAME_repeat, DEFAULT)
end

# PORT: animation.c recordFrameAnimation
@pce function recordFrameAnimation(a::Animation)::status
    (isNil(a.recording) || isFreedObj(a.recording)) && return stopAnimation(a)
    image = getPCE(a.recording, NAME_image)
    image === nothing && return stopAnimation(a)

    ms = trunc(Int, valNum(a.timer.interval) * 1000.0 + 0.5)
    rc = appendAnimation(a, image, toInt(ms))
    doneObject(image)

    return rc
end

# PORT: animation.c stopAnimation
@pce function stopAnimation(a::Animation)::status
    notNil(a.timer) && stopTimer(a.timer)
    @assign a recording NIL

    return SUCCEED
end

# PORT: animation.c saveAnimation
@pce function saveAnimation(
    a::Animation, file::FileObj, format::Name, quality::PceInt
)::status
    a.frames.size == ZERO && return errorPce(a, NAME_noData)

    return ws_save_animation(a, file, format, isDefault(quality) ? -1 : valInt(quality))
end

# PORT: animation.c getFrameAnimation
@pce function getFrameAnimation(a::Animation, n::PceInt)::Union{Nothing, Image}
    return getElementVector(a.frames, n)
end

# PORT: animation.c getCountAnimation
@pce function getCountAnimation(a::Animation)::PceInt
    return a.frames.size
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: animation.c var_animation
const var_animation = vardecl[
    IV(NAME_file, "source_sink*", IV_GET, NAME_file, "Where the frames were loaded from"),
    IV(NAME_frames, "vector", IV_GET, NAME_frames, "The frames, as images"),
    IV(NAME_delays, "vector", IV_GET, NAME_frames, "Milliseconds to show each frame"),
    IV(
        NAME_loopCount, "int", IV_BOTH, NAME_frames, "Number of times to play; 0 is forever"
    ),
    IV(NAME_size, "size", IV_GET, NAME_dimension, "Size of the frames"),
    IV(NAME_title, "char_array*", IV_BOTH, NAME_metadata, "Title stored in the file"),
    IV(NAME_author, "char_array*", IV_BOTH, NAME_metadata, "Author stored in the file"),
    IV(
        NAME_description,
        "char_array*",
        IV_BOTH,
        NAME_metadata,
        "Description stored in the file"
    ),
    IV(
        NAME_copyright,
        "char_array*",
        IV_BOTH,
        NAME_metadata,
        "Copyright notice stored in the file"
    ),
    IV(
        NAME_recording,
        "frame|window*",
        IV_GET,
        NAME_record,
        "Frame or window being recorded"
    ),
    IV(NAME_timer, "timer*", IV_NONE, NAME_record, "Records frames")
]

# PORT: animation.c T_append as T_append_animation
const T_append_animation = ["image=image", "delay=[int]"]

# PORT: animation.c T_record as T_record_animation
const T_record_animation = ["from=frame|window", "interval=[real]"]

# PORT: animation.c T_save as T_save_animation
const T_save_animation = ["in=file", "format=[{png,gif,webp,avif,ani}]", "quality=[0..100]"]

# PORT: animation.c send_animation
const send_animation = senddecl[
    SM(
        NAME_initialise, 1, "file=[source_sink]", initialiseAnimation,
        DEFAULT, "Load all frames of an animated image file"
    ),
    SM(NAME_unlink, 0, nothing, unlinkAnimation, DEFAULT, "Stop recording"),
    SM(
        NAME_append, 2, T_append_animation, appendAnimation,
        NAME_frames, "Append a copy of image, shown for delay ms"
    ),
    SM(NAME_clear, 0, nothing, clearAnimation, NAME_frames, "Remove all frames"),
    SM(
        NAME_record, 2, T_record_animation, recordAnimation,
        NAME_record, "Append the image of a frame or window every interval"
    ),
    SM(
        NAME_recordFrame,
        0,
        nothing,
        recordFrameAnimation,
        NAME_internal,
        "Append the image of <-recording"
    ),
    SM(NAME_stop, 0, nothing, stopAnimation, NAME_record, "Stop recording"),
    SM(
        NAME_save,
        3,
        T_save_animation,
        saveAnimation,
        NAME_file,
        "Save as animated PNG, GIF, WebP, AVIF or ANI"
    )
]

# PORT: animation.c get_animation
const get_animation = getdecl[
    GM(
        NAME_frame,
        1,
        "image",
        "index=int",
        getFrameAnimation,
        NAME_frames,
        "The image of frame index (1-based)"
    ),
    GM(NAME_count, 0, "int", nothing, getCountAnimation, NAME_frames, "Number of frames")
]

# PORT: animation.c animation_termnames
const animation_termnames = Name[NAME_file]

# PORT: animation.c animation_decls
const animation_decls = ClassDecl(
    var_animation, send_animation, get_animation, nothing, 1, animation_termnames
)

# PORT: animation.c makeClassAnimation
@pce function makeClassAnimation(class::Class)::status
    declareClass(class, animation_decls)

    return SUCCEED
end
