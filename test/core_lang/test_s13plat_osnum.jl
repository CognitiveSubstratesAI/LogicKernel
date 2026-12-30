# ORIGINAL: S13PLAT, the numbers of the C headers on Linux and macOS (src/os/pl-osnum.jl), and the records that differ between the two systems.
# The macOS numbers are those of the headers Apple publishes (xnu, Libc); both columns are tested on any system.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test
const LK = LogicKernel
const _UT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "os_number: both columns" begin
    n(x) = (LK.os_number(x, false), LK.os_number(x, true))
    @test n(:EAGAIN) == (11, 35)
    @test n(:ENAMETOOLONG) == (36, 63)
    @test n(:ENOTEMPTY) == (39, 66)
    @test n(:ELOOP) == (40, 62)
    @test n(:EILSEQ) == (84, 92)
    @test n(:O_NONBLOCK) == (0x800, 0x4)
    @test n(:O_NOCTTY) == (0x100, 0x20000)
    @test n(:O_CLOEXEC) == (0x80000, 0x1000000)
    @test n(:O_DIRECTORY) == (0x10000, 0x100000)
    @test n(:F_DUPFD_CLOEXEC) == (1030, 67)
    @test (n(:F_RDLCK), n(:F_WRLCK), n(:F_SETLK), n(:F_SETLKW)) ==
        ((0, 1), (1, 3), (6, 8), (7, 9))
    @test (n(:SIG_BLOCK), n(:SIG_UNBLOCK), n(:SIG_SETMASK)) == ((0, 1), (1, 2), (2, 3))
    @test (n(:CLOCK_PROCESS_CPUTIME_ID), n(:CLOCK_THREAD_CPUTIME_ID)) == ((2, 12), (3, 16))
    @test (n(:ISIG), n(:VTIME), n(:VMIN)) == ((1, 0x80), (5, 17), (6, 16))
    @test (n(:RLIMIT_AS), n(:RLIMIT_MEMLOCK), n(:RLIMIT_NPROC), n(:RLIMIT_NOFILE)) ==
        ((9, 5), (8, 6), (6, 7), (7, 8))
    @test (n(:SOL_SOCKET), n(:SO_REUSEADDR), n(:SO_SNDBUF), n(:SO_BROADCAST)) ==
        ((1, 0xffff), (2, 4), (7, 0x1001), (6, 0x20))
    @test (n(:AF_INET6), n(:IP_ADD_MEMBERSHIP), n(:IP_DROP_MEMBERSHIP)) ==
        ((10, 30), (35, 12), (36, 13))
    @test (n(:MSG_NOSIGNAL), n(:MSG_DONTWAIT), n(:SUN_PATH)) ==
        ((0x4000, 0x80000), (0x40, 0x80), (108, 104))
    @test n(:POSIX_SPAWN_SETSID) == (0x80, 0x400)
    @test (n(:RTLD_NOLOAD), n(:RTLD_DEEPBIND), n(:RTLD_GLOBAL), n(:RTLD_NODELETE)) ==
        ((0x4, 0x10), (0x8, 0), (0x100, 0x8), (0x1000, 0x80))   # glibc's and Apple's <dlfcn.h>
    @test n(:RTLD_DEFAULT) == (0, -2)
    # <locale.h>, in the order of glibc's numbers
    lc = (
        :LC_CTYPE, :LC_NUMERIC, :LC_TIME, :LC_COLLATE, :LC_MONETARY, :LC_MESSAGES, :LC_ALL
    )
    @test map(n, lc) == ((0, 2), (1, 4), (2, 5), (3, 1), (4, 3), (5, 6), (6, 0))
    @test (n(:LC_CTYPE_MASK), n(:LC_NUMERIC_MASK)) == ((1, 2), (2, 16))    # glibc: `1 << category`; macOS: its own order
    # <winsock2.h>, <ws2ipdef.h>
    w(x) = LK.os_number(x, false, true)
    @test [w(r.name) for r in LK.OS_NUMBERS_WIN] == [
        nothing, 0xffff, 4, 0x1001, 0x1007, 0x20, nothing, 23, 12, 13, nothing, nothing,
        0x80000000 | (4 << 16) | (Int('f') << 8) | 126, 2, 4, 5, 1, 3, nothing, 0,
        nothing, nothing
    ]
    @test LK.os_ssl_library("libssl.so.3", "ssl", 64, true) == "libssl-3-x64"
    @test LK.os_ssl_library("libssl.so.3", "ssl", 32, true) == "libssl-3"
    @test LK.os_ssl_library("libssl.so.3", "ssl", 64, false) ==
        LK.os_library("libssl.so.3", "ssl")
    @test w(:EAGAIN) == 11                                      # no row: Linux's
    # the ioctl numbers, from the formula of <sys/ioccom.h>: direction, size, group, number
    ioc(dir, size, group, num) = dir | (size << 16) | (Int(group) << 8) | num
    @test n(:TIOCGWINSZ) == (0x5413, ioc(0x40000000, 8, 't', 104))
    @test n(:TIOCSCTTY) == (0x540e, ioc(0x20000000, 0, 't', 97))
    @test n(:FIONBIO) == (0x5421, ioc(0x80000000, 4, 'f', 126))
    @test length(unique(r.name for r in LK.OS_NUMBERS)) == length(LK.OS_NUMBERS)
