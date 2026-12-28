# UPSTREAM: swipl-devel packages/sgml/xsd.c @ 13697a6fbd5b
# CLASS: code
# COPYRIGHT: Copyright (c)  2016, VU University Amsterdam
#
# S13SG3 (packages/sgml/xsd.c): xsd_number_string/2 and xsd_time_string/3.
#
# Upstream's `install_xsd` is called by `install_sgml2pl` (packages/sgml/sgml2pl.c): `install_sgml2pl` of
# sgml2pl.jl binds `sgml_xsd_extension`. The functions take upstream's C arguments (`term_t`s).
#
# DIVERGES (named once here, cited by the functions):
#   (1) `ld` is an argument; the `FUNCTOR_*` and `URL_*` statics of `install_xsd` are made where they are used;
#   (2) the C type `time` is `xsd_time_t` (`time` is a function of Julia's Base), and its union `second` is the two
#       fields `second_i` and `second_f`;
#   (3) `PL_unify_term` of a result is `PL_unify_functor` and then its arguments, one by one.

const URL_xsd = "http://www.w3.org/2001/XMLSchema#"
const URL_date = URL_xsd * "date"
const URL_dateTime = URL_xsd * "dateTime"
const URL_gDay = URL_xsd * "gDay"
const URL_gMonth = URL_xsd * "gMonth"
const URL_gMonthDay = URL_xsd * "gMonthDay"
const URL_gYear = URL_xsd * "gYear"
const URL_gYearMonth = URL_xsd * "gYearMonth"
const URL_time = URL_xsd * "time"

# ORIGINAL (S13SG3): C's read of a NUL-terminated string: the byte at `i`, 0 past the end.
"The byte of `b` at `i`, or 0x00 past the end."
_xsd_at(b::AbstractVector{UInt8}, i::Int)::UInt8 = i <= length(b) ? b[i] : 0x00

# PORT: xsd.c issign
"Whether the byte `c` is a sign (xsd.c)."
issign(c::UInt8)::Bool = c == UInt8('-') || c == UInt8('+')
# PORT: xsd.c isdigit as xsd_isdigit
"Whether the byte `c` is a decimal digit (xsd.c)."
xsd_isdigit(c::UInt8)::Bool = UInt8('0') <= c <= UInt8('9')
# PORT: xsd.c isexp
"Whether the byte `c` starts an exponent (xsd.c)."
isexp(c::UInt8)::Bool = c == UInt8('e') || c == UInt8('E')
# PORT: xsd.c isdot
"Whether the byte `c` is a dot (xsd.c)."
isdot(c::UInt8)::Bool = c == UInt8('.')

# PORT: xsd.c decimal_dot
# DIVERGES: not cached in a static.
"The decimal mark of the C library's locale (xsd.c)."
function decimal_dot()::UInt8
    buf = zeros(UInt8, 10)
    # snprintf(buf, sizeof buf, "%f", 1.0);
    GC.@preserve buf @ccall snprintf(
        pointer(buf)::Ptr{UInt8}, 10::Csize_t, "%f"::Cstring; 1.0::Cdouble
    )::Cint
    return buf[2]
end

# ORIGINAL: the packages call the C library's strtod (no `pl-dtoa.h` in them), as here; the kernel's reader has dtoa.c's (src/os/dtoa.jl).
# The text is copied with a 0 terminator, up to which strtod reads.
"The C library's `strtod` on the text at index `s` of `b`: `(value, end index, errno)`."
function _strtod(b::AbstractVector{UInt8}, s::Int)::Tuple{Float64, Int, Int}
    n = s
    while _byte(b, n) != 0
        n += 1
    end
    tmp = Vector{UInt8}(undef, n - s + 1)
    for k in s:(n - 1)
        tmp[k - s + 1] = b[k]
    end
    tmp[end] = 0x00
    endp = Ref{Ptr{UInt8}}(C_NULL)
    GC.@preserve tmp begin
        p = pointer(tmp)
        Libc.errno(0)
        d = ccall(:strtod, Cdouble, (Ptr{UInt8}, Ptr{Ptr{UInt8}}), p, endp)
        err = Libc.errno()
        return (d, s + Int(endp[] - p), err)
    end
end

