# DRAFT of tools/mutants/CHEAPROWS.py (the cap hook stopped agent 1 before it could write tools/mutants/): copy to tools/mutants/CHEAPROWS.py, add the
# header lines (ORIGINAL: line, what each id kills, TARGETS reasoning, "every old counted once"), RUN the count check (python3 -I: every `old` occurs
# EXACTLY once in its file, new != old, no duplicate id) and fix any `old` the real files do not match: NOTHING here was counted.
NS = "test/core_text/test_null_stream_swipl.jl"
TARGETS = [NS]
STREAM = "src/os/pl-stream.jl"
FILE = "src/os/pl-file.jl"


def m(id, old, new, targets=[NS], file=FILE, eq=None):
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
# NOTE: the old of CR1-O6 may occur more than once in pl-file.jl (open/3,4 end alike): FIT IT (add the preceding `Snullfunctions` lines) when counting.
# CR1-O1..O4 share one `old` (fine: one mutant per run, each old occurs once).
