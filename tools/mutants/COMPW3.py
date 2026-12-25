# ORIGINAL: GAP-W3's mutant list on the two pl-comp.c names that have no code (freeVarDefs :631, make_atom_reachable :2317) — no swipl-devel counterpart.
# tools/mutants/COMPW3.py — format of tools/mutants/COMP3B.py (tools/mutate_drive.py's): `id`, `file`, `old` (EXACTLY once in its file), `new`, `targets`.
# TARGETS (D-0238): the row is test/core_lang/test_comp3_swipl.jl (testset c13). The mutated constant `code` is used by every file that compiles a clause; the
# row is mutated to a size that breaks the c13 test `sizeof(LK.code) == sizeof(LK.word)`, and any other file that reads the codes fails too: only c13 is listed, a
# kill there is the verdict of this row.
# NOT LISTED: freeVarDefs has no mutant row: the testset's claim is the absence of leftover state (a negative), and no line of src/pl-comp.jl keeps state between compiles to
# mutate (the only state is the Dict of one compileInfo). NOT RUN: written edit-only; `old` counted exactly once with python3 -I when the list was written.
T = ["test/core_lang/test_comp3_swipl.jl"]
TARGETS = T
MUTANTS = [
    dict(id="COMPW3-1 a VM code word is 32 bits, narrower than a word (KILL: c13, sizeof(LK.code) == sizeof(LK.word))",
         file="src/pl-incl.jl", targets=T,
         old="const code = UInt64\n",
         new="const code = UInt32\n"),
]
