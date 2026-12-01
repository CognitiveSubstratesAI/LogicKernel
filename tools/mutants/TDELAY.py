# ORIGINAL: TDELAY's mutant list: a repository list of ours (upstream has no such file).
# tools/mutants/TDELAY.py - the mutation battery of FIX-REEVAL-1: `t_delay!` (src/pl-tabling.jl, the T_DELAY VMI's body) makes its
# term references inside a foreign frame it opens and closes (try/finally), so they never stretch the OUTER foreign frame over the live
# environment frames (a collection then counted environment slots as term references: `GC: sweep_stacks: local_marked`).
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as TB4.py): `id`, `file`,
# `old` (EXACTLY once in its file at the commit that adds this list, counted by a python3 -I script), `new`, optional `equivalent`, `targets`.
# KILL = test/core_lang/test_tabling_wfs_swipl.jl, the testset "T_DELAY confines its term references ... (wf46)": the answer line
# (`t_wf46 ... i1`), `after == before` (no foreign frame's size changed across the call) and `isempty(bad)` (no environment inside a
# foreign frame's references). TARGETS (D-0238): EVERY file that runs a compiled clause's T_DELAY: the WFS rows (TW), the TB4/TB5 row
# files (TR, TR2, TX, T5R), the answer predicates (TA), the upstream units that run undefined answers (the reeval, wfs, delay-after-simplify,
# simplify-completed and abolish-delay-deps files), TB4-S5's guard file.
# Verdicts: written by the battery, not yet run.
TW = "test/core_lang/test_tabling_wfs_swipl.jl"
TA = "test/core_lang/test_tabling_answers_swipl.jl"
TR = "test/core_lang/test_tabling_tb4rows_swipl.jl"
TR2 = "test/core_lang/test_tabling_tb4rows2_swipl.jl"
TX = "test/core_lang/test_tabling_tb4_tb5_swipl.jl"
T5R = "test/core_lang/test_tabling_tb5rows_swipl.jl"
S5G = "test/core_lang/test_tabling_s5_guard.jl"
UP = ["test/core_lang/test_tabling_%s_swipl.jl" % n for n in (
    "reeval_wfs_upstream", "reeval_upstream", "wfs_upstream", "delay_after_simplify_upstream",
    "simplify_completed_upstream", "abolish_delay_deps_upstream")]
TARGETS = [TW, S5G, TA, TR, TR2, TX, T5R] + UP
TAB = "src/pl-tabling.jl"
MUTANTS = [
    dict(id="TDELAY-1 t_delay! opens no foreign frame (KILL wf46 `after == before`: the refs stretch the outer foreign frame over the environments; under the harness of test_reeval_wfs the collection raises `local_marked`)",
         file=TAB, targets=TARGETS,
         old="    fid = PL_open_foreign_frame(ld)\n    try\n        tt = PL_new_term_ref(ld)\n",
         new="    fid = 0\n    try\n        tt = PL_new_term_ref(ld)\n"),
    dict(id="TDELAY-2 t_delay! never closes its foreign frame (KILL wf46: fli_context stays the inner frame, `after != before`; the frame chain grows with each delay)",
         file=TAB, targets=TARGETS,
         old="        fid != 0 && PL_close_foreign_frame(ld, fid)                     # 0: no room, nothing was opened\n",
         new="        nothing\n"),
    dict(id="TDELAY-3 t_delay! discards its foreign frame instead of closing it (KILL wf46 answer `i1`: the trailed assignment of the delay list is undone, the list stays empty, N = 0)",
         file=TAB, targets=TARGETS,
         old="        fid != 0 && PL_close_foreign_frame(ld, fid)                     # 0: no room, nothing was opened\n",
         new="        fid != 0 && PL_discard_foreign_frame(ld, fid)\n"),
]
