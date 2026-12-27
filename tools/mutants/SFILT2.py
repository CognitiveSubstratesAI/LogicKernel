# ORIGINAL: SFILT2's mutant list — no swipl-devel counterpart.
# tools/mutants/SFILT2.py — the mutation battery of the stream-layer pieces the C packages (clib prolog_stream.c, hash_stream.c)
# need beyond SFILT1's filter streams: (a) pl-stream.c Sread_pending, Spending, Sfileno (S__fileno, the `fileno` field),
# (b) ENC_WCHAR in Sgetcode/Sputcode, (c) Sset_exception and the pending-exception record (src/os/pl-stream.jl), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format as SFILT1.py: `id`, `file`, `old` (EXACTLY once), `new`,
# optional `equivalent` and `targets`. Verdicts: written by the battery, not yet run. The `old` strings were checked to occur exactly
# once at wip/stream-filter (a text count, no Julia): RE-FIT any that `tools/warm.sh fmt` rewrapped.
# TARGETS (audit D-0238): the pieces' own test files first (a: test_stream_pending_swipl.jl), then the files that exercise the same
# code: the filter tests (Snew of a filter calls S__fileno), and the stream tests whose streams go through Sgetcode/Sputcode/S__close.
TP = ["test/files/test_stream_pending_swipl.jl"]
TX = [
    "test/files/test_stream_filter_swipl.jl", "test/files/test_stream_swipl.jl", "test/files/test_open_close_swipl.jl",
    "test/core_lang/test_top1b_wrap_swipl.jl", "test/core_lang/test_with_output_to_swipl.jl", "test/core_lang/test_s2a_swipl.jl",
]
TF = ["test/files/test_stream_filter_swipl.jl"]
TW = ["test/files/test_stream_wchar_swipl.jl"]
# The ENC_WCHAR branches (b) run only in TW; S__fileno runs at every filter stream's Snew (TF), the constructor default at every stream.
TE = ["test/core_lang/test_stream_exception_swipl.jl"]
S = "src/os/pl-stream.jl"
# (c) Sset_exception: the new file, then the files that reach Sclearerr/reportStreamError (the filter walks, the stream predicates, the io_warning row).
TEX = TE + ["test/files/test_stream_filter_swipl.jl", "test/files/test_stream_swipl.jl", "test/core_lang/test_s2a_swipl.jl", "test/foreign/test_exceptions_swipl.jl"]
F = "src/os/pl-file.jl"
# the baseline's (mutate_ci.py plan reads TARGETS): every file any row below runs, rows X1 .. X17 (TEX) included
M20 = ["test/core_lang/test_s13mut20.jl"]     # no boot, a process end is recorded: PL_record of the reference 0 may end the process
M17 = ["test/core_lang/test_s13mut17.jl"]
TARGETS = sorted(set(TP + TW + TX + TEX + M17 + M20))

