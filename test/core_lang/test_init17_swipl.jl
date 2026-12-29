# ORIGINAL: INIT17's gate: the terminal functions of pl-os.c (src/os/pl-os.jl), swipl-devel 18168e629eab.
# test/core_lang/test_init17_swipl.jl — Termios, TtyGlobals, GetTtyState, SetTtyState, dup_cloexec, save_ctty, close_ctty, restore_ctty, adopt_ctty.
#   * EXPECTED VALUES: none of these is reachable from a predicate (swipl 10.1.20 cannot be asked), so every value is derived from the C at the pin
#     (src/os/pl-os.c: GetTtyState 2239, SetTtyState 2254, adopt_ctty 2777, dup_cloexec 2821, save_ctty 2835, close_ctty 2853,
#     restore_ctty 2861) and from the man pages of the calls (tcgetattr(3), tcgetsid(3), ioctl_tty(2), ttyname_r(3)). The terminal is a pty of the test's own
#     (posix_openpt, opened with O_NOCTTY: no controlling terminal of this process), so `tcgetsid` of it answers -1 (not our controlling terminal) and its
#     settings are the kernel's defaults (ICANON and ECHO set). The expected struct is read with the test's own `tcgetattr` ccall, not the kernel's wrappers.
#   * `adopt_ctty` calls `setsid`: it runs in a CHILD Julia process whose stdin is the pty (the test process must keep its session).
#   * NOT HERE: the warning branch of SetTtyState (a `tcsetattr` failure other than EIO, EBADF, ENXIO, ENOTTY: no such failure can be made on Linux).
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const LK = LogicKernel
const _I17 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database and a local data of it."
function _i17_dbs()
    gd = LK.PL_global_data{_I17}()
    ld = LK.PL_local_data{_I17}(gd)
    return gd, ld
end

_i17_close(fd) = ccall(:close, Cint, (Cint,), fd)
_i17_open(path::String, flags) = Int(ccall(:open, Cint, (Cstring, Cint), path, flags))
"`fcntl(fd, cmd, arg)` of the test's own."
_i17_fcntl(fd, cmd, arg) = Int(ccall(:fcntl, Cint, (Cint, Cint, Cint), fd, cmd, arg))
"`F_GETFD`: -1 for a closed descriptor, else the flags."
_i17_fdflags(fd) = _i17_fcntl(fd, 1, 0)
"A descriptor number >= `from` on /dev/null (`F_DUPFD`): a descriptor that is open and not a terminal."
function _i17_null_at(from)
    n = _i17_open("/dev/null", 2)
    d = _i17_fcntl(n, 0, from)
    _i17_close(n)
    return d
end
"The lowest free descriptor number now."
function _i17_lowest()
    n = _i17_open("/dev/null", 2)
    _i17_close(n)
    return n
end
"The settings of `fd` read with the test's own `tcgetattr`, `nothing` on failure."
function _i17_attr(fd)
    t = Ref(LK.Termios())
    rc = ccall(:tcgetattr, Cint, (Cint, Ref{LK.Termios}), fd, t)
    return rc == 0 ? t[] : nothing
end
"`t` with the bit `bit` of c_lflag flipped."
_i17_flip(t::LK.Termios, bit) = LK.Termios(
    t.c_iflag,
    t.c_oflag,
    t.c_cflag,
    xor(t.c_lflag, UInt32(bit)),
    t.c_line,
    t.c_cc,
    t.c_ispeed,
    t.c_ospeed
)
const _I17_ECHO = 0x8
const _I17_ICANON = 0x2

"A pty: the master descriptor, the slave descriptor (opened with O_NOCTTY) and the slave's name."
function _i17_pty()
    m = Int(ccall(:posix_openpt, Cint, (Cint,), 0x2 | 0x100))
    m >= 0 || error("posix_openpt failed")
    ccall(:grantpt, Cint, (Cint,), m) == 0 || error("grantpt failed")
    ccall(:unlockpt, Cint, (Cint,), m) == 0 || error("unlockpt failed")
    buf = Vector{UInt8}(undef, 4096)
    ccall(:ptsname_r, Cint, (Cint, Ptr{UInt8}, Csize_t), m, buf, length(buf)) == 0 ||
        error("ptsname_r failed")
    name = String(buf[1:(findfirst(==(0x00), buf) - 1)])
    s = _i17_open(name, 0x2 | 0x100)
    s >= 0 || error("open of the slave failed")
    return m, s, name
