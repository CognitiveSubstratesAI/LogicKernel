# ORIGINAL: MISC4's mutant list - no swipl-devel counterpart.
# tools/mutants/MISC4.py - the mutation battery of the constructs that stand in for the declared-equivalent names of MISC4 (no function was written):
# pl-indirect.c clean_block / bump_ref / allocate_indirect_block (src/pl-trie.jl `intern_indirect`, `destroy_indirect_table`, `trie_intern_indirect`, `indirect_tagex`)
# and pl-proc.c gcClauseRefs / lingerClauseRef (src/pl-proc.jl `pl_garbage_collect_clauses!`, `ddi_is_garbage`, `maybeUnregisterDirtyDefinition!`).
# Format: tools/mutate_drive.py's (as MISC2.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`, `targets`. Written edit-only (no Julia ran);
# the kill each id names is the assertion DESIGNED to fail in T = test/core_lang/test_misc4.jl (testset names in the id); the verdicts are the battery's.
# `old` was counted EXACTLY once in its file by a python3 -I script at the tip of wip/misc4; RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# TARGETS (audit D-0238): every test file that runs the mutated code. The indirect table is built by every trie test (test_trie*.jl, test_leftrows12.jl) and by test_misc2.jl;
# `pl_garbage_collect_clauses!` is run by every file that calls garbage_collect_clauses/0 (the list of MISC2.py's GC_TARGETS, plus T).
# NOT LISTED: the wildcard branch of `intern_indirect` (`k === nothing`): the reference term type keys every value, so no row reaches it; the loops of the table (never mutated).
# EQUIVALENT: none claimed. MISC4-G1 (the marking of the predicates a running enumeration accesses) may survive if the kernel's enumeration keeps its own `next` (an unlinked
# reference keeps its `next`, src/pl-proc.jl:943-945): then t_gc_inside answers [1,2,3] with or without the marking and the survivor is the evidence of that.
T = "test/core_lang/test_misc4.jl"
T2 = "test/core_lang/test_misc2.jl"
TRIES = [
    "test/core_lang/test_trie_swipl.jl",
    "test/core_lang/test_trie_gen_swipl.jl",
    "test/core_lang/test_trie_preds_swipl.jl",
    "test/core_lang/test_leftrows12.jl",
]
GC_FILES = [
    "test/core_lang/test_event_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_sys_swipl.jl",
    "test/db/test_update_view_gc.jl",
    "test/db/test_index_swipl.jl",
    "test/db/test_jit.jl",
]
IND_TARGETS = [T, T2] + TRIES
GC_TARGETS = [T, T2] + GC_FILES
TARGETS = [T, T2] + TRIES + GC_FILES + ["test/core_lang/test_s13rows12_wb.jl"]
R = "src/pl-trie.jl"
Q = "src/pl-proc.jl"


def m(id, file, old, new, targets, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=targets, **kw)


