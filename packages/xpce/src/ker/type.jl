# UPSTREAM: swipl-devel packages/xpce/src/ker/type.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class type: the types of arguments, variables and results, how a value is checked and converted, and the syntax of
# type names (`[int]*`, `0..10`, `{a,b}`, `name=type`, `chain|name`).

# PORT: type.c MAX_TYPE_TRANSLATE_NESTING
const MAX_TYPE_TRANSLATE_NESTING = 10

# The kinds of `validate_function`.
# PORT: type.c TV_CLASS
const TV_CLASS = 0
# PORT: type.c TV_OBJECT
const TV_OBJECT = 1
# PORT: type.c TV_INT
const TV_INT = 2
# PORT: type.c TV_NUM
const TV_NUM = 3
# PORT: type.c TV_ARG
const TV_ARG = 4
# PORT: type.c TV_VALUE
const TV_VALUE = 5
# PORT: type.c TV_VALUESET
const TV_VALUESET = 6
# PORT: type.c TV_UNCHECKED
const TV_UNCHECKED = 7
# PORT: type.c TV_ANY
const TV_ANY = 8
# PORT: type.c TV_ALIEN
const TV_ALIEN = 9
# PORT: type.c TV_NAMEOF
const TV_NAMEOF = 10
# PORT: type.c TV_INTRANGE
const TV_INTRANGE = 11
# PORT: type.c TV_REALRANGE
const TV_REALRANGE = 12
# PORT: type.c TV_MEMBER
const TV_MEMBER = 13
# PORT: type.c TV_COMPOUND
const TV_COMPOUND = 14
# PORT: type.c TV_ALIAS
const TV_ALIAS = 15
# PORT: type.c TV_CHAR
const TV_CHAR = 16
# PORT: type.c TV_EVENTID
const TV_EVENTID = 17
# PORT: type.c TV_ATOMIC
const TV_ATOMIC = 18
# PORT: type.c TV_MONOFONT
const TV_MONOFONT = 19

"The changing statics of type.c: the depth of `getTranslateType` and the real `pceCheckFloatType` tests with."
mutable struct type_state
    translate_type_nesting::Int
    tmp::Union{Nothing, PceReal}
end
const S_type = type_state(0, nothing)

# PORT: type.c initialiseType
@pce function initialiseType(
    t::PceType, name::Name, kind::Name, context::PceAny, supers::PceAny
)::status
    @assign t fullname name
    @assign t argument_name NIL                 # default is typename

    if getMemberHashTable(GD.TypeTable, name) !== nothing
        return errorPce(t, NAME_nameAlreadyExists, name)
    end

    initialiseProgramObject(t)

    if isDefault(supers)
        supers = NIL
    end
    if isDefault(context)
        context = NIL
    end

    @assign t context context
    @assign t supers supers
    @assign t vector OFF
    @TRY kindType(t, kind)

    appendHashTable(GD.TypeTable, name, t)
    protectObject(t)

    return SUCCEED
end

# PORT: type.c getLookupType
@pce function getLookupType(class::PceAny, name::Name)::Union{Nothing, PceType}
    return getMemberHashTable(GD.TypeTable, name)
end

# PORT: type.c storeType
@pce function storeType(t::PceType, file::FileObj)::status
    return storeSlotsObject(t, file)
end

