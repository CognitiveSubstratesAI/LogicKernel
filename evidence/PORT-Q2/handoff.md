# PORT-Q2 handoff (pl-ctype.c class-A, wip/port-q2 in ~/code/lk-portq2, off origin/main 6ef672048)

Edit-only; nothing was run in Julia. Nothing pushed.

## Finding (step 0)
The queue's "uncounted PORT marker" on 16 of the 18 class-A rows means: the marker exists, in
src/os/pl-ctype-pred.jl, whose header is `# ORIGINAL` + `# UPSTREAM-PARTS:` (lk_progress.py: "UPSTREAM-PARTS files
do not count"). Only src/os/pl-ctype.jl (`# UPSTREAM:` header, the mirrored path) counts.

## Done (commit e57ca3042: src/os/pl-ctype.jl, src/os/pl-ctype-pred.jl, test/static_analysis_manifest.jl)
- MOVED unchanged from pl-ctype-pred.jl into pl-ctype.jl (so they count): f_is_ascii, fiscsym, fiscsymf, iseof, isnl,
  fparen, rparen, fwidth, fdigit, rdigit, ff_decimal, fxdigit, rxdigit. `f_paren_close`, `f_paren_open`, `PL_wcwidth`,
  `f_is_decimal`, `decimal_weight` are defined in src/pl-read.jl (loaded later than pl-ctype.jl): resolved at call time.
- NEW: `@mkctype` macro (mkctype; DIVERGES: the 13 f_is_* stay written out with docstrings in pl-ctype-pred.jl, the macro
  is not what defines them; the test compares its expansion with them) and `initUnicodeAtoms` (DIVERGES: no
  LD->unicode_atoms field, answers S_UATOMS_ACCEPT).
- Manifest: row `(LK.initUnicodeAtoms, Tuple{}, true)`; DISPATCH_EXEMPT row for `LK.var"@mkctype"`
  `Tuple{LineNumberNode, Module, Any, Any}` (signature guessed from @one_cycle's row; if the manifest test names another
  tuple, fix the row).
- pl-ctype.jl header comment updated (initUnicodeAtoms is now at its end).

## Test (commit 2e719bc2f): test/core_text/test_ctype_class_a_swipl.jl
Header: ALL (no term built). Expected values from swipl 10.1.20 (probed 2026-12-05). fwidth(0x7f)/(0x1f) == -1 is read
off the absence of a width(W) solution (hand-written, commented). Not added to pkgtest_costs.tsv / unit_costs.tsv.

## Already ported under the same C name, still in an UPSTREAM-PARTS file (stay uncounted, NOT moved)
- char_type_by_name, advanceGen, get_chr_from_text (marker `get_chr_from_text as ctype_get_chr_from_text`): they use the
  `CTF` class table, `generator`, `PL_chars_t` and atoms, which load after pl-ctype.jl; a signature annotation
  `::PL_chars_t` is evaluated at definition time, so a move needs the load order changed or a file split.
  Design question for the dispatcher: how should FLI-dependent halves of a C file count? (option: a second
  `# UPSTREAM:` file at the mirrored path is impossible; option: move the pl-ctype.jl include after the FLI and give
  pl-ctype-pred.jl's content to it; recommendation: ask whether lk_progress.py may count UPSTREAM-PARTS files.)

## Skipped
- mkctype / initUnicodeAtoms: done. Nothing else skipped from class A.

## First Julia run (in order)
`tools/warm.sh fmt`, `check`, the new test file on all three term types (`warm.sh file test/core_text/test_ctype_class_a_swipl.jl`
per type), test/test_type_discipline.jl, JET via the manifest, `tools/pkgtest_way.sh test/core_text/test_ctype_class_a_swipl.jl`,
then tools/port_check.jl (marker/definition pairing for the macro and the moved functions).
Watch: (1) the `_CtypeMk` module in the test: `import LogicKernel as LK` inside a nested module, the macro's `esc` expansion
reading `PL_ctype_flags` and the mask names there; (2) port_check wanting a `macro` definition right after the
`# PORT: ... mkctype` / `# DIVERGES` / docstring lines (docstring between marker and macro, as for lccats); (3) `initUnicodeAtoms()::Sunicode_atoms_t`
names an enum from pl-stream.jl, loaded after pl-ctype.jl: the return annotation is read when the function runs; if JET or
a load-order lint objects, drop the annotation; (4) the manifest's DISPATCH_EXEMPT tuple for the macro.
