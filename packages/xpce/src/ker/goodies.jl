# UPSTREAM: swipl-devel packages/xpce/src/ker/goodies.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# Two C functions stand in for the C library where it lacks them and are not here: stpcpy (without HAVE_STPCPY, as on Windows: it
# appends to a buffer and gives the new end, here texts are joined) and c99_snprintf (Windows: _vsnprintf() with the result and the
# final 0 of snprintf(); texts are made with `string` and `@sprintf`, which have no buffer to overflow).

# PORT: goodies.c atexit_entry
mutable struct atexit_entry
    var"function"::Function
    next::Union{Nothing, atexit_entry}
end

# PORT: goodies.c exit_running as goodies_state
"The changing statics of goodies.c."
mutable struct goodies_state
    nth::Int                                        # sysPce(): how often it was called
    atexit_head::Union{Nothing, atexit_entry}
    atexit_tail::Union{Nothing, atexit_entry}
    exit_running::Int
end
const S_goodies = goodies_state(0, nothing, nothing, 0)

"The byte at `s[i]` of a C string, 0 from its end on."
@inline cbyte_goodies(s::String, i::Int)::UInt8 = i <= ncodeunits(s) ? codeunit(s, i) : 0x00

# C's snprintf() with one number, and with a `*` width or precision before it. The text is as long as the first call says, which
# is what the C reaches by doubling its buffer.
const CSNPRINTF = Sys.iswindows() ? :_snprintf : :snprintf
for T in (:Cint, :Cdouble)
    @eval function cformat_goodies(fmt::String, a::$T)::String
        n = Int(
            @ccall $CSNPRINTF(C_NULL::Ptr{UInt8}, 0::Csize_t, fmt::Cstring; a::$T)::Cint
        )
        n > 0 || return ""
        buf = Vector{UInt8}(undef, n + 1)
        @ccall $CSNPRINTF(buf::Ptr{UInt8}, (n + 1)::Csize_t, fmt::Cstring; a::$T)::Cint
        return String(resize!(buf, n))
    end
    @eval function cformat_goodies(fmt::String, arg::Int, a::$T)::String
        w = arg % Cint
        n = Int(
            @ccall $CSNPRINTF(
                C_NULL::Ptr{UInt8}, 0::Csize_t, fmt::Cstring; w::Cint, a::$T
            )::Cint
        )
        n > 0 || return ""
        buf = Vector{UInt8}(undef, n + 1)
        @ccall $CSNPRINTF(
            buf::Ptr{UInt8}, (n + 1)::Csize_t, fmt::Cstring; w::Cint, a::$T
        )::Cint
        return String(resize!(buf, n))
    end
end

"C's `strtod(s, &end)`: the number and the position of the first byte not read (1 when there is no number)."
function strtod_goodies(s::String)::Tuple{Float64, Int}
    e = Ref(Ptr{UInt8}(0))
    return GC.@preserve s begin
        p = pointer(s)
        v = @ccall strtod(p::Ptr{UInt8}, e::Ptr{Ptr{UInt8}})::Cdouble
        (v, Int(e[] - p) + 1)
    end
end

"C's `localeconv()->decimal_point`, the first field of the struct."
decimal_point_goodies()::String =
    unsafe_string(unsafe_load(Ptr{Ptr{UInt8}}(@ccall localeconv()::Ptr{Cvoid})))

# PORT: goodies.c rdouble
@pce function rdouble(f::Float64)::Int
    f > 0.0 && return unsafe_trunc(Int, f + 0.4999999)
    return unsafe_trunc(Int, f - 0.4999999)
end

# PORT: goodies.c isqrt as isqrtPCE
"The square root of `a` as an integer (the branch without BITSHIFT_SQRT)."
@pce function isqrtPCE(a::Int)::Int
    if a < 0
        return errorPce(NAME_sqrt, NAME_domainError, toInt(a))
    end

    return rdouble(sqrt(Float64(a)))
end

# PORT: goodies.c distance
@pce function distance(x1::Int, y1::Int, x2::Int, y2::Int)::Int
    dx, dy = Float64(x1 - x2), Float64(y1 - y2)

    return rfloat(sqrt(dx * dx + dy * dy))
end

# PORT: goodies.c rfloat
@pce function rfloat(f::Float64)::Int
    f > 0.0 && return Int(unsafe_trunc(Int32, f + 0.4999999))
    return Int(unsafe_trunc(Int32, f - 0.4999999))
end

# ── STRING <-> NUMBER ───────────────────────────────────────────────────────

# `cstrtod()` is like strtod(), but not locale dependent. It is used for translating things such as resource values.
# Switching LC_NUMERIC around strtod() would not be thread-safe.

