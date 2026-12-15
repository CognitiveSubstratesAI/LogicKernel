# S13-CHECK handoff (second agent; stopped at the context limit, stage 2 per-file runs in progress)

Branch wip/s13-zip-on-s05. Daemon: s13's own (started plain, `tools/warm.sh start`, lane freed by the dispatcher), idle exit 3600 s.
Manifest.toml was missing and no sibling had a byte-identical Project.toml (S13 adds Zlib_jll): copied dterm3's Manifest.toml (gitignored) and
added by hand `[[deps.Libdl]]` and `[[deps.Zlib_jll]]` (1.3.2+0, as lk-int2's). Home tree built via warm.sh send of tools/build_home.jl's build_home (home/ is gitignored).

## Stages
1. fmt: `warm.sh fmt` only formats files differing from HEAD. check (log ~/backups/lk-reports/s13check_check2.log) named 6 S13 files unformatted: formatted and
   committed 093c47328. check STILL FAILS for S05-OWNED reasons (see below). Not rerun after the fixes.
2. Per-file (logs ~/backups/lk-reports/s13check_file_<name>.log, summary s13check_files.txt), all three term types, no SKIP/Warning lines:
   - test_zip1.jl GREEN (149 per type) after three fixes below.
   - test_zip1_swipl.jl GREEN (131 per type; needs the home tree).
   - test_zip2_ioapi.jl GREEN (144 per type).
   - test_zipb_blob.jl GREEN (54 per type) after fix 5326bc0f4.
   - test_minizip.jl: 949 passed, 4 failed (reference type) before bc8f350d6; ONE fixed (bc8f350d6), THREE OPEN, all S13-owned (the whole minizip tree is S13's, commits 8c322f625..fbbef7836):
       a. test_minizip.jl:417 `_open(UInt8[0x50,0x4b,0x05,0x06,0x00]) === nothing` and :418 `_open(plain[1:end-3]) === nothing`: unzOpen2_64 returns an archive. By C
          (unz64local_SearchCentralDir finds the signature at 0; the end record read hits EOF, getShort != UNZ_OK -> err = UNZ_ERRNO -> NULL) the answer is nothing.
          Read src/minizip/unzip.jl unzOpen2_64 (the part after SearchCentralDir) against unzip.c 526-703: probably a read error of the end-record fields is not turned into err.
       b. test_minizip.jl:1602 `unzSetOffset64(s, 100000) == UNZ_ERRNO`: the port answers -103 (BADZIPFILE). zio_seek clamps to stop (pl-zip.c:397), so by C the read at EOF
          fails and the answer is UNZ_ERRNO (unz64local_getLong != OK -> ERRNO); the port at unzip.jl:523 does that. Probe with a println of ZTELL64 after the seek and the bytes
          read to see why e == UNZ_OK there (is the archive's own length > 100000+byte_before? no: look at `s.byte_before_the_zipfile`, and the test's comment "the seek fails" is wrong: the seek clamps).
   - test_minizip_zip.jl: NOT RUN (chain stopped at test_minizip).
3. test_type_discipline.jl: not run. 4. tools/pkgtest_way.sh: not run. check's own list of changed tests left to "branch-gate" by budget, to run one at a time with
   pkgtest_way: test_minizip, test_minizip_zip, test_zip1, test_zip2_ioapi, test_zipb_blob, test_zlib_ccall, test_clause_ref_swipl, test_package (the S13-changed ones).
5. JET dispatch rows (static_analysis_manifest.jl:7750-7810, Sfilter_*): not measured (static analysis not run).

## Fixes on this branch (commit sha: what)
- cee1bfc6e src/pl-zip.jl unify_zipper 3-arg: short form `...::Bool where {T} =` did not parse as a method (T undefined, package did not precompile). Long form.
- 093c47328 Blue-format of pl-zip.jl, pl-zlib.jl, test_zip1.jl, test_zip2_ioapi.jl, test_zlib_ccall.jl, static_analysis_manifest.jl.
- 2b691ff49 test_zip1.jl: Sys.pagesize() does not exist, Sys.PAGESIZE.
- 2b11af776 src/pl-zip.jl unmap_file: `Int(mf.stop - mf.start)` (Ptr - Ptr is UInt64 here; munmap takes Int): real unmap raised MethodError.
- 29303908a test_zip1.jl _mapped helper leaked a descriptor (early return out of eachline): readlines.
- 5326bc0f4 test_zipb_blob.jl: `==` on alt terms refused: compareStandard(a, b, true) == 0.
- bc8f350d6 test_minizip.jl:617 date 0x0021 gives tm_mon 0.

## S05-OWNED failures of `check` (not fixed; introduced at or before 88f141a8c)
- 22 files Blue-unformatted: src/os/pl-ctype-pred.jl, pl-file.jl, pl-files.jl, pl-stream.jl, src/pl-read.jl, pl-trie.jl, pl-write.jl, test/static_analysis_body.jl, test/test_r2_status.jl,
  test/core_lang/test_file4_swipl.jl, test_file6_swipl.jl, test_firstboot_swipl.jl, test_lane_d_swipl.jl, test_remgap2.jl, test_trie_leftrows14c.jl, test/core_text/test_ctype1_swipl.jl,
  test/files/test_file1_rest.jl, test_file2_class_a.jl, test_iri_hook_swipl.jl, test_stream2c/2d/2f_functions.jl, test_stream_filter_swipl.jl, test_stream_pending_swipl.jl, test_stream_wchar_swipl.jl.
- term scopes: test/files/test_stream_class_a_swipl.jl "an ALL declaration names the source files behind it" (file from 0f8784b8b/bb9c3215b/5e3b79c55, all S05 base).
- the Julia pin WARN: CI resolves '1.13' to 1.13.5, local pin 1.13.4 (dispatcher).

## Next agent
1. Fix the three open test_minizip.jl failures (a, b above; src/minizip/unzip.jl or the tests), rerun `tools/warm.sh file test/core_lang/test_minizip.jl`, then test_minizip_zip.jl (edit
   /tmp/claude-1000/s/999818198650/scratchpad/s13-check/files.sh's list; run it with `systemd-run --user --scope -p MemoryMax=6G -p MemorySwapMax=0 -p TasksMax=512 <script>` in the background).
2. test_zlib_ccall.jl (S13-changed, formatted) and test_clause_ref_swipl.jl per-file, test_package.jl if it is a file run; test_type_discipline.jl; `warm.sh static` for the JET rows (old counts unknown: read the run);
   pkgtest_way one file at a time; check again (S05 failures stay).
