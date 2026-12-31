# UPSTREAM: swipl-devel packages/xpce/src/ker/variable.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: variable.c createVariable
@pce function createVariable(
    name::Name, type::PceType, access::Name
)::Union{Nothing, Variable}
    var::Variable = alloc(structsize(Variable))
    initHeaderObj(var, GD.ClassObjOfVariable)
    var.name = NIL
    var.access = NIL
    var.group = NIL
    var.offset = NIL
    var.type = NIL
    var.dflags = ZERO.u                     # C: (uintptr_t) ZERO
    var.context = NIL
    var.summary = NIL
    var.init_function = NIL
    var.alloc_value = NIL

    initialiseVariable(var, name, type, access, DEFAULT, DEFAULT, DEFAULT) || return nothing
    createdObject(var, NAME_new)

    return var
end

# PORT: variable.c initialiseVariable
@pce function initialiseVariable(
    var::Variable, name::Name, type::PceType, access::Name, doc::StringObj, group::Name,
    initial::PceAny
)::status
    initialiseBehaviour(var, name, NIL)

    isDefault(type) && (type = GD.TypeAny)
    isDefault(access) && (access = NAME_both)
    isDefault(doc) && (doc = StringObj(NIL))

    @assign var group group
    @assign var access access
    @assign var offset ZERO
    @assign var summary doc

    var.alloc_value = NIL
    typeVariable(var, type)
    if notDefault(initial)
        initialValueVariable(var, initial)
    else
        if !includesType(type, GD.TypeNil) && includesType(type, GD.TypeDefault)
            initialValueVariable(var, DEFAULT)
        end
    end

    return SUCCEED
end

# PORT: variable.c typeVariable
@pce function typeVariable(var::Variable, type::PceType)::status
    @assign var type type
    clearDFlag(var, D_CLONE | D_SAVE)

    if type.kind == NAME_alien
        setDFlag(var, D_CLONE_ALIEN | D_ALIEN)
        var.alloc_value = nothing
    else
        setDFlag(var, D_SAVE_NORMAL)
        setDFlag(var, D_CLONE_RECURSIVE)
    end

    return SUCCEED
end

# PORT: variable.c cloneStyleVariable
@pce function cloneStyleVariable(var::Variable, style::Name)::status
    clearDFlag(var, D_CLONE)

    if style == NAME_recursive
        setDFlag(var, D_CLONE_RECURSIVE)
    elseif style == NAME_reference
        setDFlag(var, D_CLONE_REFERENCE)
    elseif style == NAME_value
        setDFlag(var, D_CLONE_VALUE)
    elseif style == NAME_alien
        setDFlag(var, D_CLONE_ALIEN)
    elseif style == NAME_nil
        setDFlag(var, D_CLONE_NIL)
    elseif style == NAME_referenceChain
        setDFlag(var, D_CLONE_REFCHAIN)
    else
        return FAIL
    end

    return SUCCEED
end

# PORT: variable.c saveStyleVariable
@pce function saveStyleVariable(var::Variable, style::Name)::status
    clearDFlag(var, D_SAVE)

    if style == NAME_normal
        setDFlag(var, D_SAVE_NORMAL)
    elseif style == NAME_nil
        setDFlag(var, D_SAVE_NIL)
    else
        return FAIL
    end

    return SUCCEED
end

# PORT: variable.c getCloneStyleVariable
@pce function getCloneStyleVariable(var::Variable)::Union{Nothing, Name}
    onDFlag(var, D_CLONE_RECURSIVE) && return NAME_recursive
    onDFlag(var, D_CLONE_REFERENCE) && return NAME_reference
    onDFlag(var, D_CLONE_REFCHAIN) && return NAME_referenceChain
    onDFlag(var, D_CLONE_VALUE) && return NAME_value
    onDFlag(var, D_CLONE_ALIEN) && return NAME_alien
    onDFlag(var, D_CLONE_NIL) && return NAME_nil

    return nothing
end

# PORT: variable.c getSaveStyleVariable
@pce function getSaveStyleVariable(var::Variable)::Union{Nothing, Name}
    onDFlag(var, D_SAVE_NORMAL) && return NAME_normal
    onDFlag(var, D_SAVE_NIL) && return NAME_nil

    return nothing
end

# PORT: variable.c sendAccessVariable
@pce function sendAccessVariable(var::Variable)::status
    return var.access == NAME_both || var.access == NAME_send
end

# PORT: variable.c getAccessVariable
@pce function getAccessVariable(var::Variable)::status
    return var.access == NAME_both || var.access == NAME_get
