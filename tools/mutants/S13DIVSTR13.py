# ORIGINAL: S13DIVSTR13's mutant list: no swipl-devel counterpart.
# Mutation battery of set_stream/2, read_pending_input, wait_for_input/3 and the marked lines of os/pl-file.c that got their rows
# in S13DIVSTR13.
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
# Without a row: Sgetcode_intr's errno (the mutant repeats the read for ever) and L_FILE around `$stream_property'/2.
OLD = [
    "test/files/test_s13divstr13_swipl.jl",
    "test/files/test_s13divstr12_swipl.jl",
    "test/files/test_s13divstr11_swipl.jl",
    "test/files/test_s13divstr10_swipl.jl",
    "test/files/test_file1_rest.jl",
    "test/files/test_seek_swipl.jl",
    "test/core_lang/test_file6_swipl.jl",
]
N = ["test/core_lang/test_s13mut15.jl"]
TARGETS = OLD + N
F = "src/os/pl-file.jl"


def m(id, old, new, file=F, targets=OLD):
    return dict(id="DIVSTR13-" + id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("P1 a peeked UTF-16 text is not canonicalised again (KILL peek_len)",
      "                    PL_canonicalise_text_ex(ld, text) &&\n                    PL_unify_text_range(",
      "                    PL_unify_text_range("),
    m("P2 the bytes left over are lost (KILL re_buffer's set)",
      "    s.limitp = s.bufp + len\n    return nothing\n", "    s.limitp = s.bufp\n    return nothing\n"),
    m("P3 a detecting stream does not become a DOS one (KILL pend_cr)",
      "            s.newline = SIO_NL_DOS\n            return true\n", "            return true\n"),
    m("W1 a buffered stream is not ready at once (KILL wait_buffer)",
      "                from_buffer += 1\n", "                from_buffer += 0\n"),
    m("W2 a negative time waits for ever (KILL the pipe that is silent for three seconds)",
      "                PL_domain_error(ld, \"timeout\", timeout)\n                return FFALSE\n            end\n        else\n            to = 0\n",
      "                PL_domain_error(ld, \"timeout\", timeout)\n                return FFALSE\n            end\n        else\n            to = 1000000\n", targets=N),
    m("S1 only one side of a pair is set (KILL set_pair_enc)",
      "        if rc && ref.write != 0 && (flags & SS_WRITE) != 0\n",
      "        if rc && ref.read == 0 && ref.write != 0 && (flags & SS_WRITE) != 0\n"),
    m("S2 a position that is recorded again starts at line 0 (KILL set_position)",
      "            pb.byteno, pb.charno, pb.lineno, pb.linepos, pb.esc_state = 0, 0, 1, 0, 0\n",
      "            pb.byteno, pb.charno, pb.lineno, pb.linepos, pb.esc_state = 0, 0, 0, 0, 0\n"),
    m("S3 encoding(bom) succeeds without a mark (KILL set_bom)",
      "                    return (s2.flags & SIO_BOM) != 0\n", "                    return true\n"),
    m("H1 the close hook forgets nothing (KILL the host's close set)",
      "    ld === nothing || Base.invokelatest(freeStream, ld, s)\n", "    ld === nothing\n"),
    m("D1 the streams come newest first (KILL order and order_all)",
      "    streams = IOSTREAM[s for s in _query_gd(ld).stream_table if s !== nothing]\n\n    p = get_stream_property_def(ld, A1)\n",
      "    streams = reverse(IOSTREAM[s for s in _query_gd(ld).stream_table if s !== nothing])\n\n    p = get_stream_property_def(ld, A1)\n"),
    m("I1 an IRI whose hook fails has the errno of a missing file (KILL iri_no_errno)",
      "        path === nothing && return nothing\n        errno = 0\n", "        path === nothing && return nothing\n        errno = 2\n"),
]
