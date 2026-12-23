# QLFIRI1 handoff (edit-only: no Julia was run)

Branch wip/s13ah, from wip/s13af (which holds 8b784c272, the inline NotPortedError at the IRI site of open_qlf_file).

## What the C does (pl-qlf.c open_qlf_file, pin 18168e62, lines 3498-3530)
`file_name_is_iri(file)` true: `iri_hook(file, IRI_OPEN, ATOM_read, 0, &s)`, then the stream is made binary. Else `Sopen_file(file, "rbr")`
and a file error on failure. The kernel has no code for the IRI_OPEN answer (LB4, init.pl's `$iri`:iri_hook/4), so src/pl-qlf.jl throws
`NotPortedError{T}(mk_sym(T, Symbol(file)), "iri_hook IRI_OPEN (`$iri`:iri_hook/4 of init.pl)", "LB4")`.
PL_get_file_name(.., PL_FILE_ABSOLUTE) keeps an IRI as it is (IsAbsolutePath accepts one), so the name reaches open_qlf_file as given.

## The test
File test/files/test_qlf_swipl.jl (existing file; appended at the end): helper `_ql_thrown` (returns the exception a goal throws out of
PL_next_solution) and the testset
`an IRI name through '$qlf_versions'/6 and open_qlf_file reaches the IRI_OPEN refusal: NotPortedError naming iri_hook (QLFIRI1)`.
The file has no `ALL`; it declares `_QL = lk_term_type(...)` and the runner (`tools/warm.sh file`) runs it on the three term types.
Rows, for the names http://example.org/a.qlf, https://example.org/dir/b.qlf, ftp://host/c.qlf:
- `$qlf_versions/6` called with the IRI and five unbound variables throws `NotPortedError{_QL}`; culprit is the IRI as a symbol,
  `what` is "iri_hook IRI_OPEN (`$iri`:iri_hook/4 of init.pl)", `step` is "LB4".
- the smallest call, `LK.open_qlf_file(ld, iri)`, throws the same, same fields.
- `$qlf_is_compatible/1` with the IRI answers :notported (via the existing `_ql_call`).
- `file_name_is_iri` lengths 4, 5, 0 (one-letter scheme `h://`), 0 (`/tmp/http://x.qlf`).
- control: `$qlf_versions/6` on `h://example.org/c.qlf` (one-letter scheme, no IRI) is an ordinary missing file: :exception, no refusal.
No swipl is needed, no terminal; every `@test` runs on every host (non-empty under the inert-testset guard).

## To confirm (the daemon)
`tools/warm.sh file test/files/test_qlf_swipl.jl` (then the check, and `tools/pkgtest_way.sh test/files/test_qlf_swipl.jl` before a gate push).
Unrun items: the exact canonical form of the IRI after `PL_get_file_name` (the test expects the name kept as given by the canonicaliser's
`file_name_is_iri` branch; if it differs the culprit row says so), and `fmt` (long lines are within margin 92 except the testset title string).
No mutant rows were written here (edit-only, one piece).
