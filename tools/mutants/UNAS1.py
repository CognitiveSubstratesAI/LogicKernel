# ORIGINAL: UNAS1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/UNAS1.py - the mutation battery of the constructs UNAS1 wrote (swipl-devel 18168e629eab): pl-assert.c `__assert_fail`
# (src/pl-assert.jl), pl-os.c `isNetBIOSChar` and `skipNetBIOSName` (src/os/pl-os.jl), pl-file.c `controlWrappedIO` (src/os/pl-file.jl),
# pl-coverage.c `save_state` (as `save_cov_state`, src/pl-coverage.jl) and pl-cont.c `cleanupCont` (src/pl-cont.jl).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. KILL names the testsets of test/core_lang/test_unas1.jl EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): __assert_fail, isNetBIOSChar, skipNetBIOSName, controlWrappedIO and cleanupCont have no caller in the
# kernel, so the only test that reaches them is the UNAS1 file. `save_cov_state` is called by `'$cov_data'/3` (`pl_cov_data3_va`'s
# retry), so its rows also run test_coverage_swipl.jl, the one file that enumerates `'$cov_data'/3` (its rows t18, t57, live_states).
# NOT MUTATED: the loop condition of skipNetBIOSName (`i < 2 + 16 && isNetBIOSChar(...)`: its limit is pinned by the testset's
# 15/16/17-character names through the `i > 2 + 16` row below, and the loop itself is not mutated), `halt_exit` of the database.
T = ["test/core_lang/test_unas1.jl"]
COV = T + ["test/core_lang/test_coverage_swipl.jl"]
TARGETS = COV                                  # the baseline's (mutate_ci.py plan reads TARGETS): the union
OS = "src/os/pl-os.jl"
AS = "src/pl-assert.jl"
FI = "src/os/pl-file.jl"
CV = "src/pl-coverage.jl"
CT = "src/pl-cont.jl"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


# the sites (pl-os.jl)
NB_HEAD = "    return c != 0 && !(\n"
NB_BS = "c == Int('\\\\') ||"
NB_SL = "c == Int('/') ||"
NB_ST = "c == Int('*') ||"
NB_QM = "c == Int('?') ||"
NB_LT = "c == Int('<') ||"
NB_GT = "c == Int('>') ||"
NB_BAR = "c == Int('|') ||"
NB_DOT = "c == Int('.')\n"
SK_IF = "    if _cfn_at(b, 0) == slash && _cfn_at(b, 1) == slash && isNetBIOSChar(Int(_cfn_at(b, 2)))\n"
SK_I3 = "        i = 3\n"
SK_LIMIT = "        i > 2 + 16 && return nothing\n"
SK_RET = "        _cfn_at(b, i) == slash && return i\n"
SK_END = "    end\n\n    return nothing\nend\n\n# PORT: pl-os.c canonicaliseFileName"

EQ_NO_LIMIT = (
    "src/os/pl-os.jl:skipNetBIOSName (the `i > 2 + 16 && return nothing` line): the loop above ends with i <= 2 + 16 (`i < 2 + 16` "
    "is its condition, i starts at 3 and rises by one), so `i > 2 + 16` is never true: the line cannot run (the C's pl-os.c:1281 "
    "is the same dead test)"
)
EQ_START = (
    "src/os/pl-os.jl:skipNetBIOSName (`i = 3`): s[2] passed `isNetBIOSChar` in the `if` above, so a loop that starts at i = 2 tests "
    "s[2] again, takes it and goes to i = 3: the same state as starting at 3"
)
EQ_SAVE_BT = (
    "src/pl-assert.jl:__assert_fail (`save_backtrace`): the kernel's `save_backtrace` (src/os/pl-cstack.jl:32-34) is the fallback, "
    "its body `return nothing`; the result is not kept and the call has no effect to observe"
)
EQ_SAVE_BT_NAME = (
    "src/pl-assert.jl:__assert_fail (the `why` of `save_backtrace`): the fallback `save_backtrace` (src/os/pl-cstack.jl:32-34) "
    "ignores `why`: no test can see which text it is given"
)
EQ_RETRY_IDX = (
    "src/pl-coverage.jl:save_cov_state: `save_cov_state(idx)` is `idx` (the state is saved from the first call, the `saved` arm "
    "is the only one), so `PL_retry_address(idx)` is the same value"
)

