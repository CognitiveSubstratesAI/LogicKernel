"""S13PLAT: the numbers of macOS, and the Windows arm of clib's process.c."""
N = 'src/os/pl-osnum.jl'
P = 'packages/clib/process-win.jl'
G = 'src/pl-global.jl'
E = 'packages/libedit/libedit4pl-win.jl'
K = 'packages/clib/nonblockio-win.jl'
S = 'src/pl-setup.jl'
T1 = 'test/core_lang/test_s13plat_osnum.jl'
T2 = 'test/library/test_s13plat_process.jl'
# the numbers' Linux column is also read by the loader's constants and by the signal and clock rows
T3 = 'test/core_lang/test_s13plat4_wb.jl'
T4 = 'test/db/test_loadgap1_swipl.jl'
TARGETS = [T1, T2, T3, T4]


def m(i, file, old, new, *targets):
    return dict(id='S13PLAT-' + i, file=file, old=old, new=new, targets=list(targets))


MUTANTS = [
    m('N1', N, '(:EAGAIN, 11, 35)', '(:EAGAIN, 11, 11)', T1, T3),
    m('N2', N, '(:SOL_SOCKET, 1, 0xffff)', '(:SOL_SOCKET, 1, 1)', T1),
    m('N3', N, '0x40087468', '0x40047468', T1),
    m('N4', N, 'return darwin ? row.macos : row.linux', 'return darwin ? row.linux : row.macos', T1, T3, T4),
    m('N5', N, 'n === nothing && error(', 'n === nothing && return 0; false && error(', T1),
    m('N6', N, 'addr[1] = bsd ? len % UInt8', 'addr[1] = bsd ? 0x00', T1),
    m('N7', N, 'Int64(type) << 32', 'Int64(type)', T1),
    m('N8', N, 'bsd ? Int(addr[2])', 'bsd ? Int(addr[1])', T1),
    m('G1', G, 'c_cc::NTuple{20, UInt8}', 'c_cc::NTuple{32, UInt8}', T1),
    m('S1', S, '("usr1", 30), ("usr2", 31)', '("usr1", 30), ("usr2", 30)', T1, T3),
    m('P1', P, 'fill(bsl, 2 * bs))', 'fill(bsl, bs))', T2),
    m('P2', P, 'fill(bsl, 2 * bs + 1)', 'fill(bsl, 2 * bs)', T2),
    m('P3', P, 'len == 0 || any(', 'any(', T2),
    m('P4', P, 'batch && _wchr("&|<>^()", c)', '_wchr("&|<>^()", c)', T2),
    m('P5', P, 'n > 4 || return false', 'n > 3 || return false', T2),
    m('P6', P, 'c -> _wchr("\\"%!\\r\\n", c)', 'c -> _wchr("\\"%\\r\\n", c)', T2),
    m('P7', P, 'isempty(env) && push!(b, 0x0000)', '', T2),
    m('P8', P, 'const JOB_LIMIT_FLAGS_OFFSET = 16', 'const JOB_LIMIT_FLAGS_OFFSET = 8', T2),
    m('P9', P, '(info.detached || info.window === true)', '(info.detached || info.window === false)', T2),
    m('P10', P, 'popat!(win_processes, k)', 'win_processes[k]', T2),
    m('K1', K, '(10061, "', '(10060, "', T2),
    m('K2', K, 'bit == 0x04 || (known', '(known', T2),
    m('E1', E, 'b === nothing && return true', 'b === nothing && return false', T2),
    m('E2', E, '(at + 5):(at + 8)', '(at + 1):(at + 4)', T2),
    m('E3', E, '        w.flush_console_input(h)\n', '', T2),
    m('E4', E, 'w.sleep(min(wait, 10))', 'w.sleep(10)', T2),
    m('E5', E, 'avail === nothing || avail > 0', 'avail !== nothing && avail > 0', T2),
]
