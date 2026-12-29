"""S13PREP11: the temporary file's extension, prolog_to_os_filename, the readdir loop, the libraries without a Windows name."""
W = 'src/os/windows/pl-os-win.jl'
F = 'src/os/windows/pl-files-win.jl'
B = 'packages/bdb/bdb4pl.jl'
E = 'packages/libedit/libedit4pl.jl'
T1 = 'test/core_lang/test_s13prep11_wb.jl'
TARGETS = [T1]


def m(i, file, old, new, targets=(T1,)):
    return dict(id='S13PREP11-' + i, file=file, old=old, new=new, targets=list(targets))


MUTANTS = [
    m('X1', W, '(temp === nothing || isempty(ext)) && return temp', 'return temp'),
    m('X2', W, 'if ncodeunits(temp) + 1 + ncodeunits(ext) >= XOS_PATH_MAX', 'if ncodeunits(temp) + ncodeunits(ext) >= XOS_PATH_MAX'),
    m('X3', W, 'esep = isempty(ext) ? "" : "."', 'esep = "."'),
    m('F1', F, 'buf === nothing && return name_too_long(ld)\n        return PL_unify_chars(ld, os,', 'buf === nothing && return false\n        return PL_unify_chars(ld, os,'),
    m('R1', F, '    xos_closedir(w, dp)\n', ''),
    m('R2', F, 'dp === nothing && return _xos_errno(xs)', 'dp === nothing && return String[]'),
    m('B1', B, 'if win || Base.Libc.Libdl.dlopen', 'if Base.Libc.Libdl.dlopen'),
    m('L1', E, 'dlopen(lib; throw_error=false) === nothing', 'dlopen(lib; throw_error=false) !== nothing'),
]
