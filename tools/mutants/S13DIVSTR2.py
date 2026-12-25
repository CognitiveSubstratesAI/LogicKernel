# ORIGINAL: S13DIVSTR2's mutant list: no swipl-devel counterpart.
# Mutation battery of the differences closed in src/os/pl-stream.jl and src/os/pl-file.jl. Format: tools/mutate_drive.py's. NOT RUN:
# every KILL is an EXPECTATION read off the tests named, none observed.
E = "test/files/test_s13divstr_errno_swipl.jl"
N = "test/files/test_s13divstr_fileno_swipl.jl"
TARGETS = [
    E,
    N,
    "test/files/test_process_streams_swipl.jl",
    "test/files/test_file1_rest.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_seek_swipl.jl",
    "test/files/test_stream2d_functions.jl",
    "test/files/test_stream_class_a_swipl.jl",
]
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"
MUTANTS = [
    dict(id="DIVSTR2-E1 a failed write leaves no errno (KILL row full_flush)", file=S, targets=TARGETS,
         old="    s.io_errno = errnum\n", new="    s.io_errno = 0\n    Base.Libc.errno(0)\n"),
    dict(id="DIVSTR2-E2 the message of a stream error is not the errno's (KILL every io_error row)", file=F, targets=TARGETS,
         old="                msg = OsError(errnum)\n", new="                msg = \"I/O error\"\n"),
    dict(id="DIVSTR2-E3 a Julia IO's errno is dropped (KILL S__io_errno, row pipe_gone)", file=S, targets=TARGETS,
         old="        0 < code < 4000 && return code\n", new=""),
    dict(id="DIVSTR2-E4 UV_EOF is taken for an errno (KILL S__io_errno)", file=S, targets=TARGETS,
         old="        0 < code < 4000 && return code\n", new="        0 < code && return code\n"),
    dict(id="DIVSTR2-E5 what Julia wrote comes after the bytes (KILL 'by its descriptor')", file=S, targets=TARGETS,
         old="            flush(io)\n            bytes = GC.@preserve", new="            bytes = GC.@preserve"),
    dict(id="DIVSTR2-E6 Julia's read-ahead is passed by (KILL 'by its descriptor')", file=S, targets=TARGETS,
         old="        if held > 0\n            for i in", new="        if false\n            for i in"),
    dict(id="DIVSTR2-F1 a new descriptor is inherited by a child (KILL out/close_on_exec)", file=S, targets=TARGETS,
         old=("    if s.fileno >= 0 && (flags & SIO_STATIC) == 0\n"
              "        _c_isatty(s.fileno) && (s.flags |= SIO_ISATTY)\n"
              "        _c_fcntl(s.fileno, F_SETFD, FD_CLOEXEC)\n"), new=("    if s.fileno >= 0 && (flags & SIO_STATIC) == 0\n"
                                                                       "        _c_isatty(s.fileno) && (s.flags |= SIO_ISATTY)\n")),
    dict(id="DIVSTR2-F2 a memory stream takes another encoding (KILL set_encoding: string, output)", file=S, targets=TARGETS,
         old="    elseif s.functions == Smemfunctions && h isa memfile\n        rc, errnum",
         new="    elseif false && h isa memfile\n        rc, errnum"),
    dict(id="DIVSTR2-F3 setCloseOnExec only sets (KILL set_cloexec: off)", file=F, targets=TARGETS,
         old="fd_flags | FD_CLOEXEC : fd_flags & ~FD_CLOEXEC", new="fd_flags | FD_CLOEXEC : fd_flags"),
    dict(id="DIVSTR2-F4 nlink is the size (KILL out/nlink)", file=F, targets=TARGETS,
         old="Int64(st.nlink))", new="Int64(st.size))"),
    dict(id="DIVSTR2-F5 a file cannot be repositioned (KILL out/reposition)", file=F, targets=TARGETS,
         old="        val = st !== nothing && isfile(st) ", new="        val = st !== nothing && !isfile(st) "),
]
