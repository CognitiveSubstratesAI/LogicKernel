# SURGE-S21 handoff (pl-glob.c, pl-qlf.c class A)

Branch wip/surge-s21 off origin/main 6ef672048. Edit-only: nothing was run.

## Ported
- src/os/pl-glob.jl: `initPattern`, `discardPattern` (called by `compilePattern`), `utf8_peek` (called by `compile_pattern`'s
  range test), `utf8_add_path`, `expand_str` (called by `expand` in place of the push and the index; the start state is
  `fend = utf8_add_path(files, "")`).
- src/pl-qlf.jl: `get_id(gd, ld, t)` (atom, functor as `(name, arity)`, or nothing with the error raised).
- Manifest rows: test/static_analysis_manifest.jl (all `false`); docs/architecture.md rows of pl-glob.jl and pl-qlf.jl extended.
- Test: test/files/test_glob_qlf_class_a_swipl.jl (ALL term types; swipl 10.1.20 values for wildcard_match and expand_file_name,
  hand-written for the direct calls and get_id, the header says which).

## Already exists
- `sort_expand`: src/os/pl-glob.jl (`# PORT: pl-glob.c compareBagEntries as sort_expand`, main). Not ported again.

## Blocked on
- `freeMapping` (pl-qlf.c:4381): its whole body is `PL_unregister_atom` on the two ids: needs atom reference counts (atom GC);
  also belongs with the `idMap` table of a state file, which main does not open (`ld.qlf_write_state` is `nothing`).
- `mpz_hdr_size`, `mp_cpsign` (pl-qlf.c:1176, 1197): they fill the GMP/BF stack layout (`_mp_size`, `_mp_alloc`, limb counts) for
  `qlf_mpz_load`/`qlf_mpq_load`; the kernel's integers are `BigInt`/`Rational{BigInt}` values. The loader helpers
  `qlf_mpz_load`, `qlf_mpq_load` (sign taken from the header there) are on wip/port-i5 (commit 5c895ae40), not on main: that
  branch owns this; no `mp_cpsign` or `mpz_hdr_size` marker exists on any ref.

## First-run risks
- `get_id` on `user:zzz(1)`: relies on `get_procedure(..., GP_FINDHERE|GP_EXISTENCE_ERROR)` raising `existence_error(procedure, _)`.
- `PL_syntax_error` formal shape `syntax_error(Message)` read by `_s21_is` (the test names the message atom).
- `a[B-D]e` on `ace` with case_sensitive(false): swipl says no; the kernel is compared against that.
- Format: the `if` in compile_pattern is split over two lines by hand (margin 92); `fmt` may move it.
- No struct changed (no daemon restart). Daemon: none used.

## REGISTER
REGISTER: get_id, src/pl-qlf.c:4390-4415
