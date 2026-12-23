# S13O handoff: the normalisation hook is a field of GD, installed by the first nfc request (audit D-1592 item 2)

Branch wip/s13o (from 6fadc8bc5). Edit-only: nothing was run (no daemon, no warm.sh, no run_tests.sh).

## The C (pin 18168e629eab)
- Declared: `GD->atoms.normalize_hook` (`PL_atom_normalize_t`, NULL = none) and `GD->atoms.normalize_hook_load_attempted`, src/pl-global.h:248-249.
- Set: `PL_atom_normalize_hook(new)`, src/pl-atom.c:1550-1558 (stores the field, sets the flag `atom_normalize_hook` to `new != NULL`, clears
  the attempt flag when `new` is NULL). Its caller is library(unicode)'s foreign code, reached by `$install_unicode_normalize_hook/0`.
- INSTALL POINT: `ensure_unicode_normalize_hook(mandatory)`, src/os/pl-prologflag.c:862-889: hook set -> true; attempt flag set -> `hook_missing_error`
  (existence_error(hook, unicode_normalize), pl-prologflag.c:822) or false; else set the attempt flag and call `system:'$install_unicode_normalize_hook'/0`
  (`use_module(library(unicode), [])`). Callers: `atom_to_unicode_atoms_ex(a, &m, true)` when the mode is nfc (pl-prologflag.c:809, 860-ish), read_term
  (pl-read.c:6925) and read_clause (pl-read.c:7086) when the stream's mode is nfc.
- Readers: `atom_text_not_in_nfc` (pl-read.c:947, 964-968) and get_token's nfc case (pl-read.c:3812). No other reader.
- The pin without library(unicode): an nfc request raises existence_error(source_sink, library(unicode)) and installs nothing (swipl 10.1.20 probed:
  `read_term(S, T, [unicode_atoms(nfc)])` raises it; flag atom_normalize_hook is false). So swipl has NO state "after a successful nfc request".

## What was done (2 code/test commits + this docs commit)
- 77a4b2014 MODIFIED: src/pl-atom.jl (`atoms_t` fields `normalize_hook`, `normalize_hook_load_attempted`; `_normalize_hook` moved here from pl-read.jl,
  `NormalizeHook = typeof(_normalize_hook)` so the field type is concrete and the call through it is no runtime dispatch); src/os/pl-prologflag.jl
  (`PL_atom_normalize_hook`, `hook_missing_error`, `ensure_unicode_normalize_hook` now installs the hook on the first request); src/pl-read.jl
  (`atom_text_not_in_nfc(gd, b, s, len)` tests the field; get_token's nfc case normalises only with a hook; stale "always true" comments);
  test/static_analysis_manifest.jl rows (atom_text_not_in_nfc with GD, PL_atom_normalize_hook x2, hook_missing_error).
  DIVERGES (named in the code): the kernel installs its own normaliser where the C loads library(unicode), so the request cannot raise the load's
  existence_error; the hook takes and returns a String, so the C's `!= 0` branch and the OOM branch have no code.
- bab6f0637 TEST: test/core_lang/test_lane_d_swipl.jl: d387 case and pinned line restored (raised count 129 -> 130); n12 stays as a kernel-only row run
  after n01 (one database, rows in order) with a comment that swipl 10.1.20 cannot reach that state, the expectation being the C's exact test;
  n00 (flag false before any request; swipl answers false) and n13 (flag true after) added. tools/mutants/READOPTS.py (H1-H9, TARGETS gets
  test_lane_d_swipl.jl) and LANED9.py (LD9-1, 2, 12 follow the moved text) updated; every `old` counted once with a python3 -I checker.
- docs commit: docs/architecture.md READ-OPTIONS paragraph (it still said NotPortedError).

## Other readers of the old always-installed hook (item 5)
`_normalize_hook` was called only in src/pl-read.jl (atom_text_not_in_nfc, get_token's nfc case); both now go through the field. `ensure_unicode_normalize_hook`
callers: atom_to_unicode_atoms_ex (pl-prologflag.jl), read_term_from_stream (pl-read.jl ~4949), read_clause (pl-read.jl ~5227): they now need
`_query_gd(ld)` (ld.GD set: true inside a query; a bare ld outside a query would raise the "runs outside a query" error). pl-file.jl uses the mode only through
atom_to_unicode_atoms_ex. test_prolog_flag_swipl.pl lists the flag `atom_normalize_hook` (type/access compared, value false at start: the same).

## Files for the dispatcher to run (all three term types)
- test/core_lang/test_lane_d_swipl.jl (d387, n00-n13), test/core_text/test_read_stream_swipl.jl (rt304, rt324-rt338), test/core_text/test_read_positions_swipl.jl
  (nfc in read_clause), test/core_text/test_canonical_readatom_swipl.jl, test/files/test_open_close_swipl.jl, test/core_lang/test_s2a_swipl.jl,
  test/core_lang/test_set_flag_swipl.jl, test/core_lang/test_prolog_flag_swipl.jl, test/core_text/test_read_comments_swipl.jl, test/core_text/test_ctype1_swipl.jl,
  test/test_type_discipline.jl, test_static_analysis (the manifest), and test/core_lang/test_atom_table.jl, test_functor_table.jl and
  test_atom_api_swipl.jl, also test_zip2_ioapi.jl (they build `atoms_t()`, the struct got two fields). The struct edit restarts the warm daemon by itself. Then fmt and check.
- The mutant `old` strings are in the unformatted style: re-fit any that fmt rewraps (PL_atom_normalize_hook's signature is the likely one).

## Open points
- `hook_missing_error` and the attempt-flag branch are reachable only after `PL_atom_normalize_hook(…, nothing)`, which no code calls: RDOPT-H1 declares it equivalent.
- The `atom_normalize_hook` flag is set through `PL_set_prolog_flag` (set_prolog_flag_ptr) at the install; if that path trips on this flag (e.g. a flag-lock or
  access check), n13 or every nfc row fails first: read that failure before suspecting the hook.
