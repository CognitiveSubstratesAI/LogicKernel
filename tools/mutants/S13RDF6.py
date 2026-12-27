# ORIGINAL: the mutant list S13RDF6 left open: prefixed IRIs, and the arguments of a triple (packages/semweb/error.jl,
# rdf_db_args.jl); no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the row of test_s13mutl_rdf.pl expected to kill it.
M = "test/library/test_s13mutl_wb.jl"
R = "test/library/test_s13rdf6_wb.jl"
B = "test/library/test_s13rdf31_wb.jl"
P = "test/library/test_s13plt_semweb.jl"
TARGETS = [M, R, B, P]
E = "packages/semweb/error.jl"
A = "packages/semweb/rdf_db_args.jl"


def m(n, what, f, old, new):
    return dict(id="S13RDF6-%d %s" % (n, what), file=f, old=old, new=new, targets=TARGETS)


MUTANTS = [
    m(1, "a prefixed IRI is its local name (KILL m12)", E, "        uri = expand_prefix(ld, db, alias, loc)\n", "        uri = loc\n"),
    m(2, "a compound local name is taken for no error (KILL m18)", E, "        y === nothing && return nothing\n", "        y === nothing && return alias\n"),
    m(3, "the cache of the prefixes is not flushed (KILL m19)", E, "        olocal, ouri = _clear_prefix_cache(c)\n        _rdf_unregister(ld, olocal)\n        _rdf_unregister(ld, ouri)\n", ""),
    m(4, "a subject that is no IRI fails (KILL m14)", E, '    PL_type_error(ld, "iri", t)\n', ""),
    m(5, "a compound subject asked for fails (KILL m16)", E,
      '    is_literal(ld, t) && return nothing                         # fail on rdf(literal(_), ...)\n    PL_type_error(ld, "atom", t)\n', ""),
    m(6, "a literal subject is an error (KILL m15)", E,
      "    is_literal(ld, t) && return nothing                         # fail on rdf(literal(_), ...)\n", ""),
    m(7, "a prefixed object is refused (KILL m12)", A, "        uri = get_prefixed_iri(ld, db, object)\n", "        uri = nothing\n"),
    m(8, "a number as object fails (KILL m17)", A, '            PL_type_error(ld, "rdf_object", object)\n            return false\n        end\n        t.object_resource = uri\n',
      "            return false\n        end\n        t.object_resource = uri\n"),
    m(9, "the line of a graph is dropped (KILL m20)", A, "                t.line = line % UInt32\n", "                t.line = UInt32(NO_LINE)\n"),
    m(10, "a line that is no integer is taken (KILL m21)", A, '                PL_type_error(ld, "integer", a)\n                return false\n', ""),
    m(11, "a number as graph fails (KILL m22)", A, '            PL_type_error(ld, "rdf_graph", src)\n            return false\n        end\n    end\n    return true\n',
      "            return false\n        end\n    end\n    return true\n"),
    m(12, "a graph without a line is given with one (KILL m20)", A, "        t.line == NO_LINE &&\n            return PL_unify_atom(", "        false &&\n            return PL_unify_atom("),
    m(13, "a string as graph fails (KILL m23)", A, '        PL_type_error(ld, "rdf_graph", src)\n        return false\n    end\n    return PL_unify_term(',
      '        return false\n    end\n    return PL_unify_term('),
    m(14, "a triple in one graph with another line is the same (KILL m28)", A,
      "    return t1.line == t2.line && t1.graph_id == t2.graph_id\n", "    return t1.graph_id == t2.graph_id\n"),
    m(15, "a triple in another graph is the same (KILL m28)", A,
      "    return t1.line == t2.line && t1.graph_id == t2.graph_id\n", "    return t1.line == t2.line\n"),
    m(16, "an integer literal is a float (KILL m24)", A, "        return PL_unify_int64(ld, v, Int(lit.integer))\n", "        return PL_put_float(ld, v, Float64(lit.integer))\n"),
    m(17, "a language is given as a type (KILL m24)", A, '        qf = l.qualifier == Q_LANG ? "lang" : "type"\n', '        qf = l.qualifier == Q_LANG ? "type" : "lang"\n'),
    m(18, "a plain value does not match a literal with a language (KILL m25)", A,
      "        return PL_unify(ld, lit, v)                             # allow rdf(X, Y, literal(foo))\n", "        return false\n"),
    m(19, "lang(L, V) does not match a plain literal (KILL m25)", A,
      "    elseif PL_is_functor(ld, lit, mk_sym(T, :lang), 2) && l.objtype == OBJ_STRING\n", "    elseif false\n"),
    m(20, "the text matched is unified with the first argument (KILL m25)", A, "            _PL_get_arg(ld, 2, object, lit)\n", "            _PL_get_arg(ld, 1, object, lit)\n"),
    m(21, "the inverse keeps the subject (KILL m26)", A, "        t.subject_id = o != 0 ? ATOM_ID(o) : atom_id(0)\n", ""),
    m(22, "the inverse keeps the predicate (KILL m26)", A, "            t.predicate_r = i\n", ""),
]
