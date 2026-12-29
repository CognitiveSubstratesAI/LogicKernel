# ORIGINAL: S13RULE1K's mutant list: no swipl-devel counterpart.
# Mutation battery of the notes whose reason was no reason (test/core_lang/test_s13rule1k_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1k_wb.jl"
LB7 = "test/core_lang/test_lb7_backtrace.jl"
TR = "test/core_lang/test_trace1d.jl"
FX = "test/files/test_filesex_swipl.jl"
Z1 = "test/core_lang/test_zip1.jl"
TARGETS = [TW, LB7, TR, FX, Z1]
OS = "src/os/pl-os.jl"
TC = "src/pl-trace.jl"
MUTANTS = [
    dict(id="S13RULE1K-N1 PrologPath leaves errno (KILL its toolong row)", file=OS, targets=[TW],
         old="    ncodeunits(p) < PATH_MAX && return p\n    Libc.errno(ENAMETOOLONG)\n", new="    ncodeunits(p) < PATH_MAX && return p\n"),
    dict(id="S13RULE1K-N2 utf8_path_lwr leaves errno (KILL its toolong row)", file=OS, targets=[TW],
         old="length(out) >= PATH_MAX\n            Libc.errno(ENAMETOOLONG)\n", new="length(out) >= PATH_MAX\n"),
    dict(id="S13RULE1K-N3 BaseName leaves errno (KILL its toolong row)", file=OS, targets=[TW],
         old="    if stop - e + 1 > PATH_MAX\n        Libc.errno(ENAMETOOLONG)\n", new="    if stop - e + 1 > PATH_MAX\n"),
    dict(id="S13RULE1K-N4 DirName leaves errno (KILL its toolong row)", file=OS, targets=[TW],
         old="    if e + 1 > PATH_MAX\n        Libc.errno(ENAMETOOLONG)\n", new="    if e + 1 > PATH_MAX\n"),
    dict(id="S13RULE1K-Z1 a read without a reader leaves errno (KILL the EPERM row)", file="src/pl-zip.jl", targets=[TW, Z1],
         old="    if r === nothing\n        Libc.errno(EPERM)\n", new="    if r === nothing\n"),
    dict(id="S13RULE1K-Z2 a write without a writer leaves errno (KILL the EPERM row)", file="src/pl-zip.jl", targets=[TW, Z1],
         old="    if w === nothing\n        Libc.errno(EPERM)\n", new="    if w === nothing\n"),
    dict(id="S13RULE1K-D1 the hook is asked whatever the debug level (KILL `\\\\+ k1seen(_)`)", file=TC, targets=[TW],
         old="    if !gd.bootsession && gd.debug_level == 0\n        qid = 0\n", new="    if !gd.bootsession\n        qid = 0\n"),
    dict(id="S13RULE1K-D2 the goal line is a message whatever the debug level (KILL the Call: and Exit: lines, the LB7 row)", file=TC, targets=[TW, LB7],
         old="    elseif !gd.bootsession && gd.debug_level == 0\n        msg = ", new="    elseif !gd.bootsession\n        msg = "),
    dict(id="S13RULE1K-I1 an interrupt while the system starts asks for a key (KILL `gd.halt_exited == [1]`)", file=TC, targets=[TW, TR],
         old="    if !_system_initialised(gd) ", new="    if false "),
    dict(id="S13RULE1K-I2 a boot session is a system that is up (KILL `!LK._system_initialised(gd)`)", file="src/pl-init.jl", targets=[TW],
         old="    gd.initialised || (!gd.bootsession && !isempty(gd.modules.modules))", new="    gd.initialised || !isempty(gd.modules.modules)"),
    dict(id="S13RULE1K-F1 the hook does not wait for the system (KILL `\\\\+ k1told(_, _)`)", file="src/pl-fli.jl", targets=[TW, FX],
         old="    _system_initialised(gd) || return nothing ", new="    #"),
]
