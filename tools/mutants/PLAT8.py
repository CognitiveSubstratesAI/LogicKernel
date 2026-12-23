# ORIGINAL: PLAT8's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PLAT8.py - the mutation battery of wrap-gcc.c's `main` (src/wrap-gcc.jl: `wrapgcc_main`, the wait-status macros, the
# process-call helpers). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and
# `equivalent=` for a mutant no test can tell from the original. Nothing was compiled or run: the verdicts are the battery's. Every `old`
# was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): `git grep -l -E "wrapgcc|_wait_w|wrap-gcc" -- test` names test/core_lang/test_plat8.jl and the manifest, which
# only analyses the signatures (it runs none of the code): the one test file below is the only one that reaches the mutated code.
# NOT MUTATED: the empty-tag guard `&& !isempty(pgo_suffix)` (part of the cut-out loop's condition: a mutant would loop for ever) and the
# `ccall(:kill, ...)` of `_wrapgcc_kill_self` (a row that ran it would end the test process; the kill is reached through the injected
# `kill_self` and its argument is pinned there).
T = ["test/core_lang/test_plat8.jl"]
TARGETS = T
W = "src/wrap-gcc.jl"


def m(i, old, new, equivalent=None):
    d = dict(id=i, file=W, targets=T, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    # the usage check and the words of the command line
    m("PLAT8-W1 usage (KILL the usage error): two words are enough",
      "    if argc < 3\n", "    if argc < 2\n"),
    m("PLAT8-W2 usage (KILL the usage error): four words are needed",
      "    if argc < 3\n", "    if argc < 4\n"),
    m("PLAT8-W3 pgo_tag is the compiler (KILL the cut: the tag is argv[2])",
      "    pgo_suffix = argv[2]\n", "    pgo_suffix = argv[3]\n"),
    m("PLAT8-W4 the compiler's line starts at the tag (KILL the spawned argv)",
      "    args = argv[3:end]\n", "    args = argv[2:end]\n"),
    m("PLAT8-W5 the usage text names no program (KILL the usage text)",
      '    err("Usage: " * argv[1] * " pgo_tag /path/to/gcc args...\\n")\n',
      '    err("Usage: " * "wrap" * " pgo_tag /path/to/gcc args...\\n")\n'),
    m("PLAT8-W6 usage returns 0 (KILL the usage exit code)",
      '/path/to/gcc args...\\n")\n        return 1\n', '/path/to/gcc args...\\n")\n        return 0\n'),
    # which word is the -o and what follows it
    m("PLAT8-W7 any word but -o starts a name (KILL which words are the -o)",
      '    elseif args[i] == "-o"\n', '    elseif args[i] != "-o"\n'),
    m("PLAT8-W8 the -o flag is never cleared (KILL: only the word after -o is the name)",
      "            dash_o = false\n            outfile = args[i]\n", "            dash_o = true\n            outfile = args[i]\n"),
    m("PLAT8-W9 the compiler gets the name asked for, not the temporary one (KILL the spawned argv)",
      "            args[i] = tempfile\n", "            args[i] = outfile\n"),
    m("PLAT8-W10 the temporary name is not made from the name (KILL the cut: the name is the base)",
      "            tempfile = outfile\n", '            tempfile = "tmp"\n'),
    # the cut of the tag out of the name
    m("PLAT8-W11 the cut keeps the character before the tag's first byte (KILL the cut: its start)",
      "tempfile[1:prevind(tempfile, first(tagloc))] *", "tempfile[1:first(tagloc)] *"),
    m("PLAT8-W12 the cut keeps the tag's last character (KILL the cut: its end)",
      "tempfile[nextind(tempfile, last(tagloc)):end]\n", "tempfile[last(tagloc):end]\n"),
    m("PLAT8-W13 the cut is made once (KILL the repeat until none is left)",
      "                tagloc = findfirst(pgo_suffix, tempfile)\n            end\n",
      "                tagloc = nothing\n            end\n"),
    m("PLAT8-W14 the tag is looked for in the compiler's name (KILL the text searched)",
      "            tagloc = findfirst(pgo_suffix, tempfile)\n            while",
      "            tagloc = findfirst(pgo_suffix, args[1])\n            while"),
    # the rename, on status 0 with a -o
    m("PLAT8-W15 a status other than 0 renames (KILL the rename only on status 0)",
      "    if status == 0 && tempfile !== nothing", "    if status != 0 && tempfile !== nothing"),
    m("PLAT8-W16 a command line with a -o is never renamed (KILL the rename after -o)",
      "    if status == 0 && tempfile !== nothing", "    if status == 0 && tempfile === nothing"),
    m("PLAT8-W17 outfile and tempfile are set together (EQUIVALENT: the outfile check is a type guard)",
      "tempfile !== nothing && outfile !== nothing    # (", "tempfile !== nothing    # (",
      equivalent="src/wrap-gcc.jl: `outfile` and `tempfile` are assigned in the same branch of the loop (the line `outfile = args[i]` and the line "
                 "`tempfile = outfile`), so `tempfile !== nothing` already implies `outfile !== nothing`; the check is for type inference only"),
    m("PLAT8-W18 the rename is made the wrong way round (KILL the rename's arguments)",
      "rename_file(tempfile, outfile)", "rename_file(outfile, tempfile)"),
    m("PLAT8-W19 a rename that worked is an error (KILL the failure test)",
      "        if failure !== nothing\n", "        if failure === nothing\n"),
    m("PLAT8-W20 a failed rename exits 0 (KILL the exit code of a failed rename)",
      "failed: \" * failure *\n                \"\\n\"\n            )\n            return 1\n", "failed: \" * failure *\n                \"\\n\"\n            )\n            return 0\n"),
    m("PLAT8-W21 the failed-rename message says moved (KILL its text)",
      '"ERROR: moving "', '"ERROR: moved "'),
    m("PLAT8-W22 the failed-rename message names the names the wrong way round (KILL its text)",
      'tempfile * " to " * outfile * " failed: "', 'outfile * " to " * tempfile * " failed: "'),
    m("PLAT8-W23 a rename that worked exits 1 (KILL the success code)",
      "        return 0\n    end\n    if _wait_wifexited(status)", "        return 1\n    end\n    if _wait_wifexited(status)"),
    # the exit code and the signal
    m("PLAT8-W24 an exited compiler is not an exit (KILL the exit-code path)",
      "    if _wait_wifexited(status)\n", "    if !_wait_wifexited(status)\n"),
    m("PLAT8-W25 the exit code is the raw status (KILL WEXITSTATUS's use)",
      "        return _wait_wexitstatus(status)\n", "        return status\n"),
    m("PLAT8-W26 a signalled compiler is not re-sent (KILL the signal path)",
      "    if _wait_wifsignaled(status)\n", "    if !_wait_wifsignaled(status)\n"),
    m("PLAT8-W27 the signal sent is the exit code (KILL the signal's number)",
      "        kill_self(_wait_wtermsig(status))\n", "        kill_self(_wait_wexitstatus(status))\n"),
    m("PLAT8-W28 the fall-through answers 0 (KILL the -1 of an odd status)",
      "    return -1\nend\n\n# ORIGINAL (PLAT8): the program's entry", "    return 0\nend\n\n# ORIGINAL (PLAT8): the program's entry"),
    m("PLAT8-W29 the program's entry writes its usage to nowhere (KILL the real standard error)",
      "_wrapgcc_spawn_wait, _wrapgcc_rename, _wrapgcc_kill_self, _wrapgcc_err\n    )",
      "_wrapgcc_spawn_wait, _wrapgcc_rename, _wrapgcc_kill_self, t -> nothing)"),
    m("PLAT8-W30 the program's entry runs no compiler (KILL the real compiler call)",
      "wrapgcc_main(\n        argv, _wrapgcc_spawn_wait, _wrapgcc_rename,", "wrapgcc_main(\n        argv, a -> 0, _wrapgcc_rename,"),
    # the wait-status macros
    m("PLAT8-M1 WIFEXITED tests for a non-zero signal part (KILL the macro)",
      "    return (status & 0x7f) == 0\n", "    return (status & 0x7f) != 0\n"),
    m("PLAT8-M2 WIFEXITED looks at six bits (KILL the macro: the mask)",
      "    return (status & 0x7f) == 0\n", "    return (status & 0x7e) == 0\n"),
    m("PLAT8-M3 WEXITSTATUS reads the wrong bits (KILL the macro: the mask)",
      "(status & 0xff00) >> 8", "(status & 0x0ff0) >> 8"),
    m("PLAT8-M4 WEXITSTATUS shifts seven bits (KILL the macro: the shift)",
      "(status & 0xff00) >> 8", "(status & 0xff00) >> 7"),
    m("PLAT8-M5 WIFSIGNALED counts signal 0 (KILL the macro: its lower bound)",
      "    return sig >= 1 && sig <= 0x7e\n", "    return sig >= 0 && sig <= 0x7e\n"),
    m("PLAT8-M6 WIFSIGNALED counts the stopped marker (KILL the macro: its upper bound)",
      "    return sig >= 1 && sig <= 0x7e\n", "    return sig >= 1 && sig <= 0x7f\n"),
    m("PLAT8-M7 WIFSIGNALED reads eight bits (KILL the macro: the core-dump bit)",
      "    sig = status & 0x7f\n", "    sig = status & 0xff\n"),
    m("PLAT8-M8 WTERMSIG reads eight bits (KILL the macro: the mask)",
      "    return status & 0x7f\n", "    return status & 0xff\n"),
    # the process-call helpers
    m("PLAT8-P1 a program's exit code lands in the low byte (KILL the wait status's layout)",
      "    return (Int(p.exitcode) & 0xff) << 8\n", "    return (Int(p.exitcode) & 0xff) << 7\n"),
    m("PLAT8-P2 a signalled program answers its exit code (KILL the signal branch)",
      "    if p.termsignal != 0\n", "    if p.termsignal == 0\n"),
    m("PLAT8-P3 a program that cannot be started answers 127 unshifted (KILL the shell's status)",
      "        return 127 << 8\n", "        return 127\n"),
    m("PLAT8-P4 the rename's failure text is of the next error number (KILL the strerror)",
      "Libc.strerror(-e.code)", "Libc.strerror(-e.code + 1)"),
    m("PLAT8-P5 the rename reports success when it fails (KILL the failure path)",
      "            return Libc.strerror(-e.code)\n", "            return nothing\n"),
    m("PLAT8-P6 the error text goes to the standard output (KILL the stream)",
      "    print(_std_io(Base.stderr, 2), text)\n",
      "    print(_std_io(Base.stdout, 1), text)\n"),
]
