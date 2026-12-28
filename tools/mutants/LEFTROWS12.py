# ORIGINAL: LEFTROWS12's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS12.py — the mutation battery of the LEFT-ROWS12 ports: `extern_indirect_no_shift` (src/pl-trie.jl, pl-indirect.c),
# `cmp_leaf_r` (src/pl-bisim.jl, pl-bisim.c), `$call_no_catch` and `$can_yield` (src/pl-pro.jl, pl-pro.c), `functor_space` and its `statistics` caller (src/pl-funct.jl, src/pl-prims.jl, pl-funct.c:534), `needs_quotes` / `put_quoted_codes` and their
# wrappers (src/pl-write.jl, pl-write.c), `pl_current_functor` (CF1-CF6, src/pl-funct.jl, pl-funct.c; unregistered, so only this file reaches it), `Sseek_zip_entry` (src/pl-zip.jl, pl-zip.c), `compareBagEntries` / `sort_expand` (src/os/pl-glob.jl,
# os/pl-glob.c). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as
# CLAPROC2U.py): `id`, `file`, `old` (EXACTLY once in `file`), `new`, optional `equivalent` (the code reason) and `targets`. Killed by
# test/core_lang/test_leftrows12.jl (the testset named in each id's KILL). Verdicts: written by the battery, not yet run; the `old` strings were
# counted once each by a text script (no Julia was run by the coding agent).
# NOT LISTED (with its reason):
#   * `rc && (rc = streamStatus(ld, out))` dropped, and `while rc && i < len` without `rc`: the rows have no stream whose write or release fails
#     (a full device needs the file layer's test setup, test_q10_swipl.jl's `/dev/full` rows go through `$put_token`); they would survive.
#   * `PL_canonicalise_text_ex(ld, txt) || return false` dropped: a list of codes and a string are already canonical in the rows.
#   * `sort_expand`'s `< 0` as `<= 0`: `lt` strictness matters only for the order of ties, which qsort leaves undefined (upstream's too).
#   * `cmp_leaf_r` (src/pl-bisim.jl, pl-bisim.c): listed as B1 (always CMP_LESS); the sort's use of it is also reached by every row with leaves in
#     test_bisim_swipl.jl.
# TARGETS (audit D-0238): every test file that exercises the mutated code. `unify walk` of the trie (pl-trie.c :3290) is reached by
# test_trie_swipl.jl; `functor_space` by the statistics tests (test_sys_swipl.jl compares the keys' types, test_gc_stats_swipl.jl the
# collector's); `needs_quotes` / `put_quoted_codes` are reached by no other test (not registered); `sort_expand` by `expand_file_name/2`'s
# tests (test_lb2b_swipl.jl, test_expand_user_swipl.jl); `compareBagEntries` through it; `Sseek_zip_entry` by no other test.
T = "test/core_lang/test_leftrows12.jl"
TARGETS_IND = [T, "test/core_lang/test_trie_swipl.jl"]
TARGETS_STAT = [T, "test/core_lang/test_sys_swipl.jl", "test/core_lang/test_gc_stats_swipl.jl"]
TARGETS_W = [T]
TARGETS_G = [T, "test/files/test_lb2b_swipl.jl", "test/files/test_expand_user_swipl.jl"]
TR = "src/pl-trie.jl"
FU = "src/pl-funct.jl"
PR = "src/pl-prims.jl"
WR = "src/pl-write.jl"
ZI = "src/pl-zip.jl"
GL = "src/os/pl-glob.jl"
BI = "src/pl-bisim.jl"
PRO = "src/pl-pro.jl"
TARGETS_B2 = [T, "test/core_lang/test_top1_pro.jl"]
TARGETS_B = [T, "test/core_lang/test_bisim_swipl.jl"]
MUTANTS = [
    dict(id="LEFTROWS12-I1 extern_indirect_no_shift answers the first value (KILL `extern_indirect_no_shift answers the value of a handle`)",
         file=TR, targets=TARGETS_IND,
         old="function extern_indirect_no_shift(tab::indirect_table{T}, w::word)::T where {T}\n    return extern_indirect(tab, w)",
         new="function extern_indirect_no_shift(tab::indirect_table{T}, w::word)::T where {T}\n    return tab.values[1]"),
    dict(id="LEFTROWS12-I2 the trie's unify walk calls extern_indirect (EQUIVALENT: the two have the same body, src/pl-trie.jl extern_indirect_no_shift)",
         file=TR, targets=TARGETS_IND,
         equivalent="src/pl-trie.jl extern_indirect_no_shift: its body is `return extern_indirect(tab, w)`, so the call site answers the same",
         old="v = extern_indirect_no_shift(st.tr.indirects::indirect_table{T}, key)",
         new="v = extern_indirect(st.tr.indirects::indirect_table{T}, key)"),
    dict(id="LEFTROWS12-F1 functor_space counts 4 bytes a slot of the array (KILL `functor_space is (2<<MSB(highest))*8 + highest*48`)",
         file=FU, targets=TARGETS_STAT,
         old="size = (2 << MSB(functors.highest)) * 8",
         new="size = (2 << MSB(functors.highest)) * 4"),
    dict(id="LEFTROWS12-F2 functor_space counts 40 bytes a definition, as before next_free (KILL `functor_space is ...`)",
         file=FU, targets=TARGETS_STAT,
         old="size += functors.highest * 48",
         new="size += functors.highest * 40"),
    dict(id="LEFTROWS12-F3 functor_space doubles the array one step late: 1 << MSB (KILL `functor_space is ...`)",
         file=FU, targets=TARGETS_STAT,
         old="size = (2 << MSB(functors.highest)) * 8",
         new="size = (1 << MSB(functors.highest)) * 8"),
    dict(id="LEFTROWS12-F4 functor_space omits the definitions (KILL `functor_space is ...`)",
         file=FU, targets=TARGETS_STAT,
         old="    size += functors.highest * 48\n",
         new="    size += 0\n"),
    dict(id="LEFTROWS12-S1 statistics(functor_space) answers 0 again (KILL `statistics(functor_space, X) answers functor_space`)",
         file=PR, targets=TARGETS_STAT,
         old="v.i = functor_space(ld.functors)",
         new="v.i = 0"),
    dict(id="LEFTROWS12-Q1 needs_quotes answers the negation (KILL `needs_quotes = !unquoted_atom`)",
         file=WR, targets=TARGETS_W,
         old="    return !unquoted_atom(\n        a, MODULE_user(gd)",
         new="    return unquoted_atom(\n        a, MODULE_user(gd)"),
    dict(id="LEFTROWS12-Q2 needs_quotes answers true for a non-atom (KILL `needs_quotes ...` type_error rows)",
         file=WR, targets=TARGETS_W,
         old="    a === nothing && return false\n    gd = _query_gd(ld)\n    is_blob(a) ||",
         new="    a === nothing && return true\n    gd = _query_gd(ld)\n    is_blob(a) ||"),
    dict(id="LEFTROWS12-Q3 pl_needs_quotes1_va answers FFALSE for true (KILL `needs_quotes ...` wrapper rows)",
         file=WR, targets=TARGETS_W,
         old="return needs_quotes(ld, PL__t0) ? FTRUE : FFALSE",
         new="return needs_quotes(ld, PL__t0) ? FFALSE : FTRUE"),
    dict(id="LEFTROWS12-P1 put_quoted_codes starts without character escapes (KILL `put_quoted_codes writes the escaped syntax`)",
         file=WR, targets=TARGETS_W,
         old="    flags = PL_WRT_CHARESCAPES\n    rc = true",
         new="    flags = 0\n    rc = true"),
    dict(id="LEFTROWS12-P2 put_quoted_codes: the option false takes the unicode form (KILL the `[character_escapes_unicode(false)]` row)",
         file=WR, targets=TARGETS_W,
         old=("    if charescape_unicode == 1 ||\n"
              "        (charescape_unicode == -1 && truePrologFlag(ld, PLFLAG_CHARESCAPE_UNICODE))\n"
              "        flags |= PL_WRT_CHARESCAPES_UNICODE\n"
              "    end\n"
              "\n"
              "    out = PL_get_stream_handle"),
         new=("    if charescape_unicode != 1 ||\n"
              "        (charescape_unicode == -1 && truePrologFlag(ld, PLFLAG_CHARESCAPE_UNICODE))\n"
              "        flags |= PL_WRT_CHARESCAPES_UNICODE\n"
              "    end\n"
              "\n"
              "    out = PL_get_stream_handle")),
    dict(id="LEFTROWS12-P3 put_quoted_codes reads the flag negated (KILL the flag-off rows and the default row)",
         file=WR, targets=TARGETS_W,
         old=("(charescape_unicode == -1 && truePrologFlag(ld, PLFLAG_CHARESCAPE_UNICODE))\n"
              "        flags |= PL_WRT_CHARESCAPES_UNICODE\n"
              "    end\n"
              "\n"
              "    out = PL_get_stream_handle"),
         new=("(charescape_unicode == -1 && !truePrologFlag(ld, PLFLAG_CHARESCAPE_UNICODE))\n"
              "        flags |= PL_WRT_CHARESCAPES_UNICODE\n"
              "    end\n"
              "\n"
              "    out = PL_get_stream_handle")),
    dict(id="LEFTROWS12-P4 put_quoted_codes: a missing option is the unicode form (KILL the flag-off rows)",
         file=WR, targets=TARGETS_W,
         old="charescape_unicode = vals[1] === nothing ? -1 : Int(vals[1]::Bool)",
         new="charescape_unicode = vals[1] === nothing ? 1 : Int(vals[1]::Bool)"),
    dict(id="LEFTROWS12-P5 put_quoted_codes: the check of a written character is > 0 (EQUIVALENT: putQuoted answers at least 1 for a written character, src/pl-write.jl putQuoted)",
         file=WR, targets=TARGETS_W,
         equivalent="src/pl-write.jl putQuoted: every branch answers 1 or more for a written character (1, 2, or 1+length(esc)) and -1 on a failed write, so >= 0 and > 0 agree",
         old="rc = putQuoted(text_code_at(txt, i)::Int, quote_, flags, out) >= 0",
         new="rc = putQuoted(text_code_at(txt, i)::Int, quote_, flags, out) > 0"),
    dict(id="LEFTROWS12-P6 put_quoted_codes: the quote is read from the codes' argument (KILL the quote-atom and quote-string rows, the `ab` type_error row)",
         file=WR, targets=TARGETS_W,
         old="quote_ = PL_get_char(ld, A2, false)",
         new="quote_ = PL_get_char(ld, A3, false)"),
    dict(id="LEFTROWS12-P7 put_quoted_codes: a string is no text (KILL the string rows `a\"b'c` and `a'b`)",
         file=WR, targets=TARGETS_W,
         old="txt = PL_get_text(ld, A3, CVT_LIST | CVT_STRING | CVT_EXCEPTION)",
         new="txt = PL_get_text(ld, A3, CVT_LIST | CVT_EXCEPTION)"),
    dict(id="LEFTROWS12-P8 put_quoted_codes: a list is no text (KILL the code-list rows)",
         file=WR, targets=TARGETS_W,
         old="txt = PL_get_text(ld, A3, CVT_LIST | CVT_STRING | CVT_EXCEPTION)",
         new="txt = PL_get_text(ld, A3, CVT_STRING | CVT_EXCEPTION)"),
    dict(id="LEFTROWS12-P9 put_quoted_codes: the option is an integer (KILL the option rows: type_error(bool,x), false/true)",
         file=WR, targets=TARGETS_W,
         old="const put_quoted_options = (PL_option_t(:character_escapes_unicode, OPT_BOOL),)",
         new="const put_quoted_options = (PL_option_t(:character_escapes_unicode, OPT_INT),)"),
    dict(id="LEFTROWS12-P10 put_quoted_codes stops one character early (KILL every row of two or more characters)",
         file=WR, targets=TARGETS_W,
         old="    while rc && i < len\n",
         new="    while rc && i < len - 1\n"),
    dict(id="LEFTROWS12-P11 pl_put_quoted_codes4_va takes the options for the codes (KILL the wrapper row)",
         file=WR, targets=TARGETS_W,
         old="A1, A2, A3, A4 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3\n    return put_quoted_codes",
         new="A1, A2, A4, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3\n    return put_quoted_codes"),
    dict(id="LEFTROWS12-P12 pl_put_quoted_codes4_va fails (KILL the wrapper row)",
         file=WR, targets=TARGETS_W,
         old="return put_quoted_codes(ld, A1, A2, A3, A4) ? FTRUE : FFALSE",
         new="return put_quoted_codes(ld, A1, A2, A3, A4) ? FFALSE : FTRUE"),
    dict(id="LEFTROWS12-Z1 Sseek_zip_entry answers 0, not -1 (KILL `Sseek_zip_entry cannot seek`)",
         file=ZI, targets=TARGETS_W,
         old="return (Int64(-1), ESPIPE)",
         new="return (Int64(0), ESPIPE)"),
    dict(id="LEFTROWS12-Z2 Sseek_zip_entry answers errno 0 (KILL `Sseek_zip_entry cannot seek`)",
         file=ZI, targets=TARGETS_W,
         old="return (Int64(-1), ESPIPE)",
         new="return (Int64(-1), 0)"),
    dict(id="LEFTROWS12-G1 compareBagEntries swaps the case-sensitive operands (KILL `compareBagEntries is strcmp or utf8casecmp` case-sensitive rows)",
         file=GL, targets=TARGETS_G,
         old="    if truePrologFlag(ld, PLFLAG_FILE_CASE)\n        return cmp(s1, s2)",
         new="    if truePrologFlag(ld, PLFLAG_FILE_CASE)\n        return cmp(s2, s1)"),
    dict(id="LEFTROWS12-G2 compareBagEntries reads the case flag negated (KILL both groups of rows)",
         file=GL, targets=TARGETS_G,
         old="    if truePrologFlag(ld, PLFLAG_FILE_CASE)\n        return cmp(s1, s2)",
         new="    if !truePrologFlag(ld, PLFLAG_FILE_CASE)\n        return cmp(s1, s2)"),
    dict(id="LEFTROWS12-G3 compareBagEntries compares case-sensitively when the flag is off (KILL the insensitive rows)",
         file=GL, targets=TARGETS_G,
         old="    return utf8casecmp(s1, s2)\nend",
         new="    return cmp(s1, s2)\nend"),
    dict(id="LEFTROWS12-G4 sort_expand sorts descending (KILL the sort_expand rows, test_lb2b_swipl.jl's expand_file_name rows)",
         file=GL, targets=TARGETS_G,
         old="compareBagEntries(ld, a, b) < 0)",
         new="compareBagEntries(ld, a, b) > 0)"),
    dict(id="LEFTROWS12-G5 sort_expand does not sort (KILL the sort_expand rows)",
         file=GL, targets=TARGETS_G,
         old="    return sort(files; lt=(a, b) -> compareBagEntries(ld, a, b) < 0)",
         new="    return files"),
    dict(id="LEFTROWS12-B1 cmp_leaf_r answers CMP_LESS for every pair (KILL `cmp_leaf_r is cmp_leaf on two leaf locations`, the sort in number_leaves)",
         file=BI, targets=TARGETS_B,
         old="function cmp_leaf_r(ld::PL_local_data{T}, ctx::leaf_order, a::Int, b::Int)::Int where {T}\n    return cmp_leaf(ld, ctx, a, b)",
         new="function cmp_leaf_r(ld::PL_local_data{T}, ctx::leaf_order, a::Int, b::Int)::Int where {T}\n    return CMP_LESS"),
    dict(id="LEFTROWS12-N1 `$call_no_catch` answers the truth value of the goal (KILL `$call_no_catch/1 ignores the truth value`: the `fail` rows)",
         file=PRO, targets=TARGETS_B2,
         old="        PL_clear_exception(ld)\n    end\n\n    return FTRUE\nend",
         new="        PL_clear_exception(ld)\n    end\n\n    return rc ? FTRUE : FFALSE\nend"),
    dict(id="LEFTROWS12-N2 `$call_no_catch` does not call restore_after_exception (KILL the debug-mode rows)",
         file=PRO, targets=TARGETS_B2,
         old="        restore_after_exception(gd, ld, ex[])\n        PL_clear_exception(ld)",
         new="        PL_clear_exception(ld)"),
    dict(id="LEFTROWS12-N3 `$call_no_catch` leaves the exception pending (KILL the `PL_exception == 0` rows)",
         file=PRO, targets=TARGETS_B2,
         old="        restore_after_exception(gd, ld, ex[])\n        PL_clear_exception(ld)",
         new="        restore_after_exception(gd, ld, ex[])"),
    dict(id="LEFTROWS12-N4 `$call_no_catch` calls the goal with PL_Q_PASS_EXCEPTION (KILL `$call_no_catch`/1 clears the exception bin before the reset listener event: a listener's own error is its own)",
         file=PRO, targets=TARGETS_B2,
         old="rc = callProlog(gd, ld, 0, A1, PL_Q_NORMAL, ex)",
         new="rc = callProlog(gd, ld, 0, A1, PL_Q_PASS_EXCEPTION, ex)"),
    dict(id="LEFTROWS12-N5 `$can_yield` answers true whatever the query's flags (KILL the `PL_Q_NORMAL` rows)",
         file=PRO, targets=TARGETS_B2,
         old="return (ld.queries[ld.query].flags & PL_Q_ALLOW_YIELD) != 0 ? FTRUE : FFALSE",
         new="return FTRUE"),
    dict(id="LEFTROWS12-N6 `$can_yield` answers false for a query with PL_Q_ALLOW_YIELD (KILL the ALLOW_YIELD row)",
         file=PRO, targets=TARGETS_B2,
         old="return (ld.queries[ld.query].flags & PL_Q_ALLOW_YIELD) != 0 ? FTRUE : FFALSE",
         new="return (ld.queries[ld.query].flags & PL_Q_ALLOW_YIELD) == 0 ? FTRUE : FFALSE"),
    dict(id="LEFTROWS12-N7 `$can_yield` answers true with no query open (KILL the no-query row)",
         file=PRO, targets=TARGETS_B2,
         old="    ld.query == 0 && return FFALSE\n    return (ld.queries",
         new="    ld.query == 0 && return FTRUE\n    return (ld.queries"),
    dict(id="LEFTROWS12-CF1 `current_functor/2` with a name bound enumerates the functors of every OTHER name (KILL `pl_current_functor enumerates`: rows a, d, e)",
         file=PRO, targets=TARGETS_W,
         old="(nm == 0 || nm == fd.name)",
         new="(nm == 0 || nm != fd.name)"),
    dict(id="LEFTROWS12-CF2 `current_functor/2` redoes from the SAME index, answering the first functor forever (KILL rows e, f, g, h: the solution lists)",
         file=PRO, targets=TARGETS_W,
         old="return PL_retry(index + 1)                # ForeignRedoInt(index+1)",
         new="return PL_retry(index)                # ForeignRedoInt(index+1)"),
    dict(id="LEFTROWS12-CF3 `current_functor/2` checks the name's type before the arity's (KILL row m: f(x) with arity b is type_error(integer,b), swipl 10.1.20)",
         file=PRO, targets=TARGETS_W,
         old='        if !(PL_is_integer(ld, arity) || PL_is_variable(ld, arity))\n            return if PL_error(\n                ld, "current_functor", 2, "", ERR_TYPE, mk_sym(T, :integer), arity\n            )\n                FTRUE\n            else\n                FFALSE\n            end\n        end\n\n        if !(PL_is_atom(ld, name) || PL_is_variable(ld, name))\n            return if PL_error(\n                ld, "current_functor", 2, "", ERR_TYPE, mk_sym(T, :atom), name\n            )\n                FTRUE\n            else\n                FFALSE\n            end\n        end\n',
         new='        if !(PL_is_atom(ld, name) || PL_is_variable(ld, name))\n            return if PL_error(\n                ld, "current_functor", 2, "", ERR_TYPE, mk_sym(T, :atom), name\n            )\n                FTRUE\n            else\n                FFALSE\n            end\n        end\n\n        if !(PL_is_integer(ld, arity) || PL_is_variable(ld, arity))\n            return if PL_error(\n                ld, "current_functor", 2, "", ERR_TYPE, mk_sym(T, :integer), arity\n            )\n                FTRUE\n            else\n                FFALSE\n            end\n        end\n'),
    dict(id="LEFTROWS12-CF4 `current_functor/2` fails when the redo is cut (KILL the FRG_CUTTED row)",
         file=PRO, targets=TARGETS_W,
         old="return FTRUE                                              # FRG_CUTTED",
         new="return FFALSE                                             # FRG_CUTTED"),
    dict(id="LEFTROWS12-CF5 `current_functor/2` raises a type error for an unbound arity (KILL rows e, i: a bound name with an unbound arity)",
         file=PRO, targets=TARGETS_W,
         old="if !(PL_is_integer(ld, arity) || PL_is_variable(ld, arity))",
         new="if !PL_is_integer(ld, arity)"),
    dict(id="LEFTROWS12-CF6 `current_functor/2` raises a type error for an unbound name (KILL rows f, g, h: an unbound name)",
         file=PRO, targets=TARGETS_W,
         old="if !(PL_is_atom(ld, name) || PL_is_variable(ld, name))",
         new="if !PL_is_atom(ld, name)"),
]

# TARGETS (D-0238; mutate_ci.py plan refuses a mutant target outside the list's TARGETS): the baseline runs the files the list
# names above and every file a mutant's own `targets` names. Every mutant here has its own `targets`, so this widens the baseline only.
TARGETS = list(dict.fromkeys(list(globals().get("TARGETS", [])) + [t for m in MUTANTS for t in m.get("targets", [])]))
