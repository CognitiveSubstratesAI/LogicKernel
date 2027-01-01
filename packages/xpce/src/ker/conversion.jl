# UPSTREAM: swipl-devel packages/xpce/src/ker/conversion.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: conversion.c PPRINGSIZE
const PPRINGSIZE = 16

# PORT: conversion.c ppring as conversion_state
"The statics of conversion.c: the ring of the texts `pp()` returned last."
mutable struct conversion_state
    ppring::Vector{Union{Nothing, String}}
    ppindex::Int
end
const S_conversion = conversion_state(
    Vector{Union{Nothing, String}}(nothing, PPRINGSIZE), 0
)

"The bytes C's `(char *)s->s_text` points at: those of a narrow text, the start of the first wide character otherwise."
function textbytes_conversion(s::PceString)::String
    range = (s.offset + 1):(s.offset + s.s_size)
    isstrA(s) && return String(s.s_textA[range])
    bytes = reinterpret(UInt8, s.s_textW[range])
    nul = something(findfirst(==(0x00), bytes), length(bytes) + 1)
    return String(bytes[1:(nul - 1)])
end

"What fits in C's `char buf[size]` of the text `s`: `snprintf(buf, size, \"%s\", s)`."
@inline cbuf_conversion(s::String, size::Int)::String =
    ncodeunits(s) < size ? s : String(codeunits(s)[1:(size - 1)])

# PORT: conversion.c toString as toStringPCE
@pce function toStringPCE(obj::PceAny, s::PceString)::status
    str = ""
    rval = FAIL

    if instanceOfObject(obj, GD.ClassCharArray)
        ca::CharArray = obj

        assignString(s, ca.data)            # str_cphdr(s, &ca->data), s->s_text = ca->data.s_text

        return SUCCEED
    elseif isInteger(obj)                   # also 0.6 rather than 0
        str = ppsavestring(formatNum(obj))
        rval = SUCCEED
    elseif instanceOfObject(obj, GD.ClassReal)
        str = ppsavestring(cformat_goodies("%g", valReal(obj)))
        rval = SUCCEED
    elseif instanceOfObject(obj, GD.ClassNumber)
        str = ppsavestring(string(PceNumber(obj).value))
        rval = SUCCEED
    end

    if rval
        str_set_ascii(s, str)
    end

    return rval
end

# PORT: conversion.c toCharp
@pce function toCharp(obj::PceAny)::Union{Nothing, String}
    s = PceString()

    toStringPCE(obj, s) && return textbytes_conversion(s)

    return nothing
end

# PORT: conversion.c toInteger
@pce function toInteger(obj::PceAny)::PceInt
    if isInteger(obj)                                       # int
        return obj
    elseif instanceOfObject(obj, GD.ClassNumber)            # number
        return toInt(PceNumber(obj).value)
    elseif instanceOfObject(obj, GD.ClassReal)              # real
        return toInt(rfloat(valReal(obj)))
    elseif instanceOfObject(obj, GD.ClassCharArray)         # char_array
        s = CharArray(obj).data

        if isstrA(s) && s.s_size > 0
            text = textbytes_conversion(s)
            e = Ref(Ptr{UInt8}(0))
            GC.@preserve text begin
                p = pointer(text)
                i = @ccall strtol(p::Ptr{UInt8}, e::Ptr{Ptr{UInt8}}, 10::Cint)::Clong
                if e[] == p + s.s_size
                    return toInt(i)
                end
            end
        end
    end

    return nothing
end

# PORT: conversion.c convertToNum
@pce function convertToNum(obj::PceAny)::Num
    if isInteger(obj)                                       # int
        return obj
    elseif instanceOfObject(obj, GD.ClassNumber)            # number
        return toNum(Float64(PceNumber(obj).value))
    elseif instanceOfObject(obj, GD.ClassReal)              # real
        return toNum(valReal(obj))
    elseif instanceOfObject(obj, GD.ClassCharArray)         # char_array
        str = CharArray(obj).data

        if isstrA(str) && str.s_size > 0
            s = textbytes_conversion(str)
            es = str.s_size + 1
            end_ = Ref(0)

            f = cstrtod(s, end_)
            end_[] == es && return toNum(f)
            f, e = strtod_goodies(s)
            e == es && return toNum(f)
        end
    end

    return nothing
end

# PORT: conversion.c toReal
@pce function toReal(obj::PceAny)::Union{Nothing, PceReal}
    instanceOfObject(obj, GD.ClassReal) && return obj

    return getConvertReal(GD.ClassReal, obj)
end

# PORT: conversion.c toBool
@pce function toBool(obj::PceAny)::Union{Nothing, BoolObj}
    s = PceString()

    isBoolean(obj) && return obj

    i::PceAny = checkType(obj, GD.TypeInt, NIL)
    if i !== nothing
        if i == ZERO
            return OFF
        elseif i == ONE
            return ON
        end
    end

    if toStringPCE(obj, s) && isstrA(s)
        text = textbytes_conversion(s)

        if streq_ignore_case(text, "@on") ||
            streq_ignore_case(text, "true") ||
            streq_ignore_case(text, "yes") ||
            str_icase_eq(s, ON.name.data)
            return ON
        elseif streq_ignore_case(text, "@off") ||
            streq_ignore_case(text, "false") ||
            streq_ignore_case(text, "no") ||
            str_icase_eq(s, OFF.name.data)
            return OFF
        end
    end

    return nothing
