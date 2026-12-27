# ORIGINAL: S13WINFILES's mutant list, no swipl-devel counterpart. NOT RUN.
"""Mutants of the parts of the five Windows files that run on every host (test/core_lang/test_s13winfiles_wb.jl), at least one a file."""

TARGETS = ["test/core_lang/test_s13winfiles_wb.jl"]
OS = "src/os/windows/pl-os-win.jl"
STREAM = "src/os/windows/pl-stream-win.jl"
UXNT = "src/os/windows/uxnt-win.jl"
NT = "src/os/windows/win32_nt.jl"
REG = "src/pl-nt-win.jl"


def m(n, what, file, old, new):
    return dict(id=f"S13WINFILES-{n} {what}", file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m(1, "/d:x is absolute (KILL the relative names)", OS,
      "        (p3 == UInt8('/') || p3 == 0x00)                    # /d:/\n", "        true\n"),
    m(2, "a share is not absolute (KILL the absolute names)", OS,
      "        (p0 == UInt8('\\\\') && p1 == UInt8('\\\\'))            # \\\\host\\share\n", "        false\n"),
    m(3, "the drive letter is one off (KILL drive 1 is a)", OS, "Char(getdrive() + Int('a') - 1)::Char", "Char(getdrive() + Int('a'))::Char"),
    m(4, "_wtempnam gets the prefix (KILL what it was given)", OS, "        rc = rc[(_xos_win_prefix_length(rc) + 1):end]\n", ""),
    m(5, "an extension without its dot (KILL the fallback name)", OS, 'esep = isempty(ext) ? "" : "."', 'esep = ""'),
    m(6, "the handle of the control function is not taken (KILL Swinhandle)", STREAM,
      "    if S_control(s, SIO_GETWINHANDLE, h) == 0\n", "    if S_control(s, SIO_GETWINHANDLE, h) == 1\n"),
    m(7, "a stream that is no socket answers 0 (KILL INVALID_SOCKET)", STREAM,
      "    return WIN32_INVALID_SOCKET                 # errno = EINVAL\n", "    return UInt(0)\n"),
    m(8, "every file number is a console (KILL win_isatty of 2)", STREAM, "    return get_console_mode(h) !== nothing\n", "    return true\n"),
    m(9, "cFileName one unit late (KILL the name)", UXNT, "const XOS_FIND_DATA_NAME = 44", "const XOS_FIND_DATA_NAME = 46"),
    m(10, "the file index halves swapped (KILL the identity)", UXNT, "(info[8], info[12], info[13])", "(info[8], info[13], info[12])"),
    m(11, "stdin and stdout swapped (KILL the startup struct)", NT, "C_NULL, s.hStdInput, s.hStdOutput, s.hStdError,", "C_NULL, s.hStdOutput, s.hStdInput, s.hStdError,"),
    m(12, "a DWORD high byte first (KILL _win32_dword)", NT, "        d |= UInt32(b[i]) << (8 * (i - 1))\n", "        d |= UInt32(b[i]) << (8 * (4 - i))\n"),
    m(13, "HKEY_USERS is another root (KILL the roots)", REG, "k === :HKEY_USERS && return HKEY_USERS", "k === :HKEY_USERS && return HKEY_LOCAL_MACHINE"),
    m(14, "a REG_DWORD read as text (KILL the data)", REG, "    type == REG_DWORD ? Int(_win32_dword(data)) : _win32_units(data, len)\n", "    _win32_units(data, len)\n"),
]
