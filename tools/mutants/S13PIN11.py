# ORIGINAL: the mutant list of S13PIN11 (and of S13PIN7, whose code it guards): the text atoms of one thread (af9e2e7e) - no swipl-devel
# counterpart. NOTHING was run when this list was written. Each id names the row that kills it.
#   tools/mutate.sh run tools/mutants/S13PIN11.py
# Not in the list: `_local_atom_word!` without the line that fills the word cache. The next `_atom_word!` finds the same local atom in the table
# (`bump_local_references`), so the answer is the same (equivalent).
TARGETS = [
    "test/core_lang/test_s13pin11_localtext_swipl.jl",
    "test/core_lang/test_s13up_gc3.jl",
    "test/core_lang/test_sync10121_localatom.jl",
    "test/core_lang/test_sync10121_functor.jl",
    "test/core_lang/test_sync10121_queue.jl",
]
TXT = "src/os/pl-text.jl"
READ = "src/pl-read.jl"
INL = "src/pl-inline.jl"


def m(id, file, old, new):
    return dict(id=id, file=file, old=old, new=new, targets=TARGETS)


MUTANTS = [
    m("S13PIN11-1 unify_text: a shared atom (KILL concat, sub_atom)", TXT,
      "PL_unify_atom(ld, term, _local_atom!(ld, a))", "PL_unify_atom(ld, term, a)"),
    m("S13PIN11-2 get_token: a shared atom for a plain name (KILL read)", READ,
      "tok.atom = _local_atom!(rd.ld, _text_atom(T, b, start, rd.here - start))",
      "tok.atom = _text_atom(T, b, start, rd.here - start)"),
    m("S13PIN11-3 get_token: a shared atom for a quoted name (KILL read_quoted)", READ,
      "        rd.here = e\n        tok.atom = _local_atom!(rd.ld, _atom_from_text(T, _bytes_string(buf)))",
      "        rd.here = e\n        tok.atom = _atom_from_text(T, _bytes_string(buf))"),
    m("S13PIN11-4 _registered_atom_word!: the atom stays local (KILL mutex, queue_name)", INL,
      "        promoteAtomIfLocal(atoms, w, ld)  ", "        nothing  "),
    m("S13PIN11-5 create_functor: the promotion is not counted (KILL live_functor)", "src/pl-funct.jl",
      "PL_register_atom(atoms, atom, ld)", "PL_register_atom(atoms, atom)"),
    m("S13PIN11-6 lookupFlagEntry: the promotion is not counted (KILL live_flag)", "src/pl-flag.jl",
      "PL_register_atom(gd.atoms, key, ld)", "PL_register_atom(gd.atoms, key)"),
    m("S13PIN11-7 lookupRecordList: the promotion is not counted (KILL live_record)", "src/pl-rec.jl",
      "PL_register_atom(gd.atoms, key, ld)", "PL_register_atom(gd.atoms, key)"),
    m("S13PIN11-8 create_thread_message: the atoms of a message stay local (KILL message, queue_arg, msg_sweep)", "src/pl-thread.jl",
      "        markAtomsRecord(ld, rec, a -> promoteAtomIfLocal(atoms, a, ld))", "        nothing"),
    m("S13PIN11-9 markAtomsOnStacks: the local sweep misses the findall bags (KILL bag_sweep)", "src/pl-gcdriver.jl",
      "    markAtomsFindall(ld, mark, functors)\n", "    functors && markAtomsFindall(ld, mark, functors)\n"),
]