# PORT: goodies.c cisdigit
@inline cisdigit(c::Integer)::Bool = UInt8('0') <= c <= UInt8('9')

# PORT: goodies.c number_length
"""
The length of the number at the start of `in`: `[sign] digits [.digits] [e[sign]digits]`, where the integer part may be omitted.
0 if there is no number.
"""
@pce function number_length(in_::String)::Int
    s = 1

    if (cbyte_goodies(in_, s) == UInt8('-') || cbyte_goodies(in_, s) == UInt8('+')) &&
        cisdigit(cbyte_goodies(in_, s + 1))
        s += 1
    end
    if cisdigit(cbyte_goodies(in_, s))
        while cisdigit(cbyte_goodies(in_, s))
            s += 1
        end
    elseif !(cbyte_goodies(in_, s) == UInt8('.') && cisdigit(cbyte_goodies(in_, s + 1)))
        return 0
    end
    if cbyte_goodies(in_, s) == UInt8('.') && cisdigit(cbyte_goodies(in_, s + 1))
        s += 1
        while cisdigit(cbyte_goodies(in_, s))
            s += 1
        end
    end
    if cbyte_goodies(in_, s) == UInt8('e') || cbyte_goodies(in_, s) == UInt8('E')
        e = s + 1

        if cbyte_goodies(in_, e) == UInt8('-') || cbyte_goodies(in_, e) == UInt8('+')
            e += 1
        end
        if cisdigit(cbyte_goodies(in_, e))
            while cisdigit(cbyte_goodies(in_, e))
                e += 1
            end
            s = e
        end
    end

    return s - 1
end

# PORT: goodies.c cstrtod
"""
Convert the number at the start of `in_`; `end_` becomes the position of the first byte that is not read (1: no number).
Adding up the digits ourselves is not exact, so we let strtod() do it, after replacing the `.` by the decimal point of the locale.
"""
@pce function cstrtod(in_::String, end_::Ref{Int})::Float64
    len = number_length(in_)

    end_[] = 1
    len == 0 && return 0.0

    buf = replace(String(codeunits(in_)[1:len]), "." => decimal_point_goodies())
    rval, _ = strtod_goodies(buf)
    end_[] = 1 + len

    return rval
end

# PORT: goodies.c cwcstod
"`cstrtod()` of the wide text at `in_[at]`; `end_` becomes the position in `in_` of the first character that is not read."
@pce function cwcstod(in_::AbstractVector{charW}, at::Int, end_::Ref{Int})::Float64
    len = 0
    while at + len <= length(in_) && in_[at + len] != 0 && in_[at + len] < 128 &&
          Char(in_[at + len]) in "0123456789+-.eE"
        len += 1
    end

    buf = String(UInt8[in_[at + i] % UInt8 for i in 0:(len - 1)])
    e = Ref(0)
    rval = cstrtod(buf, e)
    end_[] = at + (e[] - 1)

    return rval
end

# ── TAGGED NUMBERS ──────────────────────────────────────────────────────────

# PORT: goodies.c valNumShortest
"""
An xpce number is a double whose least significant bit holds the tag. Of the two doubles it may have been, return the one that is
written with the fewest digits: 0.6 rather than 0.5999999999999999. This is meant for where a number leaves xpce, to Prolog or as
text.
"""
@pce function valNumShortest(n::Num)::Float64
    u = (n::TaggedNum).u
    d0 = reinterpret(Float64, u & ~INT_MASK)
    if d0 == floor(d0) || !isfinite(d0)
        return d0                           # integral: no digits after .
    end
    d1 = reinterpret(Float64, u | INT_MASK)

    for digits in 15:16
        for k in 0:1
            v, _ = strtod_goodies(cformat_goodies("%.*g", digits, k == 0 ? d0 : d1))
            if v == d0 || v == d1
                return v
            end
        end
    end

    return d0
end

# PORT: goodies.c formatNum
"""
Write an xpce number with as few digits as needed to read it back, as Prolog writes floats. The text does not depend on the
locale. It is the result here; C writes it in the caller's buffer.
"""
@pce function formatNum(n::Num)::String
    v = valNumShortest(n)
    buf = ""

    if v == floor(v) && abs(v) < 1e15
        buf = cformat_goodies("%.0f", v)
    else
        for digits in 15:17
            buf = cformat_goodies("%.*g", digits, v)
            strtod_goodies(buf)[1] == v && break
        end
        dp = decimal_point_goodies()
        if dp != "."                        # locale point -> '.'
            buf = replace(buf, dp => "."; count=1)
        end
    end

    return buf
end

# ── STRINGS ─────────────────────────────────────────────────────────────────

