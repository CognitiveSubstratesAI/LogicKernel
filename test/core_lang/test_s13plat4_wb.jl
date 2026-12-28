# ORIGINAL: S13PLAT4, white-box rows for the pure functions of the Windows and macOS arms, which any system can call. Each expected value
# is worked out from the C or the cmake file named beside it; swipl on Linux answers only for the Linux column.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test
const LK = LogicKernel
const _UT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "the architecture and the format of an executable" begin
    # cmake/Ports.cmake:17-20 is the lower-cased processor-system name; cmake/port/Windows.cmake:12-25 names Windows' three
    @test LK._plarch(:Linux, :x86_64) == "x86_64-linux"         # swipl 10.1.20's flag `arch`
    @test LK._plarch(:Linux, :aarch64) == "aarch64-linux"
    @test LK._plarch(:Darwin, :x86_64) == "x86_64-darwin"
    @test LK._plarch(:Darwin, :aarch64) == "arm64-darwin"       # CMAKE_SYSTEM_PROCESSOR is `arm64` there
    @test LK._plarch(:NT, :x86_64) == "x64-win64"
    @test LK._plarch(:NT, :aarch64) == "arm64-win64"
    @test LK._plarch(:NT, :i686) == "i386-win32"
    @test LK.PLARCH == LK._plarch(Sys.KERNEL, Sys.ARCH)
    @test LK._exec_format.([:Linux, :Darwin, :NT]) == ["elf", "macho", "unknown"]
end

@testset "_tzi_timezone" begin
    # TIME_ZONE_INFORMATION (<timezoneapi.h>): Bias 0, StandardDate.wMonth 70, StandardBias 84, DaylightBias 168; 172 bytes
    function tzi(bias, month, standard, daylight)
        b = zeros(UInt8, 172)
        b[1:4] = reinterpret(UInt8, Int32[bias])
        b[71:72] = reinterpret(UInt8, UInt16[month])
        b[85:88] = reinterpret(UInt8, Int32[standard])
        b[169:172] = reinterpret(UInt8, Int32[daylight])
        return b
    end
    @test LK._tzi_timezone(tzi(-60, 10, 0, -60)) == -3600       # one hour east; the daylight bias is no part of `timezone`
    @test LK._tzi_timezone(tzi(300, 11, 0, -60)) == 18000
    @test LK._tzi_timezone(tzi(-60, 10, 5, 0)) == -3300
    @test LK._tzi_timezone(tzi(-330, 0, 5, 0)) == -19800        # no StandardDate: StandardBias is ignored
end

@testset "_mach_cpu_seconds" begin
    # struct thread_basic_info: user_time (seconds, microseconds), system_time (seconds, microseconds), ...
    info = Int32[3, 250000, 7, 500000, 9, 9, 9, 9, 9, 9]
    @test LK._mach_cpu_seconds(info, LK.CPU_USER) == 3.25
    @test LK._mach_cpu_seconds(info, LK.CPU_SYSTEM) == 7.5
end

@testset "atos(1) and addr2line(1)" begin
    # ADDR2LINE_CMD, ADDR2LINE_EXEC (pl-cstack.c:1125-1137); macOS prints a NULL `%p` as 0x0
    @test LK._cstack_addr2line_cmd("/x/a b.dylib", UInt64(0x1f4), true) ==
        "atos -o \"/x/a b.dylib\" --fullPath 0x1f4"
    @test LK._cstack_addr2line_cmd("f", UInt64(0), true) == "atos -o \"f\" --fullPath 0x0"
    @test LK._cstack_addr2line_cmd("f", UInt64(0), false) == "addr2line -fe \"f\" (nil)"
    @test LK._cstack_addr2line_exec("/x/a b.dylib", true).exec ==
        ["atos", "-o", "/x/a b.dylib", "--fullPath"]
    @test LK._cstack_addr2line_exec("/x/a b.so", false).exec ==
        ["addr2line", "-fe", "/x/a b.so"]
    # the example lines of pl-cstack.c:1126 and :1158
    atos(s) = LK.read_addr2line(Val(:atos), IOBuffer(s), 1024)
    @test atos("prologToplevel (in libswipl.8.5.20.dylib) (pl-pro.c:560)\n") ==
        (true, "prologToplevel() at pl-pro.c:560")
    @test atos("func (in lib.dylib) + 0\n") == (true, "func()")
    # the reader of this system's program: addr2line's two lines, or atos' one
    two = "f\na.c:1\n"
    @test LK._cstack_read_answer(IOBuffer(two), 1024) ==
        (Sys.isapple() ? (true, "f") : (true, "f() at a.c:1"))
end

