# ORIGINAL: S13MB1's mutant list: no swipl-devel counterpart.
# Mutation battery of the locale's multibyte texts (ENC_ANSI: REP_MB). Format: tools/mutate_drive.py's. Run once, in CI.
# NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TXT = "src/os/pl-text.jl"
FLI = "src/pl-fli.jl"
STR = "src/pl-string.jl"
TARGETS = [
    "test/core_lang/test_string_swipl.jl",
    "test/core_lang/test_fli_api1_cells.jl",
    "test/core_lang/test_fli8_wb.jl",
    "test/core_lang/test_fli9_wb.jl",
    "test/core_lang/test_fli10_wb.jl",
    "test/core_lang/test_fli_cla_wb.jl",
    "test/core_lang/test_lane_d_swipl.jl",
    "test/core_text/test_text_promote_demote.jl",
]
MUTANTS = [
    dict(id='S13MB1-A1 _ansi_code_points accepts a NUL (KILL sa006: the bytes a 0 b are a syntax error)',
         file=TXT, targets=TARGETS,
         old='(rc == -1 || rc == 0) && return ERR_TEXT_ILLEGAL_MULTIBYTE_SEQUENCE',
         new='rc == -1 && return ERR_TEXT_ILLEGAL_MULTIBYTE_SEQUENCE'),
    dict(id='S13MB1-A2 _ansi_code_points accepts a text that ends inside a sequence (KILL sa005, the 0xc3 atom row)',
         file=TXT, targets=TARGETS,
         old='return partial ? ERR_TEXT_INCOMPLETE_MULTIBYTE_SEQUENCE : cps',
         new='return cps'),
    dict(id='S13MB1-C1 PL_canonicalise_text: an ENC_ANSI text above 0x7f is wide (KILL the é row: ENC_ISO_LATIN_1)',
         file=TXT, targets=TARGETS,
         old='if any(>(0xff), r_ansi)                         # wide',
         new='if any(>(0x7f), r_ansi)                         # wide'),
    dict(id='S13MB1-R1 _mb_text_recode counts the NUL in the length (KILL PL_atom_mbchars REP_MB: 2 bytes)',
         file=TXT, targets=TARGETS,
         old='pop!(b)                                             # sizeOfBuffer(b)-1',
         new='nothing                                             # sizeOfBuffer(b)-1'),
    dict(id='S13MB1-R2 PL_mb_text raises without CVT_EXCEPTION (KILL the C locale row: exception_term == 0)',
         file=TXT, targets=TARGETS,
         old='if (flags & CVT_EXCEPTION) != 0                         # rep_error:',
         new='if true                                                 # rep_error:'),
    dict(id='S13MB1-E1 text_error: another syntax message (KILL sa004)',
         file=TXT, targets=TARGETS,
         old='return PL_syntax_error(ld, "illegal_multibyte_sequence", nothing)',
         new='return PL_syntax_error(ld, "illegal_multibyte", nothing)'),
    dict(id='S13MB1-P1 PL_put_chars reads REP_MB as Latin-1 (KILL the é PL_put_chars row)',
         file=FLI, targets=TARGETS,
         old='        ((flags & Int(REP_MB)) != 0 ? ENC_ANSI : ENC_ISO_LATIN_1)\n    end\n    text = PL_chars_t(Vector{UInt8}(s[1:len]), len, enc, false)    # text.length = len; text.canonical = false\n    flags &= ~Int(REP_UTF8 | REP_MB)                        # flags &= ~(REP_UTF8|REP_MB|REP_ISO_LATIN_1)\n    if flags == PL_ATOM',
         new='        ((flags & Int(REP_MB)) != 0 ? ENC_ISO_LATIN_1 : ENC_ISO_LATIN_1)\n    end\n    text = PL_chars_t(Vector{UInt8}(s[1:len]), len, enc, false)    # text.length = len; text.canonical = false\n    flags &= ~Int(REP_UTF8 | REP_MB)                        # flags &= ~(REP_UTF8|REP_MB|REP_ISO_LATIN_1)\n    if flags == PL_ATOM'),
    dict(id='S13MB1-T1 PL_text_recode: no ENC_ANSI source for UTF-8 (KILL the direct recode row)',
         file=STR, targets=TARGETS,
         old='        cps = if text.encoding === ENC_ANSI\n            _ansi_code_points(text.text, text.length)\n        else\n            _text_code_points(text)\n        end\n        cps isa Int && return false                     # encoding error',
         new='        cps = _text_code_points(text)\n        cps isa Int && return false                     # encoding error'),
]
