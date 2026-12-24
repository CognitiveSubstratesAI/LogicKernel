# ORIGINAL: S13TTYC's mutant list: no swipl-devel counterpart.
# The flag tty_control (initPrologFlags, pl-file.c initIO, PL_initialise), statistics(c_stack, X) and start_thread's CStackSize.
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off test/core_lang/test_s13ttyc_swipl.jl.
# initPrologFlags' TTY_CONTROL bit has no row: the database is a copy of the booted template, whose initIO wrote the flag, and each engine's
# initIO writes it again (not observable). start_thread's CStackSize(ld) has no row: it only fills a task-local cache that the next call fills too (equivalent in behaviour).
T = "test/core_lang/test_s13ttyc_swipl.jl"
TARGETS = [
    T,
    "test/core_lang/test_set_flag_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
    "test/core_lang/test_refsm_tty_swipl.jl",
]
FILE = "src/os/pl-file.jl"
FLAG = "src/os/pl-prologflag.jl"
INIT = "src/pl-init.jl"
PRIMS = "src/pl-prims.jl"
MUTANTS = [
    dict(id="S13TTYC-F1 initIO does not clear tty_control on no terminal (KILL `tc01`, `tc03`)",
         file=FILE, targets=TARGETS,
         old='        setPrologFlag(gd, "tty_control", FT_BOOL, istty, PLFLAG_TTY_CONTROL)\n',
         new='        setPrologFlag(gd, "tty_control", FT_BOOL, true, PLFLAG_TTY_CONTROL)\n'),
    dict(id="S13TTYC-F2 initIO asks stdin only, or stdout only (KILL `tc01`, ld4)",
         file=FILE, targets=TARGETS,
         old="        istty = (sin.flags & SIO_ISATTY) != 0 && (sout.flags & SIO_ISATTY) != 0\n",
         new="        istty = (sin.flags & SIO_ISATTY) != 0\n"),
    dict(id="S13TTYC-F3 initIO reads the streams also after PL_initialise (KILL `tc02`)",
         file=FILE, targets=TARGETS,
         old="    if !gd.initialised\n        istty =",
         new="    if true\n        istty ="),
    dict(id="S13TTYC-F4 initIO sets the engine's mask bit on no terminal (KILL `tc01`)",
         file=FILE, targets=TARGETS,
         old="            clearPrologFlagMask!(ld, PLFLAG_TTY_CONTROL)    # clear PLFLAG_TTY_CONTROL\n",
         new="            setPrologFlagMask!(ld, PLFLAG_TTY_CONTROL)    # clear PLFLAG_TTY_CONTROL\n"),
    dict(id="S13TTYC-I1 --tty=true on no terminal stays true (KILL `tc03`)",
         file=INIT, targets=TARGETS,
         old='        PL_set_prolog_flag(gd, ld, "tty_control", false)\n    end\n    apply_options_to_flags!',
         new='    end\n    apply_options_to_flags!'),
    dict(id="S13TTYC-P1 statistics(c_stack) answers 0 (KILL `tc04`)",
         file=PRIMS, targets=TARGETS,
         old="        v.i = Int64(CStackSize(ld).size)",
         new="        v.i = Int64(0)"),
]
