# ORIGINAL: CTYPE1's mutant list — no swipl-devel counterpart.
# tools/mutants/CTYPE1.py — the mutation battery of CTYPE1 (pl-ctype.c: mkctype, initUnicodeAtoms, initEncoding,
# initCharTypes, iswctype, modify_case_latin_1_to_wide), run ONCE, in CI (.github/workflows/mutation.yml; locally:
# tools/mutate.sh run). Format: tools/mutate_drive.py's (as COMP3B.py): `id`, `file`, `old` (must occur EXACTLY once), `new`,
# optional `equivalent` and `targets`. Killed by test/core_text/test_ctype1_swipl.jl (testsets c01-c06, named in each id's
# KILL); the two rows on modify_case_atom's call of the function are in the TARGETS of test_ctype_text_swipl.jl as well,
# which runs the case predicates through a program (D-0238: every test file that exercises the mutated code).
# The `old` strings are written against the formatted source (`tools/warm.sh fmt` ran): RE-FIT any that a later fmt rewraps.
# NOT LISTED (each with its reason):
#   * initEncoding's `#if __APPLE__` branch (`Sys.isapple()`): false on the CI host, so a mutant of it cannot differ.
#   * mkctype's `fname = Symbol(:f_is_, name)`: a different prefix breaks the load of the test's helper module, which is an
#     error before any verdict, not a kill row.
#   * the `sizehint!` in modify_case_latin_1_to_wide: a capacity hint, no observable effect.
TARGETS = ["test/core_text/test_ctype1_swipl.jl", "test/core_text/test_ctype_text_swipl.jl"]
A = "src/os/pl-ctype.jl"
B = "src/os/pl-ctype-pred.jl"
MUTANTS = [
    # ── mkctype ──
    dict(id="CTYPE1-K1 mkctype tests `== 0` (KILL c01)", file=A,
         old="                return (Int(PL_ctype_flags(chr)) & Int($mask)) != 0\n",
         new="                return (Int(PL_ctype_flags(chr)) & Int($mask)) == 0\n"),
    dict(id="CTYPE1-K2 mkctype ORs the mask in, so every character passes (KILL c01)", file=A,
         old="                return (Int(PL_ctype_flags(chr)) & Int($mask)) != 0\n",
         new="                return (Int(PL_ctype_flags(chr)) | Int($mask)) != 0\n"),
    dict(id="CTYPE1-K3 mkctype ignores the mask and tests any flag (KILL c01)", file=A,
         old="                return (Int(PL_ctype_flags(chr)) & Int($mask)) != 0\n",
         new="                return Int(PL_ctype_flags(chr)) != 0\n"),
    # ── initUnicodeAtoms ──
    dict(id="CTYPE1-U1 initUnicodeAtoms answers NFC (KILL c02)", file=A,
         old="initUnicodeAtoms()::Sunicode_atoms_t = S_UATOMS_ACCEPT\n",
         new="initUnicodeAtoms()::Sunicode_atoms_t = S_UATOMS_NFC\n"),
    dict(id="CTYPE1-U2 initUnicodeAtoms answers REJECT (KILL c02)", file=A,
         old="initUnicodeAtoms()::Sunicode_atoms_t = S_UATOMS_ACCEPT\n",
         new="initUnicodeAtoms()::Sunicode_atoms_t = S_UATOMS_REJECT\n"),
    # ── initEncoding, initCharTypes ──
    dict(id="CTYPE1-E1 initEncoding calls init_locale when the cell is set, not when it is empty (KILL c03)", file=B,
         old="    if _ld_encoding[] == ENC_UNKNOWN                        # !LD->encoding\n",
         new="    if _ld_encoding[] != ENC_UNKNOWN                        # !LD->encoding\n"),
    dict(id="CTYPE1-E2 initEncoding answers UTF-8 without asking the locale (KILL c03: LC_ALL=C gives ENC_ANSI)", file=B,
         old="        _ld_encoding[] = init_locale()\n",
         new="        _ld_encoding[] = ENC_UTF8\n"),
    dict(id="CTYPE1-E3 initEncoding never keeps the answer (KILL c03)", file=B,
         old="        _ld_encoding[] = init_locale()\n",
         new="        return init_locale()\n"),
    dict(id="CTYPE1-E4 initEncoding answers the cell before it is filled (KILL c03)", file=B,
         old="    end\n\n    return _ld_encoding[]\nend\n",
         new="    end\n\n    return ENC_UNKNOWN\nend\n"),
    dict(id="CTYPE1-E5 initCharTypes does not call initEncoding (KILL c03)", file=B,
         old="function initCharTypes()::Nothing\n    initEncoding()\n",
         new="function initCharTypes()::Nothing\n    nothing\n"),
    # ── iswctype ──
    dict(id="CTYPE1-W1 iswctype takes an unknown class for a known one (KILL c04)", file=B,
         old="    if t == 0\n        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :type), A2)\n",
         new="    if t != 0\n        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :type), A2)\n"),
    dict(id="CTYPE1-W2 iswctype inverts the answer (KILL c04)", file=B,
         old="(Cuint, Culong), UInt32(chr), t) != 0 ? FTRUE : FFALSE\n",
         new="(Cuint, Culong), UInt32(chr), t) == 0 ? FTRUE : FFALSE\n"),
    dict(id="CTYPE1-W3 iswctype names the wrong error culprit (KILL c04)", file=B,
         old="        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :type), A2)\n        return FFALSE\n    end\n\n    return ccall((:iswctype",
         new="        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :class), A2)\n        return FFALSE\n    end\n\n    return ccall((:iswctype"),
    dict(id="CTYPE1-W4 iswctype never fails on a bad character (KILL c04)", file=B,
         old="    chr = PL_get_char_ex(ld, A1, false)\n    chr === nothing && return FFALSE\n    s = _ctype_chars(ld, A2)\n",
         new="    chr = PL_get_char_ex(ld, A1, false)\n    chr === nothing && (chr = 0)\n    s = _ctype_chars(ld, A2)\n"),
    dict(id="CTYPE1-W5 iswctype reads the class from the first argument (KILL c04)", file=B,
         old="    s = _ctype_chars(ld, A2)\n    s === nothing && return FFALSE\n\n    t = ccall((:wctype",
         new="    s = _ctype_chars(ld, A1)\n    s === nothing && return FFALSE\n\n    t = ccall((:wctype"),
    # ── modify_case_latin_1_to_wide and its call ──
    dict(id="CTYPE1-L1 modify_case_latin_1_to_wide maps down to upper (KILL c05, c06)", file=B,
         old="            utf8_put_char(bytes, ftolower(c))\n",
         new="            utf8_put_char(bytes, ftoupper(c))\n"),
    dict(id="CTYPE1-L2 modify_case_latin_1_to_wide maps up to lower (KILL c05, c06)", file=B,
         old="            utf8_put_char(bytes, ftoupper(c))\n",
         new="            utf8_put_char(bytes, ftolower(c))\n"),
    dict(id="CTYPE1-L3 modify_case_latin_1_to_wide swaps the direction (KILL c05, c06)", file=B,
         old="    if down\n        for c in cin\n            utf8_put_char(bytes, ftolower(c))\n",
         new="    if !down\n        for c in cin\n            utf8_put_char(bytes, ftolower(c))\n"),
    dict(id="CTYPE1-L4 modify_case_latin_1_to_wide counts its bytes as characters (KILL c05)", file=B,
         old="    return PL_chars_t(bytes, length(cin), ENC_UTF8, false)\n",
         new="    return PL_chars_t(bytes, length(bytes), ENC_UTF8, false)\n"),
    dict(id="CTYPE1-L5 modify_case_latin_1_to_wide marks its text canonical (KILL c05)", file=B,
         old="    return PL_chars_t(bytes, length(cin), ENC_UTF8, false)\n",
         new="    return PL_chars_t(bytes, length(cin), ENC_UTF8, true)\n"),
    dict(id="CTYPE1-L6 modify_case_latin_1_to_wide drops the last character (KILL c05)", file=B,
         old="    if down\n        for c in cin\n            utf8_put_char(bytes, ftolower(c))\n        end\n",
         new="    if down\n        for c in cin[1:(end - 1)]\n            utf8_put_char(bytes, ftolower(c))\n        end\n"),
    dict(id="CTYPE1-L7 modify_case_atom hands the opposite direction to the function (KILL c06)", file=B,
         old="        res = modify_case_latin_1_to_wide(cin, down)\n",
         new="        res = modify_case_latin_1_to_wide(cin, !down)\n"),
]
