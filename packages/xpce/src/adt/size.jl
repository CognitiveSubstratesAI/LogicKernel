# UPSTREAM: swipl-devel packages/xpce/src/adt/size.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class size: a width and a height.

# PORT: size.c initialiseSize
@pce function initialiseSize(s::Size, w::PceInt, h::PceInt)::status
    if isDefault(w)
        w = ZERO
    end
    if isDefault(h)
        h = ZERO
    end
    @assign s w w
    @assign s h h

    return SUCCEED
end

# PORT: size.c getConvertSize
@pce function getConvertSize(class::Class, name::Name)::Union{Nothing, Size}
    w = Ref{Cint}(0)
    h = Ref{Cint}(0)

    if isstrA(name.data)
        text = strName(name)
        n = @ccall sscanf(
            text::Ptr{UInt8}, "%dx%d"::Ptr{UInt8}; w::Ref{Cint}, h::Ref{Cint}
        )::Cint
        if n != 2 && GD.syntax.uppercase
            n = @ccall sscanf(
                text::Ptr{UInt8}, "%dX%d"::Ptr{UInt8}; w::Ref{Cint}, h::Ref{Cint}
            )::Cint
        end
        n == 2 && return newObject(GD.ClassSize, toInt(Int(w[])), toInt(Int(h[])))
    end

    return nothing
end

# PORT: size.c getPrintNameSize
@pce function getPrintNameSize(s::Size)::Union{Nothing, StringObj}
    buf = string(valInt(s.w), "x", valInt(s.h))
    return CtoString(buf)
end

# PORT: size.c equalSize
@pce function equalSize(s::Size, s2::Size)::status
    return s.w == s2.w && s.h == s2.h
end

# PORT: size.c unionSize
@pce function unionSize(s::Size, s2::Size)::status
    if valInt(s.w) < valInt(s2.w)
        @assign s w s2.w
    end
    if valInt(s.h) < valInt(s2.h)
        @assign s h s2.h
    end
    return SUCCEED
end

# PORT: size.c copySize
@pce function copySize(s::Size, s2::Size)::status
    @assign s w s2.w
    @assign s h s2.h

    return SUCCEED
end

# PORT: size.c setSize
# SYNC: 11.1.0 xpce fa30f2bfa
@pce function setSize(s::Size, w::PceInt, h::PceInt)::status
    if notDefault(w)
        @assign s w w
    end
    if notDefault(h)
        @assign s h h
    end

    return SUCCEED
end

# PORT: size.c offsetSize
@pce function offsetSize(s::Size, w::PceInt, h::PceInt)::status
    @assign s w add(w, s.w)
    @assign s h add(h, s.h)

    return SUCCEED
end

# ── CLASS DECLARATION ─────────────────────────────────────────────────────────────────────────────

# PORT: size.c T_widthADintD_heightADintD as T_widthADintD_heightADintD_size
const T_widthADintD_heightADintD_size = String["width=[int]", "height=[int]"]

# PORT: size.c T_offset as T_offset_size
const T_offset_size = String["width=int", "height=int"]

# PORT: size.c var_size
const var_size = vardecl[
    IV(NAME_width, "int", IV_BOTH, NAME_dimension, "Width (W) of the size"),
    IV(NAME_height, "int", IV_BOTH, NAME_dimension, "Height (H) of the size")
]

# PORT: size.c send_size
const send_size = senddecl[
    SM(
        NAME_initialise, 2, T_widthADintD_heightADintD_size, initialiseSize,
        DEFAULT, "Create size from width and height"
    ),
    SM(
        NAME_offset, 2, T_offset_size, offsetSize,
        NAME_calculate, "Add 1st argument to W, 2nd to H"
    ),
    SM(
        NAME_set, 2, T_widthADintD_heightADintD_size, setSize,
        NAME_calculate, "Set W and H from arguments"
    ),
    SM(
        NAME_union, 1, "size", unionSize,
        NAME_calculate, "set W and H to maximum of the two"
    ),
    SM(NAME_equal, 1, "size", equalSize, NAME_compare, "Test if equal to argument"),
    SM(NAME_copy, 1, "size", copySize, NAME_copy, "Copy W and H from argument")
]

# PORT: size.c get_size
const get_size = getdecl[
    GM(NAME_convert, 1, "size", "name", getConvertSize, NAME_textual, "Convert text `WxH'"),
    GM(
        NAME_printName, 0, "string", nothing, getPrintNameSize,
        NAME_textual, "Printed representation as %dx%d"
    )
]

# PORT: size.c rc_size
const rc_size = nothing

# PORT: size.c size_termnames
const size_termnames = Name[NAME_width, NAME_height]

# PORT: size.c size_decls
const size_decls = ClassDecl(var_size, send_size, get_size, rc_size, 2, size_termnames)

# PORT: size.c makeClassSize
@pce function makeClassSize(class::Class)::status
    return declareClass(class, size_decls)
end
