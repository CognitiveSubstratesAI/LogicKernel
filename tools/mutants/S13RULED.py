# ORIGINAL: S13RULED's mutant list — no swipl-devel counterpart.
# tools/mutants/S13RULED.py — the reference a turtle parser keeps for its graph, and the counted groups of the lint for
# module-level state. Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
W = "test/library/test_s13ttl3_wb.jl"
L = "test/test_lint_globals.jl"
A = ["test/library/test_s13atref2_wb.jl", "test/library/test_s13arch_swipl.jl", "test/library/test_s13plt_archive.jl"]
D = ["test/library/test_s13divsem_debug_swipl.jl"]
R = "test/library/test_s13atref1_wb.jl"
TARGETS = [W, R, L] + A + D
C = "packages/semweb/rdf_db_cursor.jl"
G = "tools/lint_globals.jl"

MUTANTS = [
    dict(id="RULED-1 the graph of a parser is kept without a reference (KILL graph_references)", targets=[W, R],
         file="packages/semweb/turtle.jl",
         old="    PL_register_atom(ld, handle)\n    r.handle = handle\n    return true\n",
         new="    r.handle = handle\n    return true\n"),
    # a binding that no row names, in a file of a group: the verdict is the exit of test_lint_globals.jl
    dict(id="RULED-2 a binding without a name in a group's file (KILL LogicKernel has no module-level mutable state)",
         targets=[L], file="packages/clib/nonblockio.jl",
         old="const NBIO_DEBUGGING = Threads.Atomic{Int}(0)\n",
         new="const NBIO_DEBUGGING = Threads.Atomic{Int}(0)\nconst _RULED_UNNAMED = Threads.Atomic{Int}(0)\n"),
    dict(id="RULED-3 the counts are not compared (KILL groups: the count of a group)", targets=[L], file=G,
         old="    _lint_count!(violations, groups, found, allowed, declared)\n    return (; violations, inspected)\n",
         new="    return (; violations, inspected)\n"),
    dict(id="RULED-4 a count that differs from the list passes (KILL groups: the count of a group)", targets=[L], file=G,
         old="isempty(own) || isempty(counted) || length(counted) != length(own)",
         new="isempty(own) || isempty(counted)"),
    dict(id="RULED-5 an empty group passes (KILL groups: the count of a group)", targets=[L], file=G,
         old="isempty(own) || isempty(counted) || length(counted) != length(own)",
         new="length(counted) != length(own)"),
    dict(id="RULED-6 a group counts the bindings of other rows (KILL groups: the count of a group)", targets=[L], file=G,
         old="[q for q in found if !(q in elsewhere) && !isdisjoint(files_of(q), files)]",
         new="[q for q in found if !isdisjoint(files_of(q), files)]"),
    dict(id="RULED-7 the archive's reference is not kept from the stream's making (KILL archive_open_entry and the archive's atom)",
         targets=A, file="packages/archive/archive4pl.jl",
         old="    PL_register_atom(ld.atoms, ar.symbol)       # We may no longer reference the archive itself\n"
             "    PL_unify_stream(ld, stream, entry_data) && return FTRUE\n",
         new="    if PL_unify_stream(ld, stream, entry_data)\n        PL_register_atom(ld.atoms, ar.symbol)\n"
             "        return FTRUE\n    end\n"),
    # the comparison of test_s13divsem_debug_swipl.jl: a line swipl always writes is missing; one more line in a sixth row
    dict(id="RULED-8 the prefetch writes no Search line (KILL the messages of the RDF database's debug support)",
         targets=D, file=C,
         old='                        _rdf_dprintf(ld, "Search (prefetch): ")\n'
             '                        print_triple(ld, u, PRT_SRC | PRT_GEN | PRT_NL | PRT_ADR)\n',
         new='                        nothing\n'),
    dict(id="RULED-9 row inverse has one more q: line of a living triple (KILL the messages of the RDF database's debug support)",
         targets=D, file=C,
         old='            _rdf_dprintf(ld, "Retrying inverse: ")\n',
         new='            _rdf_dprintf(ld, "q: rd_gen=31; tr_gen=T0+0; t: 15..GEN_MAX\\n")\n'
             '            _rdf_dprintf(ld, "Retrying inverse: ")\n'),
]
