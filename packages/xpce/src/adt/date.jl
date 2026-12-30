# UPSTREAM: swipl-devel packages/xpce/src/adt/date.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class date: a time stamp of the C library (`time_t`). The C file has a `mktime` of its own for a library without mktime() and
# timelocal(), and a `timegm` of its own for one without timegm() that is not Windows, where it is _mkgmtime(). glibc, macOS and
# Windows have them, so both are not compiled and are not here. HAVE_TM_GMTOFF: except on Windows. C's `unix_date` (a #define for
# `date.date`, the member of the union) is the field `date`.

# ── the C library's time functions ───────────────────────────────────────────────────────────────

@static if Sys.iswindows()
    "C's `struct tm`."
    mutable struct struct_tm
        tm_sec::Cint
        tm_min::Cint
        tm_hour::Cint
        tm_mday::Cint
        tm_mon::Cint
        tm_year::Cint
        tm_wday::Cint
        tm_yday::Cint
        tm_isdst::Cint
        struct_tm() = new(0, 0, 0, 0, 0, 0, 0, 0, 0)
    end
else
    "C's `struct tm`."
    mutable struct struct_tm
        tm_sec::Cint
        tm_min::Cint
        tm_hour::Cint
        tm_mday::Cint
        tm_mon::Cint
        tm_year::Cint
        tm_wday::Cint
        tm_yday::Cint
        tm_isdst::Cint
        tm_gmtoff::Clong
        tm_zone::Ptr{UInt8}
        struct_tm() = new(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, C_NULL)
    end
end

"C's `localtime`: a copy of its result, `nothing` for NULL."
function libc_localtime(t::Int)::Union{Nothing, struct_tm}
    p = @static if Sys.iswindows()
        @ccall _localtime64(t::Ref{Int64})::Ptr{struct_tm}
    else
        @ccall localtime(t::Ref{Int})::Ptr{struct_tm}
    end
    return p == C_NULL ? nothing : unsafe_load(p)
end

"C's `gmtime`: a copy of its result, `nothing` for NULL."
function libc_gmtime(t::Int)::Union{Nothing, struct_tm}
    p = @static if Sys.iswindows()
        @ccall _gmtime64(t::Ref{Int64})::Ptr{struct_tm}
    else
        @ccall gmtime(t::Ref{Int})::Ptr{struct_tm}
    end
    return p == C_NULL ? nothing : unsafe_load(p)
end

"C's `mktime`: -1 when it cannot represent the time."
function libc_mktime(tm::struct_tm)::Int
    return @static if Sys.iswindows()
        @ccall _mktime64(tm::Ref{struct_tm})::Int64
    else
        @ccall mktime(tm::Ref{struct_tm})::Int
    end
end

"C's `timegm`: the time `tm` names in UTC."
function libc_timegm(tm::struct_tm)::Int
    return @static if Sys.iswindows()
        @ccall _mkgmtime64(tm::Ref{struct_tm})::Int64
    else
        @ccall timegm(tm::Ref{struct_tm})::Int
    end
end

"C's `time(0)`."
libc_time()::Int = floor(Int, time())

"C's `%0<w>d`."
function _date_0d(n::Integer, w::Int)::String
    return n < 0 ? string("-", lpad(-Int(n), w - 1, '0')) : lpad(n, w, '0')
end

# ── class date ───────────────────────────────────────────────────────────────────────────────────

# PORT: date.c local_tm
"The local time of `d`, or `nothing` if the C library cannot represent it. On Windows, that is any date before 1970."
@pce function local_tm(d::Date)::Union{Nothing, struct_tm}
    return libc_localtime(d.date)
end

# PORT: date.c CtoDate
@pce function CtoDate(time::Int)::Union{Nothing, Date}
    d::Date = newObject(GD.ClassDate)

    d.date = time

    return d
end

# PORT: date.c initialiseDate
@pce function initialiseDate(
    d::Date, s::PceInt, m::PceInt, h::PceInt, D::PceInt, M::PceInt, Y::PceInt
)::status
    d.date = libc_time()

    if notDefault(s) ||
        notDefault(m) ||
        notDefault(h) ||
        notDefault(D) ||
        notDefault(M) ||
        notDefault(Y)
        return setDate(d, s, m, h, D, M, Y)
    end

    return SUCCEED
end

