# ORIGINAL: S13SUSPP's mutant list — the repairs of names no file defined; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
# No row: EINTR (form.jl) now reads `Libc.EINTR`, and only a signal reaches that line. The `ssl_library` calls of the two
# install functions change nothing where OpenSSL can be opened: equivalent there.
R = "test/library/test_s13rdf6_wb.jl"
S = "test/library/test_s13sgml_swipl.jl"
O = "test/library/test_s13odbct_wb.jl"
C = "test/library/test_s13ccry_swipl.jl"
TARGETS = [R, S, O, C]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


H = "packages/semweb/rdf_db_hash.jl"
P = "packages/sgml/parser.jl"

MUTANTS = [
    m("S13SUSPP-E1 count_different ends in destroy_atomset (KILL 'drops its set of atoms')", H,
      "    rc = hash_set.count\n", "    rc = hash_set.count\n    destroy_atomset(hash_set)\n", [R]),
    m("S13SUSPP-E2 distinct_hash_values ends in destroy_atomset (KILL 'drops its set of atoms')", H,
      "    count = hash_set.count\n", "    count = hash_set.count\n    destroy_atomset(hash_set)\n", [R]),
    m("S13SUSPP-E3 the attribute value's blank scan names CH_BLANK (KILL row t48)", P,
      "            s += 1\n            while c != 0 && HasClass(d_, c, sgml_CH_BLANK)\n",
      "            s += 1\n            while c != 0 && HasClass(d_, c, CH_BLANK)\n", [S]),
    m("S13SUSPP-E4 the attribute name's first class is CH_NMSTART (KILL row t48)", P,
      "Int(sgml_at(nm.name, 1)), sgml_CH_NMSTART)", "Int(sgml_at(nm.name, 1)), CH_NMSTART)", [S]),
    m("S13SUSPP-E5 SQL_TYPE_DATE has another value (KILL 'the date and time codes')", "packages/odbc/odbc_exec.jl",
      "const SQL_TYPE_DATE = SQLSMALLINT(91)", "const SQL_TYPE_DATE = SQLSMALLINT(90)", [O]),
    m("S13SUSPP-E6 ssl_library refuses a library that opens (KILL 'refused by name')", "packages/ssl/cryptolib.jl",
      "PL_dlopen(soname, RTLD_NOW) == C_NULL || return true", "PL_dlopen(soname, RTLD_NOW) != C_NULL || return true", [C]),
]
