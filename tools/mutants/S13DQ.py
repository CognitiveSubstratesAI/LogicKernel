# ORIGINAL: S13DQ's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DQ.py: the tty_* predicates (src/pl-term.jl). Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13DK.py).
# NOT RUN. Every `old` was counted once by a text count.
# TARGETS (audit D-0238): the differential of the four predicates, and the boot-image guard that reads their registration.
TARGETS = [
    "test/core_lang/test_tty_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
]
MUTANTS = [
    dict(id="S13DQ-1 a failed initTerm is tried again (KILL: the second call after no-such-term raises)",
         file="src/pl-term.jl", targets=TARGETS,
         old="t.initialised = STAT_ERROR",
         new="t.initialised = STAT_START"),
    dict(id="S13DQ-2 tgetent's 'no such terminal' passes (KILL: the no-such-term row)",
         file="src/pl-term.jl", targets=TARGETS,
         old="elseif rc != 1",
         new="elseif rc < -1"),
    dict(id="S13DQ-3 an absent number is -1 (KILL: the zz number row)",
         file="src/pl-term.jl", targets=TARGETS,
         old="n != -1 && (value = n)",
         new="value = n"),
    dict(id="S13DQ-4 an absent flag is on (KILL: the hz and zz bool rows)",
         file="src/pl-term.jl", targets=TARGETS,
         old="b != 0 ? :on : :off",
         new="b != 0 ? :on : :on"),
    dict(id="S13DQ-5 the remembered entry is used for its own type only (KILL: the co number, co foo row)",
         file="src/pl-term.jl", targets=TARGETS,
         old="found === nothing || return found",
         new="found === nothing || (found.type == type && return found)"),
    dict(id="S13DQ-6 tputs' bytes are written lower-cased (KILL: the tty_goto bytes)",
         file="src/pl-term.jl", targets=TARGETS,
         old="tputc(ld, Int(c))",
         new="tputc(ld, Int(c) | 0x20)"),
]
