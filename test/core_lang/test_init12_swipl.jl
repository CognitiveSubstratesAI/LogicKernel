# ORIGINAL: INIT12's gate: the environment, memory and executable-search functions of pl-os.c (src/os/pl-os.jl) and the home check/search,
# `initPaths`, the ABI key and `giveVersionInfo` of pl-init.c (src/pl-init.jl), swipl-devel 18168e629eab.
# test/core_lang/test_init12_swipl.jl — OsError, clock_jitter, CpuCount, setOSPrologFlags, UsedMemory, FreeMemory, Getenv, okToExec, Which,
# findExecutable, initExpand, initOs, abi_version, print_abi_version, giveVersionInfo, check_home, searchHome, findHome, initPaths.
#   * EXPECTED VALUES: from the oracle where it can be asked. `swipl --abi-version` and the flag `abi_version` of the dev machine's swipl
#     10.1.20 give the key `swipl-abi-2-68-af434211-e5ee110c` for built_in 2940420625 and vmi 3857584396 (the two signatures as integers),
#     `swipl --arch` and `--version` the architecture and version text. The error texts are strerror's (checked with `open/3` on a missing file).
#     What swipl cannot be asked (a C function no predicate reaches: the home search's verbose text, `Which`, `findExecutable`, `okToExec`) is
#     written from the C source at the pin (src/pl-os.c: okToExec 3180, Which 3195, findExecutable 3104; src/pl-init.c: check_home 342,
#     searchHome 582, findHome 674, initPaths 862, giveVersionInfo 1835) and each such row says so.
#   * The file names of temporary directories have capitals: every database here has `file_name_case_handling` set to case_sensitive, so
#     `AbsoluteFile` does not lower-case them (as test_lb7_swipl.jl).
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _I12 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _I12_KEY = "swipl-abi-2-68-00000001-00000002"

"A database with the halt seam off, and a local data of it with case-sensitive file names."
function _i12_dbs()
    gd = LK.PL_global_data{_I12}()
    gd.halt_exit = false
    empty!(gd.halt_exited)
    ld = LK.PL_local_data{_I12}(gd)
    @test LK.setFileNameCaseHandlingName(ld, "case_sensitive")
    return gd, ld
end

"Run `f()` with the engine's `user_output` on a memory stream: `(its answer, the text written)`."
function _i12_out(f, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.IO_streams[LK.SNO_USER_OUTPUT + 1]
    ld.IO_streams[LK.SNO_USER_OUTPUT + 1] = s
    ld.S__iob[LK.SNO_USER_OUTPUT + 1] = s
    r = nothing
    try
        r = f()
    finally
        ld.IO_streams[LK.SNO_USER_OUTPUT + 1] = old
        ld.S__iob[LK.SNO_USER_OUTPUT + 1] = old
    end
    LK.Sclose(s)
    b = bufp[]
    return (r, (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]]))
end

"Run `f()` with the engine's `user_error` (and `user_input`) on memory streams: `(its answer, the text written to user_error)`."
function _i12_err(f, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    stand_in = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    old_err = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    old_in = ld.IO_streams[LK.SNO_USER_INPUT + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    ld.IO_streams[LK.SNO_USER_INPUT + 1] = stand_in
    ld.S__iob[LK.SNO_USER_INPUT + 1] = stand_in
    r = nothing
    try
        r = f()
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old_err
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old_err
        ld.IO_streams[LK.SNO_USER_INPUT + 1] = old_in
        ld.S__iob[LK.SNO_USER_INPUT + 1] = old_in
    end
    LK.Sclose(s)
    LK.Sclose(stand_in)
    b = bufp[]
    return (r, (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]]))
end

"The texts of the messages the local data collected since `n0` (what `Sdprintf` wrote)."
_i12_msgs(ld, n0::Int) = String[sym_text(a) for (_, a) in ld.messages[(n0 + 1):end]]

"An executable file `path` holding `text`."
function _i12_exe(path::String, text::String)
    write(path, text)
    chmod(path, 0o755)
    return path
end