end

@testset "Termios and TtyGlobals: the glibc layout, the defaults" begin
    # struct termios of glibc on Linux: 4 x tcflag_t (16 bytes), c_line at 16, c_cc[32] at 17..48, c_ispeed at 52, c_ospeed at 56: 60 bytes
    @test sizeof(LK.Termios) == 60
    @test fieldoffset(LK.Termios, 5) == 16
    @test fieldoffset(LK.Termios, 6) == 17
    @test fieldoffset(LK.Termios, 7) == 52
    @test fieldoffset(LK.Termios, 8) == 56
    z = LK.Termios()
    @test z.c_iflag == 0 && z.c_oflag == 0 && z.c_cflag == 0 && z.c_lflag == 0 &&
        z.c_line == 0
    @test z.c_cc == ntuple(_ -> 0x00, 32) && z.c_ispeed == 0 && z.c_ospeed == 0
    g = LK.TtyGlobals()
    @test g.tab.state === nothing && g.tab.mode == 0 && g.modified === false &&
        g.fileno == -1 && g.warned === false
    @test LK.ctty_state().dup == -1 && LK.ctty_state().valid === false &&
        LK.ctty_state().name == ""
end

@testset "GetTtyState (pl-os.c:2239): the settings of a terminal, zeroed on failure" begin
    m, s, _ = _i17_pty()
    tio = Ref(LK.Termios(1, 2, 3, 4, 5, ntuple(i -> UInt8(i), 32), 6, 7))     # garbage: memset first
    @test LK.GetTtyState(s, tio) === true
    expect = _i17_attr(s)
    @test expect !== nothing
    @test tio[] == expect
    @test (tio[].c_lflag & _I17_ICANON) != 0 && (tio[].c_lflag & _I17_ECHO) != 0      # the kernel's defaults of a pty: cooked, echo
    # not a terminal: false, and the structure is the zeroed one
    nul = _i17_open("/dev/null", 2)
    tio2 = Ref(LK.Termios(1, 2, 3, 4, 5, ntuple(i -> UInt8(i), 32), 6, 7))
    @test LK.GetTtyState(nul, tio2) === false
    @test tio2[] == LK.Termios()
    # a closed descriptor
    tio3 = Ref(LK.Termios(1, 2, 3, 4, 5, ntuple(i -> UInt8(i), 32), 6, 7))
    @test LK.GetTtyState(-1, tio3) === false
    @test tio3[] == LK.Termios()
    _i17_close(nul)
    _i17_close(s)
    _i17_close(m)
end

@testset "SetTtyState (pl-os.c:2254): set at once, track the modification of the saved state, silent when the terminal is gone" begin
    gd, ld = _i17_dbs()
    m, s, _ = _i17_pty()
    orig = _i17_attr(s)
    noecho = _i17_flip(orig, _I17_ECHO)
    @test (noecho.c_lflag & _I17_ECHO) == 0
    # no saved state (tab === nothing): the alteration is made, `modified` is not touched
    tty = LK.TtyGlobals()
    tty.fileno = s
    tty.modified = false
    @test LK.SetTtyState(gd, ld, tty, s, noecho) === true
    @test (_i17_attr(s).c_lflag & _I17_ECHO) == 0
    @test tty.modified === false                              # `ttytab.state` is NULL: the line is skipped
    # a saved state and the saved descriptor: modified = (saved != new)
    tty = LK.TtyGlobals()
    tty.tab.state = orig
    tty.fileno = s
    @test LK.SetTtyState(gd, ld, tty, s, noecho) === true
    @test tty.modified === true
    @test LK.SetTtyState(gd, ld, tty, s, orig) === true
    @test (_i17_attr(s).c_lflag & _I17_ECHO) != 0
    @test tty.modified === false
    # another descriptor than the saved one: `modified` is not touched
    tty.fileno = s + 1000
    tty.modified = false
    @test LK.SetTtyState(gd, ld, tty, s, noecho) === true
    @test tty.modified === false
    tty.modified = true
    @test LK.SetTtyState(gd, ld, tty, s, orig) === true
    @test tty.modified === true
    # a terminal that is gone (a descriptor that is closed, one that is no terminal, a pty whose master was closed): false, and no warning is recorded
    tty = LK.TtyGlobals()
    tty.tab.state = orig
    tty.fileno = -1
    @test LK.SetTtyState(gd, ld, tty, -1, orig) === false         # EBADF
    @test tty.warned === false
    nul = _i17_open("/dev/null", 2)
    @test LK.SetTtyState(gd, ld, tty, nul, orig) === false        # ENOTTY
    @test tty.warned === false
    _i17_close(nul)
    _i17_close(m)                                                 # the master end goes: the slave's calls fail with EIO (or ENOTTY once hung up)
    @test LK.SetTtyState(gd, ld, tty, s, orig) === false
    @test tty.warned === false
    _i17_close(s)
