# ORIGINAL: S13AGREC's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13AGREC.py - the atom references of recorded terms (pl-rec.c, pl-fli.c, pl-copyterm.c). NOT RUN (edit-only).
T = ["test/core_lang/test_s13agrec_swipl.jl"]
TARGETS = T + [
    "test/core_lang/test_rec1_swipl.jl",
    "test/db/test_recb.jl",
    "test/db/test_record_swipl.jl",
    "test/core_lang/test_findall_swipl.jl",
    "test/core_lang/test_flaggap1_swipl.jl",
]
R = "src/pl-rec.jl"
F = "src/pl-fli.jl"


def m(i, file, old, new, equivalent=None):
    d = dict(id=i, file=file, targets=TARGETS, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    m('AGREC-M1 compile_term_to_heap registers no atom (KILL t_recorda)', R,
      '                info.lock && PL_register_atom(ld.atoms, w, ld)  # if ( info->lock ) PL_register_atom(a)\n',
      ''),
    m('AGREC-M2 compileTermToHeap locks under R_NOLOCK too (KILL R_NOLOCK, t_findall, t_queue)', R,
      '    info.lock = (flags & R_NOLOCK) == 0 ',
      '    info.lock = true '),
    m('AGREC-M3 freeRecord gives nothing back (KILL t_recorda)', R,
      '            ld, rec, a -> PL_unregister_atom(ld.atoms, a, ld),\n            f -> releaseFunctor(ld',
      '            ld, rec, a -> nothing,\n            f -> releaseFunctor(ld'),
    m('AGREC-M4 freeRecordRef ignores R_NOLOCK (KILL unallocRecordList)', R,
      'rec !== nothing && (r.flags & R_NOLOCK) == 0',
      'rec !== nothing'),
    m('AGREC-M5 PL_duplicate_record takes no reference (KILL PL_duplicate_record)', F,
      '    _register_record_atoms!(db, r)                          # r->references++\n',
      ''),
    m('AGREC-M6 PL_duplicate_record duplicates any record (KILL PL_duplicate_record)', F,
      '    (r.flags & R_DUPLICATE) != 0 || return nothing          # else return NULL\n',
      ''),
    m('AGREC-M7 free_fastheap frees nothing (KILL free_fastheap)', "src/pl-copyterm.jl",
      '            isAtomW(w) && PL_unregister_atom(ld.atoms, w, ld)\n',
      ''),
    m('AGREC-M8 clean_prolog_flag keeps the record (KILL t_push)', "src/os/pl-prologflag.jl",
      '        PL_erase(ld, t)                                 # PL_erase(f->value.t)\n',
      '        nothing\n'),
    m('AGREC-M9 findall answers register their atoms (KILL t_findall)', "src/pl-bag.jl",
      '    r = compileTermToHeap(ld, term, R_NOLOCK) ',
      '    r = compileTermToHeap(ld, term, UInt32(0)) '),
    m('AGREC-M10 a queued message registers its atoms (KILL t_queue)', "src/pl-thread.jl",
      '    rec = compileTermToHeap(ld, msg, R_NOLOCK)\n',
      '    rec = compileTermToHeap(ld, msg, UInt32(0))\n'),
]
