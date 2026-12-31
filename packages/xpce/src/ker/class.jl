# UPSTREAM: swipl-devel packages/xpce/src/ker/class.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class class: making classes (at the boot, from a declaration, by the user), their variables and methods, the lazy binding
# of methods, and the counts and tables of their instances. O_CPLUSPLUS is defined on Windows only (md/md-windows.h).

"The statics of the file: names made at their first use."
mutable struct class_state
    suffix::Union{Nothing, Name}   # "_class", of defaultAssocClass()
    cdot::Union{Nothing, Name}     # "C.", of getManIdClass()
    book::Union{Nothing, Name}     # U+1F4D6, of appendManSummary()
end
const S_class = class_state(nothing, nothing, nothing)

# PORT: class.c CLASS_PCE_SLOTS
const CLASS_PCE_SLOTS = 42

# PORT: class.c InstanceSize
InstanceSize(c::Class)::Int = 8 * (3 + valInt(c.slots))
# PORT: class.c SlotsClass
SlotsClass(::Type{T}) where {T <: PcePtr} = slotcount(T)

# PORT: class.c resetSlotsClass
@pce function resetSlotsClass(class::Class, name::Name)::Nothing
    slots = SlotsClass(Class)
    words = instance(class).slots

    setProtectedObj(class)

    for i in 0:(CLASS_PCE_SLOTS - 1)
        words[i + 1] = CLASSDEFAULT
    end
    for i in CLASS_PCE_SLOTS:(slots - 1)
        words[i + 1] = nothing
    end
    # The first word is no `Any` but the number `dflags`: C reads the bits of the pointer there.
    class.dflags = CLASSDEFAULT.address

    class.resolve_method_message = DEFAULT
    class.created_messages = NIL
    class.freed_messages = NIL
    class.make_class_message = NIL
    class.instances = NIL
    class.super_class = NIL
    class.sub_classes = NIL

    @assign class name name
    @assign class no_created ZERO
    @assign class no_freed ZERO
    @assign class no_reachable ZERO
end

# PORT: class.c typeClass
@pce function typeClass(name::Name)::Class
    class = Class(alloc(structsize(Class)))

    # The first call makes ClassClass itself: C leaves NULL in its header for the one line until initTypes() stores it there.
    initHeaderObj(class, isdefined(GD, :ClassClass) ? GD.ClassClass : class)
    resetSlotsClass(class, name)

    return class
end

# PORT: class.c nameToTypeClass
@pce function nameToTypeClass(name::Name)::Union{Nothing, Class}
    type = nameToType(name)
    if type !== nothing
        if !GD.inBoot &&
            (!isClassType(type) || type.vector != OFF || notNil(type.supers))
            errorPce(type, NAME_notClassType)
            return nothing
        end

        if !instanceOfObject(type.context, GD.ClassClass)
            if type.context == name
                @assign type context typeClass(name)
            else
                errorPce(type, NAME_notClassType)
                return nothing
            end
        end

        return type.context
    end

    return nothing
end

# PORT: class.c linkSubClass
@pce function linkSubClass(super::Class, sub::Class)::Nothing
    if isNil(super.sub_classes)
        @assign super sub_classes newObject(GD.ClassChain, sub)
    else
        done = false

        @for_cell cell super.sub_classes begin
            class = Class(cell.value)

            if class.name == sub.name
                if class != sub
                    deleteChain(super.sub_classes, class)
                else
                    done = true
                end
            end
        end

        if !done
            appendChain(super.sub_classes, sub)
        end
    end

    @assign sub super_class super
end

# PORT: class.c defaultAssocClass
@pce function defaultAssocClass(class::Class)::Nothing
    if S_class.suffix === nothing
        S_class.suffix = CtoName("_class")
    end

    newAssoc(getAppendName(class.name, S_class.suffix), class)
end

# PORT: class.c defineClass
@pce function defineClass(
    name::Name, super::Name, summary::StringObj, makefunction::Union{Nothing, SendFunc}
)::Union{Nothing, Class}
    class = nameToTypeClass(name)
    class === nothing && return nothing
    class.make_class_function = makefunction
    if notNil(super)
        superclass = nameToTypeClass(super)
        superclass === nothing && return nothing
        linkSubClass(superclass, class)
    end
    if isClassDefault(class.creator)
        @assign class creator (GD.inBoot ? NAME_builtIn : NAME_host)
    end
    if notDefault(summary)
        @assign class summary summary
    end

    if notClassDefault(class.realised)
        return class                    # existing (boot) class
    end

    if isClassDefault(class.sub_classes)
        @assign class sub_classes NIL
    end

    @assign class realised OFF
    defaultAssocClass(class)
    appendHashTable(GD.classTable, name, class)
    protectObject(class)
    createdObject(class, NAME_new)

    return class
end

# C's array ends with a row without a name; here the vector has its length.
# PORT: class.c defineClasses
@pce function defineClasses(classes::Vector{class_definition})::status
    for def in classes
        class = defineClass(
            def.name, def.super, staticCtoString(def.summary), def.makefunction
        )

        if def.var"global" !== nothing
            setproperty!(GD, def.var"global", class)
        end
    end

    numberTreeClass(GD.ClassObject, 0)

    return SUCCEED
end

# PORT: class.c call_make_function
@pce function call_make_function(f::SendFunc, class::Class)::status
    rval = callSend(f, class)

    return rval
end

# PORT: class.c realiseClass
@pce function realiseClass(class::Class)::status
    if class.realised != ON
        rval = FAIL

        @DEBUG_BOOT Cprintf("Realising class %s ... ", strName(class.name))

        if notNil(class.super_class)
            @TRY realiseClass(class.super_class)
        end

        @ServiceMode PCE_EXEC_SERVICE begin
            f = class.make_class_function
            if f !== nothing
                @assign class realised ON
                rval =
                    fill_slots_class(class, class.super_class) &&
                    call_make_function(f, class) &&
                    initClass(class)
            else
                rval = FAIL
            end
        end

        @DEBUG_BOOT Cprintf("%s\n", rval ? "ok" : "FAILED")

        return rval
    end

    return SUCCEED
end

# PORT: class.c bindNewMethodsClass
@pce function bindNewMethodsClass(class::Class)::Nothing
    if isDefault(class.lookup_method) || isDefault(class.initialise_method)
        l = getGetMethodClass(class, NAME_lookup)
        s = getSendMethodClass(class, NAME_initialise)

        @pceassert instanceOfObject(s, GD.ClassSendMethod)

        if l !== nothing
            setDFlag(l, D_TYPENOWARN)
        else
            l = NIL
        end

        @assign class lookup_method l
        @assign class initialise_method s
    end
end

# PORT: class.c realiseBootClass
@pce function realiseBootClass(class::Class)::status
    @assign class realised OFF

    realiseClass(class)
    bindMethod(class, NAME_send, NAME_initialise)
    bindMethod(class, NAME_get, NAME_lookup)
    deleteHashTable(class.send_table, NAME_initialise)
    deleteHashTable(class.get_table, NAME_lookup)
    @assign class lookup_method DEFAULT
    @assign class initialise_method DEFAULT

    return SUCCEED
end

# PORT: class.c fill_slots_class
@pce function fill_slots_class(class::Class, super::Class)::status
    if notNil(super)
        linkSubClass(super, class)
    end

    initialiseProgramObject(class)

    setDFlag(class, DC_LAZY_GET | DC_LAZY_SEND)
    @static if Sys.iswindows()             # C: O_CPLUSPLUS; name_cxx is made at the end of the boot
        if isdefined(GD, :name_cxx) && class.creator == GD.name_cxx
            setDFlag(class, D_CXX)
        end
    end

    @assign class realised ON
    @assign class send_methods newObject(GD.ClassChain)
    @assign class get_methods newObject(GD.ClassChain)
    @assign class class_variables newObject(GD.ClassChain)
    @assign class send_table newObject(GD.ClassHashTable)
    @assign class get_table newObject(GD.ClassHashTable)
    @assign class local_table newObject(GD.ClassHashTable)
    @assign class class_variable_table NIL
    @assign class selection_style NIL
    @assign class source NIL
    if isClassDefault(class.summary)
        @assign class summary NIL
    end

    # special method cache
    @assign class send_catch_all DEFAULT
    @assign class get_catch_all DEFAULT
    @assign class convert_method DEFAULT
    if class.boot == 0
        @assign class initialise_method DEFAULT
        @assign class lookup_method DEFAULT
    end

    class.send_function = nothing
    class.get_function = nothing
    class.c_declarations = nothing

    if notNil(super)
        @assign class term_names super.term_names
        @assign class delegate getCopyChain(super.delegate)
        @assign class instance_variables getCopyVector(super.instance_variables)
        @assign class cloneStyle super.cloneStyle
        @assign class saveStyle super.saveStyle
        @assign class features getCopySheet(super.features)
        @assign class solid super.solid
        @assign class handles getCopyChain(super.handles)
        @assign class un_answer super.un_answer
        @assign class slots super.slots

        if class.boot == 0
            @assign class instance_size super.instance_size
            @assign class init_variables super.init_variables
        end
        @assign class changed_messages getCopyChain(super.changed_messages)
        @assign class created_messages getCopyChain(super.created_messages)
        @assign class freed_messages getCopyChain(super.freed_messages)
        if isDefault(class.resolve_method_message)
            @assign class resolve_method_message super.resolve_method_message
        end

        if notNil(super.instances)
            recordInstancesClass(class, ON, OFF)
        end

        class.saveFunction = super.saveFunction
        class.loadFunction = super.loadFunction
        class.cloneFunction = super.cloneFunction
        class.redrawFunction = super.redrawFunction
        class.changedFunction = super.changedFunction
        class.in_event_area_function = super.in_event_area_function
    else
        @assign class term_names NIL
        @assign class delegate newObject(GD.ClassChain)
        @assign class instance_variables newObject(GD.ClassVector)
        @assign class cloneStyle NAME_recursive
        @assign class saveStyle NAME_normal
        @assign class features NIL
        @assign class solid OFF
        @assign class instance_size toInt(structsize(PceObject))
        @assign class slots ZERO
        @assign class un_answer ON
        @assign class handles NIL
        @assign class changed_messages NIL
        @assign class resolve_method_message NIL

        @assign class init_variables NAME_static
        @assign class changed_messages NIL
        @assign class created_messages NIL
        @assign class freed_messages NIL
    end

    defaultAssocClass(class)
    appendHashTable(GD.classTable, class.name, class)
    protectObject(class)

    return SUCCEED
