# ORIGINAL: INIT2's mutant list — no swipl-devel counterpart.
# tools/mutants/INIT2.py — the mutation battery of INIT2 (pl-init.c `PL_is_initialised` and its field `GD->initialised`:
# set by `PL_initialise_tail!` (:1668), tested at the head of `PL_initialise!` (:1488), false from `setupProlog` (:989);
# pl-prologflag.c:2612 `agc_margin` from `GD->atoms.margin`), run ONCE, in CI (.github/workflows/mutation.yml).
# Format: tools/mutate_drive.py's (as AV9.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`
# and `targets`. Killed by test/core_lang/test_init_small.jl (the testsets named in each id's `KILL`); the targets add the
# files that exercise the same code: test_firstboot_swipl.jl (PL_initialise! on a started database, every row), and
# test_prolog_flag_swipl.jl and test_set_flag_swipl.jl (the `agc_margin` flag's default and its refusal row).
# NOT LISTED: the `(false, 0, String[])` answer's members (the C leaves the out-parameters as they were: a caller that
# reads them after a false answer has a bug of its own, and no row can tell `0` from another value).
TI = [
    "test/core_lang/test_init_small.jl",
    "test/core_lang/test_firstboot_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
    "test/core_lang/test_set_flag_swipl.jl",
]
TARGETS = TI                                         # the baseline's targets (mutate_ci.py plan reads TARGETS)
I = "src/pl-init.jl"
S = "src/pl-setup.jl"
F = "src/os/pl-prologflag.jl"
MUTANTS = [
    dict(id="INIT2-A1 PL_is_initialised never answers true (KILL 'false before, true after', 'a second database')", file=I, targets=TI,
         old="    if gd.initialised\n        return (true,",
         new="    if false\n        return (true,"),
    dict(id="INIT2-A2 PL_is_initialised always answers true (KILL 'false before, true after')", file=I, targets=TI,
         old="    if gd.initialised\n        return (true,",
         new="    if true\n        return (true,"),
    dict(id="INIT2-A3 PL_is_initialised answers argc one too many (KILL 'false before, true after': argc == 7)", file=I, targets=TI,
         old="return (true, length(gd.cmdline.os_argv), gd.cmdline.os_argv)",
         new="return (true, length(gd.cmdline.os_argv) + 1, gd.cmdline.os_argv)"),
    dict(id="INIT2-A4 PL_is_initialised answers a copy of argv, not the vector itself (KILL 'false before, true after': ===)", file=I, targets=TI,
         old="return (true, length(gd.cmdline.os_argv), gd.cmdline.os_argv)",
         new="return (true, length(gd.cmdline.os_argv), copy(gd.cmdline.os_argv))"),
    dict(id="INIT2-B1 PL_initialise_tail! never sets the field (KILL 'false before, true after', 'on an initialised system')", file=I, targets=TI,
         old="    gd.initialised = true                                          # :1668",
         new="    gd.initialised = false                                         # :1668"),
    dict(id="INIT2-B2 PL_initialise! has no early return on an initialised system (KILL 'on an initialised system': the arguments stay)", file=I, targets=TI,
         old="    gd.initialised && return true                                   # :1488\n",
         new=""),
    dict(id="INIT2-B3 PL_initialise! answers false on an initialised system (KILL 'on an initialised system')", file=I, targets=TI,
         old="    gd.initialised && return true                                   # :1488\n",
         new="    gd.initialised && return false                                  # :1488\n"),
    dict(id="INIT2-C1 setupProlog builds the database already initialised (KILL 'false before, true after', 'a second database')", file=S, targets=TI,
         old='        false,                                  # initialised: pl-init.c:989',
         new='        true,                                   # initialised: pl-init.c:989'),
    dict(id="INIT2-D1 initPrologFlags! defines agc_margin as the constant 10000 (KILL 'agc_margin is gd.atoms.margin': 4242 and 0)", file=F, targets=TI,
         old='setPrologFlag(gd, "agc_margin", FT_INTEGER, gd.atoms.margin)',
         new='setPrologFlag(gd, "agc_margin", FT_INTEGER, 10000)'),
    dict(id="INIT2-D2 initPrologFlags! defines agc_margin as 0 (KILL 'agc_margin is gd.atoms.margin': 10000; test_prolog_flag_swipl.jl:801)", file=F, targets=TI,
         old='setPrologFlag(gd, "agc_margin", FT_INTEGER, gd.atoms.margin)',
         new='setPrologFlag(gd, "agc_margin", FT_INTEGER, 0)'),
]
