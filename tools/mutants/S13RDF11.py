# ORIGINAL: S13RDF11's mutant list — no swipl-devel counterpart.
# tools/mutants/S13RDF11.py — the mutation battery of packages/semweb/atom_map.jl. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only, S13RDF11): no mutant has a verdict yet.
T = ["test/library/test_s13rdf11_wb.jl"]
TARGETS = T
F = "packages/semweb/atom_map.jl"

MUTANTS = [
    dict(id="RDF11-1 negated sets sort first", file=F, targets=T,
         old="return ap1.neg ? 1 : -1", new="return ap1.neg ? -1 : 1"),
    dict(id="RDF11-2 a negated key does not exclude", file=F, targets=T,
         old="if in_atom_set(as[i].set, a) == as[i].neg", new="if !in_atom_set(as[i].set, a) && !as[i].neg"),
    dict(id="RDF11-3 integers after atoms", file=F, targets=T,
         old="d = datum_tag(d1) - datum_tag(d2)", new="d = datum_tag(d2) - datum_tag(d1)"),
    dict(id="RDF11-4 the integer keys compare backwards", file=F, targets=T,
         old='return if l1 > l2\n                1\n            elseif l1 < l2\n                -1\n', new='return if l1 > l2\n                -1\n            elseif l1 < l2\n                1\n'),
    dict(id="RDF11-5 a new value of a key is not counted", file=F, targets=T,
         old="            map.value_count += 1\n        end\n        unlock(map.lock)\n    else\n",
         new="        end\n        unlock(map.lock)\n    else\n"),
    dict(id="RDF11-6 the grown set is not refilled", file=F, targets=T,
         old="p != AM_EMPTY && insert_atom_hash(new, p)",
         new="false && insert_atom_hash(new, p)"),
    dict(id="RDF11-7 the backward shift of a deletion is skipped", file=F, targets=T,
         old="        atoms[j + 1] = atoms[i + 1]\n        atoms[i + 1] = AM_EMPTY\n        j = i\n",
         new="        j = j\n"),
    dict(id="RDF11-8 a key with no value stays", file=F, targets=T,
         old="if as.size == 0\n", new="if false\n"),
    dict(id="RDF11-9 the integer range is not checked", file=F, targets=T,
         old="    l = PL_get_intptr(ld, t)\n    if l !== nothing\n        if l < MAP_MIN_INT || l > MAP_MAX_INT\n"
             "            PL_representation_error(ld, \"integer_range\")\n            return nothing\n"
             "        end\n        return integer_to_datum(Int64(l))\n",
         new="    l = PL_get_intptr(ld, t)\n    if l !== nothing\n        return integer_to_datum(Int64(l))\n"),
    dict(id="RDF11-10 le(X) starts above the least integer", file=F, targets=T,
         old="max, min = Int64(val), MAP_MIN_INT", new="max, min = Int64(val), Int64(0)"),
    dict(id="RDF11-11 a reset keeps the value count", file=F, targets=T,
         old="    map.value_count = 0\n",
         new=""),
    dict(id="RDF11-12 the prefix search does not stop", file=F, targets=T,
         old="match_atoms(ld, how, first_a, atom_from_datum(ld, data.key)) || break",
         new="true || break"),
]
