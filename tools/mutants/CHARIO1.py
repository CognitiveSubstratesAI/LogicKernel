# ORIGINAL: CHARIO1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/CHARIO1.py - the mutation battery of get_char/1, peek_char/1 and peek_code/1,2 (pl-file.c:
# src/os/pl-file.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# KILL names the rows (tN, cN) of test/files/test_byteio_swipl.jl EXPECTED to fail: nothing was compiled or run, the
# verdicts are the battery's. Every `old` was counted to occur exactly once in its file.
# TARGETS (audit D-0238): test_byteio_swipl.jl holds the rows that call the four predicates.
T = ["test/files/test_byteio_swipl.jl"]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
F = "src/os/pl-file.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("CHARIO1-get-char1-peeks (KILL c1)", F,
      "return get_char2(ld, 0, PL__t0) ? FTRUE : FFALSE",
      "return peek(ld, 0, PL__t0, :char) ? FTRUE : FFALSE"),
    m("CHARIO1-peek-char1-code (KILL c2)", F,
      "return peek(ld, 0, PL__t0, :char) ? FTRUE : FFALSE",
      "return peek(ld, 0, PL__t0, :code) ? FTRUE : FFALSE"),
    m("CHARIO1-peek-char1-reads (KILL c2, c11)", F,
      "return peek(ld, 0, PL__t0, :char) ? FTRUE : FFALSE",
      "return get_char2(ld, 0, PL__t0) ? FTRUE : FFALSE"),
    m("CHARIO1-peek-code1-char (KILL c3, c5)", F,
      "return peek(ld, 0, PL__t0, :code) ? FTRUE : FFALSE",
      "return peek(ld, 0, PL__t0, :char) ? FTRUE : FFALSE"),
    m("CHARIO1-peek-code1-reads (KILL c3, c16)", F,
      "return peek(ld, 0, PL__t0, :code) ? FTRUE : FFALSE",
      "return get_code2(ld, 0, PL__t0) ? FTRUE : FFALSE"),
    m("CHARIO1-peek-code2-char (KILL t69, t70)", F,
      "return peek(ld, PL__t0, PL__t0 + 1, :code) ? FTRUE : FFALSE",
      "return peek(ld, PL__t0, PL__t0 + 1, :char) ? FTRUE : FFALSE"),
    m("CHARIO1-peek-code2-reads (KILL t69, t75)", F,
      "return peek(ld, PL__t0, PL__t0 + 1, :code) ? FTRUE : FFALSE",
      "return get_code2(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE"),
]
