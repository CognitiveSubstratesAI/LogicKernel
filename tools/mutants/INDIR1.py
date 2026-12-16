# ORIGINAL: INDIR1's mutant list - the ports of pl-indirect.c clean_block, bump_ref, allocate_indirect_block have no swipl-devel mutant list of their own.
# tools/mutants/INDIR1.py - the mutation battery of src/pl-trie.jl's indirect table: the INDIRECT_* macros, new_indirect_table, clean_block,
# destroy_indirect_table (and its caller clear_nodes), bump_ref, allocate_indirect_block and intern_indirect's counts and block opening.
# Format: tools/mutate_drive.py's (as MISC4.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`, `targets`. Written edit-only (no Julia ran);
# the kill each id names is the assertion DESIGNED to fail in T = test/core_lang/test_indir1.jl; the verdicts are the battery's.
# `old` was counted EXACTLY once in src/pl-trie.jl by a python3 -I script at the tip of wip/indir1; RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# TARGETS (audit D-0238): every test file that runs the mutated code: the indirect table is built by every trie test and by every tabling test that
# makes a trie (clear_nodes -> destroy_indirect_table); the list is the files that name a trie function in test/core_lang and test/db.
# NOT LISTED (no row): the wildcard loop of `intern_indirect` (the reference term type keys every value, so no test reaches it); `if tab.blocks[i + 1]`
# in destroy_indirect_table (turning it into `if true` makes clean_block count a block with no entries: 0, so the sum is the same: EQUIVALENT);
# `if !tab.blocks[idx + 1]` in allocate_indirect_block (`if true` sets the flag again: EQUIVALENT).
T = "test/core_lang/test_indir1.jl"
TRIES = [
    "test/core_lang/test_leftrows12.jl",
    "test/core_lang/test_q10b_swipl.jl",
    "test/core_lang/test_tabling_a1_guard.jl",
    "test/core_lang/test_tabling_answer_insert_upstream_swipl.jl",
    "test/core_lang/test_tabling_idg_swipl.jl",
    "test/core_lang/test_tabling_s5_guard.jl",
    "test/core_lang/test_tabling_tabling_upstream_a_swipl.jl",
    "test/core_lang/test_tabling_tabling_upstream_c_swipl.jl",
    "test/core_lang/test_tabling_tb4rows2_swipl.jl",
    "test/core_lang/test_tabling_tb6rows_swipl.jl",
    "test/core_lang/test_tabling_tb7_wb.jl",
    "test/core_lang/test_tabling_tb8rows_swipl.jl",
    "test/core_lang/test_tabling_tb9rows_swipl.jl",
    "test/core_lang/test_tabling_transaction_wb_swipl.jl",
    "test/core_lang/test_tabling_triech_swipl.jl",
    "test/core_lang/test_tabling_variant_swipl.jl",
    "test/core_lang/test_tabling_worklist_swipl.jl",
    "test/core_lang/test_trie_attvar_swipl.jl",
    "test/core_lang/test_trie_compiled_swipl.jl",
    "test/core_lang/test_trie_gen_swipl.jl",
    "test/core_lang/test_trie_preds_swipl.jl",
    "test/core_lang/test_trie_property_idg_swipl.jl",
    "test/core_lang/test_trie_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
]
TARGETS = [T] + TRIES
R = "src/pl-trie.jl"


def m(id, file, old, new, targets, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=targets, **kw)


