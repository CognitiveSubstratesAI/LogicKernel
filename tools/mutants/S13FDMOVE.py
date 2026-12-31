# ORIGINAL: S13FDMOVE's fault list: `set_system_IO/3` moves what the standard streams read and write (os/pl-file.c).
TARGETS = ["test/core_lang/test_s13fdmove_swipl.jl"]

MUTANTS = [
    dict(
        id="S13FDMOVE-FD1 the moved standard stream keeps Julia's duplicate", file="src/os/pl-file.jl", targets=TARGETS,
        old='    s.handle = Sjulia_io(fdio(fd, false), false)\n',
        new='    nothing\n',
    ),
    dict(
        id='S13FDMOVE-FD2 standard output does not follow', file="src/os/pl-file.jl", targets=TARGETS,
        old='            _is_Soutput(ld, out) || _std_follow(Soutput(ld)::IOSTREAM, 1)\n',
        new='',
    ),
    dict(
        id='S13FDMOVE-FD3 standard error does not follow', file="src/os/pl-file.jl", targets=TARGETS,
        old='            _is_Serror(ld, error) || _std_follow(Serror(ld)::IOSTREAM, 2)\n',
        new='',
    ),
    dict(
        id='S13FDMOVE-FD4 standard input does not follow', file="src/os/pl-file.jl", targets=TARGETS,
        old='            in === Sinput(ld) || _std_follow(Sinput(ld)::IOSTREAM, 0)\n',
        new='',
    ),
]
