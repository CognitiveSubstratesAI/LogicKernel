# ORIGINAL: S13DIVSEM5's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVSEM5.py — the mutation battery of S13DIVSEM5 (packages/semweb: the debug messages of
# atom_map.c). Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13divsem5_debug_swipl.jl"]
TARGETS = T + ["test/library/test_s13rdf11_wb.jl", "test/library/test_s13atref1_wb.jl"]
A = "packages/semweb/atom_map.jl"

MUTANTS = [
    dict(id="DIVSEM5-1 a released node is not told at level 2", file=A, targets=T,
         old='    rdf_debuglevel(ld) >= 2 &&\n        _rdf_dprintf(ld, "Destroying',
         new='    rdf_debuglevel(ld) >= 3 &&\n        _rdf_dprintf(ld, "Destroying'),
    dict(id="DIVSEM5-2 an integer key prints as its datum", file=A, targets=T,
         old='string(integer_from_datum(d))', new='string(d)'),
    dict(id="DIVSEM5-3 a datum read is not told at level 9", file=A, targets=T,
         old='    rdf_debuglevel(ld) >= 9 &&\n        _rdf_dprintf(ld, "0x%lx',
         new='    rdf_debuglevel(ld) >= 10 &&\n        _rdf_dprintf(ld, "0x%lx'),
    dict(id="DIVSEM5-4 the message of a new datum shows the atom word", file=A, targets=T,
         old='_rdf_atom_chars(ld, a), v % Int)', new='_rdf_atom_chars(ld, a), a % Int)'),
    dict(id="DIVSEM5-5 a reset releases no node", file=A, targets=TARGETS,
         old='    skiplist_destroy(am_list(map), ld)\n', new=''),
    dict(id="DIVSEM5-6 a destroyed map releases no node", file=A, targets=TARGETS,
         old='    skiplist_destroy(am_list(m), ld)\n', new=''),
    dict(id="DIVSEM5-7 the last reader releases no node", file=A, targets=TARGETS,
         old='        free_node_data(data, ld)\n', new=''),
    dict(id="DIVSEM5-8 the last reader releases the oldest node first", file=A, targets=T,
         old='push!(freed, pop!(map.freed))', new='push!(freed, popfirst!(map.freed))'),
]
