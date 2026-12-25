# ORIGINAL: S13AGM1's mutant list — atom GC's marks of the stacks: markAtomsOnGlobalStack, markAtomsOnLocalStack, markAtomsOnStacks
# (the value table and the side values are not read: S13STACKW).
# tools/mutants/S13AGM1.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as S13AGC1.py).
# Verdicts: the battery has not run. No row for `markAtomsFindall(ld)`: its marking is pl-bag.jl's own step (M2).
GD = 'src/pl-gcdriver.jl'
TARGETS = ['test/core_lang/test_s13agm1_swipl.jl']
MUTANTS = [
    dict(id='S13AGM1-G1 global stack: the cell at the top is not scanned', file=GD,
         old='    for current in 1:min(gtop, ', new='    for current in 1:min(gtop - 1, '),
    dict(id='S13AGM1-G2 global stack: the cell above the top is scanned', file=GD,
         old='    for current in 1:min(gtop, ', new='    for current in 1:min(gtop + 1, '),
    dict(id='S13AGM1-G3 global stack: every word is taken for an atom', file=GD,
         old='        w = _scan_word(gstack, current)\n\n        if isAtomW(w)',
         new='        w = _scan_word(gstack, current)\n\n        if true'),
    dict(id='S13AGM1-L1 local stack: nothing above the top is scanned', file=GD,
         old='    lend = (lmax - ltop) % UInt > AGC_LOCAL_MARGIN ? ltop + AGC_LOCAL_MARGIN : lmax',
         new='    lend = ltop'),
    dict(id='S13AGM1-L2 local stack: the scan always goes to its end', file=GD,
         old='    lend = (lmax - ltop) % UInt > AGC_LOCAL_MARGIN ? ltop + AGC_LOCAL_MARGIN : lmax',
         new='    lend = lmax'),
    dict(id='S13AGM1-L3 local stack: the margin passes the end', file=GD,
         old='    lend = (lmax - ltop) % UInt > AGC_LOCAL_MARGIN ? ltop + AGC_LOCAL_MARGIN : lmax',
         new='    lend = ltop + AGC_LOCAL_MARGIN'),
    dict(id='S13AGM1-L4 local stack: the margin has no frame header', file=GD,
         old='const AGC_LOCAL_MARGIN = SIZEOF_LOCALFRAME + MAXARITY',
         new='const AGC_LOCAL_MARGIN = MAXARITY'),
    dict(id='S13AGM1-S1 stacks: the atom being unregistered is not marked', file=GD,
         old='    markAtom(ld.atoms, @atomic ld.atoms_unregistering)', new='    nothing'),
    dict(id='S13AGM1-S2 stacks: the local stack is not marked', file=GD,
         old='    markAtomsOnLocalStack(ld)\n', new=''),
    dict(id='S13AGM1-S3 stacks: the global stack is not marked', file=GD,
         old='    markAtomsOnGlobalStack(ld)\n', new=''),
    dict(id='S13AGM1-S4 stacks: the message queue is not marked', file=GD,
         old='        ld, r -> markAtomsRecord(ld, r::record{T}, a -> markAtom(ld.atoms, a))',
         new='        ld, r -> nothing'),
    dict(id='S13AGM1-S5 stacks: a finished thread is marked', file=GD,
         old='    if (@atomic ld.magic) == 0  ', new='    if false  '),
    dict(id='S13AGM1-S6 stacks: a collection of the stacks is not refused', file=GD,
         old='    @assert !ld.gc.status.active  ', new='    nothing  '),
]