# PORT: goodies.c strcpyskip
"Copy `f` with its NUL to `t[at]` and return the position of the NUL."
@pce function strcpyskip(t::Vector{UInt8}, at::Int, f::String)::Int
    i = 1
    while (t[at] = cbyte_goodies(f, i)) != 0x00
        at += 1
        i += 1
    end

    return at
end

# PORT: goodies.c prefixstr
"`s2` is a prefix of `s1`."
@pce function prefixstr(s1::String, s2::String)::status
    i = 1
    while cbyte_goodies(s1, i) == cbyte_goodies(s2, i) && cbyte_goodies(s2, i) != 0x00
        i += 1
    end

    return cbyte_goodies(s2, i) == EOS
end

"C's `tolower(*s)` of a `char`, which is signed."
@inline lower_goodies(s::String, i::Int)::Int = tolower(cbyte_goodies(s, i) % Int8)

# PORT: goodies.c streq_ignore_case
@pce function streq_ignore_case(s1::String, s2::String)::status
    i = 1
    while lower_goodies(s1, i) == lower_goodies(s2, i) && cbyte_goodies(s2, i) != 0x00
        i += 1
    end

    return cbyte_goodies(s1, i) == EOS && cbyte_goodies(s2, i) == EOS
end

# PORT: goodies.c checkSummaryCharp
@pce function checkSummaryCharp(classname::Name, name::Name, s::String)::Nothing
    l = 0
    while l < 70 && cbyte_goodies(s, l + 1) != 0x00
        c = cbyte_goodies(s, l + 1)
        if !((c >= UInt8(' ') && c < 127) || c == UInt8('\t'))
            sysPce("%s (%s): Bad summary string", pp(classname), pp(name))
        end
        l += 1
    end
    if cbyte_goodies(s, l + 1) != EOS || (l != 0 && l < 5)
        sysPce(
            "%s (%s): Bad summary string: %s", pp(classname), pp(name),
            String(codeunits(s)[(l + 1):end])
        )
    end
end

# PORT: goodies.c chrName
@pce function chrName(chr::Int)::Union{Nothing, Name}
    chr == ESC && return NAME_ESC
    chr == Int(' ') && return NAME_SPC
    chr == Int('\t') && return NAME_TAB
    chr == Int('\b') && return NAME_BS
    chr == Int('\r') && return NAME_RET
    chr == Int('\n') && return NAME_LFD
    chr == DEL && return NAME_DEL

    return nothing
end

# PORT: goodies.c characterName
"""
Emacs character name mapping (in this order)

    C-  (Control)
    M-  (Meta)
    S-  (Shift)
    s-  (Super)     SDL3 "GUI" key: Window key or Apple Command key
    H-  (Hyper)
    A-  (Alt)
"""
@pce function characterName(chr::PceAny)::Union{Nothing, Name}
    out = IOBuffer()
    ctrl = shift = gui = meta = false
    name::Union{Nothing, Name} = nothing
    c = -1                                  # EOF

    if instanceOfObject(chr, GD.ClassEvent)
        ev::EventObj = chr

        if isInteger(ev.id)
            c = valInt(ev.id)
            if c == Int(' ')
                name = NAME_SPC
            end
        else
            name = ev.id
        end
        btns = valInt(ev.buttons)
        ctrl = btns & BUTTON_control != 0
        meta = btns & BUTTON_meta != 0
        shift = btns & BUTTON_shift != 0
        gui = btns & BUTTON_gui != 0
    else
        if isInteger(chr)
            c = valInt(chr)
            name = chrName(c)
            ctrl = c < Int(' ') && name === nothing
        else
            return chr
        end
    end

    if name == NAME_ESC
        return UTF8ToName("\\e")
    end

    meta && print(out, "\\e")               # TBD: Turn into M- and use as second
    ctrl && print(out, "\\C-")
    if shift && (ctrl || meta || gui || name !== nothing)
        print(out, "\\S-")
    end
    gui && print(out, "\\s-")

    if name !== nothing
        s = nameToUTF8(name)

        if ncodeunits(s) > 1 && UInt8('a') <= codeunit(s, 1) <= UInt8('z')      # islower()
            print(out, '<', s, '>')
        else
            print(out, s)
        end
    else
        if c < Int(' ')
            write(out, tolower(c + Int('@')) % UInt8)
        else
            utf8 = Vector{UInt8}(undef, 8)
            e = utf8_put_char(utf8, 1, c)
            write(out, @view utf8[1:(e - 1)])
        end
    end

    return UTF8ToName(String(take!(out)))
end

# ── WRITEF ──────────────────────────────────────────────────────────────────

"C's `va_arg(args, Any)`, the `n`-th time. `args` has values of any type: `_get_result` finds the `Any` by tests of the type."
@inline va_arg_goodies(args::Tuple, n::Int)::PceAny =
    n <= length(args) ? _get_result(args[n]) : nothing

