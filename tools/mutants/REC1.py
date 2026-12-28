# ORIGINAL: REC1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/REC1.py - the mutation battery of unallocRecordList, free_recordlist_symbol, unallocRecordRef and scanAtomsRecord
# (pl-rec.c: src/pl-rec.jl; release_record's call in src/pl-dbref.jl; R_NOLOCK in src/pl-incl.jl). Format: tools/mutate_drive.py's:
# `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant no test can tell from the original.
# KILL names the testsets of test/core_lang/test_rec1_swipl.jl EXPECTED to fail: nothing was compiled or run, the verdicts are the
# battery's. Every `old` was counted to occur exactly once in its file.
# TARGETS (audit D-0238): the mutated code has no caller in the kernel (no PL_cleanup, no atom GC), so the REC1 file runs it; the
# recorded database's own rows (test/db/test_record_swipl.jl) run release_record's neighbours (freeRecordRef, the lists).
T = ["test/core_lang/test_rec1_swipl.jl"]
TARGETS = T + ["test/db/test_record_swipl.jl"]
F = "src/pl-rec.jl"


def m(i, old, new, targets=TARGETS, equivalent=None, file=F):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


NOLOCK = "        set(r, R_NOLOCK)                                     # set(r->record, R_NOLOCK)\n"
NEXT = "        n = r.next                                              # n = r->next\n"
FIRST = "    r = rl.firstRecord                                          # for(r = rl->firstRecord; r; r=n)\n"
WHILE = "    while r !== nothing\n" + NEXT
FREE = "        freeRecordRef(r)\n        r = n\n"
ARITY = "            work += arityFunctor(ld.functors, fdef)             # work += arityFunctor(fdef)\n"
SKIP_END = "    b.data += 1\n    return nothing\nend\n\n# PORT: pl-rec.c skipLong\n"

