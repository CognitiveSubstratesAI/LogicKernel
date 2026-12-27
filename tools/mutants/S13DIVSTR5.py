# ORIGINAL: S13DIVSTR5's mutant list: no swipl-devel counterpart.
# Mutation battery of the last part of pl-file.c and of pl-stream.c's errno, reference count and terminal set (src/os/pl-file.jl,
# src/os/pl-stream.jl). Format: tools/mutate_drive.py's.
# NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
TARGETS = [
    "test/files/test_s13divstr5_swipl.jl",
    "test/files/test_seek_swipl.jl",
    "test/files/test_stream_class_a_swipl.jl",
    "test/files/test_stream2_functions.jl",
    "test/files/test_stream_filter_swipl.jl",
    "test/core_lang/test_s13b1c_wb.jl",
    "test/core_lang/test_s13smux_swipl.jl",
    "test/core_lang/test_file_leftrows11.jl",
]
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"


def m(id, file, old, new):
    return dict(id="DIVSTR5-" + id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("F1 a pair is no error (KILL seek_pair, size_pair)", F,
      "    term_stream_handle(ld, t, SH_ERRORS | SH_ALIAS | SH_NOPAIR)\n",
      "    term_stream_handle(ld, t, SH_ERRORS | SH_ALIAS)\n"),
    m("F2 the file is set after the line (KILL source)", F,
      "    ld.read_source.file = a                         # &source_file_name: set also if the line is no integer\n    n = PL_get_integer_ex(ld, A2)\n    n === nothing && return FFALSE\n",
      "    n = PL_get_integer_ex(ld, A2)\n    n === nothing && return FFALSE\n    ld.read_source.file = a\n"),
    m("F3 a failed seek releases the stream (KILL kept)", F,
      "    rc, errnum = Sseek64_errno(s, Int64(byteno), SIO_SEEK_SET)\n    if rc != 0\n",
      "    rc, errnum = Sseek64_errno(s, Int64(byteno), SIO_SEEK_SET)\n    if rc != 0\n        releaseStream(s)\n"),
    m("S1 a full string stream leaves errno (KILL ENOSPC)", S,
      "    Base.Libc.errno(Base.Libc.ENOSPC)           # signal error\n", ""),
    m("S2 a full string stream closes without errno (KILL ENOSPC)", S,
      "        Base.Libc.errno(Base.Libc.ENOSPC)       # signal error\n", ""),
    m("S3 the second close leaves io_errno (KILL errno)", S,
      "        s.io_errno = EINVAL\n", ""),
    m("S4 no EDEADLK (KILL EDEADLK)", S,
      "                Base.Libc.errno(Base.Libc.EDEADLK)\n", ""),
    m("S5 Sreference answers the old count (KILL the count after the step)", S,
      "Threads.atomic_add!(s.references, 1) + 1", "Threads.atomic_add!(s.references, 1)"),
    m("S6 Sunreference answers the old count (KILL s13smux, s13b1c)", S,
      "Threads.atomic_sub!(s.references, 1) - 1", "Threads.atomic_sub!(s.references, 1)"),
    m("S7 a closed terminal is a write error (KILL Swrite_tty)", S,
      "    if bytes == -1 && Base.Libc.errno() == EBADF\n", "    if bytes == -2 && Base.Libc.errno() == EBADF\n"),
    m("S8 a closed terminal is a read error (KILL Sread_tty)", S,
      "    if bytes < 0 && Base.Libc.errno() == EBADF\n", "    if bytes < -1 && Base.Libc.errno() == EBADF\n"),
    m("S9 a terminal is written as a file (KILL S_write)", S,
      "        h.io isa Base.TTY && return Swrite_tty(h, mem, from, size, s)     # (`Sttyfunctions`)\n", ""),
    m("S10 a filter's descriptor is inherited (KILL close-on-exec)", S,
      "    if s.fileno >= 0                            # a socket's (the block `Snew` runs before the filter is set)\n",
      "    if s.fileno < -1\n"),
    m("S11 Sfdopen takes a closed descriptor (KILL Sfdopen)", S,
      "    _c_fcntl(fd, F_GETFL, 0) == -1 && return (nothing, Int(Base.Libc.errno()))\n", ""),
    m("S12 Sopen_string starts at EOF (KILL lastc)", S,
      "    s.lastc = 0                                 # memset(s, 0, sizeof(IOSTREAM))\n", ""),
]
