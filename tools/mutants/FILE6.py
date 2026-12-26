# ORIGINAL: FILE6's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/FILE6.py - the mutation battery of the FILE6 ports (pl-file.c: src/os/pl-file.jl): see/1, seen/0, seeing/1,
# tell/1, append/1, telling/1, told/0, do_tell, findStreamFromFile, setStreamContextFlag (and the flag's removal in
# freeStream), fill_buffer/1, peek_string/3 and copy_stream_data/2,3. Format: tools/mutate_drive.py's: `id`, `file`, `old`
# (must occur EXACTLY once), `new`, `targets`. KILL names the row (tN of test/core_lang/test_file6_swipl.pl) or testset of
# test/core_lang/test_file6_swipl.jl EXPECTED to fail (nothing was compiled or run: the verdicts are the battery's). Every
# `old` was counted to occur exactly once in its file (python3 -I ~/backups/lk-reports/mutchk.py, 2026-12-11).
# Mutants left out on purpose: the copy_stream_data length loop's `n > 0` -> `true` and peek_string's removal of `s.bufp -= 1`
# (both loop for ever), `len == 0` of copy_stream_data (reads a term reference that is 0), the push_input_context removal of
# pl_see (a later read would wait on user_input).
# TARGETS (audit D-0238): see/1 and seen/0 are reached by test_process_streams_swipl.jl (compileFile, src/pl-qlf.jl) and
# test_qlf_swipl.jl, the streams' table, aliases and standard streams by test_open_close_swipl.jl and test_stream_swipl.jl,
# the foreign rows of `system` by test_boot_image_swipl.jl, the new PL_global_data field by test_gd_template.jl, and the
# current input/output (Scurin/Scurout) by the files of FILE4's list; fill_buffer, peek_string and copy_stream_data by
# FILE6's own file and the stream files.
T = ["test/core_lang/test_file6_swipl.jl"]
BI = "test/db/test_boot_image_swipl.jl"
STREAMS = [
    "test/files/test_open_close_swipl.jl",
    "test/files/test_stream_swipl.jl",
    "test/files/test_process_streams_swipl.jl",
]
GT = "test/db/test_gd_template.jl"
FILE4 = [
    "test/core_lang/test_file4_swipl.jl",
    "test/core_lang/test_q10_swipl.jl",
    "test/core_lang/test_write_cells.jl",
    "test/core_lang/test_blob.jl",
    "test/core_lang/test_tabling_tbl_sdg_upstream_swipl.jl",
    "test/core_text/test_write_family_swipl.jl",
    "test/core_text/test_canonical_readatom_swipl.jl",
    "test/core_text/test_roundtrip_swipl.jl",
    "test/files/test_qlf_swipl.jl",
    "test/files/test_seek_swipl.jl",
]
ALL = T + [BI] + STREAMS + [GT] + FILE4          # see/seen/tell/told and the stream-context flags
BUF = T + [BI] + STREAMS                         # fill_buffer, peek_string, copy_stream_data
TARGETS = ALL + ["test/files/test_file6_peek_wb.jl"]    # the baseline's (mutate_ci.py plan reads TARGETS)
F = "src/os/pl-file.jl"


def m(i, file, old, new, targets=T, **more):
    return dict(id=i, file=file, targets=targets, old=old, new=new, **more)


SEEOLD = "    setStreamContextFlag(gd, s, IO_SEE)             # set(getStreamContext(s), IO_SEE)"
TELLOLD = "    setStreamContextFlag(gd, s, IO_TELL)            # set(getStreamContext(s), IO_TELL)"
FLAGOLD = "    gd.stream_context_flags[ctx] = get(gd.stream_context_flags, ctx, 0) | flag"

