# Mutants of S13PTR2: each makes a handle of the wrong kind (a plain integer for a pointer integer or the reverse), or reads one
# loosely, where upstream (swipl-devel af9e2e7e) does not.
H = "test/library/test_s13ptr2_swipl.jl"
Q = "test/core_text/test_quasi_quotation_swipl.jl"
P = "test/core_lang/test_prof_swipl.jl"
P1 = "test/core_lang/test_s13prof1_swipl.jl"
O = "test/library/test_s13odbct_wb.jl"
J = "test/foreign/test_jpl_convert.jl"
R = "test/library/test_s13rdf11_wb.jl"
S = "test/library/test_s13sgml_swipl.jl"
TARGETS = [H, Q, P, P1, O, J, R, S]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13PTR2-1 the quasi quotation's read data is a plain integer", "src/pl-read.jl",
      "PL_POINTER, _qq_register!(rd),", "PL_INTPTR, _qq_register!(rd),", [H, Q]),
    m("S13PTR2-2 the quasi quotation's start is a pointer integer", "src/pl-read.jl",
      "PL_INTPTR, start - rd.base,", "PL_POINTER, start - rd.base,", [H, Q]),
    m("S13PTR2-3 $qq_open/2 takes a plain integer", "src/pl-read.jl",
      "            ptr = PL_get_pointer_ex(ld, arg)\n", "            ptr = PL_get_int64_ex(ld, arg)\n", [H, Q]),
    m("S13PTR2-4 the profiler node is a plain integer", "src/pl-prof.jl",
      "return PL_unify_pointer(ld, a, ptr)", "return PL_unify_int64(ld, a, ptr)", [H, P, P1]),
    m("S13PTR2-5 the profiler node is read from a plain integer", "src/pl-prof.jl",
      "ptr = PL_get_pointer(ld, a)  ", "ptr = PL_get_int64(ld, a)  ", [H, P, P1]),
    m("S13PTR2-6 the profiler node's functor is $prof_node", "src/pl-prof.jl",
      'PL_unify_functor(ld, t, mk_sym(T, Symbol("\\$profile_node")), 1)',
      'PL_unify_functor(ld, t, mk_sym(T, Symbol("\\$prof_node")), 1)', [H, P, P1]),
    m("S13PTR2-7 the odbc statement is a plain integer", "packages/odbc/odbc_exec.jl",
      "PL_POINTER, _odbc_statement_id(st, ctxt)", "PL_INTEGER, _odbc_statement_id(st, ctxt)", [O]),
    m("S13PTR2-8 the odbc statement is read from a plain integer", "packages/odbc/odbc_exec.jl",
      "ptr = PL_get_pointer(ld, a)", "ptr = PL_get_integer(ld, a)", [O]),
    m("S13PTR2-9 a tabling handle is a pointer integer", "src/pl-tabling.jl",
      "h != 0 && return PL_unify_int64(ld, t, h)", "h != 0 && return PL_unify_pointer(ld, t, h)", [H]),
    m("S13PTR2-10 the literal map is a plain integer", "packages/semweb/atom_map.jl",
      "return PL_unify_pointer(ld, a, n)", "return PL_unify_int64(ld, a, n)", [H, R]),
    m("S13PTR2-11 the sgml parser is a plain integer", "packages/sgml/sgml2pl.jl",
      "PL_POINTER, _sgml_address(p)", "PL_INT64, _sgml_address(p)", [H, S]),
    m("S13PTR2-12 a trie node past the arena is read", "src/pl-trie.jl",
      "!(1 <= nid <= length(tr.nodes))", "!(1 <= nid)", [H]),
]
