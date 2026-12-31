# S13QLFLIB: the library as .qlf (audit D-1742): the stale check of the loader and the tree builder's treatment of .qlf files.
TS = ["test/library/test_s13qlflib_swipl.jl"]
HT = ["test/test_home_tree.jl"]
TARGETS = TS + HT

INIT = "vendor/swipl-devel/boot/init.pl"
BH = "tools/build_home.jl"

MUTANTS = [
    dict(id="S13QLFLIB-1 '$qlf_out_of_date' never finds a changed source: a stale .qlf is loaded (KILL test_s13qlflib_swipl.jl t02, t03)",
         file=INIT, targets=TS,
         old="\t->  Why = old                   % a source changed", new="\t->  fail"),
    dict(id="S13QLFLIB-2 build_home removes every .qlf (KILL test_home_tree.jl: the kept file)",
         file=BH, targets=HT,
         old='haskey(want, string(chop(p; tail=4), ".pl")) || rm(p)', new="rm(p)"),
    dict(id="S13QLFLIB-3 build_home keeps an orphan .qlf (KILL test_home_tree.jl: the orphan)",
         file=BH, targets=HT,
         old='haskey(want, string(chop(p; tail=4), ".pl")) || rm(p)', new="nothing"),
]
