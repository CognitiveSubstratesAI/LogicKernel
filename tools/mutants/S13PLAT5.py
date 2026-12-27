"""S13PLAT5: the Windows and macOS arms of files.c and the code after it."""
X = 'packages/clib/files.jl'
O = 'src/os/pl-osnum.jl'
L = 'src/pl-load.jl'
T1 = 'test/core_lang/test_s13plat4_wb.jl'
T2 = 'test/files/test_filesex_swipl.jl'
T3 = 'test/core_lang/test_s13plat_osnum.jl'
T4 = 'test/db/test_loadgap1_swipl.jl'
T5 = 'test/library/test_s13gviz_wb.jl'
T6 = 'test/library/test_s13gviz_swipl.jl'
TARGETS = [T1, T2, T3, T4, T5, T6]
G = 'packages/graphviz/graphviz4pl.jl'
J = 'packages/jpl/jpl_jvm.jl'


def m(i, file, old, new, targets=(T1,)):
    return dict(id='S13PLAT5-' + i, file=file, old=old, new=new, targets=list(targets))


MUTANTS = [
    m('F1', X, '_UVSTAT_OFFSETS = (8, 96, 112, 128)', '_UVSTAT_OFFSETS = (8, 112, 96, 128)'),
    m('F2', X, '_STAT64_OFFSETS = (6, 32, 40, 48)', '_STAT64_OFFSETS = (8, 32, 40, 48)'),
    m('F3', X, ' | (Int(buf[at[1] + 2]) << 8)', ''),
    m('F4', X, 'tbuf = Int64[actime, modtime]', 'tbuf = Int64[modtime, actime]', (T1, T2)),
    m('D1', O, '(:RTLD_GLOBAL, 0x100, 0x8)', '(:RTLD_GLOBAL, 0x100, 0x4)', (T3,)),
    m('D2', O, '(:RTLD_DEEPBIND, 0x8, 0)', '(:RTLD_DEEPBIND, 0x8, 0x8)', (T3,)),
    m('D3', O, '(:RTLD_DEFAULT, 0, -2)', '(:RTLD_DEFAULT, 0, -1)', (T3,)),
    m('D4', L, 'handle == C_NULL && (handle = Ptr{Cvoid}(RTLD_DEFAULT % UInt))', 'handle == C_NULL && return C_NULL', (T4,)),
    m('G1', G, 'os_library("lib" * base * ".so.6", base, darwin, win)', 'os_library("lib" * base * ".so.6", base, darwin, false)', (T5,)),
    m('G2', G, '    os_library("lib" * base * ".so.6", base, darwin, win)', '    "lib" * base * ".so.6"', (T5,)),
    m('G3', G, "_win32_w(replace(path, '/' => '\\\\'))", "_win32_w(path)", (T5,)),
    m('G4', G, 'i = findlast(sep, fname)', 'i = findfirst(sep, fname)', (T5, T6)),
    m('L1', O, '(:LC_CTYPE, 0, 2), (:LC_NUMERIC, 1, 4)', '(:LC_CTYPE, 0, 0), (:LC_NUMERIC, 1, 4)', (T3,)),
    m('L2', O, '(:LC_ALL, 6, 0)', '(:LC_ALL, 6, 6)', (T3,)),
    m('J1', J, '    return get(ENV, "CLASSPATH", nothing)', '    return get(ENV, "CLASSPATH", "")'),
]
