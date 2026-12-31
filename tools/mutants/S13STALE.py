# ORIGINAL: S13STALE's mutant list — holders of a blob's term outside the stacks (src/pl-gcdriver.jl) and the name of a freed slot (src/pl-inline.jl).
# tools/mutants/S13STALE.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as S13AGC1.py).
# Verdicts: the battery has not run.
GD = 'src/pl-gcdriver.jl'
IN = 'src/pl-inline.jl'
TARGETS = ['test/core_lang/test_s13stale_wb.jl']
MUTANTS = [
    dict(id='S13STALE-1 the current source file is not marked', file=GD,
         old='    f === nothing || _mark_held_blob(f, mark)\n', new=''),
    dict(id='S13STALE-2 the input contexts are not marked', file=GD,
         old='        c === nothing || _mark_held_blob(c, mark)\n', new=''),
    dict(id='S13STALE-3 an old term writes its name on a free slot', file=IN,
         old='atomSymbol(syms, i) === nothing && _atom_in_use(a) && setAtomSymbol!(syms, i, v)',
         new='atomSymbol(syms, i) === nothing && setAtomSymbol!(syms, i, v)'),
    dict(id='S13STALE-4 an atom being released counts as free', file=IN,
         old='    return ATOM_IS_VALID(ref) ||\n           (ref & ATOM_PRE_DESTROY_REFERENCE) == ATOM_PRE_DESTROY_REFERENCE\n',
         new='    return ATOM_IS_VALID(ref)\n'),
]
