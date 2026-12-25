# ORIGINAL: S13CSCHD's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CSCHD.py — the mutation battery of S13CSCHD (library(sched): packages/clib/sched.c and its
# static-extension entry). Format: tools/mutate_drive.py's.
# NOT LISTED: the unknown-errno warnings (no call reaches them) and the Prolog files copied as is.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cschd_swipl.jl"]
TARGETS = T
S = "packages/clib/sched.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="SC-L1 library(sched) is no static extension", file=L, targets=T,
         old='    ("sched", install_sched),\n', new=''),
    dict(id="SC-C1 PRIO_PGRP asks for the process", file=S, targets=T,
         old="const PRIO_PGRP = Cint(1)", new="const PRIO_PGRP = Cint(0)"),
    dict(id="SC-C2 PRIO_USER asks for the process", file=S, targets=T,
         old="const PRIO_USER = Cint(2)", new="const PRIO_USER = Cint(0)"),
    dict(id="SC-W1 an unknown which names another domain", file=S, targets=T,
         old='"priority_which", Which', new='"priority", Which'),
    dict(id="SC-W2 pgrp is named process in errors", file=S, targets=T,
         old='return (PRIO_PGRP, "pgrp")', new='return (PRIO_PGRP, "process")'),
    dict(id="SC-S1 setpriority ignores EPERM and EACCES", file=S, targets=T,
         old="elseif err == EACCES || err == EPERM", new="elseif err == 0"),
    dict(id="SC-S2 the permission error names another operation", file=S, targets=T,
         old='PL_permission_error(ld, "setpriority"', new='PL_permission_error(ld, "nice"'),
    dict(id="SC-S3 setpriority does not report ESRCH", file=S, targets=T,
         old="    err = Int(Libc.errno())\n    if err == CLIB_ESRCH\n", new="    err = Int(Libc.errno())\n    if err == 0\n"),
    dict(id="SC-G1 getpriority unifies another value", file=S, targets=T,
         old="Prio, Int(prio))", new="Prio, Int(prio) + 1000)"),
    dict(id="SC-G2 getpriority does not report ESRCH", file=S, targets=T,
         old="    elseif err == CLIB_ESRCH\n        return PL_existence_error(ld, which_str, Who) ? FTRUE : FFALSE\n    end\n", new="    end\n"),
]