# PORT: xsd.c xsd_number_string
# DIVERGES: (1); no `malloc`, so no `resource_error(memory)`; the two `assert`s on `strtod`'s end are not made.
"`xsd_number_string(?Number, ?String)` (xsd.c)."
function xsd_number_string(
    ld::PL_local_data{T}, number::term_t, string::term_t
)::foreign_t where {T}
    r = PL_get_nchars(ld, string, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST))
    if r !== nothing
        len, text = r
        in = text[1:len]
        isfloat = false
        hasdot = false
        ok = !any(iszero, in)                               # strlen(s) == len
        if ok && in != codeunits("NaN")
            s = 1
            decl = 0
            dect = 0
            issign(_xsd_at(in, s)) && (s += 1)                # [+-]?
            if view(in, s:len) == codeunits("INF")
                isfloat = true
            else
                while xsd_isdigit(_xsd_at(in, s))             # [0-9]*
                    decl += 1
                    s += 1
                end
                if isdot(_xsd_at(in, s))                      # [.]?
                    s += 1
                    isfloat = true
                    hasdot = true
                    while xsd_isdigit(_xsd_at(in, s))         # [0-9]*
                        dect += 1
                        s += 1
                    end
                end
                ok = decl + dect != 0
                if ok && isexp(_xsd_at(in, s))
                    exp = 0
                    s += 1
                    isfloat = true
                    issign(_xsd_at(in, s)) && (s += 1)        # [+-]?
                    while xsd_isdigit(_xsd_at(in, s))         # [0-9]+
                        exp += 1
                        s += 1
                    end
                    ok = exp != 0
                end
                ok = ok && _xsd_at(in, s) == 0x00
            end
        elseif ok
            isfloat = true
        end
        ok || return PL_syntax_error(ld, "xsd_number", nothing) ? FTRUE : FFALSE
        if isfloat
            fs = in
            if hasdot
                dot = decimal_dot()
                dot != UInt8('.') && (fs = replace(in, UInt8('.') => dot))
            end
            f, _, _ = _strtod(fs, 1)                        # strtod(fs, &end)
            return PL_unify_float(ld, number, f) ? FTRUE : FFALSE
        end
        n = PL_new_term_ref(ld)
        _xsd_at(in, 1) == UInt8('+') && (in = in[2:end])
        return (PL_chars_to_term(ld, in, n) && PL_unify(ld, number, n)) ? FTRUE : FFALSE
    end
    r = PL_get_nchars(ld, number, UInt32(CVT_NUMBER))
    if r !== nothing
        len, text = r
        in = text[1:len]
        if PL_is_float(ld, number)
            out = xsd_float_chars(in)
            return PL_unify_chars(ld, string, Int(PL_STRING), -1, out) ? FTRUE : FFALSE
        end
        return PL_unify_chars(ld, string, Int(PL_STRING), len, in) ? FTRUE : FFALSE
    elseif !PL_is_variable(ld, number)
        return PL_type_error(ld, "number", number) ? FTRUE : FFALSE
    end
    return PL_type_error(ld, "text", string) ? FTRUE : FFALSE
end

# ORIGINAL (S13SG3): the float branch of `xsd_number_string`'s Number-to-String half (xsd.c), as a function of the
# float's text.
"The XSD canonical form that xsd.c makes of the float text `in`."
function xsd_float_chars(in::Vector{UInt8})::Vector{UInt8}
    len = length(in)
    if len > 3 && view(in, (len - 2):len) == codeunits("Inf")
        return Vector{UInt8}(codeunits(in[1] == UInt8('-') ? "-INF" : "INF"))
    end
    if len > 3 && view(in, (len - 2):len) == codeunits("NaN")
        return Vector{UInt8}(codeunits("NaN"))
    end
    buf = copy(in)
    exp_shift = 0
    s = 1
    _xsd_at(buf, s) == UInt8('-') && (s += 1)
    if _xsd_at(buf, s) == UInt8('0')
        s += 2
        if _xsd_at(buf, s) == UInt8('0') && _xsd_at(buf, s + 1) != 0x00
            e = s
            while _xsd_at(buf, e) == UInt8('0')
                exp_shift -= 1
                e += 1
            end
            deleteat!(buf, s:(s - exp_shift - 1))           # memmove
        end
    else
        dp = findnext(==(UInt8('.')), buf, s)               # strchr(s, '.')
        if dp !== nothing && dp - s > 1
            exp_shift = dp - s - 1
            copyto!(buf, s + 2, buf, s + 1, exp_shift)      # memmove(&s[2], &s[1], exp_shift)
            buf[s + 1] = UInt8('.')
        end
    end
    at = findfirst(==(UInt8('e')), buf)                     # strchr(buf, 'e')
    if at !== nothing
        buf[at] = UInt8('E')
        e = at + 1
        _xsd_at(buf, e) == UInt8('+') && deleteat!(buf, e)
        if exp_shift != 0
            v = parse(Int, String(buf[e:end])) + exp_shift  # atoi(e)+exp_shift
            resize!(buf, e - 1)
            append!(buf, codeunits(string(v)))
        end
    else
        e = length(buf) + 1
        if exp_shift > 0
            while buf[e - 1] == UInt8('0') && buf[e - 2] != UInt8('.')
                e -= 1
            end
        end
        resize!(buf, e - 1)
        append!(buf, codeunits("E" * string(exp_shift)))
    end
    return buf
end

# ── DATE AND TIME ─────────────────────────────────────────────────────────────────────────────────

