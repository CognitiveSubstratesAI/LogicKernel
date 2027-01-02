# ORIGINAL: THR-A11's mutant list — no swipl-devel counterpart.
# tools/mutants/THR-A11.py — the mutation battery of THR-A11 (src/pl-read.jl: PL_is_id_start/id_continue/uppercase/decimal/layout,
# PL_toupper/tolower/totitle, mpz_from_digits, scan_decimal_mpz, scan_number_mpz, the overflow calls of scan_decimal/scan_number,
# checkASCII, PL_put_term_from_chars, PL_chars_to_term, PL_wchars_to_term), run ONCE, in CI (.github/workflows/mutation.yml;
# locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as THR-A9.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and
# `targets`. Killed by test/core_lang/test_thr_a11_swipl.jl (each id names its testset).
# Verdicts: written by the battery, not yet run.
# Every `old` was counted exactly once in src/pl-read.jl at wip/thra3 before this file was written (python3 -I str.count, no Julia
# run): RE-FIT any that `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the A11 test, plus the two files that read numbers past Int64 through scan_decimal / scan_number
# (`grep -rlw "scan_decimal\|scan_number\|str_number\|atom_number" test`): test/core_lang/test_read_swipl.jl (atom_number/2 against
# swipl over big, grouped and based texts) and test/core_text/test_read.jl (whole terms). The other hits (test_float_write_swipl.jl,
# test_fli_unify_cells.jl, test_builtins_cells.jl, test/files/test_load_swipl.jl) call atom_number/2 on small numbers or floats only
# and never reach the big-integer scanners. No test outside the A11 test calls the PL_is_* / PL_to* wrappers, mpz_from_digits,
# checkASCII or the chars-to-term family (grep -rlw over src/ and test/: src/pl-read.jl, the manifest, the A11 test).
# NOT LISTED (with its reason):
#   * PL_put_term_from_chars' number shortcut (the `len >= 1 && ... digit` test, the last-byte test, `_PL_put_number`, the EOS copy):
#     the reader reads the same number from the same text, so removing the shortcut changes no answer: EQUIVALENT (speed only);
#     the `e == len + 1` test is the one part the answer shows ("1x2"), and has its mutant.
#   * the shortcut's `e == len + 1` test taken as `e == len` and its first-byte test for '-' taken as '+' (the old M47, M56):
#     the reader reads the same number from the same text: EQUIVALENT, no mutant.
#   * `PL_put_variable(ld, t)` before the read: `t` is a fresh variable: EQUIVALENT.
#   * `!rval && rd.has_exception`'s second operand: a failed read always carries an exception here: EQUIVALENT.
#   * the digit character of the mpz scanners as `'0' + d`: the same text: EQUIVALENT.
TARGETS_A11 = ["test/core_lang/test_thr_a11_swipl.jl"]
TARGETS_NUM = [
    "test/core_lang/test_thr_a11_swipl.jl",
    "test/core_lang/test_read_swipl.jl",
    "test/core_text/test_read.jl",
]
# the baseline job's list: the union of every mutant's targets (a mutate_ci.py plan rule)
TARGETS = TARGETS_NUM
RD = "src/pl-read.jl"
MUTANTS = [
    # ---- the classifiers (testset "the Unicode classifiers") ----
    dict(id="A11-M1 PL_is_id_start is the continue test (KILL classifiers)", file=RD, targets=TARGETS_A11,
         old="PL_is_id_start(chr::Int)::Bool = pl_cat_is_id_start(PlCatW(chr))",
         new="PL_is_id_start(chr::Int)::Bool = pl_cat_is_id_continue(PlCatW(chr))"),
    dict(id="A11-M2 PL_is_id_continue is the start test (KILL classifiers)", file=RD, targets=TARGETS_A11,
         old="PL_is_id_continue(chr::Int)::Bool = pl_cat_is_id_continue(PlCatW(chr))",
         new="PL_is_id_continue(chr::Int)::Bool = pl_cat_is_id_start(PlCatW(chr))"),
    dict(id="A11-M3 PL_is_uppercase takes the atom start (KILL classifiers)", file=RD, targets=TARGETS_A11,
         old="PL_is_uppercase(chr::Int)::Bool = PlCatW(chr) == U_CAT_ID_START_VARIABLE",
         new="PL_is_uppercase(chr::Int)::Bool = PlCatW(chr) == U_CAT_ID_START_ATOM"),
    dict(id="A11-M4 PL_is_uppercase is every letter (KILL classifiers)", file=RD, targets=TARGETS_A11,
         old="PL_is_uppercase(chr::Int)::Bool = PlCatW(chr) == U_CAT_ID_START_VARIABLE",
         new="PL_is_uppercase(chr::Int)::Bool = pl_cat_is_id_start(PlCatW(chr))"),
    dict(id="A11-M5 PL_is_decimal takes the layout category (KILL classifiers)", file=RD, targets=TARGETS_A11,
         old="PL_is_decimal(chr::Int)::Bool = PlCatW(chr) == U_CAT_DECIMAL",
         new="PL_is_decimal(chr::Int)::Bool = PlCatW(chr) == U_CAT_LAYOUT"),
    dict(id="A11-M6 PL_is_decimal is ASCII only (KILL classifiers)", file=RD, targets=TARGETS_A11,
         old="PL_is_decimal(chr::Int)::Bool = PlCatW(chr) == U_CAT_DECIMAL",
         new="PL_is_decimal(chr::Int)::Bool = 0x30 <= chr <= 0x39"),
    dict(id="A11-M7 PL_is_layout takes the decimal category (KILL classifiers)", file=RD, targets=TARGETS_A11,
         old="PL_is_layout(chr::Int)::Bool = PlCatW(chr) == U_CAT_LAYOUT",
         new="PL_is_layout(chr::Int)::Bool = PlCatW(chr) == U_CAT_DECIMAL"),
    dict(id="A11-M8 PL_is_layout is ASCII blanks only (KILL classifiers)", file=RD, targets=TARGETS_A11,
         old="PL_is_layout(chr::Int)::Bool = PlCatW(chr) == U_CAT_LAYOUT",
         new="PL_is_layout(chr::Int)::Bool = chr == 0x20 || chr == 0x0a"),
    # ---- the case maps (testset "PL_toupper / PL_tolower / PL_totitle") ----
    dict(id="A11-M9 PL_toupper lowers (KILL case maps)", file=RD, targets=TARGETS_A11,
         old="PL_toupper(chr::Int)::Int = pl_toupper(chr)", new="PL_toupper(chr::Int)::Int = pl_tolower(chr)"),
    dict(id="A11-M10 PL_tolower uppers (KILL case maps)", file=RD, targets=TARGETS_A11,
         old="PL_tolower(chr::Int)::Int = pl_tolower(chr)", new="PL_tolower(chr::Int)::Int = pl_toupper(chr)"),
    dict(id="A11-M11 PL_totitle is the uppercase (KILL case maps: U+01C6)", file=RD, targets=TARGETS_A11,
         old="PL_totitle(chr::Int)::Int = pl_totitle(chr)", new="PL_totitle(chr::Int)::Int = pl_toupper(chr)"),
    dict(id="A11-M12 PL_totitle is the lowercase (KILL case maps)", file=RD, targets=TARGETS_A11,
         old="PL_totitle(chr::Int)::Int = pl_totitle(chr)", new="PL_totitle(chr::Int)::Int = pl_tolower(chr)"),
    dict(id="A11-M13 PL_toupper is the identity (KILL case maps)", file=RD, targets=TARGETS_A11,
         old="PL_toupper(chr::Int)::Int = pl_toupper(chr)", new="PL_toupper(chr::Int)::Int = chr"),
    # ---- mpz_from_digits (testset "mpz_from_digits") ----
    dict(id="A11-M14 mpz_from_digits ignores the sign (KILL mpz_from_digits)", file=RD, targets=TARGETS_NUM,
         old="n.mpz = negative ? -v : v", new="n.mpz = v"),
    dict(id="A11-M15 mpz_from_digits negates the positive (KILL mpz_from_digits)", file=RD, targets=TARGETS_NUM,
         old="n.mpz = negative ? -v : v", new="n.mpz = negative ? v : -v"),
    dict(id="A11-M16 mpz_from_digits reads base 10 (KILL mpz_from_digits)", file=RD, targets=TARGETS_NUM,
         old="v = tryparse(BigInt, String(copy(b)); base=base)", new="v = tryparse(BigInt, String(copy(b)); base=10)"),
    dict(id="A11-M17 mpz_from_digits answers a bad digit with NUM_ERROR (KILL mpz_from_digits)", file=RD, targets=TARGETS_A11,
         old="        clearNumber(n)\n        return NUM_IOVERFLOW", new="        clearNumber(n)\n        return NUM_ERROR"),
    dict(id="A11-M18 mpz_from_digits accepts a bad digit (KILL mpz_from_digits)", file=RD, targets=TARGETS_A11,
         old="    if v === nothing\n        clearNumber(n)", new="    if v === nothing && false\n        clearNumber(n)"),
    dict(id="A11-M19 mpz_from_digits leaves the type an integer (KILL mpz_from_digits)", file=RD, targets=TARGETS_A11,
         old="    n.type = V_MPZ\n    v = tryparse", new="    n.type = V_INTEGER\n    v = tryparse"),
    # ---- scan_decimal_mpz (testset "scan_decimal_mpz") ----
    dict(id="A11-M20 scan_decimal_mpz drops the grouped flag (KILL scan_decimal_mpz)", file=RD, targets=TARGETS_NUM,
         old="        ok || break\n        s = s2\n        grouped = true\n    end\n\n    buf = Vector{UInt8}(undef, count)",
         new="        ok || break\n        s = s2\n    end\n\n    buf = Vector{UInt8}(undef, count)"),
    dict(id="A11-M21 scan_decimal_mpz answers the start index (KILL scan_decimal_mpz)", file=RD, targets=TARGETS_NUM,
         old="return (rc, rc == NUM_OK ? s : s0, grouped)", new="return (rc, s0, grouped)"),
    dict(id="A11-M22 scan_decimal_mpz drops the sign (KILL scan_decimal_mpz)", file=RD, targets=TARGETS_NUM,
         old="rc = mpz_from_digits(buf, 10, negative, n)", new="rc = mpz_from_digits(buf, 10, false, n)"),
    dict(id="A11-M23 scan_decimal_mpz reads base 16 (KILL scan_decimal_mpz)", file=RD, targets=TARGETS_NUM,
         old="rc = mpz_from_digits(buf, 10, negative, n)", new="rc = mpz_from_digits(buf, 16, negative, n)"),
    dict(id="A11-M24 scan_decimal_mpz takes the digit one off (KILL scan_decimal_mpz: the non-ASCII zero)", file=RD,
         targets=TARGETS_A11,
         old="buf[o] = UInt8(digit_chars[c - zero + 1])", new="buf[o] = UInt8(digit_chars[c - zero + 2])"),
    dict(id="A11-M25 scan_decimal_mpz ends the number at a group separator (KILL scan_decimal_mpz)", file=RD,
         targets=TARGETS_NUM,
         old="    rc = mpz_from_digits(buf, 10, negative, n)\n    return (rc, rc == NUM_OK ? s : s0, grouped)",
         new="    rc = mpz_from_digits(buf, 10, negative, n)\n    return (rc, rc == NUM_OK ? s - 1 : s0, grouped)"),
    # ---- scan_number_mpz (testset "scan_number_mpz") ----
    dict(id="A11-M26 scan_number_mpz answers the start index (KILL scan_number_mpz)", file=RD, targets=TARGETS_NUM,
         old="return (rc, rc == NUM_OK ? q : q0)", new="return (rc, q0)"),
    dict(id="A11-M27 scan_number_mpz drops the sign (KILL scan_number_mpz)", file=RD, targets=TARGETS_NUM,
         old="rc = mpz_from_digits(buf, base, negative, n)", new="rc = mpz_from_digits(buf, base, false, n)"),
    dict(id="A11-M28 scan_number_mpz reads base 10 (KILL scan_number_mpz)", file=RD, targets=TARGETS_NUM,
         old="rc = mpz_from_digits(buf, base, negative, n)", new="rc = mpz_from_digits(buf, 10, negative, n)"),
    dict(id="A11-M29 scan_number_mpz takes the digit one off (KILL scan_number_mpz)", file=RD, targets=TARGETS_NUM,
         old="buf[o] = UInt8(digit_chars[d + 1])", new="buf[o] = UInt8(digit_chars[d + 2])"),
    dict(id="A11-M30 scan_number_mpz stops at a digit separator (KILL scan_number_mpz)", file=RD, targets=TARGETS_NUM,
         old="        ok || break\n        q = q2\n    end\n\n    buf = Vector{UInt8}(undef, count)",
         new="        break\n        q = q2\n    end\n\n    buf = Vector{UInt8}(undef, count)"),
    # ---- the overflow calls (testset "scan_decimal / scan_number") ----
    dict(id="A11-M31 scan_decimal scans on from the current digit (KILL scan_decimal)", file=RD, targets=TARGETS_NUM,
         old="return scan_decimal_mpz(b, s0, zero, negative, n, grouped)",
         new="return scan_decimal_mpz(b, s, zero, negative, n, grouped)"),
    dict(id="A11-M32 scan_decimal forgets the groups seen (KILL scan_decimal)", file=RD, targets=TARGETS_NUM,
         old="return scan_decimal_mpz(b, s0, zero, negative, n, grouped)",
         new="return scan_decimal_mpz(b, s0, zero, negative, n, false)",
         equivalent="src/pl-read.jl:scan_decimal: scan_decimal_mpz restarts at s0 and sets grouped at every skipped separator, so the caller's grouped is false whenever none lies in the number; condition: scan_decimal_mpz keeps restarting at the start of the number (audit D-1575, evidence/KILL3/equiv.md); resuming mid-number makes this a kill row"),
    dict(id="A11-M33 scan_decimal passes the sign as positive (KILL scan_decimal)", file=RD, targets=TARGETS_NUM,
         old="return scan_decimal_mpz(b, s0, zero, negative, n, grouped)",
         new="return scan_decimal_mpz(b, s0, zero, false, n, grouped)"),
    dict(id="A11-M34 scan_number scans on from the current digit (KILL scan_number)", file=RD, targets=TARGETS_NUM,
         old="return scan_number_mpz(bf, q0, negative, b, n)", new="return scan_number_mpz(bf, q, negative, b, n)"),
    dict(id="A11-M35 scan_number passes the sign as positive (KILL scan_number)", file=RD, targets=TARGETS_NUM,
         old="return scan_number_mpz(bf, q0, negative, b, n)", new="return scan_number_mpz(bf, q0, false, b, n)"),
    dict(id="A11-M36 scan_number passes base 10 (KILL scan_number)", file=RD, targets=TARGETS_NUM,
         old="return scan_number_mpz(bf, q0, negative, b, n)", new="return scan_number_mpz(bf, q0, negative, 10, n)"),
    # ---- checkASCII (testset "checkASCII") ----
    dict(id="A11-M37 checkASCII: 128 is still ASCII (KILL checkASCII)", file=RD, targets=TARGETS_A11,
         old="        if c >= 0x80\n            n = PL_new_term_ref(ld)", new="        if c > 0x80\n            n = PL_new_term_ref(ld)"),
    dict(id="A11-M38 checkASCII: 127 is not ASCII (KILL checkASCII)", file=RD, targets=TARGETS_A11,
         old="        if c >= 0x80\n            n = PL_new_term_ref(ld)", new="        if c >= 0x7f\n            n = PL_new_term_ref(ld)"),
    dict(id="A11-M39 checkASCII prints an error (KILL checkASCII)", file=RD, targets=TARGETS_A11,
         old="printMessage(ld, :warning, _message_term(ld, :non_ascii, n, ty))",
         new="printMessage(ld, :error, _message_term(ld, :non_ascii, n, ty))"),
    dict(id="A11-M40 checkASCII swaps name and type (KILL checkASCII)", file=RD, targets=TARGETS_A11,
         old="_message_term(ld, :non_ascii, n, ty)", new="_message_term(ld, :non_ascii, ty, n)"),
    dict(id="A11-M41 checkASCII answers false for ASCII (KILL checkASCII)", file=RD, targets=TARGETS_A11,
         old="    end\n    return true\nend\n\n# PORT: pl-read.c PL_put_term_from_chars",
         new="    end\n    return false\nend\n\n# PORT: pl-read.c PL_put_term_from_chars"),
    dict(id="A11-M42 checkASCII names the bytes as UTF-8 (KILL checkASCII)", file=RD, targets=TARGETS_A11,
         old="_atom_from_text(T, String(Char.(name)))", new="_atom_from_text(T, String(copy(name)))"),
    dict(id="A11-M43 checkASCII names another warning (KILL checkASCII)", file=RD, targets=TARGETS_A11,
         old="_message_term(ld, :non_ascii, n, ty)", new="_message_term(ld, :non_latin, n, ty)"),
    # ---- PL_put_term_from_chars (testsets "the number shortcut and the reader", "the encoding flags and CVT_EXCEPTION") ----
    dict(id="A11-M44 PL_put_term_from_chars ignores len (KILL chars testset)", file=RD, targets=TARGETS_A11,
         old="len = min(len, length(s))", new="len = length(s)"),
    dict(id="A11-M45 PL_put_term_from_chars trusts an over-long len (KILL chars testset)", file=RD, targets=TARGETS_A11,
         old="len = min(len, length(s))", new="len = len"),
    dict(id="A11-M46 PL_put_term_from_chars takes a number that stops early (KILL chars testset: 1x2)", file=RD,
         targets=TARGETS_A11, old="isnum = rc == NUM_OK && e == len + 1", new="isnum = rc == NUM_OK"),
    dict(id="A11-M48 PL_put_term_from_chars reads UTF-8 as Latin-1 (KILL chars testset)", file=RD, targets=TARGETS_A11,
         old="stream.encoding = if (flags & REP_UTF8) != 0\n        ENC_UTF8\n    else",
         new="stream.encoding = if (flags & REP_UTF8) != 0\n        ENC_ISO_LATIN_1\n    else"),
    dict(id="A11-M49 PL_put_term_from_chars reads REP_MB as Latin-1 (KILL chars testset)", file=RD, targets=TARGETS_A11,
         old="((flags & REP_MB) != 0 ? ENC_ANSI : ENC_ISO_LATIN_1)",
         new="((flags & REP_MB) != 0 ? ENC_ISO_LATIN_1 : ENC_ISO_LATIN_1)"),
    dict(id="A11-M50 PL_put_term_from_chars reads Latin-1 as UTF-8 (KILL chars testset)", file=RD, targets=TARGETS_A11,
         old="((flags & REP_MB) != 0 ? ENC_ANSI : ENC_ISO_LATIN_1)",
         new="((flags & REP_MB) != 0 ? ENC_ANSI : ENC_UTF8)"),
    dict(id="A11-M51 PL_put_term_from_chars never raises (KILL chars testset: CVT_EXCEPTION)", file=RD, targets=TARGETS_A11,
         old="        if (flags & CVT_EXCEPTION) != 0\n            rval = PL_raise_exception", new="        if false\n            rval = PL_raise_exception"),
    dict(id="A11-M52 PL_put_term_from_chars always raises (KILL chars testset)", file=RD, targets=TARGETS_A11,
         old="        if (flags & CVT_EXCEPTION) != 0\n            rval = PL_raise_exception", new="        if true\n            rval = PL_raise_exception"),
    dict(id="A11-M53 PL_put_term_from_chars drops the exception term (KILL chars testset)", file=RD, targets=TARGETS_A11,
         old="        else\n            PL_put_term(ld, t, rd.exception)\n        end\n    end\n    free_read_data(rd)\n    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)\n\n    return rval",
         new="        else\n        end\n    end\n    free_read_data(rd)\n    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)\n\n    return rval"),
    dict(id="A11-M54 PL_put_term_from_chars leaves the source location moved (KILL chars testset)", file=RD, targets=TARGETS_A11,
         old="    free_read_data(rd)\n    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)\n\n    return rval",
         new="    free_read_data(rd)\n    Sclose(stream, ld)\n\n    return rval"),
    dict(id="A11-M55 PL_put_term_from_chars answers true on a syntax error (KILL chars testset)", file=RD, targets=TARGETS_A11,
         old="    copy_source_location!(ld.read_source, oldsrc)\n\n    return rval", new="    copy_source_location!(ld.read_source, oldsrc)\n\n    return true"),
    # ---- PL_chars_to_term / PL_wchars_to_term ----
    dict(id="A11-M57 PL_chars_to_term reads UTF-8 (KILL chars_to_term testset: the byte 0xE9)", file=RD, targets=TARGETS_A11,
         old="return PL_put_term_from_chars(ld, t, REP_ISO_LATIN_1, -1, s)", new="return PL_put_term_from_chars(ld, t, REP_UTF8, -1, s)"),
    dict(id="A11-M58 PL_chars_to_term reads no text (KILL chars_to_term testset)", file=RD, targets=TARGETS_A11,
         old="return PL_put_term_from_chars(ld, t, REP_ISO_LATIN_1, -1, s)", new="return PL_put_term_from_chars(ld, t, REP_ISO_LATIN_1, 0, s)"),
    dict(id="A11-M59 PL_wchars_to_term reads the text as Latin-1 (KILL chars_to_term testset)", file=RD, targets=TARGETS_A11,
         old="    text = _wchars_text(-1, s) ", new="    text = _wchars_text(-1, s); text.encoding = ENC_ISO_LATIN_1 "),
    dict(id="A11-M60 PL_wchars_to_term drops the exception term (KILL chars_to_term testset)", file=RD, targets=TARGETS_A11,
         old="    if !rc && rd.has_exception\n        PL_put_term(ld, t, rd.exception)\n    end\n    free_read_data(rd)\n    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)\n    return rc",
         new="    free_read_data(rd)\n    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)\n    return rc"),
    dict(id="A11-M61 PL_wchars_to_term leaves the source location moved (KILL chars_to_term testset)", file=RD, targets=TARGETS_A11,
         old="    free_read_data(rd)\n    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)\n    return rc", new="    Sclose(stream, ld)\n    return rc"),
    dict(id="A11-M62 PL_wchars_to_term answers true on a syntax error (KILL chars_to_term testset)", file=RD, targets=TARGETS_A11,
         old="    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)\n    return rc", new="    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)\n    return true"),
]
