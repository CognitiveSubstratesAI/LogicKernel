# AR1PORT1 handoff (edit-only; NO Julia was run, every file below is UNVERIFIED)

Branch `wip/ar1-s13`, created at `wip/s13-g` (91f8c2f8c "FIXED: manifest rows for the 7 minizip and zlib4pl methods the check named").
Code HEAD after the 12 picks: `8e043c986672176fb0287445d95ceae419c8d2e3` (the handoff commit sits on top of it).
Source: `git rev-list --reverse 0e318890..wip/ar1-port` (12 commits; the tip of `wip/ar1-port` is fd8e4f64f, not 0f042acc3: 0f042acc3 is the 10th of the 12).
All picked with `-x`. All 12 picked, none skipped, none stopped. Two conflicting picks (3 files conflicted in them), resolved below.

| # | old sha | new sha | subject (short) | state |
|---|---------|---------|-----------------|-------|
| 1 | 90fd8645b | 101dce1de | evidence/AR1-C/handoff.md design note | picked clean |
| 2 | 835c06aeb | b777d8b56 | max_rational_size(+action), check_mpq, ERR_AR_TRIPWIRE | picked, 2 conflicts resolved |
| 3 | c1e65b015 | e3865d972 | r2_owners.tsv one AR1 refusal row | picked clean |
| 4 | 015a0f6ca | 6dd46d8f0 | test_arith_restraint_swipl.jl rows | picked clean |
| 5 | a9af1c9ad | 845f7d39f | AR1-D mutant rows AR1-RS1..RS30 | picked clean |
| 6 | 0fabf5806 | a78dd4a5a | test_arith_compile_swipl.{jl,pl,out} | picked clean |
| 7 | 12c36c379 | abea2bed0 | evidence/AR1V/handoff.md | picked clean |
| 8 | c122843bb | 3e4d53a75 | AR1REM rows, mutants AR1-RS31..RS33 | picked clean |
| 9 | 0af36d56c | d398c4cd5 | Blue formatting pl-arith.jl, restraint test | picked clean |
| 10 | 0f042acc3 | c67c593b7 | gmp_too_big, gmp_check_size, gmp_check_number | picked, 2 files conflicted, resolved |
| 11 | d374deb27 | 55996fb8b | test_arith_limits_swipl on AR1-D fields; set_arith_restraint reads a size_t | picked clean |
| 12 | fd8e4f64f | 8e043c986 | mutants ARLIM-5..48 in AR1.py | picked clean |

## Conflicts and resolution

### Pick 2 (835c06aeb)
1. `src/pl-error.jl` (the `ERR_*` enum, near line 67): HEAD added `ERR_INCOMPARABLE` (CHEAPROWS4), the pick added `ERR_AR_TRIPWIRE`. Both kept, `ERR_INCOMPARABLE` first, `ERR_AR_TRIPWIRE` last. The two are independent members, no naming clash.
2. `src/pl-fli.jl` (`PL_unify_uint64`, near line 2425): HEAD already carries `PL_unify_uint64` (with `_number_alloc!` / `_number_free!`, the `put_uint64` DIVERGES note) AND `PL_put_uint64`; the pick carried its own older body with `number()`. The two are patch-equivalent in behaviour (variable binds to the big integer, bound integer compares by value, other term fails). HEAD's version kept whole (including `PL_put_uint64`); the pick's body dropped.

### Pick 10 (0f042acc3)
3. `src/pl-thread.jl` (comment above `copy_local_data!`, near line 765): HEAD's comment (the message queue made last since THR-T8, locale is the database's) kept; edited so `arith.rat` and `gmp.max_integer_size` are in the COPIED list and out of the NOT COPIED list (the code lines 797-799 copy `arith_max_rational_size`, `arith_max_rational_size_action`, `gmp_max_integer_size`, auto-merged).
4. `test/core_lang/test_set_flag_swipl.jl` `_SF_REFUSED` (near line 578): HEAD had already dropped `incomparable` and `theme` (now set flags on s13-g) and still listed `max_integer_size`; the pick drops `max_integer_size`. Result: the list is tty_control, debug_on_interrupt, encoding, unicode_atoms, agc_margin, heartbeat (6 entries).
5. same file, the length guard (near line 604): `>= 7` became `>= 6` to match the 6 entries (the pick's `>= 8` was for its older 8-entry list); the comment gets an AR1-D note.

Design call needed: NONE. One set of ld fields only (`arith_max_rational_size`, `arith_max_rational_size_action`, `gmp_max_integer_size`; `pl-global.jl:1035-1037`); no competing field names appeared on s13-g.

## Not run (everything)
No Julia, no warm.sh, no mutants, no swipl. Nothing is verified: not even that the files parse. Not grepped on s13-g (a grep over test/ was refused by a hook): other test files that may still expect the old named refusal of `set_prolog_flag(max_integer_size, ...)`; the next step must look.

## Next step must run
1. `tools/warm.sh fmt`, then `tools/warm.sh check` (also covers the Pkg.test-way run, D-0222).
2. `test/core_lang/test_arith_limits_swipl.jl`, `test_arith_restraint_swipl.jl`, `test_arith_compile_swipl.jl`, `test_arith_round_swipl.jl`, `test_set_flag_swipl.jl` on all three term types; `test/test_type_discipline.jl`.
3. `tools/pkgtest_way.sh <file>` for each changed test file, one at a time.
4. Check the static-analysis manifest rows (test/static_analysis_manifest.jl) against the merged s13-g manifest: the AR1 rows and s13's minizip/zlib4pl rows were auto-merged, not read.
5. Check any other test of the flag `max_integer_size` expecting the old refusal; check `PL_unify_uint64` callers in the picked arith code against HEAD's `_number_alloc!` form.
6. Then push `mutants/<STEP>` and `gate/<step>` per the gate order (dispatcher decides; nothing was pushed here).
