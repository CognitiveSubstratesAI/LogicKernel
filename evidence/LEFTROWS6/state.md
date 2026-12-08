# LEFTROWS6 state (pl-arith.c and pl-dict.c LEFT rows), edit-only lane wip/lane-leftrows6, base ec694e9b4

Tests NOT RUN, fmt/check NOT RUN (edit-only lane).

## Done and committed
- 6d16d7b9c ADDED pl-arith.c rows (src/pl-arith.jl + manifest rows):
  - signbit -> `c_signbit`, copysign -> `c_copysign` (`# PORT: pl-arith.c signbit as c_signbit`), wired into every Float64 caller
    (not the `copysign(Inf, sign_n)` at the division: sign_n is an Int);
  - mpz_set_num (returns BigInt, wired in `_ar_pow_mpq_int`), clearInteger (no-op), freeArithLocalData (empties the pool and the
    random state; no caller: the kernel has no freeLocalData), growArithStack (marker + DIVERGES on `_number_alloc!`);
  - cpNumber marker is now `pl-gmp.c cpNumber`, and the file header gained `# UPSTREAM: swipl-devel src/pl-gmp.c @ 18168e629eab`
    (needed so the marker counts for pl-gmp.c). RISK: leftrows4 ported pl-gmp.c rows: if it also moved cpNumber into pl-gmp.jl,
    there are two definitions: keep one.
- 0490304c0 TEST test/core_lang/test_arith_leftrows6.jl (white-box, swipl 10.1.20 values in comments).

## Continuation pass (2026-12-08, edit-only, nothing run)
Commits: f5e34cb2e (dict test fix), afb64de1c (dict test: non-dict odd-arity compound), 83e039c2e (tools/mutants/LEFTROWS6.py, 34 mutants).
The pl-dict.jl code, its manifest rows and the dict test were committed by ffae2762a (the earlier "NOT committed" list is obsolete).

### Verified by READING (against the source and neighbouring tests)
- `PL_open_foreign_frame(ld)` on a bare `PL_local_data{T}(PL_global_data{T}())`: as test_slot_words.jl (`_sw_engine`) and test_dict_set_swipl.jl.
- `ld.slots[t + 1]` is term reference t's slot (src/pl-fli.jl `new_term_ref`: `_slot_new_var!(ld, t + 1)`; test_stack_limit.jl writes `ld.slots[t + 1] = consPtr(..)`).
- `LK.consInt(::Int64)` (pl-incl.jl:582), `LK.valInt` (pl-incl.jl:531), `LK.consPtr(p::Int, tag)` (pl-inline.jl:26), `LK.arityFunctor` (pl-incl.jl:445),
  `TAG_COMPOUND | STG_GLOBAL` as `_is_gcompound` tests: all exist under those names.
- `lookupFunctorDef(ld.functors, atomword, arity)` and `_alloc_compound!(ld, f, n)` returning the functor-cell position (pl-inline.jl:472, `allocGlobalCells!` returns
  `gTop + 1`): the same calls as test_findall_swipl.jl:232-237, test_stack_limit.jl:303, test_compound_cells.jl:20.
- The dict cell layout (functor, tag, then value/key pairs; `dict_ordered(ld, first value cell, count, Val(true))`) matches `dict_order` and `dict_ordered`.
- Arith test: field names of `number` (type i f mpz mpq), `_number_alloc!`/`_number_free!`/`freeArithLocalData`, `ar_copysign(n1, n2, r)`, `ar_pow(ld, n1, n2, r)`,
  `const_nan = NaN` (sign bit clear), `ar_u_minus(n1, r)`: as the test uses them. `ar_pow` on a rational never reads a float flag (only `check_mpq`), so the bare
  local data's default flags do not matter to it.
- Manifest rows: all four hunks lie in `_manifest_index(T)` where `LD` is defined (line 473); the third element is `must_not_allocate` (a `false` row only permits it);
  `term_t = Int` (SWI-Prolog.jl:91); the `true` rows (c_signbit, c_copysign, _scalar_to_cmp, compare_term_refs) are plain bit/word arithmetic like `_deref_loc`'s row.

