"""S13PLAT7: pl-apple.c, the drive letter of catalog.c and the last rows of the platform table."""
A = 'src/os/pl-apple.jl'
G = 'packages/sgml/catalog.jl'
T1 = 'test/core_lang/test_s13plat7_wb.jl'
TARGETS = [T1]


def m(i, file, old, new, targets=(T1,)):
    return dict(id='S13PLAT7-' + i, file=file, old=old, new=new, targets=list(targets))


MUTANTS = [
    m('A1', A, 'const kCFStringEncodingUTF8 = 0x08000100', 'const kCFStringEncodingUTF8 = 0x00000100'),
    m('A2', A, 'encoding)) + 1\n', 'encoding))\n'),
    m('A3', A, '        w.release(currentLocale)\n', ''),
    m('A4', A, 'encoding) ? buffer : nothing', 'encoding) ? buffer : buffer'),
    m('G1', G, 'sgml_at(name, 2) == UInt32(\':\'))', 'sgml_at(name, 2) != 0)'),
    m('G2', G, '(win && _sgml_iswalpha(sgml_at(name, 1))', '(win && sgml_at(name, 1) != 0'),
]
