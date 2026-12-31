#!/usr/bin/env python3
# tools/mutants/S13START2.py - the booted database kept in the package image and taken over at a start (src/gd_template.jl,
# src/pl-setup.jl `_init_process_values!`). NOT RUN (edit-only).
G = "test/db/test_gd_template.jl"
TARGETS = [G]
F = "src/gd_template.jl"


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13START2-1 a state of another home is taken (KILL the other home)', F,
      '    state.home == home || return false\n', ''),
    m('S13START2-2 a changed modification time passes (KILL the changed file)', F,
      'isfile(path) && mtime(path) == time && filesize(path) == size',
      'isfile(path) && filesize(path) == size'),
    m('S13START2-3 a changed size passes (KILL the changed file)', F,
      'isfile(path) && mtime(path) == time && filesize(path) == size',
      'isfile(path) && mtime(path) == time'),
    m('S13START2-4 the state stays in the registry after it was taken (KILL taken only once)', F,
      '    delete!(_GD_TEMPLATES.states, T)                        # taken: `_init_process_values!` changes it in place\n', ''),
    m('S13START2-5 the pid of the booting process stays (KILL the flag rows)', "src/pl-setup.jl",
      '    setPrologFlag(gd, "pid", FT_INTEGER | FF_READONLY, Int(Libc.getpid()))\n    setTmpDirPrologFlag(gd)\n    setTZPrologFlag(gd)\n    setOSPrologFlags(gd)                                    # cpu_count\n',
      '    setTmpDirPrologFlag(gd)\n    setTZPrologFlag(gd)\n    setOSPrologFlags(gd)                                    # cpu_count\n'),
]
