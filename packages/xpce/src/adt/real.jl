# UPSTREAM: swipl-devel packages/xpce/src/adt/real.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class real: a double. REAL_IN_ONE: the double takes one slot.
#
# New reals  can be created  using newObject(ClassReal, value,  EAV).  The argument should be a proper PCE data type, which is
# converted into a C double by initialiseReal.  When a Real should be created from a C double use the function CtoReal().

# PORT: real.c setReal
@pce function setReal(r::PceReal, f::Float64)::Nothing
    r.value = f
end

# PORT: real.c valReal
@pce function valReal(r::PceReal)::Float64
    return r.value
end

# PORT: real.c CtoReal
@pce function CtoReal(f::Float64)::PceReal
    r::PceReal = answerObject(GD.ClassReal, ZERO)
    setReal(r, f)

    return r
end

# PORT: real.c initialiseReal
@pce function initialiseReal(r::PceReal, arg::PceAny)::status
    setFlag(r, F_ISREAL)

    if isInteger(arg)
        v = valNum(arg)
    elseif instanceOfObject(arg, GD.ClassNumber)
        n::PceNumber = arg
        v = Float64(n.value)
    elseif instanceOfObject(arg, GD.ClassReal)
        a::PceReal = arg

        return valueReal(r, a)
    else
        return errorPce(GD.ClassReal, NAME_cannotConvert, arg)
    end

    setReal(r, v)

    return SUCCEED
end

"C's `strtod(s, &end)`: the number and the position of the first byte that is not read (1: no number)."
function c_strtod(s::String)::Tuple{Float64, Int}
    e = Ref{Ptr{UInt8}}(C_NULL)
    GC.@preserve s begin
        p = pointer(s)
        f = @ccall strtod(p::Ptr{UInt8}, e::Ref{Ptr{UInt8}})::Cdouble
        return (f, Int(e[] - p) + 1)
    end
end

# PORT: real.c getConvertReal
@pce function getConvertReal(class::Class, obj::PceAny)::Union{Nothing, PceReal}
    if isInteger(obj) || instanceOfObject(obj, GD.ClassNumber)
        return answerObjectv(GD.ClassReal, 1, PceAny[obj])
    end

    s = toCharp(obj)
    if s !== nothing && !isempty(s)
        es = sizeof(s) + 1                      # where C's `end` is when all is read
        end_ = Ref(1)

        f = cstrtod(s, end_)
        if end_[] == es
            return CtoReal(f)
        end
        f, e = c_strtod(s)
        if e == es
            return CtoReal(f)
        end
    end

    return nothing
end

# PORT: real.c getPrintNameReal
@pce function getPrintNameReal(r::PceReal)::StringObj
    buf = Vector{UInt8}(undef, 100)
    n = @ccall snprintf(
        buf::Ptr{UInt8}, sizeof(buf)::Csize_t, "%g"::Cstring; valReal(r)::Cdouble
    )::Cint

    return CtoString(String(buf[1:n]))
end

# Store/load reals to/from file. Format:
#
# <real>		::= <word>		(first part of double)
#		    <word>		(second part of double)

# PORT: real.c storeReal
@pce function storeReal(r::PceReal, file::FileObj)::status
    @TRY storeSlotsObject(r, file)

    return storeDoubleFile(file, valReal(r))
end