# PORT: xsd.c time as xsd_time_t
# DIVERGES: (2).
"A time of day (xsd.c `time`)."
mutable struct xsd_time_t
    hour::Cint
    minute::Cint
    sec_is_float::Bool
    second_i::Cint
    second_f::Float64
end

xsd_time_t() = xsd_time_t(0, 0, false, 0, 0.0)

# PORT: xsd.c get_int_arg as xsd_get_int_arg
# DIVERGES: returns the value, or `nothing` with the error raised.
"Argument `n` of `t` as a C `int` (xsd.c)."
function xsd_get_int_arg(
    ld::PL_local_data{T}, t::term_t, n::Int
)::Union{Nothing, Int} where {T}
    a = PL_new_term_ref(ld)
    _PL_get_arg(ld, n, t, a)
    return PL_get_integer_ex(ld, a)
end

# PORT: xsd.c get_int_args
"The first `length(av)` arguments of `t` as C `int`s, into `av` (xsd.c)."
function get_int_args(ld::PL_local_data{T}, t::term_t, av::Vector{Cint})::Bool where {T}
    a = PL_new_term_ref(ld)
    for i in eachindex(av)
        _PL_get_arg(ld, i, t, a)
        v = PL_get_integer_ex(ld, a)
        v === nothing && return false
        av[i] = v
    end
    return true
end

# PORT: xsd.c get_time_args
"Arguments `offset+1 .. offset+3` of `t` into `tm` (xsd.c)."
function get_time_args(
    ld::PL_local_data{T}, t::term_t, offset::Int, tm::xsd_time_t
)::Bool where {T}
    a = PL_new_term_ref(ld)
    _PL_get_arg(ld, offset + 1, t, a)
    h = PL_get_integer_ex(ld, a)
    h === nothing && return false
    tm.hour = h
    _PL_get_arg(ld, offset + 2, t, a)
    m = PL_get_integer_ex(ld, a)
    m === nothing && return false
    tm.minute = m
    _PL_get_arg(ld, offset + 3, t, a)
    i = PL_get_integer(ld, a)
    if i !== nothing
        tm.second_i = i
        tm.sec_is_float = false
        return true
    end
    f = PL_get_float_ex(ld, a)
    f === nothing && return false
    tm.second_f = f
    tm.sec_is_float = true
    return true
end

# PORT: xsd.c time_field as END
const END = Cint(0)
const INT2 = Cint(1)
const INTYEAR = Cint(2)
const DECIMAL = Cint(3)
const MINUS = Cint(4)
const PLUS = Cint(5)
const COLON = Cint(6)
const TT = Cint(7)
const TZ = Cint(8)

# ORIGINAL (S13SG3): parse_date_parts' macro `ADDINT`: the count after adding `v`, or -1 when `av` is full.
"Add `v` to `av` after its first `ca` entries."
function _xsd_addint(av::Vector{Cint}, ca::Int, v::Cint)::Int
    (ca < 0 || ca >= length(av)) && return -1
    av[ca + 1] = v
    return ca + 1
end

# ORIGINAL (S13SG3): parse_date_parts' macro `DV`.
"The digit value of the byte at `i`."
_xsd_dv(in::Vector{UInt8}, i::Int)::Cint = Cint(_xsd_at(in, i)) - Cint('0')

# PORT: xsd.c parse_date_parts
"Tokenise the date/time text `in` into `av`: 0, or 1 (too long) or 2 (not a date/time) (xsd.c)."
function parse_date_parts(in::Vector{UInt8}, av::Vector{Cint})::Int
    ca = 0
    p = 1
    while _xsd_at(in, p) != 0x00
        if xsd_isdigit(_xsd_at(in, p)) && xsd_isdigit(_xsd_at(in, p + 1))
            if xsd_isdigit(_xsd_at(in, p + 2)) && xsd_isdigit(_xsd_at(in, p + 3))
                v =
                    _xsd_dv(in, p) * Cint(1000) + _xsd_dv(in, p + 1) * Cint(100) +
                    _xsd_dv(in, p + 2) * Cint(10) + _xsd_dv(in, p + 3)
                n = 4
                while xsd_isdigit(_xsd_at(in, p + n))
                    n >= 9 && return 2                      # year too large
                    v = v * Cint(10) + _xsd_dv(in, p + n)
                    n += 1
                end
                ca = _xsd_addint(av, _xsd_addint(av, ca, INTYEAR), v)
                p += n
            else
                v2 = _xsd_dv(in, p) * Cint(10) + _xsd_dv(in, p + 1)
                ca = _xsd_addint(av, _xsd_addint(av, ca, INT2), v2)
                p += 2
            end
        else
            c = Char(_xsd_at(in, p))
            if c == '-' || c == '+' || c == ':' || c == 'T' || c == 'Z'
                k = if c == '-'
                    MINUS
                elseif c == '+'
                    PLUS
                elseif c == ':'
                    COLON
                elseif c == 'T'
                    TT
                else
                    TZ
                end
                ca = _xsd_addint(av, ca, k)
                p += 1
            elseif c == '.'
                ca = _xsd_addint(av, ca, DECIMAL)
                p += 1
                ca < 0 && return 1
                v = Cint(0)
                dl = Cint(0)
                xsd_isdigit(_xsd_at(in, p)) || return 2
                while _xsd_at(in, p) == UInt8('0')
                    dl += Cint(1)
                    p += 1
                end
                while xsd_isdigit(_xsd_at(in, p))           # keep 9 significant digits
                    if v < Cint(100000000)
                        v = v * Cint(10) + _xsd_dv(in, p)
                        dl += Cint(1)
                    end
                    p += 1
                end
                ca = _xsd_addint(av, _xsd_addint(av, ca, dl), v)
            else
                return 2
            end
        end
        ca < 0 && return 1
    end
    return _xsd_addint(av, ca, END) < 0 ? 1 : 0
