# ORIGINAL: INIT1's mutant list — the 20 class-A functions of pl-init.c coded by INIT2 (evidence/INIT1/state.md); no swipl-devel counterpart.
# tools/mutants/INIT1.py — the mutation battery of INIT1/INIT2, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as LB7.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_lb7_swipl.jl (INIT2 blocks at its end) EXPECTED to kill the mutant.
# Every `old` was checked (python3 -I text count) to occur EXACTLY once in src/pl-init.jl at wip/init1, ids unique, new != old, every TARGETS file present with @test.
# The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (audit D-0238): the code is read by test_lb7_swipl.jl; the registration of `$run_state/1` (`PL_predicates_from_init`, in `_FOREIGN_VA`) is walked
# by test/foreign/test_builtins_swipl.jl (a mutant of the table must not break its index walk). test/db/test_boot_image_swipl.jl (the pinned count of swipl's
# foreign rows the kernel lacks, 147 since INIT2) also reads the table; it is heavy and the table mutants are killed by test_lb7_swipl.jl first, so it is not listed.
# EQUIVALENT (not listed, with the code reason):
#   * setStringP!: dropping the early return `s !== nothing && val !== nothing && s == val && return nothing` stores an equal String over an equal String:
#     the field holds an equal value either way, nothing observable differs (pl-init.c:919-927 only avoids a malloc/free pair).
#   * abort_sig(gd, 14) in set_cleanup_timeout: the signal number is unused (`(void)sig`), so 14 -> 13 is not observable. `sleep(sec)` 1 -> 0 is not observable
#     either: the test waits for the task, and only the delay alters.
#   * Sflush(s) in version/arch: the test closes the memory stream, which flushes; no observable difference.
#   * findRelHome's too-long check: `AbsoluteFile` answers `nothing` for the same name (PrologPath), and that branch raises the same error: the two sites
#     are one observable behaviour.
# NOT LISTED (no row reaches it): the branch of initDefaults! where the flag `tty_control` is absent (`setPrologFlagMask!(ld, PLFLAG_TTY_CONTROL)`, the dead
# `sd.notty` test): the booted database always has the flag; the `error(...)  # fatalError` sites of the home search (names too long); Sclose(fd) in
# findHomeFromExecutable (a leaked memory-free file descriptor is not observable in one run).
LB7T = "test/core_lang/test_lb7_swipl.jl"
BT = "test/foreign/test_builtins_swipl.jl"
PFT = "test/core_lang/test_pflag1_swipl.jl"
I12T = "test/core_lang/test_init12_swipl.jl"
IWT = "test/core_lang/test_init_wb.jl"
TARGETS = [LB7T, BT, PFT, I12T, IWT]
T = [LB7T]
I = "src/pl-init.jl"
PF = "src/os/pl-prologflag.jl"                      # PLARCH is main's const here (the lane's copy in pl-init.jl is deleted, S11D)


def m(id, old, new, targets=T, file=I, **more):
    return dict(id=id, file=file, targets=targets, old=old, new=new, **more)


