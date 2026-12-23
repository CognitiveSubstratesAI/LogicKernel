# ORIGINAL: MAINGAP1's mutant list — pl-main.c `main` (src/pl-main.jl).
# Format: tools/mutate_drive.py's (as FIRSTBOOT.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# KILL: test/core_lang/test_maingap1.jl. TARGETS (audit D-0238): `main` and `_main_ended` are reached by the new test file and,
# in the stack S17 (PLAT-S17A), by test/core_lang/test_plat20.jl (its `_p20_run_main` calls LK.main on a fresh database).
MG = "test/core_lang/test_maingap1.jl"
P20 = "test/core_lang/test_plat20.jl"
TARGETS = [MG, P20]
PM = "src/pl-main.jl"
MUTANTS = [
    dict(id="MAINGAP1-M1 the epilog flag is not set (KILL test_maingap1.jl: the epilog row)", file=PM, targets=TARGETS,
         old='        PL_set_prolog_flag(gd, ld, "epilog", true)\n', new="        nothing\n"),
    dict(id="MAINGAP1-M2 the epilog flag is set for a non-epilog build (KILL: the epilog rows)", file=PM, targets=TARGETS,
         old="    if epilog\n", new="    if !epilog\n"),
    dict(id="MAINGAP1-M3 a halt inside PL_initialise! does not stop main (KILL: the -g halt(3) row)", file=PM, targets=TARGETS,
         old="    ok = PL_initialise!(gd, ld, argv)\n    _main_ended(gd) && return gd.halt_exited[1]\n",
         new="    ok = PL_initialise!(gd, ld, argv)\n"),
    dict(id="MAINGAP1-M4 a refused command line is not halted with 1 (KILL: the --on-error=bogus rows)", file=PM, targets=TARGETS,
         old="        PL_halt(gd, ld, 1) || return 1", new="        return 1"),
    dict(id="MAINGAP1-M5 the halt of a refused command line has status 0 (KILL: the --on-error=bogus rows)", file=PM, targets=TARGETS,
         old="        PL_halt(gd, ld, 1) || return 1", new="        PL_halt(gd, ld, 0) || return 1"),
    dict(id="MAINGAP1-M6 the toplevel runs after a refused command line (KILL: the --on-error=bogus rows)", file=PM, targets=TARGETS,
         old="    if !ok\n", new="    if ok\n"),
    dict(id="MAINGAP1-M7 a halt inside PL_toplevel does not stop main (KILL: the -t halt(4) row)", file=PM, targets=TARGETS,
         old="    status = PL_toplevel(gd, ld) ? 0 : 1\n    _main_ended(gd) && return gd.halt_exited[1]\n",
         new="    status = PL_toplevel(gd, ld) ? 0 : 1\n"),
    dict(id="MAINGAP1-M8 the status of the toplevel is inverted (KILL: the -t true and -t fail rows)", file=PM, targets=TARGETS,
         old="    status = PL_toplevel(gd, ld) ? 0 : 1\n", new="    status = PL_toplevel(gd, ld) ? 1 : 0\n"),
    dict(id="MAINGAP1-M9 main does not halt with the toplevel's status (KILL: the -t true row, a status is recorded)", file=PM, targets=TARGETS,
         old="    PL_halt(gd, ld, status)\n\n    return status\n", new="    return status\n"),
    dict(id="MAINGAP1-M10 main halts with 0 whatever the toplevel did (KILL: the -t fail row)", file=PM, targets=TARGETS,
         old="    PL_halt(gd, ld, status)\n\n    return status\n", new="    PL_halt(gd, ld, 0)\n\n    return status\n"),
    dict(id="MAINGAP1-M11 a recorded halt is not seen with the seam off (KILL: the -g halt(3) row)", file=PM, targets=TARGETS,
         old="_main_ended(gd::PL_global_data)::Bool = !gd.halt_exit && !isempty(gd.halt_exited)",
         new="_main_ended(gd::PL_global_data)::Bool = gd.halt_exit && !isempty(gd.halt_exited)"),
    dict(id="MAINGAP1-M12 a recorded halt is read as none (KILL: the -g halt(3) row)", file=PM, targets=TARGETS,
         old="_main_ended(gd::PL_global_data)::Bool = !gd.halt_exit && !isempty(gd.halt_exited)",
         new="_main_ended(gd::PL_global_data)::Bool = !gd.halt_exit && isempty(gd.halt_exited)"),
    dict(id="MAINGAP1-M13 the epilog keyword defaults to true (KILL: the epilog = false row)", file=PM, targets=TARGETS,
         old="epilog::Bool=false", new="epilog::Bool= true"),
    dict(id="MAINGAP1-M14 force_malloc_dependency answers NULL (KILL: the non-NULL row)", file=PM, targets=TARGETS,
         old="force_malloc_dependency()::Ptr{Cvoid} = Libc.malloc(1)", new="force_malloc_dependency()::Ptr{Cvoid} = C_NULL"),
    dict(id="MAINGAP1-M15 __asan_default_options asks for leak detection (KILL: the options row)", file=PM, targets=TARGETS,
         old='= "detect_leaks=0"', new='= "detect_leaks=1"'),
]
