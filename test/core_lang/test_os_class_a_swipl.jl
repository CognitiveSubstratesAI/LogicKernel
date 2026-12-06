# ORIGINAL: SURGE-S13's gate — the class-A functions of pl-os.c (src/os/pl-os.jl: Getenv, matchName, clock_jitter, ResetStdin, ctty_state/close_ctty,
# free_tmp_symbol, dir_key, lookupCanonicalDirFromId), on the database's `os_dir_table` and `os_org_terminal`.
# test/core_lang/test_os_class_a_swipl.jl — on every term type (the engine `_RDB` of rules_common.jl is generic over the term type).
#
# EXPECTED VALUES. swipl 10.1.20 is asked where a Prolog goal reaches the function: `getenv/2` on a set and an unset variable (the
# `Getenv` rows; run only when `swipl` is on the PATH and LOGICKERNEL_NO_SWIPL is not 1). The rest has no Prolog goal (a C helper,
# a data-structure function or a function of a flag that changes `get_time/1`'s digits, which no run repeats) and is hand-written from
# pl-os.c at the pin (18168e629eab), the comment of each row naming the lines it follows:
#   * matchName: pl-os.c:2646-2654 (the loop and the two tests);
#   * clock_jitter: pl-os.c:225-236 (`modf(t*50000.0, &i)`, `t = i/50000.0`); the expected values are the same arithmetic done by hand;
#   * ResetStdin: pl-os.c:2164-2168; close_ctty: pl-os.c:2854-2859; free_tmp_symbol: pl-os.c:627-631;
#   * dir_key: pl-os.c:1026-1030 with the MurmurHash2 values of the names computed by an independent implementation
#     (Python, the reference algorithm with seed 0x1a3be34a, 2026-12-06); lookupCanonicalDirFromId: pl-os.c:1049-1064.
# Not tested: the Windows rows (isDriveRelativePath, isNetBIOSChar) are out of scope.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/os/pl-os.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A fresh database and its local data: `(gd, ld)`."
function _s13_db()
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    return db.gd, db.ld
end

"Whether the descriptor `fd` is open (`fcntl(fd, F_GETFD)` does not fail)."
_s13_isopen(fd::Integer)::Bool = ccall(:fcntl, Cint, (Cint, Cint, Cint), Cint(fd), Cint(1), Cint(0)) >= 0

"A descriptor the test owns: `/dev/null` opened for reading."
_s13_open_null()::Int = Int(ccall(:open, Cint, (Cstring, Cint), "/dev/null", Cint(0)))

@testset "Getenv: the value when it fits a buffer of len bytes (pl-os.c:2519-2526)" begin
    name = "LK_S13_GETENV_PROBE"
    unset = "LK_S13_GETENV_UNSET"
    delete!(ENV, unset)
    try
        ENV[name] = "s13 value=a b"                     # 13 bytes
        # `l != (size_t)-1 && l < len`: the value and its NUL must fit
        @test LK.Getenv(name, 14) == "s13 value=a b"
        @test LK.Getenv(name, 4096) == "s13 value=a b"
        @test LK.Getenv(name, 13) === nothing           # l == len: no room for the NUL
        @test LK.Getenv(name, 0) === nothing
        @test LK.Getenv(unset, 4096) === nothing        # getenv3 answers (size_t)-1
        ENV[name] = ""                                  # set and empty: found with len 1, not with len 0
        @test LK.Getenv(name, 1) == ""
        @test LK.Getenv(name, 0) === nothing
        @test LK.Getenv("", 4096) === nothing           # an empty name is never found
        ENV[name] = "s13 value=a b"
        # swipl: getenv/2 answers the same value, and fails for the unset variable
        swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
        if swipl !== nothing
            goal = "(getenv('$name', V) -> write(v(V)) ; write(none)), nl, (getenv('$unset', U) -> write(v(U)) ; write(none))"
            out = read(
                pipeline(
                    addenv(`swipl -q -g $goal -t halt`, "LC_ALL" => "C"); stdin = devnull, stderr = devnull
                ), String
            )
            lines = split(out, '\n')
            @test lines[1] == "v(" * something(LK.Getenv(name, 4096), "<nothing>") * ")"
            @test lines[2] == "none"
            @test LK.Getenv(unset, 4096) === nothing
        end
    finally
        delete!(ENV, name)
    end
