# ORIGINAL: S13EI's mutant list — the four flag effects of set_flag_value (pl-prologflag.c), PushTty (pl-os.c) and the heartbeat (pl-vmi.c).
# tools/mutants/REFSM.py — Format: tools/mutate_drive.py's. NOTHING here has run on the kernel: each KILL names the testset EXPECTED to kill.
SF = "test/core_lang/test_set_flag_swipl.jl"
TTY = "test/core_lang/test_init17_swipl.jl"
PF = "src/os/pl-prologflag.jl"
RAW = "test/core_lang/test_refsm_tty_swipl.jl"
FL = "src/os/pl-file.jl"
TARGETS = [SF, TTY, RAW]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("REFSM-H1 heartbeat frequency is i/16 rounded down (KILL 'heartbeat': yield_frequency == 7)", PF,
      'div(v.i, 16) + (rem(v.i, 16) != 0)', 'div(v.i, 16)', [SF]),
    m("REFSM-H2 the heartbeat never calls prolog:heartbeat (KILL 'heartbeat': hb_on fired)", "src/pl-wam.jl",
      "hb_itrunc % UInt64(ld.yield_frequency) == 0 && ld.yield_fired != hb_itrunc &&",
      "hb_itrunc % UInt64(ld.yield_frequency) != 0 && ld.yield_fired != hb_itrunc &&", [SF]),
    m("REFSM-T1 the tripwire is not stored (KILL 'string_stack_tripwire': tripwire == 5)", PF,
      'ld.fli.string_buffers.tripwire = Int(v.i)', 'ld.fli.string_buffers.tripwire = 0', [SF]),
    m("REFSM-T2 the tripwire accepts 2^32 (KILL 'string_stack_tripwire': sst_big)", PF,
      'if v.i < 0 || v.i > typemax(UInt32)', 'if v.i < 0', [SF]),
    m("REFSM-D1 debug_on_interrupt installs no handler (KILL 'debug_on_interrupt': handler == SIGH_INTERRUPT)", "src/pl-trace.jl",
      "_signal_install!(gd.signals_handlers, 2, SIGH_INTERRUPT, 0)", "nothing", [SF]),
    m("REFSM-P1 PushTty raw changes the output modes (KILL 'PushTty and PopTty': c_oflag)", "src/os/pl-os.jl",
      "termios_raw(r, saved[].c_oflag,", "termios_raw(r, r.c_oflag,", [TTY]),
    m("REFSM-P2 PopTty does not restore the settings (KILL 'PushTty and PopTty': attr == before)", "src/os/pl-os.jl",
      "fd >= 0 && (rc = SetTtyState(gd, ld, gd.os_tty, fd, state))", "fd >= 0 && (rc = true)", [TTY]),
    m("REFSM-G1 getSingleChar does not set raw mode (KILL 'with_tty_raw/1 and get_single_char/1': r_single prompts)", FL,
      "    PushTty(gd, ld, stream, buf, TTY_RAW)           # just donot prompt\n", "", [RAW]),
    m("REFSM-I1 initIO does not record the descriptor (KILL 'initIO saves the mode': fileno stays 99)", FL,
      "    tty.fileno = Sfileno(sin)\n", "", [RAW]),
    m("REFSM-I2 dieIO does not reset the descriptor (KILL 'initIO saves the mode': fileno == -1)", FL,
      "        tty.modified = false\n        tty.fileno = -1\n", "        tty.modified = false\n", [RAW]),
]
