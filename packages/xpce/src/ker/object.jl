# UPSTREAM: swipl-devel packages/xpce/src/ker/object.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class object, the root of the class hierarchy: assignment with reference counts, creating, freeing and cloning objects,
# object-level attributes, constraints, hypers and methods, the change messages, ->_check and the methods of every object.
#
# Creating objects. A function that makes an end-point object uses `globalObject`, one that stores the object at once in another one
# `@assign me field newObject(...)`, one whose result is a new object `answerObject(...)`: nobody is responsible for it yet, the flag
# F_ANSWER says so and it is on the answer stack until it is assigned, locked or collected. `tempObject` makes an argument for one
# call, `considerPreserveObject` ends its use.

"""
What C passes as `Any *field`: the word number of a slot, or the address of an `Any` outside the slots (the value of a cell, an element
of a vector, a symbol of a hash table) as a `Ref{PceAny}`.
"""
const FieldAddress = Union{Int, Ref{PceAny}}
@inline fieldvalue(o::instance, field::Int)::PceAny = o.slots[field + 1]::PceAny
@inline fieldvalue(::instance, field::Ref{PceAny})::PceAny = field[]
@inline setfieldvalue!(o::instance, field::Int, v::PceAny) = (o.slots[field + 1]=v; nothing)
@inline setfieldvalue!(::instance, field::Ref{PceAny}, v::PceAny) = (field[]=v; nothing)

"""
The arguments of a C function that ends its `...` with EAV: a NULL among them ends the list too. Compiled once for all lists, as in
C, so `_get_result` finds the `Any` of a value by tests of its type; the functions with the `...` are a part of their callers.
"""
Base.@inline Base.@constprop :none Base.@nospecializeinfer function eav_args(
    @nospecialize(args::Tuple)
)::Vector{PceAny}
    argv = PceAny[]
    for a in args
        v = _get_result(a)
        v === nothing && break
        push!(argv, v)
    end
    return argv
end

"One word of an object copied as C copies its bits: an embedded string is a header and a pointer, not a shared record."
@inline copyword(w::SlotWord)::SlotWord = w isa PceString ? assignString(PceString(), w) : w

# PORT: object.c clone_field
mutable struct clone_field
    instance::instance
    field::Int
    old_value::PceAny
    flags::UInt
    next::Union{Nothing, clone_field}
end

"The statics of object.c; `done` is the one of getFindAllSendMethodsObject."
mutable struct object_state
    done::Union{Nothing, HashTable}
    CloneTable::Union{Nothing, HashTable}
    CloneFields::Union{Nothing, clone_field}
    check_silent::Bool             # ->_check(silent := @on)
end
const S_object = object_state(nothing, nothing, nothing, false)

# ── references ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: object.c unreferencedObject
@pce function unreferencedObject(obj::PceAny)::Nothing
    i = obj

    if noRefsObj(i)
        if isFreedObj(i)
            @DEBUG NAME_free Cprintf("Doing (code-)deferred unalloc on %s\n", pp(i))
            unallocObject(i)
            GD.deferredUnalloced -= 1
        end
    else
        if onFlag(i, F_CREATING | F_FREEING | F_FREED)
            errorPce(GD.PCE, NAME_negativeRefCountInCreate, i)
        else
            errorPce(GD.PCE, NAME_negativeRefCount, i)
        end
    end
end

# PORT: object.c addRefObject
@pce function addRefObject(from::PceAny, to::PceAny)::Nothing
    if GD.inBoot || classOfObject(from).un_answer == ON
        deleteAnswerObject(to)
    end

    addRefObj(to)
    if onFlag(to, F_INSPECT)
        addCodeReference(from)
        changedObject(to, NAME_addReference, from)
        delCodeReference(from)
    end
end

# PORT: object.c delRefObject
@pce function delRefObject(from::PceAny, to::PceAny)::Nothing
    if onFlag(to, F_INSPECT)
        addCodeReference(to)
        addCodeReference(from)
        delRefObj(to)
        changedObject(to, NAME_delReference, from)
        delCodeReference(from)
        delCodeReference(to)
        freeableObj(to)
    else
        delRefObj(to)
        if isFreedObj(to)
            checkDeferredUnalloc(to)                   # may unalloc `to`
        elseif noRefsObj(to) && !onFlag(to, F_LOCKED | F_PROTECTED | F_ANSWER)
            freeObject(to)                             # last (code) reference: free it
        end
    end
end

# PORT: object.c assignField
"""
    assignField(instance, field, value)

Every assignment to a field of an object goes through this function (`@assign`): it takes care of the reference counts and what
the garbage collector and the inspectors have to know. `field` is a `FieldAddress`.
"""
@pce function assignField(inst::Instance, field::FieldAddress, value::PceAny)::Nothing
    old = fieldvalue(inst, field)
    if old === value                                   # no change
        return nothing
    end

    if GD.PCEdebugging && !onFlag(inst, F_CREATING | F_FREEING)
        # C's offset of an address outside the slots is no index of a variable
        v = if field isa Int
            getElementVector(classOfObject(inst).instance_variables, toInt(field))
        else
            nothing
        end

        if v !== nothing && DebuggingProgramObject(v, D_TRACE)
            writef("V %O ->%s: %O --> %O\n", inst, Variable(v).name, old, value)
        end
    end

    setfieldvalue!(inst, field, value)
    if isObject(value) && !isProtectedObj(value)
        addRefObject(inst, value)
    end
    if isObject(old) && !isProtectedObj(old)
        delRefObject(inst, old)
    end

    if onFlag(inst, F_INSPECT)
        callSend(classOfObject(inst).changedFunction::SendFunc, inst, field)
    end
end

# ── creating objects ────────────────────────────────────────────────────────────────────────────────────

# PORT: object.c hasClassVariableVariable
"Whether a class variable of `class` or a super class gives the initial value of the instance variable `v`."
@pce function hasClassVariableVariable(v::Variable, class::Class)::status
    while notNil(class)
        @for_cell cell class.class_variables begin
            cv = ClassVariable(cell.value)

            if cv.name == v.name
                return SUCCEED
            end
        end
        class = class.super_class
    end

    return FAIL
end

# PORT: object.c updateInstanceProtoClass
"Makes `class.proto`, the object `allocObject` copies: every slot has its initial value as far as no code has to run."
@pce function updateInstanceProtoClass(class::Class)::Nothing
    slots = valInt(class.slots)
    size = valInt(class.instance_size)
    var = class.instance_variables.elements
    init_variables = NAME_static

    proto = instance_proto(size, alloc(size))
    class.proto = proto
    obj = proto.proto
    fill!(obj.slots, nothing)                          # clear the non-slot C fields
    initHeaderObj(obj, class)

    for i in 1:slots
        v = Variable((var::Vector{PceAny})[i])

        if hasClassVariableVariable(v, class)
            obj.slots[i] = CLASSDEFAULT
            setFlag(obj, F_OBTAIN_CLASSVARS)
            @DEBUG NAME_classVariable Cprintf(
                "Set %s-%s to @class_default\n", pp(class.name), pp(v.name)
            )
        else
            obj.slots[i] = v.alloc_value
            if init_variables != NAME_function
                if isFunction(v.init_function)
                    init_variables = NAME_function
                elseif notNil(v.init_function)
                    init_variables = NAME_value
                end
            end
        end
    end

    @assign class init_variables init_variables
end

# PORT: object.c unallocInstanceProtoClass
@pce function unallocInstanceProtoClass(class::Class)::Nothing
    proto = class.proto

    if proto !== nothing
        unalloc(proto.size, proto.proto)
        class.proto = nothing
    end
end

# PORT: object.c allocObject
"A new object of `class`, not initialised (`funcs` is not used, upstream neither)."
@pce function allocObject(class::Class, funcs::Bool)::PceAny
    @label again
    proto = class.proto
    if proto !== nothing
        obj = alloc(proto.size)
        from = proto.proto
        obj.flags = from.flags                         # C: cpdata() of the whole object
        obj.references = from.references
        obj.class = from.class
        for i in eachindex(from.slots)
            obj.slots[i] = copyword(from.slots[i])
        end

        return obj
    end

    if class.boot != 0
        size = valInt(class.instance_size)
        slots = div(size - structsize(PceObject), 8)
        obj = alloc(size)
        fill!(obj.slots, nothing)                      # clear the non-slot C fields
        initHeaderObj(obj, class)

        for i in 0:(slots - 1)
            obj.slots[i + 1] = i < class.boot ? NIL : nothing
        end

        return obj
    else
        updateInstanceProtoClass(class)
        @goto again
    end
end

# PORT: object.c init_slots
"C walks a pointer to the slots beside `var` and does not use it."
@pce function init_slots(obj::Instance, slots::Int, var::AbstractVector{PceAny})::status
    for i in 1:slots
        v = Variable(var[i])
        f = v.init_function

        if notNil(f)
            value = expandCodeArgument(f)
            if value === nothing || !sendVariable(v, obj, value)       # assignField?
                return errorPce(v, NAME_initVariableFailed, obj)
            end
        end
    end

    return SUCCEED
end

# PORT: object.c initialiseObject
@pce function initialiseObject(obj::Instance)::status
    class = classOfObject(obj)
    rval = SUCCEED

    if class.init_variables != NAME_static
        slots = valInt(class.slots)
        var = class.instance_variables.elements

        if class.init_variables == NAME_function
            @withReceiver obj classOfObject(obj) begin
                rval = init_slots(obj, slots, var)
            end
        else
            rval = init_slots(obj, slots, var)
        end
    end

    return rval
end

