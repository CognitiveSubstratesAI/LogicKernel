# ORIGINAL: S13DIVSEM's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVSEM.py — the mutation battery of S13DIVSEM (packages/semweb: the debug support). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13divsem_debug_swipl.jl"]
TARGETS = T + ["test/library/test_s13rdf15_wb.jl", "test/library/test_s13rdf13_wb.jl", "test/library/test_s13rdf29_wb.jl"]
D = "packages/semweb/debug.jl"
R = "packages/semweb/rdf_db.jl"

MUTANTS = [
    dict(id="DIVSEM-1 a type prints as a language", file=D, targets=T,
         old='                ld, "%s^^\\"%s\\"", _rdf_atom_chars(ld, lit.string),\n',
         new='                ld, "%s@\\"%s\\"", _rdf_atom_chars(ld, lit.string),\n'),
    dict(id="DIVSEM-2 the length of a text with a zero is not shown", file=D, targets=T,
         old='if length(s) == text.length', new='if length(s) <= text.length'),
    dict(id="DIVSEM-3 the line is not shown", file=D, targets=T,
         old='if t.line == NO_LINE', new='if t.line != NO_LINE'),
    dict(id="DIVSEM-4 the locked atoms are not flagged", file=D, targets=T,
         old='" LD" : " L"', new='" LD" : ""'),
    dict(id="DIVSEM-5 the matrix is transposed", file=D, targets=T,
         old='testbit(m, x, y) ? "X"', new='testbit(m, y, x) ? "X"'),
    dict(id="DIVSEM-6 a dead matrix is left out", file=D, targets=T,
         old='if all || alive', new='if alive'),
    dict(id="DIVSEM-7 the references are off by one", file=D, targets=T,
         old='    if count != refs\n', new='    if count + 1 != refs\n'),
    dict(id="DIVSEM-8 a literal nobody holds is no failure", file=D, targets=T,
         old='    refs = -1\n', new='    refs = 0\n'),
    dict(id="DIVSEM-9 a level that is no integer is taken as 0", file=D, targets=T,
         old='    level === nothing && return FFALSE\n', new='    level === nothing && (level = 0)\n'),
    dict(id="DIVSEM-10 the second alternative hash is the first cloud's", file=R, targets=TARGETS,
         old='            new_hashes[oldc + 1] = c2.hash\n', new='            new_hashes[oldc + 1] = c1.hash\n'),
    dict(id="DIVSEM-11 the name of a predicate is its identity", file=R, targets=TARGETS,
         old='    p.name != 0 && return String(_rdf_atom_chars(ld, p.name))\n', new='')
]
