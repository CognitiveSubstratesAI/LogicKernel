# TAG1 design note: the 8-bit cell mask and pointer integers (swipl-devel 68cef48b, bb4ccf71, 0bf03c7f)

Status: DESIGN ONLY. No TAG1 code is on this branch. Written 2026-12-08 on wip/lane-tag1ar1
(base ec694e9b4 = origin/main 7e38d7276 + 27 commits) as the short note audit D-0975 (1)(a) asked for
("a dedicated step that first writes a short design note"). Sources: evidence/R2/tag1_design.md and
tag1_r1_handoff.md of the audit channel (read in full), the git history of wip/tag1-sq (read), and the
current tree (grepped). Nothing was run: no Julia, no daemon.

## 1. What changes (upstream)

Three upstream commits, taken as ONE unit (they change the same layout):

- 68cef48b CLEANUP: prepares the pl-data.h macros.
- bb4ccf71 layout: `LMASK_BITS` 7 -> 8. A cell is value(bits 8..63) | F(7) | M(6) | V(5, `VARIANT_BIT`) |
  stg(3-4) | tag(0-2). `tagex(w)` = `w & (TAG_MASK|STG_MASK|VARIANT_BIT)`; `MARK_MASK` 1<<6, `FIRST_MASK` 2<<6;
  `KIND_MPQ = TAG_INTEGER|VARIANT_BIT`, `TAGEX_INDIRECT_MPQ`, `TAGEX_COUNT` 32 -> 64, `indKind`, `hasTag`,
  `CELL_VAL_SHIFT`, `isMarkedOrIndHdr`, `nonFunctorKey`; `MP_RAT_MASK` and the `mpq_*_stack` helpers are removed
  (rationals are told by the cell kind, not by a size-word bit); index key hash `key >>= CELL_VAL_SHIFT`
  (pl-index.c hashIndex) and `child_hash` (pl-trie.c).
- 0bf03c7f pointer integers: `consPtrInt`/`isPtrInt`/`TAGEX_PTRINT` (a tagged int with the variant bit),
  `PL_put_pointer`/`PL_unify_pointer`/`PL_get_pointer`, `is_address/1`, the compare order (a pointer integer
  sorts after the equal plain int), VMIs H_PTRINT/B_PTRINT/T_PTRINT/T_TRY_PTRINT, PL_TYPE_PTRINT in records,
  tabling handles (`delay_to_data`).
- Not part of it: 7ee122f5 (term_hash by value) stays a named DIVERGES in src/pl-termhash.jl.

These commits are swipl-devel commits: they are not in this repository's history, only their ports are.

## 2. What is on this branch and on origin/main (measured by grep and git, 2026-12-08)

TAG1: NOTHING. `src/pl-incl.jl:385 const LMASK_BITS = 7`, `MARK_MASK` `1<<5` (:397), `FIRST_MASK` `2<<5` (:522),
`MP_RAT_MASK` (:611) and `mpz_size_stack`/`mpq_size_stack` still defined; `VARIANT_BIT`, `isPtrInt`,
`consPtrInt`, `TAGEX_PTRINT`: no hit in src or test. The pin is still 18168e62 (10.1.20, tools/SWIPL_VERSION), so the
change is a sync to af9e2e7e (11.1.0) and belongs to the pin-move unit (its oracle must move first).
`tools/mutants/TAG1.py` does not exist on the branch.

AR1 (arithmetic compilation: A_* opcodes, compileArith!, set_arith_flag, limits): ALREADY ON origin/main by logic.
`A_ENTER` is in src/pl-vmi.jl, src/pl-comp.jl (compileArith!) and src/pl-wam.jl; the rebuilt line landed with the
b9 stack (commits b3ff9ad74 "AR1 rebased-line fixes ...", 322c97b9c "the merge of the AR1 line", 388fee9cf succ/2).
The old AR1 branches (wip/ar1 a468ccbd, wip/ar1-r4..r8, wip/ar1-costs, wip/ar1-pin2) are NOT ancestors of main and
never will be: their patch ids differ (the line was replayed as squashed steps), so `git cherry` marks every commit
`+`. Content check: `git diff wip/ar1-r8 HEAD` over the AR1 files shows only test_arith_swipl.jl (HEAD is ahead).
The only AR1 work not on main was wip/ar1-kill (726006e3f), 3 commits: see section 5.

