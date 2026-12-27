# ORIGINAL: S13START1's mutant list (pl-cstack.c CStackSize, pl-modul.c code accounting, pl-init.c vsysError and initIO's tty_control) — no
# swipl-devel counterpart. Format: tools/mutate_drive.py's. NOT RUN YET: written edit-only; each `old` counted once with python3 -I.
C = "src/os/pl-cstack.jl"
TC = "test/core_lang/test_cstack.jl"
M = "src/pl-modul.jl"
TM = "test/core_lang/test_module_swipl.jl"
I = "src/pl-init.jl"
TL = "test/core_lang/test_lb7_swipl.jl"
TARGETS = [
    "test/core_lang/test_cstack.jl",
    "test/core_lang/test_module_swipl.jl",
    "test/core_lang/test_lb7_swipl.jl",
]
MUTANTS = [
    dict(id='S13START1-1 thread 1 does not take the rlimit (KILL cstack: a.size)', file=C, targets=[TC],
         old='elseif info.pl_tid == 1',
         new='elseif info.pl_tid == 0'),
    dict(id='S13START1-2 an infinite or zero limit is stored (KILL cstack: a.size)', file=C, targets=[TC],
         old='rlim[1] != _RLIM_INFINITY && rlim[1] != 0',
         new='rlim[1] == _RLIM_INFINITY && rlim[1] != 0'),
    dict(id='S13START1-3 the hard limit is read (KILL cstack: a.size, where soft and hard differ)', file=C, targets=[TC],
         old='cinfo.size = rlim[1]',
         new='cinfo.size = rlim[2]'),
    dict(id='S13START1-4 the record stays uninitialised (KILL cstack: a.initialised)', file=C, targets=[TC],
         old='        cinfo.initialised = true\n    end\n    return cinfo',
         new='        cinfo.initialised = false\n    end\n    return cinfo'),
    dict(id='S13START1-5 an initialised record is read again (KILL cstack: (f.base, f.size))', file=C, targets=[TC],
         old='    if !cinfo.initialised\n',
         new='    if true\n'),
    dict(id='S13START1-6 a preset size is overwritten (KILL cstack: d.size)', file=C, targets=[TC],
         old='if cinfo.size != 0 && cinfo.base == 0',
         new='if cinfo.size == 0 && cinfo.base == 0'),
    dict(id='S13START1-7 the pthread size is not stored (KILL cstack: c.size)', file=C, targets=[TC],
         old='cinfo.size = UInt64(size[])',
         new='cinfo.size = UInt64(0)'),
    dict(id='S13START1-8 the pthread base is not stored (KILL cstack: c.base)', file=C, targets=[TC],
         old='cinfo.base = base[]\n',
         new='cinfo.base = UInt64(0)\n'),
    dict(id='S13START1-9 a limit below the use is not refused as upstream (KILL module: p04b)', file=M, targets=[TM],
         old='limit % UInt < m.code_size % UInt    # limit',
         new='limit % UInt > m.code_size % UInt    # limit'),
    dict(id='S13START1-10 the permission error names another action (KILL module: p04b)', file=M, targets=[TM],
         old='                    mk_sym(T, :limit), mk_sym(T, :program_space), ex\n',
         new='                    mk_sym(T, :modify), mk_sym(T, :program_space), ex\n'),
    dict(id="S13START1-11 vsysError asks without resetting the terminal (KILL lb7: sin.iofunctions)", file=I, targets=[TL],
         old='        ResetTty(ld)\n        _init_Serror!',
         new='        _init_Serror!'),
]
