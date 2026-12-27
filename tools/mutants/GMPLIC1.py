# ORIGINAL: GMPLIC1's mutant list — no swipl-devel counterpart (the code is pl-gmp.c's `initGMP` of swipl-devel 18168e629eab, src/pl-gmp.jl `initGMP!`,
# its call in src/pl-init.jl `PL_initialise_tail!` (pl-init.c:1667-1668), and the field `gmp_initialised` of src/pl-global.jl / src/pl-setup.jl).
# tools/mutants/GMPLIC1.py — the mutation battery of GMPLIC1, run ONCE, in CI (.github/workflows/mutation.yml). The format is
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# TARGETS (D-0238): every file that exercises the mutated code: test/core_lang/test_gmplic1.jl (the rows), test/core_lang/test_firstboot_swipl.jl (the other
# caller of `PL_initialise!`, so of the new call in `PL_initialise_tail!`: a mutant that breaks the start-up shows there) and test/db/test_gd_template.jl (the
# template copy walks every field of `PL_global_data`, the new one included). No other file starts a database through `PL_initialise!`.
# Each `old` is counted EXACTLY once in its file (python3 -I, src.count(old) == 1) when the list was written; every row differs from its `old`; the ids are
# unique. Rows: I* the body of initGMP! (the guard, the flag, the two strings, their order), C* the call in PL_initialise_tail!, F* the start value of the flag.
# NOTHING WAS RUN when the list was written (edit-only step): the verdicts come from the battery.
T = [
    "test/core_lang/test_gmplic1.jl",
    "test/core_lang/test_firstboot_swipl.jl",
    "test/db/test_gd_template.jl",
]
GM = "src/pl-gmp.jl"
IN = "src/pl-init.jl"
ST = "src/pl-setup.jl"
TARGETS = T
MUTANTS = [
    dict(id='GMPLIC1-I1 initGMP!: the guard is always taken (aimed by the double-call row: three entries)', file=GM,
         old='    if !gd.gmp_initialised                                  # if ( !GD->gmp.initialised )\n',
         new='    if true                                                 # if ( !GD->gmp.initialised )\n',
         targets=T),
    dict(id='GMPLIC1-I2 initGMP!: the guard is the flag itself, never taken on a fresh database (aimed by the probe row)', file=GM,
         old='    if !gd.gmp_initialised                                  # if ( !GD->gmp.initialised )\n',
         new='    if gd.gmp_initialised                                   # if ( !GD->gmp.initialised )\n',
         targets=T),
    dict(id='GMPLIC1-I3 initGMP!: the flag is cleared where it is set (aimed by the flag-after-start row and the double-call row)', file=GM,
         old='        gd.gmp_initialised = true                           # GD->gmp.initialised = true\n',
         new='        gd.gmp_initialised = false                          # GD->gmp.initialised = true\n',
         targets=T),
    dict(id='GMPLIC1-I4 initGMP!: the flag is not set (aimed by the flag-after-start row and the double-call row)', file=GM,
         old='        gd.gmp_initialised = true                           # GD->gmp.initialised = true\n',
         new='        nothing                                             # GD->gmp.initialised = true\n',
         targets=T),
    dict(id='GMPLIC1-I5 initGMP!: the license of GMP 3 to 5 (lgplv3) instead of the pin\'s (aimed by the probe row)', file=GM,
         old='        PL_license(gd, ld, "lgplv2+", "libgmp")             # PL_license("lgplv2+", "libgmp")\n',
         new='        PL_license(gd, ld, "lgplv3", "libgmp")              # PL_license("lgplv2+", "libgmp")\n',
         targets=T),
    dict(id='GMPLIC1-I6 initGMP!: the module id is another name (aimed by the probe row, which selects `X-libgmp`)', file=GM,
         old='        PL_license(gd, ld, "lgplv2+", "libgmp")             # PL_license("lgplv2+", "libgmp")\n',
         new='        PL_license(gd, ld, "lgplv2+", "libgmpx")            # PL_license("lgplv2+", "libgmp")\n',
         targets=T),
    dict(id='GMPLIC1-I7 initGMP!: the license and module arguments are swapped (aimed by the probe row)', file=GM,
         old='        PL_license(gd, ld, "lgplv2+", "libgmp")             # PL_license("lgplv2+", "libgmp")\n',
         new='        PL_license(gd, ld, "libgmp", "lgplv2+")             # PL_license("lgplv2+", "libgmp")\n',
         targets=T),
    dict(id='GMPLIC1-I8 initGMP!: no license is registered (aimed by the probe row)', file=GM,
         old='        PL_license(gd, ld, "lgplv2+", "libgmp")             # PL_license("lgplv2+", "libgmp")\n',
         new='        nothing                                             # PL_license("lgplv2+", "libgmp")\n',
         targets=T),
    dict(id='GMPLIC1-C1 PL_initialise_tail!: initGMP! is not called (aimed by the probe row)', file=IN,
         old='    initGMP!(gd, ld)                                               # the replay',
         new='    nothing                                                        # the replay',
         targets=T),
    dict(id='GMPLIC1-F1 setupProlog: the flag starts true, so a fresh database never registers (aimed by the fresh-database row and the probe row)', file=ST,
         old='        false,                                  # gmp_initialised: `initGMP!` has not run (GMPLIC1)\n',
         new='        true,                                   # gmp_initialised: `initGMP!` has not run (GMPLIC1)\n',
         targets=T),
]