end

# PORT: variable.c getArgumentTypeVariable
@pce function getArgumentTypeVariable(var::Variable, n::PceInt)::Union{Nothing, PceType}
    if sendAccessVariable(var) && (isDefault(n) || n == ONE)
        return var.type
    end

    return nothing
end

# PORT: variable.c getTypesVariable
"""
As `method<-types`: the argument types. Sending to the variable takes a value of its type, getting it takes no arguments.
Fails if the variable is not accessible.
"""
@pce function getTypesVariable(var::Variable)::Union{Nothing, PceVector}
    sendAccessVariable(var) && return answerObject(GD.ClassVector, var.type)
    getAccessVariable(var) && return answerObject(GD.ClassVector)

    return nothing
end

# PORT: variable.c getReturnTypeVariable
@pce function getReturnTypeVariable(var::Variable)::Union{Nothing, PceType}
    getAccessVariable(var) && return var.type

    return nothing
end

# ── INITIAL VALUE ───────────────────────────────────────────────────────────

# PORT: variable.c allocValueVariable
@pce function allocValueVariable(var::Variable, value::PceAny)::status
    old = var.alloc_value

    var.alloc_value = value
    if isObject(value) && !isProtectedObj(value)
        addRefObject(var, value)
    end
    if isObject(old) && !isProtectedObj(old)
        delRefObject(var, old)
    end

    return SUCCEED
end

# PORT: variable.c getAllocValueVariable
@pce function getAllocValueVariable(var::Variable)::PceAny
    return var.alloc_value                  # alien = NULL --> fail
end

# PORT: variable.c initFunctionVariable
@pce function initFunctionVariable(var::Variable, f::PceAny)::status
    @assign var init_function f

    if instanceOfObject(var.context, GD.ClassClass)
        unallocInstanceProtoClass(var.context)
    end

    return SUCCEED
end

# PORT: variable.c is_shareable
@pce function is_shareable(value::PceAny)::Bool
    return instanceOfObject(value, GD.ClassConstant) ||
           instanceOfObject(value, GD.ClassName) ||
           isInteger(value)
end

# PORT: variable.c initialValueVariable
@pce function initialValueVariable(var::Variable, value::PceAny)::status
    if is_shareable(value)
        val::PceAny = checkType(value, var.type, NIL)

        if val === nothing
            return errorPce(value, NAME_unexpectedType, var.type)
        end

        if val == value || is_shareable(val)            # still the case?
            allocValueVariable(var, val)
            initFunctionVariable(var, NIL)

            return SUCCEED
        else
            value = val
        end
    end

    allocValueVariable(var, NIL)
    initFunctionVariable(var, value)

    return SUCCEED
end

# ── EXECUTION ───────────────────────────────────────────────────────────────

# PORT: variable.c sendVariable
@pce function sendVariable(var::Variable, rec::PceAny, val::PceAny)::status
    field = valInt(var.offset)

    value::PceAny = checkType(val, var.type, rec)
    if value === nothing
        return errorTypeMismatch(rec, var, 1, var.type, val)
    end

    assignField(rec::instance, field, value)

    return SUCCEED
end

# PORT: variable.c getGetVariable
@pce function getGetVariable(var::Variable, rec::PceAny)::PceAny
    field = valInt(var.offset)
    slots = (rec::instance).slots
    word = slots[field + 1]
    word isa AlienWord && return nothing    # no `Any`: only the methods of its class read an alien word
    rval::PceAny = word

    if isClassDefault(rval)
        value::PceAny = getClassVariableValueObject(rec, var.name)

        if value !== nothing
            v2::PceAny = checkType(value, var.type, rec)

            if v2 !== nothing
                assignField(rec::instance, field, v2)
                return v2
            else
                errorPce(var, NAME_incompatibleClassVariable)
                return nothing
            end
        elseif instanceOfObject(rec, GD.ClassClass) && Class(rec::instance).realised != ON
            realiseClass(rec)
            rval = slots[field + 1]::PceAny
        else
            errorPce(var, NAME_noClassVariable)
            return nothing
        end
    end

    return rval
end

# PORT: variable.c getGroupVariable
@pce function getGroupVariable(v::Variable)::Union{Nothing, Name}
    if isDefault(v.group)
        context = v.context

        instanceOfObject(context, GD.ClassClass) || return nothing
        class = Class(context).super_class
        while notNil(class)
            vector = class.instance_variables

            for n in 0:(valInt(vector.size) - 1)
                var::Variable = (vector.elements::Vector{PceAny})[n + 1]

                if var.name == v.name && notDefault(var.group)
                    return var.group
                end
            end
            class = class.super_class
        end

        return nothing
    end

    return v.group
