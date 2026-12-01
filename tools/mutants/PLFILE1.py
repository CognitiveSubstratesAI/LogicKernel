# ORIGINAL: PLFILE1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PLFILE1.py - the mutation battery of put_byte/1,2, get_byte/1,2 and peek_byte/1,2 with
# getBinaryOutputStream and getBinaryInputStream (pl-file.c: src/os/pl-file.jl). Format: tools/mutate_drive.py's: `id`,
# `file`, `old` (must occur EXACTLY once), `new`, `targets`. KILL names the rows (tN) of
# test/files/test_byteio_swipl.jl EXPECTED to fail: nothing was compiled or run, the verdicts are the battery's. Every
# `old` was counted to occur exactly once in its file.
# TARGETS (audit D-0238): the mutated code is reached by test_byteio_swipl.jl; the mutants of `peek`'s byte branch also
# name the character peek tests, which run the same function.
T = ["test/files/test_byteio_swipl.jl"]
PEEK = T + [
    "test/core_lang/test_s2a_swipl.jl",
    "test/files/test_stream_swipl.jl",
]
TARGETS = PEEK                                 # the baseline's (mutate_ci.py plan reads TARGETS)
F = "src/os/pl-file.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


# get_byte2 from its stream-error test to its type error: get_code2 has the same last lines, so `old` starts above them
GET_BYTE2_TAIL = (
    "        Sferror(s) != 0 && return streamStatus(ld, s)\n\n"
    "        i = PL_get_integer(ld, chr)\n"
    "        a = PL_get_atom(ld, chr)\n"
    "        (i == -1 || (a !== nothing && sym_key(a) == sym_key(mk_sym(T, :end_of_file)))) &&\n"
    "            return false\n"
    "        PL_get_char(ld, chr)                        # set type-error\n"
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
    m("PLFILE1-get-byte-minus-one (KILL t8)", F,
      GET_BYTE2_TAIL, GET_BYTE2_TAIL.replace("(i == -1 ||", "(i == -3 ||")),
    m("PLFILE1-get-byte-no-type-error (KILL t10, t12, t13)", F,
      GET_BYTE2_TAIL, GET_BYTE2_TAIL.replace("        PL_get_char(ld, chr)                        # set type-error\n", "")),
    m("PLFILE1-peek-byte-text (KILL t2, t3, t30)", F,
      "    s = getInputStream(ld, stream, how === :byte ? S_BINARY : S_TEXT)\n",
      "    s = getInputStream(ld, stream, S_TEXT)\n", PEEK),
    # t4 reads one byte's peek and the position, which the restore below puts back: t2 and t7 read the stream again
    m("PLFILE1-peek-byte-no-ungetc (KILL t2, t7)", F,
      "        b != EOF && Sungetc(b, s)\n", "", PEEK),
    # By reading, expected to survive (equivalent): the only byte that moves lineno in Supdatepos is '\n' (a pending
    # escape sequence is aborted by it, Supdateesc), and unget_byte (pl-stream.jl) takes that line back itself; after a
    # byte was read from the buffer Sungetc has room for it. t4 is the row that reads lineno after a peeked '\n'.
    m("PLFILE1-peek-byte-lineno (KILL t4)", F,
      "        p.byteno, p.charno, p.lineno = byteno, charno, lineno   # s->posbuf = pos\n",
      "        p.byteno, p.charno = byteno, charno   # s->posbuf = pos\n", PEEK),
    m("PLFILE1-peek-byte-linepos (KILL t5)", F,
      "        p.linepos, p.esc_state = linepos, esc_state\n", "        p.esc_state = esc_state\n", PEEK),
]
