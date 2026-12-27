# ORIGINAL: S13RDF6's mutant list — no swipl-devel counterpart.
# tools/mutants/S13RDF5.py — the mutation battery of packages/semweb/rdf_db.jl (S13RDF5 and S13RDF6).
# Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only, S13RDF6): no mutant has a verdict yet.
T5 = "test/library/test_s13rdf5_wb.jl"
T6 = "test/library/test_s13rdf6_wb.jl"
M17 = "test/core_lang/test_s13mut17.jl"
TARGETS = [T5, T6, M17]
F = "packages/semweb/rdf_db.jl"

MUTANTS = [
    dict(id="RDF5-1 the new cells are not counted", file=F, targets=TARGETS,
         old="    df.allocated += FREE_CHUNK_SIZE ", new="    df.allocated += 0 "),
    dict(id="RDF5-2 a deferred record is marked for finalizing", file=F, targets=TARGETS,
         old="    c.mem = data\n    c.finalize = false\n", new="    c.mem = data\n    c.finalize = true\n"),
    dict(id="RDF5-3 a member is added to a list twice", file=F, targets=TARGETS,
         old="        c.value === value && return false                       # already a member\n", new=""),
    dict(id="RDF5-4 deleting the last member keeps the tail", file=F, targets=TARGETS,
         old="                @atomic list.tail = p\n", new=""),
    dict(id="RDF5-5 an atom is added to a set twice", file=F, targets=TARGETS,
         old="        c.atom == atom && return false\n", new=""),
    dict(id="RDF5-6 an atom set is never doubled", file=F, targets=TARGETS,
         old="        rehash_atom_set(as)\n", new=""),
    dict(id="RDF5-7 a walk over an atom set does not stop", file=F, targets=TARGETS,
         old="            func(c.atom) || return false\n", new="            func(c.atom)\n"),
    dict(id="RDF5-8 an added prefix is not counted", file=F, targets=TARGETS,
         old="    t.count += 1\n\n    return p\n", new="\n    return p\n"),
    dict(id="RDF5-9 a new database keeps no generation", file=F, targets=TARGETS,
         old="    @atomic db.queries.generation = RDF_GEN_EPOCH\n", new=""),
    dict(id="RDF6-1 the predicate is left out of the hash", file=F, targets=TARGETS,
         old="        v ⊻= Int(predicate_hash(p))\n", new=""),
    dict(id="RDF6-2 the graph is hashed as the subject", file=F, targets=TARGETS,
         old="rdf_atom_hash(ID_ATOM(t.graph_id), GRAPH_MURMUR_SEED)",
         new="rdf_atom_hash(ID_ATOM(t.graph_id), SUBJ_MURMUR_SEED)"),
    dict(id="RDF6-3 the hash of a literal is not kept", file=F, targets=TARGETS,
         old="    lit.hash = hash\n", new=""),
    dict(id="RDF6-4 a set counts no triple", file=F, targets=TARGETS,
         old="    if (ts.count += 1) > 2 * ts.size\n", new="    if ts.count > 2 * ts.size\n"),
    dict(id="RDF6-5 a rehash keeps the old mask", file=F, targets=TARGETS,
         old="(triple_hash_key(ld, c.triple, BY_SPO) & (newsize - 1)) + 1",
         new="(triple_hash_key(ld, c.triple, BY_SPO) & (ts.size - 1)) + 1"),
    dict(id="RDF6-6 the first slot is handed out", file=F, targets=TARGETS,
         old="    @atomic a.freelist = slice[1].fnext ", new="    @atomic a.freelist = slice[1] "),
    dict(id="RDF6-7 a resize keeps the old size", file=F, targets=TARGETS,
         old="    @atomic a.size = size * 2\n", new="    @atomic a.size = size\n"),
    dict(id="RDF6-8 a later block is read as the first", file=F, targets=TARGETS,
         old="    first_id = m < rdf_MSB(TRIPLE_ARRAY_PREINIT) ? 0 : 1 << (m - 1)\n",
         new="    first_id = 0\n"),
    dict(id="RDF6-9 an unregistered triple keeps its id", file=F, targets=TARGETS,
         old="        @atomic t.id = TRIPLE_NO_ID\n", new=""),
    dict(id="RDF6-10 a walk skips the doubled table", file=F, targets=TARGETS,
         old='tw.unbounded_hash % tw.bcount == entry\n                ) || break', new="true) || break"),
    dict(id="RDF6-11 a rewound walk keeps its chain", file=F, targets=[M17],
         old="    tw.bcount = h.bucket_count_epoch\n    tw.current = nothing\n    return nothing\n",
         new="    tw.bcount = h.bucket_count_epoch\n    return nothing\n"),
    dict(id="RDF6-12 new_db leaves the triple array empty", file=F, targets=TARGETS,
         old="    init_triple_array(db)\n    db.prefixes", new="    db.prefixes"),
]
