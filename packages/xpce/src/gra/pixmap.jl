# UPSTREAM: swipl-devel packages/xpce/src/gra/pixmap.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: pixmap.c initialisePixmap
@pce function initialisePixmap(pm::PixmapObj, from::PceAny, w::PceInt, h::PceInt)::status
    if isNil(from)
        initialiseImage(pm, NIL, w, h, NAME_pixmap)

        return SUCCEED
    end

    if instanceOfObject(from, GD.ClassImage)
        i = Image(from)

        initialiseImage(pm, NIL, i.size.w, i.size.h, NAME_pixmap)

        @TRY sendPCE(pm, NAME_copy, i)

        newObject(GD.ClassHyper, from, pm, NAME_pixmap, NAME_image)
        return SUCCEED
    end

    if instanceOfObject(from, GD.ClassFile)
        f = FileObj(from)

        @assign pm name f.name
        @assign pm kind NAME_pixmap
        @assign pm file f
        @assign pm access NAME_read
        @assign pm size newObject(GD.ClassSize)
        @TRY loadImage(pm, DEFAULT, DEFAULT)
        protectObject(pm)
        appendHashTable(GD.ImageTable, f.name, pm)

        return SUCCEED
    end

    return FAIL
end

# PORT: pixmap.c getLookupPixmap
@pce function getLookupPixmap(
    receiver::PceAny, i::Image, w::PceInt, h::PceInt
)::Union{Nothing, PixmapObj}
    ch = getAllHypersObject(i, OFF)
    if ch !== nothing
        @for_cell cell ch begin
            hyper = Hyper(cell.value)

            if hyper.from == i && hyper.forward_name == NAME_pixmap
                pm = hyper.to

                instanceOfObject(pm, GD.ClassPixmap) && return pm
            end
        end
    end

    return nothing
end

# PORT: pixmap.c getConvertPixmap
@pce function getConvertPixmap(class::Class, obj::PceAny)::Union{Nothing, PixmapObj}
    pm::PceAny = getLookupPixmap(class, obj, DEFAULT, DEFAULT)
    pm !== nothing && return pm

    pm = getConvertObject(class, obj)
    if pm !== nothing
        instanceOfObject(pm, GD.ClassPixmap) && return pm

        obj = pm
    end

    if instanceOfObject(obj, GD.ClassBitmap)
        pm = BitmapObj(obj).image

        instanceOfObject(pm, GD.ClassPixmap) && return pm
    end

    if instanceOfObject(obj, GD.ClassGraphical)
        gr = Graphical(obj)

        ComputeGraphical(gr)
        pm = newObject(
            GD.ClassPixmap, NIL,
            DEFAULT, DEFAULT,                              # fg, bg
            gr.area.w, gr.area.h
        )
        if pm !== nothing
            sendPCE(pm, NAME_drawIn, gr, answerObject(GD.ClassPoint))
            return pm
        end
    end

    return answerObject(GD.ClassPixmap, obj)
end

# PORT: pixmap.c getSourcePixmap
@pce function getSourcePixmap(pm::PixmapObj)::PceAny
    notNil(pm.file) && return pm.file
    src = getHyperedObject(pm, NAME_image, DEFAULT)
    src !== nothing && return src

    return NIL
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: pixmap.c T_initialise as T_initialise_pixmap
const T_initialise_pixmap = ["source=[image|file]*", "width=[int]", "height=[int]"]
# PORT: pixmap.c T_lookup as T_lookup_pixmap
const T_lookup_pixmap = ["source=image", "width=[int]", "height=[int]"]

# PORT: pixmap.c var_pixmap
const var_pixmap = nothing

# PORT: pixmap.c send_pixmap
const send_pixmap = senddecl[
    SM(
    NAME_initialise, 3, T_initialise_pixmap, initialisePixmap,
    DEFAULT, "Create image of <-kind pixmap"
),
]

# PORT: pixmap.c get_pixmap
const get_pixmap = getdecl[
    GM(
        NAME_convert, 1, "pixmap", "name|image|graphical|file", getConvertPixmap,
        NAME_oms, "Convert @name, image, graphical or file-data"
    ),
    GM(
        NAME_lookup,
        3,
        "pixmap",
        T_lookup_pixmap,
        getLookupPixmap,
        NAME_oms,
        "Lookup already made conversion"
    ),
    GM(
        NAME_source, 0, "image|file*", nothing, getSourcePixmap,
        NAME_term, "Determine source for term representation"
    )
]

# PORT: pixmap.c rc_pixmap
const rc_pixmap = nothing

# PORT: pixmap.c pixmap_termnames
const pixmap_termnames = Name[NAME_source]

# PORT: pixmap.c pixmap_decls
const pixmap_decls = ClassDecl(
    var_pixmap, send_pixmap, get_pixmap, rc_pixmap, 1, pixmap_termnames
)

# PORT: pixmap.c makeClassPixmap
@pce function makeClassPixmap(class::Class)::status
    return declareClass(class, pixmap_decls)
end
