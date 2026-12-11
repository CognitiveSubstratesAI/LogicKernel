# FILE5 hand-off (2026-12-11, edit-only, nothing run, nothing pushed; context cap hit at ~150k)

Lane ~/code/lk-lane-file1, branch wip/file1. On top of f293621ef (FILE4 DOC):
- c2509dbf7 TEST: test/core_lang/test_file4_swipl.jl + .pl + .out (72 rows; the .out is swipl 10.1.20's own, two byte-identical runs
  from fresh dirs with the test_seek_swipl driver; 7 white-box testsets: null functions, Snullfunctions dispatch, Sputcode on a null
  stream, input null stream, re_buffer x3, skip_cr, get_ucs2). Expected values: swipl where queryable (all .pl rows), the C of
  pl-file.c 18168e62 for the white-box rows (null stream 4646-4713, re_buffer 2991-3005, skip_cr 3046-3057, get_ucs2 3060-3065).
- tools/mutants/FILE4.py (53 mutants FL1-FL53, every `old` counted exactly once by a python3 -I script, TARGETS = test_file4_swipl +
  q10, write_cells, blob, tbl_sdg, write_family, canonical_readatom, roundtrip, qlf, stream, seek, boot_image) is committed with this
  hand-off (DOC/ADDED commit right after this file).

## Left (next piece, new agent)
1. pkgtest_costs row (blocked by the cap): insert `core_lang/test_file4_swipl.jl<TAB>7.9` between the lines of
   core_lang/test_fastrecord_swipl.jl and core_lang/test_findall_swipl.jl in test/pkgtest_costs.tsv (7.9 = test_seek_swipl's cost, an estimate). Use the Edit tool.
2. Step (4), the static re-read of the FILE4 code, was done in part: checked OK = term_t is Int so `get_nonblank(ld, 0, t)` and the manifest
   tuple Tuple{LD,Int,Int} agree; re_buffer indices are 1-based mem indices (Snpgetc reads s.mem[s.bufp]), copyto!(dest, doffs, src, soffs, n)
   arities right; S_seek64/S_read_wrapped/S_write/S_close_wrapped/S_has_seek enum dispatch right (Snew accepts Nothing handle);
   getInputStream/getOutputStream(ld, t, S_DONTCARE) signatures right. NOT yet done: the where-binding scan (`f(...)::R where {T} = ...`
   one-liners: the FILE4 one-liners Swrite_null/Sread_null/Sclose_null have no where clause: fine) and the over-92-column wrap scan of the
   FILE4 src lines (the `# DIVERGES` comment lines and the long docstring lines of get_nonblank, skip_cr are over 92: fmt does not wrap comments
   or strings; check with `awk 'length>92'` on the diff's added src lines).
3. Step (5): the D-0164 term grep over `git diff ecd07d491..HEAD`, and for 'not ported|absent|no counterpart'; then
   `bash ~/backups/lk-tools/pubscan.sh ecd07d491..HEAD file4`. NOT run (the cap). The .jl/.pl/.out and FILE4.py were written without
   those words except: FILE4.py/test header text says "NOT RUN LIVE" (log text only) — grep decides.
4. Gates (gate lane, as in FILE4's hand-off item 3). Things the first Julia run may show (kernel-vs-swipl, a finding not a test fix):
   rows t3 (`'$stream_property'` buffer(none)/type(text)), t16 (seek eof on a null stream: swipl domain_error(position,0), kernel gives
   EINVAL from S_seek64: should match), t60 (get on a binary stream: swipl ok), t66 (U+2003, U+00A0, U+3000 are layout for get/2 in swipl;
   the kernel uses PL_ctype_flags SPACE), t51/t52 (set_stream record_position(false)). The `.jl` lines over 120 columns are strings/comments only;
   `warm.sh fmt` may re-wrap the file.

## Duplicate note (unchanged)
The same 14 names are also coded on wip/d387 (and get_nonblank on wip/lane-leftrows23, wip/stack-lanes2r): do not touch those refs;
landing both conflicts in pl-stream.jl (enum, dispatch) and pl-file.jl: take one.
