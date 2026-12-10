# TAG1 C2 handoff (wip/lane-tag1ar1, on C1 42b5e9ce2)

STATE: EDITED AND COMMITTED, NOTHING RUN (no Julia, no daemon, no warm.sh), NOTHING PUSHED.

DONE (the hash sites of the 8-bit cell mask, upstream af9e2e7e = bb4ccf71; the pin 18168e62 has none of them):
- src/pl-index.jl `hashIndex`: `key >>= CELL_VAL_SHIFT` before the fold (pl-index.c:188). 5 callers unchanged (lines of hashIndex).
- src/pl-trie.jl `child_hash`: `UInt64(key >> CELL_VAL_SHIFT)` (pl-trie.c:568). block_find, index_entry call it.
- src/pl-inline.jl `clean_index_key`: `key = nonFunctorKey(key)` (upstream's text; value-identical to `key &= ~STG_GLOBAL`).
- src/pl-trie.jl `isRecord`: comment only. Upstream af9e2e7e tests `(w & 0x7) == 0 && !isAtom(w)` for 8-aligned pointers; the kernel's record word
  is `index << 2`, so the 0x3 test stays (named in the DIVERGES text). No second-thread or GC state is read by any of the three functions.
- Tests: test_index_words.jl (testset "hashIndex hashes the key without its 8 cell mask bits ...": buckets pinned from python3, mask bits do not move
  a bucket, the fold at 1024 buckets with keys >= 2^54, clean_index_key rows); test_trie_swipl.jl (new last testset "child_hash hashes the key ...",
  slots pinned from python3; the wrap rows moved from keys 36/73 to 21/55, which start at slot 31 of 32 under the new hash).
- tools/mutants/TAG1.py: H1..H9 (H3 declared EQUIVALENT: a logical shift commutes with xor), TARGETS = union of the layout, the four index and the
  seven trie files; L8 (CELL_VAL_SHIFT) now lists the index and trie files too (D-0238). `python3 -I tools/mutate_ci.py plan tools/mutants/TAG1.py`
  exits 0, 39 mutants; each `old` counted once by a python3 -I script.
- tools/mutants/TRIE1.py: only the text of TR1-C15 / TR1-C16 (the numbers 43/86 -> 40/80, keys 36/73 -> 21/55). Their `old`/`new` are unchanged.

LEFT (not C2):
- C3: is_portable_constant (pl-comp.jl), the GC comment sites, the pointer-integer DIVERGES blocks of design note 4.3.
- Trie keys of a rational: `indirect_tagex` (pl-trie.jl, ~1170) answers TAGEX_INDIRECT_INT for it; upstream af9e2e7e has TAGEX_INDIRECT_MPQ in
  unify_key (pl-trie.c:3285) and the trie compile (5031); `unify_key` (~2043) and the compile (~3538) need the case with it. Not done: not a hash.
- The `_tk` docstring in test_trie_swipl.jl says `tagex(key) = key & 0x1f` (stale since C1: TAGEX_MASK is 0x3f).
- UNRUN: fmt (lines were hand-wrapped to 92), check, the three term types of test_index_words.jl / test_trie_swipl.jl, test_type_discipline.jl,
  tools/pkgtest_way.sh per changed file, mutants push. Expected values were derived with python3, not Julia: a mismatch is a typo in a pin to
  re-derive, then to read as a finding.
