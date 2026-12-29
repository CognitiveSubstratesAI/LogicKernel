# ORIGINAL: S13DIVSTR8's mutant list: no swipl-devel counterpart.
# Mutation battery of the room of a text's list (pl-codelist.h INIT_SEQ_STRING, pl-fli.c PL_put_list_ncodes and PL_put_list_nchars), of
# pl-file.c controlWrappedIO's caller and of pl-read.c PL_wchars_to_term.
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
TARGETS = [
    "test/core_text/test_s13divstr8_swipl.jl",
    "test/core_text/test_s13divstr7_swipl.jl",
    "test/core_lang/test_g1gc_safe_points.jl",
    "test/core_lang/test_string_swipl.jl",
    "test/core_lang/test_thr_a11_swipl.jl",
    "test/core_lang/test_remgap2.jl",
    "test/core_lang/test_unas1.jl",
    "test/core_lang/test_top1b_wrap_swipl.jl",
    "test/files/test_s13divstr_fileno_swipl.jl",
    "test/files/test_stream_filter_swipl.jl",
]
X = "src/os/pl-text.jl"
C = "src/os/pl-codelist.jl"
F = "src/pl-fli.jl"
S = "src/os/pl-stream.jl"
R = "src/pl-read.jl"


def m(id, file, old, new):
    return dict(id="DIVSTR8-" + id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("G1 a text's list asks for no room (KILL codes_big .. codes_bound, g43 to g46)", C,
      "    ensureGlobalSpace(ld, n * 3, ALLOW_GC, :INIT_SEQ_STRING) || return 0   # G1-GC safe point: INIT_SEQ_STRING\n",
      ""),
    m("G2 the room is asked without a collection (KILL codes_major, chars_major, g43 to g46)", C,
      "ensureGlobalSpace(ld, n * 3, ALLOW_GC, :INIT_SEQ_STRING)",
      "ensureGlobalSpace(ld, n * 3, 0, :INIT_SEQ_STRING)"),
    m("G3 the room is one word a character (KILL codes_big: 2 MB fit)", C,
      "ensureGlobalSpace(ld, n * 3, ALLOW_GC, :INIT_SEQ_STRING)",
      "ensureGlobalSpace(ld, n, ALLOW_GC, :INIT_SEQ_STRING)"),
    m("G4 unify_text goes on after the error (KILL codes_big: a write at position 0)", X,
      "            p0 == 0 && return false ",
      "            p0 < 0 && return false "),
    m("G5 PL_put_list_ncodes does not collect (KILL the set PL_put_list_ncodes: gc_safe_hits)", F,
      "ensureGlobalSpace(ld, len * 3, ALLOW_GC, :PL_put_list_ncodes)",
      "ensureGlobalSpace(ld, len * 3, 0, :PL_put_list_ncodes)"),
    m("G6 PL_put_list_nchars does not collect (KILL the set PL_put_list_nchars: gc_safe_hits)", F,
      "ensureGlobalSpace(ld, len * 3, ALLOW_GC, :PL_put_list_nchars)",
      "ensureGlobalSpace(ld, len * 3, 0, :PL_put_list_nchars)"),
    m("W1 a wrapped stream's control is its own function's (KILL the set controlWrappedIO: 0 once wrapped)", S,
      "    if s.wrapped !== nothing\n        rc = controlWrappedIO(",
      "    if false\n        rc = controlWrappedIO("),
    m("W2 a wrapped stream without a control function has none (KILL the set controlWrappedIO: 0 once wrapped)", S,
      "        return rc == SCONTROL_NONE ? 0 : rc ",
      "        return rc "),
    m("W3 a wrapped stream's own answer is lost (KILL the set controlWrappedIO: SIO_LASTERROR gives -1)", S,
      "        return rc == SCONTROL_NONE ? 0 : rc ",
      "        return 0 "),
    m("R1 PL_wchars_to_term reads behind the first zero (KILL chars_to_term testset: a, 0, b)", R,
      "    text = _wchars_text(-1, s) ",
      "    text = _wchars_text(length(s), s) "),
]