# PORT: object.c createObjectv
"`cl` is an `Any`: a name or a type is resolved to the class here."
@pce function createObjectv(
    assoc::Name, cl::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    # Resolve the class (caller?)
    if !instanceOfObject(cl, GD.ClassClass)
        c2 = getMemberHashTable(GD.classTable, cl)
        if c2 === nothing
            c2 = checkType(cl, GD.TypeClass, NIL)
        end
        if c2 !== nothing
            cl = c2
        else
            errorPce(cl, NAME_noClass)
            return nothing
        end
    end
    class = Class(cl)

    # Prepare the class
    if class.realised != ON
        realiseClass(class)
    end
    if isDefault(class.lookup_method) || isDefault(class.initialise_method)
        bindNewMethodsClass(class)
    end

    # Try lookup of existing object
    if notNil(class.lookup_method)
        rval = getGetGetMethod(class.lookup_method, class, argc, argv)
        if rval !== nothing
            return rval
        end
    end

    # Check assoc redefinition
    if notNil(assoc)
        if getObjectAssoc(assoc) !== nothing
            exceptionPce(GD.PCE, NAME_redefinedAssoc, assoc)
        end
        if getObjectAssoc(assoc) !== nothing
            errorPce(GD.PCE, NAME_redefinedAssoc, assoc)
            return nothing
        end
    end

    # Allocate the object
    rval = allocObject(class, true)
    addCodeReference(rval)                             # avoid drop-out
    if notNil(assoc)                                   # Create name association
        newAssoc(assoc, rval)
    end
    if class.init_variables != NAME_static
        if !initialiseObject(rval)
            @goto failed
        end
    end

    # Initialise the object
    if sendSendMethod(class.initialise_method, rval, argc, argv)
        createdClass(class, rval, NAME_new)
        delCodeReference(rval)
        return rval
    end

    @label failed
    av = PceAny[rval]                                  # @arg1
    for i in 1:argc
        push!(av, argv[i])
    end

    exceptionPcev(GD.PCE, NAME_initialiseFailed, argc + 1, av)
    deleteAssoc(rval)
    delCodeReference(rval)
    freeableObj(rval)
    return nothing
end

# PORT: object.c newObjectv
@pce function newObjectv(class::PceAny, argc::Int, argv::AbstractVector{PceAny})::PceAny
    return createObjectv(NIL, class, argc, argv)
end

# PORT: object.c globalObjectv
@pce function globalObjectv(
    assoc::Name, class::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    @DEBUG_BOOT Cprintf("globalObject @%s ... ", pp(assoc))
    rval = createObjectv(assoc, class, argc, argv)
    @DEBUG_BOOT Cprintf("ok\n")

    return rval
end

# PORT: object.c makeTempObject
@pce function makeTempObject(obj::PceAny)::status
    if isObject(obj)
        addCodeReference(obj)
    end

    return SUCCEED
end

# PORT: object.c considerPreserveObject
@pce function considerPreserveObject(obj::PceAny)::status
    if isObject(obj) && !isFreedObj(obj)
        if instance(obj).references < ONE_CODE_REF
            errorPce(obj, NAME_negativeCodeReferenceCount)
        end
        delCodeReference(obj)
        freeableObj(obj)
    end

    return SUCCEED
end

# PORT: object.c answerObjectv
@pce function answerObjectv(class::PceAny, argc::Int, argv::AbstractVector{PceAny})::PceAny
    rval = newObjectv(class, argc, argv)

    if rval !== nothing
        pushAnswerObject(rval)
    end

    return rval
end

# PORT: object.c newObject
Base.@inline Base.@constprop :none Base.@nospecializeinfer function newObject(
    @nospecialize(class), @nospecialize(args...)
)::PceAny
    argv = eav_args(args)
    argc = length(argv)
    @pceassert argc <= VA_PCE_MAX_ARGS

    return newObjectv(class, argc, argv)
end

# PORT: object.c tempObject
Base.@constprop :none Base.@nospecializeinfer function tempObject(
    @nospecialize(class), @nospecialize(args...)
)::PceAny
    argv = eav_args(args)
    argc = length(argv)
    @pceassert argc <= VA_PCE_MAX_ARGS

    rval = newObjectv(class, argc, argv)
    makeTempObject(rval)

    return rval
end

# PORT: object.c globalObject
Base.@constprop :none Base.@nospecializeinfer function globalObject(
    @nospecialize(assoc), @nospecialize(class), @nospecialize(args...)
)::PceAny
    argv = eav_args(args)
    argc = length(argv)
    @pceassert argc <= VA_PCE_MAX_ARGS

    return globalObjectv(assoc, class, argc, argv)
end

# PORT: object.c answerObject
Base.@constprop :none Base.@nospecializeinfer function answerObject(
    @nospecialize(class), @nospecialize(args...)
)::PceAny
    argv = eav_args(args)
    argc = length(argv)
    @pceassert argc <= VA_PCE_MAX_ARGS

    rval = newObjectv(class, argc, argv)
    if rval !== nothing
        pushAnswerObject(rval)
    end

    return rval
end


# ── freeing objects ─────────────────────────────────────────────────────────────────────────────────────

# PORT: object.c unlinkHypersObject
@pce function unlinkHypersObject(obj::PceAny)::Nothing
    if onFlag(obj, F_HYPER)
        ch = getAllHypersObject(obj, ON)
        local h::Hyper

        clearFlag(obj, F_HYPER)
        @for_chain ch h begin
            if !onFlag(h, F_FREED | F_FREEING)
                if h.from == obj
                    sendv(h, NAME_unlinkFrom, 0, PceAny[])
                else
                    sendv(h, NAME_unlinkTo, 0, PceAny[])
                end
                if !isFreedObj(h)                      # ensure it has gone!
                    freeObject(h)
                end
            end
        end
        deleteHashTable(GD.ObjectHyperTable, obj)
    end
end

# PORT: object.c unlinkObject
"""
Disconnect the object from its environment. The first loop resets all instance variables to NIL that do not contain integers or
reusable objects.
"""
@pce function unlinkObject(obj::PceAny)::Nothing
    inst = instance(obj)
    class = classOfObject(obj)
    var = class.instance_variables.elements

    for i in 1:valInt(class.slots)
        if Variable((var::Vector{PceAny})[i]).type.kind != NAME_alien
            old = inst.slots[i]
            if isObject(old) && !isProtectedObj(old)
                inst.slots[i] = NIL
                delRefObject(inst, old)
            end
        end
    end

    if onFlag(obj, F_ATTRIBUTE | F_CONSTRAINT | F_SENDMETHOD | F_GETMETHOD | F_RECOGNISER)
        if onFlag(obj, F_CONSTRAINT)
            ch = getAllConstraintsObject(obj, ON)

            clearFlag(obj, F_CONSTRAINT)
            @for_chain ch c begin
                freeObject(c)
            end
            deleteHashTable(GD.ObjectConstraintTable, obj)
        end
        if onFlag(obj, F_ATTRIBUTE)
            clearFlag(obj, F_ATTRIBUTE)
            deleteHashTable(GD.ObjectAttributeTable, obj)
        end
        if onFlag(obj, F_SENDMETHOD)
            clearFlag(obj, F_SENDMETHOD)
            deleteHashTable(GD.ObjectSendMethodTable, obj)
        end
        if onFlag(obj, F_GETMETHOD)
            clearFlag(obj, F_GETMETHOD)
            deleteHashTable(GD.ObjectGetMethodTable, obj)
        end
        if onFlag(obj, F_RECOGNISER)
            clearFlag(obj, F_RECOGNISER)
            deleteHashTable(GD.ObjectRecogniserTable, obj)
        end
    end
end

# PORT: object.c freeObject
@pce function freeObject(obj::PceAny)::status
    inst = obj

    if nonObject(inst) || onFlag(inst, F_FREED | F_FREEING)
        return SUCCEED
    end
    if isProtectedObj(inst)                            # cannot be freed
        return FAIL
    end

    class = classOfObject(inst)
    freedClass(class, inst)

    unlockObj(inst)                                    # release possible lock
    deleteAnswerObject(inst)                           # delete from AnswerStack
    setFreeingObj(inst)                                # mark

    if !qadSendv(inst, NAME_unlink, 0, PceAny[])
        errorPce(inst, NAME_unlinkFailed)
    end

    if onFlag(obj, F_ASSOC)
        deleteAssoc(inst)                              # delete name association
    end
    unlinkHypersObject(inst)
    unlinkObject(inst)

    setFreedObj(inst)                                  # freeing finished
    if noRefsObj(inst)
        unallocObject(inst)
    else
        GD.deferredUnalloced += 1
        @DEBUG NAME_free Cprintf(
            "%s has %ld.%ld refs.  Deferring unalloc\n",
            pp(inst),
            refsObject(inst),
            codeRefsObject(inst)
        )
    end

    return SUCCEED
end

# PORT: object.c unlinkingObject
@pce function unlinkingObject(obj::PceAny)::status
    return isFreeingObj(obj)
end

# PORT: object.c createdObject
@pce function createdObject(obj::PceAny, how::Name)::status
    o = instance(obj)
    if isdefined(o, :class)                            # C: the class is not NULL
        createdClass(classOfObject(o), obj, how)
    end

    return SUCCEED
end

# ── functions that only succeed or fail ─────────────────────────────────────────────────────────────────

# PORT: object.c succeedObject
succeedObject(obj, args...)::status = SUCCEED

# PORT: object.c failObject
failObject(obj, args...)::status = FAIL

# PORT: object.c getFailObject
@pce function getFailObject(obj::PceAny)::PceAny
    return nothing
end

# PORT: object.c virtualObject
"The function takes the object only (object.c:713), its rows pass their arguments too; C ignores these."
virtualObject(obj, args...)::status = FAIL

# PORT: object.c virtualObject1
@pce function virtualObject1(obj::PceAny, a1::PceAny)::status
    return FAIL
end

# PORT: object.c virtualObject2
@pce function virtualObject2(obj::PceAny, a1::PceAny, a2::PceAny)::status
    return FAIL
end

# PORT: object.c getVirtualObject
@pce function getVirtualObject(obj::PceAny)::PceAny
    return nothing
end

# PORT: object.c getVirtualObject2
@pce function getVirtualObject2(obj::PceAny, a1::PceAny, a2::PceAny)::PceAny
    return nothing
end

# ── references, locks, flags ────────────────────────────────────────────────────────────────────────────

# PORT: object.c getReferencesObject
@pce function getReferencesObject(obj::PceAny)::PceInt
    return toInt(refsObject(obj))
end

# PORT: object.c getCodeReferencesObject
@pce function getCodeReferencesObject(obj::PceAny)::PceInt
    return toInt(codeRefsObject(obj))
end

# PORT: object.c getFlagsObject
@pce function getFlagsObject(obj::PceAny)::Name
    DoFlag(f, c) = onFlag(obj, f) ? c : '-'

    return CtoName(
        string(DoFlag(F_PROTECTED, 'P'), DoFlag(F_LOCKED, 'L'), DoFlag(F_ANSWER, 'A'))
    )
end

# PORT: object.c protectObject
@pce function protectObject(obj::PceAny)::status
    deleteAnswerObject(obj)
    setProtectedObj(obj)

    return SUCCEED
end

# PORT: object.c getProtectObject
@pce function getProtectObject(obj::PceAny)::BoolObj
    return isProtectedObj(obj) ? ON : OFF
end

# PORT: object.c doneObject
@pce function doneObject(obj::PceAny)::status
    deleteAnswerObject(obj)                            # status is clear now
    freeableObj(obj)

    return SUCCEED
end

# PORT: object.c lockObject
@pce function lockObject(obj::PceAny, val::BoolObj)::status
    if val == ON
        deleteAnswerObject(obj)                        # status is clear now
        lockObj(obj)
    else
        unlockObj(obj)
        freeableObj(obj)
    end

    return SUCCEED
end

# PORT: object.c getUnlockObject
@pce function getUnlockObject(obj::PceAny)::PceAny
    unlockObj(obj)
    pushAnswerObject(obj)

    return obj
end

# PORT: object.c getLockObject
@pce function getLockObject(obj::PceAny)::BoolObj
    return lockedObj(obj) ? ON : OFF
end

# PORT: object.c inspectObject
@pce function inspectObject(obj::PceAny, val::BoolObj)::status
    if val == ON
        setFlag(obj, F_INSPECT)
    else
        clearFlag(obj, F_INSPECT)
    end

    return SUCCEED
end

# PORT: object.c getInspectObject
@pce function getInspectObject(obj::PceAny)::BoolObj
    return onFlag(obj, F_INSPECT) ? ON : OFF
end

# PORT: object.c getClassNameObject
@pce function getClassNameObject(obj::PceAny)::Name
    return classOfObject(obj).name
end

# PORT: object.c getClassObject
@pce function getClassObject(obj::PceAny)::Class
    return classOfObject(obj)
end

# PORT: object.c getSelfObject
@pce function getSelfObject(obj::PceAny)::PceAny
    return obj
end

# PORT: object.c setSlotInstance
@pce function setSlotInstance(obj::PceAny, var::Variable, value::PceAny)::status
    assignField(instance(obj), valInt(var.offset), value)

    return SUCCEED
end

# PORT: object.c sameClassObject
@pce function sameClassObject(obj1::PceAny, obj2::PceAny)::status
    return classOfObject(obj1) == classOfObject(obj2)
end

# PORT: object.c nameReferenceObject
@pce function nameReferenceObject(obj::PceAny, name::Name)::status
    old = getObjectAssoc(name)
    if old == obj
        return SUCCEED
    end

    if old !== nothing
        exceptionPce(GD.PCE, NAME_redeclaredReference, name)
    end
    if getObjectAssoc(name) !== nothing
        errorPce(obj, NAME_redeclaredReference, name)
    end

    deleteAssoc(obj)
    if notNil(name)
        newAssoc(name, obj)
    end

    return SUCCEED
end

# PORT: object.c getObjectReferenceObject
"The name of the object, or its address as an integer."
@pce function getObjectReferenceObject(obj::PceAny)::PceAny
    name = getNameAssoc(obj)
    if name !== nothing
        return name
    end

    return PointerToInt(obj)
end

# ── constraints, object-level methods, hypers ───────────────────────────────────────────────────────────

# PORT: object.c constraintObject
@pce function constraintObject(obj::PceAny, c::Constraint)::status
    ch = getAllConstraintsObject(obj, ON)

    return addChain(ch, c)
end

# PORT: object.c deleteConstraintObject
@pce function deleteConstraintObject(obj::PceAny, c::Constraint)::status
    ch = getAllConstraintsObject(obj, OFF)
    @TRY ch !== nothing

    return deleteChain(ch, c)
end

# PORT: object.c sendMethodObject
@pce function sendMethodObject(obj::PceAny, m::SendMethod)::status
    ch = getAllSendMethodsObject(obj, ON)

    return prependChain(ch, m)
end

# PORT: object.c getMethodObject
@pce function getMethodObject(obj::PceAny, m::GetMethod)::status
    ch = getAllGetMethodsObject(obj, ON)

    return prependChain(ch, m)
end

# PORT: object.c attachHyperObject
@pce function attachHyperObject(obj::PceAny, h::Hyper, to::PceAny)::status
    ch = getAllHypersObject(obj, ON)

    return addChain(ch, h)
end

# PORT: object.c deleteHyperObject
@pce function deleteHyperObject(obj::PceAny, h::Hyper)::status
    ch = getAllHypersObject(obj, OFF)
    @TRY ch !== nothing

    if deleteChain(ch, h)
        if emptyChain(ch)
            deleteHashTable(GD.ObjectHyperTable, obj)
            clearFlag(obj, F_HYPER)
        end
        return SUCCEED
    end

    return FAIL
end

# ── object-level attributes ─────────────────────────────────────────────────────────────────────────────

# PORT: object.c attributeObject
@pce function attributeObject(obj::PceAny, name::PceAny, value::PceAny)::status
    ch = getAllAttributesObject(obj, ON)

    if instanceOfObject(name, GD.ClassAttribute)
        att = Attribute(name)

        @for_cell cell ch begin
            a = Attribute(cell.value)

            if a.name === att.name
                @assign a value att.value
                return SUCCEED
            end
        end

        if getInstanceVariableClass(classOfObject(obj), att.name) !== nothing
            return errorPce(obj, NAME_classHasVariable, att.name)
        end

        return appendChain(ch, att)
    else                                               # if instanceOfObject(att, ClassName)
        @for_cell cell ch begin
            a = Attribute(cell.value)

            if a.name === name
                @assign a value value
                return SUCCEED
            end
        end

        if getInstanceVariableClass(classOfObject(obj), name) !== nothing
            return errorPce(obj, NAME_classHasVariable, name)
        end

        return appendChain(ch, newObject(GD.ClassAttribute, name, value))
    end
end

# PORT: object.c deleteAttributeObject
@pce function deleteAttributeObject(obj::PceAny, att::PceAny)::status
    rval = FAIL

    ch = getAllAttributesObject(obj, OFF)
    @TRY ch !== nothing
    if instanceOfObject(att, GD.ClassAttribute)
        rval = deleteChain(ch, att)
    else
        @for_cell cell ch begin
            a = Attribute(cell.value)

            if a.name === att
                rval = deleteChain(ch, a)
                break
            end
        end
    end

    if rval && emptyChain(ch)
        deleteHashTable(GD.ObjectAttributeTable, obj)
        clearFlag(obj, F_ATTRIBUTE)
    end

    return rval
end

# PORT: object.c getAttributeObject
@pce function getAttributeObject(obj::PceAny, name::PceAny)::PceAny
    ch = getAllAttributesObject(obj, OFF)
    ch === nothing && return nothing
    @for_cell cell ch begin
        a = Attribute(cell.value)

        if a.name === name
            return a.value
        end
    end

    return nothing
end

# PORT: object.c updateConstraintsObject
@pce function updateConstraintsObject(obj::PceAny)::status
    if onFlag(obj, F_CONSTRAINT) && !isFreedObj(obj)
        constraints = getAllConstraintsObject(obj, ON)

        @DEBUG NAME_constraint Cprintf("Called %s->update_constraints\n", pp(obj))

        @for_cell cell constraints begin
            lockConstraint(cell.value, obj)
        end
        @for_cell cell constraints begin
            executeConstraint(cell.value, obj)
        end
        @for_cell cell constraints begin
            unlockConstraint(cell.value, obj)
        end
    end

    return SUCCEED
end

# ── looking up methods ──────────────────────────────────────────────────────────────────────────────────

# PORT: object.c getSendMethodObject
@pce function getSendMethodObject(obj::PceAny, selector::Name)::Union{Nothing, PceTuple}
    rec = Ref{PceAny}(nothing)

    m = resolveSendMethodObject(obj, nothing, selector, rec)
    m === nothing && return nothing

    return answerObject(GD.ClassTuple, rec[], m)
end

# PORT: object.c getGetMethodObject
@pce function getGetMethodObject(obj::PceAny, selector::Name)::Union{Nothing, PceTuple}
    rec = Ref{PceAny}(nothing)

    m = resolveGetMethodObject(obj, nothing, selector, rec)
    m === nothing && return nothing

    return answerObject(GD.ClassTuple, rec[], m)
end

# PORT: object.c hasSendMethodObject
@pce function hasSendMethodObject(obj::PceAny, selector::Name)::status
    rec = Ref{PceAny}(nothing)

    @TRY resolveSendMethodObject(obj, nothing, selector, rec) !== nothing
    return SUCCEED
end

# PORT: object.c hasGetMethodObject
@pce function hasGetMethodObject(obj::PceAny, selector::Name)::status
    rec = Ref{PceAny}(nothing)

    @TRY resolveGetMethodObject(obj, nothing, selector, rec) !== nothing
    return SUCCEED
end

# PORT: object.c isSendInitialise
@pce function isSendInitialise(g::PceGoal, obj::PceAny)::Bool
    if g.receiver === obj && instanceOfObject(g.implementation, GD.ClassSendMethod)
        sm = SendMethod(g.implementation)

        if sm.name == NAME_initialise
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: object.c getCreateContextObject
@pce function getCreateContextObject(obj::PceAny, cond::Code)::PceAny
    if onFlag(obj, F_CREATING)
        g = TheThreadData().current_goal

        while g !== nothing
            if isSendInitialise(g, obj)                # skip send_super()
                g = g.parent
                while g !== nothing && isSendInitialise(g, obj)
                    g = g.parent
                end
                if g !== nothing && isNil(g.implementation)            # goal created by new/2
                    g = g.parent
                end
                if notDefault(cond)
                    while g !== nothing &&
                          !forwardReceiverCode(cond, obj, g.receiver, g.implementation)
                        g = g.parent
                    end
                end
                if g !== nothing && instanceOfObject(g.implementation, GD.ClassMethod)
                    return g.receiver
                end
                return nothing
            end
            g = g.parent
        end
    end

    return nothing
end

# PORT: object.c mergeMethod
@pce function mergeMethod(rval::Chain, m::PceAny, done::HashTable, cond::Code)::Nothing
    b = Behaviour(m)

    if getMemberHashTable(done, b.name) === nothing
        appendHashTable(done, b.name, b)
        if isDefault(cond) || forwardCodev(cond, 1, PceAny[m])
            appendChain(rval, m)
        end
    end
end

# PORT: object.c mergeMethods
@pce function mergeMethods(rval::Chain, mts::Chain, done::HashTable, cond::Code)::Nothing
    @for_cell cell mts begin
        mergeMethod(rval, cell.value, done, cond)
    end
end

# PORT: object.c mergeSendMethodsObject
@pce function mergeSendMethodsObject(
    obj::PceAny, ch::Chain, done::HashTable, cond::Code
)::Nothing
    methods = getAllSendMethodsObject(obj, OFF)
    if methods !== nothing
        mergeMethods(ch, methods, done, cond)
    end
    methods = getAllAttributesObject(obj, OFF)
    if methods !== nothing
        mergeMethods(ch, methods, done, cond)
    end

    class = classOfObject(obj)
    while notNil(class)
        mergeMethods(ch, getSendMethodsClass(class), done, cond)
        @for_vector class.instance_variables var begin
            if sendAccessVariable(var)
                mergeMethod(ch, var, done, cond)
            end
        end
        class = class.super_class
    end

    @for_cell cell classOfObject(obj).delegate begin
        val = getGetVariable(cell.value, obj)
        if val !== nothing
            mergeSendMethodsObject(val, ch, done, cond)
        end
    end
end

# PORT: object.c getFindAllSendMethodsObject
@pce function getFindAllSendMethodsObject(obj::PceAny, cond::Code)::Chain
    ch = answerObject(GD.ClassChain)

    if S_object.done === nothing
        S_object.done = createHashTable(toInt(32), NAME_none)
    end

    mergeSendMethodsObject(obj, ch, S_object.done, cond)
    clearHashTable(S_object.done)

    return ch
end

# ── the tables of object-level extensions ───────────────────────────────────────────────────────────────

# PORT: object.c getAllConstraintsObject
@pce function getAllConstraintsObject(obj::PceAny, create::BoolObj)::Union{Nothing, Chain}
    if onFlag(obj, F_CONSTRAINT)
        return getMemberHashTable(GD.ObjectConstraintTable, obj)
    end

    if create == ON
        ch = newObject(GD.ClassChain)

        setFlag(obj, F_CONSTRAINT)
        appendHashTable(GD.ObjectConstraintTable, obj, ch)
        return ch
    end

    return nothing
end

# PORT: object.c getAllHypersObject
@pce function getAllHypersObject(obj::PceAny, create::BoolObj)::Union{Nothing, Chain}
    if onFlag(obj, F_HYPER)
        return getMemberHashTable(GD.ObjectHyperTable, obj)
    end

    if create == ON
        ch = newObject(GD.ClassChain)

        setFlag(obj, F_HYPER)
        appendHashTable(GD.ObjectHyperTable, obj, ch)
        return ch
    end

    return nothing
end

# PORT: object.c getAllAttributesObject
@pce function getAllAttributesObject(obj::PceAny, create::BoolObj)::Union{Nothing, Chain}
    if onFlag(obj, F_ATTRIBUTE)
        return getMemberHashTable(GD.ObjectAttributeTable, obj)
    end

    if create == ON
        ch = newObject(GD.ClassChain)

        setFlag(obj, F_ATTRIBUTE)
        appendHashTable(GD.ObjectAttributeTable, obj, ch)
        return ch
    end

    return nothing
end

# PORT: object.c getAllSendMethodsObject
@pce function getAllSendMethodsObject(obj::PceAny, create::BoolObj)::Union{Nothing, Chain}
    if onFlag(obj, F_SENDMETHOD)
        return getMemberHashTable(GD.ObjectSendMethodTable, obj)
    end

    if create == ON
        ch = newObject(GD.ClassChain)

        setFlag(obj, F_SENDMETHOD)
        appendHashTable(GD.ObjectSendMethodTable, obj, ch)
        return ch
    end

    return nothing
end

# PORT: object.c getAllGetMethodsObject
@pce function getAllGetMethodsObject(obj::PceAny, create::BoolObj)::Union{Nothing, Chain}
    if onFlag(obj, F_GETMETHOD)
        return getMemberHashTable(GD.ObjectGetMethodTable, obj)
    end

    if create == ON
        ch = newObject(GD.ClassChain)

        setFlag(obj, F_GETMETHOD)
        appendHashTable(GD.ObjectGetMethodTable, obj, ch)
        return ch
    end

    return nothing
end

# ── cloning ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: object.c addCloneField
@pce function addCloneField(obj::PceAny, flags::UInt, field::Int, old::PceAny)::Nothing
    S_object.CloneFields = clone_field(obj, field, old, flags, S_object.CloneFields)
end

# PORT: object.c destroyCloneFields
@pce function destroyCloneFields()::Nothing
    while S_object.CloneFields !== nothing
        kf = S_object.CloneFields

        S_object.CloneFields = kf.next
    end
end

# PORT: object.c getCloneObject
@pce function getCloneObject(obj::PceAny)::PceAny
    if S_object.CloneTable === nothing
        S_object.CloneTable = createHashTable(toInt(32), NAME_none)
    end
    table = S_object.CloneTable::HashTable

    clearHashTable(table)
    S_object.CloneFields = nothing
    clone = getClone2Object(obj)

    kf = S_object.CloneFields
    while kf !== nothing
        if kf.flags & D_CLONE_REFCHAIN != 0
            clch = newObject(GD.ClassChain)

            assignField(kf.instance, kf.field, clch)
            @for_cell cell Chain(kf.old_value) begin
                kl = getMemberHashTable(table, cell.value)
                if kl !== nothing
                    appendChain(clch, kl)
                end
            end
        else
            kl = getMemberHashTable(table, kf.old_value)
            if kl !== nothing
                assignField(kf.instance, kf.field, kl)
            end
        end
        kf = kf.next
    end

    clearHashTable(table)
    destroyCloneFields()
    pushAnswerObject(clone)

    return clone
end

# PORT: object.c clonePceSlots
@pce function clonePceSlots(org::PceAny, Clone::PceAny)::status
    clone = instance(Clone)
    me = instance(org)
    class = classOfObject(org)

    @for_vector class.instance_variables v begin
        var = Variable(v)
        i = valInt(var.offset)

        if onDFlag(var, D_CLONE_RECURSIVE)
            assignField(clone, i, getClone2Object(fieldvalue(me, i)))
        elseif onDFlag(var, D_CLONE_REFERENCE)
            assignField(clone, i, fieldvalue(me, i))
            addCloneField(clone, D_CLONE_REFERENCE, i, fieldvalue(me, i))
        elseif onDFlag(var, D_CLONE_VALUE)
            assignField(clone, i, fieldvalue(me, i))
        elseif onDFlag(var, D_CLONE_ALIEN)
            clone.slots[i + 1] = copyword(me.slots[i + 1])
        elseif onDFlag(var, D_CLONE_NIL)
            assignField(clone, i, NIL)
            addCloneField(clone, D_CLONE_NIL, i, fieldvalue(me, i))
        elseif onDFlag(var, D_CLONE_REFCHAIN)
            addCloneField(clone, D_CLONE_REFCHAIN, i, fieldvalue(me, i))
        end
    end

    return SUCCEED
end

# PORT: object.c cloneExtenstions
@pce function cloneExtenstions(me::PceAny, clone::PceAny)::Nothing
    ch = getAllConstraintsObject(me, OFF)
    if ch !== nothing
        ch2 = getClone2Object(ch)
        setFlag(clone, F_CONSTRAINT)
        appendHashTable(GD.ObjectConstraintTable, clone, ch2)
    end
    ch = getAllHypersObject(me, OFF)
    if ch !== nothing
        ch2 = getClone2Object(ch)
        setFlag(clone, F_HYPER)
        appendHashTable(GD.ObjectHyperTable, clone, ch2)
    end
    ch = getAllAttributesObject(me, OFF)
    if ch !== nothing
        ch2 = getClone2Object(ch)
        setFlag(clone, F_ATTRIBUTE)
        appendHashTable(GD.ObjectAttributeTable, clone, ch2)
    end
    ch = getAllSendMethodsObject(me, OFF)
    if ch !== nothing
        ch2 = getClone2Object(ch)
        setFlag(clone, F_SENDMETHOD)
        appendHashTable(GD.ObjectSendMethodTable, clone, ch2)
    end
    ch = getAllGetMethodsObject(me, OFF)
    if ch !== nothing
        ch2 = getClone2Object(ch)
        setFlag(clone, F_GETMETHOD)
        appendHashTable(GD.ObjectGetMethodTable, clone, ch2)
    end
    ch = getAllRecognisersGraphical(me, OFF)
    if ch !== nothing
        ch2 = getClone2Object(ch)
        setFlag(clone, F_RECOGNISER)
        appendHashTable(GD.ObjectRecogniserTable, clone, ch2)
    end
end

# PORT: object.c getClone2Object
@pce function getClone2Object(obj::PceAny)::PceAny
    if nonObject(obj)
        return obj
    end

    clone = getMemberHashTable(S_object.CloneTable, obj)
    if clone !== nothing
        @DEBUG NAME_clone Cprintf("%s already cloned into %s\n", pp(obj), pp(clone))
        return clone
    end

    me = instance(obj)
    class = classOfObject(me)

    if class.cloneStyle == NAME_none
        return me
    end
    if class.cloneStyle == NAME_nil
        return NIL
    end

    clone = allocObject(class, false)
    if offFlag(obj, F_OBTAIN_CLASSVARS)
        clearFlag(clone, F_OBTAIN_CLASSVARS)
    end

    @DEBUG NAME_clone Cprintf("%s cloned into %s\n", pp(me), pp(clone))
    appendHashTable(S_object.CloneTable, me, clone)
    cloneExtenstions(me, clone)

    if class.cloneFunction !== nothing
        callSend(class.cloneFunction::SendFunc, me, clone)
    else
        clonePceSlots(me, clone)
    end

    createdClass(class, clone, NAME_clone)

    return clone
end

# ── the term description, slots ─────────────────────────────────────────────────────────────────────────

# PORT: object.c getArityObject
@pce function getArityObject(obj::PceAny)::PceInt
    class = classOfObject(obj)

    if isNil(class.term_names)
        return nothing
    end

    return class.term_names.size
end

# PORT: object.c getFunctorObject
@pce function getFunctorObject(obj::PceAny)::Name
    return classOfObject(obj).name
end

# PORT: object.c getArgObject
@pce function getArgObject(obj::PceAny, arg::PceInt)::PceAny
    class = classOfObject(obj)

    if isNil(class.term_names)
        return nothing
    end

    selector = getElementVector(class.term_names, arg)
    if isName(selector)
        return getPCE(obj, selector)
    end

    return nothing
end

"The bits of an alien slot as C's `intptr_t`: a number or its double, the address of what a pointer names, the header of a string."
function alienbits(@nospecialize(w::SlotWord))::Int
    w isa PceAny && return wordbits(w) % Int
    w isa Alien{Int} && return w.v
    w isa Alien{UInt} && return w.v % Int
    w isa Alien{Bool} && return Int(w.v)
    w isa Alien{Float64} && return reinterpret(Int, w.v)
    w isa PceString && return w.s_size | Int(w.s_iswide) << STR_SIZE_BITS |
           Int(w.s_readonly) << (STR_SIZE_BITS + 1)
    w isa Alien && fieldtype(typeof(w), :v) <: Number &&
        throw(ArgumentError("alienbits: a number of type $(typeof(w.v))"))
    return pointer_record(w::AlienWord).address % Int
end

# PORT: object.c getSlotObject
"C compares the name of the variable, not that of its type, with \"alien:Any\"."
@pce function getSlotObject(obj::PceAny, which::PceAny)::PceAny
    class = classOfObject(obj)
    inst = instance(obj)

    var = getInstanceVariableClass(class, which)
    if var !== nothing
        if var.type.kind == NAME_alien && var.name != CtoName("alien:Any")
            return toInt(alienbits(inst.slots[valInt(var.offset) + 1]))
        else
            return getGetVariable(var, obj)
        end
    end

    return nothing
end

# PORT: object.c slotObject
@pce function slotObject(obj::PceAny, which::PceAny, value::PceAny)::status
    var = getInstanceVariableClass(classOfObject(obj), which)
    if var !== nothing
        return sendVariable(var, obj, value)
    end

    return errorPce(obj, NAME_noVariable, which)
end

# ── tests ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: object.c isOnObject
@pce function isOnObject(obj::PceAny, selector::Name)::status
    if getPCE(obj, selector) == ON
        return SUCCEED
    end

    return FAIL
end

# PORT: object.c isOffObject
@pce function isOffObject(obj::PceAny, selector::Name)::status
    if getPCE(obj, selector) == OFF
        return SUCCEED
    end

    return FAIL
end

# PORT: object.c hasValueObject
@pce function hasValueObject(obj::PceAny, selector::Name, value::PceAny)::status
    if getPCE(obj, selector) == value
        return SUCCEED
    end

    return FAIL
end

# PORT: object.c notHasValueObject
@pce function notHasValueObject(obj::PceAny, selector::Name, value::PceAny)::status
    if getPCE(obj, selector) != value
        return SUCCEED
    end

    return FAIL
end

# PORT: object.c equalObject
@pce function equalObject(o1::PceAny, o2::PceAny)::status
    return o1 == o2
end

# PORT: object.c sameReferenceObject
@pce function sameReferenceObject(o1::PceAny, o2::PceAny)::status
    return o1 == o2
end

# ── sending to the sub class, the super class, the class itself ─────────────────────────────────────────

# PORT: object.c sendSubObject
@pce function sendSubObject(
    obj::PceAny, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    orec = getValueVar(GD.RECEIVER)

    if obj == orec
        return sendv(obj, selector, argc, argv)
    else
        return errorPce(obj, NAME_mustBeToReceiver, orec)
    end
end

# PORT: object.c getGetSubObject
@pce function getGetSubObject(
    obj::PceAny, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    orec = getValueVar(GD.RECEIVER)

    if obj == orec
        return getv(obj, selector, argc, argv)
    end

    errorPce(obj, NAME_mustBeToReceiver, orec)
    return nothing
end

# PORT: object.c sendSuperObject
@pce function sendSuperObject(
    obj::PceAny, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    orec = getValueVar(GD.RECEIVER)

    if obj == orec
        current = Class(getValueVar(GD.RECEIVER_CLASS))
        super = current.super_class

        if notNil(super)
            rval::status = FAIL

            @withLocalVars begin
                assignVar(GD.RECEIVER_CLASS, super, NAME_local)
                rval = vm_send(obj, selector, super, argc, argv)
            end
            return rval
        end

        return FAIL
    end

    errorPce(obj, NAME_mustBeToReceiver, orec)
    return FAIL
end

# PORT: object.c getGetSuperObject
@pce function getGetSuperObject(
    obj::PceAny, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    orec = getValueVar(GD.RECEIVER)

    if obj == orec
        current = Class(getValueVar(GD.RECEIVER_CLASS))
        super = current.super_class

        if notNil(super)
            rval::PceAny = nothing

            @withLocalVars begin
                assignVar(GD.RECEIVER_CLASS, super, NAME_local)
                rval = vm_get(obj, selector, super, argc, argv)
            end
            return rval
        end

        return nothing
    end

    errorPce(obj, NAME_mustBeToReceiver, orec)
    return nothing
end

# PORT: object.c sendClassObject
@pce function sendClassObject(
    obj::PceAny, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    orec = getValueVar(GD.RECEIVER)

    if obj == orec
        oclass = classOfObject(obj)
        rval::status = FAIL

        @withLocalVars begin
            assignVar(GD.RECEIVER_CLASS, oclass, NAME_local)
            rval = vm_send(obj, selector, oclass, argc, argv)
        end
        return rval
    end

    return errorPce(obj, NAME_mustBeToReceiver, orec)
end

# PORT: object.c getGetClassObject
@pce function getGetClassObject(
    obj::PceAny, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    orec = getValueVar(GD.RECEIVER)

    if obj == orec
        oclass = classOfObject(obj)
        rval::PceAny = nothing

        @withLocalVars begin
            assignVar(GD.RECEIVER_CLASS, oclass, NAME_local)
            rval = vm_get(obj, selector, oclass, argc, argv)
        end
        return rval
    end

    errorPce(obj, NAME_mustBeToReceiver, orec)
    return nothing
end

# ── arguments from a vector ─────────────────────────────────────────────────────────────────────────────

"""
C's `ArgVector(av, argn)` of the functions below and of forwardVectorCodev (msg/code.jl) with its two loops: the
first `args` of `argv`, then the elements of `v` from `shift` on. `argn` is less than `args` when `shift` is above the size of the vector.
"""
function joinArgs(
    args::Int, argv::AbstractVector{PceAny}, v::PceVector, shift::Int, argn::Int
)::Vector{PceAny}
    av = Vector{PceAny}(nothing, max(argn, args))
    i = 0

    while i < args
        av[i + 1] = argv[i + 1]
        i += 1
    end
    for n in shift:(valInt(v.size) - 1)
        av[i + 1] = elementsOf(v)[n + 1]
        i += 1
    end

    return av
end

# PORT: object.c sendVectorObject
# DIVERGES: joinArgs checks the positions of the vector: a negative shift is a BoundsError, here and in the functions below.
@pce function sendVectorObject(obj::PceAny, argc::Int, argv::AbstractVector{PceAny})::status
    if argc == 0
        @goto usage
    end

    if argc >= 2 && isInteger(argv[argc])
        a = argv[argc - 1]
        shift = valInt(argv[argc])
        args = argc - 2
    else
        a = argv[argc]
        shift = 0
        args = argc - 1
    end

    v = checkType(a, GD.TypeVector, NIL)
    if v === nothing
        if a == GD.name_nil
            if args >= 1
                sel = checkType(argv[1], GD.TypeName, NIL)
                if sel !== nothing
                    return sendv(obj, sel, args - 1, @view argv[2:end])
                end
            end

            return FAIL
        end
        @goto usage
    else
        argn = args + valInt(PceVector(v).size) - shift
        av = joinArgs(args, argv, PceVector(v), shift, argn)

        if argn >= 1
            sel = checkType(av[1], GD.TypeName, NIL)
            if sel !== nothing
                return sendv(obj, sel, argn - 1, @view av[2:end])
            end

            @goto usage
        end

        return FAIL
    end

    @label usage
    return errorPce(obj, NAME_badVectorUsage)
end

# PORT: object.c getVectorObject
@pce function getVectorObject(obj::PceAny, argc::Int, argv::AbstractVector{PceAny})::PceAny
    if argc == 0
        @goto usage
    end

    if argc >= 2 && isInteger(argv[argc])
        a = argv[argc - 1]
        shift = valInt(argv[argc])
        args = argc - 2
    else
        a = argv[argc]
        shift = 0
        args = argc - 1
    end

    v = checkType(a, GD.TypeVector, NIL)
    if v === nothing
        if a == GD.name_nil
            if args >= 1
                return getv(obj, Name(argv[1]), args - 1, @view argv[2:end])
            end

            return nothing
        end
        @goto usage
    else
        argn = args + valInt(PceVector(v).size) - shift
        av = joinArgs(args, argv, PceVector(v), shift, argn)

        if argn >= 1
            return getv(obj, Name(av[1]), argn - 1, @view av[2:end])
        end

        return nothing
    end

    @label usage
    errorPce(obj, NAME_badVectorUsage)
    return nothing
end

# PORT: object.c sendSuperVectorObject
@pce function sendSuperVectorObject(
    obj::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::status
    if argc == 0
        @goto usage
    end

    if argc >= 2 && isInteger(argv[argc])
        v = argv[argc - 1]
        shift = valInt(argv[argc])
        args = argc - 2
    else
        v = argv[argc]
        shift = 0
        args = argc - 1
    end

    if !instanceOfObject(v, GD.ClassVector)
        @goto usage
    else
        argn = args + valInt(PceVector(v).size) - shift
        av = joinArgs(args, argv, PceVector(v), shift, argn)

        if argn >= 1
            return sendSuperObject(obj, Name(av[1]), argn - 1, @view av[2:end])
        end

        return FAIL
    end

    @label usage
    return errorPce(obj, NAME_badVectorUsage)
end

# ── hypers ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: object.c sendHyperObject
@pce function sendHyperObject(
    obj::PceAny, hname::Name, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    rval = FAIL

    ch = getAllHypersObject(obj, OFF)
    if ch !== nothing
        local h::Hyper

        @for_chain ch h begin
            if h.from == obj
                if (hname == h.forward_name || isDefault(hname)) &&
                    sendv(h.to, selector, argc, argv)
                    rval = SUCCEED
                end
            else
                if (hname == h.backward_name || isDefault(hname)) &&
                    sendv(h.from, selector, argc, argv)
                    rval = SUCCEED
                end
            end
        end
    end

    return rval
end

# PORT: object.c getHyperObject
@pce function getHyperObject(
    obj::PceAny, hname::Name, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    ch = getAllHypersObject(obj, OFF)
    if ch !== nothing
        local h::Hyper

        @for_chain ch h begin
            if h.from == obj
                if hname == h.forward_name || isDefault(hname)
                    rval = getv(h.to, selector, argc, argv)
                    if rval !== nothing
                        return rval
                    end
                end
            else
                if hname == h.backward_name || isDefault(hname)
                    rval = getv(h.from, selector, argc, argv)
                    if rval !== nothing
                        return rval
                    end
                end
            end
        end
    end

    return nothing
end

# PORT: object.c getFindHyperObject
@pce function getFindHyperObject(obj::PceAny, hname::Name, cond::Code)::PceAny
    ch = getAllHypersObject(obj, OFF)
    if ch !== nothing
        @for_cell cell ch begin
            h = Hyper(cell.value)

            if h.from == obj
                if (hname == h.forward_name || isDefault(hname)) &&
                    (isDefault(cond) || forwardCode(cond, h.from, h, h.to))
                    return h
                end
            else
                if (hname == h.backward_name || isDefault(hname)) &&
                    (isDefault(cond) || forwardCode(cond, h.to, h, h.from))
                    return h
                end
            end
        end
    end

    return nothing
end

# PORT: object.c getHyperedObject
@pce function getHyperedObject(obj::PceAny, hname::Name, cond::Code)::PceAny
    x = getFindHyperObject(obj, hname, cond)
    if x !== nothing
        h = Hyper(x)
        return h.from == obj ? h.to : h.from
    end

    return nothing
end

# PORT: object.c freeHypersObject
@pce function freeHypersObject(obj::PceAny, hname::Name, cond::Code)::status
    ch = getAllHypersObject(obj, OFF)
    if ch !== nothing
        local h::Hyper

        @for_chain ch h begin
            if h.from == obj
                if (hname == h.forward_name || isDefault(hname)) &&
                    (isDefault(cond) || forwardCode(cond, h.from, h, h.to))
                    freeObject(h)
                end
            else
                if (hname == h.backward_name || isDefault(hname)) &&
                    (isDefault(cond) || forwardCode(cond, h.to, h, h.from))
                    freeObject(h)
                end
            end
        end
    end

    return SUCCEED
end

# ── changes ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: object.c _changedObject
@pce function _changedObject(obj::PceAny, args::Tuple)::status
    class = classOfObject(obj)

    if notNil(class.changed_messages) && !onFlag(obj, F_FREEING | F_CREATING)
        if GD.changedLevel != 0
            errorPce(obj, NAME_changedLoop)
            return SUCCEED
        end
        GD.changedLevel += 1

        argv = PceAny[obj]
        append!(argv, eav_args(args))
        argc = length(argv)
        @for_cell cell class.changed_messages begin
            forwardCodev(cell.value, argc, argv)
        end

        GD.changedLevel -= 1
    end

    return SUCCEED
end

# PORT: object.c changedObject
@inline Base.@constprop :none Base.@nospecializeinfer function changedObject(
    @nospecialize(obj), @nospecialize(args...)
)::status
    if onFlag(obj, F_INSPECT)
        return _changedObject(obj, args)
    else
        return SUCCEED
    end
end

# PORT: object.c changedFieldObject
"For an address outside the slots C's `offset` is the number of no variable."
@pce function changedFieldObject(obj::PceAny, field::FieldAddress)::status
    if onFlag(obj, F_INSPECT)
        class = classOfObject(obj)

        if notNil(class.changed_messages) && !onFlag(obj, F_CREATING | F_FREEING)
            v = field isa Int ? getInstanceVariableClass(class, toInt(field)) : nothing

            if v !== nothing
                if GD.changedLevel != 0
                    errorPce(obj, NAME_changedLoop)
                    return SUCCEED
                end
                GD.changedLevel += 1
                @for_cell cell class.changed_messages begin
                    forwardCode(cell.value, obj, v.name)
                end
                GD.changedLevel -= 1
            end
        end
    end

    return SUCCEED
end

# ── class variables ─────────────────────────────────────────────────────────────────────────────────────

# PORT: object.c getClassVariableValueObject
@pce function getClassVariableValueObject(obj::PceAny, name::Name)::PceAny
    if !isObject(obj)
        return nothing
    end

    return getClassVariableValueClass(classOfObject(obj), name)
end

# PORT: object.c obtainClassVariablesObject
@pce function obtainClassVariablesObject(obj::PceAny)::status
    if onFlag(obj, F_OBTAIN_CLASSVARS)
        inst = instance(obj)
        class = classOfObject(obj)
        slots = valInt(class.slots)
        rval = SUCCEED

        for i in 0:(slots - 1)
            if inst.slots[i + 1] === CLASSDEFAULT
                var = Variable((class.instance_variables.elements::Vector{PceAny})[i + 1])

                value = getClassVariableValueObject(obj, var.name)
                if value !== nothing
                    v2 = checkType(value, var.type, obj)
                    if v2 !== nothing
                        assignField(inst, i, v2)
                    else
                        errorPce(var, NAME_incompatibleResource)
                        rval = FAIL
                    end
                else
                    errorPce(var, NAME_noClassVariable)
                    rval = FAIL
                end
            end
        end

        clearFlag(obj, F_OBTAIN_CLASSVARS)
        return rval
    end

    return SUCCEED
end

# ── loading and converting ──────────────────────────────────────────────────────────────────────────────

# PORT: object.c convertLoadedObjectObject
@pce function convertLoadedObjectObject(
    obj::PceAny, oldversion::PceInt, currentversion::PceInt
)::status
    return SUCCEED
end

# PORT: object.c initialiseNewSlotObject
@pce function initialiseNewSlotObject(obj::PceAny, var::Variable)::status
    if validateType(var.type, NIL, obj)
        return SUCCEED
    end
    if validateType(var.type, DEFAULT, obj)
        return sendVariable(var, obj, DEFAULT)
    end

    return FAIL
end

# PORT: object.c getConvertObject
"`@reference` in a text. C's `char` is signed: a byte above 127 is no blank and no letter."
@pce function getConvertObject(ctx::PceAny, x::PceAny)::PceAny
    rval::PceAny = nothing

    if isInteger(x)
        rval = answerObject(GD.ClassNumber, x)
    end

    text = toCharp(x)
    if text !== nothing
        s = codeunits(text)
        i = 1
        at(i) = i <= length(s) ? Int(s[i]) : 0         # EOS behind the last one

        while at(i) != 0 && isblank(at(i))
            i += 1
        end
        if at(i) != Int('@')
            return nothing
        end
        i += 1
        while at(i) != 0 && isblank(at(i))
            i += 1
        end
        start = i
        while at(i) < 128 && iscsym(at(i))
            i += 1
        end
        if at(i) == 0 && !(Int('0') <= at(start) <= Int('9'))
            rval = getObjectAssoc(CtoKeyword(String(s[start:(i - 1)])))
        end
    end

    return rval
end

# ── ->_check: is every slot of the right type and every reference alive? ────────────────────────────────

# How an object was reached from the object ->_check was called for.
# PORT: object.c CP_NONE
const CP_NONE = 0
# PORT: object.c CP_SLOT
const CP_SLOT = 1
# PORT: object.c CP_INDEX
const CP_INDEX = 2
# PORT: object.c CP_KEY
const CP_KEY = 3

# PORT: object.c check_path
mutable struct check_path
    const parent::Union{Nothing, check_path}
    const obj::PceAny
    slot::PceAny
    kind::Int                      # CP_*
end

# PORT: object.c print_check_state
@pce function print_check_state(obj::PceAny)::Nothing
    if isObject(obj) && isProperObject(obj)
        Cprintf(
            " (refs=%ld, code_refs=%ld%s%s%s%s%s%s)",
            refsObject(obj), codeRefsObject(obj),
            isFreedObj(obj) ? ", freed" : "",
            isFreeingObj(obj) ? ", freeing" : "",
            isCreatingObj(obj) ? ", creating" : "",
            lockedObj(obj) ? ", locked" : "",
            isProtectedObj(obj) ? ", protected" : "",
            isAnswerObj(obj) ? ", answer" : ""
        )
    end
end

# PORT: object.c print_check_step
@pce function print_check_step(path::check_path)::Nothing
    if path.parent !== nothing
        print_check_step(path.parent)
    end

    Cprintf("\t  %s", pp(path.obj))
    print_check_state(path.obj)
    if path.kind == CP_SLOT
        Cprintf(" <-%s", strName(path.slot))
    elseif path.kind == CP_INDEX
        Cprintf("[%ld]", valInt(path.slot))
    elseif path.kind == CP_KEY
        Cprintf("{%s", pp(path.slot))
        print_check_state(path.slot)
        Cprintf("}")
    end
    Cprintf("\n")
end

# PORT: object.c print_check_path
@pce function print_check_path(path::Union{Nothing, check_path})::Nothing
    if S_object.check_silent
        return nothing
    end

    if path !== nothing && path.parent !== nothing
        Cprintf("\tPath from checked object:\n")
        print_check_step(path)
    end
end

# PORT: object.c CheckExt
"One kind of extension of `checkExtensonsObject`, whose variables it uses as C's macro does."
macro CheckExt(att, get, attname)
    return esc(
        quote
            if onFlag(obj, $att)
                here.kind = CP_SLOT
                here.slot = $attname
                val = $get(obj, OFF)
                if val === nothing
                    errorPce(obj, NAME_noExtension, $attname)
                    print_check_path(here)
                    errs += 1
                end
                errs = check_object(val, recursive, done, errs, here)
            end
        end
    )
end

# PORT: object.c checkExtensonsObject
@pce function checkExtensonsObject(
    obj::PceAny, recursive::BoolObj, done::HashTable, errs::Int, here::check_path
)::Int
    if onFlag(
        obj,
        F_CONSTRAINT | F_ATTRIBUTE | F_SENDMETHOD | F_GETMETHOD | F_HYPER | F_RECOGNISER
    )
        @CheckExt F_CONSTRAINT getAllConstraintsObject NAME_allConstraints
        @CheckExt F_ATTRIBUTE getAllAttributesObject NAME_allAttributes
        @CheckExt F_SENDMETHOD getAllSendMethodsObject NAME_allSendMethods
        @CheckExt F_GETMETHOD getAllGetMethodsObject NAME_allGetMethods
        @CheckExt F_HYPER getAllHypersObject NAME_allHypers
        @CheckExt F_RECOGNISER getAllRecognisersGraphical NAME_allRecognisers
    end

    return errs
end

# PORT: object.c check_object
"The number of errors, `errs` included. (C looks a NULL up in `done` too: there it is no key.)"
@pce function check_object(
    obj::PceAny, recursive::BoolObj, done::HashTable, errs::Int,
    parent::Union{Nothing, check_path}
)::Int
    here = check_path(parent, obj, NIL, CP_NONE)

    if recursive == ON && obj !== nothing
        if getMemberHashTable(done, obj) !== nothing
            return errs
        end
        appendHashTable(done, obj, NIL)
    end

    if !isProperObject(obj)
        errorPce(CtoName(pp(obj)), NAME_noProperObject)
        print_check_path(here)
        return errs + 1
    end
    inst = instance(obj)

    if isCreatingObj(obj)
        if instanceOfObject(obj, GD.ClassClass)        # HACK: see typeClass()
            return errs
        end
        errorPce(obj, NAME_creating)
        print_check_path(here)
        errs += 1
    end

    if onFlag(obj, F_OBTAIN_CLASSVARS)
        errorPce(obj, NAME_classVariablesNotObtained)
        print_check_path(here)
    end

    @DEBUG NAME_codeReferences begin
        if codeRefsObject(obj) != 0
            writef("\t%s has %d code references\n", obj, toInt(codeRefsObject(obj)))
        end
    end

    class = classOfObject(inst)
    slots = valInt(class.slots)

    # C: the macro Test
    Test(x::PceAny, errs::Int)::Int =
        isObject(x) ? check_object(x, recursive, done, errs, here) : errs

    for i in 0:(slots - 1)
        if isPceSlot(class, i)
            var = getInstanceVariableClass(class, toInt(i))
            value = inst.slots[i + 1]::PceAny

            if var === nothing
                errorPce(obj, NAME_noVariable, toInt(i))
                continue
            end

            if isClassDefault(value) && hasClassVariableClass(class, var.name)
                continue
            end
            if isClassDefault(value) &&
                instanceOfObject(obj, GD.ClassClass) &&
                Class(obj).realised != ON
                continue
            end

            here.kind = CP_SLOT
            here.slot = var.name

            if !validateType(var.type, value, obj)
                errorPce(obj, NAME_badSlotValue, var, value)
                print_check_path(here)
                errs += 1
            elseif isObject(value)
                if isFreedObj(value)
                    errorPce(obj, NAME_freedSlotValue, var, CtoName(pp(value)))
                    print_check_path(here)
                    errs += 1
                elseif recursive == ON && isObject(value)
                    if !isProperObject(value)
                        errorPce(obj, NAME_badSlotValue, var, CtoName(pp(value)))
                        print_check_path(here)
                        errs += 1
                    elseif var.name == NAME_instances &&
                        instanceOfObject(obj, GD.ClassClass)
                        if getMemberHashTable(done, value) === nothing
                            appendHashTable(done, value, NIL)
                        end
                    else
                        errs = Test(value, errs)
                    end
                end
            end
        end
    end

    errs = checkExtensonsObject(obj, recursive, done, errs, here)

    if instanceOfObject(obj, GD.ClassChain)
        i = 1
        here.kind = CP_INDEX

        @for_cell cell Chain(obj) begin
            here.slot = toInt(i)

            if isObject(cell.value)
                if isFreedObj(cell.value)
                    errorPce(obj, NAME_freedCellValue, toInt(i), CtoName(pp(cell.value)))
                    print_check_path(here)
                    errs += 1
                elseif recursive == ON && isObject(cell.value)
                    if !isProperObject(cell.value)
                        errorPce(obj, NAME_badCellCalue, toInt(i), CtoName(pp(cell.value)))
                        print_check_path(here)
                        errs += 1
                    else
                        errs = Test(cell.value, errs)
                    end
                end
            end

            i += 1
        end
    elseif instanceOfObject(obj, GD.ClassVector)
        v = PceVector(obj)
        here.kind = CP_INDEX

        for _iv in 0:(valInt(v.size) - 1)              # C: for_vector, whose index the body reads
            value = (v.elements::Vector{PceAny})[_iv + 1]
            here.slot = toInt(_iv)

            if isObject(value)
                if isFreedObj(value)
                    errorPce(obj, NAME_freedElementValue, toInt(_iv), CtoName(pp(value)))
                    print_check_path(here)
                    errs += 1
                elseif recursive == ON && isObject(value)
                    if !isProperObject(value)
                        errorPce(obj, NAME_badElementValue, toInt(_iv), CtoName(pp(value)))
                        print_check_path(here)
                        errs += 1
                    else
                        errs = Test(value, errs)
                    end
                end
            end
        end
    elseif instanceOfObject(obj, GD.ClassHashTable)
        ht = HashTable(obj)

        if valInt(ht.size) * 4 > 3 * ht.buckets
            # C passes its `int` where an `Any` is wanted; `toInt` is the number it means
            errorPce(ht, NAME_tooFewBuckets, ht.size, toInt(ht.buckets))
            errs += 1
        end
        here.kind = CP_KEY

        @for_hash_table ht s begin
            here.slot = s.name

            if isObject(s.name)
                if isFreedObj(s.name)
                    errorPce(ht, NAME_freedKeyValue, CtoName(pp(s.name)), s.value)
                    print_check_path(here)
                    errs += 1
                elseif recursive == ON && isObject(s.name)
                    if !isProperObject(s.name)
                        errorPce(ht, NAME_badKeyValue, CtoName(pp(s.name)), s.value)
                        print_check_path(here)
                        errs += 1
                    else
                        errs = Test(s.name, errs)
                    end
                end
            end
            if isObject(s.value)
                if isFreedObj(s.value)
                    errorPce(ht, NAME_freedValueValue, s.name, CtoName(pp(s.value)))
                    print_check_path(here)
                    errs += 1
                elseif recursive == ON && isObject(s.value)
                    if !isProperObject(s.value)
                        errorPce(ht, NAME_badValueValue, s.name, CtoName(pp(s.value)))
                        print_check_path(here)
                        errs += 1
                    else
                        errs = Test(s.value, errs)
                    end
                end
            end
        end
    end

    return errs
end

# PORT: object.c CheckObject
@pce function CheckObject(
    obj::PceAny, recursive::BoolObj, checked::HashTable, silent::BoolObj
)::status
    done = HashTable(NIL)
    quiet = silent == ON
    old_silent = S_object.check_silent

    if isDefault(recursive)
        recursive = ON
    end

    if quiet
        S_object.check_silent = true
        catchErrorPce(GD.PCE, DEFAULT)
    end

    if recursive == ON
        checkNames(true)
        done = if isDefault(checked)
            HashTable(newObject(GD.ClassHashTable, toInt(200), NAME_none))
        else
            checked
        end

        @for_hash_table GD.classTable s begin
            if instanceOfObject(s.value, GD.ClassClass)
                @assign Class(s.value) no_reachable ZERO
            end
        end
    end

    errs = check_object(obj, recursive, done, 0, nothing)
    if notNil(done)
        @for_hash_table done s begin
            if isProperObject(s.name)
                class = classOfObject(s.name)

                class.no_reachable = inc(class.no_reachable)           # C: incrInt()
            end
        end

        errorPce(obj, NAME_checkedObjects, done.size)
        if done != checked
            freeObject(done)
        end
    end

    if quiet
        catchPopPce(GD.PCE)
        S_object.check_silent = old_silent
        return SUCCEED
    end

    return errs == 0
end

# ── walking the references ──────────────────────────────────────────────────────────────────────────────

# PORT: object.c find_holders_context
mutable struct find_holders_context
    const targets::HashTable
    const result::HashTable
    done::HashTable
    count::Int
end
"What the walk hands on to its function (C: `void *closure`)."
const ReferenceClosure = Union{Code, find_holders_context}

# PORT: object.c for_slot_reference_object
"Calls `func(holder, kind, where, value, closure)` (C: `ReferenceFunc`) for every reference `obj` holds."
@pce function for_slot_reference_object(
    obj::PceAny, recursive::BoolObj, done::HashTable, func::Function,
    closure::ReferenceClosure
)::status
    if !isProperObject(obj)
        errorPce(CtoName(pp(obj)), NAME_noProperObject)
        return FAIL
    end

    inst = instance(obj)
    class = classOfObject(inst)
    slots = valInt(class.slots)

    if recursive == ON
        if getMemberHashTable(done, obj) !== nothing
            return SUCCEED
        end
        appendHashTable(done, obj, NIL)
    end

    for i in 0:(slots - 1)
        if isPceSlot(class, i)
            var = getInstanceVariableClass(class, toInt(i))
            value = inst.slots[i + 1]::PceAny

            if var === nothing
                errorPce(obj, NAME_noVariable, toInt(i))
                continue
            end

            func(inst, NAME_slot, var.name, value, closure)
            if recursive == ON &&
                isObject(value) &&
                !(var.name == NAME_instances && instanceOfObject(obj, GD.ClassClass))
                for_slot_reference_object(value, recursive, done, func, closure)
            end
        end
    end

    if instanceOfObject(obj, GD.ClassChain)
        n = 1

        @for_cell cell Chain(obj) begin
            func(obj, NAME_cell, toInt(n), cell.value, closure)
            if recursive == ON && isObject(cell.value)
                for_slot_reference_object(cell.value, recursive, done, func, closure)
            end
            n += 1
        end
    elseif instanceOfObject(obj, GD.ClassVector)
        v = PceVector(obj)

        for _iv in 0:(valInt(v.size) - 1)              # C: for_vector, whose index the body reads
            value = (v.elements::Vector{PceAny})[_iv + 1]

            func(obj, NAME_element, toInt(_iv), value, closure)
            if recursive == ON && isObject(value)
                for_slot_reference_object(value, recursive, done, func, closure)
            end
        end
    elseif instanceOfObject(obj, GD.ClassHashTable)
        ht = HashTable(obj)

        @for_hash_table ht s begin
            func(obj, NAME_key, s.name, s.value, closure)
            func(obj, NAME_name, s.value, s.name, closure)
            if recursive == ON
                if isObject(s.name)
                    for_slot_reference_object(s.name, recursive, done, func, closure)
                end
                if isObject(s.value)
                    for_slot_reference_object(s.value, recursive, done, func, closure)
                end
            end
        end
    end

    return SUCCEED
end

# PORT: object.c walk_references
"`func` has a type of its own: Julia compiles a function that only hands another one on for no particular one."
function walk_references(
    obj::PceAny, recursive::BoolObj, done::HashTable, func::F, closure::C
)::status where {F <: Function, C <: ReferenceClosure}
    return for_slot_reference_object(obj, recursive, done, func, closure)
end

# PORT: object.c forward_reference
"The value of a hash table row comes twice, as value of its key and as holder's name: a message sees it once."
@pce function forward_reference(
    holder::PceAny, kind::Name, where_::PceAny, value::PceAny, closure::ReferenceClosure
)::Nothing
    if kind != NAME_name
        forwardCode(closure::Code, holder, kind, where_, value)
    end
end

# PORT: object.c forSlotReferenceObject
@pce function forSlotReferenceObject(obj::PceAny, msg::Code, recursive::BoolObj)::status
    done = HashTable(NIL)

    if isDefault(recursive)
        recursive = ON
    end
    if recursive == ON
        done = HashTable(newObject(GD.ClassHashTable, toInt(200), NAME_none))
    end
    rc = walk_references(obj, recursive, done, forward_reference, msg)
    if notNil(done)
        freeObject(done)
    end

    return rc
end

# PORT: object.c record_holder
@pce function record_holder(ctx::find_holders_context, value::PceAny)::Nothing
    appendHashTable(ctx.result, toInt(ctx.count), value)
    ctx.count += 1
end

# PORT: object.c target_of
# SYNC: 11.1.0 xpce 55f02b420
"""
A target may be a value rather than an object. An int or a num is found where it is stored as such, as well as in a `real` or `number`
object that holds it. These are reported as holding the value.
"""
@pce function target_of(value::PceAny)::PceAny
    if isObject(value)
        instanceOfObject(value, GD.ClassReal) && return toNum(valReal(value))
        instanceOfObject(value, GD.ClassNumber) && return toInt(PceNumber(value).value)
    end

    return value
end

# PORT: object.c find_holder_reference
# SYNC: 11.1.0 xpce 55f02b420
"Five rows of `result` for a reference to one of `targets`: holder, kind, slot or index, value, and whether the holder is no code."
@pce function find_holder_reference(
    holder::PceAny, kind::Name, where_::PceAny, value::PceAny, closure::ReferenceClosure
)::Nothing
    ctx = closure::find_holders_context
    target::PceAny = value

    if (isObject(value) || isNum(value)) &&
        (
            getMemberHashTable(ctx.targets, value) !== nothing ||
            (
                (target = target_of(value)) != value &&
                getMemberHashTable(ctx.targets, target) !== nothing
            )
        ) &&
        holder != ctx.targets && holder != ctx.result &&
        holder != ctx.done &&
        !instanceOfObject(holder, GD.ClassVar)
        plain = !(
            instanceOfObject(holder, GD.ClassFunction) ||
            onFlag(holder, F_ISBINDING) ||
            isHostData(holder)
        )

        record_holder(ctx, holder)
        record_holder(ctx, kind)
        record_holder(ctx, kind == NAME_key || kind == NAME_name ? NIL : where_)
        record_holder(ctx, target)
        record_holder(ctx, plain ? ON : OFF)
    end
end

# PORT: object.c findHoldersObject
@pce function findHoldersObject(
    obj::PceAny, targets::HashTable, result::HashTable, recursive::BoolObj, tables::Chain
)::status
    ctx = find_holders_context(targets, result, HashTable(NIL), valInt(result.size))

    if isDefault(recursive)
        recursive = ON
    end
    if recursive == ON
        ctx.done = HashTable(newObject(GD.ClassHashTable, toInt(200), NAME_none))
    end

    walk_references(obj, recursive, ctx.done, find_holder_reference, ctx)
    if notDefault(tables)
        @for_cell cell tables begin
            if instanceOfObject(cell.value, GD.ClassHashTable)
                instances = HashTable(cell.value)

                @for_hash_table instances s begin
                    if s.name != targets &&
                        s.name != result &&
                        s.name != ctx.done &&
                        isProperObject(s.name)
                        walk_references(
                            s.name, OFF, HashTable(NIL), find_holder_reference, ctx
                        )
                    end
                end
            end
        end
    end

    if notNil(ctx.done)
        freeObject(ctx.done)
    end

    return SUCCEED
end

# ── errors and reports ──────────────────────────────────────────────────────────────────────────────────

# PORT: object.c errorObjectv
@pce function errorObjectv(
    obj::PceAny, e::Error, argc::Int, argv::AbstractVector{PceAny}
)::status
    if e.kind == NAME_ignored
        return FAIL
    end

    @assign GD.PCE last_error e.id

    if !catchedErrorPce(GD.PCE, e.id) || e.kind == NAME_fatal
        av = Vector{PceAny}(nothing, argc + 1)
        g = TheThreadData().current_goal

        av[1] = obj
        for i in 0:(argc - 1)
            av[i + 2] = argv[i + 1]
        end

        if isProperGoal(g)                             # C: a loop of one step
            g = g.parent
        end

        if e.kind == NAME_error && isProperGoal(g)
            g.flags |= PCE_GF_EXCEPTION
            g.errcode = PCE_ERR_ERROR
            g.errc1 = e
            g.errc2 = createCodeVectorv(argc + 1, av)
        end

        if e.feedback == NAME_throw && e.kind != NAME_fatal
            # See if host wants to catch
            while isProperGoal(g)
                if g.flags & PCE_GF_CATCH != 0
                    g.flags |= PCE_GF_THROW
                    g.errcode = PCE_ERR_ERROR
                    g.errc1 = e.id
                    g.errc2 = createCodeVectorv(argc + 1, av)

                    return FAIL
                end
                g = g.parent
            end
        end

        sendv(e, NAME_display, argc + 1, av)
    end

    return FAIL
end

# PORT: object.c getReportToObject
@pce function getReportToObject(obj::PceAny)::PceAny
    ev = getValueVar(GD.EVENT)

    if notNil(ev)
        return getReceiverEvent(ev)
    end

    return nothing
end

# PORT: object.c printReportObject
@pce function printReportObject(
    obj::PceAny, kind::Name, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    msg = PceString()

    if isDefault(fmt)
        fmt = CharArray(kind == NAME_done ? NAME_done : NAME_)
    end

    str_writefv(msg, fmt, argc, argv)
    av = PceAny[kind, StringToTempString(msg)]

    formatPcev(
        GD.PCE,
        CtoName(
            if kind == NAME_progress
                "[PCE: %I%s ... "
            elseif kind == NAME_done
                "%I%s]\n"
            else
                "[PCE: %s: %s]\n"
            end
        ),
        2,
        av
    )
    if kind == NAME_progress
        Cflush()
    end

    considerPreserveObject(av[2])
    str_unalloc(msg)

    return SUCCEED
end

# PORT: object.c reportObject
@pce function reportObject(
    obj::PceAny, kind::Name, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    to::PceAny = getPCE(obj, NAME_reportTo)
    if to === nothing
        if GD.PCE.trap_errors == OFF                   # Separate flag?
            to = CurrentDisplay(NIL)
        elseif obj != GD.PCE
            to = GD.PCE
        end
    end

    if to !== nothing && notNil(to)
        av = Vector{PceAny}(nothing, argc + 2)
        av[1] = kind
        av[2] = fmt
        copyArgs(argc, argv, @view av[3:end])

        return sendv(to, NAME_report, argc + 2, av)
    else
        return printReportObject(obj, kind, fmt, argc, argv)
    end
end

# ── names for the manual and the host ───────────────────────────────────────────────────────────────────

# PORT: object.c getManIdObject
@pce function getManIdObject(obj::PceAny)::Union{Nothing, Name}
    name = getObjectReferenceObject(obj)

    if isName(name)
        buf = "O." * strName(name)
        if sizeof(buf) >= LINESIZE                     # C: snprintf() into `char buf[LINESIZE]`
            buf = String(codeunits(buf)[1:(LINESIZE - 1)])
        end

        return CtoName(buf)
    end

    return nothing
end

# PORT: object.c getManIndicatorObject
@pce function getManIndicatorObject(obj::PceAny)::Name
    return CtoName("O")
end

# PORT: object.c getPrintNameObject
@pce function getPrintNameObject(obj::PceAny)::CharArray
    if hasGetMethodObject(obj, NAME_name)
        name = getPCE(obj, NAME_name)
        if name !== nothing
            name = checkType(name, GD.TypeCharArray, NIL)
            if name !== nothing
                return name
            end
        end
    end

    return CtoString(pp(obj))
end

# ── class object ────────────────────────────────────────────────────────────────────────────────────────

"Extern in kernel.h: ->report of other classes has these arguments too."
const T_report = [
    "kind={status,inform,progress,done,warning,error,fatal}",
    "format=[char_array]",
    "argument=any ..."
]
const T_report_object = T_report
const T_forSlotReference_object = ["action=code", "recursive=[bool]"]
const T_findHolders_object = [
    "targets=hash_table", "result=hash_table", "recursive=[bool]", "instance_tables=[chain]"
]
const T_check_object = ["recursive=[bool]", "checked=[hash_table]", "silent=[bool]"]
const T_attribute_object = ["attribute|name", "value=[any]"]
const T_error_object = ["error=error", "context=unchecked ..."]
const T_hyper_nameADnameD_selectorAname_argumentAunchecked_XXX_object = [
    "hyper_name=[name]", "selector=name", "argument=unchecked ..."
]
const T_hyper_nameADnameD_testADcodeD_object = ["hyper_name=[name]", "test=[code]"]
const T_attachHyper_object = ["hyper", "object"]
const T_deleteHypers_object = ["name=[name]", "condition=[code]"]
const T_slot_object = ["name|int", "unchecked"]
const T_name_any_object = ["name", "any"]
const T_convertLoadedObject_object = ["old_version=int", "current_version=int"]
const T_relayed_invocation_object = ["selector=name", "argument=unchecked ..."]

# PORT: object.c var_object
const var_object = nothing

# PORT: object.c send_object
const send_object = senddecl[
    SM(
        NAME_equal, 1, "to=any", equalObject,
        NAME_compare, "Test if i'm equal to the argument"
    ),
    SM(
        NAME_sameReference, 1, "to=any", sameReferenceObject,
        NAME_compare, "Test if i'm the same object as the argument"
    ),
    SM(
        NAME_forSlotReference, 2, T_forSlotReference_object, forSlotReferenceObject,
        NAME_debugging, "Run code on object-slot-value references"
    ),
    SM(
        NAME_FindHolders, 4, T_findHolders_object, findHoldersObject,
        NAME_debugging, "Record references to targets in result"
    ),
    SM(
        NAME_convertLoadedObject, 2, T_convertLoadedObject_object,
        convertLoadedObjectObject,
        NAME_file, "Called by File <-object if conversion might be required"
    ),
    SM(
        NAME_initialiseNewSlot, 1, "new=variable", initialiseNewSlotObject,
        NAME_file, "Called by File <-object if a new slot is found"
    ),
    SM(
        NAME_saveInFile, 1, "file", (@later saveInFileObject),
        NAME_file, "Save object and it's context in a file"
    ),
    SM(NAME_Free, 0, nothing, freeObject, NAME_function, "Equivalent to ->free"),
    SM(NAME_Inspect, 1, "bool", inspectObject, NAME_function, "Equivalent to ->inspect"),
    SM(
        NAME_InstanceOf, 1, "class", (@later instanceOfObject),
        NAME_function, "Equivalent to ->instance_of"
    ),
    SM(
        NAME_SameReference, 1, "to=unchecked", sameReferenceObject,
        NAME_function, "Equivalent to ->same_reference"
    ),
    SM(
        NAME_hasGetMethod, 1, "selector=name", hasGetMethodObject,
        NAME_meta, "Test if object defines get_method"
    ),
    SM(
        NAME_hasSendMethod, 1, "selector=name", hasSendMethodObject,
        NAME_meta, "Test if object defines send_method"
    ),
    SM(NAME_done, 0, nothing, doneObject, NAME_oms, "Indicate I'm done with some answer"),
    SM(NAME_free, 0, nothing, freeObject, NAME_oms, "Delete object from the object-base"),
    SM(NAME_initialise, 0, nothing, succeedObject, NAME_oms, "Initialise a new instance"),
    SM(
        NAME_lockObject, 1, "bool", lockObject,
        NAME_oms, "Lock object for incremental garbage collection"
    ),
    SM(
        NAME_protect, 0, nothing, protectObject,
        NAME_oms, "Lock object for destruction with ->free"
    ),
    SM(NAME_unlink, 0, nothing, succeedObject, NAME_oms, "Unlink from environment"),
    SM(
        NAME_unlinking, 0, nothing, unlinkingObject,
        NAME_oms, "Try if ->unlink is in progress"
    ),
    SM(
        NAME_getMethod, 1, "get_method|chain", getMethodObject,
        NAME_programming, "Add an object-level get_method"
    ),
    SM(
        NAME_sendClass, 2, T_relayed_invocation_object, sendClassObject,
        NAME_programming, "Send using method of class of object"
    ),
    SM(
        NAME_sendMethod, 1, "send_method|chain", sendMethodObject,
        NAME_programming, "Add an object-level send_method"
    ),
    SM(
        NAME_sendSub, 2, T_relayed_invocation_object, sendSubObject,
        NAME_programming, "Send using method of subclass"
    ),
    SM(
        NAME_sendSuper, 2, T_relayed_invocation_object, sendSuperObject,
        NAME_programming, "Send using method of super-class"
    ),
    SM(
        NAME_sendSuperVector, 1, "unchecked ...", sendSuperVectorObject,
        NAME_programming, "Varargs: any ..., vector, [int]"
    ),
    SM(
        NAME_sendVector, 1, "unchecked ...", sendVectorObject,
        NAME_programming, "Varargs: any ..., vector, [int]"
    ),
    SM(
        NAME_slot, 2, T_slot_object, slotObject,
        NAME_programming, "Set value of an instance variable"
    ),
    SM(
        NAME_nameReference, 1, "name*", nameReferenceObject,
        NAME_reference, "Change named (atomic) reference"
    ),
    SM(
        NAME_attachHyper, 2, T_attachHyper_object, attachHyperObject,
        NAME_relation, "Attach a hyper to an object"
    ),
    SM(
        NAME_deleteHyper, 1, "hyper", deleteHyperObject,
        NAME_relation, "Detach a hyper from an object"
    ),
    SM(
        NAME_deleteHypers, 2, T_deleteHypers_object, freeHypersObject,
        NAME_relation, "Delete all matching hypers"
    ),
    SM(
        NAME_sendHyper, 3, T_hyper_nameADnameD_selectorAname_argumentAunchecked_XXX_object,
        sendHyperObject,
        NAME_relation, "Send message using named hypers"
    ),
    SM(
        NAME_error, 2, T_error_object, errorObjectv,
        NAME_report, "Initiate an error: id, context ..."
    ),
    SM(
        NAME_report, 3, T_report_object, reportObject,
        NAME_report, "Report message (send to @event <-receiver)"
    ),
    SM(
        NAME_obtainClassVariables, 0, nothing, obtainClassVariablesObject,
        NAME_resource, "Obtain class-variable values for @default-valued slots"
    ),
    SM(
        NAME_attribute, 2, T_attribute_object, attributeObject,
        NAME_storage, "Append/change object-level attribute"
    ),
    SM(
        NAME_deleteAttribute, 1, "name|attribute", deleteAttributeObject,
        NAME_storage, "Delete object-level attribute"
    ),
    SM(
        NAME_hasValue, 2, T_name_any_object, hasValueObject,
        NAME_test, "Test if Obj <-name equals 2nd argument"
    ),
    SM(NAME_isOff, 1, "name", isOffObject, NAME_test, "Test if Obj <-name returns @off"),
    SM(NAME_isOn, 1, "name", isOnObject, NAME_test, "Test if Obj <-name returns @on"),
    SM(
        NAME_notHasValue, 2, T_name_any_object, notHasValueObject,
        NAME_test, "Test if Obj <-name not-equal 2nd argument"
    ),
    SM(
        NAME_instanceOf, 1, "class", (@later instanceOfObject),
        NAME_type, "Test of object is an instance of class"
    ),
    SM(
        NAME_sameClass, 1, "object", sameClassObject,
        NAME_type, "Is object of the same class as argument"
    ),
    SM(
        NAME_updateConstraints, 0, nothing, updateConstraintsObject,
        NAME_constraint, "Execute all constraints"
    ),
    SM(
        NAME_inspect, 1, "bool", inspectObject,
        NAME_debugging, "Forward changes via classes' changed_messages"
    ),
    SM(
        NAME_Check, 3, T_check_object, CheckObject,
        NAME_debugging, "Check types for all instance-variables of object"
    )
]

# PORT: object.c get_object
const get_object = getdecl[
    GM(
        NAME_clone, 0, "object", nothing, getCloneObject,
        NAME_copy, "New object that is a (recursive) copy)"
    ),
    GM(
        NAME_Flags, 0, "name", nothing, getFlagsObject,
        NAME_debugging, "Name width {P, L and A} flags"
    ),
    GM(
        NAME_codeReferences, 0, "int", nothing, getCodeReferencesObject,
        NAME_debugging, "Number of code-references to this object"
    ),
    GM(
        NAME_references, 0, "int", nothing, getReferencesObject,
        NAME_debugging, "Number of references to this object"
    ),
    GM(
        NAME_storageReference, 0, "any", nothing, getFailObject,
        NAME_file, "Description name for ->save_in_file"
    ),
    GM(
        NAME_Class, 0, "class", nothing, getClassObject,
        NAME_function, "Equivalent to <-class"
    ),
    GM(
        NAME_ClassName, 0, "name", nothing, getClassNameObject,
        NAME_function, "Equivalent to <-class_name"
    ),
    GM(
        NAME_References, 0, "int", nothing, getReferencesObject,
        NAME_function, "Equivalent to <-references"
    ),
    GM(
        NAME_Slot, 1, "unchecked", "name|int", getSlotObject,
        NAME_function, "Equivalent to <-slot"
    ),
    GM(
        NAME_allAttributes, 1, "chain", "create=[bool]", getAllAttributesObject,
        NAME_meta, "Chain with object-level attributes"
    ),
    GM(
        NAME_allConstraints, 1, "chain", "create=[bool]", getAllConstraintsObject,
        NAME_meta, "Chain with all constraints"
    ),
    GM(
        NAME_allGetMethods, 1, "chain", "create=[bool]", getAllGetMethodsObject,
        NAME_meta, "Chain with all get methods"
    ),
    GM(
        NAME_allHypers, 1, "chain", "create=[bool]", getAllHypersObject,
        NAME_meta, "Chain with all hypers"
    ),
    GM(
        NAME_allSendMethods, 1, "chain", "create=[bool]", getAllSendMethodsObject,
        NAME_meta, "Chain with all send methods"
    ),
    GM(
        NAME_findAllSendMethods, 1, "chain", "condition=[code]",
        getFindAllSendMethodsObject,
        NAME_meta, "New chain with all send-methods satisfying code"
    ),
    GM(
        NAME_getMethod, 1, "tuple", "name", getGetMethodObject,
        NAME_meta, "Tuple containing receiver and implementing object"
    ),
    GM(
        NAME_sendMethod, 1, "tuple", "name", getSendMethodObject,
        NAME_meta, "Tuple containing receiver and implementing object"
    ),
    GM(
        NAME_createContext, 1, "object", "condition=[code]", getCreateContextObject,
        NAME_meta, "Find object creating me"
    ),
    GM(
        NAME_convert, 1, "object", "int|char_array", getConvertObject,
        NAME_oms, "Convert '@reference' into object"
    ),
    GM(
        NAME_unlock, 0, "unchecked", nothing, getUnlockObject,
        NAME_oms, "Unlock object and return <-self"
    ),
    GM(
        NAME_lockObject, 0, "bool", nothing, getLockObject,
        NAME_oms, "Boolean to indicate locked for GC"
    ),
    GM(
        NAME_protect, 0, "bool", nothing, getProtectObject,
        NAME_oms, "Boolean to indicate locked for ->free"
    ),
    GM(NAME_self, 0, "object", nothing, getSelfObject, NAME_oms, "Returns itself"),
    GM(
        NAME_getClass, 2, "unchecked", T_relayed_invocation_object, getGetClassObject,
        NAME_programming, "Get, using method of class of object"
    ),
    GM(
        NAME_getSub, 2, "unchecked", T_relayed_invocation_object, getGetSubObject,
        NAME_programming, "Get, using method of sub-class"
    ),
    GM(
        NAME_getSuper, 2, "unchecked", T_relayed_invocation_object, getGetSuperObject,
        NAME_programming, "Get, using method of super-class"
    ),
    GM(
        NAME_getVector, 1, "unchecked", "unchecked ...", getVectorObject,
        NAME_programming, "Varargs: any ..., vector, [int]"
    ),
    GM(
        NAME_slot, 1, "unchecked", "name|int", getSlotObject,
        NAME_programming, "Get value of a slot"
    ),
    GM(
        NAME_objectReference, 0, "name|int", nothing, getObjectReferenceObject,
        NAME_reference, "Name of the object (e.g. @pce)"
    ),
    GM(
        NAME_findHyper, 2, "hyper", T_hyper_nameADnameD_testADcodeD_object,
        getFindHyperObject,
        NAME_relation, "Find hyper-relation object"
    ),
    GM(
        NAME_getHyper, 3, "unchecked",
        T_hyper_nameADnameD_selectorAname_argumentAunchecked_XXX_object, getHyperObject,
        NAME_relation, "Get-operation using named hypers"
    ),
    GM(
        NAME_hypered, 2, "object", T_hyper_nameADnameD_testADcodeD_object, getHyperedObject,
        NAME_relation, "Find hyper-related object"
    ),
    GM(
        NAME_reportTo, 0, "object", nothing, getReportToObject,
        NAME_report, "Object for ->report (@event <-receiver)"
    ),
    GM(
        NAME_classVariableValue, 1, "any", "name", getClassVariableValueObject,
        NAME_default, "Get value of associated Default"
    ),
    GM(
        NAME_attribute, 1, "unchecked", "name", getAttributeObject,
        NAME_storage, "Get value of a object-level attribute"
    ),
    GM(
        NAME_Arg, 1, "unchecked", "int", getArgObject,
        NAME_term, "Nth-1 argument of term description"
    ),
    GM(
        NAME_Arity, 0, "int", nothing, getArityObject,
        NAME_term, "Number of arguments of term description"
    ),
    GM(
        NAME_functor, 0, "name", nothing, getFunctorObject,
        NAME_term, "Functor (name) of term description"
    ),
    GM(
        NAME_printName, 0, "text=char_array", nothing, getPrintNameObject,
        NAME_textual, "Calls <-name"
    ),
    GM(
        NAME_class, 0, "class", nothing, getClassObject,
        NAME_type, "Class the object belongs to"
    ),
    GM(
        NAME_className, 0, "name", nothing, getClassNameObject,
        NAME_type, "Name of the class the object belongs to"
    ),
    GM(
        NAME_inspect, 0, "bool", nothing, getInspectObject,
        NAME_debugging, "Boolean to indicate changes forwarding"
    ),
    GM(
        NAME_Inspect, 0, "bool", nothing, getInspectObject,
        NAME_function, "Equivalent to <-inspect"
    ),
    GM(
        NAME_ManId, 0, "name", nothing, getManIdObject,
        NAME_function, "Equivalent to <-man_id"
    ),
    GM(
        NAME_manId, 0, "name", nothing, getManIdObject,
        NAME_manual, "Card Id for global object"
    ),
    GM(
        NAME_manIndicator, 0, "name", nothing, getManIndicatorObject,
        NAME_manual, "Manual type indicator (`O')"
    )
]

# PORT: object.c rc_object
const rc_object = nothing

# PORT: object.c object_decls
const object_decls = @ClassDecl(var_object, send_object, get_object, rc_object, 0, nothing)

# PORT: object.c makeClassObject
@pce function makeClassObject(class::Class)::status
    declareClass(class, object_decls)
    setChangedFunctionClass(class, SendFunc(changedFieldObject))

    return SUCCEED
end
