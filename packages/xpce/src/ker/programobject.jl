# UPSTREAM: swipl-devel packages/xpce/src/ker/programobject.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class program_object, the super-class of everything that is code: it holds the debugging flags (`dflags`).

# PORT: programobject.c initialiseProgramObject
@pce function initialiseProgramObject(obj::PceAny)::status
    o = ProgramObject(obj)

    o.dflags = ZERO.u | D_SYSTEM

    return SUCCEED
end

# PORT: programobject.c initialiseNewSlotProgramObject
@pce function initialiseNewSlotProgramObject(obj::ProgramObject, var::Variable)::status
    if var.name == NAME_dflags
        obj.dflags = ZERO.u
    end

    return SUCCEED
end

# PORT: programobject.c nameToTraceFlag
@pce function nameToTraceFlag(name::Name)::UInt
    if name == NAME_enter
        return D_TRACE_ENTER
    elseif name == NAME_exit
        return D_TRACE_EXIT
    elseif name == NAME_fail
        return D_TRACE_FAIL
    else # if ( name == NAME_full || isDefault(what) )
        return D_TRACE
    end
end

# PORT: programobject.c nameToBreakFlag
@pce function nameToBreakFlag(name::Name)::UInt
    if name == NAME_enter
        return D_BREAK_ENTER
    elseif name == NAME_exit
        return D_BREAK_EXIT
    elseif name == NAME_fail
        return D_BREAK_FAIL
    else # if ( name == NAME_full || isDefault(what) )
        return D_BREAK
    end
end

# PORT: programobject.c traceProgramObject
@pce function traceProgramObject(obj::ProgramObject, what::Name, val::BoolObj)::status
    flag = nameToTraceFlag(what)

    if val != OFF
        setDFlag(obj, flag)
        debuggingPce(GD.PCE, ON)
    else
        clearDFlag(obj, flag)
    end

    return SUCCEED
end

# PORT: programobject.c getTraceProgramObject
@pce function getTraceProgramObject(obj::ProgramObject, what::Name)::BoolObj
    flag = nameToTraceFlag(what)

    return onDFlag(obj, flag) ? ON : OFF
end

# PORT: programobject.c breakProgramObject
@pce function breakProgramObject(obj::ProgramObject, what::Name, val::BoolObj)::status
    flag = nameToBreakFlag(what)

    if val != OFF
        setDFlag(obj, flag)
        debuggingPce(GD.PCE, ON)
    else
        clearDFlag(obj, flag)
    end

    return SUCCEED
end

# PORT: programobject.c getBreakProgramObject
@pce function getBreakProgramObject(obj::ProgramObject, what::Name)::BoolObj
    flag = nameToBreakFlag(what)

    return onDFlag(obj, flag) ? ON : OFF
end

# PORT: programobject.c systemProgramObject
@pce function systemProgramObject(obj::ProgramObject, val::BoolObj)::status
    if val == ON
        setDFlag(obj, D_SYSTEM)
    else
        clearDFlag(obj, D_SYSTEM)
    end

    return SUCCEED
end

# PORT: programobject.c getSystemProgramObject
@pce function getSystemProgramObject(obj::ProgramObject)::BoolObj
    return onDFlag(obj, D_SYSTEM) ? ON : OFF
end

# PORT: programobject.c setDFlagProgramObject
@pce function setDFlagProgramObject(obj::PceAny, mask::UInt)::Nothing
    po = ProgramObject(obj)

    po.dflags |= mask
end

# PORT: programobject.c clearDFlagProgramObject
@pce function clearDFlagProgramObject(obj::PceAny, mask::UInt)::Nothing
    po = ProgramObject(obj)

    po.dflags &= ~mask
end

# ── class declaration ───────────────────────────────────────────────────────────────────

# PORT: programobject.c T_debug as T_debug_programobject
const T_debug_programobject = String["ports=[{full,enter,exit,fail}]", "value=[bool]"]

# PORT: programobject.c var_programObject
const var_programObject = vardecl[IV(
    NAME_dflags,
    "alien:uintptr_t",
    IV_NONE,
    NAME_debugging,
    "Debugging-flags of the program_object"
)]

# PORT: programobject.c send_programObject
const send_programObject = senddecl[
    SM(
        NAME_initialise,
        0,
        nothing,
        initialiseProgramObject,
        DEFAULT,
        "Create program_object"
    ),
    SM(
        NAME_initialiseNewSlot,
        1,
        "variable",
        initialiseNewSlotProgramObject,
        NAME_compatibility,
        "Initialise <-dflags"
    ),
    SM(
        NAME_break,
        2,
        T_debug_programobject,
        breakProgramObject,
        NAME_debugging,
        "set/clear break-point on object"
    ),
    SM(
        NAME_trace,
        2,
        T_debug_programobject,
        traceProgramObject,
        NAME_debugging,
        "set/clear trace-point on object"
    ),
    SM(NAME_system, 1, "bool", systemProgramObject, NAME_meta, "System defined object?")
]

# PORT: programobject.c get_programObject
const get_programObject = getdecl[
    GM(
        NAME_break,
        1,
        "bool",
        "port=[{enter,exit,fail}]",
        getBreakProgramObject,
        NAME_debugging,
        "Current setting of break-point"
    ),
    GM(
        NAME_trace,
        1,
        "bool",
        "port=[{enter,exit,fail}]",
        getTraceProgramObject,
        NAME_debugging,
        "Current setting of trace-point"
    ),
    GM(
        NAME_system,
        0,
        "bool",
        nothing,
        getSystemProgramObject,
        NAME_meta,
        "System defined object?"
    )
]

# PORT: programobject.c rc_programObject
const rc_programObject = nothing

# PORT: programobject.c programObject_decls
const programObject_decls = ClassDecl(
    var_programObject, send_programObject, get_programObject, rc_programObject, 0, nothing
)

# PORT: programobject.c makeClassProgramObject
@pce function makeClassProgramObject(class::Class)::status
    declareClass(class, programObject_decls)
    # do not save <-dflags; loading uses ->initialise_new_slot
    setLoadStoreFunctionClass(class, nothing, SendFunc(storeSlotsObject))

    return SUCCEED
end
