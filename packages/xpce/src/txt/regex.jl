# UPSTREAM: swipl-devel packages/xpce/src/txt/regex.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

using .rgx: regmatch_t, re_compileW, re_execW, re_error, re_free
using .rgx: REG_NLANCH, REG_ICASE, REG_NLSTOP, REG_BOSONLY, REG_BASIC, REG_EXTENDED
using .rgx: REG_ADVANCED, REG_NOTBOL, REG_NOTEOL, REG_OKAY, REG_NOMATCH

# PORT: regex.c regex as PceRegex
"Class regex. `compiled` and `registers` are nothing until the first search."
@NewClass struct PceRegex
    pattern::CharArray             # Pattern matched
    syntax::Name                   # basic, extended, advanced
    ignore_case::BoolObj           # @on --> case insensitive
    newline_sensitive::BoolObj     # @on: . and [^ stop at \n
    re_flags::PceInt               # REG_* FLAGS
    compiled::Union{Nothing, rgx.regex} # compiled regex
    registers::Union{Nothing, Vector{regmatch_t}} # \0-\9 matches
end

# PORT: regex.c initialiseRegex
@pce function initialiseRegex(
    re::PceRegex, pattern::CharArray, case_sensitive::BoolObj, syntax::Name,
    newline_sensitive::BoolObj
)::status
    isDefault(pattern) && (pattern = NAME_)
    isDefault(syntax) && (syntax = NAME_advanced)
    @assign re pattern pattern

    if isOff(case_sensitive)
        @assign re ignore_case ON
    else                                               # @default, @on
        @assign re ignore_case OFF
    end
    @assign re syntax syntax
    @assign re newline_sensitive (isOn(newline_sensitive) ? ON : OFF)

    re.compiled = nothing
    re.registers = nothing

    return SUCCEED
end

# PORT: regex.c unlink_registers
@pce function unlink_registers(re::PceRegex)::Nothing
    if re.registers !== nothing
        re.registers = nothing
    end
end

# PORT: regex.c unlink_compiled
@pce function unlink_compiled(re::PceRegex)::Nothing
    if re.compiled !== nothing
        re_free(re.compiled)

        re.compiled = nothing
    end
end

# PORT: regex.c unlinkRegex
@pce function unlinkRegex(re::PceRegex)::status
    unlink_registers(re)
    unlink_compiled(re)

    return SUCCEED
end

# PORT: regex.c storeRegex
@pce function storeRegex(re::PceRegex, file::FileObj)::status
    return storeSlotsObject(re, file)
end