end

@testset "PushTty and PopTty on a pty: raw mode, the output modes kept, restored (pl-os.c:2294-2379)" begin
    gd, ld = _i17_dbs()
    m, fd, _ = _i17_pty()
    st, _ = LK.Sfdopen(fd, "r")
    st = st::LK.IOSTREAM
    st.flags &= ~LK.SIO_ISATTY
    before = _i17_attr(fd)::LK.Termios
    buf = LK.ttybuf()
    @test LK.PushTty(gd, ld, st, buf, LK.TTY_RAW) === true          # no SIO_ISATTY: nothing
    @test buf.state === nothing && _i17_attr(fd) == before
    st.flags |= LK.SIO_ISATTY
    @test LK.PushTty(gd, ld, st, buf, LK.TTY_RAW) === true          # tty_control false: nothing
    @test buf.state === nothing && _i17_attr(fd) == before
    LK.setPrologFlagMask!(ld, LK.PLFLAG_TTY_CONTROL)
    @test LK.PushTty(gd, ld, st, buf, LK.TTY_SAVE) === true         # saved, not changed
    @test buf.state == before && _i17_attr(fd) == before
    @test LK.PushTty(gd, ld, st, buf, LK.TTY_RAW) === true
    raw = _i17_attr(fd)::LK.Termios
    @test raw.c_lflag & (_I17_ECHO | _I17_ICANON) == 0 && raw.c_lflag & 0x1 != 0    # ISIG
    @test raw.c_oflag == before.c_oflag
    @test raw.c_cc[6] == 0x00 && raw.c_cc[7] == 0x01                # VTIME, VMIN
    @test LK.Sttymode(st) == LK.TTY_RAW
    @test LK.PopTty(gd, ld, st, buf, true) === true
    @test _i17_attr(fd) == before && buf.state === nothing &&
        LK.Sttymode(st) == LK.TTY_COOKED
    # pl-os.c:2341: a mode that is none of the two; the settings of the terminal stay
    ok = Ref(true)
    @test system_text(() -> (ok[] = LK.PushTty(gd, ld, st, buf, 99)), ld) ==
        "system error: Unknown PushTty() mode: 99"
    @test !ok[] && _i17_attr(fd) == before
    LK.Sset_ttymode(st, LK.TTY_COOKED)
    LK.Sclose(st)
    _i17_close(m)
end

@testset "dup_cloexec (pl-os.c:2821): a duplicate with the close-on-exec flag" begin
    nul = _i17_open("/dev/null", 2)
    d = LK.dup_cloexec(nul)
    @test d >= 0 && d != nul
    @test (_i17_fdflags(d) & 1) == 1                          # FD_CLOEXEC
    @test (_i17_fdflags(nul) & 1) == 0                        # the original keeps its flags
    @test LK.dup_cloexec(-1) == -1
    _i17_close(d)
    _i17_close(nul)
end

