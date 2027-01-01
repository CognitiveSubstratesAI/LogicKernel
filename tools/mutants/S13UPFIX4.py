"""Mutants of S13UPFIX4 (more of upstream's fixes after V11.1.2 adopted on the 11.1.0 line)."""

UF = "test/core_lang/test_s13upfix.jl"
TF = "test/core_lang/test_trie_swipl.jl"
TARGETS = [UF, TF]

MUTANTS = [
    dict(id="S13UPFIX4-M1 map_trie_node leaves an open node after its first child (KILL: the map_trie_node testset)",
         file="src/pl-trie.jl", targets=[UF, TF],
         old="            nid == 0 && pop!(stack)\n",
         new="            pop!(stack)\n"),
    dict(id="S13UPFIX4-M2 a resumed choice of the compiled trie has no else address (KILL: deep_trie_up, deep_trie_down)",
         file="src/pl-trie.jl", targets=[UF, TF],
         old="        choice, n = stack[end]\n        fixup_else!(st)\n",
         new="        choice, n = stack[end]\n"),
    dict(id="S13UPFIX4-M3 a child component is left unmerged after its children (KILL: merge_many_components)",
         file="src/pl-tabling.jl", targets=[UF],
         old="            merge_one_component(ld, c, here)\n            here, next = pop!(stack)\n",
         new="            here, next = pop!(stack)\n"),
    dict(id="S13UPFIX4-M4 a delay decided before its answer exists is not propagated again (KILL: decided_delay_*)",
         file="src/pl-tabling.jl", targets=[UF],
         old="                        delay_is_decided(gd, d) &&              # SYNC: 11.1.3 65cb6c403\n",
         new="                        false && delay_is_decided(gd, d) &&\n"),
    dict(id="S13UPFIX4-M5 a promoted atom is not counted, its slot is never shed (KILL: promoted_reused_thread)",
         file="src/pl-atom.jl", targets=[UF],
         old="        ld.atoms_local.promoted += 1                    # see shedPromotedAtoms (SYNC: 11.1.3 47959a7dc)\n",
         new="        nothing\n"),
]