# PORT: type.c loadType
@pce function loadType(t::PceType, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(t, fd, def)

    return kindType(t, t.kind)
end

# PORT: type.c getCopyType
@pce function getCopyType(t::PceType, name::Name)::Union{Nothing, PceType}
    t2::Union{Nothing, PceType} = newObject(
        GD.ClassType, name, t.kind, t.context, getCopyChain(t.supers)
    )
    if t2 !== nothing
        @assign t2 vector t.vector
    end

    return t2
end

# PORT: type.c createType
@pce function createType(name::Name, kind::Name, context::PceAny)::PceType
    t::PceType = alloc(structsize(PceType))

    initHeaderObj(t, GD.ClassType)
    lockObj(t)
    initialiseProgramObject(t)

    t.fullname = name
    t.argument_name = name
    t.context = NIL
    t.supers = NIL
    t.vector = OFF
    t.kind = NIL

    @assign t context context
    kindType(t, kind)

    appendHashTable(GD.TypeTable, name, t)

    createdObject(t, NAME_new)

    return t
end

# PORT: type.c getConvertType
@pce function getConvertType(class::PceAny, name::Name)::Union{Nothing, PceType}
    return nameToType(name)
end

#		/********************************
#		*             NAMES		*
#		********************************/

# PORT: type.c getNameType
@pce function getNameType(t::PceType)::Union{Nothing, Name}
    str::PceString = t.fullname.data

    if str.s_size > 0 && iscsym(str_fetch(str, 0))
        for i in 1:(str.s_size - 1)
            iscsym(str_fetch(str, i)) && continue
            if str_fetch(str, i) == Int('=')
                return getSubName(t.fullname, toInt(i + 1), DEFAULT)
            end
        end
    end

    return t.fullname
end

#		/********************************
#		*         CHANGING TYPES	*
#		********************************/

# PORT: type.c superType
@pce function superType(t::PceType, t2::Union{Nothing, PceType})::Nothing
    if isNil(t.supers)
        @assign t supers newObject(GD.ClassChain, t2)
    else
        appendChain(t.supers, t2)
    end
end

# PORT: type.c vectorType
@pce function vectorType(t::PceType, val::BoolObj)::status
    @assign t vector val

    return SUCCEED
end

#		/********************************
#		*            ???		*
#		********************************/

# PORT: type.c isClassType
@pce function isClassType(t::PceType)::status
    return t.kind == NAME_class || t.kind == NAME_object
end

# PORT: type.c SpecialClass
@inline SpecialClass(c)::Bool =
    isAClass(c, GD.ClassFunction) ||
    isAClass(c, GD.ClassHostData)

# PORT: type.c realiseClassType
@pce function realiseClassType(t::PceType)::status
    if t.validate_function == TV_CLASS && onFlag(t.context, F_ISNAME)
        class = getConvertClass(GD.ClassClass, t.context)
        if class !== nothing
            @assign t context class
        else
            return FAIL
        end
    end

    return SUCCEED
end

# PORT: type.c specialisedType
"""
    specialisedType(t1, t2)

`t1` is more specialised than `t2`:

    specialisedType(box, graphical) --> true
    specialisedType(0..4, int)      --> true
"""
@pce function specialisedType(t1::PceType, t2::PceType)::status
    while t1.validate_function == TV_ALIAS
        t1 = PceType(t1.context)
    end
    realiseClassType(t1)

    @label l2
    v2 = t2.validate_function
    if v2 == TV_ALIAS
        t2 = PceType(t2.context)
        @goto l2
    elseif v2 == TV_CLASS
        realiseClassType(t2)
        if t1.validate_function == TV_CLASS && isAClass(t1.context, t2.context)
            return SUCCEED
        end
    elseif v2 == TV_OBJECT
        if t1.validate_function == TV_CLASS && !SpecialClass(t1.context)
            return SUCCEED
        end
    elseif v2 == TV_ANY
        if !(t1.validate_function == TV_CLASS && SpecialClass(t1.context))
            return SUCCEED
        end
    elseif v2 == TV_UNCHECKED
        return SUCCEED
    end

    if t1.validate_function == t2.validate_function && t1.context == t2.context
        return SUCCEED
    end

    v1 = t1.validate_function
    if v1 == TV_NAMEOF
        t1 = GD.TypeName
        @goto l2
    elseif v1 == TV_INTRANGE
        t1 = GD.TypeInt
        @goto l2
    elseif v1 == TV_REALRANGE
        t1 = GD.TypeNum
        @goto l2
    elseif v1 == TV_CHAR
        t1 = GD.TypeInt
        @goto l2
    end

    if notNil(t2.supers)
        @for_cell cell t2.supers begin
            specialisedType(t1, cell.value) && return SUCCEED
        end
    end

    return FAIL
end

# PORT: type.c equalType
@pce function equalType(t1::PceType, t2::PceType)::status
    while t1.kind == NAME_alias
        t1 = PceType(t1.context)
    end
    while t2.kind == NAME_alias
        t2 = PceType(t2.context)
    end

    return t1 == t2
end

# PORT: type.c includesType
"`t1` includes `t2`."
@pce function includesType(t1::PceType, t2::PceType)::status
    while t1.kind == NAME_alias
        t1 = PceType(t1.context)
    end
    while t2.kind == NAME_alias
        t2 = PceType(t2.context)
    end

    if t1 == t2 || (t1.context == t2.context && t1.kind == t2.kind)
        return SUCCEED
    end

    if notNil(t1.supers)
        @for_cell cell t1.supers begin
            includesType(cell.value, t2) && return SUCCEED
        end
    end

    return FAIL
end

# PORT: type.c value_set_type
@pce function value_set_type(
    t::PceType, ctx::PceAny, set::Ref{Union{Nothing, Chain}}
)::Nothing
    ch::Union{Nothing, Chain} = set[]

    if t.kind == NAME_nameOf
        if ch !== nothing
            mergeChain(ch, t.context)
        else
            ch = getCopyChain(t.context)
        end
    elseif t.kind == NAME_class
        if t.context == GD.ClassBool
            if ch !== nothing
                appendChain(ch, ON)
                appendChain(ch, OFF)
            else
                ch = answerObject(GD.ClassChain, ON, OFF)
            end
        end
    elseif t.kind == NAME_value
        if ch !== nothing
            appendChain(ch, t.context)
        else
            ch = answerObject(GD.ClassChain, t.context)
        end
    elseif t.kind == NAME_intRange
        tpl::PceTuple = t.context

        if valInt(tpl.second) - valInt(tpl.first) < 10
            if ch === nothing
                ch = answerObject(GD.ClassChain)
            end
            for n in valInt(tpl.first):valInt(tpl.second)
                appendChain(ch, toInt(n))
            end
        end
    elseif t.kind == NAME_valueSet
        ch2::PceAny = nothing

        if isFunction(t.context)
            ch2 = getForwardReceiverFunctionv(t.context, ctx, 1, PceAny[ctx])
            if ch2 === nothing || !instanceOfObject(ch2, GD.ClassChain)
                ch2 = nothing
            end
        elseif instanceOfObject(t.context, GD.ClassQuoteFunction)
            f = QuoteFunction(t.context).function

            ch2 = getForwardReceiverFunctionv(f, ctx, 1, PceAny[ctx])
            if ch2 === nothing || !instanceOfObject(ch2, GD.ClassChain)
                ch2 = nothing
            end
        else
            ch2 = t.context
        end

        if ch2 !== nothing
            if ch !== nothing
                mergeChain(ch, ch2)
            else
                ch = getCopyChain(ch2)
            end
        end
    elseif t.kind == NAME_alias
        r = Ref{Union{Nothing, Chain}}(ch)
        value_set_type(t.context, ctx, r)
        ch = r[]
    end

    if notNil(t.supers)
        r = Ref{Union{Nothing, Chain}}(ch)
        @for_cell cell t.supers begin
            value_set_type(cell.value, ctx, r)
        end
        ch = r[]
    end

    set[] = ch
end

# PORT: type.c getValueSetType
@pce function getValueSetType(t::PceType, ctx::PceAny)::Union{Nothing, Chain}
    rval = Ref{Union{Nothing, Chain}}(nothing)

    value_set_type(t, ctx, rval)

    return rval[]
end

#		/********************************
#		*   TYPE CHECKING/CONVERSION	*
#		********************************/

# PORT: type.c getTranslateType
@pce function getTranslateType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    rval::PceAny = nothing

    GD.CheckTypeError = CTE_OK

    if isObject(val) && onFlag(val, F_ACTIVE | F_ISHOSTDATA)
        if onFlag(val, F_ISHOSTDATA)
            val = callField(
                PceAny, GD.TheCallbackFunctions.translate::Function, val, t
            )
            val === nothing && return nothing
            validateType(t, val, ctx) && return val
            isFunction(val) || @goto skipf
        end
        # i.e. isFunction(val)
        val = expandFunction(val)
        if val === nothing
            GD.CheckTypeError = CTE_OBTAINER_FAILED
            return nothing
        end
        validateType(t, val, ctx) && return val
    end

    @label skipf
    nesting = S_type.translate_type_nesting
    S_type.translate_type_nesting = nesting + 1
    if nesting > MAX_TYPE_TRANSLATE_NESTING
        errorPce(t, NAME_typeLoop, val)
        return nothing
    end

    rval = callGet(t.translate_function, t, val, ctx)
    rval === nothing || @goto out

    if notNil(t.supers)
        @for_cell cell t.supers begin
            rval = getTranslateType(cell.value, val, ctx)
            rval === nothing || @goto out
        end
    end

    @label out
    S_type.translate_type_nesting -= 1
    return rval
end

# PORT: type.c getCheckType
@pce function getCheckType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    if isDefault(ctx)
        ctx = NIL
    end

    return checkType(val, t, ctx)
end

#		/********************************
#		*        VALIDATE-FUNCTIONS	*
#		********************************/

# PORT: type.c valueType
@pce function valueType(t::PceType, val::PceAny, ctx::PceAny)::status
    return val == t.context
end

# PORT: type.c intType
@pce function intType(t::PceType, val::PceAny, ctx::PceAny)::status
    return isInteger(val)
end

# PORT: type.c numType
@pce function numType(t::PceType, val::PceAny, ctx::PceAny)::status
    return isInteger(val)
end

# PORT: type.c classType
@pce function classType(t::PceType, val::PceAny, ctx::PceAny)::status
    if onFlag(t.context, F_ISNAME)              # isName(), but it *is* an object
        class = getConvertClass(GD.ClassClass, t.context)
        if class !== nothing
            @assign t context class
        else
            return FAIL
        end
    end

    return instanceOfObject(val, t.context)
end

# PORT: type.c objectType
@pce function objectType(t::PceType, val::PceAny, ctx::PceAny)::status
    return isObject(val) && !onFlag(val, F_ACTIVE | F_ISHOSTDATA)
end

# PORT: type.c anyType
@pce function anyType(t::PceType, val::PceAny, ctx::PceAny)::status
    if isObject(val)
        return offFlag(val, F_NOTANY)
    end

    return SUCCEED
end

# PORT: type.c argType
@pce function argType(t::PceType, val::PceAny, ctx::PceAny)::status
    return isFunction(val)
end

# PORT: type.c charType
@pce function charType(t::PceType, val::PceAny, ctx::PceAny)::status
    return isInteger(val) && isCharCode(valInt(val))
end

# PORT: type.c eventIdType
@pce function eventIdType(t::PceType, val::PceAny, ctx::PceAny)::status
    return charType(t, val, ctx) || (isName(val) && eventName(val))
end

# PORT: type.c monoFontType
"`mono_font`: a font of which all characters have the same width, as needed by a terminal."
@pce function monoFontType(t::PceType, val::PceAny, ctx::PceAny)::status
    return instanceOfObject(val, GD.ClassFont) && getFixedWidthFont(val) == ON
end

# PORT: type.c atomicType
@pce function atomicType(t::PceType, val::PceAny, ctx::PceAny)::status
    isInteger(val) && return SUCCEED
    if isObject(val) && onFlag(val, F_ISREAL | F_ISNAME)
        return SUCCEED
    end

    return FAIL
end

# PORT: type.c nameOfType
@pce function nameOfType(t::PceType, val::PceAny, ctx::PceAny)::status
    if isName(val)
        return memberChain(t.context, val)
    end

    return FAIL
end

# PORT: type.c valueSetType
@pce function valueSetType(t::PceType, val::PceAny, ctx::PceAny)::status
    if isFunction(t.context)
        rval::PceAny = getForwardReceiverFunctionv(t.context, ctx, 1, PceAny[ctx])
        if rval !== nothing &&
            instanceOfObject(rval, GD.ClassChain) &&
            memberChain(rval, val)
            return SUCCEED
        end
    elseif instanceOfObject(t.context, GD.ClassQuoteFunction)
        f = QuoteFunction(t.context).function

        rval = getForwardReceiverFunctionv(f, ctx, 1, PceAny[ctx])
        if rval !== nothing &&
            instanceOfObject(rval, GD.ClassChain) &&
            memberChain(rval, val)
            return SUCCEED
        end
    else
        return memberChain(t.context, val)
    end

    return FAIL
end

# PORT: type.c intRangeType
@pce function intRangeType(t::PceType, val::PceAny, ctx::PceAny)::status
    if isInteger(val)
        tp::PceTuple = t.context
        i = valInt(val) % Int32                 # C: `int i`

        if i >= valInt(tp.first) && i <= valInt(tp.second)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: type.c realRangeType
@pce function realRangeType(t::PceType, val::PceAny, ctx::PceAny)::status
    if isNum(val)
        tp::PceTuple = t.context
        low = tp.first
        high = tp.second
        v = valNum(val)

        if (isNil(low) || v >= valNum(low)) && (isNil(high) || v <= valNum(high))
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: type.c memberType
@pce function memberType(t::PceType, val::PceAny, ctx::PceAny)::status
    return validateType(t.context, val, ctx)
end

# PORT: type.c aliasType
@pce function aliasType(t::PceType, val::PceAny, ctx::PceAny)::status
    return validateType(t.context, val, ctx)
end

# PORT: type.c validateType
"NOTE: only alien and unchecked types pass HostData. Anything else will force conversion."
@pce function validateType(t::PceType, val::PceAny, ctx::PceAny)::status
    rval = false
    @label again

    v = t.validate_function
    if v == TV_CLASS
        rval = classType(t, val, ctx)
    elseif v == TV_OBJECT
        rval = objectType(t, val, ctx)
    elseif v == TV_INT
        rval = intType(t, val, ctx)
    elseif v == TV_NUM
        rval = numType(t, val, ctx)
    elseif v == TV_ARG
        rval = argType(t, val, ctx)
    elseif v == TV_VALUE
        rval = valueType(t, val, ctx)
    elseif v == TV_VALUESET
        rval = valueSetType(t, val, ctx)
    elseif v == TV_UNCHECKED
        return SUCCEED
    elseif v == TV_ANY
        rval = anyType(t, val, ctx)
    elseif v == TV_ALIEN
        return SUCCEED
    elseif v == TV_NAMEOF
        rval = nameOfType(t, val, ctx)
    elseif v == TV_INTRANGE
        rval = intRangeType(t, val, ctx)
    elseif v == TV_REALRANGE
        rval = realRangeType(t, val, ctx)
    elseif v == TV_MEMBER
        rval = memberType(t, val, ctx)
    elseif v == TV_COMPOUND
        rval = FAIL
    elseif v == TV_ALIAS
        if isNil(t.supers)
            t = PceType(t.context)
            @goto again
        else
            rval = aliasType(t, val, ctx)
        end
    elseif v == TV_CHAR
        rval = charType(t, val, ctx)
    elseif v == TV_EVENTID
        rval = eventIdType(t, val, ctx)
    elseif v == TV_ATOMIC
        rval = atomicType(t, val, ctx)
    elseif v == TV_MONOFONT
        rval = monoFontType(t, val, ctx)
    else
        return sysPce(
            "%s: Invalid type.  Kind is %s, validate = 0x%x", pp(t), pp(t.kind), v
        )
    end

    rval && return rval

    if notNil(t.supers)
        @for_cell cell t.supers begin
            validateType(cell.value, val, ctx) && return SUCCEED
        end
    end

    return FAIL
end

#		/********************************
#		*        CONVERT-FUNCTIONS	*
#		********************************/

# PORT: type.c getFailType
@pce function getFailType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    return nothing
end

# PORT: type.c getIntType
@pce function getIntType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    return toInteger(val)
end

# PORT: type.c getNumType
@pce function getNumType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    return convertToNum(val)
end

# PORT: type.c charpToChar
"The character `s` describes: one character, `\\n` and the like, `^X` or `\\C-x`; -1 if none. `s` ends at its length."
@pce function charpToChar(s::Vector{charA})::Int
    at(i::Int)::Char = i < length(s) ? Char(s[i + 1]) : '\0'
    toupper(c::Char)::Int = 'a' <= c <= 'z' ? Int(c) - 32 : Int(c)

    if at(0) != '\0' && at(1) == '\0'
        return Int(s[1] % Int8)    # a `char`, which is signed
    end

    if at(0) == '\\' && at(2) == '\0'
        c = at(1)
        if c == 'n'
            return Int('\n')
        elseif c == 't'
            return Int('\t')
        elseif c == 'f'
            return Int('\f')
        elseif c == 'b'
            return Int('\b')
        elseif c == 'r'
            return Int('\r')
        elseif c == '\\'
            return Int('\\')
        else
            return -1
        end
    elseif at(0) == '^' && at(1) != '\0' && at(2) == '\0'
        return toupper(at(1)) - Int('@')
    elseif at(0) == '\\' && at(1) == 'C' && at(2) == '-' && at(4) == '\0'
        return toupper(at(3)) - Int('@')
    end

    return -1
end

# PORT: type.c getCharType
@pce function getCharType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    if instanceOfObject(val, GD.ClassCharArray)
        ca::CharArray = val
        s::PceString = ca.data

        if s.s_size == 1
            return toInt(str_fetch(s, 0))
        end
        if isstrA(s)
            c = charpToChar(charA[str_fetch(s, i) for i in 0:(s.s_size - 1)])
            c >= 0 && return toInt(c)
        end
    else
        i = toInteger(val)

        if i !== nothing && isCharCode(valInt(i))
            return i
        end
    end

    return nothing
end

# PORT: type.c getEventIdType
@pce function getEventIdType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    if instanceOfObject(val, GD.ClassEvent)
        return getIdEvent(val)
    end

    rval::PceAny = getCharType(t, val, ctx)
    rval === nothing || return rval

    rval = toName(val)
    rval === nothing && return nothing
    if eventName(rval)
        return rval
    end

    return nothing
end

# PORT: type.c getMonoFontType
@pce function getMonoFontType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    f::Union{Nothing, FontObj} = if instanceOfObject(val, GD.ClassFont)
        val
    else
        getTranslateType(nameToType(NAME_font), val, ctx)
    end

    if f !== nothing && getFixedWidthFont(f) == ON
        return f
    end

    return nothing
end

# PORT: type.c getAtomicType
@pce function getAtomicType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    rval::PceAny = toInteger(val)
    rval === nothing || return rval
    rval = toReal(val)
    rval === nothing || return rval
    rval = toName(val)
    rval === nothing || return rval

    return nothing
end

# PORT: type.c getClassType
@pce function getClassType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    context = t.context

    if isName(context)
        context = getConvertClass(GD.ClassClass, t.context)
        if context !== nothing
            @assign t context context
        else
            errorPce(t, NAME_unresolvedType)
            return nothing
        end
    end
    class::Class = context

    realiseClass(class)
    if isDefault(class.convert_method)
        m = getGetMethodClass(class, NAME_convert)
        if m !== nothing
            @assign class convert_method m
            setDFlag(m, D_TYPENOWARN)
        end
    end

    if notNil(class.convert_method)
        rval::PceAny = getGetGetMethod(class.convert_method, ctx, 1, PceAny[val])

        if rval !== nothing
            instanceOfObject(rval, class) && return rval

            return checkType(rval, nameToType(class.name), NIL)
        end
    end

    return nothing
end

# PORT: type.c getValueType
@pce function getValueType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    obj::PceAny = getConvertObject(ctx, val)

    if obj !== nothing && valueType(t, obj, ctx)
        return obj
    end

    return nothing
end

# PORT: type.c convertValueSetType
@pce function convertValueSetType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    obj::PceAny = getConvertObject(ctx, val)

    if obj !== nothing && valueSetType(t, obj, ctx)
        return obj
    end

    return nothing
end

# PORT: type.c getNameOfType
@pce function getNameOfType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    name = getClassType(GD.TypeName, val, ctx)

    if name !== nothing && nameOfType(t, name, ctx)
        return name
    end

    return nothing
end

# PORT: type.c getIntRangeType
@pce function getIntRangeType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    i = getIntType(t, val, ctx)

    if i !== nothing && intRangeType(t, i, ctx)
        return i
    end

    return nothing
end

# PORT: type.c getRealRangeType
@pce function getRealRangeType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    n::Num = convertToNum(val)

    if n !== nothing && realRangeType(t, n, ctx)
        return n
    end

    return nothing
end

# PORT: type.c getMemberType
"""
This method should just call `get(ctx, NAME_member, EAV)`; but this is not possible as this might give typing errors.
"""
@pce function getMemberType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    isObject(ctx) || return nothing
    m::PceAny = getGetMethodClass(classOfObject(ctx), NAME_member)
    m !== nothing && instanceOfObject(m, GD.ClassGetMethod) || return nothing
    at = getArgumentTypeMethod(m, ONE)
    at === nothing && return nothing
    a::PceAny = checkType(val, at, NIL)
    a === nothing && return nothing

    return getGetGetMethod(m, ctx, 1, PceAny[a])
end

# PORT: type.c getAliasType
@pce function getAliasType(t::PceType, val::PceAny, ctx::PceAny)::PceAny
    return getTranslateType(t.context, val, ctx)
end

# PORT: type.c kindType
@pce function kindType(t::PceType, kind::Name)::status
    if equalName(kind, NAME_class)
        t.validate_function = TV_CLASS
        t.translate_function = GetFunc(getClassType)
    elseif equalName(kind, NAME_object)
        t.validate_function = TV_OBJECT
        t.translate_function = GetFunc(getClassType)
    elseif equalName(kind, NAME_int)
        t.validate_function = TV_INT
        t.translate_function = GetFunc(getIntType)
    elseif equalName(kind, NAME_num)
        t.validate_function = TV_NUM
        t.translate_function = GetFunc(getNumType)
    elseif equalName(kind, NAME_arg)
        t.validate_function = TV_ARG
        t.translate_function = GetFunc(getFailType)
    elseif equalName(kind, NAME_value)
        t.validate_function = TV_VALUE
        t.translate_function = GetFunc(getValueType)
    elseif equalName(kind, NAME_valueSet)
        t.validate_function = TV_VALUESET
        t.translate_function = GetFunc(convertValueSetType)
    elseif equalName(kind, NAME_unchecked)
        t.validate_function = TV_UNCHECKED
        t.translate_function = GetFunc(getFailType)
    elseif equalName(kind, NAME_any)
        t.validate_function = TV_ANY
        t.translate_function = GetFunc(getFailType)
    elseif equalName(kind, NAME_alien)
        t.validate_function = TV_ALIEN
        t.translate_function = GetFunc(getFailType)
    elseif equalName(kind, NAME_nameOf)
        t.validate_function = TV_NAMEOF
        t.translate_function = GetFunc(getNameOfType)
    elseif equalName(kind, NAME_intRange)
        t.validate_function = TV_INTRANGE
        t.translate_function = GetFunc(getIntRangeType)
    elseif equalName(kind, NAME_realRange)
        t.validate_function = TV_REALRANGE
        t.translate_function = GetFunc(getRealRangeType)
    elseif equalName(kind, NAME_member)
        t.validate_function = TV_MEMBER
        t.translate_function = GetFunc(getMemberType)
    elseif equalName(kind, NAME_compound)
        t.validate_function = TV_COMPOUND
        t.translate_function = GetFunc(getFailType)
    elseif equalName(kind, NAME_alias)
        t.validate_function = TV_ALIAS
        t.translate_function = GetFunc(getAliasType)
    elseif equalName(kind, NAME_char)
        t.validate_function = TV_CHAR
        t.translate_function = GetFunc(getCharType)
    elseif equalName(kind, NAME_eventId)
        t.validate_function = TV_EVENTID
        t.translate_function = GetFunc(getEventIdType)
    elseif equalName(kind, NAME_atomic)
        t.validate_function = TV_ATOMIC
        t.translate_function = GetFunc(getAtomicType)
    elseif equalName(kind, NAME_monoFont)
        t.validate_function = TV_MONOFONT
        t.translate_function = GetFunc(getMonoFontType)
    else
        return errorPce(t, NAME_noTypeKind, kind)
    end

    @assign t kind kind
    return SUCCEED
end

#		 /*******************************
#		 *	 CLASS DECLARATION	*
#		 *******************************/

# PORT: type.c T_initialise as T_initialise_type
const T_initialise_type = [
    "name=name", "kind=[name]", "context=[any]", "supers=[chain*]"
]
# PORT: type.c T_validate as T_validate_type
const T_validate_type = ["unchecked", "[object]*"]
# PORT: type.c T_valueAunchecked_contextADobjectDN as T_valueAunchecked_contextADobjectDN_type
const T_valueAunchecked_contextADobjectDN_type = [
    "value=unchecked", "context=[object]*"
]

# PORT: type.c var_type
const var_type = vardecl[
    SV(
        NAME_kind, "name", IV_GET | IV_STORE, kindType,
        NAME_check, "Type of type"
    ),
    IV(NAME_fullname, "name", IV_GET, NAME_name, "Symbolic name for this type"),
    IV(NAME_argumentName, "name*", IV_GET, NAME_argument, "Name of the argument"),
    IV(NAME_supers, "chain*", IV_GET, NAME_components, "Super-types"),
    IV(
        NAME_context, "any", IV_GET,
        NAME_check, "Context for check- and convert functions"
    ),
    IV(
        NAME_vector, "bool", IV_GET,
        NAME_argument, "Methods: variable number of arguments"
    ),
    IV(
        NAME_validateFunction, "alien:SendFunc", IV_NONE,
        NAME_internal, "C-function to check this type"
    ),
    IV(
        NAME_translateFunction, "alien:Func", IV_NONE,
        NAME_internal, "C-function to convert to this"
    )
]

# PORT: type.c send_type
const send_type = senddecl[
    SM(
        NAME_initialise, 4, T_initialise_type, initialiseType,
        DEFAULT, "Create type from name, kind, context and supers"
    ),
    SM(
        NAME_validate, 2, T_validate_type, validateType,
        NAME_check, "Validate argument is of this type"
    ),
    SM(NAME_equal, 1, "type", equalType, NAME_compare, "Test if both types are the same"),
    SM(NAME_includes, 1, "type", includesType, NAME_meta, "Type includes its argument"),
    SM(
        NAME_specialised, 1, "type", specialisedType,
        NAME_meta, "Test if argument is a specialised type"
    )
]

# PORT: type.c get_type
const get_type = getdecl[
    GM(
        NAME_check, 2, "unchecked", T_valueAunchecked_contextADobjectDN_type, getCheckType,
        NAME_check, "Validate and translate if necessary"
    ),
    GM(
        NAME_convert, 1, "type", "name", getConvertType,
        NAME_check, "Convert symbolic type-name"
    ),
    GM(
        NAME_translate, 2, "unchecked", T_valueAunchecked_contextADobjectDN_type,
        getTranslateType, NAME_check, "Translate argument given context"
    ),
    GM(
        NAME_copy, 1, "type", "name", getCopyType,
        NAME_copy, "Get a copy of a type with a different name"
    ),
    GM(
        NAME_valueSet, 1, "chain", "[object]*", getValueSetType,
        NAME_meta, "Chain with values that satisfy this type"
    ),
    GM(
        NAME_name, 0, "name", nothing, getNameType,
        NAME_name, "Name without argument specification"
    ),
    GM(
        NAME_lookup, 1, "type", "name", getLookupType,
        NAME_oms, "Lookup type in type-database"
    )
]

# PORT: type.c rc_type
const rc_type = nothing

# PORT: type.c type_termnames
const type_termnames = Name[NAME_name, NAME_kind, NAME_context, NAME_supers]

# PORT: type.c type_decls
const type_decls = ClassDecl(var_type, send_type, get_type, rc_type, 4, type_termnames)

# PORT: type.c makeClassType
@pce function makeClassType(class::Class)::status
    declareClass(class, type_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadType), SendFunc(storeType))
    cloneStyleClass(class, NAME_none)

    return SUCCEED
