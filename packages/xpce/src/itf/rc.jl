# UPSTREAM: swipl-devel packages/xpce/src/itf/rc.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: rc.c initialiseRC
"`rc_class` is a name or @default (C declares it a `Class`)."
@pce function initialiseRC(rc::RC, name::Name, rc_class::Name)::status
    if !initialiseSourceSink(SourceSink(rc))
        return FAIL
    end

    @assign rc name name
    @assign rc rc_class rc_class

    getHostContext = GD.TheCallbackFunctions.getHostContext
    if getHostContext !== nothing
        context::PceAny = callField(
            PceAny, getHostContext, isdefined(GD, :HOST) ? GD.HOST : nothing
        )

        @assign rc context context
    end

    return SUCCEED
end

# PORT: rc.c getConvertRC
@pce function getConvertRC(class::Class, name::Name)::Union{Nothing, RC}
    return answerObject(GD.ClassRC, name)
end

# ── properties ────────────────────────────────────────────�

# PORT: rc.c existsRC
@pce function existsRC(rc::RC)::status
    catchErrorPce(GD.PCE, NAME_openFile)
    s = Sopen_object(rc, "rbr")
    catchPopPce(GD.PCE)

    if s !== nothing
        Sclose(s)
        return SUCCEED
    end

    return FAIL
end

# PORT: rc.c accessRC
@pce function accessRC(rc::RC, mode::Name)::status
    if mode == NAME_read
        return existsRC(rc)
    end

    return FAIL
end

# ── class declaration ─────────────────────────────────────────

# PORT: rc.c T_initialise as T_initialise_rc
const T_initialise_rc = ["name=name", "class=[name]"]

# PORT: rc.c var_rc
const var_rc = vardecl[
    IV(
        NAME_name, "name", IV_BOTH,
        NAME_name, "Name of the resource"
    ),
    IV(
        NAME_class, "[name]", IV_BOTH,
        NAME_name, "Class of the resource (@default: don't care)"
    ),
    IV(
        NAME_context, "any*", IV_GET,
        NAME_storage, "Host context information"
    )
]

# PORT: rc.c send_rc
const send_rc = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_rc, initialiseRC,
        DEFAULT, "Create from name and class"
    ),
    SM(
        NAME_access, 1, "mode={read,write,append,execute}", accessRC,
        NAME_test, "Test if resource has access"
    ),
    SM(
        NAME_exists, 0, nothing, existsRC,
        NAME_test, "Test if resource exists"
    )
]

# PORT: rc.c get_rc
const get_rc = getdecl[GM(
    NAME_convert, 1, "resource", "name=name", getConvertRC,
    DEFAULT, "Convert name to resource"
),]

# PORT: rc.c rc_rc
const rc_rc = nothing

# PORT: rc.c rc_termnames
const rc_termnames = Name[NAME_name, NAME_class]

# PORT: rc.c rc_decls
const rc_decls = ClassDecl(var_rc, send_rc, get_rc, rc_rc, 2, rc_termnames)

# PORT: rc.c makeClassRC
@pce function makeClassRC(class::Class)::status
    return declareClass(class, rc_decls)
end