MUTANTS = [
    m("REC1-unalloc-nolock-missing (KILL unallocRecordList: every reference freed)", NOLOCK, "        nothing\n"),
    m("REC1-unalloc-flags-assigned (KILL unallocRecordList: R_DBREF and R_ERASED kept)",
      NOLOCK, NOLOCK.replace("|= R_NOLOCK", "= R_NOLOCK")),
    m("REC1-unalloc-wrong-flag (KILL unallocRecordList: every reference freed)",
      NOLOCK, NOLOCK.replace("R_NOLOCK", "R_DBREF", 1)),
    m("REC1-unalloc-not-freed (KILL unallocRecordList: every reference freed)", '        freeRecordRef(gd, r)\n        r = n\n', "        r = n\n"),
    m("REC1-unalloc-start-last (KILL unallocRecordList: every reference freed)",
      FIRST, FIRST.replace("firstRecord", "lastRecord", 1)),
    m("REC1-unalloc-next-is-prev (KILL unallocRecordList: every reference freed)",
      NEXT, NEXT.replace("r.next", "r.prev", 1)),
    m("REC1-unalloc-if-for-while (KILL unallocRecordList: every reference freed)",
      WHILE, "    if r !== nothing\n" + NEXT),
    m("REC1-unalloc-returns-list (KILL unallocRecordList: `=== nothing`, the ::Nothing return type)",
      "    return nothing\nend\n\n# PORT: pl-rec.c free_recordlist_symbol\n",
      "    return rl\nend\n\n# PORT: pl-rec.c free_recordlist_symbol\n"),
    m("REC1-symbol-no-free (KILL free_recordlist_symbol: the table's free_symbol)",
      '    unallocRecordList(gd, l)\n    return nothing\nend', "    return nothing\nend"),
    m("REC1-ref-drops-record (KILL unallocRecordRef: nothing freed, nothing changed)",
      "function unallocRecordRef(r::RecordRef{T})::Nothing where {T}\n    return nothing\n",
      "function unallocRecordRef(r::RecordRef{T})::Nothing where {T}\n    r.record = nothing\n    return nothing\n"),
    m("REC1-ref-clears-flags (KILL unallocRecordRef: nothing freed, nothing changed)",
      "function unallocRecordRef(r::RecordRef{T})::Nothing where {T}\n    return nothing\n",
      "function unallocRecordRef(r::RecordRef{T})::Nothing where {T}\n    r.flags = UInt32(0)\n    return nothing\n"),
    m("REC1-ref-unlinks (KILL unallocRecordRef: nothing freed, nothing changed)",
      "function unallocRecordRef(r::RecordRef{T})::Nothing where {T}\n    return nothing\n",
      "function unallocRecordRef(r::RecordRef{T})::Nothing where {T}\n    r.next = nothing\n    return nothing\n"),
    m("REC1-release-else-not-called",
      "    else\n        unallocRecordRef(ref)                                   # else unallocRecordRef(ref->record)\n",
      "    else\n        nothing\n",
      equivalent="src/pl-dbref.jl:release_record: `unallocRecordRef` frees nothing (Julia's GC, src/pl-rec.jl), so the call has no effect for a test to read",
      file="src/pl-dbref.jl"),
    m("REC1-release-branch-swapped (KILL unallocRecordRef: release_record's two branches)",
      "    if ref.record !== nothing                                   # if ( ref->record->record )\n",
      "    if ref.record === nothing                                   # if ( ref->record->record )\n",
      file="src/pl-dbref.jl"),
    m("REC1-nolock-value-dbref (KILL unallocRecordList: R_NOLOCK is 0x08, apart from R_DBREF and R_ERASED)",
      "const R_NOLOCK = UInt32(0x0008)", "const R_NOLOCK = UInt32(0x0010)", file="src/pl-incl.jl"),
    m("REC1-scan-cycle-unhandled (KILL scanAtomsRecord: hand-made code, a cyclic term)",
      "        if tag == PL_TYPE_VARIABLE || tag == PL_REC_CYCLE\n",
      "        if tag == PL_TYPE_VARIABLE\n"),
    m("REC1-scan-var-no-skip (KILL scanAtomsRecord: hand-made code, the multi-byte sizes)",
      "        if tag == PL_TYPE_VARIABLE || tag == PL_REC_CYCLE\n            skipSizeInt(code, b)\n",
      "        if tag == PL_TYPE_VARIABLE || tag == PL_REC_CYCLE\n            nothing\n"),
    m("REC1-scan-allocvar-no-work (KILL scanAtomsRecord: hand-made code, a root attributed variable)",
      "        elseif tag == PL_REC_ALLOCVAR\n            work += 1\n",
      "        elseif tag == PL_REC_ALLOCVAR\n            work += 0\n"),
    m("REC1-scan-attvar-no-work (KILL scanAtomsRecord: hand-made code, an attributed variable)",
      "            skipSizeInt(code, b)\n            work += 1\n        elseif tag == PL_TYPE_NIL\n",
      "            skipSizeInt(code, b)\n            work += 0\n        elseif tag == PL_TYPE_NIL\n"),
    m("REC1-scan-attvar-no-skip (KILL scanAtomsRecord: hand-made code, an attributed variable)",
      "        elseif tag == PL_TYPE_ATTVAR\n            skipSizeInt(code, b)\n",
      "        elseif tag == PL_TYPE_ATTVAR\n            nothing\n"),
    m("REC1-scan-nil-not-called (KILL scanAtomsRecord: hand-made code, `[]` in the list)",
      '            func(ATOM_nil)                                      # (*func)(ATOM_nil)\n', "            nothing\n"),
    m("REC1-scan-atom-not-called (KILL scanAtomsRecord: hand-made code, the order of the atoms)",
      "            func(fetchWord(code, b))                            # (*func)(word2atom(fetchWord(b)))\n",
      "            fetchWord(code, b)\n"),
    m("REC1-scan-atom-zero (KILL scanAtomsRecord: hand-made code, the order of the atoms)",
      "            func(fetchWord(code, b))                            # (*func)(word2atom(fetchWord(b)))\n",
      "            fetchWord(code, b); func(LK_ZERO)\n".replace("LK_ZERO", "word(0)")),
    m("REC1-scan-integer-no-skip (KILL scanAtomsRecord: hand-made code, integers of 1, 2 and 8 bytes)",
      '        elseif tag == PL_TYPE_TAGGED_INTEGER || tag == PL_TYPE_PTRINT ||\n            tag == PL_TYPE_INTEGER\n            skipLong(code, b)\n',
      '        elseif tag == PL_TYPE_TAGGED_INTEGER || tag == PL_TYPE_PTRINT ||\n            tag == PL_TYPE_INTEGER\n            nothing\n'),
    m("REC1-scan-value-no-skip (KILL scanAtomsRecord: hand-made code, an indirect, records with values)",
      "            skipSizeInt(code, b)\n        elseif tag == PL_TYPE_COMPOUND\n",
      "            nothing\n        elseif tag == PL_TYPE_COMPOUND\n"),
    m("REC1-scan-compound-arity-one (KILL scanAtomsRecord: hand-made code, a compound of arity 3)",
      ARITY, "            work += 1\n"),
    m("REC1-scan-compound-arity-minus (KILL scanAtomsRecord: hand-made code, a compound of arity 3)",
      ARITY, ARITY.replace("fdef)  ", "fdef) - 1  ", 1)),
    m("REC1-scan-compound-no-fetch (KILL scanAtomsRecord: hand-made code, the functor word is skipped)",
      "            fdef = fetchWord(code, b)\n            ffunc === nothing",
      "            fdef = ld.functor_dot2\n            ffunc === nothing"),
    m("REC1-scan-cons-one (KILL scanAtomsRecord: hand-made code, list cells)",
      "        elseif tag == PL_TYPE_CONS\n            work += 2\n", "        elseif tag == PL_TYPE_CONS\n            work += 1\n"),
    m("REC1-scan-cons-three (KILL scanAtomsRecord: hand-made code, list cells)",
      "        elseif tag == PL_TYPE_CONS\n            work += 2\n", "        elseif tag == PL_TYPE_CONS\n            work += 3\n"),
    m("REC1-scan-work-step-two (KILL scanAtomsRecord: hand-made code, nested compounds)",
      "        work -= 1\n    end\n    @assert b.data", "        work -= 2\n    end\n    @assert b.data"),
    m("REC1-scan-stop-early (KILL scanAtomsRecord: hand-made code, a compound's arguments)",
      "        work == 0 && break                                      # while ( work-- )\n",
      "        work <= 1 && break                                      # while ( work-- )\n"),
    m("REC1-scan-stop-never-negative",
      "        work == 0 && break                                      # while ( work-- )\n",
      "        work <= 0 && break                                      # while ( work-- )\n",
      equivalent="src/pl-rec.jl:scanAtomsRecord: `work` starts at 0, only grows, and falls by one only after the test `work == 0` failed, so it is never negative and `<= 0` is `== 0`"),
    m("REC1-scan-no-end-assert (KILL scanAtomsRecord: hand-made code, a byte past the term)",
      "    @assert b.data == length(code) + 1                          # assert(ci.data == addPointer(record, record->size))\n",
      "    nothing\n"),
    m("REC1-scan-start-second-byte (KILL scanAtomsRecord: hand-made code, a single cell)",
      "    b = copy_info(1, Int[], 0, 0)                               # ci.base = ci.data = dataRecord(record)\n",
      "    b = copy_info(2, Int[], 0, 0)                               # ci.base = ci.data = dataRecord(record)\n"),
    m("REC1-scan-unknown-opcode-silent (KILL scanAtomsRecord: hand-made code, an opcode the kernel does not write)",
      "            error(\"scanAtomsRecord: opcode $tag\")               # assert(0)\n", "            nothing\n"),
    m("REC1-skipsize-if-for-while (KILL skipSizeInt: a size of three bytes)",
      "    while (code[b.data] & 0x80) != 0                            # while( b->data[0] & 0x80 )\n",
      "    if (code[b.data] & 0x80) != 0                               # while( b->data[0] & 0x80 )\n"),
    m("REC1-skipsize-last-byte-kept (KILL skipSizeInt: the last byte of the size is skipped too)",
      SKIP_END, SKIP_END.replace("    b.data += 1\n    return", "    return", 1)),
    m("REC1-skiplong-count-only (KILL skipLong: the bytes after the count are skipped)",
      "    b.data += Int(code[b.data]) + 1                             # b->data += b->data[0] + 1\n",
      "    b.data += 1                                                 # b->data += b->data[0] + 1\n"),
    m("REC1-skiplong-count-off-by-one (KILL skipLong: integers of 1, 2 and 8 bytes)",
      "    b.data += Int(code[b.data]) + 1                             # b->data += b->data[0] + 1\n",
      "    b.data += Int(code[b.data])                                 # b->data += b->data[0] + 1\n"),
]
