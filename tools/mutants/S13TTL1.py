# ORIGINAL: the mutant list S13TTL1 and S13TTL4 left open: IRIs, prefixes, blank nodes and literals of
# packages/semweb/turtle.jl; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the row expected to kill it (test_s13ttl_swipl.pl; m11:
# test_s13mutl_rdf.pl).
S = "test/library/test_s13ttl_swipl.jl"
M = "test/library/test_s13mutl_wb.jl"
W2 = "test/library/test_s13ttl2_wb.jl"
W3 = "test/library/test_s13ttl3_wb.jl"
P = "test/library/test_s13plt_semweb.jl"
TARGETS = [S, M, W2, W3, P]
F = "packages/semweb/turtle.jl"


def m(id, old, new):
    return dict(id=id, file=F, old=old, new=new, targets=TARGETS)


MUTANTS = [
    m("S13TTL1-1 double slashes stay in a path (KILL m11)",
      "                    while path[i + 1] == sl                 # delete multiple /\n                        i += 1\n                    end\n", ""),
    m("S13TTL1-2 /./ stays in a path (KILL m11)",
      "                        if path[i + 2] == sl                # delete /./\n", "                        if false\n"),
    m("S13TTL1-3 a trailing /. stays (KILL m11)",
      "                        if ttl_EOP(path[i + 2])             # delete trailing /.\n", "                        if false\n"),
    m("S13TTL1-4 a trailing /foo/.. leaves its slash (KILL m11)",
      "                                if ttl_EOP(path[i]) && o > start + 1\n", "                                if false\n"),
    m("S13TTL1-5 .. above the root is kept (KILL m11, base_directive)",
      "                            elseif path[start] == sl && o == start + 1\n", "                            elseif false\n"),
    m("S13TTL1-6 a prefix keeps its first IRI (KILL prefix_redefined)",
      "        c.s = ttl_wcsdup(r.name::Vector{UInt32})\n", ""),
    m("S13TTL1-7 the local name stands before the prefix (KILL prefixed)",
      "        r.name = vcat(prefix_iri, ttl_wcsdup(local_))\n", "        r.name = vcat(ttl_wcsdup(local_), prefix_iri)\n"),
    m("S13TTL1-8 all blank nodes are one (KILL blank_anon, blank_props)",
      "    ts.bnode_id += 1\n    return ttl_new_bnode_from_id(ts, ts.bnode_id)\n", "    return ttl_new_bnode_from_id(ts, ts.bnode_id)\n"),
    m("S13TTL1-9 a language tag is dropped (KILL lang_tag)",
      "ttl_object{T}(O_LITERAL, nothing, len, text, lang, nothing)", "ttl_object{T}(O_LITERAL, nothing, len, text, nothing, nothing)"),
    m("S13TTL1-10 a datatype is dropped (KILL typed)",
      "ttl_object{T}(O_LITERAL, nothing, len, text, nothing, type)", "ttl_object{T}(O_LITERAL, nothing, len, text, nothing, nothing)"),
    m("S13TTL1-11 a comment ends at once (KILL comments)",
      "    while c != -1 && !ttl_is_eol(c)\n        c = Sgetcode(in)\n    end\n    while ttl_is_eol(c)\n",
      "    while ttl_is_eol(c)\n"),
]
