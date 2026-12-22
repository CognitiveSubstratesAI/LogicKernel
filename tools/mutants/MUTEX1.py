# ORIGINAL: MUTEX1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/MUTEX1.py - the mutation battery of the pl-mutex.c blob callbacks MUTEX1 wrote (src/pl-mutex.jl: write_mutexref,
# release_mutexref, save_mutexref, load_mutexref, initMutexRef, `mutex_blob`, `_mutexref_ptr`), the `PL_blob_t` hook slots
# (src/SWI-Prolog.jl) and writeAtom's call of a `write` hook (src/pl-write.jl).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. KILL names the testsets of test/core_lang/test_mutex1.jl (r01..r10) EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): the callbacks have no caller in the kernel but writeAtom (the write hook): release, save and load are reached
# only by test_mutex1.jl; the mutex files (THR-T12, THR-T13) create, lock and destroy the mutexes the registration and the text concern;
# the registration rows also run the files that pin the ranks of the non-text blob types (test_blob, the clause and record references,
# test_compare); the writeAtom and PL_blob_t rows run every file that writes a blob (stream, clause, record, closure, trie, mutex).
# NOT MUTATED: the loops and the lock waits of pl-mutex.jl (none inside the five callbacks); `_mutexref_bytes` (the payload every
# mutex-creating file reads back); the `mutex_refs` index of release (a wrong index is a Julia error at every release row).
T = ["test/core_lang/test_mutex1.jl"]
MUTEXES = T + [
    "test/core_lang/test_thr_t12_class_a_swipl.jl",
    "test/core_lang/test_thr_t13_class_a_swipl.jl",
]
REG = MUTEXES + [
    "test/core_lang/test_blob.jl",
    "test/core_lang/test_compare_swipl.jl",
    "test/db/test_clause_ref_swipl.jl",
    "test/db/test_record_swipl.jl",
]
WRITERS = REG + [
    "test/core_lang/test_wrap_swipl.jl",
    "test/core_lang/test_s2a_swipl.jl",
    "test/core_lang/test_trie_preds_swipl.jl",
    "test/core_text/test_wr2_swipl.jl",
    "test/core_text/test_syntax.jl",
    "test/files/test_open_close_swipl.jl",
]
TARGETS = WRITERS                              # the baseline's (mutate_ci.py plan reads TARGETS): the union
M = "src/pl-mutex.jl"
W = "src/pl-write.jl"
B = "src/SWI-Prolog.jl"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


def mu(i, old, new, equivalent=None):
    return m(i, M, old, new, MUTEXES, equivalent)


def rg(i, old, new, equivalent=None):
    return m(i, M, old, new, REG, equivalent)


def wr(i, old, new, equivalent=None):
    return m(i, W, old, new, WRITERS, equivalent)


def bl(i, old, new, equivalent=None):
    return m(i, B, old, new, WRITERS, equivalent)


# the sites (pl-mutex.jl)
PTR_HEX = '_mutexref_ptr(serial::Int)::String = "0x" * string(serial; base=16)'
WR_PUT = '    Sfputs("<mutex>(" * _mutexref_ptr(serial) * ")", s)     # Sfprintf(s, "<mutex>(%p)", ref->mutex)\n    return true\n'
RL_IF_NIL = "    if m !== nothing                                        # if ( (m=ref->mutex) )\n"
RL_DESTROYED = "        if !m.destroyed\n            deleteHTable(ts.mutex_table::MutexTable, sym_key(m.id))     # deleteHTableWP"
RL_OWNER = "        if m.owner != 0\n            _qlf_Sdprintf!("
RL_TEXT = '                string(\n                    "WARNING: <mutex>(", _mutexref_ptr(serial), ") garbage collected ",\n                    "while owned by thread ", m.owner, "\\n"\n                )\n'
RL_SELF = "            if m.owner == PL_thread_self(ld)\n                sys_mutex_unlock(m.mutex)                   # pthread_mutex_unlock(&m->mutex)\n            else\n                return true\n            end\n"
RL_INIT = "        if m.initialized\n            m.initialized = false                           # pthread_mutex_destroy(&m->mutex)\n        end\n        unalloc_mutex(gd, m)\n    end\n\n    return true\nend\n"
SV_WARN = '    return warning(\n        gd, ld, "Cannot save reference to <mutex>(" * _mutexref_ptr(serial) * ")"\n    )   # PL_warning(...)\n'
LD_NEW = '    return lookupAtom(_query_gd(ld).atoms, Vector{UInt8}(codeunits("<saved-mutex-ref>")))   # PL_new_atom("<saved-mutex-ref>")\n'
# one slot per line: flags, name, release, compare, write, acquire, save, load
BLOB = (
    '    PL_BLOB_UNIQUE,\n    "mutex",\n    release_mutexref,\n    nothing,\n'
    '    write_mutexref,\n    nothing,\n    save_mutexref,\n    load_mutexref\n'
)
REGISTER = '    PL_register_blob_type(atoms, mutex_blob, builtin_atom("mutex"))   # mutex_blob.atom_name = ATOM_mutex; PL_register_blob_type(&mutex_blob)\n'
INIT_CALL = "    initMutexRef(gd.atoms)                              # initMutexRef()\n"