end

# PORT: xsd.c int_domain
"Raise `domain_error(domain, i)` (xsd.c)."
function int_domain(ld::PL_local_data{T}, domain::String, i::Int)::Bool where {T}
    t = PL_new_term_ref(ld)
    return PL_put_integer(ld, t, i) && PL_domain_error(ld, domain, t)
end

# PORT: xsd.c float_domain
"Raise `domain_error(domain, f)` (xsd.c)."
function float_domain(ld::PL_local_data{T}, domain::String, f::Float64)::Bool where {T}
    t = PL_new_term_ref(ld)
    return PL_put_float(ld, t, f) && PL_domain_error(ld, domain, t)
end

# PORT: xsd.c valid_year
# DIVERGES: `XSD_VERSION_1_0` is not defined, as upstream builds it, so only that branch is ported.
"Every year is valid in XSD 1.1 (xsd.c)."
valid_year(i::Int)::Bool = true

# PORT: xsd.c mkyear
"The year value of the digits `v` with sign `sign` (xsd.c, XSD 1.1)."
mkyear(v::Cint, sign::Int)::Int = Int(v * Cint(sign))

# PORT: xsd.c valid_month
"Month `1..12` (xsd.c)."
valid_month(ld::PL_local_data{T}, i::Int) where {T} =
    1 <= i <= 12 || int_domain(ld, "month", i)
# PORT: xsd.c valid_day
"Day `1..31` (xsd.c)."
valid_day(ld::PL_local_data{T}, i::Int) where {T} = 1 <= i <= 31 || int_domain(ld, "day", i)
# PORT: xsd.c valid_hour
"Hour `0..23` (xsd.c)."
valid_hour(ld::PL_local_data{T}, i::Int) where {T} =
    0 <= i <= 23 || int_domain(ld, "hour", i)
# PORT: xsd.c valid_minute
"Minute `0..59` (xsd.c)."
valid_minute(ld::PL_local_data{T}, i::Int) where {T} =
    0 <= i <= 59 || int_domain(ld, "minute", i)
# PORT: xsd.c valid_second
"Integer second `0..59` (xsd.c)."
valid_second(ld::PL_local_data{T}, i::Int) where {T} =
    0 <= i <= 59 || int_domain(ld, "second", i)
# PORT: xsd.c valid_second_f
"Float second `[0, 60)` (xsd.c)."
function valid_second_f(ld::PL_local_data{T}, f::Float64)::Bool where {T}
    return 0.0 <= f < 60.0 || float_domain(ld, "second", f)
end

# PORT: xsd.c valid_date
"Whether `v` is a year, month and day (xsd.c)."
function valid_date(ld::PL_local_data{T}, v::Vector{Cint})::Bool where {T}
    return valid_year(Int(v[1])) && valid_month(ld, Int(v[2])) && valid_day(ld, Int(v[3]))
end

# PORT: xsd.c valid_time
"Whether `t` is a time of day, `24:00:00` included (xsd.c)."
function valid_time(ld::PL_local_data{T}, t::xsd_time_t)::Bool where {T}
    if t.hour == 24 && t.minute == 0 &&
        (t.sec_is_float ? t.second_f == 0.0 : t.second_i == 0)
        return true                                         # 24:00:00[.0+]
    end
    if valid_hour(ld, Int(t.hour)) && valid_minute(ld, Int(t.minute))
        return if t.sec_is_float
            valid_second_f(ld, t.second_f)
        else
            valid_second(ld, Int(t.second_i))
        end
    end
    return false
end

# PORT: xsd.c valid_tz
"Whether the time zone `hoff:moff` is in range (xsd.c)."
function valid_tz(ld::PL_local_data{T}, hoff::Int, moff::Int)::Bool where {T}
    0 <= hoff <= 13 && return valid_minute(ld, moff)
    hoff == 14 && moff == 0 && return true
    return int_domain(ld, "tz_hour", hoff)
end

