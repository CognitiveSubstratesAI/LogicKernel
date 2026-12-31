# UPSTREAM: swipl-devel packages/xpce/src/txt/string.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: string.c create_string_from_str
@pce function create_string_from_str(s::PceString, tmp::Bool)::Union{Nothing, StringObj}
    s2 = PceString()

    if s.s_iswide
        for i in 0:(s.s_size - 1)
            str_fetchW(s, i) > 0xff && @goto canonical
        end

        str_inithdr(s2, false)
        s2.s_size = s.s_size
        str_settext(s2, zeros(charA, s.s_size))
        str_ncpy(s2, 0, s, 0, s.s_size)

        s = s2
    end

    @label canonical
    c = StringToScratchCharArray(s)
    if tmp
        str = tempObject(GD.ClassString, GD.name_procent_s, c)
    else
        str = answerObject(GD.ClassString, GD.name_procent_s, c)
    end
    doneScratchCharArray(c)

    return str
end

# PORT: string.c StringToString
@pce function StringToString(s::PceString)::Union{Nothing, StringObj}
    return create_string_from_str(s, false)
end

# PORT: string.c StringToTempString
@pce function StringToTempString(s::PceString)::Union{Nothing, StringObj}
    return create_string_from_str(s, true)
end

# PORT: string.c CtoString
@pce function CtoString(s::String)::Union{Nothing, StringObj}
    c = CtoScratchCharArray(s)
    str = answerObject(GD.ClassString, GD.name_procent_s, c)
    doneScratchCharArray(c)

    return str
end

# PORT: string.c staticCtoString
@pce function staticCtoString(s::String)::Union{Nothing, StringObj}
    c = CtoScratchCharArray(s)

    c.data.s_readonly = true
    str = answerObject(GD.ClassString, GD.name_procent_s, c)
    doneScratchCharArray(c)

    return str
end

# PORT: string.c CtoTempString
@pce function CtoTempString(s::String)::Union{Nothing, StringObj}
    c = CtoScratchCharArray(s)
    str = tempObject(GD.ClassString, GD.name_procent_s, c)
    doneScratchCharArray(c)

    return str
end

# PORT: string.c getModifyString
@pce function getModifyString(str::StringObj, value::CharArray)::Union{Nothing, StringObj}
    return answerObject(classOfObject(str), GD.name_procent_s, value)
end

# PORT: string.c prepareWriteString
@pce function prepareWriteString(s::StringObj)::Nothing
    if s.data.s_readonly
        setString(s, s.data)
    end
end

# PORT: string.c promoteString
@pce function promoteString(s::StringObj)::Nothing
    if !s.data.s_iswide
        ws = PceString()

        str_inithdr(ws, true)
        ws.s_size = s.data.s_size
        str_alloc(ws)

        str_ncpy(ws, 0, s.data, 0, s.data.s_size)

        assignString(s.data, ws)
    end
end

# PORT: string.c is_markup
"""
Formatting a markup object makes the format markup and escapes the text of the arguments.  See class markup.
"""
@pce function is_markup(obj::PceAny)::Bool
    return isdefined(GD, :ClassMarkup) && instanceOfObject(obj, GD.ClassMarkup)   # boot
end

