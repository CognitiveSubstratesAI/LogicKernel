# ORIGINAL: the mutant list of S13EXITSEG, the end of a process that made the Java VM - no swipl-devel counterpart.
#   tools/mutate.sh run tools/mutants/S13EXITSEG.py
EXIT = "test/foreign/test_s13exitseg_jpl.jl"
JVM = "test/foreign/test_jpl_jvm.jl"
R10E = "test/foreign/test_s13r1110e_jpl.jl"
TARGETS = [EXIT, JVM, R10E]
K = " (KILL S13EXITSEG: "

MUTANTS = [
    dict(id="S13EXITSEG-1 the VM's handler stays when the process ends" + K + "(p.exitcode, p.termsignal) == (0, 0))",
         file="packages/jpl/jpl_jvm.jl", targets=[EXIT],
         old="    Sys.islinux() && jpl_restore_at_exit(found)         # (8)\n", new=""),
    dict(id="S13EXITSEG-2 the action is read after the VM took it" + K + "a process with the Java VM ends well)",
         file="packages/jpl/jpl_jvm.jl", targets=[EXIT],
         old="    Sys.islinux() && jpl_restore_at_exit(found)         # (8)\n",
         new="    Sys.islinux() && jpl_restore_at_exit(jpl_fault_action())         # (8)\n"),
    dict(id="S13EXITSEG-3 a hook although nobody took the handler" + K + "!jpl_restore_at_exit(now))",
         file="packages/jpl/jpl_jvm.jl", targets=[EXIT],
         old="    jpl_fault_action().handler == found.handler && return false\n", new=""),
]
