# ORIGINAL: the mutant lists S13RDF4, 13, 14, 17, 19, 23, 24 and 25 left open: linking, indexes, sub properties, reachability
# and the literal search of packages/semweb; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the row expected to kill it (tNN: test_s13rdf31_wb.pl, mN:
# test_s13mutl_rdf.pl).
R = "test/library/test_s13rdf31_wb.jl"
M = "test/library/test_s13mutl_wb.jl"
R32 = "test/library/test_s13rdf32_swipl.jl"
R34 = "test/library/test_s13rdf34_swipl.jl"
P = "test/library/test_s13plt_semweb.jl"
P1 = "test/library/test_s13plt_rdf.jl"
TARGETS = [R, M, R32, R34, P, P1]
A = "packages/semweb/rdf_db_admin.jl"
C = "packages/semweb/rdf_db_cursor.jl"
D = "packages/semweb/rdf_db.jl"
G = "packages/semweb/rdf_db_gc.jl"
I = "packages/semweb/rdf_db_info.jl"


def m(id, file, old, new):
    return dict(id=id, file=file, old=old, new=new, targets=TARGETS)


MUTANTS = [
    m("S13RDF4-1 a triple is not put in the indexes made before it (KILL m10)", G,
      "        if h.created\n            key = triple_hash_key(ld, t,", "        if false\n            key = triple_hash_key(ld, t,"),
    m("S13RDF4-2 a sub property triple has no consequences (KILL t50, m1-m6)", G,
      "    _is_sub_property_triple(ld, t) && addSubPropertyOf(ld, db, t, q)\n", ""),
    m("S13RDF4-3 a deleted sub property triple has no consequences (KILL m4, m5)", G,
      "    _is_sub_property_triple(ld, t) && delSubPropertyOf(ld, db, t, q)\n", ""),
    m("S13RDF4-4 the reachability matrix holds the direct sub properties only (KILL m6)", D,
      "                fill_reachable(ld, db, cloud, bm, p0, super, q, valid)\n",
      "                setbit(bm, Int(p0.label), Int(super.label))\n"),
    m("S13RDF4-5 the matrix is read the other way round (KILL t50, m1-m6)", D,
      "        return testbit(made.matrix, sub_label, p_label)\n", "        return testbit(made.matrix, p_label, sub_label)\n"),
    m("S13RDF4-6 no hash holds a candidate of a sub property (KILL t50, m1)", C,
      "        if p2.hash == hash && isSubPropertyOf(ld, db, p2, p, q)\n", "        if false\n"),
    m("S13RDF4-7 the inverse property is not searched (KILL t51, t52)", C,
      "    if (state.flags & MATCH_INVERSE) != 0 && inverse_partial_triple(p)\n", "    if false\n"),
    m("S13RDF4-8 a literal that no longer has the prefix goes on (KILL t54, t72)", C,
      "                    return false                              # no longer a prefix\n",
      ""),
    m("S13RDF4-9 a resource is expanded each time it is met (KILL t10, t13: the cycle of base)", A,
      "            v.resource == resource && return true\n            v = v.next\n", "            v = v.next\n"),
    m("S13RDF4-10 the search goes one step beyond the distance (KILL t12, m8)", A,
      "        next_d > a.max_d && return false\n", "        next_d > a.max_d + 1 && return false\n"),
    m("S13RDF4-11 the distance is counted from two (KILL t13, m7, m8)", A,
      "        next_d = e.distance + 1\n", "        next_d = e.distance + 2\n"),
    m("S13RDF4-12 a search from the object reads the object (KILL t11, m7)", A,
      "                    found = ID_ATOM(p.subject_id)\n", "                    found = p.object_resource\n"),
    m("S13RDF4-13 the reachable search takes no inverse property (KILL m7)", A,
      "    state.flags = MATCH_SUBPROPERTY | MATCH_INVERSE\n    state.p_cloud = nothing\n",
      "    state.flags = MATCH_SUBPROPERTY | MATCH_INVERSE\n    state.pattern.inversed = true\n    state.p_cloud = nothing\n"),
    m("S13RDF4-14 a known target is always reached (KILL t17)", A,
      "    if a.target != 0 && can_reach_target(ld, db, a, q)\n", "    if a.target != 0\n"),
    m("S13RDF4-15 the answers of a redo have no distance (KILL t12, t13, m7)", A,
      "    d != 0 && return PL_unify_integer(ld, d, Int(dist))\n", ""),
    m("S13RDF4-16 the branch factor is the count of triples (KILL m9)", D,
      "    return p.distinct_count[which + 1] / p.distinct_subjects[which + 1]\n", "    return Float64(p.distinct_count[which + 1])\n"),
    m("S13RDF4-17 the generation in a transaction is the plain one (KILL t29)", I,
      "    if q.tr_gen > q.stack.tr_gen_base\n        @assert q.tr_gen < q.stack.tr_gen_max\n", "    if false\n        @assert q.tr_gen < q.stack.tr_gen_max\n"),
    m("S13RDF4-18 an index that is not kept is warmed (KILL t40)", I,
      "            PL_existence_error(ld, \"rdf_index\", head)\n            return FFALSE\n", "            by = 0\n"),
    m("S13RDF4-19 an unknown letter of an index is passed over (KILL t39)", I,
      "                PL_domain_error(ld, \"rdf_index\", head)\n                return FFALSE\n", ""),
]
