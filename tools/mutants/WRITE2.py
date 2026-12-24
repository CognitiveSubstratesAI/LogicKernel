# ORIGINAL: WRITE2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/WRITE2.py - the mutation battery of WRITE2 (the 13 class A functions of pl-write.c in src/pl-write.jl: $needs_quotes,
# PutVarPrefix, PutWStringN, Sclose_lss, Swrite_lss, discard_wframe, truePrologFlagNoLD, wcs_backskip, writeAtomText, writeDictKey,
# writeReleasedBlob, write_term, writing_attvar, and pl-utf8.h text_next_char, which is in src/os/pl-stream.jl), run ONCE, in CI (.github/workflows/mutation.yml; locally:
# tools/mutate.sh run). Format: tools/mutate_drive.py's (as ZIP1.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `equivalent` and `targets`. UNTESTED, nothing compiled: verdicts are the battery's.
# Every `old` was checked to occur exactly once in its file at the wip/write2 head (a text count, no Julia).
# Killed by test/core_text/test_write_class_a_swipl.jl (groups 1-4, named in each id's KILL) and, for the write_term wrappers, by
# test_write_family_swipl.jl (write_term/2,3 rows).
# TARGETS (audit D-0238): the four write test files; the class A functions are reached by test_write_class_a_swipl.jl directly, the
# wrappers of write_term by the family test, and writeAtomText/PutWStringN/truePrologFlagNoLD sit beside code the other write tests run.
# UNREACHABLE / EQUIVALENT notes:
#  - `$needs_quotes` (needs_quotes, pl_needs_quotes1_va, src/pl-write.jl:2896-2908) is NOT registered (src/pl-write.jl:2967) and no test file
#    calls it (grep of test/core_text/*.jl is empty): no mutant is written. A row on `needs_quotes(ld, A1)` would make it reachable.
#  - PutVarName's `PutVarPrefix` call (src/pl-write.jl:735) needs `out_var_prefix(options) != 0`, which is always 0: no row reaches it.
#  - writing_attvar's `l == 0 && return false` and `h == 0 && return false` (src/pl-write.jl:1199-1203): a term-ref allocation failure, no row.
#  - Swrite_lss's upper bytes (`mem[i + 1]`, `mem[i + 2]`, `mem[i + 3]` shifts, src/pl-write.jl:2670-2677): the position only reads a character's value
#    for 8, 9, 10, 13 (Supdatepos), so a shift mutant there changes nothing any row sees (no row has U+010A or U+0A0A-like characters): not listed
#    (a TEST GAP, not an equivalent: a row with U+010A would kill it). `lss.position.linepos >= lss.width` is EQUIVALENT (WL-eq below).
#  - writeAtomText's `c < 0 && return -1` (src/pl-write.jl:2749): without it the loop never advances for an unreadable encoding (it does not end): not listed.
T = [
    "test/core_text/test_write_class_a_swipl.jl",
    "test/core_text/test_write_swipl.jl",
    "test/core_text/test_write_family_swipl.jl",
    "test/core_text/test_float_write_swipl.jl",
]
TARGETS = T + ["test/core_lang/test_lb5_swipl.jl", "test/core_lang/test_s13write3_swipl.jl"]                                    # the baseline's (mutate_ci.py plan reads TARGETS)
P = "src/pl-write.jl"
# write_size/4 writes through Swrite_lss since S13WRITE3: its rows exercise it too
TS = T + ["test/core_lang/test_lb5_swipl.jl", "test/core_lang/test_s13write3_swipl.jl"]
MUTANTS = [
    # --- truePrologFlagNoLD ---
    dict(id="WRITE2-TF truePrologFlagNoLD answers the opposite (KILL group 1: truePrologFlagNoLD)", file=P, targets=T,
         old="function truePrologFlagNoLD(ld::PL_local_data, flag::Integer)::Bool\n    return truePrologFlag(ld, flag)",
         new="function truePrologFlagNoLD(ld::PL_local_data, flag::Integer)::Bool\n    return !truePrologFlag(ld, flag)"),
    # --- PutVarPrefix ---
    dict(id="WRITE2-PV1 PutVarPrefix: the stream keeps its last character, so a space may follow the prefix (KILL group 1: PutVarPrefix `lastc == EOF`)", file=P, targets=T,
         old="Putc(prefix, options.out) || return false\n    options.out.lastc = EOF",
         new="Putc(prefix, options.out) || return false\n    nothing"),
    dict(id="WRITE2-PV2 PutVarPrefix: the open-token check is inverted (KILL group 1: PutVarPrefix `r[1]`)", file=P, targets=T,
         old="PutOpenToken(prefix, options.out, options.flags, prefix) != 0 || return false",
         new="PutOpenToken(prefix, options.out, options.flags, prefix) == 0 || return false"),
    # --- PutWStringN ---
    dict(id="WRITE2-PW1 PutWStringN: one character too few (KILL group 1: PutWStringN rows 2, 4)", file=P, targets=T,
         old="while length > 0\n        length -= 1",
         new="while length > 1\n        length -= 1"),
    dict(id="WRITE2-PW2 PutWStringN: every character is the first (KILL group 1: PutWStringN rows 2, 4)", file=P, targets=T,
         old="c = Int(str[i])",
         new="c = Int(str[1])"),
    # --- wcs_backskip ---
    dict(id="WRITE2-WB wcs_backskip steps back one too few (KILL group 1: wcs_backskip rows)", file=P, targets=T,
         old="function wcs_backskip(s::Int, len::Int)::Int\n    return s - len",
         new="function wcs_backskip(s::Int, len::Int)::Int\n    return s - len + 1"),
    # --- writing_attvar ---
    dict(id="WRITE2-WA1 writing_attvar: a list of 0 (none) is searched, a real list refused (KILL group 1: writing_attvar rows)", file=P, targets=T,
         old="attvars == 0 && return false",
         new="attvars != 0 && return false"),
    dict(id="WRITE2-WA2 writing_attvar: a different term is the one found (KILL group 1: writing_attvar `!writing_attvar(w)`)", file=P, targets=T,
         old="PL_compare(ld, h, av) == 0 && return true",
         new="PL_compare(ld, h, av) != 0 && return true"),
    # --- Swrite_lss, Sclose_lss ---
    dict(id="WRITE2-SL1 Swrite_lss: the last character of the buffer is not read (KILL group 2: every row's width, `rc == length(b)`)", file=P, targets=TS,
         old="stop = from + size",
         new="stop = from + size - 4"),
    dict(id="WRITE2-SL2 Swrite_lss: the character is read from the second byte (KILL group 2: the rows with a newline, a tab, a return)", file=P, targets=TS,
         old="UInt32(mem[i]) | (UInt32(mem[i + 1]) << 8)",
         new="UInt32(mem[i + 1]) | (UInt32(mem[i + 1]) << 8)"),
    dict(id="WRITE2-SL3 Swrite_lss: the widest line is never recorded (KILL group 2: every row's width)", file=P, targets=TS,
         old="if lss.position.linepos > lss.width",
         new="if lss.position.linepos < lss.width"),
    dict(id="WRITE2-WL-eq Swrite_lss: an equal line position replaces the width (EQUIVALENT: it assigns the same value)", file=P, targets=TS,
         old="if lss.position.linepos > lss.width",
         new="if lss.position.linepos >= lss.width",
         equivalent="src/pl-write.jl:2680-2682 - when linepos == width the assignment `lss.width = lss.position.linepos` stores the value it already holds"),
    dict(id="WRITE2-SL5 Swrite_lss: the height misses the current line (KILL group 2: rows with newlines, `_wa_height`)", file=P, targets=TS,
         old="lss.position.lineno + 1 : 0\n    if lss.width",
         new="lss.position.lineno : 0\n    if lss.width"),
    dict(id="WRITE2-SL6 Swrite_lss: a lone newline has no height (KILL group 2: the row \"\\n\" => (0, 2))", file=P, targets=TS,
         old="plus the current line).\n    height = (lss.width > 0 ||",
         new="plus the current line).\n    height = (lss.width > 0 &&"),
    dict(id="WRITE2-SL7 Swrite_lss: a width at the limit breaks the write (KILL group 2: the row with max_width(6))", file=P, targets=TS,
         old="if lss.width > lss.max_width || height > lss.max_height\n        return -1",
         new="if lss.width >= lss.max_width || height > lss.max_height\n        return -1"),
    dict(id="WRITE2-SL8 Swrite_lss: a height at the limit breaks the write (KILL group 2: the row with max_height(3))", file=P, targets=TS,
         old="if lss.width > lss.max_width || height > lss.max_height\n        return -1",
         new="if lss.width > lss.max_width || height >= lss.max_height\n        return -1"),
    dict(id="WRITE2-SC Sclose_lss answers -1 (KILL group 2: `Sclose_lss(lss) == 0`)", file=P, targets=TS,
         old="function Sclose_lss(lss::limit_size_stream)::Int\n    return 0",
         new="function Sclose_lss(lss::limit_size_stream)::Int\n    return -1"),
    # --- discard_wframe ---
    dict(id="WRITE2-DW1 discard_wframe: a WF_DICT_VALUE level keeps its order (KILL group 3: discard_wframe, first loop)", file=P, targets=T,
         old="if k == WF_DICT_TAG || k == WF_DICT_KEY || k == WF_DICT_VALUE",
         new="if k == WF_DICT_TAG || k == WF_DICT_KEY"),
    dict(id="WRITE2-DW2 discard_wframe: a WF_DICT_TAG level keeps its order (KILL group 3: discard_wframe, first loop)", file=P, targets=T,
         old="if k == WF_DICT_TAG || k == WF_DICT_KEY || k == WF_DICT_VALUE",
         new="if k == WF_DICT_KEY || k == WF_DICT_VALUE"),
    dict(id="WRITE2-DW4 discard_wframe: the order is only cleared when it is already nothing (KILL group 3: discard_wframe, first loop)", file=P, targets=T,
         old="if f.dict_order !== nothing",
         new="if f.dict_order === nothing"),
    # --- writeDictKey ---
    dict(id="WRITE2-DK1 writeDictKey: the closing brace comes one pair late (KILL group 3: writeDictKey `n >= pairs`)", file=P, targets=T,
         old="if f.n >= f.dict_pairs",
         new="if f.n > f.dict_pairs"),
    dict(id="WRITE2-DK3 writeDictKey: the next pair is the one after (KILL group 3: writeDictKey `first_key`, `first_val`)", file=P, targets=T,
         old="pl_dict_pair(options.ld, f.t, f.dict_order, f.n, f.dict_av)",
         new="pl_dict_pair(options.ld, f.t, f.dict_order, f.n + 1, f.dict_av)"),
    dict(id="WRITE2-DK4 writeDictKey: the key is written at priority 999 (KILL group 3: writeDictKey `sub.prec == 1200`)", file=P, targets=T,
         old="sub_term(f, WF_DICT_KEY, sub, f.dict_av + 0, 1200, W_KEY)",
         new="sub_term(f, WF_DICT_KEY, sub, f.dict_av + 0, 999, W_KEY)"),
    # --- text_next_char ---
    dict(id="WRITE2-TC1 text_next_char: ISO Latin-1 is a refused encoding (KILL group 4: text_next_char ISO_LATIN_1 row; writeAtomText Latin-1 rows)", file="src/os/pl-stream.jl", targets=T,
         old="if enc == ENC_ANSI || enc == ENC_ISO_LATIN_1",
         new="if enc == ENC_ANSI"),
    dict(id="WRITE2-TC3 text_next_char: UTF-8 is read as one byte per character (KILL group 4: text_next_char `€x`; writeAtomText UTF-8 rows)", file="src/os/pl-stream.jl", targets=T,
         old="_, next, cp = _PL__utf8_code_point(b, i, 0)\n        return (next, cp)",
         new="return (i + 1, _byte(b, i))"),
    # --- writeAtomText ---
    dict(id="WRITE2-AT3 writeAtomText: the narrow length includes the 0 (KILL group 4: `len = -1` row \"foo\\0xy\")", file=P, targets=T,
         old="len = z === nothing ? length(text) : z - 1",
         new="len = z === nothing ? length(text) : z"),
    dict(id="WRITE2-AT4 writeAtomText: the last character of the text is dropped (KILL group 4: every row)", file=P, targets=T,
         old="while i <= len ",
         new="while i < len "),
    dict(id="WRITE2-AT5 writeAtomText: a combining mark does not force quotes (KILL group 4: row \"a\\u0301\")", file=P, targets=T,
         old="truePrologFlagNoLD(PLFLAG_DOT_IN_ATOM)) &&\n            !text_has_combining(str)",
         new="truePrologFlagNoLD(PLFLAG_DOT_IN_ATOM))"),
    dict(id="WRITE2-AT6 writeAtomText: quoted text is written with a double quote (KILL group 4: rows \"Foo\", \"hello world\", \"a\\nb\")", file=P, targets=T,
         old="quote_c = Int('\\'')",
         new="quote_c = Int('\"')"),
    dict(id="WRITE2-AT7 writeAtomText: a quoted character counts as one, however long its escape (KILL group 4: rows \"a\\nb\", \"don't\", \"a\\\\b\")", file=P, targets=T,
         old="printed += n\n",
         new="printed += 1\n"),
    dict(id="WRITE2-AT9 writeAtomText: no character escapes (KILL group 4: rows \"a\\nb\", \"x\\ty\", \"a\\ab\")", file=P, targets=T,
         old="    flags = PL_WRT_CHARESCAPES\n    fits = if T === Int32",
         new="    flags = 0\n    fits = if T === Int32"),
    # --- writeReleasedBlob ---
    dict(id="WRITE2-RB1 writeReleasedBlob: the closing text is not `(freed)` (KILL group 4: writeReleasedBlob rows)", file=P, targets=T,
         old="PutString(\">(freed)\", options.out)",
         new="PutString(\">(free)\", options.out)"),
    # --- write_term's predicates ---
    dict(id="WRITE2-WT1 write_term/2 swaps the term and the options (KILL test_write_family_swipl.jl: the write_term/2 rows)", file=P, targets=T,
         old="return pl_write_term3(ld, 0, A1, A2) ? FTRUE : FFALSE",
         new="return pl_write_term3(ld, 0, A2, A1) ? FTRUE : FFALSE"),
    dict(id="WRITE2-WT2 write_term/3 swaps the term and the options (KILL test_write_family_swipl.jl: the write_term/3 rows)", file=P, targets=T,
         old="return pl_write_term3(ld, A1, A2, A3) ? FTRUE : FFALSE",
         new="return pl_write_term3(ld, A1, A3, A2) ? FTRUE : FFALSE"),
]
