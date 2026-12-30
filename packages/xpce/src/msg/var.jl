# UPSTREAM: swipl-devel packages/xpce/src/msg/var.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The variables of var.c."
mutable struct var_state
    VarTable::HashTable
    var_state() = new()
end
const S_var = var_state()

# PORT: var.c initialiseVar
@pce function initialiseVar(v::Var, type::PceType, name::Name, value::PceAny)::status
    isDefault(type) && (type = GD.TypeUnchecked)
    isDefault(name) && (name = NIL)             # local var

    @assign v name name
    @assign v type type
    @assign v global_value value

    if notNil(name)
        if getMemberHashTable(S_var.VarTable, name) !== nothing
            errorPce(v, NAME_redeclaredVar)
        end
        appendHashTable(S_var.VarTable, name, v)
        protectObject(v)
    end

    return initialiseFunction(v)
end

# PORT: var.c unlinkVar
@pce function unlinkVar(v::Var)::status
    ev = TheThreadData().var_environment

    while ev !== nothing
        b = findVarEnvironment(ev, v)
        if b !== nothing
            b.variable = nothing
        end
        ev = ev.parent
    end

    return SUCCEED
end

# PORT: var.c getConvertVar
@pce function getConvertVar(class::Class, name::PceAny)::Union{Nothing, Var}
    return getMemberHashTable(S_var.VarTable, name)
end

# PORT: var.c getValueVar
@pce function getValueVar(v::Var)::PceAny
    ev = TheThreadData().var_environment

    while ev !== nothing
        b = findVarEnvironment(ev, v)
        b !== nothing && return b.value
        ev = ev.parent
    end

    return v.global_value
end

# ── class var ───────────────────────────────────────────────────────────────────────

# PORT: var.c T_initialise as T_initialise_var
const T_initialise_var = ["type=[type]", "name=[name]", "value=[any]"]
# PORT: var.c T_assign as T_assign_var
const T_assign_var = ["value=any", "scope=[{local,outer,global}]"]
# PORT: var.c var_var
const var_var = vardecl[
    IV(NAME_Name, "name*", IV_GET, NAME_name, "Name of the var"),
    IV(NAME_Type, "type", IV_BOTH, NAME_type, "Type of the <-_value"),
    IV(NAME_GlobalValue, "any", IV_GET, NAME_abort, "Global value of the var")
]
# PORT: var.c send_var
const send_var = senddecl[
    SM(
        NAME_initialise,
        3,
        T_initialise_var,
        initialiseVar,
        DEFAULT,
        "Create var from name and value"
    ),
    SM(NAME_unlink, 0, nothing, unlinkVar, DEFAULT, "Release code reference of value"),
    SM(
        NAME_assign,
        2,
        T_assign_var,
        @later(assignVar),
        NAME_value,
        "Assign value to variable (with scope)"
    )
]
# PORT: var.c get_var
const get_var = getdecl[
    GM(
        NAME_convert,
        1,
        "var",
        "name",
        getConvertVar,
        NAME_conversion,
        "Converts name to var from @variables"
    ),
    GM(
        NAME_Execute,
        0,
        "unchecked",
        nothing,
        getValueVar,
        NAME_execute,
        "Current value of the variable"
    ),
    GM(
        NAME_Value,
        0,
        "unchecked",
        nothing,
        getValueVar,
        NAME_value,
        "Current value of the variable"
    )
]
# PORT: var.c rc_var
const rc_var = nothing
# PORT: var.c var_termnames
const var_termnames = [NAME_Value]
# PORT: var.c var_decls
const var_decls = @ClassDecl(var_var, send_var, get_var, rc_var, 1, var_termnames)

# PORT: var.c makeClassVar
@pce function makeClassVar(class::Class)::status
    declareClass(class, var_decls)
    saveStyleClass(class, NAME_external)

    S_var.VarTable = globalObject(NAME_variables, GD.ClassHashTable)
    initVars()

    return SUCCEED
end

# PORT: var.c initVar
@pce function initVar(name::Name, type::String, value::PceAny)::Var
    return globalObject(name, GD.ClassVar, CtoType(type), name, value)
end

# PORT: var.c initGrVar
@pce function initGrVar(ref::Name, name::Name)::Var
    return globalObject(ref, GD.ClassVar, GD.TypeInt, name, ZERO)
end

