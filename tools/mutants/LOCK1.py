# ORIGINAL: LOCK1's mutant list — no swipl-devel counterpart.
# tools/mutants/LOCK1.py — the mutation battery of PORT-H2: open/4's lock(Lock) and wait(Bool) options, openStream's lock letters in
# src/os/pl-file.jl and Sopen_file's `l`/`L` parse, `_fcntl_lock_file` and the SIO_ADVLOCK flag in src/os/pl-stream.jl. Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as ANSI.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, optional `equivalent`.
# NOT RUN YET: written edit-only on wip/port-h2, nothing compiled; every `old` was counted once in its file (python3 -I text count, no Julia).
# Rows tN are those of test/files/test_open_lock_swipl.pl; "white box" is the Sopen_file testsets of test/files/test_open_lock_swipl.jl.
# NOT IN THIS LIST (the CROSS-PROCESS GAP, named in the header of test_open_lock_swipl.jl): F_SETLK against F_SETLKW (`wait ? F_SETLKW :
# F_SETLK`), the flip of `wait ? 'l' : 'L'` in openStream, `c == 'L' && (wait = false)` in Sopen_file, `b8 isa Bool && (wait = b8)` in
# openStream (`wait` ignored) and the EINTR retry of `_fcntl_lock_file`: a lock of the harness's own process never conflicts with itself,
# so only a second process holding the lock (EAGAIN with wait(false), a blocked open with wait(true)) tells them apart from the original.
# TARGETS (audit D-0238): the new test/files/test_open_lock_swipl.jl plus every test file that runs the changed code: open/close
# (test_open_close_swipl: open/4's options), byteio (test_byteio_swipl: it calls Sopen_file), stream (test_stream_swipl), seek
# (test_seek_swipl), the null-stream rows (test_nullstream_swipl) and S2A (test/core_lang/test_s2a_swipl.jl: stream properties, set_stream/2).
TARGETS = [
    "test/files/test_open_lock_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_byteio_swipl.jl",
    "test/files/test_stream_swipl.jl",
    "test/files/test_seek_swipl.jl",
    "test/files/test_nullstream_swipl.jl",
    "test/core_lang/test_s2a_swipl.jl",
]
PS = "src/os/pl-stream.jl"
PF = "src/os/pl-file.jl"
MUTANTS = [
    dict(id="LOCK1-1 Sopen_file: no fcntl call is made, a lock always succeeds (aimed by t14-t17 and t38, EBADF; the white box's EBADF modes)", file=PS, targets=TARGETS,
         old='_fcntl_locks_available() && (err = _fcntl_lock_file(io, lock == 2, wait))',
         new='_fcntl_locks_available() && (err = 0)'),
    dict(id='LOCK1-2 _fcntl_lock_file: the lock types are swapped (aimed by t14-t17; the white box: read lock on a write descriptor)', file=PS, targets=TARGETS,
         old='    buf[1] = wrlock ? F_WRLCK : F_RDLCK',
         new='    buf[1] = wrlock ? F_RDLCK : F_WRLCK'),
    dict(id='LOCK1-3 _fcntl_lock_file: every lock is a read lock (aimed by t0-t3, t15; the white box: write modes with lock write)', file=PS, targets=TARGETS,
         old='    buf[1] = wrlock ? F_WRLCK : F_RDLCK',
         new='    buf[1] = F_RDLCK'),
    dict(id='LOCK1-4 Sopen_file: `lock == 2` is flipped, a write lock asks for a read one and the reverse (aimed by t0, t4, t14-t17)', file=PS, targets=TARGETS,
         old='_fcntl_lock_file(io, lock == 2, wait)',
         new='_fcntl_lock_file(io, lock != 2, wait)'),
    dict(id='LOCK1-5 openStream: the letters of read/shared and write/exclusive are swapped (aimed by t0-t5, t14-t17)', file=PF, targets=TARGETS,
         old="        if _sym_is(lock, :read) || _sym_is(lock, :shared)\n            push!(how, 'r')\n        elseif _sym_is(lock, :write) || _sym_is(lock, :exclusive)\n            push!(how, 'w')",
         new="        if _sym_is(lock, :read) || _sym_is(lock, :shared)\n            push!(how, 'w')\n        elseif _sym_is(lock, :write) || _sym_is(lock, :exclusive)\n            push!(how, 'r')"),
    dict(id='LOCK1-6 openStream: `shared` is not a read lock any more, it is a domain_error (aimed by t5, t16)', file=PF, targets=TARGETS,
         old='_sym_is(lock, :read) || _sym_is(lock, :shared)',
         new='_sym_is(lock, :read)'),
    dict(id='LOCK1-7 openStream: `exclusive` is not a write lock any more, it is a domain_error (aimed by t1, t3, t17)', file=PF, targets=TARGETS,
         old='_sym_is(lock, :write) || _sym_is(lock, :exclusive)',
         new='_sym_is(lock, :write)'),
    dict(id='LOCK1-8 openStream: the domain_error(lock, X) check is gone, an unknown atom takes a write lock (aimed by t18, t21-t23, t28, t29, t43)', file=PF, targets=TARGETS,
         old='            PL_error(ld, ERR_DOMAIN, mk_sym(T, :lock), l)\n            return nothing',
         new="            push!(how, 'w')"),
    dict(id='LOCK1-9 Sopen_file: a failed lock does not close the file (aimed by the white box: the descriptor count after 20 failing opens)', file=PS, targets=TARGETS,
         old='            try\n                close(io)\n            catch e\n                e isa Union{SystemError, Base.IOError} || rethrow()\n            end\n            return (nothing, err)',
         new='            return (nothing, err)'),
    dict(id='LOCK1-10 Sopen_file: SIO_ADVLOCK is not set on the stream (aimed by the white box: the flag of the nine lock modes)', file=PS, targets=TARGETS,
         old='    lock != 0 && (s.flags |= SIO_ADVLOCK)',
         new='    lock != 0 && (s.flags |= UInt32(0))'),
    dict(id='LOCK1-11 Sopen_file: `l` or `L` followed by a letter other than r and w takes a read lock, not EINVAL (aimed by the white box: "wlx", "wLx", "wlrl")', file=PS, targets=TARGETS,
         old="            else\n                return (nothing, EINVAL)\n            end\n        elseif c == 'm'",
         new="            else\n                lock = 1\n            end\n        elseif c == 'm'"),
    dict(id='LOCK1-12 Sopen_file: `l` or `L` at the end of the string takes a read lock, not EINVAL (aimed by the white box: "wl", "wL", no file created)', file=PS, targets=TARGETS,
         old="how[i] : '\\0'",
         new="how[i] : 'r'"),
    dict(id='LOCK1-13 Sopen_file: the letter r after `l` asks for a write lock (aimed by t4, t5, t14, t17; the white box: "rlr")', file=PS, targets=TARGETS,
         old="            if lc == 'r'\n                lock = 1",
         new="            if lc == 'r'\n                lock = 2"),
    dict(id='LOCK1-14 Sopen_file: the letter w after `l` asks for a read lock (aimed by t0-t3, t15, t16; the white box: "wlw")', file=PS, targets=TARGETS,
         old="            elseif lc == 'w'\n                lock = 2",
         new="            elseif lc == 'w'\n                lock = 1"),
    dict(id='LOCK1-15 Sopen_file: a failed lock is ignored, the stream is returned (aimed by t14-t17, t38, t42)', file=PS, targets=TARGETS,
         old='        if err != 0\n',
         new='        if false\n'),
    dict(id="LOCK1-16 Sopen_file: every failed lock answers EINVAL, not the errno (aimed by t14-t17: Bad file descriptor; the white box's EBADF modes)", file=PS, targets=TARGETS,
         old='            return (nothing, err)\n        end\n    end\n    s = Snew(',
         new='            return (nothing, EINVAL)\n        end\n    end\n    s = Snew('),
    dict(id='LOCK1-17 Sopen_file: the letter `l` is not parsed, only `L` (aimed by t0-t10, the white box: "rlr", "wlw")', file=PS, targets=TARGETS,
         old="c == 'l' || c == 'L'",
         new="c == 'L'"),
    dict(id='LOCK1-18 Sopen_file: the letter `L` is not parsed, only `l` (aimed by the white box: "rLr", "wLw", "wLr")', file=PS, targets=TARGETS,
         old="c == 'l' || c == 'L'",
         new="c == 'l'"),
    dict(id='LOCK1-19 openStream: no lock letter is put into the mode string, the lock is never asked for (aimed by t0-t5, t14-t17)', file=PF, targets=TARGETS,
         old="        push!(how, wait ? 'l' : 'L')\n",
         new=''),
]
