# ORIGINAL: S13BLOBREL's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13BLOBREL.py - the `release` of the kernel's blob types (undo, zipper, closure, trie). NOT RUN (edit-only).
TB = "test/core_lang/test_s13blobrel_wb.jl"
TK = "test/core_lang/test_s13b1d_wb.jl"
TU = "test/core_lang/test_blobhooks_leftrows17.jl"
TZ = "test/core_lang/test_zip1_swipl.jl"
TW = "test/core_lang/test_wrap_swipl.jl"
TC = "test/db/test_clause_ref_swipl.jl"
TQ = "test/core_lang/test_tabling_tb7_wb.jl"
TG = "test/core_lang/test_tabgap1_swipl.jl"
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
TT = [
    "test/core_lang/test_" + n + ".jl"
    for n in (
        "trie_swipl", "trie_preds_swipl", "trie_gen_swipl", "trie_compiled_swipl", "trie_attvar_swipl",
        "trie_leftrows14c", "trie_property_idg_swipl", "tabling_triech_swipl", "alloc3_trie", "s13trieag_wb",
        "s13trieagb_wb", "s13trierows_wb", "s13trierows2_wb", "s13trierows3_wb", "s13trierows4_wb", "s13trierows5_wb",
    )
]
R = "src/pl-trie.jl"
I = "src/pl-incl.jl"
H = "src/pl-thread.jl"
TH = [
    "test/core_lang/test_" + n + ".jl"
    for n in ("s13thrblob_wb", "s13agcr5_swipl", "thra23_swipl", "thra24_swipl", "s02_eng_swipl")
]
TARGETS = [TB, TK, TU, TZ, TW, TC, TQ, TG] + TT + TH + ROWS
W = "src/pl-wrap.jl"
A = "src/pl-alloc.jl"
D = "src/pl-dbref.jl"
Z = "src/pl-zip.jl"
U = "src/pl-undo.jl"


