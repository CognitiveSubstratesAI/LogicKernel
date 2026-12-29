# ORIGINAL: COMPGAP1's mutant list (forAtomsInCodes, forAtomsInClause) - a test tool with no twin in swipl-devel.
# tools/mutants/COMPGAP1.py - the mutation battery of COMPGAP1/2 (pl-comp.c forAtomsInCodes and forAtomsInClause, src/pl-comp.jl before
# `skipArgs`), run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once),
# `new`, optional `equivalent` and `targets`. Killed by test/compile/test_foratoms.jl (rows r01-r14 = swipl's atoms, and the hand-built groups H1-H7;
# each id names the rows that aim at it). UNTESTED, nothing compiled: verdicts are the battery's. Every `old` was checked to occur exactly once in
# src/pl-comp.jl at the lane's wip/compgap1 head (a text count, no Julia).
# NOT MUTATED, by design: the loop condition `while PC.pc < ep` and `PC = stepPC(PC)` (a mutant of either can loop without end or read past the
# code); the walk's bound is attacked through `ep` (COMPGAP1-19, -20). The loop is finite for every mutant here: each branch only changes what
# func is called with, or how far the walk goes, and stepPC always advances.
# TARGETS (audit D-0238): the function has no caller (upstream's callers are atom-GC bookkeeping, no code yet), so the new test file is the only
# one that reaches it; the manifest rows are static analysis (types), not behaviour.
T = ["test/compile/test_foratoms.jl"]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
P = "src/pl-comp.jl"
# SYNC: 10.1.21: every `CA1_DATA` operand is visited, by one test: rows 1-10, 15, 17, 21 and 22 were written again for it (11-14, 16, 18, 23, 24 went).
MUTANTS = [
    dict(id='COMPGAP1-1 no packed operand is read as one (KILL r01 r05 r10 r11, H1, H5 H_ATOM and B_ATOM)', file=P, targets=T,
         old='(c == H_ATOM || c == B_ATOM || c == L_ATOM) && return atom_operand_word(v)',
         new='false && return atom_operand_word(v)'),
    dict(id='COMPGAP1-2 a head atom is read as a literal index (KILL r01 r11, H1, H2)', file=P, targets=T,
         old='(c == H_ATOM || c == B_ATOM || c == L_ATOM) && return atom_operand_word(v)',
         new='(c == B_ATOM || c == L_ATOM) && return atom_operand_word(v)'),
    dict(id='COMPGAP1-3 a body atom is read as a literal index (KILL r05 r10 r11, H1)', file=P, targets=T,
         old='(c == H_ATOM || c == B_ATOM || c == L_ATOM) && return atom_operand_word(v)',
         new='(c == H_ATOM || c == L_ATOM) && return atom_operand_word(v)'),
    dict(id='COMPGAP1-4 the atom of an L_ATOM is read as a literal index (KILL r05, the L_ATOM row)', file=P, targets=T,
         old='(c == H_ATOM || c == B_ATOM || c == L_ATOM) && return atom_operand_word(v)',
         new='(c == H_ATOM || c == B_ATOM) && return atom_operand_word(v)'),
    dict(id='COMPGAP1-5 an opaque literal (atom index 0) reaches func as word 0 (KILL H2, H4b)', file=P, targets=T,
         old='w != 0 && !func(w) && return false',
         new='!func(w) && return false'),
    dict(id='COMPGAP1-6 only an opaque literal reaches func (KILL r01, H1, H2)', file=P, targets=T,
         old='w != 0 && !func(w) && return false',
         new='w == 0 && !func(w) && return false'),
    dict(id='COMPGAP1-7 the operand is read one word late (KILL r01 r05, H1)', file=P, targets=T,
         old='w = _data_operand_atom(gd, c, PC.codes[PC.pc + an], PC.literals, ld)',
         new='w = _data_operand_atom(gd, c, PC.codes[PC.pc + an + 1], PC.literals, ld)'),
    dict(id='COMPGAP1-8 the first operand is read, whatever its place (KILL r06 r07 r08, H3, H4)', file=P, targets=T,
         old='w = _data_operand_atom(gd, c, PC.codes[PC.pc + an], PC.literals, ld)',
         new='w = _data_operand_atom(gd, c, PC.codes[PC.pc + 1], PC.literals, ld)'),
    dict(id='COMPGAP1-9 a literal that is no symbol reaches the atom table (KILL r09, H3)', file=P, targets=T,
         old='    return if kind(lit) === SYM\n',
         new='    return if true\n'),
    dict(id='COMPGAP1-10 only a literal that is no symbol reaches func (KILL r06 r07 r08, H3)', file=P, targets=T,
         old='    return if kind(lit) === SYM\n',
         new='    return if kind(lit) !== SYM\n'),
    dict(id='COMPGAP1-15 a trie operand is read as a literal index (KILL r12 r13 r14, H4, H5)', file=P, targets=T,
         old='(c == T_ATOM || c == T_TRY_ATOM) && return _trie_atom_word(v)',
         new='false && return _trie_atom_word(v)'),
    dict(id='COMPGAP1-17 the operand of T_TRY_ATOM is read as a literal index (KILL r12 r13, H4)', file=P, targets=T,
         old='(c == T_ATOM || c == T_TRY_ATOM) && return _trie_atom_word(v)',
         new='(c == T_ATOM) && return _trie_atom_word(v)'),
    dict(id='COMPGAP1-21 a false from func does not stop the walk (KILL H5)', file=P, targets=T,
         old='w != 0 && !func(w) && return false',
         new='w != 0 && !func(w) && nothing'),
    dict(id='COMPGAP1-22 no CA1_DATA operand is visited (KILL every row)', file=P, targets=T,
         old='if at == CA1_DATA\n                w = _data',
         new='if false\n                w = _data'),
    dict(id="COMPGAP1-19 the walk takes one word more than size (KILL H6, H5 sizes)", file=P, targets=T,
         old="ep = PC.pc + size",
         new="ep = PC.pc + size + 1"),
    dict(id="COMPGAP1-20 the walk takes one word less than size (KILL H6, H7)", file=P, targets=T,
         old="ep = PC.pc + size",
         new="ep = PC.pc + size - 1"),
    dict(id="COMPGAP1-25 the walk answers false when every call answered true (KILL r01-r14 results, H1 H6)", file=P, targets=T,
         old="    return true\nend\n\n# PORT: pl-comp.c forAtomsInCodes",
         new="    return false\nend\n\n# PORT: pl-comp.c forAtomsInCodes"),
    dict(id="COMPGAP1-26 forAtomsInClause walks two words short: an atom in the last instruction is lost (KILL H7)", file=P, targets=T,
         old="forAtomsInCodes(func, gd, Code(clause, 1), length(clause.codes), ld)",
         new="forAtomsInCodes(func, gd, Code(clause, 1), length(clause.codes) - 2, ld)"),
    dict(id="COMPGAP1-27 forAtomsInClause walks no word (KILL r01-r14 atom lists, H7)", file=P, targets=T,
         old="forAtomsInCodes(func, gd, Code(clause, 1), length(clause.codes), ld)",
         new="forAtomsInCodes(func, gd, Code(clause, 1), 0, ld)"),
    dict(id="COMPGAP1-28 forAtomsInClause starts at the second code word (KILL r01-r14, H7)", file=P, targets=T,
         old="forAtomsInCodes(func, gd, Code(clause, 1), length(clause.codes), ld)",
         new="forAtomsInCodes(func, gd, Code(clause, 2), length(clause.codes), ld)"),
    dict(id="COMPGAP1-29 forAtomsInClause walks one word short (EQUIVALENT)", file=P, targets=T,
         old="forAtomsInCodes(func, gd, Code(clause, 1), length(clause.codes), ld)",
         new="forAtomsInCodes(func, gd, Code(clause, 1), length(clause.codes) - 1, ld)",
         equivalent="src/pl-comp.jl:6041,6043 - `size` counts words but the loop tests where an instruction STARTS (`PC.pc < ep`, ep = 1 + size); every atom-bearing instruction (H_ATOM, B_ATOM, B_EQ_VC, B_UNIFY_FC, B_UNIFY_VC, T_ATOM, T_TRY_ATOM) has at least one operand, so it starts at most at length(codes) - 1 < ep, and the instruction at length(codes) alone (a one-word I_EXIT*/T_* with no operand) names no atom; H7 pins this (size - 1 still visits the last atom, size - 2 does not)"),
]