MUTANTS = [
    # the flag bits, setStreamContextFlag, findStreamFromFile, freeStream
    m("FM1 IO_TELL is the bit of IO_SEE (KILL: testset 'IO_TELL and IO_SEE are the flag bits', 'tell/1 flags its stream IO_TELL')",
      F, "const IO_TELL = Int(0x001)", "const IO_TELL = Int(0x002)", ALL),
    m("FM2 setStreamContextFlag replaces the flags instead of adding (KILL: testset 'a stream opened by open/3 has no flag until setStreamContextFlag sets one, and the flags are OR-ed')",
      F, FLAGOLD, "    gd.stream_context_flags[ctx] = flag", ALL),
    m("FM3 findStreamFromFile stops at the first closed entry of the table (KILL: row t21, t5 after earlier rows closed streams)",
      F, "        s === nothing && continue\n        fn = fileNameStream(gd, s)",
      "        s === nothing && return nothing\n        fn = fileNameStream(gd, s)", ALL),
    m("FM4 findStreamFromFile takes any stream that has a file name (KILL: row t22, testset 'see/1 flags its stream IO_SEE')",
      F, "        if fn !== nothing && sym_key(fn) == sym_key(name) &&\n            (_stream_context_flags(gd, s.context) & flags) != 0",
      "        if fn !== nothing &&\n            (_stream_context_flags(gd, s.context) & flags) != 0", ALL),
    m("FM5 findStreamFromFile ignores the flags (KILL: testset 'a stream opened by open/3 has no flag until setStreamContextFlag sets one', row t5)",
      F, "(_stream_context_flags(gd, s.context) & flags) != 0",
      "true", ALL),
    m("FM6 findStreamFromFile wants every asked flag (KILL: testset 'see/1 flags its stream IO_SEE and seen/0 forgets the flag')",
      F, "(_stream_context_flags(gd, s.context) & flags) != 0",
      "(_stream_context_flags(gd, s.context) & flags) == flags", ALL),
    m("FM7 freeStream keeps the flags of a closed stream (KILL: testsets 'see/1 flags its stream ...', 'tell/1 flags its stream ...')",
      F, "        delete!(gd.stream_context_flags, s.context) # ctx->flags\n",
      "\n", ALL),
    # see/1, seen/0, seeing/1
    m("FM8 see/1 looks for a stream opened by tell/1 (KILL: row t21)",
      F, "s = findStreamFromFile(gd, a, IO_SEE)", "s = findStreamFromFile(gd, a, IO_TELL)", ALL),
    m("FM9 see/1 flags its stream IO_TELL (KILL: row t21, testset 'see/1 flags its stream IO_SEE')",
      F, SEEOLD, SEEOLD.replace("IO_SEE)  ", "IO_TELL) ", 1), ALL),
    m("FM10 see/1 flags no stream (KILL: row t21, testset 'see/1 flags its stream IO_SEE')",
      F, SEEOLD, "    nothing", ALL),
    m("FM11 see/1 does not take an alias (row t27)",
      F, "get_stream_handle(ld, a, SH_ALIAS | SH_UNLOCKED)", "get_stream_handle(ld, a, SH_UNLOCKED)", T,
      equivalent="get_stream_handle (src/os/pl-file.jl:450-529) and check_stream_mode (:420-437) never read SH_ALIAS, as upstream's (pl-file.c:836-962): an alias is looked up with any flags. "
                 "Only not_a_stream (:379) reads it, for the text of an error see/1 does not ask for (no SH_ERRORS)."),
    m("FM12 see(user) makes the user's output the current input (KILL: row t23)",
      F, "ld.IO_streams[SNO_CURRENT_INPUT + 1] = Suser_input(ld)   # Scurin = Suser_input",
      "ld.IO_streams[SNO_CURRENT_INPUT + 1] = Suser_output(ld)   # Scurin = Suser_input", ALL),
    m("FM13 seen/0 does not close the stream (KILL: rows t27, t29)",
      F, "    s !== nothing && return closeStream(ld, s)\n\n    return symbol_no_stream(ld, mk_sym(T, :current_input))",
      "    s !== nothing && return true\n\n    return symbol_no_stream(ld, mk_sym(T, :current_input))", ALL),
    m("FM14 seeing/1 always answers user (KILL: rows t20, t29)",
      F, "    if cur === Suser_input(ld)                      # Scurin == Suser_input",
      "    if true                                         # Scurin == Suser_input", ALL),
    m("FM15 seeing/1 never answers user (KILL: rows t20, t23, t31)",
      F, "    if cur === Suser_input(ld)                      # Scurin == Suser_input",
      "    if false                                        # Scurin == Suser_input", ALL),
    # tell/1, append/1, telling/1, told/0
    m("FM16 tell/1 looks for a stream opened by see/1 (KILL: row t5)",
      F, "s = findStreamFromFile(gd, a, IO_TELL)", "s = findStreamFromFile(gd, a, IO_SEE)", ALL),
    m("FM17 tell/1 flags its stream IO_SEE (KILL: row t5, testset 'tell/1 flags its stream IO_TELL')",
      F, TELLOLD, TELLOLD.replace("IO_TELL)  ", "IO_SEE)   ", 1), ALL),
    m("FM18 tell/1 pushes no output context (KILL: row t6, t19)",
      F, "        pushOutputContext(ld, s)\n        return true\n    finally\n",
      "        setStandardStream(ld, SNO_CURRENT_OUTPUT, s)\n        return true\n    finally\n", ALL),
    m("FM19 tell(user) makes user_error the current output (KILL: row t7)",
      F, "            setStandardStream(ld, SNO_CURRENT_OUTPUT, Suser_output(ld))\n            return true\n        end\n        s = findStreamFromFile(gd, a, IO_TELL)",
      "            setStandardStream(ld, SNO_CURRENT_OUTPUT, Suser_error(ld))\n            return true\n        end\n        s = findStreamFromFile(gd, a, IO_TELL)", ALL),
    m("FM20 tell/1 opens for appending (KILL: row t2)",
      F, "return do_tell(ld, PL__t0, mk_sym(T, :write)) ? FTRUE : FFALSE",
      "return do_tell(ld, PL__t0, mk_sym(T, :append)) ? FTRUE : FFALSE", ALL),
    m("FM21 append/1 opens for writing (KILL: row t1)",
      F, "return do_tell(ld, PL__t0, mk_sym(T, :append)) ? FTRUE : FFALSE",
      "return do_tell(ld, PL__t0, mk_sym(T, :write)) ? FTRUE : FFALSE", ALL),
    m("FM22 telling/1 never answers user (KILL: rows t3, t4, t7, t18, t19)",
      F, "    if cur === Suser_output(ld)                     # Scurout == Suser_output",
      "    if false                                        # Scurout == Suser_output", ALL),
    m("FM23 telling/1 always answers user (KILL: row t4)",
      F, "    if cur === Suser_output(ld)                     # Scurout == Suser_output",
      "    if true                                         # Scurout == Suser_output", ALL),
    m("FM24 told/0 does not close the stream (KILL: rows t9, t10)",
      F, "    s !== nothing && return closeStream(ld, s) ? FTRUE : FFALSE",
      "    s !== nothing && return FTRUE", ALL),
    m("FM25 told/0 does not pop the output context (KILL: rows t6, t19)",
      F, "    popOutputContext(ld)\n\n    s !== nothing && (s.flags & SIO_NOFEOF) != 0 && return FTRUE",
      "    s !== nothing && (s.flags & SIO_NOFEOF) != 0 && return FTRUE", ALL),
    # fill_buffer/1
    m("FM26 fill_buffer/1 refuses a buffered stream (KILL: rows t40, t59, t63)",
      F, "    if (s.flags & SIO_NBUF) != 0\n        PL_release_stream(ld, s) || return FFALSE\n        return _PL_permission_error(ld, :fill_buffer",
      "    if (s.flags & SIO_NBUF) == 0\n        PL_release_stream(ld, s) || return FFALSE\n        return _PL_permission_error(ld, :fill_buffer", BUF),
    m("FM27 fill_buffer/1 consumes the first byte (KILL: rows t40, t63, testset 'fill_buffer/1 and peek_string/3 leave every byte read unread')",
      F, "        s.bufp -= 1\n    end\n    return PL_release_stream(ld, s) ? FTRUE : FFALSE\nend\n\n# PORT: pl-file.c peek_string",
      "    end\n    return PL_release_stream(ld, s) ? FTRUE : FFALSE\nend\n\n# PORT: pl-file.c peek_string", BUF),
    # peek_string/3
    m("FM28 peek_string/3 answers all the buffer (KILL: rows t40, t41, t44, t45, t51)",
      F, "PL_unify_text_range(ld, A3, text, 0, len, PL_STRING)",
      "PL_unify_text(ld, A3, 0, text, PL_STRING)", BUF),
    m("FM29 peek_string/3 answers from the second character (KILL: rows t40, t41, t44)",
      F, "PL_unify_text_range(ld, A3, text, 0, len, PL_STRING)",
      "PL_unify_text_range(ld, A3, text, 1, len, PL_STRING)", BUF),
    m("FM30 peek_string/3 leaves the end-of-file flag set (KILL: testset 'peek_string/3 doubles the buffer')",
      F, "            s.flags &= ~SIO_FEOF\n\n            text = PL_chars_t(",
      "            nothing\n\n            text = PL_chars_t(", BUF),
    m("FM31 peek_string/3 never doubles a full buffer (KILL: test_file6_peek_wb.jl; rows t61 and t62 wait for ever under it)",
      F, "        if s.limitp - s.bufp == s.bufsize\n            Ssetbuffer",
      "        if false\n            Ssetbuffer", ["test/files/test_file6_peek_wb.jl"]),
    m("FM32 peek_string/3 grows the buffer by one byte (KILL: testset 'peek_string/3 doubles the buffer')",
      F, "s.bufsize * 2", "s.bufsize + 1", BUF),
    # copy_stream_data/2,3
    m("FM33 copy_stream_data/3 copies one character too many (KILL: rows t71, t83)",
      F, "            more = n > 0                            # n-- > 0",
      "            more = n >= 0                           # n-- > 0", BUF),
    m("FM34 copy_stream_data/3 does not stop at the end of the input (KILL: row t72)",
      F, "            c == EOF && break\n", "\n", BUF),
    m("FM35 copy_stream_data/2 puts only seven bits of each character (KILL: row t77)",
      F, "            if Sputcode(c, o) < 0\n                releaseStream(i)",
      "            if Sputcode(c & 0x7f, o) < 0\n                releaseStream(i)", BUF),
    m("FM36 copy_stream_data/3 puts only seven bits of each character (KILL: row t76)",
      F, "Sputcode(c, o) < 0 && break", "Sputcode(c & 0x7f, o) < 0 && break", BUF),
    # the registrations
    m("FM37 see/1 is not registered (KILL: rows t20-t34, test_boot_image_swipl.jl count)",
      F, '    PL_extension("see", 1, pl_see1_va, PL_FA_VARARGS),\n', "\n", ALL),
    m("FM38 told/0 is not registered (KILL: rows t0-t10, test_boot_image_swipl.jl count)",
      F, '    PL_extension("told", 0, pl_told0_va, PL_FA_VARARGS),\n', "\n", ALL),
    m("FM39 fill_buffer/1 is not registered (KILL: rows t40, t55-t63, test_boot_image_swipl.jl count)",
      F, '    PL_extension("fill_buffer", 1, pl_fill_buffer1_va, PL_FA_VARARGS),\n', "\n", BUF),
    m("FM40 peek_string/3 is not registered (KILL: rows t40-t54, test_boot_image_swipl.jl count)",
      F, '    PL_extension("peek_string", 3, pl_peek_string3_va, PL_FA_VARARGS),\n', "\n", BUF),
    m("FM41 copy_stream_data/3 is not registered (KILL: rows t71-t76, test_boot_image_swipl.jl count)",
      F, '    PL_extension("copy_stream_data", 3, pl_copy_stream_data3_va, PL_FA_VARARGS),\n', "\n", BUF),
    m("FM42 copy_stream_data/2 is not registered (KILL: rows t70, t77, test_boot_image_swipl.jl count)",
      F, '    PL_extension("copy_stream_data", 2, pl_copy_stream_data2_va, PL_FA_VARARGS),\n', "\n", BUF),
]
