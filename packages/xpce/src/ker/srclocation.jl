# UPSTREAM: swipl-devel packages/xpce/src/ker/srclocation.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The static names of getPrintNameSourceLocation (C: `static Name fmt0 = NULL`)."
mutable struct srclocation_state
    fmt0::Union{Nothing, Name}
    fmt1::Union{Nothing, Name}
    fmt2::Union{Nothing, Name}
end
const S_srclocation = srclocation_state(nothing, nothing, nothing)

# PORT: srclocation.c initialiseSourceLocation
@pce function initialiseSourceLocation(
    loc::SourceLocation, file::Name, line::PceInt, linepos::PceInt, length::PceInt
)::status
    if isDefault(line)
        line = NIL
    end
    if isDefault(linepos)
        linepos = NIL
    end
    if isDefault(length)
        length = NIL
    end

    @assign loc file_name file
    @assign loc line_no line
    @assign loc line_pos linepos
    @assign loc length length

    return SUCCEED
end

# PORT: srclocation.c copySourceLocation
@pce function copySourceLocation(loc1::SourceLocation, loc2::SourceLocation)::status
    @assign loc1 file_name loc2.file_name
    @assign loc1 line_no loc2.line_no
    @assign loc1 line_pos loc2.line_pos
    @assign loc1 length loc2.length

    return SUCCEED
end

# PORT: srclocation.c getConvertSourceLocation
@pce function getConvertSourceLocation(
    loc::PceAny, spec::PceAny
)::Union{Nothing, SourceLocation}
    if instanceOfObject(spec, GD.ClassFile)
        f = FileObj(spec)
        abs = getPCE(f, NAME_absolutePath)

        if abs !== nothing
            return newObject(GD.ClassSourceLocation, abs)
        end
    else                                          # instanceOfObject(spec, ClassCharArray)
        ca = CharArray(spec)
        s = ca.data
        i = str_rindex(s, Int(':'))

        if i > 0
            lb = zeros(charA, 20)

            i += 1
            j = 0
            while j < sizeof(lb) - 1 && i + j < s.s_size
                c = str_fetch(s, i + j)

                if Int('0') <= c <= Int('9')
                    lb[j + 1] = c
                else
                    @goto noline
                end
                j += 1
            end
            if j == 0 || j >= sizeof(lb) - 1
                @goto noline
            end

            fn = assignString(PceString(), s)
            fn.s_size = i - 1
            return newObject(
                GD.ClassSourceLocation,
                StringToName(fn),
                toInt(parse(Int, String(lb[1:j])))
            )
        end

        @label noline
        return newObject(GD.ClassSourceLocation, spec)
    end

    return nothing
end

# PORT: srclocation.c getPathSourceLocation
@pce function getPathSourceLocation(loc::SourceLocation)::Union{Nothing, Name}
    name = strName(loc.file_name)

    if startswith(name, '/') || startswith(name, '.')
        return loc.file_name
    else
        home = getPCE(GD.PCE, NAME_home)
        home === nothing && return nothing
        buf = string(strName(home), "/src/", name)

        return CtoName(String(first(codeunits(buf), LINESIZE - 1)))      # snprintf's limit
    end
end

# PORT: srclocation.c getPrintNameSourceLocation
@pce function getPrintNameSourceLocation(loc::SourceLocation)::Union{Nothing, StringObj}
    if S_srclocation.fmt0 === nothing
        S_srclocation.fmt0 = CtoName("%s")
        S_srclocation.fmt1 = CtoName("%s:%d")
        S_srclocation.fmt2 = CtoName("%s:%d:%d")
    end

    if isNil(loc.line_no)
        s = answerObject(GD.ClassString, S_srclocation.fmt0, loc.file_name)
    elseif isNil(loc.line_pos)
        s = answerObject(GD.ClassString, S_srclocation.fmt1, loc.file_name, loc.line_no)
    else
        s = answerObject(
            GD.ClassString, S_srclocation.fmt2, loc.file_name, loc.line_no, loc.line_pos
        )
    end

    return s
end

# ── class declaration ───────────────────────────────────────────────────────

# Type declarations

# PORT: srclocation.c T_initialise as T_initialise_srclocation
const T_initialise_srclocation = String[
    "file=name", "line=[int]*", "line_pos=[int]*", "length=[int]*"
]

# Instance variables

# PORT: srclocation.c var_sourceLocation
const var_sourceLocation = vardecl[
    IV(
        NAME_fileName,
        "name",
        IV_BOTH,
        NAME_location,
        "Name of the file in which the source resides"
    ),
    IV(NAME_lineNo, "int*", IV_BOTH, NAME_location, "Starting line number of the source"),
    IV(NAME_linePos, "int*", IV_BOTH, NAME_location, "Position in the line"),
    IV(NAME_length, "int*", IV_BOTH, NAME_location, "Length in characters")
]

# Send methods

# PORT: srclocation.c send_sourceLocation
const send_sourceLocation = senddecl[
    SM(
        NAME_initialise,
        4,
        T_initialise_srclocation,
        initialiseSourceLocation,
        DEFAULT,
        "Create from file_name and line_no"
    ),
    SM(
        NAME_copy,
        1,
        "source_location",
        copySourceLocation,
        NAME_copy,
        "Copy file_name and line_no from argument"
    )
]

# Get methods

# PORT: srclocation.c get_sourceLocation
const get_sourceLocation = getdecl[
    GM(
        NAME_convert,
        1,
        "source_location",
        "char_array|file",
        getConvertSourceLocation,
        DEFAULT,
        "Convert `file', `path-name' and `path-name:line-no'"
    ),
    GM(
        NAME_path,
        0,
        "name",
        nothing,
        getPathSourceLocation,
        NAME_path,
        "Get absolute path-name of source file"
    ),
    GM(
        NAME_printName,
        0,
        "string",
        nothing,
        getPrintNameSourceLocation,
        NAME_textual,
        "Printed representation as %s[:%d[:%d]]"
    )
]

# Resources

# PORT: srclocation.c rc_sourceLocation
const rc_sourceLocation = nothing

# Class declaration

# PORT: srclocation.c sourceLocation_termnames
const sourceLocation_termnames = Name[NAME_fileName, NAME_lineNo]

# PORT: srclocation.c sourceLocation_decls
const sourceLocation_decls = @ClassDecl(
    var_sourceLocation,
    send_sourceLocation,
    get_sourceLocation,
    rc_sourceLocation,
    2,
    sourceLocation_termnames
)

# PORT: srclocation.c makeClassSourceLocation
@pce function makeClassSourceLocation(class::Class)::status
    return declareClass(class, sourceLocation_decls)
end