end

#		/********************************
#		*         CREATING TYPES	*
#		********************************/

# PORT: type.c createClassType
@pce function createClassType(name::Name)::PceType
    type = getMemberHashTable(GD.TypeTable, name)

    if type !== nothing
        return type
    else
        return createType(name, NAME_class, GD.inBoot ? typeClass(name) : name)
    end
end

#		/********************************
#		*           CONVERSION		*
#		********************************/

# Type syntax:
#
#	Type		::= SingleType
#			  | SingleType '...'
#			  | 'alien:' Ctype
#	SingleType	::= PrimType
#			  | SingleType '*'
#			  | '[' SingleType ']'
#			  | SingleType '|' SingleType
#	SingleType	::= 'int'
#			  | 'any'
#			  | 'unchecked'
#			  | ClassName
#			  | Int '...' Int
#			  | Int '..'
#			  | '..' Int
#			  | Float '...' Float
#			  | Float '..'
#			  | '..' Float
#			  | {Atom, ...}

# PORT: type.c str_part
"""
The text of a type while it is parsed. `start` and `end_` (C: `end`) are positions in `text`, from 0; `end_` is the
last character, `start - 1` or less if nothing is left.
"""
mutable struct str_part
    start::Int
    end_::Int
    const text::Vector{Char}
