# UPSTREAM: swipl-devel packages/xpce/src/itf/hostdata.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# Written is the QUICK_AND_DIRTY branch, which hostdata.c defines. The `void *h` of the host is a `hostHandle`.

# ── public interface ─────────────────────────────────────────�

# PORT: hostdata.c CtoHostData
@pce function CtoHostData(class::Class, h::hostHandle, flags::Int)::HostData
    hd::HostData = allocObject(class, true)

    hd.handle = h
    setFlag(hd, F_ISHOSTDATA | F_NOTANY)
    class.no_created = inc(class.no_created)
    clearCreatingObj(hd)

    if flags & PCE_ANSWER != 0
        pushAnswerObject(hd)
    end

    return hd
end

# PORT: hostdata.c setHostDataHandle
@pce function setHostDataHandle(hd::HostData, h::hostHandle)::Nothing
    hd.handle = h
end

# PORT: hostdata.c getHostDataHandle
"The handle of a host_data object, NULL for any other value (which C reads through a `HostData` too)."
@pce function getHostDataHandle(hd::PceAny)::hostHandle
    if isHostData(hd)
        return HostData(hd).handle
    end

    return nothing
end

# PORT: hostdata.c freeHostData
@pce function freeHostData(hd::HostData)::status
    if refsObject(hd) == 0
        class = classOfObject(hd)

        if !onFlag(hd, F_FREED)
            class.no_freed = inc(class.no_freed)
            unalloc(valInt(class.instance_size), hd)
        end
        return SUCCEED
    end

    return FAIL
end

# PORT: hostdata.c makeAnyHostData
@pce function makeAnyHostData(hd::HostData)::Nothing
    clearFlag(hd, F_NOTANY)
end

# ── class ───────────────────────────────────────────────

# PORT: hostdata.c initialiseHostData
@pce function initialiseHostData(hd::HostData, h::PceAny)::status
    return errorPce(classOfObject(hd), NAME_cannotCreateInstances)
end

# PORT: hostdata.c getPrintNameHostData
@pce function getPrintNameHostData(hd::HostData)::Union{Nothing, StringObj}
    tmp = codeunits(
        string("@", valInt(PointerToInt(hd)), "/", strName(classOfObject(hd).name))
    )

    return CtoString(String(tmp[1:min(end, 24)]))      # C: snprintf() into char tmp[25]
end

# ── class declaration ─────────────────────────────────────────

# PORT: hostdata.c var_host_data
const var_host_data = vardecl[IV(
    NAME_handle, "alien:void *", IV_NONE,
    NAME_storage, "Foreign-data handle"
),]

# PORT: hostdata.c send_host_data
const send_host_data = senddecl[SM(
    NAME_initialise, 1, "alien:void *", initialiseHostData,
    DEFAULT, "Create from handle"
),]

# PORT: hostdata.c get_host_data
const get_host_data = getdecl[GM(
    NAME_printName, 0, "text=string", nothing, getPrintNameHostData,
    DEFAULT, "Returns string holding @<ref>/<class>"
),]

# PORT: hostdata.c rc_host_data
const rc_host_data = nothing

# PORT: hostdata.c host_data_termnames
const host_data_termnames = Name[NAME_handle]

# PORT: hostdata.c host_data_decls
const host_data_decls = ClassDecl(
    var_host_data, send_host_data, get_host_data, rc_host_data, 1, host_data_termnames
)

# PORT: hostdata.c makeClassHostData
@pce function makeClassHostData(class::Class)::status
    return declareClass(class, host_data_decls)
end

# class(host_method, host_data) is a marker subclass used to wrap opaque host-side method handles in method->message. It exists so
# the slot type can be `code|host_method` rather than `code|host_data`: a plain host_data type would also accept
# class(prolog_term) instances, causing the converter to wrap any Prolog compound (e.g. a code-object constructor like message/3)
# as a Prolog-term handle instead of constructing the intended object.

# PORT: hostdata.c host_method_decls
const host_method_decls = ClassDecl(
    nothing, nothing, nothing, nothing, ARGC_INHERIT, nothing
)

# PORT: hostdata.c makeClassHostMethod
@pce function makeClassHostMethod(class::Class)::status
    return declareClass(class, host_method_decls)
end
