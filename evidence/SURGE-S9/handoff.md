# SURGE-S9 handoff (src/pl-arith.c, 11 queue rows)

Branch wip/surge-s9 off origin/main 6ef672048. Edit-only: nothing was run.

## Ported (src/pl-arith.jl, marker `# PORT: pl-arith.c <name>`)
- `pushForMark(stack, p, wr)::Bool`, `popForMark(stack)::(p, wr)`: the segstack helpers evalExpression_cells had inlined;
  now functions, called at its four sites (same word `(p << 1) | wr`, same arithmetic shift). DIVERGES comments name the locations.
- `nan15(ld)`: reads "1.5NaN" through `str_number` and returns the NaN. `const_nan` stays a constant (existing DIVERGES at its
  definition; test_read_swipl.jl already checks the bits) — nan15 is the function the constant is checked against.

## Already exists
- `<`, `>`, `=<`, `>=`, `=\=`, `=:=` (the queue's `=` is `=:=`; there is no PRED_IMPL named `=` in pl-arith.c):
  `pl_lt2_va`, `pl_gt2_va`, `pl_leq2_va`, `pl_geq2_va`, `pl_neq2_va`, `pl_eq2_va` over `compareNumbers`/`ar_compare`
  (src/pl-arith.jl ~2929-3021, registered ~3311).
- `copysign`: `ar_copysign` (src/pl-arith.jl:738); `signbit`: `ar_signbit` (src/pl-arith.jl:707), both with PORT markers.

## Blocked: none.

## Test: test/core_lang/test_arith_marks_swipl.jl (ALL term types)
pushForMark/popForMark roundtrip, nan15 bits, ar_compare on all six ops (incl. NaN, -0.0), ar_signbit, ar_copysign. Hand-written values
(reasons in its header); nothing was run.

## Manifest
test/static_analysis_manifest.jl: three rows after `evalExpression_cells` (comment SURGE-S9), `must_not_allocate=false`.

## First-run risks
- `LK.number()` field assignment as in test_read_swipl.jl; `_rdb(...).ld` as in the Q8 test (assumed the same engine builder).
- `ar_compare` of `-0.0` vs `0.0` relies on `cmpNumbers` giving CMPEX_EQUAL (swipl: `-0.0 =:= 0.0` true).
- `ar_compare` with NaN vs 1 via cmpNumbers must give not-equal (comment in source says it does).
- docs/port_inventory.md rows not hand-edited: `port_check --write-inventory` at the gate. No struct changed (no daemon restart).
- First-run order: tools/warm.sh fmt; check; the test file on three term types; test_type_discipline; pkgtest_way.sh.
