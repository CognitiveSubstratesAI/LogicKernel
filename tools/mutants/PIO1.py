# ORIGINAL: PIO1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PIO1.py - the mutation battery of fill_buffer/1, read_pending_codes/3, read_pending_chars/3 and peek_string/3
# with read_pending_input, re_buffer, skip_cr, get_ucs2_buf, peek_string_text and MAX_PENDING (pl-file.c: src/os/pl-file.jl)
# and unifyDiffList (pl-privitf.c: same file). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once),
# `new`, `targets`. KILL names the rows (tN) of test/files/test_pio_swipl.pl EXPECTED to fail: nothing was compiled or run,
# the verdicts are the battery's. Every `old` was counted to occur exactly once in its file.
# TARGETS (audit D-0238): the mutated code is reached by test/files/test_pio_swipl.jl alone: a per-directory grep of test/*/
# for `fill_buffer|read_pending_|peek_string|stream_to_lazy|phrase_from_file|pure_input` finds no other test file, and
# test_pio_swipl.jl runs both programs (test_pio_swipl.pl and test_pio_lazy_swipl.pl, whose rows t7 and t9 also reach
# read_pending_input through library(pure_input)).
# Not reached by any row (a survivor here would be a row to add, not a weak test; no mutant below targets them): skip_cr's
# DETECT and DOS branches (the rows' streams are in POSIX newline mode: t13 keeps the carriage return), the illegal-sequence
# errors of the UTF-8 and UTF-16 branches, the ENC_WCHAR sign, peek_string on an ASCII or wchar stream, the clearing of
# SIO_FEOF at the end of peek_string, fill_buffer's end-of-stream test (t27 answers the same either way), re_buffer's memmove
# branch, peek_string's buffer doubling (a mutant of it can make the loop block forever: left out of the list).
T = ["test/files/test_pio_swipl.jl"]
TARGETS = T
F = "src/os/pl-file.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


# the position restore after a failed unification, from its first line to the last (t29)
RESTORE_BYTE = "        q.byteno, q.charno, q.lineno = pos0.byteno, pos0.charno, pos0.lineno\n"
OCTET_LOOP = "        for i in 1:n\n            c = Int(buf[i])\n"
WCHAR_COUNT = "        count = n ÷ 4\n"
UTF16_REBUF = (
    "            s.position !== nothing && (s.position.byteno = pos0.byteno + done)\n"
    "            re_buffer(s, buf, done + 1, n - done)\n"
)
UTF16_DONE = (
    "                    c2 = get_ucs2_buf(buf, us, be)\n"
    "                    done += 2\n"
    "                    us += 2\n"
)
BE_UNITS = "        return (Int(buf[us + 1]) << 8) + Int(buf[us + 2])\n"
LE_UNITS = "        return (Int(buf[us + 2]) << 8) + Int(buf[us + 1])\n"
ENC_BRANCH = "enc == ENC_OCTET || enc == ENC_ISO_LATIN_1 || enc == ENC_ASCII\n"
COPY_LEFTOVER = "    copyto!(s.mem, s.bufp, from, fi, len)\n    s.limitp = s.bufp + len\n"