def m(i, file, old, new, targets):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('BR-U1 the slot of the undo blob is empty (KILL undo: the blob goes, every kernel type that is not kept has its release)', U,
      '    "undo",\n    release_undo_blob,\n', '    "undo",\n    nothing,\n', [TB, TK]),
    m('BR-U2 the undo list keeps the reference of lookupBlob (KILL undo: only the list names it)', U,
      '            PL_unregister_atom(ld.atoms, u, ld)     # PL_unregister_atom(u): the undo list refers to it\n', '', [TB]),
    m('BR-U3 the released record keeps its slot (KILL undo: undo_refs[1] === nothing)', U,
      '    gd.undo_refs[_undo_serial(gd, aref)] = nothing\n', '', [TB]),
    m('BR-Z1 the slot of the zipper blob is empty (KILL zipper: it goes with its blob)', Z,
      '    "zipper",\n    release_zipper,\n', '    "zipper",\n    nothing,\n', [TB, TK]),
    m('BR-Z2 the released zipper stays the resource database (KILL zipper: the resource database is forgotten)', Z,
      '        gd.resources_DB = nothing               #   GD->resources.DB = NULL\n', '', [TB]),
    m('BR-Z3 the release does not close the zipper (KILL zipper: close_zipper ran)', Z,
      '    close_zipper(z, ld)\n    gd.zippers[z.serial] = nothing', '    gd.zippers[z.serial] = nothing', [TB, TZ]),
    m('BR-Z4 the release does not compare the symbol (KILL zipper: a blob over another registry)', Z,
      '(z === nothing || z.symbol != aref) && return true', 'z === nothing && return true', [TB]),
    m('BR-C1 the slot of the closure blob is empty (KILL closure: it goes with its blob)', W,
      '    "closure",\n    release_closure,\n', '    "closure",\n    nothing,\n', [TB, TK, TU]),
    m('BR-C2 the released closure keeps its slot (KILL closure: closure_refs[n + 1] === nothing)', W,
      '    gd.closure_refs[def.impl_foreign_function] = nothing ', '    nothing ', [TB, TU]),
    m('BR-C3 the lingering list of the copy stays (KILL closure: c.def.lingering === nothing)', W,
      '    free_lingering!(def, GEN_MAX, gd, ld)  ', '    nothing  ', [TB]),
    m('BR-C4 the wrapper supervisor does not count the closure (KILL a wrapped predicate runs after atom collections)', W,
      '                PL_register_atom(gd.atoms, arefw)            # PL_register_atom(aref)\n', '', ROWS),
    m('BR-R1 the slot of the record blob is empty (KILL record: it goes with its blob)', D,
      '    "record",\n    release_record,\n', '    "record",\n    nothing,\n', [TB, TK, TU]),
    m('BR-R2 the released reference keeps its number (KILL record: a new blob gets a new number)', D,
      '        ref.serial = 0\n', '', ROWS),
    m('BR-R3 the released reference keeps its slot (KILL record: record_refs[1] === nothing)', D,
      '    gd.record_refs[serial] = nothing ', '    nothing ', [TB]),
    m('BR-G1 the number of a clause is read without the lock (KILL the registries: clause_serial waits)', D,
      '    lock(gd.clause_refs.lock)\n    try\n        return gd.clause_serials[clause]\n    finally\n        unlock(gd.clause_refs.lock)\n    end\n', '    return gd.clause_serials[clause]\n', [TB]),
    m('BR-G2 an emptied slot is taken for the clause (KILL the registries: a release between)', D,
      'serial == 0 || gd.clause_refs[serial] !== clause ', 'serial == 0 ', [TB]),
    m('BR-G3 an emptied slot is taken for the record (KILL the registries: a release between)', D,
      'r.serial == 0 || gd.record_refs[r.serial] !== r ', 'r.serial == 0 ', [TB]),
    m('BR-L1 a freed cell keeps its codes (KILL closure: a cell that comes back gives nothing back twice)', A,
      '            c.object = UInt(0)                      # freeHeap(c, sizeof(*c))\n', '', [TB]),
    m('BR-L2 free_lingering! frees no codes (KILL closure: an unwrapped supervisor gives its atoms back)', A,
      '            _linger_unalloc(gd, ld, c.unalloc, object)      # (*c->unalloc)(c->object)\n', '', [TB]),
    m('BR-L3 codes lingered in the final cleanup are not freed (KILL closure: CLN_DATA frees at once)', A,
      '        _linger_unalloc(gd, nothing, unalloc, lingered)     # (*unalloc)(object)\n', '        nothing\n', [TB]),
    m('BR-D1 the slot of the clause blob is empty (KILL clause: it goes with its blob)', D,
      '    "clause",\n    release_clause_blob,\n', '    "clause",\n    nothing,\n', [TB, TC]),
    m('BR-D2 the released clause keeps its number (KILL clause: haskey(clause_serials))', D,
      '        delete!(gd.clause_serials, clause)\n', '', [TB, TC]),
    m('BR-D3 the released clause keeps its slot (KILL clause: clause_refs[1] === nothing)', D,
      '    gd.clause_refs[serial] = nothing ', '    nothing ', [TB, TC]),
    m('BR-D4 a clause freed before its blob keeps its source file (KILL clause: freed while it has a reference)', D,
      '        unallocClause!(gd, clause)\n', '        nothing\n', [TB, TC]),
    m('BR-D5 freeClause does not leave the clause to its blob (KILL clause: freed while it has a reference)', 'src/pl-proc.jl',
      '        c.flags |= DBREF_ERASED_CLAUSE\n', '        nothing\n', [TB, TC]),
    m('BR-D6 a queue does not count its clause reference (KILL clause: a queue holds its atom)', 'src/pl-tabling.jl',
      '    ans < 0 && PL_register_atom(ld.atoms, word(-ans)) ', '    nothing ', [TB, TQ, TG]),
    m('BR-D7 a queue does not give its clause reference back (KILL clause: a queue holds its atom)', 'src/pl-tabling.jl',
      '        queue[i] < 0 && PL_unregister_atom(ld.atoms, word(-queue[i]), ld)\n', '        nothing\n', [TB, TQ, TG]),
    m('BR-D8 a partly emptied queue gives every reference back (KILL clause: a queue holds its atom)', 'src/pl-tabling.jl',
      '1:(del < 0 ? n : min(del, n))', '1:n', [TB, TQ, TG]),
    m('BR-T1 the slot of the trie blob is empty (KILL trie: it goes with its atom)', R,
      'PL_BLOB_NOCOPY, "trie", release_trie_ref, nothing,', 'PL_BLOB_NOCOPY, "trie", nothing, nothing,', [TB] + TT),
    m('BR-T2 a destroyed trie keeps its entry (KILL trie: trie_entry answers nothing)', R,
      '        trie_forget!(gd.tries, tr.serial, tr)\n', '        nothing\n', [TB] + TT),
    m('BR-T3 the release destroys nothing (KILL trie: it goes with its atom, the key atom is given back)', R,
      '    trie_destroy(gd, t, ld)\n    return true\n', '    return true\n', [TB] + TT),
    m('BR-T4 a blob without data is read (KILL trie: PL_free_blob)', R,
      '    blob_name_is_null(at.type, length(name), name) && return nothing     # PL_blob_data', '    # PL_blob_data', [TB] + TT),
    m('BR-T5 the second atom keeps its data (KILL trie: the atom of the thread that came second)', R,
      '    x.length = 0\n    x.name = UInt8[]                                    # x->name = NULL (`blob_name_is_null`)\n',
      '', [TB] + TT),
    m('BR-T6 the symbol is stored over another (KILL trie: the atom of the thread that came second)', R,
      'if tr.symbol == 0                               # COMPARE_AND_SWAP_ATOM', 'if true    # COMPARE_AND_SWAP_ATOM',
      [TB] + TT),
    m('BR-T7 the second atom keeps its reference (KILL trie: the atom of the thread that came second)', R,
      '    PL_unregister_atom(gd.atoms, w)                     # PL_unregister_atom(a)\n', '', [TB] + TT),
    m('BR-T8 a node keeps the reference of its trie\'s symbol (KILL trie: a node\'s trie with a symbol)', R,
      '        PL_unregister_atom(gd.atoms, symbol, ld)             # PL_unregister_atom(symbol)\n', '        nothing\n', [TB] + TT),
    m('BR-T9 a freed table trie keeps its entry (KILL trie: free_trie_struct)', R,
      '    trie_forget!(tr.registry, tr.serial, tr)                    # no number names it any more\n', '', [TB] + TT),
    m('BR-T10 a copy of the database loses its count (KILL trie: a copy of the database keeps the numbers)', I,
      '    @atomic :release y.count = n\n', '', [TB] + TT),
    m('BR-T11 a discarded trie clause asks for no clause GC (KILL trie: the clause of a compiled trie)', R,
      'if ld === nothing\n', 'if true\n', [TB] + TT),
    m('BR-T12 the retract from an atom GC asks for no clause GC (KILL trie: the clause of a compiled trie)', R,
      'if ld === nothing\n', 'if ld === nothing || ld.atoms_gc_active\n', [TB] + TT),
    # ---- the thread blob (S13THRBLOB): killed by test_s13thrblob_wb.jl, the testset named in the id ----
    m('BR-H1 the slot of the thread blob is empty (KILL a thread\'s handle goes with its blob)', H,
      '    "thread",\n    release_thread_handle,\n', '    "thread",\n    nothing,\n', TH + [TK, TU]),
    m('BR-H7 the handle is looked up for a destroyed atom (KILL free_thread_info of a record whose symbol is a freed atom)', H,
      'if a.type === thread_blob && !is_freed_atom(a)', 'if !is_freed_atom(a)', TH),
    m('BR-H8 the handle is looked up for a freed atom of the check mode (KILL free_thread_info of a record whose symbol is a freed atom)', H,
      'if a.type === thread_blob && !is_freed_atom(a)', 'if a.type === thread_blob', TH),
    m('BR-H2 a freed record stays in its handle (KILL a thread\'s handle goes with its blob)', H,
      'th === nothing || (th.info = nothing)\n', 'nothing\n', TH),
    m('BR-H3 the creator keeps the first reference (KILL thread_create/3 makes the handle)', H,
      '        PL_unregister_atom(gd.atoms, blob_handle(th.symbol::T), ld)     # PL_unregister_atom(th->symbol)\n',
      '        nothing\n', TH),
    m('BR-H4 a detached thread keeps the reference of its handle (KILL a detached thread keeps the first reference)', H,
      'if info.symbol != 0 && info.detached && !info.is_engine\n',
      'if false && !info.is_engine\n', TH),
    m('BR-H5 thread_detach/1 counts no reference (KILL thread_create/3 makes the handle)', H,
      '        if info.symbol != 0                             # if ( info->symbol )\n',
      '        if false\n', TH),
    m('BR-H6 the slot answers true and releases nothing (KILL a thread\'s handle goes with its blob)', H,
      '    return release_thread_handle(gd, _blob_term!(gd.atoms, gd.atom_symbols, T, aref))\n',
      '    return true\n', TH),
]
