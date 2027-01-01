# UPSTREAM: swipl-devel packages/xpce/src/ker/method.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class method: the common part of send- and get-methods.

# PORT: method.c createMethod
@pce function createMethod(
    m::PceMethod, name::Name, types::PceVector, doc::StringObj, action::Func
)::status
    m.name = name
    m.group = NIL
    m.message = NIL
    m.types = NIL
    if action isa SendFunc                      # C: `m->function = action`
        SendMethod(m).function = action
    else
        m.function = action
    end
    m.summary = NIL
    m.context = NIL
    m.source = NIL
    m.dflags = ZERO.u

    initialiseMethod(m, name, types, NIL, doc, NIL, DEFAULT)
    createdObject(m, NAME_new)

    return SUCCEED
end

# PORT: method.c initialiseMethod
"Create a new method object."
@pce function initialiseMethod(
    m::PceMethod, name::Name, types::PceVector, msg::Code, doc::StringObj, loc::PceAny,
    group::Name
)::status
    initialiseBehaviour(m, name, NIL)

    if isDefault(loc)
        loc = NIL
    end

    @assign m group group
    @assign m message msg
    @assign m summary doc
    @assign m source loc

    if isdefined(GD, :ClassHostMethod) && instanceOfObject(msg, GD.ClassHostMethod)
        setDFlag(m, D_HOSTMETHOD)
    end

    return typesMethod(m, types)
end

# PORT: method.c getInstantiateTemplateMethod
@pce function getInstantiateTemplateMethod(m::PceMethod)::Union{Nothing, PceMethod}
    m2::Union{Nothing, PceMethod} = getCloneObject(m)

    if m2 !== nothing
        setFlag(m2, F_TEMPLATE_METHOD)
        @assign m2 context NIL
    end

    return m2
end

# PORT: method.c typesMethod
@pce function typesMethod(m::PceMethod, types::PceVector)::status
    if isDefault(types)
        @assign m types newObject(GD.ClassVector)
        return SUCCEED
    end

    for n in 1:valInt(types.size)
        elm = getElementVector(types, toInt(n))

        type = toType(elm)
        if type === nothing
            return errorPce(types, NAME_elementType, toInt(n), GD.TypeType)
        end

        if type != elm
            elementVector(types, toInt(n), type)
        end
    end

    @assign m types types
    return SUCCEED
end

# PORT: method.c getArgumentCountMethod
@pce function getArgumentCountMethod(m::PceMethod)::PceInt
    type = getTailVector(m.types)

    if type !== nothing && PceType(type).vector == ON
        return sub(m.types.size, ONE)
    else
        return m.types.size
    end
end

# PORT: method.c getArgumentTypeMethod
@pce function getArgumentTypeMethod(m::PceMethod, n::PceInt)::Union{Nothing, PceType}
    type = getElementVector(m.types, n)
    type === nothing || return type

    type = getTailVector(m.types)
    if type !== nothing && PceType(type).vector == ON
        return type
    end

    return nothing
end

#		/********************************
#		*            TRACING		*
#		********************************/

# PORT: method.c equalTypeVector
@pce function equalTypeVector(v1::PceVector, v2::PceVector)::status
    if classOfObject(v1) == classOfObject(v2) &&
        v1.size == v2.size &&
        v1.offset == v2.offset
        for i in 1:valInt(v1.size)
            equalType((v1.elements::Vector{PceAny})[i], (v2.elements::Vector{PceAny})[i]) ||
                return FAIL
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: method.c getInheritedFromMethod
@pce function getInheritedFromMethod(m::PceMethod)::Union{Nothing, PceMethod}
    class::Class = m.context
    sm = instanceOfObject(m, GD.ClassSendMethod)

    class = class.super_class
    while notNil(class)
        ch = sm ? class.send_methods : class.get_methods

        @for_cell cell ch begin
            m2 = PceMethod(cell.value)

            if m2.name == m.name
                equalTypeVector(m.types, m2.types) || return nothing

                if !sm
                    gm1 = GetMethod(m)
                    gm2 = GetMethod(m2)

                    equalType(gm1.return_type, gm2.return_type) || return nothing
                end

                return m2
            end
        end
        class = class.super_class
    end

    return nothing
end

