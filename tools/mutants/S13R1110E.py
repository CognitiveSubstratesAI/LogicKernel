# ORIGINAL: the mutant list of S13R1110E, the C stack of the first thread once the Java VM runs - no swipl-devel counterpart.
#   tools/mutate.sh run tools/mutants/S13R1110E.py
JPL = "test/foreign/test_s13r1110e_jpl.jl"
JVM = "test/foreign/test_jpl_jvm.jl"
CS = "test/library/test_s13cstack_swipl.jl"
A18 = "test/core_lang/test_thr_a18_swipl.jl"
CST = "test/core_lang/test_cstack.jl"
TARGETS = [JPL, JVM, CS, A18, CST]
K = " (KILL S13R1110E: "

MUTANTS = [
    dict(id="S13R1110E-1 the noted end does not count" + K + "a noted low end of the stack counts)",
         file="src/os/pl-cstack.jl", targets=[JPL, CS, A18, CST],
         old="    low = max(UInt(base[]), _c_stack_floor())\n", new="    low = UInt(base[])\n"),
    dict(id="S13R1110E-2 a frame below the noted end wraps" + K + "_task_stack_room() == 0)",
         file="src/os/pl-cstack.jl", targets=[JPL, CS, A18, CST],
         old="    return UInt(here[]) > low ? UInt(here[]) - low : UInt(0)\n", new="    return UInt(here[]) - low\n"),
    dict(id="S13R1110E-3 the end is noted for a task with a stack of its own" + K + "_c_stack_floor() == 0)",
         file="src/os/pl-cstack.jl", targets=[JPL, CS, A18, CST],
         old="    if base < here && here - base < size\n", new="    if size != 0\n"),
    dict(id="S13R1110E-4 the end is not noted when the VM is made" + K + "_task_stack_room() <= the truth)",
         file="packages/jpl/jpl_jvm.jl", targets=[JPL, JVM],
         old="    _note_c_stack_floor!()                              # (7)\n", new=""),
    dict(id="S13R1110E-5 the VM cuts the stack to 1280k" + K + "the VM leaves the stack its size)",
         file="packages/jpl/jpl_jvm.jl", targets=[JPL, JVM],
         old="        fix_thread_stack(opt, jpl_stack_option())       # (7)\n", new="        fix_thread_stack(opt)\n"),
    dict(id="S13R1110E-6 a call into Java holds up another thread's collection" + K + "a Java call does not hold up the garbage collection)",
         file="packages/jpl/jpl.jl", targets=[JPL],
         old="    return esc(:(@ccall gc_safe = true $", new="    return esc(:(@ccall gc_safe = false $"),
]
