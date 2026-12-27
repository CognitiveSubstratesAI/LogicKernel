# ORIGINAL: ALLOC3's mutant list; the code is a port of pl-trie.c block_index, release_trie_value, destroy_ukey_state, clear_trie_gen_state and gen_state_leaf
# (pin 18168e62: :544-548, :2451-2461, :3046-3050, :3536-3542, :4099-4104), src/pl-trie.jl.
# tools/mutants/ALLOC3.py -- fifteen mutants of the five functions; run with `tools/mutate.sh run-in-tree tools/mutants/ALLOC3.py <targets>` (CI fans out).
# ALLOC3-B1/B2: block_index hands out a copy / index_entry fills a copy: the index stays empty, block_find finds nothing past the linear range.
#   KILL: test_alloc3_trie.jl "block_index" (idx === b.index; the index holds every position) and every trie file that grows a block past 8 children.
# ALLOC3-R1/R2/R3: release_trie_value destroys a trie WITH a symbol / empties without marking the trie destroyed / release_value names the wrong registry slot.
#   KILL: test_alloc3_trie.jl "release_trie_value" and "release_value" (magic, node_count of both tries).
# ALLOC3-D1/D2/D3: destroy_ukey_state leaves its variables / attvar cells / argument stack. KILL: test_alloc3_trie.jl "destroy_ukey_state".
# ALLOC3-C1/C2: clear_trie_gen_state returns false / does not release the state. KILL: test_alloc3_trie.jl "clear_trie_gen_state".
# ALLOC3-G1/G2: gen_state_leaf reads the first choice / the one below the top. KILL: test_alloc3_trie.jl "gen_state_leaf".
# NOT LISTED, with the reason: the calls of destroy_ukey_state in unify_trie_path! and unify_trie_term (the state is dropped right after: no observable
#   difference, an equivalent mutant); the FRG_CUTTED call of clear_trie_gen_state in trie_gen_raw and the `gen_state_leaf` call there are listed as W1/W2:
#   they are killed only if a trie_gen file checks a leak or a deep path; if either SURVIVES, that is the finding (no existing row watches the cut state).
# TARGETS (audit D-0238): every test file that exercises the mutated code. block_find/index_entry and release_value run in every trie and tabling file;
#   trie_gen_raw (clear_trie_gen_state, gen_state_leaf, unify_trie_path!) in the trie_gen and trie files and the tabling files that enumerate answers.
# Every `old` was counted EXACTLY once in src/pl-trie.jl (python3 -I, src.count(old) == 1) at the tip of wip/alloc3; `new` != `old`; no duplicate id.
A3 = "test/core_lang/test_alloc3_trie.jl"
TRIE = [
    "test/core_lang/test_trie_swipl.jl", "test/core_lang/test_trie_gen_swipl.jl",
    "test/core_lang/test_trie_preds_swipl.jl", "test/core_lang/test_trie_attvar_swipl.jl",
    "test/core_lang/test_trie_compiled_swipl.jl", "test/core_lang/test_trie_property_idg_swipl.jl",
]
TAB = [
    "test/core_lang/test_tabling_triech_swipl.jl", "test/core_lang/test_tabling_abolish_swipl.jl",
    "test/core_lang/test_tabling_idg_swipl.jl", "test/core_lang/test_tabling_answers_swipl.jl",
    "test/core_lang/test_tabling_variant_swipl.jl", "test/core_lang/test_tabling_tb5rows_swipl.jl",
    "test/core_lang/test_tabling_tb9rows_swipl.jl",
]
TARGETS = [A3] + TRIE + TAB


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


