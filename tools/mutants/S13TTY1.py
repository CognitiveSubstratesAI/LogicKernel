"""Mutants for S13TTY1: the start-up of the terminal (pl-os.c ResetTty, Sread_terminal; pl-file.c initIO).

Format: tools/mutate_drive.py's. NOT RUN: every KILL is an expectation read off the test rows, none observed.
"""

_OS = "src/os/pl-os.jl"
_FILE = "src/os/pl-file.jl"
_STREAM = "src/os/pl-stream.jl"
_TTY = "test/core_lang/test_refsm_tty_swipl.jl"
TARGETS = [
    _TTY,
    "test/core_lang/test_lb5b_prompt.jl",
    "test/core_lang/test_locgap1.jl",
    "test/core_lang/test_top1b_wrap_swipl.jl",
    "test/core_lang/test_trace1d.jl",
]

MUTANTS = [
    dict(id="S13TTY1-T1 initIO does not call ResetTty (KILL: the start-up rows; lb5b's fresh flag)",
         file=_FILE, targets=TARGETS,
         old="    ResetTty(ld, sin, sout, serr)\n",
         new="\n"),
    dict(id="S13TTY1-T2 S_read ignores the terminal's function block (KILL: `s_chars`, no prompt)",
         file=_STREAM, targets=TARGETS,
         old="(w = s.iofunctions)   # else",
         new="(w = nothing)   # else"),
    dict(id="S13TTY1-T3 the terminal's entry reads as a wrapped stream (KILL: `s_peek` or the no-terminal row prompts)",
         file=_FILE, targets=TARGETS,
         old="    wio.user_read || return Sread_terminal(gd, ld, s, mem, from, size)",
         new="    wio.user_read || nothing"),
    dict(id="S13TTY1-T4 ResetTty leaves the error stream's functions (KILL: the block testset)",
         file=_OS, targets=TARGETS,
         old="        serr === nothing || (serr.iofunctions = io)     # Serror->functions\n",
         new="\n"),
    dict(id="S13TTY1-T5 ResetTty makes the block at every call (KILL: the block testset, a second call)",
         file=_OS, targets=TARGETS,
         old="    if sin !== nothing && sin.iofunctions === nothing   # !GD->os.iofunctions.read\n",
         new="    if sin !== nothing   # !GD->os.iofunctions.read\n"),
]