@testset "the signals of Windows, _os_signal_note" begin
    # the C runtime's <signal.h> has six signals (mingw-w64 crt/signal.h:18-25)
    d = Dict(LK.SIGNAMES_WIN)
    @test length(d) == length(LK.SIGNAMES_WIN) == 6
    @test (d["int"], d["ill"], d["fpe"], d["segv"], d["term"], d["abrt"]) ==
        (2, 4, 8, 11, 15, 22)
    @test (LK.os_number(:SIGCHLD, false), LK.os_number(:SIGCHLD, true)) == (17, 20)
    os = LK.os_signals_t()
    @test (@atomic os.arrived) == 0 && !(@atomic os.wake.set) && isempty(os.callbacks)
    LK._os_signal_note(os, 15)
    @test (@atomic os.arrived) == UInt64(1) << 14 && (@atomic os.wake.set)
    LK._os_signal_note(os, 2)
    @test (@atomic os.arrived) == (UInt64(1) << 14) | (UInt64(1) << 1)
end

@testset "_system_stack_defaults" begin
    # DEFSTACKLIMIT and DEFTABLE are 1 GiB (pl-init.h:131-138); on Windows the registry may set them
    Sys.iswindows() ||
        @test LK._system_stack_defaults() == (stack_limit=1 << 30, table_space=1 << 30)
end

@testset "check_thread_cycles" begin
    # pl-prof.c:263-293 (af9e2e7e): three runs of 1 ms, the best rate counts, good between 0.1 and 100 cycles per nsec
    @test (LK.os_number(:CLOCK_MONOTONIC, false), LK.os_number(:CLOCK_MONOTONIC, true)) ==
        (1, 6)
    function calibrate(readings, step=1_000_000)
        st, left, t = LK.prof_statics(), copy(readings), 0
        @test st.cycles_ok == -1
        LK.check_thread_cycles(st, () -> popfirst!(left), () -> (t += step))
        return (
            st.cycles_ok, st.cycles_per_ns, st.cycles_rate, length(left), LK._cycles_why(st)
        )
    end
    u(v...) = Union{Nothing, UInt64}[x === nothing ? nothing : UInt64(x) for x in v]
    @test calibrate(u(0, 2_000_000, 10, 4_000_010, 20, 3_000_020)) ==
        (1, 4.0, 4.0, 0, "; QueryThreadCycleTime(): used, 4.000 cycles/ns")
    # 1 ms is waited for: with steps of 0.4 ms the run is 1.2 ms long
    @test calibrate(u(0, 3_000_000, 0, 3_000_000, 0, 3_000_000), 400_000)[1:3] ==
        (1, 2.5, 2.5)
    # no progress, a counter too fast or too slow, and a call that fails: rejected
    @test calibrate(u(5, 5, 5, 5, 5, 5)) ==
        (0, 0.0, 0.0, 0, "; QueryThreadCycleTime(): rejected, 0.000 cycles/ns")
    @test calibrate(u(0, 200_000_000, 0, 0, 0, 0))[1:3] == (0, 0.0, 200.0)
    @test calibrate(u(0, 50_000, 0, 0, 0, 0))[1:3] == (0, 0.0, 0.05)
    @test calibrate(u(nothing, 1, 2))[1:4] == (0, 0.0, 0.0, 2)
end

@testset "the stat records of macOS and Windows, _stat_members" begin
    # libuv's `uv_stat_t` is the same on every 64-bit system, so Linux can compare Julia's `jl_stat` with statx(2)
    mktemp() do path, io
        write(io, "abc")
        close(io)
        @test LK._file_chmod(path, Int(0o640)) == 0
        @test LK._file_utime(path, 1000000000, 1100000000) == 0
        buf = zeros(UInt8, ccall(:jl_sizeof_stat, Cint, ()))
        @test ccall(:jl_stat, Int32, (Cstring, Ptr{UInt8}), path, buf) == 0
        got = LK._stat_members(buf, LK._UVSTAT_OFFSETS)
        @test got[1:3] == (0o100640, 1000000000, 1100000000)
        @test got == LK._file_statx(path)
    end
    # struct _stat64 (sys/stat.h): st_mode at 6, st_atime 32, st_mtime 40, st_ctime 48; 56 bytes
    b = zeros(UInt8, 56)
    b[5:8] = [0xff, 0xff, 0x24, 0x81]                           # st_ino's end, then _S_IFREG | 0444
    b[33:56] = reinterpret(UInt8, Int64[11, 2 ^ 40, 13])
    @test LK._stat_members(b, LK._STAT64_OFFSETS) == (0o100444, 11, 2^40, 13)
    @test LK._file_chmod("/no/such/file", Int(0o600)) == -1
    @test LK._file_utime("/no/such/file", 1, 2) == -1
end

@testset "jpl.c's CLASSPATH" begin
    @test withenv(LK.jpl_classpath, "CLASSPATH" => "a.jar:b.jar") == "a.jar:b.jar"
    @test withenv(LK.jpl_classpath, "CLASSPATH" => "") == ""        # set and empty is a class path, as in the C
    @test withenv(LK.jpl_classpath, "CLASSPATH" => nothing) === nothing
end
