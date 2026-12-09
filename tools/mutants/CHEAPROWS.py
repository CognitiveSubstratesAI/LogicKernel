# ORIGINAL: CHEAPROWS's mutant list — an LK-only list (the oracle half is test_null_stream_swipl.jl's rows n01..n13, swipl 10.1.20's values).
# tools/mutants/CHEAPROWS.py — the mutation battery of the CHEAPROWS steps (D-1348 5a), run ONCE, in CI (.github/workflows/mutation.yml;
# locally: tools/mutate.sh run, one mutant at a time under debugging only). Format: tools/mutate_drive.py's (as TOP1B.py and TRIMST.py): `id`,
# `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Verdicts: written by the battery, not yet run.
# Every `old` was counted EXACTLY once in its file at the commit that adds this list (a text count, python3 -I, no Julia); the anchors that
# span lines (`\n` + four-space indent) are RE-FIT if `tools/warm.sh fmt` rewraps them.
# ROWS 1 AND 2 (ids CR1-*, CR2-*): `open_null_stream/1` (pl-file.c nullFunctions: Swrite_null, Sread_null, Sseek_null, Sclose_null,
# pl_open_null_stream1_va; src/os/pl-stream.jl's Snullfunctions branches in S_write, S_close_wrapped, S_has_seek, S_seek64) and `flush_output/0`.
# KILL: test/core_text/test_null_stream_swipl.jl (the rows n01..n13 and the testset "flush_output/0", named in each id).
# NOT LISTED: Sread_null (its only caller is S_read_wrapped on an INPUT null stream, which open_null_stream/1 never makes: the kernel reads
# a null stream only through a mutated flag, row n10 shows the permission_error comes before it) and the `s.encoding = ENC_UTF8` line (Snew
# already sets ENC_UTF8 for SIO_TEXT: the line is the C's, CR1-O5 mutates it to ENC_OCTET).
# TARGETS (audit D-0238): every file that exercises the mutated code. Each mutant changes a `Snullfunctions` branch, open_null_stream/1 or
# flush_output/0: reached through a null stream, which three test files open on the kernel: this step's test_null_stream_swipl.jl, the
# Q10 row cb11 of test_q10_swipl.jl (`open_null_stream(S), current_blob(S2, stream), S2 == S`, its `@test_broken` removed with this
# step) and the attributed-variable row at27 of test_write_cells.jl (write_term/3 to a null stream, its `@test_broken` removed too). The
# other files that name open_null_stream (test_blob.jl, test_tabling_tbl_sdg_upstream_swipl.jl) hold it in a swipl-only program or a comment.
# ROW 4 (ids CR4-*): `'$break_pc'/3` (src/pl-comp.jl `pl_break_pc3_va`): KILL test/core_lang/test_break_pc_swipl.jl (rows p01-p08), the only
# file that calls it (the library's prolog_breakpoints.pl and prolog_coverage.pl, its upstream callers, are not loaded by the kernel's tests).
# The dispatch lines S_write, S_close_wrapped, S_has_seek and S_seek64 hold ahead of the added branches are not mutated here.
NS = "test/core_text/test_null_stream_swipl.jl"
Q10 = "test/core_lang/test_q10_swipl.jl"
WC = "test/core_lang/test_write_cells.jl"
BP = "test/core_lang/test_break_pc_swipl.jl"
NSTARGETS = [NS, Q10, WC]       # rows 1-2
TARGETS = [NS, Q10, WC, BP]
STREAM = "src/os/pl-stream.jl"
FILE = "src/os/pl-file.jl"


def m(id, old, new, targets=NSTARGETS, file=FILE, eq=None):
    d = dict(id=id, file=file, old=old, new=new, targets=targets)
    if eq:
        d["equivalent"] = eq
    return d