# PORT: xsd.c valid_tzoffset
"Whether the time zone offset in seconds is in range (xsd.c)."
function valid_tzoffset(ld::PL_local_data{T}, sec::Int)::Bool where {T}
    (sec < -12 * 3600 || sec > 12 * 3600) && return int_domain(ld, "tz_offset", sec)
    return true
end

# PORT: xsd.c is_time_seq
"`HH:MM:SS[.DDD]` at `av[o+1]` into `t`: the number of entries, or 0 (xsd.c)."
function is_time_seq(av::Vector{Cint}, o::Int, t::xsd_time_t)::Int
    if av[o + 1] == INT2 && av[o + 3] == COLON && av[o + 4] == INT2 && av[o + 6] == COLON &&
        av[o + 7] == INT2
        t.hour = av[o + 2]
        t.minute = av[o + 5]
        if av[o + 9] == DECIMAL
            t.sec_is_float = true
            t.second_f =
                Float64(av[o + 8]) + Float64(av[o + 11]) / 10.0^Float64(av[o + 10])
            return 11
        end
        t.sec_is_float = false
        t.second_i = av[o + 8]
        return 8
    end
    return 0
end

# ORIGINAL (S13SG3): C's `%0*d`: the sign before the zeros.
"`v` as C's `%0<width>d` writes it."
function _xsd_0d(v::Cint, width::Int)::String
    v < 0 && return "-" * lpad(string(-Int64(v)), width - 1, '0')
    return lpad(string(v), width, '0')
end

# ORIGINAL (S13SYNCR): the two `snprintf(&buf[1], sz-1, "%.9f", f)` of `time_sec_chars`, `sz` being 20.
"The bytes of C's `%.9f` of `f`, at most 18."
function _xsd_sec_digits(f::Float64)::Vector{UInt8}
    raw = zeros(UInt8, 19)
    n = GC.@preserve raw @ccall snprintf(
        pointer(raw)::Ptr{UInt8}, 19::Csize_t, "%.9f"::Cstring; f::Cdouble
    )::Cint
    return raw[1:min(Int(n), 18)]
end

# PORT: xsd.c time_sec_chars
# DIVERGES: returns a `String`; no buffer is passed.
"The seconds of `t` as XSD writes them (xsd.c)."
function time_sec_chars(t::xsd_time_t)::String
    t.sec_is_float || return _xsd_0d(t.second_i, 2)
    f = t.second_f
    f == 0.0 && (f = 0.0)                                   # avoid -0.0
    raw = _xsd_sec_digits(f)
    # rounded up to 60
    raw[1] == UInt8('6') && raw[2] == UInt8('0') &&
        (raw = _xsd_sec_digits(floor(f * 1e9) / 1e9))
    buf = vcat(UInt8('0'), raw)
    s = 1
    if !xsd_isdigit(buf[3])
        buf[3] = UInt8('.')
    else
        buf[4] = UInt8('.')
        s = 2
    end
    e = length(buf)
    while buf[e] == UInt8('0') && buf[e - 1] != UInt8('.')
        e -= 1
    end
    return String(buf[s:e])
end

# PORT: xsd.c is_time_url
"Whether `url` is one of the XSD date/time types (xsd.c)."
function is_time_url(url::T)::Bool where {T}
    for u in (URL_date, URL_dateTime, URL_gDay, URL_gMonth, URL_gMonthDay, URL_gYear,
        URL_gYearMonth, URL_time)
        _sym_is(url, Symbol(u)) && return true
    end
    return false
end

# PORT: xsd.c maybe_invalid_time_url
"Raise `domain_error(xsd_time_url, Type)` if `type` is an atom that is no date/time type; false (xsd.c)."
function maybe_invalid_time_url(ld::PL_local_data{T}, type::term_t)::Bool where {T}
    url = PL_get_atom_ex(ld, type)
    url === nothing && return false
    is_time_url(url) && return false
    return PL_domain_error(ld, "xsd_time_url", type)
end

# ORIGINAL (S13SG3): upstream's `PL_unify_term(ex, PL_FUNCTOR, FUNCTOR_error2, <formal>, PL_VARIABLE)` and
# `PL_raise_exception(ex)`.
"Raise `error(formal, _)`."
function _xsd_raise_error(ld::PL_local_data{T}, formal::term_t)::Bool where {T}
    ex = PL_new_term_ref(ld)
    context = PL_new_term_ref(ld)
    return PL_cons_functor(
        ld, ex, PL_new_functor(ld, mk_sym(T, :error), 2), formal, context
    ) && PL_raise_exception(ld, ex)
end

# ORIGINAL (S13SG3): upstream's `PL_FUNCTOR, FUNCTOR_xsd_time1, PL_ATOM, type`.
"A new term reference holding `xsd_time(Type)`."
function _xsd_time_of(ld::PL_local_data{T}, type::String)::term_t where {T}
    a = PL_new_term_ref(ld)
    PL_put_atom(ld, a, mk_sym(T, Symbol(type)))
    t = PL_new_term_ref(ld)
    PL_cons_functor(ld, t, PL_new_functor(ld, mk_sym(T, :xsd_time), 1), a)
    return t
