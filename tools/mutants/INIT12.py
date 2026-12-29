# ORIGINAL: INIT12's mutant list — the environment, memory and executable-search functions of pl-os.c (src/os/pl-os.jl) and the home check/search,
# `initPaths`, the ABI key and `giveVersionInfo` of pl-init.c (src/pl-init.jl); no swipl-devel counterpart.
# tools/mutants/INIT12.py — the mutation battery of INIT12, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT7.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_init12_swipl.jl EXPECTED to kill the mutant (state: evidence/INIT13/handoff.md).
# Every `old` was checked (python3 -I text count) to occur EXACTLY once in its source file, ids unique, new != old, the TARGETS file present with @test.
# The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (audit D-0238, re-aimed at the S11 stack, evidence/INIT-S11D): the kept definitions of OsError, CpuCount, setOSPrologFlags, UsedMemory
# and FreeMemory are main's (LEFTROWS7: constants, test/core_lang/test_os_rows.jl); initExpand!/cleanupExpand! and the canonical-directory table are main's
# too (test/core_lang/test_os_dir_cache.jl, and test_init16_swipl.jl runs them); check_home(dir, abi), searchHome and giveVersionInfo are run by
# test_init12_swipl.jl and test_lb7_swipl.jl (main's tests of the home check and the 2-argument giveVersionInfo).
# Deleted at S11D: INIT12-C1..C4 (UsedMemory/FreeMemory of the lane's `UInt` form with a `getrlimit` soft limit; the kept ones are the constants
# `UsedMemory()::Int = 0`, `FreeMemory()::Int = -1`, pinned by LR7-O8, LR7-O9 in LEFTROWS7.py; no soft limit exists to alter).
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * `_SC_NPROCESSORS_ONLN` against its neighbouring constants: the processors online equal the configured ones.
#     (`RLIMIT_DATA` and `lim[1]` against `lim[2]` are killed since INIT15: the FreeMemory testset sets the soft limit to 1 TiB, C2-C4.)
#   * `UsedMemory`'s `buf[7] != 0` and FreeMemory's `- used`: `ru_idrss` is 0 on Linux, so the branch and the subtraction alter no value.
#   * check_home's cut of the name at `PATH_MAX-1` bytes (`>=`, `1:(PATH_MAX - 1)`): a name that long names no file, cut or not.
#   * searchHome's `rc > 0` against `rc >= 0`: check_home answers 1 or a negative `BAD_HOME_*`, never 0 (rc is 0 only where home is nothing, which the first test excludes).
#   * Which's `dir + program + 2 > PATH_MAX && continue`: an element of that length is not exercised.
INIT12T = "test/core_lang/test_init12_swipl.jl"
LB7T = "test/core_lang/test_lb7_swipl.jl"
ROWST = "test/core_lang/test_os_rows.jl"
DIRT = "test/core_lang/test_os_dir_cache.jl"
INIT16T = "test/core_lang/test_init16_swipl.jl"
TARGETS = [INIT12T, LB7T, ROWST, DIRT, INIT16T]
T = [INIT12T]
OS = "src/os/pl-os.jl"
IN = "src/pl-init.jl"


def m(id, old, new, targets=T, file=OS):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


def mi(id, old, new, targets=T):
    return m(id, old, new, targets=targets, file=IN)


