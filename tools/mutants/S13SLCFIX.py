# ORIGINAL: S13SLCFIX's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SLCFIX.py — the battery of the tests written for the three files CI found at 0% coverage: src/pl-version.jl, src/pl-assert.jl,
# src/pl-termset.jl. Format: tools/mutate_drive.py's (`id`, `file`, `old` exactly once, `new`, `targets`). TARGETS (D-0238): the new test file of each
# source; nothing else calls pl-termset or pl-assert, and test_debug_flag_swipl.jl also reads version_git. Written without a Julia run.
TV = ["test/core_lang/test_git_version.jl"]
TD = ["test/core_lang/test_debug_flag_swipl.jl"]
TA = ["test/core_lang/test_assert_handler.jl"]
TS = ["test/core_lang/test_termset.jl"]
TARGETS = TV + TD + TA + TS                                      # the baseline's targets (mutate_ci.py plan reads TARGETS)
V = "src/pl-version.jl"
A = "src/pl-assert.jl"
S = "src/pl-termset.jl"

MUTANTS = [
    dict(id="SLCFIX-V1 setGITVersion sets nothing", file=V, targets=TV,
         old='    setPrologFlag(gd, "version_git", FT_ATOM | FF_READONLY, GIT_VERSION)',
         new='    nothing'),
    dict(id="SLCFIX-V2 initPrologFlags does not call setGITVersion", file="src/os/pl-prologflag.jl", targets=TV + TD,
         old='    setGITVersion(gd)                                   # the end of the version flags',
         new='    # (no version flags)'),
    dict(id="SLCFIX-A1 the message drops the function name", file=A, targets=TA,
         old='reinterpret(Int32, line), ": ", function_,',
         new='reinterpret(Int32, line), ": ",'),
    dict(id="SLCFIX-A2 the line printed unsigned", file=A, targets=TA,
         old='reinterpret(Int32, line)', new='line % Int64'),
    dict(id="SLCFIX-A3 no context report", file=A, targets=TA,
         old='    print_fatal_context(ld, "assert_fail")', new='    nothing'),
    dict(id="SLCFIX-A4 no process end", file=A, targets=TA,
         old='    _halt_exit!(gd, 128 + 6)', new='    nothing'),
    dict(id='SLCFIX-S1 skew does nothing', file=S, targets=TS,
         old='n.left.level == n.level',
         new='n.left.level > n.level'),
    dict(id='SLCFIX-S2 skew loses the right subtree of the new root', file=S, targets=TS,
         old='        n.left = L.right\n',
         new='        n.left = nothing\n'),
    dict(id='SLCFIX-S3 split does nothing', file=S, targets=TS,
         old='n.right.right.level == n.level',
         new='n.right.right.level > n.level'),
    dict(id='SLCFIX-S4 split does not raise the level', file=S, targets=TS,
         old='        R.level += 1\n',
         new=''),
    dict(id='SLCFIX-S5 a duplicate counted as new', file=S, targets=TS,
         old='        return (n, false)\n',
         new='        return (n, true)\n'),
    dict(id='SLCFIX-S6 contains never finds', file=S, targets=TS,
         old='            return true\n',
         new='            return false\n'),
    dict(id='SLCFIX-S7 a chunk is never full', file=S, targets=TS,
         old='c.used >= TERMNODE_CHUNK',
         new='c.used > TERMNODE_CHUNK'),
    dict(id='SLCFIX-S8 destroy keeps the root', file=S, targets=TS,
         old='    s.chunks = nothing\n    s.root = nothing\n    return nothing\nend\n\n# PORT: pl-termset.c term_set_insert',
         new='    s.chunks = nothing\n    return nothing\nend\n\n# PORT: pl-termset.c term_set_insert'),
]
