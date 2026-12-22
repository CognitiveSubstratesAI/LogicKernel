# ORIGINAL: QQREAD's mutant list — quasi-quotations of pl-read.c (`read_qq_start`, `read_qq_resume`, `get_quasi_quotation`,
# `is_quasi_quotation_syntax`, `parse_quasi_quotations`, the `quasi_quotations(Q)` option, `$qq_open/2`, the quotation scan of `is_singleton`)
# and their handle table (`_qq_register!`, `_qq_lookup`, `_qq_unregister!`).
# tools/mutants/QQREAD.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as READOPTS.py): `id`, `file`,
# `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. The ids name the rows that kill: qo (the option, program A),
# qs (syntax errors without the option), qe (`$qq_open/2` argument errors), qh (the hook, program B), qk (kernel-only handle rows) of
# test/core_text/test_quasi_quotation_swipl.jl; rt (rt302, rt339) of test_read_stream_swipl.jl; the quasi-quotation testset of
# test_read_term_swipl.jl; the option's testset of test_read_positions_swipl.jl; the PIN line of test/db/test_boot_image_swipl.jl.
# Verdicts: the battery has not run. The `old` strings are in the formatted style BEFORE `tools/warm.sh fmt` (no daemon here): RE-FIT any that
# fmt rewraps. Each `old` was counted to occur exactly once in its file with a python3 -I checker (a text count, no Julia).
# TARGETS (audit D-0238): the reader is shared code, so every reader test file that reaches a quasi-quotation is named, and the boot-image
# file, which counts the registration of `$qq_open/2`. test_canonical_readatom_swipl.jl (its refusals testset)
# reads `read_term_from_atom` with `quasi_quotations(_)`, a path through the option code (gate, 2026-12-10).
# FORMER LIKELY SURVIVORS, rows added (audit D-1349 4a): QQ-G1 is killed by qo21, qo22 (option) and qh23, qh24 (hook): a `}` inside the text
#   without a `|` before it; QQ-P1 by qo23 (`quasi_quotations([A|foo])`) and qo24 (`[A,B]`): the list's tail is no `[]`, the read fails.
# EQUIVALENT, declared: QQ-E1 (the magic test), QQ-G9 (the text's length argument), QQ-R10 and QQ-G12 (the EOF branch of get_quasi_quotation is unreachable). KILLED by a kernel-only row (D-0238, 2026-12-10):
#   QQ-E2 by qk03 (both handles of a two-quotation read are dead after it), QQ-O3 by qk04 (a forged length that reaches the buffer's end).
QQ = "test/core_text/test_quasi_quotation_swipl.jl"
TARGETS = [
    QQ,
    "test/core_text/test_read_term_swipl.jl",
    "test/core_text/test_read_stream_swipl.jl",
    "test/core_text/test_read_positions_swipl.jl",
    "test/core_text/test_canonical_readatom_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
]
R = "src/pl-read.jl"
QO = 'Symbol("\\$quasi_quotation")'            # the Julia text  Symbol("\$quasi_quotation")


def m(id, old, new, file=R, equivalent=None, targets=None, **extra):
    d = dict(id=id, file=file, old=old, new=new, targets=targets or TARGETS)
    if equivalent is not None:
        d["equivalent"] = equivalent
    d.update(extra)
    return d


