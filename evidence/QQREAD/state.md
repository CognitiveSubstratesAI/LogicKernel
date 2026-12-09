# QQREAD state (wip/qqread, from main a442a9c61)

Piece 1 (reader core) is WRITTEN, NOT RUN (edit-only step; no Julia was run). Everything below is untested.

## Done (src/pl-read.jl, search by name)
- read_data: new fields `quasi_quotations`, `qq`, `qq_tail` (after `comments`) and `qq_id` (last); `init_read_data` call updated.
- pframe: new fields `qq_result`, `qq_av`, `qq_pv` (last); the `pframe{T}(...)` call in `complex_term` gets `0, 0, 0`.
- New block "quasi-quotations (pl-read.c)" before `simple_term`: `_QQ_LIVE`/`_qq_register!`/`_qq_unregister!` (handle
  registry: the integer handle replaces upstream's `ReadData` pointer in `'$quasi_quotation'(Handle,Start,Len)`),
  `_ts_put_term!`, `get_quasi_quotation` (C :3255), `is_quasi_quotation_syntax` (C :2523), `parse_quasi_quotations` (C :2489),
  `read_qq_start` (C :6274), `read_qq_resume` (C :6326).
- `start_pframe`/`resume_pframe`: PF_QQ now calls them (the NotPortedError refusal is gone there).
- `read_term`: calls `parse_quasi_quotations` after `bind_variable_names` (C :6631); `_qq_unregister!(rd)` at `@label out`.
- `is_singleton`: the qq-list scan of C :2279-2310 is in.

## NOT done
1. `read_term_from_stream`: the `qq != 0 && throw(NotPortedError ...)` block must become `rd.quasi_quotations = qq`
   (search "read_term's quasi_quotations option"); also fix the header comments that still say quasi-quotations are
   refused: pl-read.jl near "quasi_quotations flag is ON ... which the parser then refuses", the DIVERGES notes above
   `read_clause`/`read_term_from_stream`/`check_singletons`-area ("no quasi-quotation scan"), and the comment above
   `PL_predicates_from_read` ("`$qq_open/2` (the kernel's reader refuses quasi-quotations)").
2. `$qq_open/2` (C :2446): write `pl_qq_open2_va` (model: `pl_open_string2_va` in src/pl-string.jl:1127, `Sopenmem(bufp, Ref(len), "rF")`,
   `s.encoding = ENC_UTF8`, `ptr_to_location(rd.base + start, rd)` -> `setFileNameStream(gd, s, pos.file)` when `pos.file !== nothing`,
   `s.position = s.posbuf` and copy the IOPOS fields when `pos.position.lineno > 0`, `PL_unify_stream(ld, A2, s)`).
   Args: `PL_is_functor(ld, A1, mk_sym(T, Symbol("\$quasi_quotation")), 3)`, `PL_get_pointer_ex`, `PL_get_size_ex(ld, t)` (Int form) x2;
   look the handle up in `_QQ_LIVE`; absent or `magic != RD_MAGIC`: `existence_error(read_context, A1)`; not that functor: `type_error(read_context, A1)`
   (use PL_error with ERR_EXISTENCE / ERR_TYPE as the neighbouring code does). Register it in `PL_predicates_from_read`
   as `PL_extension("\$qq_open", 2, pl_qq_open2_va, PL_FA_VARARGS)`.
   Boot-image pin: `$qq_open/2` is a foreign row of `system` in test/db/test_boot_image_swipl_rows.out, so
   `_BI_KERNEL_MISSING_FOREIGN` in test/db/test_boot_image_swipl.jl goes 150 -> 149 (derived, to be measured at the gate; add the dated comment line).
3. Existing tests that pin the old refusal and must change: test/core_text/test_read_term_swipl.jl (~l.271-300, `{|x||y|}` cases),
   test/core_text/test_read_stream_swipl.jl (~l.617-623, rt302 quasi_quotations option), test/core_text/test_read_positions_swipl.jl (~l.489-500).
   `{|a}` stays a syntax error; check each against swipl before editing.
4. A new test file (assertions only) and tools/mutants/QQREAD.py (format of tools/mutants/*.py; each `old` once; TARGETS = every file that reads
   a quasi-quotation, i.e. the new file plus the three above). Expected values from swipl where it can be queried.
5. The two swipl-devel test files (core_text/test_qq, library/test_strings) also need library(quasi_quotations) and library(strings)
   from Prolog (`'$parse_quasi_quotations'/2` is library/quasi_quotations.pl:245-255, not boot); NOT checked whether the kernel can load them.

## NOT read
- test_qq / test_strings themselves; library/quasi_quotations.pl; how `PL_get_list`/`PL_var_occurs_in` behave when the tail slot is aliased
  (used as in `singletonWarning`); `variable.times` mutability (is_singleton does `var.times += 1`: check `struct variable` is mutable).
- Risks to check first when Julia runs: `_unify_position!` tuple types (token.start type), `callProlog`'s `@assert` on lTop, `export_cells` call form,
  `_ts_link_word!` for a type that is a bare variable.

## Tests to run at the gate
`tools/pkgtest_way.sh` on each changed test file; the three read tests above; test/db/test_boot_image_swipl.jl; test/test_type_discipline.jl
(the module-level `_QQ_LIVE`/`_QQ_NEXT` are new globals: it may object); `check`.

Lane state: no daemon used. No pushes.
