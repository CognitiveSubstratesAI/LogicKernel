"""S13PLAT6: the locale numbers and the `setlocale` branch of pl-locale.c, and the rest of the platform table's rows."""
O = 'src/os/pl-osnum.jl'
C = 'src/os/pl-locale.jl'
T1 = 'test/core_lang/test_s13plat_osnum.jl'
T2 = 'test/core_text/test_locale_leaf.jl'
T3 = 'test/core_lang/test_lb7_swipl.jl'
T4 = 'test/core_lang/test_thra24_swipl.jl'
T5 = 'test/core_lang/test_s13plat6_wb.jl'
TARGETS = [T1, T2, T3, T4, T5]
W = 'src/os/windows/pl-stream-win.jl'
I = 'src/pl-init.jl'
H = 'src/pl-thread.jl'


def m(i, file, old, new, targets=(T1,)):
    return dict(id='S13PLAT6-' + i, file=file, old=old, new=new, targets=list(targets))


MUTANTS = [
    m('L1', O, '(:LC_CTYPE_MASK, 1 << 0, 1 << 1)', '(:LC_CTYPE_MASK, 1 << 0, 1 << 2)'),
    m('L2', O, '(:LC_NUMERIC_MASK, 1 << 1, 1 << 4)', '(:LC_NUMERIC_MASK, 1 << 1, 1 << 1)'),
    m('L3', C, 'old === nothing || _libc_setlocale(LC_NUMERIC, old)', 'old === nothing || nothing', (T2,)),
    m('L4', C, 'new === nothing && return (false, e)', 'new === nothing && return (true, e)', (T2,)),
    m('H1', H, 'e.thread_info.tid = Sys.islinux() ? -1 : 0', 'e.thread_info.tid = e.thread_info.tid', (T4,)),
    m('I1', I, 'o.win_app = true', 'o.win_app = false', (T3,)),
    m('I2', I, 'string("environment %", PLHOMEVAR_1, "% or %", PLHOMEVAR_2, "%")', 'string("environment %", PLHOMEVAR_1, " or %", PLHOMEVAR_2)', (T3,)),
    m('I3', I, 'last => last * "    --win-app', 'last => "    --win-app', (T3,)),
    m('W1', W, 'const WIN32_POLLIN = Int16(0x0300)', 'const WIN32_POLLIN = Int16(0x0001)', (T5,)),
    m('W2', W, '(s.flags & SIO_INPUT) != 0 ? WIN32_POLLIN : WIN32_POLLOUT', '(s.flags & SIO_INPUT) == 0 ? WIN32_POLLIN : WIN32_POLLOUT', (T5,)),
    m('W3', W, 'wrlock && (flags |= WIN32_LOCKFILE_EXCLUSIVE_LOCK)', 'wrlock || (flags |= WIN32_LOCKFILE_EXCLUSIVE_LOCK)', (T5,)),
    m('W4', W, 'return wait ? Int(Base.Libc.EACCES) : Int(Base.Libc.EAGAIN)', 'return wait ? Int(Base.Libc.EAGAIN) : Int(Base.Libc.EACCES)', (T5,)),
    m('W5', W, 'if fd == WIN32_INVALID_SOCKET', 'if fd == 0', (T5,)),
    m('O1', O, 'Symbol("_", call.args[1]::Symbol)', 'call.args[1]::Symbol', (T5,)),
]