end

@testset "matchName: NAME=value and NAME against name (pl-os.c:2646-2654)" begin
    # hand-written from the C: `while( *name && *e == *name ) e++, name++;` then
    # `(*e == '=' || *e == EOS) && *name == EOS` answers `e+1` after a `=`, `e` (the NUL) at the end of e, else NULL
    rows = Tuple{String, String, Union{Nothing, String}}[
        ("PATH=/bin", "PATH", "/bin"),
        ("PATH", "PATH", ""),                          # the pointer to the terminating NUL
        ("PATHX=1", "PATH", nothing),                  # e goes on with X: neither `=` nor EOS
        ("PAT=1", "PATH", nothing),                    # e ends before name does: *name != EOS
        ("PATH==x", "PATH", "=x"),                     # only the first `=` separates
        ("PATH=", "PATH", ""),                         # an empty value
        ("=x", "", "x"),                               # the empty name matches an entry that starts with `=`
        ("", "", ""),
        ("", "A", nothing),
        ("a=1", "A", nothing),                         # case counts
        ("A=b\0c", "A", "b"),                          # a NUL ends the entry, as in C
        ("A\0=b", "A", ""),                            # ... also before the `=`
        ("HOME=/home/a=b", "HOME", "/home/a=b"),
        ("HOME2=/x", "HOME", nothing)
    ]
    for (e, n, want) in rows
        @test LK.matchName(e, n) == want
        @test (LK.matchName(e, n) === nothing) == (want === nothing)
    end
end

@testset "clock_jitter: 20-microsecond steps while mitigate_spectre is set (pl-os.c:225-236)" begin
    gd, ld = _s13_db()
    @test !LK.truePrologFlag(ld, LK.PLFLAG_MITIGATE_SPECTRE)     # the flag defaults to false: t passes unchanged
    ts = [0.0, 1.23456789, -1.23456789, 1.7e9 + 0.123456789, 3.0e-6, -3.0e-6, 0.99999999]
    for t in ts
        @test LK.clock_jitter(ld, t) === t
    end
    LK.setPrologFlagMask!(ld, LK.PLFLAG_MITIGATE_SPECTRE)
    @test LK.truePrologFlag(ld, LK.PLFLAG_MITIGATE_SPECTRE)
    # modf(t*50000.0, &i); t = i/50000.0, with i the integral part towards zero, worked by hand:
    @test LK.clock_jitter(ld, 0.0) === 0.0
    @test LK.clock_jitter(ld, 1.23456789) === 61728.0 / 50000.0       # 1.23456789*50000 = 61728.3945
    @test LK.clock_jitter(ld, -1.23456789) === -61728.0 / 50000.0     # towards zero, not down
    @test LK.clock_jitter(ld, 3.0e-6) === 0.0                         # 0.15 of a step
    @test LK.clock_jitter(ld, -3.0e-6) === -0.0                       # modf keeps the sign: -0.0
    @test LK.clock_jitter(ld, 0.99999999) === 49999.0 / 50000.0
    @test LK.clock_jitter(ld, 0.5) === 0.5                            # 25000 steps exactly
    @test isinf(LK.clock_jitter(ld, Inf)) && isnan(LK.clock_jitter(ld, NaN))
    @test LK.clock_jitter(ld, 1.7e9 + 0.123456789) <= 1.7e9 + 0.123456789
    @test 1.7e9 + 0.123456789 - LK.clock_jitter(ld, 1.7e9 + 0.123456789) < 2.0e-5 + 1.0e-6
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_MITIGATE_SPECTRE)
    @test LK.clock_jitter(ld, 1.23456789) === 1.23456789              # off again
end