# PORT: method.c getGroupMethod
@pce function getGroupMethod(m::PceMethod)::Union{Nothing, Name}
    if isDefault(m.group)
        class::PceAny = m.context
        sm = instanceOfObject(m, GD.ClassSendMethod)

        while instanceOfObject(class, GD.ClassClass)
            cl = Class(class)
            v = cl.instance_variables

            for n in 1:valInt(v.size)
                var = Variable((v.elements::Vector{PceAny})[n])

                if var.name == m.name && notDefault(var.group)
                    return var.group
                end
            end

            class = cl.super_class
            if notNil(class)
                cl = Class(class)
                ch = sm ? cl.send_methods : cl.get_methods

                @for_cell cell ch begin
                    m2 = PceMethod(cell.value)

                    if m2.name == m.name && notDefault(m2.group)
                        return m2.group
                    end
                end
            end
        end

        return nothing
    end

    return m.group
end

#		/********************************
#		*         MANUAL SUPPORT	*
#		********************************/

# PORT: method.c getContextNameMethod
@pce function getContextNameMethod(m::PceMethod)::Name
    if instanceOfObject(m.context, GD.ClassClass)
        class::Class = m.context

        return class.name
    end

    return CtoName("SELF")
end

# PORT: method.c getAccessArrowMethod
@pce function getAccessArrowMethod(m::PceMethod)::Name
    if instanceOfObject(m, GD.ClassSendMethod)
        return CtoName("->")
    else
        return CtoName("<-")
    end
end

# PORT: method.c getSummaryMethod
@pce function getSummaryMethod(m::PceMethod)::Union{Nothing, StringObj}
    if isNil(m.summary)
        return nothing
    end
    if notDefault(m.summary)
        return m.summary
    else
        class = m.context

        if instanceOfObject(class, GD.ClassClass)
            var = getInstanceVariableClass(class, m.name)
            if var !== nothing &&
                instanceOfObject(Variable(var).summary, GD.ClassCharArray)
                return Variable(var).summary
            end
            m2 = getInheritedFromMethod(m)
            while m2 !== nothing
                if instanceOfObject(m2.summary, GD.ClassCharArray)
                    return m2.summary
                end
                m2 = getInheritedFromMethod(m2)
            end
        end
    end

    return nothing
end

# PORT: method.c getManIdMethod
@pce function getManIdMethod(m::PceMethod)::Name
    nm = charW[]
    ctx = getContextNameMethod(m)
    len = Ref(0)

    push!(nm, 'M')
    push!(nm, '.')
    wc = nameToWC(ctx, len)
    append!(nm, @view wc[1:len[]])
    push!(nm, '.')
    push!(nm, instanceOfObject(m, GD.ClassSendMethod) ? 'S' : 'G')
    push!(nm, '.')
    wc = nameToWC(m.name, len)
    append!(nm, @view wc[1:len[]])

    return WCToName(nm, length(nm))
end

# PORT: method.c getManIndicatorMethod
@pce function getManIndicatorMethod(m::PceMethod)::Name
    return CtoName("M")
end

# PORT: method.c getManSummaryMethod
@pce function getManSummaryMethod(m::PceMethod)::Union{Nothing, StringObj}
    types = m.types

    tb::TextBuffer = newObject(GD.ClassTextBuffer)
    tb.undo_buffer_size = ZERO
    CAppendTextBuffer(tb, "M\t")

    appendTextBuffer(tb, getContextNameMethod(m), ONE)
    CAppendTextBuffer(tb, " ")

    appendTextBuffer(tb, getAccessArrowMethod(m), ONE)
    appendTextBuffer(tb, m.name, ONE)

    if types.size != ZERO
        CAppendTextBuffer(tb, ": ")
        for i in 1:valInt(types.size)
            t::PceType = getElementVector(types, toInt(i))

            if i != 1
                CAppendTextBuffer(tb, ", ")
            end

            appendTextBuffer(tb, t.fullname, ONE)
        end
    end

    if instanceOfObject(m, GD.ClassGetMethod)
        gm = GetMethod(m)

        CAppendTextBuffer(tb, " -->")
        appendTextBuffer(tb, gm.return_type.fullname, ONE)
    end

    s = getSummaryMethod(m)
    appendManSummary(tb, m, s)

    str = getContentsTextBuffer(tb, ZERO, DEFAULT)
    doneObject(tb)

    return str
end

# PORT: method.c getMethodFromFunction
"The method the C function `f` implements, `NIL` if there is none."
@pce function getMethodFromFunction(f::Function)::PceAny
    @for_hash_table GD.classTable s begin
        class = Class(s.value)

        # a class_stub ends before this slot: it is no realised class
        if length(instance(class).slots) > slotindex(Class, :realised) &&
            class.realised == ON
            @for_cell cell class.send_methods begin
                sf = SendMethod(cell.value).function
                sf !== nothing && sf.f === f && return cell.value
            end
            @for_cell cell class.get_methods begin
                gf = GetMethod(cell.value).function
                gf !== nothing && gf.f === f && return cell.value
            end
        end
    end

    return NIL
