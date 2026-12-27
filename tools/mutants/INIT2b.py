# ORIGINAL: INIT2b's and INIT3's mutant list — the error family of pl-init.c, setEarlyDefines, setFileNameCaseHandlingName, and the foreign halt functions; no swipl-devel counterpart.
# tools/mutants/INIT2b.py — the mutation battery of INIT2b and INIT3, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT1.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_lb7_swipl.jl EXPECTED to kill the mutant (state: evidence/INIT2/state.md).
# Every `old` was checked (python3 -I text count) to occur EXACTLY once in its file, ids unique, new != old, every TARGETS file present with @test.
# The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (audit D-0238): the INIT2b code is read by test_lb7_swipl.jl alone (nothing else calls the error family, setEarlyDefines or the case-handling setter).
# `PL_cleanup` and `haltProlog` are called by test_halt_swipl.jl, test_firstboot_swipl.jl, test_top1_pro.jl, test_wr2_swipl.jl and test_tmp_files_swipl.jl: the
# mutants of those two functions list all of them, LB7 first (the battery stops at the first kill). The field type of `OnHalt` is read by test_type_discipline.jl
# (the Any scan and the abstract-field scan) and test_gd_template.jl (the database copy walks every field).
# The text of the report has benign upstream words (abort_sig, PL_abort_process, printCrashContext): benign, for the D-0164 scan.
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * `gd.printCrashContext_running = true` removed in printCrashContext: only a re-entrant call reads it, and the test's recursive row sets the flag by hand.
#   * `set_cleanup_timeout(gd, 30)` argument in vsysError: the task is not returned to the test, and a test is over long before 30 seconds.
#   * the `SWIPL_DEBUG_GC_STACK` block of printCrashContext: the variable is unset in the test.
# NOT LISTED (a mutant would end the test process or hang it, so the battery cannot judge it):
#   * the interactive branch of vsysError (`interactive` and `|| gd.bootsession` altered, the `return false` after the process end altered): without a terminal a
#     changed condition can reach `getSingleChar` and wait for a key.
#   * `OnHalt(f, arg)` -> `OnHalt(arg, f)` in register_halt, and any mutant that puts NULL or a small integer into the `function_` field of a registered
#     entry: the later PL_cleanup rows call that pointer through `ccall`, which ends the test process (a jump to a non-code address). Such a mutant is judged by
#     the failing register rows only if the process lives; it does not, so it is not a verdict. The register rows read the field pairs directly instead.
LB7T = "test/core_lang/test_lb7_swipl.jl"
HALT1 = "test/core_lang/test_halt_swipl.jl"
HALT2 = "test/core_lang/test_firstboot_swipl.jl"
HALT3 = "test/core_lang/test_top1_pro.jl"
HALT4 = "test/core_text/test_wr2_swipl.jl"
HALT5 = "test/files/test_tmp_files_swipl.jl"
TDT = "test/test_type_discipline.jl"
GDT = "test/db/test_gd_template.jl"
CLEAN = [LB7T, HALT1, HALT2, HALT3, HALT4, HALT5]
TARGETS = [LB7T, HALT1, HALT2, HALT3, HALT4, HALT5, TDT, GDT, "test/core_lang/test_s13rows12_wb.jl"]
T = [LB7T]
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
I = "src/pl-init.jl"
FLI = "src/pl-fli.jl"
GLB = "src/pl-global.jl"
FLG = "src/os/pl-prologflag.jl"