"A home `<root>/home` whose `ABI` file holds `abi`, and `<root>/bin/swipl` with `<root>/swipl.home` naming the home: `(exe, home)`."
function _i12_layout(root::String, abi::String)
    mkpath(joinpath(root, "bin"))
    mkpath(joinpath(root, "home"))
    exe = _i12_exe(joinpath(root, "bin", "swipl"), "not a script\n")
    write(joinpath(root, "home", "ABI"), abi * "\n")
    write(joinpath(root, "swipl.home"), "home\n")
    return (exe, joinpath(root, "home"))
end

# ----- pl-os.c -----

@testset "OsError (pl-os.c: strerror)" begin
    @test LK.OsError(2) == "No such file or directory"             # swipl: catch(open('/nonexistent/x', read, _), E, true): "No such file or directory"
    @test LK.OsError(13) == "Permission denied"
    @test LK.OsError(2) != LK.OsError(13)                          # non-vacuity: the number is read
    @test LK.OsError(0) == Libc.strerror(0)
end

@testset "clock_jitter (pl-os.c: 20 microseconds under mitigate_spectre)" begin
    gd, ld = _i12_dbs()
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_MITIGATE_SPECTRE)
    @test !LK.truePrologFlag(ld, LK.PLFLAG_MITIGATE_SPECTRE)
    @test LK.clock_jitter(ld, 1.234567) === 1.234567              # off: unaltered
    LK.setPrologFlagMask!(ld, LK.PLFLAG_MITIGATE_SPECTRE)
    @test LK.truePrologFlag(ld, LK.PLFLAG_MITIGATE_SPECTRE)
    # modf(1.234567*50000 = 61728.35, &i): i = 61728, i/50000 = 1.23456
    @test LK.clock_jitter(ld, 1.234567) === 1.23456
    @test LK.clock_jitter(ld, -1.234567) === -1.23456            # toward zero, not floor
    @test LK.clock_jitter(ld, 0.00001) === 0.0                   # 0.5 of a step: 0
    @test LK.clock_jitter(ld, 0.0) === 0.0
    @test LK.clock_jitter(ld, 0.000015) === 0.0                  # 0.75 of a step: cut, not rounded
    @test LK.clock_jitter(ld, 2.0) === 2.0                       # a multiple of 20 microseconds is unaltered
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_MITIGATE_SPECTRE)
    @test LK.clock_jitter(ld, 1.234567) === 1.234567
end

@testset "CpuCount, setOSPrologFlags (pl-os.c: sysconf(_SC_NPROCESSORS_ONLN), the flag cpu_count)" begin
    n = LK.CpuCount()
    @test n isa Int && n >= 1
    if Sys.which("getconf") !== nothing                            # the same sysconf, asked by another program
        @test n == parse(Int, strip(read(`getconf _NPROCESSORS_ONLN`, String)))
    end
    gd, _ = _i12_dbs()
    LK.setPrologFlag(gd, "cpu_count", LK.FT_INTEGER, 987654)       # not the answer of CpuCount
    f = LK.current_prolog_flag(gd, "cpu_count")
    @test f !== nothing && f.i == 987654 && f.i != n               # non-vacuity
    @test LK.setOSPrologFlags(gd) === nothing
    f = LK.current_prolog_flag(gd, "cpu_count")
    @test f !== nothing && f.i == n
end

@testset "UsedMemory, FreeMemory (pl-os.c): 0, and -1 without a limit on the data (swipl: statistics(memory, [0,-1]))" begin
    @test LK.UsedMemory() isa Int
    @test LK.UsedMemory() == 0
    @test LK.FreeMemory() isa Int
    @test LK.FreeMemory() == -1
end

@testset "Getenv (pl-os.c: a value shorter than the buffer)" begin
    withenv("I12_VAR" => "abc", "I12_UNSET" => nothing) do
        @test LK.Getenv("I12_VAR") == "abc"
        @test LK.Getenv("I12_VAR", 4) == "abc"                      # 3 bytes < 4
        @test LK.Getenv("I12_VAR", 3) === nothing                   # 3 bytes do not fit in 3 (the NUL)
        @test LK.Getenv("I12_VAR", 1) === nothing
        @test LK.Getenv("I12_UNSET") === nothing
        @test LK.Getenv("") === nothing
    end
    withenv("I12_VAR" => "x"^(LK.PATH_MAX - 1)) do
        @test LK.Getenv("I12_VAR") == "x"^(LK.PATH_MAX - 1)
    end
    withenv("I12_VAR" => "x"^LK.PATH_MAX) do
        @test LK.Getenv("I12_VAR") === nothing                      # the default buffer is PATH_MAX
        @test LK.Getenv("I12_VAR", LK.PATH_MAX + 1) == "x"^LK.PATH_MAX
    end
