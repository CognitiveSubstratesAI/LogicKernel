# AR1-C handoff (Sonnet, 2026-12-13) — DESIGN NOTE ONLY, no src edit made

Lane ar1eq, branch wip/ar1eq, base cf1d5f8d8. Reading consumed the whole budget (the measured scan below); NO code was written.
Upstream read from `git -C ~/dev-zone/swipl-devel show 18168e629eab:src/<file>` (the lane's vendor/ holds boot+library only).

## What is UNWRITTEN of pl-arith.c / pl-gmp.c at 18168e629eab (judged by behaviour)
A name scan of every C function of pl-arith.c and pl-gmp.c against src/*.jl, then a read of each count<=2 hit. Result:
* pl-arith.c: the whole function table, preds, A_* compile side, decompile side (pl-comp.jl 5290-5360: A_ENTER..A_FIRSTVAR_IS arms and `_arith_goal_name`) are
  WRITTEN. The ONLY unwritten behaviour is the RESTRAINTS: `LD->arith.rat.max_rational_size` / `max_rational_size_action` (`error`|`float`) and
  `LD->gmp.max_integer_size`: today `set_arith_flag` (src/pl-arith.jl ~3957-3981) stores nothing and throws `NotPortedError` for any value but
  `infinite`/`error` (owner AR1, docs/r2_owners.tsv:63-64), `check_mpq` (pl-arith.jl:155-158) is `true`, `get_arith_flag` (3835) answers nothing
  for the two sizes and `error` for the action. Missing upstream functions: `check_mpq` (pl-arith.c:861-885 real body), `gmp_check_size`/`gmp_too_big`
  (pl-gmp.c:105-160), `ERR_AR_TRIPWIRE` in PL_error (pl-error.c:248-262), `PL_unify_uint64` (for get_arith_flag's sizes; pl-fli has no uint64 family).
* pl-gmp.c others whose name is not in src/ (GMP-specific, not judged as gaps) are GMP allocator / buffer-serialisation / stack-context code with no Julia equivalent (mp_alloc, mp_realloc,
  mp_free, mp_cleanup, mp_test_alloc, get_mpz_from_stack, addMPZToBuffer, loadMPZFromCharp, skipMPZOnCharp, initGMP/cleanupGMP, clearGMPNumber,
  mpz_wsize, put_uint64, PL_put_number (a `_PL_put_number` exists in pl-fli.jl:329), PL_get_mpz/mpq, PL_unify_mpz/mpq: C-API for foreign code).
  Of these only put_uint64 / PL_get_mpz / PL_unify_mpz families could matter (FLI users); not AR1.
* pl-comp.c decompile A_*: DONE (see above). `lookup_vmi` (wip/measure-23) not needed.

## The next coherent group: AR1-C = "restraints" (6-8 functions), PLAN (nothing of it written)
1. src/pl-global.jl: three fields right after `arith_f_flags::UInt32` (line 847) and the three values after `UInt32(0x0081),` in `_bare_local_data` (line ~1010):
   `arith_max_rational_size::UInt64` (= typemax(UInt64)), `arith_max_rational_size_action::T` (= `mk_sym(T, :error)`), `gmp_max_integer_size::UInt64` (= typemax).
   The constructor is positional and the only one (a struct change restarts the warm daemon by itself).
2. src/pl-error.jl: append `ERR_AR_TRIPWIRE  # atom_t tripwire, Number value` to the enum (the `_enum_hash` row of the manifest exists for the type: no new row);
   extend the existing `PL_error(ld, pred::String, arity, msg, id, expected::T, num::number)` method (line ~277, `@assert id == ERR_AR_TYPE || id == ERR_AR_DOMAIN`):
   for ERR_AR_TRIPWIRE the formal is `resource_error(tripwire(expected, Actual))` (pl-error.c:248-262), Actual = `_PL_put_number`. Call: `PL_error(ld, "", 0, "requires more than max_rational_size bytes", ERR_AR_TRIPWIRE, mk_sym(T,:max_rational_size), r)`.
3. src/pl-arith.jl `check_mpq(ld, r)` (real port of pl-arith.c:861-885): limit `ld.arith_max_rational_size`; limbs = `abs(Int(x.size))` of numerator and denominator (Julia BigInt `size` field = GMP's
   `_mp_size`); if `(szn+szd)*8 > sz`: action `float` -> `promoteToFloatNumber(ld, r)`, `error` -> the tripwire PL_error and return false. All 12 call sites need `ld`:
   `ar_rdiv_mpz` (185; callers ar_divide 575/584, ar_rdiv 2356, src/pl-read.jl:1970 in `str_number` (check it has `ld`; upstream ignores the result there)),
   `ar_u_minus` (319; callers ar_copysign 755 (needs `ld` too, and its `_ar_call2` caller ~2727) and `_ar_call1` 2737); ar_add_si, pl_ar_add, ar_minus, ar_mul, ar_divide,
   `_ar_pow_mpq_int`, ar_pow x2, ar_rationalize, ar_rdiv already have `ld`. Manifest rows to change (test/static_analysis_manifest.jl): 2148 (check_mpq -> Tuple{LD, LK.number}),
   2181 (ar_u_minus), 6011 (ar_rdiv_mpz), and ar_copysign's row; also `src/pl-arith.jl:1851-1854` `MAX_RATIONAL_SIZE_ACTION` (used at ar_pow 1899: upstream pl-arith.c:2596 tests the action is non-zero; it is never 0 here: leave, or read the field).
4. `set_arith_flag` (3957): STORE the values: `max_rational_size` -> `ld.arith_max_rational_size`, `max_rational_size_action` -> the atom, drop the NotPortedError for those two.
   `max_integer_size`: see the design question. `get_arith_flag` (3835): the two sizes `!= typemax` -> unify the unsigned value (pl-arith.c:5083-5091; a UInt64 above Int64 max needs a bigint: build with `mk_gnd(T, BigInt(sz))` and `PL_unify_number`, or add `PL_unify_uint64`), the action from the field.
   Remove the two r2_owners.tsv:63-64 rows if both limits go (and the matching `refusal:` ids' tests); `_SF_REFUSED` in test/core_lang/test_set_flag_swipl.jl:581 holds `("max_integer_size","2000")` and asserts `length(_SF_REFUSED) >= 9` (comment line 590: now exactly 9 entries?, 8 without it: lower the bound to match); test/core_lang/test_arith_round_swipl.jl:177-182 comment and rows t397-t407, t432-434 (the .pl/.out expect refusal for valid values? read the .out before changing); test/core_lang/test_prolog_flag_swipl.jl:791 reads `max_rational_size` as "answers nothing": still true while unlimited.
5. TESTS (new file test/core_lang/test_arith_restraint_swipl.jl + .pl/.out only from the pin's swipl; oracle not run here): set max_rational_size 8 + `X is 1 rdiv 3` -> in swipl a 16-byte rational (2 limbs) raises `error(resource_error(tripwire(max_rational_size, 1r3)), context(_, 'requires more than max_rational_size bytes'))`?? (UNVERIFIED: probe with the pin first); action `float` -> `X is 1 rdiv 3` = 0.3333333333333333; `current_prolog_flag(max_rational_size, X)` after set_prolog_flag(max_rational_size, 100) -> 100; `max_integer_size` min 1000 (set to 5 reads 1000). Mutant rows in tools/mutants/AR1.py (TARGETS = the new file + test_arith_swipl.jl + test_arith_preds_swipl.jl + test_set_flag_swipl.jl + test_arith_round_swipl.jl).

## DESIGN QUESTION (for the dispatcher; numbered)
1. `max_integer_size` ENFORCEMENT: upstream checks inside GMP's allocator (`mp_alloc`/`mp_realloc` -> `gmp_check_size` -> `gmp_too_big` -> tripwire `max_integer_size` with the LIMIT as the number); Julia BigInt cannot be hooked.
   Options: (a) store/read the flag but KEEP the refusal (`NotPortedError`) for any value but `infinite` (honest, today's behaviour; only max_rational_size + action become real) — RECOMMENDED for the first piece;
   (b) enforce on RESULTS (a `gmp_check_size(ld, bytes)` after each mpz-producing ar_* and in `put_number`), a DIVERGES: intermediates and the failing function's side effects differ, and a huge `2**N` would still allocate before the check unless `ar_pow`/`ar_shift` pre-check the size (upstream's `int_bits_ok` family already does for the stack limit: pl-arith.jl:175-181 `check_int_bits`: the natural place to ADD the `max_integer_size` bound).
2. Piece order: pieces 1-4 above (state + error code + check_mpq + flags) are one coherent commit (src) and the manifest/test-row edits a second; tests/mutants a third.

## Gate steps owed (nothing done)
fmt, `tools/warm.sh check` (struct change restarts the daemon), every changed test file on 3 term types, test_type_discipline.jl, `tools/pkgtest_way.sh` per changed test, AR1 mutants push at the WIP SHA, D-0164 term grep, gate/ push. No daemon used; I cannot say whether one is free.

## What remains in AR1 (named)
* AR1-C restraints (above): max_rational_size, max_rational_size_action (error/float), max_integer_size (+ `ERR_AR_TRIPWIRE`, `check_mpq` with `ld`, `gmp_check_size`).
* `PL_unify_uint64`/`PL_get_uint64` family and `put_uint64`/`PL_get_mpz` etc. (pl-fli/pl-gmp C-API; only if a foreign user appears).
* Battery of AR1/AR1B (mutants/AR1 at an old tip: the dispatcher's open ask), equivalents.tsv rows RA3/R7/R29 wait for it (D-entry).
* Not AR1: `lookup_vmi` (wip/measure-23).


---
# AR1-D (Sonnet, 2026-12-13): the restraints group WRITTEN, edit-only (no Julia process, no daemon, nothing pushed)

Lane ar1eq, branch wip/ar1eq. Decision applied (dispatcher): `max_integer_size` = option (a): stored when `infinite`, NotPortedError for a finite value (forced divergence, DIVERGES comment in set_arith_flag).

## Written (commits on wip/ar1eq, in order)
1. 60212b3a0 src: `PL_local_data` fields `arith_max_rational_size::UInt64`, `arith_max_rational_size_action::T`, `gmp_max_integer_size::UInt64` (pl-global.jl struct + `_bare_local_data`:
   a STRUCT CHANGE: the warm daemon restarts by itself); `ERR_AR_TRIPWIRE` appended to the `PL_error_code` enum + its arm in the `PL_error(.., expected::T, num::number)` method
   (`resource_error(tripwire(Which, Num))`, pl-error.c:248-262); real `check_mpq(ld, r)` (pl-arith.c:861-885; limbs via `BigInt.size`); `ld` added to `ar_rdiv_mpz`, `ar_u_minus`, `ar_copysign` and all
   callers (pl-arith.jl, `str_number` in pl-read.jl); `set_arith_flag` stores max_rational_size and the action; `get_arith_flag` reads them; `PL_unify_uint64` (pl-fli.jl, new);
   manifest rows: check_mpq (now `Tuple{LD, number}`, false: it raises), ar_u_minus, ar_copysign, ar_rdiv_mpz, new PL_unify_uint64.
2. f3d547ebe docs/r2_owners.tsv: the `max_rational_size_action` refusal row removed, the max_integer_size row re-keyed to the new NotPortedError text (the key is `first(what, 60)`: "...GMP's allocato"); test_arith_round_swipl.jl comment.
3. ca72387c7 test/core_lang/test_arith_restraint_swipl.jl (new; rows t_f1..t_f5, t_e0..t_e18, two white-box testsets; program embedded in the file, no .pl/.out).
4. (next commit) tools/mutants/AR1.py: new `TRS` targets list and 30 rows AR1-RS1..RS30 appended (each `old` counted once with python3 -I).
Unchanged on purpose: test_set_flag_swipl.jl (`max_integer_size 2000` stays refused, `>= 9` bound still true), test_prolog_flag_swipl.jl:791 (unlimited still answers nothing), test_arith_round_swipl.pl rows (only error values and `infinite`/`error`).

## NOT verified (owed to the dispatcher, oracle probe)
* The whole error term of a small max_rational_size in the pin's swipl: `error(resource_error(tripwire(max_rational_size, 1r3)), context(_, 'requires more than max_rational_size bytes'))` is from the C structure; the context's predicate is NOT asserted in the test. Probe rows t_e1, t_e3, t_e4 (and t_e10) against swipl 10.1.20 / 18168e62.
* Whether swipl's limb count agrees with Julia's `BigInt.size` for every row (GMP in both: yes by construction, the 64-bit limb): 1r3 = 2 limbs = 16 bytes is the premise of t_e1..t_e3.
* Never run: the Julia code and the test are UNTESTED (written without a process). Likely first-run snags: `ld.exception_term` use in the white box after a PL_error without a query; `lk_answers(ld3, (t:t)...)` on a bare term ref; V_MPQ/V_MPZ exports as `LK.V_MPQ`.

## Named gaps (no row covers them)
* `check_mpq` in `ar_add_si` (A_ADD_FC under optimise), in `ar_pow`'s two root sites (pl-arith.jl ~2076, 2097), and the reader's `ar_rdiv_mpz` in `str_number` (with the float action `1r3` READS as a float, as upstream: unverified in swipl, no row).
* `gmp_max_integer_size` is only ever `typemax` (a finite value is refused): its store and its read in get_arith_flag are unobservable, so no mutant row.
* `gmp_check_size`/`gmp_too_big` NOT ported (option (a)); `MAX_RATIONAL_SIZE_ACTION` constant stays `true` (upstream's test at pl-arith.c:2596 is always true).

## Gate steps owed (nothing done; I do not know whether a daemon is free)
fmt, `tools/warm.sh check` (the PL_local_data struct change restarts the daemon), `test_arith_restraint_swipl.jl` on all three term types, then `test_arith_swipl.jl`, `test_arith_preds_swipl.jl`, `test_set_flag_swipl.jl`, `test_arith_round_swipl.jl`, `test_prolog_flag_swipl.jl`, `test_arith_roundopt_swipl.jl` (they call the changed functions) x3, test_type_discipline.jl, `tools/pkgtest_way.sh` per changed test file (ONE at a time), `tools/r2_status.jl` consistency (r2_owners.tsv key), mutants/AR1 push at the WIP SHA, D-0164 term grep, gate/ push. The oracle probe above BEFORE the gate if the expected error term is to be trusted.