end

# bootClass() should be called to initialise the most vital classes of the system.
#
# Note that the initialise_method is locked to prevent drop-out during the real class definition: freeObject doesn't yet
# work properly.

# PORT: class.c _bootClass
@pce function _bootClass(
    name::Name,
    super_name::Name,
    size::Int,
    slots::Int,
    initF::SendFunc,
    argc::Int,
    args::Tuple
)::Class
    type = nameToType(name)::PceType
    cl = Class(type.context)

    if notNil(super_name)
        super_type = nameToType(super_name)::PceType
        super = Class(super_type.context)
        @pceassert notNil(super.initialise_method)     # No super-class
    else
        super = Class(NIL)
    end

    @DEBUG_BOOT Cprintf("Boot Class %s ... ", pp(name))

    cl.boot = slots
    if notNil(super)
        cl.boot += super.boot
    end

    @assign cl realised ON
    @assign cl super_class super
    @assign cl instance_size toInt(size)
    @assign cl slots toInt(div(size - structsize(PceObject), 8))

    types = Vector{PceAny}(nothing, VA_PCE_MAX_ARGS)

    for i in 0:(argc - 1)
        type = args[i + 1]

        types[i + 1] = CtoType(type)
        if types[i + 1] === nothing
            sysPce("Bad type in bootClass(): %s: %s\n", pp(name), type)
        end
    end

    tv = createVectorv(argc, types)

    @assign cl initialise_method createSendMethod(NAME_initialise, tv, NIL, initF)
    lockObj(cl.initialise_method)       # avoid reclaim on sdcClass
    @assign cl lookup_method NIL
    @assign cl init_variables NAME_static      # not support for boot stuff
    @assign cl resolve_method_message NIL

    createdObject(cl, NAME_new)         # defineClass() skips boot classes
    @DEBUG_BOOT Cprintf("ok\n")

    return cl
end

# PORT: class.c bootClass
function bootClass(
    name, super_name, size::Int, slots::Int, newF::SendFunc, argc::Int, args::String...
)::Class
    return _bootClass(name, super_name, size, slots, newF, argc, args)
end

# PORT: class.c lookupBootClass
function lookupBootClass(class::Class, f::GetFunc, argc::Int, args::String...)::Nothing
    types = Vector{PceAny}(nothing, VA_PCE_MAX_ARGS)

    for i in 0:(argc - 1)
        type = args[i + 1]

        types[i + 1] = CtoType(type)
        if types[i + 1] === nothing
            sysPce("Bad type in lookupBootClass(): %s: %s", pp(class.name), type)
        end
    end

    tv = createVectorv(argc, types)
    m = createGetMethod(NAME_lookup, GD.TypeAny, tv, NIL, f)
    lockObj(m)                          # avoid reclaim on sdcClass
    setDFlag(m, D_TYPENOWARN)

    @assign class lookup_method m
    return nothing
end

# PORT: class.c getConvertClass
@pce function getConvertClass(class_class::Class, obj::PceAny)::Union{Nothing, Class}
    if instanceOfObject(obj, GD.ClassClass)
        return obj
    end

    if instanceOfObject(obj, GD.ClassType)
        t = PceType(obj)

        if isClassType(t)
            return t.context
        end
    end

    name = toName(obj)
    if name !== nothing
        class = getMemberHashTable(GD.classTable, name)
        if class === nothing
            exceptionPce(GD.PCE, NAME_undefinedClass, name)
            class = getMemberHashTable(GD.classTable, name)
            if class === nothing
                return nothing
            end
        end

        return class
    end

    return nothing
end

# Called from clearCacheClass(). Change this if this class is to do anything else ...

# PORT: class.c installClass
@pce function installClass(class::Class)::status
    if isdefined(GD, :ClassFunction) && isAClass(class, GD.ClassFunction)
        cl = class
        while true
            if onDFlag(class, DC_LAZY_SEND)
                lazyBindingClass(cl, NAME_send, OFF)
            end
            if onDFlag(class, DC_LAZY_GET)
                lazyBindingClass(cl, NAME_get, OFF)
            end

            @for_cell cell cl.send_methods begin
                m = SendMethod(cell.value)

                if getMemberHashTable(class.send_table, m.name) === nothing
                    getResolveSendMethodClass(class, m.name)
                end
            end

            @for_cell cell cl.get_methods begin
                m = GetMethod(cell.value)

                if getMemberHashTable(class.get_table, m.name) === nothing
                    getResolveGetMethodClass(class, m.name)
                end
            end

            @for_vector cl.instance_variables v::Variable begin
                if sendAccessVariable(v)
                    getResolveSendMethodClass(class, v.name)
                end
                if getAccessVariable(v)
                    getResolveGetMethodClass(class, v.name)
                end
            end

            if cl == GD.ClassFunction
                break
            end
            cl = cl.super_class
        end
    elseif isdefined(GD, :ClassGraphical) && isAClass(class, GD.ClassGraphical)
        bindMethod(class, NAME_send, NAME_inEventArea)
    end

    return SUCCEED
end

# PORT: class.c initClass
@pce function initClass(class::Class)::status
    class.boot = 0

    return installClass(class)
end

# ── user-defined classes ────────────────────────────────────────────────────────────────

# Creating classes. Hairy. Actually it is getLookupClass() that takes care of creating new classes.

# PORT: class.c initialiseClass
@pce function initialiseClass(class::Class, name::Name, super::Class)::status
    cl = getMemberHashTable(GD.classTable, name)
    if cl !== nothing && instanceOfObject(cl, GD.ClassClass)
        return FAIL                     # failure from getLookupClass()
    end

    resetSlotsClass(class, name)
    appendHashTable(GD.classTable, name, class)

    type = nameToType(name)::PceType
    if !isClassType(type) || type.vector != OFF || notNil(type.supers)
        errorPce(type, NAME_notClassType)
        return FAIL
    end
    @assign type context class

    if isDefault(super)
        super = GD.ClassObject
    end

    realiseClass(super)
    fill_slots_class(class, super)
    @assign class creator (GD.inBoot ? NAME_builtIn : NAME_host)
    @assign class no_created ZERO
    @assign class no_freed ZERO
    @assign class no_reachable ZERO
    numberTreeClass(GD.ClassObject, 0)

    return SUCCEED
end

# PORT: class.c getLookupClass
@pce function getLookupClass(
    class::Class, name::Name, super::Class
)::Union{Nothing, Class}
    found = getMemberHashTable(GD.classTable, name)
    if found !== nothing
        cl = Class(found)
        if notNil(cl.super_class)       # no longer a typeClass()
            if isDefault(super) || cl.super_class == super
                return cl
            end

            errorPce(cl, NAME_cannotChangeSuperClass)
            return nothing
        end
        if name == NAME_object          # class(object) has no super!
            return cl
        end
    elseif isDefault(super)             # lookup: class(box) or so
        exceptionPce(GD.PCE, NAME_undefinedClass, name)
        found = getMemberHashTable(GD.classTable, name)
        if found !== nothing
            return found
        end
    end

    return nothing
end

# Classes cannot be unlinked, except for one whose ->initialise failed. initialiseClass() may have registered it already.

# PORT: class.c unlinkClass
@pce function unlinkClass(cl::Class)::status
    if isCreatingObj(cl)
        if notNil(cl.name) && getMemberHashTable(GD.classTable, cl.name) == cl
            deleteHashTable(GD.classTable, cl.name)
        end
        return SUCCEED
    end

    @pceassert false
    return FAIL
end

# PORT: class.c getSubClassClass
@pce function getSubClassClass(super::Class, name::Name)::Union{Nothing, Class}
    realiseClass(super)

    if notNil(super.sub_classes)
        @for_cell cell super.sub_classes begin
            sub = Class(cell.value)

            if sub.name == name
                return sub
            end
        end
    end

    return newObject(super.class, name, super)
end

# Adding local variables to classes

# PORT: class.c fixSubClassVariableClass
@pce function fixSubClassVariableClass(
    class::Class, old::Union{Nothing, Variable}, new_::Variable
)::Nothing
    if class.realised == ON
        offset = new_.offset

        unallocInstanceProtoClass(class)

        if old === nothing || getElementVector(class.instance_variables, offset) == old
            deleteHashTable(class.get_table, new_.name)
            deleteHashTable(class.send_table, new_.name)
            deleteHashTable(class.local_table, new_.name)

            elementVector(class.instance_variables, offset, new_)

            # TBD: function subclass?
            if old !== nothing && notNil(class.sub_classes)
                @for_cell cell class.sub_classes begin
                    fixSubClassVariableClass(cell.value, old, new_)
                end
            end
        end
    end
end

# PORT: class.c getLocaliseInstanceVariableClass
@pce function getLocaliseInstanceVariableClass(
    class::Class, name::Name
)::Union{Nothing, Variable}
    realiseClass(class)
    var = getInstanceVariableClass(class, name)
    if var !== nothing
        if var.context != class
            var2 = Variable(getCloneObject(var))
            @assign var2 context class
            fixSubClassVariableClass(class, var, var2)

            if isdefined(GD, :ClassDelegateVariable) &&
                instanceOfObject(var2, GD.ClassDelegateVariable)
                delegateClass(class, var2.name)
            end

            return var2
        end
    end

    return var
