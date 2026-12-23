# GMP1 handoff (D-1566 item 1; edit-only: nothing run, no Julia, no daemon, no push; worktree ~/code/lk-lane-rg1, branch wip/realgap1 off 745eeda4b)

Pin: swipl-devel 18168e629eab (`git show 18168e629eab:src/pl-gmp.c`, read for lines 95-360). Source rows: evidence/GAPS14/real_gaps14.tsv
(REAL-GAP, sub c-evidence-elsewhere) for pl-gmp.c mp_alloc (169), mp_free (224), mp_realloc (268), mp_cleanup (337).

## What was brought onto this line, and what was not
- NOT cherry-picked: wip/gap-c 69da03141 (its rows cite src/pl-gmp.jl:394 and :816 and the tests of wip/misc2b, wip/misc4, which are not on this line, so the
  rows would stand on constructs and tests this line has not). The rows are re-written below with the file:line of THIS line.
- NOT cherry-picked: wip/misc4 c3e662869 and its eight-commit chain (MISC2 pl-indirect/pl-supervisor, MISC3 clause-GC counters): test_misc4.jl needs them for
  its pl-indirect and clause-GC rows, which the four names do not use. The four cases the rows cite (t_bigpow, t_biggrow, t_bigraise, t_bigmany) are
  carried into the new test/core_lang/test_gmp_hooks.jl with the same programs and the same swipl 10.1.20 pins (re-run on swipl here: the answers are the MISC2/MISC4 ones).
- NOT cherry-picked: wip/ar1-port 0f042acc3 (`gmp_too_big`, `gmp_check_size`, `gmp_check_number`): it sits on nine AR1 commits (the ld fields
  `gmp_max_integer_size`, `arith_max_rational_size*`, ERR_AR_TRIPWIRE, the restraint flags); it is the AR1 line's, its own gate. See "Behaviour missing" below.

## The four rows (C line at the pin; Julia place at wip/realgap1 commit d0cbed4e9)