MUTANTS = [
    # ── (a) Sread_pending ──
    dict(id="SFILT2-A1 Sread_pending's filled byte is lost: buf[1] is 0 (KILL p01, p03)",
         file=S, targets=TP,
         old="        buf[1] = c % UInt8\n",
         new="        buf[1] = 0x00\n"),
    dict(id="SFILT2-A2 Sread_pending does not shrink the limit by the filled byte: one byte too many (KILL p02)",
         file=S, targets=TP,
         old="        limit -= 1\n        done = 1\n",
         new="        done = 1\n"),
    dict(id="SFILT2-A3 Sread_pending does not count the filled byte: done stays 0 (KILL p01, p02, p03)",
         file=S, targets=TP,
         old="        limit -= 1\n        done = 1\n",
         new="        limit -= 1\n"),
    dict(id="SFILT2-A4 Sread_pending does not cap the copy at the limit (KILL p02)",
         file=S, targets=TP,
         old="    n > limit && (n = limit)\n",
         new="    nothing\n"),
    dict(id="SFILT2-A5 Sread_pending always blocks: a fresh stream is filled without SIO_RP_BLOCK (KILL p05)",
         file=S, targets=TP,
         old="    if s.bufp >= s.limitp && (flags & SIO_RP_BLOCK) != 0\n",
         new="    if s.bufp >= s.limitp\n"),
    dict(id="SFILT2-A6 Sread_pending always updates the position: SIO_RP_NOPOS is ignored (KILL p04)",
         file=S, targets=TP,
         old="    if p !== nothing && (flags & SIO_RP_NOPOS) == 0\n",
         new="    if p !== nothing\n"),
    dict(id="SFILT2-A7 Sread_pending does not count characters (KILL p01, p02, p03, p05)",
         file=S, targets=TP,
         old="            p.charno += 1\n",
         new="            nothing\n"),
    dict(id="SFILT2-A8 Sread_pending does not advance the line position (KILL p01, p02)",
         file=S, targets=TP,
         old="            update_linepos(s, Int(buf[f]))\n",
         new="            nothing\n"),
    dict(id="SFILT2-A9 Sread_pending does not consume the bytes it delivered (KILL p02, p05)",
         file=S, targets=TP,
         old="    s.bufp += n\n    return done + n\n",
         new="    return done + n\n"),
    dict(id="SFILT2-A10 Sread_pending answers the fill's -1 at a clean end of file instead of 0 (KILL p01)",
         file=S, targets=TP,
         old="            (s.flags & SIO_FEOF) != 0 && Sfpasteof(s) != 1 && return 0\n",
         new="            false && return 0\n"),
    dict(id="SFILT2-A11 Sread_pending fills only when the buffer is overrun, not when it is empty (KILL p01)",
         file=S, targets=TP,
         old="    if s.bufp >= s.limitp && (flags & SIO_RP_BLOCK) != 0\n",
         new="    if s.bufp > s.limitp && (flags & SIO_RP_BLOCK) != 0\n"),
    dict(id="SFILT2-A12 Sread_pending's position loop leaves out the filled byte (KILL p03)",
         file=S, targets=TP,
         old="        for f in 1:(done + n)\n",
         new="        for f in 1:n\n"),
    # ── (a) Spending ──
    dict(id="SFILT2-B1 Spending always asks the control function, even with bytes buffered (KILL p06)",
         file=S, targets=TP,
         old="    s.bufp < s.limitp && return s.limitp - s.bufp\n    pending = Ref(0)\n",
         new="    pending = Ref(0)\n"),
    dict(id="SFILT2-B2 Spending is off by one over the buffered bytes (KILL p02, p06)",
         file=S, targets=TP,
         old="    s.bufp < s.limitp && return s.limitp - s.bufp\n    pending = Ref(0)\n",
         new="    s.bufp < s.limitp && return s.limitp - s.bufp + 1\n    pending = Ref(0)\n"),
    dict(id="SFILT2-B3 Spending takes the control function's answer when it refuses (KILL p06)",
         file=S, targets=TP,
         old="    S_control(s, SIO_GETPENDING, pending) == 0 && return pending[]\n",
         new="    S_control(s, SIO_GETPENDING, pending) != 0 && return pending[]\n"),
    dict(id="SFILT2-B4 Spending drops the control function's number (KILL p06)",
         file=S, targets=TP,
         old="    S_control(s, SIO_GETPENDING, pending) == 0 && return pending[]\n",
         new="    S_control(s, SIO_GETPENDING, pending) == 0 && return 0\n"),
    # ── (a) Sfileno, S__fileno ──
    dict(id="SFILT2-C1 Sfileno answers the cache of a closed stream (KILL p07)",
         file=S, targets=TP,
         old=("    if s.magic != SIO_MAGIC\n"
              "        Base.Libc.errno(EINVAL)\n"
              "        return -1\n"
              "    end\n"
              "    s.fileno >= 0 && return s.fileno\n"),
         new="    s.fileno >= 0 && return s.fileno\n"),
    dict(id="SFILT2-C2 Sfileno treats descriptor 0 as none (KILL p07)",
         file=S, targets=TP,
         old="    s.fileno >= 0 && return s.fileno\n",
         new="    s.fileno > 0 && return s.fileno\n"),
    dict(id="SFILT2-C3 S__fileno takes the control function's number when it refuses (KILL p07)",
         file=S, targets=TP,
         old="        S_control(s, SIO_GETFILENO, n) == 0 && return n[]\n",
         new="        S_control(s, SIO_GETFILENO, n) != 0 && return n[]\n"),
    dict(id="SFILT2-C4 Snew of a filter does not cache the file number (KILL p07)",
         file=S, targets=TP + TF,
         old="(impl)\n    s.fileno = S__fileno(s)\n",
         new="(impl)\n    nothing\n"),
    dict(id="SFILT2-C5 S__fileno asks the control function of a closed stream (KILL p07)",
         file=S, targets=TP + TF,
         old="    if s.magic == SIO_MAGIC\n        h = s.handle\n        s.functions == Siofunctions",
         new="    if true\n        h = s.handle\n        s.functions == Siofunctions"),
    dict(id="SFILT2-C6 a stream starts with file number 0, not none (KILL p07)",
         file=S, targets=TARGETS,
         old="        -1, nothing, nothing, Int32(0), nothing, nothing, nothing, -1, nothing, 0,\n",
         new="        -1, nothing, nothing, Int32(0), nothing, nothing, nothing, 0, nothing, 0,\n"),
    # (b) ENC_WCHAR: put_code and Sgetcode are the stream2-C ports (STREAM2.py STR2C-8 .. STR2C-15 carry the rows); test_stream_wchar_swipl.jl runs them too.
    # ── (c) Sset_exception (pl-stream.jl core, pl-file.jl wrapper and reportStreamError) ──
    dict(id="SFILT2-X1 Sset_exception keeps SIO_WARN when it sets SIO_FERR (KILL e01)",
         file=S, targets=TEX,
         old="((s.flags & ~SIO_WARN) | SIO_FERR)",
         new="(s.flags | SIO_FERR)"),
    dict(id="SFILT2-X2 Sset_exception(s, nothing) keeps SIO_FERR (KILL e02)",
         file=S, targets=TEX,
         old="            (s.flags & ~(SIO_FERR | SIO_WARN))\n",
         new="            (s.flags & ~SIO_WARN)\n"),
    dict(id="SFILT2-X3 Sset_exception does not set SIO_FERR (KILL e01, e06)",
         file=S, targets=TEX,
         old="((s.flags & ~SIO_WARN) | SIO_FERR)",
         new="(s.flags & ~SIO_WARN)"),
    dict(id="SFILT2-X4 Sset_exception does not check the magic (KILL e03, e08)",
         file=S, targets=TEX,
         old="    if s.magic == SIO_MAGIC\n        nflags = if ex",
         new="    if true\n        nflags = if ex"),
    dict(id="SFILT2-X5 Sset_exception does not keep the record (KILL e01, e06, e07)",
         file=S, targets=TEX,
         old="        ex === nothing || (s.exception = Ref{AbstractStreamException}(ex))\n",
         new="        nothing\n"),
    dict(id="SFILT2-X6 Sset_exception(s, nothing) keeps the old record (KILL e02, e05, e08)",
         file=S, targets=TEX,
         old="        S__erase_exception(s, ld)\n        ex === nothing",
         new="        ex === nothing || S__erase_exception(s, ld)\n        ex === nothing"),
    dict(id="SFILT2-X7 Sset_exception goes on to the filter on the stream (KILL e04)",
         file=S, targets=TEX,
         old="        s.flags = nflags\n        return 0\n",
         new="        s.flags = nflags\n        s.upstream === nothing || return Sset_exception(s.upstream, ex, ld)\n        return 0\n"),
    dict(id="SFILT2-X8 Sclearerr does not drop the record (KILL e05)",
         file=S, targets=TEX,
         old="        Sset_exception(us, nothing, ld)\n        us = us.downstream\n",
         new="        us = us.downstream\n"),
    dict(id="SFILT2-X9 the wrapper clears a pending exception that is NOT equal (KILL e07)",
         file=F, targets=TEX,
         old="-(pending + 1), true) == CMPEX_EQUAL",
         new="-(pending + 1), true) != CMPEX_EQUAL"),
    dict(id="SFILT2-X10 the wrapper never clears the equal pending exception (KILL e07)",
         file=F, targets=TEX,
         old="        PL_clear_exception(ld)\n    end\n    return Sset_exception(s, StreamException{T}(r), ld)",
         new="        nothing\n    end\n    return Sset_exception(s, StreamException{T}(r), ld)"),
    dict(id="SFILT2-X11 the wrapper records a zero ex instead of dropping the record (KILL test_s13mut20.jl: Sset_exception(s, 0) alone)",
         file=F, targets=M20,
         old="    (s.magic == SIO_MAGIC && ex != 0) || return Sset_exception(s, nothing, ld)\n",
         new="    s.magic == SIO_MAGIC || return Sset_exception(s, nothing, ld)\n"),
    # Two equal rational trees with incomparable=error do not tell the two apart (audit D-1745 item 2): the first walk answers equal in either
    # mode (src/pl-prims.jl:1873), and the walk that can find no order starts only at `rc != CMP_EQUAL` (:1874). Two blobs whose `compare`
    # hook answers 0 do: equal in the order, not `==`.
    dict(id="SFILT2-X12 the wrapper compares with eq = false (KILL: two blobs equal in the order are not ==)",
         file=F, targets=M17,
         old="compareStandard_cells(ld, -(ex + 1), -(pending + 1), true)",
         new="compareStandard_cells(ld, -(ex + 1), -(pending + 1), false)"),
    dict(id="SFILT2-X13 reportStreamError does not look at the recorded exception (KILL e06, e07)",
         file=F, targets=TEX,
         old="            if exr !== nothing\n",
         new="            if false\n"),
    dict(id="SFILT2-X14 reportStreamError does not raise the recorded exception (KILL e06)",
         file=F, targets=TEX,
         old="                rc && (rc = PL_raise_exception(ld, ex))\n",
         new=""),
    dict(id="SFILT2-X15 reportStreamError does not Sclearerr after the recorded exception (KILL e06)",
         file=F, targets=TEX,
         old="                rc && (rc = PL_raise_exception(ld, ex))\n                Sclearerr(s, ld)\n",
         new="                rc && (rc = PL_raise_exception(ld, ex))\n"),
    dict(id="SFILT2-X16 reportStreamError does not erase the record (KILL e06b: the record keeps its atom references)",
         file=F, targets=TEX,
         old='                PL_erase(ld, (exr[]::StreamException{T}).record)    # PL_erase(s->exception)\n',
         new=""),
    dict(id="SFILT2-X17 reportStreamError raises the recorded exception over a pending one (KILL e07)",
         file=F, targets=TEX,
         old="            ld.exception_term != 0 && return false\n\n            exr",
         new="            exr"),
    # NOT a row: `ld.exception_processing = true` before the foreign frame (the spare stack for PL_recorded's overflow): no test overflows there. NOT COVERED.
]

if __name__ == "__main__":     # the text check: every `old` once, new != old
    import sys
    src = {}
    bad = 0
    for m in MUTANTS:
        t = src.setdefault(m["file"], open(m["file"]).read())
        if t.count(m["old"]) != 1 or m["new"] == m["old"]:
            print("BAD", m["id"], t.count(m["old"]))
            bad += 1
    print(len(MUTANTS), "rows,", bad, "bad")
    sys.exit(1 if bad else 0)