def m(id, old, new, targets=T, file=I):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- INIT3: register_halt, PL_on_halt, PL_exit_hook ----
    m("INIT3-A1 register_halt appends at the end (KILL 'register_halt, PL_on_halt, PL_exit_hook': v == [f2, f1]; 'PL_cleanup and haltProlog run the foreign hook lists': order second, first)",
      "pushfirst!(where, OnHalt(f, arg))", "push!(where, OnHalt(f, arg))", CLEAN),
    m("INIT3-A2 register_halt registers nothing (KILL 'register_halt, PL_on_halt, PL_exit_hook': v == [OnHalt])",
      "    pushfirst!(where, OnHalt(f, arg))", "    nothing", CLEAN),
    m("INIT3-A3 PL_on_halt registers on the exit hooks (KILL 'register_halt, PL_on_halt, PL_exit_hook': isempty(gd.os_exit_hooks))",
      "register_halt(gd.os_on_halt_list, f, arg)", "register_halt(gd.os_exit_hooks, f, arg)", CLEAN),
    m("INIT3-A4 PL_exit_hook registers on the halt list (KILL 'register_halt, PL_on_halt, PL_exit_hook': length(gd.os_on_halt_list) == 2)",
      "register_halt(gd.os_exit_hooks, f, arg)", "register_halt(gd.os_on_halt_list, f, arg)", CLEAN),
    # ---- INIT3: run_on_halt! ----
    m("INIT3-B1 the function's address is printed in decimal (KILL 'run_on_halt!': the exact message text)",
      "string(UInt(h.function_); base=16)", "string(UInt(h.function_); base=10)"),
    m("INIT3-B2 the address has no `0x` (KILL 'run_on_halt!': the exact message text)",
      "\"Foreign halt function 0x\"", "\"Foreign halt function \""),
    m("INIT3-B3 the status passed is its low 16 bits (KILL 'run_on_halt!': a status above 16 bits and the PL_CLEANUP_* flags; 'PL_cleanup and haltProlog run the foreign hook lists': the exit hook's status with the flag)",
      "rval % Cint, h.argument))", "Cint(rval & 0xffff), h.argument))"),
    m("INIT3-B4 the report names the status as 0 (KILL 'run_on_halt!': returned 3)",
      "\" returned \", rc, \"\\n\"", "\" returned \", 0, \"\\n\""),
    # ---- INIT3: PL_cleanup runs the halt list ----
    m("INIT3-C1 PL_cleanup runs the exit hooks instead of the halt list (KILL 'PL_cleanup and haltProlog run the foreign hook lists': seen [third], the halt list full)",
      "run_on_halt!(ld, gd.os_on_halt_list, rval)", "run_on_halt!(ld, gd.os_exit_hooks, rval)", CLEAN),
    m("INIT3-C2 PL_cleanup passes the whole status (flags too) to the halt functions (KILL 'PL_cleanup and haltProlog run the foreign hook lists': 131079 against 7)",
      "run_on_halt!(ld, gd.os_on_halt_list, rval)", "run_on_halt!(ld, gd.os_on_halt_list, status)", CLEAN),
    m("INIT3-C3 PL_cleanup never runs the halt list (KILL 'PL_cleanup and haltProlog run the foreign hook lists': seen, isempty(gd.os_on_halt_list))",
      "if !run_on_halt!(ld, gd.os_on_halt_list, rval) &&\n                (status & PL_CLEANUP_NO_CANCEL) == 0",
      "if false && (status & PL_CLEANUP_NO_CANCEL) == 0", CLEAN),
    m("INIT3-C4 PL_cleanup cancels where the halt functions answered true (KILL 'PL_cleanup and haltProlog run the foreign hook lists': the first PL_halt row; test_halt_swipl.jl)",
      "if !run_on_halt!(ld, gd.os_on_halt_list, rval) &&\n                (status & PL_CLEANUP_NO_CANCEL) == 0",
      "if run_on_halt!(ld, gd.os_on_halt_list, rval) && (status & PL_CLEANUP_NO_CANCEL) == 0", CLEAN),
    # ---- INIT3: haltProlog runs the exit hooks (src/pl-fli.jl) ----
    m("INIT3-D1 haltProlog hands the exit hooks the status without its flags (KILL 'PL_cleanup and haltProlog run the foreign hook lists': 7 | NO_RECLAIM_MEMORY)",
      "run_on_halt!(ld, gd.os_exit_hooks, status)          # run_on_halt(&GD->os.exit_hooks, status)",
      "run_on_halt!(ld, gd.os_exit_hooks, status & PL_CLEANUP_STATUS_MASK)", CLEAN, FLI),
    m("INIT3-D2 haltProlog runs the halt list instead of the exit hooks (KILL 'PL_cleanup and haltProlog run the foreign hook lists': seen [third] and the exit hooks left)",
      "run_on_halt!(ld, gd.os_exit_hooks, status)          # run_on_halt(&GD->os.exit_hooks, status)",
      "run_on_halt!(ld, gd.os_on_halt_list, status)", CLEAN, FLI),
    m("INIT3-D3 haltProlog never runs the exit hooks (KILL 'PL_cleanup and haltProlog run the foreign hook lists': isempty(gd.os_exit_hooks))",
      "    run_on_halt!(ld, gd.os_exit_hooks, status)          # run_on_halt(&GD->os.exit_hooks, status)\n", "", CLEAN, FLI),
    m("INIT3-D4 haltProlog runs the exit hooks before the clean-up, so also for a refused one (KILL 'PL_cleanup and haltProlog run the foreign hook lists': the RECURSIVE haltProlog row)",
      "    rc = Base.invokelatest(PL_cleanup, gd, ld, status)::Int\n",
      "    run_on_halt!(ld, gd.os_exit_hooks, status)\n    rc = Base.invokelatest(PL_cleanup, gd, ld, status)::Int\n", CLEAN, FLI),
    m("INIT3-D5 haltProlog leaves the state at the clean-up's end, not CLN_ATEXIT (KILL 'PL_cleanup and haltProlog run the foreign hook lists': gd.halt_cleaning == CLN_ATEXIT)",
      "    gd.halt_cleaning = CLN_ATEXIT\n", "    gd.halt_cleaning = CLN_DATA\n", CLEAN, FLI),
    # ---- INIT3: the field type ----
    m("INIT3-E1 the function pointer of OnHalt is abstractly typed (KILL test_type_discipline.jl: 'no abstractly typed struct field' and 'no Any in LogicKernel's src')",
      "    function_::Ptr{Cvoid}\n    argument::Ptr{Cvoid}\nend", "    function_::Any\n    argument::Ptr{Cvoid}\nend",
      [LB7T, TDT, GDT], GLB),
    # ---- INIT2b: printCrashContext ----
    m("INIT2b-A1 printCrashContext is always 'recursive' (KILL 'printCrashContext': the first row)",
      "    if gd.printCrashContext_running\n", "    if !gd.printCrashContext_running\n"),
    m("INIT2b-A2 printCrashContext leaves the running flag set (KILL 'printCrashContext': !gd.printCrashContext_running)",
      "    gd.printCrashContext_running = false\n    return nothing\n", "    return nothing\n"),
    m("INIT2b-A3 the time line has another label (KILL 'printCrashContext': ^Time:)",
      "string(\"Time: \", _init_ctime(), \"\\n\")", "string(\"Clock: \", _init_ctime(), \"\\n\")"),
    m("INIT2b-A4 the inferences line has another label (KILL 'printCrashContext': Inferences: 12345)",
      "string(\"Inferences: \", ld.statistics.inferences, \"\\n\")", "string(\"Inference: \", ld.statistics.inferences, \"\\n\")"),
    m("INIT2b-A5 the GC line is printed while the collector is idle (KILL 'printCrashContext': !occursin('Running GC'))",
      "    if ld.gc.status.active\n", "    if !ld.gc.status.active\n"),
    m("INIT2b-A6 a running collector does not set PL_BT_SAFE (KILL 'printCrashContext': !occursin('with arguments'))",
      "        btflags |= PL_BT_SAFE\n", "        btflags |= 0\n"),
    m("INIT2b-A7 the unsafe listing header is printed only where PL_BT_SAFE is set (KILL 'printCrashContext': both header rows)",
      "    if (btflags & PL_BT_SAFE) == 0\n", "    if (btflags & PL_BT_SAFE) != 0\n"),
    m("INIT2b-A8 the thread is number 2 (KILL 'printCrashContext': Thread: 1 (main))",
      "string(\"Thread: \", tid, \" (\", name, \")\\n\")", "string(\"Thread: \", tid + 1, \" (\", name, \")\\n\")"),
    m("INIT2b-A9 the GC line has no closing bracket (KILL 'printCrashContext': Running GC: 7-th garbage collection]\\n)",
      "\"-th garbage collection]\\n\"", "\"-th garbage collection\\n\""),
    m("INIT2b-A10 the first stack header has one line end in front (KILL test_s13rows12_wb.jl: the header after the Thread line)",
      "_init_Serror!(ld, \"\\n\\nPROLOG STACK (without arguments):\\n\")", "_init_Serror!(ld, \"\\nPROLOG STACK (without arguments):\\n\")", ROWS),
    m("INIT2b-A11 the recursion text is changed (KILL 'printCrashContext': out == the recursion line)",
      "\"Recursive crash; omitting crash report\\n\"", "\"Recursive; omitting report\\n\""),
    m("INIT2b-A12 the ctime text has no year (KILL 'vfatalError, fatalError': the 24 characters of ctime)",
      "Libc.strftime(\"%a %b %e %H:%M:%S %Y\", time())", "Libc.strftime(\"%a %b %e %H:%M:%S\", time())"),
    # ---- INIT2b: vfatalError, fatalError ----
    m("INIT2b-B1 vfatalError's first call is taken for a nested one (KILL 'vfatalError, fatalError': occursin the report)",
      "gd.vfatalError_active - 1 != 0", "gd.vfatalError_active - 1 == 0"),
    m("INIT2b-B2 vfatalError's counter never grows, so the second call is a first one (KILL 'vfatalError, fatalError': vfatalError_active == 2 and out == '')",
      "gd.vfatalError_active += 1", "gd.vfatalError_active = 0"),
    m("INIT2b-B3 vfatalError's nested call ends the process with another status (KILL 'vfatalError, fatalError': halt_exited == [134, 134])",
      "        _halt_exit!(gd, 128 + 6)                        # abort()\n        return nothing\n",
      "        _halt_exit!(gd, 128 + 9)\n        return nothing\n"),
    m("INIT2b-B4 the fatal report has another opening (KILL 'vfatalError, fatalError': ^[FATAL ERROR: at)",
      "_init_Serror!(ld, string(\"[FATAL ERROR: at \", _init_ctime(),", "_init_Serror!(ld, string(\"[FATAL: at \", _init_ctime(),"),
    m("INIT2b-B5 the fatal report has no tab before the message (KILL 'vfatalError, fatalError': \\n\\tboom])",
      "\"\\n\\t\", msg, \"]\\n\"", "\"\\n\", msg, \"]\\n\""),
    m("INIT2b-B6 the fatal report has no closing line end (KILL 'vfatalError, fatalError': ...]\\n$)",
      "\"\\n\\t\", msg, \"]\\n\"", "\"\\n\\t\", msg, \"]\""),
    m("INIT2b-B7 vfatalError does not end the process (KILL 'vfatalError, fatalError': halt_exited == [134])",
      "\n    PL_abort_process(gd, ld)\n    return nothing\nend\n\n# PORT: pl-init.c vsysError", "\n    return nothing\nend\n\n# PORT: pl-init.c vsysError"),
    # ---- INIT2b: vsysError, sysError, PL_system_error, PL_api_error ----
    m("INIT2b-C1 vsysError's counter never grows (KILL 'vsysError, sysError, PL_system_error, PL_api_error': vsysError_active == 2 and out == '')",
      "gd.vsysError_active += 1", "gd.vsysError_active = 0"),
    m("INIT2b-C2 vsysError's first call is taken for a nested one (KILL 'vsysError, sysError, PL_system_error, PL_api_error': startswith the ERROR line)",
      "gd.vsysError_active - 1 != 0", "gd.vsysError_active - 1 == 0"),
    m("INIT2b-C3 vsysError's nested call ends the process with another status (KILL 'vsysError, sysError, PL_system_error, PL_api_error': halt_exited == [134, 134])",
      "        _halt_exit!(gd, 128 + 6)                        # abort()\n        return false\n",
      "        _halt_exit!(gd, 128 + 9)\n        return false\n"),
    m("INIT2b-C4 the system error line has another opening (KILL 'vsysError, sysError, PL_system_error, PL_api_error': startswith the ERROR line)",
      "string(\"\\nERROR: \", errtype,", "string(\"ERROR: \", errtype,"),
    m("INIT2b-C5 the system error line has another middle (KILL 'vsysError, sysError, PL_system_error, PL_api_error')",
      "\" error: \", msg, \"\\n\"", "\" err: \", msg, \"\\n\""),
    m("INIT2b-C6 vsysError prints no context report (KILL 'vsysError, sysError, PL_system_error, PL_api_error': the Thread line)",
      "    printCrashContext(gd, ld, errtype)\n", ""),
    m("INIT2b-C7 sysError answers true (KILL 'vsysError, sysError, PL_system_error, PL_api_error': @test !LK.sysError)",
      "    Base.invokelatest(vsysError, gd, ld, \"system\", msg)::Bool\n    return false\n", "    Base.invokelatest(vsysError, gd, ld, \"system\", msg)::Bool\n    return true\n"),
    m("INIT2b-C8 PL_system_error says API (KILL 'vsysError, sysError, PL_system_error, PL_api_error': system error: oops)",
      "    Base.invokelatest(vsysError, gd, ld, \"system\", msg)::Bool\n    return nothing\n", "    Base.invokelatest(vsysError, gd, ld, \"API\", msg)::Bool\n    return nothing\n"),
    m("INIT2b-C9 PL_api_error says system (KILL 'vsysError, sysError, PL_system_error, PL_api_error': API error: wrong call)",
      "Base.invokelatest(vsysError, gd, ld, \"API\", msg)::Bool", "Base.invokelatest(vsysError, gd, ld, \"system\", msg)::Bool"),
    m("INIT2b-C10 sysError says API (KILL 'vsysError, sysError, PL_system_error, PL_api_error': system error: bad thing)",
      "    Base.invokelatest(vsysError, gd, ld, \"system\", msg)::Bool\n    return false\n", "    Base.invokelatest(vsysError, gd, ld, \"API\", msg)::Bool\n    return false\n"),
    # ---- INIT2b: fatalNoResources ----
    m("INIT2b-D1 fatalNoResources takes a known home for none (KILL 'fatalNoResources': the FATAL line against a named home)",
      "    home = gd.defaults_home\n"
         "    if home !== nothing\n"
         "        fatalError(gd, ld, string(\"Could not find system resources at \"", "    home = gd.defaults_home\n"
         "    if home === nothing\n"
         "        fatalError(gd, ld, string(\"Could not find system resources at \""),
    m("INIT2b-D2 the no-home line has another text (KILL 'fatalNoResources': out == the FATAL line)",
      "_init_Serror!(ld, \"FATAL: could not find SWI-Prolog home\\n\")", "_init_Serror!(ld, \"FATAL: no SWI-Prolog home\\n\")"),
    m("INIT2b-D3 the no-home case ends with status 0 (KILL 'fatalNoResources': halt_exited == [1])",
      "        _init_Serror!(ld, \"FATAL: could not find SWI-Prolog home\\n\")\n"
         "        _halt_exit!(gd, 1)                              # exit(1)\n", "        _init_Serror!(ld, \"FATAL: could not find SWI-Prolog home\\n\")\n"
         "        _halt_exit!(gd, 0)                              # exit(1)\n"),
    m("INIT2b-D4 the named-home report has another text (KILL 'fatalNoResources': Could not find system resources at /x/home)",
      "\"Could not find system resources at \"", "\"Could not find resources at \""),
    # ---- INIT2b: setEarlyDefines ----
    m("INIT2b-E1 setEarlyDefines reports every accepted value as invalid (KILL 'setEarlyDefines': out == '' for case_sensitive)",
      "!_set_early_define(ld, name, value)", "_set_early_define(ld, name, value)"),
    m("INIT2b-E2 the invalid-value text is changed (KILL 'setEarlyDefines': Invalid value for -Dfile_name_case_handling: bogus)",
      "\"Invalid value for -D\"", "\"Bad value for -D\""),
    m("INIT2b-E3 setEarlyDefines looks up another name (KILL 'setEarlyDefines': the case_sensitive row, flag set)",
      "value = find_define(name, argv)", "value = find_define(\"x\", argv)"),
    m("INIT2b-E4 the early-define setter is found under another name (KILL 'setEarlyDefines': a valid value reported as invalid)",
      "name == \"file_name_case_handling\" && return", "name == \"file_name_case\" && return"),
    # ---- INIT2b: setFileNameCaseHandlingName (src/os/pl-prologflag.jl) ----
    m("INIT2b-F1 case_sensitive does not set FILE_CASE (KILL 'setFileNameCaseHandlingName': insensitive, then sensitive == (true, true))",
      "    if name == \"case_sensitive\"\n        setPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n", "    if name == \"case_sensitive\"\n", T, FLG),
    m("INIT2b-F2 case_sensitive does not set FILE_CASE_PRESERVING (KILL 'setFileNameCaseHandlingName': insensitive, then sensitive == (true, true))",
      "        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n    elseif name == \"case_preserving\"\n", "    elseif name == \"case_preserving\"\n", T, FLG),
    m("INIT2b-F3 case_preserving does not set FILE_CASE_PRESERVING (KILL 'setFileNameCaseHandlingName': insensitive, then preserving == (false, true))",
      "    elseif name == \"case_preserving\"\n        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n", "    elseif name == \"case_preserving\"\n", T, FLG),
    m("INIT2b-F4 case_preserving does not clear FILE_CASE (KILL 'setFileNameCaseHandlingName': sensitive, then preserving == (false, true))",
      "        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n    elseif name == \"case_insensitive\"\n", "    elseif name == \"case_insensitive\"\n", T, FLG),
    m("INIT2b-F5 case_insensitive does not clear FILE_CASE (KILL 'setFileNameCaseHandlingName': sensitive, then insensitive == (false, false))",
      "    elseif name == \"case_insensitive\"\n        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n", "    elseif name == \"case_insensitive\"\n", T, FLG),
    m("INIT2b-F6 case_insensitive does not clear FILE_CASE_PRESERVING (KILL 'setFileNameCaseHandlingName': sensitive, then insensitive == (false, false))",
      "        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n    else\n", "    else\n", T, FLG),
    m("INIT2b-F7 an unknown name is accepted (KILL 'setFileNameCaseHandlingName': @test !case_other)",
      '        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n    else\n        return false\n', '        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n    else\n        return true\n', T, FLG),
    m("INIT2b-F8 the name case_preserving is spelled otherwise (KILL 'setFileNameCaseHandlingName': @test setFileNameCaseHandlingName(ld, case_preserving))",
      "elseif name == \"case_preserving\"\n        setPrologFlagMask!", "elseif name == \"case_preserve\"\n        setPrologFlagMask!", T, FLG),
    m("INIT2b-F9 the name case_insensitive is spelled otherwise (KILL 'setFileNameCaseHandlingName')",
      "elseif name == \"case_insensitive\"\n        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n", "elseif name == \"case_insens\"\n        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n", T, FLG),
]