end

# ── MANUAL SUPPORT ──────────────────────────────────────────────────────────

# PORT: variable.c getAccessArrowVariable
@pce function getAccessArrowVariable(v::Variable)::Union{Nothing, Name}
    v.access == NAME_none && return CtoName("-")
    v.access == NAME_get && return CtoName("<-")
    v.access == NAME_send && return CtoName("->")
    v.access == NAME_both && return CtoName("<->")

    return nothing
end

# PORT: variable.c getContextNameVariable
@pce function getContextNameVariable(v::Variable)::Name
    if instanceOfObject(v.context, GD.ClassClass)
        class::Class = v.context

        return class.name
    end

    return CtoName("???")
end

# PORT: variable.c getManIdVariable
@pce function getManIdVariable(v::Variable)::Union{Nothing, Name}
    nm = charW[]
    ctx = getContextNameVariable(v)
    len = Ref(0)

    push!(nm, 'V')
    push!(nm, '.')
    wc = nameToWC(ctx, len)
    append!(nm, @view wc[1:len[]])
    push!(nm, '.')
    wc = nameToWC(v.name, len)
    append!(nm, @view wc[1:len[]])

    return WCToName(nm, length(nm))
end

# PORT: variable.c getManIndicatorVariable
@pce function getManIndicatorVariable(v::Variable)::Union{Nothing, Name}
    return CtoName("V")
end

# PORT: variable.c getManSummaryVariable
@pce function getManSummaryVariable(v::Variable)::Union{Nothing, StringObj}
    tb::TextBuffer = newObject(GD.ClassTextBuffer)
    tb.undo_buffer_size = ZERO
    CAppendTextBuffer(tb, "V\t")

    if instanceOfObject(v.context, GD.ClassClass)
        class::Class = v.context

        appendTextBuffer(tb, class.name, ONE)
        CAppendTextBuffer(tb, " ")
    end

    appendTextBuffer(tb, getAccessArrowVariable(v), ONE)
    appendTextBuffer(tb, v.name, ONE)
    CAppendTextBuffer(tb, ": ")
    appendTextBuffer(tb, v.type.fullname, ONE)
    appendManSummary(tb, v, notNil(v.summary) ? v.summary : nothing)

    str = getContentsTextBuffer(tb, ZERO, DEFAULT)
    doneObject(tb)

    return str
end

# PORT: variable.c getPrintNameVariable
@pce function getPrintNameVariable(var::Variable)::Union{Nothing, Name}
    nm = charW[]
    ctx = getContextNameVariable(var)
    len = Ref(0)

    wc = nameToWC(ctx, len)
    append!(nm, @view wc[1:len[]])
    push!(nm, ' ')
    wc = nameToWC(getAccessArrowVariable(var), len)
    append!(nm, @view wc[1:len[]])
    wc = nameToWC(var.name, len)
    append!(nm, @view wc[1:len[]])

    return WCToName(nm, length(nm))
end

# ── CLASS DECLARATION ───────────────────────────────────────────────────────

# Type declarations

# PORT: variable.c T_initialise as T_initialise_variable
const T_initialise_variable = String[
    "name=name",
    "type=[type]",
    "access=[{none,send,get,both}]",
    "summary=[string]*",
    "group=[name]",
    "initial_value=[any|function]"
]

# PORT: variable.c T_send as T_send_variable
const T_send_variable = String[
    "receiver=object",
    "value=unchecked"
]

# Instance Variables

# PORT: variable.c var_variable
const var_variable = vardecl[
    IV(NAME_group, "[name]", IV_NONE, NAME_manual, "Conceptual group of variable"),
    IV(NAME_access, "{none,send,get,both}", IV_GET, NAME_behaviour, "Read/write access"),
    SV(NAME_type, "type", IV_GET | IV_STORE, typeVariable, NAME_type, "Type check"),
    IV(NAME_offset, "int", IV_GET, NAME_storage, "Offset in instance structure"),
    IV(NAME_summary, "string*", IV_BOTH, NAME_manual, "Summary documentation"),
    SV(
        NAME_initFunction,
        "any*",
        IV_BOTH | IV_STORE,
        initFunctionVariable,
        NAME_oms,
        "Function to initialise the variable"
    ),
    IV(NAME_allocValue, "alien:void *", IV_BOTH, NAME_oms, "Value used to when allocating")
]

# Send Methods

