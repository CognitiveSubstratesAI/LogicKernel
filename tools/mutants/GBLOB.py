# ORIGINAL: S13EG's mutant list — no swipl-devel counterpart (the code is pl-alloc.c's `globalBlob` of swipl-devel 18168e629eab).
# tools/mutants/GBLOB.py — the format is tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `targets`. TARGETS: test/core_lang/test_globalblob_swipl.jl (the only file that reads the string bytes). NOTHING WAS RUN when the
# list was written (edit-only step): the verdicts come from the battery.
T = ["test/core_lang/test_globalblob_swipl.jl"]
TARGETS = T
MUTANTS = [
    dict(id='GBLOB-B1 globalBlob: the two guard words are not counted (aimed by the narrow row)', file="src/pl-alloc.jl",
         old='    extra = 2 + lw - 1\n', new='    extra = lw - 1\n', targets=T),
    dict(id='GBLOB-B2 the blob: a character is counted per byte, not per code point (aimed by the latin row)',
         file="src/pl-inline.jl",
         old='        n += (c & 0xc0) != 0x80\n', new='        n += 1\n', targets=T),
    dict(id='GBLOB-B3 the blob: a wide string is counted as a narrow one (aimed by the wide row)', file="src/pl-inline.jl",
         old='    return globalBlob(ld, wide ? (n + 1) * 4 : n + 1)\n', new='    return globalBlob(ld, n + 1)\n', targets=T),
    dict(id='GBLOB-U1 the truncation of the value table keeps the bytes (aimed by the backtracking row)', file="src/pl-inline.jl",
         old='        ld.gblob -= pop!(ld.vblob)\n    end', new='        pop!(ld.vblob)\n    end', targets=T),
    dict(id='GBLOB-G1 a tombstoned entry keeps its bytes (aimed by the collected row)', file="src/pl-gccompact.jl",
         old='            ld.gblob -= ld.vblob[i]             # its blob\'s cells are garbage with its box\n            ld.vblob[i] = 0\n',
         new='', targets=T),
    dict(id='GBLOB-L1 the room ignores the blob cells: no stack_limit error for strings (aimed by the tover row)',
         file="src/pl-gc.jl",
         old='STACK_NALLOC_SLACK - 2 - ld.global_spare - ld.gblob\n', new='STACK_NALLOC_SLACK - 2 - ld.global_spare\n', targets=T),
    dict(id='GBLOB-W1 the call-time check fires while a collection is pending (aimed by the tover row)', file="src/pl-wam.jl",
         old='    if !pendingGcSignal(ld, SIG_GC)\n        if !hasStackSpace(ld, 0)', new='    if true\n        if !hasStackSpace(ld, 0)',
         targets=T),
]
