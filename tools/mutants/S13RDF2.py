# ORIGINAL: S13RDF2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13RDF2.py — the mutation battery of the leaf files of packages/semweb. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only, S13RDF3): no mutant has a verdict yet.
T = ["test/library/test_s13rdf2_wb.jl"]
TARGETS = T
D = "packages/semweb/"

MUTANTS = [
    dict(id="RDF2-1 a duplicate is added to the pointer set", file=D + "hash.jl", targets=T,
         old="        node.value == value && return false              # already in hash\n", new=''),
    dict(id="RDF2-2 the cell height ignores the low bit", file=D + "skiplist.jl", targets=T,
         old="    while (r & 0x1) != 0\n", new="    while (r & 0x2) != 0\n"),
    dict(id="RDF2-3 an erased cell is found", file=D + "skiplist.jl", targets=T,
         old="return (@atomic :acquire sc.erased) ? nothing : sc", new="return sc"),
    dict(id="RDF2-4 an enumeration returns erased cells", file=D + "skiplist.jl", targets=T,
         old="        (@atomic :acquire sc.erased) || return sc\n", new="        return sc\n"),
    dict(id="RDF2-5 a deletion does not lower the count", file=D + "skiplist.jl", targets=T,
         old="@atomic sl.count -= 1", new="nothing"),
    dict(id="RDF2-6 the variant is not compared", file=D + "atom.jl", targets=T,
         old="        dl2 = (k1 & 0xff) - (k2 & 0xff)\n", new="        dl2 = 0\n"),
    dict(id="RDF2-7 a shorter wide text sorts last", file=D + "atom.jl", targets=T,
         old="return t1.length < t2.length ? -1 : 1", new="return t1.length < t2.length ? 1 : -1"),
    dict(id="RDF2-8 the prefix of a like pattern keeps the star", file=D + "atom.jl", targets=T,
         old="            len = i                                             # only up to the first *\n",
         new="            len = i + 1\n"),
    dict(id="RDF2-9 a trailing star does not match", file=D + "atom.jl", targets=T,
         old="ip == fl && return true                                 # foo*", new="nothing"),
    dict(id="RDF2-10 *- needs no dash before it", file=D + "atom.jl", targets=T,
         old="(ip == 0 || rdf_fetch(p, ip - 1) == UInt32('-')) &&", new="true &&"),
    dict(id="RDF2-11 negative integers keep their order", file=D + "xsd.jl", targets=T,
         old="            mul = -1\n", new="            mul = 1\n"),
    dict(id="RDF2-12 leading zeros count", file=D + "xsd.jl", targets=T,
         old="        while rdf_fetch(s1, i1) == UInt32('0')\n", new="        while false\n"),
    dict(id="RDF2-13 a cached uri is not registered", file=D + "error.jl", targets=T,
         old="            PL_register_atom(ld.atoms, uri)\n", new=''),
    dict(id="RDF2-14 the cache does not compare the alias", file=D + "error.jl", targets=T,
         old="(@atomic c.alias) == alias && ", new=""),
]