end

# PORT: xsd.c unify_parsed_type
"Unify `t` with the parsed type; another atom raises `syntax_error(xsd_time(Type))` (xsd.c)."
function unify_parsed_type(ld::PL_local_data{T}, t::term_t, type::String)::Bool where {T}
    PL_unify_atom(ld, t, mk_sym(T, Symbol(type))) && return true
    if PL_is_atom(ld, t)
        formal = PL_new_term_ref(ld)
        PL_cons_functor(
            ld, formal, PL_new_functor(ld, mk_sym(T, :syntax_error), 1),
            _xsd_time_of(ld, type)
        )
        return _xsd_raise_error(ld, formal)
    end
    return false
end

# PORT: xsd.c incompatible_time_term
"Raise `domain_error(xsd_time(Type), Term)` (xsd.c)."
function incompatible_time_term(
    ld::PL_local_data{T}, term::term_t, type_atom::String
)::Bool where {T}
    formal = PL_new_term_ref(ld)
    PL_cons_functor(
        ld, formal, PL_new_functor(ld, mk_sym(T, :domain_error), 2),
        _xsd_time_of(ld, type_atom), term
    )
    return _xsd_raise_error(ld, formal)
end

# PORT: xsd.c unify_prolog_type
"Unify `type_term` with the type the term has; another atom raises (xsd.c)."
function unify_prolog_type(
    ld::PL_local_data{T}, term::term_t, type_term::term_t, type_atom::String
)::Bool where {T}
    PL_unify_atom(ld, type_term, mk_sym(T, Symbol(type_atom))) && return true
    PL_is_atom(ld, type_term) && incompatible_time_term(ld, term, type_atom)
    return false
end

# ORIGINAL (S13SG3): DIVERGES (3), upstream's `PL_unify_term` of `name(Int, …, [Sec [, TZ]])`.
"Unify `term` with `name(ints…, sec, after…)`; `sec` is 0 for none."
function _xsd_unify_compound(
    ld::PL_local_data{T}, term::term_t, name::Symbol, ints::Vector{Int}, sec::term_t,
    after::Vector{Int}
)::Bool where {T}
    arity = length(ints) + (sec == 0 ? 0 : 1) + length(after)
    PL_unify_functor(ld, term, mk_sym(T, name), arity) || return false
    a = PL_new_term_ref(ld)
    k = 0
    for v in ints
        k += 1
        PL_put_variable(ld, a)
        (PL_put_integer(ld, a, v) && PL_unify_arg(ld, k, term, a)) || return false
    end
    if sec != 0
        k += 1
        PL_unify_arg(ld, k, term, sec) || return false
    end
    for v in after
        k += 1
        (PL_put_integer(ld, a, v) && PL_unify_arg(ld, k, term, a)) || return false
    end
    return true
end

# ORIGINAL (S13SG3): `t.sec_is_float ? PL_put_float(sec, t.second.f) : PL_put_integer(sec, t.second.i)`.
"Put the seconds of `t` into `sec`."
function _xsd_put_sec(ld::PL_local_data{T}, sec::term_t, t::xsd_time_t)::Bool where {T}
    t.sec_is_float && return PL_put_float(ld, sec, t.second_f)
    return PL_put_integer(ld, sec, Int(t.second_i))
end

# PORT: xsd.c xsd_time_string
# DIVERGES: (1), (3). The two halves are `xsd_time_string_from_term` and `xsd_time_string_from_text`.
"`xsd_time_string(?Term, ?Type, ?String)` (xsd.c)."
function xsd_time_string(
    ld::PL_local_data{T}, term::term_t, type::term_t, string::term_t
)::foreign_t where {T}
    ok = if PL_is_variable(ld, string)                      # +, ?, -
        xsd_time_string_from_term(ld, term, type, string)
    else                                                    # -, ?, +
        xsd_time_string_from_text(ld, term, type, string)
    end
    return ok ? FTRUE : FFALSE
end

