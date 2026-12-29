# ORIGINAL: unit tests of src/os/pl-libtai.jl (the libtai pieces of TAI1); the values are calendar arithmetic (the MJD of 1970-01-01 is 40587, of 2000-03-01 51604; the TAI count of the Unix epoch is pl-tai.c's TAI_UTC_OFFSET), not an oracle's
# test/core_text/test_libtai.jl — caldate_mjd, caldate_frommjd, caltime_tai, caltime_utc and the leap-second table. UNTESTED when written (TAI1 writer, edit-only).
using Test, LogicKernel
const LK = LogicKernel

const _TAI_EPOCH = UInt64(4611686018427387914)             # pl-tai.c TAI_UTC_OFFSET: the TAI count of 1970-01-01 00:00:00 UTC

const _NOLEAP = UInt64[]                                   # an empty leap-second table, whatever /etc/leapsecs.dat holds on this host

@testset "TAI1 libtai: calendar dates" begin
    @test LK.caldate_mjd(LK.caldate(1970, 1, 1)) == 40587
    @test LK.caldate_mjd(LK.caldate(2000, 3, 1)) == 51604
    @test LK.caldate_mjd(LK.caldate(1858, 11, 17)) == 0
    @test LK.caldate_mjd(LK.caldate(2020, 1, 2)) == 58850
    @test LK.caldate_mjd(LK.caldate(2020, 13, 1)) == LK.caldate_mjd(LK.caldate(2021, 1, 1))   # a month past 12 normalises
    @test LK.caldate_mjd(LK.caldate(2020, 3, 0)) == LK.caldate_mjd(LK.caldate(2020, 2, 29))   # day 0 is the day before

    cd = LK.caldate()
    @test LK.caldate_frommjd(cd, 40587) == (4, 0)              # Thursday, the first day of the year
    @test (cd.year, cd.month, cd.day) == (1970, 1, 1)
    @test LK.caldate_frommjd(cd, 51604) == (3, 60)             # 2000-03-01: Wednesday, day 60 (0-based) of a leap year
    @test (cd.year, cd.month, cd.day) == (2000, 3, 1)
    @test LK.caldate_frommjd(cd, 0) == (3, 320)                # 1858-11-17 was a Wednesday
    @test (cd.year, cd.month, cd.day) == (1858, 11, 17)

    # every day of a long range is its own inverse, and the weekday advances by one
    ok = true
    for d in Iterators.flatten((-700_000:97:900_000, 51_000:52_000))   # the second range holds 2000-02-29, the day 146096 of a cycle
        cd = LK.caldate()
        wday, yday = LK.caldate_frommjd(cd, d)
        ok &= LK.caldate_mjd(cd) == d
        ok &= 0 <= wday <= 6 && 0 <= yday <= 365
    end
    @test ok
    for d in 51000:51800
        c1, c2 = LK.caldate(), LK.caldate()
        w1, _ = LK.caldate_frommjd(c1, d)
        w2, _ = LK.caldate_frommjd(c2, d + 1)
        @test w2 == (w1 + 1) % 7
    end
end

@testset "TAI1 libtai: calendar time and TAI" begin
    let
        ct = LK.caltime(LK.caldate(1970, 1, 1), 0, 0, 0, 0)
        @test LK.caltime_tai(ct, _NOLEAP) == _TAI_EPOCH
        ct = LK.caltime(LK.caldate(1970, 1, 1), 1, 0, 0, 60)    # 01:00 at an offset of 60 minutes is 00:00 UTC
        @test LK.caltime_tai(ct, _NOLEAP) == _TAI_EPOCH
        ct = LK.caltime(LK.caldate(1970, 1, 2), 0, 0, 5, 0)
        @test LK.caltime_tai(ct, _NOLEAP) == _TAI_EPOCH + UInt64(86405)

        out = LK.caltime()
        wy = LK.caltime_utc(out, _TAI_EPOCH + UInt64(1_000_000_000), _NOLEAP)
        @test (out.date.year, out.date.month, out.date.day) == (2001, 9, 9)
        @test (out.hour, out.minute, out.second, out.offset) == (1, 46, 40, 0)
        @test wy == (0, 251)                                    # a Sunday, day 251 (0-based)
        wy = LK.caltime_utc(out, _TAI_EPOCH - UInt64(1), _NOLEAP)        # a second before the epoch
        @test (out.date.year, out.date.month, out.date.day) == (1969, 12, 31)
        @test (out.hour, out.minute, out.second) == (23, 59, 59)
        @test wy == (3, 364)

        # an out-of-range field normalises through the round trip, as cal_ftm relies on
        ct = LK.caltime(LK.caldate(2020, 1, 32), 25, 61, 61, 0)
        LK.caltime_utc(out, LK.caltime_tai(ct, _NOLEAP), _NOLEAP)
        @test (out.date.year, out.date.month, out.date.day) == (2020, 2, 2)
        @test (out.hour, out.minute, out.second) == (2, 2, 1)
    end
