# CLAB2 state (lane claB2, branch wip/lane-claB2, edit-only; nothing compiled, nothing run)
2026-12-08 mutant-list piece (agent hit the 150k cap before it could check or commit):
- tools/mutants/CLAB2.py is WRITTEN in the working tree (UNCOMMITTED, UNCHECKED): 45 mutants for pl-init.c opt_append, cleanupOptListP (+ their callers in
  initDefaultOptions! and parseCommandLineOptions), version, arch, PLARCH, and pl-atom.c sub_size, del_type_units, PL_blob_gc_released, considerAGCType.
  Header carries the TARGETS reasoning (D-0238) and the OPEN note about the dropped Sflush (CB2-V8, CB2-A3).
- test/core_lang/test_lb7_swipl.jl (UNCOMMITTED): the helper `_lb7_user_output_of` no longer flushes the memory stream itself, so a `version`/`arch`
  that forgets Sflush shows as an empty read (kills CB2-V8/CB2-A3 if Sopenmem buffers; unverified).
- NEXT AGENT: (1) in ~/code/lk-lane-claB2 run the checker (the scratchpad chk.py now takes ONE argument, cwd = lane: `cd <lane> && python3 -I <chk.py> tools/mutants/CLAB2.py`;
  it counts each `old` once and `old != new` and ids unique; it does NOT check targets: also check every `targets` path exists); fix any `old` that is not
  exactly once (the likeliest: CB2-D4..D7 short `old` such as `opt_append(o.defines, def)`, CB2-V8's multi-line old, CB2-O1/O2/O3 shared old).
  (2) stage, then commit in a separate call (ADDED: CLAB2 mutant list ..., ends with the Co-Authored-By line). (3) the pl-fli.c rows of this lane
  (cons_functorv, PL_get_string; b11b2cdc4) have no mutants yet.
