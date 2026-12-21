# S13N handoff (branch wip/s13n, from 6b6d8954e; edit-only, nothing run in a warm daemon)

Source of the rows: CI run 50734643381 (gate/s13k Evidence shards), logs via workflows/ci_job_log.sh.

## Row 1: test_stream2f_functions.jl:215  `_s2f("%d%As%d", 1, "a b", 2)` count 8 vs 7
- Cause: the test's own miscount. "1'a b'2" is 1 + 5 + 1 = 7 characters. The C adds what writeAtomText returns
  (pl-stream.c:2640 `printed += (int)n`), and the neighbouring row "<%As>" -> 7 agrees.
- Fix: test, commit ff66f1c01 (7). Confirm: test/files/test_stream2f_functions.jl, all three term types (the file runs [ref, alt, alt_interned]).

## Row 2: test_file1_rest.jl:444 wait_for_input/3 on a file stream
- Cause: `_enc` (test line 26) called sym_text on the stream blob (src/default_term.jl:212 throws on a blob).
- Fix: test, commit ff66f1c01: `is_blob(t) && return "b" * _codes(String(blob_type(t)))`. The occursin check on
  `domain_error` / `waitable_stream` is kept. Confirm: test/files/test_file1_rest.jl, three term types (AltBlob supplies is_blob/blob_type, alt_term.jl:196-197).

## Row 3a: test_smallgap5.jl:133 `$track_atom/2` existence_error text
- Cause: the harness (_rcall) writes the answer with ignore_ops, as write_canonical does. swipl 10.1.20
  `catch('$track_atom'(x,[]),E,(write_canonical(E),nl))` prints
  error(existence_error(procedure,/('$track_atom',2)),context(:(system,/(catch,3)),_)). The test looked for the operator form.
- Fix: test, commit e32822b18. Confirm: test/core_lang/test_smallgap5.jl, three term types.

## Row 3b: test_clause_vm_swipl.jl:190 (5 rows: t19, t23, t24, t25, t30)
- t19 (b_smallint 131 for 1) and t30 (h_smallint 899 for 7): KERNEL differs from the C. pl-comp.c:3027 emits the plain integer
  `(scode)i` and unify_vmi prints `(scode)*bp++` (pl-comp.c:7931); the kernel's operand is the tagged word (consInt, L1d step 4:
  src/pl-comp.jl:1740), 899 = 7<<7|3, 131 = 1<<7|3. Fix: src/pl-comp.jl unify_vmi prints valInt(w) for H_SMALLINT/B_SMALLINT, and
  vm_compile_instruction (the inverse, `$vm_assert`-style assembler) stores consInt(val). Commit c68028a0c.
- t23 (h_string), t24 (h_mpz), t25 (h_string + h_float): the PC numbers after an inline string/float/mpz differ. swipl stores
  these inline (pl-vmi.c:556 H_FLOAT CODES_PER_DOUBLE, :603 H_MPZ and :615 H_STRING VM_DYNARGC); the kernel holds them in the clause's
  literal table behind one operand word (documented DIVERGES, src/pl-comp.jl unify_vmi header). Same instructions, same order.
  Fix: test, commit c68028a0c: _CV_KERNEL_PCS pins both texts per row (swipl's from the .out, the kernel's), the live-swipl compare against the .out is kept.
  CHECKLIST item: a known difference (inline operand words), not a bug to chase.
- Confirm: test/db/test_clause_vm_swipl.jl on all three term types; the unify_vmi/vm_compile edit also touches
  test/db/test_assert_swipl.jl (h_smallint listing "dynamic | h_smallint i_exitfact") and any `$vm_assert` test: run those too.

## Row 4a: test_gate_split.jl:165 types([src/pl-comp.jl, docs/architecture.md]) == "chunk" answered "all"
- Cause: src/pl-comp.jl is a trigger now (test/term_scope.jl:124 unions the sources an ALL file names; test_clause_vm_swipl.jl
  names it). The gate logic is right, the fixture stale. Fix: test, commit b14eaaa3d (src/pl-bag.jl as the chunk example, with a
  `!(in triggers)` guard, and pl-comp.jl pinned "all"). Confirm: test/test_gate_split.jl (14 min file; text only, no term type).

## Row 4b: test_r2_status.jl:324 and :621 (reference-type run only; text only)
- Cause: two ratchet floors the landed ports outran. Measured with a plain `julia +1.13.4` script (tools/r2_status.jl, the generator's own
  r2_refusal_rows / r2_collect, tree 6b6d8954e): 80 refusal rows, 4 in src/pl-qlf.jl (floor was 6); 833 rows, 71 owned, 49 NO OWNER (floor was 95).
  The floors sit AT the measured counts; the closed owner rows came from ports landed since S04 (git log docs/r2_owners.tsv).
- Fix: test, the commit after b14eaaa3d (floors 4 and 71, dated comments). Dispatcher: the 24 closed owner rows are attributed only by that log, not row by row.
  Confirm: test/test_r2_status.jl (text only, one run).