end

# PORT: class.c instanceVariableClass
@pce function instanceVariableClass(class::Class, var::Variable)::status
    realiseClass(class)
    # redefinition of a variable
    old = getInstanceVariableClass(class, var.name)
    if old !== nothing
        if old.context != class && !specialisedType(var.type, old.type)
            return errorPce(class, NAME_cannotRefineVariable, var.name)
        end

        offset = old.offset
    else
        if !GD.inBoot
            if class.no_created != class.no_freed
                return errorPce(class, NAME_hasInstances)
            end
            if notNil(class.sub_classes)
                @for_cell cell class.sub_classes begin
                    sub = Class(cell.value)
                    if sub.realised == ON
                        return errorPce(class, NAME_hasSubClasses)
                    end
                end
            end
        end
        offset = class.slots
        @assign class slots toInt(valInt(class.slots) + 1)
        if InstanceSize(class) > valInt(class.instance_size)
            @assign class instance_size toInt(InstanceSize(class))
        end
    end

    @assign var offset offset
    @assign var context class
    fixSubClassVariableClass(class, old, var)

    if isdefined(GD, :ClassDelegateVariable) &&
        instanceOfObject(var, GD.ClassDelegateVariable)
        delegateClass(class, var.name)
    end

    return SUCCEED
end

# PORT: class.c refineVariableClass
@pce function refineVariableClass(class::Class, var::Variable)::status
    old = getInstanceVariableClass(class, var.name)
    if old === nothing
        return instanceVariableClass(class, var)       # no redefinition (error?)
    end

    @assign var offset old.offset
    @assign var context class
    fixSubClassVariableClass(class, old, var)

    if isdefined(GD, :ClassDelegateVariable) &&
        instanceOfObject(var, GD.ClassDelegateVariable)
        delegateClass(class, var.name)
    end

    return SUCCEED
end

# ── method manipulation ─────────────────────────────────────────────────────────────────

# PORT: class.c codeExecuteCode
@pce function codeExecuteCode(c::Code)::status
    return vm_send(c, NAME_Execute, classOfObject(c), 0, PceAny[])
end

# PORT: class.c fixSendFunctionClass
@pce function fixSendFunctionClass(class::Class, selector::Name)::Nothing
    m = getSendMethodClass(class, selector)

    class.send_function = m !== nothing ? SendMethod(m).function : nothing

    if class.send_function === nothing
        class.send_function = SendFunc(codeExecuteCode)
    end
end

# PORT: class.c codeGetExecuteCode
@pce function codeGetExecuteCode(c::PceFunction)::PceAny
    return vm_get(c, NAME_Execute, classOfObject(c), 0, PceAny[])
end

# PORT: class.c fixGetFunctionClass
@pce function fixGetFunctionClass(class::Class, selector::Name)::Nothing
    m = getGetMethodClass(class, selector)

    class.get_function = m !== nothing ? GetMethod(m).function : nothing

    if class.get_function === nothing
        class.get_function = GetFunc(codeGetExecuteCode)
    end
end

# PORT: class.c fixSubClassSendMethodsClass
@pce function fixSubClassSendMethodsClass(class::Class, m::PceMethod)::Nothing
    if class.realised == ON
        deleteHashTable(class.send_table, m.name)
        if notNil(class.sub_classes)
            @for_cell cell class.sub_classes begin
                fixSubClassSendMethodsClass(cell.value, m)
            end
        end
        if m.name == NAME_initialise
            @assign class initialise_method DEFAULT
        elseif m.name == NAME_catchAll
            @assign class send_catch_all DEFAULT
        elseif m.name == NAME_inEventArea
            class.in_event_area_function = INVOKE_FUNC
        end
    end
end

# PORT: class.c sendMethodClass
@pce function sendMethodClass(class::Class, m::SendMethod)::status
    realiseClass(class)

    if notNil(m.context)
        return errorPce(class, NAME_alreadyPartOf, m, m.context)
    end

    fixSubClassSendMethodsClass(class, PceMethod(m))
    @for_cell cell class.send_methods begin
        old = SendMethod(cell.value)

        if old.name == m.name && old != m
            deleteChain(class.send_methods, old)
            break
        end
    end

    appendChain(class.send_methods, m)
    @assign m context class
    if m.name == NAME_equal
        setDFlag(m, D_TYPENOWARN)
    end
    if offDFlag(class, DC_LAZY_SEND)
        lazyBindingClass(class, NAME_send, ON)
    end

    return SUCCEED
end

# PORT: class.c fixSubClassGetMethodsClass
@pce function fixSubClassGetMethodsClass(class::Class, m::PceMethod)::Nothing
    if class.realised == ON && !GD.inBoot      # TBD
        deleteHashTable(class.get_table, m.name)
        if notNil(class.sub_classes)
            @for_cell cell class.sub_classes begin
                fixSubClassGetMethodsClass(cell.value, m)
            end
        end
        if m.name == NAME_lookup
            @assign class lookup_method DEFAULT
        elseif m.name == NAME_convert
            @assign class convert_method DEFAULT
        end
    end
end

# PORT: class.c getMethodClass
@pce function getMethodClass(class::Class, m::GetMethod)::status
    realiseClass(class)

    if notNil(m.context)
        return errorPce(class, NAME_alreadyPartOf, m, m.context)
    end

    # delete old definition
    fixSubClassGetMethodsClass(class, PceMethod(m))

    @for_cell cell class.get_methods begin
        old = GetMethod(cell.value)

        if old.name == m.name && old != m
            deleteChain(class.get_methods, old)
            break
        end
    end
    # Insert new one
    appendChain(class.get_methods, m)
    @assign m context class
    if offDFlag(class, DC_LAZY_GET)
        lazyBindingClass(class, NAME_get, ON)
    end

    return SUCCEED
end

# PORT: class.c setChangedFunctionClass
@pce function setChangedFunctionClass(class::Class, func::SendFunc)::status
    class.changedFunction = func

    return SUCCEED
end

# TBD, but implementation needs to be cleaned first:
#   sendMethod(class, NAME_inEventArea, NAME_event, 2, "x=int", "y=int", "Test if location is in sensitive area", func);

# PORT: class.c setInEventAreaFunctionClass
@pce function setInEventAreaFunctionClass(class::Class, func::SendFunc)::status
    class.in_event_area_function = func

    return SUCCEED
end

# PORT: class.c isPceSlot
@pce function isPceSlot(class::Class, n::Int)::status
    var = Variable((class.instance_variables.elements::Vector{PceAny})[n + 1])

    return var.type.kind == NAME_alien ? FAIL : SUCCEED
end

# PORT: class.c allPceSlotsClass
@pce function allPceSlotsClass(class::Class)::status
    @for_vector class.instance_variables var::Variable begin
        if var.type.kind == NAME_alien
            return FAIL
        end
    end

    return SUCCEED
end

# ── object -> term ──────────────────────────────────────────────────────────────────────

# termClass(Class, FunctorName, Arity, Selector1 ...)
#     Define the term representation of Class to be
#
#         FunctorName(obj?Selector1, ...)

# PORT: class.c _termClass
@pce function _termClass(class::Class, name::String, argc::Int, args::Tuple)::Nothing
    realiseClass(class)

    if argc == ARGC_UNKNOWN
        @assign class term_names NIL
    else
        names = Vector{PceAny}(nothing, argc)

        for n in 0:(argc - 1)
            names[n + 1] = args[n + 1]

            if !isProperObject(names[n + 1]) || notName(names[n + 1])
                sysPce(
                    "Illegal selector (arg %d) to termClass of class %s",
                    n + 1,
                    pp(class.name)
                )
                return nothing
            end
        end

        @assign class term_names newObjectv(GD.ClassVector, argc, names)
    end
end

# PORT: class.c termClass
function termClass(class, name::String, argc::Int, args...)::Nothing
    return _termClass(class, name, argc, args)
end

# PORT: class.c sendMethodv
@pce function sendMethodv(
    class::Class, name::Name, group::Name, argc::Int, args::Tuple
)::status
    types = Vector{PceAny}(nothing, METHOD_MAX_ARGS)

    for i in 0:(argc - 1)
        type = args[i + 1]::String

        @pceassert i < METHOD_MAX_ARGS
        types[i + 1] = CtoType(type)
        if types[i + 1] === nothing
            sysPce("Bad type in sendMethod(): %s->%s: %s", pp(class.name), pp(name), type)
        end
    end

    tv = if GD.inBoot
        createVectorv(argc, types)
    else
        answerObjectv(GD.ClassVector, argc, types)
    end

    rawdoc = args[argc + 1]::Union{Nothing, String}
    if rawdoc !== nothing
        checkSummaryCharp(class.name, name, rawdoc)
        doc = isempty(rawdoc) ? NIL : staticCtoString(rawdoc)
    else
        doc = NIL
    end

    f = _sendfunc(args[argc + 2])
    m = createSendMethod(name, tv, doc, f)
    if notDefault(group)
        @assign m group group
    end

    @assign m context class
    appendChain(class.send_methods, m)

    if isNil(m.summary)
        super = getInheritedFromMethod(PceMethod(m))
        if super !== nothing
            @assign m summary SendMethod(super).summary
        end
    end

    return SUCCEED
end

# PORT: class.c sendMethod
function sendMethod(class, name, group, argc::Int, args...)::status
    rval = sendMethodv(class, name, group, argc, args)

    return rval
end

