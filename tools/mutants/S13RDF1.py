# ORIGINAL: S13RDF1's mutant list — no swipl-devel counterpart.
# tools/mutants/S13RDF1.py — the mutation battery of S13RDF1 (packages/semweb: ntriples.c, turtle_chars.c). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13rdf1_swipl.jl"]
TARGETS = T
N = "packages/semweb/ntriples.jl"
C = "packages/semweb/turtle_chars.jl"

MUTANTS = [
    dict(id="NT-1 a comment line is not skipped", file=N, targets=T,
         old='                ok, c = skip_comment_line(in)\n                ok && continue\n',
         new='                ok, c = skip_comment_line(in)\n'),
    dict(id="NT-2 a dot inside a node label ends it", file=N, targets=T,
         old="if wcis_pn_chars(c2) || c2 == Int('.')", new="if false"),
    dict(id="NT-3 read_ntuple always reads triples", file=N, targets=T,
         old="arity = c == Int('<') ? 4 : 3", new='arity = 3'),
    dict(id="NT-4 a \\t escape stays a t", file=N, targets=T,
         old="return NT_ESCAPED_CODE, Int('\\t')", new="return NT_ESCAPED_CODE, Int('t')"),
    dict(id="NT-5 the line position is not corrected", file=N, targets=T,
         old='pos.linepos - 1,', new='pos.linepos,'),
    dict(id="NT-6 the rest of the bad line is not read", file=N, targets=T,
         old="        while c != Int('\\n') && c != -1\n", new="        while false\n"),
    dict(id="NT-7 an escaped > in an IRI is refused", file=N, targets=T,
         old="        elseif rc == NT_ESCAPED_CODE\n            nt_addBuf(buf, c) || return false, cp\n        else\n            return false, cp\n        end\n    end\nend\n\n# PORT: ntriples.c read_node_id",
         new="        else\n            return false, cp\n        end\n    end\nend\n\n# PORT: ntriples.c read_node_id"),
    dict(id="NT-8 a node is not wrapped in node/1", file=N, targets=T,
         old='PL_cons_functor_v(ld, subject, _nt_functor(ld, :node, 1), av)',
         new='PL_unify(ld, subject, av + 0)'),
    dict(id="NT-9 a language tag may start with a digit", file=N, targets=T,
         old='(nt_char_type0[c + 2] & (TC_LC | TC_UC)) != 0 : false\nend',
         new='(nt_char_type0[c + 2] & (TC_LC | TC_UC | TC_DI)) != 0 : false\nend'),
    dict(id="NT-10 a space is allowed in an IRI", file=N, targets=T,
         old="c > Int(' ') && return 1, c", new="c >= Int(' ') && return 1, c"),
    dict(id="NT-11 CR does not end a statement", file=N, targets=T,
         old="    if c == Int('\\r')\n        if Speekcode", new="    if c == -2\n        if Speekcode"),
    dict(id="NT-12 the middle dot is no name character", file=C, targets=T,
         old='return c == 0x00b7', new='return false'),
]
