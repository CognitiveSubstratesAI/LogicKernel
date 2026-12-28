# Mutants of S13PIN5: each undoes one line of the suspensions as fast heap terms (swipl-devel 0a87c73c5) or of the monotonic queue entry.
P = "test/library/test_s13pin5_swipl.jl"
W2 = "test/core_lang/test_tabling_w2_swipl.jl"
M = "test/core_lang/test_tabling_monotonic_swipl.jl"
B = "test/core_lang/test_s13blobrel_wb.jl"
TARGETS = [P, W2, M, B]


def m(id, old, new, targets):
    return dict(id=id, file="src/pl-tabling.jl", old=old, new=new, targets=targets)


MUTANTS = [
    m("S13PIN5-1 the atoms of a suspension are shared (KILL local)",
      "    rterm = term_to_fastheap_ex(ld, term, true) ", "    rterm = term_to_fastheap_ex(ld, term, false) ", [P, W2]),
    m("S13PIN5-2 the entry of a node keeps the serial of its trie (KILL the id row)",
      "isTaggedIntW(w) && return word_to_answer(w) ", "isTaggedIntW(w) && return Int(valInt(w)) ", [P, M, B]),
    m("S13PIN5-3 a node is no answer (KILL node)",
      "    k == DU_VALUE && isTaggedIntW(w) && return word_to_answer(w) ",
      "    false && isTaggedIntW(w) && return word_to_answer(w) ", [P, M, B]),
    m("S13PIN9-1 an answer of a wrong type fails the call (KILL wrong, unbound and the white-box row)",
      "    return mono_idg_changed(ld, atrie, get_mono_answer(ld, ans))\n",
      "    a = get_mono_answer(ld, ans)\n    a == 0 && return false\n    return mono_idg_changed(ld, atrie, a)\n", [P, M, B]),
    m("S13PIN9-2 the answer 0 is queued (KILL the white-box row)",
      "    ans == 0 || push!(mdep.queue, ans)\n", "    push!(mdep.queue, ans)\n", [P, M, B]),
]
