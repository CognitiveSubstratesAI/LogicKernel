# PORT-D2 handoff (worktree ~/code/lk-portd2, branch wip/port-d2, base 93982a65)

## Item 1: test_var_prefix — DONE (not run), commits 768c263d, 9e9d25be
- The baseline blocker (read_term's var_prefix refusal) is STALE at the base: the option, the flag side (setVarPrefix,
  module_t.var_prefix) and the reader (var_name_body, warn_singleton, atom_is_named_var) are already in src/pl-read.jl,
  src/os/pl-prologflag.jl. What was left was the WRITE side (out_var_prefix was 0): ported in src/pl-write.jl
  (PutVarPrefix new; PutVarName, needSpace, PutOpenToken/PutToken/PutTokenN optional last arg `prefix`, atomType 4th arg,
  writeNumberVar). Manifest rows added. Tests: test/core_text/test_var_prefix_swipl.{pl,out,jl} (34 rows, .out printed by
  swipl 10.1.20 through the harness DRIVER), tools/mutants/VARPFX.py (8 mutants, each `old` occurs once).
- Not verifiable by reading: the file's other rows lean on load_files(M:..., [stream(In)]) with thread_message_hook style
  warnings, portray_clause/3 with module(M), term_string/3 options. If the file still fails, the first blocker is there.