# PORT: regex.c loadRegex
@pce function loadRegex(re::PceRegex, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(re, fd, def)

    re.registers = nothing
    re.compiled = nothing

    return SUCCEED
end

# PORT: regex.c cloneRegex
"C clears the two fields of `re`, not of `clone`."
@pce function cloneRegex(re::PceRegex, clone::PceRegex)::status
    clonePceSlots(re, clone)

    re.registers = nothing
    re.compiled = nothing

    return SUCCEED
end

# PORT: regex.c getConvertRegex
@pce function getConvertRegex(class::Class, name::PceAny)::Union{Nothing, PceRegex}
    return answerObject(GD.ClassRegex, name)
end

# PORT: regex.c patternRegex
@pce function patternRegex(re::PceRegex, pattern::StringObj)::status
    @assign re pattern pattern

    unlink_registers(re)
    unlink_compiled(re)

    return SUCCEED
end

# PORT: regex.c ignoreCaseRegex
@pce function ignoreCaseRegex(re::PceRegex, val::BoolObj)::status
    if re.ignore_case != val
        @assign re ignore_case val

        unlink_registers(re)
        unlink_compiled(re)                            # force recompilation
    end

    return SUCCEED
end

# PORT: regex.c newlineSensitiveRegex
@pce function newlineSensitiveRegex(re::PceRegex, val::BoolObj)::status
    if re.newline_sensitive != val
        @assign re newline_sensitive val

        unlink_registers(re)
        unlink_compiled(re)                            # force recompilation
    end

    return SUCCEED
end

# PORT: regex.c syntaxRegex
@pce function syntaxRegex(re::PceRegex, syntax::Name)::status
    if re.syntax != syntax
        @assign re syntax syntax

        unlink_registers(re)
        unlink_compiled(re)                            # force recompilation
    end

    return SUCCEED
end

# PORT: regex.c compileRegex
@pce function compileRegex(re::PceRegex, optimize::BoolObj)::status
    return SUCCEED                                     # backward compatibility
end

# PORT: regex.c error_regex
@pce function error_regex(re::PceRegex, rc::Int)::status
    if rc != REG_NOMATCH
        buf = zeros(UInt8, 1024)

        n = minPCE(re_error(rc, re.compiled, buf, sizeof(buf)), sizeof(buf))

        return errorPce(re, NAME_syntaxError, CtoName(String(buf[1:(n - 1)])))
    end

    return FAIL                                        # normal match failure
end

# PORT: regex.c RE_MATCH
const RE_MATCH = 0x0001
# PORT: regex.c RE_SEARCH
const RE_SEARCH = 0x0002

# PORT: regex.c ensure_compiled_regex
@pce function ensure_compiled_regex(re::PceRegex, flags::Int)::status
    myflags = Int(REG_NLANCH)                          # make ^$ match around \n

    isOn(re.ignore_case) && (myflags |= REG_ICASE)
    isOn(re.newline_sensitive) && (myflags |= REG_NLSTOP)
    flags & RE_MATCH != 0 && (myflags |= REG_BOSONLY)

    if re.syntax == NAME_basic
        myflags |= REG_BASIC
    elseif re.syntax == NAME_extended
        myflags |= REG_EXTENDED
    else
        myflags |= REG_ADVANCED
    end

    if re.compiled === nothing || isNil(re.re_flags) || valInt(re.re_flags) != myflags
        len = Ref(0)

        unlink_compiled(re)
        unlink_registers(re)

        ws = charArrayToCharW(re.pattern, len)
        compiled = rgx.regex()
        re.compiled = compiled
        rc = re_compileW(compiled, ws, len[], myflags)

        if rc == REG_OKAY
            re.registers = fill(regmatch_t(-1, -1), compiled.re_nsub + 1)
            @assign re re_flags toInt(myflags)
        else
            error_regex(re, rc)
            re.compiled = nothing

            return FAIL
        end
    end

    return SUCCEED
end

# C hands the engine a `charW *` that is no address: IDX2PTR(i) makes it from an index and PTR2IDX(p) takes the index out in
# the fetch functions. The engine here takes the index itself, so both have no Julia form; the text is this empty vector.
const NO_TEXT = charW[]

# PORT: regex.c re_fetch_string
@pce function re_fetch_string(at::Int, closure::PceString)::Int
    return str_fetch(closure, at)
end

# PORT: regex.c re_fetch_textbuffer
@pce function re_fetch_textbuffer(at::Int, closure::TextBuffer)::Int
    return fetch_textbuffer(closure, at)
end

# PORT: regex.c re_fetch_fragment
@pce function re_fetch_fragment(at::Int, closure::Fragment)::Int
    return fetch_textbuffer(closure.textbuffer, at + closure.start)
end

# PORT: regex.c search_string_regex
@pce function search_string_regex(re::PceRegex, s::PceString)::status
    ensure_compiled_regex(re, RE_SEARCH) || return FAIL
    compiled = re.compiled::rgx.regex

    rc = re_execW(
        compiled, NO_TEXT, 0, s.s_size, re_fetch_string, s, nothing,
        compiled.re_nsub + 1, re.registers, 0
    )

    if rc == 0
        return SUCCEED
    else
        return error_regex(re, rc)
    end
end

# PORT: regex.c re_fetch_ucs
@pce function re_fetch_ucs(at::Int, closure::Vector{charW})::Int
    return closure[at + 1]
end

# PORT: regex.c compile_search_regex
"""
Compile `re` for searching, raising an error if it is not a valid pattern.  For a caller that matches many times and wants
to know up front, as search_ucs_regex() cannot tell no match from an error.
"""
@pce function compile_search_regex(re::PceRegex)::status
    return ensure_compiled_regex(re, RE_SEARCH)
end

"Add `by` to both ends of the first `n` registers."
function _shift_registers(re::PceRegex, n::Int, by::Int)::Nothing
    registers = re.registers
    for i in 1:n
        r = (registers::Vector{regmatch_t})[i]
        (registers::Vector{regmatch_t})[i] = regmatch_t(r.rm_so + by, r.rm_eo + by)
    end
    return nothing
end

# PORT: regex.c search_ucs_regex
"""
Search `text[from..len)`, an array of code points that is not an object, for `re`.  The terminal matches the text of its
lines this way without turning them into a string first.  On success the registers are relative to the start of `text`; see
regex_register().
"""
@pce function search_ucs_regex(
    re::PceRegex, text::Vector{charW}, len::Int, from::Int
)::status
    eflags = 0

    from > len && return FAIL
    ensure_compiled_regex(re, RE_SEARCH) || return FAIL
    compiled = re.compiled::rgx.regex
    from > 0 && text[from] != UInt32('\n') && (eflags |= REG_NOTBOL)

    rc = re_execW(
        compiled, NO_TEXT, from, len - from, re_fetch_ucs, text, nothing,
        compiled.re_nsub + 1, re.registers, Int(eflags)
    )
    if rc == 0
        registers = re.registers
        for n in 0:(compiled.re_nsub)
            r = (registers::Vector{regmatch_t})[n + 1]
            if r.rm_so >= 0
                (registers::Vector{regmatch_t})[n + 1] = regmatch_t(
                    r.rm_so + from, r.rm_eo + from
                )
            end
        end
        return SUCCEED
    end

    return error_regex(re, rc)
end

# PORT: regex.c regex_register
"""
Where register `n` of the last match is.  Fails if there is no such register or it did not take part in the match.
"""
@pce function regex_register(re::PceRegex, n::Int, start::Ref{Int}, end_::Ref{Int})::Bool
    if n < 0 || re.compiled === nothing || n > re.compiled.re_nsub ||
        re.registers[n + 1].rm_so < 0
        return false
    end

    start[] = (re.registers::Vector{regmatch_t})[n + 1].rm_so
    end_[] = (re.registers::Vector{regmatch_t})[n + 1].rm_eo
    return true
end

# PORT: regex.c search_regex
@pce function search_regex(
    re::PceRegex, obj::PceAny, start::PceInt, end_::PceInt,
    sp::Union{Nothing, Ref{Int}}, ep::Union{Nothing, Ref{Int}}, flags::Int
)::status
    if instanceOfObject(obj, GD.ClassCharArray)
        s = CharArray(obj).data                        # TBD: 16-bit?

        return search_text_regex(
            re, start, end_, sp, ep, flags, s.s_size, re_fetch_string, s
        )
    elseif instanceOfObject(obj, GD.ClassTextBuffer)
        tb = TextBuffer(obj)

        return search_text_regex(
            re, start, end_, sp, ep, flags, tb.size, re_fetch_textbuffer, tb
        )
    elseif instanceOfObject(obj, GD.ClassFragment)
        frag = Fragment(obj)

        return search_text_regex(
            re, start, end_, sp, ep, flags, frag.length, re_fetch_fragment, frag
        )
    else
        return FAIL
    end
end

# ORIGINAL: the rest of C's search_regex(): `fetch` and `closure`, which C holds in two variables, each have the type of their branch here.
"Search the `len` characters that `fetch(i, closure)` gives."
Base.@constprop :none function search_text_regex(
    re::PceRegex, @nospecialize(start::PceInt), @nospecialize(end_::PceInt),
    @nospecialize(sp::Union{Nothing, Ref{Int}}),
    @nospecialize(ep::Union{Nothing, Ref{Int}}),
    flags::Int, len::Int, fetch::F, closure::D
)::status where {F, D}
    eflags = 0

    if isDefault(end_)
        to = len
    else
        to = valInt(end_)
        to < 0 && (to = 0)
        to > len && (to = len)
    end

    if isDefault(start)
        from = 0
    else
        from = valInt(start)
        from < 0 && (from = 0)
        from > len && (from = len)
    end

    sp !== nothing && (sp[] = from)
    ep !== nothing && (ep[] = to)

    if from <= to                                      # forwards
        # partial match, check ends
        from > 0 && fetch(from - 1, closure) != Int('\n') && (eflags |= REG_NOTBOL)
        to < len && fetch(to, closure) != Int('\n') && (eflags |= REG_NOTEOL)

        ensure_compiled_regex(re, flags) || return FAIL # RE_SEARCH/RE_MATCH
        compiled = re.compiled::rgx.regex

        rc = re_execW(
            compiled, NO_TEXT, from, to - from, fetch, closure, nothing,
            compiled.re_nsub + 1, re.registers, Int(eflags)
        )
        if rc == 0
            from != 0 && _shift_registers(re, compiled.re_nsub + 1, from)
            return SUCCEED
        else
            return error_regex(re, rc)
        end
    else                                               # backward search
        match = -1

        ensure_compiled_regex(re, RE_MATCH) || return FAIL
        compiled = re.compiled::rgx.regex

        from < len && fetch(from, closure) != Int('\n') && (eflags |= REG_NOTEOL)

        for here in from:-1:to
            eflags &= ~Int(REG_NOTBOL)

            here > 0 && fetch(here - 1, closure) != Int('\n') && (eflags |= REG_NOTBOL)

            rc = re_execW(
                compiled, NO_TEXT, here, from - here, fetch, closure, nothing,
                compiled.re_nsub + 1, re.registers, Int(eflags)
            )
            if rc == REG_NOMATCH
                match == -1 && continue
                rc = re_execW(
                    compiled, NO_TEXT, match, from - match, fetch, closure, nothing,
                    compiled.re_nsub + 1, re.registers, 0
                )
                @pceassert rc == REG_OKAY
                @label adjust
                if flags == RE_MATCH
                    match + (re.registers::Vector{regmatch_t})[1].rm_eo != from &&
                        return FAIL
                end

                _shift_registers(re, compiled.re_nsub + 1, match)

                return SUCCEED
            elseif rc == REG_OKAY
                match = here
                here == to && @goto adjust
                continue
            else
                return error_regex(re, rc)
            end
        end
        return FAIL                                    # no match
    end
end

# PORT: regex.c searchRegex
@pce function searchRegex(re::PceRegex, obj::PceAny, start::PceInt, end_::PceInt)::status
    return search_regex(re, obj, start, end_, nothing, nothing, RE_SEARCH)
end

# PORT: regex.c getSearchRegex
@pce function getSearchRegex(
    re::PceRegex, obj::PceAny, start::PceInt, end_::PceInt
)::PceInt
    searchRegex(re, obj, start, end_) || return nothing

    return getRegisterStartRegex(re, ZERO)
end

# PORT: regex.c getMatchRegex
@pce function getMatchRegex(
    re::PceRegex, obj::PceAny, start::PceInt, end_::PceInt
)::PceInt
    if search_regex(re, obj, start, end_, nothing, nothing, RE_MATCH)
        return toInt(
            (re.registers::Vector{regmatch_t})[1].rm_eo -
            (re.registers::Vector{regmatch_t})[1].rm_so
        )
    end

    return nothing
end

# PORT: regex.c matchRegex
@pce function matchRegex(re::PceRegex, obj::PceAny, start::PceInt, end_::PceInt)::status
    return getMatchRegex(re, obj, start, end_) !== nothing
end

# PORT: regex.c validRegister
@inline validRegister(re::PceRegex, n::Int)::Bool =
    n >= 0 && re.compiled !== nothing && n <= re.compiled.re_nsub

# PORT: regex.c getRegisterStartRegex
@pce function getRegisterStartRegex(re::PceRegex, which::PceInt)::PceInt
    n = isDefault(which) ? 0 : valInt(which)

    validRegister(re, n) || return nothing

    return toInt((re.registers::Vector{regmatch_t})[n + 1].rm_so)
end

# PORT: regex.c getRegisterEndRegex
@pce function getRegisterEndRegex(re::PceRegex, which::PceInt)::PceInt
    n = isDefault(which) ? 0 : valInt(which)

    validRegister(re, n) || return nothing

    return toInt((re.registers::Vector{regmatch_t})[n + 1].rm_eo)
end

# PORT: regex.c getRegisterSizeRegex
@pce function getRegisterSizeRegex(re::PceRegex, which::PceInt)::PceInt
    n = isDefault(which) ? 0 : valInt(which)

    validRegister(re, n) || return nothing

    return toInt(
        (re.registers::Vector{regmatch_t})[n + 1].rm_eo -
        (re.registers::Vector{regmatch_t})[n + 1].rm_so
    )
end

# PORT: regex.c getRegisterValueRegex
"C declares the result a CharArray; with a `type` it is what that type makes of it, a number for `int`."
@pce function getRegisterValueRegex(
    re::PceRegex, obj::PceAny, which::PceInt, type::PceType
)::PceAny
    n = isDefault(which) ? 0 : valInt(which)

    validRegister(re, n) || return nothing

    argv = PceAny[
        toInt((re.registers::Vector{regmatch_t})[n + 1].rm_so),
        toInt((re.registers::Vector{regmatch_t})[n + 1].rm_eo)
    ]

    rval = getv(obj, NAME_sub, 2, argv)
    rval !== nothing && notDefault(type) && return checkType(rval, type, obj)

    return rval
end

# PORT: regex.c registerValueRegex
@pce function registerValueRegex(
    re::PceRegex, obj::PceAny, value::CharArray, which::PceInt
)::status
    n = isDefault(which) ? 0 : valInt(which)

    validRegister(re, n) || return FAIL

    start = (re.registers::Vector{regmatch_t})[n + 1].rm_so
    len = (re.registers::Vector{regmatch_t})[n + 1].rm_eo - start
    shift = valInt(getSizeCharArray(value)) - len

    argv = PceAny[toInt(start), toInt(len)]

    if sendv(obj, NAME_delete, 2, argv) &&
        ((argv[2] = value); true) &&
        sendv(obj, NAME_insert, 2, argv)
        registers = re.registers
        for i in 1:(re.compiled.re_nsub + 1)
            r = (registers::Vector{regmatch_t})[i]
            so = r.rm_so > start ? r.rm_so + shift : r.rm_so
            eo = r.rm_eo >= start ? r.rm_eo + shift : r.rm_eo
            (registers::Vector{regmatch_t})[i] = regmatch_t(so, eo)
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: regex.c replaceRegex
@pce function replaceRegex(re::PceRegex, obj::PceAny, value::CharArray)::status
    s = value.data
    # DIVERGES: a replacement of more than FORMATSIZE characters throws a BoundsError.
    buf = LocalString(s.s_iswide, FORMATSIZE)
    size = s.s_size

    i = 0
    o = 0
    while i < size
        c = str_fetch(s, i)

        # only POSIX '0'..'9'
        if c == UInt32('\\') &&
            UInt32('0') <= (c2 = str_fetch(s, i + 1)) <= UInt32('9')
            reg = toInt(c2 - UInt32('0'))

            if (rval = getRegisterValueRegex(re, obj, reg, DEFAULT)) !== nothing
                ca = CharArray(rval)
                str_ncpy(buf, o, ca.data, 0, ca.data.s_size)
                o += ca.data.s_size
                i += 2
                continue
            else
                i += 2
                continue
            end
        end
        str_store(buf, o, c)
        o += 1
        i += 1
    end
    buf.s_size = o

    repl = StringToScratchCharArray(buf)
    rc = registerValueRegex(re, obj, repl, ZERO)
    doneScratchCharArray(repl)

    return rc
end

# PORT: regex.c getRegistersRegex
@pce function getRegistersRegex(re::PceRegex)::PceInt
    compileRegex(re, DEFAULT) || return nothing

    return toInt(re.compiled.re_nsub)
end

# ── MISCELLANEOUS ────────────────────────────────────────────────────────────────────────────────────────

# PORT: regex.c forAllRegex
@pce function forAllRegex(
    re::PceRegex, obj::PceAny, code::Code, from::PceInt, to::PceInt
)::status
    s = Ref(0)
    e = Ref(0)

    isDefault(from) && (from = ZERO)

    while search_regex(re, obj, from, to, s, e, RE_SEARCH)
        oe = (re.registers::Vector{regmatch_t})[1].rm_eo
        se = (re.registers::Vector{regmatch_t})[1].rm_so
        dir = s[] < e[] ? 1 : -1

        atend = oe == e[]
        moved = se != s[]
        empty = oe == se

        @TRY forwardCode(code, re, obj)

        ne = (re.registers::Vector{regmatch_t})[1].rm_eo

        if moved || !empty
            from = toInt(ne)
        elseif atend
            break
        else
            from = toInt(ne + dir)
        end
    end

    return SUCCEED
end

# PORT: regex.c getPrintNameRegex
@pce function getPrintNameRegex(re::PceRegex)::CharArray
    return re.pattern
end

# PORT: regex.c getQuoteRegex
@pce function getQuoteRegex(re::PceRegex, ca::CharArray)::Union{Nothing, StringObj}
    s = ca.data
    size = s.s_size
    # DIVERGES: a quoted text of more than LINESIZE characters throws a BoundsError.
    buf = LocalString(s.s_iswide, LINESIZE)
    o = 0

    if str_fetch(s, 0) == UInt32('^')
        str_store(buf, o, UInt32('\\'))
        o += 1
    end

    for i in 0:(size - 1)
        c = str_fetch(s, i)

        if c == UInt32('?') || c == UInt32('[') || c == UInt32(']') || c == UInt32('\\') ||
            c == UInt32('*') || c == UInt32('+') || c == UInt32('.') || c == UInt32('{') ||
            c == UInt32('}')
            str_store(buf, o, UInt32('\\'))
            o += 1
        elseif c == UInt32('$')
            if i == size - 1
                str_store(buf, o, UInt32('\\'))
                o += 1
            end
        end

        str_store(buf, o, c)
        o += 1
    end

    buf.s_size = o

    return StringToString(buf)
end

# PORT: regex.c filePatternRegex
"The pattern of a file name as a regular expression; `_byteat` gives the 0 that ends the C string, and 0 after it."
@pce function filePatternRegex(re::PceRegex, file_pattern::CharArray)::status
    text = codeunits(strName(file_pattern))
    q = UInt8[]
    s = 1

    while _byteat(text, s) != 0
        c = _byteat(text, s)
        if c == UInt8('*')
            push!(q, UInt8('.'))
            push!(q, UInt8('*'))
        elseif c == UInt8('?')
            push!(q, UInt8('.'))
        elseif c == UInt8('\\')
            push!(q, c)
            s += 1
            push!(q, _byteat(text, s))
        elseif c == UInt8('[')
            while true
                c = _byteat(text, s)
                push!(q, c)
                c == 0 && break
                s += 1
                c != UInt8(']') || break
            end
        elseif c == UInt8('{')
            push!(q, UInt8('\\'))
            push!(q, UInt8('('))
            while (c = _byteat(text, s)) != 0 && c != UInt8('}')
                if c == UInt8(',')
                    push!(q, UInt8('\\'))
                    push!(q, UInt8('|'))
                else
                    push!(q, c)
                end
                s += 1
            end
            if c == UInt8('}')
                push!(q, UInt8('\\'))
                push!(q, UInt8(')'))
            end
        elseif c == UInt8('.') || c == UInt8('+')
            push!(q, UInt8('\\'))
            push!(q, c)
        else
            push!(q, c)
        end
        s += 1
    end
    push!(q, UInt8('$'))
    push!(q, EOS)

    return patternRegex(re, CtoString(String(q[1:(findfirst(iszero, q)::Int - 1)])))
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: regex.c T_initialise as T_initialise_regex
const T_initialise_regex = [
    "pattern=[char_array]", "case_sensitive=[bool]",
    "syntax=[{basic,extended,advanced}]",
    "newline_sensitive=[bool]"
]
# PORT: regex.c T_forAll as T_forAll_regex
const T_forAll_regex = [
    "in=char_array|text_buffer|fragment",
    "action=code", "from=[int]", "to=[int]"
]
# PORT: regex.c T_inAchar_arrayOtext_bufferOfragment_startADintD_endADintD as T_inAchar_arrayOtext_bufferOfragment_startADintD_endADintD_regex
const T_inAchar_arrayOtext_bufferOfragment_startADintD_endADintD_regex = [
    "in=char_array|text_buffer|fragment", "start=[int]", "end=[int]"
]
# PORT: regex.c T_gregisterValue as T_gregisterValue_regex
const T_gregisterValue_regex = ["in=object", "register=[0..9]", "type=[type]"]
# PORT: regex.c T_replace as T_replace_regex
const T_replace_regex = ["in=object", "value=char_array"]
# PORT: regex.c T_sregisterValue as T_sregisterValue_regex
const T_sregisterValue_regex = ["in=object", "value=char_array", "register=[0..9]"]

# Instance Variables

# PORT: regex.c var_regex
const var_regex = vardecl[
    SV(NAME_pattern, "char_array", IV_GET | IV_STORE, patternRegex,
        NAME_pattern, "Pattern to search for"),
    SV(NAME_syntax, "{basic,extended,advanced}", IV_GET | IV_STORE, syntaxRegex,
        NAME_pattern, "Regex syntax used"),
    SV(NAME_ignoreCase, "bool", IV_GET | IV_STORE, ignoreCaseRegex,
        NAME_pattern, "Ignore case while matching?"),
    SV(NAME_newlineSensitive, "bool", IV_GET | IV_STORE, newlineSensitiveRegex,
        NAME_pattern, "If @on, . and [^...] do not match a newline"),
    IV(NAME_flags, "int*", IV_NONE,
        NAME_internal, "REG_* flags"),
    IV(NAME_compiled, "alien:regex_t*", IV_NONE,
        NAME_internal, "Buffer holding compiled pattern"),
    IV(NAME_registers, "alien:regmatch_t*", IV_NONE,
        NAME_internal, "Registers for (sub-)matches")
]

# Send Methods

# PORT: regex.c send_regex
const send_regex = senddecl[
    SM(NAME_initialise, 4, T_initialise_regex, initialiseRegex,
        DEFAULT, "Create regex from pattern"),
    SM(NAME_unlink, 0, nothing, unlinkRegex,
        DEFAULT, "Deallocate private storage"),
    SM(NAME_compile, 1, "optimise=[bool]", compileRegex,
        NAME_compilation, "Compile expression (optimized)"),
    SM(NAME_forAll, 4, T_forAll_regex, forAllRegex,
        NAME_iterate, "Run code on each match"),
    SM(NAME_filePattern, 1, "file_pattern=char_array", filePatternRegex,
        NAME_pattern, "Translate file-pattern to regex and ->pattern"),
    SM(NAME_registerValue, 3, T_sregisterValue_regex, registerValueRegex,
        NAME_registers, "Replace indicated register"),
    SM(NAME_replace, 2, T_replace_regex, replaceRegex,
        NAME_registers, "Replace last match which char_array"),
    SM(NAME_match, 3, T_inAchar_arrayOtext_bufferOfragment_startADintD_endADintD_regex,
        matchRegex,
        NAME_search, "Match regex at indicated position"),
    SM(NAME_search, 3, T_inAchar_arrayOtext_bufferOfragment_startADintD_endADintD_regex,
        searchRegex,
        NAME_search, "Search regex in object in range [start,end)")
]

# Get Methods

# PORT: regex.c get_regex
const get_regex = getdecl[
    GM(NAME_convert, 1, "regex", "char_array", getConvertRegex,
        NAME_conversion, "Converts char_array to regex(pattern)"),
    GM(NAME_quote, 1, "quoted=string", "pattern=char_array", getQuoteRegex,
        NAME_pattern, "Quoted version of argument"),
    GM(NAME_registerEnd, 1, "index=int", "register=[0..9]", getRegisterEndRegex,
        NAME_registers, "End index of register or match"),
    GM(NAME_registerSize, 1, "characters=int", "register=[0..9]", getRegisterSizeRegex,
        NAME_registers, "# characters in register or match"),
    GM(NAME_registerStart, 1, "index=int", "register=[0..9]", getRegisterStartRegex,
        NAME_registers, "Start index of register or match"),
    GM(NAME_registerValue, 3, "register=any", T_gregisterValue_regex, getRegisterValueRegex,
        NAME_registers, "PceString of specified register or match"),
    GM(NAME_registers, 0, "registers=int", nothing, getRegistersRegex,
        NAME_registers, "Number of \\( ... \\) pairs in pattern"),
    GM(NAME_match, 3, "length=int",
        T_inAchar_arrayOtext_bufferOfragment_startADintD_endADintD_regex, getMatchRegex,
        NAME_search, "Length of match at indicated position"),
    GM(NAME_search, 3, "start=int",
        T_inAchar_arrayOtext_bufferOfragment_startADintD_endADintD_regex, getSearchRegex,
        NAME_search, "->search and return start-position of match"),
    GM(NAME_printName, 0, "char_array", nothing, getPrintNameRegex,
        NAME_textual, "Same as <-pattern (support text_item)")
]

# Resources

# PORT: regex.c rc_regex
const rc_regex = nothing

# Class Declaration

# PORT: regex.c regex_termnames
const regex_termnames = [NAME_pattern]

# PORT: regex.c regex_decls
const regex_decls = @ClassDecl var_regex send_regex get_regex rc_regex 1 regex_termnames

# PORT: regex.c makeClassRegex
@pce function makeClassRegex(class::Class)::status
    declareClass(class, regex_decls)
    setLoadStoreFunctionClass(class, SendFunc(loadRegex), SendFunc(storeRegex))
    setCloneFunctionClass(class, SendFunc(cloneRegex))

    return SUCCEED
end