# PORT: class.c storeMethod
@pce function storeMethod(class::Class, name::Name, function_::SendFunc)::status
    var = getInstanceVariableClass(class, name)

    if var === nothing
        return sysPce(
            "storeMethod(): no variable %s on class %s", pp(name), pp(class.name)
        )
    end
    tv = if GD.inBoot
        createVectorv(1, PceAny[var.type])
    else
        answerObjectv(GD.ClassVector, 1, PceAny[var.type])
    end

    m = createSendMethod(name, tv, var.summary, function_)
    @assign m context class
    @assign m group var.group
    appendChain(class.send_methods, m)

    return SUCCEED
end

# PORT: class.c fetchMethod
@pce function fetchMethod(class::Class, name::Name, function_::GetFunc)::status
    var = getInstanceVariableClass(class, name)

    if var === nothing
        return sysPce(
            "fetchMethod(): no variable %s on class %s", pp(name), pp(class.name)
        )
    end
    tv = if GD.inBoot
        createVectorv(0, PceAny[])
    else
        answerObjectv(GD.ClassVector, 0, PceAny[])
    end

    m = createGetMethod(name, var.type, tv, var.summary, function_)
    @assign m context class
    @assign m group var.group
    appendChain(class.get_methods, m)

    return SUCCEED
end

# PORT: class.c getMethodv
@pce function getMethodv(
    class::Class, name::Name, group::Name, rtype::String, argc::Int, args::Tuple
)::status
    types = Vector{PceAny}(nothing, METHOD_MAX_ARGS)

    rt = CtoType(rtype)
    if rt === nothing
        return sysPce(
            "Bad return type in getMethod(): %s<-%s: %s", pp(class.name), pp(name), rtype
        )
    end
    for i in 0:(argc - 1)
        type = args[i + 1]::String

        @pceassert i < METHOD_MAX_ARGS
        types[i + 1] = CtoType(type)
        if types[i + 1] === nothing
            sysPce("Bad type in getMethod(): %s<-%s: %s", pp(class.name), pp(name), type)
        end
    end
    tv = if GD.inBoot
        createVectorv(argc, types)
    else
        answerObjectv(GD.ClassVector, argc, types)
    end

    rawdoc = args[argc + 1]::Union{Nothing, String}
    if rawdoc !== nothing
        checkSummaryCharp(class.name, name, rawdoc)
        doc = isempty(rawdoc) ? NIL : staticCtoString(rawdoc)
    else
        doc = NIL
    end

    f = _getfunc(args[argc + 2])
    m = createGetMethod(name, rt, tv, doc, f)
    if notDefault(group)
        @assign m group group
    end

    @assign m context class
    appendChain(class.get_methods, m)
    if isNil(m.summary)
        super = getInheritedFromMethod(PceMethod(m))
        if super !== nothing
            @assign m summary GetMethod(super).summary
        end
    end

    return SUCCEED
end

# PORT: class.c getMethod
function getMethod(class, name, group, rtype::String, argc::Int, args...)::status
    rval = getMethodv(class, name, group, rtype, argc, args)

    return rval
end

# ── reserved functions ──────────────────────────────────────────────────────────────────

# PORT: class.c cloneStyleClass
@pce function cloneStyleClass(class::Class, style::Name)::status
    realiseClass(class)
    @assign class cloneStyle style

    return SUCCEED
end

# PORT: class.c cloneStyleVariableClass
@pce function cloneStyleVariableClass(class::Class, slot::Name, style::Name)::status
    var = getLocaliseInstanceVariableClass(class, slot)
    if var !== nothing
        return cloneStyleVariable(var, style)
    end

    return FAIL
end

# PORT: class.c saveStyleVariableClass
@pce function saveStyleVariableClass(class::Class, slot::Name, style::Name)::status
    var = getLocaliseInstanceVariableClass(class, slot)
    if var !== nothing
        return saveStyleVariable(var, style)
    end

    return FAIL
end

# PORT: class.c saveStyleClass
@pce function saveStyleClass(class::Class, style::Name)::status
    realiseClass(class)
    @assign class saveStyle style

    return SUCCEED
end

# PORT: class.c setCloneFunctionClass
@pce function setCloneFunctionClass(
    class::Class, function_::Union{Nothing, SendFunc}
)::status
    class.cloneFunction = function_
    return SUCCEED
end

# PORT: class.c setRedrawFunctionClass
@pce function setRedrawFunctionClass(class::Class, function_::SendFunc)::status
    class.redrawFunction = function_

    sendMethod(
        class,
        NAME_RedrawArea,
        NAME_repaint,
        1,
        "area",
        "Repaint the argument area",
        function_
    )
    return SUCCEED
end

# PORT: class.c setLoadStoreFunctionClass
@pce function setLoadStoreFunctionClass(
    class::Class, load::Union{Nothing, SendFunc}, store::Union{Nothing, SendFunc}
)::status
    class.loadFunction = load
    class.saveFunction = store
    return SUCCEED
end

# PORT: class.c handleClass
@pce function handleClass(class::Class, handle::Handle)::status
    realiseClass(class)
    if isNil(class.handles)
        @assign class handles newObject(GD.ClassChain, handle)
    else
        appendChain(class.handles, handle)
    end

    return SUCCEED
end

# PORT: class.c solidClass
@pce function solidClass(class::Class, val::BoolObj)::status
    realiseClass(class)
    @assign class solid val

    return SUCCEED
end

# PORT: class.c sourceClass
@pce function sourceClass(
    class::Class, f::Union{Nothing, SendFunc}, file::String
)::status
    @assign class source newObject(GD.ClassSourceLocation, CtoName(file))

    return SUCCEED
end

# PORT: class.c localClass
@pce function localClass(
    class::Class, name::Name, group::Name, type::String, access::Name, doc::String
)::Nothing
    t = CtoType(type)
    if t === nothing
        sysPce("Bad type in variable: %s.%s: %s", pp(class.name), pp(name), type)
    end

    v = createVariable(name, t, access)

    if !isempty(doc)
        @assign v summary staticCtoString(doc)
    end
    if notDefault(group)
        @assign v group group
    end

    instanceVariableClass(class, v)
end

# PORT: class.c redefineLocalClass
@pce function redefineLocalClass(
    class::Class, name::Name, group::Name, type::String, access::Name, doc::String
)::Nothing
    t = CtoType(type)
    if t === nothing
        sysPce("Bad type in variable: %s.%s: %s", pp(class.name), pp(name), type)
    end

    v = createVariable(name, t, access)

    if !isempty(doc)
        @assign v summary staticCtoString(doc)
    end
    if notDefault(group)
        @assign v group group
    end

    refineVariableClass(class, v)
end

# PORT: class.c iv_access_names
const iv_access_names = Name[NAME_none, NAME_get, NAME_send, NAME_both]

# PORT: class.c declareClass
@pce function declareClass(class::Class, decls::classdecl)::status
    class.c_declarations = decls

    sourceClass(class, nothing, decls.source_file)
    if decls.term_arity != ARGC_INHERIT
        if decls.term_arity == ARGC_UNKNOWN
            @assign class term_names NIL
        else
            names = convert(Vector{PceAny}, decls.term_names)
            @assign class term_names newObjectv(GD.ClassVector, decls.term_arity, names)
        end
    end

    for iv in decls.variables
        acs = iv_access_names[(iv.flags & (IV_GET | IV_SEND)) + 1]

        if iv.flags & IV_REDEFINE != 0
            redefineLocalClass(class, iv.name, iv.group, iv.type, acs, iv.summary)
        else
            localClass(class, iv.name, iv.group, iv.type, acs, iv.summary)
        end

        if iv.flags & IV_STORE != 0
            storeMethod(class, iv.name, iv.context)
        elseif iv.flags & IV_FETCH != 0
            fetchMethod(class, iv.name, GetFunc(iv.context.f))
        end
    end
    # should be delayed too?
    for cv in decls.class_variables
        if cv.type === RC_REFINE
            refine_class_variable(class, strName(cv.name), cv.value)
        else
            attach_class_variable(class, cv.name, cv.type, cv.value, cv.summary)
        end
    end

    return SUCCEED
end

# PORT: class.c delegateClass
@pce function delegateClass(class::Class, name::Name)::status
    var = getInstanceVariableClass(class, name)

    if var !== nothing
        deleteChain(class.delegate, var)
        appendChain(class.delegate, var)

        return SUCCEED
    end

    return errorPce(class, NAME_noVariable, name)
end

# PORT: class.c prependDelegateClass
@pce function prependDelegateClass(class::Class, name::Name)::status
    var = getInstanceVariableClass(class, name)

    if var !== nothing
        deleteChain(class.delegate, var)
        prependChain(class.delegate, var)

        return SUCCEED
    end

    return errorPce(class, NAME_noVariable, name)
end