end
str_part() = str_part(0, -1, Char[])
# PORT: type.c StrPart
const StrPart = str_part

# C reads and writes through `wchar_t *`; these are the same accesses by position. Outside of the text there is EOS.
@inline function part_fetch(s::StrPart, i::Int)::Char
    return 0 <= i < length(s.text) ? s.text[i + 1] : '\0'
end
@inline function part_eos(s::StrPart, i::Int)::Nothing
    if 0 <= i < length(s.text)
        s.text[i + 1] = '\0'
    end
    return nothing
end
"The text from position `i` to the next EOS (C passes the pointer `s->start`)."
function part_text(s::StrPart, i::Int)::Vector{charW}
    j = i
    while part_fetch(s, j) != '\0'
        j += 1
    end
    return charW[s.text[k + 1] for k in i:(j - 1)]
end
"C's `wcschr(&text[i], c)`."
function part_chr(s::StrPart, i::Int, c::Char)::Union{Nothing, Int}
    while part_fetch(s, i) != '\0'
        part_fetch(s, i) == c && return i
        i += 1
    end
    return nothing
end
"C's `wcstol(&text[i], &e, 10)`: the number and `e`, which is `i` if there is none."
function part_tol(s::StrPart, i::Int)::Tuple{Int, Int}
    e = i
    while iswspace(Int(part_fetch(s, e)))
        e += 1
    end
    neg = part_fetch(s, e) == '-'
    if neg || part_fetch(s, e) == '+'
        e += 1
    end
    isdigit(part_fetch(s, e)) || return (0, i)
    v = Int128(0)
    while isdigit(part_fetch(s, e))
        v = min(10v + (part_fetch(s, e) - '0'), Int128(typemax(Int)) + 1)
        e += 1
    end
    return (Int(clamp(neg ? -v : v, typemin(Int), typemax(Int))), e)
