# ORIGINAL: S13DIVSTR9's mutant list: no swipl-devel counterpart.
# Mutation battery of the default encoding by the locale (os/pl-ctype.c init_locale at start-up, os/pl-prologflag.c:2778) and of the
# close of a pipe (os/pl-stream.c Sclose_pipe), and of two names of os/pl-files.c (PL_get_file_nameW, MarkExecutable).
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
# Without a row: `boot_global_data` passing ENC_UTF8 (the CI host's locale is UTF-8, so the default is the same).
TARGETS = [
    "test/core_text/test_s13divstr9_swipl.jl",
    "test/core_text/test_ctype1_swipl.jl",
    "test/files/test_ansi_swipl.jl",
    "test/files/test_stream2_functions.jl",
    "test/files/test_stream_class_a_swipl.jl",
    "test/files/test_s13divstr_errno_swipl.jl",
    "test/files/test_smallgap4.jl",
    "test/files/test_lb2b_swipl.jl",
]
C = "src/os/pl-ctype-pred.jl"
G = "src/pl-global.jl"
D = "src/gd_template.jl"
S = "src/os/pl-stream.jl"
F = "src/os/pl-files.jl"


def m(id, file, old, new):
    return dict(id="DIVSTR9-" + id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("E1 the process's encoding is UTF-8 whatever the locale (KILL the locale set: C, POSIX, xx_YY)", C,
      "    _ANSI_LOCALE_READY[] = true\n    return init_locale()\n",
      "    _ANSI_LOCALE_READY[] = true\n    init_locale()\n    return ENC_UTF8\n"),
    m("E2 a new engine keeps UTF-8 (KILL the engine set: ENC_ANSI)", G,
      "    ld.encoding = encoding  # initEncoding: before the streams are opened\n", ""),
    m("E3 the flag of a new database stays the template's (KILL the engine set: text)", D,
      '    enc == ENC_UTF8 || setPrologFlag(gd, "encoding", FT_ATOM, encoding_name(enc))\n', ""),
    m("P1 a pipe is closed as a file (KILL the pipe set: -1)", S,
      "        return if h.proc !== nothing\n", "        return if false\n"),
    m("P2 the child of a pipe is not waited for (KILL the pipe set: process_exited)", S,
      "    proc === nothing || wait(proc) ", "    proc === nothing || nothing "),
    m("F1 a wide file name is read in the locale's encoding (KILL test_smallgap4: no error for a wide character)", F,
      "    name = get_file_name(ld, n, flags | Int(REP_UTF8))  # so the name is read as ISO Latin-1\n",
      "    name = get_file_name(ld, n, flags)\n"),
    m("F2 the file of a failed stat is the atom of the name's characters (KILL mark_latin1, mark_wide)", F,
      """    if st isa Int
        file = PL_new_term_ref(ld)
        PL_put_atom_chars(ld, file, codeunits(name))        # the atom of the bytes, as upstream
""",
      """    if st isa Int
        file = PL_new_term_ref(ld)
        PL_put_atom(ld, file, mk_sym(T, Symbol(name)))
"""),
]