@testset "ResetStdin: the buffer of Sinput is emptied and its function set saved once (pl-os.c:2164-2168)" begin
    gd, ld = _s13_db()
    s = LK.IOSTREAM()
    s.buffer = 2
    s.bufp = 7
    s.limitp = 11
    s.functions = LK.Smemfunctions
    ld.IO_streams[LK.SNO_USER_INPUT + 1] = s                          # Sinput is Suser_input(ld) here
    @test gd.os_org_terminal === nothing                              # org_terminal.read is NULL at the start
    LK.ResetStdin(ld)
    @test s.bufp == 2 && s.limitp == 2                                # limitp = bufp = buffer
    @test gd.os_org_terminal == LK.Smemfunctions                      # `!GD->os.org_terminal.read`: saved
    s.bufp = 5
    s.limitp = 9
    s.functions = LK.Sstringfunctions
    LK.ResetStdin(ld)
    @test s.bufp == 2 && s.limitp == 2
    @test gd.os_org_terminal == LK.Smemfunctions                      # already set: not overwritten
    # the copy of a database keeps the saved set and shares nothing with the first
    gd2 = LK.copy_global_data(gd)
    @test gd2.os_org_terminal == LK.Smemfunctions
    @test gd2.os_dir_table !== gd.os_dir_table
end

@testset "close_ctty: the duplicates of the three standard streams are closed (pl-os.c:2854-2859)" begin
    st = [LK.ctty_state(), LK.ctty_state(), LK.ctty_state()]
    @test all(x -> x.dup == -1 && x.fd == -1 && !x.valid, st)         # the default state: nothing to close
    fd1 = _s13_open_null()
    fd2 = _s13_open_null()
    fd3 = _s13_open_null()
    @test fd1 >= 0 && fd2 >= 0 && fd3 >= 0
    try
        st[1].dup = fd1
        st[2].fd = fd2                                                # `fd` is the stream's own descriptor: never closed
        st[2].dup = -1                                                # `dup < 0`: skipped
        st[3].dup = fd3
        @test _s13_isopen(fd1) && _s13_isopen(fd2) && _s13_isopen(fd3)
        @test LK.close_ctty(st) === nothing
        @test !_s13_isopen(fd1)
        @test _s13_isopen(fd2)                                        # untouched
        @test !_s13_isopen(fd3)
    finally
        _s13_isopen(fd1) && ccall(:close, Cint, (Cint,), Cint(fd1))
        _s13_isopen(fd2) && ccall(:close, Cint, (Cint,), Cint(fd2))
        _s13_isopen(fd3) && ccall(:close, Cint, (Cint,), Cint(fd3))
    end
end

@testset "free_tmp_symbol: the file of a registered temporary name is removed (pl-os.c:627-631)" begin
    gd, ld = _s13_db()
    try
        r = LK.TemporaryFile(ld, "s13sym", "", true)
        @test r isa Tuple
        name, file = r
        close(file)
        @test isfile(name) && name in gd.os_tmp_files
        @test LK.free_tmp_symbol(name, true) === nothing
        @test !ispath(name)                                           # the file went
        @test name in gd.os_tmp_files                                 # the registry is the table's: free_symbol touches no entry
        @test LK.free_tmp_symbol(name, true) === nothing              # a second removal does not raise (the file is gone)
        @test LK.free_tmp_symbol(joinpath(dirname(name), "swipl_s13_never_made"), true) === nothing
    finally
        LK.RemoveTemporaryFiles(gd)
    end
    @test isempty(gd.os_tmp_files)
end

