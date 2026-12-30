# ORIGINAL: S13B1C's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13B1C.py - the atom collector releases the blob of a stream (pl-file.c release_stream_ref). NOT RUN (edit-only).
# That a blob of a kept type survives where a text atom goes, and the refusal beside a live thread: B1A-M1 and B1A-M2 in S13B1A.py.
TARGETS = [
    "test/core_lang/test_s13b1c_wb.jl",
    "test/core_lang/test_s13b1a_wb.jl",
    "test/core_lang/test_file_leftrows11.jl",
    "test/files/test_file1_rest.jl",
]
F = "src/pl-fli.jl"
P = "src/os/pl-file.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('B1C-M2 a stream blob is freed without its release (KILL released: the blob of an open stream)', P,
      '    "stream",\n    release_stream_ref,\n', '    "stream",\n    nothing,\n'),
    m('B1C-M3 the write side is not released (KILL released: a stream pair)', P,
      '    w === nothing || release_stream(ld, ref, ref.write, w)\n', ''),
    m('B1C-M4 the read side is not released (KILL released: a stream pair)', P,
      '    r === nothing || release_stream(ld, ref, ref.read, r)\n', ''),
    m('B1C-M5 a stream still referenced is closed (KILL agc_close_streams: the alias)', P,
      '    if SIO_REF_COUNT(s.references[]) == 1\n        gc_close_stream', '    if true\n        gc_close_stream'),
    m('B1C-M6 the flag agc_close_streams is not asked (KILL the stream stays open)', P,
      '        doit = truePrologFlag(ld, PLFLAG_AGC_CLOSE_STREAMS)\n',
      '        doit = true\n'),
    m('SR-M1 a closed stream is not kept for its blob (KILL released: the blob of a closed stream)', P,
      '                gd.stream_erased[s.context] = s         # a stream blob still points at it\n', ''),
    m('SR-M2 release does not look for a closed stream (KILL released: the blob of a closed stream)', P,
      '        return get(gd.stream_erased, serial, nothing)\n', '        return nothing\n'),
    m('SR-M3 the entry of a released read side stays (KILL released: a stream pair closed)', P,
      '            r === nothing && _release_erased(ld, gd, ref.read)\n', ''),
    m('SR-M4 the entry of a released write side stays (KILL released: the blob of a closed stream)', P,
      '            w === nothing && _release_erased(ld, gd, ref.write)\n', ''),
    m('SR-M5 the entry goes while another holds the stream (KILL released: a second holder)', P,
      '    if s !== nothing && Sunreference_free(s)\n', '    if s !== nothing && (Sunreference(s); true)\n'),
    m('SYK-F1 the release of a pair waits for L_FILE (KILL 10.1.21: the release of a pair is refused)', P,
      '        PL_TRYLOCK(gd, L_FILE) || return nothing\n', '        PL_LOCK(gd, L_FILE)\n'),
    m('SYK-F2 handles are ordered by the output stream (KILL 10.1.21: compare_stream_ref)', P,
      '    ra.read != rb.read && return ra.read < rb.read ? -1 : 1\n', ''),
]
