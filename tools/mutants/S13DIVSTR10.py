# ORIGINAL: S13DIVSTR10's mutant list: no swipl-devel counterpart.
# Mutation battery of the process's own standard streams (os/pl-file.c restoreStandardStream, shareStandardStream, popOutputContext,
# pop_input_context), of set_stream/2's file_name and of PL_get_stream in getIOStreams, set_end_of_stream and getStreamWithPosition.
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
# Without a row: with_tty_raw/1's test of Sinput and pl_break1's Scurin and Scurout (no test reaches the difference).
OLD = [
    "test/files/test_s13divstr10_swipl.jl",
    "test/files/test_s13divstr_redirect_swipl.jl",
    "test/files/test_file1_rest.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_stream_class_a_swipl.jl",
    "test/core_lang/test_trace1d.jl",
    "test/core_lang/test_trace_leftrows17.jl",
]
N = ["test/core_lang/test_s13mut15.jl"]
TARGETS = OLD + N
F = "src/os/pl-file.jl"


def m(id, old, new, targets=OLD):
    return dict(id="DIVSTR10-" + id, file=F, targets=targets, old=old, new=new)


MUTANTS = [
    m("P1 restoreStandardStream makes a new stream each time (KILL output_back, position_kept, one_each)",
      "    if s === nothing || s.magic != SIO_MAGIC\n        s = _new", "    if true\n        s = _new"),
    m("P2 a closed process stream is put back closed (KILL the closed input of S__iob)",
      "    if s === nothing || s.magic != SIO_MAGIC\n        s = _new", "    if s === nothing\n        s = _new", targets=N),
    m("P3 freeStream keeps the closed process stream in S__iob (KILL the white-box rows)",
      "        k === nothing || (ld.S__iob[k] = _new_process_stream(ld, k - 1)) ", "        k === nothing || nothing "),
    m("P4 popOutputContext falls back to user_output (KILL redirect_closed)",
      "            s = process_stream(ld, SNO_USER_OUTPUT)         # Soutput\n", "            s = Suser_output(ld)\n"),
    m("P5 popOutputContext with nothing saved takes user_output (KILL the white-box rows)",
      "        setStandardStream(ld, SNO_CURRENT_OUTPUT, process_stream(ld, SNO_USER_OUTPUT))\n",
      "        setStandardStream(ld, SNO_CURRENT_OUTPUT, Suser_output(ld))\n"),
    m("P6 pop_input_context with nothing saved takes user_input (KILL pop_empty)",
      "process_stream(ld, SNO_USER_INPUT)   # Scurin = Sinput\n", "Suser_input(ld)   # Scurin = Sinput\n"),
    m("P7 a thread keeps an S__iob of its own (KILL the white-box rows)",
      "    ldnew.S__iob = ldold.S__iob ", "    ldnew.S__iob = copy(ldold.S__iob) "),
    m("P8 set_standard_stream! leaves S__iob alone (KILL the white-box rows)",
      "    ld.S__iob[which + 1] = s\n", ""),
    m("P9 a foreign caller gets the rebound user_output (KILL test_file1_rest)",
      "            return process_stream(ldold, SNO_USER_OUTPUT)   # Soutput\n", "            return Suser_output(ldold)\n"),
    m("N1 file_name takes the text of the atom (KILL name_nil)",
      "        setFileNameStream(ld, gd, s, fn)\n",
      "        setFileNameStream(ld, gd, s, mk_sym(T, _sym_of_text(sym_text(fn))))\n"),
    m("G1 set_prolog_IO's input names an alias in its error (KILL io_in, sys_in)",
      "    in = PL_get_stream(ld, tin, SIO_INPUT)\n",
      "    in = term_stream_handle(ld, tin, SH_ERRORS | SH_ALIAS | SH_INPUT)\n"),
    m("G2 the same for its output (KILL io_out)",
      "    out = PL_get_stream(ld, tout, SIO_OUTPUT)\n",
      "    out = term_stream_handle(ld, tout, SH_ERRORS | SH_ALIAS | SH_OUTPUT)\n"),
    m("G3 the same for its error stream (KILL io_err)",
      "        e = PL_get_stream(ld, terror, SIO_OUTPUT)\n",
      "        e = term_stream_handle(ld, terror, SH_ERRORS | SH_ALIAS | SH_OUTPUT)\n"),
    m("G4 set_prolog_IO's input takes any mode (KILL io_mode)",
      "    in = PL_get_stream(ld, tin, SIO_INPUT)\n", "    in = PL_get_stream(ld, tin, UInt32(0))\n"),
    m("G5 set_end_of_stream names an alias in its error (KILL eos)",
      "    s = PL_get_stream(ld, A1, SIO_OUTPUT)\n",
      "    s = term_stream_handle(ld, A1, SH_ERRORS | SH_ALIAS | SH_OUTPUT)\n"),
    m("G6 line_count names an alias in its error (KILL count)",
      "    s = PL_get_stream(ld, stream, UInt32(0))\n",
      "    s = term_stream_handle(ld, stream, SH_ERRORS | SH_ALIAS | SH_NOPAIR)\n"),
]