# PORT: date.c storeDate
@pce function storeDate(d::Date, file::FileObj)::status
    @TRY storeSlotsObject(d, file)

    return storeWordFile(file, d.date)
end

# PORT: date.c loadDate
@pce function loadDate(d::Date, fd::IOSTREAM, def::ClassDef)::status
    if GD.restoreVersion != 2
        @TRY loadSlotsObject(d, fd, def)
    end
    d.date = loadWord(fd)

    return SUCCEED
end

# PORT: date.c getPosixValueDate
@pce function getPosixValueDate(d::Date)::Num
    return toNum(Float64(d.date))
end

# PORT: date.c posixValueDate
"A number outside `time_t` converts to the smallest one, as the machine instruction of C's cast does."
@pce function posixValueDate(d::Date, r::Num)::status
    x = valNum(r)
    v = -2.0^63 <= x < 2.0^63 ? unsafe_trunc(Int, x) : typemin(Int)
    diff = Float64(v) - x

    if diff < -1.0 || diff > 1.0
        return errorPce(d, NAME_intRange)
    end

    d.date = v

    return SUCCEED
end

# PORT: date.c convert_XML
"The time an XML dateTime (`2026-12-23T18:00:00Z`) names; -1 if `in_` is none."
@pce function convert_XML(in_::String)::Int
    Y, M, D = Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0)
    h, m, s = Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0)
    n = Ref{Cint}(0)

    r = @ccall sscanf(
        in_::Ptr{UInt8},
        "%4d-%2d-%2dT%2d:%2d:%2d%n"::Ptr{UInt8};
        Y::Ref{Cint},
        M::Ref{Cint},
        D::Ref{Cint},
        h::Ref{Cint},
        m::Ref{Cint},
        s::Ref{Cint},
        n::Ref{Cint}
    )::Cint
    if r >= 6
        # C's `in[i]` after `in += n`: 0 at the end of the text
        at(i::Int) = n[] + i < ncodeunits(in_) ? codeunit(in_, n[] + i + 1) : 0x00
        diff = 0

        c = at(0)
        if c == EOS
            diff = 0
        elseif c == UInt8('Z')
            if at(1) == EOS
                diff = 0
            else
                return -1
            end
        elseif c == UInt8('+') || c == UInt8('-')
            dh, dm = Ref{Cint}(0), Ref{Cint}(0)
            rest = String(codeunits(in_)[(n[] + 2):end])

            r = @ccall sscanf(
                rest::Ptr{UInt8}, "%d:%d"::Ptr{UInt8}; dh::Ref{Cint}, dm::Ref{Cint}
            )::Cint
            if r == 2
                diff = 60 * Int(dh[]) + Int(dm[])
                if c == UInt8('-')
                    diff = -diff
                end
            else
                return -1
            end
        else
            return -1
        end

        now = libc_time()
        tm = libc_localtime(now)::struct_tm
        tm.tm_sec = s[]
        tm.tm_min = (m[] + diff) % Cint
        tm.tm_hour = h[]
        tm.tm_mday = D[]
        tm.tm_mon = M[] - Cint(1)
        tm.tm_year = Y[] - Cint(1900)

        return libc_timegm(tm)
    end

    return -1
end

# PORT: date.c getConvertDate
@pce function getConvertDate(class::Class, str::StringObj)::Union{Nothing, Date}
    if isstrA(str.data)
        s = strName(str)

        t = convert_XML(s)
        if t == -1
            t = get_date(s, nothing)
        end

        if t != -1
            d::Date = answerObject(GD.ClassDate)
            d.date = t

            return d
        end
    end

    return nothing
end

# PORT: date.c equalDate
@pce function equalDate(d1::Date, d2::Date)::status
    if d1.date == d2.date
        return SUCCEED
    end
    return FAIL
end

