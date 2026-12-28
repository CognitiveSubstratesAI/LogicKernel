# ORIGINAL: S13RULE1I's mutant list: no swipl-devel counterpart.
# Mutation battery of the differences that were not forced (test/core_lang/test_s13rule1i_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1i_wb.jl"
LB7 = "test/core_lang/test_lb7_swipl.jl"
I12 = "test/core_lang/test_init12_swipl.jl"
IN = "src/pl-init.jl"
SE = "src/pl-setup.jl"
TH = "src/pl-thread.jl"
P7 = "test/core_lang/test_s13plat7_wb.jl"
TR = "test/core_lang/test_trace1d.jl"
W2 = "test/core_lang/test_wam2b_swipl.jl"
RO = "test/core_lang/test_arith_round_swipl.jl"
T3 = "test/core_lang/test_thr_t3_class_a_swipl.jl"
SIG = [TW, "test/core_lang/test_dispatch_signal_swipl.jl", "test/core_lang/test_s13fatal3.jl"]
TARGETS = [TW, LB7, I12, P7, T3, TR, W2, RO] + SIG[1:]
MUTANTS = [
    dict(id="S13RULE1I-P1 PL_initialise! finds no paths (KILL `gd.paths_executable == running`)", file=IN, targets=[TW, LB7],
         old="    initPaths(gd, ld, cmd.os_argv, abi_version(); plhome=_plhome(), program=program)", new="    #"),
    dict(id="S13RULE1J-E1 the program is what argv[1] finds in PATH (KILL `gd.paths_executable == running`: the fake swipl)", file=IN, targets=[TW],
         old="plhome=_plhome(), program=program)", new="plhome=_plhome())"),
    dict(id="S13RULE1J-E2 a host's flag executable is not kept (KILL `gd.paths_executable == exe` after setPrologFlag)", file=IN, targets=[TW],
         old="    program = _flag_program(gd, ld) ", new="    program = _running_program() "),
    dict(id="S13RULE1J-E3 the flag names a program by its name alone (KILL the row without a command line)", file="src/os/pl-prologflag.jl", targets=[TW],
         old="FT_ATOM | FF_READONLY, _running_program())", new="FT_ATOM | FF_READONLY, \"swipl\")"),
    dict(id="S13RULE1I-P2 PL_initialise! goes on after `--home` (KILL `!ok && gd.halt_exited == [0]`)", file=IN, targets=[TW],
         old="    length(gd.halt_exited) == nhalt || return false                 # `--home` alone", new="    # `--home` alone"),
    dict(id="S13RULE1I-P3 the flag home keeps the old home (KILL `current_prolog_flag(home, '$other')`)", file=IN, targets=[TW],
         old="    home === nothing || setPrologFlag(gd, \"home\", ", new="    true || setPrologFlag(gd, \"home\", "),
    dict(id="S13RULE1I-P4 the flag executable keeps Julia's program (KILL `current_prolog_flag(executable, '$exe')`)", file=IN, targets=[TW],
         old="    executable === nothing ||\n", new="    true ||\n"),
    dict(id="S13RULE1I-P5 the booted home needs an ABI file (KILL `gd.defaults_home == booted`, `search() == home`)", file=IN, targets=[TW, LB7],
         old="(rc = booted ? 1 : check_home(home, abi)) > 0", new="(rc = check_home(home, abi)) > 0"),
    dict(id="S13RULE1I-P5B --home= with the booted home needs an ABI file (KILL `_i1_msgs(ld, n0) == \"\"`)", file=IN, targets=[TW, I12],
         old="rc = home == gd.defaults_home ? 1 : check_home(home, abi)", new="rc = check_home(home, abi)"),
    dict(id="S13RULE1I-P6 no compiled-in home needs an ABI file (KILL `search() === nothing`)", file=IN, targets=[TW, I12],
         old="home !== nothing && home == gd.defaults_home ", new="home !== nothing "),
    dict(id="S13RULE1I-P7 fatalNoResources does not say what was tried (KILL the `Tried source` lines)", file=IN, targets=[TW, LB7],
         old="        searchHome(gd, ld, gd.paths_executable, true, abi_version(); plhome=_plhome())\n", new=""),
    dict(id="S13RULE1I-P8 cleanupPaths! keeps the executable (KILL `gd.paths_executable === nothing`)", file=IN, targets=[LB7],
         old="    gd.paths_executable = setStringP(gd.paths_executable, nothing)\n", new=""),
    dict(id="S13RULE1I-S1 a fatal signal's error ends the process (KILL `isempty(gd.halt_exited)`)", file=SE, targets=SIG,
         old="            ld.query != 0 && return nothing         # PL_rethrow()\n", new=""),
    dict(id="S13RULE1I-S2 a fatal signal's error is kept where no query runs (KILL `gd.halt_exited == [128 + 8]`)", file=SE, targets=SIG,
         old="            ld.query != 0 && return nothing         # PL_rethrow()\n", new="            return nothing\n"),
    dict(id="S13RULE1I-T1 a thread blocks SIGINT on the OS thread it starts on (KILL `_c_sigismember(now, 2) == 0`)", file=TH, targets=[TW],
         old="    @assert info.goal !== nothing                       # assert(info->goal)\n",
         new="    @assert info.goal !== nothing                       # assert(info->goal)\n    blockSignal(2)\n"),
    dict(id="S13RULE1I-K1 a backslash separates nothing on Windows (KILL `abs(\"\\\\a\", true)`)", file="packages/sgml/catalog.jl", targets=[P7],
         old="    c == UInt32('/') || (win && c == UInt32('\\\\'))\n", new="    c == UInt32('/')\n"),
    dict(id="S13RULE1I-K2 a slash joins the names on Windows (KILL `path(\"c:/d/cat\", \"x.dtd\", true)`)", file="packages/sgml/catalog.jl", targets=[P7],
         old="UInt32(win ? '\\\\' : '/')", new="UInt32('/')"),
    dict(id="S13RULE1I-K3 macOS asks for Linux's page size (KILL `== (30, 29)`)", file="packages/clib/unix.jl", targets=[P7],
         old='    (29, "pagesize"),', new='    (30, "pagesize"),'),
    dict(id="S13RULE1J-A1 attach does not say why threads are off (KILL `refused() == (-1, EPERM)`)", file=TH, targets=[T3],
         old="        Libc.errno(EPERM)\n        return -1\n    end\n    _set_main_engine!", new="        return -1\n    end\n    _set_main_engine!"),
    dict(id="S13RULE1J-A2 attach does not say that the alias is taken (KILL the alias row's EPERM)", file=TH, targets=[T3],
         old="            Libc.errno(EPERM)\n            return -1\n", new="            return -1\n"),
    dict(id="S13RULE1J-A3 an attached thread has no module (KILL `info.module_ == MODULE_user(gd).index`)", file=TH, targets=[T3],
         old="    info.module_ = MODULE_user(gd).index ", new="    info.module_ = 0 "),
    dict(id="S13RULE1J-M1 the handle collector blocks SIGINT on its OS thread (KILL `!_i1_blocked_after(thread_gc_loop)`)", file=TH, targets=[TW],
         old="    while true\n        local h::Union{Nothing, thread_handle{T}}\n", new="    blockSignal(2)\n    while true\n        local h::Union{Nothing, thread_handle{T}}\n"),
    dict(id="S13RULE1J-M2 the collector thread blocks SIGINT on its OS thread (KILL `!_i1_blocked_after(GCmain)`)", file=TH, targets=[TW],
         old="    attrs.alias = \"gc\"\n", new="    attrs.alias = \"gc\"\n    blockSignal(2)\n"),
    dict(id="S13RULE1J-M3 the key a unblocks the signal (KILL `_c_sigismember(now, 2) == 1`)", file="src/pl-trace.jl", targets=[TR],
         old="            PutString(\"abort\\n\", out)                       # the echo of the key a\n",
         new="            PutString(\"abort\\n\", out)\n            unblockSignal(sig)\n"),
    dict(id="S13RULE1J-S1 PL_sigaction does not say that no signal is free (KILL `(-2, EBUSY)`)", file=SE, targets=[W2],
         old="            Libc.errno(EBUSY)\n", new=""),
    dict(id="S13RULE1J-S2 PL_sigaction does not say that the action is no action (KILL `(-1, EINVAL)` of signal 45)", file=SE, targets=[W2],
         old="                Libc.errno(EINVAL)\n", new=""),
    dict(id="S13RULE1J-R1 the reader rounds to nearest whatever the flag (KILL t448, t449, t451)", file="src/pl-read.jl", targets=[RO],
         old="    entry = _float_rounding_begin(ld)\n    d, es, erange = try\n", new="    entry = -1\n    d, es, erange = try\n"),
    dict(id="S13RULE1J-R2 format/2 rounds to nearest whatever the flag (KILL t450, t453)", file="src/os/pl-fmt.jl", targets=[RO],
         old="                entry = _float_rounding_begin(ld) ", new="                entry = -1 "),
    dict(id="S13RULE1J-R3 the text of a float is rounded to nearest (KILL t450, t453)", file="src/os/pl-fmt.jl", targets=[RO],
         old="fegetround() == FE_TONEAREST || return _fmt_c_snprintf_float", new="true || return _fmt_c_snprintf_float"),
    dict(id="S13RULE1J-R4 the mode is not put back (KILL the rows after t448)", file="src/pl-arith.jl", targets=[RO],
         old="    entry < 0 || fesetround(entry)\n", new=""),
    dict(id="S13RULE1J-U1 macOS asks for another name's number (KILL the Dict of Apple's numbers)", file="packages/clib/unix.jl", targets=[P7],
         old='    (57, "nprocessors_conf"),', new='    (59, "nprocessors_conf"),'),
    dict(id="S13RULE1J-U2 macOS says stopped for a continued child (KILL `!_wifstopped(continued, true)`)", file="packages/clib/unix.jl", targets=[P7],
         old=" && (status >> 8) != 0x13 :", new=" :"),
]
