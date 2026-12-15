# TAG1 C7 handoff (wip/lane-tag1ar1d, on C6 tip 6a6aeaa40): FINDINGS ONLY, NO SOURCE EDIT WRITTEN

STATE: nothing edited in src/ or test/ (the context cap was reached after the reading). This file is the only change.
NOTHING RUN (no Julia, no warm.sh, no daemon), NOTHING PUSHED. The next agent writes the piece below as ONE commit.
Scope check done: every file of swipl-devel bb4ccf71, 0bf03c7f, 68cef48b was compared with the kernel. The Q1(a) deferrals stand
(pointer integers, is_address/1, VMIs, PL_TYPE_PTRINT, library/error.pl `address` type = vendored file, not ours); the kernel keeps
indirects in a side table, so copyterm RELOC_BM, the tabling handle slots (TBL_HANDLE_BITS), qlf_mpq_load, VM_globalIndirectFromCode,
bignum_index have no kernel counterpart. What is LEFT is below: three LITERAL-7 / BIT-POSITION misses of C1..C6 that make existing
tests and one hash wrong at LMASK_BITS 8. Anchor check: a python3 -I script (count of each mutant `old` in its file over all
tools/mutants/*.py) gives the same failing lists at ec694e9b4 and at HEAD (ARGINL-D3, AV6, BLOB-M8, FRAMEWATCH, P1-A9, Q10C, S1-65, V9g CT4
and FILESEX/LB4A3 for files not in the archive): TAG1 broke no other list's anchor.

## PIECE 1 (behaviour, real): pointerHashValue must shift by the literal 7
- Upstream os/pl-table.h has `#define PTR_HASH_SHIFT 7` (a LITERAL, "drop alignment and tag bits") and
  `pointerHashValue(p, size) = (((p >> PTR_HASH_SHIFT) ^ (p >> (PTR_HASH_SHIFT+5)) ^ p) & (size-1))`, the same text at the pin
  18168e629eab (line 333) and at af9e2e7e (line 334). It does NOT follow LMASK_BITS.
- src/pl-funct.jl:576-579 writes `(p >> LMASK_BITS) ⊻ (p >> (LMASK_BITS + 5)) ⊻ p`: equal at LMASK_BITS 7, WRONG since C1 (8): the
  bucket order of every os/pl-table.jl table keyed by atom/functor words (current_op/3, current_module/1, ...) moved. Callers:
  src/os/pl-table.jl:233, :277.
- Edit: above the function add
  `# PORT: pl-table.h PTR_HASH_SHIFT` / docstring (a literal 7 upstream, not LMASK_BITS) / `const PTR_HASH_SHIFT = 7`
  and use `PTR_HASH_SHIFT` and `PTR_HASH_SHIFT + 5` in `pointerHashValue`. Header of the file already names pl-table.h markers.
- Test: test/core_lang/test_htable.jl (header line 4 already says `p >> 7`, `p >> 12`): add a testset with `LK.pointerHashValue` rows
  for keys >= 128 (python3: `((p>>7)^(p>>12)^p)&(size-1)`, and the shift-8 values to confirm each row differs) and one enumeration row
  (`_ht_entries` of a `newHTable(16)` with 4 keys >= 128 whose bucket order differs under shift 8). Derive every number with python3 -I
  from the C text; say so in the comment (no oracle).
- Mutant: tools/mutants/PLTABLE.py has TH = test_htable.jl, TARGETS = [TH], file `src/os/pl-table.jl`; the new `old` lives in
  src/pl-funct.jl, so put the row in tools/mutants/TAG1.py (TARGETS gains test_htable.jl; D-0238: also name any other test that reads table
  order: test_current_op_swipl.jl mentions HTable/pl-table) `old="const PTR_HASH_SHIFT = 7\n"`, `new="const PTR_HASH_SHIFT = 8\n"`; each `old`
  once in its file; `python3 -I tools/mutate_ci.py plan tools/mutants/TAG1.py` count = rows (53 + new) and `python3 -I tools/test_mutate_ci.py` OK.
- static_analysis_manifest.jl already has `(LK.pointerHashValue, Tuple{UInt64, Int}, true)`: unchanged (a const needs no row).

## PIECE 2 (test, real): test/core_lang/test_gc_trail.jl models the entry with a literal shift of 7
The kernel tags a trail entry as `consPtr(pos, STG_GLOBAL[|TAG_TRAILVAL])` = `pos << LMASK_BITS` (src/pl-gctrail.jl:21-23, pl-inline.jl:26),
now bit 8. The independent model of the test still has 7:
- line 4 (header comment) `(pos << 7) | 8` / `| 9`; line 23 docstring "position at bit 7"; line 26 `_gt_tag_model`: `(((e >> 3) << 7) | 0x09)`,
  `... | 0x08`; line 29-30 `_gt_untag_model`: `(w >> 7) << 3`; line 217 `(UInt64(7) << 7) | 0x10`; line 236 `Int(ld.gstack[p] >> 7)` in `_gt_chain`.
- Change every literal 7 of those lines to 8 (keep them LITERAL: the model is independent of the kernel; the docstrings say "bit 8").
  Then every comparison `ld.trail == vcat(_gt_tag_model...)` holds again. Check the file for other bit literals by reading it once
  (`git grep -n -E '<< ?7|>> ?7'` found only these).

## PIECE 3 (comments, stale bit positions at LMASK_BITS 8; MARK_MASK is bit 6, FIRST_MASK bit 7, F_ARITY at 8-12, payload from 8)
- src/pl-prims.jl:996-1001 ("THE BITS"): `MARK_MASK (bit 5) | FIRST_MASK (bit 6) | payload from bit LMASK_BITS = 7`, "arity at bits 7-11",
  "position also from bit 7", "FIRST_MASK (bit 6)", "MARK_MASK (bit 5)", "`isFunctor`/`tagex` read bits 0-4": now bits 0-5 (tag 0-2,
  storage 3-4, variant bit 5; MARK 6, FIRST 7; arity 8-12 (F_ARITY_BITS 5); payload from bit 8; `tagex` reads bits 0-5, `isRef`/`tag` 0-2).
  The two constants after it (`ACYCLIC_TEMP_MASK = FIRST_MASK`, `ACYCLIC_PERM_MASK = MARK_MASK`) are symbolic: no code edit.
- src/pl-attvar.jl:991-992: "MARK_MASK, bit 5 ... the payload from bit 7" -> bit 6, bit 8.
- src/pl-gccompact.jl:96: "bits 5-6 of an untagged entry are its position" -> bits 6-7 (the untagged entry's position starts at bit 3,
  pl-gctrail.jl:22-23, so MARK and FIRST at 6-7 are inside it).
- docs/architecture.md:6232-6235: "MARK_MASK, bit 5", "MARK 5, FIRST 6, payload from 7" -> 6, 7, 8 (same sentence as pl-attvar.jl).
- Left as they are (checked): src/pl-rec.jl:180/195 quote upstream's own comment `(n<<7)`; pl-gc*.jl and pl-incl.jl texts already
  say bits 6-7; test_htable.jl:4 is correct; test_gc_compact.jl `_GC6_BITS = 0x1f` (tag+storage of a heap word, no variant bit there).

## Checked and not edited (oracle or decision)
Everything of the C6 ORACLE-PROBE LIST stands (term_hash/variant_sha1 pins, succ/random .out files, text corpora edge entries, index edge
row, max_tagged_integer flag). test/core_text/text_corpora_testlib.jl:118-120 and db/test_index_swipl.jl:252,263 stay (valid inputs).
tools/mutants/AR1.py R17/R18/R25 and SETRANDOM.py R18/R25 id texts name rows past the new edge too: still kill, no edit.

## UNRUN CHECKLIST (for C7 once written; the C4/C6 checklists stand)
fmt, `tools/warm.sh check`; per file on all three term types: test_htable.jl, test_gc_trail.jl (and test_gc_sweep, test_gc_compact,
test_current_op_swipl for the table change); `test/test_type_discipline.jl`; `tools/pkgtest_way.sh <file>` one at a time per changed test
file; pubscan `ec694e9b4..HEAD`; the D-0164 grep over diff and messages; then mutants/TAG1 push, branch-gate, gate/tag1 at the same SHA.
Commit message (stage and commit in two calls, ending `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`) must avoid the
hook-banned words. DAEMON: none used. lanes.conf untouched. No marker, no escape comment.
