# ORIGINAL: S13GPLHOME's mutant list — no swipl-devel counterpart.
# tools/mutants/S13GPLHOME.py — tools/build_home.jl --upstream, the GPL files linked from a checkout of swipl-devel. The target needs
# LOGICKERNEL_UPSTREAM_SWIPL_DEVEL (the workflows set it).
TARGETS = ["test/library/test_s13gplhome_swipl.jl"]
F = "tools/build_home.jl"
MUTANTS = [
    dict(id="GH-M1 a file with another blob id is linked (KILL `a file that is not the listed one`)",
         file=F, targets=TARGETS,
         old="        if id == blob\n",
         new="        if true\n"),
    dict(id="GH-M2 a later build drops the links the tree has (KILL `the tree with and without --upstream`)",
         file=F, targets=TARGETS,
         old="            islink(dest) && isfile(dest) || continue\n",
         new="            continue\n"),
    dict(id="GH-M3 the linked INDEX.pl stays wanted beside the written one (KILL `the tree with and without --upstream`)",
         file=F, targets=TARGETS,
         old="        delete!(want, joinpath(exthttp, \"INDEX.pl\"))\n",
         new="        nothing\n"),
    dict(id="GH-M4 the written index has no server_health line (KILL `the tree with and without --upstream`)",
         file=F, targets=TARGETS,
         old="_BH_HEALTH_AFTER => _BH_HEALTH_AFTER * _BH_HEALTH_INDEX",
         new="_BH_HEALTH_AFTER => _BH_HEALTH_AFTER"),
    dict(id="GH-M5 the written index is not removed with the files (KILL `the tree with and without --upstream`)",
         file=F, targets=TARGETS,
         old="                    rm(p)\n                    continue\n",
         new="                    continue\n"),
]
