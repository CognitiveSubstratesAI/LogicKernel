"""S13PLAT4: the pure functions of the Windows and macOS arms of the core."""
F = 'src/os/pl-prologflag.jl'
W = 'src/os/windows/win32_nt.jl'
H = 'src/pl-thread.jl'
C = 'src/os/pl-cstack.jl'
S = 'src/pl-setup.jl'
N = 'src/os/pl-osnum.jl'
I = 'src/pl-init.jl'
P = 'src/pl-prof.jl'
T1 = 'test/core_lang/test_s13plat4_wb.jl'
T2 = 'test/core_lang/test_cstack1.jl'
T3 = 'test/core_lang/test_prolog_flag_swipl.jl'
T4 = 'test/core_lang/test_init12_swipl.jl'
TARGETS = [T1, T2, T3, T4]


def m(i, file, old, new, targets=(T1,)):
    return dict(id='S13PLAT4-' + i, file=file, old=old, new=new, targets=list(targets))


MUTANTS = [
    m('A1', F, 'cpu === :aarch64 && return "arm64-win64"', 'cpu === :x86_64 && return "arm64-win64"'),
    m('A2', F, 'cpu === :x86_64 ? "x64-win64" : "i386-win32"', '"x64-win64"'),
    m('A3', F, 'kernel === :Darwin && cpu === :aarch64 && return', 'cpu === :aarch64 && return'),
    m('A4', F, '    elseif kernel === :Darwin\n        "macho"\n', '    elseif kernel === :Darwin\n        "elf"\n'),
    m('A5', F, '"macho"\n    else\n        "elf"\n', '"macho"\n    else\n        "unknown"\n', (T1, T3)),
    m('Z1', W, 'return 60 * (long(0)', 'return (long(0)'),
    m('Z2', W, 'month == 0x00 ? 0 : long(84)', 'long(84)'),
    m('Z3', W, 'month == 0x00 ? 0 : long(84)', '0'),
    m('Z4', W, 'month = tzi[71] | tzi[72]', 'month = tzi[72]'),
    m('H1', H, 'which == CPU_SYSTEM ? info[3] + info[4] / 1.0e6 : info[1]', 'which == CPU_USER ? info[3] + info[4] / 1.0e6 : info[1]'),
    m('H2', H, 'info[1] + info[2] / 1.0e6', 'info[1] + info[2] / 1.0e9'),
    m('C1', C, '"\\" --fullPath 0x", string(offset; base=16)', '"\\" --fullPath ", string(offset; base=16)'),
    m('C2', C, 'darwin ? `atos -o $fname --fullPath` : `addr2line -fe $fname`', '`addr2line -fe $fname`'),
    m('C3', C, '    @static Sys.isapple() && return read_addr2line(Val(:atos), fd, size)\n    return read_addr2line(fd, size)',
      '    return read_addr2line(Val(:atos), fd, size)', (T1, T2)),
    m('S1', S, '("int", 2), ("ill", 4), ("abrt", 22)', '("int", 2), ("ill", 4), ("abrt", 6)'),
    m('S2', S, '::os_signals_t, sig::Int)::Nothing\n    @atomic os.arrived |= UInt64(1) << (sig - 1)',
      '::os_signals_t, sig::Int)::Nothing\n    @atomic os.arrived |= UInt64(1) << sig'),
    m('S3', S, '::os_signals_t, sig::Int)::Nothing\n    @atomic os.arrived |= UInt64(1) << (sig - 1)\n    notify(os.wake)',
      '::os_signals_t, sig::Int)::Nothing\n    @atomic os.arrived |= UInt64(1) << (sig - 1)'),
    m('N1', N, '(:SIGCHLD, 17, 20)', '(:SIGCHLD, 17, 17)'),
    m('I1', I, 'return (stack_limit=1 << 30, table_space=1 << 30)', 'return (stack_limit=1 << 30, table_space=1 << 29)', (T1, T4)),
    m('P1', P, 'rate > best && (best = rate)', 'best = rate'),
    m('P2', P, 'best > 0.1 && best < 100.0', 'best > 0.1'),
    m('P3', P, 'best > 0.1 && best < 100.0', 'best > 0.0 && best < 100.0'),
    m('P4', P, 'c0 === nothing && break', 'c0 === nothing && continue'),
    m('P5', P, 'while ns1 - ns0 < 1000000                       # 1 ms', 'while false'),
    m('P6', P, 'st.cycles_ok == 1 ? "used" : "rejected"', 'st.cycles_ok == 0 ? "used" : "rejected"'),
    m('N2', N, '(:CLOCK_MONOTONIC, 1, 6)', '(:CLOCK_MONOTONIC, 1, 1)'),
]