end

@testset "TAI1 libtai: leap seconds" begin
    # a missing file is an empty table; so is a directory, which cannot be read
    @test isempty(LK.leapsecs_read(joinpath(mktempdir(), "no-such-leapsecs.dat")))
    @test isempty(LK.leapsecs_read(mktempdir()))

    # a file of big-endian 8-byte entries, the last one half written
    x0 = _TAI_EPOCH + UInt64(1_020)
    x1 = _TAI_EPOCH + UInt64(5_000)
    path = joinpath(mktempdir(), "leapsecs.dat")
    open(path, "w") do io
        for x in (x0, x1)
            write(io, hton(x))
        end
        write(io, UInt8[1, 2, 3])
    end
    tab = LK.leapsecs_read(path)
    @test tab == [x0, x1]

    @test LK.leapsecs_add(tab, x0 - UInt64(1), false) == x0 - UInt64(1)
    @test LK.leapsecs_add(tab, x0, false) == x0 + UInt64(1)
    @test LK.leapsecs_add(tab, x0, true) == x0                  # `hit`: the leap second itself keeps its count
    @test LK.leapsecs_add(tab, x0 + UInt64(5), false) == x0 + UInt64(6)
    @test LK.leapsecs_add(tab, x1 + UInt64(5), false) == x1 + UInt64(7)
    @test LK.leapsecs_add(_NOLEAP, x1, false) == x1

    @test LK.leapsecs_sub(tab, x0 - UInt64(1)) == (x0 - UInt64(1), 0)
    @test LK.leapsecs_sub(tab, x0) == (x0 - UInt64(1), 1)       # a leap second: the flag is 1
    @test LK.leapsecs_sub(tab, x0 + UInt64(6)) == (x0 + UInt64(5), 0)
    @test LK.leapsecs_sub(tab, x1 + UInt64(7)) == (x1 + UInt64(5), 0)
    @test LK.leapsecs_sub(_NOLEAP, x1) == (x1, 0)

    # the host's table is read through leapsecs_init: a vector of ascending counts (empty on most hosts)
    host = LK.leapsecs_init()
    @test issorted(host)

    # a leap second is the 60th second of its minute through the calendar functions
    ct = LK.caltime()
    LK.caltime_utc(ct, x0, tab)
    @test ct.second == 60
    @test LK.caltime_tai(ct, tab) == x0
end

# ── upstream's own vectors: src/libtai/check.c on check.in gives check.out ───────────────────────

const _TAI_DIR = joinpath(pkgdir(LogicKernel), "vendor", "swipl-devel", "src", "libtai")

"The date and time of a line of check.in, `nothing` where C's `caltime_scan` answers 0 (libtai caldate_scan.c, caltime_scan.c)."
function _tai_scan(line::AbstractString)::Union{Nothing, LK.caltime}
    m = match(
        r"^(-?)(\d*)-(\d*)-(\d*)[ \tT]*(\d*):(\d*)(?::(\d*))?[ \t]*([+-])(\d\d)([0-9])(\d)",
        line
    )
    m === nothing && return nothing
    int(s) = s === nothing || isempty(s) ? 0 : parse(Int, s)
    y = int(m[2])
    offset = (int(m[9]) * 6 + int(m[10])) * 10 + int(m[11])
    return LK.caltime(
        LK.caldate(m[1] == "-" ? -y : y, int(m[3]), int(m[4])),
        int(m[5]), int(m[6]), int(m[7]), m[8] == "-" ? -offset : offset
    )