F = "src/pl-trie.jl"
MUTANTS = [
    m("ALLOC3-B1 block_index returns a copy of the index (aimed by test_alloc3_trie.jl, the row block_index: idx === b.index)", F,
      "@inline block_index(b::trie_children_block)::Vector{UInt32} = b.index",
      "@inline block_index(b::trie_children_block)::Vector{UInt32} = copy(b.index)",
      [A3] + TRIE),
    m("ALLOC3-B2 index_entry fills a copy of the index (aimed by test_alloc3_trie.jl: the index holds every position)", F,
      "    index = block_index(b)\n    while index[h + 1] != 0",
      "    index = copy(block_index(b))\n    while index[h + 1] != 0",
      [A3] + TRIE),
    m("ALLOC3-R1 release_trie_value destroys a trie that has a symbol (aimed by test_alloc3_trie.jl, the row release_trie_value: a symbol keeps the trie)", F,
      '        PL_unregister_atom(gd.atoms, symbol, ld)             # PL_unregister_atom(symbol)\n',
      '        PL_unregister_atom(gd.atoms, symbol, ld)             # PL_unregister_atom(symbol)\n        trie_destroy(gd, t, ld)\n',
      [A3] + TAB),
    m("ALLOC3-R2 release_trie_value empties the trie but does not mark it destroyed (aimed by test_alloc3_trie.jl: tr.magic == TRIE_CMAGIC)", F,
      '    else\n        trie_destroy(gd, t, ld)\n    end',
      '    else\n        trie_empty(gd, t, ld)\n    end',
      [A3] + TAB),
    m("ALLOC3-R3 release_value releases the first trie of the registry whatever the value names (aimed by test_alloc3_trie.jl, the row release_value)", F,
      '        release_trie_value(gd, valueTriePtr(tr.registry, value), ld)',
      '        release_trie_value(gd, valueTriePtr(tr.registry, UInt64(1) << 3), ld)',
      [A3] + TAB),
    m("ALLOC3-D1 destroy_ukey_state keeps the numbered variables (aimed by test_alloc3_trie.jl, the row destroy_ukey_state)", F,
      "    empty!(st.vars) ",
      "    nothing; ",
      [A3]),
    m("ALLOC3-D2 destroy_ukey_state keeps the attvar cells (aimed by test_alloc3_trie.jl, the row destroy_ukey_state)", F,
      "    empty!(st.attrs)\n    empty!(st.astack)",
      "    empty!(st.astack)",
      [A3]),
    m("ALLOC3-D3 destroy_ukey_state keeps the argument stack (aimed by test_alloc3_trie.jl, the row destroy_ukey_state)", F,
      "    empty!(st.astack) ",
      "    nothing; ",
      [A3]),
    m("ALLOC3-C1 clear_trie_gen_state returns false (aimed by test_alloc3_trie.jl, the row clear_trie_gen_state: rc == FTRUE)", F,
      '    clear_trie_state!(gd, pool, k, ld)\n    return FTRUE\nend',
      '    clear_trie_state!(gd, pool, k, ld)\n    return FFALSE\nend',
      [A3] + TRIE),
    m("ALLOC3-C2 clear_trie_gen_state does not release the state (aimed by test_alloc3_trie.jl: the state, its pool slot and the trie reference stay)", F,
      '    clear_trie_state!(gd, pool, k, ld)\n    return FTRUE\nend',
      '    return FTRUE\nend',
      [A3] + TRIE),
    m("ALLOC3-G1 gen_state_leaf reads the first choice (aimed by test_alloc3_trie.jl, the row gen_state_leaf: nch 2 and 3)", F,
      "@inline gen_state_leaf(st::trie_gen_state)::Int = st.choices[st.nch].child",
      "@inline gen_state_leaf(st::trie_gen_state)::Int = st.choices[1].child",
      [A3] + TRIE),
    m("ALLOC3-G2 gen_state_leaf reads the choice below the top (aimed by test_alloc3_trie.jl: nch 1 is out of range)", F,
      "@inline gen_state_leaf(st::trie_gen_state)::Int = st.choices[st.nch].child",
      "@inline gen_state_leaf(st::trie_gen_state)::Int = st.choices[st.nch - 1].child",
      [A3] + TRIE),
    m("ALLOC3-W1 trie_gen_raw's FRG_CUTTED does not release the state (aimed by the trie_gen files; survives if no row watches the cut state)", F,
      '        return clear_trie_gen_state(gd, pool, PL_foreign_context_address(PL__ctx), ld)',
      '        return FTRUE',
      TRIE + TAB),
    m("ALLOC3-W2 trie_gen_raw takes the first choice's child as the leaf (aimed by the trie_gen files: a path of several keys)", F,
      "            nid = gen_state_leaf(st)",
      "            nid = st.choices[1].child",
      TRIE + TAB),
    m("ALLOC3-W3 unify_trie_path! goes on past a key that did not unify (aimed by the trie_gen files)", F,
      "        rc != BOOLEX_TRUE && break",
      "        rc != BOOLEX_TRUE && continue",
      TRIE + TAB),
]
