# ORIGINAL: MUTEX4's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/MUTEX4.py - the mutation battery of the registrations MUTEX4 added: `initMessageQueues` (src/pl-thread.jl: the message_queue
# and thread blob types, pl-thread.c:5543-5548), `initZip!` (src/pl-zip.jl: the zipper blob type, pl-zip.c:1480) and their calls in
# `setupProlog` (src/pl-setup.jl): message_queue and thread right after the mutex type (upstream: pl-atom.c:2070 -> initPrologThreads ->
# initMessageQueues, pl-thread.c:1058), the zipper between initTries (pl-setup.c:149) and initUndo (pl-setup.c:151).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. KILL names the testsets of test/core_lang/test_mutex4.jl (r01..r05) EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): test_mutex4.jl, MUTEX3's ten files (every test that pins or reads the rank of a non-text blob type of a fresh
# database) and every test file that reaches message queues, zip or thread blobs (git grep -lE "message_queue|zip_open|zipper|<thread>" -- test).
# NOT MUTATED: the `initZip!` call alone dropped (the `setAtomSymbol!` line after it would read a missing registration: a load error, not
# a kill: only the pair is moved, and the symbol line is dropped on its own); the pair is called before `do_init_atoms!`, as upstream (S13CSTACK);
# the loops and lock waits of pl-thread.jl and pl-mutex.jl (none touched by this step).
T = ["test/core_lang/test_mutex4.jl"]
TARGETS = T + [
    "test/core_lang/test_mutex3.jl",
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
    "test/core_lang/test_thr_t4_class_a_swipl.jl",
    "test/core_lang/test_thr_t6_class_a_swipl.jl",
    "test/core_lang/test_thr_t7_class_a_swipl.jl",
    "test/core_lang/test_thr_t8_class_a_swipl.jl",
    "test/core_lang/test_zip1_swipl.jl",
    "test/test_r2_status.jl",
    "test/thread/test_message_queue_class_a_swipl.jl",
]
S = "src/pl-setup.jl"
TH = "src/pl-thread.jl"
ZP = "src/pl-zip.jl"

