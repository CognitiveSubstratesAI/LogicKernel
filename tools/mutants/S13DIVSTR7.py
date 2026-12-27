# ORIGINAL: S13DIVSTR7's mutant list: no swipl-devel counterpart.
# Mutation battery of pl-text.c unify_text, PL_canonicalise_text, PL_text_recode and Sopen_text, of pl-codelist.h's list
# builders and of pl-file.c peek_string.
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
TARGETS = [
    "test/core_text/test_s13divstr7_swipl.jl",
    "test/core_text/test_atom_text_swipl.jl",
    "test/core_lang/test_string_swipl.jl",
    "test/core_lang/test_lane_d_swipl.jl",
    "test/core_lang/test_s13cv_timeout_swipl.jl",
    "test/files/test_ansi_swipl.jl",
    "test/core_lang/test_flag_encoding_swipl.jl",
    "test/core_lang/test_read_swipl.jl",
]
X = "src/os/pl-text.jl"
C = "src/os/pl-codelist.jl"
S = "src/pl-string.jl"
F = "src/os/pl-file.jl"


def m(id, file, old, new):
    return dict(id="DIVSTR7-" + id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("L1 a list's room is two words a cell (KILL the set INIT_SEQ_STRING: gTop)", C,
      "allocGlobalCells!(ld, n * 3)",
      "allocGlobalCells!(ld, n * 2)"),
    m("L2 a code list holds bytes (KILL codes_wide, u16le_wide)", C,
      "    ld.gstack[p + 1] = consInt(c)   ",
      "    ld.gstack[p + 1] = consInt(c & 0xff)   "),
    m("L3 a character list holds codes (KILL chars_wide, chars_full)", C,
      "    ld.gstack[p + 1] = _atom_word!(ld, codeToAtom(T, c)) ",
      "    ld.gstack[p + 1] = consInt(c) "),
    m("L4 the tail reference is not set (KILL pending, pending_chars, the set INIT_SEQ_STRING)", C,
      "        ld.slots[tail + 1] = makeRefG(p)                    # setHandle(tail, makeRefG(p))\n",
      ""),
    m("L5 a list without a tail reference ends unbound (KILL codes_wide, chars_wide, to_utf8)", C,
      "        ld.gstack[p] = ld.atom_nil_w                        # *p = ATOM_nil\n",
      "        ld.gstack[p] = word(0)\n"),
    m("L6 the term reference of the list stays (KILL the set INIT_SEQ_STRING: the next reference)", X,
      "            PL_reset_term_refs(ld, l)\n            return closed\n",
      "            return closed\n"),
    m("L7 a list is made of a text in any encoding (KILL the set INIT_SEQ_STRING: the error)", X,
      "elseif enc === ENC_ISO_LATIN_1 || enc === ENC_WCHAR || enc === ENC_UTF8",
      "elseif true"),
    m("L8 an ISO Latin-1 text is its whole vector (KILL the set INIT_SEQ_STRING: two cells)", X,
      "        for i in 1:(text.length)\n            push!(cps, Int(text.text[i]))",
      "        for i in eachindex(text.text)\n            push!(cps, Int(text.text[i]))"),
    m("C1 a decoded UTF-16 text is canonical (KILL u16le_pair, u16be_pair, u16le_a_pair, u16le_trail)", X,
      "            text.length = r.length                          # text->length = len\n",
      "            text.length = r.length\n            text.canonical = true\n"),
    m("C2 a string's text is canonicalised once (KILL u16le_pair, u16be_pair, u16le_a_pair, u16le_trail)", X,
      "        rc = PL_canonicalise_text(text, ld)\n        rc == 1 || return text_error(ld, rc)\n        w = textToString(ld, text)",
      "        w = textToString(ld, text)"),
    m("R1 a code point above 0xffff is one UTF-16 unit (KILL to_u16be, to_u16le)", S,
      "            addUTF16Buffer(b, c, encoding)",
      "            addUTF16Buffer_unit(b, c, encoding)"),
    m("S1 Sopen_text leaves errno as it was (KILL the set Sopen_text)", X,
      "        Base.Libc.errno(EINVAL)\n",
      ""),
    m("S2 the stream of a text reads the whole vector (KILL the set Sopen_text: the Latin-1 text)", X,
      "txt.encoding === ENC_UTF8 ? length(txt.text) : bufsize_text(txt, txt.length)",
      "length(txt.text)"),
    m("P1 peek_string takes a text that is not canonical (KILL own_u16, own_u16_latin, own_u16_pair)", F,
      "                    PL_canonicalise_text_ex(ld, text) &&\n                    PL_unify_text_range(",
      "                    PL_unify_text_range("),
]
