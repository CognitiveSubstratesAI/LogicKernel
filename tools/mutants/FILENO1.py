# ORIGINAL: FILENO1's mutant list (audit D-0436 item 4): the three standard streams answer file_no(0/1/2) as pl-file.c:4996-5005 (Sfileno of the S__iob entries); no swipl-devel counterpart.
# tools/mutants/FILENO1.py — the mutation battery of FILENO1 (src/os/pl-file.jl `_std_stream` and `stream_file_no_prop`). Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: one mutant at a time, by hand). Format: tools/mutate_drive.py's (as CLOSESTREAM.py): `id`, `file`, `old` (EXACTLY once),
# `new`, `targets`.
# Killed by test/files/test_process_streams_swipl.jl: rows 10, 20, 30 of the first table (`'$stream_property'` file_no of the three streams) and the second table
# (rows fn01-fn12 of `_PS_FN_PROGRAM`, named in each id's KILL); the other files only read the standard streams through the code mutated here.
# TARGETS (audit D-0238): every test file that asks a standard stream for its properties or closes/reads one (CLOSESTREAM's list) plus the step's own file first.
TS = [
    "test/files/test_process_streams_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_stream_swipl.jl",
    "test/core_text/test_write_family_swipl.jl",
    "test/files/test_qlf_swipl.jl",
    "test/core_lang/test_lb5b_prompt.jl",
    "test/core_lang/test_top1_pro.jl",
    "test/core_lang/test_top1_prompt_swipl.jl",
    "test/files/test_load_swipl.jl",
]
TARGETS = TS
F = "src/os/pl-file.jl"
MUTANTS = [
    dict(id="FN-1 the standard input answers descriptor 1 (KILL rows 10, fn01, fn04)",
         file=F, targets=TS,
         old='s.fileno = if (flags & SIO_INPUT) != 0\n            0\n',
         new='s.fileno = if (flags & SIO_INPUT) != 0\n            1\n'),
    dict(id="FN-2 a standard output stream answers 1 for Serror and 2 for Soutput (KILL rows 20, 30, fn02, fn03, fn05-fn07)",
         file=F, targets=TS,
         old='            2\n        else\n            1\n        end\n        s.posbuf.lineno = 0',
         new='            1\n        else\n            2\n        end\n        s.posbuf.lineno = 0'),
    dict(id="FN-3 a file stream has no descriptor (KILL fn10, fn11, fn12)",
         file="src/os/pl-stream.jl", targets=TS,
         old="    s.fileno = S__fileno(s)\n    if s.fileno >= 0 && (flags",
         new="    s.fileno = -1\n    if s.fileno >= 0 && (flags"),
    dict(id="FN-4 file_no never answers: only a descriptor above 2 is unified (KILL rows 10, 20, 30, fn01-fn09)",
         file=F, targets=TS,
         old="    fd >= 0 && return PL_unify_integer(ld, prop, fd)\n",
         new="    fd > 2 && return PL_unify_integer(ld, prop, fd)\n"),
    dict(id="FN-5 the answer is one too high (KILL rows 10, 20, 30, fn01-fn09)",
         file=F, targets=TS,
         old="    fd >= 0 && return PL_unify_integer(ld, prop, fd)\n",
         new="    fd >= 0 && return PL_unify_integer(ld, prop, fd + 1)\n"),
    dict(id="FN-6 the static flag dropped: every stream `_std_stream` makes is a standard one (KILL test_fligap1_wb: `nofd` is -1)",
         file=F, targets=TS + ["test/core_lang/test_fligap1_wb.jl"],
         old="    if (flags & SIO_STATIC) != 0                    # S__iob0",
         new="    if true                                         # S__iob0"),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/core_lang/test_fligap1_wb.jl",
]
