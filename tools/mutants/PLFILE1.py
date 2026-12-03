# ORIGINAL: PLFILE1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PLFILE1.py - the mutation battery of put_byte/1,2, get_byte/1,2 and peek_byte/1,2 with
# getBinaryOutputStream and getBinaryInputStream (pl-file.c: src/os/pl-file.jl), and of PL_get_char's `eof` (pl-privitf.c:
# src/pl-string.jl) with the callers that pass it. Format: tools/mutate_drive.py's: `id`,
# `file`, `old` (must occur EXACTLY once), `new`, `targets`. KILL names the rows (tN) of
# test/files/test_byteio_swipl.jl (eN: of test/core_lang/test_top1b_wrap_swipl.jl) EXPECTED to fail: nothing was compiled
# or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file.
# TARGETS (audit D-0238): the mutated code is reached by test_byteio_swipl.jl; the mutants of `peek`'s byte branch also
# name the character peek tests, which run the same function.
T = ["test/files/test_byteio_swipl.jl"]
PEEK = T + [
    "test/core_lang/test_s2a_swipl.jl",
    "test/files/test_stream_swipl.jl",
]
# the position restore after a byte peek: e18 of test_top1b_wrap_swipl.jl, a peek whose buffer fill writes the prompt
RESTORE = PEEK + ["test/core_lang/test_top1b_wrap_swipl.jl"]
# get_char/2 (get_char2); PL_unify_char (the peeks, and char_type/2's character arguments)
GETCHAR = T + [
    "test/core_lang/test_lb5_swipl.jl",
    "test/core_lang/test_s2a_swipl.jl",
    "test/core_lang/test_top1b_wrap_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_stream_swipl.jl",
]
CTYPE = [
    "test/core_text/test_char_type_swipl.jl",
    "test/charset/test_umap_swipl.jl",
]
UNIFYCHAR = PEEK + CTYPE + ["test/core_lang/test_lb5_swipl.jl"]
# PL_get_char itself: every caller's tests (put_code/2, skip/2, string_code/3, format_predicate/2, char_type/2, get, peek)
PGC = GETCHAR + CTYPE + [
    "test/core_lang/test_q10_swipl.jl",
    "test/core_lang/test_string_swipl.jl",
    "test/core_lang/test_format_predicate_swipl.jl",
    "test/files/test_seek_swipl.jl",
]
TARGETS = PGC                                  # the baseline's (mutate_ci.py plan reads TARGETS): the union
F = "src/os/pl-file.jl"
S = "src/pl-string.jl"
C = "src/os/pl-ctype-pred.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


# get_byte2 from its stream-error test to its type error: get_code2 and get_char2 have the same last line, so `old`
# starts above it
GET_BYTE2_TAIL = (
    "        Sferror(s) != 0 && return streamStatus(ld, s)\n\n"
    "        PL_get_char(ld, chr, true)                  # set type-error\n"
)