MUTANTS = [
    m("CR1-W1 Swrite_null: a failed write (KILL NS n01: put_char on the null stream raises an I/O error)",
      "Swrite_null(mem::Vector{UInt8}, from::Int, size::Int)::Int = size",
      "Swrite_null(mem::Vector{UInt8}, from::Int, size::Int)::Int = -1"),
    m("CR1-S1 Sseek_null: SEEK_SET lands one past the offset (KILL NS n04: seek(S, 5, bof, P) answers 6)",
      "    if whence == SIO_SEEK_SET\n        return offset\n    end",
      "    if whence == SIO_SEEK_SET\n        return offset + 1\n    end"),
    m("CR1-S3 Sseek_null: the other whence values succeed (KILL NS n05: seek(S, 0, eof, _) does not raise)",
      "    return Int64(-1)\nend\n\n# PORT: pl-file.c Sclose_null",
      "    return Int64(0)\nend\n\n# PORT: pl-file.c Sclose_null"),
    m("CR1-S4 S_seek64: the failed seek of a null stream is ESPIPE (KILL NS n05: permission_error(reposition, ...) instead of domain_error(position, 0))",
      "        r = Sseek_null(pos, whence)\n        return (r, r < 0 ? EINVAL : 0)",
      "        r = Sseek_null(pos, whence)\n        return (r, r < 0 ? ESPIPE : 0)", file=STREAM),
    m("CR1-S5 S_has_seek: a null stream cannot seek (KILL NS n04: seek/4 raises permission_error(reposition, stream, S))",
      "    s.functions == Snullfunctions && return true\n    return s.functions == Siofunctions && s.handle isa Sjulia_io",
      "    s.functions == Snullfunctions && return false\n    return s.functions == Siofunctions && s.handle isa Sjulia_io", file=STREAM),
    m("CR1-C1 Sclose_null: a failed close (KILL NS n01: close/1 raises)",
      "Sclose_null()::Int = 0", "Sclose_null()::Int = -1"),
    m("CR1-D1 S_write: no branch for the null function set (KILL NS n01: the string-stream write takes over)",
      "    s.functions == Snullfunctions && return Swrite_null(mem, from, size)\n", "", file=STREAM),
    m("CR1-D2 S_close_wrapped: no branch for the null function set (KILL NS n01: close/1 fails)",
      "    s.functions == Snullfunctions && return Sclose_null()\n", "", file=STREAM),
    m("CR1-O1 open_null_stream/1: no SIO_RECORDPOS (KILL NS n01, n02, n03, n06, n11, n13: no line position)",
      "    sflags = SIO_NBUF | SIO_RECORDPOS | SIO_OUTPUT | SIO_TEXT",
      "    sflags = SIO_NBUF | SIO_OUTPUT | SIO_TEXT"),
    m("CR1-O2 open_null_stream/1: not unbuffered (KILL NS n09: buffer(full))",
      "    sflags = SIO_NBUF | SIO_RECORDPOS | SIO_OUTPUT | SIO_TEXT",
      "    sflags = SIO_RECORDPOS | SIO_OUTPUT | SIO_TEXT"),
    m("CR1-O3 open_null_stream/1: a binary stream (KILL NS n09: type(binary))",
      "    sflags = SIO_NBUF | SIO_RECORDPOS | SIO_OUTPUT | SIO_TEXT",
      "    sflags = SIO_NBUF | SIO_RECORDPOS | SIO_OUTPUT"),
    m("CR1-O4 open_null_stream/1: an input stream (KILL NS n09: mode(read); n10)",
      "    sflags = SIO_NBUF | SIO_RECORDPOS | SIO_OUTPUT | SIO_TEXT",
      "    sflags = SIO_NBUF | SIO_RECORDPOS | SIO_INPUT | SIO_TEXT"),
    m("CR1-O5 open_null_stream/1: ENC_OCTET (KILL NS n13: U+0101 cannot be written; UNVERIFIED, the kernel's reperror raises)",
      "    s.encoding = ENC_UTF8\n    return PL_unify_stream_or_alias(ld, A1, s) ? FTRUE : FFALSE",
      "    s.encoding = ENC_OCTET\n    return PL_unify_stream_or_alias(ld, A1, s) ? FTRUE : FFALSE"),
    m("CR1-O6 open_null_stream/1: fails after making the stream (KILL NS n01..n13)",
      "    return PL_unify_stream_or_alias(ld, A1, s) ? FTRUE : FFALSE\nend\n",
      "    return FFALSE\nend\n"),
    m("CR2-F1 flush_output/0 fails (KILL NS testset flush_output/0)",
      "    return flush_output(ld, 0) ? FTRUE : FFALSE",
      "    return FFALSE"),
]
# CR1-O6's `old` was counted: it occurs once in pl-file.jl (the `Snullfunctions` row is the only one with that return).
# CR1-O1..O4 share one `old` (fine: one mutant per run, each old occurs once).

COMP = "src/pl-comp.jl"
MUTANTS += [
    m("CR4-B1 break_pc: every instruction is a break-point (KILL BP p01, p02, p03: the offsets list)",
      "        if (codeTable(op).flags & VIF_BREAK) != 0\n            if op == B_UNIFY_FIRSTVAR",
      "        if true\n            if op == B_UNIFY_FIRSTVAR", targets=[BP], file=COMP),
    m("CR4-B2 break_pc: a B_UNIFY_VAR run is not extended to its B_UNIFY_EXIT (KILL BP p02: 8-11 becomes a short range)",
      "            if op == B_UNIFY_FIRSTVAR || op == B_UNIFY_VAR\n                while true",
      "            if op == B_UNIFY_FIRSTVAR && op == B_UNIFY_VAR\n                while true", targets=[BP], file=COMP),
    m("CR4-B3 break_pc: the redo context is one past the next instruction (KILL BP p01: the enumeration skips)",
      "                return PL_retry(nextpc.pc - 1)              # ForeignRedoInt(nextpc - clause->codes)",
      "                return PL_retry(nextpc.pc)                  # ForeignRedoInt(nextpc - clause->codes)", targets=[BP], file=COMP),
    m("CR4-B4 break_pc: the start offset is 1-based (KILL BP p05, p06: 1-2 for 0-1)",
      "            if PL_unify_integer(ld, A2, PC.pc - 1) &&",
      "            if PL_unify_integer(ld, A2, PC.pc) &&", targets=[BP], file=COMP),
    m("CR4-B5 break_pc: the end offset is 1-based (KILL BP p05, p06: 2 for 1)",
      "                PL_unify_integer(ld, A3, nextpc.pc - 1)\n",
      "                PL_unify_integer(ld, A3, nextpc.pc)\n", targets=[BP], file=COMP),
    m("CR4-B6 break_pc: the first call starts at the second instruction (KILL BP p01: the 0-1 break-point is lost)",
      "    PC = Code(clause, offset + 1)                           # PC = clause->codes + offset",
      "    PC = Code(clause, offset + 2)                           # PC = clause->codes + offset", targets=[BP], file=COMP),
    m("CR4-B7 break_pc: a non-reference fails instead of raising (KILL BP p08: the type_error)",
      "    rc == 1 || return FFALSE                                # if ( PL_get_clref(A1, &clause) != true ) fail",
      "    rc == 1 || (PL_clear_exception(ld); return FFALSE)      # if ( PL_get_clref(A1, &clause) != true ) fail", targets=[BP], file=COMP),
]