# PORT: string.c writefv_string
@pce function writefv_string(
    str::StringObj, s::PceString, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    if is_markup(str)
        return str_writefv_markup(s, fmt, argc, argv)
    else
        return str_writefv(s, fmt, argc, argv)
    end
end

# PORT: string.c initialiseStringv
@pce function initialiseStringv(
    str::StringObj, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    if isDefault(fmt)
        str_inithdr(str.data, false)
        str.data.s_size = 0
        str_alloc(str.data)
    elseif EQ(fmt, GD.name_procent_s) && argc == 1 &&
        instanceOfObject(argv[1], is_markup(str) ? GD.ClassMarkup : GD.ClassCharArray)
        v::CharArray = argv[1]

        str_cphdr(str.data, v.data)
        if v.data.s_readonly
            str_settext(str.data, v.data.s_text, v.data.offset)

            @DEBUG NAME_readOnly Cprintf("Shared %s\n", pp(str))
        else
            str_alloc(str.data)
            str_ncpy(str.data, 0, v.data, 0, v.data.s_size)
        end
    else
        @TRY writefv_string(str, str.data, fmt, argc, argv)
    end

    return SUCCEED
end

# PORT: string.c getCopyString
@pce function getCopyString(s::StringObj)::Union{Nothing, StringObj}
    return answerObject(classOfObject(s), GD.name_procent_s, s)
end

# PORT: string.c convertString
@pce function convertString(class::Class, obj::PceAny)::Union{Nothing, StringObj}
    if instanceOfObject(obj, GD.ClassString)
        return obj
    elseif instanceOfObject(obj, GD.ClassCharArray)
        return answerObject(GD.ClassString, GD.name_procent_s, obj)
    else
        s = toCharp(obj)

        if s !== nothing
            return CtoString(s)
        else
            return nothing
        end
    end
end

# Load/store a string to/from file. Format:
#
# <string>	::= <charp>

# PORT: string.c storeString
@pce function storeString(s::StringObj, file::FileObj)::status
    @TRY storeSlotsObject(s, file)

    return storeStringFile(file, s.data)
end

# PORT: string.c loadString
@pce function loadString(s::StringObj, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(s, fd, def)

    return loadStringFile(fd, s.data)
end

# PORT: string.c formatString
@pce function formatString(
    s::StringObj, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    prepareWriteString(s)

    str_unalloc(s.data)
    writefv_string(s, s.data, fmt, argc, argv)

    return setString(s, s.data)
end

# PORT: string.c valueString
@pce function valueString(s1::StringObj, s2::CharArray)::status
    equalCharArray(s1, s2, OFF) && return SUCCEED

    return setString(s1, s2.data)
end

# PORT: string.c prependString
@pce function prependString(s1::StringObj, s2::StringObj)::status
    return str_insert_string(s1, ZERO, s2.data)
end

# PORT: string.c ensureNlString
@pce function ensureNlString(s1::StringObj, s2::CharArray)::status
    if s1.data.s_size > 0 && str_fetch(s1.data, s1.data.s_size - 1) != UInt32('\n')
        str_insert_string(s1, DEFAULT, str_nl(s1.data))
    end

    notDefault(s2) && return appendString(s1, s2)

    return SUCCEED
end

# PORT: string.c ensureSuffixString
@pce function ensureSuffixString(s::StringObj, suff::CharArray, ign_case::BoolObj)::status
    if !suffixCharArray(s, suff, ign_case)
        appendString(s, suff)
    end

    return SUCCEED
end

# PORT: string.c newlineString
@pce function newlineString(s::StringObj, times::PceInt)::status
    isDefault(times) && (times = ONE)
    tms = valInt(times)

    nl = str_nl(s.data)
    buf = LocalString(s.data.s_iswide, nl.s_size * tms)

    for i in 0:(tms - 1)
        str_ncpy(buf, i * nl.s_size, nl, 0, nl.s_size)
    end
    buf.s_size = nl.s_size * tms

    return str_insert_string(s, DEFAULT, buf)
end

# PORT: string.c insertCharacterString
"The buffer is wide for a character up to 0xff and narrow for one above it, as in C."
@pce function insertCharacterString(
    str::StringObj, chr::PceInt, where_::PceInt, times::PceInt
)::status
    tms = isDefault(times) ? 1 : valInt(times)
    c = valInt(chr) % uchar_t
    iswide = c <= 0xff
    buf = LocalString(iswide, tms)

    for i in 0:(tms - 1)
        str_store(buf, i, c)
    end
    buf.s_size = tms
    str_insert_string(str, where_, buf)

    return SUCCEED
end

# PORT: string.c appendString
@pce function appendString(s1::StringObj, s2::CharArray)::status
    return str_insert_string(s1, DEFAULT, s2.data)
end

# PORT: string.c stripString
@pce function stripString(str::StringObj, where_::Name)::status
    s = str.data
    size = s.s_size
    from = 0
    to = size
    buf = PceString()

    if where_ != NAME_trailing
        while from < size && iswspace(str_fetch(s, from))
            from += 1
        end
    end

    if where_ != NAME_leading
        while to > from && iswspace(str_fetch(s, to - 1))
            to -= 1
        end
    end

    str_cphdr(buf, s)
    str_settext(buf, str_textp(s, from))
    buf.s_size = to - from

    return setString(str, buf)
end

"`str_store(buf, o, c)` for a buffer that grows."
function _store_growing(buf::PceString, o::Int, c::uchar_t)::Nothing
    text = buf.s_text::Union{Vector{charA}, Vector{charW}}
    o >= length(text) && resize!(text, 2 * o + 16)
    str_store(buf, o, c)
    return nothing
end

# PORT: string.c untabifyString
@pce function untabifyString(str::StringObj, tabs::PceAny)::status
    isDefault(tabs) && (tabs = toInt(8))

    if instanceOfObject(tabs, GD.ClassVector)
        nelm = valInt(PceVector(tabs).size)
        elements = PceVector(tabs).elements
        maxtab = -1

        for n in 0:(nelm - 1)
            if !isInteger((elements::Vector{PceAny})[n + 1])
                return errorPce(
                    (elements::Vector{PceAny})[n + 1], NAME_unexpectedType, GD.TypeInt
                )
            end
            n <= maxtab && return errorPce(str, NAME_badTabStopVector)
            maxtab = n
        end

        size = str.data.s_size
        s = str.data
        buf = LocalString(s.s_iswide, size + maxtab)
        o = 0
        col = 0

        for i in 0:(size - 1)
            c = str_fetch(s, i)

            if c == UInt32('\t')
                destcol = col + 1

                # DIVERGES: the search ends with the vector and `buf` grows.
                for n in 0:(minPCE(size, nelm) - 1)
                    if valInt((elements::Vector{PceAny})[n + 1]) >= destcol
                        destcol = valInt((elements::Vector{PceAny})[n + 1])
                        break
                    end
                end

                while true
                    _store_growing(buf, o, UInt32(' '))
                    o += 1
                    col += 1
                    col != destcol || break
                end
            else
                _store_growing(buf, o, c)
                o += 1
                if c == UInt32('\n')
                    col = 0
                else
                    col += 1
                end
            end
        end
        buf.s_size = o

        return setString(str, buf)
    elseif (n = checkType(tabs, GD.TypeInt, NIL)) !== nothing
        size = str.data.s_size
        d = valInt(n)
        s = str.data
        ntabs = str_count_chr(s, 0, size, UInt32('\t'))
        buf = LocalString(s.s_iswide, size + d * ntabs)
        o = 0
        col = 0

        for i in 0:(size - 1)
            c = str_fetch(s, i)

            if c == UInt32('\t')
                while true
                    str_store(buf, o, UInt32(' '))
                    o += 1
                    col += 1
                    col % d != 0 || break
                end
            else
                str_store(buf, o, c)
                o += 1
                if c == UInt32('\n')
                    col = 0
                else
                    col += 1
                end
            end
        end
        buf.s_size = o

        return setString(str, buf)
    end

    return FAIL
end

# PORT: string.c upcaseString
@pce function upcaseString(s::StringObj)::status
    prepareWriteString(s)

    str_upcase(s.data, 0, s.data.s_size)
    return setString(s, s.data)
end

# PORT: string.c downcaseString
@pce function downcaseString(s::StringObj)::status
    prepareWriteString(s)

    str_downcase(s.data, 0, s.data.s_size)
    return setString(s, s.data)
end

# PORT: string.c truncateString
@pce function truncateString(s::StringObj, n::PceInt)::status
    return deleteString(s, n, DEFAULT)
end

# PORT: string.c translateString
@pce function translateString(str::StringObj, c1::PceInt, c2::PceInt)::status
    f = valInt(c1) % uchar_t
    changed = 0
    s = str.data
    size = s.s_size
    i = 0

    if notNil(c2)
        t = valInt(c2) % uchar_t

        if t > 0xff
            promoteString(str)
        else
            prepareWriteString(str)
        end

        while true
            if (i = str_next_index(s, i, f)) >= 0
                str_store(s, i, t)
                i += 1
                changed += 1
            else
                break
            end
        end

        changed != 0 && setString(str, str.data)       # forward changes
    else                                               # delete c1's
        buf = LocalString(s.s_iswide, size)
        o = 0

        while true
            if (ni = str_next_index(s, i, f)) >= 0
                str_ncpy(buf, o, s, i, ni - i)
                o += ni - i
                i = ni + 1
                changed += 1
            else
                break
            end
        end
        if changed != 0
            str_ncpy(buf, o, s, i, size - i)
            o += size - i
            buf.s_size = o

            setString(str, buf)
        end
    end

    return SUCCEED
end

# PORT: string.c characterString
@pce function characterString(str::StringObj, index::PceInt, chr::PceInt)::status
    i = valInt(index)
    c = valInt(chr) % uchar_t

    (i < 0 || i >= str.data.s_size) && return FAIL

    if str_fetch(str.data, i) != c
        if c > 0xff && !str.data.s_iswide
            promoteString(str)
        else
            prepareWriteString(str)
        end
        str_store(str.data, i, c)
        setString(str, str.data)
    end

    return SUCCEED
end

# PORT: string.c deleteString
@pce function deleteString(str::StringObj, start::PceInt, length::PceInt)::status
    s::Union{Nothing, PceString} = str.data
    size = s.s_size
    f = valInt(start)
    e = (isDefault(length) ? size : valInt(length)) + f - 1

    # DIVERGES: a start below 0 throws at the first read of `s` below.
    f < 0 && (s = nothing)
    f >= size && return SUCCEED
    e < f && return SUCCEED
    e >= size && (e = size - 1)
    d = e - f + 1

    buf = LocalString(s.s_iswide, size - d)

    str_ncpy(buf, 0, s, 0, f)
    str_ncpy(buf, f, s, e + 1, size - (e + 1))
    buf.s_size = size - d

    setString(str, buf)

    return SUCCEED
end

# PORT: string.c insertString
@pce function insertString(s1::StringObj, n::PceInt, s2::CharArray)::status
    return str_insert_string(s1, n, s2.data)
end

# ── NON-PCE-TYPE MANIPULATION ────────────────────────────────────────────────────────────────────────────

# PORT: string.c setString
@pce function setString(str::StringObj, s::PceString)::status
    class = classOfObject(str)

    if !str_sametext(str.data, s) || str_allocsize(str.data) != str_allocsize(s) ||
        str.data.s_readonly
        s2 = assignString(PceString(), s)

        @DEBUG NAME_readOnly if str.data.s_readonly
            Cprintf("Copying %s", pp(str))
        end

        str_alloc(s2)
        str_ncpy(s2, 0, s, 0, s.s_size)
        str_unalloc(str.data)
        assignString(str.data, s2)
    else
        assignString(str.data, s)
    end

    notNil(class.changed_messages) && changedObject(str, NAME_text)

    return SUCCEED
end

# PORT: string.c str_insert_string
@pce function str_insert_string(str::StringObj, where_::PceInt, s::PceString)::status
    sz = str.data.s_size
    iswide = str.data.s_iswide || s.s_iswide
    buf = LocalString(iswide, sz + s.s_size)
    p = isDefault(where_) ? sz : valInt(where_)

    p < 0 && (p = 0)
    p > sz && (p = sz)

    str_ncpy(buf, 0, str.data, 0, p)
    str_ncpy(buf, p, s, 0, s.s_size)
    str_ncpy(buf, p + s.s_size, str.data, p, str.data.s_size - p)
    buf.s_size = sz + s.s_size

    return setString(str, buf)
end

# PORT: string.c getSubString
"Used in text <-selected."
@pce function getSubString(
    n::StringObj, start::PceInt, end_::PceInt
)::Union{Nothing, StringObj}
    s = PceString()
    len = n.data.s_size

    x = valInt(start)
    y = isDefault(end_) ? len : valInt(end_)
    (x < 0 || y > len || x > y) && return nothing

    str_cphdr(s, n.data)
    s.s_size = y - x
    str_settext(s, n.data.s_text, n.data.offset + x)

    return StringToString(s)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: string.c T_insert as T_insert_string
const T_insert_string = ["at=[int]", "text=char_array"]
# PORT: string.c T_character as T_character_string
const T_character_string = ["at=int", "char=char"]
# PORT: string.c T_insertCharacter as T_insertCharacter_string
const T_insertCharacter_string = ["char=char", "at=[0..]", "times=[0..]"]
# PORT: string.c T_format as T_format_string
const T_format_string = ["format=[char_array]", "argument=any ..."]
# PORT: string.c T_translate as T_translate_string
const T_translate_string = ["from=char", "into=char*"]
# PORT: string.c T_delete as T_delete_string
const T_delete_string = ["from=int", "length=[int]"]
# PORT: string.c T_ensureSuffix as T_ensureSuffix_string
const T_ensureSuffix_string = ["text=char_array", "ignore_case=[bool]"]

# Instance Variables

# PORT: string.c var_string
const var_string = nothing

# Send Methods

# PORT: string.c send_string
const send_string = senddecl[
    SM(NAME_initialise, 2, T_format_string, initialiseStringv,
        DEFAULT, "Create a string, initialise as ->format"),
    SM(NAME_downcase, 0, nothing, downcaseString,
        NAME_case, "Change all letters in string to lower case"),
    SM(NAME_upcase, 0, nothing, upcaseString,
        NAME_case, "Change all letters in string to upper case"),
    SM(NAME_append, 1, "text=char_array", appendString,
        NAME_content, "Append to the string"),
    SM(NAME_character, 2, T_character_string, characterString,
        NAME_content, "Change character at 0-based index"),
    SM(NAME_delete, 2, T_delete_string, deleteString,
        NAME_content, "Delete range from 0-based start and length"),
    SM(NAME_ensureNl, 1, "[char_array]", ensureNlString,
        NAME_content, "Ensure string has trailing newline [and append string]"),
    SM(NAME_ensureSuffix, 2, T_ensureSuffix_string, ensureSuffixString,
        NAME_content, "Ensure string has indicated suffix"),
    SM(NAME_insert, 2, T_insert_string, insertString,
        NAME_content, "Insert string at 0-based index"),
    SM(NAME_insertCharacter, 3, T_insertCharacter_string, insertCharacterString,
        NAME_content, "Insert times character(s) at location"),
    SM(NAME_newline, 1, "times=[0..]", newlineString,
        NAME_content, "Append a newline to string"),
    SM(NAME_prepend, 1, "char_array", prependString,
        NAME_content, "Add argument at the beginning"),
    SM(NAME_strip, 1, "[{leading,trailing}]", stripString,
        NAME_content, "Strip leading/trailing blanks"),
    SM(NAME_translate, 2, T_translate_string, translateString,
        NAME_content, "Map occurrences of 1-st arg into 2-nd arg"),
    SM(NAME_truncate, 1, "int", truncateString,
        NAME_content, "Truncate string to argument characters"),
    SM(NAME_value, 1, "text=char_array", valueString,
        NAME_copy, "Set the contents of the string"),
    SM(NAME_format, 2, T_format_string, formatString,
        NAME_format, "Format (like printf) in string"),
    SM(NAME_untabify, 1, "tabs=[int|vector]", untabifyString,
        NAME_indentation, "Replace tab characters by spaces")
]

# Get Methods

# PORT: string.c get_string
const get_string = getdecl[
    GM(NAME_convert, 1, "string", "any", convertString,
        DEFAULT, "Convert name, int, real, etc."),
    GM(NAME_modify, 1, "string", "char_array", getModifyString,
        DEFAULT, "Make modified version"),
    GM(NAME_copy, 0, "string", nothing, getCopyString,
        NAME_copy, "Copy with the same text")
]

# Resources

# PORT: string.c rc_string
const rc_string = nothing

# Class Declaration

# PORT: string.c string_termnames
const string_termnames = [NAME_value]

# PORT: string.c string_decls
const string_decls = @ClassDecl var_string send_string get_string rc_string 1 string_termnames

# PORT: string.c makeClassString
@pce function makeClassString(class::Class)::status
    declareClass(class, string_decls)
    setLoadStoreFunctionClass(class, SendFunc(loadString), SendFunc(storeString))

    return SUCCEED
end