MUTANTS = [
    m("INDIR1-M1 the VALID bit is bit 29 (aimed by T's testset macros: INDIRECT_VALID_REFERENCE == 0x40000000)", R,
      "const INDIRECT_VALID_REFERENCE = UInt32(0x1) << 30\n",
      "const INDIRECT_VALID_REFERENCE = UInt32(0x1) << 29\n", TARGETS),
    m("INDIR1-M2 the state mask is one bit (aimed by T's macros: INDIRECT_IS_FREE(0x80000000) false)", R,
      "const INDIRECT_STATE_MASK = UInt32(0x3) << 30\n",
      "const INDIRECT_STATE_MASK = UInt32(0x1) << 30\n", TARGETS),
    m("INDIR1-M3 the count mask drops the VALID bit only (aimed by T's macros: INDIRECT_REF_COUNT(0xFFFFFFFF) == 0x3FFFFFFF)", R,
      "const INDIRECT_REF_COUNT_MASK = ~INDIRECT_STATE_MASK\n",
      "const INDIRECT_REF_COUNT_MASK = ~INDIRECT_VALID_REFERENCE\n", TARGETS),
    m("INDIR1-N1 one preallocated block too few (aimed by T: blocks == five true flags then false)", R,
      "    for i in 0:(MSB(PREALLOCATED_INDIRECT_BLOCKS) - 1)\n",
      "    for i in 0:(MSB(PREALLOCATED_INDIRECT_BLOCKS) - 2)\n", TARGETS),
    m("INDIR1-C1 clean_block counts slot 0 (aimed by T: clean_block(tab, 0, 32) == 31)", R,
      "    lo = max(first, 1)                                          # b = block\n",
      "    lo = first                                                  # b = block\n", TARGETS),
    m("INDIR1-C2 clean_block counts past the last indirect (aimed by T: clean_block(tab, 128, 128) == 3)", R,
      "    hi = min(first + size - 1, length(tab.values))              # end = block+size\n",
      "    hi = first + size - 1                                       # end = block+size\n", TARGETS),
    m("INDIR1-C3 clean_block answers a negative count for a block past the end (aimed by T: clean_block(tab, 256, 256) == 0)", R,
      "    return max(hi - lo + 1, 0)                                  # each `if ( b->data ) PL_free(b->data)`\n",
      "    return hi - lo + 1                                          # each `if ( b->data ) PL_free(b->data)`\n", TARGETS),
    m("INDIR1-D1 destroy_indirect_table walks the blocks with the wrong size (aimed by T: the @assert on the sum, 70 values destroyed)", R,
      "                bs = 1 << i\n",
      "                bs = 1 << (i + 1)\n", TARGETS),
    m("INDIR1-D2 destroy_indirect_table counts the preallocated array from number 1 with a slot too many (aimed by T: the @assert on the sum)", R,
      "        freed = clean_block(tab, 0, PREALLOCATED_INDIRECT_BLOCKS)\n",
      "        freed = clean_block(tab, 1, PREALLOCATED_INDIRECT_BLOCKS)\n", TARGETS),
    m("INDIR1-D3 destroy_indirect_table keeps the counts (aimed by T: isempty(tab.references) after the destroy)", R,
      "        empty!(tab.references)\n",
      "        nothing\n", TARGETS),
    m("INDIR1-D4 destroy_indirect_table keeps the block flags (aimed by T: !any(tab.blocks) after the destroy)", R,
      "        fill!(tab.blocks, false)\n",
      "        nothing\n", TARGETS),
    m("INDIR1-D5 clear_nodes does not destroy the table (aimed by T: empty_trie leaves tr.indirects === nothing and the table empty; test_trie_swipl.jl _tr_clear_rows)", R,
      "    destroy_indirect_table(tr)\n    resize!(tr.nodes, 1)  ",
      "    resize!(tr.nodes, 1)  ", TARGETS),
    m("INDIR1-B1 bump_ref adds two (aimed by T: the count of a value found twice is 3)", R,
      "            tab.references[i] = refs + UInt32(1)\n",
      "            tab.references[i] = refs + UInt32(2)\n", TARGETS),
    m("INDIR1-B2 bump_ref answers true for an indirect that lost VALID (aimed by T: !bump_ref(tab, 2, 4))", R,
      "            INDIRECT_IS_VALID(refs) || return false\n",
      "            INDIRECT_IS_VALID(refs) || return true\n", TARGETS),
    m("INDIR1-A1 allocate_indirect_block does not set the flag (aimed by T: tab.blocks[6] after allocate_indirect_block(tab, 5))", R,
      "        tab.blocks[idx + 1] = true\n",
      "        nothing\n", TARGETS),
    m("INDIR1-A2 the block of a new indirect is looked up one number early (aimed by T: block 5 is open at the 32nd value, not the 31st)", R,
      "    idx = MSB(length(tab.values) + 1)                           # reserve_indirect: idx = MSB(index)\n",
      "    idx = MSB(length(tab.values))                               # reserve_indirect: idx = MSB(index)\n", TARGETS),
    m("INDIR1-I1 a new indirect starts without the RESERVED bit (aimed by T: references == VALID | RESERVED | 1)", R,
      "        tab.references, UInt32(1) | INDIRECT_VALID_REFERENCE | INDIRECT_RESERVED_REFERENCE\n",
      "        tab.references, UInt32(1) | INDIRECT_VALID_REFERENCE\n", TARGETS),
    m("INDIR1-I2 a value found in its bucket is not counted (aimed by T: references[1] == VALID | RESERVED | 3)", R,
      "bump_ref(tab, i, ref) &&\n                    return consTagged(i, indirect_tagex(v))\n            end\n        end\n",
      "true &&\n                    return consTagged(i, indirect_tagex(v))\n            end\n        end\n", TARGETS),
    m("INDIR1-I3 a value whose state lost VALID is still answered (aimed by T: intern_indirect of 3.5 is 0 after references[1] loses VALID)", R,
      "                INDIRECT_IS_VALID(ref) && gnd_equal(tab.values[i], v) &&\n                    bump_ref(tab, i, ref) &&\n                    return consTagged(i, indirect_tagex(v))\n            end\n        end\n",
      "                gnd_equal(tab.values[i], v) &&\n                    bump_ref(tab, i, ref) &&\n                    return consTagged(i, indirect_tagex(v))\n            end\n        end\n", TARGETS),
]