end

# PORT: conversion.c toName
@pce function toName(obj::PceAny)::Union{Nothing, Name}
    s = PceString()

    isName(obj) && return obj

    toStringPCE(obj, s) && return StringToName(s)

    return nothing
end

# PORT: conversion.c toType
@pce function toType(obj::PceAny)::Union{Nothing, PceType}
    instanceOfObject(obj, GD.ClassType) && return obj

    name = toName(obj)
    name === nothing || return nameToType(name)

    return nothing
end

# ── PP ──────────────────────────────────────────────────────────────────────

# PORT: conversion.c ppsavestring
@pce function ppsavestring(s::String)::String
    st = S_conversion
    st.ppring[st.ppindex + 1] = s
    st.ppindex = (st.ppindex + 1) % PPRINGSIZE

    return s
end

"C's `%p` of an object: its address in hexadecimal."
@inline address_conversion(obj::PceAny)::String =
    if obj === nothing
        "(nil)"
    else
        string("0x", string(obj isa TaggedNum ? obj.u : obj.address; base=16))
    end

# PORT: conversion.c safeStringName
"""
Safe version of `strName()`, making sure the datastructures are fairly ok. Used for debugging purposes only. Returns the string
as UTF-8.
"""
@pce function safeStringName(n::PceAny)::String
    if isProperObject(n) && instanceOfObject(n, GD.ClassName)
        return nameToUTF8(n)
    else
        return ppsavestring(address_conversion(n))
    end
end

# PORT: conversion.c do_pp
"""
`do_pp()` creates a UTF-8 string to describe an object on behalf of debugging. The function is careful to check the consistency
before doing most of its work, so that it can be used on partial or corrupted datastructures.

The returned string either is static or is part of a ring of PPRINGSIZE values.
"""
@pce function do_pp(obj::PceAny)::String
    obj === nothing && return ppsavestring("FAIL")
    isInteger(obj) && return ppsavestring(formatNum(obj))

    if isProperObject(obj)
        isName(obj) && return safeStringName(obj)

        s = ""
        if instanceOfObject(obj, GD.ClassCharArray) &&
            CharArray(obj).data.s_text !== nothing
            ca::CharArray = obj
            text::String = charArrayToUTF8(ca)

            if ca.data.s_size < 25
                s = string('"', text, '"')
            else
                s = string('"', cbuf_conversion(text, 25 + 1), " ...", '"')
            end
        elseif instanceOfObject(obj, GD.ClassType) && isName(PceType(obj).fullname)
            s = nameToUTF8(PceType(obj).fullname)
        elseif instanceOfObject(obj, GD.ClassReal)
            s = cformat_goodies("%g", valReal(obj))
        elseif instanceOfObject(obj, GD.ClassNumber)
            s = string(PceNumber(obj).value)
        elseif instanceOfObject(obj, GD.ClassHostData)
            pn::PceAny = qadGetv(obj, NAME_printName, 0, PceAny[])

            if pn !== nothing && instanceOfObject(pn, GD.ClassCharArray)
                return ppsavestring(charArrayToUTF8(pn))
            else
                s = nameToUTF8(classOfObject(obj).name)
            end
        else
            s = nameToUTF8(classOfObject(obj).name)
        end

        name = getNameAssoc(obj)
        if name !== nothing
            tmp = string('@', nameToUTF8(name), '/', s)
        else
            # An anonymous reference has no @<integer> form.  Write it as the host does, so the two can be correlated and the
            # text read back, and keep the summary alongside where it says more than the class.
            cname = nameToUTF8(classOfObject(obj).name)

            if s == cname
                tmp = string("<pce>(", address_conversion(obj), ',', cname, ')')
            else
                tmp = string("<pce>(", address_conversion(obj), ',', cname, ") ", s)
            end
        end
        tmp = cbuf_conversion(tmp, LINESIZE)

        if isFreedObj(obj)
            tmp = string(tmp, " (freed)")
        elseif isFreeingObj(obj)
            tmp = string(tmp, " (unlinking)")
        end

        return ppsavestring(tmp)
    end

    return ppsavestring(address_conversion(obj))
end

# PORT: conversion.c pcePP
# DIVERGES: C guards do_pp() against an object that is no longer whole with signal handlers and longjmp (pp_sig,
# set_sighandler, restore_handler; on Windows __try). Julia reads no stray memory, it throws: catching that gives C's answer,
# the address in hexadecimal.
@pce function pcePP(obj::PceAny)::String
    old = GD.PCEdebugging
    GD.PCEdebugging = false

    return try
        do_pp(obj)
    catch e
        e isa InterruptException && rethrow()
        ppsavestring(address_conversion(obj))
    finally
        GD.PCEdebugging = old
    end
end

# ── FUNCTIONS ───────────────────────────────────────────────────────────────

# PORT: conversion.c expandFunction
@pce function expandFunction(obj::PceAny)::PceAny
    while isFunction(obj)
        f = PceFunction(obj)

        rval::PceAny = getExecuteFunction(f)
        if rval === nothing
            @DEBUG NAME_obtain Cprintf("Function: %s\n", pp(f))
            return nothing
        end
        obj = rval
    end

    return obj
end