# PORT: variable.c send_variable
const send_variable = senddecl[
    SM(
        NAME_initialise,
        6,
        T_initialise_variable,
        initialiseVariable,
        DEFAULT,
        "Create from name, type, access, doc, group and initial value"
    ),
    SM(
        NAME_cloneStyle,
        1,
        "{recursive,reference,reference_chain,value,alien,nil}",
        cloneStyleVariable,
        NAME_copy,
        "Clone-style for this slot"
    ),
    SM(
        NAME_send,
        2,
        T_send_variable,
        sendVariable,
        NAME_execute,
        "Invoke (write) variable in object"
    ),
    SM(
        NAME_saveStyle,
        1,
        "{normal,nil}",
        saveStyleVariable,
        NAME_file,
        "Slot saved as @nil or its value"
    ),
    SM(
        NAME_getAccess,
        0,
        nothing,
        getAccessVariable,
        NAME_meta,
        "Test if variable has read access"
    ),
    SM(
        NAME_sendAccess,
        0,
        nothing,
        sendAccessVariable,
        NAME_meta,
        "Test if variable has write access"
    ),
    SM(
        NAME_allocValue,
        1,
        "any|function",
        initialValueVariable,
        NAME_oms,
        "Value after allocation when instantiated"
    ),
    SM(
        NAME_initialValue,
        1,
        "any|function",
        initialValueVariable,
        NAME_oms,
        "Initial value for this variable"
    )
]

# Get Methods

# PORT: variable.c get_variable
const get_variable = getdecl[
    GM(
        NAME_cloneStyle,
        0,
        "name",
        nothing,
        getCloneStyleVariable,
        NAME_copy,
        "Clone style for this slot"
    ),
    GM(
        NAME_get,
        1,
        "unchecked",
        "object",
        getGetVariable,
        NAME_execute,
        "Invoke (read) variable in object"
    ),
    GM(
        NAME_saveStyle,
        0,
        "{normal,nil}",
        nothing,
        getSaveStyleVariable,
        NAME_file,
        "Save style for this slot"
    ),
    GM(
        NAME_accessArrow,
        0,
        "{-,<-,->,<->}",
        nothing,
        getAccessArrowVariable,
        NAME_manual,
        "Arrow indicating access-rights"
    ),
    GM(
        NAME_contextName,
        0,
        "name",
        nothing,
        getContextNameVariable,
        NAME_manual,
        "Name of context class"
    ),
    GM(
        NAME_group,
        0,
        "name",
        nothing,
        getGroupVariable,
        NAME_manual,
        "(Possible inherited) group-name"
    ),
    GM(
        NAME_manId,
        0,
        "name",
        nothing,
        getManIdVariable,
        NAME_manual,
        "Card Id for variable"
    ),
    GM(
        NAME_manIndicator,
        0,
        "name",
        nothing,
        getManIndicatorVariable,
        NAME_manual,
        "Manual type indicator (`V')"
    ),
    GM(
        NAME_manSummary,
        0,
        "string",
        nothing,
        getManSummaryVariable,
        NAME_manual,
        "New string with summary"
    ),
    GM(
        NAME_argumentType,
        1,
        "type",
        "index=[int]",
        getArgumentTypeVariable,
        NAME_meta,
        "Type of n-th1 argument if <-access includes `send'"
    ),
    GM(
        NAME_types,
        0,
        "vector",
        nothing,
        getTypesVariable,
        NAME_meta,
        "Argument types: <-type if <-access includes send"
    ),
    GM(
        NAME_returnType,
        0,
        "type",
        nothing,
        getReturnTypeVariable,
        NAME_meta,
        "Return type if <-access includes `get'"
    ),
    GM(
        NAME_allocValue,
        0,
        "unchecked",
        nothing,
        getAllocValueVariable,
        NAME_oms,
        "Initial value when instantiated"
    ),
    GM(
        NAME_printName,
        0,
        "name",
        nothing,
        getPrintNameVariable,
        NAME_textual,
        "Class <->Name"
    )
]

# Resources

# PORT: variable.c rc_variable
const rc_variable = nothing

# Class Declaration

# PORT: variable.c variable_termnames
const variable_termnames = Name[
    NAME_name,
    NAME_type,
    NAME_access
]

# PORT: variable.c variable_decls
const variable_decls = ClassDecl(
    var_variable, send_variable, get_variable, rc_variable,
    3, variable_termnames
)

# PORT: variable.c makeClassVariable
@pce function makeClassVariable(class::Class)::status
    declareClass(class, variable_decls)

    return SUCCEED
end
