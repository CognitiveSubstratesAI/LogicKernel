# ORIGINAL: S13REFU's mutant list; no swipl-devel counterpart.
# tools/mutants/S13REFU.py: the trie instructions' atom operands in the state file (pl-qlf.c CA1_DATA, packed by `atom_operand`
# in the kernel). Run ONCE, in CI (.github/workflows/mutation.yml). Verdicts: none yet.
# V1-V4: the engine arms on the ways into the release chain of a variant table. `trie_lookup_delete/3` runs the same arms and has no row:
# no test reaches it on a variant table yet.
TARGETS = [
    "test/core_lang/test_s13refu.jl",
    "test/core_lang/test_qlfb.jl",
]
Q = "src/pl-qlf.jl"
R = "src/pl-trie.jl"
B = "src/pl-tabling.jl"
MUTANTS = [
    dict(id="S13REFU-A1 the loader does not pack T_ATOM's operand (KILL `_qlf_operand!`)",
         file=Q, targets=TARGETS,
         old='            name === :T_ATOM || name === :T_TRY_ATOM\n            push!(b.codes, atom_operand(lit, isatom ? w : word(0)))\n',
         new='            name === :T_TRY_ATOM\n            push!(b.codes, atom_operand(lit, isatom ? w : word(0)))\n'),
    dict(id="S13REFU-A2 the loader does not pack T_TRY_ATOM's operand (KILL `_qlf_operand!`)",
         file=Q, targets=TARGETS,
         old='            name === :T_ATOM || name === :T_TRY_ATOM\n            push!(b.codes, atom_operand(lit, isatom ? w : word(0)))\n',
         new='            name === :T_ATOM\n            push!(b.codes, atom_operand(lit, isatom ? w : word(0)))\n'),
    dict(id="S13REFU-A3 the saver takes T_ATOM's operand for a literal index (KILL `_qlf_save_operand!`)",
         file=Q, targets=TARGETS,
         old="                name === :T_ATOM || name === :T_TRY_ATOM\n            )\n",
         new="                name === :T_TRY_ATOM\n            )\n"),
    dict(id="S13REFU-A4 the saver takes T_TRY_ATOM's operand for a literal index (KILL `_qlf_save_operand!`)",
         file=Q, targets=TARGETS,
         old="                name === :T_ATOM || name === :T_TRY_ATOM\n            )\n",
         new="                name === :T_ATOM)\n"),
    dict(id='S13REFU-V1 trie_delete/3 skips the engine arms (KILL s13r02 r1, r2)',
         file=R, targets=TARGETS[:1],
         old='            reset_variant_node(ld, tr, nid)     # DIVERGES (representation): the engine arms of the release chain, see `reset_answer_table`\n',
         new=''),
    dict(id='S13REFU-V2 trie_destroy/1 skips the engine arms (KILL s13r02 r3)',
         file=R, targets=TARGETS[:1],
         old='    (tr.flags & TRIE_ISVARIANT) != 0 && map_trie_node(tr, 1, reset_variant_tables(ld))\n',
         new=''),
    dict(id="S13REFU-V3 the node's reset leaves the IDG node (KILL s13r02 r1)",
         file=B, targets=TARGETS[:1],
         old='        reset_answer_table_worklist(ld, atrie, flags)\n        reset_answer_table_idg(ld, atrie, flags)\n        reset_answer_table_tracked(ld, atrie)\n    end\n\n    return nothing\nend\n\n# ORIGINAL (S13EH): the `map_trie_node`',
         new='        reset_answer_table_worklist(ld, atrie, flags)\n        reset_answer_table_tracked(ld, atrie)\n    end\n\n    return nothing\nend\n\n# ORIGINAL (S13EH): the `map_trie_node`'),
    dict(id="S13REFU-V4 a shared table's IDG node is refused in the chain (KILL s13r02 r2, s13r03)",
         file=B, targets=TARGETS[:1],
         old='        ((atrie.flags & TRIE_ISSHARED) != 0 && gd.halt_cleaning != CLN_DATA) ||\n',
         new=''),
]