# PORT: real.c loadReal
@pce function loadReal(r::PceReal, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(r, fd, def)

    setFlag(r, F_ISREAL)

    if GD.restoreVersion < 16                   # saved as single
        l::Int = loadWord(fd)
        setReal(r, Float64(reinterpret(Float32, l % UInt32)))
    else
        setReal(r, loadDouble(fd))
    end
    return SUCCEED
end

# PORT: real.c cloneReal
@pce function cloneReal(r1::PceReal, r2::PceReal)::status
    clonePceSlots(r1, r2)
    setFlag(r2, F_ISREAL)

    r2.value = r1.value

    return SUCCEED
end

# PORT: real.c equalReal
@pce function equalReal(r::PceReal, r2::PceReal)::status
    if r.value == r2.value
        return SUCCEED
    end
    return FAIL
end

# PORT: real.c notEqualReal
@pce function notEqualReal(r::PceReal, r2::PceReal)::status
    if r.value == r2.value
        return FAIL
    end
    return SUCCEED
end

# PORT: real.c smallerReal
@pce function smallerReal(r::PceReal, r2::PceReal)::status
    if valReal(r) < valReal(r2)
        return SUCCEED
    end
    return FAIL
end

# PORT: real.c largerReal
@pce function largerReal(r::PceReal, r2::PceReal)::status
    if valReal(r) > valReal(r2)
        return SUCCEED
    end
    return FAIL
end

# PORT: real.c lessEqualReal
@pce function lessEqualReal(r::PceReal, r2::PceReal)::status
    if valReal(r) <= valReal(r2)
        return SUCCEED
    end
    return FAIL
end

# PORT: real.c largerEqualReal
@pce function largerEqualReal(r::PceReal, r2::PceReal)::status
    if valReal(r) >= valReal(r2)
        return SUCCEED
    end
    return FAIL
end

# PORT: real.c plusReal
@pce function plusReal(r::PceReal, r2::PceReal)::status
    setReal(r, valReal(r) + valReal(r2))
    return SUCCEED
end

# PORT: real.c minusReal
@pce function minusReal(r::PceReal, r2::PceReal)::status
    setReal(r, valReal(r) - valReal(r2))
    return SUCCEED
end

# PORT: real.c timesReal
@pce function timesReal(r::PceReal, r2::PceReal)::status
    setReal(r, valReal(r) * valReal(r2))
    return SUCCEED
end

# PORT: real.c divideReal
@pce function divideReal(r::PceReal, r2::PceReal)::status
    setReal(r, valReal(r) / valReal(r2))
    return SUCCEED
end

# PORT: real.c getCompareReal
@pce function getCompareReal(r1::PceReal, r2::PceReal)::Name
    if valReal(r1) > valReal(r2)
        return NAME_larger
    end
    if valReal(r1) < valReal(r2)
        return NAME_smaller
    end
    return NAME_equal
end

# PORT: real.c getCatchAllReal
@pce function getCatchAllReal(
    r::PceReal, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::Union{Nothing, PceReal}
    result::PceReal = answerObject(classOfObject(r), r)

    sendv(result, selector, argc, argv) || return nothing

    return result
end

# PORT: real.c valueReal
@pce function valueReal(r::PceReal, v::PceReal)::status
    r.value = v.value

    return SUCCEED
end

# PORT: real.c getValueReal
@pce function getValueReal(r::PceReal)::PceReal
    return r
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: real.c T_catchAll as T_catchAll_real
const T_catchAll_real = String["selector=name", "argument=unchecked ..."]

# PORT: real.c var_real
const var_real = vardecl[
    IV(NAME_value, "alien:double", IV_NONE,
    NAME_storage, "double-value")
]

# PORT: real.c send_real
const send_real = senddecl[
    SM(NAME_initialise, 1, "value=any", initialiseReal,
        DEFAULT, "Create real by converting argument"),
    SM(NAME_divide, 1, "real", divideReal,
        NAME_calculate, "Divide value by argument"),
    SM(NAME_minus, 1, "real", minusReal,
        NAME_calculate, "Subtract argument from value"),
    SM(NAME_plus, 1, "real", plusReal,
        NAME_calculate, "Add argument to value"),
    SM(NAME_times, 1, "real", timesReal,
        NAME_calculate, "Multiply value by argument"),
    SM(NAME_equal, 1, "real", equalReal,
        NAME_compare, "Test if equal to argument"),
    SM(NAME_larger, 1, "real", largerReal,
        NAME_compare, "Test if larger than argument"),
    SM(NAME_largerEqual, 1, "real", largerEqualReal,
        NAME_compare, "Test if larger-or-equal than argument"),
    SM(NAME_lessEqual, 1, "real", lessEqualReal,
        NAME_compare, "Test if less-or-equal than argument"),
    SM(NAME_notEqual, 1, "real", notEqualReal,
        NAME_compare, "Test if not-equal to argument"),
    SM(NAME_smaller, 1, "real", smallerReal,
        NAME_compare, "Test if less than argument"),
    SM(NAME_value, 1, "real", valueReal,
        NAME_value, "Set the value to argument")
]

# PORT: real.c get_real
const get_real = getdecl[
    GM(NAME_convert, 1, "real", "any", getConvertReal,
        DEFAULT, "Converts int, number and char_array"),
    GM(NAME_compare, 1, "{smaller,equal,larger}", "real", getCompareReal,
        NAME_compare, "Compare with argument"),
    GM(NAME_catchAll, 2, "copy=real", T_catchAll_real, getCatchAllReal,
        NAME_copy, "Create copy and run method on it"),
    GM(NAME_printName, 0, "string", nothing, getPrintNameReal,
        NAME_textual, "Formatted version (%g) of value"),
    GM(NAME_value, 0, "real", nothing, getValueReal,
        NAME_value, "Returns itself")
]

# PORT: real.c rc_real
const rc_real = nothing

# PORT: real.c real_termnames
const real_termnames = Name[NAME_value]

# PORT: real.c real_decls
const real_decls = @ClassDecl var_real send_real get_real rc_real 1 real_termnames

# PORT: real.c makeClassReal
@pce function makeClassReal(class::Class)::status
    declareClass(class, real_decls)

    setCloneFunctionClass(class, SendFunc(cloneReal))
    setLoadStoreFunctionClass(class, SendFunc(loadReal), SendFunc(storeReal))

    return SUCCEED
end