MQ = (
    "    # MUTEX4: initPrologThreads goes on to initMessageQueues (pl-thread.c:1058, :5543-5548): message_queue, then thread, right after mutex and\n"
    "    # before record (pl-dbref.c:306), so the C ranks are mutex -1, message_queue -2, thread -3, record -4, clause -5, trie -6, zipper -7, undo -8,\n"
    "    # closure -9, then the stream type at its first stream (initIO, pl-file.c:547); swipl 10.1.20 sorts stream < zipper < trie < clause < record\n"
    "    # < thread < message_queue < mutex.\n"
    "    initMessageQueues(atoms)                   # initMessageQueues (pl-thread.c:5543-5548)\n"
)
MQ_CALL = "    initMessageQueues(atoms)                   # initMessageQueues (pl-thread.c:5543-5548)\n"
SYMS = (
    "    do_init_atoms!(atoms, traditional)         # initAtoms: the rest of do_init_atoms\n"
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
TRIES0 = "    initTries!(atoms)                          # initTries (setup:149): the trie blob type (TAB1 TR1)\n"
ZIP_CALL = "    initZip!(atoms)                            # initZip (setup:150): the zipper blob type (MUTEX4); makes the atom `zipper`, as PL_new_atom does\n"
ZIP_SYM = (
    "    setAtomSymbol!(\n"
    "        syms,\n"
    "        indexAtom(_blob_registration(atoms, zipper_blob).atom_name),\n"
    "        mk_sym(T, :zipper)\n"
    "    )   # the symbol of the atom initZip made (as the built-ins')\n"
)
ZIP = ZIP_CALL + ZIP_SYM
UNDO = "    initUndo!(atoms)                           # initUndo (setup:151): the undo blob type (TX1e)\n"
WRAP = "    initWrap!(atoms)                           # initWrap (setup:152): the closure blob type (TAB1-min)\n"

# pl-thread.jl
MQ_LINE = '    PL_register_blob_type(atoms, message_queue_blob, builtin_atom("message_queue"))   # message_queue_blob.atom_name = ATOM_message_queue\n'
TH_LINE = '    PL_register_blob_type(atoms, thread_blob, builtin_atom("thread"))                 # thread_blob.atom_name = ATOM_thread\n'
PT_CALL = "    initMessageQueues(gd.atoms)                     # initMessageQueues() (MUTEX4)\n"
THREAD_FLAGS = '    PL_BLOB_UNIQUE,\n    "thread",\n'
MQ_FLAGS = '    PL_BLOB_UNIQUE,\n    "message_queue",\n'
ZIPPER_FLAGS = '    PL_BLOB_NOCOPY,\n    "zipper",\n'


def m(i, file, old, new, equivalent=None):
    d = dict(id=i, file=file, targets=TARGETS, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    m("MUTEX4-mq-call-dropped (KILL r01, r04: initPrologThreads! registers them later, after closure: ranks -8, -9 and the others shift)",
      S, MQ_CALL, ""),
    m("MUTEX4-mq-after-dbref (KILL r01, r04: record and clause rank above message_queue and thread)",
      S, MQ + SYMS + DBREF, SYMS + DBREF + MQ_CALL),
    m("MUTEX4-mq-after-wrap (KILL r01, r04: trie, zipper, undo and closure rank above message_queue and thread)",
      S, MQ + SYMS + DBREF + TRIES0 + ZIP + UNDO + WRAP, SYMS + DBREF + TRIES0 + ZIP + UNDO + WRAP + MQ_CALL),
    m("MUTEX4-zip-after-undo (KILL r01, r04: the zipper type ranks below undo, not above it)",
      S, ZIP + UNDO, UNDO + ZIP),
    m("MUTEX4-zip-before-tries (KILL r01, r04: the zipper type ranks above the trie type, not below it)",
      S, TRIES0 + ZIP, ZIP + TRIES0),
    m("MUTEX4-mq-lines-swapped (KILL r01, r04: thread is -2 and message_queue -3)",
      TH, MQ_LINE + TH_LINE, TH_LINE + MQ_LINE),
    m("MUTEX4-mq-wrong-name-atom (KILL r02: the message_queue type is named by the atom `thread`)",
      TH, 'PL_register_blob_type(atoms, message_queue_blob, builtin_atom("message_queue"))',
      'PL_register_blob_type(atoms, message_queue_blob, builtin_atom("thread"))'),
    m("MUTEX4-thread-wrong-name-atom (KILL r02: the thread type is named by the atom `message_queue`)",
      TH, 'PL_register_blob_type(atoms, thread_blob, builtin_atom("thread"))',
      'PL_register_blob_type(atoms, thread_blob, builtin_atom("message_queue"))'),
    m("MUTEX4-zipper-flags-unique (KILL r02: the zipper type is PL_BLOB_NOCOPY)",
      ZP, ZIPPER_FLAGS, '    PL_BLOB_UNIQUE,\n    "zipper",\n'),
    m("MUTEX4-thread-flags-nocopy (KILL r02: the thread type is PL_BLOB_UNIQUE)",
      TH, THREAD_FLAGS, '    PL_BLOB_NOCOPY,\n    "thread",\n'),
    m("MUTEX4-mq-flags-nocopy (KILL r02: the message_queue type is PL_BLOB_UNIQUE)",
      TH, MQ_FLAGS, '    PL_BLOB_NOCOPY,\n    "message_queue",\n'),
    m("MUTEX4-zipper-symbol-dropped (KILL r02: the atom `zipper` has no symbol)",
      S, ZIP_SYM, ""),
    m("MUTEX4-initPrologThreads-call-dropped (EQUIVALENT: setupProlog already registered both types)",
      TH, PT_CALL, "",
      equivalent="src/pl-atom.jl:2346-2349 (PL_register_blob_type): a type already registered returns the found record, so a second registration leaves the table alone; "
                 "src/pl-setup.jl (setupProlog) registers both types before the database exists, and initPrologThreads! only runs afterwards, in the database constructor"),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_thr_a18_swipl.jl', 'test/core_lang/test_thr_t2_class_a_swipl.jl', 'test/core_lang/test_thra24_swipl.jl'], ['MUTEX4-initPrologThreads-call-dropped']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