end

# PORT: type.c strip_string
@pce function strip_string(s::StrPart)::Nothing
    while part_fetch(s, s.start) == ' '
        s.start += 1
    end
    while s.end_ >= s.start && part_fetch(s, s.end_) == ' '
        part_eos(s, s.end_)
        s.end_ -= 1
    end
end

# PORT: type.c init_string
@pce function init_string(s::StrPart, t::PceString)::status
    if t.s_size >= LINESIZE
        return FAIL
    end

    resize!(s.text, t.s_size)
    for i in 0:(t.s_size - 1)
        s.text[i + 1] = Char(str_fetch(t, i))
    end

    s.start = 0
    s.end_ = t.s_size - 1
    strip_string(s)

    return SUCCEED
end

# PORT: type.c suffix_string
"""
Check whether `s` has suffix `suff` and something non-blank before the suffix. If so, delete the suffix and trailing
blanks.
"""
@pce function suffix_string(s::StrPart, suff::String)::Bool
    ts = lastindex(suff)
    es = s.end_

    while suff[ts] == part_fetch(s, es)
        if ts == 1
            es -= 1
            while es >= s.start && part_fetch(s, es) == ' '
                es -= 1
            end

            if es >= s.start
                s.end_ = es
                part_eos(s, es + 1)

                return true
            else
                return false
            end
        end
        ts -= 1
        es -= 1
    end

    return false