end

@testset "okToExec (pl-os.c: a regular file that can be executed)" begin
    mktempdir() do dir
        f = joinpath(dir, "tool")
        write(f, "text\n")
        chmod(f, 0o644)
        @test LK.okToExec(f) === nothing                            # no execute permission
        chmod(f, 0o755)
        @test LK.okToExec(f) == f
        @test LK.okToExec(dir) === nothing                          # a directory has x, but is no regular file
        @test LK.okToExec(joinpath(dir, "absent")) === nothing
    end
end

@testset "Which (pl-os.c: PATH search; an empty element is the working directory)" begin
    mktempdir() do dir1
        mktempdir() do dir2
            t1 = _i12_exe(joinpath(dir1, "i12tool"), "one\n")
            t2 = _i12_exe(joinpath(dir2, "i12tool"), "two\n")
            write(joinpath(dir1, "i12plain"), "no x\n")
            @test LK.Which(t1) == t1                                  # a name with a slash is checked as it is
            @test LK.Which(joinpath(dir1, "i12plain")) === nothing
            withenv("PATH" => string(dir1, ":", dir2)) do
                @test LK.Which("i12tool") == t1                       # the first element
                @test LK.Which("i12plain") === nothing                # found, not executable
                @test LK.Which("i12absent") === nothing
            end
            withenv("PATH" => string(dir2, ":", dir1)) do
                @test LK.Which("i12tool") == t2
            end
            withenv("PATH" => string("/i12/absent:", dir1)) do
                @test LK.Which("i12tool") == t1                       # an element that does not exist is skipped
            end
            cd(dir2) do
                withenv("PATH" => string(":", dir1)) do
                    @test LK.Which("i12tool") == "i12tool"            # the empty element: the working directory, first
                end
                withenv("PATH" => dir1) do
                    @test LK.Which("i12tool") == t1
                end
                withenv("PATH" => string("/i12/absent:", dir1)) do
                    @test LK.Which("i12tool") == t1                   # a missing element then dir1: no empty element is made of the ':'
                end
                @test LK.Which("./i12tool") == "./i12tool"           # a name with a slash: no search
                mkpath("i12sub")
                _i12_exe(joinpath("i12sub", "i12tool"), "three\n")
                _i12_exe(".i12hidden", "four\n")
                withenv("PATH" => dir1) do
                    @test LK.Which("i12sub/i12tool") == "i12sub/i12tool"   # a relative name with a slash is not searched for in PATH
                    @test LK.Which(".i12hidden") == ".i12hidden"            # a name that starts with a dot neither
                end
            end
            withenv("PATH" => dir1) do
                @test LK.Which("sh") === nothing                      # non-vacuity of the next row: dir1 holds no sh
            end
            withenv("PATH" => nothing) do                              # PATH unset: DEFAULT_PATH, "/bin:/usr/bin"
                @test LK.Which("sh") == (isfile("/bin/sh") ? "/bin/sh" : "/usr/bin/sh")
            end
        end
    end
    @test LK.DEFAULT_PATH == "/bin:/usr/bin" && LK.PATHSEP == ':'
end