# PORT: class.c getInstanceClassv
@pce function getInstanceClassv(
    class::Class, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    return answerObjectv(class, argc, argv)
end

# PORT: class.c getInstanceVariableClass
@pce function getInstanceVariableClass(
    class::Class, which::PceAny
)::Union{Nothing, Variable}
    realiseClass(class)

    if isInteger(which)
        return getElementVector(class.instance_variables, which)
    end

    found = getMemberHashTable(class.local_table, which)
    if found !== nothing
        return found
    end

    @for_vector class.instance_variables var::Variable begin
        if var.name == which
            appendHashTable(class.local_table, which, var)
            return var
        end
    end

    return nothing                      # no such variable
end

# Lazy binding of methods.
#
# We do not want to build the entire method representation in <-send_methods, <-get_methods, <-instance_variables, <-get_table
# and <-send_table in one go. Many methods are never used in an application, and it would be good practice if their definition
# is never loaded from disk.
#
# Therefore, a <-get_table and <-send_table start off empty. If a method is needed, getSendMethodClass()/getGetMethodClass() is
# called, which first does a lookup in these tables. If the method is not found, getResolve(Send/Get)MethodClass() is called to
# find the method.
#
# One day, the implementation was simple. getResolve(Send/Get)MethodClass() just walked along the methods and variables and
# added the method or var to the table when found, or the constant @nil if the method was not found.
#
# Right now, life is harder as <-send_methods and <-get_methods are initially not filled either. There are two sources of
# methods: the classdecl structure from <-c_declarations and the host-language. Moreover, the definitions in the host-language
# may be changed at runtime (recompilation of source files).
#
# Two cases need to be considered. Binding all (send- or get-) methods and binding a single one. After all methods have been
# bound, no dynamic binding is needed until the sources are changed. If a single method needs to be bound, the system should
# first check whether the host has a more recent definition. If so, the host should pass its definition. If not, the current
# definition must be used.
#
# To realise this, the class is given a `generation number', and so is each method. If a method needs to be resolved, the
# system will first check the method chain. If the method chain contains a method with the same generation as the class, this
# one is used. If the number is older, or the method is not known at all, the host binder is called. If the host binder fails,
# the built-in binder is called. If this fails too, the instance variables are checked.
#
# class->clear_cache increments the generation number of the class.

# PORT: class.c boundSendMethodClass
@pce function boundSendMethodClass(class::Class, name::Name)::status
    if class.realised == ON
        @for_cell cell class.send_methods begin
            m = SendMethod(cell.value)

            if m.name == name
                return SUCCEED
            end
        end
        @for_vector class.instance_variables var::Variable begin
            if var.name == name && sendAccessVariable(var) && var.context == class
                return SUCCEED
            end
        end
    end

    return FAIL
end

# PORT: class.c boundGetMethodClass
@pce function boundGetMethodClass(class::Class, name::Name)::status
    if class.realised == ON
        @for_cell cell class.get_methods begin
            m = SendMethod(cell.value)

            if m.name == name
                return SUCCEED
            end
        end
        @for_vector class.instance_variables var::Variable begin
            if var.name == name && getAccessVariable(var) && var.context == class
                return SUCCEED
            end
        end
    end

    return FAIL
end

"The type names of a method row: C takes `types` for one string when the method has one argument."
decltypes(arity::Int, types::DeclTypes)::Vector{String} =
    if arity == 0
        String[]
    elseif arity == 1
        String[types::String]
    else
        types::Vector{String}
    end

# PORT: class.c attachLazySendMethodClass
@pce function attachLazySendMethodClass(class::Class, sm::senddecl)::SendMethod
    types = Vector{PceAny}(nothing, METHOD_MAX_ARGS)
    tps = decltypes(sm.arity, sm.types)

    @for_cell cell class.send_methods begin
        m = SendMethod(cell.value)
        if m.name == sm.name
            return m
        end
    end
    for i in 0:(sm.arity - 1)
        types[i + 1] = CtoType(tps[i + 1])
        if types[i + 1] === nothing
            sysPce(
                "Bad type in argument %d of %s->%s: %s",
                i + 1,
                pp(class.name),
                pp(sm.name),
                tps[i + 1]
            )
        end
    end

    tv = if GD.inBoot
        createVectorv(sm.arity, types)
    else
        answerObjectv(GD.ClassVector, sm.arity, types)
    end
    doc = sm.summary !== nothing ? staticCtoString(sm.summary) : DEFAULT
    m = createSendMethod(sm.name, tv, doc, sm.function)
    if notDefault(sm.group)
        @assign m group sm.group
    end

    appendChain(class.send_methods, m)
    @assign m context class
    if m.name == NAME_equal
        setDFlag(m, D_TYPENOWARN)
    end

    return m
end

# PORT: class.c attachLazyGetMethodClass
@pce function attachLazyGetMethodClass(class::Class, gm::getdecl)::GetMethod
    types = Vector{PceAny}(nothing, METHOD_MAX_ARGS)
    tps = decltypes(gm.arity, gm.types)

    @for_cell cell class.get_methods begin
        m = GetMethod(cell.value)
        if m.name == gm.name
            return m
        end
    end
    for i in 0:(gm.arity - 1)
        types[i + 1] = CtoType(tps[i + 1])
        if types[i + 1] === nothing
            sysPce(
                "Bad type in argument %d of %s<-%s: %s",
                i + 1,
                pp(class.name),
                pp(gm.name),
                tps[i + 1]
            )
        end
    end
    rtype = CtoType(gm.rtype)
    if rtype === nothing
        sysPce("Bad return-type in %s<-%s: %s", pp(class.name), pp(gm.name), gm.rtype)
    end

    tv = if GD.inBoot
        createVectorv(gm.arity, types)
    else
        answerObjectv(GD.ClassVector, gm.arity, types)
    end
    doc = gm.summary !== nothing ? staticCtoString(gm.summary) : DEFAULT
    m = createGetMethod(gm.name, rtype, tv, doc, gm.function)
    if notDefault(gm.group)
        @assign m group gm.group
    end

    appendChain(class.get_methods, m)
    @assign m context class

    return m
end

# Methods whose binding by the host is in progress in this thread. A bind runs Prolog, which may need other lazy methods, for
# example if a signal handler runs in the callback. Only asking the host again for the method it is binding is refused: that
# would loop.

# h/thread.jl declares the abstract type `bind_frame`, the type of the field `binding` (C's BindingMethods).
# PORT: class.c bind_frame as bind_frame_class
struct bind_frame_class <: bind_frame
    class::Class
    code::Name
    selector::Name
    parent::Union{Nothing, bind_frame}
end

# PORT: class.c resetMessageResolve
@pce function resetMessageResolve()::Nothing
    TheThreadData().binding = nothing
end

# PORT: class.c isBindingMethod
@pce function isBindingMethod(class::Class, code::Name, selector::Name)::Bool
    f = TheThreadData().binding
    while f !== nothing
        frame = f::bind_frame_class
        if frame.class == class && frame.code == code && frame.selector == selector
            return true
        end
        f = frame.parent
    end

    return false
end

# PORT: class.c bindMethod
@pce function bindMethod(class::Class, code::Name, selector::Name)::PceAny
    rval = FAIL
    cdecls = class.c_declarations

    if isDefault(selector) && cdecls !== nothing
        if code == NAME_send
            for sm in cdecls.send_methods
                attachLazySendMethodClass(class, sm)
            end
        else
            for gm in cdecls.get_methods
                attachLazyGetMethodClass(class, gm)
            end
        end
    end

    if !isBindingMethod(class, code, selector)
        frame = bind_frame_class(class, code, selector, TheThreadData().binding)

        TheThreadData().binding = frame
        c = class.resolve_method_message
        if notNil(c) && notDefault(c)
            if instanceOfObject(c, GD.ClassCode)
                @DEBUG NAME_class Cprintf(
                    "Asking host to resolve %s %s %s\n",
                    pp(code),
                    pp(class.name),
                    pp(selector)
                )
                rval = forwardCode(c, code, class.name, selector)
            end
        end
        TheThreadData().binding = frame.parent
    end

    if isDefault(selector)
        return DEFAULT
    end

    if rval
        ch = code == NAME_send ? class.send_methods : class.get_methods
        last = getTailChain(ch)

        # this will be the common case!
        if last !== nothing && PceMethod(last).name == selector
            return last
        end

        @for_cell cell ch begin
            m = PceMethod(cell.value)

            if m.name == selector
                return m
            end
        end
    else
        if cdecls !== nothing
            if code == NAME_send
                for sm in cdecls.send_methods
                    if sm.name == selector
                        return attachLazySendMethodClass(class, sm)
                    end
                end
            else                        # get
                for gm in cdecls.get_methods
                    if gm.name == selector
                        return attachLazyGetMethodClass(class, gm)
                    end
                end
            end
        end
    end

    return nothing
end

# PORT: class.c getResolveSendMethodClass
@pce function getResolveSendMethodClass(class::Class, name::Name)::PceAny
    realiseClass(class)

    super = class
    while notNil(super)
        sm = getMemberHashTable(super.send_table, name)
        if sm !== nothing
            if class != super
                appendHashTable(class.send_table, name, sm)
            end
            return sm
        end

        # first do built-in, so redefines
        # need to remove a method first
        @for_cell cell super.send_methods begin
            m = SendMethod(cell.value)

            if m.name == name
                appendHashTable(class.send_table, name, m)
                return m
            end
        end

        if onDFlag(super, DC_LAZY_SEND)
            sm = bindMethod(super, NAME_send, name)
            if sm !== nothing
                appendHashTable(class.send_table, name, sm)
                return sm
            end
        end

        @for_vector super.instance_variables var::Variable begin
            if var.name == name && sendAccessVariable(var) && var.context == super
                appendHashTable(class.send_table, name, var)
                return var
            end
        end
        super = super.super_class
    end

    appendHashTable(class.send_table, name, NIL)
    return nothing
end

# Find the implementation for get-behaviour defined on a class. This isn't very critical, as it is shielded by
# getGetMethodClass(), which performs caching.
#
# Class-variables are a nuisance, as it is defined that other get-implementation always precedes class-variables, even if the
# other behaviour is defined higher in the hierarchy.

# PORT: class.c getResolveGetMethodClass
# SYNC 11.0.4: f2c99bc9b
@pce function getResolveGetMethodClass(class::Class, name::Name)::PceAny
    cv = nothing

    realiseClass(class)

    super = class
    while notNil(super)
        gm = getMemberHashTable(super.get_table, name)
        if gm !== nothing
            if instanceOfObject(gm, GD.ClassClassVariable)
                mine = getClassVariableClass(class, name)

                mine !== nothing && (gm = mine)
            end
            if class != super
                appendHashTable(class.get_table, name, gm)
            end
            return gm
        end

        @for_cell cell super.get_methods begin
            m = GetMethod(cell.value)

            if m.name == name
                appendHashTable(class.get_table, name, m)
                return m
            end
        end

        if onDFlag(super, DC_LAZY_GET)
            gm = bindMethod(super, NAME_get, name)
            if gm !== nothing
                appendHashTable(class.get_table, name, gm)
                return gm
            end
        end

        @for_vector super.instance_variables var::Variable begin
            if var.name == name && getAccessVariable(var) && var.context == super
                appendHashTable(class.get_table, name, var)
                return var
            end
        end

        if cv === nothing
            @for_cell cell super.class_variables begin
                v = ClassVariable(cell.value)

                if v.name == name
                    cv = v
                    break
                end
            end
        end
        super = super.super_class
    end

    if cv !== nothing
        mine = getClassVariableClass(class, name)

        mine !== nothing && (cv = mine)          # e.g., set for this class
        appendHashTable(class.get_table, name, cv)
        return cv
    end

    appendHashTable(class.get_table, name, NIL)
    return nothing
end

# PORT: class.c clearCacheClass
@pce function clearCacheClass(class::Class)::status
    if class.realised == ON
        clearHashTable(class.send_table)
        clearHashTable(class.get_table)

        @assign class initialise_method DEFAULT
        @assign class lookup_method DEFAULT

        setDFlag(class, DC_LAZY_SEND | DC_LAZY_GET)

        installClass(class)             # Enter function special methods
    end

    return SUCCEED
end

# PORT: class.c deleteSendMethodClass
@pce function deleteSendMethodClass(class::Class, selector::Name)::status
    if class.realised == ON
        deleteHashTable(class.send_table, selector)
        @for_cell cell class.send_methods begin
            sm = SendMethod(cell.value)

            if sm.name == selector
                deleteChain(class.send_methods, sm)
                break
            end
        end

        if selector == NAME_initialise
            @assign class initialise_method DEFAULT
        elseif selector == NAME_catchAll
            @assign class send_catch_all DEFAULT
        end
    end

    return SUCCEED
end

# PORT: class.c deleteGetMethodClass
@pce function deleteGetMethodClass(class::Class, selector::Name)::status
    if class.realised == ON
        deleteHashTable(class.get_table, selector)
        @for_cell cell class.get_methods begin
            sm = GetMethod(cell.value)

            if sm.name == selector
                deleteChain(class.get_methods, sm)
                break
            end
        end

        if selector == NAME_lookup
            @assign class lookup_method DEFAULT
        elseif selector == NAME_convert
            @assign class convert_method DEFAULT
        end
    end

    return SUCCEED
end

# Sum the Int slot at `offset`, optionally including all sub-classes

# PORT: class.c getCountClass
@pce function getCountClass(class::Class, subtoo::BoolObj, offset::Int)::PceInt
    rval = instance(class).slots[offset + 1]::PceInt

    if notNil(class.sub_classes) && subtoo == ON
        @for_cell cell class.sub_classes begin
            rval = add(rval, getCountClass(cell.value, subtoo, offset))
        end
    end

    return rval
end

# PORT: class.c getNoCreatedClass
@pce function getNoCreatedClass(class::Class, subtoo::BoolObj)::PceInt
    return getCountClass(class, subtoo, slotindex(Class, :no_created))
end

# PORT: class.c getNoFreedClass
@pce function getNoFreedClass(class::Class, subtoo::BoolObj)::PceInt
    return getCountClass(class, subtoo, slotindex(Class, :no_freed))
end

# PORT: class.c getNoReachableClass
@pce function getNoReachableClass(class::Class, subtoo::BoolObj)::PceInt
    return getCountClass(class, subtoo, slotindex(Class, :no_reachable))
end

# ── keep track of instances ─────────────────────────────────────────────────────────────

# PORT: class.c createdClass
@pce function createdClass(class::Class, instance_::PceAny, how::Name)::status
    class.no_created = inc(class.no_created)
    clearCreatingObj(instance_)

    if notNil(class.created_messages)
        addCodeReference(instance_)     # avoid drop-out
        @for_cell cell class.created_messages begin
            forwardCode(cell.value, class.name, instance_, how)
        end
        delCodeReference(instance_)
    end

    if notNil(class.instances)
        appendHashTable(class.instances, instance_, ON)
    end

    return SUCCEED
end

# PORT: class.c freedClass
@pce function freedClass(class::Class, instance_::PceAny)::status
    clearFlag(instance_, F_INSPECT)

    class.no_freed = inc(class.no_freed)
    if notNil(class.freed_messages)
        addCodeReference(instance_)     # avoid looping
        @for_cell cell class.freed_messages begin
            forwardCode(cell.value, class.name, instance_)
        end
        if !isFreedObj(instance_)
            delCodeReference(instance_)
        end
    end

    if notNil(class.instances)
        deleteHashTable(class.instances, instance_)
    end

    return SUCCEED
end

# PORT: class.c recordInstancesClass
@pce function recordInstancesClass(
    class::Class, keep::BoolObj, recursive::BoolObj
)::status
    realiseClass(class)

    if keep != OFF && isNil(class.instances)
        @assign class instances createHashTable(toInt(16), NAME_none)
    elseif keep == OFF && notNil(class.instances)
        @assign class instances NIL
    end

    if recursive != OFF && notNil(class.sub_classes)
        @for_cell cell class.sub_classes begin
            recordInstancesClass(cell.value, keep, recursive)
        end
    end

    return SUCCEED
end

# PORT: class.c changedMessageClass
@pce function changedMessageClass(class::Class, msg::Code)::status
    realiseClass(class)

    if isNil(class.changed_messages)
        @assign class changed_messages newObject(GD.ClassChain, msg)
        return SUCCEED
    end

    return addChain(class.changed_messages, msg)
end

# PORT: class.c createdMessageClass
@pce function createdMessageClass(class::Class, msg::Code)::status
    realiseClass(class)

    if isNil(class.created_messages)
        @assign class created_messages newObject(GD.ClassChain, msg)
        return SUCCEED
    end

    return addChain(class.created_messages, msg)
end

# PORT: class.c freedMessageClass
@pce function freedMessageClass(class::Class, msg::Code)::status
    realiseClass(class)

    if isNil(class.freed_messages)
        @assign class freed_messages newObject(GD.ClassChain, msg)
        return SUCCEED
    end

    return addChain(class.freed_messages, msg)
end

# PORT: class.c getSuperClassNameClass
@pce function getSuperClassNameClass(cl::Class)::Union{Nothing, Name}
    if notNil(cl.super_class)
        return cl.super_class.name
    end

    return nothing
end

# ── manual support ──────────────────────────────────────────────────────────────────────

# PORT: class.c getManIdClass as getManIdClass_class
@pce function getManIdClass_class(class::Class)::Name
    if S_class.cdot === nothing
        S_class.cdot = CtoName("C.")
    end

    return getAppendName(S_class.cdot, class.name)
end

# PORT: class.c getManIndicatorClass as getManIndicatorClass_class
@pce function getManIndicatorClass_class(class::Class)::Name
    return CtoName("C")
end

# PORT: class.c append_class_header
@pce function append_class_header(cl::Class, tb::TextBuffer)::status
    appendTextBuffer(tb, CharArray(cl.name), ONE)
    CAppendTextBuffer(tb, "(")

    if isNil(cl.term_names)
        CAppendTextBuffer(tb, "...object...")
    else
        for i in 1:valInt(cl.term_names.size)
            if i != 1
                CAppendTextBuffer(tb, ", ")
            end
            appendTextBuffer(tb, getElementVector(cl.term_names, toInt(i)), ONE)
        end
    end
    CAppendTextBuffer(tb, ")")

    return SUCCEED
end

# Append the last columns of a <-man_summary: a book if the manual documents obj (->has_help) and the summary. See also
# man_book/2 in library(man/util).

# PORT: class.c appendManSummary
@pce function appendManSummary(
    tb::TextBuffer, obj::PceAny, summary::Union{Nothing, CharArray}
)::Nothing
    CAppendTextBuffer(tb, "\t")
    if hasSendMethodObject(obj, NAME_hasHelp) &&       # manual is loaded
        sendPCE(obj, NAME_hasHelp)
        if S_class.book === nothing
            S_class.book = UTF8ToName("\U1F4D6")       # U+1F4D6 OPEN BOOK
        end
        appendTextBuffer(tb, CharArray(S_class.book), ONE)
    end
    if summary !== nothing
        CAppendTextBuffer(tb, "\t")
        appendTextBuffer(tb, summary, ONE)
    end
end

# PORT: class.c getManHeaderClass
@pce function getManHeaderClass(cl::Class)::Union{Nothing, StringObj}
    realiseClass(cl)

    tb = TextBuffer(newObject(GD.ClassTextBuffer))
    tb.undo_buffer_size = ZERO

    append_class_header(cl, tb)

    str = getContentsTextBuffer(tb, ZERO, DEFAULT)
    doneObject(tb)

    return str
end

# PORT: class.c getManSummaryClass
@pce function getManSummaryClass(cl::Class)::Union{Nothing, StringObj}
    realiseClass(cl)

    tb = TextBuffer(newObject(GD.ClassTextBuffer))
    tb.undo_buffer_size = ZERO

    CAppendTextBuffer(tb, "C\t")
    append_class_header(cl, tb)

    appendManSummary(tb, cl, notNil(cl.summary) ? CharArray(cl.summary) : nothing)

    str = getContentsTextBuffer(tb, ZERO, DEFAULT)
    doneObject(tb)

    return str
end

# PORT: class.c isAClass
@pce function isAClass(class::Class, super::Class)::status
    return class.tree_index >= super.tree_index && class.tree_index < super.neighbour_index
end

# PORT: class.c numberTreeClass
@pce function numberTreeClass(class::Class, n::Int)::Int
    @DEBUG NAME_class Cprintf("numberTreeClass(%s, %d)\n", pp(class.name), n)
    class.tree_index = n
    n += 1
    if notNil(class.sub_classes)
        @for_cell cell class.sub_classes begin
            if instanceOfObject(cell.value, GD.ClassClass)     # stubs ...
                n = numberTreeClass(cell.value, n)
            end
        end
    end
    class.neighbour_index = n

    return n
end

# ── feature interface ───────────────────────────────────────────────────────────────────

# PORT: class.c featureClass
@pce function featureClass(class::Class, name::Name, value::PceAny)::status
    realiseClass(class)

    if isDefault(value)
        value = instance(ON)
    end

    if isNil(class.features)
        @assign class features newObject(GD.ClassSheet)
    end

    return valueSheet(class.features, name, value)
end

# PORT: class.c hasFeatureClass
@pce function hasFeatureClass(class::Class, name::Name, value::PceAny)::status
    realiseClass(class)

    if notNil(class.features)
        fval = getValueSheet(class.features, name)
        if fval !== nothing && (isDefault(value) || value == fval)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: class.c getFeatureClass
@pce function getFeatureClass(class::Class, name::Name)::PceAny
    realiseClass(class)

    if notNil(class.features)
        return getValueSheet(class.features, name)
    end

    return nothing
end

# ── lazy method binding ─────────────────────────────────────────────────────────────────

# PORT: class.c getLazyBindingClass
@pce function getLazyBindingClass(class::Class, which::Name)::BoolObj
    mask = which == NAME_send ? DC_LAZY_SEND : DC_LAZY_GET

    return onDFlag(class, mask) ? ON : OFF
end

# PORT: class.c lazyBindingClass
@pce function lazyBindingClass(class::Class, which::Name, val::BoolObj)::status
    mask = which == NAME_send ? DC_LAZY_SEND : DC_LAZY_GET

    @DEBUG NAME_lazyBinding Cprintf(
        "lazyBindingClass(%s, %s, %s)\n", pp(class), pp(which), pp(val)
    )

    if val == ON
        setDFlag(class, mask)
    else
        if onDFlag(class, mask)
            bindMethod(class, which, DEFAULT)
            clearDFlag(class, mask)
        end
    end

    return SUCCEED
end

# PORT: class.c getSendMethodsClass
@pce function getSendMethodsClass(class::Class)::Chain
    realiseClass(class)
    lazyBindingClass(class, NAME_send, OFF)

    return class.send_methods
end

# PORT: class.c getGetMethodsClass
@pce function getGetMethodsClass(class::Class)::Chain
    realiseClass(class)
    lazyBindingClass(class, NAME_get, OFF)

    return class.get_methods
end

# PORT: class.c getSubClassesClass
@pce function getSubClassesClass(class::Class)::Union{Nothing, Chain}
    if notNil(class.sub_classes)
        return class.sub_classes
    end

    return nothing
end

# PORT: class.c makeClassClass
@pce function makeClassClass(class::Class)::status
    sourceClass(class, SendFunc(makeClassClass), @__FILE__)
    localClass(class, NAME_name, NAME_name, "name", NAME_get, "Name of the class")
    localClass(
        class,
        NAME_summary,
        NAME_manual,
        "string*",
        NAME_both,
        "Summary documentation for class"
    )
    localClass(
        class,
        NAME_creator,
        NAME_manual,
        "{built_in,host,C++}",
        NAME_get,
        "Who created the class"
    )
    localClass(
        class, NAME_superClass, NAME_type, "class*", NAME_get, "Immediate super class"
    )
    localClass(class, NAME_subClasses, NAME_type, "chain*", NAME_none, "Sub classes")
    localClass(
        class,
        NAME_instanceVariables,
        NAME_behaviour,
        "vector",
        NAME_get,
        "Vector object holding all instance variables"
    )
    localClass(
        class,
        NAME_sendMethods,
        NAME_behaviour,
        "chain",
        NAME_none,
        "Send methods not inherited"
    )
    localClass(
        class,
        NAME_getMethods,
        NAME_behaviour,
        "chain",
        NAME_none,
        "Get methods not inherited"
    )
    localClass(
        class,
        NAME_termNames,
        NAME_term,
        "vector*",
        NAME_both,
        "Selectors to obtain term arguments"
    )
    localClass(
        class,
        NAME_delegate,
        NAME_behaviour,
        "chain",
        NAME_get,
        "Instance variables for delegation"
    )
    localClass(
        class,
        NAME_classVariables,
        NAME_default,
        "chain",
        NAME_get,
        "User setable class-variables"
    )
    localClass(
        class,
        NAME_cloneStyle,
        NAME_copy,
        "{recursive,none,relation}",
        NAME_both,
        "How to clone instances"
    )
    localClass(
        class,
        NAME_saveStyle,
        NAME_file,
        "{normal,external,nil}",
        NAME_both,
        "How to save instances to file"
    )
    localClass(
        class,
        NAME_features,
        NAME_version,
        "sheet*",
        NAME_none,
        "Defined features on this class"
    )
    localClass(
        class,
        NAME_noCreated,
        NAME_statistics,
        "int",
        NAME_none,
        "Number of instances created"
    )
    localClass(
        class, NAME_noFreed, NAME_statistics, "int", NAME_none, "Number of instances freed"
    )
    localClass(
        class,
        NAME_noReachable,
        NAME_statistics,
        "int",
        NAME_none,
        "Number of instances reached by the last recursive ->_check"
    )
    localClass(
        class,
        NAME_solid,
        NAME_repaint,
        "bool",
        NAME_none,
        "Graphicals: image affects ALL pixels"
    )
    localClass(
        class,
        NAME_selectionStyle,
        NAME_selection,
        "{none,invert,corner_handles,side_handles,corner_and_side_handles,line_handles,path_handles}*",
        NAME_both,
        "Graphicals: visual feedback of selected"
    )
    localClass(
        class,
        NAME_handles,
        NAME_relation,
        "chain*",
        NAME_both,
        "Graphicals: connection points for links"
    )
    localClass(
        class, NAME_instanceSize, NAME_oms, "int", NAME_get, "Size of an instance in bytes"
    )
    localClass(
        class, NAME_slots, NAME_oms, "int", NAME_get, "Total number of instance variables"
    )
    localClass(
        class,
        NAME_source,
        NAME_manual,
        "source_location*",
        NAME_both,
        "Location in the sources"
    )
    localClass(
        class,
        NAME_changedMessages,
        NAME_change,
        "chain*",
        NAME_both,
        "Report (forward) changes to instances"
    )
    localClass(
        class,
        NAME_createdMessages,
        NAME_change,
        "chain*",
        NAME_both,
        "Report (forward) created instances"
    )
    localClass(
        class,
        NAME_freedMessages,
        NAME_change,
        "chain*",
        NAME_both,
        "Report (forward) freed instances"
    )
    localClass(
        class,
        NAME_unAnswer,
        NAME_oms,
        "bool",
        NAME_both,
        "Incremental garbage collection hint"
    )
    localClass(
        class,
        NAME_makeClassMethod,
        NAME_realise,
        "code*",
        NAME_get,
        "Code object to ->realise the class"
    )
    localClass(
        class,
        NAME_initialiseMethod,
        NAME_cache,
        "[send_method]",
        NAME_none,
        "Used to initialise a new instance"
    )
    localClass(
        class,
        NAME_sendCatchAll,
        NAME_cache,
        "[send_method]*",
        NAME_none,
        "Handle not-yet-handled send messages"
    )
    localClass(
        class,
        NAME_getCatchAll,
        NAME_cache,
        "[get_method]*",
        NAME_none,
        "Handle not-yet-handled get messages"
    )
    localClass(
        class, NAME_convertMethod, NAME_cache, "[get_method]*", NAME_none, "Type conversion"
    )
    localClass(
        class, NAME_lookupMethod, NAME_cache, "[get_method]*", NAME_none, "Type conversion"
    )
    localClass(
        class,
        NAME_resolveMethodMessage,
        NAME_cache,
        "[code|host_data]*",
        NAME_both,
        "Hook for lazy attachment of methods"
    )
    localClass(
        class,
        NAME_sendTable,
        NAME_cache,
        "hash_table",
        NAME_get,
        "Hash table for all send methods"
    )
    localClass(
        class,
        NAME_getTable,
        NAME_cache,
        "hash_table",
        NAME_get,
        "Hash table for all get methods"
    )
    localClass(
        class,
        NAME_localTable,
        NAME_cache,
        "hash_table",
        NAME_get,
        "Hash table for all instance variables"
    )
    localClass(
        class,
        NAME_classVariableTable,
        NAME_cache,
        "hash_table*",
        NAME_get,
        "Hash table for all class-variables"
    )
    localClass(
        class,
        NAME_instances,
        NAME_debugging,
        "hash_table*",
        NAME_get,
        "Hash table holding existing instances"
    )
    localClass(
        class, NAME_realised, NAME_realise, "bool", NAME_get, "@on if class is realised"
    )
    localClass(
        class,
        NAME_initVariables,
        NAME_cache,
        "{static,value,function}",
        NAME_get,
        "How variables must be initialised"
    )
    localClass(
        class,
        NAME_proto,
        NAME_cache,
        "alien:InstanceProto",
        NAME_none,
        "Prototype instance + info for fast creation"
    )
    localClass(
        class,
        NAME_treeIndex,
        NAME_cache,
        "alien:int",
        NAME_none,
        "Index in depth-first numbering of hierarchy"
    )
    localClass(
        class,
        NAME_neighbourIndex,
        NAME_cache,
        "alien:int",
        NAME_none,
        "Index of neighbour in hierarchy"
    )
    localClass(
        class,
        NAME_getFunction,
        NAME_internal,
        "alien:GetFunc",
        NAME_none,
        "Execute function-objects"
    )
    localClass(
        class,
        NAME_sendFunction,
        NAME_internal,
        "alien:SendFunc",
        NAME_none,
        "Execute code-objects"
    )
    localClass(
        class,
        NAME_saveFunction,
        NAME_internal,
        "alien:SendFunc",
        NAME_none,
        "C-function to save alien data"
    )
    localClass(
        class,
        NAME_loadFunction,
        NAME_internal,
        "alien:SendFunc",
        NAME_none,
        "C-function to reload alien data"
    )
    localClass(
        class,
        NAME_cloneFunction,
        NAME_internal,
        "alien:SendFunc",
        NAME_none,
        "C function to clone alien data"
    )
    localClass(
        class,
        NAME_redrawFunction,
        NAME_internal,
        "alien:SendFunc",
        NAME_none,
        "C function to repaint graphicals"
    )
    localClass(
        class,
        NAME_changedFunction,
        NAME_internal,
        "alien:SendFunc",
        NAME_none,
        "C function to trap slot changes"
    )
    localClass(
        class,
        NAME_inEventArea,
        NAME_internal,
        "alien:SendFunc",
        NAME_none,
        "Graphicals: test if event in area"
    )
    localClass(
        class,
        NAME_makeClassFunction,
        NAME_internal,
        "alien:VoidFunc",
        NAME_none,
        "C-function that created the class"
    )
    localClass(
        class,
        NAME_boot,
        NAME_internal,
        "alien:int",
        NAME_none,
        "#PCE slots when booting; 0 otherwise"
    )
    localClass(
        class,
        NAME_cDeclarations,
        NAME_internal,
        "alien:classdecl*",
        NAME_none,
        "Description left by C-compiler"
    )
    termClass(class, "class", 2, NAME_name, NAME_superClassName)
    saveStyleClass(class, NAME_external)
    cloneStyleClass(class, NAME_none)
    fetchMethod(class, NAME_sendMethods, GetFunc(getSendMethodsClass))
    fetchMethod(class, NAME_getMethods, GetFunc(getGetMethodsClass))
    sendMethod(
        class,
        NAME_initialise,
        DEFAULT,
        2,
        "name=name",
        "super=[class]*",
        "Create from name and super class",
        initialiseClass
    )
    sendMethod(class, NAME_unlink, DEFAULT, 0, "Remove from tables", unlinkClass)
    sendMethod(
        class,
        NAME_changedMessage,
        NAME_change,
        1,
        "code",
        "Add message to trap changed slots",
        changedMessageClass
    )
    sendMethod(
        class,
        NAME_createdMessage,
        NAME_change,
        1,
        "code",
        "Add message to trap created instances",
        createdMessageClass
    )
    sendMethod(
        class,
        NAME_freedMessage,
        NAME_change,
        1,
        "code",
        "Add message to trap freed instances",
        freedMessageClass
    )
    sendMethod(
        class,
        NAME_recordInstances,
        NAME_debugging,
        2,
        "record=[bool]",
        "recursive=[bool]",
        "Maintain <-instances table",
        recordInstancesClass
    )
    sendMethod(
        class,
        NAME_sendMethod,
        NAME_behaviour,
        1,
        "send_method",
        "Add/redefine send method",
        sendMethodClass
    )
    sendMethod(
        class,
        NAME_getMethod,
        NAME_behaviour,
        1,
        "get_method",
        "Add/redefine get method",
        getMethodClass
    )
    sendMethod(
        class,
        NAME_instanceVariable,
        NAME_behaviour,
        1,
        "variable",
        "Add/redefine instance variable",
        instanceVariableClass
    )
    sendMethod(
        class,
        NAME_isA,
        NAME_type,
        1,
        "class",
        "Test if I'm a subclass of argument",
        isAClass
    )
    sendMethod(
        class,
        NAME_handle,
        NAME_relation,
        1,
        "handle",
        "Add handle for graphical instances",
        handleClass
    )
    sendMethod(
        class,
        NAME_cloneStyleVariable,
        NAME_copy,
        2,
        "variable=name|int",
        "style={recursive,reference,reference_chain,value,alien,nil}",
        "Set <->clone_style of named variable",
        cloneStyleVariableClass
    )
    sendMethod(
        class,
        NAME_saveStyleVariable,
        NAME_file,
        2,
        "variable=name|int",
        "style={normal,nil}",
        "Set the save style for named variable",
        saveStyleVariableClass
    )
    sendMethod(
        class,
        NAME_delegate,
        NAME_behaviour,
        1,
        "variable=name|int",
        "Add instance-variable for delegation",
        delegateClass
    )
    sendMethod(
        class,
        NAME_prependDelegate,
        NAME_behaviour,
        1,
        "variable=name|int",
        "Add instance-variable for delegation (as first)",
        prependDelegateClass
    )
    sendMethod(
        class,
        NAME_realise,
        NAME_realise,
        0,
        "Declare methods/variables, etc.",
        realiseClass
    )
    sendMethod(
        class,
        NAME_install,
        NAME_behaviour,
        0,
        "Prepare class for creating instances",
        installClass
    )
    sendMethod(
        class,
        NAME_clearCache,
        NAME_cache,
        0,
        "Clear method resolution cache",
        clearCacheClass
    )
    sendMethod(
        class,
        NAME_deleteSendMethod,
        NAME_cache,
        1,
        "name",
        "Delete a send-method",
        deleteSendMethodClass
    )
    sendMethod(
        class,
        NAME_deleteGetMethod,
        NAME_cache,
        1,
        "name",
        "Delete a get-method",
        deleteGetMethodClass
    )
    sendMethod(
        class,
        NAME_feature,
        NAME_version,
        2,
        "feature=name",
        "value=[any]",
        "Register class feature",
        featureClass
    )
    sendMethod(
        class,
        NAME_hasFeature,
        NAME_version,
        2,
        "feature=name",
        "value=[any]",
        "Test if class has feature",
        hasFeatureClass
    )
    sendMethod(
        class,
        NAME_boundSendMethod,
        NAME_cache,
        1,
        "name",
        "Test if class defines send_method `name'",
        boundSendMethodClass
    )
    sendMethod(
        class,
        NAME_boundGetMethod,
        NAME_cache,
        1,
        "name",
        "Test if class defines get_method `name'",
        boundGetMethodClass
    )
    sendMethod(
        class,
        NAME_lazyBinding,
        NAME_cache,
        2,
        "{send,get}",
        "bool",
        "Determines when messages are bound",
        lazyBindingClass
    )
    getMethod(
        class,
        NAME_subClass,
        NAME_oms,
        "class",
        1,
        "name",
        "Create a class below this one (or return existing)",
        getSubClassClass
    )
    getMethod(
        class,
        NAME_instance,
        NAME_oms,
        "object",
        1,
        "argument=unchecked ...",
        "Create instance of the class from argument",
        getInstanceClassv
    )
    getMethod(
        class,
        NAME_instanceVariable,
        NAME_meta,
        "variable",
        1,
        "name|int",
        "Get instance variable from name of offset",
        getInstanceVariableClass
    )
    getMethod(
        class,
        NAME_manId,
        NAME_manual,
        "name",
        0,
        "Identifier for the manual (C.<name>)",
        getManIdClass_class
    )
    getMethod(
        class,
        NAME_manIndicator,
        NAME_manual,
        "name",
        0,
        "Indicator for the manual (C)",
        getManIndicatorClass_class
    )
    getMethod(
        class,
        NAME_manHeader,
        NAME_manual,
        "string",
        0,
        "New string with with term description",
        getManHeaderClass
    )
    getMethod(
        class,
        NAME_manSummary,
        NAME_manual,
        "string",
        0,
        "New string with header and summary",
        getManSummaryClass
    )
    getMethod(
        class,
        NAME_getMethod,
        NAME_meta,
        "behaviour",
        1,
        "name",
        "Method implementing named get behaviour",
        getGetMethodClass
    )
    getMethod(
        class,
        NAME_sendMethod,
        NAME_meta,
        "behaviour",
        1,
        "name",
        "Method implementing named get behaviour",
        getSendMethodClass
    )
    getMethod(
        class,
        NAME_superClassName,
        NAME_type,
        "name",
        0,
        "Name of super-class or @nil (term description",
        getSuperClassNameClass
    )
    getMethod(
        class,
        NAME_subClasses,
        NAME_type,
        "chain",
        0,
        "Chain holding sub-classes of this class",
        getSubClassesClass
    )
    getMethod(
        class,
        NAME_convert,
        DEFAULT,
        "class",
        1,
        "any",
        "Convert class name",
        getConvertClass
    )
    getMethod(
        class,
        NAME_lookup,
        NAME_oms,
        "class",
        2,
        "name=name",
        "super=[class]",
        "Lookup in @classes and verify super",
        getLookupClass
    )
    getMethod(
        class,
        NAME_feature,
        NAME_version,
        "any",
        1,
        "feature=name",
        "Get value of given feature",
        getFeatureClass
    )
    getMethod(
        class,
        NAME_lazyBinding,
        NAME_cache,
        "bool",
        1,
        "{send,get}",
        "@on if methods are bound lazy",
        getLazyBindingClass
    )
    getMethod(
        class,
        NAME_noCreated,
        NAME_statistics,
        "int",
        1,
        "sub_too=[bool]",
        "How many instances were created",
        getNoCreatedClass
    )
    getMethod(
        class,
        NAME_noReachable,
        NAME_statistics,
        "int",
        1,
        "sub_too=[bool]",
        "How many instances were reached by the last recursive ->_check",
        getNoReachableClass
    )
    getMethod(
        class,
        NAME_noFreed,
        NAME_statistics,
        "int",
        1,
        "sub_too=[bool]",
        "How many instances were freed",
        getNoFreedClass
    )

    # resource functions
    sendMethod(
        class,
        NAME_classVariableValue,
        NAME_default,
        2,
        "name",
        "any",
        "Set value of named class variable",
        classVariableValueClass
    )
    getMethod(
        class,
        NAME_classVariable,
        NAME_default,
        "class_variable",
        1,
        "name",
        "Associated class variable from name",
        getClassVariableClass
    )

    return SUCCEED
end
