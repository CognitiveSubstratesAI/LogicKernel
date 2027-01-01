# UPSTREAM: swipl-devel packages/xpce/src/gra/bitmap.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: bitmap.c initialiseBitmap
@pce function initialiseBitmap(b::BitmapObj, source::PceAny)::status
    local image::Image
    a::PceAny = NIL

    if isDefault(source)
        im = newObject(GD.ClassImage, NIL)
        im === nothing && return FAIL
        image = im
    elseif instanceOfObject(source, GD.ClassAnimation)
        a = source
        im = getElementVector(Animation(a).frames, ONE)
        im === nothing && return FAIL
        image = im
    else
        image = source
    end

    initialiseGraphical(b, ZERO, ZERO, image.size.w, image.size.h)

    @assign b pen ZERO
    @assign b image image
    @assign b animation NIL
    @assign b frame ZERO
    @assign b timer NIL
    @assign b loops ZERO
    if image.access == NAME_both && isNil(image.bitmap)
        @assign image bitmap b
    end
    updateSolidBitmap(b)

    notNil(a) && animationBitmap(b, a)

    return SUCCEED
end

# PORT: bitmap.c unlinkBitmap
@pce function unlinkBitmap(bm::BitmapObj)::status
    if notNil(bm.timer)
        stopTimer(bm.timer)
        @assign bm timer NIL
    end
    if notNil(bm.image) && bm.image.bitmap == bm
        @assign bm.image bitmap NIL
    end

    return unlinkGraphical(bm)
end

# PORT: bitmap.c initialiseNewSlotBitmap
"Bitmaps saved before the animation slots existed."
@pce function initialiseNewSlotBitmap(bm::BitmapObj, new::Variable)::status
    if new.name == NAME_frame || new.name == NAME_loops
        setSlotInstance(bm, new, ZERO)
    end

    return initialiseNewSlotGraphical(bm, new)
end

# PORT: bitmap.c getConvertBitmap
@pce function getConvertBitmap(class::Class, name::Name)::Union{Nothing, BitmapObj}
    im = getConvertImage(GD.ClassImage, name)
    im !== nothing && return answerObject(GD.ClassBitmap, im)

    return nothing
end

# PORT: bitmap.c RedrawAreaBitmap
@pce function RedrawAreaBitmap(b::BitmapObj, a::Area)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(b, x, y, w, h)
    notNil(b.image) && r_image(b.image, 0, 0, x[], y[], w[], h[])

    if b.pen != ZERO
        r_thickness(valNum(b.pen))
        r_dash(b.texture)
        r_box(x[], y[], w[], h[], 0, NIL)
    end

    return RedrawAreaGraphical(b, a)
end

