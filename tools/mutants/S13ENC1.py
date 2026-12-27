# ORIGINAL: S13ENC1's mutant list: no swipl-devel counterpart.
# Mutation battery of the encoding cases of pl-text.c (src/os/pl-text.jl, src/pl-string.jl), of REP_FN (src/os/pl-file.jl) and of the
# thread name (src/pl-thread.jl). Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION, none observed.
T = "test/core_text/test_s13enc1.jl"
TARGETS = [
    T,
    "test/core_text/test_text_promote_demote.jl",
    "test/core_lang/test_string_swipl.jl",
    "test/core_lang/test_file_leftrows11.jl",
    "test/core_lang/test_thr_a7_class_a_swipl.jl",
    "test/core_lang/test_q10_swipl.jl",
]
TXT = "src/os/pl-text.jl"
STR = "src/pl-string.jl"
MUTANTS = [
    dict(id="S13ENC1-E1 text_error: the UTF-8 code raises the UTF-16 error (KILL text_error rows)", file=TXT, targets=TARGETS,
         old='return PL_syntax_error(ld, "illegal_utf8_sequence", nothing)',
         new='return PL_syntax_error(ld, "illegal_utf16_sequence", nothing)'),
    dict(id="S13ENC1-E2 text_error: the incomplete code raises the illegal multibyte error (KILL text_error rows)", file=TXT,
         targets=TARGETS,
         old='return PL_syntax_error(ld, "incomplete_multibyte_sequence", nothing)',
         new='return PL_syntax_error(ld, "illegal_multibyte_sequence", nothing)'),
    dict(id="S13ENC1-C1 _text_code_points: ENC_OCTET is not read as bytes (KILL every-encoding rows)", file=TXT, targets=TARGETS,
         old="if text.encoding === ENC_ISO_LATIN_1 || text.encoding === ENC_OCTET ||\n        text.encoding === ENC_ASCII                         # one byte a character",
         new="if text.encoding === ENC_ISO_LATIN_1 || false ||\n        text.encoding === ENC_ASCII                         # one byte a character"),
    dict(id="S13ENC1-C2 _text_code_points: the text is canonicalised in place, not on a copy (KILL read-not-rewritten row)", file=TXT,
         targets=TARGETS,
         old="t = PL_chars_t(copy(text.text), text.length, text.encoding, false)",
         new="t = text"),
    dict(id="S13ENC1-R1 PL_text_recode: an ASCII text to UTF-8 is refused (KILL recode rows)", file=STR, targets=TARGETS,
         old="text.encoding in (ENC_ASCII, ENC_ISO_LATIN_1, ENC_WCHAR, ENC_ANSI) ||",
         new="text.encoding in (ENC_ISO_LATIN_1, ENC_WCHAR, ENC_ANSI) ||"),
    dict(id="S13ENC1-R2 PL_text_recode: any source goes to UTF-16 (KILL recode rows)", file=STR, targets=TARGETS,
         old="text.encoding === ENC_ISO_LATIN_1 || text.encoding === ENC_WCHAR ||\n            error(",
         new="true ||\n            error("),
    dict(id="S13ENC1-F1 REP_FN is UTF-8 everywhere (KILL REP_FN row)", file="src/os/pl-file.jl", targets=TARGETS,
         old="const REP_FN = Sys.iswindows() ? REP_UTF8 : REP_MB",
         new="const REP_FN = REP_UTF8"),
    dict(id="S13ENC1-T1 set_os_thread_name: the text is not recoded to the locale's bytes but cut to nothing (KILL thread row)",
         file="src/pl-thread.jl", targets=TARGETS,
         old="return set_os_thread_name_from_charp(String(text.text))",
         new='return set_os_thread_name_from_charp("")'),
]
