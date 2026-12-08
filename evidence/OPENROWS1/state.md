# OPEN-ROWS-1 (audit D-1311 (3), (4)) — state, worktree ~/code/lk-open-rows-1, branch wip/open-rows-1 (base origin/main 6ef672048)

## Piece 1: put/1,2 (pl-file.c)
- Decision by LOGIC: put/1,2 are NOT on main. Upstream (pin 18168e62, src/os/pl-file.c:3505-3518, table lines 6401-6402):
  `PRED_IMPL("put", 2, put2, 0) { return put_code(A1, A2); }` and `PRED_IMPL("put", 1, put1, 0) { return put_code(0, A1); }`.
  Main has put_code/1,2 (src/os/pl-file.jl:2036-2065, `put_code`, `pl_put_code2_va`, `pl_put_code1_va`) and put_char/1,2 (alias,
  registered in PL_predicates_from_file) but NO "put" registration (git grep `"put"` / `PL_extension("put"` in src boot packages: zero;
  searched `put_char`, `put_code`, `put/1`, `put2`, `pl_put`: only put_code/put_char/put_byte exist).
- Coded: `pl_put2_va`, `pl_put1_va` (src/os/pl-file.jl after pl_put_code1_va), registered in PL_predicates_from_file
  (flags 0 | PL_FA_VARARGS, no PL_FA_ISO, as upstream), DIVERGES-header list in the table comment extended.
- Manifest rows: test/static_analysis_manifest.jl after pl_put_code1_va (flag false: they call put_code which touches streams).
- Test rows: test/core_lang/test_lb5_swipl.jl lb114-lb120 (7 rows) + pins; expected lines produced by swipl itself (LC_ALL=C.UTF-8,
  the file's own program + driver text, `swipl -q drv.pl`), all 7 pinned. UNRUN on the kernel.
- No type/thread/memory divergence (same body as put_code).
- Queued run: `tools/warm.sh file test/core_lang/test_lb5_swipl.jl` on all three term types; `tools/warm.sh check`; then
  `tools/pkgtest_way.sh test/core_lang/test_lb5_swipl.jl`.
