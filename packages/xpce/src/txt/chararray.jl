# UPSTREAM: swipl-devel packages/xpce/src/txt/chararray.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── CREATE/CONVERT ───────────────────────────────────────────────────────────────────────────────────────

# PORT: chararray.c initialiseCharArray
@pce function initialiseCharArray(n::CharArray, value::CharArray)::status
    str_cphdr(n.data, value.data)
    str_alloc(n.data)
    if value.data.s_readonly
        str_settext(n.data, value.data.s_text, value.data.offset)
    else
        str_ncpy(n.data, 0, value.data, 0, n.data.s_size)
    end

    return SUCCEED
end

# PORT: chararray.c unlinkCharArray
@pce function unlinkCharArray(n::CharArray)::status
    str_unalloc(n.data)

    return SUCCEED
end

# PORT: chararray.c cloneCharArray
@pce function cloneCharArray(str::CharArray, clone::CharArray)::status
    clonePceSlots(str, clone)
    clone.data = assignString(PceString(), str.data)   # C copies the struct; a record of its own here
    str_alloc(clone.data)
    str_ncpy(clone.data, 0, str.data, 0, str.data.s_size)

    return SUCCEED
end

# PORT: chararray.c storeCharArray
@pce function storeCharArray(s::CharArray, file::FileObj)::status
    @TRY storeSlotsObject(s, file)

    return storeStringFile(file, s.data)
end

