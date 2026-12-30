# UPSTREAM: swipl-devel packages/xpce/src/gra/elevation.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: elevation.c ElevationTable as elevation_state
"The changing static of elevation.c."
mutable struct elevation_state
    ElevationTable::HashTable      # @elevations
    elevation_state() = new()
end
const S_elevation = elevation_state()

# PORT: elevation.c initialiseElevation
@pce function initialiseElevation(
    e::Elevation, name::PceAny,
    height::PceInt, colour::PceAny, relief::PceAny, shadow::PceAny,
    kind::Name, bg::PceAny
)::status
    if isDefault(name)
        name = NIL
    end

    @assign e name name
    @assign e background bg

    if isDefault(height) && isInteger(name)
        height = name
    end

    if notDefault(colour)
        @assign e colour colour
    end
    if notDefault(relief)
        @assign e relief relief
    end
    if notDefault(shadow)
        @assign e shadow shadow
    end
    if notDefault(kind)
        @assign e kind kind
    end
    if notDefault(height)
        @assign e height height
    end

    obtainClassVariablesObject(e)

    if notNil(name)
        appendHashTable(S_elevation.ElevationTable, name, e)
    end

    return SUCCEED
end

# PORT: elevation.c getLookupElevation
@pce function getLookupElevation(
    receiver::PceAny, name::PceAny,
    height::PceInt, colour::PceAny, relief::PceAny, shadow::PceAny,
    kind::Name, bg::PceAny
)::Union{Nothing, Elevation}
    e::Union{Nothing, Elevation} = getMemberHashTable(S_elevation.ElevationTable, name)

    if e !== nothing &&
        isName(name) &&
        (isDefault(height) || height == e.height) &&
        (isDefault(colour) || colour == e.colour) &&
        (isDefault(bg) || bg == e.background) &&
        (isDefault(relief) || relief == e.relief) &&
        (isDefault(shadow) || shadow == e.shadow) &&
        (isDefault(kind) || kind == e.kind)
        return e
    end
    if e !== nothing &&
        isInteger(name) &&
        isDefault(height) &&
        isDefault(colour) &&
        isDefault(bg) &&
        isDefault(relief) &&
        isDefault(shadow) &&
        isDefault(kind)
        return e
    end

    return nothing
end

# PORT: elevation.c getConvertElevation
@pce function getConvertElevation(receiver::PceAny, val::PceAny)::Union{Nothing, Elevation}
    e = getLookupElevation(
        receiver, val, DEFAULT, DEFAULT, DEFAULT, DEFAULT, DEFAULT, DEFAULT
    )
    if e !== nothing
        return e
    end

    if (i = toInteger(val)) !== nothing
        return answerObject(GD.ClassElevation, i, i)
    end

    return nothing
end

# PORT: elevation.c unlinkElevation
@pce function unlinkElevation(e::Elevation)::status
    if notNil(e.name)
        deleteHashTable(S_elevation.ElevationTable, e.name)
    end

    return SUCCEED
end

# ── attributes ────────────────────────────────────────────────────────────────────────

# PORT: elevation.c attributeElevation
@pce function attributeElevation(e::Elevation, att::Name, val::PceAny)::status
    if notNil(e.name)
        return errorPce(e, NAME_readOnly)
    end

    return slotObject(e, att, val)
end

# PORT: elevation.c heightElevation
@pce function heightElevation(e::Elevation, height::PceInt)::status
    return attributeElevation(e, NAME_height, height)
end

# PORT: elevation.c colourElevation
@pce function colourElevation(e::Elevation, colour::PceAny)::status
    return attributeElevation(e, NAME_colour, colour)
end

# PORT: elevation.c backgroundElevation
@pce function backgroundElevation(e::Elevation, colour::PceAny)::status
    return attributeElevation(e, NAME_background, colour)
end

# PORT: elevation.c reliefElevation
@pce function reliefElevation(e::Elevation, colour::PceAny)::status
    return attributeElevation(e, NAME_relief, colour)
end

# PORT: elevation.c shadowElevation
@pce function shadowElevation(e::Elevation, colour::PceAny)::status
    return attributeElevation(e, NAME_shadow, colour)
end

# PORT: elevation.c kindElevation
@pce function kindElevation(e::Elevation, kind::Name)::status
    return attributeElevation(e, NAME_kind, kind)
end