@testset "findExecutable (pl-os.c: Which, then the interpreter of a #! script)" begin
    mktempdir() do dir
        bin = _i12_exe(joinpath(dir, "i12bin"), "plain data\n")
        sh1 = _i12_exe(joinpath(dir, "i12sh1"), "#!/bin/sh\necho hi\n")
        sh2 = _i12_exe(joinpath(dir, "i12sh2"), "#!  \t/usr/bin/env sh -x\n")
        sh3 = _i12_exe(joinpath(dir, "i12sh3"), "#!")
        sh4 = _i12_exe(joinpath(dir, "i12sh4"), "#/bin/sh\n")
        @test LK.findExecutable(nothing) === nothing
        @test LK.findExecutable(bin) == bin                         # no #!: the file
        @test LK.findExecutable(sh1) == "/bin/sh"                   # the interpreter
        @test LK.findExecutable(sh2) == "/usr/bin/env"              # blanks skipped, the word ends at a blank
        @test LK.findExecutable(sh3) == ""                          # `#!` and nothing after it
        @test LK.findExecutable(sh4) == sh4                         # `#` without `!`
        @test LK.findExecutable("./" * "i12nothing") == "./i12nothing"   # nothing found: the name itself
        withenv("PATH" => dir) do
            @test LK.findExecutable("i12bin") == bin                # through Which
            @test LK.findExecutable("i12sh1") == "/bin/sh"
            @test LK.findExecutable("i12nothing") == "i12nothing"
        end
        if Libc.getuid() != 0
            unreadable = _i12_exe(joinpath(dir, "i12unreadable"), "#!/bin/sh\n")
            chmod(unreadable, 0o111)                                # executable, not readable: open() fails, the file is the answer
            @test LK.findExecutable(unreadable) == unreadable
        end
        @test LK.findExecutable("/" * "d"^LK.PATH_MAX) === nothing   # PrologPath refuses a name this long
    end
end

@testset "initExpand!, initEnviron, cleanupExpand!, clean_tmp_dir, initOs, cleanupOs (pl-os.c)" begin
    gd, ld = _i12_dbs()
    gd.paths_CWDdir = "/some/where/"
    @test LK.initExpand!(gd) === nothing
    @test gd.paths_CWDdir == ""
    gd.paths_CWDdir = "/some/where/"
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE)
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE_PRESERVING)
    @test !LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE) &&
        !LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE_PRESERVING)
    @test LK.initOs(gd, ld) === true
    @test gd.paths_CWDdir == ""                                     # initExpand ran
    @test LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE)
    @test LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE_PRESERVING)
    @test LK.initEnviron() === nothing
    @test LK.cleanupExpand!(ld.GD) === nothing
    @test LK.clean_tmp_dir() === nothing
    @test LK.cleanupOs(ld) === nothing
end

# ----- pl-init.c -----

@testset "abi_version (pl-init.c: swipl-abi-<fli>-<qlf>-<hex>-<hex>)" begin
    @test LK.PL_FLI_VERSION == 2 && LK.PL_QLF_LOADVERSION == 68 &&
        LK.PLPKGNAME == "swipl" && LK.ABI_MAX == 50
    # the dev machine's swipl: `swipl --abi-version` is swipl-abi-2-68-af434211-e5ee110c; its flag abi_version has
    # built_in:2940420625 and vmi:3857584396 (= 0xaf434211 and 0xe5ee110c)
    @test LK.abi_version(2940420625, 3857584396) == "swipl-abi-2-68-af434211-e5ee110c"
    @test LK.abi_version(0xdeadbeef, 0xa5b83da7) == "swipl-abi-2-68-deadbeef-a5b83da7"
    @test LK.abi_version(1, 2) == "swipl-abi-2-68-00000001-00000002" == _I12_KEY   # eight digits, zero padded
    @test LK.abi_version(-1, 0) == "swipl-abi-2-68-ffffffff-00000000"             # a C unsigned: the low 32 bits
    @test LK.abi_version(1, 2) != LK.abi_version(2, 1)                              # the order of the two
    @test LK.abi_version(0, 0) == "swipl-abi-2-68-00000000-00000000"
end

@testset "print_abi_version, giveVersionInfo (pl-init.c: --abi-version, --arch, --version, --help)" begin
    gd, ld = _i12_dbs()
    r, out = _i12_out(() -> LK.print_abi_version(ld, "KEY"), ld)
    @test r === true && out == "KEY\n"
    for a in ("--abi-version", "--abi_version")                     # `-` and `_` are one word separator
        r, out = _i12_out(() -> LK.giveVersionInfo(ld, a, "K2"), ld)
        @test r === true && out == "K2\n"
    end
    r, out = _i12_out(() -> LK.giveVersionInfo(ld, "--arch", "K2"), ld)
    @test r === true && out == LK.PLARCH * "\n"
    @test !isempty(out)
    if Sys.which("swipl") !== nothing
        @test out == read(`swipl --arch`, String)                   # the oracle's architecture
    end
    r, out = _i12_out(() -> LK.giveVersionInfo(ld, "--version", "K2"), ld)
    @test r === true && out == "SWI-Prolog version 11.0.4 for " * LK.PLARCH * "\n"   # swipl --version
    r, out = _i12_err(() -> LK.giveVersionInfo(ld, "--help", "K2"), ld)
    @test r === true && out == LK.usage_text() && !isempty(out)
    # not a version option: false, nothing written
    for a in (
        "--help=1",
        "--arch=1",
        "--version=1",
        "--abi-version=1",
        "--archive",
        "-abi-version",
        "abi-version",
        "--",
        "--home=/x",
        "--versions",
        ""
    )
        r, out = _i12_out(() -> LK.giveVersionInfo(ld, a, "K2"), ld)
        @test r === false && out == ""
    end
    r, out = _i12_out(() -> LK.giveVersionInfo(ld, "--abi-version=", "K2"), ld)   # `=` with an empty value: is_longopt answers "", so accepted
    @test r === true && out == "K2\n"