MUTANTS = [
    # ── pl-read.c read_qq_start ──
    m("QQ-S1 read_qq_start: the syntax is requested up to nothing, not the `|` (KILL qo, qs, qh rows)",
      '    # push type\n    req.stop = "|"\n', '    # push type\n    req.stop = ""\n'),
    m("QQ-S2 read_qq_start: the syntax's positions are requested one slot off (KILL the positions rows: qo11-qo13)",
      "req.positions = pv != 0 ? pv + 1 : 0", "req.positions = pv != 0 ? pv + 2 : 0"),
    m("QQ-S3 read_qq_start: the quotation's start position is one past the token (KILL the positions rows)",
      "(token.start, _POS_VARIABLE),       #   PL_TERM, pv+0", "(token.start + 1, _POS_VARIABLE),       #   PL_TERM, pv+0"),
    m("QQ-S4 read_qq_start: the option's variable is not the list of quotations (KILL qo01: Q is the list)",
      "        if rd.quasi_quotations != 0\n            rd.qq = rd.quasi_quotations\n",
      "        if false\n            rd.qq = rd.quasi_quotations\n"),
    m("QQ-S5 read_qq_start: the tail is a fresh variable, not a copy of the list (KILL qo01, qo04: two quotations)",
      "rd.qq_tail = PL_copy_term_ref(ld, rd.qq)", "rd.qq_tail = PL_new_term_ref(ld)"),
    m("QQ-S6 read_qq_start: the variable dictionary is not made (KILL qo05, qo06, qh rows: the third argument)",
      "    if rd.varnames == 0\n        rd.varnames = PL_new_term_ref(ld)\n",
      "    if false\n        rd.varnames = PL_new_term_ref(ld)\n"),
    m("QQ-S7 read_qq_start: the frame forgets the position slots (KILL the positions rows)",
      "    f.qq_pv = pv\n", "    f.qq_pv = 0\n"),
    m("QQ-S8 read_qq_start: the result slot names another variable than the entry (KILL qo05, qh rows: the result is shared)",
      "    ld.slots[result + 1] = makeRefG(c) ", "    ld.slots[result + 1] = makeRefG(allocGlobalCells!(ld, 1)) "),
    # ── pl-read.c read_qq_resume ──
    m("QQ-R1 read_qq_resume: the `||` is not checked (KILL qs rows: the double bar expected)",
      '    if token.type != TK_QQ_BAR\n        syntaxError("double_bar_expected", rd)\n',
      '    if false\n        syntaxError("double_bar_expected", rd)\n'),
    m("QQ-R2 read_qq_resume: the text position ends one char early (KILL the positions rows)",
      "(token.end_, qqend - 2)", "(token.end_, qqend - 1)"),
    m("QQ-R3 read_qq_resume: the end of the quotation is one past (KILL the positions rows)",
      "qqend = rd.start_of_term.position.charno + ptr_to_pos(rd.here, rd)",
      "qqend = rd.start_of_term.position.charno + ptr_to_pos(rd.here, rd) + 1"),
    m("QQ-R4 read_qq_resume: the range ends one char early (KILL the positions rows)",
      "set_range_position(ld, f.pin, Int64(-1), Int64(qqend))", "set_range_position(ld, f.pin, Int64(-1), Int64(qqend - 1))"),
    m("QQ-R5 read_qq_resume: the syntax position is unified with the text (KILL the positions rows)",
      "PL_unify(ld, pv, av) || return 0", "PL_unify(ld, pv, av + 1) || return 0"),
    m("QQ-R6 read_qq_resume: the variable dictionary replaces the text (KILL qo, qh rows)",
      "PL_put_term(ld, av + 2, rd.varnames)", "PL_put_term(ld, av + 1, rd.varnames)"),
    m("QQ-R7 read_qq_resume: the result is not unified (KILL qo05, qh rows: the result variable)",
      "PL_unify(ld, av + 3, f.qq_result) || return 0", "true || return 0"),
    m("QQ-R8 read_qq_resume: the quotation is not added to the list (KILL qo01 and every collected row)",
      "PL_unify_list(ld, rd.qq_tail, t, rd.qq_tail) && PL_unify(ld, t, av)", "PL_unify_list(ld, rd.qq_tail, t, rd.qq_tail) && true"),
    m("QQ-R9 read_qq_resume: the syntax check's answer is dropped (KILL qs rows: unknown and invalid syntax)",
      "is_quasi_quotation_syntax(av, rd) || return 0\n", "is_quasi_quotation_syntax(av, rd)\n"),
    m("QQ-R10 read_qq_resume: the text's answer is dropped (KILL qs rows: end of file in the quotation)",
      "get_quasi_quotation(av + 1, rd) || return 0\n", "get_quasi_quotation(av + 1, rd)\n",
      equivalent="get_quasi_quotation returns false only at its EOF branch (src/pl-read.jl:4239), or from PL_unify_text/_unify_position! into the FRESH term `av + 1`, which cannot fail; the EOF branch is unreachable: "
                 "src/pl-read.jl:4239 is the only way `get_quasi_quotation` ends in `end_of_file_in_quasi_quotation`: its scan (:4218-4234) runs from `rd.here` (the text after `||`) over `rd.end_` for a `}` preceded by `|`. The raw reader has already scanned the SAME text for the SAME terminator: `raw_read2` (:1062-1066) calls `raw_read_quasi_quotation` (:668-677) at EVERY `||` outside a quoted item or comment while PLFLAG_QUASI_QUOTES is true, and that function either stores the first `}` preceded by `|` (the test :672, over the text after the second `|`) or fails the whole read with `end_of_file_in_quasi_quotation` (:676) before the parser runs (rows qs05, qs11, qs14 get their error there); so when the parser reaches a `||` the buffer holds a `|}` after it, at the same first position the scan finds, and `rd.end_` (the end of the raw buffer) is behind it. Supplementary, UNTARGETED (about 4 in 100 strings hold a quotation) run: 12000 random token strings (`{|`, `|}`, `||`, quotes, comments, \\0') read with and without `quasi_quotations(_)`, the EOF branch replaced by a Julia throw: no row reached it (evidence/QQKILL/fuzz_eof.txt; two `jlerr` rows are an unrelated NotPortedError of a 0 character). RE-OPEN IF the parser can call get_quasi_quotation at a `||` the raw reader did not scan, or `rd.end_` can end before the raw buffer does"),
    # ── pl-read.c get_quasi_quotation ──
    m("QQ-G1 get_quasi_quotation: any `}` ends the text (KILL qo21, qo22, qh23, qh24: a `}` inside the text)",
      "        if _byte(b, i) == Int('}') && _byte(b, i - 1) == Int('|')\n", "        if _byte(b, i) == Int('}')\n"),
    m("QQ-G2 get_quasi_quotation: the read stops on the `}` (KILL the rows with a term after a quotation: qo03, qo04, qo09)",
      "            rd.here = i + 1                         # after }\n", "            rd.here = i                             # after }\n"),
    m("QQ-G3 get_quasi_quotation: the text includes the `|` (KILL qo01, qh rows)",
      "            bar = i - 1                             # before |\n", "            bar = i                                 # before |\n"),
    m("QQ-G4 get_quasi_quotation: the option branch is taken without the option (KILL the hook rows qh)",
      "            if rd.quasi_quotations != 0             # option; must return strings\n",
      "            if rd.quasi_quotations == 0             # option; must return strings\n"),
    m("QQ-G5 get_quasi_quotation: a one-char text is the empty text (KILL a one-char text: qo03, qo04)",
      "bytes = bar > start ? b[start:(bar - 1)] : UInt8[]", "bytes = bar > start + 1 ? b[start:(bar - 1)] : UInt8[]"),
    m("QQ-G6 get_quasi_quotation: the text takes one byte too many (KILL qo01)",
      "bytes = bar > start ? b[start:(bar - 1)] : UInt8[]", "bytes = bar > start ? b[start:bar] : UInt8[]"),
    m("QQ-G7 get_quasi_quotation: the text is a string, not a code list (KILL qo01)",
      "return PL_unify_text(ld, t, 0, txt, PL_CODE_LIST)", "return PL_unify_text(ld, t, 0, txt, PL_STRING)"),
    m("QQ-G8 get_quasi_quotation: the text is read as ISO Latin-1 (KILL the UTF-8 text rows: qo03)",
      "length(String(copy(bytes))), ENC_UTF8, false)", "length(String(copy(bytes))), ENC_ISO_LATIN_1, false)"),
    m("QQ-G9 get_quasi_quotation: the text's length counts bytes (EQUIVALENT: PL_unify_text of a code list reads the length only against 0)",
      "length(String(copy(bytes))), ENC_UTF8, false)", "length(bytes), ENC_UTF8, false)",
      equivalent="src/os/pl-text.jl:639 (PL_unify_text, PL_CODE_LIST): the only decision on `text.length` is `text.length == 0`; `_text_code_points` "
                 "(pl-text.jl:590-606) reads it only as a `sizehint!` and decodes the ENC_UTF8 bytes whatever it says; `length(bytes) == 0` iff `length(String(copy(bytes))) == 0` "
                 "(every byte, valid or not, is at least one character), so the empty text and every other text give the same list. RE-OPEN IF "
                 "PL_unify_text reads the length of an ENC_UTF8 text, or the text is canonicalised first with a length that is kept. A multi-byte UTF-8 row exists and does not kill it (qo03: \u00e9 and the euro sign, 2 and 3 bytes), as the analysis says"),
    m("QQ-G10 get_quasi_quotation: the handle's start is one past (KILL qh rows, qk02)",
      "(_qq_register!(rd), start - rd.base, bar - start), ()", "(_qq_register!(rd), start - rd.base + 1, bar - start), ()"),
    m("QQ-G11 get_quasi_quotation: the handle's length is one past (KILL qh rows, qk02)",
      "(_qq_register!(rd), start - rd.base, bar - start), ()", "(_qq_register!(rd), start - rd.base, bar - start + 1), ()"),
    m("QQ-G12 get_quasi_quotation: the unterminated text names another error (KILL qs rows)",
      'errorWarning("end_of_file_in_quasi_quotation", nothing, rd)', 'errorWarning("end_of_file_in_quasi_quotatio", nothing, rd)',
      equivalent="the line mutated is the EOF branch itself (pl-read.jl:4239): "
                 "src/pl-read.jl:4239 is the only way `get_quasi_quotation` ends in `end_of_file_in_quasi_quotation`: its scan (:4218-4234) runs from `rd.here` (the text after `||`) over `rd.end_` for a `}` preceded by `|`. The raw reader has already scanned the SAME text for the SAME terminator: `raw_read2` (:1062-1066) calls `raw_read_quasi_quotation` (:668-677) at EVERY `||` outside a quoted item or comment while PLFLAG_QUASI_QUOTES is true, and that function either stores the first `}` preceded by `|` (the test :672, over the text after the second `|`) or fails the whole read with `end_of_file_in_quasi_quotation` (:676) before the parser runs (rows qs05, qs11, qs14 get their error there); so when the parser reaches a `||` the buffer holds a `|}` after it, at the same first position the scan finds, and `rd.end_` (the end of the raw buffer) is behind it. Supplementary, UNTARGETED (about 4 in 100 strings hold a quotation) run: 12000 random token strings (`{|`, `|}`, `||`, quotes, comments, \\0') read with and without `quasi_quotations(_)`, the EOF branch replaced by a Julia throw: no row reached it (evidence/QQKILL/fuzz_eof.txt; two `jlerr` rows are an unrelated NotPortedError of a 0 character). RE-OPEN IF the parser can call get_quasi_quotation at a `||` the raw reader did not scan, or `rd.end_` can end before the raw buffer does"),
    # ── pl-read.c is_quasi_quotation_syntax ──
    m("QQ-Y1 is_quasi_quotation_syntax: the option does not accept every syntax (KILL qo rows: x/4 is no syntax in program A)",
      "        if rd.quasi_quotations != 0\n            return true\n        else\n",
      "        if false\n            return true\n        else\n"),
    m("QQ-Y2 is_quasi_quotation_syntax: every syntax is accepted without the option (KILL qs rows: unknown syntax)",
      "(proc.definition.flags & P_QUASI_QUOTATION_SYNTAX) != 0 && return true", "true && return true"),
    m("QQ-Y3 is_quasi_quotation_syntax: the syntax predicate is looked up with arity 3 (KILL qh rows)",
      "resolveProcedure(gd, name, 4, m)", "resolveProcedure(gd, name, 3, m)"),
    m("QQ-Y4 is_quasi_quotation_syntax: the unknown-syntax error has no module (KILL qs rows)",
      "mk_sym(T, :unknown_quasi_quotation_syntax), culprit, m.atom]", "mk_sym(T, :unknown_quasi_quotation_syntax), culprit]"),
    m("QQ-Y5 is_quasi_quotation_syntax: a non-callable syntax names the unknown-syntax error (KILL qo rows: {|1||a|})",
      "mk_sym(T, :invalid_quasi_quotation_syntax), culprit]", "mk_sym(T, :unknown_quasi_quotation_syntax), culprit]"),
    m("QQ-Y6 is_quasi_quotation_syntax: a callable and a non-callable syntax swap (KILL qo, qs rows)",
      "    na = PL_get_name_arity(ld, plain)\n    if na !== nothing\n", "    na = PL_get_name_arity(ld, plain)\n    if na === nothing\n"),
    # ── pl-read.c parse_quasi_quotations ──
    m("QQ-P1 parse_quasi_quotations: the end of the list is not checked (KILL qo23, qo24: a list whose tail is no [])",
      "        PL_unify_nil(ld, rd.qq_tail) || return false\n", "        PL_unify_nil(ld, rd.qq_tail)\n"),
    m("QQ-P2 parse_quasi_quotations: the hook is called with the option, and the option is not closed (KILL qo, qh rows)",
      "        if rd.quasi_quotations == 0\n            av = PL_new_term_refs(ld, 2)\n",
      "        if rd.quasi_quotations != 0\n            av = PL_new_term_refs(ld, 2)\n"),
    m("QQ-P3 parse_quasi_quotations: the hook's exception is not kept (KILL the qh row of a hook that raises)",
      "                    PL_put_term(ld, rd.exception, ex[])\n", "                    nothing\n"),
    m("QQ-P4 parse_quasi_quotations: the option with no quotation is not closed (KILL qo15: Q = [])",
      "        return PL_unify_nil(ld, rd.quasi_quotations)\n", "        return true\n"),
    m("QQ-P5 parse_quasi_quotations: the hook gets the module `system`, not the read's (KILL the qh row that shows the module)",
      "PL_put_atom(ld, av + 1, gd.modules[rd.module_].atom)", "PL_put_atom(ld, av + 1, MODULE_system(gd).atom)"),
    m("QQ-P6 parse_quasi_quotations: a succeeding hook fails the read (KILL every qh row)",
      "                rc && return true\n                if ex[] != 0\n", "                rc && return false\n                if ex[] != 0\n"),
    # ── read_term: the call and the end of the handle ──
    m("QQ-T1 read_term: the quotations are not parsed (KILL qo, qh rows)",
      "    rc = parse_quasi_quotations(rd)\n    rc || @goto out\n", "    rc = true\n    rc || @goto out\n"),
    m("QQ-T2 read_term: the handle outlives the read (KILL qk02: existence_error after the read)",
      "    @label out\n    _qq_unregister!(rd)\n", "    @label out\n    nothing\n"),
    m("QQ-T3 read_term_from_stream: the option's variable is not passed to the reader (KILL qo rows)",
      "    rd.quasi_quotations = qq                        # _PL_rd->quasi_quotations = qq\n",
      "    rd.quasi_quotations = 0                         # _PL_rd->quasi_quotations = qq\n"),
    # ── the handle table ──
    m("QQ-H1 _qq_register!: the handle is not entered (KILL qh rows: `$qq_open` finds no read)",
      "            _QQ_LIVE[rd.qq_id] = rd\n", "            nothing\n"),
    m("QQ-H2 _qq_lookup: no handle names a read (KILL qh rows)",
      "    rd isa read_data{T} && return rd\n", "    rd isa read_data{T} && return nothing\n"),
    m("QQ-H3 _qq_unregister!: the entry is kept (KILL qk02)",
      "        lock(() -> delete!(_QQ_LIVE, rd.qq_id), _QQ_LOCK)\n", "        nothing\n"),
    m("QQ-E2 _qq_register!: a second handle of one read is made (KILL qk03: the first handle of a two-quotation read is live after it)",
      "    if rd.qq_id == 0\n        lock(_QQ_LOCK) do\n", "    if true\n        lock(_QQ_LOCK) do\n"),
    # ── the singleton scan ──
    m("QQ-I1 is_singleton: a variable found in a quotation's result is still a singleton (KILL the singletons row of program A)",
      "var.times += 1              # avoid a second scan", "var.times += 0              # avoid a second scan"),
    m("QQ-I2 is_singleton: the scan finds no variable in a result (KILL the singletons row)",
      "PL_var_occurs_in(ld, var.variable, result)", "false"),
    m("QQ-I3 is_singleton: the list of quotations is not scanned (KILL the singletons row)",
      "            if rd.qq != 0\n                ld = rd.ld\n", "            if false\n                ld = rd.ld\n"),
    m("QQ-I4 is_singleton: the scan reads the quotation's text, not its result (KILL the singletons row)",
      "_PL_get_arg(ld, 4, head, result)", "_PL_get_arg(ld, 3, head, result)"),
    # ── pl-read.c qq_open as pl_qq_open2_va ──
    m("QQ-O1 `$qq_open`: the handle term has two arguments (KILL qe rows, qh rows)",
      "mk_sym(T, " + QO + "), 3)", "mk_sym(T, " + QO + "), 2)"),
    m("QQ-O2 `$qq_open`: the stream reads ISO Latin-1 (KILL the UTF-8 text rows: qh)",
      "                    s.encoding = ENC_UTF8\n", "                    s.encoding = ENC_ISO_LATIN_1\n"),
    m("QQ-O3 `$qq_open`: the text takes one byte too many (KILL qk04: a forged length that reaches the buffer's end)",
      "b[s_start:(s_start + len - 1)]", "b[s_start:(s_start + len)]"),
    m("QQ-O4 `$qq_open`: the stream starts at line position 0 (KILL qh20-qh22)",
      "s.posbuf.linepos = pos.position.linepos", "s.posbuf.linepos = 0"),
    m("QQ-O5 `$qq_open`: the stream starts at line 1 (KILL qh20-qh22)",
      "s.posbuf.lineno = pos.position.lineno", "s.posbuf.lineno = 1"),
    m("QQ-O6 `$qq_open`: the stream keeps no position (KILL qh20-qh22)",
      "                    if pos.position.lineno > 0\n", "                    if false\n"),
    m("QQ-O7 `$qq_open`: a dead handle is a type error (KILL qk01, qk02)",
      "PL_error(ld, ERR_EXISTENCE, mk_sym(T, :read_context), A1)", "PL_error(ld, ERR_TYPE, mk_sym(T, :read_context), A1)"),
    m("QQ-O8 `$qq_open`: a term that is no handle is an existence error (KILL qe01)",
      "PL_error(ld, ERR_TYPE, mk_sym(T, :read_context), A1)", "PL_error(ld, ERR_EXISTENCE, mk_sym(T, :read_context), A1)"),
    m("QQ-O9 `$qq_open`: the start is read from the third argument (KILL qh rows)",
      "            _PL_get_arg(ld, 2, A1, arg)\n            start = PL_get_size_ex(ld, arg)\n",
      "            _PL_get_arg(ld, 3, A1, arg)\n            start = PL_get_size_ex(ld, arg)\n"),
    m("QQ-E1 `$qq_open`: the magic test is dropped (EQUIVALENT: every read data has the magic)",
      "            if rd !== nothing && rd.magic == RD_MAGIC\n", "            if rd !== nothing\n",
      equivalent="src/pl-read.jl:2496-2497: the only constructor of `read_data` stores `RD_MAGIC` in `magic` (:354, a const) and no statement assigns the field "
                 "(`\\.magic *=` finds none in pl-read.jl); the only reader is the mutated test :5555, in `$qq_open`, the only caller of `_qq_lookup` (:4175), "
                 "which returns only what `_QQ_LIVE[rd.qq_id] = rd` (:4167) stored; so the test is always true. Upstream's test (pl-read.c:2458) guards a dangling "
                 "pointer, the integer handle of the table cannot dangle. RE-OPEN IF a second constructor, a write of `magic` or a second reader of the table appears"),
    m("QQ-X1 registration: `$qq_open` is registered with arity 3 (KILL test_boot_image's PIN line, qe, qh rows)",
      'PL_extension("\\$qq_open", 2, pl_qq_open2_va, PL_FA_VARARGS)', 'PL_extension("\\$qq_open", 3, pl_qq_open2_va, PL_FA_VARARGS)'),
]