| name | decision | construct (file:line) | test row | notes |
|---|---|---|---|---|
| pl-gmp.c mp_alloc (169) | (c) | src/pl-gmp.jl:13-18 (file-wide DIVERGES: a `BigInt` is Julia's, by value); the size gate that opens upstream's `mp_alloc` (`gmp_check_size`, pl-gmp.c:130-146), on this line `int_bits_ok`/`check_int_bits` src/pl-arith.jl:198-206 over `maxBigIntSize` src/pl-gmp.jl:343, called before a result is made at src/pl-arith.jl:333 (multiply), :517 (shift), :2100 (power), :2540 (lcm) | test/core_lang/test_gmp_hooks.jl testset at :152 (`t_bigshift`, `t_bigpowtoo`: resource_error(stack) as swipl; `t_bigpow` 991 bytes and `t_bigbig` 3963 bytes made and exact) and the white-box testset at :171 (`int_bits_ok` at the bound and one byte over); test/core_lang/test_arith_swipl.jl:1572 (an exponent too big, resource_error(stack)) | the pin's body: `NOT_IN_PROLOG_ARITHMETIC` dispatch to `smp_alloc`, the `ar_context` arena `alloc_buf`, the block list; GMP is never called through this hook here, so none of that has a Julia body |
| pl-gmp.c mp_free (224) | (c) | src/pl-gmp.jl:13-18 (same DIVERGES: nothing to free, Julia's GC owns every `BigInt`); `clearNumber` src/pl-gmp.jl:137-140 (`# DIVERGES: nothing to free`); `clearInteger` src/pl-arith.jl:3411-3415 | test/core_lang/test_gmp_hooks.jl `t_bigmany` (300 big intermediates, `garbage_collect`, the sum of the answers equals swipl's; testset :152) and the white-box testset at :181 (`clearNumber` leaves the integer's value) | pin: unlinks the block from `ctx->head/tail` and `tmp_free(mem)`, or pops the arena top; no list here |
| pl-gmp.c mp_realloc (268) | (c) | src/pl-gmp.jl:13-18; the size gate as mp_alloc's (upstream tests `newsize > oldsize && !gmp_check_size(newsize)`; here the size of the result is tested before it is made, src/pl-arith.jl:198-206, :2100) | test/core_lang/test_gmp_hooks.jl `t_biggrow` (a number grown six times, 2**1000 to 2**6000; testset :152), `t_bigbig` | pin: grows or moves a block of the `ar_context` list, relinks it; the kernel has no list |
| pl-gmp.c mp_cleanup (337) | (c) | src/pl-gmp.jl:13-18; `clearGMPNumber` src/pl-gmp.jl:734-737 (`# DIVERGES: nothing to clear`) | test/core_lang/test_gmp_hooks.jl `t_bigraise` (`3**5000 + a` raises type_error(evaluable, a/0); the next `3**5000 mod 1000000007` is 22443616 as swipl's; testset :152) and the white-box testset at :181 | pin: walks `ctx->head` and calls `mp_free(&mem[1], 0)` for each block `AR_CLEANUP` finds |

## Same or missing, per name (read at the pin)
- mp_alloc: SAME for the stack-limit branch of `gmp_check_size` (a result bigger than the global stack limit raises resource_error(stack); probed on swipl
  10.1.20 for `1<<(1<<40)` and `7**(1<<40)`, evidence/GMP1/probe_gmp1.out), the 1000-byte floor (`int_bits_ok` passes up to 10000 bits), and BigInt memory (runtime's).
  MISSING on this line: the `max_integer_size` tripwire branch (`bytes > LD->gmp.max_integer_size`: resource_error(tripwire(max_integer_size,Max)); swipl
  10.1.20 answers it, probed: `set_prolog_flag(max_integer_size,1000), X is 7**10000`) and `GMP_TB_MALLOC` (`PL_no_memory`, resource_error(memory); Julia raises
  its own OutOfMemoryError, src/pl-alloc.jl:534-554). The tripwire is written on wip/ar1-port 0f042acc3 (AR1 line; `max_integer_size` is unlimited-only here:
  src/pl-arith.jl:3871-3878, :3907-3910), decided evidence-only for the hook itself by D-1473/D-1495. It was not written a second time here: it needs the ld
  field `gmp_max_integer_size`, ERR_AR_TRIPWIRE and the flag store of that line, i.e. the AR1 chain; a copy here would conflict with it.
- mp_free: SAME (nothing observable: no list, GC owns the value).
- mp_realloc: SAME as mp_alloc, with the same missing tripwire branch (same `gmp_check_size` call).
- mp_cleanup: SAME (an evaluation that raised leaves no state; the next one of the same size answers as before).
Also noted, not written: upstream's `gmp_check_size` is called for EVERY block GMP asks for, intermediates included (AR1's note: `2**8000` raises under
a limit of 1024 bytes); this line checks the estimated size of the result only. Only a BigInt-free number layer closes it.

## NOT RUN (all of it)
No Julia, no fmt, no `tools/warm.sh check`, no per-file run of test_gmp_hooks.jl on the three term types, no `test/test_type_discipline.jl`, no
`tools/pkgtest_way.sh`. Run: swipl 10.1.20 only (the probe, evidence/GMP1/probe_gmp1.out), python3 for `pow(3,20000,1000000007)` = 883496652. UNVERIFIED on the
kernel: every kernel answer in test_gmp_hooks.jl, in particular `t_bigshift`/`t_bigpowtoo` (the shift reaches `check_int_bits` at src/pl-arith.jl:517 only if the
`1<<(1<<40)` path leaves the small-integer branch; if it answers differently the test shows it).

## Owed (next agent)
1. `tools/warm.sh fmt`, `check`, per-file run of test/core_lang/test_gmp_hooks.jl on all three term types, `test/test_type_discipline.jl`,
   `tools/pkgtest_way.sh test/core_lang/test_gmp_hooks.jl`; cost rows owed (never hand-edited): test/pkgtest_costs.tsv, test/unit_costs.tsv.
2. No mutants file written (no code was written); if wanted: `int_bits_ok` threshold (`bits <= 10000`, src/pl-arith.jl:200) and `maxBigIntSize` (`* 8`, src/pl-gmp.jl:343) are the lines the white-box rows pin.
3. The tripwire branch of mp_alloc/mp_realloc: lands with the AR1 line (wip/ar1-port); GAPS next run reads the rows above as the evidence row on this line.

---

# GMP1 handoff (wip/gmp1, base 803b4dba6 = main)

Agent hit the 150k context cap right after writing the test, mutants and cost row; the rest is for a new agent.

## Done
- Code commit 7107031eb: `UPSTREAM: pl-gmp.c globalMPZ globalMPQ get_mpz_from_stack get_mpq_from_stack get_mpz_from_code get_mpq_from_code bignum_index`.
  New section at the end of src/pl-gmp.jl ("a big number's cells on the global stack ..."): pure functions over a `Vector{word}`
  (the GMP-build image: header, size word(s), 64-bit limbs LS first, trailer), plus pl-comp.h `code_get_indirect`,
  pl-inline.h `murmur_key` and `KEY_INDEX_MAX`, private `_mpz_limbs`, `_mpz_from_limbs`, `_MPZ_STACK_EXTRA`.
  Manifest rows (test/static_analysis_manifest.jl, after `LK.mpz_root`) for every function.
- Second commit (this one): test/core_lang/test_gmp1_swipl.jl (6 testsets; expected cells by hand from the C; index keys
  computed with an independent Python MurmurHash2, seed 0x1a3be34a, clean_index_key), tools/mutants/GMP1.py (29 mutants,
  mutchk: bad 0, union==TARGETS True), test/pkgtest_costs.tsv row (2.5 s guess).

## Gap names left for a later piece (from gapscan, 20 names)
- mp_alloc, mp_on_stack, mp_free, mp_realloc, mp_cleanup, mp_test_alloc: GMP allocator hooks over `LD->gmp.context`
  (an `ar_context` struct, not in the kernel yet): need a new struct.
- skipMPZOnCharp, skipMPQOnCharp: read `load_abs_mpz_size`, which exists only on wip/d387 (src/pl-gmp.jl export/import
  section, together with MPZ_STACK_EXTRA and mpz_wsize). Do them after d387 lands.
- initGMP, cleanupGMP: a GD field (`gmp.initialised`) and mp_set_memory_functions.
- isascii, strnlen, __GSHandlerCheck: Windows-only branches (`__WINDOWS__`, `WIN64`): not built here.
- Only 7 gap names + 3 helpers were a clean group (the brief's 8-14 was not available without a new struct or VM internals).

## Dedup
git grep over wip/stacka thra3 init2 next1 file1 proc1 d387 lane-leftrows17: none of the 7 names, code_get_indirect, murmur_key,
KEY_INDEX_MAX defined anywhere. On wip/d387 `MPZ_STACK_EXTRA` (public const = 1) and `mpz_wsize` exist; here the private
`_MPZ_STACK_EXTRA` and the length of `_mpz_limbs` stand in: unify when d387 lands (rename, no behaviour change).

## What is NOT run (no Julia run in this step)
fmt (Blue), `tools/warm.sh check`, the test file on the three term types (`warm.sh file test/core_lang/test_gmp1_swipl.jl`),
test_type_discipline, pkgtest_way. Risks to look at first: (1) `_val` converts what `lk_value(lk_gnd(_TL, v))` returns back
to BigInt/Rational{BigInt}; (2) `ntuple(j -> ..., Val(4))` in murmur_key (JET); (3) the Blue layout of the new code and test lines
(all code lines were kept <= 92 columns by hand); (4) `-2 % UInt64` wrap in the test literals.
Not done: the scans of the diff (`bash ~/backups/lk-tools/pubscan.sh 803b4dba6..HEAD gmp1`; the grep for the "not
absence-wording" phrases) — run them before any push. Not checked: the pkgtest_costs cost value 2.5, and that no
other registry (ci_slices etc.) needs the new test file (a grep for `test_goal_clause` outside test/ was cut off by the cap).
No push done; no daemon used.