end

# PORT: type.c prefix_string
@pce function prefix_string(s::StrPart, prefix::String)::Bool
    q = s.start

    for pref in prefix
        pref == part_fetch(s, q) || return false
        q += 1
    end

    s.start = q
    strip_string(s)
    return true
end

# PORT: type.c name_of_type
@pce function name_of_type(str::StrPart)::Union{Nothing, PceType}
    if part_fetch(str, str.start) == '{' && part_fetch(str, str.end_) == '}'
        type::PceType = newObject(
            GD.ClassType, WCToName(part_text(str, str.start), -1),
            NAME_nameOf, newObject(GD.ClassChain)
        )

        str.start += 1
        strip_string(str)
        while str.start < str.end_
            s = str.start
            while s < str.end_ && part_fetch(str, s) != ','
                s += 1
            end
            e = s - 1
            while e > str.start && part_fetch(str, e) == ' '
                e -= 1
            end
            part_eos(str, e + 1)
            appendChain(type.context, WCToName(part_text(str, str.start), -1))
            str.start = s + 1
            strip_string(str)
        end

        return type
    end

    return nothing
end

# PORT: type.c int_range_type
@pce function int_range_type(str::StrPart)::Union{Nothing, PceType}
    e = str.start
    if part_fetch(str, e) == '.'
        low = PCE_MIN_INT
    else
        low, e = part_tol(str, str.start)
        e == str.start && return nothing
    end

    while part_fetch(str, e) == ' '
        e += 1
    end
    if part_fetch(str, e) != '.' || part_fetch(str, e + 1) != '.'
        return nothing
    end
    e += 2
    if e == str.end_ + 1
        high = PCE_MAX_INT
    else
        high, e2 = part_tol(str, e)
        e2 == str.end_ + 1 || return nothing
    end
    type::PceType = newObject(
        GD.ClassType, WCToName(part_text(str, str.start), -1), NAME_intRange
    )

    @assign type context newObject(GD.ClassTuple, toInt(low), toInt(high))

    return type
end

# PORT: type.c real_range_type
@pce function real_range_type(str::StrPart)::Union{Nothing, PceType}
    l::Num = NIL
    h::Num = NIL
    end_ = Ref{Int}(0)

    # the positions of a StrPart count from 0, those of cwcstod() from 1
    low = cwcstod(str.text, str.start + 1, end_)
    e0 = end_[] - 1
    e = e0
    while part_fetch(str, e) == ' '
        e += 1
    end
    if part_fetch(str, e) != '.' || part_fetch(str, e + 1) != '.'
        return nothing
    end
    e += 2
    high = cwcstod(str.text, e + 1, end_)
    e2 = end_[] - 1
    e2 == str.end_ + 1 || return nothing
    if e2 == e && e0 == str.start
        return nothing                          # no high nor low
    end

    type::PceType = newObject(
        GD.ClassType, WCToName(part_text(str, str.start), -1), NAME_realRange
    )
    if e2 > e
        h = toNum(high)
    end
    if e0 > str.start
        l = toNum(low)
    end
    @assign type context newObject(GD.ClassTuple, l, h)

    return type
end

# PORT: type.c disjunctive_type
@pce function disjunctive_type(str::StrPart)::Union{Nothing, PceType}
    s = part_chr(str, str.start, '|')
    if s !== nothing
        name::Name = WCToName(part_text(str, str.start), -1)

        part_eos(str, s)
        type = WCtoType(part_text(str, str.start))
        type === nothing && return nothing
        type = getCopyType(type, name)
        type === nothing && return nothing
        s += 1
        while s < str.end_ && (e = part_chr(str, s, '|')) !== nothing
            part_eos(str, e)
            superType(type, WCtoType(part_text(str, s)))
            s = e + 1
        end
        if s < str.end_
            superType(type, WCtoType(part_text(str, s)))
        end

        return type
    end

    return nothing