end

@testset "check_home (pl-init.c: the ABI file of a home)" begin
    gd, ld = _i12_dbs()
    mktempdir() do dir
        @test LK.check_home(dir, _I12_KEY) == LK.BAD_HOME_NO_ABI          # a directory without ABI
        write(joinpath(dir, "ABI"), _I12_KEY * "\n")
        @test LK.check_home(dir, _I12_KEY) == 1                             # the key, trailing newline cut
        write(joinpath(dir, "ABI"), _I12_KEY * " \t\n\n")
        @test LK.check_home(dir, _I12_KEY) == 1                             # trailing white space cut
        write(joinpath(dir, "ABI"), "swipl-abi-2-68-ffffffff-ffffffff\n")
        @test LK.check_home(dir, _I12_KEY) == LK.BAD_HOME_ABI_MISMATCH      # another key
        write(joinpath(dir, "ABI"), "")
        @test LK.check_home(dir, _I12_KEY) == LK.BAD_HOME_BAD_ABI           # an empty file: no text
        write(joinpath(dir, "ABI"), _I12_KEY)                                   # no newline at all
        @test LK.check_home(dir, _I12_KEY) == 1
        @test LK.check_home(dir, _I12_KEY * "x") == LK.BAD_HOME_ABI_MISMATCH
        @test LK.check_home(joinpath(dir, "absent"), _I12_KEY) == LK.BAD_HOME_NO_DIR
        @test LK.check_home(joinpath(dir, "ABI"), _I12_KEY) == LK.BAD_HOME_NO_DIR   # a file is no directory
    end
    @test LK.check_home("/" * "d"^LK.PATH_MAX, _I12_KEY) == LK.BAD_HOME_NO_DIR   # the name is cut at PATH_MAX-1 bytes
    @test (
        LK.BAD_HOME_NO_ABI,
        LK.BAD_HOME_BAD_ABI,
        LK.BAD_HOME_ABI_MISMATCH,
        LK.BAD_HOME_NO_DIR
    ) == (-1, -2, -3, -4)
end

