#!/usr/bin/env python3
# tools/mutants/S13BOOTO.py - the boot session's `-O` (src/pl-qlf.jl `_boot_optimise!`). NOT RUN (edit-only).
B = "test/compile/test_s13booto_swipl.jl"
TARGETS = [B]
F = "src/pl-qlf.jl"


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13BOOTO-1 the boot files are compiled without -O (KILL the contexts and A_ENTER)', F,
      "    _boot_optimise!(gd, true)                                     # the build's `-O`",
      "    _boot_optimise!(gd, false)                                    # the build's `-O`"),
    m('S13BOOTO-2 -O is not taken back after the boot (KILL the flag and a later clause)', F,
      "        _boot_optimise!(gd, false)                                    # the run's command line",
      "        _boot_optimise!(gd, true)                                     # the run's command line"),
    m('S13BOOTO-3 a collected boot is checked as an uncollected one (KILL boot_leaves)', F,
      "    return (ltop, trail + 1 - Int(collected), fli, nframes)\n",
      "    return (ltop, trail + 1, fli, nframes)\n"),
]