end

# PORT: type.c kind_type
@pce function kind_type(str::StrPart)::Union{Nothing, PceType}
    iscsym(Int(part_fetch(str, str.start))) || return nothing
    s = str.start
    while iscsym(Int(part_fetch(str, s)))
        s += 1
    end
    e = s
    while part_fetch(str, e) in (' ', '\t')     # isblank()
        e += 1
    end
    part_fetch(str, e) == ':' || return nothing

    name::Name = WCToName(part_text(str, str.start), -1)
    part_eos(str, s)
    kind::Name = WCToName(part_text(str, str.start), -1)
    str.start = e + 1
    strip_string(str)

    obj = newObject(GD.ClassType, name, kind)
    obj === nothing && return nothing
    type::PceType = obj

    if kind == NAME_alien
        @assign type context WCToName(part_text(str, str.start), -1)
    elseif kind == NAME_member
        @assign type context WCtoType(part_text(str, str.start))
    else
        errorPce(type, NAME_noTypeKind, kind)
        return nothing
    end

    return type
end

# PORT: type.c named_type
@pce function named_type(str::StrPart)::Union{Nothing, PceType}
    iscsym(Int(part_fetch(str, str.start))) || return nothing

    s = str.start
    while iscsym(Int(part_fetch(str, s)))
        s += 1
    end
    e = s
    while iswspace(Int(part_fetch(str, e)))
        e += 1
    end
    part_fetch(str, e) == '=' || return nothing

    name::Name = WCToName(part_text(str, str.start), -1)
    part_eos(str, s)
    argname::Name = WCToName(part_text(str, str.start), -1)
    str.start = e + 1
    strip_string(str)

    obj = WCtoType(part_text(str, str.start))
    obj === nothing && return nothing
    type::PceType = obj
    obj = newObject(GD.ClassType, name, NAME_alias, type)
    obj === nothing && return nothing
    rval::PceType = obj
    @assign rval vector type.vector
    @assign rval argument_name argname

    return rval
end

# PORT: type.c nameToType
@pce function nameToType(name::Name)::Union{Nothing, PceType}
    str = str_part()

    type::Union{Nothing, PceType} = getMemberHashTable(GD.TypeTable, name)
    type === nothing || return type

    init_string(str, name.data) || return nothing

    type = named_type(str)
    type === nothing || return type

    if prefix_string(str, "alien:")
        type = newObject(GD.ClassType, name, NAME_alien)
        type === nothing && return nothing
        @assign type context WCToName(part_text(str, str.start), -1)

        return type
    end

    if suffix_string(str, "...")                # SimpleType ...
        sn::Name = WCToName(part_text(str, str.start), -1)
        st = nameToType(sn)

        if st !== nothing
            t2 = getCopyType(st, name)

            vectorType(t2, ON)
            return t2
        end
    else
        arg = def = var = 0
        och = -1
        changed = 0

        while och != changed
            och = changed

            if suffix_string(str, "*")
                var += 1
                changed += 1
            elseif suffix_string(str, "?")
                arg += 1
                changed += 1
            elseif part_fetch(str, str.start) == '[' && part_fetch(str, str.end_) == ']'
                str.start += 1
                part_eos(str, str.end_)
                str.end_ -= 1
                strip_string(str)
                def += 1
                changed += 1
            end
        end

        if changed != 0
            sn = WCToName(part_text(str, str.start), -1)
            st = nameToType(sn)

            if st !== nothing
                t2 = getCopyType(st, name)

                var != 0 && superType(t2, GD.TypeNil)
                def != 0 && superType(t2, GD.TypeDefault)
                arg != 0 && superType(t2, GD.TypeArg)

                return t2
            end
        else
            type = name_of_type(str)
            type === nothing || return type

            c0 = part_fetch(str, str.start)
            c1 = part_fetch(str, str.end_)
            if (isdigit(c0) || c0 == '.' || c0 == '-') && (isdigit(c1) || c1 == '.')
                type = int_range_type(str)
                type === nothing || return type
                type = real_range_type(str)
                type === nothing || return type
            end

            type = disjunctive_type(str)
            type === nothing || return type

            type = kind_type(str)
            type === nothing || return type

            return createClassType(WCToName(part_text(str, str.start), -1))
        end
    end

    errorPce(name, NAME_badTypeSyntax)
    return nothing
end

#		/********************************
#		*             RESET		*
#		********************************/

# PORT: type.c resetTypes
@pce function resetTypes()::Nothing
    S_type.translate_type_nesting = 0
end

#		/********************************
#		*        INITIALISATION		*
#		********************************/

# PORT: type.c built_in_type
"A type `initTypes` makes; `global_` (C: `Type *global`) is the field of `GD` that takes it."
struct built_in_type
    global_::Union{Nothing, Symbol}
    name::Name
    kind::Name
    context::PceAny
end

# PORT: type.c built_in_types
const built_in_types = built_in_type[
    built_in_type(:TypeUnchecked, NAME_unchecked, NAME_unchecked, NIL),
    built_in_type(:TypeAlien, NAME_alien, NAME_alien, NIL),
    built_in_type(:TypeAny, NAME_any, NAME_any, NIL),
    built_in_type(:TypeNil, NAME_nil, NAME_value, NIL),
    built_in_type(:TypeDefault, NAME_default, NAME_value, DEFAULT),
    built_in_type(:TypeArg, NAME_arg, NAME_arg, NIL),
    built_in_type(:TypeInt, NAME_int, NAME_int, NIL),
    built_in_type(:TypeNum, NAME_num, NAME_num, NIL),
    built_in_type(:TypeChar, NAME_char, NAME_char, NIL),
    built_in_type(:TypeEventId, NAME_eventId, NAME_eventId, NIL),
    built_in_type(:TypeAtomic, NAME_atomic, NAME_atomic, NIL),
    built_in_type(:TypeMonoFont, NAME_monoFont, NAME_monoFont, NIL),
    built_in_type(nothing, NAME_none, NAME_none, NIL)
]

# PORT: type.c bootType
"`classp` and `typep` (C: `Class *`, `Type *`) are the fields of `GD` that take the class and its type."
@pce function bootType(name::Name, classp::Symbol, typep::Union{Nothing, Symbol})::Nothing
    class = typeClass(name)
    setproperty!(GD, classp, class)

    if typep !== nothing
        setproperty!(GD, typep, createType(name, NAME_class, class))
    else
        createType(name, NAME_class, class)
    end