# PORT: date.c setDate
@pce function setDate(
    d::Date, s::PceInt, m::PceInt, h::PceInt, D::PceInt, M::PceInt, Y::PceInt
)::status
    now = d.date
    tm = libc_localtime(now)
    if tm === nothing
        return errorPce(
            d.class, NAME_representation, CtoName("POSIX timestamp representation")
        )
    end
    if notDefault(s) && 0 <= valInt(s) <= 59
        tm.tm_sec = valInt(s)
    end
    if notDefault(m) && 0 <= valInt(m) <= 59
        tm.tm_min = valInt(m)
    end
    if notDefault(h) && 0 <= valInt(h) <= 23
        tm.tm_hour = valInt(h)
    end
    if notDefault(D) && 1 <= valInt(D) <= 31
        tm.tm_mday = valInt(D)
    end
    if notDefault(M) && 0 <= valInt(M) - 1 <= 11
        tm.tm_mon = valInt(M) - 1
    end
    if notDefault(Y) && 70 <= valInt(Y) - 1900 <= 1050
        tm.tm_year = valInt(Y) - 1900
    end
    tm.tm_isdst = -1                                   # DST of the new date, not of the old one
    t = libc_mktime(tm)
    if t == -1
        return errorPce(
            d.class, NAME_representation, CtoName("POSIX timestamp representation")
        )
    end
    d.date = t

    return SUCCEED
end

# PORT: date.c convertDate
@pce function convertDate(d::Date, s::CharArray)::status
    if isstrA(s.data)
        t = get_date(strName(s), nothing)

        if t == -1
            return errorPce(d, NAME_syntaxError, s)
        end
        d.date = t
        return SUCCEED
    end

    return errorPce(d, NAME_notSupportedForChar16)
end

# PORT: date.c currentDate
@pce function currentDate(d::Date)::status
    d.date = libc_time()

    return SUCCEED
end

# PORT: date.c copyDate
@pce function copyDate(d::Date, d2::Date)::status
    d.date = d2.date

    return SUCCEED
end

# PORT: date.c beforeDate
@pce function beforeDate(d1::Date, d2::Date)::status
    if d1.date < d2.date
        return SUCCEED
    end
    return FAIL
end

# PORT: date.c afterDate
@pce function afterDate(d1::Date, d2::Date)::status
    if d1.date > d2.date
        return SUCCEED
    end
    return FAIL
end

