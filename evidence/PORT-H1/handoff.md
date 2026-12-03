# PORT-H1 handoff (wip/port-h1 in ~/code/lk-porth1, base 1adf1eca)

State: piece 1 is committed as 133a8e66 (src/os/pl-file.jl code, 4 PL_extension entries, manifest rows).
Piece 2, the test files, is written and left UNCOMMITTED in the worktree (the 150k cap hook blocked the commit):
test/files/test_pio_swipl.pl, test_pio_swipl.out, test_pio_swipl.jl, test_pio_lazy_swipl.pl, test_pio_lazy_swipl.out.
The .out files are swipl 10.1.20's answers (run with the driver of test_byteio_swipl.jl, current-input rows dropped).

Next agent, in order:
1. `git add` then `git commit` (two calls; subject `UPSTREAM: pl-file.c fill_buffer/read_pending_input/peek_string tests (swipl-devel 18168e62)`).
2. Per-directory greps of test/*/ for `fill_buffer|read_pending_|peek_string|stream_to_lazy|phrase_from_file|pure_input` (the one for TARGETS
   was blocked by the cap); write tools/mutants/PIO1.py (format: tools/mutants/PLFILE1.py; each `old` exactly once, python3 -I count script).
   Mutant ideas: pass 1 of the UTF-8 branch (`ec <= es` to `ec < es`), `re_buffer` leftover length, `skip_cr` DOS branch, the
   position restore after a failed unification (t29), `fill_buffer`'s `s.bufp -= 1`, the NBUF permission error (t32), peek_string's
   `text.length >= len`, the buffer doubling (t20), the UTF-16 pair check (t10/t11/t16), `unifyDiffList`'s tail unify (t1/t3).
3. `python3 -I tools/test_mutate_ci.py`, `git diff --check`, `bash ~/backups/lk-tools/pubscan.sh 1adf1eca..HEAD`,
   the field-count script ~/backups/lk-reports/measure15_fieldcount.py (R sed-ed to the worktree src; IOPOS was not changed, 5 fields),
   forward-type-reference and one-line-`where` scans over src/os/pl-file.jl.

Findings (oracle, swipl 10.1.20):
- open(F, read, S, [buffer(false)]) then fill_buffer(S) SUCCEEDS; permission_error(fill_buffer, stream) only after set_stream(S, buffer(false)) (row t32).
- read_pending_codes/3 without a prior fill_buffer/1 answers C = T = [] (t4); a failed unification puts the stream back (t29).
- buffer_size(25): 100 'a' read in chunks 25,25,25,25 (t14); 20 x U+20AC in utf8 as 8,8,4 bytes-aligned chunks (t15); utf16le 12,8 (t16).
- Left out and named in code: ENC_ANSI on the read side (NotPortedError, as Sgetcode); unifyDiffList builds the list cell by cell.
- Unverified: no Julia was run. Risks to check at the gate: PL_unify_list(l, h, l) with the same reference twice (unifyDiffList),
  `Sseek64` after the stream was read past 4096 bytes, library(pure_input) loading in the unit-test harness (the lazy program is a
  separate program for that reason), test_pio_swipl.jl's structural checks (32 rows and 10 rows).
- Predicted upstream file to move (a prediction): tests/library/test_pio.pl (23 tests), if library(pure_input) loads and
  stream_property position/set_stream_position behave in the lazy list's lazy_list_location.
- Daemon: none used by this step.

## PORT-H1b (edit-only, nothing run; tip after this commit is in the report)
State: the three commits on 1adf1eca are 133a8e66 (code), 96e997d9 (test files), 9cd52027 (tools/mutants/PIO1.py, 43 mutants).
- TARGETS: a per-directory grep of test/*/ for `fill_buffer|read_pending_|peek_string|stream_to_lazy|phrase_from_file|pure_input`
  finds test/files/test_pio_swipl.jl alone (plus its two programs). PIO1.py's TARGETS is that file. Every `old` occurs once
  (python3 -I count script); `python3 -I tools/test_mutate_ci.py` passes (25 tests).
- The lazy program is wired: `_PIO_SETS` in test_pio_swipl.jl lists both programs with their row counts (32 and 10) and the
  loop checks each .out structurally; no second harness file is needed.
- Scans: `git diff --check` clean; pubscan 1adf1eca..HEAD 0/0/0; field counts (gd 87/87, ld 179/179; IOPOS untouched);
  no one-line `)::T where {...} =` method in src/os/pl-file.jl; every type in the new signatures (IOSTREAM pl-stream.jl,
  PL_chars_t pl-text.jl, PL_local_data pl-global.jl, control_t, foreign_t) is defined before include line 79 of
  src/LogicKernel.jl. Helper functions in bodies (IS_UTF16_LEAD, utf16_decode of pl-string.jl, PL_STRING of SWI-Prolog.jl) are
  looked up at the call, as pl-stream.jl's own `get_ucs2` already does for the first two.
- The risk named above, `PL_unify_list(l, h, l)` with one reference twice (unifyDiffList), read in src/pl-fli.jl:190 against
  pl-fli.c's PL_unify_list (same setHandle(h), setHandle(t), bindConst(p, c) order): SAFE by reading. `l` is
  `PL_copy_term_ref(head)`, which links to the cell, and a slot never holds an unbound word (pl-fli.jl:127-128), so the
  location `q` that `_deref_loc` returns before the two slot writes is a global cell, never slot `l`; after the first
  iteration slot `l` holds a reference to the new tail cell. The `isList` branch reads the arguments through the list word
  `w` (taken before the writes). A failure half way leaves bindings the caller's failure undoes (t29's restore is the stream's).
- Rows no mutant covers (add rows with swipl's answers before the battery if a survivor appears; PIO1.py's header lists them):
  skip_cr DETECT/DOS (a row with `newline(dos)`), illegal UTF-8 / UTF-16 sequences, ENC_WCHAR negative values,
  peek_string on ASCII/wchar streams, the SIO_FEOF clearing at the end of peek_string, fill_buffer's end-of-stream test.
- Left for the Julia gate: fmt (the one-line `where` / long-form rules hold by reading), `warm.sh check`, test_pio_swipl.jl on all
  three term types, test_type_discipline.jl, `warm.sh inventory` regeneration, the Pkg.test-way run of test_pio_swipl.jl, push
  mutants/PIO1 and gate/<step> at one SHA. If library(pure_input) fails to load, the lazy rows' `.out` lines are the swipl
  answers and the kernel's first line would be `exc ...`: that is the fix target, not the .out.
