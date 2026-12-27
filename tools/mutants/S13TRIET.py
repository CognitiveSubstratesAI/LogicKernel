# ORIGINAL: S13TRIET's mutant list; no swipl-devel counterpart.
# tools/mutants/S13TRIET.py: trie_lookup_delete/3, forAtomsInCodes' two operand forms, freeCodesDefinition! and pc_call_site.
# Run ONCE, in CI (.github/workflows/mutation.yml). Verdicts: none yet.
TARGETS = [
    "test/core_lang/test_s13refu.jl",
    "test/core_lang/test_surge_s24_class_a_swipl.jl",
    "test/compile/test_foratoms.jl",
]
R = "src/pl-trie.jl"
C = "src/pl-comp.jl"
TRIE = TARGETS[:2]
ATOMS = TARGETS[2:]
MUTANTS = [
    dict(id="S13TRIET-L1 trie_lookup_delete/3 skips the engine arms (KILL s13triet01)",
         file=R, targets=TARGETS[:1],
         old='            reset_variant_node(ld, tr, node)    # DIVERGES (representation): see `reset_answer_table`\n            trie_delete(gd, tr, node, true, ld)\n',
         new='            trie_delete(gd, tr, node, true, ld)\n'),
    dict(id="S13TRIET-L2 trie_lookup_delete/3 deletes nothing (KILL s13triet01, s24 lookup_delete)",
         file=R, targets=TRIE,
         old='            reset_variant_node(ld, tr, node)    # DIVERGES (representation): see `reset_answer_table`\n            trie_delete(gd, tr, node, true, ld)\n',
         new='            reset_variant_node(ld, tr, node)    # DIVERGES (representation): see `reset_answer_table`\n'),
    dict(id="S13TRIET-L3 the value is looked up from the root of the trie, not from the node of Index (KILL s24 lookup_delete)",
         file=R, targets=TRIE,
         old='        rc, node = trie_lookup(ld, tr, root, -(A3 + 1), false, nothing)\n',
         new='        rc, node = trie_lookup(ld, tr, 0, -(A3 + 1), false, nothing)\n'),
    dict(id="S13TRIET-L4 the value lookup adds a missing node (KILL s24 lookup_delete: a value that is not there)",
         file=R, targets=TRIE,
         old='        rc, node = trie_lookup(ld, tr, root, -(A3 + 1), false, nothing)\n',
         new='        rc, node = trie_lookup(ld, tr, root, -(A3 + 1), true, nothing)\n'),
    dict(id="S13TRIET-L5 a miss answers true (KILL s24 lookup_delete)",
         file=R, targets=TRIE,
         old='    return trie_error(ld, rc, A1) ? FTRUE : FFALSE\nend\n\n# ---- COMPILED TRIES',
         new='    return trie_error(ld, rc, A1) ? FTRUE : FTRUE\nend\n\n# ---- COMPILED TRIES'),
    dict(id="S13TRIET-A1 a packed T_ATOM operand is read as an atom word (KILL foratoms H4b)",
         file=C, targets=ATOMS,
         old='    return (op >> 32) == 0 ? word(op) : atom_operand_word(op)\n',
         new='    return word(op)\n'),
    dict(id="S13TRIET-A2 a raw T_ATOM operand is read as a packed one (KILL foratoms H4)",
         file=C, targets=ATOMS,
         old='    return (op >> 32) == 0 ? word(op) : atom_operand_word(op)\n',
         new='    return atom_operand_word(op)\n'),
    dict(id="S13TRIET-A3 T_ATOM of an opaque literal calls func with 0 (KILL foratoms H4b)",
         file=C, targets=ATOMS,
         old='            w = _trie_atom_word(PC.codes[PC.pc + 1])\n            if w != 0 && !func(w)\n',
         new='            w = _trie_atom_word(PC.codes[PC.pc + 1])\n            if !func(w)\n'),
    dict(id="S13TRIET-A4 $xr_member gives nothing for a packed t_atom (KILL foratoms H4b)",
         file=C, targets=ATOMS,
         old='        ((op == T_ATOM || op == T_TRY_ATOM) && (x >> 32) != 0)',
         new='        (false)'),
    dict(id="S13TRIET-A5 $xr_member takes a raw atom word for a packed operand (KILL foratoms H4b)",
         file=C, targets=ATOMS,
         old='        ((op == T_ATOM || op == T_TRY_ATOM) && (x >> 32) != 0)',
         new='        (op == T_ATOM || op == T_TRY_ATOM)'),
]
