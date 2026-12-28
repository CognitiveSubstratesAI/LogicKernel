"""S13PLAT8: the drives and hosts of canonicaliseFileName, okToExec with extensions, libuv's errors, the library names."""
W = 'src/os/windows/pl-os-win.jl'
F = 'src/os/windows/pl-files-win.jl'
O = 'src/os/pl-os.jl'
N = 'src/os/pl-osnum.jl'
C = 'packages/clib/crypt.jl'
P = 'packages/swipy/janus.jl'
T1 = 'test/core_lang/test_s13plat8_wb.jl'
T2 = 'test/library/test_s13gviz_wb.jl'
TARGETS = [T1, T2]


def m(i, file, old, new, targets=(T1,)):
    return dict(id='S13PLAT8-' + i, file=file, old=old, new=new, targets=list(targets))


MUTANTS = [
    m('D1', W, "_cfn_at(buf, 2) == slash || insert!(buf, 3, slash)", "true || insert!(buf, 3, slash)"),
    m('D2', W, "        buf[2] = UInt8(':')\n", ""),
    m('D3', W, "        return (3, 3, 3)\n", "        return (2, 2, 2)\n"),
    m('H1', W, "_cfn_at(buf, s) in (UInt8('-'), UInt8('.'))", "_cfn_at(buf, s) in (UInt8('.'),)"),
    m('H2', W, "    return _cfn_at(buf, s) == slash ? s + 1 : inp\n", "    return s + 1\n"),
    m('O1', O, "inp, out, start = win ? _cfn_drive!(buf) : (0, 0, 0)", "inp, out, start = _cfn_drive!(buf)"),
    m('E1', F, "return exists(s)::Bool ? s : nothing", "return s"),
    m('E2', F, 'extensions = (".exe", ".com", ".bat", ".cmd")', 'extensions = (".exe", ".com", ".cmd", ".bat")'),
    m('L1', N, 's"-\\1.dll"', 's".dll"', (T1, T2)),
    m('C1', C, '["libc.dylib"]', '["libcrypt.dylib"]'),
    m('P1', P, '    if win\n        "python312.dll"\n', '    if win\n        "python3.12.dll"\n'),
]
