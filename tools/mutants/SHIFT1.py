# ORIGINAL: SHIFT1's mutant list; the code is a port of pl-gc.c grow_stacks' shift counters (:5419-5421, :5472, :5496-5499 at 18168e62) plus the kernel's
# modelled trail size (no swipl-devel counterpart: the trail is a Julia vector).
# tools/mutants/SHIFT1.py -- the mutation battery of G1 E2 (audit D-0966 (2), option (b)): `_shift_stacks!` (src/pl-gc.jl) ticks
# local_shifts and global_shifts when the size of that stack changes, `_trail_push!` / `_growTrail!` (src/pl-inline.jl) tick
# trail_shifts past the modelled trail size. NOTHING was run when this list was drafted: the kills below are read off the rows, the CI battery is the verdict.
# Run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once), `new`, `targets`, optional `equivalent`.
# Each id names its KILL: SC = test/core_lang/test_shift_counters_swipl.jl (sc1 fresh [0,0,0]; sc2 local; sc3 global; sc4 trail; sc5 trim), GS =
# test/core_lang/test_gc_stats_swipl.jl (`_GS_KERNEL_ZERO`: gs2/gs5 on a fresh engine read 0).
# TARGETS (audit D-0238): every test file that exercises the mutated code: the stacks grow in test_gc_frames.jl (the lshift/gshift/tshift rows wait for the
# counters), test_gc_leak_reset_upstream_swipl.jl (its stack_shifts row), test_stack_limit.jl, test_stack_overflow_swipl.jl and test_local_stack.jl
# (growStacks), as the E2 design listed them; test_s13divgc_wb.jl asks for one stack at a time.
# Every `old` was counted EXACTLY once in its file (python3 -I, src.count(old) == 1) at the tip of wip/g1fix-e2 when this file was written (no Julia ran);
# `new` != `old`; no duplicate id. RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
SC = "test/core_lang/test_shift_counters_swipl.jl"
GS = "test/core_lang/test_gc_stats_swipl.jl"
GF = "test/core_lang/test_gc_frames.jl"
LR = "test/core_lang/test_gc_leak_reset_upstream_swipl.jl"
SL = "test/core_lang/test_stack_limit.jl"
SO = "test/core_lang/test_stack_overflow_swipl.jl"
LS = "test/core_lang/test_local_stack.jl"
WB = "test/core_lang/test_s13divgc_wb.jl"
TARGETS = [SC, GS, GF, LR, SL, SO, LS, WB]       # the union of every mutant's targets (mutate_ci.py plan reads TARGETS)
F = "src/pl-gc.jl"
I = "src/pl-inline.jl"


def m(id, old, new, targets, file=F, eq=None):
    d = dict(id=id, file=file, old=old, new=new, targets=targets)
    if eq:
        d["equivalent"] = eq
    return d


MUTANTS = [
    # _shift_stacks!: no local_shifts tick when the local size updates (growth and trim both go through it; kill: SC sc2 and sc5 read `same`).
    m("SHIFT1-L1", "            l && (ld.shift_status.local_shifts += 1)\n",
      "            nothing\n", TARGETS),
    # _shift_stacks!: no global_shifts tick (kill: SC sc3 reads `same(20000)`)
    m("SHIFT1-G1", "            g && (ld.shift_status.global_shifts += 1)\n",
      "            nothing\n", TARGETS),
    # _shift_stacks!: a shift of the local stack alone counted as one of the global stack too (kill: WB, one tick for the stack that grew)
    m("SHIFT1-G2", "            g && (ld.shift_status.global_shifts += 1)\n",
      "            ld.shift_status.global_shifts += 1\n", TARGETS),
    # _growTrail!: the modelled size grows, the shift is not counted (kill: SC sc4 reads `same`)
    m("SHIFT1-T1", "    ld.shift_status.trail_shifts += 1",
      "    nothing", TARGETS, file=I),
    # _trail_push!: the size is never checked, the trail never shifts (kill: SC sc4 reads `same`)
    m("SHIFT1-T2", "    length(ld.trail) > ld.trail_size && _growTrail!(ld)",
      "    false && _growTrail!(ld)", TARGETS, file=I),
]