@testset "save_ctty, close_ctty (pl-os.c:2835, 2853): a terminal of another session is recorded with a duplicate" begin
    m1, s1, name1 = _i17_pty()
    m2, s2, name2 = _i17_pty()
    nul = _i17_open("/dev/null", 2)
    st = LK.save_ctty((s1, -1, s2))
    @test length(st) == 3
    # a pty we did not open as our controlling terminal: tcgetsid is -1, not our session: valid
    @test st[1].valid === true && st[3].valid === true
    @test st[1].fd == s1 && st[3].fd == s2
    @test st[1].name == name1 && st[3].name == name2
    @test st[1].tio == _i17_attr(s1) && st[3].tio == _i17_attr(s2)
    @test st[1].dup >= 0 && st[3].dup >= 0 && st[1].dup != st[3].dup
    @test (_i17_fdflags(st[1].dup) & 1) == 1 && (_i17_fdflags(st[3].dup) & 1) == 1
    # no descriptor: nothing recorded
    @test st[2].fd == -1 && st[2].dup == -1 && st[2].valid === false
    @test st[2].tio == LK.Termios() && st[2].name == ""
    # not a terminal
    st2 = LK.save_ctty((nul, nul, nul))
    @test all(c -> c.valid === false && c.dup == -1 && c.fd == nul, st2)
    @test all(c -> c.name == "" && c.tio == LK.Termios(), st2)
    # close_ctty closes the duplicates of records 1 and 3 and no other descriptor
    d1, d3 = st[1].dup, st[3].dup
    @test LK.close_ctty(st) === nothing
    @test _i17_fdflags(d1) == -1 && _i17_fdflags(d3) == -1
    @test _i17_fdflags(s1) != -1 && _i17_fdflags(s2) != -1 && _i17_fdflags(nul) != -1
    @test LK.close_ctty(st2) === nothing                      # no duplicates: nothing to close
    @test _i17_fdflags(nul) != -1
    _i17_close(nul)
    _i17_close(s1)
    _i17_close(s2)
    _i17_close(m1)
    _i17_close(m2)
end

@testset "PL_save_ctty, PL_restore_ctty (pl-os.c af9e2e7e:3040, 3059): the user streams, nothing without a terminal of another session" begin
    gd, ld = _i17_dbs()
    streams = (LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld))
    m, s, name = _i17_pty()
    nul = _i17_open("/dev/null", 2)
    old = map(x -> x.fileno, streams)
    try
        foreach(x -> (x.fileno = nul), streams)
        @test LK.PL_save_ctty(ld) === nothing
        streams[2].fileno = s
        st = LK.PL_save_ctty(ld)
        @test st isa Vector{LK.ctty_state} && [c.valid for c in st] == [false, true, false]
        @test st[2].fd == s && st[2].name == name
        d = st[2].dup
        @test LK.PL_restore_ctty(st) === nothing && _i17_fdflags(d) == -1
        @test LK.PL_restore_ctty(nothing) === nothing
    finally
        foreach((x, o) -> (x.fileno = o), streams, old)
        foreach(_i17_close, (nul, s, m))
    end
end

@testset "restore_ctty (pl-os.c:2861): the duplicate lives (nothing to restore), the terminal lives, the terminal was revoked" begin
    m, s, name = _i17_pty()
    orig = _i17_attr(s)
    noecho = _i17_flip(orig, _I17_ECHO)
    # (a) no duplicate: the record is skipped, nothing is set
    cs = LK.ctty_state(s, -1, true, noecho, name)
    @test LK.restore_ctty([cs, cs, cs]) === nothing
    @test _i17_attr(s) == orig
    # (b) the duplicate is alive: nothing was revoked; the saved settings are not put back, the duplicate is closed
    st = LK.save_ctty((s, -1, -1))
    st[1].tio = noecho
    d = st[1].dup
    @test d >= 0
    @test LK.restore_ctty(st) === nothing
    @test _i17_attr(s) == orig
    @test _i17_fdflags(d) == -1
    @test _i17_fdflags(s) != -1
    # (c) the duplicate is dead and the descriptor lives (somebody reconnected it): no reopen, the settings are put back
    live = _i17_fcntl(s, 0, 100)                              # F_DUPFD: our own descriptor of the slave
    dead = _i17_null_at(100)                                  # a descriptor that is open and no terminal: tcgetattr fails on it
    cs = LK.ctty_state(live, dead, true, noecho, name)
    @test LK.restore_ctty([cs, LK.ctty_state(), LK.ctty_state()]) === nothing
    @test (_i17_attr(live).c_lflag & _I17_ECHO) == 0
    @test _i17_fdflags(dead) == -1                            # close(cs->dup)
    @test _i17_fdflags(live) != -1
    # (the slave's settings belong to the terminal, not to the descriptor: `s` sees them too)
    @test (_i17_attr(s).c_lflag & _I17_ECHO) == 0
    @test LK.SetTtyState(_i17_dbs()..., LK.TtyGlobals(), s, orig) === true
    _i17_close(live)
    # (d) the duplicate is dead and the descriptor too (a revoked terminal: open, no longer a terminal): the device is opened again onto the descriptor,
    # close-on-exec is set, the settings are put back, no descriptor leaks
    dead_fd = _i17_null_at(200)
    dead_dup = _i17_null_at(300)
    @test _i17_attr(dead_fd) === nothing
    low0 = _i17_lowest()
    cs = LK.ctty_state(dead_fd, dead_dup, true, noecho, name)
    @test LK.restore_ctty([LK.ctty_state(), cs, LK.ctty_state()]) === nothing
    got = _i17_attr(dead_fd)
    @test got !== nothing && (got.c_lflag & _I17_ECHO) == 0
    @test (_i17_fdflags(dead_fd) & 1) == 1                    # F_SETFD FD_CLOEXEC after the dup2
    @test _i17_fdflags(dead_dup) == -1
    low1 = _i17_lowest()
    @test low1 == low0                                        # the descriptor the open() used was closed again
    _i17_close(dead_fd)
    # (e) the device cannot be opened: the descriptor stays what it was (not a terminal), the settings are tried and fail quietly, the duplicate is closed
    dead_fd = _i17_null_at(200)
    dead_dup = _i17_null_at(300)
    cs = LK.ctty_state(dead_fd, dead_dup, true, noecho, "/no/such/device")
    @test LK.restore_ctty([LK.ctty_state(), LK.ctty_state(), cs]) === nothing
    @test _i17_attr(dead_fd) === nothing
    @test (_i17_fdflags(dead_fd) & 1) == 0
    @test _i17_fdflags(dead_dup) == -1
    _i17_close(dead_fd)
    _i17_close(s)
    _i17_close(m)