### FIXED
- test_dict_resort_leftrows6.jl: `compare_term_refs(words, 1, ...)` was wrong: `base` is the 1-based index of the FIRST KEY (pl-read.jl:2779 passes `argv + 1`), pair p's key
  is `words[base + 2p]`; the test's keys sit at 2, 4, 6, so base is 2 (the old rows would have compared the 0 values). An unused `dict_functor(ld, 0)` line removed.
- NEW test rows: `h(0, 10, 9, 20, 3)` (odd arity, descending "keys", not a dict) is left alone: kills the mutant that drops the functor-name test (LR6-R5).

### Still UNVERIFIED-UNTIL-RUN
- `cmp_dict_index(mixed, 2, 0) < 0`: that compareStandard_cells orders the atoms `alpha` < `beta` (marked in the test).
- LR6-S5 (float_fractional_part(-3.0)): whether Julia's `modf(-3.0)[1]` is -0.0 (then the mutant is EQUIVALENT) or +0.0 (then test_arith_swipl kills it).
- LR6-S6, LR6-S7 (the sign of the zero-divide): no row evaluates 1/0.0 or (-0.0)**(-1) under float_zero_div=infinity (`float_zero_div` is only in test_prolog_flag_swipl.jl):
  EXPECTED SURVIVORS, a gap to close with a row (needs a flag-setting path) or to rule equivalent.
- Everything else (the two new test files, the 34 mutants' KILL claims) has never run.

### cpNumber (task 3)
Exactly ONE definition in this tree: src/pl-arith.jl:82 (`function cpNumber`), marker `# PORT: pl-gmp.c cpNumber`. No src/pl-gmp.jl or src/os file defines it.
wip/lane-leftrows4 (and leftrows, 2, 3, 5, 7, 8, 9) each have ONE definition too, at src/pl-arith.jl:61 with the marker `# PORT: pl-arith.c cpNumber`: leftrows4 did not move it.
So no duplicate today; MERGE RISK: both lanes edit the same lines (leftrows6 changes the marker line and the file header's UPSTREAM line): a textual conflict at the merge,
not a double definition. If leftrows4 later ports pl-gmp.c rows into src/pl-gmp.jl it must NOT add another `cpNumber`.

## Skipped rows (C function: reason)
- pl-arith.c `<` `>` `=<` `>=` `=\\=` `=:=`: ALREADY PORTED (`pl_lt2_va` etc., `# PORT: pl-arith.c lt as pl_lt2_va`...): the queue name is
  the PRED_IMPL name, the marker the C function name (lt, gt, leq, geq, neq, eq): dispatcher name-map rows
  (LK_PORT_NAME_MAP.tsv): `<`->lt, `>`->gt, `=<`->leq, `>=`->geq, `=\\=`->neq, `=:=`->eq.
- pl-arith.c registerFunction, registerBuiltinFunctions, cleanupArith: no data: the function table is the static `ar_funcdefs`
  tuple found by name/arity (file-wide DIVERGES); nothing is registered or freed at run time.
- pl-arith.c seed_from_crypt_context: __WINDOWS__ only (CryptGenRandom).
- pl-arith.c BINAIRY_FLOAT_FUNCTION, BINAIRY_INT_FUNCTION, UNAIRY_FLOAT_FUNCTION: macros (templates); their instances (ar_sin, ar_atan2, ar_xor...) are ported.
- pl-dict.c `:<` -> `unify_left_dict`, `>:<` -> `punify_dict`: ALREADY PORTED (pl_unify_left_dict2_va, pl_punify_dict2_va): name-map rows.
- pl-dict.c fix_firstvars, resortDictsInClause, resortDictsInCodes: walk a clause's VM code (stepPC, fetchop, H_FUNCTOR...) to reorder
  dict k-v code ranges after a .qlf reload; the kernel has no .qlf clause loader and its clause code is not that layout.
- pl-dict.c API_STUB: macro.

## Design questions
1. cmp_dict_index: upstream compares an integer key against an atom key through `valInt` of the atom word (arbitrary); the kernel keeps
   numbers-before-atoms (compareStandard_cells). Recorded as DIVERGES; confirm no change wanted.
2. registerFunction/registerBuiltinFunctions/cleanupArith: mark as "no-data" rows in the queue, or add no-op ported functions (as
   clearNumber)? Recommendation: no-data (the table is a compile-time constant).
