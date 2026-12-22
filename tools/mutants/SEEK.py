# ORIGINAL: SEEK's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/SEEK.py - the mutation battery of set_stream_position/2, seek/4 and set_end_of_stream/1 (pl-file.c: src/os/pl-file.jl)
# and of the seek layer under them (pl-stream.c: src/os/pl-stream.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must
# occur EXACTLY once), `new`, `targets`. KILL names the rows (tN) or testset of test/files/test_seek_swipl.jl EXPECTED to fail:
# nothing was compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file.
# TARGETS (audit D-0238): the seek code is reached by test_seek_swipl.jl alone; S__seterror also by the other stream tests.
T = ["test/files/test_seek_swipl.jl"]
STREAMS = T + [
    "test/files/test_stream_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_process_streams_swipl.jl",
    "test/core_lang/test_lb5_swipl.jl",
    "test/core_lang/test_s2a_swipl.jl",
    "test/core_text/test_read_stream_swipl.jl",
]
TARGETS = STREAMS                              # the baseline's (mutate_ci.py plan reads TARGETS)
S = "src/os/pl-stream.jl"
F = "src/os/pl-file.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("SEEK-seterror-overwrites (KILL S__seterror, string stream)", S,
      "    (s.flags & SIO_FERR) != 0 && return 0       # error already set\n    s.io_errno = errnum\n",
      "    s.io_errno = errnum\n    (s.flags & SIO_FERR) != 0 && return 0       # error already set\n", STREAMS),
    m("SEEK-seterror-no-errno (KILL S__seterror, string stream)", S,
      "    s.io_errno = errnum\n    if (s.flags & SIO_CLOSING) == 0 &&", "    if (s.flags & SIO_CLOSING) == 0 &&", STREAMS),
    m("SEEK-unit-utf16 (KILL t21-t23, Sunit_size)", S,
      "(enc == ENC_UTF16BE || enc == ENC_UTF16LE) && return 2", "(enc == ENC_UTF16BE) && return 2"),
    m("SEEK-unit-wchar (KILL Sunit_size)", S, "enc == ENC_WCHAR && return 4", "enc == ENC_WCHAR && return 1"),
    m("SEEK-hasseek-string (KILL string stream)", S,
      "    return s.functions == Siofunctions && h isa Sjulia_io && h.proc === nothing\n", "    return true\n"),
    m("SEEK-buffer-bound-low (KILL buffer testset, target 0)", S,
      "if nbufp >= s.buffer && nbufp < s.limitp", "if nbufp > s.buffer && nbufp < s.limitp"),
    m("SEEK-buffer-bound-high (KILL buffer testset, target 10)", S,
      "if nbufp >= s.buffer && nbufp < s.limitp", "if nbufp >= s.buffer && nbufp <= s.limitp"),
    m("SEEK-buffer-cur (KILL t1, t2, buffer testset)", S, "nbufp = s.bufp + pos", "nbufp = s.buffer + pos"),
    m("SEEK-buffer-set (KILL t8, t9, buffer testset)", S, "nbufp = s.bufp + (pos - now)", "nbufp = s.bufp + pos"),
    m("SEEK-no-has-seek-errno (KILL string stream, output)", S,
      "        S__seterror(s, ESPIPE)\n", "        S__seterror(s, EINVAL)\n"),
    m("SEEK-no-flush (KILL t32-t34)", S, "    Sflush(s)\n\n    s.bufp = s.buffer\n", "    s.bufp = s.buffer\n"),
    m("SEEK-keeps-input-buffer (KILL t7, t10, buffer testset)", S,
      "    (s.flags & SIO_INPUT) != 0 && (s.limitp = s.buffer)\n\n    if whence", "\n    if whence"),
    m("SEEK-update-keeps-eof (KILL t14, t15, S__seek_update)", S,
      "    s.flags &= ~(SIO_FEOF | SIO_FEOF2)                  # not on eof of file anymore\n", ""),
    m("SEEK-update-no-nolineno (KILL S__seek_update)", S,
      "s.flags |= (SIO_NOLINENO | SIO_NOLINEPOS)       # no update this", "s.flags |= SIO_NOLINEPOS"),
    m("SEEK-update-charno (KILL t20, t21, S__seek_update)", S,
      "p.charno = div(pos, Sunit_size(s))", "p.charno = pos"),
    m("SEEK-tell-ignores-input-buffer (KILL t28, t29, Stell64)", S,
      "            (s.flags & SIO_INPUT) != 0 && (off -= s.limitp - s.buffer)\n", ""),
    m("SEEK-tell-no-errno (KILL string stream, Stell64)", S,
      "    S__seterror(s, EINVAL)\n    return Int64(-1)\n", "    return Int64(-1)\n"),
    m("SEEK-memfile-errno (KILL t38, t39, t55)", S,
      "        r = Sseek_memfile64(h, pos, whence)\n        return (r, r < 0 ? EINVAL : 0)", "        r = Sseek_memfile64(h, pos, whence)\n        return (r, r < 0 ? ESPIPE : 0)"),
    m("SEEK-julia-negative (KILL t55, Sseek_julia_io)", S,
      "(target < 0 || (io isa IOBuffer && target > size)) &&", "(io isa IOBuffer && target > size) &&"),
    m("SEEK-julia-buffer-end (KILL Sseek_julia_io)", S,
      "(io isa IOBuffer && target > size)", "(io isa IOBuffer && target >= size)"),
    m("SEEK-julia-file-end (KILL t4, t5, Sseek_julia_io)", S,
      "                    size = Int64(position(io))\n                    seek(io, here)                      # a failed",
      "                    size = here\n                    seek(io, here)                      # a failed"),
    m("SEEK-julia-pipe (KILL pipe, Sseek_julia_io)", S,
      "return (Int64(-1), ESPIPE)                          # a terminal or a pipe",
      "return (Int64(-1), EINVAL)                          # a terminal or a pipe"),
    m("SEEK-pending-noblock (KILL Sread_pending)", S,
      "if s.bufp >= s.limitp && (flags & SIO_RP_BLOCK) != 0", "if s.bufp >= s.limitp"),
    m("SEEK-pending-nopos (KILL Sread_pending)", S,
      "if p !== nothing && (flags & SIO_RP_NOPOS) == 0", "if p !== nothing"),
    m("SEEK-pending-pasteof (KILL Sread_pending)", S,
      "(s.flags & SIO_FEOF) != 0 && Sfpasteof(s) != 1 && return 0", "(s.flags & SIO_FEOF) != 0 && return 0"),
    m("SEEK-spending-zero (KILL Spending)", S,
      "    s.bufp < s.limitp && return s.limitp - s.bufp\n    pending = Ref(0)\n    S_control(s, SIO_GETPENDING, pending) == 0 && return pending[]\n    return 0", "    return 0"),
    m("SEEK-repos-no-permission (KILL t85)", F,
      "if s.position === nothing || !S_has_seek_member(s)", "if !S_has_seek_member(s)"),
    m("SEEK-pos-no-byteno-check (KILL t78)", F,
      "if charno === nothing || lineno === nothing || linepos === nothing ||\n        byteno === nothing",
      "if charno === nothing || lineno === nothing || linepos === nothing"),
    m("SEEK-pos-whence (KILL t60-t62)", F,
      "Sseek64_errno(s, Int64(byteno), SIO_SEEK_SET)", "Sseek64_errno(s, Int64(byteno), SIO_SEEK_CUR)"),
    m("SEEK-pos-byteno (KILL t62)", F, "    p.byteno = byteno\n    p.charno = charno\n", "    p.charno = charno\n    p.byteno = charno\n"),
    m("SEEK-pos-charno (KILL t62)", F, "    p.charno = charno\n    p.lineno", "    p.lineno"),
    m("SEEK-pos-lineno (KILL t62-t64)", F, "p.lineno = Int(lineno % Cint)", "p.lineno = Int(lineno)"),
    m("SEEK-pos-linepos (KILL t62, t63)", F, "p.linepos = Int(linepos % Cint)", "p.linepos = Int(linepos)"),
    m("SEEK-method-eof (KILL t4, t5, t37)", F, "whence = SIO_SEEK_END\n    else", "whence = SIO_SEEK_SET\n    else"),
    m("SEEK-method-domain (KILL t45, t50)", F, "mk_sym(T, :seek_method), method", "mk_sym(T, :method), method"),
    m("SEEK-no-unit (KILL t21-t23)", F, "    off *= unit\n", ""),
    m("SEEK-einval-branch (KILL t38, t55-t58)", F, "if errnum == EINVAL\n            PL_error(", "if errnum == ESPIPE\n            PL_error("),
    m("SEEK-no-clearerr (KILL t39, t57, t58)", F, "        Sclearerr(s)\n        return FFALSE", "        return FFALSE"),
    m("SEEK-newloc-bytes (KILL t21-t23)", F, "new = div(Stell64(s), unit)", "new = Stell64(s)"),
    m("SEEK-eos-no-truncate (KILL t86, t88-t92)", F, "                truncate(io, Stell64(s))\n", ""),
    m("SEEK-eos-input (KILL t93)", F,
      "SH_OUTPUT)\n    s === nothing && return FFALSE\n\n    h = s.handle",
      "SH_INPUT)\n    s === nothing && return FFALSE\n\n    h = s.handle"),
]