## 3. Commit list of the TAG1 line (what exists, none on this branch)

Reference line wip/tag1-sq 74d1e464e = 52 commits over 930996b1c, the one scanned line (public-scan clean). Its core:
221e495bd "the TAG1 line as one commit: the newer upstream sync and the 8-bit mask word layout" (167 files,
+7091 -1669), then 50 follow-ups: pin headers and 11.1.0 oracle test pins (a5f55067e, fe6d19bfb, 24548a707, ...),
nul_terminated_text (96dc4e1ea, 7c7b23c2b, 3a0978b47), table sizeofTable (acab4c679), module destroy
(f5e61e399, 0599bf819), pl-funct.c functor table regeneration (bcf654b35), flag range error (b5b7ca5d8).
The earlier split form (before the squash) was: C1 cell layout constants (pl-incl.jl), C2 hashIndex/child_hash,
C3 is_portable_constant, then test_words.jl, test_trie_swipl.jl, pinned words and ranges, and
tools/mutants/TAG1.py (24 mutants, 22 die in test_words.jl, TAG1-G1 declared EQUIVALENT).

## 4. What conflicts with the current tree

`git merge-tree --write-tree HEAD wip/tag1-sq`: NOT clean, 26 conflicted paths: src/pl-incl.jl (the layout itself),
src/pl-atom.jl, pl-copyterm.jl, pl-error.jl, pl-event.jl, pl-fli.jl, pl-global.jl, pl-init.jl, pl-proc.jl, pl-setup.jl,
pl-termhash.jl, pl-thread.jl, pl-vmi.jl, src/os/pl-file.jl, test/core_lang/test_sortlist_swipl.jl,
test_stack_limit.jl, test/db/test_boot_image_swipl.jl, test/static_analysis_manifest.jl, tools/mutants/GroupFrw.py,
HF1.py, LandA2.py, TRIMST.py, TX1.py, docs/architecture.md, docs/g1gc_safe_points.md, docs/port_inventory.md.
Cause: the squash carries the whole 18168e62 -> af9e2e7e sync plus the layout, over a base (930996b1c) that is 326
commits behind; the tree gained the b9 stack, the thread block pieces and the class-A rows since. So the squash is
NOT a cherry-pick candidate and was not applied.

Known hazards, from the replay of 2026-11-25 (evidence/R2/tag1_r1_handoff.md):
1. src/pl-copyterm.jl term_to_fastheap_ex: `f(args)::R where {T} = ...` binds `where` to the return type only
   (UndefVarError T at load). Fix = the long `function` form. Not on this tree (the sync packet that adds the method is not in this tree yet).
2. test pins of literal words, ranges and bit positions move with the layout: test_words.jl, test_tagged_ints.jl,
   test_arith_*, test_prolog_flag_swipl (min/max_tagged_integer come from the ORACLE), test_portable_smallint_swipl
   (live oracle testset), test_head/body_code_swipl (H_SMALLINT near +-2^24 / 2^55), test_numbervars_cells,
   test_record_swipl, test_gc_* (symbolic, expected unchanged), bucket-order pins of the trie and index tests.
3. Named DIVERGES blocks that the real code must REPLACE (not add to): pl-comp.jl (6 pointer-integer sites,
   is_portable_constant compares the word), pl-index.jl hashIndex, pl-trie.jl child_hash / unify_key /
   extern_indirect, pl-fli.jl PL_get_pointer, pl-error.jl PL_get_pointer_ex, pl-prims.jl compare_primitives and
   is_address/1, pl-rec.jl PL_TYPE_PTRINT, pl-vmi.jl (VMIs not declared), the pl-gc*.jl sites (ttag is
   value-identical; isMarkedOrIndHdr, indKind), pl-tabling.jl, pl-qlf.jl, pl-termhash.jl, the pl-incl.jl header.
4. `PLMINTAGGEDINT32` must stay -(1<<24) (term_hash values depend on it).
5. The old TAGGED-56 branch (oracle-tag) is a subset: take its call-site edits (`inTaggedNumRange` as
   `valInt(consInt(n)) == n`), not its constants; never merge both.