# the sites (pl-write.jl)
WA_HOOK = "        hook = atomValue(options.gd.atoms, blob_handle(a)).type.write\n"
WA_IF = "        if hook isa typeof(write_mutexref)\n"
WA_RET = "            return if (\n                write_mutexref(options.ld, options.out, blob_handle(a), options.flags) &&\n                Sferror(options.out) == 0\n            )\n                1\n            else\n                0\n            end\n"

# the sites (SWI-Prolog.jl)
def _bt(release="nothing", write="nothing", save="nothing", load="nothing"):
    """The two-argument constructor's text: release, compare, write, acquire, save, load."""
    return (
        "PL_blob_t(flags::UInt32, name::String) =\n    PL_blob_t(flags, name, "
        + ", ".join([release, "nothing", write, "nothing", save, load])
        + ")\n"
    )


BT_CTOR = _bt()

MUTANTS = [
    # --- write_mutexref and its text
    mu("MUTEX1-write-decimal (KILL r03, r04, r09: the digits are hexadecimal)",
       PTR_HEX, '_mutexref_ptr(serial::Int)::String = "0x" * string(serial; base=10)'),
    mu("MUTEX1-write-upper (KILL r03, r04: lower-case hexadecimal)",
       PTR_HEX, '_mutexref_ptr(serial::Int)::String = "0x" * uppercase(string(serial; base=16))'),
    mu("MUTEX1-write-no-prefix (KILL r03, r04, r07, r09: the 0x prefix)",
       PTR_HEX, '_mutexref_ptr(serial::Int)::String = string(serial; base=16)'),
    mu("MUTEX1-write-name (KILL r03, r04: the text starts with <mutex>)",
       WR_PUT, WR_PUT.replace('"<mutex>("', '"<mutexx>("')),
    mu("MUTEX1-write-no-close (KILL r03, r04: the closing parenthesis)",
       WR_PUT, WR_PUT.replace(' * ")", s)', ' * "", s)')),
    mu("MUTEX1-write-no-text (KILL r03, r04: the text is written)",
       WR_PUT, '    return true\n'),
    mu("MUTEX1-write-returns-false (KILL r03: the hook answers true)",
       WR_PUT, WR_PUT.replace("    return true\n", "    return false\n")),
    mu("MUTEX1-write-adds-newline (KILL r03, r04: no newline)",
       WR_PUT, WR_PUT.replace('")", s)', '")\\n", s)')),
    # --- release_mutexref
    mu("MUTEX1-release-skip-nil-guard (KILL r05: a released slot is not read again)",
       RL_IF_NIL, "    if true\n"),
    mu("MUTEX1-release-never (KILL r05, r06, r07, r08: the body runs)",
       RL_IF_NIL, "    if false\n"),
    mu("MUTEX1-release-delete-destroyed (KILL r06: a destroyed mutex is not deleted again)",
       RL_DESTROYED, RL_DESTROYED.replace("if !m.destroyed", "if m.destroyed")),
    mu("MUTEX1-release-always-delete (KILL r06: a destroyed mutex is not deleted again)",
       RL_DESTROYED, RL_DESTROYED.replace("if !m.destroyed", "if true")),
    mu("MUTEX1-release-never-delete (KILL r05, r07, r08: the table entry goes)",
       RL_DESTROYED, RL_DESTROYED.replace("if !m.destroyed", "if false")),
    mu("MUTEX1-release-owner-eq (KILL r05, r07, r08: the warning is for an owned mutex only)",
       RL_OWNER, RL_OWNER.replace("m.owner != 0", "m.owner == 0")),
    mu("MUTEX1-release-owner-never (KILL r07, r08: the warning of an owned mutex)",
       RL_OWNER, RL_OWNER.replace("m.owner != 0", "false")),
    mu("MUTEX1-release-owner-always (KILL r05, r06: an unowned mutex has no warning)",
       RL_OWNER, RL_OWNER.replace("m.owner != 0", "true")),
    mu("MUTEX1-release-text-prefix (KILL r07, r08: the text of the warning)",
       RL_TEXT, RL_TEXT.replace("WARNING:", "WARN:")),
    mu("MUTEX1-release-text-gc (KILL r07, r08: the text of the warning)",
       RL_TEXT, RL_TEXT.replace(") garbage collected ", ") collected ")),
    mu("MUTEX1-release-text-owner-self (KILL r08: the thread named is the owner)",
       RL_TEXT, RL_TEXT.replace("thread \", m.owner,", "thread \", PL_thread_self(ld),")),
    mu("MUTEX1-release-text-owner-serial (KILL r07, r08: the thread named is the owner)",
       RL_TEXT, RL_TEXT.replace("thread \", m.owner,", "thread \", serial,")),
    mu("MUTEX1-release-text-newline (KILL r07, r08: the line ends in a newline)",
       RL_TEXT, RL_TEXT.replace('"\\n"', '""')),
    mu("MUTEX1-release-text-decimal-ptr (KILL r07, r08: the mutex's pointer text)",
       RL_TEXT, RL_TEXT.replace('_mutexref_ptr(serial)', 'serial')),
    mu("MUTEX1-release-self-ne (KILL r07, r08: the owner unlocks)",
       RL_SELF, RL_SELF.replace("m.owner == PL_thread_self(ld)", "m.owner != PL_thread_self(ld)")),
    mu("MUTEX1-release-self-always (KILL r08: a foreign owner's lock stays)",
       RL_SELF, RL_SELF.replace("m.owner == PL_thread_self(ld)", "true")),
    mu("MUTEX1-release-self-never (KILL r07: the owner's lock is released)",
       RL_SELF, RL_SELF.replace("m.owner == PL_thread_self(ld)", "false")),
    mu("MUTEX1-release-no-unlock (KILL r07: the owner's system lock is released)",
       RL_SELF, RL_SELF.replace("sys_mutex_unlock(m.mutex)", "nothing")),
    mu("MUTEX1-release-foreign-falls-through (KILL r08: a foreign owner's record stays)",
       RL_SELF, RL_SELF.replace("            else\n                return true\n", "            else\n                nothing\n")),
    mu("MUTEX1-release-foreign-false (KILL r08: the answer is true)",
       RL_SELF, RL_SELF.replace("                return true\n", "                return false\n")),
    mu("MUTEX1-release-init-eq (KILL r05, r07: the system lock is marked destroyed)",
       RL_INIT, RL_INIT.replace("if m.initialized\n", "if !m.initialized\n")),
    mu("MUTEX1-release-init-stays (KILL r05, r07: the system lock is marked destroyed)",
       RL_INIT, RL_INIT.replace("m.initialized = false ", "m.initialized = true  ")),
    mu("MUTEX1-release-init-always (equivalent: an uninitialised lock is marked uninitialised again)",
       RL_INIT, RL_INIT.replace("if m.initialized\n", "if true\n"),
       equivalent="src/pl-mutex.jl:113-115: the branch only sets `initialized` to false; run on a record whose flag is already false it leaves it false"),
    mu("MUTEX1-release-no-unalloc (KILL r05, r06, r07: the record is freed)",
       RL_INIT, RL_INIT.replace("        unalloc_mutex(gd, m)\n", "")),
    mu("MUTEX1-release-returns-false (KILL r05, r06, r07: the answer is true)",
       RL_INIT, RL_INIT.replace("    return true\nend\n", "    return false\nend\n")),
    # --- save_mutexref and load_mutexref
    mu("MUTEX1-save-text (KILL r09: the warning's text)",
       SV_WARN, SV_WARN.replace("Cannot save reference", "Cannot load reference")),
    mu("MUTEX1-save-decimal-ptr (KILL r09: the mutex's pointer text)",
       SV_WARN, SV_WARN.replace("_mutexref_ptr(serial)", "string(serial)")),
    mu("MUTEX1-save-answers-true (KILL r09: PL_warning answers false)",
       SV_WARN, '    warning(\n        gd, ld, "Cannot save reference to <mutex>(" * _mutexref_ptr(serial) * ")"\n    )\n    return true\n'),
    mu("MUTEX1-save-no-warning (KILL r09: the warning is given)",
       SV_WARN, "    return false\n"),
    mu("MUTEX1-load-text (KILL r10: the atom's text)",
       LD_NEW, LD_NEW.replace("<saved-mutex-ref>", "<saved-mutex>")),
    mu("MUTEX1-load-text-extra (KILL r10: the atom's text)",
       LD_NEW, LD_NEW.replace('"<saved-mutex-ref>")', '"<saved-mutex-ref> ")')),
    mu("MUTEX1-load-other-atom (KILL r10: the atom of that text)",
       LD_NEW, '    return builtin_atom("mutex")\n'),
    # --- mutex_blob and its registration
    rg("MUTEX1-blob-flags-none (KILL r01: PL_BLOB_UNIQUE)",
       BLOB, BLOB.replace("PL_BLOB_UNIQUE", "UInt32(0)")),
    rg("MUTEX1-blob-name (KILL r01, r02: the type is named mutex)",
       BLOB, BLOB.replace('"mutex"', '"mutex_"')),
    rg("MUTEX1-blob-write-save-swapped (KILL r01, r03: the slots)",
       BLOB, BLOB.replace(
           "write_mutexref,\n    nothing,\n    save_mutexref,",
           "save_mutexref,\n    nothing,\n    write_mutexref,",
       )),
    rg("MUTEX1-blob-release-slot-empty (KILL r01: the release slot)",
       BLOB, BLOB.replace("release_mutexref,", "nothing,")),
    rg("MUTEX1-blob-write-slot-empty (KILL r01, r03, r04: the write slot)",
       BLOB, BLOB.replace("write_mutexref,", "nothing,")),
    rg("MUTEX1-blob-save-slot-empty (KILL r01: the save slot)",
       BLOB, BLOB.replace("save_mutexref,", "nothing,")),
    rg("MUTEX1-blob-load-slot-empty (KILL r01: the load slot)",
       BLOB, BLOB.replace("load_mutexref\n", "nothing\n")),
    rg("MUTEX1-register-name-atom (KILL r02: the name atom is `mutex`)",
       REGISTER, REGISTER.replace('builtin_atom("mutex")', 'builtin_atom("text")')),
    rg("MUTEX1-register-none (KILL r02: the type is registered by construction)",
       REGISTER, "    nothing\n"),
    rg("MUTEX1-init-call-dropped (KILL r02: initMutexes registers the type)",
       INIT_CALL, "    nothing\n"),
    # --- writeAtom's call of the hook
    wr("MUTEX1-writeatom-hook-never (KILL r04: the mutex is written by its hook, not by the default branch)",
       WA_IF, "        if false\n"),
    wr("MUTEX1-writeatom-hook-negated (KILL r04: the mutex is written by its hook, the other blobs by theirs)",
       WA_IF, "        if !(hook isa typeof(write_mutexref))\n"),
    wr("MUTEX1-writeatom-hook-always (KILL r04: a type without the mutex's hook is not given to it)",
       WA_IF, "        if true\n"),
    wr("MUTEX1-writeatom-hook-type-slot (KILL r04: the `write` slot is read)",
       WA_HOOK, WA_HOOK.replace(".type.write", ".type.save")),
    wr("MUTEX1-writeatom-ferror-dropped (KILL r04: a stream in error makes writeAtom answer 0)",
       WA_RET, WA_RET.replace("Sferror(options.out) == 0", "true")),
    wr("MUTEX1-writeatom-ferror-negated (KILL r04: the stream's error decides)",
       WA_RET, WA_RET.replace("Sferror(options.out) == 0", "Sferror(options.out) != 0")),
    wr("MUTEX1-writeatom-or (KILL r04: the hook AND the stream)",
       WA_RET, WA_RET.replace("options.flags) &&", "options.flags) ||")),
    wr("MUTEX1-writeatom-result-swapped (KILL r04: 1 for success)",
       WA_RET, WA_RET.replace("                1\n            else\n                0\n", "                0\n            else\n                1\n")),
    wr("MUTEX1-writeatom-flags-zero (equivalent: write_mutexref ignores its flags)",
       WA_RET, WA_RET.replace("blob_handle(a), options.flags)", "blob_handle(a), 0)"),
       equivalent="src/pl-mutex.jl:72-76 (write_mutexref): the body never reads `flags`, as the C `(void)flags` (pl-mutex.c:64)"),
    # --- the PL_blob_t constructor
    bl("MUTEX1-blobt-release-set (KILL r01: a type made by the constructor has no release hook)",
       BT_CTOR, _bt(release="identity")),
    bl("MUTEX1-blobt-write-set (KILL r01, r04: a type made by the constructor has no write hook)",
       BT_CTOR, _bt(write="identity")),
    bl("MUTEX1-blobt-save-set (KILL r01: a type made by the constructor has no save hook)",
       BT_CTOR, _bt(save="identity")),
    bl("MUTEX1-blobt-load-set (KILL r01: a type made by the constructor has no load hook)",
       BT_CTOR, _bt(load="identity")),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_mutex3.jl', 'test/core_lang/test_mutex4.jl'], ['MUTEX1-write-name', 'MUTEX1-write-no-close', 'MUTEX1-write-no-text', 'MUTEX1-write-returns-false', 'MUTEX1-write-adds-newline', 'MUTEX1-blob-flags-none', 'MUTEX1-blob-name', 'MUTEX1-blob-write-save-swapped', 'MUTEX1-blob-release-slot-empty', 'MUTEX1-blob-write-slot-empty', 'MUTEX1-blob-save-slot-empty', 'MUTEX1-blob-load-slot-empty', 'MUTEX1-register-name-atom', 'MUTEX1-register-none', 'MUTEX1-init-call-dropped']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
