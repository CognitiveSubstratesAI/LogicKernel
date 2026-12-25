# ORIGINAL: S13BA's mutant list: no swipl-devel counterpart.
# tools/mutants/S13BA.py: the mutation battery of the flag `executable_format` (new, src/os/pl-prologflag.jl, pl-prologflag.c:2557-2559) and of the
# two flags library(qsave) reads beside it, `posix_shell` and `executable` (existing code, rows added by S13BA).
# Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13AZ.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Each id names the row of test/core_lang/test_prolog_flag_swipl.jl that kills it (KILL): the testset "executable_format, posix_shell and executable
# == live swipl (the qsave flags)" (t_ef1-t_ef3, t_ps1, t_ex1, t_ex2) and the key-set testset (the pinned list no longer holds executable_format).
# Verdicts: written by the battery, not yet run (NOT RUN).
# TARGETS (audit D-0238): the mutated code is the flag definitions; the test files that read these flags are test_prolog_flag_swipl.jl (the three
# flags and the key set) and test_q10_swipl.jl (posix_shell reaches shell/2 there: line 155), searched over test/ at the writing.
TARGETS = ["test/core_lang/test_prolog_flag_swipl.jl", "test/core_lang/test_q10_swipl.jl"]
P = "src/os/pl-prologflag.jl"
MUTANTS = [
    dict(id="S13BA-1 executable_format: the value is pe (KILL t_ef1, t_ef2)",
         file=P, targets=TARGETS,
         old='setPrologFlag(gd, "executable_format", FT_ATOM | FF_READONLY, "elf")',
         new='setPrologFlag(gd, "executable_format", FT_ATOM | FF_READONLY, "pe")'),
    dict(id="S13BA-2 executable_format: not read-only (KILL t_ef1: the access, t_ef3: the permission error)",
         file=P, targets=TARGETS,
         old='setPrologFlag(gd, "executable_format", FT_ATOM | FF_READONLY, "elf")',
         new='setPrologFlag(gd, "executable_format", FT_ATOM, "elf")'),
    dict(id="S13BA-3 executable_format: the flag is not defined (KILL t_ef1, t_ef2, t_ef3 and the key-set testset)",
         file=P, targets=TARGETS,
         old='    setPrologFlag(gd, "executable_format", FT_ATOM | FF_READONLY, "elf")\n',
         new=''),
    dict(id="S13BA-4 posix_shell: the value is /bin/bash (KILL t_ps1)",
         file=P, targets=TARGETS,
         old='setPrologFlag(gd, "posix_shell", FT_ATOM, "/bin/sh")',
         new='setPrologFlag(gd, "posix_shell", FT_ATOM, "/bin/bash")'),
    dict(id="S13BA-5 posix_shell: read-only (KILL t_ps1: the access; the shell test of test_q10_swipl.jl sets it)",
         file=P, targets=TARGETS,
         old='setPrologFlag(gd, "posix_shell", FT_ATOM, "/bin/sh")',
         new='setPrologFlag(gd, "posix_shell", FT_ATOM | FF_READONLY, "/bin/sh")'),
    dict(id="S13BA-6 executable: not read-only (KILL t_ex1: the access, t_ex2: the permission error)",
         file=P, targets=TARGETS,
         old='gd, "executable", FT_ATOM | FF_READONLY, joinpath(Sys.BINDIR, Base.julia_exename())',
         new='gd, "executable", FT_ATOM, joinpath(Sys.BINDIR, Base.julia_exename())'),
    dict(id="S13BA-7 executable: the value is the empty atom (KILL t_ex1: the kind other)",
         file=P, targets=TARGETS,
         old='gd, "executable", FT_ATOM | FF_READONLY, joinpath(Sys.BINDIR, Base.julia_exename())',
         new='gd, "executable", FT_ATOM | FF_READONLY, ""'),
]