@testset "dir_key: MurmurHash2 of the name masked by size-1 (pl-os.c:1026-1030)" begin
    # MurmurHash2(name, strlen(name), 0x1a3be34a) from an independent implementation (Python): hash, then `& 31` and `& 63`
    rows = Tuple{String, UInt32, Int, Int}[
        ("/", 0x0ac4127e, 30, 62),
        ("/tmp", 0x2f20505a, 26, 26),
        ("/usr/lib", 0x3011db1a, 26, 26),
        ("", 0x6823ddff, 31, 63),
        ("a", 0xc950f677, 23, 55),
        ("ab", 0x7f9f1a71, 17, 49),
        ("abc", 0xd91cb046, 6, 6),
        ("abcd", 0xd0553677, 23, 55),
        ("abcde", 0xab4dfd93, 19, 19)
    ]
    for (name, h, k32, k64) in rows
        @test LK.dir_key(name, 32) == UInt32(k32)
        @test LK.dir_key(name, 64) == UInt32(k64)
        @test LK.dir_key(name, 1) == UInt32(0)                        # size-1 = 0: one bucket
        @test LK.dir_key(name, 2) == (h & UInt32(1))
        @test LK.dir_key(name, 32) == (LK.MurmurHashAligned2(codeunits(name), ncodeunits(name), LK.MURMUR_SEED) & UInt32(31))
    end
    @test LK.dir_key("/tmp", 32) == LK.dir_key("/usr/lib", 32)        # one bucket for both: the chain case below
    @test LK.dir_key("abc\0def", 32) == LK.dir_key("abc", 32)         # strlen stops at the NUL
    @test LK.dir_key("/", 32) isa UInt32
end

@testset "lookupCanonicalDirFromId: the chains are walked, device and inode must both agree (pl-os.c:1049-1064)" begin
    gd, ld = _s13_db()
    tab = gd.os_dir_table
    @test tab.size == 0 && isempty(tab.entries)                       # GD->os.dir_table.size is 0 until the first directory
    st_root = stat("/")
    st_tmp = stat("/tmp")
    st_here = stat(@__DIR__)
    @test LK.lookupCanonicalDirFromId(gd, st_tmp) === nothing         # no table: NULL
    tab.entries = Union{Nothing, LK.CanonicalDir}[nothing for _ in 1:32]
    tab.size = 32
    @test LK.lookupCanonicalDirFromId(gd, st_tmp) === nothing         # a table without entries: NULL
    mkcd(path, st, next) = LK.CanonicalDir(path, path, UInt64(st.device), UInt64(st.inode), next)
    here = mkcd(@__DIR__, st_here, nothing)
    tmp = mkcd("/tmp", st_tmp, here)                                    # /tmp heads the bucket, the test directory follows it
    root = mkcd("/", st_root, nothing)
    @test LK.dir_key("/tmp", 32) + 1 == 27 && LK.dir_key("/", 32) + 1 == 31
    tab.entries[27] = tmp
    tab.entries[31] = root
    @test LK.lookupCanonicalDirFromId(gd, st_tmp) === tmp             # the head of a chain
    @test LK.lookupCanonicalDirFromId(gd, st_here) === here           # the second record of a chain (`dn = dn->next`)
    @test LK.lookupCanonicalDirFromId(gd, st_root) === root           # another bucket
    @test LK.lookupCanonicalDirFromId(gd, st_root).name == "/"
    # a directory that was never entered: NULL (one that shares neither device and inode with the three)
    other = stat("/dev")
    if all(s -> (s.device, s.inode) != (other.device, other.inode), (st_root, st_tmp, st_here))
        @test LK.lookupCanonicalDirFromId(gd, other) === nothing
    end
    # both numbers must agree: a record with this inode and another device, or this device and another inode, is no match
    tab.entries[31] = mkcd("/wrongdev", st_root, nothing)
    tab.entries[31].device = tab.entries[31].device + UInt64(1)
    @test LK.lookupCanonicalDirFromId(gd, st_root) === nothing
    tab.entries[31] = mkcd("/wronginode", st_root, nothing)
    tab.entries[31].inode = tab.entries[31].inode + UInt64(1)
    @test LK.lookupCanonicalDirFromId(gd, st_root) === nothing
    # the table belongs to the database: a second database has none
    gd2, _ = _s13_db()
    @test gd2.os_dir_table.size == 0
    @test LK.lookupCanonicalDirFromId(gd2, st_tmp) === nothing
    # a copy of the database carries its own chains, not the first's
    gd3 = LK.copy_global_data(gd)
    @test gd3.os_dir_table.size == 32 && gd3.os_dir_table.entries[27] !== tmp
    @test LK.lookupCanonicalDirFromId(gd3, st_tmp).name == "/tmp"
end
