# ORIGINAL: S13FATAL2's mutant list - a test tool with no swipl-devel counterpart.
# tools/mutants/S13FATAL2.py - the `sysError`, `PL_api_error` and `fatalError` sites this step changed (pl-init.c:2110-2128, :2286-2302): the report left out,
# a condition moved, an answer changed. Format: tools/mutate_drive.py's. Nothing was run: the verdicts are the battery's.
N = "test/core_lang/test_s13fatal2.jl"
WG = "test/core_lang/test_wamgap1_swipl.jl"
L18 = "test/core_lang/test_leftrows18.jl"
API = "test/core_lang/test_fli_api1_cells.jl"
AT = "test/core_lang/test_autoload_trap.jl"
CB = "test/core_lang/test_comp4_break_swipl.jl"
CW = "test/compile/test_compiler_warnings_swipl.jl"
GC = "test/core_lang/test_gc_compact.jl"
I17 = "test/core_lang/test_init17_swipl.jl"
Q = "test/core_lang/test_qlfb.jl"
TARGETS = [N, WG, L18, API, AT, CB, CW, GC, I17, Q]


def m(i, file, old, new, targets):
    return dict(id="S13FATAL2-" + i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # the report left out: the function leaves without a word
    m("close-frame", "src/pl-wam.jl", '        sysError_noreturn(ld, "PL_close_foreign_frame(): illegal frame: $id")\n', "", [N]),
    m("query-arguments", "src/pl-wam.jl", '    PL_api_error(ld, "PL_query_arguments(): invalid qid")\n', "", [L18]),
    m("query-data", "src/pl-wam.jl", '    PL_api_error(ld, "PL_query_data(): invalid offset")\n', "", [WG]),
    m("set-query-data", "src/pl-wam.jl", '    PL_api_error(ld, "PL_set_query_data(): invalid offset")\n', "", [WG]),
    m("exception-frame", "src/pl-wam.jl", '                fatalError_noreturn(ld, "PL_exception(): No foreign environment")\n', "", [L18]),
    m("undefined-boot", "src/pl-proc.jl", '        sysError(gd, ld, string("Undefined predicate: ", _autoload_predicate_name(gd, def)))\n', "", [AT]),
    m("supervisor", "src/pl-supervisor.jl", '        sysError(ld, "Too many arguments to foreign function $name (>$MAX_FLI_ARGS)")\n', "", [N]),
    m("break", "src/pl-comp.jl", '        sysError(gd, "No saved instruction for break at $pc")\n', "", [CB]),
    m("head-instruction", "src/pl-comp.jl", '            sysError(ld, "Illegal instruction in clause head: $(Int(c)) = $(Int(c))")\n', "", [CB]),
    m("push-tty", "src/os/pl-os.jl", '        sysError(gd, ld, "Unknown PushTty() mode: $mode")\n', "", [I17]),
    m("iri", "src/os/pl-files.jl", '        sysError(gd, ld, "IRI scheme handler not yet installed")\n', "", [N]),
    m("no-memory", "src/pl-error.jl", '        fatalError(ld, "Cannot report error: no memory")\n', "", [N]),
    m("bad-string", "src/pl-qlf.jl", '                fatalError_noreturn(ld, "Invalid QLF: bad string")\n', "", [Q]),
    m("moved-path", "src/pl-qlf.jl", '    if canonical === nothing\n        fatalError_noreturn(ld, "Path name too long: $buf")\n', "    if canonical === nothing\n", [N]),
    m("home-link", "src/pl-init.jl", '    h === nothing && fatalError(ld, "Path name too long: " * link)\n', "", [N]),
    m("rel-home", "src/pl-init.jl", '    home === nothing && fatalError(ld, "Executable path name too long")\n', "", [N]),
    m("trail-chains", "src/pl-gccompact.jl", "    if sw.relocated_cells != sw.relocation_cells\n        sysError_noreturn(", "    if false\n        sysError_noreturn(", [N]),
    m("down-cells", "src/pl-gccompact.jl", "    if sw.relocation_cells != sw.relocated_cells\n", "    if false\n", [N]),
    m("chains", "src/pl-gccompact.jl", "    if sw.relocation_chains != 0\n", "    if false\n", [N]),
    m("marked-twice", "src/pl-gcmark.jl", "    is_marked(w) && _gc_marked_twice(ld, a, w)\n", "", [N]),
    m("mark-twice", "src/pl-gcmark.jl", '        sysError_noreturn(ld, "Attempt to mark twice")\n', "", [N]),
    m("local-marked", "src/pl-gcsweep.jl", '    st.local_marked == 0 || sysError_noreturn(ld, "local_marked = $(st.local_marked)")\n', "", [N]),
    # a site that raises
    m("warning", "src/pl-comp.jl", 'return sysError(ci.ld, "Undefined compiler warning: $name")', 'error("Undefined compiler warning: $name")', [CW]),
    m("body-instruction", "src/pl-comp.jl", 'sysError(\n                ld, "Decompiler: unknown instruction in clause body: $(codeTable(op).name)"\n            )', 'error("Decompiler")', [CB]),
    m("predicate-name", "src/pl-fli.jl", 'ld, "invalid predicate name', 'ld, "unknown predicate name', [API]),
    # an answer changed
    m("arithmetic", "src/pl-arith.jl", '            rval = sysError(ld, "Too many arguments to arithmetic function")\n', '            rval = !sysError(ld, "Too many arguments to arithmetic function")\n', [N]),
    m("break-answer", "src/pl-comp.jl", "        return typemax(code)                            # c = (code)-1\n", "        return c\n", [CB]),
    m("shell-signal", "src/os/pl-os.jl", "        PL_shell_signalled_error(ld, cmd, 6)\n", "        PL_shell_signalled_error(ld, cmd, 9)\n", [N]),
    # a condition moved
    m("default-modules", "src/pl-modul.jl", "    l < 0 && return sysError(", "    l < -1 && return sysError(", [N]),
    m("get-arg", "src/pl-fli.jl", '    if index < 0\n        fatalError(ld, "_PL_get_arg()', '    if index < -1\n        fatalError(ld, "_PL_get_arg()', [N]),
    m("unify-arg", "src/pl-fli.jl", '    if index < 0\n        fatalError(ld, "PL_unify_arg()', '    if index <= 0\n        fatalError(ld, "PL_unify_arg()', [N]),
    m("argv", "src/os/pl-prologflag.jl", "        if !isvalid(argv[i]) ", "        if false ", [N]),
]
