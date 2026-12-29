# ORIGINAL: the mutant list S13JANUS1, S13JANUS5, S13JANUS6 and S13JANUS9 left open: the conversions, py_run and the entry
# points of packages/swipy; no swipl-devel counterpart. Needs libpython3.12.
# NOTHING here has run on the kernel: each KILL names the test expected to kill it.
W = "test/library/test_s13janus11_wb.jl"
P = "test/library/test_s13plt_janus.jl"         # upstream's test_janus.pl
X = "test/library/test_s13plt_xsb_janus.jl"
S = "test/library/test_s13swp5_swipy.jl"
TARGETS = [W, P, X, S]


def m(id, file, old, new, targets=TARGETS):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


F = "packages/swipy/janus_from_prolog.jl"
U = "packages/swipy/janus_unify.jl"
R = "packages/swipy/janus_run.jl"
C = "packages/swipy/mod_swipl.jl"

MUTANTS = [
    m("S13JANUS-F1 #(Term) is written, not write_canonical (KILL stringify_wc)", F,
      "REP_UTF8 | CVT_ALL | CVT_WRITE_CANONICAL)", "REP_UTF8 | CVT_ALL | CVT_WRITE)"),
    m("S13JANUS-F2 a big integer's hexadecimal text is read as decimal (KILL bigint, above_int64)", F,
      'pointer(text), C_NULL, 16\n', 'pointer(text), C_NULL, 10\n'),
    m("S13JANUS-F3 a rational keeps its r (KILL rational)", F, "    s[sep] = UInt8('/')\n", "    s[sep] = UInt8('r')\n"),
    m("S13JANUS-F4 string(Text) is no text (KILL codes, chars)", F,
      "PL_is_functor(ld, t, mk_sym(T, :string), 1)", "PL_is_functor(ld, t, mk_sym(T, :strings), 1)"),
    m("S13JANUS-F5 prolog(Term) makes no record (KILL echo, apply of prolog(f(a)))", F,
      "            if rec != C_NULL\n", "            if rec == C_NULL\n"),
    m("S13JANUS-F6 eval(Call) answers no value (KILL eval)", F,
      "PL_is_functor(ld, t, mk_sym(T, :eval), 1)", "PL_is_functor(ld, t, mk_sym(T, :eval), 2)"),
    m("S13JANUS-F7 {K:V} with one pair is taken as no dict (KILL dict)", F,
      "PL_is_functor(ld, t, mk_sym(T, Symbol(\"{}\")), 1) &&\n            return", "PL_is_functor(ld, t, mk_sym(T, Symbol(\"{}\")), 2) &&\n            return"),
    m("S13JANUS-F8 the pairs of a comma list lose their tail (KILL dict)", F,
      "        _PL_get_arg(ld, 2, iter, iter)\n", "        _PL_get_arg(ld, 1, iter, iter)\n"),
    m("S13JANUS-U1 a fraction keeps its slash (KILL rational)", U,
      "(s2[sep] = UInt8('r'))", "(s2[sep] = UInt8('/'))"),
    m("S13JANUS-U2 py_string_as(string) gives an atom (KILL string, W repr rows)", U,
      "tflags = (PL_ATOM, PL_STRING, PL_CODE_LIST, PL_CHAR_LIST)", "tflags = (PL_ATOM, PL_ATOM, PL_CODE_LIST, PL_CHAR_LIST)"),
    m("S13JANUS-U3 codes and chars are not wrapped in string/1 (KILL codes, chars)", U,
      "    if (flags & PYU_CODES) != 0 ", "    if (flags & PYU_CODES) == 0xffff "),
    m("S13JANUS-U4 a tuple's arguments stand one place off (KILL tuple)", U,
      "            _PL_get_arg(ld, i + 1, t, a)\n", "            _PL_get_arg(ld, arity - i, t, a)\n"),
    m("S13JANUS-U5 the list of an iterator stays open (KILL iterator)", U,
      "    return PL_exception(ld, 0) == 0 && PL_unify_nil(ld, tail)\n", "    return PL_exception(ld, 0) == 0\n"),
    m("S13JANUS-U6 a set is set(List) (KILL set)", U,
      "head != 0 && PL_unify_functor(ld, t, mk_sym(T, :py_set), 1)",
      "head != 0 && PL_unify_functor(ld, t, mk_sym(T, :set), 1)"),
    m("S13JANUS-R1 py_run compiles a file as one expression (KILL every test: the import of janus_swi)", R,
      "const Py_file_input = Cint(257)", "const Py_file_input = Cint(258)"),
    m("S13JANUS-R2 py_str answers an atom (KILL invalid_nesting2)", R,
      "py_unify(api.base, ld, str, s, PYU_STRING)", "py_unify(api.base, ld, str, s, UInt16(0))", [P, X]),
    m("S13JANUS-R3 py_free of a freed object releases again (KILL free, the second call)", R,
      "            size == 0 &&\n", "            size == -1 &&\n", [P, X]),
    m("S13JANUS-R4 py_is_object fails for a live object (KILL list, subclass)", R,
      "    rc = obj != C_NULL\n", "    rc = obj == C_NULL\n", [P, X]),
    m("S13JANUS-R5 py_with_gil succeeds whatever its goal does (KILL goal_fails)", R,
      "    rc = PL_call(_query_gd(ld), ld, goal, 0)\n", "    PL_call(_query_gd(ld), ld, goal, 0)\n    rc = true\n", [W]),
    m("S13JANUS-R6 py_gil_owner fails while the GIL is held (KILL owner)", R,
      "    janus_statics.py_gil_thread != 0 &&\n", "    janus_statics.py_gil_thread == 0 &&\n", [W]),
    m("S13JANUS-R7 the state of an iterator is not kept (KILL W range, P iter)", R,
      "            py_iter_states.states[i] = state\n", "", [W, P]),
    # swipl.call's answer for a failing query: janus:py_call_string/3 (janus.pl) never fails, so no row.
    m("S13JANUS-C1 swipl.call returns its input (KILL query_once)", C,
      "py_from_prolog(py.base, ld, av + 2, result)", "py_from_prolog(py.base, ld, av + 1, result)"),
    m("S13JANUS-C2 swipl.cmd of a failing goal is True (KILL cmd)", C,
      "                    rc = py._Py_FalseStruct\n", "                    rc = py._Py_TrueStruct\n"),
    m("S13JANUS-C3 swipl.cmd of an undefined answer is True (KILL cmd, undefined)", C,
      "                    if PL_get_delay_list(ld, 0)\n", "                    if PL_get_delay_list(ld, 0) && false\n", [P, X]),
    m("S13JANUS-C4 swipl.cmd passes its arguments one place off (KILL cmd with an argument)", C,
      '                        i + 2\n                    )\n                    py_unify(', "                        i + 1,\n                    )\n                    py_unify("),
]