# PORT: goodies.c writef_arguments
"Take from `args` (C: the `va_list`) the objects the format `fm` asks for; `argc` becomes their number."
@pce function writef_arguments(
    fm::String, args::Tuple, argc::Ref{Int}, argv::AbstractVector{PceAny}
)::status
    ac = 0
    f = 1

    while true
        c = cbyte_goodies(fm, f)
        c == 0x00 && break
        if c == UInt8('\\')
            f += 1
            if cbyte_goodies(fm, f) != 0x00
                f += 1
            end
        elseif c == UInt8('%')
            f += 1
            c = cbyte_goodies(fm, f)
            if c == UInt8('%')
                f += 1
                continue
            end
            if c == UInt8('+') || c == UInt8('-') || c == UInt8(' ') || c == UInt8('#')
                f += 1
            end
            if cbyte_goodies(fm, f) == UInt8('*')
                ac += 1
                argv[ac] = va_arg_goodies(args, ac)
            else
                while cisdigit(cbyte_goodies(fm, f)) || cbyte_goodies(fm, f) == UInt8('.')
                    f += 1
                end
            end
            if cbyte_goodies(fm, f) != 0x00
                f += 1
                ac += 1
                argv[ac] = va_arg_goodies(args, ac)
            end
        else
            f += 1
        end
    end

    argc[] = ac

    return SUCCEED
end

# PORT: goodies.c vwritef
@pce function vwritef(fm::String, args::Tuple)::Nothing
    argv = Vector{PceAny}(nothing, max(VA_PCE_MAX_ARGS, ncodeunits(fm)))
    argc = Ref(0)

    writef_arguments(fm, args, argc, argv)
    ca = CtoScratchCharArray(fm)
    @ServiceMode PCE_EXEC_SERVICE formatPcev(GD.PCE, ca, argc[], argv)
    doneScratchCharArray(ca)
end

# PORT: goodies.c writef
Base.@constprop :none Base.@nospecializeinfer function writef(
    fm::String, @nospecialize(args...)
)::Nothing
    return vwritef(fm, args)
end

# PORT: goodies.c NOT_SET
const NOT_SET = typemax(Int32)

# The output functions of swritefv() are called as `out(closure, c)`. A C `char` is signed, so PutString passes the bytes from
# 0x80 on as C does.

# PORT: goodies.c PutString
"C's PutString of the text `s`."
function PutString(out::F, closure::C, s::String)::Bool where {F <: Function, C}
    for b in codeunits(s)
        out(closure, (b % Int8) % UInt32) || return false
    end
    return true
end

# PORT: goodies.c put_string
function put_string(out::F, closure::C, s::PceString)::Bool where {F <: Function, C}
    if isstrA(s)
        for i in 0:(s.s_size - 1)
            out(closure, str_fetchA(s, i) % UInt32) || return false
        end
    else
        for i in 0:(s.s_size - 1)
            out(closure, str_fetchW(s, i) % UInt32) || return false
        end
    end

    return true
end

# PORT: goodies.c put_markup_char
"Emit `c` as Pango (XML) markup text."
function put_markup_char(out::F, closure::C, c::UInt32)::Bool where {F <: Function, C}
    c == UInt32('&') && return PutString(out, closure, "&amp;")
    c == UInt32('<') && return PutString(out, closure, "&lt;")
    c == UInt32('>') && return PutString(out, closure, "&gt;")
    c == UInt32('"') && return PutString(out, closure, "&quot;")
    c == UInt32('\'') && return PutString(out, closure, "&#39;")

    return out(closure, c)
end

# PORT: goodies.c put_markup_string
function put_markup_string(out::F, closure::C, s::PceString)::Bool where {F <: Function, C}
    for i in 0:(s.s_size - 1)
        put_markup_char(out, closure, str_fetch(s, i) % UInt32) || return false
    end

    return true
end

# PORT: goodies.c PutArg
@inline PutArg(out::F, closure::C, c::UInt32, markup::Bool) where {F <: Function, C} =
    markup ? put_markup_char(out, closure, c) : out(closure, c)

# PORT: goodies.c PutArgString
function PutArgString(
    out::F, closure::C, s::String, markup::Bool
)::Bool where {F <: Function, C}
    for b in codeunits(s)
        PutArg(out, closure, (b % Int8) % UInt32, markup) || return false
    end
    return true
end

