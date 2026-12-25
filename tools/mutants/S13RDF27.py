# ORIGINAL: S13RDF27's mutant list — no swipl-devel counterpart.
# tools/mutants/S13RDF27.py — the mutation battery of S13RDF27 (packages/semweb: the last predicates of rdf_db.c and
# the registration). Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13rdf27_install.jl"]
TARGETS = T
R = "packages/semweb/rdf_db_install.jl"

MUTANTS = [
    dict(id="RDF27-1 exact is a method of its own", file=R, targets=T,
         old='    if h == _atom_word!(ld, mk_sym(T, :icase))\n',
         new='    if h == _atom_word!(ld, mk_sym(T, :exact))\n    elseif h == _atom_word!(ld, mk_sym(T, :icase))\n'),
    dict(id="RDF27-2 prefix matches as substring", file=R, targets=T,
         old='        type = STR_MATCH_PREFIX\n', new='        type = STR_MATCH_SUBSTRING\n'),
    dict(id="RDF27-3 the two arguments of lang_matches swapped", file=R, targets=T,
         old='atom_lang_matches(ld, _atom_word!(ld, l), _atom_word!(ld, p))',
         new='atom_lang_matches(ld, _atom_word!(ld, p), _atom_word!(ld, l))'),
    dict(id="RDF27-4 a resource sorts before a literal", file=R, targets=T,
         old='d = ta.object_is_literal ? -1 : 1', new='d = ta.object_is_literal ? 1 : -1'),
    dict(id="RDF27-5 a blank node needs the colon", file=R, targets=T,
         old="(s[2][2] == UInt8(':') || s[2][2] == UInt8('_'))", new="s[2][2] == UInt8(':')"),
    dict(id="RDF27-6 no snapshot is an existence error", file=R, targets=T,
         old='    if rc == -1\n', new='    if rc != 1\n')
]
