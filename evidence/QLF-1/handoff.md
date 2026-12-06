# QLF-1 handoff (pl-qlf.c rows off origin/main 6ef672048)

STATE: edit-only, nothing run (no Julia, no warm.sh). Branch wip/qlf-1, four commits on origin/main; nothing pushed. Gate to run: `tools/warm.sh check`
(fmt, check, the Pkg.test-way run of test/files/test_qlf_swipl.jl), the changed test file on all three term types, test/test_type_discipline.jl.
The test file's header says ALL term types per chunk (it builds on `_QL = lk_term_type(...)`).

## Rows done (C name -> Julia name, src/pl-qlf.jl)
- `$map_id`, `$close_wic`, `$qlf_close`, `$unmap_id` (+ `$qlf_current_source`, `$qlf_dependency`, same commit): NULL-state branch, the six hunks of
  bc6d688b2 (an earlier lane, not on main) cherry-picked as one commit; answers re-probed on swipl 10.1.20. `$map_id` -> permission_error(map, identifier, A1);
  `$close_wic` fails; `$qlf_close` and `$unmap_id` succeed. The test file's lists became 14 no-state / 8 refused.
- `freeXRSymbol`, `freeMapping` -> same names: key decoding kept, `PL_unregister_atom` left out (no atom GC). They have no observable effect (a mutant on them is
  equivalent by design); like `freeFlagSymbol` (src/pl-flag.jl) they could instead be listed NOT PORTED: dispatcher's choice, they are marked PORT now.
- `mp_cpsign` -> `mp_cpsign(hdrsize::Int64, mpsize::Int32)::Int32`.
- `mpz_hdr_size` -> `mpz_hdr_size(hdrsize::Int64) -> (limpsize::Int32, wsize::Int)`: GMP's mpz_t is a BigInt by value, so the C's `_mp_size/_mp_alloc` stores and `*wszp`
  come back as a pair.
- `qlfCleanup` -> `qlfCleanup(ld)`: `ld.qlf_write_state` is `Nothing` (LD2), the loop and the getstr buffer do not exist; asserts that.
- `loadWicFile` -> `loadWicFile(gd, ld, file)`: `Sopen_file(file, "rb")`, `warning(...)` on failure, `Sclose`. Its callee `loadWicFromStream(::Type{T}, rcpath, fd)` is a
  REFUSAL STUB (`ORIGINAL (QLF-1)`, throws NotPortedError), not a port.
- `PL_qlf_put_atom`, `PL_qlf_get_atom` -> same names, `(ld, a, s)` / `(ld, s) -> T`: the only reachable branch (no write/read state) is upstream's `fatalError`, a Julia `error`.

## Already existing on main (not touched)
`$qlf_start_module`, `$qlf_start_sub_module`, `$qlf_assert_clause`, `$qlf_include`, `$import_wic`, `$add_directive_wic`: the no-state shells (src/pl-qlf.jl, markers
`qlf_start_module as pl_qlf_start_module1_va`, ...). Their state branches are blocked on the reader/writer chain below.

## Rows blocked (name -> ref and callee)
The chain is wip/qlf3 (and the QLF1B/QLF2/QLF3 commits: 89f8585a0 reader piece 1, a2ad9a1b1 reader piece 2a, 0756a5284 loadStatement/loadPart, aba719972 + 69857b437 qlfOpen,
qlfClose, putAtom, saveXR, writeWicHeader, 294ba2aa6 XR table writers). Everything needs its `wic_state` struct (this branch has none; `ld.qlf_write_state` is `Nothing`).
- `loadWicFd` -> `wic_state`, `qlfIsCompatible`, `pushPathTranslation`/`popPathTranslation`, `loadStatement`, `qlfGetString`, `loadWicFile` (recursive).
- `loadWicFromStream` (the real one) -> `wic_state`, `pushXrIdTable`/`popXrIdTable`, `loadWicFd`; replace the stub in this file when they land.
- `$open_wic`, `$qlf_open` -> `wic_state`, `qlfOpen`, `writeWicHeader`; `$qlf_load` -> `loadWicFd` chain (and `qlf_load` flags); `$file_hash`, `$qlf_module`,
  `$qlf_sources`, `$qlf_versions`, `$qlf_is_compatible` -> qlf3 reader pieces (qlfInfo, qlfModuleInfo, qlfSourceInfo).
- `$map_id` / `$unmap_id` state branches -> `wic_state.idMap`, `get_id`, `get_procedure`; `$qlf_start_module`, `$qlf_start_sub_module`, `$qlf_include`, `$qlf_assert_clause`,
  `$add_directive_wic`, `$import_wic` state branches -> `qlfStartModule`, `sourceMark`, `saveWicClause`, `addDirectiveWic` with state, `importWic`.
- `PL_qlf_get_int32/int64/double`, `PL_qlf_put_int32/int64/double` -> `qlfGetInt32`/`qlfGetInt64`/`qlfGetDouble`, `qlfPutInt32`/`qlfPutInt64`/`qlfPutDouble` (89f8585a0, aba719972);
  `PL_qlf_put_atom` / `PL_qlf_get_atom` state branches -> `putAtom`, `loadXR`.
- Taken by the queue's O list but not touched here: `$qlf_open` etc as above.

## Files changed
src/pl-qlf.jl, test/files/test_qlf_swipl.jl (rows: the 6-predicate no-state answers, mp_cpsign, mpz_hdr_size, the free callbacks + qlfCleanup, loadWicFile, PL_qlf_*_atom),
test/static_analysis_manifest.jl (6 T-dependent rows after `_qlf_refused`, 4+ non-T rows after `addDirectiveWic`), docs/architecture.md (pl-qlf row).
docs/port_inventory.md is generated: `julia --project=. tools/port_check.jl --write-inventory` (not run).

## First-run risks
- `mp_cpsign`/`mpz_hdr_size` signatures use `Int64`/`Int32`: a caller with `Int` literals needs the conversions (the test does them).
- Manifest rows: `loadWicFromStream` has return type Bool and always throws; JET may report the unreachable return at the call in `loadWicFile`.
- `freeXRSymbol`/`freeMapping` evaluate `isAtomW(w)` as a bare statement (value unused): a lint or JET unused-result remark is possible.
- `qlfCleanup`: `ld.qlf_write_state === nothing || error(...)` is constant on the typed field.
- test `loadWicFile`: `clearPrologFlagMask!(ld, PLFLAG_REPORT_ERROR)` on an unbooted database, `warning` then prints nothing; if the flag mask is not initialised there, the warning
  path runs against an unbooted database (what the row wants to avoid).
- the cherry-picked six-predicate test rows were never run (they came "unrun, unparsed" from their lane).
- No struct changed: no daemon restart. A conflict with the other ref carrying bc6d688b2's hunks is textually identical, so it should merge clean.
