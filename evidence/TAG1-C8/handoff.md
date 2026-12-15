# TAG1 C8 handoff (wip/lane-tag1ar1d, source commit 01a502422 on C7 tip 989d94a98): the three pieces of C7 WRITTEN, NOTHING RUN

Edit-only: no Julia, no warm.sh, no daemon, nothing pushed. lanes.conf untouched. No marker, no escape comment.

## What the commit holds
1. src/pl-funct.jl: `const PTR_HASH_SHIFT = 7` (`# PORT: pl-table.h PTR_HASH_SHIFT`, os/pl-table.h line 333 at 18168e629eab, read from
   ~/dev-zone/swipl-devel) used by `pointerHashValue` (`PTR_HASH_SHIFT`, `PTR_HASH_SHIFT + 5`).
   test/core_lang/test_htable.jl: new testset "pl-table.h: pointerHashValue shifts by the literal PTR_HASH_SHIFT 7 ..." : 10 keys >= 128 at size 16
   and 64 (every value from python3 on the C formula; each row also differs at shift 8, checked), key 127, and an enumeration row: insert 4096, 1000,
   300, 4660 into `newHTable(16)` -> order 4096, 4660, 300, 1000 (shift 8 would give 4096, 4660, 1000, 300). The reprobe simulation (stride 1, wrapping)
   is python3's; it assumes `newHTable(16)` has 16 buckets and no resize at 4 keys (the existing enumeration testset relies on the same).
   tools/mutants/TAG1.py: row TAG1-H10 (`H9` was taken) `const PTR_HASH_SHIFT = 7\n` -> `= 8\n`, file src/pl-funct.jl, TARGETS = [test_htable.jl,
   test_functor_table.jl] (new `HTT`, added to the TARGETS union; the functor table also picks buckets by pointerHashValue). current_op/3 etc. read Dicts
   (test_current_op_swipl.jl:12), so no test of theirs reads table order.
2. test/core_lang/test_gc_trail.jl lines 4, 23, 26, 29-30, 217, 236: the literal shift 7 -> 8 (kept literal).
3. Comments: src/pl-prims.jl "THE BITS" (verified at src/pl-incl.jl: LMASK_BITS 8, MARK_MASK = 1<<6, FIRST_MASK = 2<<6, VARIANT_BIT 1<<5,
   F_ARITY_BITS 5, tagex = w & TAGEX_MASK = bits 0-5), src/pl-attvar.jl:991-992, src/pl-gccompact.jl:96, docs/architecture.md:6232-6235.

## STATIC CHECKS RUN (python3 -I only)
`tools/mutate_ci.py plan tools/mutants/TAG1.py`: count=54 (53 + H10), H10 in the matrix; `tools/test_mutate_ci.py`: 25 tests OK; anchor script: H10's `old` occurs
once in src/pl-funct.jl, `new` != `old`, no duplicate id.

## OWED (dispatcher / next gate)
fmt (the new testset lines and the const docstring are unformatted by Blue), `tools/warm.sh check`; per file on all three term types: test_htable.jl,
test_gc_trail.jl, test_functor_table.jl (and test_gc_sweep, test_gc_compact); `test/test_type_discipline.jl`; `tools/pkgtest_way.sh <file>` ONE at a time for
test_htable.jl and test_gc_trail.jl; pubscan `ec694e9b4..HEAD`; D-0164 grep over diff and messages (the diff was grepped here: clean); then push mutants/TAG1,
branch-gate, gate/tag1 at the same SHA. RISK to look at first when the file runs: the enumeration row (reprobe order by hand-simulation) and test_gc_trail line 236
(`>> 8` of a chain link read from gstack; the brief says 8, the tag test beside it `& 7 == 7` is the tag, unedited).