MUTANTS = [
    m("MISC4-I1 intern_indirect without `create` answers a handle for a value that is not there (aimed by T's testset allocate_indirect_block, bump_ref: intern_indirect(tab, new, false) == 0)", R,
      "    create || return word(0)\n",
      "    create || return consTagged(1, TAGEX_INDIRECT_INT)\n", IND_TARGETS),
    m("MISC4-I2 intern_indirect answers the next handle for a value found in its bucket (aimed by T: intern_indirect(tab, vals[i], true) == hs[i])", R,
      "                for i in b\n                    gnd_equal(tab.values[i], v) && return consTagged(i, indirect_tagex(v))\n",
      "                for i in b\n                    gnd_equal(tab.values[i], v) && return consTagged(i + 1, indirect_tagex(v))\n", IND_TARGETS),
    m("MISC4-I3 create_indirect (reached through intern_indirect) numbers a new value one past its slot (re-quoted against the INDGAP1 shape) (aimed by T: the handles run 1..n; extern_indirect(tab, h) is the value)", R,
      "    push!(tab.values, v)\n    return consTagged(index, indirect_tagex(v))\n",
      "    push!(tab.values, v)\n    return consTagged(index + 1, indirect_tagex(v))\n", IND_TARGETS),
    m("MISC4-I4 destroy_indirect_table keeps the table (aimed by T's testset clean_block, destroy_indirect_table: tr.indirects === nothing)", R,
      "function destroy_indirect_table(tr::trie{T})::Nothing where {T}\n    tr.indirects = nothing\n",
      "function destroy_indirect_table(tr::trie{T})::Nothing where {T}\n    nothing\n", IND_TARGETS),
    m("MISC4-I5 trie_intern_indirect does not keep the table it made (aimed by T: the second value of a trie gets handle 2, the first answers its handle again)", R,
      "a reader takes no lock\n                tr.indirects = tab\n",
      "a reader takes no lock\n", IND_TARGETS),
    m("MISC4-I6 trie_intern_indirect without `add` makes a table (aimed by T: tr.indirects === nothing after the lookup)", R,
      "        add || return word(0)\n",
      "        add || return word(1)\n", IND_TARGETS),
    m("MISC4-I7 indirect_tagex gives a float the integer tag (aimed by T: tagex(hf) == TAGEX_INDIRECT_FLOAT)", R,
      "    k == NUM_FLOAT && return TAGEX_INDIRECT_FLOAT\n",
      "    k == NUM_FLOAT && return TAGEX_INDIRECT_INT\n", IND_TARGETS),
    m("MISC4-G1 pl_garbage_collect_clauses! does not mark the predicates a running enumeration accesses (aimed by T's t_gc_inside; may survive, see the header)", Q,
      "    markPredicatesInEnvironments!(ld, gd, tr_starts)\n",
      "nothing\n", GC_TARGETS),
    m("MISC4-G2 ddi_is_garbage inverts the visibility of an erased clause (aimed by T's t_gc_inside and test_update_view_gc.jl)", Q,
      "            if GLOBALLY_VISIBLE_CLAUSE(cl, ddi.access[i])\n",
      "            if !GLOBALLY_VISIBLE_CLAUSE(cl, ddi.access[i])\n", GC_TARGETS),
    # both conditions: the inner one alone repeats the outer under the lock, and without a second thread between them it changes nothing
    m("MISC4-G3 maybeUnregisterDirtyDefinition! forgets a predicate that still has erased clauses (KILL test_s13rows12_wb.jl: the flag stays while one clause is erased)", Q,
      (
          "    if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0 &&\n"
          "        ((def.flags & P_DYNAMIC) != 0 || no_older_goal(def, ddi))\n"
          "        PL_LOCK(gd, L_PREDICATE)                        # see (*): a race with removeClausesPredicate\n"
          "        try\n"
          "            if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0 &&\n"
          "                ((def.flags & P_DYNAMIC) != 0 || no_older_goal(def, ddi))\n"
      ),
      (
          "    if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses >= 0 &&\n"
          "        ((def.flags & P_DYNAMIC) != 0 || no_older_goal(def, ddi))\n"
          "        PL_LOCK(gd, L_PREDICATE)                        # see (*): a race with removeClausesPredicate\n"
          "        try\n"
          "            if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses >= 0 &&\n"
          "                ((def.flags & P_DYNAMIC) != 0 || no_older_goal(def, ddi))\n"
      ), GC_TARGETS + ["test/core_lang/test_s13rows12_wb.jl"]),
    m("MISC4-G4 pl_garbage_collect_clauses! cleans no predicate (aimed by T: clauses_cgc_reclaimed >= 2, t_ref_held)", Q,
      "    if (def.flags & P_FOREIGN) == 0 && def.impl_clauses.erased_clauses > 0\n",
      "    if (def.flags & P_FOREIGN) == 0 && def.impl_clauses.erased_clauses > 99999\n", GC_TARGETS),
    m("MISC4-G5 pl_garbage_collect_clauses! reclaims nothing in its count (aimed by T: clauses_cgc_reclaimed >= 2)", Q,
      "        removed += cleanDefinition!(gd, ld, def, ddi, start_gen, tr_starts, rcp)\n",
      "        cleanDefinition!(gd, ld, def, ddi, start_gen, tr_starts, rcp)\n", GC_TARGETS),
]