## Item 2: test_locale — DIAGNOSED, NOT CODED (21 failures = 3 causes)
Measured earlier (~/backups/lk-reports/bigint_measure/RESULT_locale.md, classify_locale.out; test ids are GLOBAL numbers over the
file's tests, group#11 = `~:d` of 1000):
1. 18x `locale:group` + 2x `locale:default_decimal_point` (#11, #13, #16, #17, #20, #21, #24, #26, #38, #40, #90-#99): `~:d` and `~:f`
   ignore the current locale. CAUSE (read): src/os/pl-fmt.jl:14-15, 614-615, 636 (D9): `l = prolog_locale` where pl-fmt.c:689-692,
   741-742 reads `fd->locale`; the kernel's IOSTREAM (src/os/pl-stream.jl:285) has no `locale` field. Upstream: a stream gets
   `LD->locale.current` at creation (pl-stream.c Snew -> initStreamLocale, pl-locale.c:967-982), initLocale sets the first two
   standard streams (pl-locale.c:927-940), set_locale/1 loops `Ssetlocale` over the 5 standard streams (pl-locale.c:884-899),
   Ssetlocale is pl-stream.c:1926. The ~D/~I/~e paths already pass (they build their own locale).
   PLAN (not started, no file edited):
   a. Move `struct PL_locale` (3 strings; src/os/pl-fmt.jl:59) to src/os/pl-stream.jl before IOSTREAM; add field
      `locale::Union{Nothing, PL_locale}` to IOSTREAM and `nothing` to its inner constructor `new(...)` (pl-stream.jl:285-310; the
      only constructor, called at pl-stream.jl:1218 (Snew) and :1867). No `Any` field is allowed (test_type_discipline), and
      PL_locale_rec{T} (src/pl-global.jl:167) is defined AFTER IOSTREAM and parametric, hence a snapshot view of 3 strings.
      DIVERGES to name: the stream holds a SNAPSHOT of the locale's strings, upstream shares the object, so `setlocale/3`'s
      update_locale of the default locale does not reach a stream made before it (path to close: PL_locale_rec made
      non-parametric and defined before IOSTREAM). Add a test row for it (a stream made before setlocale).
   b. src/os/pl-locale.jl: `initStreamLocale(gd, s)` (gd.locale.current -> `PL_locale(l.decimal_point, l.thousands_sep, l.grouping)`),
      `Ssetlocale(s, new)`; call initStreamLocale where a stream is made with an `ld` at hand: setupOutputRedirect
      (src/os/pl-file.jl:3749 Sopenmem, the format(atom(A)) / with_output_to path), tellString (:3877), open/4 (:1101 Sopen_file),
      pl-file.jl:164 and :1204 Snew sites; pl_set_locale1_va (pl-locale.jl:838) loops Suser_input/Suser_output/Suser_error/
      Scurin/Scurout (ld.IO_streams, src/os/pl-file.jl:119, 345) with Ssetlocale; initLocale! (pl-locale.jl:870, called from
      src/pl-setup.jl:718 AFTER initIO) sets the locale of the first two standard streams (needs ld; gd-only today: pass ld or do
      it in the setup.jl call site). Update the header DIVERGES of pl-locale.jl (lines 28-30) and pl-fmt.jl (14-15) and the manifest.
   c. src/os/pl-fmt.jl 614-615 and 636: `l = s.locale` (`nothing` = NULL: formatFloat accepts `Union{Nothing,PL_locale}`; formatInteger
      treats nothing as prolog_locale) for `~:f` (only c == 'f'/'F' with mod_colon, else prolog_locale, as pl-fmt.c:689-692) and `~:d`.
   d. Later, same field: stream_property(S, locale(L)) (pl-file.c:5071), open/4 and set_stream/2 `locale(L)` (still refusals in
      pl-file.jl; pl-file.c:2398, 4336).
   Rows to add: copy test/core_text/test_locale_swipl.{pl,out,jl} style; expectations from swipl (query `format(atom(A),'~2:f',[1000])`
   under locale_create(T, default, [alias(test),decimal_point(.),thousands_sep(','),grouping([repeat(3)])]), set_locale(T)).
   Mutants: tools/mutants/LOCALE.py has the format; TARGETS must include test_format_swipl.jl, test_setlocale_swipl.jl,
   test_locale_swipl.jl, the char_type tests (see its TS list).
2. 1x `collation_key:'WCSXFRM_BUFFER_OVERRUN'`: existence_error(procedure, collation_key/2): no predicate collation_key/2 in the kernel
   (upstream pl-text.c / os pl-ctype? not read: grep `collation_key` in the pin's src before coding; wcsxfrm).

## Final checks still to run when coding ends
`git diff --check`; `bash ~/backups/lk-tools/pubscan.sh 93982a65..HEAD` (0/0/0); `python3 -I tools/test_mutate_ci.py`. NOT RUN yet.
Nothing run, nothing pushed, no daemon used.

## PORT-D3 (continuation of item 2; commits abcdea52 note, be580fa3 code, 9bdd195d rows, then the mutants commit)
- Item 2 causes 1 (per-stream locale) CODED, never run: IOSTREAM.locale (`PL_locale` snapshot moved to src/os/pl-stream.jl), `Ssetlocale`
  (pl-stream.jl), `initStreamLocale`/`initDefaultsStreamsLocale`/`_locale_snapshot` (pl-locale.jl), set_locale/1 loops `ld.IO_streams[1:5]`,
  `initIO` gives user_input/user_output the default locale, creators call initStreamLocale: setupOutputRedirect (format(atom(_)),
  with_output_to), open/4, open_null_stream/1, tellString, set_standard_stream!. `~:d`/`~:f` read `fd.locale` (pl-fmt.jl). Manifest rows added.
- Rows: test/core_text/test_locale_stream_swipl.{pl,out,jl} (9 oracle rows, 2 white-box testsets + the snapshot divergence pinned);
  tools/mutants/LOCALE2.py (14 mutants, each `old` occurs once; the `locale` field of IOSTREAM means a changed struct: the warm daemon restarts itself).
- Cause 2 `collation_key/2`: NOT a gap at this base: pl_collation_key2_va is ported (3f103fee) and registered (1d1b3f02, 2026-12-02), after the
  2026-11-29 measure at 36f900e1; the existence_error there is stale. Re-measure test_locale to see if `collation_key:WCSXFRM_BUFFER_OVERRUN` passes.
- Left: (d) stream_property(S, locale(L)) (pl-file.c:5071), open/4 and set_stream/2 `locale(L)` (refusals in pl-file.jl; pl-file.c:2398, 4336);
  the default-locale update does not reach a stream made earlier (named DIVERGES). Still never run: first run = `warm.sh check`, then the new test file
  on all three term types, test_format_swipl.jl, test_locale_swipl.jl, test_setlocale_swipl.jl, test_var_prefix_swipl.jl, test/test_type_discipline.jl.
- Risk to read first if a run fails: (1) `IOSTREAM` positional constructor (only the zero-argument one exists; checked); (2) a test that reads `~:d` on
  a stream made WITHOUT an engine (Sopen_string, library helpers) gets the C locale, as before; (3) the new `PL_locale` home is before IOSTREAM.