end

# PORT: type.c initTypes
@pce function initTypes()::Nothing
    GD.TypeTable = createHashTable(toInt(256), NAME_none)

    GD.ClassClass = typeClass(NAME_class)
    GD.ClassClass.class = GD.ClassClass
    GD.ClassType = typeClass(NAME_type)
    GD.ClassObject = typeClass(NAME_object)
    GD.ClassConstant = typeClass(NAME_constant)
    GD.ClassBool = typeClass(NAME_bool)

    Constant(NIL).class = Constant(DEFAULT).class = GD.ClassConstant
    BoolObj(ON).class = BoolObj(OFF).class = GD.ClassBool

    GD.TypeClass = createType(NAME_class, NAME_class, GD.ClassClass)
    GD.TypeType = createType(NAME_type, NAME_class, GD.ClassType)
    GD.TypeObject = createType(NAME_object, NAME_object, GD.ClassObject)
    GD.TypeBool = createType(NAME_bool, NAME_class, GD.ClassBool)
    GD.TypeConstant = createType(NAME_constant, NAME_class, GD.ClassConstant)

    bootType(NAME_charArray, :ClassCharArray, :TypeCharArray)
    bootType(NAME_name, :ClassName, :TypeName)
    bootType(NAME_var, :ClassVar, :TypeVar)
    bootType(NAME_variable, :ClassObjOfVariable, nothing)
    bootType(NAME_vector, :ClassVector, :TypeVector)
    bootType(NAME_method, :ClassMethod, nothing)
    bootType(NAME_getMethod, :ClassGetMethod, nothing)
    bootType(NAME_sendMethod, :ClassSendMethod, nothing)
    bootType(NAME_hashTable, :ClassHashTable, nothing)
    bootType(NAME_chain, :ClassChain, :TypeChain)
    bootType(NAME_function, :ClassFunction, :TypeFunction)
    bootType(NAME_graphical, :ClassGraphical, :TypeGraphical)
    bootType(NAME_real, :ClassReal, :TypeReal)

    for i in built_in_types
        i.global_ === nothing && break
        setproperty!(GD, i.global_, createType(i.name, i.kind, i.context))
    end
end

# PORT: type.c defineType
@pce function defineType(name::String, def::String)::Union{Nothing, PceType}
    t = CtoType(def)

    return getCopyType(t, CtoName(name))
end

#		 /*******************************
#		 *    DIRECT CALLING SUPPORT	*
#		 *******************************/

# This series of functions is exported from the XPCE shared object/DLL. They are added to the interface to facilitate
# direct calling. I.e. calls from the host directly back into the host because the method called is defined in the
# host-language. Their C type `int` is a truth value here: they return `Bool`.

# PORT: type.c pceIncludesType
"""
    pceIncludesType(t, super)

`super` is more specialised than `t`:

    pceIncludesType(graphical, box) --> true
    pceIncludesType(int, 0..4)      --> true
"""
@pce function pceIncludesType(t::PceType, super::PceType)::Bool
    return specialisedType(super, t)
end

# PORT: type.c pceIncludesHostDataType
@pce function pceIncludesHostDataType(t::PceType, cl::Class)::Bool
    @label l1

    v = t.validate_function
    if v == TV_ALIAS
        t = PceType(t.context)
        @goto l1
    elseif v == TV_UNCHECKED
        return SUCCEED
    elseif v == TV_CLASS
        realiseClassType(t)
        isAClass(cl, t.context) && return SUCCEED
    end

    if notNil(t.supers)
        @for_cell cell t.supers begin
            pceIncludesHostDataType(cell.value, cl) && return SUCCEED
        end
    end

    return FAIL
end

# PORT: type.c pceCheckType
@pce function pceCheckType(g::PceGoal, t::PceType, val::PceAny)::PceAny
    validateType(t, val, g.receiver) && return val

    rval = getTranslateType(t, val, g.receiver)
    rval === nothing || return rval

    if GD.CheckTypeError == CTE_OBTAINER_FAILED
        pceSetErrorGoal(g, PCE_ERR_FUNCTION_FAILED, val)
    end

    return nothing
end

# PORT: type.c pceCheckIntType
@pce function pceCheckIntType(t::PceType, val::Int)::Bool
    return validateType(t, toInt(val), NIL)
end

# PORT: type.c pceCheckNameType
"""
This is the hard one, as there is no way to create a temporary name in XPCE, and we want to avoid creating a permanent
one. In many cases this is not required too, and we just want to know the type accepts a name.
"""
@pce function pceCheckNameType(t::PceType, s::String)::Bool
    rval = false
    @label again

    v = t.validate_function
    if v == TV_CLASS
        if onFlag(t.context, F_ISNAME)          # isName()
            class = getConvertClass(GD.ClassClass, t.context)
            if class !== nothing
                @assign t context class
            else
                return FAIL
            end
        end

        rval = isAClass(GD.ClassName, t.context)
    elseif v in (TV_OBJECT, TV_ANY, TV_ALIEN, TV_UNCHECKED, TV_ATOMIC)
        return SUCCEED
    elseif v in (
        TV_MEMBER, TV_COMPOUND, TV_INT, TV_INTRANGE, TV_ARG, TV_REALRANGE, TV_CHAR,
        TV_MONOFONT
    )
        # not a name; the super-types are tried below
    elseif v == TV_VALUE
        if isName(t.context) && streq(s, strName(t.context))
            return SUCCEED
        end
    elseif v == TV_VALUESET || v == TV_NAMEOF
        ch = getValueSetType(t, NIL)

        if ch !== nothing
            @for_cell cell ch begin
                if isName(cell.value) && streq(s, strName(cell.value))
                    return SUCCEED
                end
            end
        end
    elseif v == TV_ALIAS
        if isNil(t.supers)
            t = PceType(t.context)
            @goto again
        else
            rval = pceCheckNameType(t.context, s)
        end
    elseif v == TV_EVENTID
        eventName(CtoName(s)) && return SUCCEED
    else
        return sysPce("%s: Invalid type.  Kind is %s, validate = %d", pp(t), pp(t.kind), v)
    end

    rval && return rval

    if notNil(t.supers)
        @for_cell cell t.supers begin
            pceCheckNameType(cell.value, s) && return SUCCEED
        end
    end

    return FAIL
end

# PORT: type.c pceCheckFloatType
@pce function pceCheckFloatType(t::PceType, f::Float64)::Bool
    tmp = S_type.tmp

    if tmp === nothing
        tmp = PceReal(newObject(GD.ClassReal, ZERO))
        S_type.tmp = tmp
        lockObj(tmp)
    end

    validateType(t, toNum(f), NIL) && return true

    setReal(tmp, f)

    return validateType(t, tmp, NIL)
end