MUTANTS = [
    # ---- OsError, clock_jitter ----
    m("INIT12-A1 OsError reads error 0 (KILL 'OsError': OsError(2) == No such file or directory)",
      "OsError(errno::Integer)::String = Base.Libc.strerror(errno)", "OsError(errno::Integer)::String = Base.Libc.strerror(0)", targets=[INIT12T, ROWST]),
    m("INIT12-A2 clock_jitter floors (KILL 'clock_jitter': -1.234567 -> -1.23456)",
      "i = trunc(t * 50000.0)", "i = floor(t * 50000.0)"),
    m("INIT12-A3 clock_jitter rounds (KILL 'clock_jitter': 0.000015 -> 0.0)",
      "i = trunc(t * 50000.0)", "i = round(t * 50000.0)"),
    m("INIT12-A4 clock_jitter cuts to 200 microseconds (KILL 'clock_jitter': 1.234567 -> 1.23456)",
      "t = i / 50000.0", "t = i / 5000.0"),
    m("INIT12-A5 clock_jitter acts where the flag is off (KILL 'clock_jitter': the unaltered value with the flag off)",
      "if truePrologFlag(ld, PLFLAG_MITIGATE_SPECTRE)", "if !truePrologFlag(ld, PLFLAG_MITIGATE_SPECTRE)"),
    # ---- CpuCount, setOSPrologFlags ----
    m("INIT12-B1 setOSPrologFlags defines the count plus one (KILL 'CpuCount, setOSPrologFlags': f.i == n)",
      'setPrologFlag(gd, "cpu_count", FT_INTEGER, cpu_count)', 'setPrologFlag(gd, "cpu_count", FT_INTEGER, cpu_count + 1)'),
    m("INIT12-B2 setOSPrologFlags defines nothing (KILL 'CpuCount, setOSPrologFlags': f.i == n after the call)",
      "cpu_count > 0 &&", "cpu_count < 0 &&"),
    # ---- UsedMemory, FreeMemory: no rows (see the header: INIT12-C1..C4 deleted at S11D) ----
    # ---- Getenv ----
    m("INIT12-D1 Getenv accepts a value of len bytes (KILL 'Getenv': Getenv(I12_VAR, 3) === nothing)",
      "return ncodeunits(v) < len ? v : nothing", "return ncodeunits(v) <= len ? v : nothing"),
    m("INIT12-D2 Getenv reads an unset variable (KILL 'Getenv': the unset row raises)",
      "    v === nothing && return nothing\n    return ncodeunits(v) < len", "    return ncodeunits(v) < len"),
    # ---- okToExec ----
    m("INIT12-E1 okToExec takes a directory (KILL 'okToExec': dir === nothing)",
      "!(st isa Int) && isfile(st) && AccessFile(s, ACCESS_EXECUTE)", "!(st isa Int) && AccessFile(s, ACCESS_EXECUTE)"),
    m("INIT12-E2 okToExec ignores the execute permission (KILL 'okToExec': the 0o644 file)",
      "!(st isa Int) && isfile(st) && AccessFile(s, ACCESS_EXECUTE)", "!(st isa Int) && isfile(st)"),
    m("INIT12-E3 okToExec tests the read permission (KILL 'okToExec': the 0o644 file)",
      "AccessFile(s, ACCESS_EXECUTE)", "AccessFile(s, ACCESS_READ)"),
    # ---- Which ----
    m("INIT12-F1 Which searches PATH for a name with a slash (KILL 'Which': i12sub/i12tool)",
      "|| occursin('/', program)", "|| false"),
    m("INIT12-F2 Which searches PATH for a name that starts with a dot (KILL 'Which': .i12hidden)",
      "|| startswith(program, '.') ||", "|| false ||"),
    m("INIT12-F3 Which has no default path (KILL 'Which': PATH unset finds sh)",
      "(path = DEFAULT_PATH)", '(path = "")'),
    m("INIT12-F4 Which reads an empty PATH element as no directory (KILL 'Which': the empty element finds i12tool in the working directory)",
      "if pb[i] == UInt8(PATHSEP)", "if false"),
    m("INIT12-F5 Which joins directory and program without a slash (KILL 'Which': the PATH rows)",
      'okToExec(OsPath(string(dir, "/", program)))', "okToExec(OsPath(string(dir, program)))"),
    m("INIT12-F6 Which answers the working-directory name with the program name of another element (KILL 'Which': the PATH order rows)",
      "i = j <= n ? j + 1 : j", "i = j"),
    # ---- findExecutable ----
    m("INIT12-G1 findExecutable looks for ## instead of #! (KILL 'findExecutable': i12sh1)",
      "data[1] == UInt8('#') && length(data) > 1 && data[2] == UInt8('!')", "data[1] == UInt8('#') && length(data) > 1 && data[2] == UInt8('#')"),
    m("INIT12-G2 findExecutable accepts a first byte of !! (KILL 'findExecutable': i12sh1)",
      "data[1] == UInt8('#') && length(data) > 1", "data[1] == UInt8('!') && length(data) > 1"),
    m("INIT12-G3 findExecutable skips no blanks after #! (KILL 'findExecutable': i12sh2 is /usr/bin/env)",
      "data[k] < 0x80 && isBlank(Int(data[k]))", "data[k] < 0x80 && !isBlank(Int(data[k]))"),
    m("INIT12-G4 findExecutable answers nothing where the search finds nothing (KILL 'findExecutable': ./i12nothing)",
      "return file === nothing ? buf : file", "return file"),
    m("INIT12-G5 findExecutable raises where the file cannot be opened (KILL 'findExecutable': i12unreadable)",
      "e isa Union{Base.IOError, SystemError} || rethrow()", "false || rethrow()"),
    m("INIT12-G6 findExecutable runs no search (KILL 'findExecutable': the PATH rows)",
      "    file = Which(buf)\n", "    file = okToExec(buf)\n"),
    # ---- initExpand, initOs ----
    m("INIT12-H1 initExpand caches a directory (KILL 'initExpand, initOs': paths_CWDdir == \"\")",
      "    gd.paths_CWDdir = \"\"\n"
         "    cpaths = getenv3(\"CANONICAL_PATHS\")", "    gd.paths_CWDdir = \"/\"\n"
         "    cpaths = getenv3(\"CANONICAL_PATHS\")", targets=[INIT12T, DIRT, INIT16T]),
    m("INIT12-H2 initOs does not set the case mask (KILL 'initExpand, initOs': PLFLAG_FILE_CASE)",
      "    Sys.iswindows() || setPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n", "    nothing\n"),
    m("INIT12-H3 initOs does not set the case-preserving mask (KILL 'initExpand, initOs': PLFLAG_FILE_CASE_PRESERVING)",
      "    setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n", "    nothing\n"),
    m("INIT12-H4 initOs does not call initExpand (KILL 'initExpand, initOs': paths_CWDdir after initOs)",
      "    initExpand!(gd)\n    initEnviron()\n", "    initEnviron()\n"),
    # ---- abi_version, print_abi_version, giveVersionInfo (pl-init.jl) ----
    m("INIT12-I1 the foreign interface version is 3 (KILL 'abi_version': swipl-abi-2-...)",
       "const PL_FLI_VERSION = 2", "const PL_FLI_VERSION = 3", file="src/SWI-Prolog.jl"),
    m("INIT12-I2 the oldest loadable qlf version is 72 (KILL 'abi_version': swipl-abi-2-68-...)",
       "const PL_QLF_LOADVERSION = 68", "const PL_QLF_LOADVERSION = 72", file="src/SWI-Prolog.jl"),
    mi("INIT12-I3 the foreign signature is cut to a byte (KILL 'abi_version': af434211)",
       "string(UInt32(foreign_signature % UInt32); base=16, pad=8)", "string(UInt32(foreign_signature % UInt8); base=16, pad=8)"),
    mi("INIT12-I4 the vm signature is padded to six digits (KILL 'abi_version': 00000002)",
       "string(UInt32(vm_signature % UInt32); base=16, pad=8)", "string(UInt32(vm_signature % UInt32); base=16, pad=6)"),
    mi("INIT12-I5 the key puts the vm signature first (KILL 'abi_version': af434211-e5ee110c)",
       "string(UInt32(foreign_signature % UInt32); base=16, pad=8), \"-\",\n        string(UInt32(vm_signature % UInt32); base=16, pad=8)",
       "string(UInt32(vm_signature % UInt32); base=16, pad=8), \"-\",\n        string(UInt32(foreign_signature % UInt32); base=16, pad=8)"),
    mi("INIT12-I6 print_abi_version writes no newline (KILL 'print_abi_version, giveVersionInfo': KEY\\n)",
       'PutString(string(abi, "\\n"), s)', "PutString(string(abi), s)"),
    mi("INIT12-I7 giveVersionInfo reads the option from the second character (KILL 'print_abi_version, giveVersionInfo': --arch)",
       "rest = SubString(a, 3)", "rest = SubString(a, 2)"),
    mi("INIT12-I8 giveVersionInfo answers false for --abi-version (KILL 'print_abi_version, giveVersionInfo': r === true)",
       "isempty(v) && return print_abi_version(ld, abi)", "isempty(v) && return false"),
    mi("INIT12-I9 giveVersionInfo answers the version for --arch (KILL 'print_abi_version, giveVersionInfo': out == PLARCH)",
       "    v = is_longopt(rest, \"arch\")\n"
         "    v !== nothing && isempty(v) && return arch(ld)", "    v = is_longopt(rest, \"arch\")\n"
         "    v !== nothing && isempty(v) && return version(ld)"),
    mi("INIT12-I10 giveVersionInfo takes --help=1 (KILL 'print_abi_version, giveVersionInfo': r === false)",
       "    v = is_longopt(rest, \"help\")\n"
         "    v !== nothing && isempty(v) && return usage(ld)", "    v = is_longopt(rest, \"help\")\n"
         "    v !== nothing && return usage(ld)"),
    mi("INIT12-I11 giveVersionInfo takes --version=1 (KILL 'print_abi_version, giveVersionInfo': r === false)",
       "    v = is_longopt(rest, \"version\")\n"
         "    v !== nothing && isempty(v) && return version(ld)", "    v = is_longopt(rest, \"version\")\n"
         "    v !== nothing && return version(ld)"),
    mi("INIT12-I12 giveVersionInfo takes --arch=1 (KILL 'print_abi_version, giveVersionInfo': r === false)",
       "    v = is_longopt(rest, \"arch\")\n"
         "    v !== nothing && isempty(v) && return arch(ld)", "    v = is_longopt(rest, \"arch\")\n"
         "    v !== nothing && return arch(ld)"),
    mi("INIT12-I13 giveVersionInfo spells the option abi-versions (KILL 'print_abi_version, giveVersionInfo': --abi-version)",
       'is_longopt(rest, "abi_version")', 'is_longopt(rest, "abi_versions")'),
    # ---- check_home ----
    mi("INIT12-J1 check_home reads the file abi (KILL 'check_home': every ABI row)",
       'abi_file_name = string(dir, "/ABI")', 'abi_file_name = string(dir, "/abi")'),
    mi("INIT12-J2 check_home keeps the trailing white space (KILL 'check_home': the key plus a newline answers 1)",
       "match_abi_version(abi, remove_trailing_whitespace(String(raw)))", "match_abi_version(abi, String(raw))", targets=[INIT12T, LB7T]),
    mi("INIT12-J3 check_home answers no-ABI for an empty file (KILL 'check_home': the empty file is BAD_HOME_BAD_ABI)",
       "isempty(raw) && return BAD_HOME_BAD_ABI", "isempty(raw) && return BAD_HOME_NO_ABI", targets=[INIT12T, LB7T]),
    mi("INIT12-J4 check_home swaps no-ABI and no-directory (KILL 'check_home': the absent directory)",
       "return ExistsDirectory(String(dir)) ? BAD_HOME_NO_ABI : BAD_HOME_NO_DIR", "return ExistsDirectory(String(dir)) ? BAD_HOME_NO_DIR : BAD_HOME_NO_ABI", targets=[INIT12T, LB7T]),
    # ---- searchHome ----
    mi("INIT12-K1 searchHome ignores the environment (KILL 'searchHome': the SWI_HOME_DIR rows)",
       "home = findHomeFromEnvironment()", "home = nothing"),
    mi("INIT12-K2 searchHome ignores swipl.home (KILL 'searchHome': the layout row)",
       "home = findHomeFromExecutable(ld, symbols)", "home = nothing"),
    mi("INIT12-K3 searchHome ignores the relative home (KILL 'searchHome': Found <root>: no ABI file)",
       "home = findRelHome(ld, symbols, PLRELHOME)", "home = nothing", targets=[INIT12T, LB7T]),
    mi("INIT12-K4 searchHome ignores the compiled-in home (KILL 'searchHome': plhome=home)",
       "home = PrologPath(plhome)", "home = nothing"),
    mi("INIT12-K5 searchHome prints the plain form for swipl.home (KILL 'searchHome': using swipl.home from \"<exe>\")",
       'source = string("using \\"", PLHOMEFILE, "\\" from")\n            has_ctx = symbols !== nothing',
       'source = string("using \\"", PLHOMEFILE, "\\" from")\n            has_ctx = false'),
    mi("INIT12-K6 searchHome prints the quoted form without an executable (KILL 'searchHome': the NULL symbols rows)",
       'source = string("using \\"", PLHOMEFILE, "\\" from")\n            has_ctx = symbols !== nothing',
       'source = string("using \\"", PLHOMEFILE, "\\" from")\n            has_ctx = true'),
    mi("INIT12-K7 searchHome prints the plain form for the relative home (KILL 'searchHome': .. relative relative to \"<exe>\")",
       'source = string(PLRELHOME, " relative relative to")\n            has_ctx = symbols !== nothing',
       'source = string(PLRELHOME, " relative relative to")\n            has_ctx = false'),
    mi("INIT12-K8 searchHome takes a home whose check failed (KILL 'searchHome': the mismatch rows)",
       "(rc = booted ? 1 : check_home(home, abi)) > 0", "(rc = booted ? 1 : check_home(home, abi)) < 0", targets=[INIT12T, LB7T]),
    mi("INIT12-K9 searchHome leaves a relative home relative (KILL 'searchHome': plhome=chome)",
       "if !IsAbsolutePath(home)\n                absh", "if false\n                absh"),
    mi("INIT12-K10 searchHome prints when it is not verbose (KILL 'searchHome': the non-verbose rows)",
       "        elseif verbose\n", "        elseif true\n"),
    mi("INIT12-K11 searchHome does not print the found directory (KILL 'searchHome': Found <dir>: ABI mismatch)",
       'home === nothing || warn_bad_home(ld, "    Found ", home, rc)', "nothing"),
    mi("INIT12-K12 searchHome tries the skipped source (KILL 'searchHome': the verbose rows)",
       "source === nothing && continue", "false && continue"),
    # ---- findHome ----
    mi("INIT12-L1 findHome takes --home with an empty value (KILL 'findHome': --home alone prints the home it found)",
       "val !== nothing && !isempty(val)", "val !== nothing"),
    mi("INIT12-L2 findHome warns where the check passed (KILL 'findHome': no warning for the valid home)",
       "rc < 0 && !is_boot_session(argv) &&", "rc > 0 && !is_boot_session(argv) &&"),
    mi("INIT12-L3 findHome warns in a boot session (KILL 'findHome': -b)",
       "rc < 0 && !is_boot_session(argv) &&", "rc < 0 && true &&"),
    mi("INIT12-L4 findHome does not set SWI_HOME_DIR (KILL 'findHome': ENV[SWI_HOME_DIR])",
       'Setenv(ld, "SWI_HOME_DIR", home)', "nothing"),
    mi("INIT12-L5 findHome searches verbosely (KILL 'findHome': the exit(1) row holds only the ERROR text)",
       "home = searchHome(gd, ld, symbols, false, abi; plhome=plhome)", "home = searchHome(gd, ld, symbols, true, abi; plhome=plhome)"),
    mi("INIT12-L6 findHome prints the home without a newline (KILL 'findHome': home\\n)",
       'PutString(string(home, "\\n"), s)                # Sprintf("%s\\n", home)', 'PutString(string(home), s)                # Sprintf("%s\\n", home)'),
    mi("INIT12-L7 findHome exits 1 where it found the home (KILL 'findHome': halt_exited == [0])",
       "Sflush(s)\n            _halt_exit!(gd, 0)", "Sflush(s)\n            _halt_exit!(gd, 1)"),
    mi("INIT12-L8 findHome exits 0 where it found none (KILL 'findHome': halt_exited == [1])",
       'directory\\n")\n            _halt_exit!(gd, 1)', 'directory\\n")\n            _halt_exit!(gd, 0)'),
    mi("INIT12-L9 findHome does not print the error (KILL 'findHome': ERROR: Could not find SWI-Prolog home directory)",
       '_qlf_Sdprintf!(ld, "ERROR: Could not find SWI-Prolog home directory\\n")', "nothing"),
    mi("INIT12-L10 findHome reports no fatal error for a long name (KILL 'findHome': halt_exited == [134])",
       'fatalError(gd, ld, "--home option too long")', "nothing"),
    mi("INIT12-L11 findHome leaves the --home name relative (KILL 'findHome': --home=home is absolute)",
       "home = tmp === nothing ? nothing : AbsoluteFile(ld, tmp)", "home = tmp"),
    mi("INIT12-L12 findHome ignores the option after the search (KILL 'findHome': --home alone)",
       "    if homeopt !== nothing\n        if home !== nothing\n            s = Soutput(ld)", "    if false\n        if home !== nothing\n            s = Soutput(ld)"),
    # ---- initPaths ----
    mi("INIT12-M1 initPaths names the system init file none (KILL 'initPaths': systemInitFile == swipl)",
       "gd.options.systemInitFile = defaultSystemInitFile(a0)", 'gd.options.systemInitFile = "none"'),
    mi("INIT12-M2 initPaths names the file swipl without arguments (KILL 'initPaths': systemInitFile == none)",
       'gd.options.systemInitFile = "none"', 'gd.options.systemInitFile = "swipl"'),
    mi("INIT12-M3 initPaths does not follow a link (KILL 'initPaths': executable == exe for the link)",
       "deref = symbols === nothing ? nothing : DeRefLink(ld, symbols)", "deref = nothing"),
    mi("INIT12-M4 initPaths does not search for the program (KILL 'initPaths': the PATH row)",
       "symbols = findExecutable(a0)", "symbols = a0"),
    mi("INIT12-M5 initPaths answers the program name as the executable (KILL 'initPaths': the PATH row)",
       "        gd.paths_executable = symbols\n", "        gd.paths_executable = a0\n"),
    mi("INIT12-M6 initPaths finds the home without the executable (KILL 'initPaths': the layout home)",
       "gd.defaults_home = findHome(gd, ld, symbols, argv, abi; plhome=plhome)", "gd.defaults_home = findHome(gd, ld, nothing, argv, abi; plhome=plhome)"),
    mi("INIT12-M7 initPaths does not record the executable (KILL 'initPaths': executable == exe)",
       "        gd.paths_executable = symbols\n", ""),
    mi("INIT12-M8 initPaths does not record the home (KILL 'initPaths': gd.defaults_home == home)",
       "gd.defaults_home = findHome(gd, ld, nothing, argv, abi; plhome=plhome)\n        gd.options.systemInitFile",
       "findHome(gd, ld, nothing, argv, abi; plhome=plhome)\n        gd.options.systemInitFile"),
]