MUTANTS = [
    m("PLFILE1-put-byte-upper (KILL t17, t23)", F,
      "    c = PL_get_integer(ld, byte)\n    if c === nothing || c < 0 || c > 255\n",
      "    c = PL_get_integer(ld, byte)\n    if c === nothing || c < 0 || c > 256\n"),
    m("PLFILE1-put-byte-lower (KILL t18)", F,
      "    c = PL_get_integer(ld, byte)\n    if c === nothing || c < 0 || c > 255\n",
      "    c = PL_get_integer(ld, byte)\n    if c === nothing || c < -1 || c > 255\n"),
    m("PLFILE1-binary-output-dontcare (KILL t31, t34)", F,
      "getBinaryOutputStream(ld::PL_local_data{T}, t::term_t) where {T} =\n    getOutputStream(ld, t, S_BINARY)",
      "getBinaryOutputStream(ld::PL_local_data{T}, t::term_t) where {T} =\n    getOutputStream(ld, t, S_DONTCARE)"),
    m("PLFILE1-binary-input-dontcare (KILL t29, t35)", F,
      "getBinaryInputStream(ld::PL_local_data{T}, t::term_t) where {T} =\n    getInputStream(ld, t, S_BINARY)",
      "getBinaryInputStream(ld::PL_local_data{T}, t::term_t) where {T} =\n    getInputStream(ld, t, S_DONTCARE)"),
    m("PLFILE1-get-byte-no-eof (KILL t8, t61, t62)", F,
      GET_BYTE2_TAIL, GET_BYTE2_TAIL.replace("chr, true)", "chr, false)")),
    m("PLFILE1-get-byte-no-type-error (KILL t10, t12, t13)", F,
      GET_BYTE2_TAIL,
      GET_BYTE2_TAIL.replace("        PL_get_char(ld, chr, true)                  # set type-error\n", "")),
    m("PLFILE1-peek-byte-text (KILL t2, t3, t30)", F,
      "    s = getInputStream(ld, stream, how === :byte ? S_BINARY : S_TEXT)\n",
      "    s = getInputStream(ld, stream, S_TEXT)\n", PEEK),
    # t4 reads one byte's peek and the position, which the restore below puts back: t2 and t7 read the stream again
    m("PLFILE1-peek-byte-no-ungetc (KILL t2, t7)", F,
      "        b != EOF && Sungetc(b, s)\n", "", PEEK),
    # For byteno, charno and lineno, unget_byte (pl-stream.jl) takes back what Sgetc counted for the peeked byte, so
    # reading that byte alone cannot show their restore (t2-t5 do not). What shows it: the buffer fill inside Sgetc of a
    # stream set_prolog_IO/3 wrapped writes the prompt to user_output (Sread_user, pl-file.jl), and the three user
    # streams share one position record, so the prompt moves the record being peeked: e18.
    m("PLFILE1-peek-byte-byteno (KILL e18)", F,
      "        p.byteno, p.charno, p.lineno = byteno, charno, lineno   # s->posbuf = pos\n",
      "        p.charno, p.lineno = charno, lineno   # s->posbuf = pos\n", RESTORE),
    m("PLFILE1-peek-byte-charno (KILL e18)", F,
      "        p.byteno, p.charno, p.lineno = byteno, charno, lineno   # s->posbuf = pos\n",
      "        p.byteno, p.lineno = byteno, lineno   # s->posbuf = pos\n", RESTORE),
    m("PLFILE1-peek-byte-lineno (KILL e18)", F,
      "        p.byteno, p.charno, p.lineno = byteno, charno, lineno   # s->posbuf = pos\n",
      "        p.byteno, p.charno = byteno, charno   # s->posbuf = pos\n", RESTORE),
    m("PLFILE1-peek-byte-linepos (KILL t5, e18)", F,
      "        p.linepos, p.esc_state = linepos, esc_state\n", "        p.esc_state = esc_state\n", RESTORE),
    # unget_byte discards a partly seen escape sequence (Sresetesc): the restore gives the state before the peek back
    m("PLFILE1-peek-byte-esc-state (KILL t83)", F,
      "        p.linepos, p.esc_state = linepos, esc_state\n", "        p.linepos = linepos\n", PEEK),
    # ── PL_get_char's eof (pl-privitf.c) and the callers that pass it; get_code2's is LB5-F1 (tools/mutants/LB5.py) ──
    m("PLFILE1-get-char-no-eof (KILL t38, t39, t40)", F,
      "# (c == -1: ATOM_end_of_file)\n\n        PL_get_char(ld, chr, true)",
      "# (c == -1: ATOM_end_of_file)\n\n        PL_get_char(ld, chr, false)", GETCHAR),
    m("PLFILE1-unify-char-no-eof (KILL t55, t56, t57, t58)", F,
      "    c2 = PL_get_char(ld, chr, true)\n", "    c2 = PL_get_char(ld, chr, false)\n", UNIFYCHAR),
    m("PLFILE1-eof-integer-unguarded (KILL t65, t67)", S,
      "        eof && chr == -1 && return chr\n", "        chr == -1 && return chr\n", PGC),
    m("PLFILE1-eof-any-negative (KILL t42, t53, t59)", S,
      "        eof && chr == -1 && return chr\n", "        eof && chr < 0 && return chr\n", PGC),
    m("PLFILE1-eof-atom-unguarded (KILL t66, t68)", S,
      "        eof && sym_key(name) == sym_key(mk_sym(T, :end_of_file)) && return -1\n",
      "        sym_key(name) == sym_key(mk_sym(T, :end_of_file)) && return -1\n", PGC),
    m("PLFILE1-eof-any-atom (KILL t43, t54, t60)", S,
      "        eof && sym_key(name) == sym_key(mk_sym(T, :end_of_file)) && return -1\n",
      "        eof && return -1\n", PGC),
    # KILL names rows of test/core_text/test_char_type_swipl.pl here
    m("PLFILE1-ctype-get-char-ex-no-eof (KILL t11, t12, t13)", C,
      "    return PL_get_char(ld, t, true)\n", "    return PL_get_char(ld, t, false)\n", CTYPE),
]
