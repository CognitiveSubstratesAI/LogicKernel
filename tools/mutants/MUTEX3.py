# ORIGINAL: MUTEX3's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/MUTEX3.py - the mutation battery of the one call MUTEX3 added: `initMutexRef(atoms)` in `setupProlog` (src/pl-setup.jl), the
# registration of the mutex blob type right after `do_init_atoms!` and before `initDBRef!` (upstream: pl-atom.c:2070 -> initPrologThreads ->
# initMutexes -> initMutexRef, pl-mutex.c:749, then pl-setup.c:146 initDBRef).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. KILL names the testsets of test/core_lang/test_mutex3.jl (r01..r04) EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): every test file that pins or reads the rank of a non-text blob type of a fresh database: the rank chain files
# (clause and record references, test_wrap_swipl, test_trie_preds_swipl), the fresh atom table (test_atom_table: `nontext_rank`), the files
# that compare blobs (test_blob, test_compare_swipl) and the mutex files (test_mutex1, THR-T12, THR-T13).
# NOT MUTATED: a call placed BEFORE `do_init_atoms!` (the atom table does not exist yet: a Julia error at every database, a "noload" style
# verdict, not a kill); the loops and lock waits of pl-mutex.jl (none touched by this step).
T = ["test/core_lang/test_mutex3.jl"]
TARGETS = T + [
    "test/core_lang/test_mutex1.jl",
    "test/core_lang/test_thr_t12_class_a_swipl.jl",
    "test/core_lang/test_thr_t13_class_a_swipl.jl",
    "test/core_lang/test_blob.jl",
    "test/core_lang/test_compare_swipl.jl",
    "test/core_lang/test_atom_table.jl",
    "test/core_lang/test_wrap_swipl.jl",
    "test/core_lang/test_trie_preds_swipl.jl",
    "test/db/test_clause_ref_swipl.jl",
    "test/db/test_record_swipl.jl",
]
S = "src/pl-setup.jl"

CALL = "    initMutexRef(atoms)                        # initMutexRef (pl-mutex.c:134-138)\n"
# MUTEX4 put the message-queue registration (a comment of 4 lines and one call) between the mutex call and `syms`, and the zipper registration
# (two lines) between initTries! and initUndo!: the olds below read them as part of SYMS and TRIES so every row still matches once.
MQ = (
    "    # MUTEX4: initPrologThreads goes on to initMessageQueues (pl-thread.c:1058, :5543-5548): message_queue, then thread, right after mutex and\n"
    "    # before record (pl-dbref.c:306), so the C ranks are mutex -1, message_queue -2, thread -3, record -4, clause -5, trie -6, zipper -7, undo -8,\n"
    "    # closure -9, then the stream type at its first stream (initIO, pl-file.c:547); swipl 10.1.20 sorts stream < zipper < trie < clause < record\n"
    "    # < thread < message_queue < mutex.\n"
    "    initMessageQueues(atoms)                   # initMessageQueues (pl-thread.c:5543-5548)\n"
)
ZIP = (
    "    initZip!(atoms)                            # initZip (setup:150): the zipper blob type (MUTEX4); makes the atom `zipper`, as PL_new_atom does\n"
    "    setAtomSymbol!(\n"
    "        syms,\n"
    "        indexAtom(_blob_registration(atoms, zipper_blob).atom_name),\n"
    "        mk_sym(T, :zipper)\n"
    "    )   # the symbol of the atom initZip made (as the built-ins')\n"
)
SYMS = MQ + (
    "    syms = atom_symbols{T}()                   # (the atoms' symbols: filled as words are made)\n"
    "    registerBuiltinAtomSymbols!(atoms, syms)   # (the built-in atoms' symbols: upstream's a->name, pl-atom.c:1977)\n"
    "    functors = initFunctors!(functors_t(atoms))    # initFunctors (after the atoms, as upstream's)\n"
    '    # initForeign (setup:120): the blob type `ucs_text`, so a database that made no wide atom yet can read one from a .qlf file (pl-qlf.c\n'
    "    # getBlobType). Upstream's initForeign reaches initAtoms through PL_new_atom, so the type comes after reserved_symbol and before record.\n"
    '    initForeign(atoms)\n'
    '    setAtomSymbol!(\n'
    '        syms,\n'
    '        indexAtom(_blob_registration(atoms, ucs_atom).atom_name),\n'
    '        mk_sym(T, :ucs_text)\n'
    "    )   # the symbol of the atom initForeign made (as the built-ins')\n"
)
DBREF = "    initDBRef!(atoms)                          # initDBRef (setup:146): the clause blob type (D1)\n"
TRIES = "    initTries!(atoms)                          # initTries (setup:149): the trie blob type (TAB1 TR1)\n" + ZIP
UNDO = "    initUndo!(atoms)                           # initUndo (setup:151): the undo blob type (TX1e)\n"
WRAP = "    initWrap!(atoms)                           # initWrap (setup:152): the closure blob type (TAB1-min)\n"


def m(i, old, new, equivalent=None):
    d = dict(id=i, file=S, targets=TARGETS, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    m("MUTEX3-call-dropped (KILL r01, r03, r04: initMutexes registers it later, after closure, so its rank is below them)",
      CALL, ""),
    m("MUTEX3-call-after-dbref (KILL r01, r03: record and clause rank above mutex)",
      CALL + SYMS + DBREF, SYMS + DBREF + CALL),
    m("MUTEX3-call-after-tries (KILL r01, r03: the trie type ranks above mutex)",
      CALL + SYMS + DBREF + TRIES, SYMS + DBREF + TRIES + CALL),
    m("MUTEX3-call-after-undo (KILL r01, r03: the undo type ranks above mutex)",
      CALL + SYMS + DBREF + TRIES + UNDO, SYMS + DBREF + TRIES + UNDO + CALL),
    m("MUTEX3-call-after-wrap (KILL r01, r03: the closure type ranks above mutex)",
      CALL + SYMS + DBREF + TRIES + UNDO + WRAP, SYMS + DBREF + TRIES + UNDO + WRAP + CALL),
    m("MUTEX3-call-between-record-and-clause (KILL r01: mutex sits between record and clause)",
      CALL + SYMS + DBREF, SYMS + "    PL_register_blob_type(atoms, record_blob, builtin_atom(\"record\"))\n"
      + CALL + "    PL_register_blob_type(atoms, clause_blob, builtin_atom(\"clause\"))\n"),
    m("MUTEX3-call-registers-no-name-atom (EQUIVALENT: lookupAtom of the type's name finds the built-in `mutex` atom)",
      CALL, "    PL_register_blob_type(atoms, mutex_blob)\n",
      equivalent="src/pl-atom.jl:2359-2361 (PL_register_blob_type): a type given no name atom gets `lookupAtom(atoms, codeunits(type.name))`, and the text `mutex` is the built-in atom `builtin_atom(\"mutex\")` (the registerBuiltinAtoms table), so the same word is stored"),
]
