# CLAB2 state (lane claB2, branch wip/lane-claB2, edit-only; nothing compiled, nothing run)
2026-12-08 (second agent):
- tools/mutants/CLAB2.py: 59 mutants, checked by a text script (each `old` exactly once, `old != new`, ids unique, every TARGETS path exists).
  41 for pl-init.c (opt_append, cleanupOptListP, their callers, version, arch, PLARCH) and pl-atom.c (sub_size, del_type_units,
  PL_blob_gc_released, considerAGCType); 18 for pl-fli.c (cons_functorv CB2-F1..F10, PL_get_string CB2-G1..G8; commit b11b2cdc4).
- Verdicts (read off the rows, NOT RUN): EQUIVALENT with code reason: CB2-O3 (Vector{String} push converts), CB2-B5 (cnt == units gives 0 on both arms).
  Depend on the helper edit of test_lb7_swipl.jl (the helper no longer flushes): CB2-V8, CB2-A3 (Sopenmem's stream is SIO_FBUF, Sputc flushes only
  for SIO_LBUF, so the unflushed write stays in the stream buffer: should kill; the gate run shows it, else EQUIVALENT).
  Undecided by reading: CB2-G7 (the `!isTaggedIntW(w)` guard: killed by the integer row only where `_cf_int` yields a tagged integer on the term type;
  PL_is_string has the same guard and no mutant). All others killed by a named row (id text names it).
- Test GAPS closed with this list (rows written from pl-fli.c only): test_fli_cla_wb.jl cons_functorv arity-0 row (`setHandle(h, nameFunctor(fd))`,
  kills CB2-F2, F3) and PL_get_string rows "aÿ" -> [0x61, 0xFF] and "aĀ" -> nothing (kill CB2-G3, G4). Neither is run.
- LandA2.py LA4's `old` was stale since b11b2cdc4 (`a[i]` is now `args[i]`): fixed, counted once.
- The ruling stands: the `pl_on_signal4_va` `m === nothing` guard in lane leftrows4 is a recorded gap until the gate step has swipl output.
- NEXT: the gate step runs the CLAB2 battery (CI mutation.yml), then decides CB2-V8/A3/G7.
