# ORIGINAL: S13UPTEST2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/UPTEST2.py - clause GC started by registerDirtyDefinition! (src/pl-proc.jl) in a loop of asserta/1 and abolish/1.
# Format: as UPTD.py. UNTESTED: nothing was run.
# TARGETS (D-0238): the new file and the test of the trigger's decision (tools/mutants/CGC1.py covers the decision itself).
T1 = "test/db/test_uptest2_swipl.jl"
TL = [T1, "test/core_lang/test_cgc_consider_swipl.jl"]
TARGETS = TL
P = "src/pl-proc.jl"
MUTANTS = [
    dict(id="UPTEST2-1 clause GC is never asked for (KILL: t_abolish, t_again)", file=P, targets=TL,
         old="""        considerClauseGC!(gd, ld)
        signalGCThread(ld, SIG_CLAUSE_GC)
""", new="""        considerClauseGC!(gd, ld)
        nothing
"""),
    dict(id="UPTEST2-2 a space factor of 0 does not switch the first arm off (KILL: t_no_cgc)", file=P, targets=TL,
         old="    if gd.clauses_cgc_space_factor > 0\n",
         new="    if gd.clauses_cgc_space_factor >= 0\n"),
]
