# ORIGINAL: S13CQ's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CQ.py: the blob hooks of S13CQ (`compare`, `acquire`, the closure's and the locale's `write`). Format:
# tools/mutate_drive.py's (as S13BD.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Verdicts: written by the battery, not yet run (NOT RUN). Every `old` was counted once by a text count (python3 -I), no Julia.
# TARGETS (audit D-0238): the new file, the standard-order rows (test_compare_cells.jl, test_mutex4.jl), the clause, record,
# stream, zipper and closure rows that reach an `acquire` or a `write` hook.
B = "test/core_lang/test_blobhooks_s13cq.jl"
H = "test/core_lang/test_blobhooks_leftrows17.jl"
W = "test/core_lang/test_wrap_swipl.jl"
CL = "test/db/test_clause_ref_swipl.jl"
TARGETS = [B, H]
MUTANTS = [
    dict(id="S13CQ-1 lookupBlob never calls acquire (KILL the count of the probe type and the locale's reference)",
         file="src/pl-atom.jl", targets=[B, CL],
         old='        _call_acquire(acquire, data === nothing ? a.name : data, a.atom, atoms, ld, unique)\n',
         new='        nothing\n'),
    dict(id="S13CQ-2 compare_primitives_cells never calls the hook (KILL the reversed order of the probe type)",
         file="src/pl-prims.jl", targets=[B],
         old="        if hook !== nothing && type === atomValue(ld.atoms, w2).type\n",
         new="        if false\n"),
    dict(id="S13CQ-3 the answer of the hook is negated (KILL the probe type and the wide atoms)",
         file="src/pl-prims.jl", targets=[B],
         old="            return _sign(_blob_compare(hook, ld, w1, w2))   # SCALAR_TO_CMP(rc, 0)\n",
         new="            return -_sign(_blob_compare(hook, ld, w1, w2))   # SCALAR_TO_CMP(rc, 0)\n"),
    dict(id="S13CQ-4 compareUCSAtom answers the reverse for two code points (KILL the wide atoms' order)",
         file="src/pl-fli.jl", targets=[B],
         old="        c1 != c2 && return c1 < c2 ? CMP_LESS : CMP_GREATER     # SCALAR_TO_CMP(c1, c2)\n",
         new="        c1 != c2 && return c1 < c2 ? CMP_GREATER : CMP_LESS     # SCALAR_TO_CMP(c1, c2)\n"),
    dict(id="S13CQ-5 compareUCSAtom ties are equal (KILL the prefix row: U+01FF before U+01FF a)",
         file="src/pl-fli.jl", targets=[B],
         old="    return _sign(a1.length - a2.length)                         # SCALAR_TO_CMP(a1->length, a2->length)\n",
         new="    return CMP_EQUAL                                            # SCALAR_TO_CMP(a1->length, a2->length)\n"),
    dict(id="S13CQ-6 compareReservedSymbol answers the reverse (KILL the reserved symbols' rows)",
         file="src/pl-ressymbol.jl", targets=[B],
         old="    return _sign(cmp(view(a1.name, 1:(a1.length)), view(a2.name, 1:(a2.length))))\n",
         new="    return -_sign(cmp(view(a1.name, 1:(a1.length)), view(a2.name, 1:(a2.length))))\n"),
    dict(id="S13CQ-7 the closure's `write` slot is not installed (writeBlob's `<#...>`: KILL the raw closure rows)",
         file="src/pl-wrap.jl", targets=[B, W],
         old="    nothing,\n    write_closure,\n    acquire_closure,\n",
         new="    nothing,\n    nothing,\n    acquire_closure,\n"),
    dict(id="S13CQ-8 write_closure puts a space first (a token break upstream does not make: KILL the `=` row)",
         file="src/pl-wrap.jl", targets=[B, W],
         old="    Sfputs(write_closure(gd, closure_of_word(gd, aref)::closure{T}), s)\n",
         new="    Sfputs(\" \" * write_closure(gd, closure_of_word(gd, aref)::closure{T}), s)\n"),
    dict(id="S13CQ-9 acquire_locale_ref takes no reference (KILL the locale row)",
         file="src/os/pl-locale.jl", targets=[B],
         old='    acquireLocale(l)\n',
         new=''),
]
# the baseline runs every file a mutant names (the target rule of tools/mutate_ci.py)
TARGETS = list(dict.fromkeys(TARGETS + [_f for _m in MUTANTS for _f in _m.get("targets", [])]))
