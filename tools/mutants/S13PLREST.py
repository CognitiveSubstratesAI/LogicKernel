# ORIGINAL: S13PLREST's mutant list — no swipl-devel counterpart.
# tools/mutants/S13PLREST.py — the home links of odbc, swipy, ltx2htm, sweep and PDT, and app/mqi.pl. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
H = ["test/test_home_tree.jl"]
TARGETS = H
B = "tools/build_home.jl"
MUTANTS = [
    dict(id="PR-H1 library/ext/odbc points at another package", file=B, targets=H,
         old="want[extodbc] = relpath(odbc, dirname(extodbc))",
         new="want[extodbc] = relpath(libedit, dirname(extodbc))"),
    dict(id="PR-H2 library/ext/swipy points at another package", file=B, targets=H,
         old="want[extswipy] = relpath(swipy, dirname(extswipy))",
         new="want[extswipy] = relpath(libedit, dirname(extswipy))"),
    dict(id="PR-H3 library/ext/ltx2htm points at another package", file=B, targets=H,
         old="want[extltx2htm] = relpath(ltx2htm, dirname(extltx2htm))",
         new="want[extltx2htm] = relpath(libedit, dirname(extltx2htm))"),
    dict(id="PR-H4 library/ext/sweep points at another package", file=B, targets=H,
         old="want[extsweep] = relpath(sweep, dirname(extsweep))",
         new="want[extsweep] = relpath(libedit, dirname(extsweep))"),
    dict(id="PR-H5 library/ext/PDT points at another package", file=B, targets=H,
         old="want[extpdt] = relpath(pdt, dirname(extpdt))",
         new="want[extpdt] = relpath(libedit, dirname(extpdt))"),
    dict(id="PR-H6 app/mqi.pl points at the library file", file=B, targets=H,
         old="want[appmqi] = relpath(joinpath(mqi, \"mqi_app.pl\"), dirname(appmqi))",
         new="want[appmqi] = relpath(joinpath(mqi, \"mqi.pl\"), dirname(appmqi))"),
]
