# ORIGINAL: LB15's mutant list — no swipl-devel counterpart.
# tools/mutants/LB15.py — the mutation battery of LB15 (pl-alloc.c `alloc_lazy_zeroed`, `free_lazy_zeroed` and pl-atom.c `idleLocalSweep`
# at af9e2e7e, src/pl-alloc.jl; the two calls of `idleLocalSweep` in `pl_thread_idle2_va`), run ONCE, in CI (.github/workflows/mutation.yml;
# locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as AV9.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Killed by test/core_lang/test_lb15_alloc.jl (the rows named in each id's KILL) — thread_idle/2's own differential rows are in test_q10_swipl.jl.
# TARGETS (audit D-0238): every test file that runs the mutated code: the new file, and test_q10_swipl.jl (thread_idle/2 reaches
# `pl_thread_idle2_va` and `idleLocalSweep`); `alloc_lazy_zeroed` and `free_lazy_zeroed` have no other caller yet.
# EQUIVALENT (with the code reason):
#   * LB15-E1/E2: the two `idleLocalSweep(ld)` calls of `pl_thread_idle2_va`: the function is a no-op (src/pl-alloc.jl, `idleLocalSweep`:
#     the kernel keeps no local atoms, so upstream's `LD->atoms.local.created` test is always false); dropping a call cannot be told apart.
#   * LB15-E3: `sizehint!(mem, 0)` of `free_lazy_zeroed`: it drops the vector's spare capacity, which no Prolog-visible or Julia-visible
#     value of the vector shows (`length` and `isempty` are the same with and without it).
# Every `old` was counted EXACTLY once in src/pl-alloc.jl (python3 -I, src.count(old) == 1); `new` != `old`; no duplicate id.
T = ["test/core_lang/test_lb15_alloc.jl"]
Q = "test/core_lang/test_q10_swipl.jl"
TARGETS = T + [Q]
P = "src/pl-alloc.jl"
MUTANTS = [
    # ── alloc_lazy_zeroed ──
    dict(id="LB15-A1 alloc_lazy_zeroed fills with ones, not zeros (KILL: the zero fill rows, every size)", file=P, targets=T,
         old="    return zeros(UInt8, size)                           # memset(mem, 0, size)\n",
         new="    return ones(UInt8, size)                           # memset(mem, 0, size)\n"),
    dict(id="LB15-A2 alloc_lazy_zeroed is one byte too long (KILL: length rows, size 0 too)", file=P, targets=T,
         old="    return zeros(UInt8, size)                           # memset(mem, 0, size)\n",
         new="    return zeros(UInt8, size + 1)                           # memset(mem, 0, size)\n"),
    dict(id="LB15-A3 alloc_lazy_zeroed hands out one shared block (KILL: two blocks are two buffers)", file=P, targets=T,
         old="function alloc_lazy_zeroed(size::Int)::Vector{UInt8}\n    return zeros(UInt8, size)                           # memset(mem, 0, size)\n",
         new="const _LB15_SHARED = zeros(UInt8, 32768)\nfunction alloc_lazy_zeroed(size::Int)::Vector{UInt8}\n    size == 32768 && return _LB15_SHARED\n    return zeros(UInt8, size)                           # memset(mem, 0, size)\n"),
    # ── free_lazy_zeroed ──
    dict(id="LB15-F1 free_lazy_zeroed leaves the block as it was (KILL: isempty, the BoundsError row)", file=P, targets=T,
         old="    empty!(mem)                                         # munmap(mem, size) / PL_free(mem)\n",
         new=""),
    dict(id="LB15-F2 free_lazy_zeroed leaves one byte (KILL: isempty)", file=P, targets=T,
         old="    empty!(mem)                                         # munmap(mem, size) / PL_free(mem)\n",
         new="    resize!(mem, min(length(mem), 1))                                         # munmap(mem, size) / PL_free(mem)\n"),
    dict(id="LB15-E3 free_lazy_zeroed keeps the spare capacity (equivalent)", file=P, targets=T,
         old="    sizehint!(mem, 0)\n",
         new="",
         equivalent="src/pl-alloc.jl free_lazy_zeroed: the capacity left by empty! shows in no length, no element and no Prolog answer"),
    # ── idleLocalSweep ──
    dict(id="LB15-I1 idleLocalSweep moves the local stack's limit (KILL: the engine's (lTop, lMax, local_spare) is as before)", file=P, targets=T,
         old="function idleLocalSweep(ld::PL_local_data{T})::Nothing where {T}\n    if ld.atoms_local.created",
         new="function idleLocalSweep(ld::PL_local_data{T})::Nothing where {T}\n    ld.lMax -= 1\n    if ld.atoms_local.created"),
    dict(id="LB15-I2 idleLocalSweep drops the spare of the local stack (KILL: local_spare read before and after)", file=P, targets=T,
         old="function idleLocalSweep(ld::PL_local_data{T})::Nothing where {T}\n    if ld.atoms_local.created",
         new="function idleLocalSweep(ld::PL_local_data{T})::Nothing where {T}\n    ld.local_spare = ld.local_spare + 1\n    if ld.atoms_local.created"),
    # ── the two call sites in pl_thread_idle2_va ──
    dict(id="LB15-E1 thread_idle(_, short) does not call idleLocalSweep (equivalent)", file=P, targets=T + [Q],
         old="        idleLocalSweep(ld)                              # idleLocalSweep()  (af9e2e7e pl-alloc.c:1917)\n",
         new="",
         equivalent="src/pl-alloc.jl idleLocalSweep: a no-op (no local atoms in the kernel), so the call is not seen"),
    dict(id="LB15-E2 thread_idle(_, long) does not call idleLocalSweep (equivalent)", file=P, targets=T + [Q],
         old="        idleLocalSweep(ld)                              # idleLocalSweep()  (af9e2e7e pl-alloc.c:1923)\n",
         new="",
         equivalent="src/pl-alloc.jl idleLocalSweep: a no-op (no local atoms in the kernel), so the call is not seen"),
]
