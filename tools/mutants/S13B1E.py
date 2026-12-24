#!/usr/bin/env python3
# tools/mutants/S13B1E.py - the socket blob's references and release (socket.c, nonblockio.c), the memory file's close reference,
# and atom releases that take the engine. NOT RUN (edit-only).
S = "test/core_lang/test_s13b1e_wb.jl"
TARGETS = [S]
N = "packages/clib/nonblockio.jl"
K = "packages/clib/socket.jl"
M = "packages/clib/memfile.jl"
W = "src/pl-wrap.jl"
T = "src/pl-trie.jl"
C = "src/pl-copyterm.jl"


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('B1E-S1 a stream takes no reference (KILL each stream holds the socket blob)', N,
      '    s.symbol != 0 && atoms !== nothing && PL_register_atom(atoms, s.symbol)\n', ''),
    m('B1E-S2 a closed stream keeps its reference (KILL each stream holds the socket blob)', N,
      '    s.symbol != 0 && atoms !== nothing && PL_unregister_atom(atoms, s.symbol)\n', ''),
    m('B1E-S3 the release closes nothing (KILL a socket nothing holds is closed and freed)', K,
      '    nbio_closesocket(ld, s)                                     # no-op if already done\n', ''),
    m('B1E-S4 closeSocket keeps a record without a blob (KILL a closed socket without a blob is freed)', N,
      '    s.symbol == 0 && _nbio_forget(s)                            # if ( !s->symbol ) free(s);\n', ''),
    m('B1E-S5 freeSocket keeps the blob of an open socket (KILL an open one only forgets its blob)', N,
      '        s.symbol = word(0)\n', '        nothing\n'),
    m('B1E-M1 a close that counted nothing gives a reference back (KILL a memory-file stream that was not unified)', M,
      '    counted && atoms !== nothing && PL_unregister_atom(atoms, m.symbol)',
      '    atoms !== nothing && PL_unregister_atom(atoms, m.symbol)'),
    m('B1E-W1 unify_closure releases without the engine (KILL unify_closure releases)', W,
      "    PL_unregister_atom(gd.atoms, w, ld)                      # PL_unify_blob",
      "    PL_unregister_atom(gd.atoms, w)                          # PL_unify_blob"),
    m('B1E-W2 the wrapper name is released without the engine (KILL a freed wrapper supervisor)', W,
      '        PL_unregister_atom(gd.atoms, wname, ld)', '        PL_unregister_atom(gd.atoms, wname)'),
    m('B1E-T1 the clause atom is released without the engine (KILL trie_discard_clause releases)', T,
      '            PL_unregister_atom(gd.atoms, dbref, ld)\n', '            PL_unregister_atom(gd.atoms, dbref)\n'),
    m('B1E-C1 put_fastheap pushes no atom (KILL put_fastheap pushes its atoms)', C,
      '            isAtomW(w) && pushVolatileAtom(ld, w)\n        end\n    end\n\n    ld.slots[t + 1] = makeRefG(o)',
      '            nothing\n        end\n    end\n\n    ld.slots[t + 1] = makeRefG(o)'),
]