end

"The text C's `caltime_fmt` writes for `ct` (libtai caldate_fmt.c, caltime_fmt.c)."
function _tai_fmt(ct::LK.caltime)::String
    two(n) = lpad(n % 100, 2, '0')
    o = abs(ct.offset)
    return string(
        ct.date.year, '-', two(ct.date.month), '-', two(ct.date.day), ' ', two(ct.hour),
        ':', two(ct.minute), ':', two(ct.second),
        ct.offset < 0 ? " -" : " +", two(o ÷ 60), two(o % 60)
    )
end

"What libtai's check.c prints for one line, with the leap-second table `leapsecs`."
function _tai_check(line::AbstractString, leapsecs::Vector{UInt64})::String
    ct = _tai_scan(line)
    ct === nothing && return "unable to parse"
    t = LK.caltime_tai(ct, leapsecs)
    ct2 = LK.caltime()
    weekday, yearday = LK.caltime_utc(ct2, t, leapsecs)
    dayname = ("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")[weekday + 1]
    return string(
        string(t; base=16, pad=16),
        ' ',
        lpad(yearday, 3, '0'),
        "  ",
        dayname,
        ' ',
        _tai_fmt(ct2)
    )
end

"The leap-second table libtai's leapsecs.c makes of leapsecs.txt, of the first `n` leap seconds."
function _tai_table(n::Int)::Vector{UInt64}
    leapsecs = UInt64[]
    for line in eachline(joinpath(_TAI_DIR, "leapsecs.txt"))
        m = match(r"^\+(\d+)-(\d+)-(\d+)", line)
        (m === nothing || length(leapsecs) == n) && continue
        mjd = LK.caldate_mjd(
            LK.caldate(parse(Int, m[1]), parse(Int, m[2]), parse(Int, m[3]))
        )
        push!(
            leapsecs,
            UInt64(mjd + 1) * UInt64(86400) + UInt64(4611686014920671114) +
            UInt64(length(leapsecs))
        )
    end
    return leapsecs
end

@testset "S13FOLD2 libtai: every vector of check.in gives its line of check.out" begin
    # the table as leapsecs.c writes it (8 bytes a leap second, big endian), read back by leapsecs_read
    table(n) = mktemp() do path, io
        write(io, hton.(_tai_table(n)))
        close(io)
        LK.leapsecs_read(path)
    end
    given = readlines(joinpath(_TAI_DIR, "check.in"))
    wanted = readlines(joinpath(_TAI_DIR, "check.out"))
    @test length(given) == length(wanted) == 44
    # check.out is of the table up to 1998-12-31, 22 leap seconds; INSTALL: "the results for future dates will change when more
    # leap seconds are announced"
    leapsecs = table(22)
    @test length(leapsecs) == 22
    for (i, w) in zip(given, wanted)
        @test _tai_check(i, leapsecs) == w
    end
    # with the whole of leapsecs.txt (2005-12-31 is the 23rd) the C program, compiled, changes the last six dates
    leapsecs = table(typemax(Int))
    @test length(leapsecs) == 23
    wanted[39:44] = [
        "40000000f4875018 000  Fri 2100-01-01 17:42:15 +0000",
        "40000001b09f1218 000  Wed 2200-01-01 17:42:15 +0000",
        "40000007915fc518 000  Wed 3000-01-01 17:42:15 +0000",
        "4000003afff53a98 000  Sat 10000-01-01 17:42:15 +0000",
        "40001ca4f3758a20 364  Fri 999999-12-31 23:59:59 +0000",
        "40001ca4f3758a21 000  Sat 1000000-01-01 00:00:00 +0000"
    ]
    for (i, w) in zip(given, wanted)
        @test _tai_check(i, leapsecs) == w
    end
end