# PORT: date.c secondDate
@pce function secondDate(d::Date, s::PceInt)::status
    return setDate(d, s, DEFAULT, DEFAULT, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: date.c minuteDate
@pce function minuteDate(d::Date, m::PceInt)::status
    return setDate(d, DEFAULT, m, DEFAULT, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: date.c hourDate
@pce function hourDate(d::Date, h::PceInt)::status
    return setDate(d, DEFAULT, DEFAULT, h, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: date.c dayDate
@pce function dayDate(d::Date, D::PceInt)::status
    return setDate(d, DEFAULT, DEFAULT, DEFAULT, D, DEFAULT, DEFAULT)
end

# PORT: date.c monthDate
@pce function monthDate(d::Date, M::PceInt)::status
    return setDate(d, DEFAULT, DEFAULT, DEFAULT, DEFAULT, M, DEFAULT)
end

# PORT: date.c yearDate
@pce function yearDate(d::Date, Y::PceInt)::status
    return setDate(d, DEFAULT, DEFAULT, DEFAULT, DEFAULT, DEFAULT, Y)
end

# PORT: date.c getSecondDate
@pce function getSecondDate(d::Date)::PceInt
    tm = local_tm(d)

    tm === nothing && return nothing
    return toInt(Int(tm.tm_sec))
end

# PORT: date.c getMinuteDate
@pce function getMinuteDate(d::Date)::PceInt
    tm = local_tm(d)

    tm === nothing && return nothing
    return toInt(Int(tm.tm_min))
end

# PORT: date.c getHourDate
@pce function getHourDate(d::Date)::PceInt
    tm = local_tm(d)

    tm === nothing && return nothing
    return toInt(Int(tm.tm_hour))
end

# PORT: date.c getDayDate
@pce function getDayDate(d::Date)::PceInt
    tm = local_tm(d)

    tm === nothing && return nothing
    return toInt(Int(tm.tm_mday))
end

# PORT: date.c getMonthDate
@pce function getMonthDate(d::Date)::PceInt
    tm = local_tm(d)

    tm === nothing && return nothing
    return toInt(Int(tm.tm_mon) + 1)
end

# PORT: date.c getYearDate
@pce function getYearDate(d::Date)::PceInt
    tm = local_tm(d)

    tm === nothing && return nothing
    return toInt(Int(tm.tm_year) + 1900)
end

# PORT: date.c getWeekDayDate
@pce function getWeekDayDate(d::Date)::PceInt
    tm = local_tm(d)

    tm === nothing && return nothing
    return toInt(Int(tm.tm_wday))
end

# PORT: date.c dayName
const dayName = [
    "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
]
# PORT: date.c shortDayName
const shortDayName = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
# PORT: date.c monthName
const monthName = [
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December"
]
# PORT: date.c shortMonthName
const shortMonthName = [
    "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
]

# PORT: date.c getDayNameDate
@pce function getDayNameDate(d::Date, shrt::BoolObj)::Union{Nothing, Name}
    tm = local_tm(d)

    tm === nothing && return nothing
    return if shrt == ON
        CtoName(shortDayName[tm.tm_wday + 1])
    else
        CtoName(dayName[tm.tm_wday + 1])
    end
end

# PORT: date.c getMonthNameDate
@pce function getMonthNameDate(d::Date, shrt::BoolObj)::Union{Nothing, Name}
    tm = local_tm(d)

    tm === nothing && return nothing
    return if shrt == ON
        CtoName(shortMonthName[tm.tm_mon + 1])
    else
        CtoName(monthName[tm.tm_mon + 1])
    end
end

# PORT: date.c getStringDate
@pce function getStringDate(d::Date)::Union{Nothing, StringObj}
    tm = local_tm(d)

    tm === nothing && return nothing
    date = string(
        shortDayName[tm.tm_wday + 1],
        " ",
        shortMonthName[tm.tm_mon + 1],
        " ",
        lpad(tm.tm_mday, 2),
        " ",
        _date_0d(tm.tm_hour, 2),
        ":",
        _date_0d(tm.tm_min, 2),
        ":",
        _date_0d(tm.tm_sec, 2),
        " ",
        Int(tm.tm_year) + 1900
    )

    return CtoString(date)
end

# PORT: date.c getDstDate
@pce function getDstDate(d::Date)::Union{Nothing, BoolObj}
    tm = local_tm(d)

    (tm === nothing || tm.tm_isdst < 0) && return nothing
    return tm.tm_isdst > 0 ? ON : OFF
end

# PORT: date.c getTimeZoneDate
@pce function getTimeZoneDate(d::Date, abbrev::BoolObj)::Union{Nothing, Name}
    tm = local_tm(d)

    tm === nothing && return nothing

    if abbrev == ON
        buf = Vector{UInt8}(undef, 64)                 # Windows has long names

        n = @ccall strftime(
            buf::Ptr{UInt8}, 64::Csize_t, "%Z"::Ptr{UInt8}, tm::Ref{struct_tm}
        )::Csize_t
        n > 0 && return CtoName(String(buf[1:n]))
    else
        off = @static if Sys.iswindows()               # local wall clock as if UTC
            ltm = libc_localtime(d.date)::struct_tm
            lt = libc_timegm(ltm)

            lt == -1 && return nothing
            lt - d.date
        else
            Int(tm.tm_gmtoff)
        end
        return CtoName(
            string(
                off < 0 ? '-' : '+',
                _date_0d(abs(off) ÷ 3600, 2),
                _date_0d(abs(off) % 3600 ÷ 60, 2)
            )
        )
    end
    return nothing
end

# PORT: date.c getRfcStringDate
@pce function getRfcStringDate(d::Date)::Union{Nothing, StringObj}
    tm = local_tm(d)

    tm === nothing && return nothing
    date = string(
        shortDayName[tm.tm_wday + 1],
        ", ",
        _date_0d(tm.tm_mday, 2),
        " ",
        shortMonthName[tm.tm_mon + 1],
        " ",
        Int(tm.tm_year) + 1900,
        " ",
        _date_0d(tm.tm_hour, 2),
        ":",
        _date_0d(tm.tm_min, 2),
        ":",
        _date_0d(tm.tm_sec, 2)
    )

    tz = getTimeZoneDate(d, OFF)
    if tz !== nothing
        date = string(date, " ", strName(tz))
    end
    return CtoString(date)
end

# PORT: date.c getXMLStringDate
@pce function getXMLStringDate(d::Date)::Union{Nothing, StringObj}
    now = d.date
    tm = libc_gmtime(now)

    tm === nothing && return nothing
    date = string(
        _date_0d(Int(tm.tm_year) + 1900, 4),
        "-",
        _date_0d(tm.tm_mon + 1, 2),
        "-",
        _date_0d(tm.tm_mday, 2),
        "T",
        _date_0d(tm.tm_hour, 2),
        ":",
        _date_0d(tm.tm_min, 2),
        ":",
        _date_0d(tm.tm_sec, 2),
        "Z"
    )

    return CtoString(date)
end

# PORT: date.c getCompareDate
@pce function getCompareDate(d1::Date, d2::Date)::Name
    return if d1.date < d2.date
        NAME_smaller
    elseif d1.date > d2.date
        NAME_larger
    else
        NAME_equal
    end
end

# PORT: date.c getDifferenceDate
"`d2` may be DEFAULT: the difference to 1970."
@pce function getDifferenceDate(d1::Date, d2::Date, units::Name)::PceInt
    t = isDefault(d2) ? 0 : d2.date

    if isDefault(units)
        units = NAME_second
    end

    t = d1.date - t

    if units == NAME_second
        if (t > 0 && t > PCE_MAX_INT) || (t < 0 && t < PCE_MIN_INT)
            errorPce(d1, NAME_intRange)
            return nothing
        end
        return toInt(t)
    elseif units == NAME_minute
        return toInt(t ÷ 60)
    elseif units == NAME_hour
        return toInt(t ÷ (60 * 60))
    elseif units == NAME_day
        return toInt(t ÷ (60 * 60 * 24))
    elseif units == NAME_week
        return toInt(t ÷ (60 * 60 * 24 * 7))
    else                                               # units == NAME_year
        return toInt(t ÷ (60 * 60 * 24 * 365))
    end
end

# PORT: date.c advanceDate
@pce function advanceDate(d::Date, times::PceInt, units::Name)::status
    if isDefault(units)
        units = NAME_second
    end

    if units == NAME_second
        mult = 1
    elseif units == NAME_minute
        mult = 60
    elseif units == NAME_hour
        mult = 3600
    elseif units == NAME_day
        mult = 3600 * 24
    elseif units == NAME_week
        mult = 3600 * 24 * 7
    else
        @pceassert false
        return FAIL
    end

    n = valInt(times)                                  # test before overflowing
    if n > typemax(Int) ÷ mult || n < -(typemax(Int) ÷ mult)
        return errorPce(d, NAME_intRange)
    end
    n *= mult
    if n > 0 ? d.date > typemax(Int) - n : d.date < typemin(Int) - n
        return errorPce(d, NAME_intRange)
    end

    d.date += n

    return SUCCEED
end

# ── CLASS DECLARATION ─────────────────────────────────────────────────────────────────────────────

# PORT: date.c T_initialise as T_initialise_date
const T_initialise_date = String[
    "seconds=[0..59]",
    "minutes=[0..59]",
    "hours=[0..23]",
    "day=[1..31]",
    "month=[1..12]",
    "year=[1970..2050]"
]

# PORT: date.c T_difference as T_difference_date
const T_difference_date = String["to=[date]", "unit=[{second,minute,hour,day,week,year}]"]

# PORT: date.c T_advance as T_advance_date
const T_advance_date = String["with=int", "unit=[{second,minute,hour,day,week}]"]

# PORT: date.c var_date
const var_date = vardecl[
    IV(NAME_date, "alien:intptr_t", IV_NONE, NAME_storage, "Unix's notion of date"),
]

# PORT: date.c send_date
const send_date = senddecl[
    SM(
        NAME_initialise, 6, T_initialise_date, initialiseDate,
        DEFAULT, "Create a date from smhDMY (default now)"
    ),
    SM(NAME_after, 1, "date", afterDate, NAME_compare, "Test if date is after argument"),
    SM(NAME_before, 1, "date", beforeDate, NAME_compare, "Test if date is before argument"),
    SM(NAME_equal, 1, "date", equalDate, NAME_compare, "Test if date is equal"),
    SM(NAME_day, 1, "1..31", dayDate, NAME_dateComponent, "Set day"),
    SM(NAME_hour, 1, "0..23", hourDate, NAME_dateComponent, "Set hour"),
    SM(NAME_minute, 1, "0..59", minuteDate, NAME_dateComponent, "Set minute"),
    SM(NAME_month, 1, "1..12", monthDate, NAME_dateComponent, "Set month"),
    SM(NAME_second, 1, "0..59", secondDate, NAME_dateComponent, "Set seconds"),
    SM(NAME_year, 1, "1970..2050", yearDate, NAME_dateComponent, "Set year"),
    SM(NAME_current, 0, nothing, currentDate, NAME_set, "Change date to be `now'"),
    SM(NAME_copy, 1, "date", copyDate, NAME_set, "Copy time from argument date object"),
    SM(NAME_set, 6, T_initialise_date, setDate, NAME_set, "Set date from smhDMY"),
    SM(
        NAME_posixValue, 1, "num", posixValueDate,
        NAME_set, "Set date from POSIX timestamp"
    ),
    SM(
        NAME_convert, 1, "description=char_array", convertDate,
        NAME_textual, "Set date conform time description"
    ),
    SM(
        NAME_advance, 2, T_advance_date, advanceDate,
        NAME_compute, "Advance date with amount"
    )
]

# PORT: date.c doget_date
const doget_date = getdecl[
    GM(
        NAME_difference, 2, "units=int", T_difference_date, getDifferenceDate,
        NAME_calculate, "Difference between dates in specified units"
    ),
    GM(
        NAME_posixValue, 0, "num", nothing, getPosixValueDate,
        NAME_storage, "Fetch the value as a POSIX time-stamp"
    ),
    GM(
        NAME_compare, 1, "{smaller,equal,larger}", "date", getCompareDate,
        NAME_compare, "Compare two dates for `chain ->sort'"
    ),
    GM(NAME_day, 0, "1..31", nothing, getDayDate, NAME_dateComponent, "Day in the month"),
    GM(
        NAME_dayName, 1, "name", "short=[bool]", getDayNameDate,
        NAME_dateComponent, "Name of day in the week"
    ),
    GM(NAME_hour, 0, "0..23", nothing, getHourDate, NAME_dateComponent, "Hour in the day"),
    GM(
        NAME_minute, 0, "0..59", nothing, getMinuteDate,
        NAME_dateComponent, "Minute in the hour"
    ),
    GM(
        NAME_month, 0, "1..12", nothing, getMonthDate,
        NAME_dateComponent, "Month in the year"
    ),
    GM(
        NAME_monthName, 1, "name", "short=[bool]", getMonthNameDate,
        NAME_dateComponent, "Name of the month"
    ),
    GM(
        NAME_second, 0, "0..59", nothing, getSecondDate,
        NAME_dateComponent, "Second in the minute"
    ),
    GM(
        NAME_weekDay, 0, "0..6", nothing, getWeekDayDate,
        NAME_dateComponent, "Day in the week"
    ),
    GM(
        NAME_dst, 0, "bool", nothing, getDstDate,
        NAME_dateComponent, "Daylight-saving time in effect (fails if unknown)"
    ),
    GM(
        NAME_timeZone, 1, "name", "abbreviation=[bool]", getTimeZoneDate,
        NAME_dateComponent, "Local time zone numeric or abbrev"
    ),
    GM(
        NAME_year, 0, "1970..2050", nothing, getYearDate,
        NAME_dateComponent, "Year of the date"
    ),
    GM(
        NAME_convert, 1, "date", "string", getConvertDate,
        NAME_textual, "Convert Day/Month/Year to date"
    ),
    GM(
        NAME_printName, 0, "string", nothing, getStringDate,
        NAME_textual, "Same as <-string"
    ),
    GM(
        NAME_rfcString, 0, "string", nothing, getRfcStringDate,
        NAME_textual, "<-string in RFC compatible format"
    ),
    GM(
        NAME_xmlString, 0, "string", nothing, getXMLStringDate,
        NAME_textual, "<-string in XML dateTime compatible format"
    ),
    GM(
        NAME_string, 0, "string", nothing, getStringDate,
        NAME_textual, "New string representing date"
    )
]

# PORT: date.c rc_date
const rc_date = nothing

# PORT: date.c date_termnames
const date_termnames = Name[
    NAME_second,
    NAME_minute,
    NAME_hour,
    NAME_day,
    NAME_month,
    NAME_year
]

# PORT: date.c date_decls
const date_decls = ClassDecl(var_date, send_date, doget_date, rc_date, 6, date_termnames)

# PORT: date.c makeClassDate
@pce function makeClassDate(class::Class)::status
    declareClass(class, date_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadDate), SendFunc(storeDate))

    return SUCCEED
end