@testset "searchHome (pl-init.c: environment, swipl.home, relative home, compiled-in home)" begin
    gd, ld = _i12_dbs()
    envline = "  Tried source: environment \$SWI_HOME_DIR or \$SWIPL\n"
    withenv("SWI_HOME_DIR" => nothing, "SWIPL" => nothing) do
        mktempdir() do root
            exe, home = _i12_layout(root, _I12_KEY)
            want = LK.AbsoluteFile(ld, home)
            @test want == home && endswith(want, "/home")              # non-vacuity: a name the search can return
            # source 2: swipl.home next to bin/..; verbose writes the first source's line, then finds the home
            n0 = length(ld.messages)
            @test LK.searchHome(gd, ld, exe, true, _I12_KEY) == want
            @test _i12_msgs(ld, n0) == [envline]
            n0 = length(ld.messages)
            @test LK.searchHome(gd, ld, exe, false, _I12_KEY) == want  # not verbose: no text
            @test _i12_msgs(ld, n0) == String[]
            # a different key: no source takes the home; the text lists each source and why
            n0 = length(ld.messages)
            @test LK.searchHome(gd, ld, exe, true, _I12_KEY * "x") === nothing
            @test _i12_msgs(ld, n0) == [
                envline,
                "  Tried source: using \"swipl.home\" from \"$exe\"\n",
                "    Found $home: ABI mismatch\n",
                "  Tried source: .. relative relative to \"$exe\"\n",
                "    Found $(LK.AbsoluteFile(ld, root)): no ABI file\n"
            ]
        end
        mktempdir() do root2                                            # no swipl.home and no ABI at the relative home
            mkpath(joinpath(root2, "bin"))
            exe = _i12_exe(joinpath(root2, "bin", "swipl"), "x\n")
            n0 = length(ld.messages)
            @test LK.searchHome(gd, ld, exe, true, _I12_KEY) === nothing
            @test _i12_msgs(ld, n0) == [
                envline,
                "  Tried source: using \"swipl.home\" from \"$exe\"\n",
                "  Tried source: .. relative relative to \"$exe\"\n",
                "    Found $(LK.AbsoluteFile(ld, root2)): no ABI file\n"
            ]
            # no executable (NULL symbols): the plain form, without the quoted name
            n0 = length(ld.messages)
            @test LK.searchHome(gd, ld, nothing, true, _I12_KEY) === nothing
            @test _i12_msgs(ld, n0) == [
                envline,
                "  Tried source: using \"swipl.home\" from\n",
                "  Tried source: .. relative relative to\n"
            ]
            @test LK.searchHome(gd, ld, exe, false, _I12_KEY) === nothing
        end
        # the home compiled in
        mktempdir() do root3
            home = joinpath(root3, "chome")
            mkpath(home)
            write(joinpath(home, "ABI"), _I12_KEY * "\n")
            n0 = length(ld.messages)
            @test LK.searchHome(gd, ld, nothing, true, _I12_KEY; plhome=home) == home
            @test _i12_msgs(ld, n0) == [
                envline,
                "  Tried source: using \"swipl.home\" from\n",
                "  Tried source: .. relative relative to\n"
            ]
            n0 = length(ld.messages)
            @test LK.searchHome(gd, ld, nothing, true, _I12_KEY * "y"; plhome=home) ===
                nothing
            @test _i12_msgs(ld, n0) == [
                envline,
                "  Tried source: using \"swipl.home\" from\n",
                "  Tried source: .. relative relative to\n",
                "  Tried source: compiled in\n",
                "    Found $home: ABI mismatch\n"
            ]
            # a relative home is made absolute
            LK.initExpand!(gd)                                           # forget the cached working directory
            cd(root3) do
                @test LK.searchHome(gd, ld, nothing, false, _I12_KEY; plhome="chome") ==
                    joinpath(pwd(), "chome")
            end
        end
    end
    # source 0: the environment, $SWI_HOME_DIR first, then $SWIPL
    mktempdir() do root4
        good = joinpath(root4, "good")
        bad = joinpath(root4, "bad")
        mkpath(good)
        mkpath(bad)
        write(joinpath(good, "ABI"), _I12_KEY * "\n")
        write(joinpath(bad, "ABI"), "other\n")
        withenv("SWI_HOME_DIR" => good, "SWIPL" => nothing) do
            n0 = length(ld.messages)
            @test LK.searchHome(gd, ld, nothing, true, _I12_KEY) == good
            @test _i12_msgs(ld, n0) == String[]                       # found at once: nothing is written
        end
        withenv("SWI_HOME_DIR" => nothing, "SWIPL" => good) do
            @test LK.searchHome(gd, ld, nothing, false, _I12_KEY) == good
        end
        withenv("SWI_HOME_DIR" => bad, "SWIPL" => good) do
            @test LK.searchHome(gd, ld, nothing, false, _I12_KEY) === nothing   # $SWIPL is read only where $SWI_HOME_DIR is unset
            n0 = length(ld.messages)
            @test LK.searchHome(gd, ld, nothing, true, _I12_KEY) === nothing
            @test _i12_msgs(ld, n0) == [
                "  Tried source: environment \$SWI_HOME_DIR or \$SWIPL\n",
                "    Found $bad: ABI mismatch\n",
                "  Tried source: using \"swipl.home\" from\n",
                "  Tried source: .. relative relative to\n"
            ]
        end
    end
end

