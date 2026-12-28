# tools/mutants/S13THIN13.py - the mutation battery of S13THIN13 (packages/odbc: odbc.c at 86c46b486439). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
O = "packages/odbc/odbc.jl"
E_ = "packages/odbc/odbc_exec.jl"
D = "packages/odbc/odbc_data.jl"
TARGETS = [
    "test/library/test_s13thin13_odbc.jl",
    "test/library/test_s13odbct_wb.jl",
    "test/library/test_s13odbc3.jl",
    "test/library/test_s13odbc5.jl",
    "test/library/test_s13odbc6.jl",
]


def m(name, file, old, new):
    return dict(id=name, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("S13THIN13-1 types([]) is no result", O,
      "Bool = ctxt.db_row != 0 || !isempty(ctxt.result)", "Bool = !isempty(ctxt.result)"),
    m("S13THIN13-2 the next result set keeps the columns of the last", D,
      "    ctxt.db_row = word(0)  ", "    # ctxt.db_row = word(0)  "),
    m("S13THIN13-3 the type of connection_pooling is bool", D,
      'PL_get_bool, "boolean")', 'PL_get_bool, "bool")'),
    m("S13THIN13-4 no message for the level itself", O,
      "st.odbc_debuglevel >= level", "st.odbc_debuglevel > level"),
    m("S13THIN13-5 a negative width is a small size", E_,
      "size = cbColDef[]  ", "size = cbColDef[] % UInt8  "),
    m("S13THIN13-6 a decimal has no room for its dot and sign", E_,
      "size += 2 * character_size", "size += 0 * character_size"),
    m("S13THIN13-7 a clone binds no result columns", O,
      "        if odbc_ison(in, CTX_BOUND)\n", "        if false\n"),
    m("S13THIN13-8 SQLGetData forgets the bytes of the chunk before", D,
      "        len += avail - pad  ", "        len += avail  "),
    m("S13THIN13-9 a NULL column of SQLGetData is data", D,
      "if first && left == SQL_NULL_DATA", "if first && left == SQL_NULL_DATA - 1"),
    m("S13THIN13-10 the statement is not closed after its last row", E_,
      "        if ctxt.rc == SQL_NO_DATA_FOUND                     # no alternative\n",
      "        if false\n"),
]
