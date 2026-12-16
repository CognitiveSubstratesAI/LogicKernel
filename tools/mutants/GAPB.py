# ORIGINAL: GAPB's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/GAPB.py - the mutation battery of S__wait and S__poll (pl-stream.c: src/os/pl-stream.jl). Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant no
# test can tell from the original. KILL names the testsets of test/test_gapb.jl EXPECTED to fail: nothing was compiled or run.
# TARGETS (audit D-0238): S__wait and S__poll have no caller in the kernel (no stream has a timeout field), so the mutated code runs in
# test/test_gapb.jl alone; the constants EPLEXCEPTION, INVALID_SOCKET, POLLIN and POLLOUT are read by those two functions only.
# Not covered by a row: the arm `PL_handle_signals(ld) < 0` (an exception raised by a signal handler while poll was interrupted): no
# test here can raise one, so `< 0` -> `> 0` and the EPLEXCEPTION store of that arm have no row.
T = ["test/test_gapb.jl"]
TARGETS = T
F = "src/os/pl-stream.jl"


def m(i, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=F, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    m("GAPB-W1 descriptor 0 counts as none (KILL: S__wait descriptor 0)",
      "if fd == INVALID_SOCKET ", "if fd <= 0 "),
    m("GAPB-W2 every negative descriptor counts as none (KILL: S__wait descriptor -2)",
      "if fd == INVALID_SOCKET ", "if fd < 0 "),
    m("GAPB-W3 no errno for a missing descriptor (KILL: S__wait no descriptor io_errno)",
      "s.io_errno = EPERM ", "s.io_errno = 0 "),
    m("GAPB-W4 the message is another text (KILL: S__wait no descriptor message)",
      '"not a socket"', '"not a socket."'),
    m("GAPB-W5 a missing descriptor sets no error flag (KILL: S__wait no descriptor flags)",
      'Sseterr(s, SIO_FERR, "not a socket")', 'Sseterr(s, UInt32(0), "not a socket")'),
    m("GAPB-W6 a missing descriptor answers 0 (KILL: S__wait no descriptor -1)",
      'Sseterr(s, SIO_FERR, "not a socket")\n        return -1',
      'Sseterr(s, SIO_FERR, "not a socket")\n        return 0'),
    m("GAPB-W7 the events are swapped (KILL: S__wait direction rows, pipe write end)",
      "(s.flags & SIO_INPUT) != 0 ? POLLIN : POLLOUT", "(s.flags & SIO_INPUT) != 0 ? POLLOUT : POLLIN"),
    m("GAPB-W8 an output stream asks for POLLIN (KILL: S__wait output row events)",
      "(s.flags & SIO_INPUT) != 0 ? POLLIN : POLLOUT", "(s.flags & SIO_INPUT) != 0 ? POLLIN : POLLIN"),
    m("GAPB-W9 the timeout is not passed (KILL: S__wait recorded calls)",
      "poll(fd, events, timeout)", "poll(fd, events, 0)"),
    m("GAPB-W10 another descriptor is polled (KILL: S__wait recorded calls)",
      "poll(fd, events, timeout)", "poll(fd + 1, events, timeout)"),
    m("GAPB-W11 every failure is retried (KILL: S__wait EBADF row)",
      "rc < 0 && err == Base.Libc.EINTR", "rc < 0"),
    m("GAPB-W12 an interrupted call is not asked again (KILL: S__wait EINTR rows, call count)",
      "            continue\n        end\n        break", "            break\n        end\n        break"),
    m("GAPB-W13 a failure other than EINTR is a timeout (KILL: S__wait EBADF row)",
      "if rc == 0\n", "if rc <= 0\n"),
    m("GAPB-W14 a timeout sets no timeout flag (KILL: S__wait timeout flags)",
      "Sseterr(s, SIO_TIMEOUT | SIO_FERR, nothing)\n        return -1",
      "Sseterr(s, SIO_FERR, nothing)\n        return -1"),
    m("GAPB-W15 a timeout answers 0 (KILL: S__wait timeout -1)",
      "Sseterr(s, SIO_TIMEOUT | SIO_FERR, nothing)\n        return -1",
      "Sseterr(s, SIO_TIMEOUT | SIO_FERR, nothing)\n        return 0"),
    m("GAPB-W16 a ready descriptor answers 1 (KILL: S__wait ready rows)",
      "return 0                                            # ok", "return 1                                            # ok"),
    m("GAPB-W17 a quiet signal check ends the wait (KILL: S__wait EINTR rows)",
      "PL_handle_signals(ld) < 0", "PL_handle_signals(ld) <= 0"),
    m("GAPB-C1 EPLEXCEPTION is another number (KILL: S__wait EPLEXCEPTION)",
      "const EPLEXCEPTION = 1001", "const EPLEXCEPTION = 1000"),
    m("GAPB-C2 INVALID_SOCKET is another number (KILL: S__wait no descriptor rows)",
      "const INVALID_SOCKET = -1", "const INVALID_SOCKET = -2"),
    m("GAPB-C3 POLLIN is POLLOUT (KILL: S__poll write end POLLIN, S__wait pipe rows)",
      "const POLLIN = 1", "const POLLIN = 4"),
    m("GAPB-C4 POLLOUT is POLLPRI (KILL: S__poll write end POLLOUT, S__wait output row)",
      "const POLLOUT = 4", "const POLLOUT = 2"),
    m("GAPB-P1 the timeout is not given to poll (KILL: S__poll waits for its timeout)",
      "Cint(timeout))", "Cint(0))"),
    m("GAPB-P2 the events are always POLLIN (KILL: S__poll write end POLLOUT)",
      "Cshort(events)", "Cshort(POLLIN)"),
    m("GAPB-P3 another descriptor is polled (KILL: S__poll read end with a byte)",
      "pollfd(Cint(fd)", "pollfd(Cint(fd + 1)"),
    m("GAPB-P4 no descriptor is polled (KILL: S__poll read end with a byte)",
      "fds, 1, Cint", "fds, 0, Cint"),
]
