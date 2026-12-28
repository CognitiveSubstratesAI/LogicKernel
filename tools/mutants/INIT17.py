# ORIGINAL: INIT17's mutant list — the terminal functions of pl-os.c (src/os/pl-os.jl); no swipl-devel counterpart.
# tools/mutants/INIT17.py — the mutation battery of INIT17, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT16.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_init17_swipl.jl EXPECTED to kill the mutant (state: evidence/INIT17/handoff.md).
# Every `old` was checked (python3 -I text count) to occur EXACTLY once in its source file, ids unique, new != old, the TARGETS files present with @test.
# The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (audit D-0238): grep of src/, test/, tools/ for the function names of the step: only test/core_lang/test_init17_swipl.jl calls them
# (test_lb7_swipl.jl reaches it through vsysError's interactive arm (S13START1); test_top1_prompt_swipl.jl names `ResetTty` in a comment only).
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * save_ctty without `_c_isatty`: `ttyname_r` of a non-terminal fails (ENOTTY), so `ok` is false at the next line all the same.
#   * save_ctty without `cs.fd >= 0`: `isatty(-1)` is false.
#   * restore_ctty's `open` without O_CLOEXEC: `dup2` does not carry the flag, `F_SETFD` sets it afterwards.
#   * a second `adopt_ctty` with the test `tcgetsid != getsid` true: `setsid` fails for a session leader (EPERM), so no `ioctl` follows.
#   * TCSANOW as TCSADRAIN, O_RDWR as O_RDONLY: a pty without pending output; `tcsetattr`/`ioctl` do not need a writable descriptor.
#   * SetTtyState's warning branch (`!tty.warned`, the message): no failure outside the four silent errnos can be made on Linux (named in the test header).
#   * SetTtyState's EIO and ENXIO entries: the closed-master case answers EIO or ENOTTY by the kernel's version, ENXIO is not made.
INIT17T = "test/core_lang/test_init17_swipl.jl"
TARGETS = [INIT17T]
T = [INIT17T]
OS = "src/os/pl-os.jl"
GLOBAL = "src/pl-global.jl"


