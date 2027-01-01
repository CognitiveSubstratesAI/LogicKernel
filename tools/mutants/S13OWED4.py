# Mutants of S13OWED4: the five faults of S13TRIEAG that survived on GitHub (a call that leaves out `ld`). NOT RUN when written.
# KILL: test/core_lang/test_s13owed4_wb.jl (the released word is noted in `ld.atoms_unregistering` only with `ld`).
T1 = "test/core_lang/test_s13owed4_wb.jl"
TARGETS = [T1]
F = "src/pl-trie.jl"
CALL = "trie_discard_clause(gd, tr, ld)\n"
NOLD = "trie_discard_clause(gd, tr)\n"
SYM = "                 # PL_unregister_atom(symbol): the reference of `trie_symbol`'s lookup\n"


def m(n, old_id, old, new):
    return dict(id=f"S13OWED4-{n} {old_id}", file=F, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m(1, "S13TRIEAG-13 empty_trie: trie_discard_clause without ld",
      ")::Bool where {T}\n    " + CALL, ")::Bool where {T}\n    " + NOLD),
    m(2, "S13TRIEAG-36 set_trie_value_word, value replaced: trie_discard_clause without ld",
      "            release_value(gd, tr, old, ld)\n            " + CALL,
      "            release_value(gd, tr, old, ld)\n            " + NOLD),
    m(3, "S13TRIEAG-37 set_trie_value_word, new value: trie_discard_clause without ld",
      "        TRIE_COUNT_INC(tr, Val(:value_count))\n        " + CALL,
      "        TRIE_COUNT_INC(tr, Val(:value_count))\n        " + NOLD),
    m(4, "S13TRIEAG-43 trie_delete: trie_discard_clause without ld",
      "        end\n        " + CALL, "        end\n        " + NOLD),
    m(5, "S13TRIEAG-47 pl_trie_new1_va: PL_unregister_atom without ld",
      "    PL_unregister_atom(gd.atoms, symbol, ld)" + SYM,
      "    PL_unregister_atom(gd.atoms, symbol)" + SYM),
]
# S13OWED4-5: equivalent, with the code that makes it so
next(x for x in MUTANTS if x["id"].startswith("S13OWED4-5 "))["equivalent"] = (
    "unify_trie, the line before, has written the same atom into ld.atoms_unregistering already: PL_unify_atomic takes the blob's word through "
    "_atom_word!(ld, v), which publishes it (src/pl-inline.jl, pushVolatileAtom), whether the unification succeeds or not")
