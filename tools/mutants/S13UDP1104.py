# ORIGINAL: S13UDP1104's mutant list — no swipl-devel counterpart.
# tools/mutants/S13UDP1104.py — the `system_thread_id` a Prolog thread reports (src/pl-thread.jl, `_distinct_os_id!`,
# `thread_tid_property`). Format: tools/mutate_drive.py's (`id`, `file`, `old` exactly once, `new`, `targets`).
# TARGETS (D-0238): the step's test; packages/clib/test_udp_sockets.pl runs under it only through test_s13plt_clib.jl's runner and
# shows the fault only when the scheduler puts the new proxy on the old one's OS thread.
T = ["test/core_lang/test_s13udp1104_swipl.jl"]
TARGETS = T
F = "src/pl-thread.jl"

MUTANTS = [
    dict(id="S13UDP1104-1 a shared OS id is reported as it is", file=F, targets=T,
         old='info.made_tid = SHARED_OS_ID_BASE + info.pl_tid',
         new='info.made_tid = 0'),
    dict(id="S13UDP1104-2 a new thread's id is not compared", file=F, targets=T,
         old='    _keep_cputime_base!(gd, info)\n    _distinct_os_id!(gd, info)\n    initialise_thread',
         new='    _keep_cputime_base!(gd, info)\n    initialise_thread'),
    dict(id="S13UDP1104-3 thread_property reports the OS thread's id", file=F, targets=T,
         old='        info.made_tid == 0 || (tid = info.made_tid) # see `_distinct_os_id!`\n',
         new=''),
    dict(id="S13UDP1104-4 every id is a made one", file=F, targets=T,
         old='info.made_tid == 0 ? info.tid : info.made_tid',
         new='info.made_tid == 0 ? SHARED_OS_ID_BASE + info.pl_tid : info.made_tid'),
    dict(id="S13UDP1104-5 unalias_self: another thread's alias goes too", file=F, targets=T,
         old='    if info !== ld.thread_info || info.pl_tid == 1      # not `main`\n',
         new='    if info.pl_tid == 1                                 # not `main`\n'),
    dict(id="S13UDP1104-6 unalias_self: main gives up its alias", file=F, targets=T,
         old='    if info !== ld.thread_info || info.pl_tid == 1      # not `main`\n',
         new='    if info !== ld.thread_info                          # not `main`\n'),
    dict(id="S13UDP1104-7 unalias_self: the alias stays", file=F, targets=T,
         old='                th === nothing || unalias_thread!(gd, th)\n',
         new='                nothing\n'),
]
