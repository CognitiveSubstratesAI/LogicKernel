# AR1V2 handoff (edit-only; NO Julia, swipl, warm.sh or daemon was run: everything below is read, not run)

Worktree ~/code/lk-lane-ar1v2, branch `wip/ar1-verify` (base `wip/ar1-s13` 259d50e88). Task: items 4-5 of evidence/AR1PORT1/handoff.md.

## What I read
- src/pl-global.jl:1034-1037 (the three AR1 ld fields) and the positional constructor `_bare_local_data` (1205-1235): field order matches the struct (arith_f_flags, rat size, rat action, gmp size, then the numbers pool). No other positional constructor of `PL_local_data` in src/ or test/.
- src/pl-arith.jl: check_mpq (185-208), int_bits_ok/check_int_bits (219-230), `_ar_call1/2/3` (2881-2920), initArith!, is_arith_flag, get_arith_flag, set_arith_restraint(+action), set_arith_flag (3905-4115).
- src/pl-gmp.jl:340-425 (gmp_too_big, gmp_check_size, gmp_check_number) and PL_unify_number (198-222); src/pl-fli.jl:2424-2452 (PL_unify_uint64, PL_put_uint64); src/pl-thread.jl:797-799 (copy of the three fields); src/os/pl-prologflag.jl set/get sites (530-533, 1675).
- Upstream pin 18168e62 src/pl-arith.c get_arith_flag (5078-5090): `return PL_unify_uint64(val, sz)` while `sz != (size_t)-1`, `PL_unify_atom(val, LD->arith.rat.max_rational_size_action)` for the action; set_restraint (5110-5124) and set_restraint_action (5128-5140): all three match the Julia bodies line for line.
- Test side, every file the scoped grep for `max_integer_size|max_rational_size|gmp_max` returned: test_arith_limits_swipl.{jl,pl}, test_arith_restraint_swipl.jl, test_arith_round_swipl.{jl,pl,out} (rows t397-t407, t432-t434), test_prolog_flag_swipl.{jl,pl,out} (t_e16/e17/e21, key lists at jl:299, jl:791), test_set_flag_swipl.jl (`_SF_REFUSED`, 6 entries, guard `>= 6`), test_gmp_hooks.jl, test/static_analysis_manifest.jl (AR1 rows 1964-1969, 2155, 2873-2881, 4792-4793).

## Findings
1. NO test still expects the old refusal (`NotPortedError` for `max_integer_size`/`max_rational_size`): `_SF_REFUSED` no longer lists them; test_arith_round_swipl.out rows t397-t407 and t432-t434 are swipl's answers (type_error / domain_error not_less_than_zero / instantiation_error / ok) and are exactly what `set_arith_flag` now gives; test_prolog_flag_swipl.out has t_e21 answering yes (action `error`), t_e16/t_e17 no (unlimited answers nothing), as `get_arith_flag` does.
2. No conflict between the new fields and the rest: thread copy, constructor, `get_arith_flag`, `set_arith_flag` all use the same three names.
3. `PL_unify_uint64` callers in the picked code: only `get_arith_flag` (pl-arith.jl:3952, 3958), each with a `UInt64` and a `term_t`, matching HEAD's signature `(ld, t::term_t, i::UInt64)`. HEAD's body takes `_number_alloc!(ld)` and `_number_free!(ld, 1)` balanced around `PL_unify_number`; get_arith_flag runs outside an evaluation, so the pool depth is unaffected. No conflict. (Other callers: pl-qlf.jl:710, 1969 (s13-g), not AR1.)
4. Manifest: `PL_unify_uint64` appears twice (2155 inside `_manifest_index`, listed for `_M2` only; 4792 inside `_index_entry_points`, listed for `_M1` and `_M3`). Not a duplicate: different term types, so dispatch_claims `length == length(unique)` holds. A script scan of all single-line rows (Int64 -> Int, LK.PL_local_data{T} -> LD) found no other repeated row. Every AR1 row names a function that exists (check_mpq, gmp_too_big, _mpz_limbs, gmp_check_size, gmp_check_number x2, _ar_call1/2_dispatch, set_arith_restraint(+_action), get/set_arith_flag). The minizip/zlib4pl rows were not read here.

## Fixed (comments only; no code line, no expectation edited)
- b3273725e src/os/pl-prologflag.jl:805-806 and :1655-1656: two comments still listed the arithmetic limits among the flags refused by name / "a named refusal"; now say `set_arith_flag` stores them (AR1-D).
- 9fcd7eb40 test/core_lang/test_gmp_hooks.jl:4-6: header cited src/pl-arith.jl:198-206 (now 219-230) and called the `max_integer_size` tripwire branch not tested; it points at test_arith_limits_swipl.jl.
- Not touched (outside AR1, same comment): the pl-prologflag.jl header still says the tabling restraint flags are "constants here" although TAB1 TB8 sets them.

## Must run (dispatcher; nothing here was run)
1. `tools/warm.sh fmt`, `tools/warm.sh check` (Pkg.test-way included), then test_arith_limits_swipl.jl, test_arith_restraint_swipl.jl, test_arith_compile_swipl.jl, test_arith_round_swipl.jl, test_set_flag_swipl.jl, test_prolog_flag_swipl.jl, test_gmp_hooks.jl on all three term types, test/test_type_discipline.jl; `tools/pkgtest_way.sh <file>` one at a time for each edited test file (test_gmp_hooks.jl is a comment edit only).
2. swipl CAN be queried: test_arith_limits_swipl.jl and test_arith_round_swipl.jl, test_prolog_flag_swipl.jl compare against live swipl when it is on PATH; rows t6-t57 of test_arith_limits_swipl.pl (byte thresholds 1007/1008/1015/1016, from probes on swipl 10.1.20 per the file header) must be re-read against a swipl at the pin; the probe is `swipl -q` with the .pl and the driver of the .jl.
3. test_thr_t3_class_a_swipl.jl r06 (copy_local_data!) does not assert that the three AR1 fields are copied (pl-thread.jl:797-799); a row for it is an option, not stale.
4. The remaining items 1-3 and 6 of AR1PORT1/handoff.md still stand as written there (this step did not touch them).