MUTANTS = [
    # isNetBIOSChar
    m("UNAS1-nbchar-nul-accepted (KILL isNetBIOSChar: the terminator)",
      OS, NB_HEAD, "    return true && !(\n"),
    m("UNAS1-nbchar-nul-is-one (KILL isNetBIOSChar: byte 1 is allowed, NUL is not)",
      OS, NB_HEAD, "    return c != 1 && !(\n"),
    m("UNAS1-nbchar-not-dropped (KILL isNetBIOSChar: the refused set is refused)",
      OS, NB_HEAD, "    return c != 0 && (\n"),
    m("UNAS1-nbchar-backslash-allowed (KILL isNetBIOSChar: the eight refused characters)",
      OS, NB_BS, "false ||"),
    m("UNAS1-nbchar-slash-allowed (KILL isNetBIOSChar: the eight refused characters)",
      OS, NB_SL, "false ||"),
    m("UNAS1-nbchar-star-allowed (KILL isNetBIOSChar: the eight refused characters)",
      OS, NB_ST, "false ||"),
    m("UNAS1-nbchar-question-allowed (KILL isNetBIOSChar: the eight refused characters)",
      OS, NB_QM, "false ||"),
    m("UNAS1-nbchar-less-allowed (KILL isNetBIOSChar: the eight refused characters)",
      OS, NB_LT, "false ||"),
    m("UNAS1-nbchar-greater-allowed (KILL isNetBIOSChar: the eight refused characters)",
      OS, NB_GT, "false ||"),
    m("UNAS1-nbchar-bar-allowed (KILL isNetBIOSChar: the eight refused characters)",
      OS, NB_BAR, "false ||"),
    m("UNAS1-nbchar-dot-allowed (KILL isNetBIOSChar: the eight refused characters)",
      OS, NB_DOT, "false\n"),
    m("UNAS1-nbchar-star-for-plus (KILL isNetBIOSChar: a refused character is exactly that one)",
      OS, NB_ST, "c == Int('+') ||"),
    m("UNAS1-nbchar-dot-for-comma (KILL isNetBIOSChar: a refused character is exactly that one)",
      OS, NB_DOT, "c == Int(',')\n"),
    # skipNetBIOSName: the start
    m("UNAS1-skip-first-not-slash (KILL skipNetBIOSName: s[0] is a slash)",
      OS, SK_IF, SK_IF.replace("_cfn_at(b, 0) == slash", "_cfn_at(b, 0) != slash")),
    m("UNAS1-skip-first-unchecked (KILL skipNetBIOSName: `a/bc/` is no network name)",
      OS, SK_IF, SK_IF.replace("_cfn_at(b, 0) == slash && ", "")),
    m("UNAS1-skip-second-not-slash (KILL skipNetBIOSName: s[1] is a slash)",
      OS, SK_IF, SK_IF.replace("_cfn_at(b, 1) == slash", "_cfn_at(b, 1) != slash")),
    m("UNAS1-skip-second-unchecked (KILL skipNetBIOSName: `/host/` is no network name)",
      OS, SK_IF, SK_IF.replace("_cfn_at(b, 1) == slash && ", "")),
    m("UNAS1-skip-third-unchecked (KILL skipNetBIOSName: `//.x/`, `//?x/`, `//*x/`)",
      OS, SK_IF, SK_IF.replace("isNetBIOSChar(Int(_cfn_at(b, 2)))", "true")),
    m("UNAS1-skip-third-is-second (KILL skipNetBIOSName: s[2] is the first name character)",
      OS, SK_IF, SK_IF.replace("_cfn_at(b, 2)", "_cfn_at(b, 3)")),
    m("UNAS1-skip-first-or (KILL skipNetBIOSName: all three tests must hold)",
      OS, SK_IF, SK_IF.replace("_cfn_at(b, 0) == slash && _cfn_at(b, 1)", "_cfn_at(b, 0) == slash || _cfn_at(b, 1)")),
    # the loop start and its limit
    m("UNAS1-skip-start-at-4 (KILL skipNetBIOSName: a one-character name `//h/x`)",
      OS, SK_I3, "        i = 4\n"),
    m("UNAS1-skip-start-at-1 (KILL skipNetBIOSName: the loop starts after the `//`)",
      OS, SK_I3, "        i = 1\n"),
    m("UNAS1-skip-start-at-2 (EQUIVALENT: s[2] already passed)",
      OS, SK_I3, "        i = 2\n", equivalent=EQ_START),
    m("UNAS1-skip-limit-line-removed (EQUIVALENT: the line is dead)",
      OS, SK_LIMIT, "", equivalent=EQ_NO_LIMIT),
    m("UNAS1-skip-limit-line-17 (EQUIVALENT: still never true)",
      OS, SK_LIMIT, "        i > 2 + 17 && return nothing\n", equivalent=EQ_NO_LIMIT),
    m("UNAS1-skip-limit-line-15 (KILL skipNetBIOSName: the longest name, 16 characters, is found)",
      OS, SK_LIMIT, "        i > 2 + 15 && return nothing\n"),
    m("UNAS1-skip-limit-line-always (KILL skipNetBIOSName: a name that ends the loop at the limit is returned)",
      OS, SK_LIMIT, "        i >= 2 + 16 && return nothing\n"),
    # the result
    m("UNAS1-skip-result-not-slash (KILL skipNetBIOSName: s[i] must be a slash)",
      OS, SK_RET, "        _cfn_at(b, i) != slash && return i\n"),
    m("UNAS1-skip-result-before (KILL skipNetBIOSName: the offset of the slash, not before it)",
      OS, SK_RET, "        _cfn_at(b, i) == slash && return i - 1\n"),
    m("UNAS1-skip-result-after (KILL skipNetBIOSName: the offset of the slash, not after it)",
      OS, SK_RET, "        _cfn_at(b, i) == slash && return i + 1\n"),
    m("UNAS1-skip-result-always (KILL skipNetBIOSName: a name without its slash gives nothing)",
      OS, SK_RET, "        return i\n"),
    m("UNAS1-skip-result-next-byte (KILL skipNetBIOSName: s[i], not s[i + 1])",
      OS, SK_RET, "        _cfn_at(b, i + 1) == slash && return i\n"),
    m("UNAS1-skip-fallthrough-zero (KILL skipNetBIOSName: no network name gives nothing)",
      OS, SK_END, SK_END.replace("    return nothing\n", "    return 0\n", 1)),
    # controlWrappedIO
    m("UNAS1-control-null-inverted (KILL controlWrappedIO: a control function is called)",
      FI, "    if control !== nothing\n", "    if control === nothing\n"),
    m("UNAS1-control-always-called (KILL controlWrappedIO: no control function gives 0)",
      FI, "    if control !== nothing\n", "    if true\n"),
    m("UNAS1-control-never-called (KILL controlWrappedIO: the function is called)",
      FI, "    if control !== nothing\n", "    if false\n"),
    m("UNAS1-control-no-function-one (KILL controlWrappedIO: no control function gives 0)",
      FI, "        rval = 0\n    end\n\n    return rval\nend\n\n# PORT: pl-file.c wrapIO",
      "        rval = 1\n    end\n\n    return rval\nend\n\n# PORT: pl-file.c wrapIO"),
    m("UNAS1-control-result-dropped (KILL controlWrappedIO: the function's value is returned)",
      FI, "    return rval\nend\n\n# PORT: pl-file.c wrapIO", "    return 0\nend\n\n# PORT: pl-file.c wrapIO"),
    m("UNAS1-control-action-arg-swapped (KILL controlWrappedIO: the order handle, action, arg)",
      FI, "rval = control(wrapped_handle, action, arg)::Int", "rval = control(wrapped_handle, arg, action)::Int"),
    m("UNAS1-control-handle-action-swapped (KILL controlWrappedIO: the order handle, action, arg)",
      FI, "rval = control(wrapped_handle, action, arg)::Int", "rval = control(action, wrapped_handle, arg)::Int"),
    m("UNAS1-control-arg-dropped (KILL controlWrappedIO: arg is passed on)",
      FI, "rval = control(wrapped_handle, action, arg)::Int", "rval = control(wrapped_handle, action, 0)::Int"),
    m("UNAS1-control-handle-dropped (KILL controlWrappedIO: the wrapped handle is passed on)",
      FI, "rval = control(wrapped_handle, action, arg)::Int", "rval = control(0, action, arg)::Int"),
    # __assert_fail: the message
    m("UNAS1-assert-message-no-newline-first (KILL __assert_fail: the message starts with a newline)",
      AS, '"\\nERROR: ", file', '"ERROR: ", file'),
    m("UNAS1-assert-message-error-lowercase (KILL __assert_fail: `ERROR: `)",
      AS, '"\\nERROR: ", file', '"\\nerror: ", file'),
    m("UNAS1-assert-message-line-unsigned (KILL __assert_fail: `%d` prints an int, negative above INT_MAX)",
      AS, "reinterpret(Int32, line)", "Int(line)"),
    m("UNAS1-assert-message-line-dropped (KILL __assert_fail: the line number)",
      AS, '":", reinterpret(Int32, line), ": "', '":", ": "'),
    m("UNAS1-assert-message-file-and-function-swapped (KILL __assert_fail: file, line, function, assertion)",
      AS, '"\\nERROR: ", file, ":", reinterpret(Int32, line), ": ", function_,',
      '"\\nERROR: ", function_, ":", reinterpret(Int32, line), ": ", file,'),
    m("UNAS1-assert-message-function-and-assertion-swapped (KILL __assert_fail: function before assertion)",
      AS, 'function_,\n            ": Assertion failed: ", assertion, "\\n"',
      'assertion,\n            ": Assertion failed: ", function_, "\\n"'),
    m("UNAS1-assert-message-word-lowercase (KILL __assert_fail: `Assertion failed: `)",
      AS, '": Assertion failed: "', '": assertion failed: "'),
    m("UNAS1-assert-message-no-final-newline (KILL __assert_fail: the message ends with a newline)",
      AS, 'assertion, "\\n"', 'assertion, ""'),
    m("UNAS1-assert-message-assertion-dropped (KILL __assert_fail: the assertion text)",
      AS, ': Assertion failed: ", assertion, "\\n"', ': Assertion failed: ", "", "\\n"'),
    # the context report
    m("UNAS1-assert-context-removed (KILL __assert_fail: the context printer is called once)",
      AS, '    print_fatal_context(ld, "assert_fail")\n', "    nothing\n"),
    m("UNAS1-assert-context-name-short (KILL __assert_fail: the report is named assert_fail)",
      AS, 'print_fatal_context(ld, "assert_fail")', 'print_fatal_context(ld, "assert_fai")'),
    m("UNAS1-assert-context-name-empty (KILL __assert_fail: the report is named assert_fail)",
      AS, 'print_fatal_context(ld, "assert_fail")', 'print_fatal_context(ld, "")'),
    m("UNAS1-assert-context-twice (KILL __assert_fail: the context printer is called once)",
      AS, '    print_fatal_context(ld, "assert_fail")\n',
      '    print_fatal_context(ld, "assert_fail")\n    print_fatal_context(ld, "assert_fail")\n'),
    m("UNAS1-assert-context-after-halt (KILL __assert_fail: the context is printed before the process ends)",
      AS, '    print_fatal_context(ld, "assert_fail")\n\n    _halt_exit!(gd, 128 + 6)                            # abort()\n',
      '    _halt_exit!(gd, 128 + 6)                            # abort()\n\n    print_fatal_context(ld, "assert_fail")\n'),
    m("UNAS1-assert-context-also-before-message (KILL __assert_fail: the context is printed once, after the message)",
      AS, "    _qlf_Sdprintf!(\n        ld,\n", '    print_fatal_context(ld, "assert_fail")\n    _qlf_Sdprintf!(\n        ld,\n'),
    m("UNAS1-assert-backtrace-removed (EQUIVALENT: the fallback does nothing)",
      AS, '    save_backtrace("assert_fail")\n', "", equivalent=EQ_SAVE_BT),
    m("UNAS1-assert-backtrace-name (EQUIVALENT: the fallback ignores its argument)",
      AS, 'save_backtrace("assert_fail")', 'save_backtrace("assert")', equivalent=EQ_SAVE_BT_NAME),
    # the process end (pl-assert.c:87)
    m("UNAS1-assert-halt-status-127 (KILL __assert_fail: 128 + SIGABRT)",
      AS, "_halt_exit!(gd, 128 + 6)", "_halt_exit!(gd, 128 + 5)"),
    m("UNAS1-assert-halt-status-six (KILL __assert_fail: 128 + SIGABRT)",
      AS, "_halt_exit!(gd, 128 + 6)", "_halt_exit!(gd, 6)"),
    m("UNAS1-assert-halt-status-one (KILL __assert_fail: 128 + SIGABRT)",
      AS, "_halt_exit!(gd, 128 + 6)", "_halt_exit!(gd, 1)"),
    m("UNAS1-assert-halt-removed (KILL __assert_fail: the process end, once)",
      AS, "    _halt_exit!(gd, 128 + 6)                            # abort()\n", "    nothing\n"),
    m("UNAS1-assert-halt-twice (KILL __assert_fail: the process end, once)",
      AS, "    _halt_exit!(gd, 128 + 6)                            # abort()\n",
      "    _halt_exit!(gd, 128 + 6)\n    _halt_exit!(gd, 128 + 6)\n"),
    # save_state (pl-coverage.c)
    m("UNAS1-savecov-next-index (KILL save_state: the record itself is handed back; also the enumeration)",
      CV, "save_cov_state(idx::Int)::Int = idx\n", "save_cov_state(idx::Int)::Int = idx + 1\n", COV),
    m("UNAS1-savecov-first-record (KILL save_state: the record itself is handed back)",
      CV, "save_cov_state(idx::Int)::Int = idx\n", "save_cov_state(idx::Int)::Int = 1\n", COV),
    m("UNAS1-savecov-call-site-next (KILL save_state at the retry of '$cov_data'/3: the context is the record)",
      CV, "PL_retry_address(save_cov_state(idx))", "PL_retry_address(save_cov_state(idx + 1))", COV),
    m("UNAS1-savecov-call-site-bypassed (EQUIVALENT: save_cov_state is the identity)",
      CV, "PL_retry_address(save_cov_state(idx))", "PL_retry_address(idx)", COV, equivalent=EQ_RETRY_IDX),
    # cleanupCont (pl-cont.c): an empty body; a result other than nothing breaks its `::Nothing`
    m("UNAS1-cleanupcont-returns-value (KILL cleanupCont: returns nothing)",
      CT, "function cleanupCont()::Nothing\n    return nothing\nend", "function cleanupCont()::Nothing\n    return 0\nend"),
]