# PORT: elevation.c getModifyElevation
@pce function getModifyElevation(
    e::Elevation, att::Name, val::PceAny
)::Union{Nothing, Elevation}
    if notNil(e.name)
        height = e.height
        colour = e.colour
        relief = e.relief
        shadow = e.shadow
        bg = e.background
        kind::PceAny = e.kind

        if att == NAME_height
            height = val
        elseif att == NAME_colour
            colour = val
        elseif att == NAME_relief
            relief = val
        elseif att == NAME_shadow
            shadow = val
        elseif att == NAME_kind
            kind = val
        elseif att == NAME_background
            bg = val
        end

        return answerObject(
            GD.ClassElevation, NIL, height, colour, relief, shadow, kind, bg
        )
    else
        attributeElevation(e, att, val)
        return e
    end
end

# ── class declaration ─────────────────────────────────────────────────────────────────

# PORT: elevation.c T_modify as T_modify_elevation
const T_modify_elevation = [
    "attribute={height,colour,relief,shadow,kind,background}",
    "value=any"
]

# PORT: elevation.c T_initialise as T_initialise_elevation
const T_initialise_elevation = [
    "name=[name|int]*",
    "height=[int]",
    "colour=[{hilited,reduced}|colour]",
    "relief=[colour]",
    "shadow=[colour]",
    "kind=[{3d,shadow}]",
    "background=[{reduced}|colour]"
]

# PORT: elevation.c T_cbg as T_cbg_elevation
const T_cbg_elevation = "[{hilited,reduced}|colour]"

# PORT: elevation.c var_elevation
const var_elevation = vardecl[
    IV(NAME_name, "name|int*", IV_GET, NAME_name, "Name for reuse"),
    SV(
        NAME_height, "int", IV_GET | IV_STORE, heightElevation,
        NAME_appearance, "Height above the surface"
    ),
    SV(
        NAME_colour, T_cbg_elevation, IV_GET | IV_STORE, colourElevation,
        NAME_appearance, "Colour to paint the `top'"
    ),
    SV(
        NAME_background, T_cbg_elevation, IV_GET | IV_STORE, backgroundElevation,
        NAME_appearance, "Colour when area is lowered"
    ),
    SV(
        NAME_relief, "[colour]", IV_GET | IV_STORE, reliefElevation,
        NAME_appearance, "Colour used at `light' side"
    ),
    SV(
        NAME_shadow, "[colour]", IV_GET | IV_STORE, shadowElevation,
        NAME_appearance, "Colour used at `dark' side"
    ),
    SV(
        NAME_kind, "{3d,shadow}", IV_GET | IV_STORE, kindElevation,
        NAME_appearance, "How the elevation is realised"
    )
]

# PORT: elevation.c send_elevation
const send_elevation = senddecl[
    SM(
        NAME_initialise, 7, T_initialise_elevation, initialiseElevation,
        DEFAULT, "Create elevation from name, height and colours"
    ),
    SM(NAME_unlink, 0, nothing, unlinkElevation, DEFAULT, "Delete from @elevations")
]

# PORT: elevation.c get_elevation
const get_elevation = getdecl[
    GM(
        NAME_convert, 1, "elevation", "name|int", getConvertElevation,
        DEFAULT, "Convert name to object (reuse) or int to height"
    ),
    GM(
        NAME_lookup, 7, "elevation", T_initialise_elevation, getLookupElevation,
        DEFAULT, "Lookup from @elevations"
    ),
    GM(
        NAME_modify, 2, "elevation", T_modify_elevation, getModifyElevation,
        NAME_appearance, "Return modified (new) elevation object"
    )
]

# PORT: elevation.c rc_elevation
const rc_elevation = classvardecl[
    RC(NAME_colour, T_cbg_elevation, "@default", "Colour of the top"),
    RC(NAME_height, "int", "2", "Default height of the evaluation"),
    RC(NAME_kind, "{3d,shadow}", "3d", "How the elevation is realised"),
    RC(NAME_relief, "[colour]", "@default", "Colour of lighted sides"),
    RC(NAME_shadow, "[colour]", "@default", "Colour of dark sides")
]

# PORT: elevation.c elevation_termnames
const elevation_termnames = Name[
    NAME_name,
    NAME_height,
    NAME_colour,
    NAME_relief,
    NAME_shadow
]

# PORT: elevation.c elevation_decls
const elevation_decls = ClassDecl(
    var_elevation, send_elevation, get_elevation, rc_elevation, 5, elevation_termnames
)

# PORT: elevation.c makeClassElevation
@pce function makeClassElevation(class::Class)::status
    declareClass(class, elevation_decls)

    cloneStyleClass(class, NAME_none)

    S_elevation.ElevationTable = globalObject(NAME_elevations, GD.ClassHashTable)

    return SUCCEED
end
