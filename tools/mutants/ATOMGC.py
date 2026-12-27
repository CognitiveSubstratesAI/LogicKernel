# ORIGINAL: ATOMGC's mutant list (the agc_margin flag setter of pl-prologflag.c, swipl-devel 18168e62; S12B: the 13 rows of the margin rules are
# dropped, ATOM3 (rows 74-93) and CLAB2 (B13-B17) hold those definitions; rows in test/core_lang/test_atomgc_swipl.jl), run ONCE, in CI (.github/workflows/mutation.yml;
# locally one mutant under debugging at a time). The format is tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`,
# optional `targets`. A suspicion about a mutant that no row can change is a comment "candidate equivalent: <reason>"; none is declared here.
# TARGETS (D-0238): every test file that runs the mutated code: the flag setter and the default are read by test_atomgc_swipl.jl, the flag files
# (set/push/prolog_flag) and test_gc_stats_swipl.jl (the default of agc_margin).
# The `old` strings were written BEFORE `tools/warm.sh fmt`: re-check them after it.
TARGETS = [
    "test/core_lang/test_atomgc_swipl.jl",
    "test/core_lang/test_set_flag_swipl.jl",
    "test/core_lang/test_push_flag_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
    "test/core_lang/test_gc_stats_swipl.jl",
]
T = TARGETS
F = "src/os/pl-prologflag.jl"
MUTANTS = [
    # ---- pl-prologflag.c set_flag_value, ATOM_agc_margin (src/os/pl-prologflag.jl)
    dict(id="ATOMGC-1 the setter stores margin + 1, aimed by the white-box row gd.atoms.margin == 77",
         file=F, targets=T,
         old='''            gd.atoms.margin = Int(i)
''',
         new='''            gd.atoms.margin = Int(i) + 1
'''),
    dict(id="ATOMGC-2 the setter stores nothing in the atom table (the flag record is still written), aimed by gd.atoms.margin == 77",
         file=F, targets=T,
         old='''            gd.atoms.margin = Int(i)
''',
         new='''            nothing
'''),
    dict(id="ATOMGC-3 a negative margin is stored, no representation error, aimed by ag3 and ag4",
         file=F, targets=T,
         old='''which raises the request at the next atom dropped.
            if i < 0''',
         new='''which raises the request at the next atom dropped.
            if i < -1'''),
    dict(id="ATOMGC-4 margin 0 is refused as a representation error, aimed by ag5",
         file=F, targets=T,
         old='''which raises the request at the next atom dropped.
            if i < 0''',
         new='''which raises the request at the next atom dropped.
            if i <= 0'''),
    dict(id="ATOMGC-5 the flag's default is not the atom table's margin, aimed by ag1 and test_gc_stats gs12",
         file=F, targets=T,
         old='''setPrologFlag(gd, "agc_margin", FT_INTEGER, gd.atoms.margin)''',
         new='''setPrologFlag(gd, "agc_margin", FT_INTEGER, 10001)'''),
]
