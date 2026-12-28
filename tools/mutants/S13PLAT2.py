"""S13PLAT2: the rest of the Windows and macOS arms of the core and the packages."""
N = 'src/os/pl-osnum.jl'
B = 'packages/clib/nonblockio.jl'
K = 'packages/clib/nonblockio-win.jl'
E = 'packages/libedit/libedit4pl-win.jl'
T1 = 'test/core_lang/test_s13plat_osnum.jl'
T2 = 'test/library/test_s13plat_process.jl'
T3 = 'test/library/test_s13sslt_wb.jl'
C = 'packages/ssl/ssl4pl.jl'
R = 'src/os/windows/pl-thread-win.jl'
TARGETS = [T1, T2, T3]


def m(i, file, old, new, target):
    return dict(id='S13PLAT2-' + i, file=file, old=old, new=new, targets=[target])


MUTANTS = [
    m('N1', N, '(:AF_INET6, 23)', '(:AF_INET6, 10)', T1),
    m('N2', N, 'row.name === name && return row.win', 'row.name === name && return nothing', T1),
    m('B1', B, 'Expr(:., "ws2_32", QuoteNode(', 'Expr(:., "ws2", QuoteNode(', T2),
    m('B2', B, '8 => :eai_noname', '8 => :eai_service', T2),
    m('K1', K, '(10061, :wsaeconnrefused)', '(10060, :wsaeconnrefused)', T2),
    m('K2', K, 'if error == 10004 || error == 10035', 'if error == 10004', T2),
    m('K3', K, '(op == F_SETFL && arg == O_NONBLOCK) || return -1', 'op == F_SETFL || return -1', T2),
    m('K4', K, '((4, 0x10), (3, 0x08), (0, 0x01), (1, 0x02))', '((4, 0x10), (3, 0x08), (0, 0x01))', T2),
    m('K5', K, 'index == Int(typemax(UInt32))', 'index == -1', T2),
    m('K6', K, '                Libc.errno(EPLEXCEPTION)\n', '', T2),
    m('K7', K, 'nbio_error(ld, Int(events[nth + 2]))', 'nothing', T2),
    m('E1', E, '    w.get_overlapped_result(hPipe, ov, true)  ', '    nothing  ', T2),
    m('E2', E, 'if msg == EL_WM_QUIT', 'if false', T2),
    m('E3', E, 'return if w.last_error() == EL_ERROR_BROKEN_PIPE', 'return if false', T2),
    m('E4', E, '        w.close_overlapped(ov)', '        nothing', T2),
    m('E5', E, '(0xdc00 | (c & 0x3ff))', '(0xdc00 | (c & 0x1ff))', T2),
    m('E6', E, '        more -= bytes\n', '        more -= 1\n', T2),
    m('E7', E, ' && !is_modifier_key(u16(10))', '', T2),
    m('E8', E, 'w.get_file_type(hIn) == EL_FILE_TYPE_PIPE &&', 'false &&', T2),
    m('E9', E, 'size[1] > 0 && size[2] > 0', 'true', T2),
    m('E10', E, 'err == EL_ERROR_BROKEN_PIPE && return PIPE_READ_EOF', '', T2),
    m('C1', C, "    certs === nothing && return (-1, true)\n", "    certs === nothing && return (0, true)\n", T3),
    m('C2', C, "        if x509 == C_NULL\n            ccall((:ERR_clear_error, libcrypto), Cvoid, ())\n", "        if x509 == C_NULL\n", T3),
    m('C3', C, 'cert == C_NULL || sk_push(system_certs, cert) ||\n            return', 'cert == C_NULL ||\n            return', T3),
    m('N3', N, '(word_size == 64 ? "-3-x64" : "-3")', '"-3-x64"', T1),
    m('R1', R, '0x0400 + 4201', '0x0400 + 4200', T1),
    m('R2', R, 'info.has_tid && info.tid == id || continue', '', T1),
    m('R3', R, '    raiseSignal(found::PL_local_data{T}, sig)\n', '', T1),
    m('R4', R, 'Float64(hi) * (4294967296.0', 'Float64(hi) * (4294967295.0', T1),
]
