# tools/mutants/S13BLOBTXT3.py - the mutation battery of S13BLOBTXT3 (no Prolog call ends in a Julia exception, third part).
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
OWN = "test/core_lang/test_s13blobtxt_swipl.jl"
ODBC_T = "test/library/test_s13thin13_odbc.jl"
TARGETS = [OWN, ODBC_T]


def m(name, file, targets, old, new, **more):
    return dict(id=name, file=file, targets=targets, old=old, new=new, **more)


MUTANTS = [
    m("S13BLOBTXT3-1 the number of column types is not looked at (KILL c98)", "packages/odbc/odbc_exec.jl", [ODBC_T],
      "    if ntypes > typemax(SQLSMALLINT)\n", "    if false\n"),
    # MORE MUTANTS
]
