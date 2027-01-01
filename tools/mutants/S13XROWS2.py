# ORIGINAL: S13XROWS2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13XROWS2.py — xpce's autoload index (packages/xpce/CMakeLists.txt xpce-predicate-index): without the line of chain_list/2 a
# module that imports only library(pce) does not find it.
TARGETS = ["packages/xpce/test/test_s13xrows_autoload.jl"]
MUTANTS = [
    {
        "id": "XROWS2-INDEX",
        "file": "packages/xpce/prolog/lib/INDEX.pl",
        "old": "index(chain_list(?,?), pce_util, pce_util).\n",
        "new": "",
    },
]