@testset "findHome (pl-init.c: --home, the search, exit(0) and exit(1))" begin
    withenv("SWI_HOME_DIR" => nothing, "SWIPL" => nothing) do
        mktempdir() do root
            exe, home = _i12_layout(root, _I12_KEY)
            bad = joinpath(root, "badhome")
            noabi = joinpath(root, "noabihome")
            mkpath(bad)
            mkpath(noabi)
            write(joinpath(bad, "ABI"), "other\n")
            # --home=DIR: the directory, made absolute; the variable SWI_HOME_DIR set; a warning where the ABI check fails
            gd, ld = _i12_dbs()
            n0 = length(ld.messages)
            @test LK.findHome(gd, ld, exe, ["swipl", "--home=" * home], _I12_KEY) == home
            @test ENV["SWI_HOME_DIR"] == home
            @test _i12_msgs(ld, n0) == String[]
            @test isempty(gd.halt_exited)
            delete!(ENV, "SWI_HOME_DIR")
            n0 = length(ld.messages)
            @test LK.findHome(gd, ld, exe, ["swipl", "--home=" * bad], _I12_KEY) == bad
            @test ENV["SWI_HOME_DIR"] == bad                            # set even for a bad home
            @test _i12_msgs(ld, n0) ==
                ["WARNING: Invalid SWI-Prolog home directory $bad: ABI mismatch\n"]
            n0 = length(ld.messages)
            @test LK.findHome(gd, ld, exe, ["swipl", "--home=" * noabi], _I12_KEY) == noabi
            @test _i12_msgs(ld, n0) ==
                ["WARNING: Invalid SWI-Prolog home directory $noabi: no ABI file\n"]
            n0 = length(ld.messages)
            @test LK.findHome(gd, ld, exe, ["swipl", "-b", "--home=" * bad], _I12_KEY) ==
                bad
            @test _i12_msgs(ld, n0) == String[]                         # a boot session (-b) is not warned
            # after `--` an option is no option: the search runs, and the variable stays unset
            delete!(ENV, "SWI_HOME_DIR")
            @test LK.findHome(gd, ld, exe, ["swipl", "--", "--home=" * bad], _I12_KEY) ==
                home
            @test !haskey(ENV, "SWI_HOME_DIR") && isempty(gd.halt_exited)
            # a relative --home is made absolute
            LK.initExpand!(gd)                                           # forget the cached working directory
            cd(root) do
                @test LK.findHome(gd, ld, exe, ["swipl", "--home=home"], _I12_KEY) ==
                    joinpath(pwd(), "home")
            end
            delete!(ENV, "SWI_HOME_DIR")
            # the home the database was booted from: its ABI file is not asked for (DIVERGES at `findHome`; swipl's home has one, so swipl
            # is silent for its own home too), and a child that gets it from process_create/3 (packages/clib) writes no warning
            gdb, ldb = _i12_dbs()
            own = gdb.defaults_home::String
            nb = length(ldb.messages)
            @test LK.findHome(gdb, ldb, exe, ["swipl", "--home=" * own], _I12_KEY) == own
            @test isempty(_i12_msgs(ldb, nb)) && ENV["SWI_HOME_DIR"] == own
            delete!(ENV, "SWI_HOME_DIR")
            # a name that does not fit: fatalError (the seam records the status of PL_abort_process)
            gd2, ld2 = _i12_dbs()
            r, out = _i12_err(
                () -> LK.findHome(
                    gd2, ld2, exe, ["swipl", "--home=" * "d"^LK.PATH_MAX], _I12_KEY
                ),
                ld2
            )
            @test r === nothing
            @test occursin("--home option too long", out)
            @test gd2.halt_exited == [134]

            # no --home: the search, silently
            gd, ld = _i12_dbs()
            r, out = _i12_out(() -> LK.findHome(gd, ld, exe, ["swipl"], _I12_KEY), ld)
            @test r == home && out == "" && isempty(gd.halt_exited)
            r, out = _i12_out(() -> LK.findHome(gd, ld, exe, ["swipl"], _I12_KEY * "z"), ld)
            @test r === nothing && out == "" && isempty(gd.halt_exited)
            # --home alone: print the home it found and exit(0); or the error and exit(1)
            r, out = _i12_out(
                () -> LK.findHome(gd, ld, exe, ["swipl", "--home"], _I12_KEY), ld
            )
            @test r == home && out == home * "\n" && gd.halt_exited == [0]
            n0 = length(ld.messages)
            r, out = _i12_out(
                () -> LK.findHome(gd, ld, exe, ["swipl", "--home="], _I12_KEY), ld
            )   # an empty value is the same
            @test r == home && out == home * "\n" && gd.halt_exited == [0, 0]
            empty!(gd.halt_exited)
            n0 = length(ld.messages)
            r, out = _i12_out(
                () -> LK.findHome(gd, ld, exe, ["swipl", "--home"], _I12_KEY * "z"), ld
            )
            @test r === nothing && out == "" && gd.halt_exited == [1]
            @test _i12_msgs(ld, n0) == ["ERROR: Could not find SWI-Prolog home directory\n"]
            # the compiled-in home reaches the search through the keyword
            empty!(gd.halt_exited)
            r, out = _i12_out(
                () -> LK.findHome(gd, ld, nothing, ["swipl"], _I12_KEY; plhome=home), ld
            )
            @test r == home && out == "" && isempty(gd.halt_exited)
            r, out = _i12_out(() -> LK.findHome(gd, ld, nothing, ["swipl"], _I12_KEY), ld)
            @test r === nothing && out == ""
        end
    end
