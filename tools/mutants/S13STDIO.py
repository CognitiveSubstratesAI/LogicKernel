# ORIGINAL: S13STDIO's mutant list: no swipl-devel counterpart.
# Mutation battery of the process's standard streams (SWI-Stream.h Sinput, Soutput, Serror) and of the functions that write to them.
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
# Without a row: the stream of the flag tty_control, of freePrologThread!, of destroyModule and of packages/odbc (no test reaches them).
TARGETS = [
    "test/files/test_s13stdio_swipl.jl",
    "test/files/test_s13divstr12_swipl.jl",
    "test/files/test_s13divstr_redirect_swipl.jl",
    "test/files/test_file1_rest.jl",
    "test/files/test_process_streams_swipl.jl",
    "test/core_lang/test_dbg1_callers.jl",
    "test/core_lang/test_init3_swipl.jl",
    "test/core_lang/test_qlfb.jl",
    "test/core_lang/test_small1_swipl.jl",
    "test/core_lang/test_trace1d.jl",
    "test/core_lang/test_s13clean1_swipl.jl",
    "test/core_lang/test_halt_swipl.jl",
    "test/core_lang/test_tabgap1_swipl.jl",
]
F = "src/os/pl-file.jl"
I = "src/pl-init.jl"
O = "src/os/pl-os.jl"


def m(id, old, new, file=F):
    return dict(id="S13STDIO-" + id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("A1 Serror is user_error (KILL the Sdprintf set)",
      "Serror(ld::PL_local_data)::Union{Nothing, IOSTREAM} = ld.S__iob[SNO_USER_ERROR + 1]",
      "Serror(ld::PL_local_data)::Union{Nothing, IOSTREAM} = ld.IO_streams[SNO_USER_ERROR + 1]"),
    m("A2 Soutput is user_output (KILL the set of --version)",
      "Soutput(ld::PL_local_data)::Union{Nothing, IOSTREAM} = ld.S__iob[SNO_USER_OUTPUT + 1]",
      "Soutput(ld::PL_local_data)::Union{Nothing, IOSTREAM} = ld.IO_streams[SNO_USER_OUTPUT + 1]"),
    m("A3 Sinput is user_input (KILL the ResetTty set)",
      "Sinput(ld::PL_local_data)::Union{Nothing, IOSTREAM} = ld.S__iob[SNO_USER_INPUT + 1]",
      "Sinput(ld::PL_local_data)::Union{Nothing, IOSTREAM} = ld.IO_streams[SNO_USER_INPUT + 1]"),
    m("U1 the text of --help goes to user_error (KILL the set of --help)",
      "    s = Serror(ld)::IOSTREAM                    # Sfprintf(Serror, *lp, prog)\n",
      "    s = Suser_error(ld)::IOSTREAM\n", I),
    m("V1 the text of --version goes to user_output (KILL the set of --version)",
      "    s = Soutput(ld)::IOSTREAM                   # Sprintf(...)\n",
      "    s = Suser_output(ld)::IOSTREAM\n", I),
    m("G1 the atom collector warns on user_error (KILL the AGC set)",
      "            serr = Serror(ld)\n            if serr !== nothing && s !== serr\n",
      "            serr = Suser_error(ld)\n            if serr !== nothing && s !== serr\n"),
    m("E1 a Serror in error is written to (KILL the last rows of the printMessage set)",
      'if Sferror(Serror(ld)::IOSTREAM) == 0 &&\n                truePrologFlag(ld, PLFLAG_DEBUG_ON_ERROR)',
      "if truePrologFlag(ld, PLFLAG_DEBUG_ON_ERROR)", "src/pl-error.jl"),
    m("B1 the backtrace goes to Serror (KILL the printMessage set)",
      "    s = Suser_error(ld)\n    s === nothing || PutString(bt, s)\n",
      "    s = Serror(ld)\n    s === nothing || PutString(bt, s)\n", "src/pl-qlf.jl"),
    m("R1 a read asks user_output for the terminal (KILL the Sread_terminal rows)",
      "    so = Soutput(ld)\n\n    if isSinput(s) ", "    so = Suser_output(ld)\n\n    if isSinput(s) ", O),
    m("T1 ResetTty takes user_input (KILL the ResetTty rows)",
      "    @nospecialize(sin::Union{Nothing, IOSTREAM}=Sinput(ld)),\n",
      "    @nospecialize(sin::Union{Nothing, IOSTREAM}=Suser_input(ld)),\n", O),
    m("T2 ResetTty takes user_output (KILL the ResetTty rows)",
      "    @nospecialize(sout::Union{Nothing, IOSTREAM}=Soutput(ld)),\n",
      "    @nospecialize(sout::Union{Nothing, IOSTREAM}=Suser_output(ld)),\n", O),
    m("Q1 a name the locale does not decode is the empty atom (KILL the row of the locale C)",
      'something(_file_name_atom(T, path), mk_sym(T, Symbol(path)))\n',
      "    something(_file_name_atom(T, path), mk_sym(T, Symbol(\"\")))\n", "src/pl-qlf.jl"),
    m("D1 any stream of the kind of the standard input is Sinput (KILL the set_system_IO set)",
      "        in === Sinput(ld) || dup2(fd_in, 0) ", "        isSinput(in) || dup2(fd_in, 0) "),
    m("D2 any stream over descriptor 1 is Soutput (KILL the set_system_IO set)",
      "_is_Soutput(ld::PL_local_data, s::IOSTREAM)::Bool = s === Soutput(ld)",
      "_is_Soutput(ld::PL_local_data, s::IOSTREAM)::Bool = _sys_fileno(ld, s) == 1"),
    dict(id="S13STDIO-C1 the reclaim leaves the shared tables (KILL the set of the shared tables)",
         file=I, targets=["test/core_lang/test_s13clean1_swipl.jl", "test/core_lang/test_halt_swipl.jl"],
         old="    cleanupEvents(gd, ld)\n    cleanupTabling(gd, ld)\n", new="    cleanupEvents(gd, ld)\n"),
    dict(id="S13STDIO-C2 cleanupTabling leaves the pool of the shared tries (KILL the set of the shared tables)",
         file="src/pl-tabling.jl", targets=["test/core_lang/test_s13clean1_swipl.jl", "test/core_lang/test_tabgap1_swipl.jl"],
         old="        free_alloc_pool(pool)\n        @atomic gd.tabling_node_pool = nothing\n", new=""),
    m("F1 a closed process stream stays closed (KILL the last set)",
      "(ld.S__iob[k] = _new_process_stream(ld, k - 1))", "(ld.S__iob[k] = s)"),
]