def m(id, old, new, targets=T, file=OS):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- Termios, TtyGlobals ----
    m("INIT17-T1 c_line is four bytes (KILL 'Termios and TtyGlobals': sizeof, fieldoffset)",
      "    c_line::UInt8\n", "    c_line::UInt32\n", file=GLOBAL),
    m("INIT17-T2 TtyGlobals starts with descriptor 0 (KILL 'Termios and TtyGlobals': fileno == -1)",
      "TtyGlobals() = TtyGlobals(ttybuf(), false, -1, false)", "TtyGlobals() = TtyGlobals(ttybuf(), false, 0, false)", file=GLOBAL),
    # ---- GetTtyState ----
    m("INIT17-B1 GetTtyState does not zero the record (KILL 'GetTtyState': tio2 == Termios())",
      "    tio[] = Termios()                               # memset(tio, 0, sizeof(*tio))\n", "    nothing\n"),
    m("INIT17-B2 GetTtyState fails on success (KILL 'GetTtyState': === true)",
      "    _c_tcgetattr(fd, tio) != 0 && return false", "    _c_tcgetattr(fd, tio) == 0 && return false"),
    m("INIT17-B3 GetTtyState answers true on failure (KILL 'GetTtyState': /dev/null === false)",
      "    _c_tcgetattr(fd, tio) != 0 && return false", "    _c_tcgetattr(fd, tio) != 0 && return true"),
    # ---- SetTtyState ----
    m("INIT17-C1 SetTtyState warns for ENOTTY (KILL 'SetTtyState': /dev/null, warned === false)",
      "errnum == ENXIO || errnum == ENOTTY", "errnum == ENXIO"),
    m("INIT17-C2 SetTtyState warns for EBADF (KILL 'SetTtyState': descriptor -1, warned === false)",
      "errnum == EIO || errnum == EBADF || ", "errnum == EIO || "),
    m("INIT17-C3 SetTtyState answers true after a silent failure (KILL 'SetTtyState': descriptor -1 === false)",
      "            return false\n        end\n        if !tty.warned", "            return true\n        end\n        if !tty.warned"),
    m("INIT17-C4 SetTtyState takes success for failure (KILL 'SetTtyState': === true, the settings change)",
      "if _c_tcsetattr(fd, Ref(tio)) != 0", "if _c_tcsetattr(fd, Ref(tio)) == 0"),
    m("INIT17-C5 SetTtyState records modified inverted (KILL 'SetTtyState': modified === true after noecho)",
      "tty.modified = tty.tab.state != tio", "tty.modified = tty.tab.state == tio"),
    m("INIT17-C6 SetTtyState tracks any descriptor (KILL 'SetTtyState': the other descriptor)",
      "    if fd == tty.fileno && tty.tab.state !== nothing", "    if tty.tab.state !== nothing"),
    m("INIT17-C7 SetTtyState tracks without a saved state (KILL 'SetTtyState': tab === nothing)",
      "    if fd == tty.fileno && tty.tab.state !== nothing", "    if fd == tty.fileno"),
    m("INIT17-C8 SetTtyState answers false on success (KILL 'SetTtyState': === true)",
      "    return true\nend\n\n# PORT: pl-os.c adopt_ctty", "    return false\nend\n\n# PORT: pl-os.c adopt_ctty"),
    # ---- adopt_ctty ----
    m("INIT17-D1 adopt_ctty does not ask isatty (KILL 'adopt_ctty': the child on /dev/null: sid1 == pid)",
      "if _c_isatty(0) && _c_tcgetsid(0) != _c_getsid(0)", "if _c_tcgetsid(0) != _c_getsid(0)"),
    m("INIT17-D2 adopt_ctty adopts a terminal of our session (KILL 'adopt_ctty': the child on a pty: sid1 == pid)",
      "if _c_isatty(0) && _c_tcgetsid(0) != _c_getsid(0)", "if _c_isatty(0) && _c_tcgetsid(0) == _c_getsid(0)"),
    m("INIT17-D3 adopt_ctty does not start a session (KILL 'adopt_ctty': sid1 == pid, post == pid)",
      "        if _c_setsid() != -1\n", "        if true\n"),
    m("INIT17-D4 adopt_ctty does not take the terminal (KILL 'adopt_ctty': post == pid)",
      "            _c_ioctl(0, TIOCSCTTY, 0)", "            nothing"),
    m("INIT17-D5 TIOCSCTTY is TIOCGPGRP (KILL 'adopt_ctty': post == pid)",
      "const TIOCSCTTY = Culong(os_number_ex(:TIOCSCTTY))", "const TIOCSCTTY = Culong(os_number_ex(:TIOCSCTTY) + 1)"),
    # ---- dup_cloexec ----
    m("INIT17-E1 dup_cloexec makes a plain duplicate (KILL 'dup_cloexec': FD_CLOEXEC; 'save_ctty')",
      "_c_fcntl(fd, F_DUPFD_CLOEXEC, 0)", "_c_fcntl(fd, Cint(0), 0)"),
    # ---- save_ctty ----
    m("INIT17-F1 save_ctty takes our own session's terminals (KILL 'save_ctty': valid; the child's st[1].valid === false)",
      "_c_tcgetsid(cs.fd) != _c_getsid(0)", "_c_tcgetsid(cs.fd) == _c_getsid(0)"),
    m("INIT17-F2 save_ctty takes a terminal of our own session as valid (KILL 'adopt_ctty': the child's st[1].valid)",
      "ok = cs.fd >= 0 && _c_isatty(cs.fd) && _c_tcgetsid(cs.fd) != _c_getsid(0)", "ok = cs.fd >= 0 && _c_isatty(cs.fd)"),
    m("INIT17-F3 save_ctty refuses a name it got (KILL 'save_ctty': valid)",
      "ok = _c_ttyname_r(cs.fd, buf) == 0", "ok = _c_ttyname_r(cs.fd, buf) != 0"),
    m("INIT17-F4 save_ctty keeps the NUL of the name (KILL 'save_ctty': name == name1)",
      "(findfirst(==(0x00), buf)::Int - 1)", "(findfirst(==(0x00), buf)::Int)"),
    m("INIT17-F5 save_ctty refuses settings it got (KILL 'save_ctty': valid)",
      "ok = _c_tcgetattr(cs.fd, t) == 0", "ok = _c_tcgetattr(cs.fd, t) != 0"),
    m("INIT17-F6 save_ctty keeps no settings (KILL 'save_ctty': tio == attr)",
      "ok && (cs.tio = t[])", "ok && (cs.tio = Termios())"),
    m("INIT17-F7 save_ctty keeps no duplicate (KILL 'save_ctty': dup != fd)",
      "            cs.dup = dup_cloexec(cs.fd)\n", "            cs.dup = cs.fd\n"),
    m("INIT17-F8 save_ctty starts with dup 0 (KILL 'save_ctty': st[2].dup == -1)",
      "        cs.dup = -1\n", "        cs.dup = 0\n"),
    m("INIT17-F9 save_ctty marks every record valid (KILL 'save_ctty': st[2].valid === false)",
      "        cs.valid = ok\n", "        cs.valid = true\n"),
    m("INIT17-F10 save_ctty records the first descriptor everywhere (KILL 'save_ctty': st[3].fd)",
      "        cs.fd = fds[i]\n", "        cs.fd = fds[1]\n"),
    m("INIT17-F11 save_ctty makes two records (KILL 'save_ctty': st[3].valid)",
      "    for i in 1:3\n        cs = state[i]\n        cs.dup = -1", "    for i in 1:2\n        cs = state[i]\n        cs.dup = -1"),
    # ---- close_ctty ----
    m("INIT17-G1 close_ctty closes the descriptors (KILL 'save_ctty, close_ctty': s1 still open)",
      "state[i].dup >= 0 && _c_close(state[i].dup)", "state[i].fd >= 0 && _c_close(state[i].fd)"),
    m("INIT17-G2 close_ctty skips the third record (KILL 'save_ctty, close_ctty': d3)",
      "    for i in 1:3\n        state[i].dup >= 0", "    for i in 1:2\n        state[i].dup >= 0"),
    m("INIT17-G3 close_ctty skips the first record (KILL 'save_ctty, close_ctty': d1)",
      "    for i in 1:3\n        state[i].dup >= 0", "    for i in 2:3\n        state[i].dup >= 0"),
    # ---- restore_ctty ----
    m("INIT17-H1 restore_ctty works on a record without duplicate (KILL 'restore_ctty': (a) the settings stay)",
      "        cs.dup < 0 && continue", "        false && continue"),
    m("INIT17-H2 restore_ctty takes a live duplicate for dead (KILL 'restore_ctty': (b) the settings stay)",
      "if _c_tcgetattr(cs.dup, tio) < 0", "if _c_tcgetattr(cs.dup, tio) >= 0"),
    m("INIT17-H3 restore_ctty does not reopen a dead descriptor (KILL 'restore_ctty': (d) got !== nothing)",
      "if _c_tcgetattr(cs.fd, tio) < 0", "if _c_tcgetattr(cs.fd, tio) >= 0"),
    m("INIT17-H4 restore_ctty does not dup2 (KILL 'restore_ctty': (d) the descriptor is a terminal)",
      "                    _c_dup2(fd, cs.fd)", "                    nothing"),
    m("INIT17-H5 restore_ctty leaves close-on-exec off (KILL 'restore_ctty': (d) FD_CLOEXEC)",
      "flags != -1 && _c_fcntl(cs.fd, F_SETFD, flags | FD_CLOEXEC)", "nothing"),
    m("INIT17-H6 restore_ctty leaks the reopened descriptor (KILL 'restore_ctty': (d) low1 == low0)",
      "                    _c_close(fd)\n", "                    nothing\n"),
    m("INIT17-H7 restore_ctty does not put the settings back (KILL 'restore_ctty': (c), (d) ECHO)",
      "            _c_tcsetattr(cs.fd, Ref(cs.tio))        # the revoke reset these", "            nothing"),
    m("INIT17-H8 restore_ctty keeps the duplicate (KILL 'restore_ctty': (b), (c), (d) the duplicate is closed)",
      "        _c_close(cs.dup)\n    end\n    return nothing", "        nothing\n    end\n    return nothing"),
    m("INIT17-H9 restore_ctty skips the third record (KILL 'restore_ctty': (e))",
      "    for i in 1:3\n        cs = state[i]\n        cs.dup < 0", "    for i in 1:2\n        cs = state[i]\n        cs.dup < 0"),
    m("INIT17-H10 restore_ctty skips the first record (KILL 'restore_ctty': (b), (c))",
      "    for i in 1:3\n        cs = state[i]\n        cs.dup < 0", "    for i in 2:3\n        cs = state[i]\n        cs.dup < 0"),
    m("INIT17-H11 FD_CLOEXEC is 0 (KILL 'restore_ctty': (d) FD_CLOEXEC)",
      "const FD_CLOEXEC = Cint(1)", "const FD_CLOEXEC = Cint(0)"),
]