MUTANTS = [
    # ---- MAX_PENDING
    m("PIO1-max-pending-small (KILL t6, t10, t11, t12, t14, t15, t16)", F,
      "const MAX_PENDING = SIO_BUFSIZE\n", "const MAX_PENDING = 7\n"),
    # ---- unifyDiffList
    m("PIO1-diff-tail-dropped (KILL t1, t2, t3, t8, t30)", F,
      "    return PL_unify(ld, l, tail)\n", "    return true\n"),
    m("PIO1-diff-chars-flipped (KILL t2, t8, t30; the code rows t1, t3-t7, t9-t16)", F,
      "        if chars\n            PL_unify_atom(ld, h, codeToAtom(T, c)) || return false\n",
      "        if !chars\n            PL_unify_atom(ld, h, codeToAtom(T, c)) || return false\n"),
    m("PIO1-diff-integer-unchecked (KILL t29)", F,
      "            PL_unify_integer(ld, h, c) || return false\n",
      "            PL_unify_integer(ld, h, c) || true\n"),
    m("PIO1-diff-last-item-dropped (KILL t1, t2, t3, t5, t6)", F,
      "    for c in items\n        PL_unify_list(ld, l, h, l) || return false\n",
      "    for c in items[1:(end - 1)]\n        PL_unify_list(ld, l, h, l) || return false\n"),
    # ---- the end of the stream
    m("PIO1-eof-nil-dropped (KILL t1, t4, t27)", F,
      "PL_unify(ld, list, tail) && PL_unify_nil(ld, list)\n",
      "PL_unify(ld, list, tail)\n"),
    m("PIO1-eof-tail-dropped (KILL t1, t4, t27)", F,
      "streamStatus(ld, s) && PL_unify(ld, list, tail) && PL_unify_nil(ld, list)\n",
      "streamStatus(ld, s) && PL_unify_nil(ld, list)\n"),
    # ---- the encodings of one byte per character
    m("PIO1-octet-last-byte-dropped (KILL t7, t8, t9)", F,
      OCTET_LOOP, "        for i in 1:(n - 1)\n            c = Int(buf[i])\n"),
    m("PIO1-octet-byteno (KILL t7, t8, t9, t13)", F,
      "        s.position !== nothing && (s.position.byteno = pos0.byteno + n)\n",
      "        s.position !== nothing && (s.position.byteno = pos0.byteno + n + 1)\n"),
    m("PIO1-octet-position-skipped (KILL t7, t8, t9)", F,
      "            s.position !== nothing && S__fupdatefilepos_getc(s, c)\n            push!(codes, c)\n        end\n"
      "        s.position !== nothing && (s.position.byteno = pos0.byteno + n)\n",
      "            push!(codes, c)\n        end\n"
      "        s.position !== nothing && (s.position.byteno = pos0.byteno + n)\n"),
    m("PIO1-octet-branch-no-latin1 (KILL t7)", F,
      ENC_BRANCH, "enc == ENC_OCTET || enc == ENC_ASCII\n"),
    m("PIO1-octet-branch-no-ascii (KILL t8)", F,
      ENC_BRANCH, "enc == ENC_OCTET || enc == ENC_ISO_LATIN_1\n"),
    m("PIO1-octet-branch-no-octet (KILL t9)", F,
      ENC_BRANCH, "enc == ENC_ISO_LATIN_1 || enc == ENC_ASCII\n"),
    # ---- skip_cr
    m("PIO1-skip-cr-always (KILL t13)", F,
      "    return false\nend\n\n# PORT: pl-file.c get_ucs2 as get_ucs2_buf\n",
      "    return true\nend\n\n# PORT: pl-file.c get_ucs2 as get_ucs2_buf\n"),
    # ---- UTF-8: the two passes and the incomplete tail
    m("PIO1-utf8-complete-at-end (KILL t6, t15)", F,
      "                    if ec <= es\n", "                    if ec < es\n"),
    m("PIO1-utf8-incomplete-read (KILL t15)", F,
      "                    if ec <= es\n", "                    if ec <= es + 2\n"),
    m("PIO1-utf8-byteno (KILL t6, t15)", F,
      "            s.position !== nothing && (s.position.byteno = pos0.byteno + (us - 1))\n",
      "            s.position !== nothing && (s.position.byteno = pos0.byteno + count)\n"),
    m("PIO1-utf8-leftover-length (KILL t15)", F,
      "            re_buffer(s, buf, us, es - us)\n", "            re_buffer(s, buf, us, es - us - 1)\n"),
    m("PIO1-utf8-leftover-start (KILL t15)", F,
      "            re_buffer(s, buf, us, es - us)\n", "            re_buffer(s, buf, us + 1, es - us)\n"),
    # ---- re_buffer
    m("PIO1-re-buffer-limit (KILL t15, t16)", F,
      COPY_LEFTOVER, "    copyto!(s.mem, s.bufp, from, fi, len)\n    s.limitp = s.bufp + len + 1\n"),
    m("PIO1-re-buffer-from (KILL t15, t16)", F,
      COPY_LEFTOVER, "    copyto!(s.mem, s.bufp, from, fi + 1, len)\n    s.limitp = s.bufp + len\n"),
    # ---- UTF-16
    m("PIO1-utf16-endian-flag (KILL t10, t11, t16)", F,
      "        be = enc == ENC_UTF16BE\n", "        be = enc == ENC_UTF16LE\n"),
    m("PIO1-utf16-be-units (KILL t11)", F,
      BE_UNITS, "        return (Int(buf[us + 2]) << 8) + Int(buf[us + 1])\n"),
    m("PIO1-utf16-le-units (KILL t10, t16)", F,
      LE_UNITS, "        return (Int(buf[us + 1]) << 8) + Int(buf[us + 2])\n"),
    m("PIO1-utf16-last-unit (KILL t10, t11)", F,
      "        while us + 2 <= n\n", "        while us + 2 < n\n"),
    m("PIO1-utf16-pair-at-end (KILL t10, t11)", F,
      "            if IS_UTF16_LEAD(c)\n                if us + 2 <= n\n",
      "            if IS_UTF16_LEAD(c)\n                if us + 2 < n\n"),
    m("PIO1-utf16-trail-test-negated (KILL t10, t11)", F,
      "                    if IS_UTF16_TRAIL(c2)\n", "                    if !IS_UTF16_TRAIL(c2)\n"),
    m("PIO1-utf16-pair-order (KILL t10, t11)", F,
      "utf16_decode(c, c2)", "utf16_decode(c2, c)"),
    m("PIO1-utf16-done-of-pair (KILL t10, t11, t16)", F,
      UTF16_DONE, "                    c2 = get_ucs2_buf(buf, us, be)\n                    us += 2\n"),
    m("PIO1-utf16-leftover-length (KILL t16)", F,
      UTF16_REBUF,
      "            s.position !== nothing && (s.position.byteno = pos0.byteno + done)\n"
      "            re_buffer(s, buf, done + 1, n - done - 1)\n"),
    # ---- ENC_WCHAR
    m("PIO1-wchar-count (KILL t12)", F, WCHAR_COUNT, "        count = n ÷ 2\n"),
    m("PIO1-wchar-byte-two-shift (KILL t12)", F,
      "(Int(buf[4i + 2]) << 8)", "(Int(buf[4i + 2]) << 7)"),
    m("PIO1-wchar-done (KILL t12)", F,
      "        done = count * 4\n", "        done = count * 4 + 4\n"),
    # ---- the failed unification: the stream is put back (t29)
    m("PIO1-restore-seek-dropped (KILL t29)", F,
      "    Sseek64(s, off0, SIO_SEEK_SET)                      # failure: TBD: error?\n",
      "    off0                                                # failure: TBD: error?\n"),
    m("PIO1-restore-charno (KILL t29)", F,
      RESTORE_BYTE,
      "        q.byteno, q.charno, q.lineno = pos0.byteno, q.charno, pos0.lineno\n"),
    m("PIO1-restore-lineno (KILL t29)", F,
      RESTORE_BYTE,
      "        q.byteno, q.charno, q.lineno = pos0.byteno, pos0.charno, q.lineno + 1\n"),
    m("PIO1-restore-linepos (KILL t29)", F,
      "        q.linepos, q.esc_state = pos0.linepos, pos0.esc_state\n",
      "        q.linepos, q.esc_state = q.linepos, pos0.esc_state\n"),
    # ---- peek_string/3
    m("PIO1-peek-text-length (KILL t18, t19)", F,
      "    nb = s.limitp - s.bufp\n", "    nb = s.limitp - s.bufp - 1\n"),
    m("PIO1-peek-enough-flipped (KILL t17, t18, t19, t31)", F,
      "            if text.length >= len\n", "            if text.length <= len\n"),
    m("PIO1-peek-unread-dropped (KILL t17, t31)", F,
      "        s.bufp -= 1\n    end\nend\n\n# PORT: pl-file.c fill_buffer as pl_fill_buffer1_va\n",
      "    end\nend\n\n# PORT: pl-file.c fill_buffer as pl_fill_buffer1_va\n"),
    # ---- fill_buffer/1
    m("PIO1-fill-unread-dropped (KILL t1, t28, t31)", F,
      "        S__fillbuf(s) < 0 && return streamStatus(ld, s) ? FTRUE : FFALSE\n        s.bufp -= 1\n    end\n    return streamStatus(ld, s) ? FTRUE : FFALSE\n",
      "        S__fillbuf(s) < 0 && return streamStatus(ld, s) ? FTRUE : FFALSE\n    end\n    return streamStatus(ld, s) ? FTRUE : FFALSE\n"),
    m("PIO1-fill-nbuf-allowed (KILL t32)", F,
      "    if (s.flags & SIO_NBUF) != 0\n        streamStatus(ld, s) || return FFALSE\n",
      "    if false\n        streamStatus(ld, s) || return FFALSE\n"),
    m("PIO1-fill-nbuf-no-error (KILL t32)", F,
      "            ld, \"\", 0, \"\", ERR_PERMISSION, mk_sym(T, :fill_buffer), mk_sym(T, :stream), PL__t0\n        )\n        return FFALSE\n",
      "            ld, \"\", 0, \"\", ERR_PERMISSION, mk_sym(T, :fill_buffer), mk_sym(T, :stream), PL__t0\n        )\n        return FTRUE\n"),
]
