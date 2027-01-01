# UPSTREAM: swipl-devel packages/xpce/src/adt/number.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class number: an integer that can be changed.

# PORT: number.c CtoNumber
@pce function CtoNumber(i::Int)::PceNumber
    n::PceNumber = answerObject(GD.ClassNumber, ZERO)

    n.value = i
    return n
end

# PORT: number.c valArg
@pce function valArg(i::PceAny)::Int
    if isInteger(i)
        return valInt(i)
    else
        n::PceNumber = i
        return n.value
    end
end

# PORT: number.c initialiseNumber
@pce function initialiseNumber(n::PceNumber, i::PceAny)::status
    n.value = valArg(i)

    return SUCCEED
end

# PORT: number.c getCopyNumber
@pce function getCopyNumber(n::PceNumber)::PceNumber
    n2::PceNumber = answerObject(GD.ClassNumber, ZERO)

    n2.value = n.value
    return n2
end

# PORT: number.c storeNumber
@pce function storeNumber(n::PceNumber, file::FileObj)::status
    @TRY storeSlotsObject(n, file)

    return storeWordFile(file, n.value)
end

# PORT: number.c loadNumber
@pce function loadNumber(n::PceNumber, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(n, fd, def)
    if GD.restoreVersion >= 16
        n.value = loadWord(fd)
    end
    return SUCCEED
end

# PORT: number.c convertOldSlotNumber
@pce function convertOldSlotNumber(n::PceNumber, name::Name, value::PceAny)::status
    if name == NAME_value && isInteger(value)
        n.value = valInt(value)
        return SUCCEED
    end

    return FAIL
end

# PORT: number.c getConvertNumber
@pce function getConvertNumber(class::Class, obj::PceAny)::Union{Nothing, PceNumber}
    i = toInteger(obj)
    i === nothing && return nothing
    return answerObject(GD.ClassNumber, i)
end

# PORT: number.c getPrintNameNumber
@pce function getPrintNameNumber(n::PceNumber)::StringObj
    return CtoString(string(n.value))
end

# PORT: number.c getCompareNumber
@pce function getCompareNumber(n::PceNumber, i::PceAny)::Name
    if isInteger(i)
        v = valInt(i)
    elseif instanceOfObject(i, GD.ClassNumber)
        n2::PceNumber = i
        v = n2.value
    else
        va = valReal(i)
        vm = Float64(n.value)

        return if vm > va
            NAME_larger
        elseif vm < va
            NAME_smaller
        else
            NAME_equal
        end
    end

    if n.value > v
        return NAME_larger
    end
    if n.value < v
        return NAME_smaller
    end
    return NAME_equal
end

# PORT: number.c equalNumber
@pce function equalNumber(n::PceNumber, i::PceAny)::status
    if getCompareNumber(n, i) == NAME_equal
        return SUCCEED
    end
    return FAIL
end

# PORT: number.c notEqualNumber
@pce function notEqualNumber(n::PceNumber, i::PceAny)::status
    if getCompareNumber(n, i) == NAME_equal
        return FAIL
    end
    return SUCCEED
end

# PORT: number.c smallerNumber
@pce function smallerNumber(n::PceNumber, i::PceInt)::status
    if getCompareNumber(n, i) == NAME_smaller
        return SUCCEED
    end
    return FAIL
end

# PORT: number.c largerNumber
@pce function largerNumber(n::PceNumber, i::PceAny)::status
    if getCompareNumber(n, i) == NAME_larger
        return SUCCEED
    end
    return FAIL
end

# PORT: number.c lessEqualNumber
@pce function lessEqualNumber(n::PceNumber, i::PceAny)::status
    if getCompareNumber(n, i) != NAME_larger
        return SUCCEED
    end
    return FAIL
end

# PORT: number.c largerEqualNumber
@pce function largerEqualNumber(n::PceNumber, i::PceAny)::status
    if getCompareNumber(n, i) != NAME_smaller
        return SUCCEED
    end
    return FAIL
end

# PORT: number.c plusNumber
@pce function plusNumber(n::PceNumber, i::PceAny)::status
    n.value += valArg(i)

    return SUCCEED
end

# PORT: number.c minusNumber
@pce function minusNumber(n::PceNumber, i::PceAny)::status
    n.value -= valArg(i)
    return SUCCEED
end

# PORT: number.c timesNumber
@pce function timesNumber(n::PceNumber, i::PceAny)::status
    n.value *= valArg(i)
    return SUCCEED
end

# PORT: number.c divideNumber
@pce function divideNumber(n::PceNumber, i::PceAny)::status
    n.value = div(n.value, valArg(i))
    return SUCCEED
end

# PORT: number.c maximumNumber
@pce function maximumNumber(n::PceNumber, i::PceAny)::status
    m = valArg(i)

    if n.value < m
        n.value = m
    end

    return SUCCEED
end

# PORT: number.c minimumNumber
@pce function minimumNumber(n::PceNumber, i::PceAny)::status
    m = valArg(i)

    if n.value > m
        n.value = m
    end

    return SUCCEED
end

# PORT: number.c getCatchAllNumber
@pce function getCatchAllNumber(
    n::PceNumber, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::Union{Nothing, PceNumber}
    result::PceNumber = if n.class == GD.ClassNumber
        getCopyNumber(n)
    else
        getCloneObject(n)
    end

    if sendv(result, selector, argc, argv)
        return result
    else
        freeObject(result)
        return nothing
    end
end

# PORT: number.c getValueNumber
@pce function getValueNumber(n::PceNumber)::PceAny
    if n.value >= PCE_MIN_INT && n.value < PCE_MAX_INT
        return toInt(n.value)
    end

    return n
end

# PORT: number.c valueNumber
@pce function valueNumber(n::PceNumber, i::PceAny)::status
    n.value = valArg(i)

    return SUCCEED
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: number.c T_arg as T_arg_number
const T_arg_number = "int|number"

# PORT: number.c T_rarg as T_rarg_number
const T_rarg_number = "int|number|real"

# PORT: number.c T_catchAll as T_catchAll_number
const T_catchAll_number = String["selector=name", "argument=unchecked ..."]

# PORT: number.c T_convertOldSlot as T_convertOldSlot_number
const T_convertOldSlot_number = String["slot=name", "value=unchecked"]

# PORT: number.c var_number
const var_number = vardecl[
    IV(NAME_value, "alien:intptr_t", IV_NONE,
    NAME_storage, "Value of number object")
]

# PORT: number.c send_number
const send_number = senddecl[
    SM(NAME_initialise, 1, "value=int|number", initialiseNumber,
        DEFAULT, "Create from integer"),
    SM(NAME_convertOldSlot, 2, T_convertOldSlot_number, convertOldSlotNumber,
        NAME_file, "Convert old value slot to new representation"),
    SM(NAME_value, 1, T_arg_number, valueNumber,
        NAME_storage, "Assign a value to the number"),
    SM(NAME_divide, 1, T_arg_number, divideNumber,
        NAME_calculate, "Divide value by argument"),
    SM(NAME_maximum, 1, T_arg_number, maximumNumber,
        NAME_calculate, "Set value to largest of current and argument"),
    SM(NAME_minimum, 1, T_arg_number, minimumNumber,
        NAME_calculate, "Set value to largest of current and argument"),
    SM(NAME_minus, 1, T_arg_number, minusNumber,
        NAME_calculate, "Subtract argument from value"),
    SM(NAME_plus, 1, T_arg_number, plusNumber,
        NAME_calculate, "Add argument to value"),
    SM(NAME_times, 1, T_arg_number, timesNumber,
        NAME_calculate, "Multiply value by argument"),
    SM(NAME_equal, 1, T_rarg_number, equalNumber,
        NAME_compare, "Test if equal to argument"),
    SM(NAME_larger, 1, T_rarg_number, largerNumber,
        NAME_compare, "Test if larger than argument"),
    SM(NAME_largerEqual, 1, T_rarg_number, largerEqualNumber,
        NAME_compare, "Test if larger-or-equal than argument"),
    SM(NAME_lessEqual, 1, T_rarg_number, lessEqualNumber,
        NAME_compare, "Test if less-or-equal than argument"),
    SM(NAME_notEqual, 1, T_rarg_number, notEqualNumber,
        NAME_compare, "Test if not-equal to argument"),
    SM(NAME_smaller, 1, T_rarg_number, smallerNumber,
        NAME_compare, "Test if less than argument")
]

# PORT: number.c get_number
const get_number = getdecl[
    GM(NAME_convert, 1, "number", "any", getConvertNumber,
        DEFAULT, "Converts int, real and char_array"),
    GM(NAME_compare, 1, "{smaller,equal,larger}", T_rarg_number, getCompareNumber,
        NAME_compare, "Compare with argument"),
    GM(NAME_catchAll, 2, "copy=number", T_catchAll_number, getCatchAllNumber,
        NAME_copy, "Create copy and run method on it"),
    GM(NAME_printName, 0, "string", nothing, getPrintNameNumber,
        NAME_textual, "Formatted version (%d) of value"),
    GM(NAME_value, 0, T_arg_number, nothing, getValueNumber,
        NAME_value, "Integer representing value")
]

# PORT: number.c rc_number
const rc_number = nothing

# PORT: number.c number_termnames
const number_termnames = Name[NAME_value]

# PORT: number.c number_decls
const number_decls = @ClassDecl var_number send_number get_number rc_number 1 number_termnames

# PORT: number.c makeClassNumber
@pce function makeClassNumber(class::Class)::status
    declareClass(class, number_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadNumber), SendFunc(storeNumber))

    return SUCCEED
end