end

"Run `script` in a child Julia process with stdin the descriptor `stdin_fd`; the lines it prints."
function _i17_child(script::String, stdin_fd::Integer)
    out = tempname()
    proj = dirname(Base.active_project())
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$proj -e $script`,
        "LOGICKERNEL_TERM" => "reference"
    )
    try
        p, _ = lk_run_child("adopt_ctty", cmd; stdin=RawFD(stdin_fd), stdout=out)
        success(p) || error("adopt_ctty: the child ended with $(p.exitcode)")
        return readlines(out)
    finally
        rm(out; force=true)
    end
end

@testset "adopt_ctty (pl-os.c:2777), save_ctty of our own terminal: in a child process" begin
    # the child's descriptor 0 is a pty of another session: adopt_ctty makes a new session and the pty its controlling terminal
    script = """
        using LogicKernel
        const LK = LogicKernel
        pid = Int(ccall(:getpid, Cint, ()))
        sid0 = LK._c_getsid(0)
        isatty0 = LK._c_isatty(0)
        pre = LK._c_tcgetsid(0)
        LK.adopt_ctty()
        sid1 = LK._c_getsid(0)
        post = LK._c_tcgetsid(0)
        st = LK.save_ctty((0, 1, 2))
        println(join((isatty0, pre == sid0, sid1 == pid, post == pid, st[1].valid), ","))
        LK.adopt_ctty()
        println(LK._c_getsid(0) == pid)
        """
    m, s, _ = _i17_pty()
    lines = _i17_child(script, s)
    # isatty(0): true; the pty was not our controlling terminal (tcgetsid -1 != our session); after adopt_ctty our session is the child's pid and the pty's session;
    # save_ctty of a terminal that is now ours: not valid (tcgetsid == getsid(0)); a second adopt_ctty leaves the session as it is
    @test lines == ["true,false,true,true,false", "true"]
    _i17_close(s)
    _i17_close(m)
    # descriptor 0 is no terminal: adopt_ctty does nothing (no new session)
    script2 = """
        using LogicKernel
        const LK = LogicKernel
        pid = Int(ccall(:getpid, Cint, ()))
        sid0 = LK._c_getsid(0)
        LK.adopt_ctty()
        sid1 = LK._c_getsid(0)
        println(join((LK._c_isatty(0), sid1 == sid0, sid1 == pid), ","))
        """
    nul = _i17_open("/dev/null", 2)
    @test _i17_child(script2, nul) == ["false,true,false"]
    _i17_close(nul)
end