# PORT: var.c initVars
@pce function initVars()::Nothing
    GD.RECEIVER = initVar(NAME_receiver, "object*", NIL)
    GD.RECEIVER_CLASS = initVar(NAME_receiverClass, "class*", NIL)
    GD.EVENT = initVar(NAME_event, "event*", NIL)
    GD.SELECTOR = initVar(NAME_selector, "name*", NIL)
    GD.REPORTEE = initVar(NAME_reportee, "chain*", NIL)

    GD.VarX = initGrVar(NAME_xVar, NAME_x)
    GD.VarY = initGrVar(NAME_yVar, NAME_y)
    GD.VarW = initGrVar(NAME_wVar, NAME_w)
    GD.VarH = initGrVar(NAME_hVar, NAME_h)
    GD.VarW2 = initGrVar(NAME_w2Var, NAME_w2)
    GD.VarH2 = initGrVar(NAME_h2Var, NAME_h2)
    GD.VarXref = initGrVar(NAME_xrefVar, NAME_xref)
    GD.VarYref = initGrVar(NAME_yrefVar, NAME_yref)

    resize!(GD.ARG, FWD_PCE_MAX_ARGS)
    for n in 1:FWD_PCE_MAX_ARGS
        varname = string("arg", n)
        GD.ARG[n] = initVar(CtoName(varname), "unchecked", DEFAULT)
    end
end

# ── variable environments ───────────────────────────────────────────────────────────

# PORT: var.c EXTBLOCKSIZE
const EXTBLOCKSIZE = 8

"C's `alloc(sizeofVarExtension(n))`."
new_var_extension(n::Int)::var_extension = var_extension(n, [var_binding() for _ in 1:n])

# PORT: var.c findVarEnvironment
@pce function findVarEnvironment(ev::var_environment, v::Var)::Union{Nothing, var_binding}
    bindings = ev.bindings
    b = 1
    i = 0
    while i < ev.size
        bindings[b].variable == v && return bindings[b]
        i += 1
        ext = ev.extension
        if i == BINDINGBLOCKSIZE && ext !== nothing
            bindings = ext.bindings
            b = 1
        else
            b += 1
        end
    end

    return nothing
end

# PORT: var.c expandVarExtension
@pce function expandVarExtension(
    ext::Union{Nothing, var_extension}, size::Int
)::var_extension
    if ext === nothing
        return new_var_extension(EXTBLOCKSIZE)
    elseif size > ext.allocated
        a = ((size + EXTBLOCKSIZE - 1) ÷ EXTBLOCKSIZE) * EXTBLOCKSIZE
        new_ = new_var_extension(a)

        for i in 1:(ext.allocated)
            new_.bindings[i] = ext.bindings[i]
        end

        return new_
    else
        return ext
    end
end

# PORT: var.c appendVarEnvironment
@pce function appendVarEnvironment(
    ev::var_environment, v::Var, value::PceAny
)::var_binding
    @DEBUG NAME_var Cprintf("Appending %s to env %p\n", pp(v), objectid(ev))

    if ev.size < BINDINGBLOCKSIZE
        ev.size += 1
        b = ev.bindings[ev.size]
    else
        ext = ev.size - BINDINGBLOCKSIZE

        ev.extension = expandVarExtension(ev.extension, ext + 1)
        b = ev.extension.bindings[ext + 1]
    end

    b.variable = v
    b.value = value
    isObject(b.value) && addCodeReference(b.value)

    return b
end

# PORT: var.c popVarEnvironment
@pce function popVarEnvironment()::Nothing
    td = TheThreadData()
    ev = td.var_environment::var_environment

    bindings = ev.bindings
    b = 1
    i = 0
    while i < ev.size
        isObject(bindings[b].value) && delCodeReference(bindings[b].value)
        @DEBUG NAME_var Cprintf(
            "Restoring %s to %s\n", pp(bindings[b].variable), pp(bindings[b].value)
        )
        i += 1
        ext = ev.extension
        if i == BINDINGBLOCKSIZE && ext !== nothing
            bindings = ext.bindings
            b = 1
        else
            b += 1
        end
    end

    td.var_environment = ev.parent
end

# PORT: var.c valueVarBinding
# SYNC: 11.1.0 xpce a037345d8
"Give an existing binding a new value. The binding holds a code reference to its value, so it must release the one to the old value."
@pce function valueVarBinding(b::var_binding, value::PceAny)::Nothing
    old::PceAny = b.value

    b.value = value
    isObject(value) && addCodeReference(value)
    isObject(old) && delCodeReference(old)
    return nothing
end

# PORT: var.c assignVar
@pce function assignVar(v::Var, value::PceAny, scope::Name)::status
    ev = TheThreadData().var_environment

    if isDefault(scope) || scope == NAME_local
        if ev !== nothing
            b = findVarEnvironment(ev, v)
            if b !== nothing
                valueVarBinding(b, value)
            else
                appendVarEnvironment(ev, v, value)
            end
        else
            @assign v global_value value
        end
    elseif scope == NAME_outer
        if ev !== nothing
            b = findVarEnvironment(ev, v)
            if b === nothing
                b = appendVarEnvironment(ev, v, value)
            end
            valueVarBinding(b, value)
        end
    else                                        # if ( scope == NAME_global )
        while ev !== nothing
            b = findVarEnvironment(ev, v)
            if b !== nothing
                valueVarBinding(b, value)
            end
            ev = ev.parent
        end
        @assign v global_value value
    end

    @DEBUG NAME_var Cprintf("assignVar(%s) --> %s\n", pp(v), pp(value))

    return SUCCEED
end
