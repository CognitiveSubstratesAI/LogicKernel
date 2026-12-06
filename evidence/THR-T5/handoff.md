# THR-T5 handoff (row R11 of the thread block, OPT_DOUBLE and the deadline options; edit-only, nothing run)

Worktree ~/code/lk-thr-t5, branch wip/thr-t5 (HEAD at start ec0f136cf = wip/thr-t4). Decision R11 (b) (audit D-1271).
Struct changed: NO (no daemon restart).

## Ported
- src/os/pl-option.jl: the `OPT_DOUBLE` branch of `get_optval` (`PL_get_float_ex`, a `Float64`), `Float64` added to the value union of `get_optval` and `PL_scan_options`; header text updated.
- src/pl-thread.jl (end of file): `timeout_options` (timeout, deadline OPT_DOUBLE; signals OPT_TERM), `DBL_MAX`, `process_deadline_options(ld, options, want_retry = true) -> (ok, deadline, retry)`.
- Manifest rows (2: `process_deadline_options`, `PL_scan_options` on `timeout_options`), docs/architecture.md row THR-T5, test/pkgtest_costs.tsv line (2.0).

## Already existing
Used, not rewritten: the timespec helpers (`timespec_set_dbl`, `timespec_add_double`, `timespec_cmp`, `get_current_timespec`, `RETRY_BLOCK`, wip/thr-qts, merged), `PL_get_float`, `PL_get_float_ex`, `PL_get_bool`, `PL_domain_error`.
**OPT_DOUBLE exists on another ref**: `wip/zip1-r1` commit 4bca2b22b (ZIP1-6) adds the same `OPT_DOUBLE` branch to `get_optval` together with `OPT_STRING`, and widens the value union to `Union{Nothing, Bool, Int, Float64, Vector{UInt8}, T}`. The brief ordered OPT_DOUBLE here, so it is ported here too (the `elseif type == OPT_DOUBLE` hunk is written line for line as there); merging both branches meets in the signature/union lines and the header comment of src/os/pl-option.jl: keep the zip1 union (it has both types) and drop this branch's duplicate. The dispatcher decides the order of landing.

## Deviations from the brief
`deadline` and `retry` of the tuple are `nothing` for NULL (not `Inf`): `get_message!`, `queue_message!` and `cv_timedwait` of this chain take `Union{Nothing, Float64}` and `RETRY_BLOCK` = -1.0; an `Inf` deadline would need a conversion at every call site. `want_retry` (third argument) is `rs != NULL`.

## Blocked on
- `signals(F)` needs no R7 field in upstream's `process_deadline_options` (it only sets the retry interval); the critical count (R7, wip/thr-t1) matters to `is_signalled_unblocked`, which `cv_timedwait` already uses. Nothing blocked in this row.
- The callers: thread_send_message/3, thread_get_message/3 (R10 wrappers), thread_wait/2 (R13).

## Test
test/core_lang/test_thr_t5_class_a_swipl.jl, ALL term types, 7 testsets r01-r07. Option-scan answers from swipl 10.1.20 (type_error float/option/list, instantiation_error, domain_error signal_option, fail without exception), clock and retry values hand-written.

## First-run risks
1. `_ld()` makes `PL_global_data{_P}()` + `PL_local_data{_P}(gd)` + a foreign frame (as the write-family and T4 tests); `PL_scan_options` reads `ld.prolog_flag_unknown_option` and the ISO flag: check an unbooted database has them.
2. Term building: `LK.mk_expr(_P, _P[...])`, `LK.putSlotValue!(ld, t + 1, x)` (3-argument form), `LK.mk_var(_P, LK.fresh_var_keys!(1))` as a variable inside a list; `lk_gnd(_P, Rational{BigInt}(1, 2))` for r01's rational (the AltTerm payload types).
3. `timeout(-0.0)`/`Inf`: `lk_gnd(_P, Inf)` and `PL_get_number` on an infinite float (r01) — if float flags refuse Inf, drop those two rows.
4. `PL_error(ERR_TYPE/ERR_DOMAIN, ..., unbound)` must turn into `instantiation_error` (swipl: `timeout(_)`, `signals(_)`, a partial list): the rows `["instantiation_error"]` of r01, r06, r07.
5. `_formal` reads the third child as "<other>" for any non-atom (a number, a string, a compound); the rows are written that way.
6. r05 compares `d === LK.timespec_set_dbl(dl)` exactly (a Float64 `===`); the other rows use a 1 ms tolerance.
7. Not run: fmt, `warm.sh check`, the file on three term types, `tools/pkgtest_way.sh`, test_type_discipline.jl; tools/mutants/THR-T5.py not written (TARGETS must list test_thr_t5, test_thr_t4, test_thr_t3, test_thr_t2, test_thr_t1, test/thread/test_message_queue_class_a_swipl.jl, test/thread/test_queue_timeout_class_a_swipl.jl, and every file that calls `PL_scan_options`: test/core_text/test_write_family_swipl.jl, test/core_lang/test_fli_words.jl).
