# S13CIFIX34's mutant list: a unique PL_BLOB_NOCOPY blob is found by its pointer (pl-atom.c same_name).
# NOT RUN when written (edit-only).
AQ = "test/core_lang/test_s13acq_wb.jl"
PJ = "test/library/test_s13plt_janus.jl"
DS = "test/library/test_s13divsem_debug_swipl.jl"
TARGETS = [AQ, PJ, DS]

MUTANTS = [
    dict(id="S13CIFIX34-1 a NOCOPY blob is found by the caller's vector only (KILL the same pointer is the same atom)",
         file="src/pl-atom.jl", targets=[AQ, PJ],
         old="        return length != 0 && view(s, 1:length) == view(a.name, 1:length)",
         new="        return s === a.name"),
    dict(id="S13CIFIX34-2 a new reachability matrix is not asked whether it is alive (KILL the q: line of row sub_property)",
         file="packages/semweb/rdf_db.jl", targets=[DS],
         old="        alive_lifespan(db, q, made.lifespan) ||\n",
         new="        true ||\n"),
]