end

@testset "a name a system does not have" begin
    @test LK.os_number(:SO_BINDTODEVICE, true) === nothing
    @test LK.os_number(:SOCK_CLOEXEC, true) === nothing
    @test LK.os_number(:O_EXEC, false) === nothing
    @test LK.os_number_ex(:O_EXEC, true) == 0x40000000
    e = try
        LK.os_number_ex(:O_PATH, true)
    catch err
        err
    end
    @test e isa ErrorException && e.msg == "O_PATH is not defined on this system"
    @test_throws ArgumentError LK.os_number(:NO_SUCH_NAME)
end

@testset "library names" begin
    @test LK.os_library("libc.so.6", "c", false) == "libc.so.6"
    @test LK.os_library("libc.so.6", "c", true) == "libc.dylib"
end

@testset "sockaddr, flock, sigset_t, termios" begin
    a = LK.os_sockaddr_family!(zeros(UInt8, 16), 2, 16, false)
    @test a[1:2] == [0x02, 0x00] && LK.os_sockaddr_family(a, false) == 2
    b = LK.os_sockaddr_family!(zeros(UInt8, 28), 30, 28, true)
    @test b[1:2] == [28, 30] && LK.os_sockaddr_family(b, true) == 30
    @test LK.os_sockaddr_family(UInt8[0x02, 0x01], false) == 258
    @test LK.os_flock(1, false) == [1, 0, 0, 0]
    f = reinterpret(UInt8, LK.os_flock(3, true))                # l_type is at byte 20
    @test f[21] == 3 && count(!iszero, f) == 1
    @test (sizeof(LK.sigset_linux), sizeof(LK.sigset_darwin)) == (128, 4)
    @test (sizeof(LK.termios_linux), sizeof(LK.termios_darwin)) == (60, 72)
    @test fieldoffset(LK.termios_darwin, 6) == 56               # c_ispeed after 32 + 20 bytes and the padding
    cc = ntuple(i -> i % UInt8, Val(20))
    r = LK.termios_raw(LK.termios_darwin(), 5, 6, cc)
    @test (r.c_oflag, r.c_lflag, r.c_cc, r.c_iflag) == (5, 6, cc, 0)
    q = LK.termios_raw(LK.termios_linux(), 5, 6, ntuple(i -> i % UInt8, Val(32)))
    @test (q.c_oflag, q.c_lflag, q.c_cc[32], q.c_line) == (5, 6, 32, 0)
end

@testset "the signals of macOS" begin
    d = Dict(LK.SIGNAMES_DARWIN)
    @test length(d) == length(LK.SIGNAMES_DARWIN) == 31
    @test sort(unique(values(d))) == 1:31                       # macOS has 31 signals, each has one name
    @test (d["bus"], d["usr1"], d["usr2"], d["chld"], d["sys"], d["stop"]) ==
        (10, 30, 31, 20, 12, 17)
    @test all(s -> any(==(s), values(d)), first.(LK.SIGNAMES_FLAGS))
end

@testset "PL_w32thread_raise, _filetime_seconds" begin
    gd = LK.PL_global_data{_UT}()
    ld = LK.PL_local_data{_UT}(gd)
    LK._set_main_engine!(gd, ld)
    info = gd.thread.infos[1]
    posted = Tuple{Int, Int}[]
    post(id, msg) = push!(posted, (id, msg))
    @test !LK.PL_w32thread_raise(post, gd, info.tid, 0) &&
        !LK.PL_w32thread_raise(post, gd, -5, 2)
    @test isempty(posted) && LK.pendingSignal(ld, 2) == 0
    @test LK.PL_w32thread_raise(post, gd, info.tid, 2)
    @test posted == [(info.tid, 5225)] && LK.pendingSignal(ld, 2) == 1      # WM_USER+4201
    @test LK._filetime_seconds(0x00000001, 0x00989680) == 4294967296 * 1.0e-7 + 1.0
end

# pl-thread.c:1872-1875: a signal that is raised while pending sets `LD->signal.forced`; pl-setup.c:1286-1307 and pl-inline.h:712-721 read it.
@testset "a forced SIGINT (S13WINNAMES)" begin
    gd = LK.PL_global_data{_UT}()
    ld = LK.PL_local_data{_UT}(gd)
    LK._set_main_engine!(gd, ld)
    info = gd.thread.infos[1]
    post(id, msg) = nothing
    @test LK.PL_w32thread_raise(post, gd, info.tid, 2) && !LK.sigint_forced(ld)
    @test LK.handleSigInt(ld) == 0 && LK.pendingSignal(ld, 2) == 1         # pending, not forced
    @test LK.PL_w32thread_raise(post, gd, info.tid, 2) && LK.sigint_forced(ld)
    ld.critical = 1
    @test LK.is_signalled_unblocked(ld) == Sys.iswindows()                # #ifndef __unix__
    ld.critical = 0
    @test LK.handleSigInt(ld) == 1
    @test LK.pendingSignal(ld, 2) == 0 && !LK.sigint_forced(ld)
    @atomic ld.gc.sig_forced = 2
    @test LK.handleSigInt(ld) == 0 && LK.sigint_forced(ld)                # forced, not pending
end