# ORIGINAL (S13SG3): the `(+, ?, -)` half of xsd.c's `xsd_time_string`.
"Write the date/time term into `string`."
function xsd_time_string_from_term(
    ld::PL_local_data{T}, term::term_t, type::term_t, string::term_t
)::Bool where {T}
    at = ""
    buf = ""
    fun = (name::Symbol, n::Int) -> PL_is_functor(ld, term, mk_sym(T, name), n)
    if fun(:date, 3) || fun(:date_time, 6) || fun(:date_time, 7)
        dt6 = fun(:date_time, 6)
        dt7 = fun(:date_time, 7)
        v = zeros(Cint, 3)
        t = xsd_time_t()
        tz = 0
        sign = ""
        get_int_args(ld, term, v) || return false
        if dt6 || dt7
            get_time_args(ld, term, 3, t) || return false
        end
        if dt7
            z = xsd_get_int_arg(ld, term, 7)
            z === nothing && return false
            tz = z
        end
        valid_date(ld, v) || return false
        if dt6 || dt7
            valid_time(ld, t) || return false
        end
        dt7 && !valid_tzoffset(ld, tz) && return false
        at = dt6 || dt7 ? URL_dateTime : URL_date
        if v[1] < 0
            sign = "-"
            v[1] = mkyear(v[1], -1)
        end
        buf = sign * _xsd_0d(v[1], 4) * "-" * _xsd_0d(v[2], 2) * "-" * _xsd_0d(v[3], 2)
        if dt6 || dt7
            buf *=
                "T" * _xsd_0d(t.hour, 2) * ":" * _xsd_0d(t.minute, 2) * ":" *
                time_sec_chars(t)
        end
        if dt7
            if tz == 0
                buf *= "Z"
            else
                tza = abs(tz)
                buf *=
                    (tz < 0 ? "-" : "+") * _xsd_0d(Cint(tza ÷ 3600), 2) * ":" *
                    _xsd_0d(Cint((tza % 3600) ÷ 60), 2)
            end
        end
    elseif fun(:time, 3)
        t = xsd_time_t()
        (get_time_args(ld, term, 0, t) && valid_time(ld, t)) || return false
        at = URL_time
        buf = _xsd_0d(t.hour, 2) * ":" * _xsd_0d(t.minute, 2) * ":" * time_sec_chars(t)
    elseif fun(:month_day, 2)
        v = zeros(Cint, 2)
        get_int_args(ld, term, v) || return false
        at = URL_gMonthDay
        buf = _xsd_0d(v[1], 2) * "-" * _xsd_0d(v[2], 2)
    elseif fun(:year_month, 2)
        v = zeros(Cint, 2)
        sign = ""
        get_int_args(ld, term, v) || return false
        if v[1] < 0
            sign = "-"
            v[1] = mkyear(v[1], -1)
        end
        at = URL_gYearMonth
        buf = sign * _xsd_0d(v[1], 4) * "-" * _xsd_0d(v[2], 2)
    else
        iv = PL_get_integer(ld, term)
        iv === nothing && return PL_domain_error(ld, "xsd_time", term)
        url = PL_get_atom_ex(ld, type)
        url === nothing && return false
        if _sym_is(url, Symbol(URL_gDay))
            valid_day(ld, iv) || return false
            buf = _xsd_0d(Cint(iv), 2)
        elseif _sym_is(url, Symbol(URL_gMonth))
            valid_month(ld, iv) || return false
            buf = _xsd_0d(Cint(iv), 2)
        elseif _sym_is(url, Symbol(URL_gYear))
            sign = ""
            y = Cint(iv)
            valid_year(iv) || return false
            if y < 0
                sign = "-"
                y = Cint(mkyear(y, -1))
            end
            buf = sign * _xsd_0d(y, 4)
        elseif is_time_url(url)
            return incompatible_time_term(ld, term, sym_text(url))
        else
            return PL_domain_error(ld, "xsd_time_url", type)
        end
    end
    at != "" && !unify_prolog_type(ld, term, type, at) && return false
    return PL_unify_chars(ld, string, Int(PL_STRING), -1, Vector{UInt8}(codeunits(buf)))
end