MUTANTS = [
    # ---- opt_append!, setStringP!, cleanupOptListP! ----
    m("INIT1-A1 opt_append! pushes at the front (KILL 'opt_append!, setStringP!, cleanupOptListP!': l == [a, b])",
      "    push!(l, String(s))\n    return true\n", "    pushfirst!(l, String(s))\n    return true\n"),
    m("INIT1-A2 opt_append! answers false (KILL 'opt_append!, setStringP!, cleanupOptListP!')",
      "    push!(l, String(s))\n    return true\n", "    push!(l, String(s))\n    return false\n"),
    m("INIT1-A5 cleanupOptListP! empties nothing (KILL 'opt_append!, setStringP!, cleanupOptListP!': isempty(l); 'cleanupPaths!')",
      "    empty!(l)\n    return nothing\n", "    nothing\n    return nothing\n"),
    # ---- cleanupPaths!: every line of the C function, and two the C does not clear ----
    m("INIT1-B1 cleanupPaths! keeps the home (KILL 'cleanupPaths!': defaults_home === nothing)",
      "    gd.defaults_home = setStringP(gd.defaults_home, nothing)\n", ""),
    m("INIT1-B2 cleanupPaths! keeps systemInitFile (KILL 'cleanupPaths!')",
      "    o.systemInitFile = setStringP(o.systemInitFile, nothing)\n", ""),
    m("INIT1-B3 cleanupPaths! keeps compileOut (KILL 'cleanupPaths!')",
      "    o.compileOut = setStringP(o.compileOut, nothing)\n", ""),
    m("INIT1-B4 cleanupPaths! keeps topLevel (KILL 'cleanupPaths!')",
      "    o.topLevel = setStringP(o.topLevel, nothing)\n", ""),
    m("INIT1-B5 cleanupPaths! keeps initFile (KILL 'cleanupPaths!': initFile === nothing needs a string before: the default is none, the row checks the value)",
      "    o.initFile = setStringP(o.initFile, nothing)\n", "    o.initFile = \"keep\"\n"),
    m("INIT1-B6 cleanupPaths! keeps saveclass (KILL 'cleanupPaths!')",
      "    o.saveclass = setStringP(o.saveclass, nothing)\n", ""),
    m("INIT1-B7 cleanupPaths! keeps on_error (KILL 'cleanupPaths!')",
      "    o.on_error = setStringP(o.on_error, nothing)\n", ""),
    m("INIT1-B8 cleanupPaths! keeps on_warning (KILL 'cleanupPaths!')",
      "    o.on_warning = setStringP(o.on_warning, nothing)\n", ""),
    m("INIT1-B9 cleanupPaths! keeps scriptFiles (KILL 'cleanupPaths!')",
      "    cleanupOptListP(o.scriptFiles)   # GD->options.scriptFiles\n", ""),
    m("INIT1-B10 cleanupPaths! keeps goals (KILL 'cleanupPaths!')",
      "    cleanupOptListP(o.goals)   # GD->options.goals\n", ""),
    m("INIT1-B11 cleanupPaths! keeps search_paths (KILL 'cleanupPaths!')",
      "    cleanupOptListP(o.search_paths)   # GD->options.search_paths\n", ""),
    m("INIT1-B12 cleanupPaths! also clears the defines, which the C does not (KILL 'cleanupPaths!': o.defines == [d=1])",
      "    cleanupOptListP(o.search_paths)   # GD->options.search_paths\n", "    cleanupOptListP(o.search_paths)   # GD->options.search_paths\n    cleanupOptListP(o.defines)   # GD->options.defines\n"),
    m("INIT1-B13 cleanupPaths! also clears config, which the C does not (KILL 'cleanupPaths!': o.config == keep)",
      "    o.on_warning = setStringP(o.on_warning, nothing)\n", "    o.on_warning = setStringP(o.on_warning, nothing)\n    o.config = setStringP(o.config, nothing)\n"),
    # ---- initDefaults! ----
    m("INIT1-C1 the build's architecture is spelled with `_` (KILL 'initDefaults!': sd.arch == string(Sys.ARCH, -, ...) and the flag arch)",
      "const PLARCH = string(Sys.ARCH, \"-\", lowercase(string(Sys.KERNEL)))", "const PLARCH = string(Sys.ARCH, \"_\", lowercase(string(Sys.KERNEL)))", file=PF, targets=[LB7T, PFT, I12T]),
    m("INIT1-C2 the default stack limit is 1 MiB (KILL 'initDefaults!': sd.stack_limit == 1 << 30)",
      "arch=PLARCH, stack_limit=1 << 30,", "arch=PLARCH, stack_limit=1 << 20,"),
    m("INIT1-C3 the default table space is 1 MiB (KILL 'initDefaults!')",
      ", table_space=1 << 30,", ", table_space=1 << 20,"),
    m("INIT1-C4 the default shared table space is 1 MiB (KILL 'initDefaults!')",
      "shared_table_space=1 << 30,", "shared_table_space=1 << 20,"),
    m("INIT1-C5 the default toplevel is not `default` (KILL 'initDefaults!': sd.toplevel == default)",
      "goal=nothing, toplevel=\"default\", notty=false", "goal=nothing, toplevel=\"prolog\", notty=false"),
    m("INIT1-C6 the default goal is a string (KILL 'initDefaults!': sd.goal === nothing)",
      "goal=nothing, toplevel=\"default\", notty=false", "goal=\"\", toplevel=\"default\", notty=false"),
    m("INIT1-C7 the I/O stays marked initialised (KILL 'initDefaults!': !ld.IO_initialised)",
      "    ld.IO_initialised = false                           # GD->io_initialised = false\n",
      "    ld.IO_initialised = true                            # GD->io_initialised = false\n"),
    m("INIT1-C8 the database stays marked initialised (KILL 'initDefaults!': !gd.initialised)",
      "    gd.initialised = false                              # GD->initialised = false\n",
      "    gd.initialised = true                               # GD->initialised = false\n"),
    m("INIT1-C9 the database stays a boot session (KILL 'initDefaults!': !gd.bootsession)",
      "    gd.bootsession = false\n    if current_prolog_flag(gd, \"tty_control\") === nothing\n",
      "    gd.bootsession = true\n    if current_prolog_flag(gd, \"tty_control\") === nothing\n"),
    m("INIT1-C10 the tty bit is set where the flag exists (KILL 'initDefaults!': !truePrologFlag(TTY_CONTROL) with the flag defined and the bit cleared)",
      "    if current_prolog_flag(gd, \"tty_control\") === nothing\n", "    if current_prolog_flag(gd, \"tty_control\") !== nothing\n"),
    m("INIT1-C11 the debug-info bit is cleared, not set (KILL 'initDefaults!': truePrologFlag(DEBUGINFO))",
      "    setPrologFlagMask!(ld, PLFLAG_DEBUGINFO)\n", "    clearPrologFlagMask!(ld, PLFLAG_DEBUGINFO)\n"),
    m("INIT1-C12 the GC-thread bit is cleared, not set (KILL 'initDefaults!': truePrologFlag(GCTHREAD))",
      "    setPrologFlagMask!(ld, PLFLAG_GCTHREAD)\n", "    clearPrologFlagMask!(ld, PLFLAG_GCTHREAD)\n"),
    # ---- loadStateOptions, emacs_module_init, setupGNUEmacsInferiorMode ----
    m("INIT1-D2 loadStateOptions applies value as name (KILL 'loadStateOptions': topLevel == foo)",
      "set_pl_option(gd, ld, nv[1], nv[2])", "set_pl_option(gd, ld, nv[2], nv[1])"),
    m("INIT1-D4 an empty EMACS counts (KILL 'emacs_module_init, setupGNUEmacsInferiorMode': EMACS=, INSIDE_EMACS=, INFERIOR=no)",
      "val =\n        (e !== nothing && !isempty(e)) ||", "val =\n        (e !== nothing) ||"),
    m("INIT1-D5 an empty INSIDE_EMACS counts (KILL 'emacs_module_init, setupGNUEmacsInferiorMode': same row)",
      "(i !== nothing && !isempty(i)) ||", "(i !== nothing) ||"),
    m("INIT1-D6 any INFERIOR counts, not only `yes` (KILL 'emacs_module_init, setupGNUEmacsInferiorMode': INFERIOR=no)",
      "(f !== nothing && f == \"yes\")", "(f !== nothing && !isempty(f))"),
    m("INIT1-D7 under Emacs the flag tty_control is set true, not false (KILL 'emacs_module_init, setupGNUEmacsInferiorMode': tty false; the set raises for a change)",
      "val && PL_set_prolog_flag(gd, ld, \"tty_control\", false)", "val && PL_set_prolog_flag(gd, ld, \"tty_control\", true)"),
    m("INIT1-D8 the flag emacs_inferior_process holds the opposite (KILL 'emacs_module_init, setupGNUEmacsInferiorMode')",
      "FT_BOOL | FF_READONLY, val, 0)", "FT_BOOL | FF_READONLY, !val, 0)"),
    m("INIT1-D9 under Emacs the flag tty_control is not set at all (KILL 'emacs_module_init, setupGNUEmacsInferiorMode': fourth column, the mask bit stays set)",
      "val && PL_set_prolog_flag(gd, ld, \"tty_control\", false)", "val && true"),
    m("INIT1-D10 the flag tty_control is set false whether or not Emacs runs (KILL 'emacs_module_init, setupGNUEmacsInferiorMode': fourth column of the rows without Emacs)",
      "val && PL_set_prolog_flag(gd, ld, \"tty_control\", false)", "PL_set_prolog_flag(gd, ld, \"tty_control\", false)"),
    # ---- version, arch ----
    m("INIT1-E1 the version tag is not empty (KILL 'version, arch': PLVERSION_TAG == '' and the text)",
      "const PLVERSION_TAG = \"\"", "const PLVERSION_TAG = \"rc1\""),
    m("INIT1-E2 the major version is PLVERSION / 1000 (KILL 'version, arch': text)",
      "PLVERSION ÷ 10000", "PLVERSION ÷ 1000"),
    m("INIT1-E3 the minor version is mod 10",
      "(PLVERSION ÷ 100) % 100", "(PLVERSION ÷ 100) % 10",
      equivalent="src/os/pl-prologflag.jl:2590 `const PLVERSION = 100120`: 1001 % 100 == 1001 % 10 == 1, and nothing sets the constant. "
                 "The two differ from minor version 10 on: a sync to such an upstream version must drop this line."),
    m("INIT1-E5 an empty tag still gets a `-` (KILL 'version, arch': text)",
      "isempty(tag) ? \"\" : \"-\"", "\"-\""),
    m("INIT1-E6 the text has no ` for ` (KILL 'version, arch': text)",
      "\" for \", PLARCH, \"\\n\"", "\" on \", PLARCH, \"\\n\""),
    m("INIT1-E7 the version text has no line end (KILL 'version, arch': text)",
      "\" for \", PLARCH, \"\\n\"", "\" for \", PLARCH"),
    m("INIT1-E8 the program name is missing (KILL 'version, arch': text)",
      "\"SWI-Prolog version \"", "\"Prolog version \""),
    m("INIT1-E9 arch has no line end (KILL 'version, arch': == PLARCH * newline)",
      "PutString(string(PLARCH, \"\\n\"), s)", "PutString(PLARCH, s)"),
    # ---- warn_bad_home ----
    m("INIT1-F1 an unknown code gives another word (KILL 'warn_bad_home': the rows 0 and 7)",
      "    why = \"?\"\n", "    why = \"-\"\n"),
    m("INIT1-F2 BAD_HOME_NO_ABI has no text of its own (KILL 'warn_bad_home': row BAD_HOME_NO_ABI)",
      "why = \"no ABI file\"", "why = \"no abi\""),
    m("INIT1-F3 BAD_HOME_BAD_ABI is tested as BAD_HOME_NO_ABI (KILL 'warn_bad_home': the first row answers `invalid ABI file`)",
      "    if code == BAD_HOME_NO_ABI\n", "    if code == BAD_HOME_BAD_ABI\n"),
    m("INIT1-F4 the text of BAD_HOME_BAD_ABI is altered (KILL 'warn_bad_home')",
      "why = \"invalid ABI file\"", "why = \"bad ABI file\""),
    m("INIT1-F5 the text of BAD_HOME_ABI_MISMATCH is altered (KILL 'warn_bad_home')",
      "why = \"ABI mismatch\"", "why = \"ABI differs\""),
    m("INIT1-F6 the text of BAD_HOME_NO_DIR is altered (KILL 'warn_bad_home')",
      "why = \"no such directory\"", "why = \"no directory\""),
    m("INIT1-F7 the directory is left out of the line (KILL 'warn_bad_home': `pre: /d: why`)",
      "string(prefix, dir, \": \", why, \"\\n\")", "string(prefix, \": \", why, \"\\n\")"),
    m("INIT1-F8 the line has no end (KILL 'warn_bad_home')",
      "string(prefix, dir, \": \", why, \"\\n\")", "string(prefix, dir, \": \", why)"),
    # ---- run_on_halt!, abort_sig, set_cleanup_timeout ----
    m("INIT1-G1 run_on_halt! leaves the list full (KILL 'run_on_halt!': isempty(hs))",
      "    empty!(handlers)                                    # *handlers = NULL\n",
      "    nothing                                             # *handlers = NULL\n"),
    m("INIT1-G2 run_on_halt! runs the list in reverse (KILL 'run_on_halt!': seen order)",
      "    for h in take\n", "    for h in reverse(take)\n"),
    m("INIT1-G3 run_on_halt! passes 0 as the status (KILL 'run_on_halt!': seen status 5)",
      "rval % Cint, h.argument))", "Cint(0), h.argument))"),
    m("INIT1-G4 run_on_halt! swaps status and argument (KILL 'run_on_halt!': seen)",
      "rval % Cint, h.argument))", "Cint(UInt(h.argument) & 0x7fffffff), Ptr{Cvoid}(UInt(rval))))"),
    m("INIT1-G5 run_on_halt! reports the zero answers (KILL 'run_on_halt!': one message, not three)",
      "        rc != 0 &&\n", "        rc == 0 &&\n"),
    m("INIT1-G6 run_on_halt! never reports (KILL 'run_on_halt!': one message)",
      "        rc != 0 &&\n", "        false &&\n"),
    m("INIT1-G7 the report text is altered (KILL 'run_on_halt!': startswith `Foreign halt function `)",
      "\"Foreign halt function 0x\"", "\"Halt function 0x\""),
    m("INIT1-G8 the report has no status (KILL 'run_on_halt!': endswith ` returned 3`)",
      "\" returned \", rc, \"\\n\"", "\" returned \", 0, \"\\n\""),
    m("INIT1-G9 run_on_halt! answers false: cancelling (KILL 'run_on_halt!': @test run_on_halt!)",
      "    return true                                         # not yet cancelling\n",
      "    return false                                        # not yet cancelling\n"),
    m("INIT1-G10 run_on_halt! walks the list it emptied (take is the vector itself) (KILL 'run_on_halt!': seen order and empty)",
      "    take = copy(handlers)                               # h = *handlers\n",
      "    take = handlers                                     # h = *handlers\n"),
    m("INIT1-G11 abort_sig ends with another status (KILL 'abort_sig, set_cleanup_timeout': halt_exited == [134])",
      "_halt_exit!(gd, 128 + 6)                            # the immediate process end", "_halt_exit!(gd, 128 + 9)                            # the immediate process end"),
    m("INIT1-G12 a zero timeout still arms a task (KILL 'abort_sig, set_cleanup_timeout': === nothing)",
      "    sec <= 0 && return nothing\n", "    sec < 0 && return nothing\n"),
    m("INIT1-G13 a one second timeout does not arm (KILL 'abort_sig, set_cleanup_timeout': t isa Task)",
      "    sec <= 0 && return nothing\n", "    sec <= 1 && return nothing\n"),
    m("INIT1-G14 the timer task does nothing when it fires (KILL 'abort_sig, set_cleanup_timeout': halt_exited == [134, 134])",
      "        (ends || !gd.halt_exit) && abort_sig(gd, 14)    # SIGALRM\n",
      "        nothing                                         # SIGALRM\n"),
    m("INIT1-G15 a timer armed with the process end off ends the host later (KILL test_init_wb.jl; in test_lb7_swipl.jl it ends the test process, which is no verdict)",
      "        (ends || !gd.halt_exit) && abort_sig(gd, 14)    # SIGALRM\n",
      "        abort_sig(gd, 14)                               # SIGALRM\n", [IWT]),
    # ---- $run_state/1 and its registration ----
    m("INIT1-H4 CLN_FOREIGN is tested as CLN_IO (KILL '$run_state/1': cleanup_foreign row; the CLN_IO row)",
      "    elseif c == CLN_FOREIGN\n", "    elseif c == CLN_IO\n"),
    m("INIT1-H7 `$run_state` is registered with arity 2 (KILL 'the usage text...' row of LB7: ext.arity == 1; test_builtins_swipl.jl)",
      "PL_extension(\"\\$run_state\", 1, pl_run_state1_va, PL_FA_VARARGS)", "PL_extension(\"\\$run_state\", 2, pl_run_state1_va, PL_FA_VARARGS)",
      [LB7T, BT]),
    m("INIT1-H8 `$run_state` is registered under another name (KILL LB7: ext.predicate_name)",
      "PL_extension(\"\\$run_state\", 1,", "PL_extension(\"\\$run_states\", 1,", [LB7T, BT]),
    m("INIT1-H9 the table lists `$run_state` before `$usage` (KILL LB7: PL_predicates_from_init[1] is `$usage`)",
      "    PL_extension(\"\\$usage\", 0, pl_usage0_va, PL_FA_VARARGS),\n    PL_extension(\"\\$run_state\", 1, pl_run_state1_va, PL_FA_VARARGS)\n",
      "    PL_extension(\"\\$run_state\", 1, pl_run_state1_va, PL_FA_VARARGS),\n    PL_extension(\"\\$usage\", 0, pl_usage0_va, PL_FA_VARARGS)\n", [LB7T, BT]),
    # ---- the home search ----
    m("INIT1-J1 PLHOMEVAR_1 is another variable (KILL 'the home search': the tuple row and both)",
      "const PLHOMEVAR_1 = \"SWI_HOME_DIR\"", "const PLHOMEVAR_1 = \"SWI_HOME\""),
    m("INIT1-J2 PLHOMEVAR_2 is another variable (KILL 'the home search')",
      "const PLHOMEVAR_2 = \"SWIPL\"", "const PLHOMEVAR_2 = \"SWI\""),
    m("INIT1-J3 PLHOMEFILE is another name (KILL 'the home search': the tuple row; findHomeFromExecutable finds nothing)",
      "const PLHOMEFILE = \"swipl.home\"", "const PLHOMEFILE = \"swi.home\""),
    m("INIT1-J4 PLRELHOME is `.` (KILL 'the home search': PLRELHOME == '..'; findRelHome == /a)",
      "const PLRELHOME = \"..\"", "const PLRELHOME = \".\""),
    m("INIT1-J8 findHomeFromExecutable takes the executable itself as the directory (KILL 'the home search': want)",
      "    d1 = absf === nothing ? nothing : DirName(absf)\n", "    d1 = absf\n"),
    m("INIT1-J14 a missing link file is not an answer of nothing (KILL 'the home search': no swipl.home yet)",
      "    fd === nothing && return nothing\n", ""),
    m("INIT1-J17 findRelHome has no separator before the relative part (KILL 'the home search')",
      "AbsoluteFile(ld, string(bindir, \"/\", relhome))", "AbsoluteFile(ld, string(bindir, relhome))"),
]
