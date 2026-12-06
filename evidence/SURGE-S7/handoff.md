# SURGE-S7 handoff (src/pl-atom.c class A, 10 rows)

Branch wip/surge-s7 off origin/main 6ef672048. Edit-only: nothing was run. Piece 1 (code) and piece 2 (manifest rows, architecture rows, test file, boot-image pin) are committed; nothing was run.

## Ported (code, committed in piece 1)
- src/pl-atom.jl (appended at the end, header NOT PORTED comment updated): `ATOM_REF_COUNT_MASK`, `ATOM_REF_COUNT` (pl-incl.h),
  `sizeof_atom` (ORIGINAL, 48), `_c_strcmp` (ORIGINAL helper, strcmp over byte vectors), `tracking(a, t_tracking)` (t_tracking is an
  argument: DIVERGES), `is_volatile_atom(atoms, a)`, `atom_space(atoms)::Int`, `struct Match` (C `struct match`; `match` is Base.match),
  `stringMatch`, `compareMatch(m1, m2)::Int`.
- src/os/pl-text.jl: `is_identifier_text(txt::PL_chars_t)::Bool` (header gained `UPSTREAM: ... src/pl-atom.c`; ENC_ISO_LATIN_1 and ENC_WCHAR, other -> false).
  It lives there because PL_chars_t is defined after pl-atom.jl and pl-fli.jl in the include order.
- src/pl-fli.jl (before `PL_predicates_from_atom`): `atom_references(ld, A1, A2)::Bool` (the `$atom_references/2` body), `pl_atom_references2_va`,
  `pl_atom_hashstat(ld, idx, n)::foreign_t` (FRG `$atom_hashstat/2`); `PL_predicates_from_atom` gained `$atom_references/2` after `blob/2`.
- src/pl-ext.jl: `foreigns` gained `PL_extension("\$atom_hashstat", 2, pl_atom_hashstat, 0x00)` before `$garbage_collect/1` (pl-ext.c:167).

## Already exists
- none of the rows (git log -S over all refs for each name: no earlier marker). `$atom_references/2` was once "refused by name" (d2f126fcb), the refusal is gone on main.

## Blocked on (not ported, listed in the pl-atom.jl header)
- `AGC_wanted`: `GD->atoms.non_garbage` and the per-type `unregistered`, `non_garbage`, `gc_margin` (atoms_t and PL_blob_t / blob_registration have none).
- `PL_agc_hook`: `GD->atoms.gc_hook` field and the `PL_agc_hook_t` type.
- `releaseReservedAtoms`: `LD->atoms.reserved` and the batch `reserveAtom` (owner ATOM1; `reserveAtom` here takes one slot at a time).
- `track_atom/2` (`$track_atom`, O_DEBUG_ATOMGC) and `atomLogFd`: not in the row list; only `tracking` is ported.

## Done in piece 2 (SURGE-S7b)
- 6c0e616b1 DOC: manifest rows (11, as listed in piece 1's list) and the docs/architecture.md rows (pl-atom.jl, pl-fli.jl, pl-text.jl, pl-ext.jl).
- 5e0a46ec4 TEST: test/core_lang/test_atom_class_a_swipl.jl (TERM TYPES PER CHUNK: ALL; hand-written values, swipl not asked) and the boot-image pin
  `_BI_KERNEL_MISSING_FOREIGN` 187 -> 185 (derived, not run). `_BI_KERNEL_COLUMNS` unchanged: the oracle's rows for both predicates (test_boot_image_swipl_rows.out
  lines 1040-1041) carry flags 01100000, the same as blob/2 (1697) and dwim_match/3 (1781), whose kernel rows (PL_FA_VARARGS; FRG 0x00) need no entry.
- Rows tested: atom_references (+ wrapper, registration after blob/2), pl_atom_hashstat (bucket sum over all buckets, own bucket, out-of-range, non-integer,
  FRG order before $garbage_collect), is_volatile_atom, atom_space, sizeof_atom, compareMatch, stringMatch, tracking, ATOM_REF_COUNT, is_identifier_text.

## TO DO (gate operator)
1. `tools/warm.sh fmt`, `check`, the test file on three term types, test/test_type_discipline.jl, `julia --project=. tools/port_check.jl --write-inventory`,
   `tools/pkgtest_way.sh test/core_lang/test_atom_class_a_swipl.jl`, test/db/test_boot_image_swipl.jl on three types (the 185 is derived: the PIN line prints the measure).
2. The statistics key `atom_space` (src/pl-prims.jl ~4463) still answers 0: wiring it is a gate decision.

## First-run risks
- No struct of the atom table changed (`atoms_t`, `atom`, `blob_registration` untouched): no daemon restart for those; a new struct `Match` is added (a new type: harmless).
- `foreigns` gained an entry: the generated `_fcall_det` tree and the boot-image test (item 3) read it; a test that counts `foreigns` was not found (git grep for `LK.foreigns` in test: none).
- `PL_extension(... pl_atom_hashstat, 0x00)` follows the other FRG rows (`pl_dwim_match`), whose functions take `(ld, t1, t2, ...)`.
- `is_identifier_text` is in pl-text.jl, calls `f_is_prolog_atom_start` (pl-read.jl, later load: resolved at run time, as the neighbours do).
- `ATOM_REF_COUNT_MASK = ~ATOM_STATE_MASK` is a UInt32 const; lint_globals reads module-level constants only for mutable state.
- the statistics key `atom_space` (src/pl-prims.jl ~4463) still answers 0; wiring it to `atom_space(ld.atoms)` changes a statistics answer and was left for the gate's decision (a test may pin 0).
- the test's engine rows (`_s7_engine`, copied from Q8's helper) assume a new atom made through `putSlotValue!` has count 1 and a built-in `true` count 0; the pl_atom_hashstat loop calls
  the function once per bucket (buckets, 4096 by default) with `PL_new_term_refs`/`PL_reset_term_refs`; `m(UInt8[...])`-style rows rely on `lookupAtom` accepting NUL bytes (test_atom_table.jl does).
- the compareMatch rows compare by sign only; the 0xE9-versus-`z` row needs the unsigned-byte difference (`_c_strcmp`).
- the `is_identifier_text` rows for 'é' and '日本' depend on `f_is_prolog_atom_start` / `f_is_prolog_identifier_continue` for those code points (the Q8 oracle rows say these atoms need no quotes).