6. The kernel stacks hold 1-based positions and indirects live in a side table, so the indirect-header helpers
   (mkIndHdr, wsizeofInd, padHdr, mpz_size_stack, ...) have no kernel reader except test_words.jl and the
   manifest rows: the port of those is constants plus tests.

## 5. AR1 pieces applied in this step (cherry-pick -x onto this branch, clean)

- d8210a840 -> cbf64be5b: AR1-N4 kill rows (_mpz_rootrem short-cut rows t175-t180, allocation guard).
- 726006e3f -> b1fc4e320: AR1-N4 cost guard bound checked against the measured allocations (112 B original vs
  268440744 B mutant, bound 2^16).
- NOT applied: a61aba992 (AR1-R10 declared equivalent). The ruling of D-1196 (2) is that the reason is shown by
  reading and probed before the equivalent stands, and STATUS lists it as not ratified. After the two applied
  commits `git diff HEAD wip/ar1-kill` over the AR1 files is exactly the R10 hunk of tools/mutants/AR1.py.
- Not run: these are test rows; the Julia run (test_arith_preds_swipl on three term types, type discipline, check)
  was measured on wip/ar1-kill (458 x 3, 45/45) but is owed on this branch.

## 6. Guards the TAG1 unit needs

- tools/mutants/TAG1.py: re-anchor on the new tree (each `old` text must occur exactly once), TARGETS = every test
  file that reads the mutated code (D-0238): test_words.jl, test_tagged_ints.jl, test_trie_swipl.jl, the index and
  hash tests, the GC files, test_portable_smallint_swipl.jl. Lists that read the mask bits must be re-read:
  AV1, F1B, F1B2, O1A3, RDDICT, TRIE1, V9f/V9f2, G1GC2/3/6C.
- Static manifest rows for hasTag, indKind, isPtrInt, consPtrInt, isMarkedOrIndHdr, nonFunctorKey; removed rows for
  MP_RAT_MASK and the mpq helpers (test/static_analysis_manifest.jl).
- Gate order as always: fmt, check (Pkg.test-way), every changed test file on all three term types,
  test_type_discipline.jl, `tools/pkgtest_way.sh` per changed file; oracle-dependent files need the af9e2e7e
  oracle first on PATH.
- port_check: the UPSTREAM-NAME-MISSING lines are names new at af9e2e7e; they clear only with the pin move
  (D-1046 (2): do not rewrite the markers).

## 7. Plan and questions

Edit order (one agent each, Sonnet, edit-only until the pin moves): C1 pl-incl.jl constants and layout helpers
(+ manifest rows); C2 hashIndex / child_hash (pl-index.jl, pl-trie.jl); C3 is_portable_constant and the GC comment
sites; C4 test_words.jl and the pinned tests, TAG1.py. Pointer integers at the term level stay a separate decision:
the kernel has no C pointers and `$fast_record/2` and tabling hand out plain integers.

Q1 Pointer integers at the term level. (a) DEFER (recommended): C1-C3 land the word layout, `isPtrInt`, `consPtrInt`,
`TAGEX_PTRINT`; is_address/1, the strict PL_get_pointer, the compare order, the four VMIs and PL_TYPE_PTRINT stay
named DIVERGES and test_ptrint.pl is listed as not applicable. (b) a new grounded value kind in the term
interface and the three term types: an interface change, a separate Opus step. (c) never.
Q2 Order with the oracle: LMASK_BITS 8 is green only with the oracle at af9e2e7e (min/max_tagged_integer, the
live portable_smallint testset). Recommended: land TAG1 together with the pin move, not before.
Q3 The reference line for the replay: wip/tag1-sq (squash, needs the whole sync) or a fresh C1..C4 from this
note on the post-pin tree. Recommended: fresh C1..C4 (the squash conflicts in 26 paths because it carries the sync).

S13PTRINT (audit D-1698 item 2) took Q1(b): the pointer integer is `is_pointer_integer`/`mk_pointer` in the term
interface and both term types; the DIVERGES blocks named above are replaced by the port.
