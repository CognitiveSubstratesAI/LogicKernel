# ORIGINAL: S13DIVSTR3's mutant list: no swipl-devel counterpart.
# Mutation battery of the signals in a waiting stream call (src/os/pl-stream.jl, src/os/pl-file.jl). Format: tools/mutate_drive.py's.
# NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
G = "test/files/test_s13divstr_signal_swipl.jl"
A = "test/files/test_s13divstr_alias_swipl.jl"
TARGETS = [
    G,
    A,
    "test/files/test_s13divstr_errno_swipl.jl",
    "test/core_lang/test_s13cv_timeout_swipl.jl",
    "test/files/test_process_streams_swipl.jl",
    "test/core_lang/test_stream_exception_swipl.jl",
]
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"
MUTANTS = [
    dict(id="DIVSTR3-S1 a wait never looks for a signal (KILL pipe_throw late, the waits)", file=S, targets=TARGETS,
         old="        ld !== nothing && S__signalled(ld) && return S_SIGNALLED\n", new=""),
    dict(id="DIVSTR3-S2 a poll that does not wait is interrupted (KILL ask(0))", file=S, targets=TARGETS,
         old="        timeout == 0 && return 0\n        ld !== nothing && S__signalled(ld) && return S_SIGNALLED\n",
         new="        ld !== nothing && S__signalled(ld) && return S_SIGNALLED\n        timeout == 0 && return 0\n"),
    dict(id="DIVSTR3-S3 the pipe's wait does not look for a signal (KILL pipe_throw, the waits)", file=S, targets=TARGETS,
         old="            signalled = !S__uv_ready(io) && S__signalled(ld)\n", new="            signalled = false\n"),
    dict(id="DIVSTR3-S4 a critical region does not keep signals out (KILL ask(30) == 0)", file=F, targets=TARGETS,
         old="    return is_signalled_unblocked(ld)\nend\n\n\"Record the pending", new="    return is_signalled(ld)\nend\n\n\"Record the pending"),
    dict(id="DIVSTR3-S5 S__interrupted goes on after an exception (KILL timeout_throw)", file=S, targets=TARGETS,
         old="    if S__handle_signals(s) >= 0\n", new="    if S__handle_signals(s) >= -1\n"),
    dict(id="DIVSTR3-S6 the exception of a signal is not recorded on the stream (KILL the exception of an interrupted call)", file=S, targets=TARGETS,
         old="    ld === nothing || Base.invokelatest(S__record_exception, ld, s)\n", new=""),
    dict(id="DIVSTR3-S7 the read of a FIFO does not wait where a signal reaches it (KILL fifo_throw)", file=S, targets=TARGETS,
         old="            if S__await_fd(h, fdnum, _POLLIN, s) == 0\n", new="            if true\n"),
    dict(id="DIVSTR3-S8 the write to a full pipe does not see a signal (KILL write_throw)", file=S, targets=TARGETS,
         old="        outfd >= 0 && S__await_fd(h, outfd, _POLLOUT, s) < 0 && return -1\n", new=""),
    dict(id="DIVSTR3-S9 a signalled FIFO read goes on after an exception (KILL fifo_throw)", file=S, targets=TARGETS,
         old="            (bytes == -1 && Base.Libc.errno() == Base.Libc.EINTR) || return Int(bytes)\n            h.proc === nothing || return -1                 # Sread_pipe: S__fillbuf answers the EINTR\n            if S__handle_signals(s) < 0\n",
         new="            (bytes == -1 && Base.Libc.errno() == Base.Libc.EINTR) || return Int(bytes)\n            h.proc === nothing || return -1                 # Sread_pipe: S__fillbuf answers the EINTR\n            if S__handle_signals(s) < -1\n"),
    dict(id="DIVSTR3-S10 a non-blocking descriptor is waited for (KILL EWOULDBLOCK: hangs)", file=S, targets=TARGETS,
         old="    h.io isa IOStream &&\n        (_c_fcntl(fdnum, F_GETFL, 0)", new="    false &&\n        (_c_fcntl(fdnum, F_GETFL, 0)"),
    dict(id="DIVSTR3-S11 a regular file may block (KILL which descriptors may wait)", file=S, targets=TARGETS,
         old="isfile(st) ? Int8(0) : Int8(1)", new="isfile(st) ? Int8(1) : Int8(1)"),
    dict(id="DIVSTR3-S12 the timeout is not begun again after a signal (KILL timeout_again early)", file=S, targets=TARGETS,
         old="        S__interrupted(s) < 0 && return -1\n        rc = S__poll(ld, jio, fdnum, events, s.timeout)\n",
         new="        S__interrupted(s) < 0 && return -1\n        rc = 0\n"),
    dict(id="DIVSTR3-S13 the task's engine is not asked, only the stream's (KILL pipe_throw: the main engine opened it)", file=S, targets=TARGETS,
         old="    (own === nothing || own === ld) && return ld\n",
         new="    return own\n"),
    dict(id="DIVSTR3-A1 the aliases left by the removal of the last one stay listed (KILL last_taken_add, last_again)", file=F, targets=TARGETS,
         old="                    if i == length(names)           # if ( tmp", new="                    if false                        # if ( tmp"),
    dict(id="DIVSTR3-A2 the removal of any alias loses the others (KILL first_taken_add, first_again)", file=F, targets=TARGETS,
         old="                    if i == length(names)           # if ( tmp", new="                    if true                         # if ( tmp"),
    dict(id="DIVSTR3-A3 the close of a stream keeps it as the source being read (KILL source, source_other)", file=F, targets=TARGETS,
         old="                ld.read_source.file = nothing           # source_file_name = NULL_ATOM: TBD: pop?\n                ld.read_source.position.lineno = -1     # source_line_no = -1\n",
         new=""),
    dict(id="DIVSTR3-A4 the close of any stream forgets the source being read (KILL source_other)", file=F, targets=TARGETS,
         old="            if source !== nothing && sym_key(source) == sym_key(name)\n", new="            if source !== nothing\n"),
    dict(id="DIVSTR3-A5 a standard stream that another thread closed stays closed (KILL thread_output, thread_error)", file=F, targets=TARGETS,
         old="            if stream !== nothing && stream.magic == SIO_CMAGIC     # closed", new="            if false     # closed"),
]
