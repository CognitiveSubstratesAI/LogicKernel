# ORIGINAL: FILE1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/FILE1.py - the mutation battery of the FILE1 ports (pl-file.c: src/os/pl-file.jl; pl-stream.c Sshare, Sgcclose:
# src/os/pl-stream.jl): setCloseOnExec, PL_get_stream_handle, shareStandardStream, copyStandardStreams, gc_close_stream,
# release_stream_ref, _stream_ref_text, wait_for_input/3 and the markers' newline_domain_error / is_stream_blob. Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. KILL names the testset of
# test/files/test_file1_rest.jl EXPECTED to fail (nothing was compiled or run: the verdicts are the battery's). Every `old` was
# counted to occur exactly once in its file (git grep -c, 2026-12-10).
# TARGETS (audit D-0238): FILE1's own file reaches every mutated line; set_stream (setCloseOnExec, atom_to_newline_mode and so
# newline_domain_error) and the stream-blob checks are also exercised by the files below, which therefore ride along.
T = ["test/files/test_file1_rest.jl"]
W = ["test/files/test_file1_gcwait_wb.jl"]      # the rows FILE1's own file does not fail on, or waits for ever under
SHARED = T + [
    "test/core_lang/test_s2a_swipl.jl",
    "test/files/test_process_streams_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_stream_swipl.jl",
    "test/files/test_seek_swipl.jl",
]
TARGETS = SHARED + W                            # the baseline's (mutate_ci.py plan reads TARGETS)
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # setCloseOnExec: the permission_error for every stream
    m("FI1 setCloseOnExec raises the error on `stream` no more (KILL: testset 'setCloseOnExec raises permission_error')", F,
      "    fd < 0 && return _PL_permission_error(ld, :close_on_exec, :stream, stream)\n",
      "    fd < 0 && return true\n", SHARED),
    m("FI2 setCloseOnExec names another action (KILL: testset 'setCloseOnExec raises permission_error')", F,
      "    fd < 0 && return _PL_permission_error(ld, :close_on_exec, :stream, stream)\n",
      "    fd < 0 && return _PL_permission_error(ld, :modify, :stream, stream)\n", SHARED),
    # PL_get_stream_handle: the flags
    m("FI3 PL_get_stream_handle drops SH_ALIAS: an alias is no stream (KILL: testset 'PL_get_stream_handle')", F,
      "    term_stream_handle(ld, t, SH_ERRORS | SH_ALIAS | SH_NOPAIR)",
      "    term_stream_handle(ld, t, SH_ERRORS | SH_NOPAIR)"),
    m("FI4 PL_get_stream_handle drops SH_ERRORS: no exception raised (KILL: testset 'PL_get_stream_handle')", F,
      "    term_stream_handle(ld, t, SH_ERRORS | SH_ALIAS | SH_NOPAIR)",
      "    term_stream_handle(ld, t, SH_ALIAS | SH_NOPAIR)"),
    # shareStandardStream / copyStandardStreams
    m("FI5 shareStandardStream: the owner no longer keeps its stream (KILL: testset 'shareStandardStream')", F,
      "    if s !== nothing && s.mutex === nothing && !(owner && Sshare(s) == 0)  # s && !s->mutex && ...",
      "    if s !== nothing && s.mutex === nothing && (owner && Sshare(s) == 0)"),
    m("FI6 shareStandardStream: a foreign caller keeps the stream (KILL: testset 'shareStandardStream')", F,
      "    if s !== nothing && s.mutex === nothing && !(owner && Sshare(s) == 0)  # s && !s->mutex && ...",
      "    if s !== nothing && s.mutex === nothing && !(Sshare(s) == 0)"),
    m("FI7 shareStandardStream: user_input of the thread for user_output (KILL: testset 'shareStandardStream')", F,
      '            return process_stream(ldold, SNO_USER_OUTPUT)   # Soutput',
      '            return process_stream(ldold, SNO_USER_INPUT)    # Soutput'),
    m("FI8 shareStandardStream: user_error gives nothing (KILL: testset 'shareStandardStream')", F,
      '            return process_stream(ldold, SNO_USER_ERROR)    # Serror',
      '            return nothing                              # Serror'),
    m("FI9 shareStandardStream: current_input is not mapped to user_input (KILL: testset 'shareStandardStream')", F,
      "        if i == SNO_USER_INPUT || i == SNO_CURRENT_INPUT",
      "        if i == SNO_USER_INPUT"),
    m("FI10 copyStandardStreams: PL_THREAD_CUR_STREAMS tested the wrong way (KILL: testset 'copyStandardStreams')", F,
      "    upto = (flags & PL_THREAD_CUR_STREAMS) != 0 ? SNO_MAX : SNO_USER_ERROR",
      "    upto = (flags & PL_THREAD_CUR_STREAMS) == 0 ? SNO_MAX : SNO_USER_ERROR"),
    m("FI11 copyStandardStreams: the stream type check is not copied (KILL: testset 'copyStandardStreams')", F,
      "    ldnew.IO_stream_type_check = ldold.IO_stream_type_check\n",
      "\n"),
    m("FI12 copyStandardStreams: current_input is not set to user_input (KILL: testset 'copyStandardStreams')", F,
      "        ldnew.IO_streams[SNO_CURRENT_INPUT + 1] = scurin        # Scurin = Suser_input\n",
      "\n"),
    m("FI13 copyStandardStreams: current_output is not acquired (KILL: testset 'copyStandardStreams')", F,
      "        scurout !== nothing && Sacquire(scurout)\n",
      "\n"),
    m("FI14 copyStandardStreams: the copy of a stream is not acquired (KILL: testset 'copyStandardStreams')", F,
      "        s !== nothing && Sacquire(s)\n        ldnew.IO_streams[i + 1] = s\n",
      "        ldnew.IO_streams[i + 1] = s\n"),
    # Sshare and Sgcclose
    m("FI15 Sshare answers 1 (KILL: testset 'Sshare is 0 and clears SIO_NOMUTEX')", S,
      "    s.flags &= ~SIO_NOMUTEX\n    end\n    return 0\n", "    s.flags &= ~SIO_NOMUTEX\n    end\n    return 1\n"),
    m("FI16 Sgcclose does not close (KILL: testset 'Sshare is 0 and clears SIO_NOMUTEX, Sgcclose closes')", S,
      ")::Int = S__close(s, SIO_CLOSE_GC | flags, ld)\n", ")::Int = 0\n"),
    # gc_close_stream / release_stream_ref / _stream_ref_text
    m("FI17 gc_close_stream closes without the flag (KILL: testset '_stream_ref_text, release_stream_ref, gc_close_stream')", F,
      "        doit = truePrologFlag(ld, PLFLAG_AGC_CLOSE_STREAMS)\n",
      "        doit = true\n"),
    m("FI18 gc_close_stream closes standard streams (KILL: testset '_stream_ref_text, release_stream_ref, gc_close_stream')", F,
      "        doit = doit && standardStreamIndexFromStream(ld, s) < 0\n",
      "\n"),
    m("FI19 gc_close_stream closes a stream that is closing (KILL: test_file1_gcwait_wb.jl, the testset that names FI19)", F,
      "    elseif s.magic == SIO_MAGIC && (s.flags & SIO_CLOSING) == 0\n",
      "    elseif s.magic == SIO_MAGIC\n", W),
    m("FI20 gc_close_stream says `closed` for a failed close (KILL: test_file1_gcwait_wb.jl, the testset that names FI20)", F,
      "msg = if rc == 0\n",
      "msg = if true\n", W),
    m("FI21 gc_close_stream warns on the stream itself too (KILL: test_file1_gcwait_wb.jl, the testset that names FI21)", F,
      "            if serr !== nothing && s !== serr\n",
      "            if serr !== nothing\n", W),
    m("FI22 release_stream_ref closes a stream still referenced (KILL: test_file1_gcwait_wb.jl, the testset that names FI22)", F,
      "        if s !== nothing && Sunreference(s) == 0\n            _forget_erased(gd, ref.read)\n            gc_close_stream(ld, ref, s)\n        end\n    end\n    if ref.write != 0",
      "        if s !== nothing && Sunreference(s) >= 0\n            _forget_erased(gd, ref.read)\n            gc_close_stream(ld, ref, s)\n        end\n    end\n    if ref.write != 0", W),
    m("FI23 release_stream_ref skips the write stream (KILL: test_file1_gcwait_wb.jl, the testset that names FI23)", F,
      "    if ref.write != 0\n        s = _blob_stream(gd, ref.write)\n        if s !== nothing && Sunreference(s) == 0",
      "    if false\n        s = _blob_stream(gd, ref.write)\n        if s !== nothing && Sunreference(s) == 0", W),
    m("FI24 _stream_ref_text drops the write number of a pair (KILL: testset '_stream_ref_text, release_stream_ref, gc_close_stream')", F,
      "        return \"<stream>(0x\" * string(ref.read; base=16) * \",0x\" *\n               string(ref.write; base=16) * \")\"\n",
      "        return \"<stream>(0x\" * string(ref.read; base=16) * \")\"\n"),
    # newline_domain_error / is_stream_blob (the markers): reached through set_stream/open in the shared files too
    m("FI25 newline_domain_error names another domain (KILL: testset 'newline_domain_error')", F,
      "return PL_error(ld, \"\", 0, msg, ERR_DOMAIN, mk_sym(T, :newline), t)",
      "return PL_error(ld, \"\", 0, msg, ERR_DOMAIN, mk_sym(T, :newlines), t)", SHARED),
    m("FI26 is_stream_blob accepts every atom (KILL: testset 'is_stream_blob')", F,
      "    return _stream_ref_of(ld, a) !== nothing\nend\n\n# PORT: pl-file.c current_io",
      "    return true\nend\n\n# PORT: pl-file.c current_io", SHARED),
    # wait_for_input/3
    m("FI27 wait_for_input: a partial list is taken as a list (KILL: testset 'wait_for_input/3 raises the errors')", F,
      "    elseif ltype == PL_PARTIAL_LIST\n        PL_error(ld, ERR_INSTANTIATION)",
      "    elseif ltype == PL_PARTIAL_LIST && false\n        PL_error(ld, ERR_INSTANTIATION)"),
    m("FI28 wait_for_input: a non-integer element is polled on descriptor 0 (KILL: test_file1_gcwait_wb.jl, the testset that names FI28)", F,
      "            if fd == -1                                         # INVALID_SOCKET",
      "            if fd == -2                                         # INVALID_SOCKET", W),
    m("FI29 wait_for_input: the timeout of a second is a millisecond (KILL: test_file1_gcwait_wb.jl, the testset that names FI29)", F,
      "                to = i * 1000\n", "                to = i\n", W),
    m("FI30 wait_for_input: INT_MAX bound off by a factor (KILL: test_file1_gcwait_wb.jl, the testset that names FI30)", F,
      "            elseif Int64(i) * 1000 <= Int64(typemax(Int32))",
      "            elseif Int64(i) * 1000 <= Int64(typemax(Int64))", W),
    m("FI31 wait_for_input: a float timeout is not scaled (KILL: test_file1_gcwait_wb.jl, the testset that names FI31)", F,
      "                to = trunc(Int, tm * 1000.0)", "                to = trunc(Int, tm)", W),
    m("FI32 wait_for_input: a float timeout over INT_MAX is accepted (KILL: test_file1_gcwait_wb.jl, the testset that names FI32)", F,
      "            if tm * 1000.0 <= Float64(typemax(Int32))",
      "            if tm * 1000.0 <= Float64(typemax(Int64))", W),
    m("FI33 wait_for_input: a non-positive float timeout waits forever (KILL: test_file1_gcwait_wb.jl, the testset that names FI33)", F,
      "        else\n            to = 0\n        end\n    end\n\n    rc = S__poll(",
      "        else\n            to = -1\n        end\n    end\n\n    rc = S__poll(", W),
    m("FI34 wait_for_input: POLLIN is not asked for (KILL: test_file1_gcwait_wb.jl, the testset that names FI34)", F,
      "push!(poll_map, _PollFd(Cint(fd), _POLLIN, Cshort(0)))",
      "push!(poll_map, _PollFd(Cint(fd), Cshort(0), Cshort(0)))", W),
    m("FI35 wait_for_input: only POLLIN counts as ready (KILL: test_file1_gcwait_wb.jl, the testset that names FI35)", F,
      "if (poll_map[i].revents & (_POLLIN | _POLLERR | _POLLHUP)) != 0",
      "if (poll_map[i].revents & _POLLIN) != 0", W),
    m("FI36 wait_for_input: the ready list is in reverse order (KILL: testset 'wait_for_input/3: ready descriptors')", F,
      "        for i in 1:nfds\n            if (poll_map[i].revents",
      "        for i in nfds:-1:1\n            if (poll_map[i].revents"),
    m("FI37 wait_for_input: the list's ready answer is taken from the first stream only (KILL: testset 'wait_for_input/3: ready descriptors')", F,
      "                    !PL_unify(ld, ahead, map[i].stream)\n                    return reinterpret(foreign_t, rc)           # goto out\n                end\n            end\n        end\n    end",
      "                    !PL_unify(ld, ahead, map[i].stream)\n                    return reinterpret(foreign_t, rc)           # goto out\n                end\n                break\n            end\n        end\n    end"),
]