end

# PORT: method.c getPrintNameMethod
@pce function getPrintNameMethod(m::PceMethod)::Name
    buf = codeunits(
        strName(getContextNameMethod(m)) * " " *
        strName(getAccessArrowMethod(m)) * strName(m.name)
    )

    return CtoName(String(buf[1:min(end, LINESIZE - 1)]))
end

#		 /*******************************
#		 *	 CLASS DECLARATION	*
#		 *******************************/

# PORT: method.c T_initialise as T_initialise_method
const T_initialise_method = [
    "name=name", "types=[vector]",
    "implementation=code|host_method", "summary=[string]*",
    "source=[source_location]*", "group=[name]*"
]

# PORT: method.c var_method
const var_method = vardecl[
    IV(NAME_group, "[name]", IV_NONE, NAME_manual, "Conceptual group of method"),
    IV(NAME_types, "vector", IV_GET, NAME_type, "Argument type specification"),
    IV(NAME_summary, "[string]*", IV_NONE, NAME_manual, "Summary documentation"),
    IV(
        NAME_source, "source_location*", IV_BOTH,
        NAME_manual, "Location of definition in the sources"
    ),
    IV(
        NAME_message, "code|host_method*", IV_BOTH,
        NAME_implementation, "If implemented in PCE: the code object"
    ),
    IV(
        NAME_function, "alien:Func", IV_NONE,
        NAME_implementation, "If implemented in C: function pointer"
    )
]

# PORT: method.c send_method
const send_method = senddecl[
    SM(
        NAME_initialise, 6, T_initialise_method, initialiseMethod,
        DEFAULT, "Create from name, types, code and doc"
    ),
    SM(NAME_types, 1, "[vector]", typesMethod, NAME_type, "Set type-check")
]

# PORT: method.c get_method
const get_method = getdecl[
    GM(
        NAME_summary, 0, "string", nothing, getSummaryMethod,
        DEFAULT, "<-summary or try to infer summary"
    ),
    GM(
        NAME_accessArrow, 0, "{<-,->}", nothing, getAccessArrowMethod,
        NAME_manual, "Arrow indicating send- or get-access"
    ),
    GM(
        NAME_group, 0, "name", nothing, getGroupMethod,
        NAME_manual, "(Possible inherited) group-name"
    ),
    GM(NAME_manId, 0, "name", nothing, getManIdMethod, NAME_manual, "Card Id for method"),
    GM(
        NAME_manIndicator, 0, "name", nothing, getManIndicatorMethod,
        NAME_manual, "Manual type indicator (`M')"
    ),
    GM(
        NAME_manSummary, 0, "string", nothing, getManSummaryMethod,
        NAME_manual, "New string with documentation summary"
    ),
    GM(
        NAME_argumentCount, 0, "int", nothing, getArgumentCountMethod,
        NAME_meta, "Minimum number of arguments required"
    ),
    GM(
        NAME_argumentType, 1, "type", "int", getArgumentTypeMethod,
        NAME_meta, "Get type for nth-1 argument"
    ),
    GM(
        NAME_inheritedFrom, 0, "method", nothing, getInheritedFromMethod,
        NAME_meta, "Method I'm a refinement of"
    ),
    GM(
        NAME_instantiateTemplate, 0, "method", nothing, getInstantiateTemplateMethod,
        NAME_template, "Instantiate a method for use_class_template/1"
    ),
    GM(
        NAME_printName, 0, "name", nothing, getPrintNameMethod,
        NAME_textual, "Class <->Selector"
    )
]

# PORT: method.c rc_method
const rc_method = nothing

# PORT: method.c method_termnames
const method_termnames = Name[
    NAME_name, NAME_types, NAME_message, NAME_summary, NAME_source
]

# PORT: method.c method_decls
const method_decls = ClassDecl(
    var_method, send_method, get_method, rc_method, 5, method_termnames
)

# PORT: method.c makeClassMethod
@pce function makeClassMethod(class::Class)::status
    declareClass(class, method_decls)

    cloneStyleVariableClass(class, NAME_types, NAME_reference)
    cloneStyleVariableClass(class, NAME_summary, NAME_reference)
    cloneStyleVariableClass(class, NAME_source, NAME_reference)
    cloneStyleVariableClass(class, NAME_message, NAME_reference)

    return SUCCEED
end
