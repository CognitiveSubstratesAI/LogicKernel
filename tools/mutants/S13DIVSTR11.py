# ORIGINAL: S13DIVSTR11's mutant list: no swipl-devel counterpart.
# Mutation battery of wait_for_input/3's return code, the prompts, S__getiob, Sname, dieIO, with_tty_raw/1 (os/pl-file.c) and pl_break1 (pl-pro.c).
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
# Without a row: the Windows forms of isConsoleStream and Sgetcode_intr, the -1 of a failed poll (no row makes poll fail).
OLD = [
    "test/files/test_s13divstr11_swipl.jl",
    "test/files/test_s13divstr10_swipl.jl",
    "test/files/test_file1_rest.jl",
]
N = ["test/core_lang/test_s13mut15.jl"]
TARGETS = OLD + N
F = "src/os/pl-file.jl"
P = "src/pl-pro.jl"


def m(id, old, new, file=F, targets=OLD):
    return dict(id="DIVSTR11-" + id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("W1 a ready list that does not unify fails (KILL one_closed, one_other, one_atom, two_closed, two_shorter)",
      "                    return reinterpret(foreign_t, rc)           # goto out\n",
      "                    return FFALSE\n"),
    m("W2 it always succeeds (KILL two_closed, two_shorter)",
      "                    return reinterpret(foreign_t, rc)           # goto out\n",
      "                    return FTRUE\n"),
    m("W3 a ready list that is too long succeeds (KILL one_longer, two_longer, none_atom)",
      "    end                                                         # rc == 0: timeout\n\n    return PL_unify_nil(ld, available) ? FTRUE : FFALSE\n",
      "    end                                                         # rc == 0: timeout\n\n    return FTRUE\n"),
    m("W4 an output stream is taken (KILL not_input)",
      "            s = PL_get_stream(ld, head, SIO_INPUT)\n", "            s = PL_get_stream(ld, head, UInt32(0))\n"),
    m("P1 prompt/2 keeps the old prompt (KILL prompt_set)",
      "    PL_unregister_atom(ld, ld.prompt_current)\n    ld.prompt_current = a\n",
      "    PL_unregister_atom(ld, ld.prompt_current)\n"),
    m("P2 prompt1 keeps the first prompt (KILL prompt1_string, prompt1_int, prompt1_wide)",
      "        ld.prompt_first === nothing || PL_unregister_atom(ld, ld.prompt_first::T)\n        ld.prompt_first = prompt\n",
      "        ld.prompt_first === nothing && (ld.prompt_first = prompt)\n"),
    m("S1 S__getiob gives user_input (KILL the white-box rows)",
      "    process_stream(ld, SNO_USER_INPUT), process_stream(ld, SNO_USER_OUTPUT),\n",
      "    Suser_input(ld), process_stream(ld, SNO_USER_OUTPUT),\n"),
    m("S2 dieIO keeps the alias names (KILL the stream another task holds)",
      "        empty!(gd.stream_alias_names)\n", "\n", targets=N),
    m("T1 with_tty_raw asks the process's input for the terminal (KILL the first raw row)",
      "    save = (stream.flags & SIO_ISATTY) != 0             # SYNC: 11.1.3 0a2437583: the thread's user_input\n",
      "    save = (process_stream(ld, SNO_USER_INPUT).flags & SIO_ISATTY) != 0\n"),
    m("T2 with_tty_raw leaves the mode alone (KILL the second raw row)",
      "    save && PushTty(gd, ld, stream, buf, TTY_RAW)\n", ""),
    # B1 and B2 (pl_break1's Scurin = Sinput and Scurout = Soutput read from the user streams) are EQUIVALENT: query_loop starts with resetProlog, which
    # sets both to the user streams (src/pl-pro.jl resetProlog, pl-pro.c:70-71), and what runs between writes to user_error (printMessage).
]