# PORT: bitmap.c geometryBitmap
@pce function geometryBitmap(
    b::BitmapObj, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    return geometryGraphical(b, x, y, DEFAULT, DEFAULT)
end

# PORT: bitmap.c getCopyBitmap
@pce function getCopyBitmap(bm::BitmapObj)::Union{Nothing, BitmapObj}
    copy = BitmapObj(answerObject(GD.ClassBitmap))

    copyGraphical(copy, bm)
    imageBitmap(copy, bm.image)
    if notNil(bm.animation)
        @assign copy animation bm.animation
        @assign copy frame bm.frame
    end

    return copy
end

# ── animation: played by showing its frames as <-image, one after the other, using a timer that fires once for each frame ──

# PORT: bitmap.c frameBitmap
@pce function frameBitmap(bm::BitmapObj, n::PceInt)::status
    a = bm.animation

    isNil(a) && return FAIL
    image = getElementVector(a.frames, n)
    image === nothing && return FAIL

    @assign bm frame n
    return imageBitmap(bm, image)
end

# PORT: bitmap.c animationBitmap
@pce function animationBitmap(bm::BitmapObj, a::Animation)::status
    stopBitmap(bm)
    @assign bm animation a
    @assign bm loops ZERO
    if isNil(a)
        @assign bm frame ZERO
        return SUCCEED
    end

    return frameBitmap(bm, ONE)
end

# PORT: bitmap.c scheduleFrameBitmap
"""
Schedule showing the frame after the current. Like web browsers, we show frames that ask for 10 milliseconds or less for
100 milliseconds: GIF files often use 0 for "as fast as possible".
"""
@pce function scheduleFrameBitmap(bm::BitmapObj)::status
    d = getElementVector(bm.animation.delays, bm.frame)
    ms = d !== nothing ? valInt(d) : 0

    ms <= 10 && (ms = 100)
    if isNil(bm.timer)
        @assign bm timer newObject(
            GD.ClassTimer, toNum(ms / 1000.0),
            newObject(GD.ClassMessage, bm, NAME_nextFrame)
        )
    else
        intervalTimer(bm.timer, toNum(ms / 1000.0))
    end

    return startTimer(bm.timer, NAME_once, DEFAULT)
end

# PORT: bitmap.c playBitmap
@pce function playBitmap(bm::BitmapObj)::status
    a = bm.animation

    (isNil(a) || valInt(a.frames.size) < 2) && return FAIL
    getPlayingBitmap(bm) == ON && return SUCCEED

    @assign bm loops ZERO
    return scheduleFrameBitmap(bm)
end

# PORT: bitmap.c stopBitmap
"Stop playing. We keep the timer: this may run from its message."
@pce function stopBitmap(bm::BitmapObj)::status
    notNil(bm.timer) && stopTimer(bm.timer)

    return SUCCEED
end

# PORT: bitmap.c nextFrameBitmap
@pce function nextFrameBitmap(bm::BitmapObj)::status
    a = bm.animation

    isNil(a) && return stopBitmap(bm)

    n = valInt(bm.frame) + 1
    if n > valInt(a.frames.size)
        @assign bm loops toInt(valInt(bm.loops) + 1)
        if a.loop_count != ZERO && valInt(bm.loops) >= valInt(a.loop_count)
            return stopBitmap(bm)                          # stay at the last frame
        end
        n = 1
    end

    @TRY frameBitmap(bm, toInt(n))
    return scheduleFrameBitmap(bm)
end

# PORT: bitmap.c getPlayingBitmap
@pce function getPlayingBitmap(bm::BitmapObj)::BoolObj
    return notNil(bm.timer) && bm.timer.status != NAME_idle ? ON : OFF
end

# PORT: bitmap.c imageBitmap
@pce function imageBitmap(bm::BitmapObj, image::Image)::status
    if bm.image != image
        hasAlphaImage(bm.image) && clearFlag(bm, F_SOLID)

        @CHANGING_GRAPHICAL bm begin
            addRefObj(bm)                                  # avoid drop-out
            if notNil(bm.image) && bm.image.bitmap == bm
                @assign bm.image bitmap NIL
            end
            @assign bm image image
            sizeArea(bm.area, image.size)
            if image.access == NAME_both && isNil(image.bitmap)
                @assign image bitmap bm
            end
            delRefObj(bm)
            changedEntireImageGraphical(bm)
        end

        updateSolidBitmap(bm)
    end

    return SUCCEED
end

# PORT: bitmap.c updateSolidBitmap
@pce function updateSolidBitmap(bm::BitmapObj)::status
    if ws_has_alpha_image(bm.image)
        clearFlag(bm, F_SOLID)
    else
        setFlag(bm, F_SOLID)
    end

    return SUCCEED
end

# PORT: bitmap.c redrawBitmap
@pce function redrawBitmap(bm::BitmapObj, a::Area)::status
    @CHANGING_GRAPHICAL bm begin
        sizeArea(bm.area, bm.image.size)
    end

    return redrawGraphical(bm, DEFAULT)
end

# PORT: bitmap.c loadBitmap
@pce function loadBitmap(bm::BitmapObj, file::FileObj, path::CharArray)::status
    p::PceAny = path
    if isDefault(path)
        p = getClassVariableValueClass(GD.ClassImage, NAME_path)
        p === nothing && return FAIL
    end

    @TRY findFile(file, p, NAME_read)

    image = newObject(GD.ClassImage, file.name)
    image === nothing && return FAIL

    return imageBitmap(bm, image)
end

# ── backward compatibility ──────────────────────────────────────────────────────────────────────────────────────

# PORT: bitmap.c storeBitmap
@pce function storeBitmap(bm::BitmapObj, file::FileObj)::status
    return storeSlotsObject(bm, file)
end

# PORT: bitmap.c loadFdBitmap
@pce function loadFdBitmap(bm::BitmapObj, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(bm, fd, def)

    updateSolidBitmap(bm)

    return SUCCEED
end

# PORT: bitmap.c getContainsBitmap
@pce function getContainsBitmap(bm::BitmapObj)::Union{Nothing, Chain}
    return answerObject(GD.ClassChain, bm.image)
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: bitmap.c T_load as T_load_bitmap
const T_load_bitmap = ["file", "path=[char_array]"]
# PORT: bitmap.c T_geometry as T_geometry_bitmap
const T_geometry_bitmap = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: bitmap.c var_bitmap
const var_bitmap = vardecl[
    SV(
        NAME_image,
        "image",
        IV_GET | IV_STORE,
        imageBitmap,
        NAME_appearance,
        "The pixel collection managed"
    ),
    SV(
        NAME_animation, "animation*", IV_GET | IV_STORE, animationBitmap,
        NAME_animation, "Animation whose frames are shown"
    ),
    SV(
        NAME_frame, "int", IV_GET | IV_STORE, frameBitmap,
        NAME_animation, "Index of the frame of <-animation shown"
    ),
    IV(NAME_timer, "timer*", IV_NONE, NAME_animation, "Shows the next frame while playing"),
    IV(
        NAME_loops,
        "int",
        IV_GET,
        NAME_animation,
        "Times the animation was played since ->play"
    )
]

# PORT: bitmap.c send_bitmap
const send_bitmap = senddecl[
    SM(
        NAME_geometry,
        4,
        T_geometry_bitmap,
        geometryBitmap,
        DEFAULT,
        "Bitmaps can only be moved"
    ),
    SM(
        NAME_initialise, 1, "image=[image|animation]", initialiseBitmap,
        DEFAULT, "Create from image or animation"
    ),
    SM(
        NAME_initialiseNewSlot, 1, "new=variable", initialiseNewSlotBitmap,
        NAME_file, "Initialise <-frame and <-loops"
    ),
    SM(NAME_unlink, 0, nothing, unlinkBitmap, DEFAULT, "Unlink from <-image"),
    SM(
        NAME_play,
        0,
        nothing,
        playBitmap,
        NAME_animation,
        "Play <-animation from the current frame"
    ),
    SM(
        NAME_stop,
        0,
        nothing,
        stopBitmap,
        NAME_animation,
        "Stop playing; the current frame stays"
    ),
    SM(
        NAME_nextFrame,
        0,
        nothing,
        nextFrameBitmap,
        NAME_internal,
        "Show the next frame while playing"
    ),
    SM(
        NAME_redraw,
        1,
        "[area]",
        redrawBitmap,
        NAME_change,
        "Update size and repaint indicated area"
    ),
    SM(
        NAME_load,
        2,
        T_load_bitmap,
        loadBitmap,
        NAME_file,
        "Load file (in path) into bitmap"
    )
]

# PORT: bitmap.c get_bitmap
const get_bitmap = getdecl[
    GM(
        NAME_contains,
        0,
        "chain",
        nothing,
        getContainsBitmap,
        DEFAULT,
        "New chain with <-image"
    ),
    GM(NAME_convert, 1, "bitmap", "name", getConvertBitmap, DEFAULT, "Convert image-names"),
    GM(
        NAME_copy,
        0,
        "bitmap",
        nothing,
        getCopyBitmap,
        NAME_copy,
        "Make a copy that shares the image"
    ),
    GM(
        NAME_playing,
        0,
        "bool",
        nothing,
        getPlayingBitmap,
        NAME_animation,
        "@on while the animation plays"
    )
]

# PORT: bitmap.c rc_bitmap
const rc_bitmap = nothing

# PORT: bitmap.c bitmap_termnames
const bitmap_termnames = Name[NAME_image]

# PORT: bitmap.c bitmap_decls
const bitmap_decls = ClassDecl(
    var_bitmap, send_bitmap, get_bitmap, rc_bitmap, 1, bitmap_termnames
)

# PORT: bitmap.c makeClassBitmap
@pce function makeClassBitmap(class::Class)::status
    declareClass(class, bitmap_decls)

    solidClass(class, ON)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaBitmap))
    setLoadStoreFunctionClass(class, SendFunc(loadFdBitmap), SendFunc(storeBitmap))
    cloneStyleVariableClass(class, NAME_image, NAME_reference)
    cloneStyleVariableClass(class, NAME_animation, NAME_reference)
    cloneStyleVariableClass(class, NAME_timer, NAME_nil)
    saveStyleVariableClass(class, NAME_timer, NAME_nil)
    delegateClass(class, NAME_image)

    return SUCCEED
end
