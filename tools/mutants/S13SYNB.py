# ORIGINAL: the mutant list of S13SYNB, the commits of swipl-devel between 10.1.20 and 11.1.0 in its atom, text and stream files - no
# swipl-devel counterpart. NOTHING was run when this list was written. Each id names the testset of its target that kills it.
#   tools/mutate.sh run tools/mutants/S13SYNB.py
T = "test/core_text/test_synb_fixes.jl"
W = "test/core_lang/test_tabling_worklist_swipl.jl"
L = "test/core_lang/test_sync10121_localatom.jl"
H = "test/core_lang/test_synb_localtrie_swipl.jl"
I = "test/core_lang/test_tabling_idg_swipl.jl"
A = "test/core_lang/test_s13agm8_wb.jl"
TARGETS = [T, W, L, H, I, A]


def m(id, file, old, new, targets=None):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13SYNB-1 _PL_utf8_code_point ignores the end (KILL sb1)", "src/pl-fli.jl",
      "    _PL__utf8_code_point(b, i, e)\n", "    _PL__utf8_code_point(b, i, 0)\n"),
    m("S13SYNB-2 the serial of a handle does not move (KILL sb2)", "src/pl-tabling.jl",
      "    h.serial += 1\n    check = ((h.serial &", "    check = ((h.serial &", [T, W]),
    m("S13SYNB-3 a handle of another kind is stale (KILL sb3)", "src/pl-tabling.jl",
      "        if (check & 1) == kind\n", "        if (check & 1) == kind || true\n", [T, W]),
    m("S13SYNB-4 the slots stay when no handle is in use (KILL sb2)", "src/pl-tabling.jl",
      "            empty!(h.slots)\n        end\n", "        end\n", [T, W]),
    m("S13SYNB-5 the key of an answer trie promotes without the engine (KILL la22)", "src/pl-trie.jl",
      "        promoteAtomIfLocal(atoms, key, ld)\n", "        promoteAtomIfLocal(atoms, key)\n", [L]),
    m("S13SYNB-6 a reference is taken without the engine (KILL la22)", "src/pl-fli.jl",
      "        register_atom(atoms, fetchAtomArray(atoms, index), true, ld)\n",
      "        register_atom(atoms, fetchAtomArray(atoms, index), true)\n", [L]),
    m("S13SYNB-7 T_DELAY shares the handle of a private table (KILL lt ans)", "src/pl-tabling.jl",
      "        atrie = trie_symbol(gd, at, ld)\n", "        atrie = trie_symbol(gd, at)\n", [H]),
    m("S13SYNB-8 the current node of the IDG shares its handle (KILL lt cur)", "src/pl-tabling.jl",
      "        ld.gstack[p] = trie_symbol(_query_gd(ld), atrie, ld)\n",
      "        ld.gstack[p] = trie_symbol(_query_gd(ld), atrie)\n", [H]),
    m("S13SYNB-9 '$idg_edge'/3 shares the handles it gives (KILL lt edges)", "src/pl-tabling.jl",
      "    return _blob_term!(gd.atoms, gd.atom_symbols, T, trie_symbol(gd, tr, ld))\n",
      "    return _blob_term!(gd.atoms, gd.atom_symbols, T, trie_symbol(gd, tr))\n", [H]),
    m("S13SYNB-10 the edge state does not move to the next trie (KILL idg30, lt edges)", "src/pl-tabling.jl",
      "            state.deptrie = gd.tries[n.atrie] ",
      "            state.deptrie === nothing && (state.deptrie = gd.tries[n.atrie]) ", [I, H]),
    m("S13SYNB-11 another thread gets a handle of a worklist that is not its own (KILL sb4)", "src/pl-tabling.jl",
      "            wl.owner === ld.tabling.handles ||           # another thread completes it\n",
      "            wl.owner !== nothing ||           # another thread completes it\n"),
    m("S13SYNB-12 a table that is taken over keeps the handle of the old owner (KILL sb4)", "src/pl-tabling.jl",
      "            wl.ptr = 0                                  # in the slots of the old owner\n", ""),
    m("S13SYNB-13 a thread frees the slot of a handle it does not own (KILL sb4)", "src/pl-tabling.jl",
      "        obj.owner === ld.tabling.handles && free_tbl_handle(ld, obj.ptr) ", "        free_tbl_handle(ld, obj.ptr) "),
    m("S13SYNB-14 a new component has no owner (KILL sb4)", "src/pl-tabling.jl",
      "    c.owner = ld.tabling.handles                        # c->owner = LD\n", ""),
]
