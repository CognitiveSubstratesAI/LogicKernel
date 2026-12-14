# PICK-S05 handoff (edit-only, nothing run, nothing pushed)

Worktree ~/code/lk-lane-s05, branch wip/s05-stream-file.

## Done
- 022093f38 ADDED pl-stream.c Sdprintf_ex (src/os/pl-stream.jl after SdprintfX). NOT a plain pick: the carriers
  (a31e80c05 on wip/lane-leftrows14, ec7b60170 on wip/stack-lanes2, 4e66a7f8d on wip/stack-lanes2r) define it in src/os/pl-file.jl
  over `Sdprintf(ld, ...)` with the engine; this stack's Sdprintf/Svdprintf take the IOSTREAM `serror`, so the body is refitted
  to `Sdprintf_ex(serror::IOSTREAM, channel, file, line, fm, args::SvaArg...)` (text of the body as is). The stale "No code yet:
  Sdprintf_ex" remark in the DIVERGES block of the section header is trimmed.
  Test: testset "Sdprintf_ex (pl-stream.c:2982)" at the end of test/files/test_stream2f_functions.jl (carrier rows refitted + the
  `x/../y.c` and position-nothing rows). Manifest: two rows (channel Nothing / String). Mutants: STR2F-131..137 in tools/mutants/STREAM2.py
  (TARGETS_F; plan exit 0, each old once, ids unique).

## Doubtful
- `_s2f_io` streams carry `SIO_RECORDPOS`, so `position.linepos == 0` on a fresh stream is assumed, never run: if the first row fails
  on a prefix missing, look at S__fupdatefilepos / posbuf init.
- Returns count: the result of Sdprintf_ex is the Svdprintf count of the format only (as upstream).

## Gate owes
fmt; check (Pkg.test-way); test_stream2f_functions.jl on all three term types; test_type_discipline; `tools/pkgtest_way.sh
test/files/test_stream2f_functions.jl`; regenerate port_inventory / architecture; duplicate `# PORT:` scan; mutants/ battery for STREAM2.
