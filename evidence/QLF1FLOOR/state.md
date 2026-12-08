# QLF-1 floor fix (D-1304 (2)a), branch gate/wip-qlf1b

Done: both floors in test/test_r2_status.jl set to the measured counts, derivation in the comments.
- :324 pl-qlf.jl refusal rows >= 14 -> >= 9. Measured by a python3 -I extractor (r2_refusal_rows' logic: comments stripped, NotPortedError{..}( sites minus the helper
  functions, plus `_qlf_refused(T, "name", N)` calls) at 87dc3618a (parent of QLF-1): 83 rows total, 14 in pl-qlf.jl; at tip 202ff6150: 78 rows, 9 in pl-qlf.jl.
  The 83 and 78 equal the generated R2 table (docs/port_inventory.md) before/after, so the script reproduces the generator.
  Removed: six `_qlf_refused` lines (old pl-qlf.jl:616,624,640,656,664,672); added: the throw site pl-qlf.jl:534 (loadWicFromStream).
- :579 owned rows >= 144 -> >= 139. Owned = (refused + missing) - NO OWNER = 96+87-39 = 144 before, 91+87-39 = 139 after (generated table);
  every pl-qlf.jl refusal row is owned by `kfile:pl-qlf.jl` (docs/r2_owners.tsv:75), so -6 +1 = -5.
Floors can still fail: delete the loadWicFromStream throw site (or one more QLF name) -> pl-qlf.jl rows 8 < 9 and owned 138 < 139.
NOT RUN: test/test_r2_status.jl itself (needs the warm slot; per-file on three term types, plus the Pkg.test-way run by the gate). The Julia expression that
settles it if wanted: `r2_collect(root, r2_upstream(root))` from tools/r2_status.jl, then the two counts of the test lines.

## QLF-1-RUN (2026-12-08), progress
- No other julia process at start (pgrep: only earlyoom); warm lane "not running"; 21 GB available.
- (1) `tools/warm.sh fmt`: exit 0, 25 s, "0 file(s) rewritten; every changed file is Blue-clean".
- (2) `tools/warm.sh check`: exit 0, 661 s, PASS (format, port_check, manifest, term scopes, meta files, inert guard, source greps).
  Warnings in the log: only JuliaFormatter "Failed to format file" for evidence/F1B/sf_template.jl and evidence/F2/push_template.jl (templates, not changed here).
- (3) `tools/warm.sh file test/test_r2_status.jl`: exit 0, 20 s wall, "128 128 18.9s" (both floors held, no failure, no floor change needed). Log has 3 lines, no SKIP/Warning.
  The file is NOT term-generic (no ../term_under_test.jl include; warm.sh l.629-636 runs a non-generic file once, on the reference type), so "all three term types" does not apply to it; test_type_discipline.jl is run by lk_gate_evidence.sh step 2 (not by `warm.sh file`).
- (4) `systemd-run --user --scope -p MemoryMax=6G -p MemorySwapMax=0 -p TasksMax=512 tools/pkgtest_way.sh test/test_r2_status.jl`: exit 0, 25 s, peak 345 MiB (cap 3G, oom_kill 0),
  "passed the way Pkg.test runs it". No stale-cache error, no SKIP/Warning in .warm/pkgtest_way/ output; LOGICKERNEL_PKGTEST_WAY_NO_STALE was not needed.
- (5) next: `bash workflows/lk_gate_evidence.sh ~/code/lk-qlf1` (its steps: warm.sh check again, per-file runs of every test file differing from origin/main = test_qlf_swipl.jl (3 term types), test_r2_status.jl, static_analysis_manifest.jl is not a test_ file, plus test_type_discipline.jl; then the scans).