# PORT: goodies.c swritefv
"""
    swritefv(out, closure, fmt, argc, argv, markup)

Write `fmt` with the objects of `argv` through `out(closure, c)`. If `markup` is true, the format is Pango markup and the text of
the arguments is escaped, unless the argument is a markup object.
"""
function swritefv(
    out::F, closure::C, fmt::PceString, argc::Int, argv::AbstractVector{PceAny},
    markup::Bool
)::Bool where {F <: Function, C}
    size = fmt.s_size
    av = 1                                  # argv++ is av += 1
    i = 0
    while i < size
        c = str_fetch(fmt, i) % UInt32

        if c == UInt32('\\')
            i += 1
            if i == size
                out(closure, UInt32('\\')) || return false
            else
                c = str_fetch(fmt, i) % UInt32
                if c == UInt32('r')
                    c = UInt32('\r')
                elseif c == UInt32('n')
                    c = UInt32('\n')
                elseif c == UInt32('b')
                    c = UInt32('\b')
                elseif c == UInt32('f')
                    c = UInt32('\f')
                elseif c == UInt32('t')
                    c = UInt32('\t')
                end
                out(closure, c) || return false
            end
        elseif c == UInt32('%')
            start = i

            i += 1
            i < size || @goto verbatim
            c = str_fetch(fmt, i) % UInt32

            if c == UInt32('%')             # `%%'
                out(closure, UInt32('%')) || return false
                @goto next
            end

            fmtbuf = UInt8['%']
            arg = Int(NOT_SET)

            if c == UInt32('+') || c == UInt32('-') || c == UInt32(' ') || c == UInt32('#')
                push!(fmtbuf, c % UInt8)
                i += 1
                i < size || @goto verbatim
                c = str_fetch(fmt, i) % UInt32
            end

            if c == UInt32('*')
                w::PceAny = argc <= 0 ? nothing : checkType(argv[av], GD.TypeInt, NIL)
                arg = w === nothing ? 0 : valInt(w)
                argc -= 1
                av += 1
                push!(fmtbuf, UInt8('*'))
                i += 1
                i < size || @goto verbatim
                c = str_fetch(fmt, i) % UInt32
            else
                while cisdigit(c) || c == UInt32('.')
                    length(fmtbuf) >= 98 && @goto verbatim
                    push!(fmtbuf, c % UInt8)
                    i += 1
                    i < size || @goto verbatim
                    c = str_fetch(fmt, i) % UInt32
                end
            end

            if c == UInt32('c')
                a = 0

                if argc > 0
                    n::PceAny = checkType(argv[av], GD.TypeInt, NIL)
                    if n !== nothing
                        a = valInt(n)
                    else
                        PutArgString(out, closure, pp(argv[av]), markup) || return false
                        argc -= 1
                        av += 1
                        @goto next
                    end
                    argc -= 1
                    av += 1
                end

                # Parse alignment/width from the already-collected fmtbuf (excludes the leading '%'). %c is the only conversion
                # that takes a Unicode code point rather than bytes, so it does not go through snprintf().
                width = 0
                left = false
                for p in @view fmtbuf[2:end]
                    if p == UInt8('-')
                        left = true
                    elseif cisdigit(p)
                        width = width * 10 + (p - UInt8('0'))
                    end
                end
                if arg != NOT_SET
                    width = arg
                end
                if !left
                    for _ in 2:width
                        out(closure, UInt32(' ')) || return false
                    end
                end
                PutArg(out, closure, a % UInt32, markup) || return false
                if left
                    for _ in 2:width
                        out(closure, UInt32(' ')) || return false
                    end
                end
                @goto next
            elseif c == UInt32('d') || c == UInt32('i') || c == UInt32('o') ||
                c == UInt32('u') ||
                c == UInt32('x') || c == UInt32('X')
                d = Cint(0)

                if argc > 0
                    m::PceAny = checkType(argv[av], GD.TypeInt, NIL)
                    if m !== nothing
                        d = valInt(m) % Cint
                    else
                        PutArgString(out, closure, pp(argv[av]), markup) || return false
                        argc -= 1
                        av += 1
                        @goto next
                    end
                    argc -= 1
                    av += 1
                end
                push!(fmtbuf, c % UInt8)
                f = String(fmtbuf)
                text = arg == NOT_SET ? cformat_goodies(f, d) : cformat_goodies(f, arg, d)
                PutString(out, closure, text) || return false
                @goto next
            elseif c == UInt32('f') || c == UInt32('e') || c == UInt32('E') ||
                c == UInt32('g') ||
                c == UInt32('G')
                r = 0.0

                if argc > 0
                    real::PceAny = checkType(argv[av], GD.TypeReal, NIL)
                    if real !== nothing
                        r = valReal(real)
                    else
                        PutArgString(out, closure, pp(argv[av]), markup) || return false
                        argc -= 1
                        av += 1
                        @goto next
                    end
                    argc -= 1
                    av += 1
                end
                push!(fmtbuf, c % UInt8)
                f = String(fmtbuf)
                text = arg == NOT_SET ? cformat_goodies(f, r) : cformat_goodies(f, arg, r)
                PutString(out, closure, text) || return false
                @goto next
            elseif c == UInt32('s') || c == UInt32('N') || c == UInt32('O')     # %O: object via pp()
                s = PceString()

                if argc <= 0
                    str_set_ascii(s, "(nil)")
                    if c != UInt32('O')
                        s.s_readonly = true
                    end
                elseif c == UInt32('O')
                    str_set_utf8(s, pp(argv[av]))
                elseif !toStringPCE(argv[av], s)
                    pn::PceAny = nothing

                    @ServiceMode PCE_EXEC_SERVICE (pn = getPCE(argv[av], NAME_printName))
                    if !(pn !== nothing && toStringPCE(pn, s))
                        str_set_utf8(s, pp(argv[av]))
                    end
                end

                # outstr:
                if arg == NOT_SET
                    digits = String(fmtbuf[2:end])
                    arg = Int(@ccall atoi(digits::Cstring)::Cint)
                elseif length(fmtbuf) > 1 && fmtbuf[2] == UInt8('-')
                    arg = -abs(arg)
                end
                put =
                    if markup && !(
                        c != UInt32('O') && argc > 0 &&
                        instanceOfObject(argv[av], GD.ClassMarkup)
                    )
                        put_markup_string
                    else
                        put_string
                    end
                if s.s_size >= abs(arg)
                    put(out, closure, s) || return false
                else
                    pad = abs(arg) - s.s_size

                    if arg > 0
                        for _ in 1:pad
                            out(closure, UInt32(' ')) || return false
                        end
                        put(out, closure, s) || return false
                    else
                        put(out, closure, s) || return false
                        for _ in 1:pad
                            out(closure, UInt32(' ')) || return false
                        end
                    end
                end
                argc -= 1
                av += 1
                @goto next
            elseif c == UInt32('I')         # ignore
                argc -= 1
                av += 1
                @goto next
            end

            @label verbatim                 # incomplete or invalid: copy
            for j in start:min(i, size - 1)
                out(closure, str_fetch(fmt, j) % UInt32) || return false
            end
        else
            out(closure, c) || return false
        end

        @label next
        i += 1
    end

    return true