end

"What `initPaths` records in the database: `(the executable, the home)`."
function _i12_paths(gd, ld, argv, abi; kw...)
    @test LK.initPaths(gd, ld, argv, abi; kw...) === nothing          # static void
    return (gd.paths_executable, gd.defaults_home)
end

@testset "initPaths (pl-init.c: the executable, the system init file, the home)" begin
    withenv("SWI_HOME_DIR" => nothing, "SWIPL" => nothing) do
        mktempdir() do root
            exe, home = _i12_layout(root, _I12_KEY)
            gd, ld = _i12_dbs()
            executable, h = _i12_paths(gd, ld, [exe, "-g", "true"], _I12_KEY)
            @test executable == exe                                     # findExecutable(a path) then DeRefLink of a plain file
            @test h == home && gd.defaults_home == home
            @test gd.options.systemInitFile == "swipl"                  # defaultSystemInitFile of ".../bin/swipl"
            # another program name: the leading `isAlpha` bytes and `-` of the base name (pl-init.c:747; isAlpha takes digits, pl-ctype.h:77)
            exe2 = _i12_exe(joinpath(root, "bin", "my-prog2"), "x\n")
            gd, ld = _i12_dbs()
            executable, h = _i12_paths(gd, ld, [exe2], _I12_KEY)
            @test executable == exe2 && h == home
            @test gd.options.systemInitFile == "my-prog2"
            # a bare program name is searched for in PATH
            gd, ld = _i12_dbs()
            withenv("PATH" => dirname(exe)) do
                executable, h = _i12_paths(gd, ld, ["swipl"], _I12_KEY)
                @test executable == exe && h == home
            end
            # a link to the executable: the link's destination is the executable
            link = joinpath(root, "bin", "i12link")
            symlink(exe, link)
            gd, ld = _i12_dbs()
            executable, h = _i12_paths(gd, ld, [link], _I12_KEY)
            @test executable == exe && h == home
            @test gd.options.systemInitFile == "i12link"                # the base name of the ARGUMENT, not the target; digits stay (isAlpha)
            # a key no home holds: no home (the keyword given as nothing)
            gd, ld = _i12_dbs()
            executable, h = _i12_paths(gd, ld, [exe], _I12_KEY * "q"; plhome=nothing)
            @test executable == exe && h === nothing && gd.defaults_home === nothing
            # no arguments: no executable, the file name "none", the home from the environment
            gd, ld = _i12_dbs()
            executable, h = _i12_paths(gd, ld, String[], _I12_KEY)
            @test executable === nothing && h === nothing && gd.defaults_home === nothing
            @test gd.options.systemInitFile == "none"
            withenv("SWI_HOME_DIR" => home) do
                gd, ld = _i12_dbs()
                executable, h = _i12_paths(gd, ld, String[], _I12_KEY)
                @test executable === nothing && h == home && gd.defaults_home == home
                @test gd.options.systemInitFile == "none"
            end
            gd, ld = _i12_dbs()                                         # the compiled-in home, through the keyword
            executable, h = _i12_paths(gd, ld, String[], _I12_KEY; plhome=home)
            @test executable === nothing && h == home
        end
    end
end
