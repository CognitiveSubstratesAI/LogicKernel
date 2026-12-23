# ORIGINAL: S13ALBUF's mutant list: no swipl-devel counterpart.
# tools/mutants/S13ALBUF.py: the mutation battery of S13ALBUF (`ALERT_BUFFER` set where a string buffer is pushed).
# Run ONCE, in CI. Format: tools/mutate_drive.py's (`id`, `file`, `old` (EXACTLY once), `new`, `targets`). Written, not run.
TARGETS = [
    "test/core_lang/test_s13albuf.jl",
    "test/core_lang/test_buf1_swipl.jl",
    "test/core_lang/test_top1_pro.jl",
]
B = "src/os/pl-buffer.jl"
MUTANTS = [
    dict(id="S13ALBUF-1 a pushed string buffer does not alert (KILL: the bit after findBuffer(BUF_STACK))",
         file=B, targets=TARGETS,
         old="        @atomic ld.alerted |= ALERT_BUFFER                  # LD->alerted |= ALERT_BUFFER\n",
         new=""),
    dict(id="S13ALBUF-2 the push overwrites the other alert bits (KILL: alerted == before | ALERT_BUFFER)",
         file=B, targets=TARGETS,
         old="        @atomic ld.alerted |= ALERT_BUFFER                  # LD->alerted |= ALERT_BUFFER\n",
         new="        @atomic ld.alerted = ALERT_BUFFER\n"),
    dict(id="S13ALBUF-3 the entry is not stamped with the environment frame (KILL: frame == the frame's base)",
         file=B, targets=TARGETS,
         old="        sb.frame = ld.environment_frame != 0 ? ld.frames[ld.environment_frame].base : 0\n",
         new="        sb.frame = 0\n"),
    dict(id="S13ALBUF-4 buffer_string takes the discardable buffer (KILL: top == 1 after buffer_string)",
         file=B, targets=TARGETS,
         old="    b = findBuffer(ld, flags)\n",
         new="    b = findBuffer(ld, 0)\n"),
    dict(id="S13ALBUF-5 the end of a query does not compute the alert bits again (KILL: bit set after the query)",
         file="src/pl-wam.jl", targets=TARGETS,
         old="# LD->depth_info.reached = qf->saved_depth_reached\n    end\n    updateAlerted(ld)\n",
         new="# LD->depth_info.reached = qf->saved_depth_reached\n    end\n"),
]
