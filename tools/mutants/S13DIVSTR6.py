# ORIGINAL: S13DIVSTR6's mutant list: no swipl-devel counterpart.
# Mutation battery of the standard streams' records (pl-stream.c STDIO) and of pl-text.c PL_get_text, textToAtom and unify_text.
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
# Without a row: CRLF_MAPPING (false on every system but Windows); PL_get_text_as_atom, PL_put_chars and PL_new_atom_mbchars after a refused
# canonicalisation (FLI8-PC13, NEXT6-8).
TARGETS = [
    "test/core_text/test_s13divstr6_swipl.jl",
    "test/files/test_process_streams_swipl.jl",
    "test/core_text/test_wr2_swipl.jl",
    "test/core_lang/test_fli_api1_cells.jl",
    "test/core_text/test_atom_text_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/files/test_stream_swipl.jl",
    "test/core_text/test_write_family_swipl.jl",
    "test/files/test_qlf_swipl.jl",
    "test/core_lang/test_lb5b_prompt.jl",
    "test/core_lang/test_top1_pro.jl",
    "test/core_lang/test_top1_prompt_swipl.jl",
    "test/files/test_load_swipl.jl",
]
F = "src/os/pl-file.jl"
X = "src/os/pl-text.jl"
P = "src/pl-fli.jl"


def m(id, file, old, new):
    return dict(id="DIVSTR6-" + id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("F1 the standard streams start in line 1 (KILL process_streams: the position record)", F,
      "        s.posbuf.lineno = 0                         # what",
      "                                                    # what"),
    m("F2 a standard stream takes the flag unicode_atoms (KILL process_streams: reject)", F,
      "        s.unicode_atoms = S_UATOMS_ACCEPT           # and",
      "                                                    # and"),
    m("T1 an attributed variable is no variable under CVT_VARNOFAIL (KILL concat_both, concat_right, concat_left, concat_string)", X,
      "    (k == DU_CELL || k == DU_ATTVAR) && (flags & CVT_VARNOFAIL) != 0 &&\n",
      "    k == DU_CELL && (flags & CVT_VARNOFAIL) != 0 &&\n"),
    m("T2 the first encoding's error stays pending (KILL case_write: PL_exception)", X,
      "                enc === ENC_ISO_LATIN_1 && PL_clear_exception(ld)   #",
      "                #"),
    m("T3 REP_UTF8 does not choose the encoding (KILL case_write: the UTF-8 row)", X,
      "    encodings = (flags & REP_UTF8) != 0 ? [ENC_UTF8] : [ENC_ISO_LATIN_1, ENC_WCHAR]\n",
      "    encodings = [ENC_ISO_LATIN_1, ENC_WCHAR]\n"),
    m("T4 no second encoding (KILL case_write: the wide row; wr2)", X,
      "[ENC_ISO_LATIN_1, ENC_WCHAR]\n",
      "[ENC_ISO_LATIN_1]\n"),
    m("T5 the length of a UTF-8 text is its bytes (KILL case_write: the UTF-8 row)", X,
      "                    enc === ENC_UTF8 && (len = length(String(copy(bytes))))\n",
      ""),
    m("T6 textToAtom raises nothing (KILL textToAtom)", X,
      "        ld === nothing || text_error(ld, rc)\n",
      ""),
    m("T7 unify_text to an atom raises nothing (KILL PL_unify_text)", X,
      "        a = textToAtom(ld, text)\n        a === nothing && return false                               # text_error() raised",
      "        a = textToAtom(ld, text)\n        a === nothing && (PL_clear_exception(ld); return false)     # text_error() raised"),
    m("L1 PL_new_atom_wchars raises nothing (KILL PL_new_atom_wchars)", P,
      "    a = textToAtom(ld, txt)                                 # a = textToAtom(&txt)\n    a === nothing && return nothing\n",
      "    a = textToAtom(ld, txt)                                 # a = textToAtom(&txt)\n    a === nothing && (PL_clear_exception(ld); return nothing)\n"),
]
