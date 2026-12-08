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

## Written, NOT committed at the hand-back (the cap hook blocked `git commit`): commit them first
- src/pl-dict.jl: `_scalar_to_cmp`, `compare_dict_entry` (wired into `dict_order`'s sortperm), `compare_term_refs` (wired into
  `dict_order_term_refs`), `cmp_dict_index` (wired into `pl_dict_sort_indexes`), `resort_dicts_in_term` + `resortDictsInTerm`
  (the pin's walk, no caller: loadQlfTerm / resortDictsInClause not ported).
- test/static_analysis_manifest.jl: rows for the pl-dict.jl functions above (dict section near dict_order, cmp_dict_index near
  pl_dict_sort_indexes, compare_term_refs near dict_order_term_refs). The pl-dict.jl edit and these rows were `git add`ed or are
  in the working tree; run `git status` first.
- test/core_lang/test_dict_resort_leftrows6.jl (new, uncommitted): white-box dict layout on the gstack; written without running.
  Unverified guesses to check on first run: `LK.PL_open_foreign_frame` on a bare local data, `ld.slots[t + 1]` as the term-ref slot,
  `LK.consInt`/`consPtr`/`valInt` names, `lookupFunctorDef(ld.functors, atomword, 2)`.
- Commit order: (1) pl-dict.jl + manifest, (2) the test, (3) this file.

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