end

# PORT: goodies.c put_void_str
"Count the character `c`, and whether it needs a wide string."
function put_void_str(s::PceString, c::UInt32)::Bool
    s.s_size += 1
    if c > 0xff
        s.s_iswide = true
    end

    return true
end

# PORT: goodies.c put_str
function put_str(s::PceString, c::UInt32)::Bool
    str_store(s, s.s_size, c)
    s.s_size += 1

    return true
end

# PORT: goodies.c str_writefv_
@pce function str_writefv_(
    s::PceString, format::CharArray, argc::Int, argv::AbstractVector{PceAny}, markup::Bool
)::status
    str_inithdr(s, false)
    s.s_size = 0

    swritefv(put_void_str, s, format.data, argc, argv, markup)
    len = s.s_size
    str_alloc(s)
    s.s_size = 0                            # dubious
    swritefv(put_str, s, format.data, argc, argv, markup)
    @pceassert s.s_size == len

    return SUCCEED
end

# PORT: goodies.c str_writefv
"""
Format. If `format` is a markup, the result is the text without the markup, such that receivers that cannot render markup can use
this.
"""
@pce function str_writefv(
    s::PceString, format::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    if isdefined(GD, :ClassMarkup) && instanceOfObject(format, GD.ClassMarkup)
        return str_writefv_markup_text(s, format, argc, argv)
    end

    return str_writefv_(s, format, argc, argv, false)
end

# PORT: goodies.c str_writefv_markup
"""
As `str_writefv()`, but `format` is Pango markup. Text inserted for the arguments is escaped, except for arguments that are
markup. Without arguments, `format` is used as is, so formatting a markup that holds a `%` is safe.
"""
@pce function str_writefv_markup(
    s::PceString, format::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    if argc == 0
        return str_writefv_(s, GD.name_procent_s, 1, PceAny[format], false)
    end

    return str_writefv_(s, format, argc, argv, true)
end

# ── SCANF ───────────────────────────────────────────────────────────────────

# C-types returned
# PORT: goodies.c T_CHAR
const T_CHAR = 0
# PORT: goodies.c T_INT
const T_INT = 1
# PORT: goodies.c T_FLOAT
const T_FLOAT = 2
# PORT: goodies.c T_CHARP
const T_CHARP = 3
# PORT: goodies.c S_UNSIGNED
const S_UNSIGNED = 8
# PORT: goodies.c L_SHORT
const L_SHORT = 16
# PORT: goodies.c L_LONG
const L_LONG = 32

# PORT: goodies.c arg as scanned_goodies
"The value of type `T` that sscanf() stored in `buf`."
scanned_goodies(::Type{T}, buf::Vector{UInt8}) where {T} =
    reinterpret(T, buf[1:sizeof(T)])[1]

# PORT: goodies.c scanstr
"""
sscanf() of `str` with the format `fmt`; the values are stored in `r` as objects, the result is their number. The format is read
first to find the C type of each argument, as in C. (C calls sscanf() with as many pointers as the format has arguments, up to
20; here it always gets 20, the ones it does not use are NULL.)
"""
@pce function scanstr(str::String, fmt::String, r::AbstractVector{PceAny})::PceInt
    types = Int[]
    ptrs = Vector{UInt8}[]
    s = 1

    while cbyte_goodies(fmt, s) != 0x00
        c = cbyte_goodies(fmt, s)

        if c == UInt8('\\')
            s += cbyte_goodies(fmt, s + 1) == EOS ? 1 : 2
        elseif c == UInt8('%')
            supress = false

            s += 1
            if cbyte_goodies(fmt, s) == UInt8('%')          # %%
                s += 1
                continue
            end
            if cisdigit(cbyte_goodies(fmt, s)) && cbyte_goodies(fmt, s + 1) == UInt8('$')   # %digit$
                s += 2
            end
            if cbyte_goodies(fmt, s) == UInt8('*')          # %*
                supress = true
                s += 1
            end

            while cisdigit(cbyte_goodies(fmt, s))           # field width
                s += 1
            end

            cbyte_goodies(fmt, s) == EOS && continue        # check for end

            if cbyte_goodies(fmt, s) == UInt8('l')          # Integer size
                len = L_LONG
                s += 1
            elseif cbyte_goodies(fmt, s) == UInt8('h')
                len = L_SHORT
                s += 1
            else
                len = 0
            end

            conv = cbyte_goodies(fmt, s)                    # conversion char
            if conv == UInt8('u')
                if !supress
                    push!(types, len | T_INT | S_UNSIGNED)
                    push!(ptrs, zeros(UInt8, sizeof(Clong)))
                end
            elseif conv in (UInt8('d'), UInt8('o'), UInt8('x'), UInt8('i'), UInt8('n'))
                if !supress
                    push!(types, len | T_INT)
                    push!(ptrs, zeros(UInt8, sizeof(Clong)))
                end
            elseif conv in (UInt8('e'), UInt8('f'), UInt8('g'))
                if !supress
                    push!(types, len | T_FLOAT)
                    push!(ptrs, zeros(UInt8, sizeof(Cdouble)))
                end
            elseif conv == UInt8('[') || conv == UInt8('s')
                if conv == UInt8('[')
                    s += 1
                    cbyte_goodies(fmt, s) == UInt8('^') && (s += 1)
                    cbyte_goodies(fmt, s) == UInt8(']') && (s += 1)
                    while cbyte_goodies(fmt, s) != 0x00 &&
                          cbyte_goodies(fmt, s) != UInt8(']')
                        s += 1
                    end
                end
                if !supress
                    push!(types, T_CHARP)
                    push!(ptrs, zeros(UInt8, max(LINESIZE, ncodeunits(str) + 1)))
                end
            elseif conv == UInt8('c')
                if !supress
                    push!(types, T_CHAR)
                    push!(ptrs, zeros(UInt8, max(1, ncodeunits(str))))
                end
            end
            s += 1
        else
            s += 1
        end
    end

    argn = length(types)
    @DEBUG NAME_scan Cprintf("argn = %d\n", argn)

    if argn == 0
        ar = 0
    elseif argn <= 20
        p = fill(Ptr{UInt8}(0), 20)
        ar = GC.@preserve ptrs begin
            for (k, buf) in enumerate(ptrs)
                p[k] = pointer(buf)
            end
            Int(
                @ccall sscanf(
                    str::Cstring, fmt::Cstring;
                    p[1]::Ptr{UInt8}, p[2]::Ptr{UInt8}, p[3]::Ptr{UInt8}, p[4]::Ptr{UInt8},
                    p[5]::Ptr{UInt8}, p[6]::Ptr{UInt8}, p[7]::Ptr{UInt8}, p[8]::Ptr{UInt8},
                    p[9]::Ptr{UInt8}, p[10]::Ptr{UInt8}, p[11]::Ptr{UInt8},
                    p[12]::Ptr{UInt8},
                    p[13]::Ptr{UInt8}, p[14]::Ptr{UInt8}, p[15]::Ptr{UInt8},
                    p[16]::Ptr{UInt8},
                    p[17]::Ptr{UInt8}, p[18]::Ptr{UInt8}, p[19]::Ptr{UInt8},
                    p[20]::Ptr{UInt8}
                )::Cint
            )
        end
    else
        errorPce(NIL, NAME_tooManyArguments)
        return nothing
    end

    @DEBUG NAME_scan Cprintf("ar = %d\n", argn)

    ar < 0 && return nothing

    for n in 1:ar
        val::PceAny = NIL
        buf = ptrs[n]
        type = types[n]

        if type == T_CHAR
            val = toInt(scanned_goodies(Int8, buf))
        elseif type == T_INT | L_SHORT
            val = toInt(scanned_goodies(Cshort, buf))
        elseif type == T_INT
            val = toInt(scanned_goodies(Cint, buf))
        elseif type == T_INT | L_LONG
            val = toInt(scanned_goodies(Clong, buf))
        elseif type == T_INT | L_SHORT | S_UNSIGNED
            val = toInt(scanned_goodies(Cushort, buf))
        elseif type == T_INT | S_UNSIGNED
            val = toInt(scanned_goodies(Cuint, buf))
        elseif type == T_INT | L_LONG | S_UNSIGNED
            val = toInt(scanned_goodies(Culong, buf))
        elseif type == T_FLOAT
            val = CtoReal(Float64(scanned_goodies(Cfloat, buf)))
        elseif type == T_FLOAT | L_LONG
            val = CtoReal(scanned_goodies(Cdouble, buf))
        elseif type == T_CHARP
            val = CtoString(String(buf[1:(something(findfirst(==(0x00), buf)) - 1)]))
        end
        r[n] = val
    end

    return toInt(ar)
end

# ── FATAL ERRORS ────────────────────────────────────────────────────────────

# PORT: goodies.c sysPce
Base.@constprop :none Base.@nospecializeinfer function sysPce(
    fm::String, @nospecialize(args...)
)::Bool
    st = S_goodies

    st.nth > 12 && exit(1)                  # no delay, just go away
    st.nth += 1
    st.nth > 11 && hostAction(HOST_HALT)    # lets try decent way

    catchErrorSignalsPce(GD.PCE, OFF)

    Cprintf("[PCE system error: ")
    Cvprintf(fm, args)

    Cprintf("\n\tStack:\n")
    pceBackTrace(nothing, 20)
    Cprintf("]\n")

    catchErrorSignalsPce(GD.PCE, ON)
    Cprintf("Requesting host to dump stack ...\n")
    hostAction(HOST_BACKTRACE, 10)
    hostAction(HOST_RECOVER_FROM_FATAL_ERROR)

    Cprintf("[pid = %d]\n", Int(getpid()))

    confirmTerminal("Continue", "n") && return FAIL
    if confirmTerminal("Save core image", "n")
        @ccall raise((Sys.iswindows() ? 22 : 6)::Cint)::Cint        # SIGABRT
    end

    hostAction(HOST_HALT)
    exit(1)

    return FAIL
end

# ── TIME SUPPORT ────────────────────────────────────────────────────────────

# PORT: goodies.c mclock
@pce function mclock()::Int
    return Int(SDL_GetTicks())
end

# ── ASSERT() SUPPORT ────────────────────────────────────────────────────────

# PORT: goodies.c pceAssert
@pce function pceAssert(expr::Int, text::String, file::String, line::Int)::Int
    if expr == 0
        sysPce("%s:%d: Assertion failed: %s", file, line, text)
    end

    return 0
end

# ── AT_PCE_EXIT ─────────────────────────────────────────────────────────────

# PORT: goodies.c at_pce_exit
@pce function at_pce_exit(f::Function, flags::Int)::Nothing
    st = S_goodies

    if st.exit_running == 0
        h = atexit_entry(f, nothing)

        if st.atexit_head === nothing
            st.atexit_head = st.atexit_tail = h
        else
            if flags & ATEXIT_FIFO != 0     # first-in-first-out
                h.next = st.atexit_head
                st.atexit_head = h
            else                            # first-in-last-out
                (st.atexit_tail::atexit_entry).next = h
                st.atexit_tail = h
            end
        end
    end
end

# PORT: goodies.c run_pce_exit_hooks
@pce function run_pce_exit_hooks(rval::Int)::Int
    st = S_goodies

    @assign GD.PCE trap_errors OFF
    debuggingPce(GD.PCE, OFF)

    running = st.exit_running
    st.exit_running += 1
    running != 0 && return -1

    h = st.atexit_head
    while h !== nothing
        callField(Nothing, h.function, rval)
        h = h.next
    end

    return 0
end