# PORT: chararray.c loadCharArray
@pce function loadCharArray(s::CharArray, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(s, fd, def)

    return loadStringFile(fd, s.data)
end

# PORT: chararray.c getConvertCharArray
@pce function getConvertCharArray(ctx::PceAny, val::PceAny)::Union{Nothing, CharArray}
    s = PceString()

    toStringPCE(val, s) || return nothing
    return stringToCharArray(s)
end

# PORT: chararray.c getValueCharArray
@pce function getValueCharArray(n::CharArray)::Name
    return StringToName(n.data)
end

# ── TESTS ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: chararray.c equalCharArray
@pce function equalCharArray(n1::CharArray, n2::CharArray, ign_case::BoolObj)::status
    if isOn(ign_case)
        return str_icase_eq(n1.data, n2.data)
    else
        return str_eq(n1.data, n2.data)
    end
end

# PORT: chararray.c prefixCharArray
"`n2` is prefix of `n1`."
@pce function prefixCharArray(n1::CharArray, n2::CharArray, ign_case::BoolObj)::status
    if isOn(ign_case)
        return str_icase_prefix(n1.data, n2.data)
    else
        return str_prefix(n1.data, n2.data)
    end
end

# PORT: chararray.c suffixCharArray
@pce function suffixCharArray(n::CharArray, s::CharArray, ign_case::BoolObj)::status
    if isOn(ign_case)
        return str_icase_suffix(n.data, s.data)
    else
        return str_suffix(n.data, s.data)
    end
end

# PORT: chararray.c largerCharArray
@pce function largerCharArray(n1::CharArray, n2::CharArray)::status
    str_cmp(n1.data, n2.data) > 0 && return SUCCEED
    return FAIL
end

# PORT: chararray.c smallerCharArray
@pce function smallerCharArray(n1::CharArray, n2::CharArray)::status
    str_cmp(n1.data, n2.data) < 0 && return SUCCEED
    return FAIL
end

# PORT: chararray.c subCharArray
@pce function subCharArray(n1::CharArray, n2::CharArray, ign_case::BoolObj)::status
    if !isOn(ign_case)
        str_sub(n1.data, n2.data) && return SUCCEED
    else
        str_icasesub(n1.data, n2.data) && return SUCCEED
    end

    return FAIL
end

# PORT: chararray.c isWideCharArray
@pce function isWideCharArray(s::PceAny)::status
    ca::CharArray = s

    return str_iswide(ca.data)
end

# ── MODIFICATIONS ────────────────────────────────────────────────────────────────────────────────────────

# PORT: chararray.c getModifyCharArray
@pce function getModifyCharArray(n::CharArray, n2::CharArray)::Union{Nothing, CharArray}
    return answerObject(classOfObject(n), n2)
end

# PORT: chararray.c ModifiedCharArray
@pce function ModifiedCharArray(n::CharArray, buf::PceString)::Union{Nothing, CharArray}
    class = classOfObject(n)

    if class == GD.ClassName
        return StringToName(buf)
    elseif class == GD.ClassString
        return StringToString(buf)                     # ???
    else
        scratch = StringToScratchCharArray(buf)
        rval::Union{Nothing, CharArray} = getPCE(n, NAME_modify, scratch)

        doneScratchCharArray(scratch)
        return rval
    end
end

# PORT: chararray.c getCopyCharArray
@pce function getCopyCharArray(n::CharArray)::Union{Nothing, CharArray}
    return ModifiedCharArray(n, n.data)
end

# This assumes the capitalised version of an ISO Latin-1 string always fits in an ISO Latin-1 string.  Is this true for all
# accented characters?

# PORT: chararray.c getCapitaliseCharArray
@pce function getCapitaliseCharArray(n::CharArray)::Union{Nothing, CharArray}
    if n.data.s_size == 0
        return n
    else
        d = n.data
        size = d.s_size
        buf = LocalString(d.s_iswide, size)
        i = 1
        o = 1

        str_store(buf, 0, towupper(str_fetch(d, 0)))

        while i < size
            c = str_fetch(d, i)

            if iswordsep(c)
                i += 1
                if i < size
                    str_store(buf, o, towupper(str_fetch(d, i)))
                else
                    break
                end
            else
                str_store(buf, o, towlower(c))
            end
            i += 1
            o += 1
        end

        buf.s_size = o
        return ModifiedCharArray(n, buf)
    end
end

# PORT: chararray.c mnemonics
"""
The letter that is preferred as the accelerator (mnemonic) of a dialog item called this, for common names.  Fails for
other names. `ok` and `cancel` have none: Return and Escape run them.  An application may redefine this, as <-label_name.
"""
const mnemonics = [
    ("apply", "a"),
    ("close", "c"),
    ("delete", "d"),
    ("edit", "e"),
    ("file", "f"),
    ("find", "f"),
    ("help", "h"),
    ("new", "n"),
    ("open", "o"),
    ("print", "p"),
    ("quit", "q"),
    ("revert", "r"),
    ("save", "s"),
    ("view", "v")
]

# PORT: chararray.c getMnemonicCharArray
@pce function getMnemonicCharArray(n::CharArray)::Union{Nothing, CharArray}
    s = n.data

    if !s.s_iswide
        text = strName(n)
        for (m, letter) in mnemonics
            m == text && return CtoName(letter)
        end
    end

    return nothing
end

# PORT: chararray.c getLabelNameCharArray
"Upcase first letter, downcase the rest  and replace word separators (-_) by spaces."
@pce function getLabelNameCharArray(n::CharArray)::Union{Nothing, CharArray}
    s = n.data
    size = s.s_size

    size == 0 && return n

    buf = LocalString(s.s_iswide, size)
    o = 0
    c = str_fetch(s, 0)

    i = 0
    str_store(buf, o, towupper(c))
    i += 1
    o += 1

    while i < size
        c = str_fetch(s, i)

        if iswordsep(c)
            str_store(buf, o, UInt32(' '))
        else
            str_store(buf, o, c)
        end
        i += 1
        o += 1
    end
    buf.s_size = o

    return ModifiedCharArray(n, buf)
end

# PORT: chararray.c getDowncaseCharArray
"C calls `tolower` here, not `towlower`: a character above 0xff stays."
@pce function getDowncaseCharArray(n::CharArray)::Union{Nothing, CharArray}
    s = n.data
    size = s.s_size
    buf = LocalString(s.s_iswide, size)

    for i in 0:(size - 1)
        str_store(buf, i, tolower(str_fetch(s, i)))
    end
    buf.s_size = size

    return ModifiedCharArray(n, buf)
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: chararray.c getEllipsizeCharArray
"""
Shortened by an ellipsis (…) to fit `width` pixels in `font`; see str_ellipsize(). Answers the receiver if it fits.
"""
@pce function getEllipsizeCharArray(
    n::CharArray, font::FontObj, width::PceInt, where_::Name
)::Union{Nothing, CharArray}
    s = n.data
    buf = LocalString(true, s.s_size + 1)

    isDefault(where_) && (where_ = NAME_end)
    str_ellipsize(s, font, valInt(width), where_, buf) || return n

    return ModifiedCharArray(n, buf)
end

# PORT: chararray.c getUpcaseCharArray
@pce function getUpcaseCharArray(n::CharArray)::Union{Nothing, CharArray}
    s = n.data
    size = s.s_size
    buf = LocalString(s.s_iswide, size)

    for i in 0:(size - 1)
        str_store(buf, i, towupper(str_fetch(s, i)))
    end
    buf.s_size = size

    return ModifiedCharArray(n, buf)
end

# PORT: chararray.c getStripCharArray
@pce function getStripCharArray(n::CharArray, how::Name)::Union{Nothing, CharArray}
    s = n.data
    size = s.s_size
    buf = LocalString(s.s_iswide, size)
    i = 0
    o = 0
    lnb = 0

    isDefault(how) && (how = NAME_canonicalise)

    if how == NAME_canonicalise || how == NAME_leading || how == NAME_both
        while i < size && iswspace(str_fetch(s, i))
            i += 1
        end
    end
    while i < size
        c = str_fetch(s, i)

        str_store(buf, o, c)
        o += 1
        if !iswspace(c)
            lnb = o
        elseif how == NAME_canonicalise
            while i + 1 < size && iswspace(str_fetch(s, i + 1))
                i += 1
            end
        end
        i += 1
    end
    if how == NAME_canonicalise || how == NAME_trailing || how == NAME_both
        buf.s_size = lnb
    else
        buf.s_size = o
    end

    return ModifiedCharArray(n, buf)
end

# PORT: chararray.c getSplitCharArray
@pce function getSplitCharArray(in_::CharArray, br::CharArray)::Union{Nothing, Chain}
    s1 = in_.data
    size = s1.s_size
    i = 0
    last = 0
    ch::Chain = answerObject(GD.ClassChain)
    buf = PceString()

    str_cphdr(buf, s1)

    if notDefault(br)                                  # given pattern
        b = br.data

        while i <= size - b.s_size
            if str_prefix_offset(s1, i, b)
                str_settext(buf, s1.s_text, s1.offset + last)

                buf.s_size = i - last
                appendChain(ch, ModifiedCharArray(in_, buf))

                i = last = i + b.s_size
            else
                i += 1
            end
        end
    else
        while i < size && iswspace(str_fetch(s1, i))   # strip leading
            i += 1
        end
        last = i

        while i < size
            if iswspace(str_fetch(s1, i))
                str_settext(buf, s1.s_text, s1.offset + last)

                buf.s_size = i - last
                appendChain(ch, ModifiedCharArray(in_, buf))

                while i < size && iswspace(str_fetch(s1, i))
                    i += 1
                end
                last = i
                i == size && return ch                 # trailing blanks
            else
                i += 1
            end
        end
    end

    str_settext(buf, s1.s_text, s1.offset + last)

    buf.s_size = size - last
    appendChain(ch, ModifiedCharArray(in_, buf))

    return ch
end

# PORT: chararray.c getAppendCharArray
@pce function getAppendCharArray(n1::CharArray, n2::CharArray)::Union{Nothing, CharArray}
    s1 = n1.data
    s2 = n2.data
    iswide = s1.s_iswide || s2.s_iswide
    buf = LocalString(iswide, s1.s_size + s2.s_size)

    buf.s_size = s1.s_size + s2.s_size
    str_ncpy(buf, 0, s1, 0, s1.s_size)
    str_ncpy(buf, s1.s_size, s2, 0, s2.s_size)

    return ModifiedCharArray(n1, buf)
end

# PORT: chararray.c getAppendCharArrayv
@pce function getAppendCharArrayv(
    ca::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::Union{Nothing, CharArray}
    l = ca.data.s_size
    iswide = ca.data.s_iswide

    for i in 1:argc
        l += CharArray(argv[i]).data.s_size
        CharArray(argv[i]).data.s_iswide && (iswide = true)
    end

    buf = LocalString(iswide, l)

    str_ncpy(buf, 0, ca.data, 0, ca.data.s_size)
    d = ca.data.s_size

    for i in 1:argc
        a = CharArray(argv[i]).data
        str_ncpy(buf, d, a, 0, a.s_size)
        d += a.s_size
    end

    buf.s_size = l
    return ModifiedCharArray(ca, buf)
end

# PORT: chararray.c getDeleteSuffixCharArray
@pce function getDeleteSuffixCharArray(
    n::CharArray, s::CharArray
)::Union{Nothing, CharArray}
    if suffixCharArray(n, s, OFF)
        buf = PceString()

        str_cphdr(buf, n.data)
        str_settext(buf, n.data.s_text, n.data.offset)
        buf.s_size = n.data.s_size - s.data.s_size

        return ModifiedCharArray(n, buf)
    end

    return nothing
end

# PORT: chararray.c getEnsureSuffixCharArray
@pce function getEnsureSuffixCharArray(
    n::CharArray, s::CharArray
)::Union{Nothing, CharArray}
    suffixCharArray(n, s, OFF) && return n

    return getAppendCharArray(n, s)
end

# PORT: chararray.c getDeletePrefixCharArray
@pce function getDeletePrefixCharArray(
    n::CharArray, s::CharArray
)::Union{Nothing, CharArray}
    if prefixCharArray(n, s, OFF)
        buf = PceString()

        str_cphdr(buf, n.data)
        buf.s_size = n.data.s_size - s.data.s_size
        str_settext(buf, n.data.s_text, n.data.offset + s.data.s_size)

        return ModifiedCharArray(n, buf)
    end

    return nothing
end

# PORT: chararray.c getSubCharArray
@pce function getSubCharArray(
    n::CharArray, start::PceInt, end_::PceInt
)::Union{Nothing, CharArray}
    s = PceString()
    len = n.data.s_size

    x = valInt(start)
    y = isDefault(end_) ? len : valInt(end_)
    (x < 0 || y > len || x > y) && return nothing

    str_cphdr(s, n.data)
    s.s_size = y - x
    str_settext(s, n.data.s_text, n.data.offset + x)

    return ModifiedCharArray(n, s)
end

# ── BASE-64 ENCODING ─────────────────────────────────────────────────────────────────────────────────────

# PORT: chararray.c base64_char
@pce function base64_char(in_::UInt32)::Int
    in_ < 26 && return Int('A') + in_
    in_ < 52 && return Int('a') + in_ - 26
    in_ < 62 && return Int('0') + in_ - 52
    in_ == 62 && return Int('+')
    @pceassert in_ == 63
    return Int('/')
end

# PORT: chararray.c base64_code
@pce function base64_code(in_::UInt32)::UInt
    in_ == UInt32('+') && return 62
    in_ == UInt32('/') && return 63
    in_ < UInt32('0') && return typemax(UInt)
    in_ <= UInt32('9') && return in_ - UInt32('0') + 52
    in_ < UInt32('A') && return typemax(UInt)
    in_ <= UInt32('Z') && return in_ - UInt32('A')
    in_ < UInt32('a') && return typemax(UInt)
    in_ <= UInt32('z') && return in_ - UInt32('a') + 26
    return typemax(UInt)
end

# PORT: chararray.c getBase64EncodeCharArray
@pce function getBase64EncodeCharArray(in_::CharArray)::Union{Nothing, CharArray}
    s = in_.data
    size = s.s_size
    triples = div(size + 2, 3)
    buf = LocalString(false, triples * 4)
    i = 0
    o = 0

    while i + 2 < size
        v = (str_fetch(s, i) << 16) + (str_fetch(s, i + 1) << 8) + str_fetch(s, i + 2)
        i += 3
        str_store(buf, o, base64_char((v >> 18) & 0x3f))
        str_store(buf, o + 1, base64_char((v >> 12) & 0x3f))
        str_store(buf, o + 2, base64_char((v >> 6) & 0x3f))
        str_store(buf, o + 3, base64_char((v >> 0) & 0x3f))
        o += 4
    end

    if size - i == 2
        v = (str_fetch(s, i) << 16) + (str_fetch(s, i + 1) << 8)
        str_store(buf, o, base64_char((v >> 18) & 0x3f))
        str_store(buf, o + 1, base64_char((v >> 12) & 0x3f))
        str_store(buf, o + 2, base64_char((v >> 6) & 0x3f))
        str_store(buf, o + 3, UInt32('='))
        o += 4
    elseif size - i == 1
        v = str_fetch(s, i) << 16
        str_store(buf, o, base64_char((v >> 18) & 0x3f))
        str_store(buf, o + 1, base64_char((v >> 12) & 0x3f))
        str_store(buf, o + 2, UInt32('='))
        str_store(buf, o + 3, UInt32('='))
        o += 4
    end

    buf.s_size = o
    return ModifiedCharArray(in_, buf)
end

# PORT: chararray.c getBase64DecodeCharArray
@pce function getBase64DecodeCharArray(in_::CharArray)::Union{Nothing, CharArray}
    s = in_.data
    size = s.s_size
    buf = LocalString(false, div(size, 4) * 3)
    i = 0
    o = 0
    v = UInt(0)

    while i + 3 < size
        v = (base64_code(str_fetch(s, i)) << 18) | (base64_code(str_fetch(s, i + 1)) << 12)
        i += 2
        c = str_fetch(s, i)
        i += 1
        if c == UInt32('=')
            i += 1                                     # skip last (must be =)
            str_store(buf, o, (v >> 16) & 0xff)
            o += 1
            break
        end
        v |= base64_code(c) << 6
        c = str_fetch(s, i)
        i += 1
        if c == UInt32('=')
            str_store(buf, o, (v >> 16) & 0xff)
            str_store(buf, o + 1, (v >> 8) & 0xff)
            o += 2
            break
        end
        v |= base64_code(c)
        v == typemax(UInt) && return nothing
        str_store(buf, o, (v >> 16) & 0xff)
        str_store(buf, o + 1, (v >> 8) & 0xff)
        str_store(buf, o + 2, (v >> 0) & 0xff)
        o += 3
    end

    (i != size || v == typemax(UInt)) && return nothing

    buf.s_size = o
    return ModifiedCharArray(in_, buf)
end

# ── AS-FILE ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: chararray.c getReadAsFileCharArray
@pce function getReadAsFileCharArray(
    n::CharArray, from::PceInt, size::PceInt
)::Union{Nothing, CharArray}
    f = valInt(from)
    s = valInt(size)

    (f < 0 || s < 0 || f > n.data.s_size) && return nothing

    if f == 0 && s >= n.data.s_size
        return n
    else
        str = PceString()

        f + s > n.data.s_size && (s = n.data.s_size - f)

        str_cphdr(str, n.data)
        str.s_size = s
        str_settext(str, n.data.s_text, n.data.offset + f)

        return StringToString(str)
    end
end

# ── READING GETS ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: chararray.c getSizeCharArray
@pce function getSizeCharArray(n::PceAny)::PceInt
    c::CharArray = n

    return toInt(c.data.s_size)
end

# PORT: chararray.c getCharacterCharArray
@pce function getCharacterCharArray(n::CharArray, idx::PceInt)::PceInt
    i = valInt(idx)

    (i < 0 || i >= n.data.s_size) && return nothing

    return toInt(str_fetch(n.data, i))
end

# PORT: chararray.c getIndexCharArray
@pce function getIndexCharArray(n::CharArray, chr::PceInt, here::PceInt)::PceInt
    c = valInt(chr) % uchar_t

    h = isDefault(here) ? 0 : valInt(here)
    (h = str_next_index(n.data, h, c)) >= 0 && return toInt(h)

    return nothing
end

# PORT: chararray.c getRindexCharArray
@pce function getRindexCharArray(n::CharArray, chr::PceInt, here::PceInt)::PceInt
    c = valInt(chr) % uchar_t
    len = n.data.s_size

    h = isDefault(here) ? len - 1 : valInt(here)
    (h = str_next_rindex(n.data, h, c)) >= 0 && return toInt(h)

    return nothing
end

# PORT: chararray.c getLineNoCharArray
@pce function getLineNoCharArray(name::CharArray, caret::PceInt)::PceInt
    here = isDefault(caret) ? name.data.s_size : valInt(caret)

    return toInt(str_lineno(name.data, here))
end

# PORT: chararray.c getScanCharArray
@pce function getScanCharArray(n::CharArray, fmt::CharArray)::Union{Nothing, PceVector}
    if isstrA(n.data) && isstrA(fmt.data)
        argv = Vector{PceAny}(nothing, SCAN_MAX_ARGS)

        argc = scanstr(strName(n), strName(fmt), argv)
        argc === nothing && return nothing

        return answerObjectv(GD.ClassVector, valInt(argc), argv)
    else
        errorPce(n, NAME_notSupportedForChar16)
        return nothing
    end
end

# PORT: chararray.c getCompareCharArray
@pce function getCompareCharArray(
    n1::CharArray, n2::CharArray, ignore_case::BoolObj
)::Union{Nothing, Name}
    if isOn(ignore_case)
        rval = str_icase_cmp(n1.data, n2.data)
    else
        rval = str_cmp(n1.data, n2.data)
    end

    if rval < 0
        return NAME_smaller
    elseif rval == 0
        return NAME_equal
    else
        return NAME_larger
    end
end

# ── C-CONVERSIONS ────────────────────────────────────────────────────────────────────────────────────────

# PORT: chararray.c SCRATCH_CHAR_ARRAYS
const SCRATCH_CHAR_ARRAYS = 10

"The changing statics of chararray.c."
mutable struct chararray_state
    scratch_char_arrays::Vector{CharArray}
end
const S_chararray = chararray_state(CharArray[])

# PORT: chararray.c initCharArrays
@pce function initCharArrays()::Nothing
    # C: one block of memory, set to 0; here a record per object, whose words `alloc` leaves empty
    S_chararray.scratch_char_arrays = [
        CharArray(alloc(structsize(CharArray))) for _ in 1:SCRATCH_CHAR_ARRAYS
    ]

    for ca in S_chararray.scratch_char_arrays
        initHeaderObj(ca, GD.ClassCharArray)
        setProtectedObj(ca)
        createdObject(ca, NAME_new)
    end
end

# PORT: chararray.c CtoScratchCharArray
@pce function CtoScratchCharArray(s::String)::Union{Nothing, CharArray}
    len = ncodeunits(s)

    for name in S_chararray.scratch_char_arrays
        if name.data.s_text === nothing
            str_set_n_ascii(name.data, len, s)

            return name
        end
    end

    initCharArrays()                                   # C: more scratch arrays in use than there are
    @pceassert false                                   # NOTREACHED
    return nothing
end

# PORT: chararray.c StringToScratchCharArray
@pce function StringToScratchCharArray(s::PceString)::Union{Nothing, CharArray}
    for name in S_chararray.scratch_char_arrays
        if name.data.s_text === nothing
            str_cphdr(name.data, s)
            str_settext(name.data, s.s_text, s.offset)
            return name
        end
    end

    initCharArrays()                                   # C: more scratch arrays in use than there are
    @pceassert false                                   # NOTREACHED
    return nothing
end

# PORT: chararray.c doneScratchCharArray
@pce function doneScratchCharArray(n::CharArray)::Nothing
    str_settext(n.data, nothing)
end

# PORT: chararray.c CtoCharArray
@pce function CtoCharArray(s::String)::Union{Nothing, CharArray}
    name = CtoScratchCharArray(s)
    rval = answerObject(GD.ClassCharArray, name)

    doneScratchCharArray(name)
    return rval
end

# PORT: chararray.c stringToCharArray
@pce function stringToCharArray(s::PceString)::Union{Nothing, CharArray}
    name = StringToScratchCharArray(s)
    rval = answerObject(GD.ClassCharArray, name)

    doneScratchCharArray(name)
    return rval
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: chararray.c T_ofAchar_fromADintD as T_ofAchar_fromADintD_chararray
const T_ofAchar_fromADintD_chararray = ["of=char", "from=[int]"]
# SYNC: 11.1.0 xpce f3f062c63
# PORT: chararray.c T_ellipsize as T_ellipsize_chararray
const T_ellipsize_chararray = ["font=font", "width=int", "where=[{start,middle,end}]"]
# PORT: chararray.c T_gsub as T_gsub_chararray
const T_gsub_chararray = ["start=int", "end=[int]"]
# PORT: chararray.c T_match as T_match_chararray
const T_match_chararray = ["text=char_array", "ignore_case=[bool]"]
# PORT: chararray.c T_readAsFile as T_readAsFile_chararray
const T_readAsFile_chararray = ["from=int", "size=int"]

# Instance Variables

# PORT: chararray.c var_charArray
const var_charArray = vardecl[
    IV(NAME_header, "alien:str_h", IV_NONE,
        NAME_internal, "Header info (packed)"),
    IV(NAME_text, "alien:wint_t *", IV_NONE,
        NAME_internal, "Text represented (8- or 16-bits chars)")
]

# Send Methods

# PORT: chararray.c send_charArray
const send_charArray = senddecl[
    SM(NAME_initialise, 1, "text=char_array", initialiseCharArray,
        DEFAULT, "Create from other char_array"),
    SM(NAME_unlink, 0, nothing, unlinkCharArray,
        DEFAULT, "Free the char *"),
    SM(NAME_equal, 2, T_match_chararray, equalCharArray,
        NAME_compare, "Test if names represent same text"),
    SM(NAME_larger, 1, "than=char_array", largerCharArray,
        NAME_compare, "Test if I'm alphabetically after arg"),
    SM(NAME_smaller, 1, "than=char_array", smallerCharArray,
        NAME_compare, "Test if I'm alphabetically before arg"),
    SM(NAME_prefix, 2, T_match_chararray, prefixCharArray,
        NAME_test, "Test if receiver has prefix argument"),
    SM(NAME_sub, 2, T_match_chararray, subCharArray,
        NAME_test, "Test if argument is a substring"),
    SM(NAME_suffix, 2, T_match_chararray, suffixCharArray,
        NAME_test, "Test if receiver has suffix argument"),
    SM(NAME_isWide, 0, nothing, isWideCharArray,
        NAME_encoding, "Test if text contains non ISO-Latin-1 characters")
]

# Get Methods

# PORT: chararray.c get_charArray
const get_charArray = getdecl[
    GM(NAME_printName, 0, "char_array", nothing, getSelfObject,
        DEFAULT, "Equivalent to <-self"),
    GM(NAME_size, 0, "int", nothing, getSizeCharArray,
        NAME_cardinality, "Number of characters in the text"),
    GM(NAME_capitalise, 0, "char_array", nothing, getCapitaliseCharArray,
        NAME_case, "Capitalised version of name"),
    GM(NAME_downcase, 0, "char_array", nothing, getDowncaseCharArray,
        NAME_case, "Map all uppercase letters to lowercase"),
    GM(NAME_labelName, 0, "char_array", nothing, getLabelNameCharArray,
        NAME_case, "Default name used for labels"),
    GM(NAME_mnemonic, 0, "char_array", nothing, getMnemonicCharArray,
        NAME_accelerator, "Preferred accelerator letter for an item called me"),
    GM(NAME_upcase, 0, "char_array", nothing, getUpcaseCharArray,
        NAME_case, "Map all lowercase letters to uppercase"),
    GM(NAME_ellipsize, 3, "char_array", T_ellipsize_chararray, getEllipsizeCharArray,
        NAME_content, "Shortened by an ellipsis (…) to fit width pixels"),
    GM(NAME_strip, 1, "char_array", "[{canonicalise,leading,trailing,both}]",
        getStripCharArray,
        NAME_content, "Strip leading/trailing blanks"),
    GM(NAME_compare, 2, "{smaller,equal,larger}", T_match_chararray, getCompareCharArray,
        NAME_compare, "Alphabetical comparison"),
    GM(NAME_append, 1, "char_array", "char_array ...", getAppendCharArrayv,
        NAME_content, "Concatenation of me and the argument(s)"),
    GM(NAME_character, 1, "char", "int", getCharacterCharArray,
        NAME_content, "Character code of 0-based nth character"),
    GM(NAME_deletePrefix, 1, "char_array", "prefix=char_array", getDeletePrefixCharArray,
        NAME_content, "Delete specified prefix"),
    GM(NAME_deleteSuffix, 1, "char_array", "suffix=char_array", getDeleteSuffixCharArray,
        NAME_content, "Delete specified suffix"),
    GM(NAME_ensureSuffix, 1, "char_array", "suffix=char_array", getEnsureSuffixCharArray,
        NAME_content, "Append suffix if not already there"),
    GM(NAME_sub, 2, "char_array", T_gsub_chararray, getSubCharArray,
        NAME_content, "Get substring from 0-based start and end"),
    GM(NAME_convert, 1, "char_array", "any", getConvertCharArray,
        NAME_conversion, "Convert `text-convertible'"),
    GM(NAME_value, 0, "name", nothing, getValueCharArray,
        NAME_conversion, "Value as a name"),
    GM(NAME_copy, 0, "char_array", nothing, getCopyCharArray,
        NAME_copy, "Copy representing the same text"),
    GM(NAME_split, 1, "chain", "separator=[char_array]", getSplitCharArray,
        NAME_content, "Split text using separator"),
    GM(NAME_modify, 1, "char_array", "char_array", getModifyCharArray,
        NAME_internal, "New instance of my class"),
    GM(NAME_lineNo, 1, "line=int", "index=[int]", getLineNoCharArray,
        NAME_line, "Get 1-based line number at which index is"),
    GM(NAME_index, 2, "int", T_ofAchar_fromADintD_chararray, getIndexCharArray,
        NAME_parse, "Get 0-based index starting at pos (forwards)"),
    GM(NAME_rindex, 2, "int", T_ofAchar_fromADintD_chararray, getRindexCharArray,
        NAME_parse, "Get 0-based index starting at pos (backwards)"),
    GM(NAME_scan, 1, "vector", "format=char_array", getScanCharArray,
        NAME_parse, "C-scanf like parsing of string"),
    GM(NAME_base64Encode, 0, "char_array", nothing, getBase64EncodeCharArray,
        NAME_mime, "Perform base-64 encoding on the argument"),
    GM(NAME_base64Decode, 0, "char_array", nothing, getBase64DecodeCharArray,
        NAME_mime, "Perform base-64 decoding on the argument"),
    GM(NAME_readAsFile, 2, "char_array", T_readAsFile_chararray, getReadAsFileCharArray,
        NAME_stream, "Read data from object using pce_open/3"),
    GM(NAME_sizeAsFile, 0, "characters=int", nothing, getSizeCharArray,
        NAME_stream, "Support pce_open/3")
]

# Resources

# PORT: chararray.c rc_charArray
const rc_charArray = nothing

# Class Declaration

# PORT: chararray.c charArray_termnames
const charArray_termnames = [NAME_value]

# PORT: chararray.c charArray_decls
const charArray_decls = @ClassDecl var_charArray send_charArray get_charArray rc_charArray 1 charArray_termnames

# PORT: chararray.c makeClassCharArray
@pce function makeClassCharArray(class::Class)::status
    declareClass(class, charArray_decls)

    setCloneFunctionClass(class, SendFunc(cloneCharArray))
    setLoadStoreFunctionClass(class, SendFunc(loadCharArray), SendFunc(storeCharArray))

    initCharArrays()

    return SUCCEED
end
