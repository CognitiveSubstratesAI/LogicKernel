# ORIGINAL: S13FATAL1's mutant list - a test tool with no swipl-devel counterpart.
# tools/mutants/S13FATAL1.py - one row per kind of `fatalError` site (pl-init.c:2121): the report left out, a site that raises again, a site that goes on, a
# condition moved by one, a text changed. Format: tools/mutate_drive.py's. Nothing was run: the verdicts are the battery's.
N = "test/core_lang/test_s13fatal1.jl"
Q = "test/core_lang/test_qlfb.jl"
S = "test/core_lang/test_qlf_state_s13divqlf.jl"
C = "test/core_lang/test_qlf2_classa.jl"
L13 = "test/core_lang/test_srcfile_qlf_leftrows13.jl"
Q9 = "test/core_lang/test_qlfb9_load.jl"
QS = "test/files/test_qlf_swipl.jl"
FQ = "test/foreign/test_query.jl"
API = "test/core_lang/test_fli_api1_cells.jl"
LB7 = "test/core_lang/test_lb7_swipl.jl"
L16 = "test/core_lang/test_leftrows16.jl"
AG = "test/core_lang/test_alloc_gap.jl"
AG2 = "test/core_lang/test_allocgap2.jl"
BUF = "test/core_lang/test_buf1_swipl.jl"
M15 = "test/core_lang/test_s13mut15.jl"
ALL = [N, Q, S, C, L13, Q9, QS, FQ, API, LB7, L16, AG, AG2, BUF]
TARGETS = ALL + [M15]


def m(i, file, old, new, targets):
    return dict(id="S13FATAL1-" + i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # the form with the engine: the call left out
    m("ld-form", "src/pl-init.jl", "    Base.invokelatest(fatalError, _query_gd(ld), ld, msg)\n", "", ALL),
    # the form with the message only: the engine of the task is not asked
    m(
        "task-form",
        "src/pl-init.jl",
        "        Base.invokelatest(fatalError, ld, String(msg))\n        return nothing\n",
        "        return nothing\n",
        [N, LB7, AG, AG2, BUF],
    ),
    # a task with no engine: the process is ended, where a library must not end its host
    m(
        "no-engine",
        "src/pl-init.jl",
        '    end\n    process_ended(string("[FATAL ERROR: at ", _init_ctime(), "\\n\\t", msg, "]"))\n',
        "    end\n    exit(128 + 6)\n",
        [M15],
    ),
    m("no-engine-sys", "src/pl-init.jl", '    end\n    process_ended(string("ERROR: system error: ", msg))\n', "    end\n    return false\n", [N, LB7]),
    # the system error's form with the engine: the call left out
    m("sys-form", "src/pl-init.jl", "    Base.invokelatest(sysError, _query_gd(ld), ld, msg)\n", "", [N]),
    m("api-form", "src/pl-init.jl", "    Base.invokelatest(PL_api_error, _query_gd(ld), ld, msg)\n", "", [N]),
    # a site that raises again
    m("raise", "src/pl-qlf.jl", 'fatalError_noreturn(ld, "Unexpected EOF in UCS atom")', 'error("Unexpected EOF in UCS atom")', [Q]),
    m("raise-double", "src/pl-qlf.jl", 'fatalError_noreturn(ld, "Unexpected end-of-file in QLT file")', 'error("Unexpected end-of-file in QLT file")', [N, Q]),
    # a condition moved by one
    m("endif", "src/pl-qlf.jl", "                if cond.depth == 0\n                    fatalError", "                if cond.depth < 0\n                    fatalError", [QS]),
    m("opcode", "src/pl-qlf.jl", "    if op >= _PIN_I_HIGHEST\n", "    if op > _PIN_I_HIGHEST\n", [Q]),
    m("options", "src/os/pl-option.jl", "    if length(specs) > MAXOPTIONS\n", "    if length(specs) >= MAXOPTIONS\n", [N]),
    # the report left out: the function leaves without a word
    m("environment", "src/pl-fli.jl", '        fatalError(ld, what * "(): No foreign environment")\n', "", [FQ]),
    m("message-recursion", "src/pl-error.jl", '        fatalError(ld, "printMessage(): recursive call\\n")\n', "", [N]),
    m("meta-argument", "src/pl-proc.jl", '            fatalError(ld, "Invalid meta-argument for $(pname): $(spec_s)\\n")\n', "", [N]),
    m("out-of-core", "src/pl-alloc.jl", 'fatalError_noreturn(nothing, string("Could not allocate memory: ", OsError()))', "nothing", [N, AG, AG2]),
    m("strings", "src/os/pl-buffer.jl", '        fatalError_noreturn(nothing, "Too many stacked strings")\n', "", [BUF]),
    # a site that goes on where the seam returned
    m(
        "arity-answer",
        "src/pl-fli.jl",
        '        fatalError_noreturn(ld, "Arity out of range: $arity")\n',
        '        fatalError(ld, "Arity out of range: $arity")\n',
        [N],
    ),
    # a text changed
    m("load-error", "src/pl-qlf.jl", '        "$(state.wicFile): QLF format', '        "QLF format', [C]),
]