# ORIGINAL (S13SG3): the `(-, ?, +)` half of xsd.c's `xsd_time_string`.
"Parse `string` into the date/time term."
function xsd_time_string_from_text(
    ld::PL_local_data{T}, term::term_t, type::term_t, string::term_t
)::Bool where {T}
    r = PL_get_nchars(ld, string, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION))
    r === nothing && return false
    len, text = r
    av = zeros(Cint, 30)
    t = xsd_time_t()
    yearsign = 1
    syntax = () -> PL_syntax_error(ld, "xsd_time", nothing)
    parse_date_parts(text[1:len], av) != 0 && return syntax()
    o = av[1] == MINUS ? 1 : 0                              # `av++`: the offset into `av`
    o == 1 && (yearsign = -1)
    a = (i::Int) -> av[o + i + 1]                               # upstream's av[i]
    ai = (i::Int) -> Int(a(i))

    if a(0) == INTYEAR && a(2) == MINUS && a(3) == INT2 && a(5) == MINUS && a(6) == INT2
        v = Cint[Cint(mkyear(a(1), yearsign)), a(4), a(7)]  # YYYY-MM-DD
        valid_date(ld, v) || return false
        year = mkyear(a(1), yearsign)
        if a(8) == END
            return unify_parsed_type(ld, type, URL_date) &&
                   _xsd_unify_compound(ld, term, :date, Int[year, ai(4), ai(7)], 0, Int[])
        elseif a(8) == TT
            tlen = is_time_seq(av, o + 9, t)                # THH:MM:SS[.DDD]
            if tlen != 0
                at = 9 + tlen
                sec = PL_new_term_ref(ld)
                valid_time(ld, t) || return false
                _xsd_put_sec(ld, sec, t) || return false
                hms = Int[year, ai(4), ai(7), Int(t.hour), Int(t.minute)]
                if a(at) == END
                    return unify_parsed_type(ld, type, URL_dateTime) &&
                           _xsd_unify_compound(ld, term, :date_time, hms, sec, Int[])
                end
                if a(at) == TZ && a(at + 1) == END
                    return unify_parsed_type(ld, type, URL_dateTime) &&
                           _xsd_unify_compound(ld, term, :date_time, hms, sec, Int[0])
                end
                if (a(at) == MINUS || a(at) == PLUS) && a(at + 1) == INT2 &&
                    a(at + 3) == COLON && a(at + 4) == INT2 && a(at + 6) == END
                    tz = ai(at + 2) * 3600 + ai(at + 5) * 60
                    a(at) == MINUS && (tz = -tz)
                    valid_tz(ld, ai(at + 2), ai(at + 5)) || return false
                    hms[1] = Int(a(1) * Cint(yearsign))     # av[1]*yearsign
                    return unify_parsed_type(ld, type, URL_dateTime) &&
                           _xsd_unify_compound(ld, term, :date_time, hms, sec, Int[tz])
                end
            end
        end
    end

    tlen = is_time_seq(av, o, t)
    if tlen != 0 && a(tlen) == END
        sec = PL_new_term_ref(ld)
        valid_time(ld, t) || return false
        yearsign == -1 && return syntax()
        _xsd_put_sec(ld, sec, t) || return false
        return valid_time(ld, t) && unify_parsed_type(ld, type, URL_time) &&
               _xsd_unify_compound(
                   ld, term, :time, Int[Int(t.hour), Int(t.minute)], sec, Int[]
               )
    end
    if a(0) == INT2 && a(2) == MINUS && a(3) == INT2 && a(5) == END
        yearsign == -1 && return syntax()
        return valid_month(ld, ai(1)) && valid_day(ld, ai(4)) &&
               unify_parsed_type(ld, type, URL_gMonthDay) &&
               _xsd_unify_compound(ld, term, :month_day, Int[ai(1), ai(4)], 0, Int[])
    end
    if a(0) == INTYEAR && a(2) == MINUS && a(3) == INT2 && a(5) == END
        year = mkyear(a(1), yearsign)
        return valid_year(year) && valid_month(ld, ai(4)) &&
               unify_parsed_type(ld, type, URL_gYearMonth) &&
               _xsd_unify_compound(ld, term, :year_month, Int[year, ai(4)], 0, Int[])
    end
    if a(0) == INTYEAR && a(2) == END
        year = mkyear(a(1), yearsign)
        return valid_year(year) && unify_parsed_type(ld, type, URL_gYear) &&
               PL_unify_integer(ld, term, year)
    end
    if a(0) == INT2 && a(2) == END
        yearsign == -1 && return syntax()
        url = PL_get_atom_ex(ld, type)
        url === nothing && return false
        _sym_is(url, Symbol(URL_gDay)) &&
            return valid_day(ld, ai(1)) && PL_unify_integer(ld, term, ai(1))
        _sym_is(url, Symbol(URL_gMonth)) &&
            return valid_month(ld, ai(1)) && PL_unify_integer(ld, term, ai(1))
        return maybe_invalid_time_url(ld, type)
    end
    return syntax()
end

# PORT: xsd.c xsd_number_string as xsd_number_string2_va
# DIVERGES: the `PL_FA_VARARGS` shape of the flags-0 registration.
"`xsd_number_string(?Number, ?String)` (xsd.c)."
function xsd_number_string2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return xsd_number_string(ld, PL__t0, PL__t0 + 1)
end

# PORT: xsd.c xsd_time_string as xsd_time_string3_va
# DIVERGES: the `PL_FA_VARARGS` shape of the flags-0 registration.
"`xsd_time_string(?Term, ?Type, ?String)` (xsd.c)."
function xsd_time_string3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return xsd_time_string(ld, PL__t0, PL__t0 + 1, PL__t0 + 2)
end

# PORT: xsd.c install_xsd as sgml_xsd_extension
# (the registration table, in upstream's order: `PL_register_foreign(name, arity, function, 0)`)
# DIVERGES: a table; `install_sgml2pl` (sgml2pl.jl) binds it; the statics of `install_xsd` are made where used.
"xsd.c's registration table (`install_xsd`'s `PL_register_foreign` calls)."
const sgml_xsd_extension = (
    PL_extension("xsd_number_string", 2, xsd_number_string2_va, PL_FA_VARARGS),
    PL_extension("xsd_time_string", 3, xsd_time_string3_va, PL_FA_VARARGS)
)
