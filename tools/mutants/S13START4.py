# ORIGINAL: S13START4's fault rows: the command's database is one copy of the kept state (src/gd_template.jl `process_global_data`).
_GD = "src/gd_template.jl"
_T = "test/db/test_gd_template.jl"
TARGETS = [_T]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13START4-1 the command takes a template and copies it (KILL no template made)', _GD,
      'if !haskey(reg.templates, T) && state !== nothing &&\n', 'if false &&\n'),
    m('S13START4-2 the one copy keeps the booting process\'s values (KILL the flag rows)', _GD,
      '    _init_process_values!(gd)\n', ''),
]
